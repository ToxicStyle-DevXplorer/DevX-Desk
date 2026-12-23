#!/usr/bin/env python3
"""DevX-Desk StudentCompanion stdlib backend.

Handles atomic persistence of student_state.json and safe Markdown export to
Obsidian Vault. Always emits exactly one JSON object on stdout.
"""

from __future__ import annotations

import datetime as dt
import json
import os
import re
import sys
import uuid
from pathlib import Path
from typing import Any

DEFAULT_STATE_PATH = Path.home() / ".config" / "quickshell" / "config" / "student_state.json"

TIME_RE = re.compile(r"^([01]\d|2[0-3]):([0-5]\d)$")
INVALID_FILENAME_RE = re.compile(r'[\\/:*?"<>|\x00-\x1f]')
WHITESPACE_RE = re.compile(r"\s+")
VALID_PUSH_MODES = ("create_only", "append_or_create", "overwrite")

DEFAULT_CONFIG: dict[str, Any] = {
    "vaultPath": "~/Documents/ObsidianVault/University",
    "autoDnd": True,
    "dryRunDnd": False,
    "obsidianMode": "separate_per_class",
    "pushMode": "append_or_create",
}

DEFAULT_SCHEDULE: list[dict[str, Any]] = [
    # Monday (0)
    {"id": "mon_1", "weekday": 0, "start": "13:30", "end": "15:00", "subject": "CAL1", "room": "B202", "type": "SEC005", "teacher": "Safarov Utkir"},
    {"id": "mon_2", "weekday": 0, "start": "17:00", "end": "18:30", "subject": "P1", "room": "A606", "type": "SEC005", "teacher": "Tashkhodjayev Rustam"},
    # Tuesday (1)
    {"id": "tue_1", "weekday": 1, "start": "08:00", "end": "09:30", "subject": "INTRO IT", "room": "A203", "type": "SEC005", "teacher": "Abdullaev Sarvar"},
    {"id": "tue_2", "weekday": 1, "start": "11:00", "end": "13:00", "subject": "AER", "room": "A614", "type": "SEC009", "teacher": "Neyaskulova Rano"},
    {"id": "tue_3", "weekday": 1, "start": "13:30", "end": "15:00", "subject": "AE1", "room": "A706", "type": "SEC009", "teacher": "Ergasheva Nazima"},
    # Wednesday (2)
    {"id": "wed_1", "weekday": 2, "start": "08:00", "end": "09:30", "subject": "P1", "room": "A606", "type": "SEC005", "teacher": "Tashkhodjayev Rustam"},
    {"id": "wed_2", "weekday": 2, "start": "11:00", "end": "12:30", "subject": "OOP1", "room": "B103 PC LAB", "type": "SEC005", "teacher": "Suvanov Sharof"},
    {"id": "wed_3", "weekday": 2, "start": "12:30", "end": "14:00", "subject": "CAL1", "room": "B209", "type": "SEC005", "teacher": "Safarov Utkir"},
    # Thursday (3)
    {"id": "thu_1", "weekday": 3, "start": "11:00", "end": "12:00", "subject": "MENTAL EDUCATION", "room": "B304 CONF", "type": "SEC001", "teacher": ""},
    {"id": "thu_2", "weekday": 3, "start": "12:00", "end": "14:00", "subject": "PE1", "room": "A502/A504", "type": "SEC010", "teacher": "Tashkhodjayev Rustam"},
    # Friday (4)
    {"id": "fri_1", "weekday": 4, "start": "08:00", "end": "09:30", "subject": "INTRO IT", "room": "B103 PC LAB", "type": "SEC005", "teacher": "Anvarov Akobirkhuja"},
    {"id": "fri_2", "weekday": 4, "start": "09:30", "end": "11:00", "subject": "OOP1", "room": "B103 PC LAB", "type": "SEC005", "teacher": "Suvanov Sharof"},
    {"id": "fri_3", "weekday": 4, "start": "11:30", "end": "13:00", "subject": "AE1", "room": "A705", "type": "SEC009", "teacher": "Ergasheva Nazima"},
]


def default_state() -> dict[str, Any]:
    return {
        "schemaVersion": 2,
        "config": dict(DEFAULT_CONFIG),
        "schedule": [dict(item) for item in DEFAULT_SCHEDULE],
        "tasks": [],
    }


def _atomic_write_text(path: Path, text: str) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp_path = path.with_suffix(path.suffix + ".tmp")
    tmp_path.write_text(text, encoding="utf-8")
    os.replace(tmp_path, path)


def _atomic_write_json(path: Path, payload: Any) -> None:
    _atomic_write_text(path, json.dumps(payload, ensure_ascii=False, indent=2) + "\n")


