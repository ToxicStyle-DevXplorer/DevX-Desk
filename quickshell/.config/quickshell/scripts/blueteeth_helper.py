#!/usr/bin/env python3
"""DevX Blueteeth bridge: BlueZ (bluetoothctl) + PipeWire/PulseAudio sink switcher."""

import json
import re
import shutil
import subprocess
import sys
import time


def run(cmd, timeout=10):
    proc = subprocess.run(
        cmd,
        text=True,
        capture_output=True,
        timeout=timeout,
    )
    return proc.returncode, proc.stdout or "", proc.stderr or ""


def btctl(*args, timeout=12):
    if not shutil.which("bluetoothctl"):
        raise ValueError("bluetoothctl not installed (install bluez-utils)")
    return run(["bluetoothctl", *args], timeout=timeout)


def parse_controller():
    code, out, err = btctl("show", timeout=5)
    if code != 0 and "No default controller" in (out + err):
        return {"available": False, "powered": False, "discovering": False, "name": "No adapter"}
    powered = bool(re.search(r"Powered:\s*yes", out, re.I))
    discovering = bool(re.search(r"Discovering:\s*yes", out, re.I))
    m_name = re.search(r"Alias:\s*(.+)", out) or re.search(r"Name:\s*(.+)", out)
    return {
        "available": True,
        "powered": powered,
        "discovering": discovering,
        "name": (m_name.group(1).strip() if m_name else "Bluetooth"),
    }


def parse_devices():
    code, out, _ = btctl("devices", timeout=6)
    if code != 0:
        return []
    devices = []
    seen = set()
    for line in out.splitlines():
        m = re.match(r"Device\s+([0-9A-Fa-f:]{17})\s*(.*)", line.strip())
        if not m:
            continue
        mac = m.group(1).upper()
        if mac in seen:
            continue
        seen.add(mac)
        fallback_name = m.group(2).strip() or mac
        _, info, _ = btctl("info", mac, timeout=4)
        alias_m = re.search(r"Alias:\s*(.+)", info) or re.search(r"Name:\s*(.+)", info)
        icon_m = re.search(r"Icon:\s*(\S+)", info)
        batt_m = re.search(r"Battery Percentage:.*?\((\d+)\)", info)
        connected = bool(re.search(r"Connected:\s*yes", info, re.I))
        paired = bool(re.search(r"Paired:\s*yes", info, re.I))
        trusted = bool(re.search(r"Trusted:\s*yes", info, re.I))
        icon = icon_m.group(1).strip().lower() if icon_m else ""
        is_audio = (
            "audio" in icon
            or "head" in icon
            or bool(re.search(r"Audio Sink|Handsfree|Headset", info, re.I))
        )
        devices.append(
            {
                "mac": mac,
                "name": alias_m.group(1).strip() if alias_m else fallback_name,
                "icon": icon,
                "connected": connected,
                "paired": paired,
                "trusted": trusted,
                "battery": int(batt_m.group(1)) if batt_m else -1,
                "isAudio": is_audio,
            }
        )
    devices.sort(key=lambda d: (not d["connected"], not d["paired"], d["name"].casefold()))
    return devices


def _classify_sink(name, desc, props):
    hay = f"{name} {desc} {props}".lower()
    if "bluez" in hay or "bluetooth" in hay:
        return "bluetooth"
    if "hdmi" in hay or "displayport" in hay or "usb" in hay:
        return "external"
    return "laptop"


def _friendly_sink_name(desc, kind):
    d = (desc or "").strip()
    if not d:
        return "Bluetooth Audio" if kind == "bluetooth" else "Laptop Speakers"
    if kind == "laptop" and re.search(r"built-in|analog stereo|internal|family 17h|ryzen|intel|alc\d+", d, re.I):
        return "Ноутбук (" + d[:28] + ")"
    return d


