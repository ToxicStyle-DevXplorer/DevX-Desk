#!/usr/bin/env python3
"""DevX HardwareLab helper: serial monitor (stdlib termios), UPower/BlueZ batteries."""

import datetime
import glob
import grp
import json
import os
import pathlib
import re
import select
import shutil
import signal
import subprocess
import sys
import tempfile
import termios

BAUD_MAP = {
    9600: termios.B9600,
    19200: termios.B19200,
    38400: termios.B38400,
    57600: termios.B57600,
    115200: termios.B115200,
    230400: termios.B230400,
    460800: termios.B460800,
    921600: getattr(termios, "B921600", termios.B115200),
}


def run(cmd, timeout=5):
    try:
        proc = subprocess.run(cmd, text=True, capture_output=True, timeout=timeout, check=False)
        return proc.returncode, proc.stdout or "", proc.stderr or ""
    except (OSError, subprocess.SubprocessError):
        return 127, "", ""


def user_in_uucp():
    try:
        uucp_gid = grp.getgrnam("uucp").gr_gid
        return uucp_gid in os.getgroups() or os.getegid() == uucp_gid
    except KeyError:
        return False


def detect_serial_ports():
    ports = []
    for pattern in ("/dev/ttyUSB*", "/dev/ttyACM*"):
        for path in sorted(glob.glob(pattern)):
            name = os.path.basename(path)
            writable = os.access(path, os.R_OK | os.W_OK)
            label = name
            sys_dev = pathlib.Path(f"/sys/class/tty/{name}/device")
            if sys_dev.exists():
                for parent in (sys_dev, sys_dev.resolve().parent, sys_dev.resolve().parent.parent):
                    prod_f = parent / "product"
                    if prod_f.is_file():
                        try:
                            prod = prod_f.read_text(encoding="utf-8", errors="ignore").strip()
                            if prod:
                                label = f"{name} · {prod}"
                                break
                        except OSError:
                            pass
            ports.append({"path": path, "name": name, "label": label, "accessible": writable})
    return ports


def collect_batteries():
    devices = []
    seen_keys = set()

    if shutil.which("upower"):
        code, out, _ = run(["upower", "-e"], timeout=4)
        if code == 0:
            for dev_path in out.splitlines():
                dev_path = dev_path.strip()
                if not dev_path or dev_path.endswith("DisplayDevice") or "line_power_" in dev_path:
                    continue
                ic, info, _ = run(["upower", "-i", dev_path], timeout=3)
                if ic != 0:
                    continue
                m_pct = re.search(r"percentage:\s*(\d+)%", info)
                if not m_pct:
                    continue
                pct = int(m_pct.group(1))
                m_model = re.search(r"model:\s*(.+)", info)
                m_state = re.search(r"state:\s*(.+)", info)
                m_serial = re.search(r"serial:\s*(.+)", info)
                m_native = re.search(r"native-path:\s*(.+)", info)
                model = (m_model.group(1).strip() if m_model else os.path.basename(dev_path))
                state = (m_state.group(1).strip() if m_state else "unknown")
                serial = (m_serial.group(1).strip().lower() if m_serial else "")
                native = (m_native.group(1).strip().lower() if m_native else dev_path.lower())
                kind = "laptop" if "BAT" in dev_path else (
                    "mouse" if "mouse" in dev_path.lower() or "hidpp" in dev_path.lower() else (
                        "keyboard" if "keyboard" in dev_path.lower() else (
                            "audio" if "head" in model.lower() or "ear" in model.lower() or "buds" in model.lower() else "peripheral"
                        )
                    )
                )
                dedup = serial or re.sub(r"[^a-z0-9]", "", model.lower()) or native
                if dedup in seen_keys:
                    continue
                seen_keys.add(dedup)
                devices.append({
                    "name": model,
                    "percent": pct,
                    "state": state,
                    "kind": kind,
                    "source": "upower",
                })

    if shutil.which("bluetoothctl"):
        code, out, _ = run(["bluetoothctl", "devices", "Connected"], timeout=4)
        if code == 0:
            for ln in out.splitlines():
                m = re.match(r"Device\s+([0-9A-Fa-f:]+)\s+(.+)", ln.strip())
                if not m:
                    continue
                mac, name = m.group(1), m.group(2).strip()
                ic, info, _ = run(["bluetoothctl", "info", mac], timeout=3)
                if ic != 0:
                    continue
                m_bat = re.search(r"Battery Percentage:.*\((\d+)\)", info)
                if not m_bat:
                    continue
                dedup = mac.lower()
                name_key = re.sub(r"[^a-z0-9]", "", name.lower())
                if dedup in seen_keys or name_key in seen_keys:
                    continue
                seen_keys.add(dedup)
                seen_keys.add(name_key)
                devices.append({
                    "name": name,
                    "percent": int(m_bat.group(1)),
                    "state": "connected",
                    "kind": "audio",
                    "source": "bluez",
                })
    return devices


