#!/usr/bin/env python3
"""DevX Network helper: Wi-Fi (nmcli), QR share (qrencode), VPN, USB tethering.

Security:
  - Passwords are NEVER passed on argv. Commands `connect-stdin` and `qr-stdin`
    read a single JSON line from sys.stdin (terminated by '\\n') because
    Quickshell.Io.Process has no closeStdin().
  - Wi-Fi PSKs are written to a 0600 temporary file inside XDG_RUNTIME_DIR (or /tmp)
    and deleted immediately in a finally block.
"""

import json
import os
import re
import shutil
import subprocess
import sys
import tempfile


def run(cmd, timeout=15, input_text=None):
    try:
        proc = subprocess.run(
            cmd,
            input=input_text,
            text=True,
            capture_output=True,
            timeout=timeout,
            check=False,
        )
        return proc.returncode, proc.stdout or "", proc.stderr or ""
    except subprocess.TimeoutExpired:
        return 124, "", "Command timed out"
    except OSError as exc:
        return 127, "", str(exc)


def split_terse(line):
    """Split nmcli -t line respecting backslash escapes."""
    out = []
    buf = []
    esc = False
    for ch in line:
        if esc:
            buf.append(ch)
            esc = False
        elif ch == "\\":
            esc = True
        elif ch == ":":
            out.append("".join(buf))
            buf = []
        else:
            buf.append(ch)
    out.append("".join(buf))
    return out


def freq_to_band(freq_str):
    m = re.search(r"(\d+)", freq_str or "")
    if not m:
        return ""
    mhz = int(m.group(1))
    if mhz >= 5925:
        return "6G"
    if mhz >= 4900:
        return "5G"
    if mhz >= 2400:
        return "2.4G"
    return ""


def get_iface_ip_and_gw(iface):
    ip_addr = ""
    gw = ""
    if not iface:
        return ip_addr, gw
    code, out, _ = run(["ip", "-4", "-o", "addr", "show", "dev", iface], timeout=3)
    if code == 0:
        m = re.search(r"\binet\s+([0-9.]+/\d+)", out)
        if m:
            ip_addr = m.group(1)
    code, out, _ = run(["ip", "-4", "route", "show", "dev", iface], timeout=3)
    if code == 0:
        m = re.search(r"\bdefault\s+via\s+([0-9.]+)", out)
        if m:
            gw = m.group(1)
    return ip_addr, gw


def get_iface_operstate(iface):
    try:
        with open(f"/sys/class/net/{iface}/operstate", "r", encoding="utf-8") as f:
            return f.read().strip().lower()
    except OSError:
        return "unknown"


def get_iface_uptime(iface):
    """Best-effort interface uptime from /sys/class/net/<iface> mtime or NM timestamp."""
    try:
        import time
        st = os.stat(f"/sys/class/net/{iface}")
        secs = max(0, int(time.time() - st.st_mtime))
        if secs >= 86400:
            return f"{secs // 86400}d {(secs % 86400) // 3600}h"
        if secs >= 3600:
            return f"{secs // 3600}h {(secs % 3600) // 60}m"
        return f"{secs // 60}m {secs % 60}s"
    except OSError:
        return ""


def parse_saved_wifi_connections():
    saved = {}  # ssid -> con_name
    code, out, _ = run(["nmcli", "-t", "-e", "yes", "-f", "NAME,TYPE,DEVICE", "con", "show"], timeout=5)
    if code != 0:
        return saved, []
    vpn_profiles = []
    for raw in out.splitlines():
        parts = split_terse(raw)
        if len(parts) < 3:
            continue
        name, ctype, dev = parts[0], parts[1], parts[2]
        if ctype in ("802-11-wireless", "wifi"):
            # Try mapping connection name; also query actual ssid if needed
            saved[name] = name
        elif ctype in ("vpn", "wireguard", "tun"):
            vpn_profiles.append({
                "name": name,
                "type": ctype,
                "active": bool(dev and dev != "--"),
                "iface": dev if dev != "--" else "",
                "ip": "",
                "uptime": "",
                "source": "nm",
            })
    return saved, vpn_profiles


