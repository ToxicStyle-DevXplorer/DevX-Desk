#!/usr/bin/env python3
"""
DevX Studio Suite — ArchiveStudio Backend.
Reuses archive_safety.py for ALL path traversal & symlink validation.
Supports:
  --list-stdin <archive>                        (JSON line: {"password"})
  --extract-stdin <archive> <dest_dir>          (JSON line: {"mode","entries","password"})
  --extract-temp-stdin <archive> <inner_path>   (JSON line: {"password"})
  --update-entry-stdin <archive> <inner_path> <local_file> (JSON line: {"password"})
  --pack-stdin <output_path>                    (JSON line: {"files","format","level","password"})
  --list <archive> [password]
  --extract <archive> <dest_dir> <options_json>
  --extract-temp <archive> <inner_path> [password]
  --update-entry <archive> <inner_path> <local_file> [password]
  --save-copy <local_file> <archive> <inner_path>
  --pack <output_path> <options_json>  (emits streaming JSON progress lines)
"""
import hashlib
import json
import os
import posixpath
import shutil
import subprocess
import sys
import tarfile
import tempfile
import zipfile

from archive_safety import (
    _is_password_error_text,
    extract_archive_safe,
    is_safe_relpath,
    is_updatable_archive,
    normalize_member_name,
    strip_archive_stem,
    unique_dest_dir,
)


TMP_EDIT_ROOT = os.path.expanduser("~/.cache/devx-studio/archive-tmp")


def _is_zip_encrypted(archive_path: str) -> bool:
    try:
        with zipfile.ZipFile(archive_path, "r") as zf:
            return any(bool(info.flag_bits & 0x1) for info in zf.infolist())
    except Exception:
        return False


def _fmt_entries_result(archive_path: str, fmt: str, entries: list[dict], encrypted: bool = False) -> dict:
    total_files = sum(1 for e in entries if not e["isDir"])
    total_size = sum(int(e["size"]) for e in entries if not e["isDir"])
    packed_size = sum(int(e["packedSize"]) for e in entries if not e["isDir"])
    arch_size = os.path.getsize(archive_path) if os.path.isfile(archive_path) else 0
    if packed_size <= 0 and arch_size > 0:
        packed_size = arch_size
    ratio_pct = 0
    if total_size > 0:
        ratio_pct = max(0, min(99, round((1.0 - (packed_size / total_size)) * 100)))
    return {
        "ok": True,
        "path": os.path.abspath(archive_path),
        "format": fmt,
        "updatable": is_updatable_archive(archive_path) and not (fmt == "ZIP" and encrypted),
        "archiveSize": arch_size,
        "totalFiles": total_files,
        "totalSize": total_size,
        "packedSize": packed_size,
        "ratioPct": ratio_pct,
        "encrypted": encrypted,
        "needsPassword": False,
        "entries": entries,
    }


def _make_entry(raw_path: str, is_dir: bool, size: int, packed: int, mtime: str = "", encrypted: bool = False) -> dict:
    norm = normalize_member_name(raw_path).rstrip("/")
    parent = posixpath.dirname(norm) if "/" in norm else ""
    name = posixpath.basename(norm) if norm else raw_path
    return {
        "path": norm,
        "name": name,
        "dir": parent,
        "isDir": bool(is_dir),
        "size": max(0, int(size)),
        "packedSize": max(0, int(packed)),
        "mtime": mtime,
        "encrypted": bool(encrypted),
    }


