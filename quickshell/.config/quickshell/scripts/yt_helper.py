#!/usr/bin/env python3
"""DevX DENPA bridge. One JSON response per invocation, no shell interpolation."""

import base64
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
from urllib.parse import parse_qsl, urlencode, urljoin, urlsplit, urlunsplit
from urllib.request import Request, urlopen
import uuid

HOME = Path.home()
STATE = Path(os.getenv("XDG_STATE_HOME", HOME / ".local/state")) / "devx-denpa"
CONFIG = Path(os.getenv("XDG_CONFIG_HOME", HOME / ".config")) / "quickshell"
MEDIA = Path(os.getenv("DENPA_VIDEO_DIR", HOME / "Videos/Denpa"))
SERVER = os.getenv("SUWAYOMI_URL", "http://127.0.0.1:4567").rstrip("/")
SUWAYOMI_TOKEN = os.getenv("SUWAYOMI_TOKEN", "").strip()
SUWAYOMI_USER = os.getenv("SUWAYOMI_USER", "").strip()
SUWAYOMI_PASS = os.getenv("SUWAYOMI_PASS", "")
JELLYFIN_CFG = CONFIG / "denpa-jellyfin.json"
DRM_HOSTS = ("crunchyroll.com", "hidive.com", "hulu.com", "netflix.com", "funimation.com")
ANI = "https://graphql.anilist.co"
SOCK = str(Path(os.getenv("XDG_RUNTIME_DIR", STATE)) / "denpa-mpv.sock")
FIELDS = """id status title { english romaji native } coverImage { large } bannerImage
siteUrl seasonYear episodes nextAiringEpisode { episode airingAt }
trailer { id site }
streamingEpisodes { title url site thumbnail }"""
CH = "id name chapterNumber sourceOrder isRead isBookmarked isDownloaded lastPageRead pageCount"
EXT_FIELDS = "pkgName name iconUrl versionName versionCode lang isNsfw isInstalled hasUpdate isObsolete"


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


def auth_headers(url):
    if not url.startswith(SERVER):
        return {}
    if SUWAYOMI_TOKEN:
        return {"Authorization": "Bearer " + SUWAYOMI_TOKEN}
    if SUWAYOMI_USER:
        raw = f"{SUWAYOMI_USER}:{SUWAYOMI_PASS}".encode("utf-8")
        return {"Authorization": "Basic " + base64.b64encode(raw).decode("ascii")}
    return {}


def request(url, body=None, method=None):
    payload = None if body is None else json.dumps(body).encode()
    headers = {
        "Content-Type": "application/json",
        "Accept": "application/json",
        "User-Agent": "DevX-Denpa/1.0",
    }
    headers.update(auth_headers(url))
    req = Request(url, payload, headers, method=method)
    with urlopen(req, timeout=15) as resp:
        return json.loads(resp.read() or b"{}")


def gql_upload(url, query, variables, file_var, file_path):
    """GraphQL multipart upload (spec 2.0) for Suwayomi installExternalExtension."""
    boundary = "----DevXDenpa" + uuid.uuid4().hex
    p = Path(file_path)
    if not p.is_file():
        raise ValueError("APK file not found: " + str(p))
    file_bytes = p.read_bytes()
    operations = json.dumps({"query": query, "variables": variables})
    file_map = json.dumps({"0": [f"variables.{file_var}"]})

    parts = []
    for name, value in (("operations", operations), ("map", file_map)):
        parts.append(
            (
                f"--{boundary}\r\n"
                f'Content-Disposition: form-data; name="{name}"\r\n\r\n'
                f"{value}\r\n"
            ).encode("utf-8")
        )
    parts.append(
        (
            f"--{boundary}\r\n"
            f'Content-Disposition: form-data; name="0"; filename="{p.name}"\r\n'
            f"Content-Type: application/vnd.android.package-archive\r\n\r\n"
        ).encode("utf-8")
    )
    parts.append(file_bytes)
    parts.append(f"\r\n--{boundary}--\r\n".encode("utf-8"))
    body = b"".join(parts)

    headers = {
        "Content-Type": f"multipart/form-data; boundary={boundary}",
        "Accept": "application/json",
        "User-Agent": "DevX-Denpa/1.0",
    }
    headers.update(auth_headers(url))
    req = Request(url, body, headers, method="POST")
    with urlopen(req, timeout=60) as resp:
        result = json.loads(resp.read() or b"{}")
    if result.get("errors"):
        raise ValueError(result["errors"][0]["message"])
    return result["data"]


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


VIDEO_EXTS = (".mp4", ".mkv", ".webm", ".m4v")


