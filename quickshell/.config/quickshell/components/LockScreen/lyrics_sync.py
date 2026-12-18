#!/usr/bin/env python3
import hashlib
import json
import os
import re
import subprocess
import sys
import time
import urllib.parse
import urllib.request
from bisect import bisect_right

CACHE_DIR = "/tmp/devx-lyrics-cache"
os.makedirs(CACHE_DIR, exist_ok=True)

CLEAN_TITLE_RE = re.compile(
    r"\s*[\(\[](?:Official\s*(?:Music\s*)?Video|Audio|Lyrics?|HD|4K|MV|Visualizer)[\)\]]",
    flags=re.IGNORECASE,
)
TIME_RE = re.compile(r"\[(\d{1,2}):(\d{2})(?:[.,](\d{1,3}))?\]")

# In-memory session caches (zero repeated disk reads / directory walks / HTTP hits)
MEM_LYRICS_CACHE = {}
LOCAL_LRC_INDEX = None


def run_cmd(args, timeout=1.0):
    try:
        res = subprocess.run(args, capture_output=True, text=True, timeout=timeout)
        return res.stdout.strip() if res.returncode == 0 else ""
    except Exception:
        return ""


def get_active_player():
    raw = run_cmd([
        "playerctl", "-a", "metadata", "--format",
        "{{status}}|||{{playerName}}|||{{artist}}|||{{title}}|||{{xesam:url}}|||{{mpris:artUrl}}|||{{mpris:length}}|||{{position}}",
    ])
    if not raw:
        return None
    chosen = None
    fallback = None
    for line in raw.splitlines():
        if "|||" not in line:
            continue
        parts = line.split("|||")
        if len(parts) < 4 or not parts[3].strip():
            continue
        if parts[0].strip() == "Playing":
            chosen = parts
            break
        if fallback is None:
            fallback = parts
    chosen = chosen or fallback
    if not chosen:
        return None

    status = chosen[0].strip()
    player = chosen[1].strip()
    artist = chosen[2].strip()
    title = chosen[3].strip()
    url = chosen[4].strip() if len(chosen) > 4 else ""
    art = chosen[5].strip() if len(chosen) > 5 else ""
    len_raw = chosen[6].strip() if len(chosen) > 6 else ""
    pos_us_raw = chosen[7].strip() if len(chosen) > 7 else ""

    try:
        dur_ms = int(int(len_raw) / 1000) if len_raw else 0
    except Exception:
        dur_ms = 0

    # Fast single-command position via {{position}} (microseconds!), fallback only if empty
    pos_ms = 0
    if pos_us_raw:
        try:
            pos_ms = int(float(pos_us_raw) / 1000.0)
        except Exception:
            pos_ms = 0
    else:
        pos_raw = run_cmd(["playerctl", "-p", player, "position"]) if player else run_cmd(["playerctl", "position"])
        try:
            pos_ms = int(float(pos_raw) * 1000)
        except Exception:
            pos_ms = 0

    clean_title = CLEAN_TITLE_RE.sub("", title).strip()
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
    for line in lrc_text.splitlines():
        matches = list(TIME_RE.finditer(line))
        if not matches:
            continue
        lyric = TIME_RE.sub("", line).strip() or "···"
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
            entries.append(((mins * 60 + secs) * 1000 + ms, lyric))
    entries.sort(key=lambda x: x[0])
    return entries


def _get_lrc_index():
    global LOCAL_LRC_INDEX
    if LOCAL_LRC_INDEX is not None:
        return LOCAL_LRC_INDEX
    idx = []
    music_dir = os.path.expanduser("~/Music")
    if os.path.isdir(music_dir):
        for root, _, files in os.walk(music_dir):
            for fn in files:
                if fn.lower().endswith(".lrc"):
                    idx.append((fn.lower(), os.path.join(root, fn)))
    LOCAL_LRC_INDEX = idx
    return idx


def find_local_lrc(url, title):
    if url.startswith("file://"):
        local_path = urllib.parse.unquote(url[7:])
        base, _ = os.path.splitext(local_path)
        for ext in (".lrc", ".LRC"):
            if os.path.exists(base + ext):
                try:
                    with open(base + ext, "r", encoding="utf-8", errors="ignore") as f:
                        return f.read()
                except Exception:
                    pass
    if title:
        safe = title.lower()
        for fn_low, full_path in _get_lrc_index():
            if safe in fn_low:
                try:
                    with open(full_path, "r", encoding="utf-8", errors="ignore") as f:
                        return f.read()
                except Exception:
                    pass
    return ""