def collect_vpns(nm_vpns):
    vpns = list(nm_vpns)
    seen_ifaces = set()
    for v in vpns:
        if v["active"] and v["iface"]:
            ip_addr, _ = get_iface_ip_and_gw(v["iface"])
            v["ip"] = ip_addr
            v["uptime"] = get_iface_uptime(v["iface"])
            seen_ifaces.add(v["iface"])

    # Also detect active kernel VPN/tunnel interfaces (WireGuard, OpenVPN, Proton, Tailscale, Warp)
    try:
        ifaces = sorted(os.listdir("/sys/class/net"))
    except OSError:
        ifaces = []
    for iface in ifaces:
        if iface in seen_ifaces:
            continue
        if re.match(r"^(wg|tun|tap|tailscale|warp|proton|ppp)", iface):
            ip_addr, _ = get_iface_ip_and_gw(iface)
            state = get_iface_operstate(iface)
            if state in ("up", "unknown") or ip_addr:
                vpns.append({
                    "name": iface,
                    "type": "tailscale" if iface.startswith("tailscale") else ("wireguard" if iface.startswith("wg") else "tunnel"),
                    "active": True,
                    "iface": iface,
                    "ip": ip_addr,
                    "uptime": get_iface_uptime(iface),
                    "source": "iface",
                })
    return vpns


def detect_usb_tether():
    usb_ifaces = []
    usb_drivers = {"rndis_host", "cdc_ether", "cdc_ncm", "ipheth", "cdc_subset", "zaurus"}
    try:
        ifaces = sorted(os.listdir("/sys/class/net"))
    except OSError:
        ifaces = []

    nm_states = {}
    code, out, _ = run(["nmcli", "-t", "-e", "yes", "-f", "DEVICE,STATE,CONNECTION", "dev", "status"], timeout=4)
    if code == 0:
        for raw in out.splitlines():
            p = split_terse(raw)
            if len(p) >= 3:
                nm_states[p[0]] = {"state": p[1], "connection": p[2] if p[2] != "--" else ""}

    for iface in ifaces:
        if iface == "lo":
            continue
        dev_path = f"/sys/class/net/{iface}/device"
        if not os.path.exists(dev_path):
            continue
        real_dev = os.path.realpath(dev_path)
        driver = ""
        drv_link = os.path.join(dev_path, "driver")
        if os.path.islink(drv_link):
            driver = os.path.basename(os.readlink(drv_link))
        is_usb = ("/usb" in real_dev) or (driver in usb_drivers) or iface.startswith(("enp0s", "usb", "enx"))
        # Tighten match: avoid PCI ethernet falsely matching enp0s
        if iface.startswith("enp0s") and ("/usb" not in real_dev) and (driver not in usb_drivers):
            is_usb = False
        if not is_usb or driver in ("iwlwifi", "rtw89_pci", "ath9k", "mt7921e", "r8169", "e1000e"):
            continue
        if driver not in usb_drivers and "/usb" not in real_dev:
            continue
        # Exclude USB Wi-Fi dongles
        if os.path.isdir(f"/sys/class/net/{iface}/wireless"):
            continue

        ip_addr, gw = get_iface_ip_and_gw(iface)
        state = get_iface_operstate(iface)
        nm_info = nm_states.get(iface, {"state": state, "connection": ""})
        label = "iPhone USB" if driver == "ipheth" else "Android USB"
        usb_ifaces.append({
            "iface": iface,
            "driver": driver or "usb-net",
            "kind": label,
            "linkState": state,
            "nmState": nm_info["state"],
            "connection": nm_info["connection"],
            "connected": nm_info["state"] == "connected" or bool(ip_addr),
            "ip": ip_addr,
            "gateway": gw,
        })

    # Detect phone plugged in over USB even when tethering is OFF
    phone_hints = []
    phone_vendors = {
        "05ac": "iPhone / Apple",
        "04e8": "Samsung Android",
        "18d1": "Google Pixel",
        "2717": "Xiaomi",
        "2a70": "OnePlus",
        "22d9": "OPPO / Realme",
        "12d1": "Huawei",
        "22b8": "Motorola",
        "0fce": "Sony",
        "0b05": "ASUS",
        "2d95": "Vivo",
    }
    usb_dir = "/sys/bus/usb/devices"
    if os.path.isdir(usb_dir):
        for entry in sorted(os.listdir(usb_dir)):
            vid_p = os.path.join(usb_dir, entry, "idVendor")
            if not os.path.isfile(vid_p):
                continue
            try:
                vid = open(vid_p, "r", encoding="utf-8").read().strip().lower()
                if vid in phone_vendors:
                    prod_p = os.path.join(usb_dir, entry, "product")
                    prod = open(prod_p, "r", encoding="utf-8").read().strip() if os.path.isfile(prod_p) else phone_vendors[vid]
                    if prod and prod not in phone_hints:
                        phone_hints.append(prod)
            except OSError:
                continue

    return {
        "interfaces": usb_ifaces,
        "phoneDetected": len(phone_hints) > 0,
        "phoneNames": phone_hints,
    }


