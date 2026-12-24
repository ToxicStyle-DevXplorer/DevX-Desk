#!/usr/bin/env python3
"""
DevX Studio Suite — Safe Async Peek & Quick-Extract Helper.
- --peek <path>         : Returns compact JSON metadata for FileManager Interactive Preview
- --extract-safe <path> : Path-traversal-safe archive extraction into adjacent folder
"""
import csv
import json
import os
import shutil
import sqlite3
import subprocess
import sys
import tarfile
import urllib.parse
import zipfile

from archive_safety import (
    extract_archive_safe,
    is_archive_name,
    strip_archive_stem,
    unique_dest_dir,
)


def fmt_size(n: int) -> str:
    n = max(0, int(n))
    for unit in ("B", "KB", "MB", "GB"):
        if n < 1024 or unit == "GB":
            return f"{n} {unit}" if unit == "B" else f"{n:.1f} {unit}"
        n /= 1024.0
    return f"{n:.1f} GB"


def is_archive(low: str) -> bool:
    return is_archive_name(low)


def peek_sqlite(path: str) -> dict:
    uri = "file:" + urllib.parse.quote(path, safe="/") + "?mode=ro"
    conn = sqlite3.connect(uri, uri=True, timeout=1.0)
    try:
        cur = conn.cursor()
        rows = cur.execute(
            "SELECT name, type FROM sqlite_master "
            "WHERE type IN ('table', 'view') AND name NOT LIKE 'sqlite_%' "
            "ORDER BY type, name LIMIT 16"
        ).fetchall()
        total_tables = len(rows)
        lines = []
        total_rows = 0
        for name, kind in rows[:8]:
            qname = '"' + name.replace('"', '""') + '"'
            try:
                cnt = cur.execute(f"SELECT COUNT(*) FROM {qname}").fetchone()[0]
                total_rows += int(cnt)
                tag = "VIEW" if kind == "view" else "TBL"
                lines.append(f"[{tag}] {name}  —  {cnt:,} строк")
            except Exception:
                lines.append(f"[{kind.upper()}] {name}")
        if total_tables > 8:
            lines.append(f"… ещё {total_tables - 8} объектов")
        if not lines:
            lines.append("База пуста (таблиц нет)")
        return {
            "ok": True,
            "studioId": "DataGrid",
            "peerId": "SchemaEditor",
            "title": "SQLite Database",
            "badge": f"SQLITE · {total_tables} TBL",
            "stats": [
                {"k": "Таблиц", "v": str(total_tables)},
                {"k": "Строк", "v": f"{total_rows:,}"},
                {"k": "Размер", "v": fmt_size(os.path.getsize(path))},
            ],
            "lines": lines,
            "hint": "Клик — открыть в DataGrid / SchemaEditor",
        }
    finally:
        conn.close()


def peek_csv(path: str, delim: str) -> dict:
    with open(path, "r", encoding="utf-8", errors="replace") as f:
        sample = f.read(131072)
    rows = list(csv.reader(sample.splitlines(), delimiter=delim))
    cols = len(rows[0]) if rows else 0
    headers = rows[0][:6] if rows else []
    data_rows = max(0, len(rows) - 1)
    truncated = os.path.getsize(path) > 131072
    lines = []
    if headers:
        lines.append("Колонки: " + ", ".join(h[:18] for h in headers) + (" …" if cols > 6 else ""))
    for r in rows[1:6]:
        preview = " | ".join(cell[:16] for cell in r[:4])
        if preview:
            lines.append(preview)
    return {
        "ok": True,
        "studioId": "DataGrid",
        "peerId": "CodeEditor",
        "title": "TSV Table" if delim == "\t" else "CSV Table",
        "badge": f"{'TSV' if delim == chr(9) else 'CSV'} · {cols} COLS",
        "stats": [
            {"k": "Колонок", "v": str(cols)},
            {"k": "Строк", "v": f"{data_rows}+" if truncated else str(data_rows)},
            {"k": "Размер", "v": fmt_size(os.path.getsize(path))},
        ],
        "lines": lines or ["Пустая таблица"],
        "hint": "Клик — открыть таблицу в DataGrid",
    }