def _norm_key(text):
    return re.sub(r"[^a-z0-9а-яё]+", "", (text or "").casefold())


def _natural_key(path):
    return [
        int(tok) if tok.isdigit() else tok.casefold()
        for tok in re.split(r"(\d+)", path.stem)
    ]


def _index_local_anime():
    if not MEDIA.is_dir():
        return {}
    index = {}
    for entry in sorted(MEDIA.iterdir()):
        if not entry.is_dir():
            continue
        files = sorted(
            (f for f in entry.iterdir() if f.is_file() and f.suffix.lower() in VIDEO_EXTS),
            key=_natural_key,
        )
        if not files:
            continue
        eps = [
            {
                "title": f"EP. {i + 1:02d} • {f.stem[:36]}",
                "url": str(f.resolve()),
                "isLocal": True,
            }
            for i, f in enumerate(files)
        ]
        index[_norm_key(entry.name)] = eps
        if entry.name.isdigit():
            index[entry.name] = eps
    return index


def _match_local_anime(local_index, ident, title_obj):
    if not local_index:
        return []
    if ident in local_index:
        return [dict(e) for e in local_index[ident]]
    candidates = [
        _norm_key(title_obj.get(k))
        for k in ("english", "romaji", "native")
        if title_obj.get(k)
    ]
    for c in candidates:
        if c and c in local_index:
            return [dict(e) for e in local_index[c]]
    for c in candidates:
        if len(c) < 6:
            continue
        for key, eps in local_index.items():
            if len(key) >= 6 and (c in key or key in c):
                return [dict(e) for e in eps]
    return []


def jellyfin_cfg():
    cfg = read(JELLYFIN_CFG, {})
    url = (os.getenv("JELLYFIN_URL") or (cfg.get("url") if isinstance(cfg, dict) else "") or "").strip().rstrip("/")
    key = (os.getenv("JELLYFIN_API_KEY") or (cfg.get("apiKey") if isinstance(cfg, dict) else "") or "").strip()
    return url, key


def _strip_api_key(u):
    if not isinstance(u, str) or not u or u.startswith("/"):
        return u
    try:
        parts = urlsplit(u)
    except ValueError:
        return u
    if not parts.query:
        return u
    q = [(k, v) for k, v in parse_qsl(parts.query, keep_blank_values=True) if k.lower() not in ("api_key", "x-emby-token")]
    return urlunsplit((parts.scheme, parts.netloc, parts.path, urlencode(q), parts.fragment))


def _is_jellyfin_url(u):
    if not isinstance(u, str) or not u:
        return False
    jf_url, _ = jellyfin_cfg()
    if not jf_url:
        return False
    if u.startswith(jf_url + "/"):
        return True
    try:
        pu = urlsplit(u)
        pj = urlsplit(jf_url)
        return bool(pj.netloc and pu.scheme == pj.scheme and pu.netloc == pj.netloc)
    except ValueError:
        return False


def _sanitize_video_obj(obj):
    if not isinstance(obj, dict):
        return obj
    clean = dict(obj)
    for field in ("url", "sub", "dub", "streamUrl"):
        if isinstance(clean.get(field), str):
            clean[field] = _strip_api_key(clean[field])
    if isinstance(clean.get("episodes"), list):
        clean["episodes"] = [_sanitize_video_obj(e) for e in clean["episodes"]]
    return clean


def _make_secret_fd(content):
    tf = tempfile.TemporaryFile(mode="w+", encoding="utf-8")
    tf.write(content)
    tf.flush()
    tf.seek(0)
    return tf


def jf_request(path):
    url, key = jellyfin_cfg()
    if not url or not key:
        return None
    req = Request(
        url + path,
        headers={
            "Accept": "application/json",
            "Authorization": f'MediaBrowser Client="DevX-Denpa", Device="Desktop", DeviceId="devx-denpa", Version="1.0", Token="{key}"',
            "X-Emby-Token": key,
            "User-Agent": "DevX-Denpa/1.0",
        },
    )
    with urlopen(req, timeout=6) as resp:
        return json.loads(resp.read() or b"{}")


def _index_jellyfin_anime():
    url, key = jellyfin_cfg()
    if not url or not key:
        return {}
    try:
        data = jf_request(
            "/Items?IncludeItemTypes=Series&Recursive=true&Fields=ProviderIds,OriginalTitle"
        )
    except Exception:
        return {}
    index = {}
    for s in (data or {}).get("Items") or []:
        sid = s.get("Id")
        if not sid:
            continue
        pids = s.get("ProviderIds") or {}
        anilist_id = pids.get("AniList") or pids.get("Anilist") or pids.get("anilist")
        if anilist_id:
            index["id:" + str(anilist_id).strip()] = sid
        for field in ("Name", "OriginalTitle"):
            nk = _norm_key(s.get(field))
            if nk:
                index[nk] = sid
    return index