def sanitize_filename(name: str) -> str:
    cleaned = INVALID_FILENAME_RE.sub("", name)
    cleaned = WHITESPACE_RE.sub(" ", cleaned).strip().strip(".")
    return cleaned or "Untitled"


def _yaml_quote(value: str) -> str:
    escaped = value.replace("\\", "\\\\").replace('"', '\\"').replace("\n", " ").replace("\r", " ")
    return f'"{escaped}"'


def _parse_hhmm(value: str) -> int | None:
    match = TIME_RE.match(value.strip())
    if not match:
        return None
    return int(match.group(1)) * 60 + int(match.group(2))


def _normalize_class(entry: Any) -> dict[str, Any] | None:
    if not isinstance(entry, dict):
        return None
    subject = str(entry.get("subject") or entry.get("title") or "").strip()
    room = str(entry.get("room", "")).strip()
    start_raw = str(entry.get("start", "")).strip()
    end_raw = str(entry.get("end", "")).strip()
    teacher = str(entry.get("teacher", "")).strip()
    cls_type = str(entry.get("type", "")).strip()

    if not subject or not room:
        return None
    s_min = _parse_hhmm(start_raw)
    e_min = _parse_hhmm(end_raw)
    if s_min is None or e_min is None or e_min <= s_min:
        return None

    wd_raw = entry.get("weekday")
    wd: int | None
    if wd_raw is None or wd_raw == "" or wd_raw == -1:
        wd = None
    else:
        try:
            wd_int = int(wd_raw)
        except (TypeError, ValueError):
            return None
        if not (0 <= wd_int <= 6):
            return None
        wd = wd_int

    cid = str(entry.get("id") or f"cls_{uuid.uuid4().hex[:8]}").strip()
    return {
        "id": cid,
        "subject": subject,
        "room": room,
        "type": cls_type,
        "start": f"{s_min // 60:02d}:{s_min % 60:02d}",
        "end": f"{e_min // 60:02d}:{e_min % 60:02d}",
        "teacher": teacher,
        "weekday": wd,
    }


def _normalize_state(raw: Any) -> dict[str, Any]:
    state = default_state()
    if not isinstance(raw, dict):
        return state

    cfg_in = raw.get("config")
    if isinstance(cfg_in, dict):
        cfg = dict(DEFAULT_CONFIG)
        if isinstance(cfg_in.get("vaultPath"), str) and cfg_in["vaultPath"].strip():
            cfg["vaultPath"] = cfg_in["vaultPath"].strip()
        if "autoDnd" in cfg_in:
            cfg["autoDnd"] = bool(cfg_in["autoDnd"])
        if "dryRunDnd" in cfg_in:
            cfg["dryRunDnd"] = bool(cfg_in["dryRunDnd"])
        if isinstance(cfg_in.get("obsidianMode"), str) and cfg_in["obsidianMode"].strip():
            cfg["obsidianMode"] = cfg_in["obsidianMode"].strip()
        if cfg_in.get("pushMode") in VALID_PUSH_MODES:
            cfg["pushMode"] = cfg_in["pushMode"]
        state["config"] = cfg

    sched_in = raw.get("schedule")
    if isinstance(sched_in, list):
        items: list[dict[str, Any]] = []
        for entry in sched_in:
            norm = _normalize_class(entry)
            if norm is not None:
                items.append(norm)
        items.sort(key=lambda c: (-1 if c["weekday"] is None else c["weekday"], c["start"], c["end"], c["subject"]))
        state["schedule"] = items

    tasks_in = raw.get("tasks")
    if isinstance(tasks_in, list):
        state["tasks"] = [t for t in tasks_in if isinstance(t, dict)]

    return state


