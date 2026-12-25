#!/usr/bin/env python3
import colorsys
import hashlib
import json
import math
import os
import re
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor

try:
    from PIL import Image
    HAS_PIL = True
except Exception:
    HAS_PIL = False

CACHE_DIR = os.path.expanduser("~/.cache/devx-wall-thumbs")
INDEX_PATH = os.path.join(CACHE_DIR, "index.json")
INDEX_VERSION = 4

IMG_EXTS = {".jpg", ".jpeg", ".png", ".webp", ".gif"}
VID_EXTS = {".mp4", ".mkv", ".webm", ".mov"}
HIST_LINE_RE = re.compile(r"^\s*(\d+):\s*\(\s*(\d+),\s*(\d+),\s*(\d+)")


def rgb_to_hex(r: int, g: int, b: int) -> str:
    return f"#{max(0, min(255, int(r))):02X}{max(0, min(255, int(g))):02X}{max(0, min(255, int(b))):02X}"


def hex_to_rgb(h: str):
    h = h.lstrip("#")
    return int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16)


def rgb_to_lab(r: int, g: int, b: int):
    def inv(c: float) -> float:
        c /= 255.0
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4

    rl, gl, bl = inv(r), inv(g), inv(b)
    x = (rl * 0.4124564 + gl * 0.3575761 + bl * 0.1804375) / 0.95047
    y = (rl * 0.2126729 + gl * 0.7151522 + bl * 0.0721750) / 1.00000
    z = (rl * 0.0193339 + gl * 0.1191920 + bl * 0.9503041) / 1.08883

    def f(t: float) -> float:
        return t ** (1.0 / 3.0) if t > 0.008856 else (7.787 * t + 16.0 / 116.0)

    fx, fy, fz = f(x), f(y), f(z)
    return (116.0 * fy - 16.0, 500.0 * (fx - fy), 200.0 * (fy - fz))


def lab_distance(lab1, lab2) -> float:
    return math.sqrt(sum((lab1[i] - lab2[i]) ** 2 for i in range(3)))


def quantize_16_colors(img_path: str):
    if HAS_PIL:
        try:
            with Image.open(img_path) as im:
                sm = im.convert("RGB").resize((160, 160), Image.Resampling.BILINEAR)
                q = sm.quantize(colors=16, method=Image.Quantize.MEDIANCUT).convert("RGB")
                return [(cnt, rgb) for cnt, rgb in (q.getcolors(maxcolors=256) or [])]
        except Exception:
            pass
    try:
        out = subprocess.check_output(
            ["magick", img_path + "[0]", "-resize", "160x160", "-colors", "16", "-depth", "8", "-format", "%c", "histogram:info:-"],
            stderr=subprocess.DEVNULL,
            timeout=6,
        ).decode("utf-8", errors="ignore")
        res = []
        for line in out.splitlines():
            m = HIST_LINE_RE.match(line)
            if m:
                res.append((int(m.group(1)), (int(m.group(2)), int(m.group(3)), int(m.group(4)))))
        return res
    except Exception:
        return []


def extract_expressive_palette(thumb_path: str):
    raw = quantize_16_colors(thumb_path)
    if not raw:
        return ["#7AA2F7", "#BB9AF7", "#7DCFFF", "#F43F5E", "#C0CAF5"]

    total_px = max(1, sum(c for c, _ in raw))
    chromatic, neutral = [], []

    for cnt, (r, g, b) in raw:
        _, s, v = colorsys.rgb_to_hsv(r / 255.0, g / 255.0, b / 255.0)
        lab = rgb_to_lab(r, g, b)
        lum = max(0.15, min(1.0, 1.0 - abs(v - 0.65) * 0.85))
        area = math.sqrt(cnt / total_px)

        if v >= 0.12 and s >= 0.16:
            chromatic.append(((s * 1.45) * lum * (0.45 + 0.55 * area), (r, g, b), lab))
        elif v >= 0.08:
            neutral.append((lum * (0.35 + 0.65 * area), (r, g, b), lab))

    if chromatic:
        chromatic.sort(key=lambda x: x[0], reverse=True)
        neutral.sort(key=lambda x: x[0], reverse=True)
        ordered = chromatic + neutral
        selected = []
        for _, rgb, lab in ordered:
            if all(lab_distance(lab, sl) >= 18.0 for _, sl in selected):
                selected.append((rgb, lab))
                if len(selected) >= 5:
                    break
        if len(selected) < 5:
            for _, rgb, lab in ordered:
                hx = rgb_to_hex(*rgb)
                if all(rgb_to_hex(*sr) != hx for sr, _ in selected):
                    selected.append((rgb, lab))
                    if len(selected) >= 5:
                        break
        return [rgb_to_hex(*rgb) for rgb, _ in selected][:5]

    neutral.sort(key=lambda x: x[0], reverse=True)
    neutrals = []
    for _, rgb, lab in neutral:
        if all(lab_distance(lab, sl) >= 24.0 for _, sl in neutrals):
            neutrals.append((rgb, lab))
            if len(neutrals) >= 2:
                break
    palette = [rgb_to_hex(*rgb) for rgb, _ in neutrals] or ["#E4E4E7", "#52525B"]
    for accent in ("#F43F5E", "#38BDF8", "#A855F7"):
        if accent not in palette and len(palette) < 5:
            palette.append(accent)
    return palette[:5]