def get_active_iface():
    code, out, _ = run(["ip", "-4", "route", "show", "default"], timeout=3)
    if code == 0:
        m = re.search(r"\bdev\s+(\S+)", out)
        if m:
            return m.group(1)
    try:
        for iface in sorted(os.listdir("/sys/class/net")):
            if iface != "lo" and get_iface_operstate(iface) == "up":
                return iface
    except OSError:
        pass
    return ""


def get_status(message="", error=""):
    nmcli_ok = shutil.which("nmcli") is not None
    qrencode_ok = shutil.which("qrencode") is not None
    res = {
        "ok": error == "",
        "message": message,
        "error": error,
        "nmcliOk": nmcli_ok,
        "qrencodeOk": qrencode_ok,
        "wifiEnabled": False,
        "flightMode": False,
        "wifiIface": "",
        "activeIface": get_active_iface(),
        "activeWifi": None,
        "networks": [],
        "vpns": [],
        "usbTether": detect_usb_tether(),
    }
    if not nmcli_ok:
        res["error"] = error or "nmcli not installed (sudo pacman -S networkmanager)"
        return res

    # Radio states
    code, out, _ = run(["nmcli", "-t", "-f", "WIFI,WWAN", "radio", "all"], timeout=4)
    if code == 0 and out.strip():
        parts = out.strip().splitlines()[0].split(":")
        wifi_st = (parts[0] if len(parts) > 0 else "").strip().lower()
        wwan_st = (parts[1] if len(parts) > 1 else "").strip().lower()
        res["wifiEnabled"] = (wifi_st == "enabled")
        res["flightMode"] = (wifi_st == "disabled" and wwan_st in ("disabled", ""))

    saved_map, nm_vpns = parse_saved_wifi_connections()
    res["vpns"] = collect_vpns(nm_vpns)

    # Identify active Wi-Fi interface and connection name
    wifi_iface = ""
    active_con_name = ""
    code, out, _ = run(["nmcli", "-t", "-e", "yes", "-f", "DEVICE,TYPE,STATE,CONNECTION", "dev", "status"], timeout=4)
    if code == 0:
        for raw in out.splitlines():
            p = split_terse(raw)
            if len(p) >= 4 and p[1] == "wifi":
                if not wifi_iface or p[2] == "connected":
                    wifi_iface = p[0]
                    if p[2] == "connected" and p[3] != "--":
                        active_con_name = p[3]
    res["wifiIface"] = wifi_iface

    # Wi-Fi scan list
    networks = []
    seen = {}
    code, out, _ = run(
        ["nmcli", "-t", "-e", "yes", "-f", "IN-USE,SSID,SIGNAL,FREQ,SECURITY,BSSID,CHAN", "dev", "wifi", "list", "--rescan", "no"],
        timeout=8,
    )
    if code == 0:
        for raw in out.splitlines():
            p = split_terse(raw)
            if len(p) < 5:
                continue
            in_use = (p[0].strip() == "*")
            ssid = p[1]
            if not ssid:
                continue
            try:
                sig = int(p[2].strip())
            except ValueError:
                sig = 0
            freq = p[3].strip()
            sec = p[4].strip()
            bssid = p[5].strip() if len(p) > 5 else ""
            chan = p[6].strip() if len(p) > 6 else ""
            band = freq_to_band(freq)
            saved = (ssid in saved_map) or (in_use and bool(active_con_name))
            item = {
                "ssid": ssid,
                "active": in_use,
                "signal": sig,
                "freq": freq,
                "band": band,
                "chan": chan,
                "bssid": bssid,
                "security": sec if sec and sec != "--" else "Open",
                "secured": bool(sec and sec != "--"),
                "saved": saved,
                "conName": active_con_name if in_use and active_con_name else saved_map.get(ssid, ssid),
            }
            if ssid not in seen:
                seen[ssid] = item
                networks.append(item)
            else:
                prev = seen[ssid]
                if in_use or (not prev["active"] and sig > prev["signal"]):
                    idx = networks.index(prev)
                    networks[idx] = item
                    seen[ssid] = item

    networks.sort(key=lambda n: (not n["active"], not n["saved"], -n["signal"], n["ssid"].lower()))
    res["networks"] = networks

    for n in networks:
        if n["active"]:
            ip_addr, gw = get_iface_ip_and_gw(wifi_iface)
            res["activeWifi"] = {
                "ssid": n["ssid"],
                "iface": wifi_iface,
                "ip": ip_addr,
                "gateway": gw,
                "freq": n["freq"],
                "band": n["band"],
                "signal": n["signal"],
                "security": n["security"],
                "secured": n["secured"],
                "conName": n["conName"],
            }
            break

    return res