def cmd_list(archive_path: str, password: str = "") -> dict:
    if not archive_path or not os.path.isfile(archive_path):
        return {"ok": False, "error": "Архив не найден"}
    low = os.path.basename(archive_path).lower()

    try:
        # 1. ZIP
        if low.endswith(".zip"):
            entries = []
            any_enc = False
            with zipfile.ZipFile(archive_path, "r") as zf:
                for info in zf.infolist():
                    is_enc = bool(info.flag_bits & 0x1)
                    if is_enc:
                        any_enc = True
                    dt = info.date_time
                    mtime = f"{dt[0]:04d}-{dt[1]:02d}-{dt[2]:02d} {dt[3]:02d}:{dt[4]:02d}" if dt else ""
                    p = normalize_member_name(info.filename)
                    if not p or p == "/":
                        continue
                    entries.append(_make_entry(p, info.is_dir(), info.file_size, info.compress_size, mtime, is_enc))
            return _fmt_entries_result(archive_path, "ZIP", entries, any_enc)

        # 2. Standard TAR
        if any(low.endswith(e) for e in (".tar", ".tar.gz", ".tgz", ".tar.bz2", ".tbz2", ".tar.xz", ".txz")):
            entries = []
            fmt = "TAR.GZ" if low.endswith((".tar.gz", ".tgz")) else ("TAR.XZ" if low.endswith((".tar.xz", ".txz")) else ("TAR.BZ2" if low.endswith((".tar.bz2", ".tbz2")) else "TAR"))
            with tarfile.open(archive_path, "r:*") as tf:
                for m in tf.getmembers():
                    p = normalize_member_name(m.name)
                    if not p or p == ".":
                        continue
                    entries.append(_make_entry(p, m.isdir(), m.size, 0, "", False))
            return _fmt_entries_result(archive_path, fmt, entries, False)

        # 3. TAR.ZST
        if low.endswith(".tar.zst") or low.endswith(".tzst"):
            res = subprocess.run(["tar", "--force-local", "--zstd", "-tvf", archive_path], capture_output=True, text=True, timeout=30)
            if res.returncode != 0:
                return {"ok": False, "error": res.stderr.strip() or "Не удалось прочитать tar.zst"}
            entries = []
            for ln in res.stdout.splitlines():
                parts = ln.split(None, 5)
                if len(parts) < 6:
                    continue
                perms, _owner, sz_s, d_s, t_s, rest = parts
                if " -> " in rest and perms.startswith("l"):
                    rest = rest.split(" -> ", 1)[0]
                is_dir = perms.startswith("d") or rest.endswith("/")
                try:
                    sz = int(sz_s)
                except ValueError:
                    sz = 0
                p = normalize_member_name(rest)
                if not p or p == ".":
                    continue
                entries.append(_make_entry(p, is_dir, sz, 0, f"{d_s} {t_s}", False))
            return _fmt_entries_result(archive_path, "TAR.ZST", entries, False)

        # 4. 7Z or RAR via 7z
        if (low.endswith(".7z") or low.endswith(".rar")) and shutil.which("7z"):
            cmd = ["7z", "l", "-slt", "-ba"]
            if not password:
                cmd.append("-p-")
            cmd.extend(["--", archive_path])
            res = subprocess.run(
                cmd,
                input=(f"{password}\n" if password else None),
                capture_output=True, text=True, timeout=30,
            )
            if res.returncode != 0:
                err = (res.stderr + "\n" + res.stdout).strip()
                if _is_password_error_text(err):
                    return {"ok": False, "needsPassword": True, "error": "Заголовок архива зашифрован — введите пароль"}
                return {"ok": False, "error": err[:240] or "Ошибка 7z"}
            entries = []
            cur = {}
            any_enc = False

            def flush_cur():
                nonlocal any_enc
                p = cur.get("Path", "")
                if not p:
                    return
                is_dir = cur.get("Folder") == "+" or cur.get("Attributes", "").startswith("D")
                enc = cur.get("Encrypted") == "+"
                if enc:
                    any_enc = True
                try:
                    sz = int(cur.get("Size", "0") or "0")
                except ValueError:
                    sz = 0
                try:
                    pk = int(cur.get("Packed Size", "0") or "0")
                except ValueError:
                    pk = 0
                entries.append(_make_entry(p, is_dir, sz, pk, cur.get("Modified", "")[:16], enc))

            for ln in res.stdout.splitlines():
                if not ln.strip():
                    flush_cur()
                    cur = {}
                elif " = " in ln:
                    k, v = ln.split(" = ", 1)
                    cur[k.strip()] = v.strip()
            flush_cur()
            fmt = "7Z" if low.endswith(".7z") else "RAR"
            return _fmt_entries_result(archive_path, fmt, entries, any_enc)

        # 5. RAR fallback via unrar
        if low.endswith(".rar") and shutil.which("unrar"):
            if password:
                return {"ok": False, "error": "Для зашифрованных RAR установите 7zip (7z), чтобы пароль не передавался через аргументы процесса"}
            cmd = ["unrar", "lb", "-p-", "--", archive_path]
            res = subprocess.run(cmd, capture_output=True, text=True, timeout=30)
            if res.returncode != 0:
                err = (res.stderr + "\n" + res.stdout).strip()
                if _is_password_error_text(err):
                    return {"ok": False, "needsPassword": True, "error": "Архив RAR зашифрован — введите пароль"}
                return {"ok": False, "error": err[:200]}
            entries = [_make_entry(ln.strip(), ln.strip().endswith("/"), 0, 0) for ln in res.stdout.splitlines() if ln.strip()]
            return _fmt_entries_result(archive_path, "RAR", entries, False)

        return {"ok": False, "error": "Формат архива не поддерживается или нет нужной утилиты"}
    except Exception as exc:
        return {"ok": False, "error": str(exc)}


