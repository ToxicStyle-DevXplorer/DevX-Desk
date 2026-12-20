#!/usr/bin/env python3
"""
DevX Studio Suite — DataGrid & SchemaEditor Backend (Python stdlib only).
Supports:
  - SQLite (.db/.sqlite/.sqlite3): inspect, 200-row paginated queries, SQL console,
    transactional parameterized edits (Commit/Rollback), visual schema read/diff/migrate
    with automatic backups (~/.cache/devx-studio/db-backups/) and PRAGMA integrity_check.
  - CSV / TSV / Tabular JSON: fast paginated read (200 rows/page), sort, column filter,
    global search, atomic save on inline edits, and export (CSV/TSV/JSON).
"""
import csv
import datetime
import json
import os
import re
import shutil
import sqlite3
import sys
import tempfile
import time
import urllib.parse


BACKUP_DIR = os.path.expanduser("~/.cache/devx-studio/db-backups")


def qident(name: str) -> str:
    return '"' + str(name).replace('"', '""') + '"'


def detect_kind(path: str) -> str:
    low = os.path.basename(path or "").lower()
    if low.endswith((".db", ".sqlite", ".sqlite3")):
        return "sqlite"
    if low.endswith(".tsv"):
        return "tsv"
    if low.endswith(".csv"):
        return "csv"
    if low.endswith(".json"):
        return "json"
    return "unknown"


def open_sqlite_ro(path: str) -> sqlite3.Connection:
    uri = "file:" + urllib.parse.quote(os.path.abspath(path), safe="/") + "?mode=ro"
    return sqlite3.connect(uri, uri=True, timeout=5.0)


def open_sqlite_rw(path: str) -> sqlite3.Connection:
    return sqlite3.connect(os.path.abspath(path), timeout=10.0)


def format_cell(val):
    if val is None:
        return {"v": "NULL", "isNull": True, "isBlob": False, "blobLen": 0}
    if isinstance(val, (bytes, bytearray, memoryview)):
        b = bytes(val)
        return {"v": f"<BLOB {len(b)} bytes>", "isNull": False, "isBlob": True, "blobLen": len(b)}
    return {"v": str(val), "isNull": False, "isBlob": False, "blobLen": 0}


def atomic_write_text(path: str, content: str) -> None:
    abs_p = os.path.abspath(path)
    parent = os.path.dirname(abs_p) or "."
    os.makedirs(parent, exist_ok=True)
    fd, tmp = tempfile.mkstemp(dir=parent, prefix=".devx_data_")
    try:
        with os.fdopen(fd, "w", encoding="utf-8", newline="") as f:
            f.write(content)
        os.replace(tmp, abs_p)
    except Exception:
        try:
            os.unlink(tmp)
        except OSError:
            pass
        raise


def load_flat_table(path: str, kind: str) -> tuple[list[str], list[list]]:
    if kind in ("csv", "tsv"):
        delim = "\t" if kind == "tsv" else ","
        with open(path, "r", encoding="utf-8", errors="replace", newline="") as f:
            reader = list(csv.reader(f, delimiter=delim))
        if not reader:
            return [], []
        headers = [h if h != "" else f"col_{i + 1}" for i, h in enumerate(reader[0])]
        col_n = len(headers)
        rows = []
        for raw in reader[1:]:
            row = list(raw[:col_n])
            if len(row) < col_n:
                row.extend([""] * (col_n - len(row)))
            rows.append(row)
        return headers, rows

    if kind == "json":
        with open(path, "r", encoding="utf-8", errors="replace") as f:
            data = json.load(f)
        if not isinstance(data, list):
            raise ValueError("JSON должен быть массивом объектов для табличного вида")
        headers = []
        seen = set()
        for item in data:
            if isinstance(item, dict):
                for k in item.keys():
                    ks = str(k)
                    if ks not in seen:
                        seen.add(ks)
                        headers.append(ks)
        rows = []
        for item in data:
            if isinstance(item, dict):
                row = []
                for h in headers:
                    v = item.get(h, None)
                    if isinstance(v, (dict, list)):
                        row.append(json.dumps(v, ensure_ascii=False))
                    else:
                        row.append(v)
                rows.append(row)
        return headers, rows

    raise ValueError(f"Неподдерживаемый формат файла: {kind}")


def write_flat_table(path: str, kind: str, headers: list[str], rows: list[list]) -> None:
    if kind in ("csv", "tsv"):
        delim = "\t" if kind == "tsv" else ","
        import io
        buf = io.StringIO()
        w = csv.writer(buf, delimiter=delim, lineterminator="\n")
        w.writerow(headers)
        for r in rows:
            w.writerow(["" if v is None else str(v) for v in r])
        atomic_write_text(path, buf.getvalue())
    elif kind == "json":
        out = []
        for r in rows:
            obj = {}
            for i, h in enumerate(headers):
                v = r[i] if i < len(r) else None
                obj[h] = v
            out.append(obj)
        atomic_write_text(path, json.dumps(out, ensure_ascii=False, indent=2) + "\n")
    else:
        raise ValueError(f"Неподдерживаемый формат сохранения: {kind}")