def list_sinks_pactl():
    if not shutil.which("pactl"):
        return None
    code, out, _ = run(["pactl", "-f", "json", "list", "sinks"], timeout=5)
    if code != 0 or not out.strip():
        return None
    try:
        raw_sinks = json.loads(out)
    except ValueError:
        return None
    _, def_out, _ = run(["pactl", "get-default-sink"], timeout=4)
    default_name = def_out.strip()
    sinks = []
    for s in raw_sinks:
        sname = s.get("name") or ""
        desc = s.get("description") or sname
        props = json.dumps(s.get("properties") or {})
        kind = _classify_sink(sname, desc, props)
        vol_map = s.get("volume") or {}
        vol_pct = 50
        for ch in vol_map.values():
            m = re.search(r"(\d+)%", str(ch.get("value_percent", "")))
            if m:
                vol_pct = int(m.group(1))
                break
        sinks.append(
            {
                "id": sname,
                "backend": "pactl",
                "name": _friendly_sink_name(desc, kind),
                "rawName": desc,
                "kind": kind,
                "isDefault": sname == default_name,
                "volume": max(0, min(150, vol_pct)),
                "muted": bool(s.get("mute", False)),
            }
        )
    sinks.sort(key=lambda x: (not x["isDefault"], 0 if x["kind"] == "bluetooth" else (1 if x["kind"] == "laptop" else 2), x["name"].casefold()))
    return sinks


def list_sinks_wpctl():
    if not shutil.which("wpctl"):
        return []
    code, out, _ = run(["wpctl", "status"], timeout=5)
    if code != 0:
        return []
    sinks = []
    in_audio = False
    in_sinks = False
    for line in out.splitlines():
        if line.startswith("Audio"):
            in_audio = True
            continue
        if in_audio and re.match(r"^[A-Z]", line):
            break
        if not in_audio:
            continue
        if "Sinks:" in line:
            in_sinks = True
            continue
        if in_sinks and ("Sources:" in line or "Filters:" in line or "Streams:" in line or line.strip() == "├" or line.strip() == "│"):
            if "Sources:" in line or "Filters:" in line or "Streams:" in line:
                in_sinks = False
                continue
        if in_sinks:
            m = re.search(r"(\*?)\s*(\d+)\.\s+(.+?)\s+\[vol:\s*([0-9.]+)(\s+MUTED)?\]", line)
            if not m:
                continue
            is_def = m.group(1) == "*"
            sid = m.group(2)
            desc = m.group(3).strip()
            vol = int(round(float(m.group(4)) * 100))
            muted = bool(m.group(5))
            kind = _classify_sink(desc, desc, "")
            sinks.append(
                {
                    "id": sid,
                    "backend": "wpctl",
                    "name": _friendly_sink_name(desc, kind),
                    "rawName": desc,
                    "kind": kind,
                    "isDefault": is_def,
                    "volume": max(0, min(150, vol)),
                    "muted": muted,
                }
            )
    sinks.sort(key=lambda x: (not x["isDefault"], 0 if x["kind"] == "bluetooth" else (1 if x["kind"] == "laptop" else 2), x["name"].casefold()))
    return sinks


def get_sinks():
    sinks = list_sinks_pactl()
    if sinks is None:
        sinks = list_sinks_wpctl()
    return sinks


def get_status():
    ctrl = parse_controller()
    devices = parse_devices() if ctrl["available"] else []
    sinks = get_sinks()
    active_sink = next((s for s in sinks if s["isDefault"]), sinks[0] if sinks else None)
    return {
        "ok": True,
        "controller": ctrl,
        "devices": devices,
        "sinks": sinks,
        "activeSink": active_sink,
    }


def set_sink(sink_id):
    if shutil.which("pactl") and not sink_id.isdigit():
        code, _, err = run(["pactl", "set-default-sink", sink_id], timeout=5)
        if code != 0:
            raise ValueError(err.strip() or "Failed to switch audio sink")
        # Move all active streams immediately to the new sink
        _, inputs, _ = run(["pactl", "list", "short", "sink-inputs"], timeout=4)
        for line in inputs.splitlines():
            parts = line.split()
            if parts and parts[0].isdigit():
                run(["pactl", "move-sink-input", parts[0], sink_id], timeout=3)
    elif shutil.which("wpctl"):
        code, _, err = run(["wpctl", "set-default", sink_id], timeout=5)
        if code != 0:
            raise ValueError(err.strip() or "Failed to switch audio sink")
    else:
        raise ValueError("Neither pactl nor wpctl found")


