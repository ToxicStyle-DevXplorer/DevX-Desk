#!/usr/bin/env python3
"""
DevX Studio Suite — Shared Archive Path-Traversal & Safe Extraction Module.
Reused by both studio_peek.py and studio_archive.py (no duplicated security logic).
"""
import os
import posixpath
import shutil
import subprocess
import tarfile
import zipfile


ARCHIVE_EXTS = (
    ".zip", ".tar", ".tar.gz", ".tgz", ".tar.xz", ".txz",
    ".tar.bz2", ".tbz2", ".tar.zst", ".tzst", ".7z", ".rar"
)


def is_archive_name(name_or_path: str) -> bool:
    low = os.path.basename(name_or_path or "").lower()
    return any(low.endswith(ext) for ext in ARCHIVE_EXTS)


def is_updatable_archive(name_or_path: str) -> bool:
    low = os.path.basename(name_or_path or "").lower()
    return low.endswith(".zip") or low.endswith(".7z")


def strip_archive_stem(name: str) -> str:
    low = (name or "").lower()
    for ext in (".tar.gz", ".tar.xz", ".tar.bz2", ".tar.zst"):
        if low.endswith(ext):
            return name[:-len(ext)] or "extracted"
    stem, _ = os.path.splitext(name or "")
    return stem or "extracted"


def unique_dest_dir(parent_dir: str, stem: str) -> str:
    cand = os.path.join(parent_dir, stem)
    if not os.path.exists(cand):
        return cand
    i = 2
    while True:
        cand = os.path.join(parent_dir, f"{stem}_{i}")
        if not os.path.exists(cand):
            return cand
        i += 1


def normalize_member_name(member_name: str) -> str:
    raw = (member_name or "").replace("\\", "/")
    while raw.startswith("./"):
        raw = raw[2:]
    return raw


def is_safe_relpath(dest_real: str, member_name: str) -> bool:
    """Rejects .., absolute paths, drive prefixes, NUL bytes, and realpath escapes."""
    if not member_name:
        return True
    if "\x00" in member_name:
        return False
    raw = member_name.replace("\\", "/")
    if raw.startswith("/") or (len(raw) >= 2 and raw[1] == ":"):
        return False
    parts = [p for p in raw.split("/") if p not in ("", ".")]
    if any(p == ".." for p in parts):
        return False
    norm = os.path.normpath(raw)
    if norm == ".." or norm.startswith(".." + os.sep) or os.path.isabs(norm):
        return False
    target = os.path.realpath(os.path.join(dest_real, norm))
    return target == dest_real or target.startswith(dest_real + os.sep)


def is_safe_link(dest_real: str, member_name: str, link_name: str, is_hardlink: bool = False) -> bool:
    """Validates symlinks and hardlinks cannot resolve outside dest_real."""
    if not link_name or "\x00" in link_name:
        return False
    if os.path.isabs(link_name) or link_name.replace("\\", "/").startswith("/"):
        return False
    if is_hardlink:
        target = os.path.realpath(os.path.join(dest_real, link_name))
    else:
        member_dir = os.path.dirname(os.path.join(dest_real, member_name))
        target = os.path.realpath(os.path.join(member_dir, link_name))
    return target == dest_real or target.startswith(dest_real + os.sep)


def _matches_selected(member_path: str, selected_set: set | None) -> bool:
    if not selected_set:
        return True
    norm = normalize_member_name(member_path).rstrip("/")
    if norm in selected_set:
        return True
    for sel in selected_set:
        s = sel.rstrip("/")
        if norm == s or norm.startswith(s + "/"):
            return True
    return False


def validate_member_list(dest_real: str, names: list[str]) -> str | None:
    """Returns first offending path if unsafe, else None."""
    for n in names:
        if n and not is_safe_relpath(dest_real, n):
            return n
    return None


def _is_password_error_text(msg: str) -> bool:
    low = (msg or "").lower()
    return any(k in low for k in (
        "password", "encrypted", "wrong password", "bad password",
        "cannot open encrypted", "data error in encrypted"
    ))


