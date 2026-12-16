#!/usr/bin/env python3
import datetime
import json
import math
import pathlib
import urllib.request

CACHE_DIR = pathlib.Path.home() / ".cache" / "quickshell" / "astro"
CACHE_DIR.mkdir(parents=True, exist_ok=True)
META_FILE = CACHE_DIR / "astro.json"
MOON_FILE = CACHE_DIR / "moon.jpg"
SUN_FILE = CACHE_DIR / "sun.jpg"

def _load_coords():
    lat, lon = 41.2995, 69.2401
    cfg = pathlib.Path.home() / ".config" / "quickshell" / "config" / "settings.json"
    if cfg.exists():
        try:
            data = json.loads(cfg.read_text(encoding="utf-8"))
            lat = float(data.get("latitude", lat))
            lon = float(data.get("longitude", lon))
        except Exception:
            pass
    tz_off = (datetime.datetime.now().astimezone().utcoffset() or datetime.timedelta(0)).total_seconds() / 3600.0
    return lat, lon, tz_off


LAT, LON, TZ_OFFSET = _load_coords()

SYNODIC = 29.530588853
EPOCH_UTC = datetime.datetime(2000, 1, 6, 18, 14, 0, tzinfo=datetime.timezone.utc)


def moon_math(now_utc: datetime.datetime):
    days = (now_utc - EPOCH_UTC).total_seconds() / 86400.0
    cycle = (days % SYNODIC) / SYNODIC
    age = cycle * SYNODIC
    illum = (1.0 - math.cos(2.0 * math.pi * cycle)) * 50.0
    if cycle < 0.03 or cycle >= 0.97:
        name = "New Moon"
    elif cycle < 0.22:
        name = "Waxing Crescent"
    elif cycle < 0.28:
        name = "First Quarter"
    elif cycle < 0.47:
        name = "Waxing Gibbous"
    elif cycle < 0.53:
        name = "Full Moon"
    elif cycle < 0.72:
        name = "Waning Gibbous"
    elif cycle < 0.78:
        name = "Last Quarter"
    else:
        name = "Waning Crescent"

    # Approximate moonrise/moonset shift (~50 min/day after sun)
    # New Moon rises ~06:00, sets ~18:00; each cycle unit shifts +24h
    rise_h = (6.0 + cycle * 24.0) % 24.0
    set_h = (18.0 + cycle * 24.0) % 24.0

    def fmt_12(h_float):
        total_m = int(round(h_float * 60)) % 1440
        hh, mm = divmod(total_m, 60)
        ap = "AM" if hh < 12 else "PM"
        h12 = hh % 12
        if h12 == 0:
            h12 = 12
        return f"{h12}:{mm:02d} {ap}"

    def fmt_24(h_float):
        total_m = int(round(h_float * 60)) % 1440
        hh, mm = divmod(total_m, 60)
        return f"{hh}:{mm:02d}"

    return {
        "cycle": round(cycle, 4),
        "ageDays": round(age, 2),
        "illumPct": round(illum, 1),
        "phaseName": name,
        "moonrise12": fmt_12(rise_h),
        "moonset12": fmt_12(set_h),
        "moonrise24": fmt_24(rise_h),
        "moonset24": fmt_24(set_h),
    }


def download(url: str, dest: pathlib.Path, timeout: int = 8) -> bool:
    try:
        req = urllib.request.Request(url, headers={"User-Agent": "DevX-Desk/1.0"})
        with urllib.request.urlopen(req, timeout=timeout) as r:
            data = r.read()
        if data and len(data) > 1000:
            dest.write_bytes(data)
            return True
    except Exception:
        pass
    return False


def main():
    now_utc = datetime.datetime.now(datetime.timezone.utc)
    hour_key = now_utc.strftime("%Y-%m-%dT%H:00")

    cached = {}
    if META_FILE.exists():
        try:
            cached = json.loads(META_FILE.read_text(encoding="utf-8"))
        except Exception:
            cached = {}

    if cached.get("hourKey") == hour_key and MOON_FILE.exists() and SUN_FILE.exists():
        print(json.dumps(cached))
        return

    info = moon_math(now_utc)
    moon_url = ""
    nasa_api = f"https://svs.gsfc.nasa.gov/api/dialamoon/{now_utc.strftime('%Y-%m-%dT%H:%M')}"
    try:
        req = urllib.request.Request(nasa_api, headers={"User-Agent": "DevX-Desk/1.0"})
        with urllib.request.urlopen(req, timeout=8) as r:
            d = json.loads(r.read().decode("utf-8"))
        moon_url = (d.get("image") or {}).get("url") or ""
        if d.get("phase") is not None:
            info["illumPct"] = round(float(d["phase"]), 1)
        if d.get("age") is not None:
            info["ageDays"] = round(float(d["age"]), 2)
        if d.get("distance") is not None:
            info["distanceKm"] = int(round(float(d["distance"])))
    except Exception:
        pass

    if moon_url:
        download(moon_url, MOON_FILE)

    # NASA SDO live Sun (AIA 304A fiery plasma)
    sun_url = "https://sdo.gsfc.nasa.gov/assets/img/latest/latest_512_0304.jpg"
    download(sun_url, SUN_FILE)

    result = {
        "hourKey": hour_key,
        "moonImg": f"file://{MOON_FILE}" if MOON_FILE.exists() else "",
        "sunImg": f"file://{SUN_FILE}" if SUN_FILE.exists() else "",
        "moonUrl": moon_url,
        "sunUrl": sun_url,
        **info,
    }
    META_FILE.write_text(json.dumps(result), encoding="utf-8")
    print(json.dumps(result))


if __name__ == "__main__":
    main()