def main(command="status", *args):
    if command == "status":
        return get_status()

    if command == "power":
        state = (args[0] if args else "on").lower()
        if state not in ("on", "off"):
            raise ValueError("Usage: power <on|off>")
        if state == "on" and shutil.which("rfkill"):
            run(["rfkill", "unblock", "bluetooth"], timeout=4)
        code, out, err = btctl("power", state, timeout=8)
        if code != 0:
            raise ValueError((err or out).strip() or "Failed to toggle Bluetooth power")
        time.sleep(0.25)
        res = get_status()
        res["message"] = "Bluetooth ON" if state == "on" else "Bluetooth OFF"
        return res

    if command == "scan":
        # Run a short discovery pass (6s) and return refreshed devices
        btctl("--timeout", "6", "scan", "on", timeout=9)
        res = get_status()
        res["message"] = "Scan complete"
        return res

    if command == "connect":
        if not args:
            raise ValueError("Usage: connect <MAC>")
        mac = args[0].upper()
        _, info, _ = btctl("info", mac, timeout=4)
        if not re.search(r"Paired:\s*yes", info, re.I):
            btctl("pair", mac, timeout=15)
        btctl("trust", mac, timeout=5)
        code, out, err = btctl("connect", mac, timeout=15)
        if code != 0 and "Connection successful" not in out:
            raise ValueError((err or out).strip()[-220:] or f"Failed to connect {mac}")
        time.sleep(0.8)
        res = get_status()
        res["message"] = f"Connected {mac}"
        return res

    if command == "disconnect":
        if not args:
            raise ValueError("Usage: disconnect <MAC>")
        mac = args[0].upper()
        code, out, err = btctl("disconnect", mac, timeout=10)
        if code != 0 and "Successful disconnected" not in out:
            raise ValueError((err or out).strip()[-220:] or f"Failed to disconnect {mac}")
        time.sleep(0.4)
        res = get_status()
        res["message"] = f"Disconnected {mac}"
        return res

    if command == "remove":
        if not args:
            raise ValueError("Usage: remove <MAC>")
        mac = args[0].upper()
        code, out, err = btctl("remove", mac, timeout=8)
        if code != 0:
            raise ValueError((err or out).strip()[-220:] or f"Failed to remove {mac}")
        res = get_status()
        res["message"] = f"Removed {mac}"
        return res

    if command == "set-sink":
        if not args:
            raise ValueError("Usage: set-sink <sink_id>")
        set_sink(args[0])
        res = get_status()
        res["message"] = "Audio output switched"
        return res

    if command == "set-volume":
        if not args:
            raise ValueError("Usage: set-volume <0..100>")
        pct = max(0, min(100, int(round(float(args[0])))))
        if shutil.which("wpctl"):
            run(["wpctl", "set-volume", "-l", "1.0", "@DEFAULT_AUDIO_SINK@", f"{pct}%"], timeout=4)
        elif shutil.which("pactl"):
            run(["pactl", "set-sink-volume", "@DEFAULT_SINK@", f"{pct}%"], timeout=4)
        res = get_status()
        res["message"] = f"Volume {pct}%"
        return res

    if command == "toggle-mute":
        if shutil.which("wpctl"):
            run(["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "toggle"], timeout=4)
        elif shutil.which("pactl"):
            run(["pactl", "set-sink-mute", "@DEFAULT_SINK@", "toggle"], timeout=4)
        return get_status()

    raise ValueError("Unknown command: " + command)


if __name__ == "__main__":
    try:
        payload = main(*sys.argv[1:])
    except Exception as exc:
        payload = {"ok": False, "error": str(exc)[:260]}
    print(json.dumps(payload, ensure_ascii=False))