def extract_archive_safe(
    archive_path: str,
    dest_dir: str,
    selected: list[str] | None = None,
    password: str | None = None,
    create_dest: bool = True,
) -> dict:
    """
    Safely extracts an archive (or selected entries) into dest_dir.
    Always validates EVERY entry against path traversal & symlink escape BEFORE extraction.
    """
    if not archive_path or not os.path.isfile(archive_path):
        return {"ok": False, "error": "Архив не найден"}

    low = os.path.basename(archive_path).lower()
    sel_set = set(normalize_member_name(s).rstrip("/") for s in selected if s) if selected else None
    existed_before = os.path.exists(dest_dir)
    if create_dest:
        os.makedirs(dest_dir, exist_ok=True)
    dest_real = os.path.realpath(dest_dir)

    def _cleanup_if_created():
        if create_dest and not existed_before:
            shutil.rmtree(dest_real, ignore_errors=True)

    try:
        # 1. ZIP
        if low.endswith(".zip"):
            with zipfile.ZipFile(archive_path, "r") as zf:
                infos = [i for i in zf.infolist() if _matches_selected(i.filename, sel_set)]
                for info in infos:
                    if not is_safe_relpath(dest_real, info.filename):
                        _cleanup_if_created()
                        return {"ok": False, "error": f"Заблокирован небезопасный путь: {info.filename}"}
                    # Check Unix symlink mode in zip external_attr
                    mode = (info.external_attr >> 16) & 0o170000
                    if mode == 0o120000:
                        _cleanup_if_created()
                        return {"ok": False, "error": f"Заблокирован небезопасный симлинк в ZIP: {info.filename}"}
                pwd_bytes = password.encode("utf-8") if password else None
                for info in infos:
                    zf.extract(info, path=dest_real, pwd=pwd_bytes)
            return {"ok": True, "dest": dest_real, "count": len(infos)}

        # 2. Standard TAR (.tar, .tar.gz, .tgz, .tar.bz2, .tbz2, .tar.xz, .txz)
        if any(low.endswith(e) for e in (".tar", ".tar.gz", ".tgz", ".tar.bz2", ".tbz2", ".tar.xz", ".txz")):
            with tarfile.open(archive_path, "r:*") as tf:
                members = [m for m in tf.getmembers() if _matches_selected(m.name, sel_set)]
                for m in members:
                    if not is_safe_relpath(dest_real, m.name):
                        _cleanup_if_created()
                        return {"ok": False, "error": f"Заблокирован небезопасный путь: {m.name}"}
                    if m.issym() or m.islnk():
                        if not is_safe_link(dest_real, m.name, m.linkname, is_hardlink=m.islnk()):
                            _cleanup_if_created()
                            return {"ok": False, "error": f"Заблокирована ссылка за пределы папки: {m.name}"}
                    if m.isdev() or m.isfifo():
                        _cleanup_if_created()
                        return {"ok": False, "error": f"Заблокирован спецфайл в архиве: {m.name}"}
                tf.extractall(dest_real, members=members, filter="data")
            return {"ok": True, "dest": dest_real, "count": len(members)}

        # 3. TAR.ZST (.tar.zst, .tzst)
        if low.endswith(".tar.zst") or low.endswith(".tzst"):
            chk = subprocess.run(["tar", "--force-local", "--zstd", "-tvf", archive_path], capture_output=True, text=True, timeout=30)
            if chk.returncode != 0:
                _cleanup_if_created()
                return {"ok": False, "error": f"Не удалось прочитать tar.zst: {chk.stderr.strip()}"}
            tf_list = subprocess.run(["tar", "--force-local", "--zstd", "-tf", archive_path], capture_output=True, text=True, timeout=30)
            if tf_list.returncode != 0:
                _cleanup_if_created()
                return {"ok": False, "error": "Не удалось получить список tar.zst"}
            all_names = [ln.strip() for ln in tf_list.stdout.splitlines() if ln.strip()]
            chosen = [n for n in all_names if _matches_selected(n, sel_set)]
            bad = validate_member_list(dest_real, chosen)
            if bad:
                _cleanup_if_created()
                return {"ok": False, "error": f"Заблокирован небезопасный путь: {bad}"}
            # Check symlinks, hardlinks, and special device/fifo nodes in verbose listing
            for vline in chk.stdout.splitlines():
                if not vline:
                    continue
                if vline[0] in ("b", "c", "p"):
                    _cleanup_if_created()
                    return {"ok": False, "error": "Заблокирован спецфайл в tar.zst"}
                if vline.startswith("l") and " -> " in vline:
                    arrow_idx = vline.rfind(" -> ")
                    link_target = vline[arrow_idx + 4:].strip()
                    left = vline[:arrow_idx].strip()
                    parts = left.split(None, 5)
                    mname = parts[5] if len(parts) >= 6 else ""
                    if mname and _matches_selected(mname, sel_set):
                        if not is_safe_link(dest_real, mname, link_target, is_hardlink=False):
                            _cleanup_if_created()
                            return {"ok": False, "error": f"Заблокирован небезопасный симлинк: {mname}"}
                elif vline.startswith("h") and " link to " in vline:
                    link_idx = vline.rfind(" link to ")
                    link_target = vline[link_idx + 9:].strip()
                    left = vline[:link_idx].strip()
                    parts = left.split(None, 5)
                    mname = parts[5] if len(parts) >= 6 else ""
                    if mname and _matches_selected(mname, sel_set):
                        if not is_safe_link(dest_real, mname, link_target, is_hardlink=True):
                            _cleanup_if_created()
                            return {"ok": False, "error": f"Заблокирована небезопасная жёсткая ссылка: {mname}"}
            cmd = ["tar", "--force-local", "--zstd", "-xf", archive_path, "-C", dest_real]
            if sel_set is not None:
                if not chosen:
                    return {"ok": True, "dest": dest_real, "count": 0}
                cmd.append("--")
                cmd.extend(chosen)
            res = subprocess.run(cmd, capture_output=True, text=True, timeout=120)
            if res.returncode != 0:
                _cleanup_if_created()
                return {"ok": False, "error": f"Ошибка распаковки tar.zst: {res.stderr.strip()}"}
            return {"ok": True, "dest": dest_real, "count": len(chosen)}

        # 4. 7Z or RAR via 7z
        if (low.endswith(".7z") or low.endswith(".rar")) and shutil.which("7z"):
            list_cmd = ["7z", "l", "-slt", "-ba"]
            if not password:
                list_cmd.append("-p-")
            list_cmd.append("--")
            list_cmd.append(archive_path)
            chk = subprocess.run(
                list_cmd,
                input=(f"{password}\n" if password else None),
                capture_output=True, text=True, timeout=30,
            )
            combined = (chk.stdout + "\n" + chk.stderr)
            if chk.returncode != 0 and _is_password_error_text(combined):
                _cleanup_if_created()
                return {"ok": False, "needsPassword": True, "error": "Требуется пароль для архива"}
            names = []
            cur_path = ""
            for ln in chk.stdout.splitlines():
                if ln.startswith("Path = "):
                    cur_path = ln[7:].strip()
                    if cur_path:
                        names.append(cur_path)
                elif ln.startswith("Symbolic Link = ") and cur_path:
                    link_tgt = ln[16:].strip()
                    if _matches_selected(cur_path, sel_set) and not is_safe_link(dest_real, cur_path, link_tgt, False):
                        _cleanup_if_created()
                        return {"ok": False, "error": f"Заблокирован небезопасный симлинк: {cur_path}"}
            chosen = [n for n in names if _matches_selected(n, sel_set)]
            bad = validate_member_list(dest_real, chosen)
            if bad:
                _cleanup_if_created()
                return {"ok": False, "error": f"Заблокирован небезопасный путь: {bad}"}
            cmd = ["7z", "x", "-y", f"-o{dest_real}"]
            if not password:
                cmd.append("-p-")
            cmd.append("--")
            cmd.append(archive_path)
            if sel_set is not None:
                if not chosen:
                    return {"ok": True, "dest": dest_real, "count": 0}
                cmd.extend(chosen)
            res = subprocess.run(
                cmd,
                input=(f"{password}\n" if password else None),
                capture_output=True, text=True, timeout=120,
            )
            if res.returncode != 0:
                _cleanup_if_created()
                err_txt = (res.stderr or res.stdout).strip()
                if _is_password_error_text(err_txt):
                    return {"ok": False, "needsPassword": True, "error": "Неверный пароль или зашифрованный архив"}
                return {"ok": False, "error": f"Ошибка 7z: {err_txt[:200]}"}
            return {"ok": True, "dest": dest_real, "count": len(chosen)}

        # 5. RAR fallback via unrar
        if low.endswith(".rar") and shutil.which("unrar"):
            if password:
                _cleanup_if_created()
                return {"ok": False, "error": "Для зашифрованных RAR установите 7zip (7z), чтобы пароль не передавался через аргументы процесса"}
            # Technical listing to inspect entry types (symlink/hardlink) & paths BEFORE extraction
            vt_cmd = ["unrar", "vt", "-p-", "--", archive_path]
            vt = subprocess.run(vt_cmd, capture_output=True, text=True, timeout=30)
            vt_combined = (vt.stdout or "") + "\n" + (vt.stderr or "")
            if vt.returncode != 0 and _is_password_error_text(vt_combined):
                _cleanup_if_created()
                return {"ok": False, "needsPassword": True, "error": "Требуется пароль для RAR"}
            if vt.returncode != 0:
                _cleanup_if_created()
                return {"ok": False, "error": f"Не удалось проверить содержимое RAR: {vt_combined.strip()[:200]}"}
            cur_name = ""
            for vline in vt.stdout.splitlines():
                stripped = vline.strip()
                if stripped.startswith("Name:"):
                    cur_name = stripped[5:].strip()
                    if cur_name and not is_safe_relpath(dest_real, cur_name):
                        _cleanup_if_created()
                        return {"ok": False, "error": f"Заблокирован небезопасный путь в RAR: {cur_name}"}
                elif stripped.startswith("Type:"):
                    entry_type = stripped[5:].strip().lower()
                    if "symlink" in entry_type or "symbolic" in entry_type or "link" in entry_type:
                        _cleanup_if_created()
                        return {"ok": False, "error": f"Заблокирован симлинк/ссылка в RAR: {cur_name or '(entry)'}"}
                elif stripped.startswith("Target:"):
                    _cleanup_if_created()
                    return {"ok": False, "error": f"Заблокирована ссылка с Target в RAR: {cur_name or '(entry)'}"}
                elif stripped.startswith("Attributes:"):
                    attrs = stripped[11:].strip()
                    if attrs.startswith("l"):
                        _cleanup_if_created()
                        return {"ok": False, "error": f"Заблокирован Unix-симлинк в RAR: {cur_name or '(entry)'}"}
            lcmd = ["unrar", "lb", "-p-", "--", archive_path]
            chk = subprocess.run(lcmd, capture_output=True, text=True, timeout=30)
            if chk.returncode != 0 and _is_password_error_text(chk.stdout + chk.stderr):
                _cleanup_if_created()
                return {"ok": False, "needsPassword": True, "error": "Требуется пароль для RAR"}
            all_names = [ln.strip() for ln in chk.stdout.splitlines() if ln.strip()]
            chosen = [n for n in all_names if _matches_selected(n, sel_set)]
            bad = validate_member_list(dest_real, chosen)
            if bad:
                _cleanup_if_created()
                return {"ok": False, "error": f"Заблокирован небезопасный путь: {bad}"}
            cmd = ["unrar", "x", "-o+", "-p-", "--", archive_path]
            if sel_set is not None:
                if not chosen:
                    return {"ok": True, "dest": dest_real, "count": 0}
                cmd.extend(chosen)
            cmd.append(dest_real + os.sep)
            res = subprocess.run(cmd, capture_output=True, text=True, timeout=120)
            if res.returncode != 0:
                _cleanup_if_created()
                err_txt = (res.stderr or res.stdout).strip()
                if _is_password_error_text(err_txt):
                    return {"ok": False, "needsPassword": True, "error": "Неверный пароль для RAR"}
                return {"ok": False, "error": f"Ошибка unrar: {err_txt[:200]}"}
            return {"ok": True, "dest": dest_real, "count": len(chosen)}

        _cleanup_if_created()
        return {"ok": False, "error": "Неподдерживаемый формат архива или не установлена утилита распаковки"}
    except RuntimeError as exc:
        _cleanup_if_created()
        if _is_password_error_text(str(exc)):
            return {"ok": False, "needsPassword": True, "error": "Неверный пароль или зашифрованный архив"}
        return {"ok": False, "error": str(exc)}
    except Exception as exc:
        _cleanup_if_created()
        if _is_password_error_text(str(exc)):
            return {"ok": False, "needsPassword": True, "error": "Требуется пароль"}
        return {"ok": False, "error": str(exc)}
