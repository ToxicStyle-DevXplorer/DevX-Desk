#!/usr/bin/env python3
"""DevX DENPA bridge. One JSON response per invocation, no shell interpolation."""

import concurrent.futures as futures
import datetime as dt
import fcntl
import itertools
import json
import os
from pathlib import Path
import re
import shutil
import socket
import subprocess
import sys
import tempfile
from urllib.parse import urljoin, urlsplit
from urllib.request import Request, urlopen

HOME = Path.home()
STATE = Path(os.getenv("XDG_STATE_HOME", HOME / ".local/state")) / "devx-denpa"
CONFIG = Path(os.getenv("XDG_CONFIG_HOME", HOME / ".config")) / "quickshell"
MEDIA = Path(os.getenv("DENPA_VIDEO_DIR", HOME / "Videos/Denpa"))
SERVER = os.getenv("SUWAYOMI_URL", "http://127.0.0.1:4567").rstrip("/")
ANI = "https://graphql.anilist.co"
SOCK = str(Path(os.getenv("XDG_RUNTIME_DIR", STATE)) / "denpa-mpv.sock")
FIELDS = """id title { english romaji native } coverImage { large } bannerImage
siteUrl seasonYear episodes nextAiringEpisode { episode airingAt }
streamingEpisodes { title url site thumbnail }"""
CH = "id name chapterNumber sourceOrder isRead lastPageRead pageCount"


def read(path, default):
    try:
        return json.loads(path.read_text())
    except (ValueError, OSError):
        return default


def load(key, default=None):
    return read(STATE / (key + ".json"), default if default is not None else [])


def update(key, change, default=None):
    STATE.mkdir(mode=0o700, parents=True, exist_ok=True)
    with (STATE / (key + ".lock")).open("a") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        data = change(load(key, default))
        with tempfile.NamedTemporaryFile("w", dir=STATE, delete=False) as out:
            json.dump(data, out, ensure_ascii=False)
        os.replace(out.name, STATE / (key + ".json"))
        return data


def request(url, body=None, method=None):
    payload = None if body is None else json.dumps(body).encode()
    req = Request(
        url,
        payload,
        {
            "Content-Type": "application/json",
            "Accept": "application/json",
            "User-Agent": "DevX-Denpa/1.0",
        },
        method=method,
    )
    with urlopen(req, timeout=12) as resp:
        return json.loads(resp.read() or b"{}")


def gql(url, query, **variables):
    result = request(url, {"query": query, "variables": variables})
    if result.get("errors"):
        raise ValueError(result["errors"][0]["message"])
    return result["data"]


def clock(seconds):
    m, s = divmod(int(seconds or 0), 60)
    return f"{m//60}:{m%60:02}:{s:02}" if m >= 60 else f"{m}:{s:02}"


def card(kind, ident, title, url, **extra):
    data = dict(
        id=str(ident),
        title=title or "—",
        channel="",
        thumbnail="",
        thumbAlt="",
        duration="",
        published="",
        url=url,
        universe=kind,
        badge="",
        progress=0,
        isLocal=False,
    )
    data.update(extra)
    return data


def anime(query="", day=None):
    if day is not None:
        today = dt.date.today()
        start = today + dt.timedelta(days=(int(day) - today.weekday()) % 7)
        epoch = lambda date: int(dt.datetime.combine(date, dt.time()).timestamp())
        data = gql(
            ANI,
            """query($lo:Int!,$hi:Int!){Page(perPage:50){
        airingSchedules(airingAt_greater:$lo,airingAt_lesser:$hi,sort:TIME){
        airingAt episode media{isAdult """ + FIELDS + "}}}}",
            lo=epoch(start) - 1,
            hi=epoch(start + dt.timedelta(days=1)),
        )
        rows = data["Page"]["airingSchedules"]
    else:
        head = "query($q:String!)" if query else "query"
        sort = "search:$q,sort:SEARCH_MATCH" if query else "sort:TRENDING_DESC"
        data = gql(
            ANI,
            head
            + "{Page(perPage:30){media(type:ANIME,isAdult:false,"
            + sort
            + "){"
            + FIELDS
            + "}}}",
            **({"q": query} if query else {}),
        )
        rows = [{"media": m} for m in data["Page"]["media"]]
    items = []
    sources = read(CONFIG / "denpa-anime.json", {})
    progress = load("progress", {})
    for row in rows:
        m = row["media"]
        if not m or m.get("isAdult"):
            continue
        ident = str(m["id"])
        title = m["title"]
        links = list(sources.get(ident, [])) or [
            e for e in m.get("streamingEpisodes") or [] if e.get("url")
        ]
        for i, e in enumerate(links):
            e.setdefault("title", "EP. " + str(i + 1))
        ep = row.get("episode")
        if ep:
            links.sort(
                key=lambda link: not bool(
                    re.search(r"(?<!\d)" + str(ep) + r"(?!\d)", link["title"] or "")
                )
            )
        when = (
            dt.datetime.fromtimestamp(row["airingAt"]).strftime("%a %H:%M")
            if row.get("airingAt")
            else ""
        )
        badge = (
            "EP." + str(ep)
            if ep
            else (str(m["episodes"]) + " EP" if m.get("episodes") else "SERIES")
        )
        items.append(
            card(
                "anime",
                ident,
                title.get("english") or title.get("romaji") or title["native"],
                m["siteUrl"],
                channel=when or "AniList",
                thumbnail=m["coverImage"]["large"],
                thumbAlt=m.get("bannerImage") or "",
                duration=badge,
                badge=badge,
                published=str(m.get("seasonYear") or ""),
                episodes=links,
                progress=progress.get(ident, 0),
            )
        )
    return items