# =========================================================================
# DATAGRID: INSPECT, QUERY PAGE, SQL CONSOLE, COMMIT, SAVE FLAT, EXPORT
# =========================================================================
def cmd_inspect(path: str) -> dict:
    if not path or not os.path.isfile(path):
        return {"ok": False, "error": "Файл не найден"}
    kind = detect_kind(path)
    if kind == "sqlite":
        conn = open_sqlite_ro(path)
        try:
            cur = conn.cursor()
            objs = cur.execute(
                "SELECT name, type FROM sqlite_master "
                "WHERE type IN ('table', 'view') AND name NOT LIKE 'sqlite_%' "
                "ORDER BY CASE WHEN type='table' THEN 0 ELSE 1 END, name"
            ).fetchall()
            tables = []
            for name, kind_t in objs:
                qn = qident(name)
                try:
                    cnt = int(cur.execute(f"SELECT COUNT(*) FROM {qn}").fetchone()[0])
                except Exception:
                    cnt = 0
                cols = []
                for cid, cname, ctype, notnull, dflt, pk in cur.execute(f"PRAGMA table_info({qn})").fetchall():
                    cols.append({
                        "name": cname,
                        "type": ctype or "",
                        "notnull": bool(notnull),
                        "default": dflt,
                        "pk": int(pk),
                    })
                tables.append({
                    "name": name,
                    "type": kind_t,
                    "rowCount": cnt,
                    "columns": cols,
                })
            return {
                "ok": True,
                "kind": "sqlite",
                "path": os.path.abspath(path),
                "size": os.path.getsize(path),
                "tables": tables,
                "defaultTable": tables[0]["name"] if tables else "",
            }
        finally:
            conn.close()

    if kind in ("csv", "tsv", "json"):
        headers, rows = load_flat_table(path, kind)
        return {
            "ok": True,
            "kind": kind,
            "path": os.path.abspath(path),
            "size": os.path.getsize(path),
            "tables": [{
                "name": os.path.basename(path),
                "type": kind,
                "rowCount": len(rows),
                "columns": [{"name": h, "type": "TEXT", "notnull": False, "default": None, "pk": 0} for h in headers],
            }],
            "defaultTable": os.path.basename(path),
        }

    return {"ok": False, "error": "Неподдерживаемый формат файла"}


def _sort_key_flat(val):
    if val is None or val == "":
        return (2, 0.0, "")
    s = str(val).strip()
    try:
        return (0, float(s), s.lower())
    except ValueError:
        return (1, 0.0, s.lower())


