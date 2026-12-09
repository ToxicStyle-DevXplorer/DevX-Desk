#!/usr/bin/env python3
import json
import shutil
import socket
import subprocess
import sys
import os
import signal
import time
import urllib.request
import xml.etree.ElementTree as ET
from datetime import datetime
from pathlib import Path

DATA_DIR = Path.home() / ".local/share/devx-desk/youtube"
SUBS_FILE = DATA_DIR / "subscriptions.json"
HISTORY_FILE = DATA_DIR / "history.json"
CONFIG_FILE = DATA_DIR / "config.json"
KEYBINDS_FILE = DATA_DIR / "keybinds.json"
RECS_CACHE_FILE = DATA_DIR / "recs_cache.json"
DOWNLOAD_DIR = Path.home() / "Videos" / "YouTube"
MPV_SOCK = "/tmp/devx-mpv.sock"
MPV_PID_FILE = Path("/tmp/devx-mpv.pid")
MPV_LOG_FILE = Path("/tmp/devx-mpv.log")

DEFAULT_KEYBINDS = {
    "play": "Return",
    "pip": "P",
    "audio": "A",
    "download": "D",
    "browser": "B",
    "search": "/",
    "pin": "T",
    "toggleSidebar": "[",
    "togglePreview": "]",
}

DATA_DIR.mkdir(parents=True, exist_ok=True)
DOWNLOAD_DIR.mkdir(parents=True, exist_ok=True)


def load_json(path: Path, default):
    if not path.exists():
        return default
    try:
        return json.loads(path.read_text(encoding="utf-8"))
    except Exception:
        return default


def save_json(path: Path, data):
    path.write_text(json.dumps(data, ensure_ascii=False, indent=2), encoding="utf-8")


def find_zen_profile() -> str:
    roots = [
        Path.home() / ".zen",
        Path.home() / ".config/zen",
        Path.home() / ".var/app/app.zen_browser.zen/.zen",
    ]
    best = None
    best_mtime = -1.0
    for root in roots:
        if not root.exists():
            continue
        for db in root.rglob("cookies.sqlite"):
            try:
                mt = db.stat().st_mtime
                if mt > best_mtime:
                    best_mtime = mt
                    best = db.parent
            except OSError:
                pass
    return str(best) if best else ""


def detect_browser() -> str:
    cfg = load_json(CONFIG_FILE, {})
    if cfg.get("browser"):
        return cfg["browser"]
    if find_zen_profile():
        return "zen"
    for name, p in [
        ("firefox", Path.home() / ".mozilla/firefox"),
        ("brave", Path.home() / ".config/BraveSoftware/Brave-Browser"),
        ("chromium", Path.home() / ".config/chromium"),
        ("vivaldi", Path.home() / ".config/vivaldi"),
    ]:
        if p.exists():
            return name
    return "zen"


def cookie_spec(browser: str) -> str:
    if browser == "zen":
        prof = find_zen_profile()
        return f"firefox:{prof}" if prof else "zen"
    return browser


def format_duration(seconds) -> str:
    if not seconds:
        return "LIVE"
    seconds = int(seconds)
    h, rem = divmod(seconds, 3600)
    m, s = divmod(rem, 60)
    return f"{h}:{m:02d}:{s:02d}" if h else f"{m}:{s:02d}"


def parse_yt_dlp_lines(stdout: str) -> list[dict]:
    items = []
    for line in stdout.splitlines():
        if not line.strip():
            continue
        try:
            d = json.loads(line)
        except json.JSONDecodeError:
            continue
        vid = d.get("id", "")
        if not vid or len(vid) != 11:
            continue
        thumbs = d.get("thumbnails") or []
        thumb = thumbs[-1]["url"] if thumbs else f"https://i.ytimg.com/vi/{vid}/hqdefault.jpg"
        items.append({
            "id": vid,
            "title": d.get("title") or "Untitled",
            "channel": d.get("channel") or d.get("uploader") or "YouTube",
            "channelId": d.get("channel_id") or "",
            "channelUrl": d.get("channel_url") or d.get("uploader_url") or "",
            "duration": format_duration(d.get("duration")),
            "url": d.get("webpage_url") or f"https://www.youtube.com/watch?v={vid}",
            "thumbnail": thumb,
            "thumbAlt": f"https://i.ytimg.com/vi/{vid}/2.jpg",
            "published": d.get("upload_date") or "",
            "views": d.get("view_count") or 0,
            "isLocal": False,
        })
    return items