def local_url(path):
    return urljoin(SERVER + "/", path or "")


def classification(m):
    src = m.get("source") or {}
    tags = [m.get(k) for k in ("genre", "genres", "tags", "sourceName")]
    tags.extend([src.get("name"), src.get("lang")] if isinstance(src, dict) else [src])
    return (
        "manhwa"
        if re.search(
            r"manhwa|webtoon|korean|long[ _-]*strip|웹툰|\bko\b", str(tags), re.I
        )
        else "manga"
    )


def book(m):
    ident = str(m["id"])
    chapters = m.get("chapters") or {}
    total = int(m.get("chapterCount") or chapters.get("totalCount") or 0)
    unread = int(m.get("unreadCount", total))
    done = max(0, total - unread)
    kind = classification(m)
    return card(
        kind,
        ident,
        m["title"],
        local_url("/manga/" + ident),
        channel=m.get("author") or "Suwayomi",
        thumbnail=local_url(
            m.get("thumbnailUrl") or "/api/v1/manga/" + ident + "/thumbnail"
        ),
        duration=f"CH. {done} / {total}",
        badge="웹툰" if kind == "manhwa" else "MANGA",
        progress=done / total if total else 0,
        unread=unread,
        total=total,
    )


def suwa(action, *args):
    api = SERVER + "/api/v1"

    def graph(query, **kw):
        return gql(SERVER + "/api/graphql", query, **kw)

    def rows(obj):
        return (
            obj if isinstance(obj, list) else obj.get("nodes", obj.get("mangaList", []))
        )

    def rest(path, **kw):
        return request(api + path, **kw)

    def rest_library():
        cats = rows(rest("/category"))
        return [
            m
            for c in (cats or [{"id": 0}])
            for m in rows(rest(f"/category/{int(c['id'])}"))
        ]

    if action == "library":
        try:
            raw = []
            while True:
                page = graph(
                    """query($offset:Int!){mangas(first:100,offset:$offset,filter:{inLibrary:{equalTo:true}}){
                nodes{id title author genre source{name lang} thumbnailUrl unreadCount chapters{totalCount}}}}""",
                    offset=len(raw),
                )["mangas"]["nodes"]
                if raw and page and raw[-1]["id"] == page[-1]["id"]:
                    break
                raw.extend(page)
                if len(page) < 100:
                    break
        except (ValueError, KeyError):
            try:
                raw = graph(
                    """query {mangas(filter:{inLibrary:{equalTo:true}}){
                nodes{id title author genre thumbnailUrl chapters{totalCount nodes{isRead}}}}}"""
                )["mangas"]["nodes"]
                for title in raw:
                    chapter_data = title["chapters"]
                    title["unreadCount"] = sum(
                        not ch["isRead"] for ch in chapter_data["nodes"]
                    )
            except (ValueError, KeyError, OSError):
                raw = rest_library()
        except OSError:
            raw = rest_library()
        return {"items": [book(m) for m in {m["id"]: m for m in raw}.values()]}
    ident = int(args[0])
    if action == "chapters":
        try:
            data = graph(
                "query($id:Int!){manga(id:$id){chapters{nodes{" + CH + "}}}}", id=ident
            )
            raw = data["manga"]["chapters"]["nodes"]
            if not raw:
                raw = graph(
                    "mutation($id:Int!){fetchChapters(input:{mangaId:$id}){chapters{"
                    + CH
                    + "}}}",
                    id=ident,
                )["fetchChapters"]["chapters"]
        except (ValueError, KeyError, OSError, TypeError):
            raw = rows(rest(f"/manga/{ident}/chapters"))
        result, mapping = [], {}
        for i, ch in enumerate(raw):
            idx = int(ch.get("index", ch.get("sourceOrder", i + 1)))
            cid = str(ch.get("id") or -(ident * 1000000 + idx))
            mapping[cid] = [ident, idx]
            result.append(
                dict(
                    id=cid,
                    title=ch.get("name") or f"Chapter {idx}",
                    read=bool(ch.get("isRead", ch.get("read", False))),
                    order=float(ch.get("chapterNumber") or idx),
                    last=int(ch.get("lastPageRead") or 0),
                )
            )
        update("chapters", lambda old: {**old, **mapping}, {})
        return {"items": sorted(result, key=lambda x: x["order"])}
    if action not in ("pages", "mark-read", "progress"):
        raise ValueError("Unknown reader action")
    mark = action == "mark-read"
    page = max(0, int(args[1])) if len(args) > 1 else 0
    try:
        if ident < 0:
            raise ValueError("REST chapter")
        if action == "pages":
            result = graph(
                "mutation($id:Int!){fetchChapterPages(input:{chapterId:$id}){pages}}",
                id=ident,
            )
            return {
                "pages": [local_url(x) for x in result["fetchChapterPages"]["pages"]]
            }
        patch = {"lastPageRead": page}
        if mark:
            patch["isRead"] = True
        graph(
            "mutation($input:UpdateChapterInput!){updateChapter(input:$input){chapter{id}}}",
            input={"id": ident, "patch": patch},
        )
    except (ValueError, KeyError, OSError) as error:
        mapping = load("chapters", {}).get(str(ident))
        if not mapping:
            raise error
        path = "/manga/%d/chapter/%d" % tuple(mapping)
        if action == "pages":
            count = int(rest(path)["pageCount"])
            return {"pages": [api + path + "/page/" + str(i) for i in range(count)]}
        patch = {"lastPageRead": page}
        if mark:
            patch["read"] = True
        rest(path, body=patch, method="PATCH")
    return {"ok": True}


