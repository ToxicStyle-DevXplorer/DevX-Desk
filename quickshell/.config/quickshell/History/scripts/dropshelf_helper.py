#!/usr/bin/env python3
import json
import os
import subprocess
import sys
import tempfile
import time
import urllib.parse
import zipfile
from pathlib import Path

STATE_PATH = Path.home() / ".config/quickshell/devx-dropshelf.json"
CACHE_DIR = Path.home() / ".cache/devx-dropshelf"
IMG_EXTS = {".png", ".jpg", ".jpeg", ".webp", ".gif", ".bmp", ".svg"}
ARC_EXTS = {".zip", ".tar", ".gz", ".xz", ".zst", ".7z", ".rar"}
CODE_EXTS = {
    ".qml", ".py", ".lua", ".js", ".ts", ".jsx", ".tsx", ".json", ".jsonc",
    ".md", ".txt", ".sh", ".fish", ".zsh", ".bash", ".css", ".scss", ".html",
    ".xml", ".yaml", ".yml", ".toml", ".ini", ".conf", ".rs", ".go", ".cpp",
    ".cc", ".c", ".h", ".hpp", ".java", ".kt", ".sql",
}


def path_to_uri(p: Path) -> str:
    return "file://" + urllib.parse.quote(str(p), safe="/")


def norm_path_str(raw_path: str) -> str:
    p = Path(raw_path).expanduser()
    try:
        return os.path.normpath(str(p))
    except Exception:
        return str(p)


def atomic_write_json(path: Path, data) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    fd, tmp_name = tempfile.mkstemp(prefix=".dropshelf_", suffix=".tmp", dir=str(path.parent))
    try:
        os.chmod(tmp_name, 0o600)
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            json.dump(data, f, ensure_ascii=False, indent=2)
            f.flush()
            os.fsync(f.fileno())
        os.replace(tmp_name, path)
    except Exception:
        try:
            os.unlink(tmp_name)
        except OSError:
            pass
        raise


def cleanup_orphan_clips(items: list[dict]) -> None:
    if not CACHE_DIR.exists():
        return
    keep = {
        norm_path_str(str(i.get("path", "")))
        for i in items
        if isinstance(i, dict) and i.get("path")
    }
    for f in CACHE_DIR.glob("clip_*.png"):
        if norm_path_str(str(f)) not in keep:
            try:
                f.unlink()
            except OSError:
                pass


def make_file_item(raw_path: str) -> dict:
    p = Path(norm_path_str(raw_path))
    exists = p.exists()
    is_dir = p.is_dir() if exists else False
    ext = p.suffix.lower()
    if is_dir:
        kind = "dir"
    elif ext in IMG_EXTS:
        kind = "image"
    elif ext in ARC_EXTS:
        kind = "archive"
    elif ext in CODE_EXTS:
        kind = "code"
    else:
        kind = "file"
    try:
        size = p.stat().st_size if exists and not is_dir else 0
    except OSError:
        size = 0
    return {
        "id": f"{int(time.time() * 1000)}_{os.urandom(3).hex()}",
        "kind": kind,
        "name": p.name or str(p),
        "path": str(p),
        "uri": path_to_uri(p),
        "size": size,
        "missing": not exists,
    }


def make_text_item(text: str) -> dict:
    stripped = text.strip()
    is_url = (
        "\n" not in stripped
        and stripped.startswith(("http://", "https://"))
        and " " not in stripped
    )
    kind = "url" if is_url else "text"
    first_line = stripped.splitlines()[0] if stripped.splitlines() else stripped
    return {
        "id": f"{int(time.time() * 1000)}_{os.urandom(3).hex()}",
        "kind": kind,
        "name": first_line[:80],
        "text": stripped,
        "path": "",
        "uri": "",
        "size": len(stripped.encode("utf-8")),
        "missing": False,
    }


def run_wl_copy(args: list[str], data: bytes) -> bool:
    # Отвязываем stdout/stderr, чтобы фоновый wl-copy не держал pipe открытым для StdioCollector
    res = subprocess.run(
        ["wl-copy", *args],
        input=data,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
        close_fds=True,
        start_new_session=True,
        timeout=3,
        check=False,
    )
    return res.returncode == 0


def unique_arcname(name: str, used: set[str]) -> str:
    if name not in used:
        used.add(name)
        return name
    p = Path(name)
    idx = 2
    while True:
        cand = str(p.with_name(f"{p.stem}_{idx}{p.suffix}"))
        if cand not in used:
            used.add(cand)
            return cand
        idx += 1


def parse_state_file(raw_data) -> tuple[list[dict], dict]:
    ui = {"expanded": False}
    if isinstance(raw_data, list):
        items = [it for it in raw_data if isinstance(it, dict)]
        return items, ui
    if isinstance(raw_data, dict):
        raw_items = raw_data.get("items", [])
        items = [it for it in raw_items if isinstance(it, dict)] if isinstance(raw_items, list) else []
        raw_ui = raw_data.get("ui", {})
        if isinstance(raw_ui, dict):
            ui["expanded"] = bool(raw_ui.get("expanded", False))
        return items, ui
    return [], ui