def run_yt_dlp_flat(target: str, limit: int = 24, browser: str = "") -> list[dict]:
    cmd = [
        "yt-dlp",
        "--flat-playlist",
        "--dump-json",
        "--no-warnings",
        "--force-ipv4",
        "--playlist-end",
        str(limit),
    ]
    if browser:
        cmd.extend(["--cookies-from-browser", cookie_spec(browser)])
    cmd.append(target)
    res = subprocess.run(cmd, capture_output=True, text=True, timeout=40)
    if res.returncode != 0 and not res.stdout.strip():
        raise RuntimeError(res.stderr.strip().splitlines()[-1] if res.stderr.strip() else "yt-dlp failed")
    return parse_yt_dlp_lines(res.stdout)


def fetch_rss_feed(channel_id: str, channel_name: str = "") -> list[dict]:
    url = f"https://www.youtube.com/feeds/videos.xml?channel_id={channel_id}"
    req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
    with urllib.request.urlopen(req, timeout=10) as resp:
        xml_data = resp.read()
    ns = {
        "atom": "http://www.w3.org/2005/Atom",
        "yt": "http://www.youtube.com/xml/schemas/2015",
    }
    root = ET.fromstring(xml_data)
    author_el = root.find("atom:title", ns)
    ch_title = channel_name or (author_el.text if author_el is not None else "Channel")
    items = []
    for entry in root.findall("atom:entry", ns)[:12]:
        vid_el = entry.find("yt:videoId", ns)
        title_el = entry.find("atom:title", ns)
        pub_el = entry.find("atom:published", ns)
        if vid_el is None or title_el is None:
            continue
        vid = vid_el.text
        pub_raw = pub_el.text if pub_el is not None else ""
        items.append({
            "id": vid,
            "title": title_el.text or "Untitled",
            "channel": ch_title,
            "channelId": channel_id,
            "channelUrl": f"https://www.youtube.com/channel/{channel_id}",
            "duration": "RSS",
            "url": f"https://www.youtube.com/watch?v={vid}",
            "thumbnail": f"https://i.ytimg.com/vi/{vid}/hqdefault.jpg",
            "thumbAlt": f"https://i.ytimg.com/vi/{vid}/2.jpg",
            "published": pub_raw[:10],
            "publishedSort": pub_raw,
            "views": 0,
            "isLocal": False,
        })
    return items


def list_local_videos() -> list[dict]:
    exts = {".mp4", ".mkv", ".webm", ".mov"}
    files = [p for p in DOWNLOAD_DIR.iterdir() if p.is_file() and p.suffix.lower() in exts]
    files.sort(key=lambda f: f.stat().st_mtime, reverse=True)
    items = []
    for f in files:
        st = f.stat()
        size_mb = st.st_size / (1024 * 1024)
        stem = f.stem
        vid = ""
        title = stem
        if stem.endswith("]") and "[" in stem:
            cand = stem.rsplit("[", 1)[1][:-1]
            if len(cand) == 11:
                vid = cand
                title = stem.rsplit("[", 1)[0].strip()
        items.append({
            "id": vid or f.name,
            "title": title,
            "channel": f"{size_mb:.1f} MB • Local {f.suffix.upper().lstrip('.')}",
            "channelId": "",
            "channelUrl": "",
            "duration": f.suffix.upper().lstrip("."),
            "url": str(f),
            "thumbnail": f"https://i.ytimg.com/vi/{vid}/hqdefault.jpg" if vid else "",
            "thumbAlt": f"https://i.ytimg.com/vi/{vid}/2.jpg" if vid else "",
            "published": datetime.fromtimestamp(st.st_mtime).strftime("%Y-%m-%d %H:%M"),
            "views": 0,
            "isLocal": True,
        })
    return items


def resolve_channel(query: str) -> dict:
    target = query.strip()
    if not target.startswith("http"):
        if not target.startswith("@"):
            target = f"@{target}"
        target = f"https://www.youtube.com/{target}/videos"
    cmd = [
        "yt-dlp", "--flat-playlist", "--dump-single-json",
        "--playlist-items", "1", "--no-warnings", "--force-ipv4", target,
    ]
    res = subprocess.run(cmd, capture_output=True, text=True, timeout=20)
    data = json.loads(res.stdout)
    return {
        "id": data.get("channel_id") or data.get("uploader_id") or "",
        "name": data.get("channel") or data.get("uploader") or data.get("title") or query,
        "url": data.get("channel_url") or target,
    }


