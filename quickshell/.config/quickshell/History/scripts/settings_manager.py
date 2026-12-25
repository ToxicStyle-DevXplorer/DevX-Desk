#!/usr/bin/env python3
import argparse
import configparser
import datetime
import json
import os
import re
import shutil
import subprocess
from pathlib import Path

HOME = Path.home()
HYPR_LUA = Path(os.path.realpath(HOME / ".config" / "hypr" / "hyprland.lua"))


def run_cmd(cmd):
    try:
        res = subprocess.run(cmd, capture_output=True, text=True, timeout=5)
        return res.returncode, res.stdout, res.stderr
    except Exception as e:
        return 1, "", str(e)


def backup_file(path: Path):
    return

def format_hz(hz_val: float) -> str:
    if abs(hz_val - round(hz_val)) < 0.05:
        return str(int(round(hz_val)))
    return f"{hz_val:.2f}".rstrip("0").rstrip(".")


def parse_mode_str(mode_str: str):
    # Пример: "1920x1200@60.00Hz" или "1920x1200@60"
    m = re.match(r"^(\d+)x(\d+)@([0-9.]+)(?:Hz)?$", mode_str.strip(), re.I)
    if not m:
        return None
    w, h, hz_raw = int(m.group(1)), int(m.group(2)), float(m.group(3))
    hz_clean = format_hz(hz_raw)
    return {
        "raw": f"{w}x{h}@{hz_clean}",
        "res": f"{w}x{h}",
        "width": w,
        "height": h,
        "hz": hz_clean,
        "hzNum": hz_raw,
        "label": f"{w} × {h} @ {hz_clean} Hz",
        "pixels": w * h,
    }


def get_monitors():
    rc, out, _ = run_cmd(["hyprctl", "monitors", "-j"])
    monitors = []
    if rc == 0 and out.strip():
        try:
            data = json.loads(out)
            for mon in data:
                name = mon.get("name", "eDP-1")
                w = int(mon.get("width", 1920))
                h = int(mon.get("height", 1080))
                hz_num = float(mon.get("refreshRate", 60.0))
                hz_clean = format_hz(hz_num)
                scale = round(float(mon.get("scale", 1.0)), 2)
                x = int(mon.get("x", 0))
                y = int(mon.get("y", 0))
                current_mode = f"{w}x{h}@{hz_clean}"

                seen_raw = set()
                modes = []
                for m_str in mon.get("availableModes", []):
                    parsed = parse_mode_str(m_str)
                    if parsed and parsed["raw"] not in seen_raw:
                        seen_raw.add(parsed["raw"])
                        modes.append(parsed)

                if current_mode not in seen_raw:
                    modes.append({
                        "raw": current_mode,
                        "res": f"{w}x{h}",
                        "width": w,
                        "height": h,
                        "hz": hz_clean,
                        "hzNum": hz_num,
                        "label": f"{w} × {h} @ {hz_clean} Hz",
                        "pixels": w * h,
                    })

                modes.sort(key=lambda item: (-item["pixels"], -item["hzNum"]))

                monitors.append({
                    "name": name,
                    "description": mon.get("description") or mon.get("model") or name,
                    "width": w,
                    "height": h,
                    "hz": hz_clean,
                    "currentMode": current_mode,
                    "scale": scale,
                    "position": f"{x}x{y}",
                    "focused": bool(mon.get("focused", False)),
                    "modes": modes,
                })
        except Exception:
            pass

    if not monitors:
        monitors.append({
            "name": "eDP-1",
            "description": "Primary Display",
            "width": 1920,
            "height": 1200,
            "hz": "60",
            "currentMode": "1920x1200@60",
            "scale": 1.0,
            "position": "0x0",
            "focused": True,
            "modes": [
                parse_mode_str("1920x1200@60"),
                parse_mode_str("1920x1080@60"),
                parse_mode_str("1680x1050@60"),
                parse_mode_str("1280x800@60"),
            ],
        })
    return monitors


