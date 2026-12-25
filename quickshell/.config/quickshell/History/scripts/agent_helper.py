#!/usr/bin/env python3
"""DevX AgentDrawer helper: configurable CLI/AI prompt runner, presets, git inspector."""

import json
import os
import pathlib
import shlex
import shutil
import subprocess
import sys

CFG_PATH = pathlib.Path.home() / ".config" / "quickshell" / "devx-agent.json"


def run(cmd, timeout=25, cwd=None, input_text=None):
    try:
        proc = subprocess.run(
            cmd,
            cwd=cwd,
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


def load_cfg():
    cfg = {
        "cliCommand": os.getenv("DEVX_AGENT_CMD", "").strip(),
        "repoPath": os.getcwd(),
    }
    try:
        if CFG_PATH.is_file():
            disk = json.loads(CFG_PATH.read_text(encoding="utf-8") or "{}")
            if disk.get("cliCommand"):
                cfg["cliCommand"] = str(disk["cliCommand"])
            if disk.get("repoPath"):
                cfg["repoPath"] = str(disk["repoPath"])
    except (OSError, json.JSONDecodeError):
        pass
    return cfg


def save_cfg_stdin():
    line = sys.stdin.readline()
    try:
        data = json.loads(line.strip() or "{}")
    except json.JSONDecodeError:
        return {"ok": False, "error": "Invalid config"}
    cfg = load_cfg()
    for k in ("cliCommand", "repoPath"):
        if k in data:
            cfg[k] = str(data[k]).strip()
    try:
        CFG_PATH.parent.mkdir(parents=True, exist_ok=True)
        CFG_PATH.write_text(json.dumps(cfg, indent=2), encoding="utf-8")
        return {"ok": True, "config": cfg}
    except OSError as exc:
        return {"ok": False, "error": str(exc)}


def git_info(repo_path):
    path = os.path.expanduser(repo_path or os.getcwd())
    if not os.path.isdir(path):
        return {"ok": False, "isRepo": False, "branch": "", "status": "Directory not found", "stat": "", "diff": ""}
    c, branch, _ = run(["git", "-C", path, "rev-parse", "--abbrev-ref", "HEAD"], timeout=4)
    if c != 0:
        return {"ok": True, "isRepo": False, "branch": "", "status": "Not a git repository", "stat": "", "diff": ""}
    _, status_out, _ = run(["git", "-C", path, "status", "-sb"], timeout=4)
    _, stat_out, _ = run(["git", "-C", path, "diff", "--stat"], timeout=4)
    _, diff_out, _ = run(["git", "-C", path, "diff", "--no-color"], timeout=5)
    diff_lines = diff_out.splitlines()
    if len(diff_lines) > 120:
        diff_out = "\n".join(diff_lines[:120]) + f"\n… ({len(diff_lines) - 120} more lines truncated)"
    return {
        "ok": True,
        "isRepo": True,
        "branch": branch.strip(),
        "status": status_out.strip(),
        "stat": stat_out.strip(),
        "diff": diff_out.strip(),
    }


def run_preset(preset_id, repo_path):
    path = os.path.expanduser(repo_path or os.getcwd())
    if preset_id == "git_summary":
        _, out, err = run(["git", "-C", path, "log", "-n", "8", "--oneline", "--decorate"], timeout=5)
        return {"ok": True, "title": "Git Log (8)", "output": (out or err).strip() or "No commits"}
    if preset_id == "sys_health":
        _, up, _ = run(["uptime"], timeout=3)
        _, mem, _ = run(["free", "-h"], timeout=3)
        _, df, _ = run(["df", "-h", "/", os.path.expanduser("~")], timeout=3)
        return {"ok": True, "title": "System Health", "output": f"{up.strip()}\n\n{mem.strip()}\n\n{df.strip()}"}
    if preset_id == "recent_errors":
        _, out, err = run(["journalctl", "-p", "err", "-n", "20", "--no-pager"], timeout=5)
        return {"ok": True, "title": "Recent Errors", "output": (out or err).strip() or "No recent errors"}
    if preset_id == "disk_top":
        _, out, err = run(["du", "-sh", *[str(p) for p in pathlib.Path(path).iterdir()][:20]], timeout=8)
        return {"ok": True, "title": "Top Sizes", "output": (out or err).strip() or "Empty"}
    return {"ok": False, "title": preset_id, "output": "Unknown preset"}


def run_prompt_stdin():
    line = sys.stdin.readline()
    try:
        data = json.loads(line.strip() or "{}")
    except json.JSONDecodeError:
        return {"ok": False, "output": "Invalid prompt payload"}
    prompt = str(data.get("prompt", "")).strip()
    cli_cmd = str(data.get("cliCommand", "")).strip() or os.getenv("DEVX_AGENT_CMD", "").strip()
    repo_path = os.path.expanduser(str(data.get("repoPath", "")).strip() or os.getcwd())
    if not prompt:
        return {"ok": False, "output": "Empty prompt"}
    if not cli_cmd:
        return {
            "ok": False,
            "output": (
                "No CLI/AI command configured.\n"
                "Click [CFG] above or set DEVX_AGENT_CMD, e.g.:\n"
                "  ollama run llama3.2\n"
                "  aichat\n"
                "  llm {prompt}"
            ),
        }
    try:
        argv = shlex.split(cli_cmd)
    except ValueError as exc:
        return {"ok": False, "output": f"Bad command syntax: {exc}"}
    if not argv or shutil.which(argv[0]) is None:
        return {"ok": False, "output": f"Executable not found: {argv[0] if argv else ''}"}

    use_stdin = True
    final_argv = []
    for tok in argv:
        if "{prompt}" in tok:
            final_argv.append(tok.replace("{prompt}", prompt))
            use_stdin = False
        else:
            final_argv.append(tok)
    code, out, err = run(
        final_argv,
        timeout=60,
        cwd=repo_path if os.path.isdir(repo_path) else None,
        input_text=(prompt + "\n") if use_stdin else None,
    )
    txt = (out or err).strip() or f"(exit {code}, empty output)"
    return {"ok": code == 0, "output": txt}


def main():
    args = sys.argv[1:]
    cmd = args[0] if args else "load-config"
    if cmd == "load-config":
        print(json.dumps({"ok": True, "config": load_cfg()}))
    elif cmd == "save-config-stdin":
        print(json.dumps(save_cfg_stdin()))
    elif cmd == "git-info":
        print(json.dumps(git_info(args[1] if len(args) > 1 else os.getcwd())))
    elif cmd == "run-preset" and len(args) >= 2:
        print(json.dumps(run_preset(args[1], args[2] if len(args) > 2 else os.getcwd())))
    elif cmd == "run-prompt-stdin":
        print(json.dumps(run_prompt_stdin()))
    elif cmd == "copy-stdin":
        line = sys.stdin.readline()
        try:
            data = json.loads(line.strip() or "{}")
            if shutil.which("wl-copy"):
                subprocess.run(["wl-copy"], input=str(data.get("text", "")).encode("utf-8"), timeout=2, check=False)
        except (OSError, json.JSONDecodeError, subprocess.SubprocessError):
            pass
        print(json.dumps({"ok": True}))
    else:
        print(json.dumps({"ok": False, "error": f"Unknown command: {cmd}"}))


if __name__ == "__main__":
    main()
