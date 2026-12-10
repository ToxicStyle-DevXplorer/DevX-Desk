#!/usr/bin/env python3
import hashlib
import json
import re
import struct
import sys
import urllib.parse
import urllib.request
from pathlib import Path

def read_flac_lyrics(path: Path) -> str:
    try:
        with path.open("rb") as f:
            if f.read(4) != b"fLaC":
                return ""
            while True:
                hdr = f.read(4)
                if len(hdr) < 4:
                    break
                is_last = (hdr[0] & 0x80) != 0
                btype = hdr[0] & 0x7F
                blen = int.from_bytes(hdr[1:4], "big")
                if btype == 4:
                    data = f.read(blen)
                    pos = 0
                    if pos + 4 > len(data):
                        break
                    vlen = struct.unpack_from("<I", data, pos)[0]
                    pos += 4 + vlen
                    if pos + 4 > len(data):
                        break
                    count = struct.unpack_from("<I", data, pos)[0]
                    pos += 4
                    for _ in range(count):
                        if pos + 4 > len(data):
                            break
                        clen = struct.unpack_from("<I", data, pos)[0]
                        pos += 4
                        comment = data[pos:pos + clen].decode("utf-8", errors="ignore")
                        pos += clen
                        if "=" in comment:
                            k, v = comment.split("=", 1)
                            if k.strip().upper() in ("LYRICS", "UNSYNCEDLYRICS", "SYNCEDLYRICS"):
                                return v
                    break
                else:
                    f.seek(blen, 1)
                if is_last:
                    break
    except Exception:
        pass
    return ""

def parse_lines(text: str):
    ts_re = re.compile(r"\[(\d+):(\d+(?:\.\d+)?)\]")
    synced = []
    plain = []
    for raw in text.splitlines():
        matches = ts_re.findall(raw)
        clean = ts_re.sub("", raw).strip()
        if matches:
            for m_str, s_str in matches:
                t = int(m_str) * 60 + float(s_str)
                if clean:
                    synced.append({"timeSec": t, "text": clean})
        elif raw.strip():
            plain.append({"timeSec": -1, "text": raw.strip()})

    if synced:
        synced.sort(key=lambda x: x["timeSec"])
        return True, synced
    return False, plain

def find_local_by_title(title: str) -> str:
    if not title:
        return ""
    music_dir = Path.home() / "Music"
    if not music_dir.exists():
        return ""
    q = re.sub(r"\s*\([^)]*\)", "", title).strip().lower()
    if len(q) < 2:
        return ""
    for ext in ("*.lrc", "*.flac"):
        for f in music_dir.rglob(ext):
            if q in f.stem.lower():
                if f.suffix.lower() == ".lrc":
                    try:
                        return f.read_text(encoding="utf-8", errors="ignore")
                    except Exception:
                        pass
                else:
                    txt = read_flac_lyrics(f)
                    if txt.strip():
                        return txt
    return ""

def fetch_lrclib(artist: str, title: str) -> str:
    if not title or title == "No Music Playing":
        return ""
    clean_title = re.sub(r"\s*\(feat\.[^)]*\)", "", title, flags=re.IGNORECASE).strip()
    key = hashlib.md5(f"{artist}||{clean_title}".lower().encode()).hexdigest()
    cache = Path(f"/tmp/devx_lyrics_{key}.txt")
    if cache.exists():
        return cache.read_text(encoding="utf-8", errors="ignore")
    try:
        qs = urllib.parse.urlencode({"track_name": clean_title, "artist_name": artist.split(",")[0].split(";")[0].strip()})
        req = urllib.request.Request(f"https://lrclib.net/api/get?{qs}", headers={"User-Agent": "DevX-Desk/1.0"})
        with urllib.request.urlopen(req, timeout=4) as resp:
            data = json.loads(resp.read().decode("utf-8", errors="ignore"))
            txt = data.get("syncedLyrics") or data.get("plainLyrics") or ""
            if txt.strip():
                cache.write_text(txt, encoding="utf-8")
                return txt
    except Exception:
        pass
    return ""

def main():
    url = sys.argv[1] if len(sys.argv) > 1 else ""
    title = sys.argv[2] if len(sys.argv) > 2 else ""
    artist = sys.argv[3] if len(sys.argv) > 3 else ""

    raw_lyrics = ""
    if url.startswith("file://"):
        fpath = Path(urllib.parse.unquote(url[7:]))
        lrc_path = fpath.with_suffix(".lrc")
        if lrc_path.exists():
            try:
                raw_lyrics = lrc_path.read_text(encoding="utf-8", errors="ignore")
            except Exception:
                pass
        if not raw_lyrics and fpath.exists() and fpath.suffix.lower() == ".flac":
            raw_lyrics = read_flac_lyrics(fpath)

    if not raw_lyrics.strip():
        raw_lyrics = find_local_by_title(title)

    if not raw_lyrics.strip():
        raw_lyrics = fetch_lrclib(artist, title)

    if not raw_lyrics.strip():
        print(json.dumps({"synced": False, "lines": []}))
        return

    synced, lines = parse_lines(raw_lyrics)
    print(json.dumps({"synced": synced, "lines": lines}, ensure_ascii=False))

if __name__ == "__main__":
    main()