def probe_and_thumb_video(src: str, thumb_p: str):
    w, h = 0, 0
    try:
        out = subprocess.check_output(
            ["ffprobe", "-v", "error", "-select_streams", "v:0", "-show_entries", "stream=width,height", "-of", "csv=p=0:s=x", src],
            stderr=subprocess.DEVNULL,
            timeout=10,
        ).decode().strip()
        if "x" in out:
            w, h = map(int, out.split("x")[:2])
    except Exception:
        pass

    ok = False
    try:
        subprocess.run(
            ["ffmpeg", "-y", "-ss", "00:00:00", "-i", src, "-frames:v", "1", "-vf", "scale=400:250:force_original_aspect_ratio=increase,crop=400:250", thumb_p],
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            timeout=25,
        )
        ok = os.path.exists(thumb_p) and os.path.getsize(thumb_p) > 0
    except Exception:
        pass

    if not ok:
        try:
            subprocess.run(
                ["ffmpegthumbnailer", "-i", src, "-o", thumb_p, "-s", "400", "-t", "0%", "-q", "8"],
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
                timeout=20,
                check=True,
            )
            ok = os.path.exists(thumb_p) and os.path.getsize(thumb_p) > 0
        except Exception:
            pass

    return w, h, not ok


def probe_and_thumb_image(src: str, thumb_p: str):
    w, h, is_anim, broken = 0, 0, False, False
    if HAS_PIL:
        try:
            with Image.open(src) as im:
                w, h = im.size
                is_anim = bool(getattr(im, "is_animated", False) and getattr(im, "n_frames", 1) > 1)
                frame = im.convert("RGB")
                tw, th = 400, 250
                scale = max(tw / max(1, w), th / max(1, h))
                nw, nh = max(1, int(w * scale)), max(1, int(h * scale))
                frame = frame.resize((nw, nh), Image.Resampling.LANCZOS)
                left, top = (nw - tw) // 2, (nh - th) // 2
                frame.crop((left, top, left + tw, top + th)).save(thumb_p, "WEBP", quality=82)
                return w, h, is_anim, False
        except Exception:
            broken = True

    if not HAS_PIL or broken:
        try:
            ident = subprocess.check_output(
                ["magick", "identify", "-format", "%w %h %n\n", src],
                stderr=subprocess.DEVNULL,
                timeout=4,
            ).decode().splitlines()
            if ident:
                parts = ident[0].split()
                w, h = int(parts[0]), int(parts[1])
                is_anim = (int(parts[2]) if len(parts) > 2 else len(ident)) > 1
            subprocess.run(
                ["magick", src + "[0]", "-thumbnail", "400x250^", "-gravity", "center", "-extent", "400x250", "-quality", "82", thumb_p],
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
                timeout=6,
                check=True,
            )
            broken = not (os.path.exists(thumb_p) and os.path.getsize(thumb_p) > 0)
        except Exception:
            broken = True

    return w, h, is_anim, broken


def process_file(path: str, cached_entry, in_live_dir: bool):
    try:
        st = os.stat(path)
    except Exception:
        return None

    mtime_ns, size = st.st_mtime_ns, st.st_size
    if (
        cached_entry
        and not cached_entry.get("broken")
        and cached_entry.get("mtime_ns") == mtime_ns
        and cached_entry.get("size") == size
        and cached_entry.get("thumbPath")
        and os.path.exists(cached_entry["thumbPath"])
        and os.path.getsize(cached_entry["thumbPath"]) > 0
        and cached_entry.get("palette")
        and "isLive" in cached_entry
    ):
        return cached_entry

    key = hashlib.md5(f"{path}:{mtime_ns}:{size}".encode()).hexdigest()
    thumb_p = os.path.join(CACHE_DIR, f"{key}.webp")
    is_vid = os.path.splitext(path)[1].lower() in VID_EXTS

    if is_vid:
        w, h, broken = probe_and_thumb_video(path, thumb_p)
        is_anim = False
    else:
        w, h, is_anim, broken = probe_and_thumb_image(path, thumb_p)

    palette = extract_expressive_palette(thumb_p) if not broken else ["#F43F5E"]
    return {
        "path": path,
        "thumbPath": thumb_p if os.path.exists(thumb_p) else path,
        "mtime_ns": mtime_ns,
        "size": size,
        "w": w,
        "h": h,
        "isVideo": is_vid,
        "isAnimated": is_anim,
        "isLive": bool(in_live_dir or is_vid or is_anim),
        "broken": broken,
        "palette": palette,
        "dominantAccent": palette[0],
    }


