#!/usr/bin/env python3
"""DevX DeviceBridge helper: kdeconnect-cli, localsend, scrcpy, adb, upower/bluez batteries."""

import json
import os
import re
import shutil
import subprocess
import sys


def run(cmd, timeout=6):
    try:
        proc = subprocess.run(cmd, text=True, capture_output=True, timeout=timeout, check=False)
        return proc.returncode, proc.stdout or "", proc.stderr or ""
    except (OSError, subprocess.SubprocessError) as exc:
        return 127, "", str(exc)


def detect_backends():
    ls_bin = shutil.which("localsend") or shutil.which("localsend_app")
    return {
        "kdeconnect": shutil.which("kdeconnect-cli") is not None,
        "localsend": ls_bin is not None,
        "localsendBin": ls_bin or "",
        "scrcpy": shutil.which("scrcpy") is not None,
        "adb": shutil.which("adb") is not None,
    }


def list_kdeconnect_devices():
    if not shutil.which("kdeconnect-cli"):
        return []
    code, out, _ = run(["kdeconnect-cli", "--list-available", "--id-name-only"], timeout=5)
    if code != 0:
        return []
    devs = []
    for ln in out.splitlines():
        ln = ln.strip()
        if not ln:
            continue
        parts = ln.split(None, 1)
        did = parts[0]
        name = parts[1].strip() if len(parts) > 1 else did
        bat = -1
        charging = False
        if shutil.which("gdbus"):
            bc, bout, _ = run(
                [
                    "gdbus", "call", "--session",
                    "--dest", "org.kde.kdeconnect",
                    "--object-path", f"/modules/kdeconnect/devices/{did}/battery",
                    "--method", "org.freedesktop.DBus.Properties.Get",
                    "org.kde.kdeconnect.device.battery", "charge",
                ],
                timeout=3,
            )
            if bc == 0:
                m = re.search(r"(-?\d+)", bout)
                if m:
                    bat = int(m.group(1))
            cc, cout, _ = run(
                [
                    "gdbus", "call", "--session",
                    "--dest", "org.kde.kdeconnect",
                    "--object-path", f"/modules/kdeconnect/devices/{did}/battery",
                    "--method", "org.freedesktop.DBus.Properties.Get",
                    "org.kde.kdeconnect.device.battery", "isCharging",
                ],
                timeout=3,
            )
            if cc == 0 and "true" in cout.lower():
                charging = True
        devs.append({"id": did, "name": name, "battery": bat, "charging": charging, "source": "kdeconnect"})
    return devs


def list_adb_devices():
    if not shutil.which("adb"):
        return []
    code, out, _ = run(["adb", "devices", "-l"], timeout=4)
    if code != 0:
        return []
    devs = []
    for ln in out.splitlines()[1:]:
        ln = ln.strip()
        if not ln:
            continue
        parts = ln.split()
        if len(parts) >= 2:
            m_model = re.search(r"model:(\S+)", ln)
            devs.append({
                "serial": parts[0],
                "state": parts[1],
                "model": m_model.group(1).replace("_", " ") if m_model else parts[0],
            })
    return devs


def list_peripherals():
    items = []
    seen = set()
    if shutil.which("bluetoothctl"):
        code, out, _ = run(["bluetoothctl", "devices", "Connected"], timeout=4)
        if code == 0:
            for ln in out.splitlines():
                m = re.match(r"Device\s+([0-9A-Fa-f:]+)\s+(.+)", ln.strip())
                if not m:
                    continue
                mac, name = m.group(1), m.group(2).strip()
                ic, info, _ = run(["bluetoothctl", "info", mac], timeout=3)
                bat = -1
                if ic == 0:
                    mb = re.search(r"Battery Percentage:.*\((\d+)\)", info)
                    if mb:
                        bat = int(mb.group(1))
                seen.add(name.lower())
                items.append({"name": name, "percent": bat, "kind": "bluetooth"})
    if shutil.which("upower"):
        code, out, _ = run(["upower", "-e"], timeout=3)
        if code == 0:
            for dp in out.splitlines():
                dp = dp.strip()
                if not dp or "BAT" in dp or "DisplayDevice" in dp or "line_power_" in dp:
                    continue
                ic, info, _ = run(["upower", "-i", dp], timeout=3)
                if ic != 0:
                    continue
                mp = re.search(r"percentage:\s*(\d+)%", info)
                if not mp:
                    continue
                mm = re.search(r"model:\s*(.+)", info)
                name = mm.group(1).strip() if mm else os.path.basename(dp)
                if name.lower() in seen:
                    continue
                seen.add(name.lower())
                items.append({"name": name, "percent": int(mp.group(1)), "kind": "upower"})
    return items


