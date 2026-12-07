#!/usr/bin/env python3
import argparse
import json
import os
import stat
from pathlib import Path

EXT_CATEGORIES = {
    "image": {".png", ".jpg", ".jpeg", ".webp", ".gif", ".bmp", ".svg", ".ico", ".avif"},
    "video": {".mp4", ".mkv", ".webm", ".mov", ".avi", ".flv"},
    "audio": {".mp3", ".flac", ".ogg", ".wav", ".m4a", ".opus"},
    "archive": {".zip", ".tar", ".gz", ".xz", ".zst", ".7z", ".rar", ".bz2"},
    "code": {
        ".py", ".qml", ".js", ".ts", ".lua", ".sh", ".bash", ".zsh",
        ".c", ".cpp", ".h", ".rs", ".go", ".css", ".html", ".json",
        ".toml", ".yaml", ".yml", ".conf", ".ini", ".xml", ".md",
    },
    "pdf": {".pdf"},
    "text": {".txt", ".log", ".csv", ".env"},
}


def get_category(name: str, is_dir: bool) -> str:
    if is_dir:
        return "dir"
    ext = Path(name).suffix.lower()
    for cat, exts in EXT_CATEGORIES.items():
        if ext in exts:
            return cat
    return "file"


def format_size(size: int) -> str:
    for unit in ("B", "K", "M", "G", "T"):
        if size < 1024:
            return f"{size:.0f}{unit}" if unit == "B" else f"{size:.1f}{unit}"
        size /= 1024
    return f"{size:.1f}P"


def list_dir(target: str, show_hidden: bool, sort_by: str) -> dict:
    path = Path(os.path.expanduser(target)).resolve()
    if not path.exists() or not path.is_dir():
        return {"path": str(path), "parent": str(path.parent), "items": [], "error": "Directory not found"}

    items = []
    try:
        with os.scandir(path) as it:
            for entry in it:
                name = entry.name
                is_hidden = name.startswith(".")
                if not show_hidden and is_hidden:
                    continue

                try:
                    st = entry.stat(follow_symlinks=False)
                    is_symlink = stat.S_ISLNK(st.st_mode)
                    if is_symlink:
                        try:
                            target_st = entry.stat(follow_symlinks=True)
                            is_dir = stat.S_ISDIR(target_st.st_mode)
                            size = target_st.st_size
                            mtime = target_st.st_mtime
                        except OSError:
                            is_dir = False
                            size = 0
                            mtime = st.st_mtime
                    else:
                        is_dir = stat.S_ISDIR(st.st_mode)
                        size = st.st_size
                        mtime = st.st_mtime
                except OSError:
                    continue

                items.append({
                    "name": name,
                    "path": entry.path,
                    "isDir": is_dir,
                    "isSymlink": is_symlink,
                    "size": size,
                    "sizeText": "--" if is_dir else format_size(size),
                    "mtime": int(mtime),
                    "ext": Path(name).suffix.lower(),
                    "category": get_category(name, is_dir),
                    "hidden": is_hidden,
                })
    except PermissionError:
        return {"path": str(path), "parent": str(path.parent), "items": [], "error": "Permission denied"}

    if sort_by == "size":
        items.sort(key=lambda x: (not x["isDir"], -x["size"], x["name"].lower()))
    elif sort_by == "mtime":
        items.sort(key=lambda x: (not x["isDir"], -x["mtime"], x["name"].lower()))
    else:
        items.sort(key=lambda x: (not x["isDir"], x["name"].lower()))

    parent = str(path.parent) if path != path.parent else ""
    return {"path": str(path), "parent": parent, "items": items, "error": None}


def preview_file(target: str, max_bytes: int = 6144) -> dict:
    path = Path(os.path.expanduser(target))
    if not path.is_file():
        return {"ok": False, "binary": False, "content": "", "error": "Not a file"}

    try:
        with open(path, "rb") as f:
            chunk = f.read(max_bytes)
        if b"\x00" in chunk:
            return {"ok": True, "binary": True, "content": "[Binary file]", "error": None}
        text = chunk.decode("utf-8", errors="replace")
        truncated = path.stat().st_size > max_bytes
        return {"ok": True, "binary": False, "content": text, "truncated": truncated, "error": None}
    except OSError as e:
        return {"ok": False, "binary": False, "content": "", "error": str(e)}


import datetime
import shutil
import subprocess
import urllib.parse


def trash_item(target: str) -> dict:
    path = Path(os.path.expanduser(target))
    if not path.exists() and not path.is_symlink():
        return {"ok": False, "error": "Item not found"}

    # Пробуем системный gio trash
    if shutil.which("gio"):
        res = subprocess.run(["gio", "trash", str(path)], capture_output=True, text=True)
        if res.returncode == 0:
            return {"ok": True, "error": None}

    # Откат на стандартную корзину FreeDesktop (~/.local/share/Trash)
    trash_root = Path.home() / ".local" / "share" / "Trash"
    files_dir = trash_root / "files"
    info_dir = trash_root / "info"
    files_dir.mkdir(parents=True, exist_ok=True)
    info_dir.mkdir(parents=True, exist_ok=True)

    dest_name = path.name
    counter = 1
    while (files_dir / dest_name).exists() or (info_dir / f"{dest_name}.trashinfo").exists():
        counter += 1
        dest_name = f"{path.stem}.{counter}{path.suffix}"

    info_content = (
        "[Trash Info]\n"
        f"Path={urllib.parse.quote(str(path.resolve()))}\n"
        f"DeletionDate={datetime.datetime.now().strftime('%Y-%m-%dT%H:%M:%S')}\n"
    )
    (info_dir / f"{dest_name}.trashinfo").write_text(info_content, encoding="utf-8")
    shutil.move(str(path), str(files_dir / dest_name))
    return {"ok": True, "error": None}


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--list", metavar="PATH", help="List directory contents")
    parser.add_argument("--preview", metavar="PATH", help="Preview text file")
    parser.add_argument("--trash", metavar="PATH", help="Move item to trash")
    parser.add_argument("--hidden", action="store_true", help="Include dotfiles")
    parser.add_argument("--sort", choices=["name", "size", "mtime"], default="name")
    args = parser.parse_args()

    if args.trash:
        res = trash_item(args.trash)
        print(json.dumps(res))
        raise SystemExit(0 if res.get('ok') else 1)
    elif args.preview:
        print(json.dumps(preview_file(args.preview)))
    else:
        target = args.list or "~"
        print(json.dumps(list_dir(target, args.hidden, args.sort)))


if __name__ == "__main__":
    main()