def build_filter_clusters(wallpapers):
    clusters = []
    for wp in wallpapers:
        if wp.get("broken"):
            continue
        wpath = wp["path"]
        for idx, hx in enumerate(wp.get("palette") or []):
            r, g, b = hex_to_rgb(hx)
            lab = rgb_to_lab(r, g, b)
            weight = 2.0 if idx == 0 else 1.0
            best_c, best_d = None, 26.0
            for c in clusters:
                d = lab_distance(lab, c["lab"])
                if d < best_d:
                    best_d, best_c = d, c
            if best_c is not None:
                tot = best_c["w_sum"] + weight
                best_c["lab"] = [(best_c["lab"][i] * best_c["w_sum"] + lab[i] * weight) / tot for i in range(3)]
                best_c["rgb"] = [(best_c["rgb"][i] * best_c["w_sum"] + (r, g, b)[i] * weight) / tot for i in range(3)]
                best_c["w_sum"] = tot
                best_c["walls"].add(wpath)
            else:
                clusters.append({"lab": list(lab), "rgb": [float(r), float(g), float(b)], "w_sum": weight, "walls": {wpath}})

    clusters.sort(key=lambda c: (len(c["walls"]), colorsys.rgb_to_hsv(*(v / 255.0 for v in c["rgb"]))[1], c["w_sum"]), reverse=True)
    return [{"id": f"c{i}", "hex": rgb_to_hex(*(int(round(v)) for v in c["rgb"])), "count": len(c["walls"])} for i, c in enumerate(clusters[:12])]


def crop_to_monitor(src: str, tw: int, th: int) -> str:
    base, ext = os.path.splitext(src)
    if ext.lower() == ".gif":
        ext = ".png"
    dst = f"{base}_{tw}x{th}{ext}"
    if HAS_PIL:
        try:
            with Image.open(src) as im:
                rgb = im.convert("RGB")
                w, h = rgb.size
                target_ratio, src_ratio = tw / max(1, th), w / max(1, h)
                if src_ratio > target_ratio:
                    nw = int(h * target_ratio)
                    cropped = rgb.crop(((w - nw) // 2, 0, (w - nw) // 2 + nw, h))
                else:
                    nh = int(w / target_ratio)
                    cropped = rgb.crop((0, (h - nh) // 2, w, (h - nh) // 2 + nh))
                if cropped.width < tw or cropped.height < th:
                    cropped = cropped.resize((tw, th), Image.Resampling.LANCZOS)
                cropped.save(dst, quality=95)
                return dst
        except Exception:
            pass
    subprocess.run(["magick", src + "[0]", "-gravity", "center", "-resize", f"{tw}x{th}^", "-extent", f"{tw}x{th}", "-quality", "95", dst], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, check=True)
    return dst


def scan_directories(wall_dirs):
    os.makedirs(CACHE_DIR, exist_ok=True)
    cached_by_path = {}
    if os.path.exists(INDEX_PATH):
        try:
            with open(INDEX_PATH, "r", encoding="utf-8") as f:
                data = json.load(f)
                if data.get("version") == INDEX_VERSION:
                    cached_by_path = {it["path"]: it for it in data.get("items", []) if it.get("path")}
        except Exception:
            pass

    seen_real, file_entries = set(), []
    for raw_dir in wall_dirs:
        wdir = os.path.expanduser(raw_dir)
        if not os.path.isdir(wdir):
            continue
        is_live_root = "live" in os.path.basename(os.path.normpath(wdir)).lower()
        for root, dirs, fnames in os.walk(wdir):
            rel = os.path.relpath(root, wdir)
            if (0 if rel == "." else rel.count(os.sep) + 1) >= 2:
                dirs[:] = []
            in_live = is_live_root or ("live" in rel.lower())
            for fn in fnames:
                if os.path.splitext(fn)[1].lower() in IMG_EXTS | VID_EXTS:
                    full_p = os.path.join(root, fn)
                    real_p = os.path.realpath(full_p)
                    if real_p not in seen_real:
                        seen_real.add(real_p)
                        file_entries.append((full_p, in_live))

    file_entries.sort(key=lambda x: x[0])
    with ThreadPoolExecutor(max_workers=4) as ex:
        results = [x for x in ex.map(lambda it: process_file(it[0], cached_by_path.get(it[0]), it[1]), file_entries) if x is not None]

    tmp_index = INDEX_PATH + ".tmp"
    try:
        with open(tmp_index, "w", encoding="utf-8") as f:
            json.dump({"version": INDEX_VERSION, "items": results}, f)
        os.replace(tmp_index, INDEX_PATH)
    except Exception:
        pass

    print(json.dumps({"wallpapers": results, "filterClusters": build_filter_clusters(results)}))


def main():
    if len(sys.argv) >= 5 and sys.argv[1] == "--crop":
        print(crop_to_monitor(sys.argv[2], int(sys.argv[3]), int(sys.argv[4])))
    elif len(sys.argv) >= 2:
        scan_directories(sys.argv[1:])
    else:
        print(json.dumps({"wallpapers": [], "filterClusters": []}))


if __name__ == "__main__":
    main()