def _match_jellyfin_series(jf_index, ident, title_obj):
    if not jf_index:
        return None
    if ("id:" + ident) in jf_index:
        return jf_index["id:" + ident]
    candidates = [
        _norm_key(title_obj.get(k))
        for k in ("english", "romaji", "native")
        if title_obj.get(k)
    ]
    for c in candidates:
        if c and c in jf_index:
            return jf_index[c]
    for c in candidates:
        if len(c) < 6:
            continue
        for key, sid in jf_index.items():
            if key.startswith("id:"):
                continue
            if len(key) >= 6 and (c in key or key in c):
                return sid
    return None


def _jellyfin_episodes(series_id):
    url, key = jellyfin_cfg()
    if not url or not key or not series_id:
        return []
    try:
        data = jf_request(
            f"/Shows/{series_id}/Episodes?Fields=IndexNumber,ParentIndexNumber"
        )
    except Exception:
        return []
    eps = []
    for i, ep in enumerate((data or {}).get("Items") or [], 1):
        eid = ep.get("Id")
        if not eid:
            continue
        num = ep.get("IndexNumber") or i
        name = ep.get("Name") or ""
        label = f"EP. {int(num):02d}" + (f" • {name[:36]}" if name else "")
        stream_url = f"{url}/Videos/{eid}/stream?static=true"
        eps.append({"title": label, "url": stream_url, "source": "jellyfin"})
    return eps


def _is_drm_url(u):
    host = (urlsplit(u or "").hostname or "").lower()
    return any(host == d or host.endswith("." + d) for d in DRM_HOSTS)


