#!/usr/bin/env python3
"""
Adaptive wallpaper indexer & perceptual color palette analyzer for DevX-Desk.
Extracts thumbnails (images, GIFs, videos), top-5 expressive CIELAB-deduplicated
colors per wallpaper, and dynamic collection-wide filter clusters.
"""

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
INDEX_VERSION = 2

IMG_EXTS = {".jpg", ".jpeg", ".png", ".webp", ".gif"}
VID_EXTS = {".mp4", ".mkv", ".webm", ".mov"}

HIST_LINE_RE = re.compile(r"^\s*(\d+):\s*\(\s*(\d+),\s*(\d+),\s*(\d+)")


def rgb_to_hex(r: int, g: int, b: int) -> str:
    return f"#{max(0, min(255, int(r))):02X}{max(0, min(255, int(g))):02X}{max(0, min(255, int(b))):02X}"


def hex_to_rgb(h: str):
    h = h.lstrip("#")
    return int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16)


def rgb_to_lab(r: int, g: int, b: int):
    """Convert sRGB (0..255) to CIELAB (D65)."""
    def inv_compand(c: float) -> float:
        c /= 255.0
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4

    rl, gl, bl = inv_compand(r), inv_compand(g), inv_compand(b)
    x = (rl * 0.4124564 + gl * 0.3575761 + bl * 0.1804375) / 0.95047
    y = (rl * 0.2126729 + gl * 0.7151522 + bl * 0.0721750) / 1.00000
    z = (rl * 0.0193339 + gl * 0.1191920 + bl * 0.9503041) / 1.08883

    def f(t: float) -> float:
        return t ** (1.0 / 3.0) if t > 0.008856 else (7.787 * t + 16.0 / 116.0)

    fx, fy, fz = f(x), f(y), f(z)
    L = 116.0 * fy - 16.0
    a = 500.0 * (fx - fy)
    b_val = 200.0 * (fy - fz)
    return (L, a, b_val)


def lab_distance(lab1, lab2) -> float:
    return math.sqrt(
        (lab1[0] - lab2[0]) ** 2
        + (lab1[1] - lab2[1]) ** 2
        + (lab1[2] - lab2[2]) ** 2
    )


def quantize_16_colors(img_path: str):
    """Return list of (count, (r, g, b)) up to 16 quantized colors on a 160x160 preview."""
    if HAS_PIL:
        try:
            with Image.open(img_path) as im:
                sm = im.convert("RGB").resize((160, 160), Image.Resampling.BILINEAR)
                q = sm.quantize(colors=16, method=Image.Quantize.MEDIANCUT).convert("RGB")
                counts = q.getcolors(maxcolors=256) or []
                return [(cnt, rgb) for cnt, rgb in counts]
        except Exception:
            pass

    try:
        out = subprocess.check_output(
            [
                "magick",
                img_path + "[0]",
                "-resize",
                "160x160",
                "-colors",
                "16",
                "-depth",
                "8",
                "-format",
                "%c",
                "histogram:info:-",
            ],
            stderr=subprocess.DEVNULL,
            timeout=6,
        ).decode("utf-8", errors="ignore")
        results = []
        for line in out.splitlines():
            m = HIST_LINE_RE.match(line)
            if m:
                cnt = int(m.group(1))
                r, g, b = int(m.group(2)), int(m.group(3)), int(m.group(4))
                results.append((cnt, (r, g, b)))
        return results
    except Exception:
        return []


def extract_expressive_palette(thumb_path: str):
    """
    Extract top-5 expressive, perceptually distinct colors (CIELAB dE >= 18).
    Filters out near-black backgrounds (V < 0.12) and muddy gray noise when
    chromatic accents exist; falls back to real neutral tones for monochrome art.
    """
    raw = quantize_16_colors(thumb_path)
    if not raw:
        return ["#7AA2F7", "#BB9AF7", "#7DCFFF", "#1A1B26", "#C0CAF5"]

    total_px = max(1, sum(c for c, _ in raw))
    chromatic_candidates = []
    neutral_candidates = []

    for cnt, (r, g, b) in raw:
        _, s, v = colorsys.rgb_to_hsv(r / 255.0, g / 255.0, b / 255.0)
        frac = cnt / total_px
        lab = rgb_to_lab(r, g, b)

        # Brightness contrast factor: peak around v=0.55..0.85, penalize crushed black/white
        lum_score = 1.0 - abs(v - 0.65) * 0.85
        lum_score = max(0.15, min(1.0, lum_score))
        area_score = math.sqrt(frac)

        if v >= 0.12 and s >= 0.16:
            # Expressive chromatic color: saturation + luminance balance + area
            score = (s * 1.45) * lum_score * (0.45 + 0.55 * area_score)
            chromatic_candidates.append((score, (r, g, b), lab))
        elif v >= 0.08:
            # Neutral / monochrome tone
            score = lum_score * (0.35 + 0.65 * area_score)
            neutral_candidates.append((score, (r, g, b), lab))

    if chromatic_candidates:
        # Sort expressive chromatic colors first, then neutrals if we need to pad to 5
        chromatic_candidates.sort(key=lambda x: x[0], reverse=True)
        neutral_candidates.sort(key=lambda x: x[0], reverse=True)
        ordered = chromatic_candidates + neutral_candidates
    else:
        # Truly monochrome / minimalist wallpaper
        neutral_candidates.sort(key=lambda x: x[0], reverse=True)
        ordered = neutral_candidates if neutral_candidates else [
            (1.0, rgb, rgb_to_lab(*rgb)) for _, rgb in raw
        ]

    selected = []
    for _, rgb, lab in ordered:
        if all(lab_distance(lab, sel_lab) >= 18.0 for _, sel_lab in selected):
            selected.append((rgb, lab))
            if len(selected) >= 5:
                break

    # If deduplication was too strict to reach 5 colors, relax threshold slightly
    if len(selected) < 5:
        for _, rgb, lab in ordered:
            hx = rgb_to_hex(*rgb)
            if all(rgb_to_hex(*s_rgb) != hx for s_rgb, _ in selected):
                selected.append((rgb, lab))
                if len(selected) >= 5:
                    break

    palette = [rgb_to_hex(*rgb) for rgb, _ in selected]
    if not palette:
        palette = ["#7AA2F7"]
    return palette[:5]