def download_video(url: str, quality: str = "1080p", browser: str = "") -> str:
    fmt = "bestvideo[height<=1080]+bestaudio/best[height<=1080]"
    if quality == "720p":
        fmt = "bestvideo[height<=720]+bestaudio/best[height<=720]"
    elif quality == "best":
        fmt = "bestvideo+bestaudio/best"

    cmd = [
        "yt-dlp", "--force-ipv4", "-f", fmt,
        "--merge-output-format", "mp4", "--embed-thumbnail", "--add-metadata",
        "-N", "8", "-o", str(DOWNLOAD_DIR / "%(title)s [%(id)s].%(ext)s"),
        "--print", "after_move:filepath",
        "--cookies-from-browser", cookie_spec(browser),
        url,
    ]
    if shutil.which("aria2c"):
        cmd.extend(["--downloader", "aria2c", "--downloader-args", "aria2c:-x 16 -s 16 -k 1M --min-split-size=1M"])

    res = subprocess.run(cmd, capture_output=True, text=True, timeout=600)
    if res.returncode != 0:
        raise RuntimeError(res.stderr.strip().splitlines()[-1] if res.stderr.strip() else "Download failed")

    filepath = res.stdout.strip().splitlines()[-1] if res.stdout.strip() else str(DOWNLOAD_DIR)
    if shutil.which("notify-send"):
        subprocess.run(["notify-send", "YouTube Downloaded", Path(filepath).name], check=False)
    return filepath



def kill_old_mpv():
    if MPV_PID_FILE.exists():
        try:
            pid = int(MPV_PID_FILE.read_text().strip())
            os.kill(pid, signal.SIGTERM)
            time.sleep(0.15)
        except Exception:
            pass
        MPV_PID_FILE.unlink(missing_ok=True)
    Path(MPV_SOCK).unlink(missing_ok=True)


def launch_mpv(url: str, mode: str, quality: str, title: str):
    kill_old_mpv()
    is_local = not url.startswith("http")
    fmt = "bestvideo[height<=1080]+bestaudio/best[height<=1080]"
    if quality == "720p":
        fmt = "bestvideo[height<=720]+bestaudio/best[height<=720]"
    elif quality == "best":
        fmt = "bestvideo+bestaudio/best"

    cmd = [
        "mpv",
        "--no-config",
        f"--input-ipc-server={MPV_SOCK}",
        "--keep-open=yes",
        "--osd-level=1",
        "--osd-bar=yes",
        "--osd-font=JetBrainsMono Nerd Font",
        "--osd-font-size=26",
        "--hwdec=auto-safe",
        "--cache=yes",
        "--demuxer-max-bytes=150M",
        "--demuxer-readahead-secs=30",
        f"--force-media-title={title}",
    ]
    if mode == "audio":
        cmd.extend(["--no-video", "--force-window=no"])
    else:
        cmd.append("--force-window=immediate")
        if mode == "pip":
            cmd.extend(["--wayland-app-id=mpv-pip", "--no-border", "--ontop", "--geometry=480x270-24-24"])
        else:
            cmd.append("--wayland-app-id=mpv-devx")

    if not is_local:
        cmd.extend(["--ytdl-raw-options=force-ipv4=", f"--ytdl-format={fmt}"])

    cmd.append(url)
    log_f = open(MPV_LOG_FILE, "w", encoding="utf-8")
    proc = subprocess.Popen(cmd, stdout=log_f, stderr=log_f, start_new_session=True)
    MPV_PID_FILE.write_text(str(proc.pid), encoding="utf-8")
    return proc.pid

# --- Адаптированный клиент управления mpv через UNIX-сокет ---
def mpv_ipc(payload: dict) -> dict:
    s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    s.settimeout(0.4)
    s.connect(MPV_SOCK)
    s.sendall((json.dumps(payload) + "\n").encode("utf-8"))
    buf = b""
    while b"\n" not in buf:
        chunk = s.recv(4096)
        if not chunk:
            break
        buf += chunk
    s.close()
    first_line = buf.split(b"\n", 1)[0].decode("utf-8", errors="ignore")
    return json.loads(first_line) if first_line else {}