def cmd_extract(archive_path: str, dest_dir: str, opts: dict) -> dict:
    mode = str(opts.get("mode", "new_folder"))
    selected = opts.get("entries") or None
    password = str(opts.get("password", "") or "") or None

    parent_dir = os.path.dirname(os.path.abspath(archive_path))
    if mode == "here":
        target_dest = parent_dir
        create_dest = False
    elif mode == "custom" and dest_dir:
        target_dest = os.path.abspath(os.path.expanduser(dest_dir))
        create_dest = True
    else:
        stem = strip_archive_stem(os.path.basename(archive_path))
        target_dest = unique_dest_dir(parent_dir, stem)
        create_dest = True

    return extract_archive_safe(archive_path, target_dest, selected=selected, password=password, create_dest=create_dest)


def cmd_extract_temp(archive_path: str, inner_path: str, password: str = "") -> dict:
    if not archive_path or not os.path.isfile(archive_path):
        return {"ok": False, "error": "Архив не найден"}
    norm_inner = normalize_member_name(inner_path)
    key = hashlib.sha256(f"{os.path.abspath(archive_path)}::{norm_inner}".encode("utf-8")).hexdigest()[:16]
    dest = os.path.join(TMP_EDIT_ROOT, key)
    if os.path.isdir(dest):
        shutil.rmtree(dest, ignore_errors=True)
    os.makedirs(dest, exist_ok=True)
    if not is_safe_relpath(os.path.realpath(dest), norm_inner):
        return {"ok": False, "error": f"Заблокирован небезопасный путь: {inner_path}"}

    res = extract_archive_safe(archive_path, dest, selected=[norm_inner], password=(password or None), create_dest=False)
    if not res.get("ok"):
        return res

    extracted = os.path.realpath(os.path.join(dest, norm_inner))
    if not os.path.isfile(extracted):
        return {"ok": False, "error": "Файл не найден после извлечения"}
    return {
        "ok": True,
        "tempPath": extracted,
        "archivePath": os.path.abspath(archive_path),
        "innerPath": norm_inner,
        "updatable": is_updatable_archive(archive_path) and not (archive_path.lower().endswith(".zip") and _is_zip_encrypted(archive_path)),
    }