def get_current_cursor():
    theme = os.environ.get("HYPRCURSOR_THEME") or os.environ.get("XCURSOR_THEME") or ""
    size = os.environ.get("HYPRCURSOR_SIZE") or os.environ.get("XCURSOR_SIZE") or ""

    if HYPR_LUA.exists():
        txt = HYPR_LUA.read_text(encoding="utf-8", errors="ignore")
        m_th = re.search(r'hl\.env\(\s*"(?:HYPRCURSOR_THEME|XCURSOR_THEME)"\s*,\s*"([^"]+)"\s*\)', txt)
        if m_th:
            theme = m_th.group(1)
        m_sz = re.search(r'hl\.env\(\s*"(?:HYPRCURSOR_SIZE|XCURSOR_SIZE)"\s*,\s*"(\d+)"\s*\)', txt)
        if m_sz:
            size = m_sz.group(1)

    gtk3 = HOME / ".config" / "gtk-3.0" / "settings.ini"
    if (not theme or not size) and gtk3.exists():
        cfg = configparser.ConfigParser()
        cfg.read(gtk3, encoding="utf-8")
        if cfg.has_section("Settings"):
            if not theme:
                theme = cfg.get("Settings", "gtk-cursor-theme-name", fallback="")
            if not size:
                size = cfg.get("Settings", "gtk-cursor-theme-size", fallback="")

    return {
        "theme": theme or "default",
        "size": int(size) if str(size).isdigit() else 24,
    }


def get_cursors():
    search_dirs = [
        Path("/usr/share/icons"),
        Path("/usr/local/share/icons"),
        HOME / ".local" / "share" / "icons",
        HOME / ".icons",
    ]
    themes = {}
    for base in search_dirs:
        if not base.is_dir():
            continue
        try:
            entries = sorted(base.iterdir(), key=lambda p: p.name.lower())
        except OSError:
            continue
        for entry in entries:
            if not entry.is_dir():
                continue
            cursors_dir = entry / "cursors"
            hypr_dir = entry / "hyprcursors"
            has_x = cursors_dir.is_dir() and any(cursors_dir.iterdir())
            has_h = hypr_dir.is_dir() and any(hypr_dir.iterdir())
            if not has_x and not has_h:
                continue

            tid = entry.name
            display_name = tid
            comment = ""
            index_file = entry / "index.theme"
            if index_file.exists():
                cfg = configparser.ConfigParser(interpolation=None)
                try:
                    cfg.read(index_file, encoding="utf-8")
                    if cfg.has_section("Icon Theme"):
                        display_name = cfg.get("Icon Theme", "Name", fallback=tid)
                        comment = cfg.get("Icon Theme", "Comment", fallback="")
                except Exception:
                    pass

            themes[tid] = {
                "id": tid,
                "name": display_name,
                "comment": comment,
                "path": str(entry),
                "hasHyprcursor": has_h,
                "hasXcursor": has_x,
            }

    cur = get_current_cursor()
    return {
        "currentTheme": cur["theme"],
        "currentSize": cur["size"],
        "themes": sorted(themes.values(), key=lambda t: t["name"].lower()),
    }