def main():
    args = sys.argv[1:]
    cmd = args[0] if args else "status"
    backends = detect_backends()

    if cmd == "status":
        print(json.dumps({
            "ok": True,
            "backends": backends,
            "kdeDevices": list_kdeconnect_devices(),
            "adbDevices": list_adb_devices(),
            "peripherals": list_peripherals(),
        }))
    elif cmd == "ring" and len(args) >= 2:
        if not backends["kdeconnect"]:
            print(json.dumps({"ok": False, "error": "kdeconnect-cli not installed"}))
            return
        code, _, err = run(["kdeconnect-cli", "-d", args[1], "--ring"], timeout=6)
        print(json.dumps({"ok": code == 0, "message": "Ringing device…" if code == 0 else "", "error": err.strip()[:140]}))
    elif cmd == "send-clipboard" and len(args) >= 2:
        if not backends["kdeconnect"]:
            print(json.dumps({"ok": False, "error": "kdeconnect-cli not installed"}))
            return
        code, _, err = run(["kdeconnect-cli", "-d", args[1], "--send-clipboard"], timeout=6)
        print(json.dumps({"ok": code == 0, "message": "Clipboard sent" if code == 0 else "", "error": err.strip()[:140]}))
    elif cmd == "share-text-stdin" and len(args) >= 2:
        line = sys.stdin.readline()
        try:
            data = json.loads(line.strip() or "{}")
        except json.JSONDecodeError:
            print(json.dumps({"ok": False, "error": "Bad payload"}))
            return
        text = str(data.get("text", "")).strip()
        if not backends["kdeconnect"]:
            print(json.dumps({"ok": False, "error": "kdeconnect-cli not installed"}))
            return
        if not text:
            print(json.dumps({"ok": False, "error": "Empty text/URL"}))
            return
        code, _, err = run(["kdeconnect-cli", "-d", args[1], "--share-text", text], timeout=8)
        print(json.dumps({"ok": code == 0, "message": "Shared text/link" if code == 0 else "", "error": err.strip()[:140]}))
    elif cmd == "share-file" and len(args) >= 3:
        if not backends["kdeconnect"]:
            print(json.dumps({"ok": False, "error": "kdeconnect-cli not installed"}))
            return
        path = os.path.expanduser(args[2])
        if not os.path.isfile(path):
            print(json.dumps({"ok": False, "error": f"File not found: {path}"}))
            return
        code, _, err = run(["kdeconnect-cli", "-d", args[1], "--share", path], timeout=12)
        print(json.dumps({"ok": code == 0, "message": f"Sent {os.path.basename(path)}" if code == 0 else "", "error": err.strip()[:140]}))
    elif cmd == "launch-scrcpy":
        if not backends["scrcpy"]:
            print(json.dumps({"ok": False, "error": "scrcpy not installed (sudo pacman -S scrcpy android-tools)"}))
            return
        sc_cmd = ["scrcpy", "--always-on-top"]
        if len(args) >= 2 and args[1]:
            sc_cmd.extend(["-s", args[1]])
        subprocess.Popen(sc_cmd, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
        print(json.dumps({"ok": True, "message": "Launched scrcpy"}))
    elif cmd == "launch-localsend":
        if not backends["localsend"]:
            print(json.dumps({"ok": False, "error": "localsend not installed (yay -S localsend-bin)"}))
            return
        subprocess.Popen([backends["localsendBin"]], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
        print(json.dumps({"ok": True, "message": "Launched LocalSend"}))
    else:
        print(json.dumps({"ok": False, "error": f"Unknown command: {cmd}"}))


if __name__ == "__main__":
    main()
