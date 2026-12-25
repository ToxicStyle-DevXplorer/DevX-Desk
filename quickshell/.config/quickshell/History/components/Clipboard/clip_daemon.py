#!/usr/bin/env python3
import hashlib
import json
import os
import re
import struct
import subprocess
import sys
import time
from datetime import datetime
from pathlib import Path

BASE_DIR = Path.home() / ".local/share/quickshell/clipboard"
IMG_DIR = BASE_DIR / "images"
HIST_FILE = BASE_DIR / "history.json"
MAX_ITEMS = 200
MAX_TEXT_CHARS = 262144      # 256 KB лимит на один текстовый элемент (защита RAM/QML)
MAX_IMAGE_BYTES = 16777216   # 16 MB лимит на PNG в истории


def ensure_dirs():
    IMG_DIR.mkdir(parents=True, exist_ok=True)
    if not HIST_FILE.exists():
        HIST_FILE.write_text("[]", encoding="utf-8")


def load_history():
    ensure_dirs()
    try:
        data = json.loads(HIST_FILE.read_text(encoding="utf-8"))
        return data if isinstance(data, list) else []
    except Exception:
        return []


def save_history(items):
    ensure_dirs()
    trimmed = []
    unpinned_count = 0
    for it in items:
        if it.get("pinned"):
            trimmed.append(it)
        else:
            if unpinned_count < MAX_ITEMS:
                trimmed.append(it)
                unpinned_count += 1
            else:
                p = it.get("imagePath", "")
                if p and Path(p).exists():
                    try:
                        Path(p).unlink()
                    except Exception:
                        pass
    tmp = HIST_FILE.with_suffix(".tmp")
    tmp.write_text(json.dumps(trimmed, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
    tmp.replace(HIST_FILE)


def detect_text_subtype(text):
    s = text.strip()
    if re.match(r"^https?://\S+$", s):
        return "url"
    code_markers = ["def ", "function ", "import ", "const ", "let ", "var ", "#include", "class ", "=>", "sudo ", "pacman ", "systemctl ", "\\int", "\\frac", "\\sum", "{", "};"]
    if "\n" in s and any(m in s for m in code_markers):
        return "code"
    if any(s.startswith(p) for p in ["$", "git ", "cd ", "python", "bash ", "yay ", "paru "]):
        return "code"
    return "txt"


def png_dimensions(data):
    if len(data) >= 24 and data[:8] == b"\x89PNG\r\n\x1a\n":
        w, h = struct.unpack(">II", data[16:24])
        return int(w), int(h)
    return 0, 0


def ingest_text(raw_text):
    if not raw_text or not raw_text.strip():
        return
    if len(raw_text) > MAX_TEXT_CHARS:
        raw_text = raw_text[:MAX_TEXT_CHARS]
    h = hashlib.sha256(raw_text.encode("utf-8", errors="ignore")).hexdigest()
    now_str = datetime.now().strftime("%H:%M")
    items = load_history()
    existing = None
    rest = []
    for it in items:
        if it.get("hash") == h and existing is None:
            existing = it
        else:
            rest.append(it)
    if existing:
        existing["timestamp"] = now_str
        save_history([existing] + rest)
        return
    new_item = {
        "id": str(int(time.time() * 1000)),
        "hash": h,
        "type": "text",
        "subtype": detect_text_subtype(raw_text),
        "content": raw_text,
        "imagePath": "",
        "width": 0,
        "height": 0,
        "format": "TEXT",
        "timestamp": now_str,
        "pinned": False,
        "ocrText": "",
        "ocrLatex": ""
    }
    save_history([new_item] + rest)


def ingest_image_bytes(data):
    if not data or len(data) < 32 or len(data) > MAX_IMAGE_BYTES:
        return
    h = hashlib.sha256(data).hexdigest()
    now_str = datetime.now().strftime("%H:%M")
    items = load_history()
    existing = None
    rest = []
    for it in items:
        if it.get("hash") == h and existing is None:
            existing = it
        else:
            rest.append(it)
    if existing:
        existing["timestamp"] = now_str
        save_history([existing] + rest)
        return
    item_id = str(int(time.time() * 1000))
    img_path = IMG_DIR / f"{item_id}.png"
    img_path.write_bytes(data)
    w, h_px = png_dimensions(data)
    new_item = {
        "id": item_id,
        "hash": h,
        "type": "image",
        "subtype": "png",
        "content": f"Screenshot {w}x{h_px}" if w > 0 else "Clipboard Image",
        "imagePath": str(img_path),
        "width": w,
        "height": h_px,
        "format": "PNG",
        "timestamp": now_str,
        "pinned": False,
        "ocrText": "",
        "ocrLatex": ""
    }
    save_history([new_item] + rest)


def save_ocr_entry(mode, text, source_id):
    clean = (text or "").strip()
    if not clean:
        return
    items = load_history()
    src_img = ""
    for it in items:
        if it.get("id") == source_id:
            src_img = it.get("imagePath", "")
            if mode == "latex":
                it["ocrLatex"] = clean
            else:
                it["ocrText"] = clean
            break
    h = hashlib.sha256(f"ocr:{mode}:{clean}".encode("utf-8")).hexdigest()
    now_str = datetime.now().strftime("%H:%M")
    filtered = [it for it in items if it.get("hash") != h]
    ocr_item = {
        "id": str(int(time.time() * 1000)),
        "hash": h,
        "type": "ocr",
        "subtype": "ocr_latex" if mode == "latex" else "ocr_text",
        "content": clean,
        "imagePath": src_img,
        "width": 0,
        "height": 0,
        "format": "LATEX" if mode == "latex" else "OCR",
        "timestamp": now_str,
        "pinned": False,
        "ocrText": clean if mode != "latex" else "",
        "ocrLatex": clean if mode == "latex" else ""
    }
    save_history([ocr_item] + filtered)


def toggle_pin(item_id):
    items = load_history()
    for it in items:
        if it.get("id") == item_id:
            it["pinned"] = not bool(it.get("pinned"))
            break
    save_history(items)


def delete_item(item_id):
    items = load_history()
    rest = []
    for it in items:
        if it.get("id") == item_id:
            p = it.get("imagePath", "")
            if p and Path(p).exists() and it.get("type") == "image":
                try:
                    Path(p).unlink()
                except Exception:
                    pass
        else:
            rest.append(it)
    save_history(rest)


def clear_unpinned():
    items = load_history()
    kept = []
    for it in items:
        if it.get("pinned"):
            kept.append(it)
        else:
            p = it.get("imagePath", "")
            if p and Path(p).exists() and it.get("type") == "image":
                try:
                    Path(p).unlink()
                except Exception:
                    pass
    save_history(kept)


def capture_now():
    try:
        types = subprocess.check_output(["wl-paste", "--list-types"], stderr=subprocess.DEVNULL, timeout=1.5).decode("utf-8", errors="ignore").splitlines()
    except Exception:
        types = []
    if "image/png" in types:
        try:
            data = subprocess.check_output(["wl-paste", "--type", "image/png"], stderr=subprocess.DEVNULL, timeout=2.0)
            ingest_image_bytes(data)
            return
        except Exception:
            pass
    try:
        txt = subprocess.check_output(["wl-paste", "--no-newline"], stderr=subprocess.DEVNULL, timeout=1.5).decode("utf-8", errors="ignore")
        if txt.strip():
            ingest_text(txt)
    except Exception:
        pass


def watch_loop():
    ensure_dirs()
    capture_now()
    script_path = str(Path(__file__).resolve())
    p_txt = subprocess.Popen(["wl-paste", "--type", "text", "--watch", sys.executable, script_path, "--ingest-text"])
    p_img = subprocess.Popen(["wl-paste", "--type", "image/png", "--watch", sys.executable, script_path, "--ingest-image"])
    try:
        p_txt.wait()
        p_img.wait()
    except KeyboardInterrupt:
        p_txt.terminate()
        p_img.terminate()


if __name__ == "__main__":
    arg = sys.argv[1] if len(sys.argv) > 1 else ""
    if arg == "--watch":
        watch_loop()
    elif arg == "--capture-now":
        capture_now()
    elif arg == "--ingest-text":
        ingest_text(sys.stdin.read())
    elif arg == "--ingest-image":
        ingest_image_bytes(sys.stdin.buffer.read())
    elif arg == "--save-ocr" and len(sys.argv) >= 5:
        save_ocr_entry(sys.argv[2], sys.argv[3], sys.argv[4])
    elif arg == "--pin" and len(sys.argv) >= 3:
        toggle_pin(sys.argv[2])
    elif arg == "--delete" and len(sys.argv) >= 3:
        delete_item(sys.argv[2])
    elif arg == "--clear":
        clear_unpinned()
