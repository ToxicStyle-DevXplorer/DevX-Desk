#!/usr/bin/env python3
"""DevX-Desk StudentCompanion stdlib backend.

Handles atomic persistence of student_state.json and safe Markdown export to
Obsidian Vault. Always emits exactly one JSON object on stdout.
"""

from __future__ import annotations

import datetime as dt
import hashlib
import json
import os
import re
import subprocess
import sys
import uuid
from pathlib import Path
from typing import Any

DEFAULT_STATE_PATH = Path.home() / ".config" / "quickshell" / "config" / "student_state.json"

TIME_RE = re.compile(r"^([01]\d|2[0-3]):([0-5]\d)$")
INVALID_FILENAME_RE = re.compile(r'[\\/:*?"<>|\x00-\x1f]')
WHITESPACE_RE = re.compile(r"\s+")
VALID_PUSH_MODES = ("create_only", "append_or_create", "overwrite")
VALID_GRAPH_MODES = ("git", "skill", "radial", "metro", "constellation")

DEFAULT_GRAPH_SETTINGS: dict[str, Any] = {
    "showTags": True,
    "showTasks": True,
    "hideOrphans": False,
    "studyStatus": "all",
    "showArrows": True,
    "textFadeThreshold": -0.40,
    "nodeSizeScale": 1.00,
    "scaleByDegree": True,
    "lineThickness": 1.30,
    "clickAction": "obsidian",
    "centerForce": 0.45,
    "repelForce": 11.00,
    "linkForce": 0.50,
    "linkDistance": 160.0,
    "animSpeedMul": 1.00,
}
VALID_GRAPH_STUDY_FILTERS = ("all", "review", "known")
VALID_GRAPH_CLICK_ACTIONS = ("obsidian", "editor", "inspector")