def cmd_query_page(path: str, opts: dict) -> dict:
    t0 = time.perf_counter()
    if not path or not os.path.isfile(path):
        return {"ok": False, "error": "Файл не найден"}
    kind = detect_kind(path)
    offset = max(0, int(opts.get("offset", 0)))
    limit = max(1, min(1000, int(opts.get("limit", 200))))
    sort_col = str(opts.get("sortCol", "") or "")
    sort_dir = "DESC" if str(opts.get("sortDir", "asc")).lower() == "desc" else "ASC"
    global_search = str(opts.get("globalSearch", "") or "").strip()
    col_filters = opts.get("colFilters") or {}

    if kind == "sqlite":
        table = str(opts.get("table", "") or "")
        conn = open_sqlite_ro(path)
        try:
            cur = conn.cursor()
            if not table:
                first = cur.execute(
                    "SELECT name FROM sqlite_master WHERE type IN ('table','view') AND name NOT LIKE 'sqlite_%' ORDER BY name LIMIT 1"
                ).fetchone()
                if not first:
                    return {"ok": True, "kind": "sqlite", "table": "", "columns": [], "rows": [], "totalRows": 0, "offset": 0, "limit": limit, "elapsedMs": 0}
                table = first[0]

            # Validate table exists
            tbl_row = cur.execute(
                "SELECT type FROM sqlite_master WHERE name = ? AND type IN ('table','view')", (table,)
            ).fetchone()
            if not tbl_row:
                return {"ok": False, "error": f"Таблица не найдена: {table}"}
            is_view = tbl_row[0] == "view"
            qn = qident(table)

            col_info = cur.execute(f"PRAGMA table_info({qn})").fetchall()
            columns = []
            col_names = []
            pk_cols = []
            for cid, cname, ctype, notnull, dflt, pk in col_info:
                columns.append({"name": cname, "type": ctype or "", "pk": int(pk), "notnull": bool(notnull)})
                col_names.append(cname)
                if pk:
                    pk_cols.append((int(pk), cname))
            pk_cols.sort()
            pk_names = [c for _, c in pk_cols]

            # Check if _rowid_ is available
            has_rowid = False
            if not is_view:
                try:
                    cur.execute(f"SELECT _rowid_ FROM {qn} LIMIT 1")
                    has_rowid = True
                except sqlite3.OperationalError:
                    has_rowid = False

            where_parts = []
            params = []
            if global_search:
                or_parts = []
                like_val = f"%{global_search}%"
                for cn in col_names:
                    or_parts.append(f"CAST({qident(cn)} AS TEXT) LIKE ?")
                    params.append(like_val)
                if or_parts:
                    where_parts.append("(" + " OR ".join(or_parts) + ")")

            for fc, fv in col_filters.items():
                fv_s = str(fv or "").strip()
                if fv_s and fc in col_names:
                    where_parts.append(f"CAST({qident(fc)} AS TEXT) LIKE ?")
                    params.append(f"%{fv_s}%")

            where_sql = (" WHERE " + " AND ".join(where_parts)) if where_parts else ""
            total_rows = int(cur.execute(f"SELECT COUNT(*) FROM {qn}{where_sql}", params).fetchone()[0])

            order_sql = ""
            if sort_col and sort_col in col_names:
                order_sql = f" ORDER BY {qident(sort_col)} {sort_dir}"

            sel_cols = ", ".join(qident(c) for c in col_names)
            if has_rowid:
                sql = f"SELECT _rowid_, {sel_cols} FROM {qn}{where_sql}{order_sql} LIMIT ? OFFSET ?"
            else:
                sql = f"SELECT {sel_cols} FROM {qn}{where_sql}{order_sql} LIMIT ? OFFSET ?"

            raw_rows = cur.execute(sql, params + [limit, offset]).fetchall()
            out_rows = []
            for r_idx, raw in enumerate(raw_rows):
                if has_rowid:
                    rid = raw[0]
                    vals = raw[1:]
                else:
                    rid = offset + r_idx
                    vals = raw
                pk_map = {}
                for pkc in pk_names:
                    ci = col_names.index(pkc)
                    pk_map[pkc] = vals[ci]
                out_rows.append({
                    "rowid": rid,
                    "hasRowid": has_rowid,
                    "pkMap": pk_map,
                    "cells": [format_cell(v) for v in vals],
                })

            elapsed_ms = round((time.perf_counter() - t0) * 1000, 1)
            return {
                "ok": True,
                "kind": "sqlite",
                "table": table,
                "isView": is_view,
                "hasRowid": has_rowid,
                "pkCols": pk_names,
                "columns": columns,
                "rows": out_rows,
                "totalRows": total_rows,
                "offset": offset,
                "limit": limit,
                "elapsedMs": elapsed_ms,
            }
        finally:
            conn.close()

    if kind in ("csv", "tsv", "json"):
        headers, all_rows = load_flat_table(path, kind)
        indexed = list(enumerate(all_rows))

        if global_search:
            q = global_search.lower()
            indexed = [(idx, r) for idx, r in indexed if any(v is not None and q in str(v).lower() for v in r)]

        for fc, fv in col_filters.items():
            fv_s = str(fv or "").strip().lower()
            if fv_s and fc in headers:
                ci = headers.index(fc)
                indexed = [(idx, r) for idx, r in indexed if r[ci] is not None and fv_s in str(r[ci]).lower()]

        if sort_col and sort_col in headers:
            ci = headers.index(sort_col)
            indexed.sort(key=lambda pair: _sort_key_flat(pair[1][ci]), reverse=(sort_dir == "DESC"))

        total_rows = len(indexed)
        page = indexed[offset:offset + limit]
        out_rows = []
        for orig_idx, vals in page:
            out_rows.append({
                "rowid": orig_idx,
                "hasRowid": True,
                "pkMap": {},
                "cells": [format_cell(v) for v in vals],
            })

        elapsed_ms = round((time.perf_counter() - t0) * 1000, 1)
        return {
            "ok": True,
            "kind": kind,
            "table": os.path.basename(path),
            "isView": False,
            "hasRowid": True,
            "pkCols": [],
            "columns": [{"name": h, "type": "TEXT", "pk": 0, "notnull": False} for h in headers],
            "rows": out_rows,
            "totalRows": total_rows,
            "offset": offset,
            "limit": limit,
            "elapsedMs": elapsed_ms,
        }

    return {"ok": False, "error": "Неподдерживаемый формат"}


