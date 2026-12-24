#!/usr/bin/env python3
import contextlib
import fcntl
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time
from datetime import date
from pathlib import Path

CONFIG_PATH = Path.home() / ".config/quickshell/widgets.json"
SCREENTIME_PATH = Path.home() / ".config/quickshell/screentime.json"
REMINDERS_PATH = Path.home() / ".config/quickshell/reminders.json"

DEFAULT_REMINDERS = [
    {"id": "r1", "title": "Домашняя работа", "time": "Сегодня, 18:00", "done": False},
    {"id": "r2", "title": "Тренировка", "time": "Завтра, 14:00", "done": False},
    {"id": "r3", "title": "Купить билеты", "time": "Завтра, 19:00", "done": False}
]

def atomic_write_json(path, data, indent=2):
    path.parent.mkdir(parents=True, exist_ok=True)
    fd, tmp = tempfile.mkstemp(dir=str(path.parent), prefix="." + path.name + ".", suffix=".tmp")
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as fh:
            json.dump(data, fh, indent=indent, ensure_ascii=False)
        os.replace(tmp, path)
    except BaseException:
        try:
            os.unlink(tmp)
        except OSError:
            pass
        raise


@contextlib.contextmanager
def file_lock(path):
    path.parent.mkdir(parents=True, exist_ok=True)
    with open(str(path) + ".lock", "a") as lf:
        fcntl.flock(lf, fcntl.LOCK_EX)
        try:
            yield
        finally:
            fcntl.flock(lf, fcntl.LOCK_UN)


def read_payload(args, flag):
    """Payload after flag; '-' (or missing) reads ONE JSON line from stdin (E2BIG-safe)."""
    idx = args.index(flag)
    raw = args[idx + 1] if idx + 1 < len(args) else "-"
    if raw == "-":
        raw = sys.stdin.readline()
    return json.loads(raw or "null")


def load_reminders():
    if REMINDERS_PATH.exists():
        try:
            data = json.loads(REMINDERS_PATH.read_text(encoding="utf-8"))
            if isinstance(data, list):
                return data
        except Exception:
            pass
    return DEFAULT_REMINDERS

def save_reminders(items):
    atomic_write_json(REMINDERS_PATH, items)

DEFAULT_WIDGETS = [
    {
        "id": "w_battery_1",
        "type": "battery",
        "size": "2x2",
        "x": 48,
        "y": 48,
        "styleMode": "auto",
        "opacity": 0.92,
        "imagePath": ""
    }
]

def load_config():
    if CONFIG_PATH.exists():
        try:
            data = json.loads(CONFIG_PATH.read_text(encoding="utf-8"))
            if "widgets" in data and isinstance(data["widgets"], list):
                return {"editMode": bool(data.get("editMode", False)), "widgets": data["widgets"]}
            if "batteryCircles" in data:
                bc = data["batteryCircles"]
                w = {
                    "id": "w_battery_1",
                    "type": "battery",
                    "size": bc.get("size", "2x2"),
                    "x": bc.get("x", 48),
                    "y": bc.get("y", 48),
                    "styleMode": bc.get("styleMode", "auto"),
                    "opacity": bc.get("opacity", 0.92),
                    "imagePath": ""
                }
                return {"editMode": bool(bc.get("editMode", False)), "widgets": [w] if bc.get("enabled", True) else []}
        except Exception:
            pass
    return {"editMode": False, "widgets": DEFAULT_WIDGETS}

def save_config(data):
    atomic_write_json(CONFIG_PATH, data)

def guess_type(name: str, kind: str = "", icon: str = "") -> str:
    s = f"{name} {kind} {icon}".lower()
    if any(k in s for k in ["bud", "airpod", "tws", "freebud", "galaxy buds", "earbud"]): return "buds"
    if any(k in s for k in ["headphone", "headset", "audio-head", "wh-", "xm4", "xm5", "qc", "jbl", "sony", "bose"]): return "headphones"
    if any(k in s for k in ["mouse", "input-mouse", "mx master", "viper", "g pro", "deathadder", "basilisk", "lift", "pebble"]): return "mouse"
    if any(k in s for k in ["keyboard", "input-keyboard", "keychron", "kbd", "mx keys"]): return "keyboard"
    if any(k in s for k in ["watch", "wear", "garmin"]): return "watch"
    if any(k in s for k in ["band", "fit", "mi band", "ring"]): return "band"
    if any(k in s for k in ["phone", "pixel", "galaxy s", "galaxy a", "iphone", "oneplus", "xiaomi", "android"]): return "phone"
    if any(k in s for k in ["gamepad", "controller", "dualsense", "xbox", "input-gaming"]): return "gamepad"
    if any(k in s for k in ["bat", "laptop", "notebook", "battery"]): return "laptop"
    return "device"