DEFAULT_CONFIG: dict[str, Any] = {
    "vaultPath": "~/Documents/ObsidianVault/University",
    "autoDnd": True,
    "dryRunDnd": False,
    "obsidianMode": "separate_per_class",
    "pushMode": "append_or_create",
    "groupBySubjectFolder": True,
    "graphMode": "git",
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


DEFAULT_GRADES_DATA: dict[str, Any] = {
    "scale": "4.0",
    "prevGpa": 0.0,
    "prevCredits": 0,
    "subjects": {},
}
VALID_GPA_SCALES = ("4.0", "4.5", "100")
VALID_LAB_STATUSES = ("not_started", "in_progress", "submitted", "graded")


def default_state() -> dict[str, Any]:
    return {
        "schemaVersion": 2,
        "config": dict(DEFAULT_CONFIG),
        "schedule": [dict(item) for item in DEFAULT_SCHEDULE],
        "tasks": [],
        "draftsBySubject": {},
        "homeworkList": [],
        "flashcardStats": {},
        "customFlashcards": [],
        "gradesData": dict(DEFAULT_GRADES_DATA),
        "graphSettings": dict(DEFAULT_GRAPH_SETTINGS),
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
        if "groupBySubjectFolder" in cfg_in:
            cfg["groupBySubjectFolder"] = bool(cfg_in["groupBySubjectFolder"])
        if cfg_in.get("graphMode") in VALID_GRAPH_MODES:
            cfg["graphMode"] = str(cfg_in["graphMode"])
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

    drafts_in = raw.get("draftsBySubject")
    if isinstance(drafts_in, dict):
        drafts_out: dict[str, dict[str, str]] = {}
        for k, v in drafts_in.items():
            if not isinstance(k, str):
                continue
            subj = k.strip()
            if not subj or not isinstance(v, dict):
                continue
            txt = str(v.get("text", ""))
            topic = str(v.get("topic", ""))
            if txt != "" or topic != "":
                drafts_out[subj] = {"text": txt, "topic": topic}
        state["draftsBySubject"] = drafts_out

    hw_in = raw.get("homeworkList")
    if isinstance(hw_in, list):
        hw_out: list[dict[str, Any]] = []
        for entry in hw_in:
            if not isinstance(entry, dict):
                continue
            txt = str(entry.get("text", "")).strip()
            if not txt:
                continue
            hw_out.append({
                "id": str(entry.get("id") or f"hw_{uuid.uuid4().hex[:8]}").strip(),
                "subject": str(entry.get("subject", "")).strip(),
                "text": txt,
                "date": str(entry.get("date", "")).strip(),
                "done": bool(entry.get("done", False)),
            })
        state["homeworkList"] = hw_out

    fc_stats_in = raw.get("flashcardStats")
    if isinstance(fc_stats_in, dict):
        fc_stats_out: dict[str, str] = {}
        for k, v in fc_stats_in.items():
            if not isinstance(k, str):
                continue
            cid = k.strip()
            if cid and v in ("known", "repeat"):
                fc_stats_out[cid] = v
        state["flashcardStats"] = fc_stats_out

    custom_fc_in = raw.get("customFlashcards")
    if isinstance(custom_fc_in, list):
        custom_fc_out: list[dict[str, str]] = []
        for entry in custom_fc_in:
            if not isinstance(entry, dict):
                continue
            front = str(entry.get("front", "")).strip()
            back = str(entry.get("back", "")).strip()
            if not front or not back:
                continue
            subj = _normalize_subject(str(entry.get("subject", "")))
            cid = str(entry.get("id") or f"fc_c_{hashlib.sha1(f'{subj.lower()}||{front.lower()}'.encode('utf-8')).hexdigest()[:12]}").strip()
            kind = str(entry.get("kind", "custom")).strip()
            if kind not in ("custom", "import"):
                kind = "custom"
            src = str(entry.get("source", "Своя карточка")).strip() or "Своя карточка"
            custom_fc_out.append({
                "id": cid,
                "subject": subj,
                "front": front,
                "back": back,
                "source": src,
                "kind": kind,
            })
        state["customFlashcards"] = custom_fc_out

    grades_in = raw.get("gradesData")
    if isinstance(grades_in, dict):
        state["gradesData"] = _normalize_grades_data(grades_in)

    gs_in = raw.get("graphSettings")
    if isinstance(gs_in, dict):
        state["graphSettings"] = _normalize_graph_settings(gs_in)

    return state


def _normalize_graph_settings(raw: dict[str, Any]) -> dict[str, Any]:
    out = dict(DEFAULT_GRAPH_SETTINGS)
    for bkey in ("showTags", "showTasks", "hideOrphans", "showArrows", "scaleByDegree"):
        if bkey in raw:
            out[bkey] = bool(raw[bkey])
    ss = str(raw.get("studyStatus", out["studyStatus"])).strip()
    out["studyStatus"] = ss if ss in VALID_GRAPH_STUDY_FILTERS else "all"
    ca = str(raw.get("clickAction", out["clickAction"])).strip()
    out["clickAction"] = ca if ca in VALID_GRAPH_CLICK_ACTIONS else "obsidian"
    out["textFadeThreshold"] = round(_clamp_float(raw.get("textFadeThreshold", -0.40), -3.0, 3.0, -0.40), 2)
    out["nodeSizeScale"] = round(_clamp_float(raw.get("nodeSizeScale", 1.00), 0.50, 2.20, 1.00), 2)
    out["lineThickness"] = round(_clamp_float(raw.get("lineThickness", 1.30), 0.50, 3.50, 1.30), 2)
    out["centerForce"] = round(_clamp_float(raw.get("centerForce", 0.45), 0.00, 1.00, 0.45), 2)
    out["repelForce"] = round(_clamp_float(raw.get("repelForce", 11.00), 1.00, 25.00, 11.00), 2)
    out["linkForce"] = round(_clamp_float(raw.get("linkForce", 0.50), 0.05, 1.00, 0.50), 2)
    out["linkDistance"] = round(_clamp_float(raw.get("linkDistance", 160.0), 60.0, 500.0, 160.0), 1)
    out["animSpeedMul"] = round(_clamp_float(raw.get("animSpeedMul", 1.00), 0.50, 2.00, 1.00), 2)
    return out


def _clamp_float(val: Any, lo: float, hi: float, default: float) -> float:
    try:
        num = float(val)
    except (TypeError, ValueError):
        return default
    if num != num:  # NaN check
        return default
    return max(lo, min(hi, num))


def _clamp_int(val: Any, lo: int, hi: int, default: int) -> int:
    try:
        num = int(round(float(val)))
    except (TypeError, ValueError):
        return default
    return max(lo, min(hi, num))


def _normalize_grades_data(raw: dict[str, Any]) -> dict[str, Any]:
    scale = str(raw.get("scale", "4.0")).strip()
    if scale not in VALID_GPA_SCALES:
        scale = "4.0"
    prev_gpa = _clamp_float(raw.get("prevGpa", 0.0), 0.0, 100.0, 0.0)
    prev_credits = _clamp_int(raw.get("prevCredits", 0), 0, 500, 0)
    subjects_out: dict[str, dict[str, Any]] = {}

    subj_in = raw.get("subjects")
    if isinstance(subj_in, dict):
        for s_name, s_val in subj_in.items():
            if not isinstance(s_name, str) or not isinstance(s_val, dict):
                continue
            key = s_name.strip()
            if not key:
                continue
            credits = _clamp_int(s_val.get("credits", 3), 0, 30, 3)
            absences = _clamp_int(s_val.get("absences", 0), 0, 100, 0)
            max_abs = _clamp_int(s_val.get("maxAbsences", 4), 1, 50, 4)
            target = str(s_val.get("targetGrade", "A")).strip() or "A"

            cats_out: list[dict[str, Any]] = []
            cats_in = s_val.get("categories")
            if isinstance(cats_in, list):
                for c_idx, c_val in enumerate(cats_in):
                    if not isinstance(c_val, dict):
                        continue
                    c_id = str(c_val.get("id") or f"cat_{c_idx}").strip()
                    c_name = str(c_val.get("name") or c_id).strip()
                    if not c_name:
                        continue
                    c_weight = _clamp_float(c_val.get("weight", 0), 0.0, 100.0, 0.0)
                    c_drop = bool(c_val.get("dropLowest", False))
                    c_is_lab = bool(c_val.get("isLab", False))

                    items_out: list[dict[str, Any]] = []
                    items_in = c_val.get("items")
                    if isinstance(items_in, list):
                        for i_idx, i_val in enumerate(items_in):
                            if not isinstance(i_val, dict):
                                continue
                            it_id = str(i_val.get("id") or f"{c_id}_{i_idx}").strip()
                            it_title = str(i_val.get("title") or "").strip() or f"Item {i_idx + 1}"
                            it_score = _clamp_float(i_val.get("score", 0), 0.0, 10000.0, 0.0)
                            it_max = _clamp_float(i_val.get("maxScore", 100), 1.0, 10000.0, 100.0)
                            it_status = str(i_val.get("status", "")).strip()
                            if it_status not in VALID_LAB_STATUSES:
                                it_status = "graded" if bool(i_val.get("graded", False)) else "not_started"
                            it_graded = (it_status == "graded") if c_is_lab else bool(i_val.get("graded", False))
                            it_due = str(i_val.get("due", "")).strip()
                            items_out.append({
                                "id": it_id,
                                "title": it_title,
                                "score": it_score,
                                "maxScore": it_max,
                                "graded": it_graded,
                                "status": it_status,
                                "due": it_due,
                            })
                    cats_out.append({
                        "id": c_id,
                        "name": c_name,
                        "weight": c_weight,
                        "dropLowest": c_drop,
                        "isLab": c_is_lab,
                        "items": items_out,
                    })
            subjects_out[key] = {
                "credits": credits,
                "absences": absences,
                "maxAbsences": max_abs,
                "targetGrade": target,
                "categories": cats_out,
            }

    return {
        "scale": scale,
        "prevGpa": prev_gpa,
        "prevCredits": prev_credits,
        "subjects": subjects_out,
    }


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


def _slugify_tag(value: str) -> str:
    slug = re.sub(r"[^a-z0-9а-яё]+", "_", value.lower()).strip("_")
    return slug


def _update_subject_moc(
    vault_dir: Path,
    subject: str,
    safe_subject: str,
    note_stem: str,
    date_str: str,
    group_by_folder: bool,
) -> Path:
    moc_path = (vault_dir / safe_subject / "Index.md") if group_by_folder else (vault_dir / f"{safe_subject} — Index.md")
    moc_path.parent.mkdir(parents=True, exist_ok=True)
    link_token = f"[[{note_stem}]]"
    entry_line = f"- {date_str} · {link_token}"

    if not moc_path.exists():
        subj_tag = _slugify_tag(subject)
        tags = ["moc", "university"]
        if subj_tag and subj_tag not in tags:
            tags.append(subj_tag)
        moc_content = (
            "---\n"
            f"subject: {_yaml_quote(subject)}\n"
            "type: moc\n"
            f"tags: [{', '.join(tags)}]\n"
            "---\n\n"
            f"# {subject} — Оглавление\n\n"
            f"{entry_line}\n"
        )
        _atomic_write_text(moc_path, moc_content)
        return moc_path

    existing = moc_path.read_text(encoding="utf-8")
    if link_token in existing:
        return moc_path
    sep = "" if (existing == "" or existing.endswith("\n")) else "\n"
    _atomic_write_text(moc_path, f"{existing}{sep}{entry_line}\n")
    return moc_path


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
    subject = str(payload.get("subject", "")).strip() or "Заметка"
    note_title = str(payload.get("note_title", "")).strip()
    date_str = str(payload.get("date", "")).strip() or now_dt.strftime("%Y-%m-%d")
    time_start = str(payload.get("time_start", "")).strip()
    time_end = str(payload.get("time_end", "")).strip()
    room = str(payload.get("room", "")).strip()
    cls_type = str(payload.get("type", "")).strip()
    teacher = str(payload.get("teacher", "")).strip()
    weekday = str(payload.get("weekday", "")).strip()
    time_now = str(payload.get("time_now", "")).strip() or now_dt.strftime("%H:%M:%S")

    safe_subject = sanitize_filename(subject)
    safe_title = sanitize_filename(note_title) if note_title else ""
    stem = f"{date_str} — {safe_subject} — {safe_title}" if safe_title else f"{date_str} — {safe_subject}"
    filename = f"{stem}.md"
    group_by_folder = bool(payload.get("group_by_subject_folder", True))

    try:
        vault_dir = Path(os.path.expanduser(vault_raw)).resolve()
        target_dir = (vault_dir / safe_subject) if group_by_folder else vault_dir
        target_dir.mkdir(parents=True, exist_ok=True)
    except OSError as exc:
        return {"ok": False, "error": f"Не удалось создать каталог Vault ({vault_raw}): {exc}"}

    target_file = target_dir / filename
    fm_lines = [
        "---",
        f"subject: {_yaml_quote(subject)}",
        f"date: {date_str}",
    ]
    if teacher:
        fm_lines.append(f"professor: {_yaml_quote(teacher)}")
    if room:
        fm_lines.append(f"room: {_yaml_quote(room)}")
    if cls_type:
        fm_lines.append(f"section: {_yaml_quote(cls_type)}")
    if weekday:
        fm_lines.append(f"day: {_yaml_quote(weekday)}")
    if time_start:
        fm_lines.append(f"time_start: {_yaml_quote(time_start)}")
    if time_end:
        fm_lines.append(f"time_end: {_yaml_quote(time_end)}")

    tags = ["lecture", "university"]
    subj_tag = _slugify_tag(subject)
    if subj_tag and subj_tag not in tags:
        tags.append(subj_tag)
    fm_lines.append(f"tags: [{', '.join(tags)}]")
    fm_lines.append("---")
    frontmatter = "\n".join(fm_lines) + "\n\n"

    try:
        if push_mode == "create_only":
            if target_file.exists():
                picked = None
                for n in range(2, 1000):
                    cand_name = f"{stem} ({n}).md"
                    cand_path = target_dir / cand_name
                    if not cand_path.exists():
                        target_file = cand_path
                        filename = cand_name
                        picked = cand_path
                        break
                if picked is None:
                    return {
                        "ok": False,
                        "error": f"Достигнут лимит копий (999) для файла: {stem}.md",
                        "path": str(target_file),
                    }
            _atomic_write_text(target_file, f"{frontmatter}{content}\n")
            action = "created"
        elif target_file.exists():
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

    try:
        moc_path = _update_subject_moc(vault_dir, subject, safe_subject, target_file.stem, date_str, group_by_folder)
        moc_path_str = str(moc_path)
    except OSError:
        moc_path_str = ""

    return {"ok": True, "path": str(target_file), "action": action, "filename": filename, "mocPath": moc_path_str}


MAX_SCAN_FILES = 250
MAX_SCAN_BYTES = 512 * 1024

SENSITIVE_STEMS = {
    "password",
    "passwords",
    "secret",
    "secrets",
    "token",
    "tokens",
    "apikey",
    "api_key",
    "credentials",
    "private",
    "keychain",
    "пароль",
    "пароли",
}

SUBJECT_ALIASES = {
    "calculus": "CAL1",
    "cal1": "CAL1",
    "cal 1": "CAL1",
    "calculus 1": "CAL1",
    "physics": "P1",
    "p1": "P1",
    "physics 1": "P1",
    "intro it": "INTRO IT",
    "introduction to it": "INTRO IT",
    "intro_it": "INTRO IT",
    "introit": "INTRO IT",
    "introduction to it / computer science": "INTRO IT",
    "oop": "OOP1",
    "oop1": "OOP1",
    "oop 1": "OOP1",
    "c++": "OOP1",
    "ae": "AE1",
    "ae1": "AE1",
    "academic english": "AE1",
    "academic english 1": "AE1",
    "aer": "AER",
    "academic english reading": "AER",
    "mental education": "MENTAL EDUCATION",
    "pe": "PE1",
    "pe1": "PE1",
}

IGNORED_TERM_KEYS = {
    "дата",
    "date",
    "предмет",
    "subject",
    "статус",
    "status",
    "тема",
    "topic",
    "преподаватель",
    "professor",
    "teacher",
    "аудитория",
    "room",
    "section",
    "секция",
    "источник",
    "source",
    "дано",
    "given",
    "найти",
    "find",
    "ответ",
    "answer",
    "цель",
    "goal",
    "вывод",
    "conclusion",
    "погрешность",
    "шаги решения",
    "шаги перевода",
    "проблема",
    "причина",
    "фикс",
    "ситуация",
    "анализ",
    "hook",
    "thesis",
    "body 1",
    "body 2",
    "key ideas",
    "quotes",
    "reflection",
    "examples",
    "примеры",
    "пример",
    "example",
    "примечание",
    "note",
    "важно",
    "important",
    "подсказка",
    "tip",
    "формулы",
    "расчёт",
    "расчет",
    "решение",
    "замечания",
    "итоги",
    "область определения",
    "область значений",
    "производная",
    "определитель",
    "обратная",
    "неопределённость",
    "неопределенность",
    "метод",
    "единицы измерения",
    "условия применимости",
    "time complexity",
    "space complexity",
    "formula",
    "exceptions",
    "результат",
    "целая часть",
    "дробная часть",
    "схемотехнический вывод",
    "формула разложения",
}

NON_CARD_TABLE_HEADERS = {
    "№",
    "#",
    "a",
    "x",
    "$x$",
    "dec",
    "dec (10)",
    "дано",
    "given",
}

VOCAB_TABLE_KEYWORDS = (
    "word",
    "term",
    "термин",
    "слово",
    "meaning",
    "definition",
    "определение",
    "перевод",
    "translation",
    "система",
    "понятие",
    "концепт",
    "concept",
    "symbol",
    "обозначение",
    "величина",
    "quantity",
    "formula",
    "формула",
    "тип",
    "type",
    "command",
    "команда",
    "operator",
    "оператор",
    "метод",
    "method",
    "keyword",
    "vocab",
    "glossary",
    "example",
    "пример",
    "описание",
    "description",
    "применение",
    "значение",
    "критерий",
)

QUOTE_PREFIX_RE = re.compile(r"^(?:\s*>\s*)+")
CODE_FENCE_RE = re.compile(r"^(?:```|~~~)")
CALLOUT_HEADER_RE = re.compile(r"^\[![A-Za-z0-9_-]+\]")
TASK_LINE_RE = re.compile(r"^[-*+]\s+\[[ xX]\]\s*")
TABLE_SEP_CELL_RE = re.compile(r"^:?-{2,}:?$")
FILENAME_DATE_SUBJ_RE = re.compile(r"^\d{4}-\d{2}-\d{2}\s*[—–-]\s*([^—–-]+)")
DEF_BOLD_COLON_INSIDE_RE = re.compile(r"^(?:[-*+]\s+|\d+\.\s+)?\*\*([^*\n]{1,140}?):\*\*\s*(.*)$")
DEF_BOLD_SEP_RE = re.compile(r"^(?:[-*+]\s+|\d+\.\s+)?\*\*([^*\n]{1,140}?)\*\*\s*(?:[—–:]|\s-\s)\s*(.*)$")
DEF_MATH_BULLET_RE = re.compile(r"^[-*+]\s+(\$[^$\n]{1,40}\$)\s*[—–-]\s+(.+)$")
FRONTMATTER_SUBJ_RE = re.compile(r"^subject\s*:\s*(.+?)\s*$", re.IGNORECASE)
PURE_NUM_RE = re.compile(r"^[+-]?\d+([.,]\d+)?$")
EMPTY_PLACEHOLDER_RE = re.compile(r"^(?:`O\(\)`|\$[^$]*=\s*\$|—|-|\.{2,})$")


def _normalize_subject(raw_subject: str) -> str:
    cleaned = WHITESPACE_RE.sub(" ", str(raw_subject or "")).strip()
    if not cleaned:
        return "Заметки"
    return SUBJECT_ALIASES.get(cleaned.lower(), cleaned)


def _strip_quote_prefix(line: str) -> str:
    return QUOTE_PREFIX_RE.sub("", line).strip()


def _extract_frontmatter_subject(text: str) -> tuple[str | None, str]:
    normalized = text.replace("\r\n", "\n").replace("\r", "\n")
    if not normalized.startswith("---\n"):
        return None, normalized
    lines = normalized.split("\n")
    end_idx = -1
    for i in range(1, min(len(lines), 80)):
        if lines[i].strip() == "---":
            end_idx = i
            break
    if end_idx < 0:
        return None, normalized

    fm_subj: str | None = None
    for line in lines[1:end_idx]:
        m = FRONTMATTER_SUBJ_RE.match(line.strip())
        if m:
            val = m.group(1).strip()
            if len(val) >= 2 and val[0] == val[-1] and val[0] in ('"', "'"):
                val = val[1:-1].strip()
            if val:
                fm_subj = val
            break
    body = "\n".join(lines[end_idx + 1 :])
    return fm_subj, body


def _infer_file_subject(md_path: Path, vault_dir: Path, fm_subject: str | None) -> str:
    if fm_subject and fm_subject.strip().lower() not in ("заметка", "общий конспект"):
        return _normalize_subject(fm_subject)
    try:
        rel = md_path.relative_to(vault_dir)
    except ValueError:
        rel = md_path
    if len(rel.parts) >= 2:
        return _normalize_subject(rel.parts[0])
    m = FILENAME_DATE_SUBJ_RE.match(md_path.stem)
    if m:
        return _normalize_subject(m.group(1))
    return "Заметки"


def _clean_md_inline(s: str) -> str:
    out = str(s or "").strip()
    out = re.sub(r"\*\*([^*]+)\*\*", r"\1", out)
    out = re.sub(r"__([^_]+)__", r"\1", out)
    if len(out) >= 2 and out[0] == "`" and out[-1] == "`" and out.count("`") == 2:
        out = out[1:-1].strip()
    out = WHITESPACE_RE.sub(" ", out).strip()
    return out


CYR_RE = re.compile(r"[А-Яа-яЁё]")
LAT_RE = re.compile(r"[A-Za-z]")
STEP_HEADER_RE = re.compile(r"^(?:шаг|step|этап)\s*\d+$")
PLAIN_SEP_RE = re.compile(r"^(.+?)\s*(?:\t|[—–]|\s-\s|;|\||:)\s*(.+)$")
FRONTMATTER_TITLE_RE = re.compile(r"^title\s*:\s*(.+?)\s*$", re.IGNORECASE)
FILENAME_TOPIC_RE = re.compile(r"^\d{4}-\d{2}-\d{2}\s*[—–-]\s*[^—–-]+\s*[—–-]\s*(.+)$")
MAX_IMPORT_BYTES = 1024 * 1024


def _is_moc_filename(name: str) -> bool:
    low = name.lower().strip()
    return (
        low == "index.md"
        or low.endswith("— index.md")
        or low.endswith("- index.md")
        or low == "semester report.md"
    )


def _clean_scanned_front_no_russian(front: str, back: str) -> tuple[str, str] | None:
    if not CYR_RE.search(front):
        return (front, back)

    new_front = front
    hints: list[str] = []

    m_paren = re.match(r"^(.+?)\s*\(([^()]+)\)\s*$", front)
    if m_paren:
        outer = m_paren.group(1).strip()
        inner = m_paren.group(2).strip()
        if outer and not CYR_RE.search(outer) and CYR_RE.search(inner):
            new_front = outer
            hints.append(inner)
        elif inner and not CYR_RE.search(inner) and LAT_RE.search(inner) and CYR_RE.search(outer):
            new_front = inner
            hints.append(outer)

    if CYR_RE.search(new_front) and "/" in new_front:
        parts = [p.strip() for p in new_front.split("/") if p.strip()]
        non_cyr = [p for p in parts if not CYR_RE.search(p) and LAT_RE.search(p)]
        cyr_parts = [p for p in parts if CYR_RE.search(p)]
        if non_cyr and cyr_parts:
            new_front = " / ".join(non_cyr)
            hints.extend(cyr_parts)

    if CYR_RE.search(new_front):
        def _strip_cyr_paren(m_obj: re.Match[str]) -> str:
            txt = m_obj.group(1).strip()
            if txt:
                hints.append(txt)
            return ""
        new_front = re.sub(r"\s*\(([^()]*[А-Яа-яЁё][^()]*)\)", _strip_cyr_paren, new_front).strip()
        new_front = WHITESPACE_RE.sub(" ", new_front).strip(" -—–:/,.")

    if not new_front or CYR_RE.search(new_front):
        return None

    new_back = back
    for h in hints:
        if h and h.lower() not in new_back.lower():
            new_back = f"{h} — {new_back}" if new_back else h
    return (new_front, new_back)


def _is_ignored_term(front: str) -> bool:
    clean = front.rstrip(":").strip()
    if len(clean) < 1 or len(clean) > 140:
        return True
    key = re.sub(r"[\s:()\$]+", " ", clean.lower()).strip()
    if not key or key in IGNORED_TERM_KEYS or STEP_HEADER_RE.fullmatch(key):
        return True
    if "(" in clean:
        prefix = re.sub(r"[\s:()\$]+", " ", clean.split("(", 1)[0].lower()).strip()
        if prefix and (prefix in IGNORED_TERM_KEYS or STEP_HEADER_RE.fullmatch(prefix)):
            return True
    return False


def _is_valid_back(back: str) -> bool:
    b = back.strip()
    if len(b) < 2:
        return False
    if EMPTY_PLACEHOLDER_RE.match(b):
        return False
    return True


def _is_sensitive_path(md_path: Path, vault_dir: Path) -> bool:
    try:
        rel = md_path.relative_to(vault_dir)
        parts = rel.parts
    except ValueError:
        parts = md_path.parts
    for part in parts:
        if part.startswith("."):
            return True
    stem_low = md_path.stem.lower().strip()
    if stem_low in SENSITIVE_STEMS:
        return True
    if "password" in stem_low or "парол" in stem_low or "secret" in stem_low:
        return True
    return False


def _split_table_row(line: str) -> list[str]:
    stripped = line.strip()
    if stripped.startswith("|"):
        stripped = stripped[1:]
    if stripped.endswith("|") and not stripped.endswith(r"\|"):
        stripped = stripped[:-1]
    cells = re.split(r"(?<!\\)\|", stripped)
    return [c.replace(r"\|", "|").strip() for c in cells]


def _is_table_separator(cells: list[str]) -> bool:
    if len(cells) < 2:
        return False
    return all(bool(TABLE_SEP_CELL_RE.match(c.strip())) for c in cells)


def _parse_table_block(rows: list[str], subject: str, source: str) -> list[dict[str, Any]]:
    if len(rows) < 3:
        return []
    headers = _split_table_row(rows[0])
    sep_cells = _split_table_row(rows[1])
    if len(headers) < 2 or not _is_table_separator(sep_cells):
        return []

    first_hdr = _clean_md_inline(headers[0]).lower()
    if first_hdr in NON_CARD_TABLE_HEADERS:
        return []

    data_rows = [_split_table_row(r) for r in rows[2:]]
    hdr_joined = " ".join(_clean_md_inline(h).lower() for h in headers)
    has_vocab_hdr = any(kw in hdr_joined for kw in VOCAB_TABLE_KEYWORDS)
    has_bold_col0 = any(len(r) >= 2 and "**" in r[0] for r in data_rows)
    if not has_vocab_hdr and not has_bold_col0:
        return []

    cards: list[dict[str, Any]] = []
    for cells in data_rows:
        if len(cells) < 2:
            continue
        front = _clean_md_inline(cells[0])
        col1 = _clean_md_inline(cells[1])
        if not front or not col1:
            continue
        if PURE_NUM_RE.fullmatch(front):
            continue
        if _is_ignored_term(front):
            continue

        back = col1
        for k in range(2, len(cells)):
            extra = _clean_md_inline(cells[k])
            if not extra:
                continue
            h_label = _clean_md_inline(headers[k]) if k < len(headers) else ""
            h_low = h_label.lower()
            if "example" in h_low or "пример" in h_low:
                back += f"\nПример: {extra}"
            elif h_label:
                back += f" · {h_label}: {extra}"
            else:
                back += f" · {extra}"

        if not _is_valid_back(back):
            continue
        cards.append({
            "subject": subject,
            "front": front,
            "back": back,
            "source": source,
            "kind": "table",
        })
    return cards


def _parse_markdown_flashcards(text: str, subject: str, source: str) -> list[dict[str, Any]]:
    _, body = _extract_frontmatter_subject(text)
    lines = body.split("\n")
    cards: list[dict[str, Any]] = []
    in_code_fence = False
    i = 0
    n = len(lines)

    while i < n:
        stripped = _strip_quote_prefix(lines[i])
        if CODE_FENCE_RE.match(stripped):
            in_code_fence = not in_code_fence
            i += 1
            continue
        if in_code_fence:
            i += 1
            continue

        if "|" in stripped and (stripped.startswith("|") or stripped.count("|") >= 2):
            block: list[str] = []
            while i < n:
                cand = _strip_quote_prefix(lines[i])
                if cand and "|" in cand and not CODE_FENCE_RE.match(cand):
                    block.append(cand)
                    i += 1
                else:
                    break
            if len(block) >= 3 and _is_table_separator(_split_table_row(block[1])):
                cards.extend(_parse_table_block(block, subject, source))
                continue
            # Not a valid Markdown table; fall through to parse lines individually
            for line_text in block:
                if CALLOUT_HEADER_RE.match(line_text) or line_text.startswith("#") or TASK_LINE_RE.match(line_text):
                    continue
                m_def = DEF_BOLD_COLON_INSIDE_RE.match(line_text) or DEF_BOLD_SEP_RE.match(line_text)
                if m_def:
                    front = _clean_md_inline(m_def.group(1)).rstrip(":").strip()
                    back = _clean_md_inline(m_def.group(2))
                    if not _is_ignored_term(front) and _is_valid_back(back):
                        cards.append({"subject": subject, "front": front, "back": back, "source": source, "kind": "definition"})
            continue

        if not stripped or CALLOUT_HEADER_RE.match(stripped) or stripped.startswith("#") or TASK_LINE_RE.match(stripped):
            i += 1
            continue

        m_bold = DEF_BOLD_COLON_INSIDE_RE.match(stripped) or DEF_BOLD_SEP_RE.match(stripped)
        if m_bold:
            front = _clean_md_inline(m_bold.group(1)).rstrip(":").strip()
            back = _clean_md_inline(m_bold.group(2))
            next_i = i + 1
            if not back:
                j = i + 1
                while j < n and _strip_quote_prefix(lines[j]) == "":
                    j += 1
                if j < n:
                    nxt = _strip_quote_prefix(lines[j])
                    if nxt.startswith("$$"):
                        formula_parts = [nxt]
                        if nxt == "$$" or not nxt.endswith("$$") or len(nxt) <= 2:
                            k = j + 1
                            while k < n:
                                fl = _strip_quote_prefix(lines[k])
                                formula_parts.append(fl)
                                k += 1
                                if "$$" in fl:
                                    break
                            next_i = k
                        else:
                            next_i = j + 1
                        back = " ".join(p for p in formula_parts if p).strip()
            if not _is_ignored_term(front) and _is_valid_back(back):
                cards.append({
                    "subject": subject,
                    "front": front,
                    "back": back,
                    "source": source,
                    "kind": "definition",
                })
                i = next_i
                continue

        m_math = DEF_MATH_BULLET_RE.match(stripped)
        if m_math:
            front = m_math.group(1).strip()
            back = _clean_md_inline(m_math.group(2))
            if not _is_ignored_term(front) and _is_valid_back(back):
                cards.append({
                    "subject": subject,
                    "front": front,
                    "back": back,
                    "source": source,
                    "kind": "definition",
                })
        i += 1

    return cards


def cmd_scan_flashcards(vault_arg: str, drafts_json: str | None) -> dict[str, Any]:
    seen: dict[tuple[str, str], dict[str, Any]] = {}

    def _add_cards(raw_cards: list[dict[str, Any]], strip_russian_front: bool = True) -> None:
        for card in raw_cards:
            subj = card["subject"]
            front = card["front"]
            back = card["back"]
            if strip_russian_front:
                cleaned = _clean_scanned_front_no_russian(front, back)
                if cleaned is None:
                    continue
                front, back = cleaned
            key = (subj.lower(), front.lower())
            if key in seen:
                continue
            digest = hashlib.sha1(f"{subj.lower()}||{front.lower()}".encode("utf-8")).hexdigest()[:12]
            seen[key] = {
                "id": f"fc_{digest}",
                "subject": subj,
                "front": front,
                "back": back,
                "source": card["source"],
                "kind": card["kind"],
            }

    if drafts_json:
        try:
            drafts_obj = json.loads(drafts_json)
        except json.JSONDecodeError:
            drafts_obj = None
        if isinstance(drafts_obj, dict):
            for subj_raw, entry in drafts_obj.items():
                if not isinstance(subj_raw, str) or not isinstance(entry, dict):
                    continue
                txt = str(entry.get("text", ""))
                if not txt.strip():
                    continue
                _add_cards(_parse_markdown_flashcards(txt, _normalize_subject(subj_raw), "Черновик"))

    scanned_files = 0
    vault_raw = str(vault_arg or "").strip()
    if vault_raw:
        vault_dir = Path(os.path.expanduser(vault_raw)).resolve()
        if vault_dir.is_dir():
            try:
                candidates = sorted(
                    vault_dir.rglob("*.md"),
                    key=lambda p: str(p.relative_to(vault_dir)).lower(),
                )
            except OSError as exc:
                return {"ok": False, "error": f"Не удалось просканировать Vault ({vault_raw}): {exc}"}

            for md_path in candidates:
                if scanned_files >= MAX_SCAN_FILES:
                    break
                if _is_sensitive_path(md_path, vault_dir) or _is_moc_filename(md_path.name):
                    continue
                try:
                    stat = md_path.stat()
                    if not md_path.is_file() or stat.st_size > MAX_SCAN_BYTES:
                        continue
                    text = md_path.read_text(encoding="utf-8", errors="ignore")
                except OSError:
                    continue
                scanned_files += 1
                fm_subj, _ = _extract_frontmatter_subject(text)
                subject = _infer_file_subject(md_path, vault_dir, fm_subj)
                _add_cards(_parse_markdown_flashcards(text, subject, md_path.name))

    return {"ok": True, "cards": list(seen.values()), "scannedFiles": scanned_files}


def cmd_import_flashcards(subject_arg: str, mode: str, payload: str) -> dict[str, Any]:
    subject = _normalize_subject(subject_arg) if subject_arg.strip() else "Заметки"
    if mode == "file":
        raw_path = str(payload or "").strip()
        if not raw_path:
            return {"ok": False, "error": "Укажите путь к файлу."}
        file_path = Path(os.path.expanduser(raw_path)).resolve()
        if not file_path.exists() or not file_path.is_file():
            return {"ok": False, "error": f"Файл не найден: {file_path}"}
        if _is_sensitive_path(file_path, file_path.parent):
            return {"ok": False, "error": "Импорт чувствительных файлов запрещён."}
        try:
            if file_path.stat().st_size > MAX_IMPORT_BYTES:
                return {"ok": False, "error": "Файл слишком большой (максимум 1 МБ)."}
            text = file_path.read_text(encoding="utf-8", errors="ignore")
        except OSError as exc:
            return {"ok": False, "error": f"Не удалось прочитать файл: {exc}"}
        source = file_path.name
    elif mode == "text":
        text = str(payload or "")
        source = "Импорт текста"
    else:
        return {"ok": False, "error": f"Неизвестный режим импорта: {mode}"}

    if not text.strip():
        return {"ok": False, "error": "Текст для импорта пуст."}

    seen: dict[tuple[str, str], dict[str, Any]] = {}

    def _add_imported(front_raw: str, back_raw: str, kind: str = "import") -> None:
        front = _clean_md_inline(front_raw).strip()
        back = _clean_md_inline(back_raw).strip()
        if not front or not back:
            return
        key = (subject.lower(), front.lower())
        if key in seen:
            return
        digest = hashlib.sha1(f"{subject.lower()}||{front.lower()}".encode("utf-8")).hexdigest()[:12]
        seen[key] = {
            "id": f"fc_c_{digest}",
            "subject": subject,
            "front": front,
            "back": back,
            "source": source,
            "kind": kind,
        }

    for card in _parse_markdown_flashcards(text, subject, source):
        _add_imported(card["front"], card["back"], "import")

    _, body = _extract_frontmatter_subject(text)
    for line in body.split("\n"):
        stripped = _strip_quote_prefix(line)
        if not stripped or stripped.startswith("#") or CODE_FENCE_RE.match(stripped) or CALLOUT_HEADER_RE.match(stripped):
            continue
        if stripped.startswith("|") and _is_table_separator(_split_table_row(stripped)):
            continue
        stripped = re.sub(r"^(?:[-*+•]\s+|\d+\.\s+)", "", stripped).strip()
        m_plain = PLAIN_SEP_RE.match(stripped)
        if m_plain:
            f_part = m_plain.group(1).strip()
            b_part = m_plain.group(2).strip()
            if f_part and b_part and not PURE_NUM_RE.fullmatch(f_part):
                _add_imported(f_part, b_part, "import")

    cards = list(seen.values())
    return {"ok": True, "cards": cards, "count": len(cards), "source": source}


def cmd_paste_clipboard_image(subject_arg: str, vault_arg: str) -> dict[str, Any]:
    vault_raw = str(vault_arg or "").strip()
    if not vault_raw:
        return {"ok": False, "hasImage": False, "error": "Путь к Obsidian Vault не указан."}

    try:
        types_proc = subprocess.run(
            ["wl-paste", "--list-types"],
            capture_output=True,
            text=True,
            timeout=2.0,
        )
    except (FileNotFoundError, subprocess.TimeoutExpired, OSError):
        return {"ok": True, "hasImage": False, "reason": "wl_paste_unavailable"}

    if types_proc.returncode != 0:
        return {"ok": True, "hasImage": False, "reason": "no_clipboard"}

    mime_types = [line.strip().lower() for line in types_proc.stdout.splitlines() if line.strip()]
    chosen_mime = ""
    ext = ""
    if "image/png" in mime_types:
        chosen_mime = "image/png"
        ext = ".png"
    elif "image/jpeg" in mime_types or "image/jpg" in mime_types:
        chosen_mime = "image/jpeg" if "image/jpeg" in mime_types else "image/jpg"
        ext = ".jpg"
    else:
        return {"ok": True, "hasImage": False, "reason": "no_image"}

    try:
        img_proc = subprocess.run(
            ["wl-paste", "--type", chosen_mime],
            capture_output=True,
            timeout=4.0,
        )
    except (FileNotFoundError, subprocess.TimeoutExpired, OSError) as exc:
        return {"ok": False, "hasImage": False, "error": f"Ошибка чтения изображения из буфера: {exc}"}

    if img_proc.returncode != 0 or not img_proc.stdout:
        return {"ok": False, "hasImage": False, "error": "Буфер обмена вернул пустое изображение."}

    now_dt = dt.datetime.now()
    safe_subject = sanitize_filename(subject_arg or "Note").replace(" ", "_")
    base_name = f"{now_dt.strftime('%Y-%m-%d')}_{safe_subject}_{now_dt.strftime('%H%M%S')}"

    try:
        vault_dir = Path(os.path.expanduser(vault_raw)).resolve()
        assets_dir = vault_dir / "assets"
        assets_dir.mkdir(parents=True, exist_ok=True)
        img_name = f"{base_name}{ext}"
        img_path = assets_dir / img_name
        counter = 1
        while img_path.exists() and counter < 100:
            img_name = f"{base_name}_{counter}{ext}"
            img_path = assets_dir / img_name
            counter += 1
        tmp_path = img_path.with_suffix(img_path.suffix + ".tmp")
        tmp_path.write_bytes(img_proc.stdout)
        os.replace(tmp_path, img_path)
    except OSError as exc:
        return {"ok": False, "hasImage": False, "error": f"Не удалось сохранить скриншот: {exc}"}

    return {
        "ok": True,
        "hasImage": True,
        "filename": img_name,
        "wikiLink": f"![[{img_name}]]",
        "path": str(img_path),
    }


def _format_mtime_label(mtime: float) -> str:
    mod_dt = dt.datetime.fromtimestamp(mtime)
    now_dt = dt.datetime.now()
    if mod_dt.date() == now_dt.date():
        return f"Сегодня {mod_dt.strftime('%H:%M')}"
    return mod_dt.strftime("%d.%m %H:%M")


def cmd_list_recent_notes(
    subject_arg: str,
    vault_arg: str,
    limit_arg: str | None = None,
    group_arg: str | None = None,
) -> dict[str, Any]:
    subject = str(subject_arg or "").strip()
    norm_subject = _normalize_subject(subject)
    safe_subject = sanitize_filename(subject)
    try:
        limit = int(limit_arg) if limit_arg else 5
    except ValueError:
        limit = 5
    limit = max(1, min(20, limit))
    _ = group_arg  # Search both subject folder and top-level vault for smooth transitions

    vault_raw = str(vault_arg or "").strip()
    if not vault_raw:
        return {"ok": True, "notes": [], "subject": subject}
    vault_dir = Path(os.path.expanduser(vault_raw)).resolve()
    if not vault_dir.is_dir():
        return {"ok": True, "notes": [], "subject": subject}

    found_paths: dict[Path, float] = {}

    def _consider(p: Path) -> None:
        if not p.is_file() or p.suffix.lower() != ".md":
            return
        if _is_moc_filename(p.name) or _is_sensitive_path(p, vault_dir):
            return
        try:
            rp = p.resolve()
            if rp not in found_paths:
                found_paths[rp] = rp.stat().st_mtime
        except OSError:
            return

    # 1. Exact sanitized subject folder
    exact_dir = vault_dir / safe_subject
    if exact_dir.is_dir() and not exact_dir.name.startswith("."):
        try:
            for p in exact_dir.rglob("*.md"):
                _consider(p)
        except OSError:
            pass

    # 2. Alias folders under vault (e.g. Calculus/ -> CAL1, Physics/ -> P1)
    try:
        for child in vault_dir.iterdir():
            if not child.is_dir() or child.name.startswith(".") or child.name == "assets":
                continue
            if child.resolve() == exact_dir.resolve() if exact_dir.exists() else False:
                continue
            if _normalize_subject(child.name).lower() == norm_subject.lower():
                for p in child.rglob("*.md"):
                    _consider(p)
    except OSError:
        pass

    # 3. Top-level *.md files matching subject in filename or YAML frontmatter
    subj_low = subject.lower()
    safe_low = safe_subject.lower()
    norm_low = norm_subject.lower()
    try:
        for p in vault_dir.glob("*.md"):
            if _is_moc_filename(p.name) or _is_sensitive_path(p, vault_dir):
                continue
            stem_low = p.stem.lower()
            matched = bool(
                (subj_low and subj_low in stem_low)
                or (safe_low and safe_low in stem_low)
                or (norm_low and norm_low in stem_low)
            )
            if not matched:
                try:
                    head = p.read_text(encoding="utf-8", errors="ignore")[:1024]
                    fm_subj, _ = _extract_frontmatter_subject(head)
                    if fm_subj and _normalize_subject(fm_subj).lower() == norm_low:
                        matched = True
                except OSError:
                    continue
            if matched:
                _consider(p)
    except OSError:
        pass

    ordered = sorted(found_paths.items(), key=lambda kv: kv[1], reverse=True)[:limit]
    notes_out = [
        {
            "name": p.stem,
            "filename": p.name,
            "path": str(p),
            "mtimeLabel": _format_mtime_label(mt),
        }
        for p, mt in ordered
    ]
    return {"ok": True, "notes": notes_out, "subject": subject}


def _extract_frontmatter_title_and_body(text: str) -> tuple[str, str]:
    normalized = text.replace("\r\n", "\n").replace("\r", "\n")
    if not normalized.startswith("---\n"):
        return "", normalized
    lines = normalized.split("\n")
    end_idx = -1
    for i in range(1, min(len(lines), 80)):
        if lines[i].strip() == "---":
            end_idx = i
            break
    if end_idx < 0:
        return "", normalized
    title = ""
    for line in lines[1:end_idx]:
        m = FRONTMATTER_TITLE_RE.match(line.strip())
        if m:
            val = m.group(1).strip()
            if len(val) >= 2 and val[0] == val[-1] and val[0] in ('"', "'"):
                val = val[1:-1].strip()
            title = val
            break
    body = "\n".join(lines[end_idx + 1 :])
    return title, body.lstrip("\n")


def cmd_read_note(path_arg: str) -> dict[str, Any]:
    raw_path = str(path_arg or "").strip()
    if not raw_path:
        return {"ok": False, "error": "Путь к файлу не указан."}
    note_path = Path(os.path.expanduser(raw_path)).resolve()
    if not note_path.exists() or not note_path.is_file():
        return {"ok": False, "error": f"Файл не найден: {note_path}"}
    if note_path.suffix.lower() != ".md":
        return {"ok": False, "error": "Можно загружать только Markdown-файлы (.md)."}
    if _is_sensitive_path(note_path, note_path.parent):
        return {"ok": False, "error": "Чтение этого файла запрещено."}
    try:
        if note_path.stat().st_size > MAX_IMPORT_BYTES:
            return {"ok": False, "error": "Файл слишком большой (максимум 1 МБ)."}
        raw_text = note_path.read_text(encoding="utf-8", errors="ignore")
    except OSError as exc:
        return {"ok": False, "error": f"Не удалось прочитать файл: {exc}"}

    fm_title, body = _extract_frontmatter_title_and_body(raw_text)
    if not fm_title:
        m_topic = FILENAME_TOPIC_RE.match(note_path.stem)
        if m_topic:
            fm_title = m_topic.group(1).strip()
    return {
        "ok": True,
        "body": body,
        "title": fm_title,
        "path": str(note_path),
        "filename": note_path.name,
    }


def cmd_export_semester_report(json_str: str) -> dict[str, Any]:
    try:
        payload = json.loads(json_str)
    except json.JSONDecodeError as exc:
        return {"ok": False, "error": f"Invalid payload JSON: {exc}"}
    if not isinstance(payload, dict):
        return {"ok": False, "error": "Payload must be a JSON object."}

    vault_raw = str(payload.get("vault_path", "")).strip()
    if not vault_raw:
        return {"ok": False, "error": "Путь к Obsidian Vault не указан."}
    content = str(payload.get("content", "")).rstrip()
    if not content:
        return {"ok": False, "error": "Содержимое отчёта пусто."}
    date_str = str(payload.get("date", "")).strip() or dt.datetime.now().strftime("%Y-%m-%d")

    try:
        vault_dir = Path(os.path.expanduser(vault_raw)).resolve()
        vault_dir.mkdir(parents=True, exist_ok=True)
    except OSError as exc:
        return {"ok": False, "error": f"Не удалось создать каталог Vault ({vault_raw}): {exc}"}

    target_file = vault_dir / "Semester Report.md"
    frontmatter = (
        "---\n"
        "type: semester_report\n"
        f"date: {date_str}\n"
        "tags: [university, gpa]\n"
        "---\n\n"
    )
    try:
        _atomic_write_text(target_file, f"{frontmatter}{content}\n")
    except OSError as exc:
        return {"ok": False, "error": f"Ошибка записи отчёта: {exc}"}

    return {"ok": True, "path": str(target_file), "filename": target_file.name}


WIKILINK_RE = re.compile(r"(?<!!)\[\[([^\]|#]+)(?:[#|][^\]]*)?\]\]")
INLINE_TAG_RE = re.compile(r"(?<![\w&/])#([A-Za-zА-Яа-яЁё][A-Za-z0-9А-Яа-яЁё_/-]{1,32})")
FRONTMATTER_DATE_RE = re.compile(r"^date\s*:\s*(.+?)\s*$", re.IGNORECASE)
FRONTMATTER_TAGS_RE = re.compile(r"^tags\s*:\s*(.+?)\s*$", re.IGNORECASE)
GENERIC_GRAPH_TAGS = {"lecture", "university", "moc", "gpa", "semester_report", "note", "notes"}
OPEN_TASK_LINE_RE = re.compile(r"^\s*[-*+]\s*\[\s*\]\s+\S")


def _extract_frontmatter_meta(text: str) -> tuple[dict[str, Any], str]:
    normalized = text.replace("\r\n", "\n").replace("\r", "\n")
    meta: dict[str, Any] = {"subject": None, "date": "", "tags": []}
    if not normalized.startswith("---\n"):
        return meta, normalized
    lines = normalized.split("\n")
    end_idx = -1
    for i in range(1, min(len(lines), 80)):
        if lines[i].strip() == "---":
            end_idx = i
            break
    if end_idx < 0:
        return meta, normalized

    in_tags_list = False
    for line in lines[1:end_idx]:
        st = line.strip()
        if in_tags_list:
            if st.startswith("- "):
                t_val = st[2:].strip().strip('"\'').lstrip("#").lower()
                if t_val:
                    meta["tags"].append(t_val)
                continue
            in_tags_list = False

        ms = FRONTMATTER_SUBJ_RE.match(st)
        if ms:
            val = ms.group(1).strip()
            if len(val) >= 2 and val[0] == val[-1] and val[0] in ('"', "'"):
                val = val[1:-1].strip()
            if val:
                meta["subject"] = val
            continue
        md = FRONTMATTER_DATE_RE.match(st)
        if md:
            meta["date"] = md.group(1).strip().strip('"\'')
            continue
        mt = FRONTMATTER_TAGS_RE.match(st)
        if mt:
            raw_tags = mt.group(1).strip()
            if not raw_tags:
                in_tags_list = True
                continue
            raw_tags = raw_tags.strip("[]")
            for part in raw_tags.split(","):
                t_val = part.strip().strip('"\'').lstrip("#").lower()
                if t_val:
                    meta["tags"].append(t_val)
    body = "\n".join(lines[end_idx + 1 :])
    return meta, body


def cmd_scan_graph(vault_arg: str, state_path_arg: str | None) -> dict[str, Any]:
    st_res = cmd_load_state(state_path_arg)
    state = st_res.get("state") if st_res.get("ok") else default_state()
    if not isinstance(state, dict):
        state = default_state()

    sched = state.get("schedule") if isinstance(state.get("schedule"), list) else []
    drafts = state.get("draftsBySubject") if isinstance(state.get("draftsBySubject"), dict) else {}
    hw_list = state.get("homeworkList") if isinstance(state.get("homeworkList"), list) else []
    fc_stats = state.get("flashcardStats") if isinstance(state.get("flashcardStats"), dict) else {}
    grades_data = state.get("gradesData") if isinstance(state.get("gradesData"), dict) else {}
    grades_subjects = grades_data.get("subjects") if isinstance(grades_data.get("subjects"), dict) else {}

    subject_order: list[str] = []
    subject_color: dict[str, int] = {}

    def _register_subject(name: str) -> str:
        norm = _normalize_subject(name)
        if norm not in subject_color:
            subject_color[norm] = len(subject_order)
            subject_order.append(norm)
        return norm

    for entry in sched:
        if isinstance(entry, dict) and entry.get("subject"):
            _register_subject(str(entry["subject"]))

    open_hw_by_subj: dict[str, list[dict[str, Any]]] = {}
    for hw in hw_list:
        if isinstance(hw, dict) and not bool(hw.get("done", False)):
            txt = str(hw.get("text", "")).strip()
            if not txt:
                continue
            s_name = _register_subject(str(hw.get("subject") or "Заметки"))
            open_hw_by_subj.setdefault(s_name, []).append(hw)

    note_records: list[dict[str, Any]] = []
    scanned_files = 0
    vault_dir_resolved: Path | None = None
    vault_raw = str(vault_arg or "").strip()
    if vault_raw:
        vault_dir = Path(os.path.expanduser(vault_raw)).resolve()
        if vault_dir.is_dir():
            vault_dir_resolved = vault_dir
            try:
                candidates = sorted(
                    vault_dir.rglob("*.md"),
                    key=lambda p: str(p.relative_to(vault_dir)).lower(),
                )
            except OSError as exc:
                return {"ok": False, "error": f"Не удалось просканировать Vault: {exc}"}

            for md_path in candidates:
                if scanned_files >= 200:
                    break
                if _is_sensitive_path(md_path, vault_dir) or _is_moc_filename(md_path.name):
                    continue
                try:
                    stat = md_path.stat()
                    if not md_path.is_file() or stat.st_size > MAX_SCAN_BYTES:
                        continue
                    text = md_path.read_text(encoding="utf-8", errors="ignore")
                except OSError:
                    continue
                scanned_files += 1
                meta, body = _extract_frontmatter_meta(text)
                subj = _register_subject(_infer_file_subject(md_path, vault_dir, meta.get("subject")))

                date_str = str(meta.get("date") or "").strip()
                if not date_str:
                    m_d = re.match(r"^(\d{4}-\d{2}-\d{2})", md_path.stem)
                    date_str = m_d.group(1) if m_d else dt.datetime.fromtimestamp(stat.st_mtime).strftime("%Y-%m-%d")

                tags_set: set[str] = set()
                for t in meta.get("tags", []):
                    if t and t not in GENERIC_GRAPH_TAGS and t != _slugify_tag(subj):
                        tags_set.add(t)
                links_set: set[str] = set()
                has_open_hw = False
                in_fence = False
                for line in body.split("\n"):
                    st_l = line.strip()
                    if CODE_FENCE_RE.match(st_l):
                        in_fence = not in_fence
                        continue
                    if in_fence:
                        continue
                    if OPEN_TASK_LINE_RE.match(line):
                        has_open_hw = True
                    for wl in WIKILINK_RE.findall(line):
                        wl_clean = wl.strip()
                        if wl_clean:
                            links_set.add(wl_clean)
                    if not st_l.startswith("#"):
                        for tg in INLINE_TAG_RE.findall(line):
                            tg_low = tg.lower().strip("-_/")
                            if tg_low and tg_low not in GENERIC_GRAPH_TAGS and tg_low != _slugify_tag(subj):
                                tags_set.add(tg_low)

                parsed_cards = _parse_markdown_flashcards(text, subj, md_path.name)
                card_count = 0
                known_count = 0
                seen_fc: set[str] = set()
                for fc in parsed_cards:
                    cleaned = _clean_scanned_front_no_russian(fc["front"], fc["back"])
                    if cleaned is None:
                        continue
                    f_front = cleaned[0]
                    fc_key = f"{subj.lower()}||{f_front.lower()}"
                    if fc_key in seen_fc:
                        continue
                    seen_fc.add(fc_key)
                    digest = hashlib.sha1(fc_key.encode("utf-8")).hexdigest()[:12]
                    card_count += 1
                    if fc_stats.get(f"fc_{digest}") == "known":
                        known_count += 1
                mastery = (known_count / card_count) if card_count > 0 else -1.0

                short_label = re.sub(r"^\d{4}-\d{2}-\d{2}\s*[—–-]\s*", "", md_path.stem).strip() or md_path.stem
                nid = "note:" + hashlib.sha1(str(md_path.resolve()).encode("utf-8")).hexdigest()[:10]
                note_records.append({
                    "id": nid,
                    "type": "note",
                    "subject": subj,
                    "colorIdx": subject_color[subj],
                    "label": short_label,
                    "stem": md_path.stem,
                    "path": str(md_path.resolve()),
                    "date": date_str,
                    "tags": sorted(tags_set)[:8],
                    "links": sorted(links_set),
                    "mastery": round(mastery, 3) if mastery >= 0 else -1.0,
                    "cardCount": card_count,
                    "knownCount": known_count,
                    "hasOpenHw": has_open_hw,
                    "isDraft": False,
                })

    # Include non-empty unsaved drafts as note nodes
    for subj_raw, d_entry in drafts.items():
        if not isinstance(subj_raw, str) or not isinstance(d_entry, dict):
            continue
        txt = str(d_entry.get("text", "")).strip()
        if not txt:
            continue
        subj = _register_subject(subj_raw)
        topic = str(d_entry.get("topic", "")).strip()
        lbl = f"{topic} (черновик)" if topic else f"{subj} (черновик)"
        nid = "draft:" + hashlib.sha1(subj.lower().encode("utf-8")).hexdigest()[:8]
        note_records.append({
            "id": nid,
            "type": "note",
            "subject": subj,
            "colorIdx": subject_color[subj],
            "label": lbl,
            "stem": lbl,
            "path": "",
            "date": dt.datetime.now().strftime("%Y-%m-%d"),
            "tags": [],
            "links": sorted({wl.strip() for wl in WIKILINK_RE.findall(txt) if wl.strip()}),
            "mastery": -1.0,
            "cardCount": 0,
            "knownCount": 0,
            "hasOpenHw": bool(OPEN_TASK_LINE_RE.search(txt)),
            "isDraft": True,
        })

    # Compute per-subject progress (grades first, else flashcard mastery)
    subj_progress: dict[str, float] = {}
    for s_name in subject_order:
        prog = 0.0
        g_subj = grades_subjects.get(s_name)
        if isinstance(g_subj, dict):
            cats = g_subj.get("categories") if isinstance(g_subj.get("categories"), list) else []
            gw = 0.0
            earned = 0.0
            for cat in cats:
                if not isinstance(cat, dict):
                    continue
                w = max(0.0, float(cat.get("weight", 0) or 0))
                items = cat.get("items") if isinstance(cat.get("items"), list) else []
                pcts = []
                for it in items:
                    if not isinstance(it, dict):
                        continue
                    is_g = (it.get("status") == "graded") if cat.get("isLab") else bool(it.get("graded"))
                    mx = float(it.get("maxScore", 100) or 100)
                    if is_g and mx > 0:
                        pcts.append(max(0.0, min(1.0, float(it.get("score", 0) or 0) / mx)))
                if pcts and w > 0:
                    gw += w
                    earned += (sum(pcts) / len(pcts)) * w
            if gw > 0:
                prog = earned / gw
        if prog <= 0.0:
            s_notes = [nr for nr in note_records if nr["subject"] == s_name and nr["cardCount"] > 0]
            tot_c = sum(nr["cardCount"] for nr in s_notes)
            tot_k = sum(nr["knownCount"] for nr in s_notes)
            if tot_c > 0:
                prog = tot_k / tot_c
        subj_progress[s_name] = round(prog, 3)

    avg_prog = (sum(subj_progress.values()) / len(subj_progress)) if subj_progress else 0.0
    nodes: list[dict[str, Any]] = [{
        "id": "root",
        "type": "root",
        "label": "Семестр",
        "subject": "",
        "colorIdx": 0,
        "progress": round(avg_prog, 3),
    }]
    edges: list[dict[str, str]] = []
    seen_edges: set[tuple[str, str, str]] = set()

    def _add_edge(src: str, dst: str, kind: str) -> None:
        if not src or not dst or src == dst:
            return
        key = (src, dst, kind)
        if key in seen_edges:
            return
        seen_edges.add(key)
        edges.append({"source": src, "target": dst, "kind": kind})

    def _find_subject_index_path(s_name: str) -> str:
        if vault_dir_resolved is None:
            return ""
        safe_s = sanitize_filename(s_name)
        cands = [
            vault_dir_resolved / safe_s / "Index.md",
            vault_dir_resolved / f"{safe_s} — Index.md",
            vault_dir_resolved / f"{safe_s} - Index.md",
        ]
        for cand in cands:
            if cand.is_file():
                return str(cand.resolve())
        try:
            norm_s = _normalize_subject(s_name).lower()
            for child in vault_dir_resolved.iterdir():
                if not child.is_dir() or child.name.startswith(".") or child.name == "assets":
                    continue
                if _normalize_subject(child.name).lower() == norm_s:
                    idx_f = child / "Index.md"
                    if idx_f.is_file():
                        return str(idx_f.resolve())
        except OSError:
            return ""
        return ""

    subject_meta: list[dict[str, Any]] = []
    for s_name in subject_order:
        sid = f"subj:{s_name}"
        c_idx = subject_color[s_name]
        s_prog = subj_progress.get(s_name, 0.0)
        nodes.append({
            "id": sid,
            "type": "subject",
            "label": s_name,
            "subject": s_name,
            "colorIdx": c_idx,
            "progress": s_prog,
            "indexPath": _find_subject_index_path(s_name),
            "noteCount": sum(1 for nr in note_records if nr["subject"] == s_name),
        })
        _add_edge("root", sid, "hierarchy")
        subject_meta.append({"name": s_name, "colorIdx": c_idx, "progress": s_prog})

    # Add note nodes + hierarchy edges
    latest_note_by_subj: dict[str, str] = {}
    latest_note_path_by_subj: dict[str, str] = {}
    note_by_lookup: dict[str, str] = {}
    note_records.sort(key=lambda r: (r["date"], r["label"].lower()))
    for nr in note_records:
        nodes.append(nr)
        _add_edge(f"subj:{nr['subject']}", nr["id"], "hierarchy")
        latest_note_by_subj[nr["subject"]] = nr["id"]
        if nr.get("path"):
            latest_note_path_by_subj[nr["subject"]] = str(nr["path"])
        note_by_lookup[nr["stem"].lower()] = nr["id"]
        note_by_lookup[nr["label"].lower()] = nr["id"]

    # Wikilink edges
    for nr in note_records:
        for wl in nr["links"]:
            tgt = note_by_lookup.get(wl.lower())
            if tgt and tgt != nr["id"]:
                _add_edge(nr["id"], tgt, "wikilink")

    # Shared tags (>= 2 notes OR >= 2 subjects), capped at 18
    tag_notes: dict[str, list[dict[str, Any]]] = {}
    for nr in note_records:
        for tg in nr["tags"]:
            tag_notes.setdefault(tg, []).append(nr)
    shared_tags = [
        (tg, lst)
        for tg, lst in tag_notes.items()
        if len(lst) >= 2 or len({n["subject"] for n in lst}) >= 2
    ]
    shared_tags.sort(key=lambda kv: (-len({n["subject"] for n in kv[1]}), -len(kv[1]), kv[0]))
    for tg, lst in shared_tags[:18]:
        tid = f"tag:{tg}"
        nodes.append({
            "id": tid,
            "type": "tag",
            "label": f"#{tg}",
            "subject": "",
            "colorIdx": -1,
            "count": len(lst),
            "crossSubject": len({n["subject"] for n in lst}) >= 2,
        })
        for nr in lst:
            _add_edge(nr["id"], tid, "shared_tag")

    # Labs & open homework nodes (capped at 40 total)
    extra_count = 0
    for s_name in subject_order:
        if extra_count >= 40:
            break
        anchor = latest_note_by_subj.get(s_name, f"subj:{s_name}")
        g_subj = grades_subjects.get(s_name)
        if isinstance(g_subj, dict):
            cats = g_subj.get("categories") if isinstance(g_subj.get("categories"), list) else []
            for cat in cats:
                if not isinstance(cat, dict) or not cat.get("isLab"):
                    continue
                items = cat.get("items") if isinstance(cat.get("items"), list) else []
                for it in items:
                    if extra_count >= 40:
                        break
                    if not isinstance(it, dict):
                        continue
                    lid = f"lab:{s_name}:{it.get('id', extra_count)}"
                    l_status = str(it.get("status") or ("graded" if it.get("graded") else "not_started"))
                    nodes.append({
                        "id": lid,
                        "type": "lab",
                        "subject": s_name,
                        "colorIdx": subject_color[s_name],
                        "label": str(it.get("title") or "Lab"),
                        "status": l_status,
                        "due": str(it.get("due") or ""),
                        "sourcePath": latest_note_path_by_subj.get(s_name, ""),
                        "mastery": 1.0 if l_status == "graded" else 0.0,
                    })
                    _add_edge(anchor, lid, "hierarchy")
                    extra_count += 1
        for hw in open_hw_by_subj.get(s_name, []):
            if extra_count >= 40:
                break
            hid = f"hw:{hw.get('id', extra_count)}"
            hw_txt = str(hw.get("text") or "Task")
            if len(hw_txt) > 36:
                hw_txt = hw_txt[:33] + "…"
            nodes.append({
                "id": hid,
                "type": "hw",
                "subject": s_name,
                "colorIdx": subject_color[s_name],
                "label": hw_txt,
                "date": str(hw.get("date") or ""),
                "sourcePath": latest_note_path_by_subj.get(s_name, ""),
                "mastery": 0.0,
            })
            _add_edge(anchor, hid, "hierarchy")
            extra_count += 1

    return {
        "ok": True,
        "nodes": nodes,
        "edges": edges,
        "subjects": subject_meta,
        "scannedFiles": scanned_files,
    }


def main(argv: list[str]) -> dict[str, Any]:
    if not argv:
        return {
            "ok": False,
            "error": (
                "Usage: --load-state [path] | --save-state <json> [path] | --push-obsidian <json> | "
                "--scan-flashcards <vault_path> [drafts_json] | --import-flashcards <subject> <mode> <payload> | "
                "--paste-clipboard-image <subject> <vault_path> | --list-recent-notes <subject> <vault_path> [limit] [group] | "
                "--read-note <abs_path>"
            ),
        }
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
    if cmd == "--scan-flashcards":
        if len(argv) < 2:
            return {"ok": False, "error": "Missing vault_path argument for --scan-flashcards"}
        return cmd_scan_flashcards(argv[1], argv[2] if len(argv) >= 3 else None)
    if cmd == "--import-flashcards":
        if len(argv) < 4:
            return {"ok": False, "error": "Usage: --import-flashcards <subject> <file|text> <payload>"}
        return cmd_import_flashcards(argv[1], argv[2], argv[3])
    if cmd == "--paste-clipboard-image":
        if len(argv) < 3:
            return {"ok": False, "error": "Usage: --paste-clipboard-image <subject> <vault_path>"}
        return cmd_paste_clipboard_image(argv[1], argv[2])
    if cmd == "--list-recent-notes":
        if len(argv) < 3:
            return {"ok": False, "error": "Usage: --list-recent-notes <subject> <vault_path> [limit] [group]"}
        return cmd_list_recent_notes(
            argv[1],
            argv[2],
            argv[3] if len(argv) >= 4 else None,
            argv[4] if len(argv) >= 5 else None,
        )
    if cmd == "--read-note":
        if len(argv) < 2:
            return {"ok": False, "error": "Missing abs_path argument for --read-note"}
        return cmd_read_note(argv[1])
    if cmd == "--export-semester-report":
        if len(argv) < 2:
            return {"ok": False, "error": "Missing JSON argument for --export-semester-report"}
        return cmd_export_semester_report(argv[1])
    if cmd == "--scan-graph":
        if len(argv) < 2:
            return {"ok": False, "error": "Missing vault_path argument for --scan-graph"}
        return cmd_scan_graph(argv[1], argv[2] if len(argv) >= 3 else None)
    return {"ok": False, "error": f"Unknown command: {cmd}"}


if __name__ == "__main__":
    try:
        result = main(sys.argv[1:])
    except Exception as exc:
        result = {"ok": False, "error": f"Unexpected backend error: {exc}"}
    sys.stdout.write(json.dumps(result, ensure_ascii=False) + "\n")