def cmd_load() -> dict:
    if not STATE_PATH.exists():
        cleanup_orphan_clips([])
        return {"ok": True, "items": [], "ui": {"expanded": False}}
    try:
        raw = json.loads(STATE_PATH.read_text(encoding="utf-8"))
    except Exception as e:
        return {"ok": False, "error": f"Ошибка чтения списка: {e}"}

    items, ui = parse_state_file(raw)
    for it in items:
        raw_p = it.get("path")
        if raw_p:
            p = Path(norm_path_str(str(raw_p)))
            exists = p.exists()
            it["path"] = str(p)
            it["missing"] = not exists
            it["uri"] = path_to_uri(p)
            if exists and not p.is_dir():
                try:
                    it["size"] = p.stat().st_size
                except OSError:
                    pass
    cleanup_orphan_clips(items)
    return {"ok": True, "items": items, "ui": ui}


def cmd_save_stdin() -> dict:
    raw = json.loads(sys.stdin.read() or "[]")
    if isinstance(raw, list):
        items = [it for it in raw if isinstance(it, dict)]
        # Сохраняем прежние UI-настройки, если передан голый массив
        ui = {"expanded": False}
        if STATE_PATH.exists():
            try:
                _, ui = parse_state_file(json.loads(STATE_PATH.read_text(encoding="utf-8")))
            except Exception:
                pass
        data_to_write = {"version": 2, "ui": ui, "items": items}
    elif isinstance(raw, dict) and isinstance(raw.get("items"), list):
        items = [it for it in raw["items"] if isinstance(it, dict)]
        raw_ui = raw.get("ui", {})
        ui = {"expanded": bool(raw_ui.get("expanded", False))} if isinstance(raw_ui, dict) else {"expanded": False}
        data_to_write = {"version": 2, "ui": ui, "items": items}
    else:
        return {"ok": False, "error": "Invalid state payload"}

    atomic_write_json(STATE_PATH, data_to_write)
    cleanup_orphan_clips(items)
    return {"ok": True}


def cmd_inspect_stdin() -> dict:
    payload = json.loads(sys.stdin.read() or "{}")
    if not isinstance(payload, dict):
        return {"ok": False, "error": "Invalid inspect payload"}

    seen_paths = {
        norm_path_str(str(p))
        for p in (payload.get("existing_paths") or [])
        if p
    }
    seen_texts = {
        str(t).strip()
        for t in (payload.get("existing_texts") or [])
        if str(t).strip()
    }

    out = []
    duplicates = 0
    for raw_p in (payload.get("paths") or []):
        if not raw_p:
            continue
        np = norm_path_str(str(raw_p))
        if np in seen_paths:
            duplicates += 1
            continue
        seen_paths.add(np)
        out.append(make_file_item(np))

    text = str(payload.get("text") or "").strip()
    if text and not out and duplicates == 0:
        if text in seen_texts:
            duplicates += 1
        else:
            seen_texts.add(text)
            out.append(make_text_item(text))

    return {"ok": True, "items": out, "duplicates": duplicates}


def cmd_add_clipboard() -> dict:
    res = subprocess.run(["wl-paste", "--list-types"], capture_output=True, text=True, timeout=2, check=False)
    types = set(res.stdout.splitlines()) if res.returncode == 0 else set()

    if "x-kde-passwordManagerHint" in types:
        return {"ok": False, "error": "Буфер помечен как пароль — пропущено"}

    if "text/uri-list" in types:
        r = subprocess.run(["wl-paste", "--type", "text/uri-list"], capture_output=True, text=True, timeout=2, check=False)
        items = []
        seen: set[str] = set()
        duplicates = 0
        for line in r.stdout.splitlines():
            line = line.strip()
            if not line or line.startswith("#"):
                continue
            if line.startswith("file://"):
                path = norm_path_str(urllib.parse.unquote(urllib.parse.urlparse(line).path))
                if path in seen:
                    duplicates += 1
                    continue
                seen.add(path)
                items.append(make_file_item(path))
        if items:
            return {"ok": True, "items": items, "duplicates": duplicates}

    if "image/png" in types:
        r = subprocess.run(["wl-paste", "--type", "image/png"], capture_output=True, timeout=4, check=False)
        if r.returncode == 0 and r.stdout:
            CACHE_DIR.mkdir(parents=True, exist_ok=True)
            target = CACHE_DIR / f"clip_{int(time.time() * 1000)}.png"
            fd, tmp = tempfile.mkstemp(prefix=".clip_", suffix=".png", dir=str(CACHE_DIR))
            try:
                os.chmod(tmp, 0o600)
                with os.fdopen(fd, "wb") as f:
                    f.write(r.stdout)
                    f.flush()
                    os.fsync(f.fileno())
                os.replace(tmp, target)
            except Exception:
                try:
                    os.unlink(tmp)
                except OSError:
                    pass
                raise
            return {"ok": True, "items": [make_file_item(str(target))], "duplicates": 0}

    r = subprocess.run(["wl-paste", "--no-newline"], capture_output=True, text=True, timeout=2, check=False)
    text = (r.stdout or "").strip()
    if not text:
        return {"ok": False, "error": "Буфер пуст"}
    return {"ok": True, "items": [make_text_item(text)], "duplicates": 0}


