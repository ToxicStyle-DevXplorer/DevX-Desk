#!/usr/bin/env python3
"""DevX AudioMixer card profile helper (pactl / wpctl fallback)."""

import json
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


def list_cards():
    if not shutil.which("pactl"):
        return {"ok": False, "error": "pactl not installed (sudo pacman -S libpulse)", "cards": []}

    code, out, err = run(["pactl", "-f", "json", "list", "cards"], timeout=6)
    cards = []
    if code == 0 and out.strip():
        try:
            raw_cards = json.loads(out)
            for c in raw_cards:
                name = str(c.get("name", ""))
                props = c.get("properties", {}) or {}
                desc = str(props.get("device.description") or props.get("device.product.name") or name)
                active_profile = str(c.get("active_profile") or "")
                bus = str(props.get("device.bus") or "")
                profiles_obj = c.get("profiles") or {}
                profiles = []
                for pname, pinfo in profiles_obj.items():
                    avail = True
                    if isinstance(pinfo, dict):
                        avail = str(pinfo.get("available", "yes")).lower() != "no"
                        pdesc = str(pinfo.get("description") or pname)
                    else:
                        pdesc = pname
                    if not avail and pname != active_profile:
                        continue
                    profiles.append({
                        "name": pname,
                        "label": short_profile_label(pname, pdesc),
                        "description": pdesc,
                        "active": pname == active_profile,
                    })
                profiles.sort(key=lambda p: (not p["active"], p["name"] == "off", p["label"].lower()))
                cards.append({
                    "name": name,
                    "description": desc,
                    "bus": bus,
                    "isBluetooth": bus.lower() == "bluetooth" or "bluez" in name.lower(),
                    "activeProfile": active_profile,
                    "profiles": profiles,
                })
            return {"ok": True, "cards": cards}
        except json.JSONDecodeError:
            pass

    # Text fallback if pactl -f json is unavailable
    code, out, err = run(["pactl", "list", "cards"], timeout=6)
    if code != 0:
        return {"ok": False, "error": (err or "pactl failed").strip()[:140], "cards": []}
    cur = None
    in_profiles = False
    for raw in out.splitlines():
        if raw.startswith("Card #"):
            if cur:
                cards.append(cur)
            cur = {"name": "", "description": "", "bus": "", "isBluetooth": False, "activeProfile": "", "profiles": []}
            in_profiles = False
        elif cur is None:
            continue
        elif raw.strip().startswith("Name:"):
            cur["name"] = raw.split(":", 1)[1].strip()
            cur["isBluetooth"] = "bluez" in cur["name"].lower()
        elif raw.strip().startswith("device.description ="):
            cur["description"] = raw.split("=", 1)[1].strip().strip('"')
        elif raw.strip().startswith("Profiles:"):
            in_profiles = True
        elif raw.strip().startswith("Active Profile:"):
            in_profiles = False
            cur["activeProfile"] = raw.split(":", 1)[1].strip()
        elif in_profiles and ":" in raw and raw.startswith("\t\t"):
            pname = raw.strip().split(":", 1)[0].strip()
            pdesc = raw.strip().split(":", 1)[1].split("(", 1)[0].strip()
            cur["profiles"].append({
                "name": pname,
                "label": short_profile_label(pname, pdesc),
                "description": pdesc,
                "active": False,
            })
    if cur:
        cards.append(cur)
    for c in cards:
        if not c["description"]:
            c["description"] = c["name"]
        for p in c["profiles"]:
            p["active"] = (p["name"] == c["activeProfile"])
    return {"ok": True, "cards": cards}


def short_profile_label(name, desc):
    low = name.lower()
    if low == "off":
        return "Off"
    if "a2dp" in low:
        return "A2DP" + (" SBC" if "sbc" in low else (" AAC" if "aac" in low else (" LDAC" if "ldac" in low else "")))
    if "headset-head-unit" in low or "hfp" in low or "hsp" in low:
        return "HFP/HSP"
    if "analog-stereo" in low and "input" not in low:
        return "Analog"
    if "hdmi" in low:
        m = re.search(r"hdmi-stereo(?:-extra(\d+))?", low)
        return f"HDMI {m.group(1)}" if m and m.group(1) else "HDMI"
    if len(desc) <= 22:
        return desc
    return desc[:20] + "…"


def main():
    args = sys.argv[1:]
    cmd = args[0] if args else "cards"
    if cmd == "cards":
        print(json.dumps(list_cards()))
    elif cmd == "set-profile" and len(args) >= 3:
        code, _, err = run(["pactl", "set-card-profile", args[1], args[2]], timeout=6)
        res = list_cards()
        if code != 0:
            res["ok"] = False
            res["error"] = err.strip()[:140] or "Failed to set profile"
        print(json.dumps(res))
    elif cmd == "set-default" and len(args) >= 2:
        code, _, err = run(["wpctl", "set-default", str(args[1])], timeout=4)
        print(json.dumps({"ok": code == 0, "error": err.strip()[:140] if code != 0 else ""}))
    else:
        print(json.dumps({"ok": False, "error": f"Unknown command: {cmd}"}))


if __name__ == "__main__":
    main()
