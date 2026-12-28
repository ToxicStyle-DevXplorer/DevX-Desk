#!/usr/bin/env python3
"""Fetch annual GitHub contribution graph without an API token."""
import datetime
import html
import json
import os
import re
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path

CACHE_TTL = 900  # 15 min
USER_RE = re.compile(r"^[A-Za-z0-9](?:[A-Za-z0-9-]{0,37}[A-Za-z0-9])?$")
TD_RE = re.compile(r"<td\b[^>]*>", re.IGNORECASE)
ATTR_DATE = re.compile(r'\bdata-date="(\d{4}-\d{2}-\d{2})"')
ATTR_LEVEL = re.compile(r'\bdata-level="([0-4])"')
ATTR_ID = re.compile(r'\bid="([^"]+)"')
TIP_RE = re.compile(r'<tool-tip\b[^>]*\bfor="([^"]+)"[^>]*>(.*?)</tool-tip>', re.DOTALL | re.IGNORECASE)
H2_TOTAL_RE = re.compile(
    r'<h2\b[^>]*id="js-contribution-activity-description"[^>]*>(.*?)</h2>',
    re.DOTALL | re.IGNORECASE,
)
NUM_RE = re.compile(r"(\d[\d,]*)\s+contribution", re.IGNORECASE)
TAG_RE = re.compile(r"<[^>]+>")


def cache_dir() -> Path:
    base = os.environ.get("XDG_CACHE_HOME") or str(Path.home() / ".cache")
    d = Path(base) / "devx-gh-contrib"
    d.mkdir(parents=True, exist_ok=True)
    return d


def emit(obj: dict) -> None:
    print(json.dumps(obj, ensure_ascii=False, separators=(",", ":")))


def clean_username(raw: str) -> str:
    s = raw.strip()
    s = re.sub(r"^https?://(?:www\.)?github\.com/", "", s, flags=re.IGNORECASE)
    s = s.strip("/").split("/")[0].lstrip("@")
    return s


def parse_contributions(body: str, year: int) -> dict:
    prefix = f"{year}-"
    levels: dict[str, int] = {}
    id_to_date: dict[str, str] = {}

    for m in TD_RE.finditer(body):
        tag = m.group(0)
        dm = ATTR_DATE.search(tag)
        if not dm:
            continue
        date_str = dm.group(1)
        if not date_str.startswith(prefix):
            continue
        lm = ATTR_LEVEL.search(tag)
        lvl = int(lm.group(1)) if lm else 0
        if lvl > 0:
            levels[date_str] = lvl
        im = ATTR_ID.search(tag)
        if im:
            id_to_date[im.group(1)] = date_str

    if not id_to_date and not levels:
        # Check if any day cell existed for this year at all
        has_any_cell = any(
            (dm := ATTR_DATE.search(m.group(0))) and dm.group(1).startswith(prefix)
            for m in TD_RE.finditer(body)
        )
        if not has_any_cell:
            return {"ok": False, "error": "No contribution data"}

    counts: dict[str, int] = {}
    for tm in TIP_RE.finditer(body):
        target_id = tm.group(1)
        date_str = id_to_date.get(target_id)
        if not date_str:
            continue
        text = html.unescape(TAG_RE.sub("", tm.group(2))).strip()
        if "no contribution" in text.lower():
            continue
        nm = NUM_RE.search(text)
        if nm:
            cnt = int(nm.group(1).replace(",", ""))
            if cnt > 0:
                counts[date_str] = cnt

    total = sum(counts.values())
    hm = H2_TOTAL_RE.search(body)
    if hm:
        h_text = html.unescape(TAG_RE.sub("", hm.group(1))).strip()
        nm = NUM_RE.search(h_text)
        if nm:
            total = int(nm.group(1).replace(",", ""))

    today = datetime.date.today()
    start_d = datetime.date(year, 1, 1)
    if year > today.year:
        total_days = 0
        active_days = 0
        longest = 0
        current = 0
        active_pct = 0
    else:
        end_d = min(datetime.date(year, 12, 31), today)
        total_days = (end_d - start_d).days + 1
        active_days = 0
        longest = 0
        run = 0
        d = start_d
        while d <= end_d:
            if levels.get(d.isoformat(), 0) > 0:
                active_days += 1
                run += 1
                if run > longest:
                    longest = run
            else:
                run = 0
            d += datetime.timedelta(days=1)

        # Keep active streak intact early in the day before the first commit
        cursor = end_d
        if year == today.year and levels.get(cursor.isoformat(), 0) == 0:
            cursor -= datetime.timedelta(days=1)
        current = 0
        while cursor >= start_d and levels.get(cursor.isoformat(), 0) > 0:
            current += 1
            cursor -= datetime.timedelta(days=1)

        active_pct = round(active_days * 100.0 / total_days) if total_days > 0 else 0

    return {
        "ok": True,
        "year": year,
        "total": total,
        "currentStreak": current,
        "longestStreak": longest,
        "activeDays": active_days,
        "activePct": active_pct,
        "levels": levels,
        "counts": counts,
    }


def main() -> int:
    cdir = cache_dir()
    last_file = cdir / "last_user.txt"

    if len(sys.argv) >= 2 and sys.argv[1] == "--last":
        if last_file.is_file():
            print(last_file.read_text(encoding="utf-8").strip())
        return 0

    if len(sys.argv) < 2:
        emit({"ok": False, "error": "Enter nickname below"})
        return 0

    nick = clean_username(sys.argv[1])
    if not USER_RE.match(nick):
        emit({"ok": False, "error": "Invalid nickname"})
        return 0

    now_year = datetime.date.today().year
    try:
        year = int(sys.argv[2]) if len(sys.argv) >= 3 else now_year
    except ValueError:
        year = now_year
    year = max(2008, min(now_year + 1, year))
    force = len(sys.argv) >= 4 and sys.argv[3] == "1"

    cfile = cdir / f"{nick.lower()}-{year}.json"
    if not force and cfile.is_file():
        if (time.time() - cfile.stat().st_mtime) < CACHE_TTL:
            try:
                cached = json.loads(cfile.read_text(encoding="utf-8"))
                cached["user"] = nick
                cached["cached"] = True
                last_file.write_text(nick, encoding="utf-8")
                emit(cached)
                return 0
            except Exception:
                pass

    url = f"https://github.com/users/{nick}/contributions?from={year}-01-01&to={year}-12-31"
    req = urllib.request.Request(
        url,
        headers={
            "User-Agent": "Mozilla/5.0 (X11; Linux x86_64) DevX-Desk",
            "Accept": "text/html",
        },
    )
    try:
        with urllib.request.urlopen(req, timeout=12) as resp:
            body = resp.read().decode("utf-8", errors="replace")
    except urllib.error.HTTPError as e:
        if e.code == 404:
            emit({"ok": False, "error": f"@{nick} not found"})
        else:
            emit({"ok": False, "error": f"GitHub HTTP {e.code}"})
        return 0
    except Exception:
        if cfile.is_file():
            try:
                stale = json.loads(cfile.read_text(encoding="utf-8"))
                stale["user"] = nick
                stale["stale"] = True
                emit(stale)
                return 0
            except Exception:
                pass
        emit({"ok": False, "error": "Network error"})
        return 0

    parsed = parse_contributions(body, year)
    parsed["user"] = nick
    if parsed.get("ok"):
        cfile.write_text(json.dumps(parsed, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
        last_file.write_text(nick, encoding="utf-8")
    emit(parsed)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())