def cmd_load_state(path_arg: str | None) -> dict[str, Any]:
    state_path = Path(os.path.expanduser(path_arg)).resolve() if path_arg else DEFAULT_STATE_PATH
    if not state_path.exists():
        state = default_state()
        try:
            _atomic_write_json(state_path, state)
        except OSError as exc:
            return {"ok": False, "error": f"Cannot initialize state file {state_path}: {exc}"}
        return {"ok": True, "state": state, "path": str(state_path), "created": True}

    try:
        raw = json.loads(state_path.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as exc:
        return {"ok": False, "error": f"Cannot read state file {state_path}: {exc}"}

    state = _normalize_state(raw)
    return {"ok": True, "state": state, "path": str(state_path), "created": False}


def cmd_save_state(json_str: str, path_arg: str | None) -> dict[str, Any]:
    state_path = Path(os.path.expanduser(path_arg)).resolve() if path_arg else DEFAULT_STATE_PATH
    try:
        raw = json.loads(json_str)
    except json.JSONDecodeError as exc:
        return {"ok": False, "error": f"Invalid state JSON: {exc}"}

    state = _normalize_state(raw)
    try:
        _atomic_write_json(state_path, state)
    except OSError as exc:
        return {"ok": False, "error": f"Cannot save state file {state_path}: {exc}"}
    return {"ok": True, "path": str(state_path)}


def cmd_push_obsidian(json_str: str) -> dict[str, Any]:
    try:
        payload = json.loads(json_str)
    except json.JSONDecodeError as exc:
        return {"ok": False, "error": f"Invalid payload JSON: {exc}"}
    if not isinstance(payload, dict):
        return {"ok": False, "error": "Payload must be a JSON object."}

    content = str(payload.get("content", "")).rstrip()
    if not content.strip():
        return {"ok": False, "error": "Текст конспекта пуст. Введите заметку перед сохранением."}

    vault_raw = str(payload.get("vault_path", "")).strip()
    if not vault_raw:
        return {"ok": False, "error": "Путь к Obsidian Vault не указан."}

    push_mode = str(payload.get("push_mode", "append_or_create")).strip()
    if push_mode not in VALID_PUSH_MODES:
        return {"ok": False, "error": f"Неизвестный режим записи: {push_mode}"}

    now_dt = dt.datetime.now()
    subject = str(payload.get("subject", "")).strip() or "Общий конспект"
    date_str = str(payload.get("date", "")).strip() or now_dt.strftime("%Y-%m-%d")
    time_start = str(payload.get("time_start", "")).strip()
    time_end = str(payload.get("time_end", "")).strip()
    room = str(payload.get("room", "")).strip()
    cls_type = str(payload.get("type", "")).strip()
    teacher = str(payload.get("teacher", "")).strip()
    time_now = str(payload.get("time_now", "")).strip() or now_dt.strftime("%H:%M:%S")

    safe_subject = sanitize_filename(subject)
    filename = f"{date_str} — {safe_subject}.md"

    try:
        vault_dir = Path(os.path.expanduser(vault_raw)).resolve()
        vault_dir.mkdir(parents=True, exist_ok=True)
    except OSError as exc:
        return {"ok": False, "error": f"Не удалось создать каталог Vault ({vault_raw}): {exc}"}

    target_file = vault_dir / filename
    fm_lines = [
        "---",
        f"subject: {_yaml_quote(subject)}",
        f"date: {date_str}",
        f"time_start: {_yaml_quote(time_start)}",
        f"time_end: {_yaml_quote(time_end)}",
        f"room: {_yaml_quote(room)}",
    ]
    if cls_type:
        fm_lines.append(f"section: {_yaml_quote(cls_type)}")
    if teacher:
        fm_lines.append(f"teacher: {_yaml_quote(teacher)}")
    fm_lines.append("tags: [lecture, university]")
    fm_lines.append("---")
    frontmatter = "\n".join(fm_lines) + "\n\n"

    try:
        if target_file.exists():
            if push_mode == "create_only":
                return {
                    "ok": False,
                    "error": f"Файл уже существует (режим «Создать»): {target_file}",
                    "path": str(target_file),
                }
            if push_mode == "append_or_create":
                existing = target_file.read_text(encoding="utf-8")
                sep = "" if existing.endswith("\n") else "\n"
                updated = f"{existing}{sep}\n---\n## Запись от {time_now}\n\n{content}\n"
                _atomic_write_text(target_file, updated)
                action = "appended"
            else:
                _atomic_write_text(target_file, f"{frontmatter}{content}\n")
                action = "overwritten"
        else:
            _atomic_write_text(target_file, f"{frontmatter}{content}\n")
            action = "created"
    except OSError as exc:
        return {"ok": False, "error": f"Ошибка записи файла {target_file}: {exc}"}

    return {"ok": True, "path": str(target_file), "action": action, "filename": filename}


def main(argv: list[str]) -> dict[str, Any]:
    if not argv:
        return {"ok": False, "error": "Usage: --load-state [path] | --save-state <json> [path] | --push-obsidian <json>"}
    cmd = argv[0]
    if cmd == "--load-state":
        return cmd_load_state(argv[1] if len(argv) >= 2 else None)
    if cmd == "--save-state":
        if len(argv) < 2:
            return {"ok": False, "error": "Missing JSON argument for --save-state"}
        return cmd_save_state(argv[1], argv[2] if len(argv) >= 3 else None)
    if cmd == "--push-obsidian":
        if len(argv) < 2:
            return {"ok": False, "error": "Missing JSON argument for --push-obsidian"}
        return cmd_push_obsidian(argv[1])
    return {"ok": False, "error": f"Unknown command: {cmd}"}


if __name__ == "__main__":
    try:
        result = main(sys.argv[1:])
    except Exception as exc:
        result = {"ok": False, "error": f"Unexpected backend error: {exc}"}
    sys.stdout.write(json.dumps(result, ensure_ascii=False) + "\n")
