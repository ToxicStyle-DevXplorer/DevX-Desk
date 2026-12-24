#!/usr/bin/env python3
"""DevX DevPorts helper: local ports (ss), docker containers, systemd units, logs & safe stop."""

import json
import os
import re
import shutil
import signal
import subprocess
import sys

DEV_PORTS = {
    3000, 3001, 3002, 4000, 4173, 4200, 4321, 5000, 5173, 5174, 5432, 5500,
    6379, 8000, 8001, 8080, 8081, 8088, 8443, 8888, 9000, 9090, 9222, 11434, 27017,
}
SYSTEM_DEV_UNITS = [
    "docker.service", "postgresql.service", "mariadb.service", "redis.service",
    "nginx.service", "caddy.service", "sshd.service", "NetworkManager.service",
    "bluetooth.service", "tailscaled.service", "ollama.service",
]


def run(cmd, timeout=6):
    try:
        proc = subprocess.run(cmd, text=True, capture_output=True, timeout=timeout, check=False)
        return proc.returncode, proc.stdout or "", proc.stderr or ""
    except (OSError, subprocess.SubprocessError) as exc:
        return 127, "", str(exc)


def parse_ss(proto_flag, proto_name):
    code, out, _ = run(["ss", proto_flag, "-H"], timeout=4)
    if code != 0:
        return []
    rows = []
    seen = set()
    for line in out.splitlines():
        parts = line.split()
        if len(parts) < 5:
            continue
        local = parts[3]
        # Extract port from IPv4 or IPv6 [::]:port
        m_port = re.search(r":(\d+)$", local)
        if not m_port:
            continue
        port = int(m_port.group(1))
        addr = local[: m_port.start()]
        proc_name = ""
        pid = -1
        users_col = " ".join(parts[5:])
        m_proc = re.search(r'\("([^"]+)",pid=(\d+)', users_col)
        if m_proc:
            proc_name = m_proc.group(1)
            pid = int(m_proc.group(2))
        key = (proto_name, addr, port, pid)
        if key in seen:
            continue
        seen.add(key)
        rows.append({
            "proto": proto_name,
            "addr": addr,
            "port": port,
            "process": proc_name or "unknown",
            "pid": pid,
            "isDev": port in DEV_PORTS,
            "url": f"http://localhost:{port}",
        })
    rows.sort(key=lambda r: (not r["isDev"], r["port"], r["process"]))
    return rows


def get_docker():
    if not shutil.which("docker"):
        return {"available": False, "error": "docker not installed (sudo pacman -S docker)", "containers": []}
    code, out, err = run(["docker", "ps", "-a", "--format", "{{json .}}"], timeout=5)
    if code != 0:
        return {"available": False, "error": (err or "Docker daemon unavailable").strip()[:140], "containers": []}
    containers = []
    for ln in out.splitlines():
        ln = ln.strip()
        if not ln:
            continue
        try:
            obj = json.loads(ln)
            containers.append({
                "id": str(obj.get("ID", "")),
                "name": str(obj.get("Names", "")),
                "image": str(obj.get("Image", "")),
                "state": str(obj.get("State", "")),
                "status": str(obj.get("Status", "")),
                "ports": str(obj.get("Ports", "")),
            })
        except json.JSONDecodeError:
            continue
    return {"available": True, "error": "", "containers": containers}


def get_systemd():
    units = []
    code, out, _ = run(["systemctl", "--user", "list-units", "--type=service", "--all", "--no-pager", "--no-legend", "--plain"], timeout=5)
    if code == 0:
        for ln in out.splitlines():
            p = ln.split(None, 4)
            if len(p) >= 4:
                units.append({
                    "scope": "user",
                    "unit": p[0],
                    "load": p[1],
                    "active": p[2],
                    "sub": p[3],
                    "desc": p[4] if len(p) > 4 else "",
                })
    units.sort(key=lambda u: (u["active"] != "active", u["unit"]))

    # Also check selected system dev services
    sys_units = []
    code, out, _ = run(["systemctl", "list-units", "--type=service", "--all", "--no-pager", "--no-legend", "--plain", *SYSTEM_DEV_UNITS], timeout=5)
    if code == 0:
        for ln in out.splitlines():
            p = ln.split(None, 4)
            if len(p) >= 4 and p[1] != "not-found":
                sys_units.append({
                    "scope": "system",
                    "unit": p[0],
                    "load": p[1],
                    "active": p[2],
                    "sub": p[3],
                    "desc": p[4] if len(p) > 4 else "",
                })
    return {"user": units[:60], "system": sys_units}


def get_logs(kind, target):
    if kind == "pid":
        try:
            pid = int(target)
        except ValueError:
            return {"ok": False, "logs": "Invalid PID"}
        code, out, err = run(["journalctl", f"_PID={pid}", "-n", "60", "--no-pager"], timeout=5)
        txt = (out or err).strip() or f"No journald entries for PID {pid}"
        return {"ok": True, "logs": txt}
    if kind == "user_unit":
        code, out, err = run(["journalctl", "--user", "-u", target, "-n", "80", "--no-pager"], timeout=5)
        return {"ok": code == 0, "logs": (out or err).strip() or "No logs"}
    if kind == "sys_unit":
        code, out, err = run(["journalctl", "-u", target, "-n", "80", "--no-pager"], timeout=5)
        return {"ok": code == 0, "logs": (out or err).strip() or "No logs"}
    if kind == "docker":
        code, out, err = run(["docker", "logs", "--tail", "80", target], timeout=5)
        return {"ok": code == 0, "logs": (out or err).strip() or "No logs"}
    return {"ok": False, "logs": "Unknown log source"}


def do_stop(kind, target):
    if kind == "pid":
        try:
            os.kill(int(target), signal.SIGTERM)
            return {"ok": True, "message": f"Sent SIGTERM to PID {target}"}
        except (ValueError, OSError) as exc:
            return {"ok": False, "error": str(exc)}
    if kind == "user_unit":
        code, _, err = run(["systemctl", "--user", "stop", target], timeout=8)
        return {"ok": code == 0, "message": f"Stopped {target}" if code == 0 else "", "error": err.strip()[:140] if code != 0 else ""}
    if kind == "sys_unit":
        code, _, err = run(["systemctl", "stop", target], timeout=10)
        return {"ok": code == 0, "message": f"Stopped {target}" if code == 0 else "", "error": err.strip()[:140] if code != 0 else ""}
    if kind == "docker":
        code, _, err = run(["docker", "stop", target], timeout=12)
        return {"ok": code == 0, "message": f"Stopped container {target}" if code == 0 else "", "error": err.strip()[:140] if code != 0 else ""}
    return {"ok": False, "error": "Unknown stop target"}


def main():
    args = sys.argv[1:]
    cmd = args[0] if args else "scan"
    if cmd == "scan":
        inc_udp = len(args) > 1 and args[1] == "1"
        ports = parse_ss("-tlnp", "TCP")
        if inc_udp:
            ports.extend(parse_ss("-ulnp", "UDP"))
            ports.sort(key=lambda r: (not r["isDev"], r["port"], r["process"]))
        print(json.dumps({
            "ok": True,
            "ports": ports,
            "docker": get_docker(),
            "systemd": get_systemd(),
        }))
    elif cmd == "logs" and len(args) >= 3:
        print(json.dumps(get_logs(args[1], args[2])))
    elif cmd == "stop" and len(args) >= 3:
        print(json.dumps(do_stop(args[1], args[2])))
    else:
        print(json.dumps({"ok": False, "error": f"Unknown command: {cmd}"}))


if __name__ == "__main__":
    main()