def cmd_copy_uris_stdin() -> dict:
    paths = json.loads(sys.stdin.read() or "[]")
    if not isinstance(paths, list):
        return {"ok": False, "error": "Invalid paths list"}
    uris = []
    for p in paths:
        rp = Path(norm_path_str(str(p)))
        if rp.exists():
            uris.append(path_to_uri(rp))
    if not uris:
        return {"ok": False, "error": "Нет доступных файлов"}
    if not run_wl_copy(["--type", "text/uri-list"], ("\r\n".join(uris) + "\r\n").encode("utf-8")):
        return {"ok": False, "error": "wl-copy завершился с ошибкой"}
    return {"ok": True, "count": len(uris)}


def cmd_copy_text_stdin() -> dict:
    data = sys.stdin.read()
    if not data:
        return {"ok": False, "error": "Нечего копировать"}
    if not run_wl_copy([], data.encode("utf-8")):
        return {"ok": False, "error": "wl-copy завершился с ошибкой"}
    return {"ok": True}


def cmd_pack_zip_stdin() -> dict:
    paths = json.loads(sys.stdin.read() or "[]")
    if not isinstance(paths, list):
        return {"ok": False, "error": "Invalid paths list"}
    valid = []
    for raw_p in paths:
        if not raw_p:
            continue
        rp = Path(norm_path_str(str(raw_p)))
        if rp.exists():
            valid.append(rp)
    if not valid:
        return {"ok": False, "error": "Нечего упаковывать"}

    out_dir = Path.home() / "Downloads"
    out_dir.mkdir(parents=True, exist_ok=True)
    out_zip = out_dir / f"dropshelf_{time.strftime('%Y%m%d_%H%M%S')}.zip"
    if out_zip.exists():
        out_zip = out_dir / f"dropshelf_{time.strftime('%Y%m%d_%H%M%S')}_{os.urandom(2).hex()}.zip"

    fd, tmp_name = tempfile.mkstemp(prefix=".dropshelf_", suffix=".zip.tmp", dir=str(out_dir))
    os.close(fd)
    used: set[str] = set()
    try:
        with zipfile.ZipFile(tmp_name, "w", compression=zipfile.ZIP_DEFLATED) as zf:
            for p in valid:
                if p.is_symlink():
                    continue
                if p.is_file():
                    zf.write(p, arcname=unique_arcname(p.name, used))
                elif p.is_dir():
                    for child in p.rglob("*"):
                        if child.is_file() and not child.is_symlink():
                            rel = str(child.relative_to(p.parent))
                            zf.write(child, arcname=unique_arcname(rel, used))
        os.replace(tmp_name, out_zip)
    except Exception:
        try:
            os.unlink(tmp_name)
        except OSError:
            pass
        raise
    return {"ok": True, "path": str(out_zip)}


def cmd_open_item_stdin() -> dict:
    payload = json.loads(sys.stdin.read() or "{}")
    if not isinstance(payload, dict):
        return {"ok": False, "error": "Invalid payload"}

    raw_path = str(payload.get("path") or "").strip()
    raw_url = str(payload.get("url") or "").strip()
    target = ""

    if raw_path:
        p = Path(norm_path_str(raw_path))
        if not p.exists():
            return {"ok": False, "error": "Файл не найден"}
        target = str(p)
    elif raw_url:
        parsed = urllib.parse.urlparse(raw_url)
        if parsed.scheme not in ("http", "https") or not parsed.netloc:
            return {"ok": False, "error": "Разрешены только ссылки http:// и https://"}
        target = raw_url
    else:
        return {"ok": False, "error": "Нечего открывать"}

    res = subprocess.run(
        ["xdg-open", target],
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
        close_fds=True,
        start_new_session=True,
        timeout=3,
        check=False,
    )
    if res.returncode != 0:
        return {"ok": False, "error": f"xdg-open вернул код {res.returncode}"}
    return {"ok": True}


def main() -> int:
    cmd = sys.argv[1] if len(sys.argv) > 1 else "load"
    handlers = {
        "load": cmd_load,
        "save-stdin": cmd_save_stdin,
        "inspect-stdin": cmd_inspect_stdin,
        "add-clipboard": cmd_add_clipboard,
        "copy-uris-stdin": cmd_copy_uris_stdin,
        "copy-text-stdin": cmd_copy_text_stdin,
        "pack-zip-stdin": cmd_pack_zip_stdin,
        "open-item-stdin": cmd_open_item_stdin,
    }
    fn = handlers.get(cmd)
    if not fn:
        print(json.dumps({"ok": False, "error": f"Unknown cmd: {cmd}"}, ensure_ascii=False))
        return 1
    try:
        print(json.dumps(fn(), ensure_ascii=False))
        return 0
    except Exception as e:
        print(json.dumps({"ok": False, "error": str(e)}, ensure_ascii=False))
        return 1


if __name__ == "__main__":
    sys.exit(main())