def save_anime_sources(data):
    CONFIG.mkdir(parents=True, exist_ok=True)
    target = CONFIG / "denpa-anime.json"
    with tempfile.NamedTemporaryFile("w", dir=CONFIG, delete=False) as out:
        json.dump(data, out, ensure_ascii=False, indent=2)
    os.replace(out.name, target)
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
    local_index = _index_local_anime()
    jf_index = _index_jellyfin_anime()
    jf_cache = {}
    progress = load("progress", {})
    for row in rows:
        m = row["media"]
        if not m or m.get("isAdult"):
            continue
        ident = str(m["id"])
        title = m["title"]
        jf_links = []
        if not sources.get(ident) and jf_index:
            sid = _match_jellyfin_series(jf_index, ident, title)
            if sid:
                if sid not in jf_cache:
                    jf_cache[sid] = _jellyfin_episodes(sid)
                jf_links = [dict(e) for e in jf_cache[sid]]
        links = (
            [dict(e) for e in sources.get(ident, []) if isinstance(e, dict)]
            or jf_links
            or _match_local_anime(local_index, ident, title)
            or [
                dict(e)
                for e in (m.get("streamingEpisodes") or [])
                if e.get("url") and not _is_drm_url(e.get("url"))
            ]
        )
        if not links:
            tr = m.get("trailer") or {}
            if tr.get("site") == "youtube" and tr.get("id"):
                links = [
                    {
                        "title": "TRAILER (YouTube)",
                        "url": "https://www.youtube.com/watch?v=" + str(tr["id"]),
                        "isTrailer": True,
                    }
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
        st = m.get("status") or ""
        total_ep = m.get("episodes")
        total_str = str(total_ep) if total_ep else "?"
        nxt = m.get("nextAiringEpisode") or {}
        if ep:
            badge = f"EP.{ep} / {total_str}"
        elif st == "NOT_YET_RELEASED":
            badge = f"? / {total_str}"
        elif st == "RELEASING":
            nxt_ep = nxt.get("episode")
            aired_str = str(max(0, int(nxt_ep) - 1)) if nxt_ep else "?"
            badge = f"{aired_str} / {total_str}"
        elif st == "FINISHED":
            badge = f"{total_str} / {total_str}" if total_ep else "DONE"
        else:
            badge = f"? / {total_str}"
        status_label = {
            "NOT_YET_RELEASED": "Анонс",
            "RELEASING": "Онгоинг",
            "FINISHED": "Вышел",
            "HIATUS": "Пауза",
            "CANCELLED": "Отменён",
        }.get(st, "AniList")
        items.append(
            card(
                "anime",
                ident,
                title.get("english") or title.get("romaji") or title["native"],
                m["siteUrl"],
                channel=when or status_label,
                thumbnail=m["coverImage"]["large"],
                thumbAlt=m.get("bannerImage") or "",
                duration=badge,
                badge=badge,
                status=st,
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
    downloaded = int(m.get("downloadCount") or 0)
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
        status=m.get("status") or "",
        downloadedCount=downloaded,
        isDownloaded=downloaded > 0,
    )


def suwa(action, *args):
    api = SERVER + "/api/v1"
    gql_url = SERVER + "/api/graphql"

    def graph(query, **kw):
        return gql(gql_url, query, **kw)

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

    def get_stores():
        # Support both newer extensionStores and legacy extensionRepos
        for field in ("extensionStores", "extensionRepos"):
            try:
                data = graph(f"query{{settings{{{field}}}}}")
                vals = (data.get("settings") or {}).get(field)
                if isinstance(vals, list):
                    return field, [str(x) for x in vals if x]
            except ValueError:
                continue
        return "extensionRepos", []

    def set_stores(field, urls):
        graph(
            f"mutation($s:SetSettingsInput!){{setSettings(input:$s){{settings{{{field}}}}}}}",
            s={"settings": {field: urls}},
        )
        return urls

    def norm_ext(e):
        return {
            "pkgName": e.get("pkgName") or "",
            "name": e.get("name") or e.get("pkgName") or "—",
            "iconUrl": local_url(e.get("iconUrl") or "") if e.get("iconUrl") else "",
            "versionName": e.get("versionName") or "",
            "versionCode": e.get("versionCode") or 0,
            "lang": e.get("lang") or "all",
            "isNsfw": bool(e.get("isNsfw")),
            "isInstalled": bool(e.get("isInstalled")),
            "hasUpdate": bool(e.get("hasUpdate")),
            "isObsolete": bool(e.get("isObsolete")),
        }

    # --- Extensions & Stores ---
    if action == "extensions":
        data = graph("query{extensions{nodes{" + EXT_FIELDS + "}}}")
        exts = [norm_ext(e) for e in (data.get("extensions") or {}).get("nodes") or []]
        _, stores = get_stores()
        return {"items": exts, "stores": stores}

    if action == "extensions-fetch":
        data = graph("mutation{fetchExtensions(input:{}){extensions{" + EXT_FIELDS + "}}}")
        exts = [
            norm_ext(e)
            for e in (data.get("fetchExtensions") or {}).get("extensions") or []
        ]
        _, stores = get_stores()
        return {"ok": True, "items": exts, "stores": stores}

    if action == "extension-action":
        if len(args) < 2:
            raise ValueError("Usage: suwayomi-extension-action <pkgName> <install|update|uninstall>")
        pkg, op = str(args[0]), str(args[1]).lower()
        patch_map = {
            "install": {"install": True},
            "update": {"update": True},
            "uninstall": {"uninstall": True},
        }
        if op not in patch_map:
            raise ValueError("Unknown extension action: " + op)
        data = graph(
            "mutation($in:UpdateExtensionInput!){updateExtension(input:$in){extension{"
            + EXT_FIELDS
            + "}}}",
            **{"in": {"id": pkg, "patch": patch_map[op]}},
        )
        ext = (data.get("updateExtension") or {}).get("extension")
        return {"ok": True, "extension": norm_ext(ext) if ext else None}

    if action == "extensions-update-all":
        data = graph("query{extensions{nodes{pkgName isInstalled hasUpdate}}}")
        ids = [
            e["pkgName"]
            for e in (data.get("extensions") or {}).get("nodes") or []
            if e.get("isInstalled") and e.get("hasUpdate")
        ]
        if not ids:
            return {"ok": True, "updated": 0}
        try:
            graph(
                "mutation($in:UpdateExtensionsInput!){updateExtensions(input:$in){extensions{pkgName}}}",
                **{"in": {"ids": ids, "patch": {"update": True}}},
            )
        except ValueError:
            for pkg in ids:
                graph(
                    "mutation($in:UpdateExtensionInput!){updateExtension(input:$in){extension{pkgName}}}",
                    **{"in": {"id": pkg, "patch": {"update": True}}},
                )
        return {"ok": True, "updated": len(ids)}

    if action == "extension-install-apk":
        if not args:
            raise ValueError("Usage: suwayomi-extension-install-apk <path>")
        data = gql_upload(
            gql_url,
            "mutation($file:Upload!){installExternalExtension(input:{extensionFile:$file}){extension{"
            + EXT_FIELDS
            + "}}}",
            {"file": None},
            "file",
            args[0],
        )
        ext = (data.get("installExternalExtension") or {}).get("extension")
        return {"ok": True, "extension": norm_ext(ext) if ext else None}

    if action == "store-add":
        if not args or not str(args[0]).strip():
            raise ValueError("Enter a valid repository URL")
        url = str(args[0]).strip()
        if urlsplit(url).scheme not in ("http", "https"):
            raise ValueError("Repository URL must start with http:// or https://")
        field, current = get_stores()
        if url not in current:
            current.append(url)
            set_stores(field, current)
        return {"ok": True, "stores": current}

    if action == "store-remove":
        if not args:
            raise ValueError("Usage: suwayomi-store-remove <url>")
        url = str(args[0]).strip()
        field, current = get_stores()
        updated = [x for x in current if x != url]
        set_stores(field, updated)
        return {"ok": True, "stores": updated}

    # --- Categories, Downloads, Browse/Search ---
    if action == "categories":
        data = graph("query{categories{nodes{id name order mangas{nodes{id}}}}}")
        cats = []
        for c in (data.get("categories") or {}).get("nodes") or []:
            manga_ids = [str(m["id"]) for m in (c.get("mangas") or {}).get("nodes") or []]
            cats.append(
                {
                    "id": str(c.get("id")),
                    "name": c.get("name") or "Default",
                    "order": int(c.get("order") or 0),
                    "mangaIds": manga_ids,
                }
            )
        return {"items": sorted(cats, key=lambda x: x["order"])}

    if action == "download-status":
        data = graph("query{downloadStatus{state queue{state progress chapter{id name}}}}")
        st = data.get("downloadStatus") or {}
        queue = st.get("queue") or []
        return {
            "state": st.get("state") or "STOPPED",
            "queueSize": len(queue),
            "queue": queue,
        }

    if action == "download-enqueue":
        if not args:
            raise ValueError("Usage: suwayomi-download-enqueue <chapterId>...")
        ids = [int(x) for x in args]
        graph(
            "mutation($ids:[Int!]!){enqueueChapterDownloads(input:{ids:$ids}){downloadStatus{state queue{chapter{id}}}}}",
            ids=ids,
        )
        return {"ok": True, "queued": len(ids)}

    if action == "source-list":
        data = graph("query{sources{nodes{id name lang isNsfw iconUrl}}}")
        items = [
            {
                "id": str(s.get("id")),
                "title": s.get("name") or "Source",
                "channel": (s.get("lang") or "all").upper(),
                "thumbnail": local_url(s.get("iconUrl") or "") if s.get("iconUrl") else "",
                "universe": "manga",
                "badge": "SOURCE",
                "isSource": True,
                "isNsfw": bool(s.get("isNsfw")),
            }
            for s in (data.get("sources") or {}).get("nodes") or []
        ]
        return {"items": items}

    if action == "source-search":
        q = str(args[0]).strip() if args else ""
        if not q:
            return {"items": []}
        src_data = graph("query{sources{nodes{id name lang isNsfw}}}")
        sources = [
            s
            for s in (src_data.get("sources") or {}).get("nodes") or []
            if str(s.get("id")) != "0" and not s.get("isNsfw")
        ][:5]

        def search_one(src):
            res = graph(
                """mutation($s:LongString!,$q:String!){
                fetchSourceManga(input:{source:$s,type:SEARCH,query:$q,page:1}){
                mangas{id title author genre source{name lang} thumbnailUrl status}}}""",
                s=str(src["id"]),
                q=q,
            )
            return (res.get("fetchSourceManga") or {}).get("mangas") or []

        found = []
        with futures.ThreadPoolExecutor(max_workers=max(1, len(sources))) as pool:
            jobs = [pool.submit(search_one, s) for s in sources]
            for job in jobs:
                try:
                    found.extend(job.result())
                except Exception:
                    continue
        dedup = {m["id"]: m for m in found if m and "id" in m}.values()
        return {"items": [book(m) for m in dedup]}

    # --- Library ---
    if action == "library":
        try:
            raw = []
            while True:
                page = graph(
                    """query($offset:Int!){mangas(first:100,offset:$offset,filter:{inLibrary:{equalTo:true}}){
                nodes{id title author genre status source{name lang} thumbnailUrl unreadCount downloadCount chapters{totalCount}}}}""",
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

    if not args:
        raise ValueError(f"Unknown or incomplete Suwayomi action: {action}")

    ident = int(args[0])

    if action == "manga-details":
        data = graph(
            """query($id:Int!){manga(id:$id){
            id title author artist description status genre thumbnailUrl inLibrary
            source{id name lang} unreadCount downloadCount chapters{totalCount}}}""",
            id=ident,
        )
        m = data.get("manga") or {}
        if m.get("thumbnailUrl"):
            m["thumbnailUrl"] = local_url(m["thumbnailUrl"])
        return {"manga": m}

    if action == "manga-add":
        graph(
            "mutation($id:Int!){updateManga(input:{id:$id,patch:{inLibrary:true}}){manga{id inLibrary}}}",
            id=ident,
        )
        return {"ok": True}

    if action == "chapters-fetch":
        raw = (
            graph(
                "mutation($id:Int!){fetchChapters(input:{mangaId:$id}){chapters{"
                + CH
                + "}}}",
                id=ident,
            ).get("fetchChapters")
            or {}
        ).get("chapters") or []
        return {"ok": True, "count": len(raw)}

    if action == "chapters-mark-below":
        if len(args) < 2:
            raise ValueError("Usage: suwayomi-chapters-mark-below <mangaId> <chapterIndex>")
        cutoff = float(args[1])
        data = graph(
            "query($id:Int!){manga(id:$id){chapters{nodes{id sourceOrder isRead}}}}",
            id=ident,
        )
        ids = [
            int(ch["id"])
            for ch in ((data.get("manga") or {}).get("chapters") or {}).get("nodes") or []
            if float(ch.get("sourceOrder") or 0) <= cutoff and not ch.get("isRead")
        ]
        if ids:
            graph(
                "mutation($ids:[Int!]!){updateChapters(input:{ids:$ids,patch:{isRead:true}}){chapters{id}}}",
                ids=ids,
            )
        return {"ok": True, "updated": len(ids)}

    if action == "chapter-action":
        if len(args) < 2:
            raise ValueError("Usage: suwayomi-chapter-action <chapterId> <read|unread|bookmark|unbookmark|reset>")
        op = str(args[1]).lower()
        patch_map = {
            "read": {"isRead": True},
            "unread": {"isRead": False},
            "bookmark": {"isBookmarked": True},
            "unbookmark": {"isBookmarked": False},
            "reset": {"isRead": False, "lastPageRead": 0},
        }
        if op not in patch_map:
            raise ValueError("Unknown chapter action: " + op)
        graph(
            "mutation($input:UpdateChapterInput!){updateChapter(input:$input){chapter{id}}}",
            input={"id": ident, "patch": patch_map[op]},
        )
        return {"ok": True}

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
                    index=idx,
                    title=ch.get("name") or f"Chapter {idx}",
                    read=bool(ch.get("isRead", ch.get("read", False))),
                    bookmarked=bool(ch.get("isBookmarked", ch.get("bookmarked", False))),
                    isDownloaded=bool(ch.get("isDownloaded", ch.get("downloaded", False))),
                    order=float(ch.get("chapterNumber") or idx),
                    last=int(ch.get("lastPageRead") or 0),
                )
            )
        update("chapters", lambda old: {**old, **mapping}, {})
        return {"items": sorted(result, key=lambda x: x["order"])}

    if action not in ("pages", "mark-read", "progress"):
        raise ValueError("Unknown reader action: " + action)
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


def cookie_spec():
    browser = str(load("browser", "default") or "default").strip().lower()
    if browser in ("", "default"):
        return ""
    if browser == "zen":
        # Zen Browser is Firefox-based; yt-dlp reads it via firefox:<profile_dir>
        for root in (HOME / ".zen", HOME / ".config/zen"):
            if root.is_dir():
                return "firefox:" + str(root)
        return "firefox"
    return browser


def yt(*args, timeout=30, use_cookies=True, pass_fds=()):
    spec = cookie_spec() if use_cookies else ""
    attempts = [spec, ""] if spec else [""]
    last_err = "yt-dlp failed"
    for ck in attempts:
        cmd = [
            "yt-dlp",
            "--ignore-config",
            "--no-warnings",
            "--socket-timeout",
            "8",
            "--retries",
            "1",
        ]
        if ck:
            cmd += ["--cookies-from-browser", ck]
        cmd += list(args)
        proc = subprocess.run(
            cmd,
            text=True,
            capture_output=True,
            timeout=timeout,
            pass_fds=pass_fds,
        )
        if not proc.returncode or proc.stdout.strip():
            return proc.stdout.strip()
        err = proc.stderr.strip()
        if "[DRM]" in err or "DRM protection" in err:
            raise ValueError(
                "Источник защищён DRM (открой через Web или добавь локальный файл в ~/Videos/Denpa)"
            )
        last_err = err[-260:] or "yt-dlp failed"
    raise ValueError(last_err)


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
    spec = cookie_spec()
    if spec:
        for feed_url in (
            "https://www.youtube.com/feed/recommended",
            "https://www.youtube.com/feed/subscriptions",
        ):
            try:
                raw = yt(
                    "--flat-playlist",
                    "--playlist-end",
                    "24",
                    "-j",
                    "--",
                    feed_url,
                    use_cookies=True,
                )
                items = []
                for line in raw.splitlines():
                    try:
                        m = json.loads(line)
                    except ValueError:
                        continue
                    ident = m.get("id")
                    if not ident:
                        continue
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
                            badge="FOR YOU" if "recommended" in feed_url else "SUBS",
                        )
                    )
                if items:
                    return items
            except Exception:
                continue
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
        clean_url = url
    else:
        clean_url = _strip_api_key(url)
        web(clean_url)
    jf_url, jf_key = jellyfin_cfg()
    is_jf = _is_jellyfin_url(clean_url)
    if command == "stream-url":
        if clean_url.startswith("/"):
            return {"streamUrl": Path(clean_url).resolve().as_uri()}
        if is_jf and jf_url and clean_url.startswith(jf_url + "/Videos/"):
            if jf_key:
                sep = "&" if "?" in clean_url else "?"
                return {"streamUrl": clean_url + sep + urlencode({"api_key": jf_key})}
            return {"streamUrl": clean_url}
        if urlsplit(clean_url).path.lower().endswith((".mp4", ".webm", ".m3u8")):
            return {"streamUrl": clean_url}
        last_err = None
        for fmt_sel in (
            f"best[height<={height}][ext=mp4]/best[ext=mp4]/best[height<={height}]/b/best",
            "best[ext=mp4]/best/b*",
            "bestaudio/best",
        ):
            try:
                output = yt(
                    "--no-playlist",
                    "-f",
                    fmt_sel,
                    "-g",
                    "--",
                    clean_url,
                )
                lines = [ln.strip() for ln in output.splitlines() if ln.strip()]
                if lines:
                    return {"streamUrl": web(lines[0])}
            except Exception as exc:
                last_err = exc
                continue
        raise ValueError(str(last_err) or "No playable stream format found")
    fmt = f"bestvideo[height<={height}]+bestaudio/best[height<={height}]"
    if command == "download":
        MEDIA.mkdir(parents=True, exist_ok=True)
        yt_args = [
            "--no-playlist",
            "-f",
            f"bv[ext=mp4][height<=?{height}]+ba[ext=m4a]/b[ext=mp4][height<=?{height}]",
            "--merge-output-format",
            "mp4",
            "--print",
            "after_move:filepath",
            "-o",
            str(MEDIA / "%(title).150B [%(id)s].%(ext)s"),
        ]
        tf = None
        try:
            fds = ()
            if is_jf and jf_key:
                safe_key = re.sub(r'[\r\n"]', "", jf_key)
                tf = _make_secret_fd(f'--add-header "X-Emby-Token: {safe_key}"\n')
                yt_args += ["--config-locations", f"/proc/self/fd/{tf.fileno()}"]
                fds = (tf.fileno(),)
            path = yt(*yt_args, "--", clean_url, timeout=7200, pass_fds=fds)
        finally:
            if tf is not None:
                tf.close()
        return {"filename": path}
    mode, quality, title, *track = args
    opts = [
        "mpv",
        "--input-ipc-server=" + SOCK,
        "--force-media-title=" + title,
        "--ytdl-format=" + fmt,
    ]
    spec = cookie_spec()
    if spec:
        opts.append("--ytdl-raw-options=cookies-from-browser=" + spec)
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
    tf = None
    try:
        fds = ()
        if is_jf and jf_key:
            safe_key = re.sub(r"[\r\n,]", "", jf_key)
            tf = _make_secret_fd(f"http-header-fields=X-Emby-Token: {safe_key}\n")
            opts.append(f"--include=/proc/self/fd/{tf.fileno()}")
            fds = (tf.fileno(),)
        subprocess.Popen(
            opts + ["--", clean_url],
            stdin=subprocess.DEVNULL,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            start_new_session=True,
            pass_fds=fds,
        )
    finally:
        if tf is not None:
            tf.close()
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
    if command == "anime-add-source":
        if len(args) < 3:
            raise ValueError("Usage: anime-add-source <anilist_id> <title> <url_or_path> [sub|dub|url]")
        aid, ep_title, ep_url = str(args[0]).strip(), str(args[1]).strip(), str(args[2]).strip()
        kind = str(args[3]).strip().lower() if len(args) > 3 else "url"
        if kind not in ("url", "sub", "dub"):
            raise ValueError("Track kind must be url, sub, or dub")
        if ep_url.startswith("/"):
            p_local = Path(ep_url).resolve()
            if MEDIA.resolve() not in p_local.parents or not p_local.is_file():
                raise ValueError("Local file must be inside " + str(MEDIA))
            ep_url = str(p_local)
        else:
            web(ep_url)
        data = read(CONFIG / "denpa-anime.json", {})
        if not isinstance(data, dict):
            data = {}
        entries = list(data.get(aid, []))
        existing = next((e for e in entries if isinstance(e, dict) and e.get("title") == ep_title), None)
        if existing is not None:
            existing[kind] = ep_url
        else:
            entries.append({"title": ep_title, kind: ep_url})
        data[aid] = entries
        save_anime_sources(data)
        return {"ok": True, "episodes": entries}
    if command == "anime-remove-source":
        if not args:
            raise ValueError("Usage: anime-remove-source <anilist_id> [index]")
        aid = str(args[0]).strip()
        data = read(CONFIG / "denpa-anime.json", {})
        if aid in data:
            if len(args) > 1:
                idx = int(args[1])
                entries = list(data.get(aid, []))
                if 0 <= idx < len(entries):
                    entries.pop(idx)
                if entries:
                    data[aid] = entries
                else:
                    data.pop(aid, None)
            else:
                data.pop(aid, None)
            save_anime_sources(data)
        return {"ok": True, "episodes": data.get(aid, [])}
    if command == "anime-list-sources":
        data = read(CONFIG / "denpa-anime.json", {})
        return {"sources": data.get(arg, []) if arg else data}
    if command == "jellyfin-config-stdin":
        payload = json.loads(sys.stdin.readline() or "{}")
        jf_u = web(str(payload.get("url", "")).strip()).rstrip("/")
        jf_k = str(payload.get("apiKey", "")).strip()
        if not jf_k:
            raise ValueError("API key cannot be empty")
        CONFIG.mkdir(parents=True, exist_ok=True)
        with tempfile.NamedTemporaryFile("w", dir=CONFIG, delete=False) as out:
            json.dump({"url": jf_u, "apiKey": jf_k}, out, ensure_ascii=False, indent=2)
            tmp_name = out.name
        os.chmod(tmp_name, 0o600)
        os.replace(tmp_name, JELLYFIN_CFG)
        return {"ok": True, "url": jf_u}
    if command == "jellyfin-config":
        if len(args) < 1:
            raise ValueError("Usage: jellyfin-config <http://127.0.0.1:8096> (API key via stdin)")
        jf_u = web(str(args[0]).strip()).rstrip("/")
        if len(args) >= 2 and args[1] != "--stdin":
            jf_k = str(args[1]).strip()
        else:
            jf_k = sys.stdin.readline().strip()
        if not jf_k:
            raise ValueError("API key cannot be empty")
        CONFIG.mkdir(parents=True, exist_ok=True)
        with tempfile.NamedTemporaryFile("w", dir=CONFIG, delete=False) as out:
            json.dump({"url": jf_u, "apiKey": jf_k}, out, ensure_ascii=False, indent=2)
            tmp_name = out.name
        os.chmod(tmp_name, 0o600)
        os.replace(tmp_name, JELLYFIN_CFG)
        return {"ok": True, "url": jf_u}
    if command == "jellyfin-status":
        jf_u, jf_k = jellyfin_cfg()
        if not jf_u or not jf_k:
            return {"configured": False, "online": False, "seriesCount": 0}
        try:
            info = jf_request("/System/Info")
            series = jf_request("/Items?IncludeItemTypes=Series&Recursive=true&Limit=1")
            return {
                "configured": True,
                "online": True,
                "url": jf_u,
                "serverName": (info or {}).get("ServerName") or "Jellyfin",
                "version": (info or {}).get("Version") or "",
                "seriesCount": int((series or {}).get("TotalRecordCount") or 0),
            }
        except Exception as exc:
            return {"configured": True, "online": False, "url": jf_u, "error": str(exc)[:200]}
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
            "volume": ["set_property", "volume", max(0, min(130, val))],
            "mute": ["cycle", "mute"],
        }[arg]
        ipc(*cmd)
        return {"status": status()}
    if command == "recs":
        browser = load("browser", "default")
        items = recommendations("--refresh" in args)
        return {
            "items": items,
            "browser": browser,
            "personalized": browser != "default" and any(v.get("badge") in ("FOR YOU", "SUBS") for v in items),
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
        if not subs and cookie_spec():
            items = youtube("https://www.youtube.com/feed/subscriptions", 24)
            return {"items": items, "subs": subs, "personalized": True}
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
        video = _sanitize_video_obj(json.loads(arg))
        update(
            "history",
            lambda old: ([video] + [v for v in old if v["url"] != video["url"]])[:150],
        )
        return {"ok": True}
    if command == "clear-history":
        update("history", lambda _: [])
        return {"ok": True}
    if command == "history":
        return {"items": [_sanitize_video_obj(v) for v in load("history")]}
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