def get_bt_icons():
    icons = {}
    try:
        devs = subprocess.check_output(["bluetoothctl", "devices", "Connected"], text=True, stderr=subprocess.DEVNULL)
        for line in devs.splitlines():
            parts = line.split(None, 2)
            if len(parts) >= 3:
                mac, name = parts[1], parts[2]
                info = subprocess.check_output(["bluetoothctl", "info", mac], text=True, stderr=subprocess.DEVNULL)
                m = re.search(r"Icon:\s*(\S+)", info)
                if m:
                    icons[name.lower()] = m.group(1)
    except Exception:
        pass
    return icons

def get_upower_devices():
    devices, seen = [], set()
    bt_icons = get_bt_icons()
    try:
        out = subprocess.check_output(["upower", "-d"], text=True, stderr=subprocess.DEVNULL)
    except Exception:
        out = ""
    for block in out.split("Device: ")[1:]:
        lines = block.splitlines()
        dev_path = lines[0].strip()
        if "DisplayDevice" in dev_path or "line_power" in dev_path: continue
        model, pct, state, kind, icon_name = "", None, "", "", ""
        for line in lines:
            l = line.strip()
            if l.startswith("model:"): model = l.split(":", 1)[1].strip()
            elif l.startswith("native-path:") and not model: model = l.split(":", 1)[1].strip()
            elif l.startswith("icon-name:"): icon_name = l.split(":", 1)[1].strip()
            elif l.startswith("percentage:"):
                m = re.search(r"(\d+)", l)
                if m: pct = int(m.group(1))
            elif l.startswith("state:"): state = l.split(":", 1)[1].strip().lower()
            elif re.match(r"^(battery|mouse|keyboard|gaming-input|headphones|headset|phone|media-player|wearable)\b", l):
                kind = l.split()[0]
        if pct is None: continue
        if not model: model = dev_path.split("/")[-1]
        dev_type = guess_type(model, kind, f"{icon_name} {bt_icons.get(model.lower(), '')}")
        key = (model.lower(), pct)
        if key in seen: continue
        seen.add(key)
        devices.append({"name": model, "percentage": max(0, min(100, pct)), "charging": state in ("charging", "fully-charged"), "type": dev_type})
    if not any(d["type"] == "laptop" for d in devices):
        ps_dir = Path("/sys/class/power_supply")
        if ps_dir.exists():
            for p in sorted(ps_dir.iterdir()):
                if (p / "capacity").exists():
                    try:
                        pct = int((p / "capacity").read_text().strip())
                        st = (p / "status").read_text().strip().lower() if (p / "status").exists() else ""
                        devices.insert(0, {"name": p.name, "percentage": max(0, min(100, pct)), "charging": st in ("charging", "full"), "type": guess_type(p.name, "battery")})
                    except Exception:
                        pass
    return devices

def update_and_get_screentime():
    today = date.today().isoformat()
    now = time.time()
    with file_lock(SCREENTIME_PATH):
        return _update_screentime_locked(today, now)


def _update_screentime_locked(today, now):
    data = {"date": today, "last_ts": now, "apps": {}}
    if SCREENTIME_PATH.exists():
        try:
            old = json.loads(SCREENTIME_PATH.read_text(encoding="utf-8"))
            if old.get("date") == today:
                data = old
        except Exception:
            pass

    dt = min(30.0, max(0.0, now - data.get("last_ts", now)))
    data["last_ts"] = now

    try:
        aw = json.loads(subprocess.check_output(["hyprctl", "activewindow", "-j"], text=True, stderr=subprocess.DEVNULL))
        app_name = aw.get("class") or aw.get("initialClass") or ""
        if app_name:
            clean = app_name.split(".")[-1].capitalize()
            data["apps"][clean] = data["apps"].get(clean, 0.0) + dt
    except Exception:
        pass

    try:
        atomic_write_json(SCREENTIME_PATH, data, indent=None)
    except Exception:
        pass

    total_sec = sum(data["apps"].values())
    sorted_apps = sorted(data["apps"].items(), key=lambda x: x[1], reverse=True)
    top = []
    colors = ["#3b82f6", "#06b6d4", "#4ade80"]
    for i, (name, sec) in enumerate(sorted_apps[:3]):
        top.append({"name": name, "seconds": int(sec), "color": colors[i]})
    other_sec = max(0, int(total_sec - sum(a["seconds"] for a in top)))
    return {"totalSeconds": int(total_sec), "apps": top, "otherSeconds": other_sec}