def humanize_action(raw_act: str, vars_map: dict) -> tuple[str, str]:
    act = raw_act.strip()
    m_exec = re.match(r"^hl\.dsp\.exec_cmd\((.+)\)$", act)
    if m_exec:
        inner = m_exec.group(1).strip()
        if inner in vars_map:
            cmd = vars_map[inner]
        elif (inner.startswith('"') and inner.endswith('"')) or (inner.startswith("'") and inner.endswith("'")):
            cmd = inner[1:-1]
        else:
            cmd = inner

        if "devx-screenshot.sh" in cmd:
            return "Interactive Screenshot", cmd
        if "grim" in cmd and "Screenshots" in cmd:
            return "Fullscreen Screenshot", cmd
        if "AppLauncher.qml" in cmd:
            return "App Launcher", cmd
        if "ClipboardHistory.qml" in cmd:
            return "Clipboard History", cmd
        if "filemanager toggle" in cmd:
            return "DevX File Manager", cmd
        if "settings toggle" in cmd:
            return "DevX Settings", cmd
        if "toggleWall" in cmd:
            return "Wallpaper Picker", cmd
        if "toggleCc" in cmd:
            return "Control Center", cmd
        if "toggleBar" in cmd:
            return "Toggle Top Bar", cmd
        if "toggleDash" in cmd:
            return "Toggle Dashboard", cmd
        if "togglePower" in cmd:
            return "Power Menu", cmd
        if "devx lock" in cmd:
            return "Lock Screen", cmd
        if "toggleOverview" in cmd:
            return "Workspace Overview", cmd
        if "island toggle" in cmd:
            return "Toggle Dynamic Island", cmd
        m_isl = re.search(r"island open (\w+)", cmd)
        if m_isl:
            return f"Island: {m_isl.group(1).capitalize()}", cmd
        if "island next" in cmd:
            return "Island: Next Tab", cmd
        if "island prev" in cmd:
            return "Island: Previous Tab", cmd
        if "island action" in cmd:
            return "Island: Quick Action", cmd
        if "dropshelf addClipboard" in cmd:
            return "DropShelf: Add from Clipboard", cmd
        if "dropshelf toggle" in cmd:
            return "DropShelf: Toggle Shelf", cmd
        if "dropshelf open" in cmd:
            return "DropShelf: Open Shelf", cmd
        if "ffpick" in cmd:
            return "Fastfetch Logo Picker", cmd
        if "wpctl set-volume" in cmd and "+" in cmd:
            return "Volume Up (+5%)", cmd
        if "wpctl set-volume" in cmd and "-" in cmd:
            return "Volume Down (-5%)", cmd
        if "wpctl set-mute" in cmd and "SINK" in cmd:
            return "Mute Audio", cmd
        if "wpctl set-mute" in cmd and "SOURCE" in cmd:
            return "Mute Microphone", cmd
        if "brightnessctl" in cmd and "+" in cmd:
            return "Brightness Up (+5%)", cmd
        if "brightnessctl" in cmd and "-" in cmd:
            return "Brightness Down (-5%)", cmd
        if "playerctl next" in cmd:
            return "Media: Next Track", cmd
        if "playerctl previous" in cmd:
            return "Media: Previous Track", cmd
        if "playerctl play-pause" in cmd:
            return "Media: Play / Pause", cmd
        return f"Run: {cmd}", cmd

    if "window.close" in act:
        return "Close Active Window", act
    if "window.pseudo" in act:
        return "Toggle Pseudo Tile", act
    if "togglesplit" in act:
        return "Toggle Split Direction", act
    if "window.float" in act:
        return "Toggle Floating Window", act
    m_foc = re.search(r'focus\(\{\s*direction\s*=\s*"(\w+)"', act)
    if m_foc:
        return f"Focus Window ({m_foc.group(1).capitalize()})", act
    m_ws = re.search(r'focus\(\{\s*workspace\s*=\s*"([^"]+)"', act)
    if m_ws:
        return f"Switch Workspace ({m_ws.group(1)})", act
    if "window.drag" in act:
        return "Drag Window (Mouse)", act
    if "window.resize" in act:
        return "Resize Window (Mouse)", act

    return act, act


def split_top_level_args(s: str):
    args = []
    buf = []
    depth_paren = 0
    depth_brace = 0
    in_quote = None
    esc = False
    for ch in s:
        if esc:
            buf.append(ch)
            esc = False
            continue
        if ch == "\\":
            buf.append(ch)
            esc = True
            continue
        if in_quote:
            buf.append(ch)
            if ch == in_quote:
                in_quote = None
            continue
        if ch in ('"', "'"):
            in_quote = ch
            buf.append(ch)
            continue
        if ch == "(":
            depth_paren += 1
        elif ch == ")":
            depth_paren -= 1
        elif ch == "{":
            depth_brace += 1
        elif ch == "}":
            depth_brace -= 1
        elif ch == "," and depth_paren == 0 and depth_brace == 0:
            args.append("".join(buf).strip())
            buf = []
            continue
        buf.append(ch)
    if buf:
        args.append("".join(buf).strip())
    return args


def get_keybinds():
    if not HYPR_LUA.exists():
        return {"mainMod": "SUPER", "binds": []}

    lines = HYPR_LUA.read_text(encoding="utf-8", errors="ignore").splitlines()
    vars_map = {}
    main_mod = "SUPER"
    for line in lines:
        code = line.split("--", 1)[0].strip()
        m_var = re.match(r'^local\s+(\w+)\s*=\s*"([^"]*)"', code)
        if m_var:
            vars_map[m_var.group(1)] = m_var.group(2)
            if m_var.group(1) == "mainMod":
                main_mod = m_var.group(2)

    binds = []
    in_for_loop = False
    for idx, line in enumerate(lines, 1):
        stripped = line.strip()
        if stripped.startswith("--"):
            continue
        code = line.split("--", 1)[0].strip()
        if re.match(r"^for\s+.+\s+do$", code):
            in_for_loop = True
            continue
        if in_for_loop and code == "end":
            in_for_loop = False
            continue

        m = re.match(r"^hl\.bind\((.+)\)$", code)
        if not m:
            continue

        args = split_top_level_args(m.group(1))
        if len(args) < 2:
            continue

        raw_combo = args[0]
        raw_action = args[1]

        # Разворачиваем выражение комбинации в читаемый вид
        combo_display = raw_combo
        combo_display = re.sub(rf"\bmainMod\b", f'"{main_mod}"', combo_display)
        parts = [p.strip().strip('"').strip("'") for p in combo_display.split("..")]
        combo_clean = "".join(parts).strip()
        combo_clean = re.sub(r"\s*\+\s*", " + ", combo_clean)

        title, cmd_preview = humanize_action(raw_action, vars_map)
        is_mouse = "mouse" in combo_clean.lower()

        binds.append({
            "line": idx,
            "combo": combo_clean,
            "rawCombo": raw_combo,
            "title": title,
            "command": cmd_preview,
            "editable": (not in_for_loop) and (not is_mouse),
            "isMouse": is_mouse,
        })

    return {"mainMod": main_mod, "binds": binds}