def yt(*args, timeout=30):
    proc = subprocess.run(
        [
            "yt-dlp",
            "--ignore-config",
            "--no-warnings",
            "--socket-timeout",
            "8",
            "--retries",
            "1",
            *args,
        ],
        text=True,
        capture_output=True,
        timeout=timeout,
    )
    if proc.returncode and not proc.stdout.strip():
        raise ValueError(proc.stderr.strip()[-260:] or "yt-dlp failed")
    return proc.stdout.strip()


def web(url):
    if urlsplit(url).scheme not in ("http", "https"):
        raise ValueError("Expected an HTTP(S) media link")
    return url


def youtube(target, count=25):
    raw = yt("--flat-playlist", "--playlist-end", str(count), "-j", "--", target)
    items = []
    for line in raw.splitlines():
        m = json.loads(line)
        ident = m["id"]
        base = "https://i.ytimg.com/vi/" + ident
        items.append(
            card(
                "youtube",
                ident,
                m.get("title"),
                "https://www.youtube.com/watch?v=" + ident,
                channel=m.get("channel") or m.get("uploader") or "YouTube",
                thumbnail=base + "/hqdefault.jpg",
                thumbAlt=base + "/mq2.jpg",
                duration=(
                    clock(m["duration"])
                    if m.get("duration")
                    else "LIVE" if m.get("is_live") else ""
                ),
                published=m.get("upload_date") or "",
                badge=(
                    "1080P60"
                    if m.get("height") == 1080 and (m.get("fps") or 0) >= 60
                    else "SUBS" if target.startswith("http") else "RAW!"
                ),
            )
        )
    return items


def recommendations(refresh=False):
    history = load("history")
    seed = next(
        (
            v["channel"]
            for v in history
            if v.get("universe") == "youtube" and v.get("channel")
        ),
        None,
    )
    if not seed and load("subs"):
        seed = load("subs")[0]["title"]
    target = "ytsearch24:" + (seed or "creative technology music animation")
    if refresh:
        target = target.replace("ytsearch24", "ytsearchdate24")
    return youtube(target)