def cmd_run_sql(path: str, sql_text: str, offset: int = 0, limit: int = 200) -> dict:
    t0 = time.perf_counter()
    if not path or not os.path.isfile(path):
        return {"ok": False, "error": "База данных не найдена"}
    sql_clean = (sql_text or "").strip()
    if not sql_clean:
        return {"ok": False, "error": "Пустой SQL-запрос"}
    conn = open_sqlite_rw(path)
    try:
        cur = conn.cursor()
        cur.execute(sql_clean)
        if cur.description is not None:
            col_names = [d[0] for d in cur.description]
            all_rows = cur.fetchall()
            total = len(all_rows)
            page = all_rows[offset:offset + limit]
            out_rows = [
                {"rowid": offset + i, "hasRowid": False, "pkMap": {}, "cells": [format_cell(v) for v in r]}
                for i, r in enumerate(page)
            ]
            elapsed_ms = round((time.perf_counter() - t0) * 1000, 1)
            return {
                "ok": True,
                "isSelect": True,
                "columns": [{"name": c, "type": "", "pk": 0, "notnull": False} for c in col_names],
                "rows": out_rows,
                "totalRows": total,
                "offset": offset,
                "limit": limit,
                "affectedRows": 0,
                "elapsedMs": elapsed_ms,
            }
        else:
            conn.commit()
            elapsed_ms = round((time.perf_counter() - t0) * 1000, 1)
            return {
                "ok": True,
                "isSelect": False,
                "columns": [],
                "rows": [],
                "totalRows": 0,
                "affectedRows": max(0, cur.rowcount),
                "elapsedMs": elapsed_ms,
            }
    except Exception as exc:
        try:
            conn.rollback()
        except Exception:
            pass
        elapsed_ms = round((time.perf_counter() - t0) * 1000, 1)
        return {"ok": False, "error": str(exc), "elapsedMs": elapsed_ms}
    finally:
        conn.close()


def cmd_commit_sqlite(path: str, changes: list) -> dict:
    if not path or not os.path.isfile(path):
        return {"ok": False, "error": "База данных не найдена"}
    if not isinstance(changes, list) or not changes:
        return {"ok": True, "applied": 0}
    conn = open_sqlite_rw(path)
    try:
        cur = conn.cursor()
        cur.execute("PRAGMA foreign_keys = ON")
        cur.execute("BEGIN IMMEDIATE")
        applied = 0
        for ch in changes:
            op = ch.get("op", "update")
            table = ch.get("table", "")
            if not table:
                raise ValueError("Не указана таблица")
            qn = qident(table)
            if op == "update":
                col = ch.get("col", "")
                val = None if ch.get("isNull") else ch.get("value")
                has_rowid = bool(ch.get("hasRowid", True))
                if has_rowid:
                    rid = ch.get("rowid")
                    cur.execute(f"UPDATE {qn} SET {qident(col)} = ? WHERE _rowid_ = ?", (val, rid))
                else:
                    pk_map = ch.get("pkMap") or {}
                    if not pk_map:
                        raise ValueError(f"Нет PK/rowid для обновления таблицы {table}")
                    w_parts = [f"{qident(k)} = ?" for k in pk_map.keys()]
                    w_vals = list(pk_map.values())
                    cur.execute(
                        f"UPDATE {qn} SET {qident(col)} = ? WHERE " + " AND ".join(w_parts),
                        [val] + w_vals,
                    )
                applied += 1
            elif op == "insert":
                row_data = ch.get("rowData") or {}
                if row_data:
                    cols = list(row_data.keys())
                    placeholders = ", ".join("?" for _ in cols)
                    cur.execute(
                        f"INSERT INTO {qn} ({', '.join(qident(c) for c in cols)}) VALUES ({placeholders})",
                        [row_data[c] for c in cols],
                    )
                else:
                    cur.execute(f"INSERT INTO {qn} DEFAULT VALUES")
                applied += 1
            elif op == "delete":
                has_rowid = bool(ch.get("hasRowid", True))
                if has_rowid:
                    cur.execute(f"DELETE FROM {qn} WHERE _rowid_ = ?", (ch.get("rowid"),))
                else:
                    pk_map = ch.get("pkMap") or {}
                    w_parts = [f"{qident(k)} = ?" for k in pk_map.keys()]
                    cur.execute(f"DELETE FROM {qn} WHERE " + " AND ".join(w_parts), list(pk_map.values()))
                applied += 1
        conn.commit()
        return {"ok": True, "applied": applied}
    except Exception as exc:
        try:
            conn.rollback()
        except Exception:
            pass
        return {"ok": False, "error": str(exc)}
    finally:
        conn.close()


def cmd_save_flat(path: str, changes: list) -> dict:
    if not path or not os.path.isfile(path):
        return {"ok": False, "error": "Файл не найден"}
    kind = detect_kind(path)
    if kind not in ("csv", "tsv", "json"):
        return {"ok": False, "error": "Поддерживается только CSV, TSV или табличный JSON"}
    try:
        headers, rows = load_flat_table(path, kind)
        deleted_indices = set()
        for ch in changes:
            op = ch.get("op", "update")
            if op == "update":
                ridx = int(ch.get("rowid", -1))
                col = ch.get("col", "")
                if 0 <= ridx < len(rows) and col in headers:
                    ci = headers.index(col)
                    if ch.get("isNull"):
                        rows[ridx][ci] = None if kind == "json" else ""
                    else:
                        rows[ridx][ci] = ch.get("value", "")
            elif op == "insert":
                row_data = ch.get("rowData") or {}
                new_row = [row_data.get(h, "" if kind != "json" else None) for h in headers]
                rows.append(new_row)
            elif op == "delete":
                ridx = int(ch.get("rowid", -1))
                if 0 <= ridx < len(rows):
                    deleted_indices.add(ridx)
        if deleted_indices:
            rows = [r for i, r in enumerate(rows) if i not in deleted_indices]
        write_flat_table(path, kind, headers, rows)
        return {"ok": True, "rowCount": len(rows)}
    except Exception as exc:
        return {"ok": False, "error": str(exc)}