def probe_and_thumb_video(src: str, thumb_p: str):
    w, h = 0, 0
    try:
        out = subprocess.check_output(
            [
                "ffprobe",
                "-v",
                "error",
                "-select_streams",
                "v:0",
                "-show_entries",
                "stream=width,height",
                "-of",
                "csv=p=0:s=x",
                src,
            ],
            stderr=subprocess.DEVNULL,
            timeout=4,
        ).decode().strip()
        if "x" in out:
            parts = out.split("x")
            w, h = int(parts[0]), int(parts[1])
    except Exception:
        pass

    ok = False
    try:
        subprocess.run(
            ["ffmpegthumbnailer", "-i", src, "-o", thumb_p, "-s", "400", "-q", "8"],
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            timeout=5,
            check=True,
        )
        ok = os.path.exists(thumb_p) and os.path.getsize(thumb_p) > 0
    except Exception:
        pass

    if not ok:
        try:
            subprocess.run(
                [
                    "ffmpeg",
                    "-y",
                    "-ss",
                    "00:00:01",
                    "-i",
                    src,
                    "-vframes",
                    "1",
                    "-vf",
                    "scale=400:250:force_original_aspect_ratio=increase,crop=400:250",
                    thumb_p,
                ],
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
                timeout=8,
            )
            ok = os.path.exists(thumb_p) and os.path.getsize(thumb_p) > 0
        except Exception:
            pass

    return w, h, not ok


def probe_and_thumb_image(src: str, thumb_p: str):
    w, h = 0, 0
    is_anim = False
    broken = False

    if HAS_PIL:
        try:
            with Image.open(src) as im:
                w, h = im.size
                is_anim = bool(
                    getattr(im, "is_animated", False) and getattr(im, "n_frames", 1) > 1
                )
                frame = im.convert("RGB")
                tw, th = 400, 250
                scale = max(tw / max(1, w), th / max(1, h))
                nw, nh = max(1, int(w * scale)), max(1, int(h * scale))
                frame = frame.resize((nw, nh), Image.Resampling.LANCZOS)
                left, top = (nw - tw) // 2, (nh - th) // 2
                frame = frame.crop((left, top, left + tw, top + th))
                frame.save(thumb_p, "WEBP", quality=82)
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
                n_frames = int(parts[2]) if len(parts) > 2 else len(ident)
                is_anim = n_frames > 1
            subprocess.run(
                [
                    "magick",
                    src + "[0]",
                    "-thumbnail",
                    "400x250^",
                    "-gravity",
                    "center",
                    "-extent",
                    "400x250",
                    "-quality",
                    "82",
                    thumb_p,
                ],
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
                timeout=6,
                check=True,
            )
            broken = not (os.path.exists(thumb_p) and os.path.getsize(thumb_p) > 0)
        except Exception:
            broken = True

    return w, h, is_anim, broken


def process_file(path: str, cached_entry):
    try:
        st = os.stat(path)
    except Exception:
        return None

    mtime_ns = st.st_mtime_ns
    size = st.st_size

    if (
        cached_entry
        and cached_entry.get("mtime_ns") == mtime_ns
        and cached_entry.get("size") == size
        and cached_entry.get("thumbPath")
        and (cached_entry.get("broken") or os.path.exists(cached_entry["thumbPath"]))
        and cached_entry.get("palette")
    ):
        return cached_entry

    key = hashlib.md5(f"{path}:{mtime_ns}:{size}".encode()).hexdigest()
    thumb_p = os.path.join(CACHE_DIR, f"{key}.webp")
    ext = os.path.splitext(path)[1].lower()
    is_vid = ext in VID_EXTS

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
        "broken": broken,
        "palette": palette,
        "dominantAccent": palette[0],
    }