def peek_archive(path: str) -> dict:
    low = os.path.basename(path).lower()
    comp_size = os.path.getsize(path)
    entries = []
    uncomp_size = 0
    total_count = 0

    if low.endswith(".zip"):
        with zipfile.ZipFile(path, "r") as zf:
            infos = zf.infolist()
            total_count = len(infos)
            uncomp_size = sum(i.file_size for i in infos)
            entries = [i.filename for i in infos[:8]]
    elif any(low.endswith(e) for e in (".tar", ".tar.gz", ".tgz", ".tar.bz2", ".tbz2", ".tar.xz", ".txz")):
        with tarfile.open(path, "r:*") as tf:
            members = tf.getmembers()
            total_count = len(members)
            uncomp_size = sum(m.size for m in members)
            entries = [m.name + ("/" if m.isdir() else "") for m in members[:8]]
    elif low.endswith(".tar.zst") or low.endswith(".tzst"):
        res = subprocess.run(["tar", "--force-local", "--zstd", "-tf", path], capture_output=True, text=True, timeout=2.5)
        if res.returncode == 0:
            all_lines = [ln for ln in res.stdout.splitlines() if ln.strip()]
            total_count = len(all_lines)
            entries = all_lines[:8]
    elif low.endswith(".7z") or low.endswith(".rar"):
        if shutil.which("7z"):
            res = subprocess.run(["7z", "l", "-slt", "-p-", "--", path], capture_output=True, text=True, timeout=2.5)
            if res.returncode == 0:
                cur_path = ""
                for ln in res.stdout.splitlines():
                    if ln.startswith("Path = "):
                        cur_path = ln[7:].strip()
                        if cur_path != path:
                            total_count += 1
                            if len(entries) < 8:
                                entries.append(cur_path)
                    elif ln.startswith("Size = "):
                        try:
                            uncomp_size += int(ln[7:].strip())
                        except Exception:
                            pass
        elif low.endswith(".rar") and shutil.which("unrar"):
            res = subprocess.run(["unrar", "lb", "-p-", "--", path], capture_output=True, text=True, timeout=2.5)
            if res.returncode == 0:
                all_lines = [ln for ln in res.stdout.splitlines() if ln.strip()]
                total_count = len(all_lines)
                entries = all_lines[:8]

    ratio_str = "—"
    if uncomp_size > 0 and comp_size > 0:
        pct = max(0, round((1.0 - comp_size / uncomp_size) * 100))
        ratio_str = f"{pct}%"

    lines = entries[:7]
    if total_count > 7:
        lines.append(f"… ещё {total_count - 7} элементов")
    if not lines:
        lines = ["Архив пуст или требует пароль"]

    return {
        "ok": True,
        "studioId": "ArchiveStudio",
        "peerId": "",
        "title": "Archive Package",
        "badge": f"ARCHIVE · {total_count} ITEMS",
        "stats": [
            {"k": "Файлов", "v": str(total_count)},
            {"k": "Сжатый", "v": fmt_size(comp_size)},
            {"k": "Сжатие", "v": ratio_str},
        ],
        "lines": lines,
        "hint": "Клик — открыть дерево в ArchiveStudio",
    }


def peek_logic(path: str) -> dict:
    with open(path, "r", encoding="utf-8", errors="replace") as f:
        data = json.load(f)
    nodes = data.get("nodes", data.get("gates", []))
    wires = data.get("wires", data.get("connections", []))
    inputs = sum(1 for n in nodes if isinstance(n, dict) and str(n.get("type", "")).upper() in ("IN", "INPUT", "CLOCK"))
    outputs = sum(1 for n in nodes if isinstance(n, dict) and str(n.get("type", "")).upper() in ("OUT", "OUTPUT", "LED"))
    gate_names = [f"{n.get('type', '?')} ({n.get('label', n.get('id', ''))})" for n in nodes[:6] if isinstance(n, dict)]
    return {
        "ok": True,
        "studioId": "LogicEditor",
        "peerId": "CodeEditor",
        "title": "Digital Logic Circuit",
        "badge": f"LOGIC · {len(nodes)} NODES",
        "stats": [
            {"k": "Узлов", "v": str(len(nodes))},
            {"k": "Проводов", "v": str(len(wires))},
            {"k": "Вх / Вых", "v": f"{inputs} / {outputs}"},
        ],
        "lines": gate_names or ["Пустая схема"],
        "hint": "Клик — симулировать в LogicEditor",
    }


def peek_diagram(path: str) -> dict:
    low = os.path.basename(path).lower()
    engine = "Mermaid" if (low.endswith(".mmd") or low.endswith(".mermaid")) else ("PlantUML" if low.endswith((".puml", ".plantuml")) else "Graphviz")
    with open(path, "r", encoding="utf-8", errors="replace") as f:
        raw_lines = [ln.rstrip() for ln in f.read(65536).splitlines()]
    non_empty = [ln for ln in raw_lines if ln.strip()]
    return {
        "ok": True,
        "studioId": "DiagramEditor",
        "peerId": "CodeEditor",
        "title": f"{engine} Diagram",
        "badge": f"{engine.upper()} · {len(raw_lines)} LN",
        "stats": [
            {"k": "Движок", "v": engine},
            {"k": "Строк", "v": str(len(raw_lines))},
            {"k": "Размер", "v": fmt_size(os.path.getsize(path))},
        ],
        "lines": non_empty[:7] or ["Пустая диаграмма"],
        "hint": "Клик — открыть live-рендер в DiagramEditor",
    }