def escape_wifi_qr(val):
    return (val or "").replace("\\", "\\\\").replace(";", "\\;").replace(",", "\\,").replace(":", "\\:")


def make_qr_matrix(payload):
    if not shutil.which("qrencode"):
        return None, "qrencode not installed (sudo pacman -S qrencode)"
    code, out, err = run(["qrencode", "-t", "ASCII", "-m", "2", "-o", "-"], timeout=5, input_text=payload)
    if code != 0:
        return None, err.strip() or "qrencode failed"
    lines = [ln.rstrip("\n") for ln in out.splitlines() if len(ln) > 0]
    if not lines:
        return None, "Empty QR output"
    matrix = []
    for ln in lines:
        row = []
        # qrencode -t ASCII emits 2 characters per module ('##' black, '  ' white)
        step = 2 if len(ln) % 2 == 0 else 1
        for i in range(0, len(ln), step):
            row.append(1 if ln[i] == "#" else 0)
        matrix.append(row)
    return matrix, ""


def handle_connect_stdin():
    line = sys.stdin.readline()
    try:
        data = json.loads(line.strip() or "{}")
    except json.JSONDecodeError:
        return get_status(error="Invalid connect payload")

    ssid = str(data.get("ssid", "")).strip()
    password = str(data.get("password", ""))
    security = str(data.get("security", ""))
    saved = bool(data.get("saved", False))
    con_name = str(data.get("conName", ssid)).strip() or ssid

    if not ssid:
        return get_status(error="Empty SSID")

    if saved and not password:
        code, out, err = run(["nmcli", "--wait", "18", "con", "up", "id", con_name], timeout=22)
        if code == 0:
            return get_status(message=f"Connected to {ssid}")
        return get_status(error=(err or out).strip()[:160] or f"Failed to connect to {ssid}")

    if not password and ("open" in security.lower() or security in ("", "--")):
        code, out, err = run(["nmcli", "--wait", "18", "dev", "wifi", "connect", ssid], timeout=22)
        if code == 0:
            return get_status(message=f"Connected to {ssid}")
        return get_status(error=(err or out).strip()[:160] or f"Failed to connect to {ssid}")

    if not password:
        return get_status(error="Password required")

    # Secure path: create profile without password on argv, then pass PSK via 0600 temp passwd-file
    created_new = False
    chk_code, _, _ = run(["nmcli", "con", "show", "id", con_name], timeout=4)
    if chk_code != 0:
        key_mgmt = "sae" if ("WPA3" in security.upper() and "WPA2" not in security.upper()) else "wpa-psk"
        add_code, add_out, add_err = run(
            [
                "nmcli", "con", "add",
                "type", "wifi",
                "con-name", con_name,
                "ssid", ssid,
                "wifi-sec.key-mgmt", key_mgmt,
            ],
            timeout=8,
        )
        if add_code != 0:
            return get_status(error=(add_err or add_out).strip()[:160] or "Failed to create profile")
        created_new = True

    runtime_dir = os.getenv("XDG_RUNTIME_DIR") or tempfile.gettempdir()
    fd, tmp_path = tempfile.mkstemp(prefix="devx-psk-", dir=runtime_dir)
    try:
        os.chmod(tmp_path, 0o600)
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            f.write(f"802-11-wireless-security.psk:{password}\n")
        # Try bringing up with passwd-file (keeps password out of /proc/<pid>/cmdline)
        code, out, err = run(
            ["nmcli", "--wait", "22", "con", "up", "id", con_name, "passwd-file", tmp_path],
            timeout=26,
        )
        if code == 0:
            return get_status(message=f"Connected to {ssid}")
        if created_new:
            run(["nmcli", "con", "delete", "id", con_name], timeout=5)
        return get_status(error=(err or out).strip()[:160] or f"Failed to connect to {ssid}")
    finally:
        try:
            os.unlink(tmp_path)
        except OSError:
            pass


