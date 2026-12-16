#!/usr/bin/env python3
import argparse
import datetime
import json
import os
import shutil
import struct
import subprocess
import sys
import zlib

FREEZE_IMG = "/tmp/devx-shot-freeze.png"
META_JSON = "/tmp/devx-shot-meta.json"


def notify(title, body, icon=None):
    if os.environ.get("DEVX_SHOT_NOTIFY", "1") == "0":
        return
    if not shutil.which("notify-send"):
        return
    cmd = ["notify-send", "-a", "DevX-Screenshot"]
    if icon and os.path.exists(icon):
        cmd += ["-i", icon]
    cmd += [title, body]
    subprocess.run(cmd, check=False)


def play_shutter_sound():
    if os.environ.get("DEVX_SHOT_SOUND", "0") != "1":
        return
    for snd in (
        "/usr/share/sounds/freedesktop/stereo/camera-shutter.oga",
        "/usr/share/sounds/freedesktop/stereo/screen-capture.oga",
    ):
        if os.path.exists(snd):
            for player in (["paplay", snd], ["pw-play", snd]):
                if shutil.which(player[0]):
                    subprocess.Popen(player, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
                    return


def copy_text(text):
    if shutil.which("wl-copy"):
        subprocess.run(["wl-copy"], input=text.encode("utf-8"), check=False)


def copy_image(path):
    if shutil.which("wl-copy") and os.path.exists(path):
        with open(path, "rb") as f:
            subprocess.run(["wl-copy", "--type", "image/png"], stdin=f, check=False)


def pure_python_crop_png(src_path, dst_path, x, y, w, h):
    """Запасной кроппер PNG без внешних зависимостей (zlib + struct)."""
    with open(src_path, "rb") as f:
        data = f.read()
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        raise ValueError("Invalid PNG")

    pos = 8
    width = height = bit_depth = color_type = 0
    idat_chunks = []

    while pos < len(data):
        length = struct.unpack(">I", data[pos:pos + 4])[0]
        ctype = data[pos + 4:pos + 8]
        cdata = data[pos + 8:pos + 8 + length]
        pos += 12 + length
        if ctype == b"IHDR":
            width, height, bit_depth, color_type, _, _, _ = struct.unpack(">IIBBBBB", cdata)
        elif ctype == b"IDAT":
            idat_chunks.append(cdata)
        elif ctype == b"IEND":
            break

    if bit_depth != 8 or color_type not in (2, 6):
        raise ValueError("Unsupported PNG format for fallback cropper")

    bpp = 4 if color_type == 6 else 3
    raw = zlib.decompress(b"".join(idat_chunks))
    stride = width * bpp

    rows = []
    prev = bytearray(stride)
    idx = 0

    def paeth(a, b, c):
        p = a + b - c
        pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
        if pa <= pb and pa <= pc:
            return a
        if pb <= pc:
            return b
        return c

    for _ in range(height):
        ftype = raw[idx]
        idx += 1
        cur = bytearray(raw[idx:idx + stride])
        idx += stride
        if ftype == 1:
            for i in range(bpp, stride):
                cur[i] = (cur[i] + cur[i - bpp]) & 0xFF
        elif ftype == 2:
            for i in range(stride):
                cur[i] = (cur[i] + prev[i]) & 0xFF
        elif ftype == 3:
            for i in range(stride):
                a = cur[i - bpp] if i >= bpp else 0
                cur[i] = (cur[i] + ((a + prev[i]) >> 1)) & 0xFF
        elif ftype == 4:
            for i in range(stride):
                a = cur[i - bpp] if i >= bpp else 0
                b = prev[i]
                c = prev[i - bpp] if i >= bpp else 0
                cur[i] = (cur[i] + paeth(a, b, c)) & 0xFF
        rows.append(cur)
        prev = cur

    x0 = max(0, min(width - 1, x))
    y0 = max(0, min(height - 1, y))
    x1 = max(x0 + 1, min(width, x0 + w))
    y1 = max(y0 + 1, min(height, y0 + h))
    cw, ch = x1 - x0, y1 - y0

    out_raw = bytearray()
    for r in range(y0, y1):
        out_raw.append(0)
        out_raw.extend(rows[r][x0 * bpp:x1 * bpp])

    def chunk(tag, payload):
        crc = zlib.crc32(tag + payload) & 0xFFFFFFFF
        return struct.pack(">I", len(payload)) + tag + payload + struct.pack(">I", crc)

    ihdr = struct.pack(">IIBBBBB", cw, ch, 8, color_type, 0, 0, 0)
    png_bytes = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", zlib.compress(bytes(out_raw), 6)) + chunk(b"IEND", b"")
    with open(dst_path, "wb") as f:
        f.write(png_bytes)


def crop_image(src_path, dst_path, x, y, w, h):
    x, y, w, h = int(round(x)), int(round(y)), max(1, int(round(w))), max(1, int(round(h)))
    try:
        from PIL import Image
        with Image.open(src_path) as im:
            iw, ih = im.size
            x0 = max(0, min(iw - 1, x))
            y0 = max(0, min(ih - 1, y))
            x1 = max(x0 + 1, min(iw, x0 + w))
            y1 = max(y0 + 1, min(ih, y0 + h))
            im.crop((x0, y0, x1, y1)).save(dst_path, "PNG")
        return
    except Exception:
        pass

    if shutil.which("magick"):
        res = subprocess.run(["magick", src_path, "-crop", f"{w}x{h}+{x}+{y}", "+repage", dst_path], check=False)
        if res.returncode == 0 and os.path.exists(dst_path):
            return

    if shutil.which("ffmpeg"):
        res = subprocess.run(["ffmpeg", "-y", "-v", "error", "-i", src_path, "-vf", f"crop={w}:{h}:{x}:{y}", dst_path], check=False)
        if res.returncode == 0 and os.path.exists(dst_path):
            return

    pure_python_crop_png(src_path, dst_path, x, y, w, h)


def get_screenshots_dir():
    pics = os.path.expanduser("~/Pictures")
    xdg_cfg = os.path.expanduser("~/.config/user-dirs.dirs")
    if os.path.exists(xdg_cfg):
        try:
            with open(xdg_cfg, "r", encoding="utf-8") as f:
                for line in f:
                    if line.startswith("XDG_PICTURES_DIR="):
                        val = line.split("=", 1)[1].strip().strip('"').replace("$HOME", os.path.expanduser("~"))
                        if val:
                            pics = val
        except Exception:
            pass
    out_dir = os.path.join(pics, "Screenshots")
    os.makedirs(out_dir, exist_ok=True)
    return out_dir


def cleanup():
    for p in (FREEZE_IMG, META_JSON):
        try:
            if os.path.exists(p):
                os.remove(p)
        except Exception:
            pass


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--action", required=True, choices=["capture", "edit", "ocr", "color", "cleanup"])
    parser.add_argument("--x", type=float, default=0)
    parser.add_argument("--y", type=float, default=0)
    parser.add_argument("--w", type=float, default=0)
    parser.add_argument("--h", type=float, default=0)
    parser.add_argument("--hex", type=str, default="")
    args = parser.parse_args()

    if args.action == "cleanup":
        cleanup()
        return

    if args.action == "color":
        code = args.hex.strip()
        if code:
            copy_text(code)
            notify("Цвет скопирован", f"HEX: {code}")
        cleanup()
        return

    if not os.path.exists(FREEZE_IMG):
        sys.exit(1)

    stamp = datetime.datetime.now().strftime("%Y-%m-%d_%H-%M-%S")
    shots_dir = get_screenshots_dir()
    out_path = os.path.join(shots_dir, f"Screenshot_{stamp}.png")

    if args.action in ("capture", "edit"):
        want_copy = os.environ.get("DEVX_SHOT_COPY", "1") != "0"
        want_save = os.environ.get("DEVX_SHOT_SAVE", "1") != "0" or args.action == "edit"
        target_path = out_path if want_save else f"/tmp/devx-shot-{os.getpid()}.png"
        crop_image(FREEZE_IMG, target_path, args.x, args.y, args.w, args.h)
        if want_copy:
            copy_image(target_path)
        play_shutter_sound()
        cleanup()
        if args.action == "capture":
            if want_save:
                msg = (
                    f"Скопирован в буфер и сохранён:\n{os.path.basename(out_path)}"
                    if want_copy
                    else f"Сохранён:\n{os.path.basename(out_path)}"
                )
                notify("Скриншот сохранён", msg, icon=out_path)
            else:
                notify("Скриншот скопирован", "Изображение скопировано в буфер обмена", icon=target_path)
                try:
                    os.remove(target_path)
                except OSError:
                    pass
        else:
            if shutil.which("satty"):
                subprocess.Popen(["satty", "--filename", out_path, "--output-filename", out_path], start_new_session=True)
            elif shutil.which("swappy"):
                subprocess.Popen(["swappy", "-f", out_path, "-o", out_path], start_new_session=True)
            else:
                notify("Редактор не найден", f"Установи satty или swappy. Скриншот сохранён в {out_path}", icon=out_path)
        return

    if args.action == "ocr":
        tmp_ocr = f"/tmp/devx-ocr-{os.getpid()}.png"
        crop_image(FREEZE_IMG, tmp_ocr, args.x, args.y, args.w, args.h)
        cleanup()
        if not shutil.which("tesseract"):
            notify("OCR недоступен", "Установи пакет tesseract (и tesseract-data-rus / eng)")
            if os.path.exists(tmp_ocr):
                os.remove(tmp_ocr)
            return
        langs = "rus+eng"
        avail = subprocess.run(["tesseract", "--list-langs"], capture_output=True, text=True).stdout
        if "rus" not in avail:
            langs = "eng"
        res = subprocess.run(["tesseract", tmp_ocr, "stdout", "-l", langs], capture_output=True, text=True)
        if os.path.exists(tmp_ocr):
            os.remove(tmp_ocr)
        recognized = res.stdout.strip()
        if recognized:
            copy_text(recognized)
            preview = recognized[:120] + ("…" if len(recognized) > 120 else "")
            notify("Текст распознан и скопирован", preview)
        else:
            notify("Текст не найден", "В выделенной области не удалось распознать текст")


if __name__ == "__main__":
    main()