def cmd_export(source_path: str, opts: dict) -> dict:
    fmt = str(opts.get("format", "csv")).lower()
    out_path = os.path.expanduser(str(opts.get("outPath", "") or ""))
    if not out_path:
        base, _ = os.path.splitext(os.path.abspath(source_path))
        tbl = opts.get("table") or "export"
        out_path = f"{base}_{tbl}.{fmt}"
    sql_text = str(opts.get("sql", "") or "").strip()

    try:
        if sql_text and detect_kind(source_path) == "sqlite":
            conn = open_sqlite_ro(source_path)
            try:
                cur = conn.cursor()
                cur.execute(sql_text)
                headers = [d[0] for d in (cur.description or [])]
                rows = [list(r) for r in cur.fetchall()]
            finally:
                conn.close()
        else:
            q_opts = dict(opts)
            q_opts["offset"] = 0
            q_opts["limit"] = 1000000
            res = cmd_query_page(source_path, q_opts)
            if not res.get("ok"):
                return res
            headers = [c["name"] for c in res["columns"]]
            rows = [[None if cell["isNull"] else cell["v"] for cell in r["cells"]] for r in res["rows"]]

        write_flat_table(out_path, fmt if fmt in ("csv", "tsv", "json") else "csv", headers, rows)
        return {"ok": True, "outPath": os.path.abspath(out_path), "rows": len(rows)}
    except Exception as exc:
        return {"ok": False, "error": str(exc)}


# =========================================================================
# SCHEMA EDITOR: READ, CREATE DB, DIFF (SAFE 12-STEP REBUILD), APPLY+BACKUP
# =========================================================================
def _parse_table_checks(ddl: str) -> list[str]:
    checks = []
    if not ddl:
        return checks
    for m in re.finditer(r"CHECK\s*\(([^;]+?)\)(?=\s*[,)])", ddl, flags=re.IGNORECASE):
        expr = m.group(1).strip()
        if expr and expr not in checks:
            checks.append(expr)
    return checks


def _read_schema_from_conn(conn: sqlite3.Connection) -> dict:
    cur = conn.cursor()
    raw_tables = cur.execute(
        "SELECT name, sql FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%' ORDER BY name"
    ).fetchall()

    tables = []
    for idx_t, (tname, tsql) in enumerate(raw_tables):
        qn = qident(tname)
        cols_raw = cur.execute(f"PRAGMA table_info({qn})").fetchall()
        fks_raw = cur.execute(f"PRAGMA foreign_key_list({qn})").fetchall()
        idx_list_raw = cur.execute(f"PRAGMA index_list({qn})").fetchall()

        unique_single_cols = set()
        indexes = []
        for seq, iname, is_uniq, origin, partial in idx_list_raw:
            icols = [r[2] for r in cur.execute(f"PRAGMA index_info({qident(iname)})").fetchall() if r[2] is not None]
            if origin == "u" and len(icols) == 1:
                unique_single_cols.add(icols[0])
            if origin == "c":
                indexes.append({
                    "name": iname,
                    "unique": bool(is_uniq),
                    "columns": icols,
                })

        cols = []
        for cid, cname, ctype, notnull, dflt, pk in cols_raw:
            cols.append({
                "name": cname,
                "origName": cname,
                "type": (ctype or "TEXT").upper(),
                "pk": bool(pk),
                "notnull": bool(notnull),
                "unique": cname in unique_single_cols,
                "defaultValue": "" if dflt is None else str(dflt),
            })

        fks = []
        for fid, seq, ref_tbl, from_col, to_col, on_upd, on_del, match in fks_raw:
            fks.append({
                "fromCol": from_col,
                "toTable": ref_tbl,
                "toCol": to_col or "id",
                "onDelete": (on_del or "NO ACTION").upper(),
                "onUpdate": (on_upd or "NO ACTION").upper(),
            })

        # Grid initial card coordinates
        col_slot = idx_t % 3
        row_slot = idx_t // 3
        tables.append({
            "name": tname,
            "origName": tname,
            "x": 40 + col_slot * 300,
            "y": 40 + row_slot * 260,
            "columns": cols,
            "foreignKeys": fks,
            "indexes": indexes,
            "checks": _parse_table_checks(tsql or ""),
            "ddl": tsql or "",
        })

    return {"tables": tables}


def cmd_schema_read(path: str) -> dict:
    if not path or not os.path.isfile(path):
        return {"ok": False, "error": "База данных не найдена"}
    conn = open_sqlite_ro(path)
    try:
        sc = _read_schema_from_conn(conn)
        sc["ok"] = True
        sc["path"] = os.path.abspath(path)
        return sc
    except Exception as exc:
        return {"ok": False, "error": str(exc)}
    finally:
        conn.close()


