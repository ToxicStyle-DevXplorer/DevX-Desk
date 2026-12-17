#!/usr/bin/env python3
import hashlib
import json
import os
import re
import subprocess
import urllib.parse
import urllib.request

CACHE_DIR = "/tmp/devx-lyrics-cache"
os.makedirs(CACHE_DIR, exist_ok=True)

def run_cmd(args):
    try:
        res = subprocess.run(args, capture_output=True, text=True, timeout=1.2)
        return res.stdout.strip() if res.returncode == 0 else ""
    except Exception:
        return ""

def get_active_player():
    raw = run_cmd(["playerctl", "-a", "metadata", "--format", "{{status}}|||{{playerName}}|||{{artist}}|||{{title}}|||{{xesam:url}}|||{{mpris:artUrl}}|||{{mpris:length}}"])
    if not raw:
        return None
    lines = [l for l in raw.splitlines() if "|||" in l]
    chosen = None
    for l in lines:
        parts = l.split("|||")
        if len(parts) >= 4 and parts[0].strip() == "Playing" and parts[3].strip():
            chosen = parts
            break
    if not chosen:
        for l in lines:
            parts = l.split("|||")
            if len(parts) >= 4 and parts[3].strip():
                chosen = parts
                break
    if not chosen:
        return None

    status = chosen[0].strip()
    player = chosen[1].strip()
    artist = chosen[2].strip()
    title = chosen[3].strip()
    url = chosen[4].strip() if len(chosen) > 4 else ""
    art = chosen[5].strip() if len(chosen) > 5 else ""
    len_raw = chosen[6].strip() if len(chosen) > 6 else ""
    try:
        dur_ms = int(int(len_raw) / 1000) if len_raw else 0
    except Exception:
        dur_ms = 0

    clean_title = re.sub(r'\s*[\(\[](?:Official\s*(?:Music\s*)?Video|Audio|Lyrics?|HD|4K|MV|Visualizer)[\)\]]', '', title, flags=re.IGNORECASE).strip()

    pos_raw = run_cmd(["playerctl", "-p", player, "position"]) if player else run_cmd(["playerctl", "position"])
    try:
        pos_ms = int(float(pos_raw) * 1000)
    except Exception:
        pos_ms = 0

    return {
        "playing": status == "Playing",
        "artist": artist,
        "title": clean_title or title,
        "raw_title": title,
        "url": url,
        "art": art,
        "pos_ms": pos_ms,
        "dur_ms": dur_ms,
    }

def parse_lrc(lrc_text):
    entries = []
    time_re = re.compile(r'\[(\d{1,2}):(\d{2})(?:[.,](\d{1,3}))?\]')
    for line in lrc_text.splitlines():
        matches = list(time_re.finditer(line))
        if not matches:
            continue
        lyric = time_re.sub('', line).strip()
        if not lyric:
            lyric = "···"
        for m in matches:
            mins = int(m.group(1))
            secs = int(m.group(2))
            ms_str = m.group(3) or "0"
            if len(ms_str) == 1:
                ms = int(ms_str) * 100
            elif len(ms_str) == 2:
                ms = int(ms_str) * 10
            else:
                ms = int(ms_str[:3])
            total_ms = (mins * 60 + secs) * 1000 + ms
            entries.append((total_ms, lyric))
    entries.sort(key=lambda x: x[0])
    return entries

def find_local_lrc(url, title):
    if url.startswith("file://"):
        local_path = urllib.parse.unquote(url[7:])
        base, _ = os.path.splitext(local_path)
        if os.path.exists(base + ".lrc"):
            try:
                with open(base + ".lrc", "r", encoding="utf-8", errors="ignore") as f:
                    return f.read()
            except Exception:
                pass
    music_dir = os.path.expanduser("~/Music")
    if os.path.isdir(music_dir) and title:
        safe = title.lower()
        for root, _, files in os.walk(music_dir):
            for fn in files:
                if fn.lower().endswith(".lrc") and safe in fn.lower():
                    try:
                        with open(os.path.join(root, fn), "r", encoding="utf-8", errors="ignore") as f:
                            return f.read()
                    except Exception:
                        pass
    return ""

