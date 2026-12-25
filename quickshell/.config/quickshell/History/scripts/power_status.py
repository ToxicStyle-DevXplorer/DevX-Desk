#!/usr/bin/env python3
"""
DevX-Desk Power & Session telemetry helper.
Outputs a single JSON object with uptime, host/user, power profile,
battery/AC status, Hyprland eco flag, and current wallpaper path.
"""

import glob
import json
import os
import platform
import pwd
import socket
import subprocess


def read_text(path: str, default: str = "") -> str:
    try:
        with open(path, "r", encoding="utf-8") as f:
            return f.read().strip()
    except OSError:
        return default


def get_uptime() -> str:
    raw = read_text("/proc/uptime")
    if not raw:
        return "UP 00M"
    try:
        total_sec = int(float(raw.split()[0]))
    except (ValueError, IndexError):
        return "UP 00M"

    days = total_sec // 86400
    hours = (total_sec % 86400) // 3600
    mins = (total_sec % 3600) // 60
    if days > 0:
        return f"UP {days}D {hours:02d}H"
    if hours > 0:
        return f"UP {hours:02d}H {mins:02d}M"
    return f"UP {mins:02d}M"


def get_power_profile() -> str:
    try:
        res = subprocess.run(
            ["powerprofilesctl", "get"],
            capture_output=True,
            text=True,
            timeout=1.5,
            check=False,
        )
        val = res.stdout.strip().lower()
        if val in ("performance", "balanced", "power-saver"):
            return val
    except (OSError, subprocess.SubprocessError):
        pass
    return "balanced"


def get_power_supply() -> dict:
    bat_dirs = sorted(glob.glob("/sys/class/power_supply/BAT*"))
    has_battery = len(bat_dirs) > 0
    bat_pct = -1
    bat_status = "AC"

    if has_battery:
        cap_raw = read_text(os.path.join(bat_dirs[0], "capacity"))
        if cap_raw.isdigit():
            bat_pct = max(0, min(100, int(cap_raw)))
        bat_status = read_text(os.path.join(bat_dirs[0], "status"), "Unknown")

    ac_online = True
    ac_files = sorted(
        glob.glob("/sys/class/power_supply/AC*/online")
        + glob.glob("/sys/class/power_supply/ADP*/online")
    )
    if ac_files:
        ac_online = read_text(ac_files[0], "1") == "1"
    elif has_battery:
        ac_online = bat_status.lower() != "discharging"

    return {
        "hasBattery": has_battery,
        "batteryPercent": bat_pct,
        "batteryStatus": bat_status,
        "acOnline": ac_online,
    }


def main() -> None:
    home = os.path.expanduser("~")
    user = os.getenv("USER") or pwd.getpwuid(os.getuid()).pw_name
    host = socket.gethostname()
    kernel = platform.release().split("-")[0]

    eco_flag = read_text(os.path.join(home, ".cache", "devx-on-battery"), "0") == "1"

    wall_link = os.path.join(home, ".cache", "devx-current-wall.img")
    wall_path = os.path.realpath(wall_link) if os.path.exists(wall_link) else ""

    supply = get_power_supply()
    payload = {
        "uptime": get_uptime(),
        "user": user,
        "host": host,
        "kernel": kernel,
        "profile": get_power_profile(),
        "ecoMode": eco_flag,
        "wallPath": wall_path,
        **supply,
    }
    print(json.dumps(payload))


if __name__ == "__main__":
    main()