def _build_create_table_sql(tbl: dict, override_name: str | None = None) -> str:
    tname = override_name or tbl["name"]
    cols = tbl.get("columns") or []
    fks = tbl.get("foreignKeys") or []
    checks = tbl.get("checks") or []

    pk_cols = [c["name"] for c in cols if c.get("pk")]
    defs = []
    for c in cols:
        parts = [qident(c["name"]), str(c.get("type") or "TEXT").upper()]
        if c.get("pk") and len(pk_cols) == 1:
            parts.append("PRIMARY KEY")
        if c.get("notnull"):
            parts.append("NOT NULL")
        if c.get("unique") and not (c.get("pk") and len(pk_cols) == 1):
            parts.append("UNIQUE")
        dflt = str(c.get("defaultValue") or "").strip()
        if dflt != "":
            parts.append(f"DEFAULT {dflt}")
        defs.append("    " + " ".join(parts))

    if len(pk_cols) > 1:
        defs.append("    PRIMARY KEY (" + ", ".join(qident(c) for c in pk_cols) + ")")

    for fk in fks:
        fc = fk.get("fromCol", "")
        tt = fk.get("toTable", "")
        tc = fk.get("toCol", "")
        if fc and tt and tc:
            line = f"    FOREIGN KEY ({qident(fc)}) REFERENCES {qident(tt)} ({qident(tc)})"
            od = str(fk.get("onDelete") or "NO ACTION").upper()
            ou = str(fk.get("onUpdate") or "NO ACTION").upper()
            if od != "NO ACTION":
                line += f" ON DELETE {od}"
            if ou != "NO ACTION":
                line += f" ON UPDATE {ou}"
            defs.append(line)

    for chk in checks:
        ce = str(chk or "").strip()
        if ce:
            defs.append(f"    CHECK ({ce})")

    return f"CREATE TABLE {qident(tname)} (\n" + ",\n".join(defs) + "\n);"


def _col_sig(c: dict) -> tuple:
    return (
        c.get("name", ""),
        str(c.get("type") or "TEXT").upper(),
        bool(c.get("pk")),
        bool(c.get("notnull")),
        bool(c.get("unique")),
        str(c.get("defaultValue") or "").strip(),
    )


def _fk_sig(fks: list) -> list:
    return sorted(
        (
            f.get("fromCol", ""),
            f.get("toTable", ""),
            f.get("toCol", ""),
            str(f.get("onDelete") or "NO ACTION").upper(),
            str(f.get("onUpdate") or "NO ACTION").upper(),
        )
        for f in (fks or [])
    )