def cmd_update_entry(archive_path: str, inner_path: str, local_file: str, password: str = "") -> dict:
    if not os.path.isfile(archive_path) or not os.path.isfile(local_file):
        return {"ok": False, "error": "Архив или временный файл не найден"}
    low = os.path.basename(archive_path).lower()
    norm_inner = normalize_member_name(inner_path)

    if low.endswith(".zip"):
        abs_arch = os.path.abspath(archive_path)
        if _is_zip_encrypted(abs_arch):
            return {"ok": False, "error": "Обновление зашифрованных ZIP не поддерживается (во избежание снятия шифрования) — сохраните копию рядом"}
        parent = os.path.dirname(abs_arch) or "."
        fd, tmp_zip = tempfile.mkstemp(dir=parent, prefix=".devx_zipupd_", suffix=".zip")
        os.close(fd)
        try:
            with zipfile.ZipFile(abs_arch, "r") as zin, zipfile.ZipFile(tmp_zip, "w") as zout:
                replaced = False
                for info in zin.infolist():
                    if normalize_member_name(info.filename) == norm_inner:
                        with open(local_file, "rb") as fh:
                            zout.writestr(info, fh.read(), compress_type=info.compress_type)
                        replaced = True
                    else:
                        raw = zin.read(info.filename, pwd=(password.encode("utf-8") if password else None))
                        zout.writestr(info, raw, compress_type=info.compress_type)
                if not replaced:
                    zout.write(local_file, arcname=norm_inner, compress_type=zipfile.ZIP_DEFLATED)
            os.replace(tmp_zip, abs_arch)
            return {"ok": True, "message": f"Обновлено внутри {os.path.basename(abs_arch)}: {norm_inner}"}
        except Exception as exc:
            try:
                os.unlink(tmp_zip)
            except OSError:
                pass
            return {"ok": False, "error": str(exc)}

    if low.endswith(".7z") and shutil.which("7z"):
        with tempfile.TemporaryDirectory(prefix="devx_7zupd_") as stage:
            if not is_safe_relpath(os.path.realpath(stage), norm_inner):
                return {"ok": False, "error": "Небезопасный внутренний путь"}
            staged_target = os.path.join(stage, norm_inner)
            os.makedirs(os.path.dirname(staged_target), exist_ok=True)
            shutil.copy2(local_file, staged_target)
            cmd = ["7z", "u", "-y"]
            if password:
                cmd.append("-p")
                stdin_data = f"{password}\n{password}\n{password}\n"
            else:
                cmd.append("-p-")
                stdin_data = None
            cmd.extend(["--", os.path.abspath(archive_path), norm_inner])
            res = subprocess.run(cmd, cwd=stage, input=stdin_data, capture_output=True, text=True, timeout=60)
            if res.returncode != 0:
                return {"ok": False, "error": (res.stderr or res.stdout).strip()[:200]}
            return {"ok": True, "message": f"Обновлено внутри {os.path.basename(archive_path)}: {norm_inner}"}

    return {"ok": False, "error": "Этот формат архива доступен только для чтения — сохраните копию рядом"}


def cmd_save_copy(local_file: str, archive_path: str, inner_path: str) -> dict:
    if not os.path.isfile(local_file):
        return {"ok": False, "error": "Исходный файл не найден"}
    parent = os.path.dirname(os.path.abspath(archive_path))
    base_name = os.path.basename(inner_path) or os.path.basename(local_file)
    dest = os.path.join(parent, base_name)
    if os.path.exists(dest):
        stem, ext = os.path.splitext(base_name)
        i = 2
        while os.path.exists(os.path.join(parent, f"{stem}_copy{i}{ext}")):
            i += 1
        dest = os.path.join(parent, f"{stem}_copy{i}{ext}")
    shutil.copy2(local_file, dest)
    return {"ok": True, "path": dest, "message": f"Сохранена копия: {os.path.basename(dest)}"}


def _collect_pack_items(file_paths: list[str]) -> list[tuple[str, str]]:
    """Returns list of (abs_src_path, arcname)."""
    items = []
    for raw in file_paths:
        src = os.path.abspath(os.path.expanduser(raw))
        if not os.path.exists(src):
            continue
        base = os.path.basename(src.rstrip(os.sep))
        if os.path.isfile(src):
            items.append((src, base))
        elif os.path.isdir(src):
            for root_dir, _dirs, files in os.walk(src):
                for fn in files:
                    full = os.path.join(root_dir, fn)
                    rel = os.path.relpath(full, os.path.dirname(src))
                    items.append((full, rel.replace(os.sep, "/")))
    return items


def _emit(obj: dict) -> None:
    print(json.dumps(obj, ensure_ascii=False), flush=True)