def run_serial(port, baud):
    baud_const = BAUD_MAP.get(baud, termios.B115200)
    fd = -1
    old_attrs = None
    running = True

    def _stop(_sig, _frame):
        nonlocal running
        running = False

    signal.signal(signal.SIGTERM, _stop)
    signal.signal(signal.SIGINT, _stop)

    try:
        fd = os.open(port, os.O_RDWR | os.O_NOCTTY | os.O_NONBLOCK)
        old_attrs = termios.tcgetattr(fd)
        attrs = termios.tcgetattr(fd)
        attrs[0] = 0  # iflag
        attrs[1] = 0  # oflag
        attrs[2] = termios.CLOCAL | termios.CREAD | termios.CS8  # cflag
        attrs[3] = 0  # lflag
        attrs[4] = baud_const
        attrs[5] = baud_const
        attrs[6][termios.VMIN] = 0
        attrs[6][termios.VTIME] = 0
        termios.tcsetattr(fd, termios.TCSANOW, attrs)
        print(f"[CONNECTED {port} @ {baud}]", flush=True)

        buf = b""
        stdin_fd = sys.stdin.fileno()
        stdin_buf = b""
        watch = [fd, stdin_fd]
        while running:
            rlist, _, _ = select.select(watch, [], [], 0.2)
            if fd in rlist:
                try:
                    chunk = os.read(fd, 4096)
                    if not chunk:
                        break
                    buf += chunk
                    while b"\n" in buf:
                        line, buf = buf.split(b"\n", 1)
                        print(line.decode("utf-8", errors="replace").rstrip("\r"), flush=True)
                    if len(buf) > 512:
                        print(buf.decode("utf-8", errors="replace"), flush=True)
                        buf = b""
                except BlockingIOError:
                    pass
                except OSError as exc:
                    print(f"[DISCONNECTED: {exc}]", flush=True)
                    break
            if stdin_fd in watch and stdin_fd in rlist:
                data = os.read(stdin_fd, 4096)
                if not data:
                    # EOF: parent closed the pipe -> stop instead of busy-spinning
                    break
                stdin_buf += data
                while b"\n" in stdin_buf:
                    line, stdin_buf = stdin_buf.split(b"\n", 1)
                    try:
                        os.write(fd, line.rstrip(b"\r") + b"\r\n")
                    except BlockingIOError:
                        pass
    except PermissionError:
        print(f"[PERMISSION DENIED on {port} — add user to uucp: sudo usermod -aG uucp $USER]", flush=True)
    except OSError as exc:
        print(f"[SERIAL ERROR: {exc}]", flush=True)
    finally:
        if fd >= 0:
            if old_attrs is not None:
                try:
                    termios.tcsetattr(fd, termios.TCSANOW, old_attrs)
                except OSError:
                    pass
            try:
                os.close(fd)
            except OSError:
                pass
        print("[CLOSED]", flush=True)


def save_log_stdin():
    line = sys.stdin.readline()
    try:
        data = json.loads(line.strip() or "{}")
    except json.JSONDecodeError:
        return {"ok": False, "error": "Invalid log payload"}
    port = re.sub(r"[^A-Za-z0-9._-]", "_", os.path.basename(str(data.get("port", "serial")) or "serial")).strip(".") or "serial"
    text = str(data.get("text", ""))
    out_dir = pathlib.Path.home() / "Documents" / "DevX-SerialLogs"
    try:
        out_dir.mkdir(parents=True, exist_ok=True)
        ts = datetime.datetime.now().strftime("%Y%m%d_%H%M%S")
        out_path = out_dir / f"{port}_{ts}.log"
        n = 2
        while out_path.exists():
            out_path = out_dir / f"{port}_{ts}_{n}.log"
            n += 1
        fd_tmp, tmp = tempfile.mkstemp(dir=str(out_dir), prefix=".serial_", suffix=".tmp")
        try:
            with os.fdopen(fd_tmp, "w", encoding="utf-8") as fh:
                fh.write(text)
            os.replace(tmp, out_path)
        except BaseException:
            try:
                os.unlink(tmp)
            except OSError:
                pass
            raise
    except OSError as exc:
        return {"ok": False, "error": str(exc)}
    return {"ok": True, "path": str(out_path)}


def read_kb_layer(custom_path=""):
    p = pathlib.Path(os.path.expanduser(custom_path or "~/.cache/devx-kb-layer"))
    if not p.is_file():
        return ""
    try:
        raw = p.read_text(encoding="utf-8", errors="ignore").strip()
        if not raw:
            return ""
        try:
            obj = json.loads(raw)
            if isinstance(obj, dict):
                layer = str(obj.get("layer", "Layer"))
                idx = obj.get("index")
                return f"{layer} [#{idx}]" if idx is not None else layer
        except json.JSONDecodeError:
            pass
        return raw[:48]
    except OSError:
        return ""


def main():
    args = sys.argv[1:]
    cmd = args[0] if args else "status"
    if cmd == "status":
        kb_path = args[1] if len(args) > 1 else ""
        print(json.dumps({
            "ok": True,
            "ports": detect_serial_ports(),
            "inUucp": user_in_uucp(),
            "batteries": collect_batteries(),
            "kbLayer": read_kb_layer(kb_path),
        }))
    elif cmd == "serial" and len(args) >= 3:
        run_serial(args[1], int(args[2]))
    elif cmd == "save-log-stdin":
        print(json.dumps(save_log_stdin()))
    else:
        print(json.dumps({"ok": False, "error": f"Unknown command: {cmd}"}))


if __name__ == "__main__":
    main()