def compute_migration(cur_schema: dict, desired_schema: dict) -> dict:
    cur_tables = {t["name"]: t for t in cur_schema.get("tables", [])}
    des_tables = desired_schema.get("tables", [])

    stmts = []
    rebuild_tables = []
    warnings = []

    kept_orig_names = set()
    for dt in des_tables:
        orig = dt.get("origName") or ""
        if orig and orig in cur_tables:
            kept_orig_names.add(orig)

    # 1. Dropped tables
    for cname in cur_tables:
        if cname not in kept_orig_names:
            stmts.append(f"DROP TABLE {qident(cname)};")
            warnings.append(f"Таблица «{cname}» будет удалена вместе с данными.")

    # 2. Created or Modified tables
    for dt in des_tables:
        tname = str(dt.get("name") or "").strip()
        if not tname:
            continue
        if not dt.get("columns"):
            warnings.append(f"Таблица «{tname}» не содержит колонок — пропущена.")
            continue
        orig = dt.get("origName") or ""
        if not orig or orig not in cur_tables:
            stmts.append(_build_create_table_sql(dt))
            for idx in dt.get("indexes") or []:
                if idx.get("name") and idx.get("columns"):
                    u = "UNIQUE " if idx.get("unique") else ""
                    cols_sql = ", ".join(qident(c) for c in idx["columns"])
                    stmts.append(f"CREATE {u}INDEX {qident(idx['name'])} ON {qident(tname)} ({cols_sql});")
            continue

        ct = cur_tables[orig]
        cur_cols = ct.get("columns") or []
        des_cols = dt.get("columns") or []

        same_fks = _fk_sig(ct.get("foreignKeys")) == _fk_sig(dt.get("foreignKeys"))
        same_checks = sorted(ct.get("checks") or []) == sorted(dt.get("checks") or [])

        # Check if simple rename + ADD COLUMN suffices
        can_simple = same_fks and same_checks and len(des_cols) >= len(cur_cols)
        if can_simple:
            for i, cc in enumerate(cur_cols):
                if _col_sig(cc) != _col_sig(des_cols[i]):
                    can_simple = False
                    break
            if can_simple:
                for extra in des_cols[len(cur_cols):]:
                    if extra.get("pk") or extra.get("unique") or (extra.get("notnull") and not str(extra.get("defaultValue") or "").strip()):
                        can_simple = False
                        break

        if can_simple:
            if orig != tname:
                stmts.append(f"ALTER TABLE {qident(orig)} RENAME TO {qident(tname)};")
            for extra in des_cols[len(cur_cols):]:
                parts = [qident(extra["name"]), str(extra.get("type") or "TEXT").upper()]
                if extra.get("notnull"):
                    parts.append("NOT NULL")
                dflt = str(extra.get("defaultValue") or "").strip()
                if dflt != "":
                    parts.append(f"DEFAULT {dflt}")
                stmts.append(f"ALTER TABLE {qident(tname)} ADD COLUMN " + " ".join(parts) + ";")
        else:
            # Safe SQLite table rebuild (preserves existing data for matched columns)
            rebuild_tables.append(tname)
            tmp_name = f"__devx_rebuild_{tname}"
            stmts.append(f"-- Safe SQLite rebuild for table {tname}")
            stmts.append(_build_create_table_sql(dt, override_name=tmp_name))

            cur_col_names = {c["name"] for c in cur_cols}
            src_exprs = []
            dst_cols = []
            for dc in des_cols:
                oname = dc.get("origName") or dc["name"]
                if oname in cur_col_names:
                    dst_cols.append(qident(dc["name"]))
                    src_exprs.append(qident(oname))
            if dst_cols:
                stmts.append(
                    f"INSERT INTO {qident(tmp_name)} ({', '.join(dst_cols)}) "
                    f"SELECT {', '.join(src_exprs)} FROM {qident(orig)};"
                )
            stmts.append(f"DROP TABLE {qident(orig)};")
            stmts.append(f"ALTER TABLE {qident(tmp_name)} RENAME TO {qident(tname)};")
            for idx in dt.get("indexes") or []:
                if idx.get("name") and idx.get("columns"):
                    u = "UNIQUE " if idx.get("unique") else ""
                    cols_sql = ", ".join(qident(c) for c in idx["columns"])
                    stmts.append(f"CREATE {u}INDEX {qident(idx['name'])} ON {qident(tname)} ({cols_sql});")
            continue

        # Sync indexes for non-rebuilt tables
        cur_idx = {i["name"]: i for i in (ct.get("indexes") or [])}
        des_idx = {i["name"]: i for i in (dt.get("indexes") or []) if i.get("name") and i.get("columns")}
        for iname, ci in cur_idx.items():
            di = des_idx.get(iname)
            if not di or di["unique"] != ci["unique"] or di["columns"] != ci["columns"]:
                stmts.append(f"DROP INDEX IF EXISTS {qident(iname)};")
        for iname, di in des_idx.items():
            ci = cur_idx.get(iname)
            if not ci or di["unique"] != ci["unique"] or di["columns"] != ci["columns"]:
                u = "UNIQUE " if di.get("unique") else ""
                cols_sql = ", ".join(qident(c) for c in di["columns"])
                stmts.append(f"CREATE {u}INDEX {qident(iname)} ON {qident(tname)} ({cols_sql});")

    full_sql = ""
    if stmts:
        full_sql = (
            "PRAGMA foreign_keys = OFF;\n"
            "BEGIN IMMEDIATE;\n\n"
            + "\n".join(stmts)
            + "\n\nCOMMIT;\n"
            "PRAGMA foreign_keys = ON;\n"
            "PRAGMA integrity_check;"
        )
    return {
        "ok": True,
        "statements": stmts,
        "sql": full_sql,
        "needsRebuildTables": rebuild_tables,
        "warnings": warnings,
    }


def cmd_schema_diff(path: str, desired: dict) -> dict:
    if path and os.path.isfile(path):
        conn = open_sqlite_ro(path)
        try:
            cur = _read_schema_from_conn(conn)
        finally:
            conn.close()
    else:
        cur = {"tables": []}
    return compute_migration(cur, desired)


def cmd_create_db(path: str, desired: dict) -> dict:
    abs_p = os.path.abspath(os.path.expanduser(path))
    parent = os.path.dirname(abs_p) or "."
    os.makedirs(parent, exist_ok=True)
    if os.path.exists(abs_p):
        return {"ok": False, "error": f"Файл уже существует: {abs_p}"}
    mig = compute_migration({"tables": []}, desired)
    conn = sqlite3.connect(abs_p, timeout=10.0)
    try:
        cur = conn.cursor()
        cur.execute("PRAGMA foreign_keys = ON")
        for stmt in mig["statements"]:
            if not stmt.startswith("--"):
                cur.execute(stmt)
        conn.commit()
        chk = cur.execute("PRAGMA integrity_check").fetchone()[0]
        return {"ok": True, "path": abs_p, "integrity": chk, "appliedCount": len(mig["statements"])}
    except Exception as exc:
        conn.close()
        try:
            os.unlink(abs_p)
        except OSError:
            pass
        return {"ok": False, "error": str(exc)}
    finally:
        try:
            conn.close()
        except Exception:
            pass