def set_display(monitor: str, mode: str, scale: float):
    if not re.match(r"^[A-Za-z0-9._-]+$", monitor):
        return {"ok": False, "error": "Invalid monitor name"}
    if not re.match(r"^\d+x\d+@[0-9.]+$", mode):
        return {"ok": False, "error": "Invalid mode format"}
    scale_str = f"{scale:.2f}".rstrip("0").rstrip(".")

    # Узнаём текущую позицию монитора
    pos = "0x0"
    for m in get_monitors():
        if m["name"] == monitor:
            pos = m["position"]
            break

    rc, _, err = run_cmd(["hyprctl", "keyword", "monitor", f"{monitor},{mode},{pos},{scale_str}"])
    if rc != 0:
        return {"ok": False, "error": f"hyprctl failed: {err.strip()}"}

    if HYPR_LUA.exists():
        txt = HYPR_LUA.read_text(encoding="utf-8")
        backup_file(HYPR_LUA)

        # Обновляем блок hl.monitor для этого монитора
        pattern = re.compile(
            rf'(hl\.monitor\(\{{\s*[^}}]*?output\s*=\s*"{re.escape(monitor)}"[^}}]*?\}}\))',
            re.S,
        )
        m_blk = pattern.search(txt)
        if m_blk:
            blk = m_blk.group(1)
            blk = re.sub(r'(mode\s*=\s*)"[^"]*"', rf'\1"{mode}"', blk)
            blk = re.sub(r'(scale\s*=\s*)"[^"]*"', rf'\1"{scale_str}"', blk)
            txt = txt[:m_blk.start()] + blk + txt[m_blk.end():]
        else:
            new_blk = (
                f'hl.monitor({{\n'
                f'    output   = "{monitor}",\n'
                f'    mode     = "{mode}",\n'
                f'    position = "auto",\n'
                f'    scale    = "{scale_str}",\n'
                f'}})\n\n'
            )
            txt = re.sub(r'(hl\.monitor\(\{\s*output\s*=\s*"")', new_blk + r"\1", txt, count=1)

        # Синхронизируем QT_SCALE_FACTOR в автозапуске Quickshell
        txt = re.sub(r"QT_SCALE_FACTOR=[0-9.]+", f"QT_SCALE_FACTOR={scale_str}", txt)
        HYPR_LUA.write_text(txt, encoding="utf-8")

    return {"ok": True, "error": None}


def set_cursor(theme: str, size: int):
    if not re.match(r"^[A-Za-z0-9._ -]+$", theme):
        return {"ok": False, "error": "Invalid cursor theme"}
    size = max(12, min(96, int(size)))

    run_cmd(["hyprctl", "setcursor", theme, str(size)])
    if shutil.which("gsettings"):
        run_cmd(["gsettings", "set", "org.gnome.desktop.interface", "cursor-theme", theme])
        run_cmd(["gsettings", "set", "org.gnome.desktop.interface", "cursor-size", str(size)])

    # ~/.icons/default/index.theme
    icons_default = HOME / ".icons" / "default"
    icons_default.mkdir(parents=True, exist_ok=True)
    (icons_default / "index.theme").write_text(
        f"[Icon Theme]\nName=Default\nComment=Default Cursor Theme\nInherits={theme}\n",
        encoding="utf-8",
    )

    # ~/.config/gtk-3.0/settings.ini
    gtk3 = HOME / ".config" / "gtk-3.0" / "settings.ini"
    gtk3.parent.mkdir(parents=True, exist_ok=True)
    cfg = configparser.ConfigParser()
    if gtk3.exists():
        cfg.read(gtk3, encoding="utf-8")
    if not cfg.has_section("Settings"):
        cfg.add_section("Settings")
    cfg.set("Settings", "gtk-cursor-theme-name", theme)
    cfg.set("Settings", "gtk-cursor-theme-size", str(size))
    with open(gtk3, "w", encoding="utf-8") as f:
        cfg.write(f)

    if HYPR_LUA.exists():
        txt = HYPR_LUA.read_text(encoding="utf-8")
        backup_file(HYPR_LUA)

        env_pairs = [
            ("XCURSOR_THEME", theme),
            ("HYPRCURSOR_THEME", theme),
            ("XCURSOR_SIZE", str(size)),
            ("HYPRCURSOR_SIZE", str(size)),
        ]
        for k, v in env_pairs:
            pat = re.compile(rf'hl\.env\(\s*"{k}"\s*,\s*"[^"]*"\s*\)')
            if pat.search(txt):
                txt = pat.sub(f'hl.env("{k}", "{v}")', txt)
            else:
                txt = re.sub(
                    r'(hl\.env\(\s*"XCURSOR_SIZE"[^\n]*\n)',
                    rf'\1hl.env("{k}", "{v}")\n',
                    txt,
                    count=1,
                )
        HYPR_LUA.write_text(txt, encoding="utf-8")

    return {"ok": True, "error": None}