def cmd_pack(output_path: str, opts: dict) -> None:
    files = opts.get("files") or []
    fmt = str(opts.get("format", "zip")).lower()
    level = max(0, min(9, int(opts.get("level", 6))))
    password = str(opts.get("password", "") or "")

    if not files:
        _emit({"type": "done", "ok": False, "error": "Не выбраны файлы для упаковки"})
        return

    out_abs = os.path.abspath(os.path.expanduser(output_path))
    os.makedirs(os.path.dirname(out_abs) or ".", exist_ok=True)
    items = _collect_pack_items(files)
    if not items:
        _emit({"type": "done", "ok": False, "error": "Указанные файлы не найдены"})
        return

    total = len(items)
    try:
        if fmt == "zip" and not password:
            comp = zipfile.ZIP_STORED if level == 0 else zipfile.ZIP_DEFLATED
            with zipfile.ZipFile(out_abs, "w", compression=comp, compresslevel=(level if level > 0 else None)) as zf:
                for i, (src, arc) in enumerate(items, 1):
                    zf.write(src, arcname=arc)
                    if i == total or i % max(1, total // 20) == 0:
                        _emit({"type": "progress", "pct": round(i * 100 / total), "file": arc})
            _emit({"type": "done", "ok": True, "path": out_abs, "size": os.path.getsize(out_abs), "count": total})
            return

        if fmt in ("tar.gz", "tar.xz"):
            mode = "w:gz" if fmt == "tar.gz" else "w:xz"
            kw = {"compresslevel": level} if fmt == "tar.gz" else {"preset": level}
            with tarfile.open(out_abs, mode, **kw) as tf:
                for i, (src, arc) in enumerate(items, 1):
                    tf.add(src, arcname=arc, recursive=False)
                    if i == total or i % max(1, total // 20) == 0:
                        _emit({"type": "progress", "pct": round(i * 100 / total), "file": arc})
            _emit({"type": "done", "ok": True, "path": out_abs, "size": os.path.getsize(out_abs), "count": total})
            return

        if fmt == "tar.zst":
            _emit({"type": "progress", "pct": 15, "file": "tar --zstd"})
            cmd = ["tar", "--force-local", "--zstd", "-cf", out_abs]
            valid_roots = 0
            for raw in files:
                src = os.path.abspath(os.path.expanduser(raw))
                if not os.path.exists(src):
                    continue
                src_clean = src.rstrip(os.sep) or os.sep
                cmd.extend(["-C", os.path.dirname(src_clean) or os.sep, f"--add-file={os.path.basename(src_clean)}"])
                valid_roots += 1
            if valid_roots == 0:
                _emit({"type": "done", "ok": False, "error": "Указанные файлы не найдены"})
                return
            res = subprocess.run(cmd, capture_output=True, text=True, timeout=180)
            if res.returncode != 0:
                _emit({"type": "done", "ok": False, "error": res.stderr.strip() or "Ошибка tar --zstd"})
                return
            _emit({"type": "progress", "pct": 100, "file": os.path.basename(out_abs)})
            _emit({"type": "done", "ok": True, "path": out_abs, "size": os.path.getsize(out_abs), "count": total})
            return

        if fmt == "7z" or (fmt == "zip" and password):
            if not shutil.which("7z"):
                _emit({"type": "done", "ok": False, "error": "Для 7z/шифрованного ZIP нужен пакет 7zip (7z)"})
                return
            _emit({"type": "progress", "pct": 20, "file": "7z"})
            t_flag = "-tzip" if fmt == "zip" else "-t7z"
            cmd = ["7z", "a", t_flag, f"-mx={level}", "-y"]
            stdin_data = None
            if password:
                cmd.append("-p")
                if fmt == "7z":
                    cmd.append("-mhe=on")
                stdin_data = f"{password}\n{password}\n"
            cmd.extend(["--", out_abs])
            cmd.extend(os.path.abspath(os.path.expanduser(f)) for f in files if os.path.exists(os.path.expanduser(f)))
            res = subprocess.run(cmd, input=stdin_data, capture_output=True, text=True, timeout=180)
            if res.returncode != 0:
                _emit({"type": "done", "ok": False, "error": (res.stderr or res.stdout).strip()[:240]})
                return
            _emit({"type": "progress", "pct": 100, "file": os.path.basename(out_abs)})
            _emit({"type": "done", "ok": True, "path": out_abs, "size": os.path.getsize(out_abs), "count": total})
            return

        _emit({"type": "done", "ok": False, "error": f"Неподдерживаемый формат упаковки: {fmt}"})
    except Exception as exc:
        _emit({"type": "done", "ok": False, "error": str(exc)})


def _read_stdin_json() -> dict:
    try:
        line = sys.stdin.readline()
        data = json.loads(line) if line.strip() else {}
        return data if isinstance(data, dict) else {}
    except Exception:
        return {}


def main() -> None:
    if len(sys.argv) < 3:
        print(json.dumps({"ok": False, "error": "usage"}))
        return
    cmd = sys.argv[1]
    if cmd == "--list-stdin":
        opts = _read_stdin_json()
        print(json.dumps(cmd_list(sys.argv[2], str(opts.get("password", "") or "")), ensure_ascii=False))
    elif cmd == "--extract-stdin":
        dest = sys.argv[3] if len(sys.argv) > 3 else ""
        opts = _read_stdin_json()
        print(json.dumps(cmd_extract(sys.argv[2], dest, opts), ensure_ascii=False))
    elif cmd == "--extract-temp-stdin":
        inner = sys.argv[3] if len(sys.argv) > 3 else ""
        opts = _read_stdin_json()
        print(json.dumps(cmd_extract_temp(sys.argv[2], inner, str(opts.get("password", "") or "")), ensure_ascii=False))
    elif cmd == "--update-entry-stdin":
        inner = sys.argv[3] if len(sys.argv) > 3 else ""
        local_f = sys.argv[4] if len(sys.argv) > 4 else ""
        opts = _read_stdin_json()
        print(json.dumps(cmd_update_entry(sys.argv[2], inner, local_f, str(opts.get("password", "") or "")), ensure_ascii=False))
    elif cmd == "--pack-stdin":
        opts = _read_stdin_json()
        cmd_pack(sys.argv[2], opts)
    elif cmd == "--list":
        pwd = sys.argv[3] if len(sys.argv) > 3 else ""
        print(json.dumps(cmd_list(sys.argv[2], pwd), ensure_ascii=False))
    elif cmd == "--extract":
        dest = sys.argv[3] if len(sys.argv) > 3 else ""
        opts = json.loads(sys.argv[4]) if len(sys.argv) > 4 else {}
        print(json.dumps(cmd_extract(sys.argv[2], dest, opts), ensure_ascii=False))
    elif cmd == "--extract-temp":
        inner = sys.argv[3] if len(sys.argv) > 3 else ""
        pwd = sys.argv[4] if len(sys.argv) > 4 else ""
        print(json.dumps(cmd_extract_temp(sys.argv[2], inner, pwd), ensure_ascii=False))
    elif cmd == "--update-entry":
        inner = sys.argv[3] if len(sys.argv) > 3 else ""
        local_f = sys.argv[4] if len(sys.argv) > 4 else ""
        pwd = sys.argv[5] if len(sys.argv) > 5 else ""
        print(json.dumps(cmd_update_entry(sys.argv[2], inner, local_f, pwd), ensure_ascii=False))
    elif cmd == "--save-copy":
        arch = sys.argv[3] if len(sys.argv) > 3 else ""
        inner = sys.argv[4] if len(sys.argv) > 4 else ""
        print(json.dumps(cmd_save_copy(sys.argv[2], arch, inner), ensure_ascii=False))
    elif cmd == "--pack":
        opts = json.loads(sys.argv[3]) if len(sys.argv) > 3 else {}
        cmd_pack(sys.argv[2], opts)
    else:
        print(json.dumps({"ok": False, "error": f"unknown command: {cmd}"}))


if __name__ == "__main__":
    main()