def mpv_get_prop(prop: str, default=None):
    try:
        res = mpv_ipc({"command": ["get_property", prop]})
        if res.get("error") == "success":
            return res.get("data", default)
    except Exception:
        pass
    return default


def mpv_status() -> dict:
    if not Path(MPV_SOCK).exists():
        return {"running": False}
    try:
        paused = mpv_get_prop("pause")
        if paused is None:
            return {"running": False}
        pos = mpv_get_prop("time-pos", 0.0) or 0.0
        dur = mpv_get_prop("duration", 0.0) or 0.0
        vol = mpv_get_prop("volume", 100.0) or 100.0
        spd = mpv_get_prop("speed", 1.0) or 1.0
        vid = mpv_get_prop("vid", False)
        title = mpv_get_prop("media-title", "mpv") or "mpv"
        return {
            "running": True,
            "paused": bool(paused),
            "pos": float(pos),
            "dur": float(dur),
            "posStr": format_duration(pos),
            "durStr": format_duration(dur),
            "volume": int(round(vol)),
            "speed": round(float(spd), 2),
            "hasVideo": vid not in (False, "no", None),
            "title": str(title),
        }
    except Exception:
        return {"running": False}


def mpv_command(action: str, arg: str = "") -> dict:
    if action == "quit":
        try:
            mpv_ipc({"command": ["quit"]})
        except Exception:
            pass
        kill_old_mpv()
        return {"ok": True, "running": False}

    mapping = {
        "toggle-pause": ["cycle", "pause"],
        "toggle-vid": ["cycle", "vid"],
        "toggle-fs": ["cycle", "fullscreen"],
        "seek": ["seek", float(arg or 0), "relative"],
        "seek-abs": ["seek", float(arg or 0), "absolute"],
        "vol": ["add", "volume", float(arg or 0)],
        "speed": ["set_property", "speed", float(arg or 1.0)],
        "scale": ["add", "window-scale", float(arg or 0)],
    }
    if action not in mapping:
        raise ValueError(f"Unknown mpv action: {action}")
    res = mpv_ipc({"command": mapping[action]})
    return {"ok": res.get("error") == "success", "status": mpv_status()}