def cmd_schema_apply(path: str, desired: dict) -> dict:
    abs_p = os.path.abspath(os.path.expanduser(path))
    if not os.path.isfile(abs_p):
        return cmd_create_db(abs_p, desired)

    # 1. Compute diff first
    conn_ro = open_sqlite_ro(abs_p)
    try:
        cur_schema = _read_schema_from_conn(conn_ro)
    finally:
        conn_ro.close()

    mig = compute_migration(cur_schema, desired)
    stmts = [s for s in mig["statements"] if not s.startswith("--")]
    if not stmts:
        return {"ok": True, "backupPath": "", "integrity": "ok", "appliedCount": 0, "message": "Нет изменений для применения"}

    # 2. Mandatory automatic backup in ~/.cache/devx-studio/db-backups/
    os.makedirs(BACKUP_DIR, exist_ok=True)
    ts = datetime.datetime.now().strftime("%Y%m%d_%H%M%S")
    base = os.path.basename(abs_p)
    backup_path = os.path.join(BACKUP_DIR, f"{base}.{ts}.bak_db")
    shutil.copy2(abs_p, backup_path)

    # 3. Apply transaction with PRAGMA foreign_keys = OFF; BEGIN; ... COMMIT; + integrity_check
    conn = sqlite3.connect(abs_p, timeout=10.0, isolation_level=None)
    try:
        cur = conn.cursor()
        cur.execute("PRAGMA foreign_keys = OFF")
        cur.execute("BEGIN IMMEDIATE")
        for stmt in stmts:
            cur.execute(stmt)
        cur.execute("COMMIT")
        cur.execute("PRAGMA foreign_keys = ON")
        integrity_rows = cur.execute("PRAGMA integrity_check").fetchall()
        integrity_res = ", ".join(str(r[0]) for r in integrity_rows)
        fk_violations = cur.execute("PRAGMA foreign_key_check").fetchall()
        if integrity_res.lower() != "ok":
            conn.close()
            shutil.copy2(backup_path, abs_p)
            return {
                "ok": False,
                "backupPath": backup_path,
                "integrity": integrity_res,
                "error": f"PRAGMA integrity_check провален ({integrity_res}) — база восстановлена из бэкапа",
            }
        return {
            "ok": True,
            "backupPath": backup_path,
            "integrity": integrity_res,
            "fkViolations": len(fk_violations),
            "appliedCount": len(stmts),
        }
    except Exception as exc:
        try:
            conn.execute("ROLLBACK")
        except Exception:
            pass
        return {
            "ok": False,
            "backupPath": backup_path,
            "error": str(exc),
        }
    finally:
        try:
            conn.close()
        except Exception:
            pass


def main() -> None:
    if len(sys.argv) < 3:
        print(json.dumps({"ok": False, "error": "usage"}))
        return
    cmd = sys.argv[1]
    path = sys.argv[2]
    try:
        if cmd == "--inspect":
            out = cmd_inspect(path)
        elif cmd == "--query-page":
            opts = json.loads(sys.argv[3]) if len(sys.argv) > 3 else {}
            out = cmd_query_page(path, opts)
        elif cmd == "--run-sql":
            sql_text = sys.argv[3] if len(sys.argv) > 3 else ""
            off = int(sys.argv[4]) if len(sys.argv) > 4 else 0
            lim = int(sys.argv[5]) if len(sys.argv) > 5 else 200
            out = cmd_run_sql(path, sql_text, off, lim)
        elif cmd == "--commit-sqlite":
            changes = json.loads(sys.argv[3]) if len(sys.argv) > 3 else []
            out = cmd_commit_sqlite(path, changes)
        elif cmd == "--save-flat":
            changes = json.loads(sys.argv[3]) if len(sys.argv) > 3 else []
            out = cmd_save_flat(path, changes)
        elif cmd == "--export":
            opts = json.loads(sys.argv[3]) if len(sys.argv) > 3 else {}
            out = cmd_export(path, opts)
        elif cmd == "--schema-read":
            out = cmd_schema_read(path)
        elif cmd == "--schema-diff":
            desired = json.loads(sys.argv[3]) if len(sys.argv) > 3 else {}
            out = cmd_schema_diff(path, desired)
        elif cmd == "--create-db":
            desired = json.loads(sys.argv[3]) if len(sys.argv) > 3 else {}
            out = cmd_create_db(path, desired)
        elif cmd == "--schema-apply":
            desired = json.loads(sys.argv[3]) if len(sys.argv) > 3 else {}
            out = cmd_schema_apply(path, desired)
        else:
            out = {"ok": False, "error": f"unknown command: {cmd}"}
    except Exception as exc:
        out = {"ok": False, "error": str(exc)}
    print(json.dumps(out, ensure_ascii=False))


if __name__ == "__main__":
    main()
