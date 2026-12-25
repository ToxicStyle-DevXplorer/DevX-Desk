#!/usr/bin/env python3
"""DevX ScreenTools helper: hyprpicker, grim+slurp+tesseract OCR, optional translation."""

import json
import os
import pathlib
import shlex
import shutil
import subprocess
import sys

CFG_PATH = pathlib.Path.home() / ".config" / "quickshell" / "devx-screentools.json"


def run(cmd, timeout=20, input_bytes=None):
    try:
        proc = subprocess.run(
            cmd,
            input=input_bytes,
            capture_output=True,
            timeout=timeout,
            check=False,
        )
        return proc.returncode, proc.stdout or b"", proc.stderr or b""
    except subprocess.TimeoutExpired:
        return 124, b"", b"Command timed out"
    except OSError as exc:
        return 127, b"", str(exc).encode("utf-8", errors="ignore")


def copy_clipboard(text):
    if shutil.which("wl-copy"):
        try:
            subprocess.run(["wl-copy"], input=text.encode("utf-8"), timeout=2, check=False)
        except (OSError, subprocess.SubprocessError):
            pass


def load_cfg():
    try:
        if CFG_PATH.is_file():
            return json.loads(CFG_PATH.read_text(encoding="utf-8") or "{}")
    except (OSError, json.JSONDecodeError):
        pass
    return {}


def save_cfg(data):
    try:
        CFG_PATH.parent.mkdir(parents=True, exist_ok=True)
        CFG_PATH.write_text(json.dumps(data, indent=2, ensure_ascii=False), encoding="utf-8")
        return True
    except OSError:
        return False


def get_caps():
    langs = []
    if shutil.which("tesseract"):
        code, out, _ = run(["tesseract", "--list-langs"], timeout=4)
        if code == 0:
            for ln in out.decode("utf-8", errors="ignore").splitlines()[1:]:
                ln = ln.strip()
                if ln and ln != "osd":
                    langs.append(ln)
    cfg = load_cfg()
    env_cmd = os.getenv("DEVX_TRANSLATE_CMD", "").strip()
    return {
        "ok": True,
        "hyprpicker": shutil.which("hyprpicker") is not None,
        "grim": shutil.which("grim") is not None,
        "slurp": shutil.which("slurp") is not None,
        "tesseract": shutil.which("tesseract") is not None,
        "trans": shutil.which("trans") is not None,
        "wlCopy": shutil.which("wl-copy") is not None,
        "langs": langs,
        "translateCmd": str(cfg.get("translateCmd", "") or env_cmd),
        "history": cfg.get("history", []) if isinstance(cfg.get("history"), list) else [],
        "lastOcrLang": str(cfg.get("lastOcrLang", "")),
    }


def do_pick():
    if not shutil.which("hyprpicker"):
        return {"ok": False, "error": "hyprpicker not installed (sudo pacman -S hyprpicker)"}
    code, out, err = run(["hyprpicker", "-n", "-f", "hex"], timeout=45)
    hex_val = out.decode("utf-8", errors="ignore").strip()
    if code != 0 or not hex_val.startswith("#"):
        return {"ok": False, "error": "Cancelled" if code != 0 else "Invalid color output"}
    hex_val = hex_val[:7].upper()
    copy_clipboard(hex_val)
    return {"ok": True, "hex": hex_val}


def do_ocr(lang):
    for tool in ("grim", "slurp", "tesseract"):
        if not shutil.which(tool):
            return {"ok": False, "error": f"{tool} not installed"}
    s_code, s_out, _ = run(["slurp"], timeout=60)
    geom = s_out.decode("utf-8", errors="ignore").strip()
    if s_code != 0 or not geom:
        return {"ok": False, "error": "Selection cancelled"}
    g_code, g_out, g_err = run(["grim", "-g", geom, "-"], timeout=15)
    if g_code != 0 or not g_out:
        return {"ok": False, "error": g_err.decode("utf-8", errors="ignore").strip()[:140] or "grim failed"}
    use_lang = lang.strip() if lang and lang.strip() else "eng"
    t_code, t_out, t_err = run(["tesseract", "stdin", "stdout", "-l", use_lang], timeout=30, input_bytes=g_out)
    if t_code != 0:
        return {"ok": False, "error": t_err.decode("utf-8", errors="ignore").strip()[:160] or "tesseract failed"}
    txt = t_out.decode("utf-8", errors="ignore").strip()
    return {"ok": True, "text": txt, "lang": use_lang}


def do_translate_stdin():
    line = sys.stdin.readline()
    try:
        data = json.loads(line.strip() or "{}")
    except json.JSONDecodeError:
        return {"ok": False, "error": "Invalid translate payload"}
    text = str(data.get("text", "")).strip()
    target = str(data.get("target", "ru")).strip() or "ru"
    custom_cmd = str(data.get("customCmd", "")).strip() or os.getenv("DEVX_TRANSLATE_CMD", "").strip()
    if not text:
        return {"ok": False, "error": "No text to translate"}

    if custom_cmd:
        try:
            argv = shlex.split(custom_cmd.replace("{target}", target))
        except ValueError as exc:
            return {"ok": False, "error": f"Bad custom command: {exc}"}
        code, out, err = run(argv, timeout=25, input_bytes=text.encode("utf-8"))
        if code == 0:
            return {"ok": True, "translated": out.decode("utf-8", errors="ignore").strip()}
        return {"ok": False, "error": err.decode("utf-8", errors="ignore").strip()[:160] or "Custom translator failed"}

    if shutil.which("trans"):
        code, out, err = run(["trans", "-b", f":{target}"], timeout=25, input_bytes=text.encode("utf-8"))
        if code == 0:
            return {"ok": True, "translated": out.decode("utf-8", errors="ignore").strip()}
        return {"ok": False, "error": err.decode("utf-8", errors="ignore").strip()[:160] or "trans failed"}

    return {
        "ok": False,
        "error": "trans not installed (sudo pacman -S translate-shell) — or configure a custom CLI translator above",
    }


def main():
    args = sys.argv[1:]
    cmd = args[0] if args else "caps"
    if cmd == "caps":
        print(json.dumps(get_caps()))
    elif cmd == "pick":
        print(json.dumps(do_pick()))
    elif cmd == "ocr":
        print(json.dumps(do_ocr(args[1] if len(args) > 1 else "eng")))
    elif cmd == "translate-stdin":
        print(json.dumps(do_translate_stdin()))
    elif cmd == "copy-stdin":
        line = sys.stdin.readline()
        try:
            data = json.loads(line.strip() or "{}")
            copy_clipboard(str(data.get("text", "")))
            print(json.dumps({"ok": True}))
        except json.JSONDecodeError:
            print(json.dumps({"ok": False}))
    elif cmd == "save-config-stdin":
        line = sys.stdin.readline()
        try:
            data = json.loads(line.strip() or "{}")
            cfg = load_cfg()
            for k in ("translateCmd", "history", "lastOcrLang"):
                if k in data:
                    cfg[k] = data[k]
            print(json.dumps({"ok": save_cfg(cfg)}))
        except json.JSONDecodeError:
            print(json.dumps({"ok": False}))
    else:
        print(json.dumps({"ok": False, "error": f"Unknown command: {cmd}"}))


if __name__ == "__main__":
    main()