def main():
    if len(sys.argv) < 2:
        print(json.dumps({"error": "Missing command"}))
        sys.exit(1)

    cmd = sys.argv[1]
    try:
        if cmd == "play":
            pid = launch_mpv(sys.argv[2], sys.argv[3], sys.argv[4], sys.argv[5] if len(sys.argv) > 5 else "YouTube")
            print(json.dumps({"ok": True, "pid": pid}))

        elif cmd == "mpv-status":
            print(json.dumps(mpv_status(), ensure_ascii=False))

        elif cmd == "mpv-cmd":
            action = sys.argv[2]
            arg = sys.argv[3] if len(sys.argv) > 3 else ""
            print(json.dumps(mpv_command(action, arg), ensure_ascii=False))

        elif cmd == "stream-url":
            url = sys.argv[2]
            cmd_yt = [
                "yt-dlp", "--force-ipv4", "--no-warnings",
                "-g", "-f", "best[ext=mp4][height<=720]/best[height<=720]/best",
                url,
            ]
            res = subprocess.run(cmd_yt, capture_output=True, text=True, timeout=20)
            if res.returncode != 0 or not res.stdout.strip():
                raise RuntimeError(res.stderr.strip().splitlines()[-1] if res.stderr.strip() else "Failed to resolve stream")
            print(json.dumps({"streamUrl": res.stdout.strip().splitlines()[0]}))

        elif cmd == "recs":
            force = len(sys.argv) > 2 and sys.argv[2] == "--refresh"
            browser = detect_browser()
            cache = load_json(RECS_CACHE_FILE, {})
            if (
                not force
                and cache.get("browser") == browser
                and cache.get("limit") == 60
                and (time.time() - cache.get("ts", 0)) < 600
                and cache.get("items")
            ):
                print(json.dumps({"items": cache["items"], "browser": browser, "cached": True}, ensure_ascii=False))
                return
            items = run_yt_dlp_flat("https://www.youtube.com/", 60, browser=browser)
            save_json(RECS_CACHE_FILE, {"ts": time.time(), "browser": browser, "limit": 60, "items": items})
            print(json.dumps({"items": items, "browser": browser, "cached": False}, ensure_ascii=False))

        elif cmd == "local":
            print(json.dumps({"items": list_local_videos()}, ensure_ascii=False))

        elif cmd == "set-browser":
            browser = sys.argv[2].strip().lower()
            cfg = load_json(CONFIG_FILE, {})
            cfg["browser"] = browser
            save_json(CONFIG_FILE, cfg)
            print(json.dumps({"browser": browser}))

        elif cmd == "get-keybinds":
            kb = dict(DEFAULT_KEYBINDS)
            kb.update(load_json(KEYBINDS_FILE, {}))
            print(json.dumps({"keybinds": kb}, ensure_ascii=False))

        elif cmd == "save-keybinds":
            kb = json.loads(sys.argv[2])
            save_json(KEYBINDS_FILE, kb)
            print(json.dumps({"keybinds": kb}, ensure_ascii=False))

        elif cmd == "download":
            url = sys.argv[2]
            quality = sys.argv[3] if len(sys.argv) > 3 else "1080p"
            filepath = download_video(url, quality, browser=detect_browser())
            print(json.dumps({"downloaded": filepath, "filename": Path(filepath).name}, ensure_ascii=False))

        elif cmd == "search":
            query = sys.argv[2]
            limit = int(sys.argv[3]) if len(sys.argv) > 3 else 30
            items = run_yt_dlp_flat(f"ytsearch{limit}:{query}", limit)
            print(json.dumps({"items": items}, ensure_ascii=False))

        elif cmd == "channel":
            url = sys.argv[2]
            limit = int(sys.argv[3]) if len(sys.argv) > 3 else 25
            if not url.endswith("/videos") and "youtube.com/" in url and "/channel/" not in url:
                url = url.rstrip("/") + "/videos"
            items = run_yt_dlp_flat(url, limit)
            print(json.dumps({"items": items}, ensure_ascii=False))

        elif cmd == "feed":
            subs = load_json(SUBS_FILE, [])
            all_items = []
            for sub in subs:
                if sub.get("id", "").startswith("UC"):
                    try:
                        all_items.extend(fetch_rss_feed(sub["id"], sub.get("name", "")))
                    except Exception:
                        pass
            all_items.sort(key=lambda x: x.get("publishedSort", ""), reverse=True)
            print(json.dumps({"items": all_items[:50], "subs": subs, "browser": detect_browser()}, ensure_ascii=False))

        elif cmd == "subs":
            print(json.dumps({"subs": load_json(SUBS_FILE, [])}, ensure_ascii=False))

        elif cmd == "add-sub":
            raw = sys.argv[2]
            subs = load_json(SUBS_FILE, [])
            info = resolve_channel(raw)
            if not info["id"]:
                raise ValueError("Could not resolve channel_id")
            if not any(s["id"] == info["id"] for s in subs):
                subs.append(info)
                save_json(SUBS_FILE, subs)
            print(json.dumps({"subs": subs, "added": info}, ensure_ascii=False))

        elif cmd == "remove-sub":
            ch_id = sys.argv[2]
            subs = [s for s in load_json(SUBS_FILE, []) if s["id"] != ch_id]
            save_json(SUBS_FILE, subs)
            print(json.dumps({"subs": subs}, ensure_ascii=False))

        elif cmd == "history":
            print(json.dumps({"items": load_json(HISTORY_FILE, [])}, ensure_ascii=False))

        elif cmd == "clear-history":
            save_json(HISTORY_FILE, [])
            print(json.dumps({"items": []}))

        elif cmd == "add-history":
            item = json.loads(sys.argv[2])
            hist = [h for h in load_json(HISTORY_FILE, []) if h.get("id") != item.get("id")]
            item["watchedAt"] = datetime.now().strftime("%Y-%m-%d %H:%M")
            hist.insert(0, item)
            save_json(HISTORY_FILE, hist[:60])
            print(json.dumps({"ok": True}))

        else:
            print(json.dumps({"error": f"Unknown command: {cmd}"}))
            sys.exit(1)

    except Exception as e:
        print(json.dumps({"error": str(e)}, ensure_ascii=False))
        sys.exit(1)


if __name__ == "__main__":
    main()