def set_keybind(line_num: int, combo: str):
    if not HYPR_LUA.exists():
        return {"ok": False, "error": "hyprland.lua not found"}

    combo = re.sub(r"\s*\+\s*", " + ", combo.strip())
    if not combo or not re.match(r"^[A-Za-z0-9_+ :.-]+$", combo):
        return {"ok": False, "error": "Invalid key combination"}

    orig_txt = HYPR_LUA.read_text(encoding="utf-8")
    lines = orig_txt.splitlines()
    if line_num < 1 or line_num > len(lines):
        return {"ok": False, "error": "Line out of range"}

    target_line = lines[line_num - 1]
    indent = re.match(r"^(\s*)", target_line).group(1)
    comment = ""
    code = target_line.strip()
    if "--" in code:
        parts_c = code.split("--", 1)
        code = parts_c[0].strip()
        comment = " --" + parts_c[1]

    m = re.match(r"^hl\.bind\((.+)\)$", code)
    if not m:
        return {"ok": False, "error": "Target line is not hl.bind"}

    args = split_top_level_args(m.group(1))
    if len(args) < 2:
        return {"ok": False, "error": "Malformed hl.bind"}

    main_mod_m = re.search(r'^local\s+mainMod\s*=\s*"([^"]+)"', orig_txt, re.M)
    main_mod = main_mod_m.group(1) if main_mod_m else "SUPER"

    if combo == main_mod:
        new_arg0 = "mainMod"
    elif combo.startswith(main_mod + " + "):
        rest = combo[len(main_mod) + 3:]
        new_arg0 = f'mainMod .. " + {rest}"'
    else:
        new_arg0 = f'"{combo}"'

    args[0] = new_arg0
    lines[line_num - 1] = f"{indent}hl.bind({', '.join(args)}){comment}"

    backup_file(HYPR_LUA)
    HYPR_LUA.write_text("\n".join(lines) + "\n", encoding="utf-8")

    rc, out, err = run_cmd(["hyprctl", "reload"])
    if rc != 0 or "error" in (out + err).lower():
        HYPR_LUA.write_text(orig_txt, encoding="utf-8")
        run_cmd(["hyprctl", "reload"])
        return {"ok": False, "error": f"Hyprland rejected keybind: {(out + err).strip()}"}

    return {"ok": True, "error": None}


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--state", action="store_true")
    parser.add_argument("--set-display", action="store_true")
    parser.add_argument("--monitor", default="")
    parser.add_argument("--mode", default="")
    parser.add_argument("--scale", type=float, default=1.0)
    parser.add_argument("--set-cursor", action="store_true")
    parser.add_argument("--theme", default="")
    parser.add_argument("--size", type=int, default=24)
    parser.add_argument("--set-keybind", action="store_true")
    parser.add_argument("--line", type=int, default=0)
    parser.add_argument("--combo", default="")
    args = parser.parse_args()

    if args.set_display:
        res = set_display(args.monitor, args.mode, args.scale)
        print(json.dumps(res))
        raise SystemExit(0 if res["ok"] else 1)
    elif args.set_cursor:
        res = set_cursor(args.theme, args.size)
        print(json.dumps(res))
        raise SystemExit(0 if res["ok"] else 1)
    elif args.set_keybind:
        res = set_keybind(args.line, args.combo)
        print(json.dumps(res))
        raise SystemExit(0 if res["ok"] else 1)
    else:
        state = {
            "monitors": get_monitors(),
            "cursors": get_cursors(),
            "keybinds": get_keybinds(),
        }
        print(json.dumps(state))


if __name__ == "__main__":
    main()