def build_filter_clusters(wallpapers):
    """
    Group all extracted wallpaper palette colors across the collection into 8-12
    perceptual CIELAB clusters (dE ~ 26) sorted by wallpaper count.
    """
    clusters = []  # each: {"lab": [L,a,b], "rgb": [r,g,b], "n": int, "walls": set}

    for wp in wallpapers:
        if wp.get("broken"):
            continue
        wpath = wp["path"]
        for idx, hx in enumerate(wp.get("palette") or []):
            r, g, b = hex_to_rgb(hx)
            lab = rgb_to_lab(r, g, b)
            weight = 2.0 if idx == 0 else 1.0

            best_c = None
            best_d = 26.0
            for c in clusters:
                d = lab_distance(lab, c["lab"])
                if d < best_d:
                    best_d = d
                    best_c = c

            if best_c is not None:
                tot = best_c["w_sum"] + weight
                best_c["lab"] = [
                    (best_c["lab"][i] * best_c["w_sum"] + lab[i] * weight) / tot
                    for i in range(3)
                ]
                best_c["rgb"] = [
                    (best_c["rgb"][i] * best_c["w_sum"] + (r, g, b)[i] * weight) / tot
                    for i in range(3)
                ]
                best_c["w_sum"] = tot
                best_c["walls"].add(wpath)
            else:
                clusters.append(
                    {
                        "lab": list(lab),
                        "rgb": [float(r), float(g), float(b)],
                        "w_sum": weight,
                        "walls": {wpath},
                    }
                )

    def cluster_sort_key(c):
        r, g, b = [int(round(v)) for v in c["rgb"]]
        _, s, _ = colorsys.rgb_to_hsv(r / 255.0, g / 255.0, b / 255.0)
        return (len(c["walls"]), s, c["w_sum"])

    clusters.sort(key=cluster_sort_key, reverse=True)
    top = clusters[:12]

    return [
        {
            "id": f"c{i}",
            "hex": rgb_to_hex(*(int(round(v)) for v in c["rgb"])),
            "count": len(c["walls"]),
        }
        for i, c in enumerate(top)
    ]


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
                target_ratio = tw / max(1, th)
                src_ratio = w / max(1, h)
                if src_ratio > target_ratio:
                    nw = int(h * target_ratio)
                    left = (w - nw) // 2
                    cropped = rgb.crop((left, 0, left + nw, h))
                else:
                    nh = int(w / target_ratio)
                    top = (h - nh) // 2
                    cropped = rgb.crop((0, top, w, top + nh))
                if cropped.width < tw or cropped.height < th:
                    cropped = cropped.resize((tw, th), Image.Resampling.LANCZOS)
                cropped.save(dst, quality=95)
                return dst
        except Exception:
            pass

    subprocess.run(
        [
            "magick",
            src + "[0]",
            "-gravity",
            "center",
            "-resize",
            f"{tw}x{th}^",
            "-extent",
            f"{tw}x{th}",
            "-quality",
            "95",
            dst,
        ],
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
        check=True,
    )
    return dst


def scan_directory(wall_dir: str):
    os.makedirs(CACHE_DIR, exist_ok=True)
    wall_dir = os.path.expanduser(wall_dir)

    cached_by_path = {}
    if os.path.exists(INDEX_PATH):
        try:
            with open(INDEX_PATH, "r", encoding="utf-8") as f:
                data = json.load(f)
                if data.get("version") == INDEX_VERSION:
                    for item in data.get("items", []):
                        if item.get("path"):
                            cached_by_path[item["path"]] = item
        except Exception:
            pass

    files = []
    if os.path.isdir(wall_dir):
        for root, dirs, fnames in os.walk(wall_dir):
            rel = os.path.relpath(root, wall_dir)
            depth = 0 if rel == "." else rel.count(os.sep) + 1
            if depth >= 2:
                dirs[:] = []
            for fn in fnames:
                ext = os.path.splitext(fn)[1].lower()
                if ext in IMG_EXTS or ext in VID_EXTS:
                    files.append(os.path.join(root, fn))
    files.sort()

    with ThreadPoolExecutor(max_workers=8) as ex:
        results = [
            x
            for x in ex.map(lambda p: process_file(p, cached_by_path.get(p)), files)
            if x is not None
        ]

    # Persist index.json atomically
    tmp_index = INDEX_PATH + ".tmp"
    try:
        with open(tmp_index, "w", encoding="utf-8") as f:
            json.dump({"version": INDEX_VERSION, "items": results}, f)
        os.replace(tmp_index, INDEX_PATH)
    except Exception:
        pass

    filter_clusters = build_filter_clusters(results)
    print(json.dumps({"wallpapers": results, "filterClusters": filter_clusters}))


def main():
    if len(sys.argv) >= 5 and sys.argv[1] == "--crop":
        print(crop_to_monitor(sys.argv[2], int(sys.argv[3]), int(sys.argv[4])))
        return
    if len(sys.argv) < 2:
        print(json.dumps({"wallpapers": [], "filterClusters": []}))
        return
    scan_directory(sys.argv[1])


if __name__ == "__main__":
    main()