def peek_formula(path: str) -> dict:
    low = os.path.basename(path).lower()
    engine = "Typst" if low.endswith(".typ") else ("Math JSON" if low.endswith(".math.json") else "LaTeX")
    with open(path, "r", encoding="utf-8", errors="replace") as f:
        raw_lines = [ln.rstrip() for ln in f.read(16384).splitlines()]
    non_empty = [ln for ln in raw_lines if ln.strip()]
    return {
        "ok": True,
        "studioId": "FormulaEditor",
        "peerId": "CodeEditor",
        "title": f"{engine} Formula",
        "badge": f"MATH · {engine.upper()}",
        "stats": [
            {"k": "Синтаксис", "v": engine},
            {"k": "Строк", "v": str(len(raw_lines))},
            {"k": "Размер", "v": fmt_size(os.path.getsize(path))},
        ],
        "lines": non_empty[:6] or ["Пустая формула"],
        "hint": "Клик — открыть в FormulaEditor",
    }


def peek_widget(path: str) -> dict:
    with open(path, "r", encoding="utf-8", errors="replace") as f:
        data = json.load(f)
    name = data.get("name", os.path.basename(path))
    elems = data.get("elements", [])
    w = data.get("width", 260)
    h = data.get("height", 140)
    lines = [f"Элемент: {e.get('type', '?')} · {e.get('text', e.get('id', ''))}" for e in elems[:6] if isinstance(e, dict)]
    return {
        "ok": True,
        "studioId": "WidgetEditor",
        "peerId": "CodeEditor",
        "title": f"Widget: {name}",
        "badge": f"WIDGET · {w}×{h}",
        "stats": [
            {"k": "Размер", "v": f"{w}×{h}"},
            {"k": "Слоёв", "v": str(len(elems))},
            {"k": "Сетка", "v": f"{data.get('grid', 8)}px"},
        ],
        "lines": lines or ["Пустой холст виджета"],
        "hint": "Клик — открыть в WidgetEditor",
    }


def peek_json_tabular(path: str) -> dict:
    if os.path.getsize(path) > 2 * 1024 * 1024:
        return {"ok": False}
    with open(path, "r", encoding="utf-8", errors="replace") as f:
        data = json.load(f)
    if not (isinstance(data, list) and len(data) > 0 and all(isinstance(x, dict) for x in data[:20])):
        return {"ok": False}
    keys = list(data[0].keys())
    lines = ["Поля: " + ", ".join(str(k)[:16] for k in keys[:6]) + (" …" if len(keys) > 6 else "")]
    for row in data[:5]:
        lines.append(" | ".join(str(row.get(k, ""))[:14] for k in keys[:4]))
    return {
        "ok": True,
        "studioId": "DataGrid",
        "peerId": "CodeEditor",
        "title": "Tabular JSON Array",
        "badge": f"JSON · {len(data)} ROWS",
        "stats": [
            {"k": "Записей", "v": str(len(data))},
            {"k": "Полей", "v": str(len(keys))},
            {"k": "Размер", "v": fmt_size(os.path.getsize(path))},
        ],
        "lines": lines,
        "hint": "Клик — открыть таблицу в DataGrid",
    }


def do_peek(path: str) -> None:
    if not path or not os.path.isfile(path):
        print(json.dumps({"ok": False}))
        return
    low = os.path.basename(path).lower()
    try:
        if low.endswith((".db", ".sqlite", ".sqlite3")):
            out = peek_sqlite(path)
        elif low.endswith(".csv"):
            out = peek_csv(path, ",")
        elif low.endswith(".tsv"):
            out = peek_csv(path, "\t")
        elif is_archive(low):
            out = peek_archive(path)
        elif low.endswith(".logic.json"):
            out = peek_logic(path)
        elif low.endswith((".mmd", ".mermaid", ".puml", ".plantuml", ".dot", ".gv")):
            out = peek_diagram(path)
        elif low.endswith((".math.json", ".tex", ".typ")):
            out = peek_formula(path)
        elif low.endswith(".widget.json"):
            out = peek_widget(path)
        elif low.endswith(".json"):
            out = peek_json_tabular(path)
        else:
            out = {"ok": False}
        print(json.dumps(out, ensure_ascii=False))
    except Exception as exc:
        print(json.dumps({"ok": False, "error": str(exc)}, ensure_ascii=False))


def do_extract_safe(archive_path: str) -> None:
    if not archive_path or not os.path.isfile(archive_path):
        print("ERR: Архив не найден")
        return
    parent_dir = os.path.dirname(os.path.abspath(archive_path))
    base = os.path.basename(archive_path)
    stem = strip_archive_stem(base)
    dest = unique_dest_dir(parent_dir, stem)
    res = extract_archive_safe(archive_path, dest, selected=None, password=None, create_dest=True)
    if res.get("ok"):
        print(f"OK: Извлечено в {os.path.basename(dest)}/")
    else:
        print(f"ERR: {res.get('error', 'Ошибка распаковки')}")


if __name__ == "__main__":
    if len(sys.argv) >= 3 and sys.argv[1] == "--peek":
        do_peek(sys.argv[2])
    elif len(sys.argv) >= 3 and sys.argv[1] == "--extract-safe":
        do_extract_safe(sys.argv[2])
    else:
        print(json.dumps({"ok": False, "error": "usage"}))