def handle_qr_stdin():
    line = sys.stdin.readline()
    try:
        data = json.loads(line.strip() or "{}")
    except json.JSONDecodeError:
        return {"ok": False, "error": "Invalid QR request"}

    mode = str(data.get("mode", "active"))
    ssid = str(data.get("ssid", "")).strip()
    password = str(data.get("password", ""))
    auth = str(data.get("auth", "WPA")).strip().upper()
    con_name = str(data.get("conName", ssid)).strip()

    if mode == "active" and con_name:
        code, out, err = run(
            ["nmcli", "-s", "-g", "802-11-wireless-security.key-mgmt,802-11-wireless-security.psk", "con", "show", "id", con_name],
            timeout=5,
        )
        if code == 0:
            lines = out.splitlines()
            mgmt = (lines[0].strip() if len(lines) > 0 else "").lower()
            psk = lines[1] if len(lines) > 1 else ""
            password = psk
            if "wpa" in mgmt or "sae" in mgmt:
                auth = "WPA"
            elif "wep" in mgmt:
                auth = "WEP"
            else:
                auth = "nopass"
        elif not password:
            return {"ok": False, "error": (err or "Could not read profile credentials").strip()[:160]}

    if not ssid:
        return {"ok": False, "error": "SSID is empty"}
    if not password and auth != "nopass":
        auth = "nopass"
    if auth not in ("WPA", "WEP", "nopass"):
        auth = "WPA"

    payload = f"WIFI:T:{auth};S:{escape_wifi_qr(ssid)};P:{escape_wifi_qr(password) if auth != 'nopass' else ''};;"
    matrix, err = make_qr_matrix(payload)
    if err:
        return {"ok": False, "error": err}
    return {
        "ok": True,
        "ssid": ssid,
        "auth": auth,
        "hasPassword": bool(password),
        "matrix": matrix,
        "size": len(matrix),
    }