def fetch_lrclib(artist, title):
    headers = {"User-Agent": "DevX-Lock/1.0 (https://github.com)"}
    if artist and title:
        q = urllib.parse.urlencode({"artist_name": artist, "track_name": title})
        url = f"https://lrclib.net/api/get?{q}"
        try:
            req = urllib.request.Request(url, headers=headers)
            with urllib.request.urlopen(req, timeout=3.0) as resp:
                if resp.status == 200:
                    data = json.loads(resp.read().decode("utf-8"))
                    if data.get("syncedLyrics") or data.get("plainLyrics"):
                        return data
        except Exception:
            pass

    query_str = f"{artist} {title}".strip() if artist else title
    if query_str:
        q = urllib.parse.urlencode({"q": query_str})
        url = f"https://lrclib.net/api/search?{q}"
        try:
            req = urllib.request.Request(url, headers=headers)
            with urllib.request.urlopen(req, timeout=3.0) as resp:
                if resp.status == 200:
                    arr = json.loads(resp.read().decode("utf-8"))
                    if isinstance(arr, list) and arr:
                        for item in arr:
                            if item.get("syncedLyrics"):
                                return item
                        return arr[0]
        except Exception:
            pass
    return {}

def load_lyrics(artist, title, url):
    key = hashlib.md5(f"{artist}::{title}".lower().encode("utf-8")).hexdigest()
    cache_file = os.path.join(CACHE_DIR, f"{key}.json")
    if os.path.exists(cache_file):
        try:
            with open(cache_file, "r", encoding="utf-8") as f:
                return json.load(f)
        except Exception:
            pass

    local_lrc = find_local_lrc(url, title)
    if local_lrc:
        synced = parse_lrc(local_lrc)
        res = {"synced": synced, "plain": []}
    else:
        data = fetch_lrclib(artist, title)
        synced_raw = data.get("syncedLyrics") or ""
        plain_raw = data.get("plainLyrics") or ""
        synced = parse_lrc(synced_raw) if synced_raw else []
        plain = [l.strip() for l in plain_raw.splitlines() if l.strip()] if plain_raw else []
        res = {"synced": synced, "plain": plain}

    try:
        with open(cache_file, "w", encoding="utf-8") as f:
            json.dump(res, f, ensure_ascii=False)
    except Exception:
        pass
    return res

def main():
    info = get_active_player()
    if not info:
        print(json.dumps({"active": False}))
        return

    lyrics_data = load_lyrics(info["artist"], info["title"], info["url"])
    synced = lyrics_data.get("synced") or []
    plain = lyrics_data.get("plain") or []

    prev_line = ""
    curr_line = ""
    next_line = ""

    if synced:
        pos = info["pos_ms"] + 250
        idx = -1
        for i, (t_ms, _) in enumerate(synced):
            if t_ms <= pos:
                idx = i
            else:
                break
        if idx < 0:
            curr_line = "···"
            next_line = synced[0][1] if synced else ""
        else:
            prev_line = synced[idx - 1][1] if idx > 0 else ""
            curr_line = synced[idx][1]
            next_line = synced[idx + 1][1] if idx + 1 < len(synced) else ""
    elif plain:
        curr_line = plain[0]
        next_line = plain[1] if len(plain) > 1 else ""

    out = {
        "active": True,
        "playing": info["playing"],
        "artist": info["artist"],
        "title": info["title"],
        "art": info.get("art", ""),
        "pos_ms": info.get("pos_ms", 0),
        "dur_ms": info.get("dur_ms", 0),
        "prev": prev_line,
        "curr": curr_line,
        "next": next_line,
    }
    print(json.dumps(out, ensure_ascii=False))

if __name__ == "__main__":
    main()