def mix(query=""):
    calls = [
        lambda: youtube("ytsearch20:" + query) if query else recommendations(),
        lambda: anime(query),
        lambda: [
            m
            for m in suwa("library")["items"]
            if (m["unread"] or not m["total"])
            and query.casefold() in m["title"].casefold()
        ],
    ]
    groups, errors = [], []
    with futures.ThreadPoolExecutor(3) as pool:
        jobs = [pool.submit(f) for f in calls]
        for name, job in zip(("YouTube", "AniList", "Suwayomi"), jobs):
            try:
                groups.append(job.result())
            except Exception as e:
                errors.append(name + " • " + str(e)[:80])
    return {
        "items": [x for row in itertools.zip_longest(*groups) for x in row if x],
        "warnings": errors,
    }


def ipc(*cmd):
    with socket.socket(socket.AF_UNIX) as sock:
        sock.settimeout(1)
        sock.connect(SOCK)
        sock.sendall((json.dumps({"command": cmd, "request_id": 1}) + "\n").encode())
        with sock.makefile("rb") as stream:
            for line in stream:
                msg = json.loads(line)
                if msg.get("request_id") == 1:
                    return msg.get("data")


def status():
    try:

        def prop(key, default):
            value = ipc("get_property", key)
            return default if value is None else value

        pos = prop("time-pos", 0)
        dur = prop("duration", 0)
        return dict(
            running=True,
            paused=prop("pause", False),
            pos=pos,
            dur=dur,
            posStr=clock(pos),
            durStr=clock(dur),
            volume=prop("volume", 100),
            speed=prop("speed", 1),
            hasVideo=bool(prop("vid", False)),
            title=prop("media-title", ""),
        )
    except OSError:
        return {"running": False}


def media(command, url, *args):
    height = {"720p": 720, "1080p": 1080, "best": 4320}.get(
        args[1 if command == "play" else 0] if args else "", 1080
    )
    if url.startswith("/"):
        p = Path(url).resolve()
        if MEDIA.resolve() not in p.parents or not p.is_file():
            raise ValueError("Unsupported local file")
    else:
        web(url)
    if command == "stream-url":
        if urlsplit(url).path.lower().endswith((".mp4", ".webm", ".m3u8")):
            return {"streamUrl": url}
        output = yt(
            "--no-playlist",
            "-f",
            f"best[height<={height}][ext=mp4]/best[height<={height}]/best",
            "-g",
            "--",
            url,
        )
        return {"streamUrl": web(output.splitlines()[0])}
    fmt = f"bestvideo[height<={height}]+bestaudio/best[height<={height}]"
    if command == "download":
        MEDIA.mkdir(parents=True, exist_ok=True)
        path = yt(
            "--no-playlist",
            "-f",
            f"bv[ext=mp4][height<=?{height}]+ba[ext=m4a]/b[ext=mp4][height<=?{height}]",
            "--merge-output-format",
            "mp4",
            "--print",
            "after_move:filepath",
            "-o",
            str(MEDIA / "%(title).150B [%(id)s].%(ext)s"),
            "--",
            url,
            timeout=7200,
        )
        return {"filename": path}
    mode, quality, title, *track = args
    opts = [
        "mpv",
        "--input-ipc-server=" + SOCK,
        "--force-media-title=" + title,
        "--ytdl-format=" + fmt,
    ]
    if mode == "pip":
        opts += ["--ontop", "--no-border", "--geometry=32%+20+20"]
    if mode == "audio":
        opts += ["--no-video", "--ytdl-format=bestaudio/best"]
    if mode == "anime4k":
        shaders = os.getenv("ANIME4K_SHADERS", "")
        if not shaders or not all(Path(s).is_file() for s in shaders.split(":")):
            raise ValueError("Set ANIME4K_SHADERS to installed .glsl paths")
        opts += ["--vo=gpu-next", "--glsl-shaders=" + shaders]
    if track and track[0] in ("sub", "dub"):
        opts += (
            ["--alang=jpn,ja", "--slang=rus,eng"]
            if track[0] == "sub"
            else ["--alang=rus,eng", "--sid=no"]
        )
    if not shutil.which("mpv"):
        raise ValueError("mpv not installed")
    if status()["running"]:
        ipc("quit")
        import time

        for _ in range(40):
            if not Path(SOCK).exists():
                break
            time.sleep(0.025)
    subprocess.Popen(
        opts + ["--", url],
        stdin=subprocess.DEVNULL,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
        start_new_session=True,
    )
    return {"ok": True}