def fetch_lrclib(artist, title):
    headers = {"User-Agent": "DevX-Lock/1.0 (https://github.com)"}
    if artist and title:
        q = urllib.parse.urlencode({"artist_name": artist, "track_name": title})
        try:
            req = urllib.request.Request(f"https://lrclib.net/api/get?{q}", headers=headers)
            with urllib.request.urlopen(req, timeout=2.5) as resp:
                if resp.status == 200:
                    data = json.loads(resp.read().decode("utf-8"))
                    if data.get("syncedLyrics") or data.get("plainLyrics"):
                        return data
        except Exception:
            pass

    query_str = f"{artist} {title}".strip() if artist else title
    if query_str:
        q = urllib.parse.urlencode({"q": query_str})
        try:
            req = urllib.request.Request(f"https://lrclib.net/api/search?{q}", headers=headers)
            with urllib.request.urlopen(req, timeout=2.5) as resp:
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
    raw_key = f"{artist}::{title}".lower()
    if raw_key in MEM_LYRICS_CACHE:
        return MEM_LYRICS_CACHE[raw_key]

    key = hashlib.md5(raw_key.encode("utf-8")).hexdigest()
    cache_file = os.path.join(CACHE_DIR, f"{key}.json")
    if os.path.exists(cache_file):
        try:
            with open(cache_file, "r", encoding="utf-8") as f:
                res = json.load(f)
                res["_times"] = [t for t, _ in (res.get("synced") or [])]
                MEM_LYRICS_CACHE[raw_key] = res
                return res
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

    res["_times"] = [t for t, _ in (res.get("synced") or [])]
    MEM_LYRICS_CACHE[raw_key] = res
    if len(MEM_LYRICS_CACHE) > 64:
        MEM_LYRICS_CACHE.pop(next(iter(MEM_LYRICS_CACHE)))
    return res


def build_payload(info):
    if not info:
        return {"active": False}

    lyrics_data = load_lyrics(info["artist"], info["title"], info["url"])
    synced = lyrics_data.get("synced") or []
    times = lyrics_data.get("_times")
    if times is None:
        times = [t for t, _ in synced]
        lyrics_data["_times"] = times
    plain = lyrics_data.get("plain") or []

    prev_line = ""
    curr_line = ""
    next_line = ""

    if synced:
        # O(log N) binary search instead of O(N) scan
        idx = bisect_right(times, info["pos_ms"] + 250) - 1
        if idx < 0:
            curr_line = "···"
            next_line = synced[0][1]
        else:
            prev_line = synced[idx - 1][1] if idx > 0 else ""
            curr_line = synced[idx][1]
            next_line = synced[idx + 1][1] if idx + 1 < len(synced) else ""
    elif plain:
        curr_line = plain[0]
        next_line = plain[1] if len(plain) > 1 else ""

    return {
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


def run_daemon():
    """Persistent low-CPU daemon: interpolates pos_ms locally in RAM at 250ms,
    queries playerctl in a single call only every ~1.6s (or 2.4s when idle),
    and emits JSON to stdout ONLY when visible state changes."""
    last_json = ""
    info = None
    last_poll_t = 0.0
    anchor_pos_ms = 0
    anchor_t = 0.0

    while True:
        now_t = time.monotonic()
        poll_interval = 1.6 if (info and info.get("playing")) else (1.8 if info else 2.4)

        if (now_t - last_poll_t) >= poll_interval:
            info = get_active_player()
            last_poll_t = now_t
            if info:
                anchor_pos_ms = info["pos_ms"]
                anchor_t = now_t
        elif info and info.get("playing"):
            est = anchor_pos_ms + int((now_t - anchor_t) * 1000)
            if info["dur_ms"] > 0:
                est = min(info["dur_ms"], est)
            info["pos_ms"] = est

        payload = build_payload(info)
        # Quantize pos_ms to 250ms buckets when silent/no progress bar change isn't needed to cut chatter
        encoded = json.dumps(payload, ensure_ascii=False)
        if encoded != last_json:
            sys.stdout.write(encoded + "\n")
            sys.stdout.flush()
            last_json = encoded

        time.sleep(0.25 if (info and info.get("playing")) else 0.8)


def main():
    if "--daemon" in sys.argv:
        try:
            run_daemon()
        except KeyboardInterrupt:
            return
    else:
        print(json.dumps(build_payload(get_active_player()), ensure_ascii=False))


if __name__ == "__main__":
    main()