def main():
    args = sys.argv[1:]
    cmd = args[0] if args else "status"

    if cmd == "status":
        print(json.dumps(get_status()))
    elif cmd == "rescan":
        run(["nmcli", "dev", "wifi", "rescan"], timeout=10)
        print(json.dumps(get_status(message="Scan complete")))
    elif cmd == "radio" and len(args) >= 2:
        act = args[1]
        if act == "wifi_on":
            code, _, err = run(["nmcli", "radio", "wifi", "on"], timeout=6)
            print(json.dumps(get_status(message="Wi-Fi enabled" if code == 0 else "", error=err.strip() if code != 0 else "")))
        elif act == "wifi_off":
            code, _, err = run(["nmcli", "radio", "wifi", "off"], timeout=6)
            print(json.dumps(get_status(message="Wi-Fi disabled" if code == 0 else "", error=err.strip() if code != 0 else "")))
        elif act == "flight_on":
            code, _, err = run(["nmcli", "radio", "all", "off"], timeout=6)
            print(json.dumps(get_status(message="Flight mode ON" if code == 0 else "", error=err.strip() if code != 0 else "")))
        elif act == "flight_off":
            code, _, err = run(["nmcli", "radio", "all", "on"], timeout=6)
            print(json.dumps(get_status(message="Flight mode OFF" if code == 0 else "", error=err.strip() if code != 0 else "")))
        else:
            print(json.dumps(get_status(error="Unknown radio action")))
    elif cmd == "connect-stdin":
        print(json.dumps(handle_connect_stdin()))
    elif cmd == "disconnect" and len(args) >= 2:
        target = args[1]
        code, _, err = run(["nmcli", "con", "down", "id", target], timeout=10)
        if code != 0:
            code, _, err = run(["nmcli", "dev", "disconnect", target], timeout=10)
        print(json.dumps(get_status(message="Disconnected" if code == 0 else "", error=err.strip()[:140] if code != 0 else "")))
    elif cmd == "reconnect" and len(args) >= 2:
        target = args[1]
        run(["nmcli", "con", "down", "id", target], timeout=8)
        code, _, err = run(["nmcli", "--wait", "15", "con", "up", "id", target], timeout=20)
        print(json.dumps(get_status(message="Reconnected" if code == 0 else "", error=err.strip()[:140] if code != 0 else "")))
    elif cmd == "forget" and len(args) >= 2:
        target = args[1]
        code, _, err = run(["nmcli", "con", "delete", "id", target], timeout=8)
        print(json.dumps(get_status(message=f"Forgot {target}" if code == 0 else "", error=err.strip()[:140] if code != 0 else "")))
    elif cmd == "vpn-toggle" and len(args) >= 3:
        name, act = args[1], args[2]
        code, _, err = run(["nmcli", "--wait", "15", "con", "up" if act == "up" else "down", "id", name], timeout=20)
        print(json.dumps(get_status(message=f"VPN {name}: {act.upper()}" if code == 0 else "", error=err.strip()[:140] if code != 0 else "")))
    elif cmd == "usb-toggle" and len(args) >= 3:
        iface, act = args[1], args[2]
        if act == "up":
            code, _, err = run(["nmcli", "--wait", "12", "dev", "connect", iface], timeout=16)
        else:
            code, _, err = run(["nmcli", "dev", "disconnect", iface], timeout=10)
        print(json.dumps(get_status(message=f"USB {iface}: {act.upper()}" if code == 0 else "", error=err.strip()[:140] if code != 0 else "")))
    elif cmd == "qr-stdin":
        print(json.dumps(handle_qr_stdin()))
    else:
        print(json.dumps({"ok": False, "error": f"Unknown command: {cmd}"}))


if __name__ == "__main__":
    main()