def list_images():
    exts = {".png", ".jpg", ".jpeg", ".webp", ".gif", ".bmp"}
    items = []
    for folder_name in ["Downloads", "Pictures", "Изображения", "Загрузки"]:
        p = Path.home() / folder_name
        if p.exists():
            for f in sorted(p.iterdir(), key=lambda x: x.stat().st_mtime if x.exists() else 0, reverse=True):
                if f.is_file() and f.suffix.lower() in exts:
                    items.append({"name": f.name, "path": str(f), "folder": folder_name})
    return items[:40]


def get_sys_stats():
    mem_used_gb = 0.0
    mem_total_gb = 16.0
    try:
        info = {}
        for line in Path("/proc/meminfo").read_text().splitlines():
            k, v = line.split(":", 1)
            info[k] = int(v.strip().split()[0])
        total_kb = info.get("MemTotal", 1)
        avail_kb = info.get("MemAvailable", 0)
        mem_total_gb = round(total_kb / 1048576.0, 1)
        mem_used_gb = round((total_kb - avail_kb) / 1048576.0, 1)
    except Exception:
        pass
    disk_used_gb = 0.0
    disk_total_gb = 256.0
    try:
        du = shutil.disk_usage("/")
        disk_total_gb = round(du.total / (1024**3), 1)
        disk_used_gb = round(du.used / (1024**3), 1)
    except Exception:
        pass
    return {
        "memUsed": mem_used_gb,
        "memTotal": mem_total_gb,
        "memPct": int(round((mem_used_gb / max(0.1, mem_total_gb)) * 100)),
        "diskUsed": disk_used_gb,
        "diskTotal": disk_total_gb,
        "diskPct": int(round((disk_used_gb / max(0.1, disk_total_gb)) * 100)),
    }

def main():
    args = sys.argv[1:]
    if "--get-config" in args:
        print(json.dumps(load_config(), ensure_ascii=False))
        return
    if "--save-config" in args:
        payload = read_payload(args, "--save-config") or {}
        with file_lock(CONFIG_PATH):
            cfg = load_config()
            if "editMode" in payload: cfg["editMode"] = bool(payload["editMode"])
            if "widgets" in payload: cfg["widgets"] = payload["widgets"]
            save_config(cfg)
        print(json.dumps({"ok": True, "config": cfg}, ensure_ascii=False))
        return
    if "--add-widget" in args:
        w = read_payload(args, "--add-widget") or {}
        with file_lock(CONFIG_PATH):
            cfg = load_config()
            dup = w.get("type") == "custom_json" and w.get("specPath") and any(
                x.get("type") == "custom_json" and x.get("specPath") == w.get("specPath") for x in cfg["widgets"])
            if not dup:
                offset = (len(cfg["widgets"]) % 5) * 28
                w.setdefault("id", f"w_{int(time.time()*1000)}")
                w.setdefault("x", 60 + offset)
                w.setdefault("y", 60 + offset)
                w.setdefault("styleMode", "auto")
                w.setdefault("opacity", 0.92)
                w.setdefault("scale", 1.0)
                w.setdefault("imagePath", "")
                cfg["widgets"].append(w)
                save_config(cfg)
        print(json.dumps({"ok": True, "config": cfg}, ensure_ascii=False))
        return
    if "--get-reminders" in args:
        print(json.dumps({"reminders": load_reminders()}, ensure_ascii=False))
        return
    if "--save-reminders" in args:
        items = read_payload(args, "--save-reminders") or []
        with file_lock(REMINDERS_PATH):
            save_reminders(items)
        print(json.dumps({"ok": True, "reminders": items}, ensure_ascii=False))
        return
    if "--list-images" in args:
        print(json.dumps({"images": list_images()}, ensure_ascii=False))
        return

    print(json.dumps({
        "devices": get_upower_devices(),
        "screentime": update_and_get_screentime(),
        "sys": get_sys_stats()
    }, ensure_ascii=False))

if __name__ == "__main__":
    main()
