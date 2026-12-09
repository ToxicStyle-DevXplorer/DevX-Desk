#!/usr/bin/env python3
import json
import re
import subprocess
import sys
from pathlib import Path

CONFIG_PATH = Path.home() / ".config/quickshell/widgets.json"

DEFAULT_CONFIG = {
    "batteryCircles": {
        "enabled": True,
        "size": "2x2",
        "x": 48,
        "y": 48,
        "editMode": False,
        "styleMode": "auto",
        "opacity": 0.92
    }
}

def load_config():
    if CONFIG_PATH.exists():
        try:
            data = json.loads(CONFIG_PATH.read_text(encoding="utf-8"))
            cfg = DEFAULT_CONFIG.copy()
            cfg["batteryCircles"] = {**DEFAULT_CONFIG["batteryCircles"], **data.get("batteryCircles", {})}
            return cfg
        except Exception:
            pass
    return DEFAULT_CONFIG

def save_config(data):
    CONFIG_PATH.parent.mkdir(parents=True, exist_ok=True)
    CONFIG_PATH.write_text(json.dumps(data, indent=2, ensure_ascii=False), encoding="utf-8")

def guess_type(name: str, kind: str = "", icon: str = "") -> str:
    s = f"{name} {kind} {icon}".lower()
    if any(k in s for k in ["bud", "airpod", "tws", "freebud", "galaxy buds", "earbud"]):
        return "buds"
    if any(k in s for k in ["headphone", "headset", "audio-head", "wh-", "xm4", "xm5", "qc", "jbl", "sony", "bose"]):
        return "headphones"
    if any(k in s for k in ["mouse", "input-mouse", "mx master", "viper", "g pro", "deathadder", "basilisk", "lift", "pebble"]):
        return "mouse"
    if any(k in s for k in ["keyboard", "input-keyboard", "keychron", "kbd", "mx keys"]):
        return "keyboard"
    if any(k in s for k in ["watch", "wear", "garmin"]):
        return "watch"
    if any(k in s for k in ["band", "fit", "mi band", "ring"]):
        return "band"
    if any(k in s for k in ["phone", "pixel", "galaxy s", "galaxy a", "iphone", "oneplus", "xiaomi", "android"]):
        return "phone"
    if any(k in s for k in ["gamepad", "controller", "dualsense", "xbox", "input-gaming"]):
        return "gamepad"
    if any(k in s for k in ["bat", "laptop", "notebook", "battery"]):
        return "laptop"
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
    devices = []
    seen = set()
    bt_icons = get_bt_icons()
    try:
        out = subprocess.check_output(["upower", "-d"], text=True, stderr=subprocess.DEVNULL)
    except Exception:
        out = ""

    blocks = out.split("Device: ")
    for block in blocks[1:]:
        lines = block.splitlines()
        dev_path = lines[0].strip()
        if "DisplayDevice" in dev_path or "line_power" in dev_path:
            continue

        model = ""
        pct = None
        state = ""
        kind = ""
        icon_name = ""

        for line in lines:
            l = line.strip()
            if l.startswith("model:"):
                model = l.split(":", 1)[1].strip()
            elif l.startswith("native-path:") and not model:
                model = l.split(":", 1)[1].strip()
            elif l.startswith("icon-name:"):
                icon_name = l.split(":", 1)[1].strip()
            elif l.startswith("percentage:"):
                m = re.search(r"(\d+)", l)
                if m:
                    pct = int(m.group(1))
            elif l.startswith("state:"):
                state = l.split(":", 1)[1].strip().lower()
            elif re.match(r"^(battery|mouse|keyboard|gaming-input|headphones|headset|phone|media-player|wearable)\b", l):
                kind = l.split()[0]

        if pct is None:
            continue
        if not model:
            model = dev_path.split("/")[-1]

        bt_icon = bt_icons.get(model.lower(), "")
        dev_type = guess_type(model, kind, f"{icon_name} {bt_icon}")
        key = (model.lower(), pct)
        if key in seen:
            continue
        seen.add(key)

        devices.append({
            "name": model,
            "percentage": max(0, min(100, pct)),
            "charging": state in ("charging", "fully-charged"),
            "type": dev_type
        })

    if not any(d["type"] == "laptop" for d in devices):
        ps_dir = Path("/sys/class/power_supply")
        if ps_dir.exists():
            for p in sorted(ps_dir.iterdir()):
                cap_file = p / "capacity"
                if cap_file.exists():
                    try:
                        pct = int(cap_file.read_text().strip())
                        status = (p / "status").read_text().strip().lower() if (p / "status").exists() else ""
                        devices.insert(0, {
                            "name": p.name,
                            "percentage": max(0, min(100, pct)),
                            "charging": status in ("charging", "full"),
                            "type": guess_type(p.name, "battery")
                        })
                    except Exception:
                        pass

    return devices

def main():
    args = sys.argv[1:]
    if "--get-config" in args:
        print(json.dumps(load_config(), ensure_ascii=False))
        return
    if "--save-config" in args:
        idx = args.index("--save-config")
        payload = json.loads(args[idx + 1])
        cfg = load_config()
        cfg["batteryCircles"] = {**cfg["batteryCircles"], **payload}
        save_config(cfg)
        print(json.dumps({"ok": True, "config": cfg}, ensure_ascii=False))
        return
    print(json.dumps({"devices": get_upower_devices()}, ensure_ascii=False))

if __name__ == "__main__":
    main()