def main(command, *args):
    arg = args[0] if args else ""
    if command.startswith("suwayomi-"):
        try:
            return suwa(command[9:], *args)
        except OSError as e:
            if getattr(e, "code", None):
                raise ValueError("Suwayomi HTTP " + str(e.code)) from e
            return {"offline": True, "items": []}
    if command == "anime-feed":
        return {"items": anime()}
    if command == "anime-search":
        return {"items": anime(arg)}
    if command == "anime-schedule":
        return {"items": anime(day=arg or dt.date.today().weekday())}
    if command == "anime-progress":
        update("progress", lambda old: {**old, arg: float(args[1])}, {})
        return {"ok": True}
    if command == "denpa-mix":
        return mix(arg)
    if command in ("download", "play", "stream-url"):
        return media(command, *args)
    if command == "mpv-status":
        return status()
    if command == "mpv-cmd":
        val = float(args[1]) if len(args) > 1 else 0
        cmd = {
            "quit": ["quit"],
            "toggle-pause": ["cycle", "pause"],
            "seek": ["seek", val, "relative"],
            "seek-abs": ["seek", val, "absolute"],
            "speed": ["set_property", "speed", val],
        }[arg]
        ipc(*cmd)
        return {"status": status()}
    if command == "recs":
        return {
            "items": recommendations("--refresh" in args),
            "browser": load("browser", "default"),
        }
    if command in ("search", "channel"):
        count = min(50, int(args[1]) if len(args) > 1 else 25)
        return {
            "items": youtube(
                "ytsearch%d:" % count + arg if command == "search" else web(arg), count
            )
        }
    if command == "local":
        files = sorted(
            (
                p
                for p in MEDIA.glob("*")
                if p.suffix.lower() in (".mp4", ".webm", ".mkv")
            ),
            key=lambda p: p.stat().st_mtime,
            reverse=True,
        )
        return {
            "items": [
                card(
                    "youtube",
                    p.stem,
                    p.stem,
                    str(p),
                    channel="Local",
                    badge="LOCAL",
                    isLocal=True,
                )
                for p in files
            ]
        }
    if command == "add-sub":
        url = arg if "://" in arg else "https://www.youtube.com/@" + arg.lstrip("@")
        if urlsplit(web(url)).hostname not in (
            "www.youtube.com",
            "youtube.com",
            "m.youtube.com",
        ):
            raise ValueError("Enter YouTube channel or @handle")
        url = re.sub(r"/(videos|shorts|streams)$", "", url.rstrip("/")) + "/videos"
        first = json.loads(
            yt("--flat-playlist", "--playlist-end", "1", "-J", "--", url)
        )
        sub = {
            "id": first.get("channel_id") or url,
            "url": url,
            "title": first.get("channel") or first.get("title") or arg,
        }
        sub["name"] = sub["title"]
        return {
            "subs": update(
                "subs", lambda old: [sub] + [s for s in old if s["id"] != sub["id"]]
            )
        }
    if command == "remove-sub":
        return {"subs": update("subs", lambda old: [s for s in old if s["id"] != arg])}
    if command == "subs":
        return {"subs": load("subs"), "browser": load("browser", "default")}
    if command == "feed":
        subs = load("subs")
        with futures.ThreadPoolExecutor(4) as pool:
            jobs = [pool.submit(youtube, s["url"], 5) for s in subs]
            items = [v for job in jobs if not job.exception() for v in job.result()]
        return {"items": items, "subs": subs}
    if command == "set-browser":
        if arg not in ("default", "firefox", "zen", "brave", "chromium", "vivaldi"):
            raise ValueError("Unsupported browser")
        update("browser", lambda _: arg)
        return {"ok": True}
    if command == "add-history":
        video = json.loads(arg)
        update(
            "history",
            lambda old: ([video] + [v for v in old if v["url"] != video["url"]])[:150],
        )
        return {"ok": True}
    if command == "clear-history":
        update("history", lambda _: [])
        return {"ok": True}
    if command == "history":
        return {"items": load("history")}
    if command == "save-keybinds":
        update("keys", lambda _: json.loads(arg))
        return {"ok": True}
    if command == "get-keybinds":
        return {"keybinds": load("keys", {}) or None}
    raise ValueError("Unknown command: " + command)


if __name__ == "__main__":
    STATE.mkdir(mode=0o700, parents=True, exist_ok=True)
    try:
        response = main(*sys.argv[1:])
    except Exception as exc:
        response = {"error": str(exc)[:300], "items": []}
    print(json.dumps(response, ensure_ascii=False))
