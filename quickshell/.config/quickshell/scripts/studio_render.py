#!/usr/bin/env python3
"""
DevX Studio Suite — DiagramEditor & FormulaEditor Async Render Backend.
Strictly uses subprocess.run([...]) with array arguments (NO bash -c / sh -c).
Gracefully handles missing engines (mmdc, dot/neato/fdp/circo, plantuml, typst, latex/dvisvgm)
without crashing, returning structured JSON with missingEngine or syntax errorLine.
"""
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time


RENDER_TMP_ROOT = os.path.expanduser("~/.cache/devx-studio/render-tmp")


def _ensure_tmp_dir(subdir: str) -> str:
    d = os.path.join(RENDER_TMP_ROOT, subdir)
    os.makedirs(d, exist_ok=True)
    return d


def _extract_error_line(text: str) -> int:
    if not text:
        return 0
    for pat in (
        r"(?:line|строка)\s*[:#]?\s*(\d+)",
        r":(\d+):\d+:",
        r"^l\.(\d+)\b",
    ):
        m = re.search(pat, text, flags=re.IGNORECASE | re.MULTILINE)
        if m:
            try:
                return int(m.group(1))
            except ValueError:
                pass
    return 0


def _clean_err(stderr: str, stdout: str = "") -> str:
    raw = (stderr or "").strip() or (stdout or "").strip()
    if not raw:
        return "Ошибка рендера"
    lines = [ln.strip() for ln in raw.splitlines() if ln.strip()]
    # Prefer lines mentioning error/syntax/expected
    for ln in lines:
        low = ln.lower()
        if any(k in low for k in ("error", "syntax", "expected", "undefined", "unknown", "failed", "!")):
            return ln[:280]
    return lines[0][:280]


def atomic_write_text(path: str, content: str) -> None:
    abs_p = os.path.abspath(os.path.expanduser(path))
    parent = os.path.dirname(abs_p) or "."
    os.makedirs(parent, exist_ok=True)
    fd, tmp = tempfile.mkstemp(dir=parent, prefix=".devx_rend_")
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            f.write(content)
        os.replace(tmp, abs_p)
    except Exception:
        try:
            os.unlink(tmp)
        except OSError:
            pass
        raise


def convert_svg_to_png(svg_path: str, png_path: str, scale: float = 2.0, dpi: int = 0) -> dict:
    rsvg = shutil.which("rsvg-convert")
    if not rsvg:
        return {"ok": False, "error": "rsvg-convert не установлен"}
    os.makedirs(os.path.dirname(os.path.abspath(png_path)) or ".", exist_ok=True)
    cmd = [rsvg, "-f", "png"]
    if dpi > 0:
        cmd.extend(["-d", str(dpi), "-p", str(dpi)])
    else:
        cmd.extend(["-z", str(max(0.5, min(6.0, float(scale))))])
    cmd.extend(["-o", png_path, svg_path])
    res = subprocess.run(cmd, capture_output=True, text=True, timeout=20)
    if res.returncode != 0:
        return {"ok": False, "error": _clean_err(res.stderr, res.stdout)}
    return {"ok": True, "outPath": os.path.abspath(png_path)}


def copy_png_to_clipboard(png_path: str) -> dict:
    wl_copy = shutil.which("wl-copy")
    if not wl_copy:
        return {"ok": False, "error": "wl-copy не установлен"}
    if not png_path or not os.path.isfile(png_path):
        return {"ok": False, "error": "PNG-файл для копирования не найден"}
    try:
        with open(png_path, "rb") as fh:
            data = fh.read()
        proc = subprocess.Popen(
            [wl_copy, "-t", "image/png"],
            stdin=subprocess.PIPE,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.PIPE,
        )
        # wl-copy forks to serve clipboard in Wayland; feed data and close stdin
        if proc.stdin:
            proc.stdin.write(data)
            proc.stdin.close()
        try:
            proc.wait(timeout=1.5)
        except subprocess.TimeoutExpired:
            pass
        return {"ok": True, "bytes": len(data)}
    except Exception as exc:
        return {"ok": False, "error": str(exc)}


# =========================================================================
# DIAGRAM RENDERER (Mermaid mmdc | Graphviz dot/neato/fdp/circo | PlantUML)
# =========================================================================
def cmd_render_diagram(opts: dict) -> dict:
    t0 = time.perf_counter()
    engine = str(opts.get("engine", "mermaid")).lower()
    gv_layout = str(opts.get("gvLayout", "dot")).lower()
    if gv_layout not in ("dot", "neato", "fdp", "circo"):
        gv_layout = "dot"
    code = str(opts.get("code", "") or "")
    fmt = "png" if str(opts.get("format", "svg")).lower() == "png" else "svg"
    theme_mode = str(opts.get("themeMode", "theme")).lower()  # "theme" | "transparent" | "light"
    is_dark = bool(opts.get("isDark", True))
    bg_hex = str(opts.get("bgHex", "#14161e") or "#14161e")
    scale = max(1, min(4, int(opts.get("scale", 2))))
    gen = int(opts.get("gen", 0))
    custom_out = str(opts.get("outPath", "") or "").strip()

    if not code.strip():
        return {"ok": False, "gen": gen, "error": "Пустой код диаграммы", "errorLine": 0}

    work_dir = _ensure_tmp_dir("diagrams")
    tag = f"diag_{gen}_{int(time.time() * 1000) % 100000}"
    out_file = os.path.abspath(os.path.expanduser(custom_out)) if custom_out else os.path.join(work_dir, f"{tag}.{fmt}")
    os.makedirs(os.path.dirname(out_file) or ".", exist_ok=True)

    # 1. Mermaid (mmdc)
    if engine == "mermaid":
        mmdc = shutil.which("mmdc")
        if not mmdc:
            return {"ok": False, "gen": gen, "missingEngine": "mermaid", "error": "Mermaid CLI (mmdc) не установлен"}
        src_file = os.path.join(work_dir, f"{tag}.mmd")
        atomic_write_text(src_file, code)
        m_theme = "default" if theme_mode == "light" else ("dark" if is_dark else "default")
        m_bg = "transparent" if theme_mode == "transparent" else ("#ffffff" if theme_mode == "light" else bg_hex)
        cmd = [mmdc, "-i", src_file, "-o", out_file, "-t", m_theme, "-b", m_bg]
        if fmt == "png":
            cmd.extend(["-s", str(scale)])
        try:
            res = subprocess.run(cmd, capture_output=True, text=True, timeout=25)
        except subprocess.TimeoutExpired:
            return {"ok": False, "gen": gen, "error": "Таймаут рендера Mermaid (>25с)", "errorLine": 0}
        if res.returncode != 0 or not os.path.isfile(out_file):
            return {
                "ok": False,
                "gen": gen,
                "error": _clean_err(res.stderr, res.stdout),
                "errorLine": _extract_error_line(res.stderr + "\n" + res.stdout),
                "stderr": (res.stderr or "")[:600],
            }
        return {
            "ok": True,
            "gen": gen,
            "engine": "mermaid",
            "format": fmt,
            "outPath": out_file,
            "elapsedMs": round((time.perf_counter() - t0) * 1000, 1),
        }

    # 2. Graphviz (dot / neato / fdp / circo)
    if engine == "graphviz":
        gv_bin = shutil.which(gv_layout) or shutil.which("dot")
        if not gv_bin:
            return {"ok": False, "gen": gen, "missingEngine": "graphviz", "error": f"Graphviz ({gv_layout}) не установлен"}
        src_file = os.path.join(work_dir, f"{tag}.dot")
        atomic_write_text(src_file, code)
        gv_bg = "transparent" if theme_mode == "transparent" else ("#ffffff" if theme_mode == "light" else bg_hex)
        svg_tmp = out_file if fmt == "svg" else os.path.join(work_dir, f"{tag}_gv.svg")
        cmd = [gv_bin, "-Tsvg", f"-Gbgcolor={gv_bg}", "-o", svg_tmp, src_file]
        try:
            res = subprocess.run(cmd, capture_output=True, text=True, timeout=20)
        except subprocess.TimeoutExpired:
            return {"ok": False, "gen": gen, "error": "Таймаут рендера Graphviz", "errorLine": 0}
        if res.returncode != 0 or not os.path.isfile(svg_tmp):
            return {
                "ok": False,
                "gen": gen,
                "error": _clean_err(res.stderr, res.stdout),
                "errorLine": _extract_error_line(res.stderr),
                "stderr": (res.stderr or "")[:600],
            }
        if fmt == "png":
            if shutil.which("rsvg-convert"):
                conv = convert_svg_to_png(svg_tmp, out_file, scale=float(scale))
                if not conv.get("ok"):
                    return {"ok": False, "gen": gen, "error": conv.get("error", "Ошибка PNG-конвертации"), "errorLine": 0}
            else:
                cmd_png = [gv_bin, "-Tpng", f"-Gbgcolor={gv_bg}", f"-Gdpi={96 * scale}", "-o", out_file, src_file]
                res2 = subprocess.run(cmd_png, capture_output=True, text=True, timeout=20)
                if res2.returncode != 0:
                    return {"ok": False, "gen": gen, "error": _clean_err(res2.stderr, res2.stdout), "errorLine": 0}
        return {
            "ok": True,
            "gen": gen,
            "engine": "graphviz",
            "gvLayout": gv_layout,
            "format": fmt,
            "outPath": out_file,
            "elapsedMs": round((time.perf_counter() - t0) * 1000, 1),
        }

    # 3. PlantUML
    if engine == "plantuml":
        puml_bin = shutil.which("plantuml")
        if not puml_bin:
            return {"ok": False, "gen": gen, "missingEngine": "plantuml", "error": "PlantUML не установлен"}
        prepared = code
        if "@startuml" not in prepared.lower() and "@startmindmap" not in prepared.lower() and "@startwbs" not in prepared.lower():
            prepared = "@startuml\n" + prepared + "\n@enduml\n"
        if theme_mode == "transparent" and "backgroundcolor" not in prepared.lower():
            prepared = re.sub(r"(@start\w+\s*\n)", r"\1skinparam backgroundColor transparent\n", prepared, count=1, flags=re.IGNORECASE)
        svg_tmp = out_file if fmt == "svg" else os.path.join(work_dir, f"{tag}_puml.svg")
        tflag = "-tsvg" if (fmt == "svg" or shutil.which("rsvg-convert")) else "-tpng"
        try:
            puml_env = os.environ.copy()
            puml_env["PLANTUML_SECURITY_PROFILE"] = "SANDBOX"
            res = subprocess.run(
                [puml_bin, "-DPLANTUML_SECURITY_PROFILE=SANDBOX", tflag, "-pipe"],
                input=prepared.encode("utf-8"),
                capture_output=True,
                env=puml_env,
                timeout=30,
            )
        except subprocess.TimeoutExpired:
            return {"ok": False, "gen": gen, "error": "Таймаут рендера PlantUML", "errorLine": 0}
        stderr_txt = res.stderr.decode("utf-8", errors="replace")
        if res.returncode != 0 or not res.stdout:
            return {
                "ok": False,
                "gen": gen,
                "error": _clean_err(stderr_txt),
                "errorLine": _extract_error_line(stderr_txt),
                "stderr": stderr_txt[:600],
            }
        target_first = svg_tmp if tflag == "-tsvg" else out_file
        with open(target_first, "wb") as fh:
            fh.write(res.stdout)
        if fmt == "png" and tflag == "-tsvg":
            conv = convert_svg_to_png(svg_tmp, out_file, scale=float(scale))
            if not conv.get("ok"):
                return {"ok": False, "gen": gen, "error": conv.get("error", "Ошибка PNG-конвертации"), "errorLine": 0}
        return {
            "ok": True,
            "gen": gen,
            "engine": "plantuml",
            "format": fmt,
            "outPath": out_file,
            "elapsedMs": round((time.perf_counter() - t0) * 1000, 1),
        }

    return {"ok": False, "gen": gen, "error": f"Неизвестный движок диаграмм: {engine}", "errorLine": 0}


# =========================================================================
# FORMULA RENDERER (Typst | LaTeX + dvisvgm + rsvg-convert)
# =========================================================================
def _sanitize_hex(col: str, fallback: str = "#ffffff") -> str:
    s = str(col or "").strip()
    if re.match(r"^#[0-9a-fA-F]{6}$", s):
        return s
    return fallback


def cmd_render_formula(opts: dict) -> dict:
    t0 = time.perf_counter()
    engine = str(opts.get("engine", "typst")).lower()  # "typst" | "latex"
    code = str(opts.get("code", "") or "").strip()
    fmt = "png" if str(opts.get("format", "svg")).lower() == "png" else "svg"
    color_hex = _sanitize_hex(opts.get("colorHex", "#ffffff"), "#ffffff")
    dpi = max(96, min(600, int(opts.get("dpi", 240))))
    gen = int(opts.get("gen", 0))
    custom_out = str(opts.get("outPath", "") or "").strip()

    if not code:
        return {"ok": False, "gen": gen, "error": "Введите формулу", "errorLine": 0}

    work_dir = _ensure_tmp_dir("formulas")
    tag = f"math_{gen}_{int(time.time() * 1000) % 100000}"
    out_file = os.path.abspath(os.path.expanduser(custom_out)) if custom_out else os.path.join(work_dir, f"{tag}.{fmt}")
    os.makedirs(os.path.dirname(out_file) or ".", exist_ok=True)

    # 1. Typst (preferred lightweight engine: typst compile --format svg|png)
    if engine == "typst":
        typst_bin = shutil.which("typst")
        if not typst_bin:
            return {"ok": False, "gen": gen, "missingEngine": "typst", "error": "Typst не установлен (sudo pacman -S typst)"}
        body = code if (code.startswith("$") and code.endswith("$")) else f"$ {code} $"
        typ_src = (
            "#set page(width: auto, height: auto, margin: 8pt, fill: none)\n"
            f'#set text(size: 18pt, fill: rgb("{color_hex}"))\n'
            f"{body}\n"
        )
        src_file = os.path.join(work_dir, f"{tag}.typ")
        atomic_write_text(src_file, typ_src)
        cmd = [typst_bin, "compile", "--format", fmt]
        if fmt == "png":
            cmd.extend(["--ppi", str(dpi)])
        cmd.extend([src_file, out_file])
        try:
            res = subprocess.run(cmd, capture_output=True, text=True, timeout=15)
        except subprocess.TimeoutExpired:
            return {"ok": False, "gen": gen, "error": "Таймаут рендера Typst", "errorLine": 0}
        if res.returncode != 0 or not os.path.isfile(out_file):
            return {
                "ok": False,
                "gen": gen,
                "error": _clean_err(res.stderr, res.stdout),
                "errorLine": _extract_error_line(res.stderr),
                "stderr": (res.stderr or "")[:600],
            }
        return {
            "ok": True,
            "gen": gen,
            "engine": "typst",
            "format": fmt,
            "outPath": out_file,
            "elapsedMs": round((time.perf_counter() - t0) * 1000, 1),
        }

    # 2. LaTeX (latex/pdflatex + dvisvgm + rsvg-convert)
    if engine == "latex":
        latex_bin = shutil.which("latex")
        dvisvgm_bin = shutil.which("dvisvgm")
        if not latex_bin or not dvisvgm_bin:
            return {
                "ok": False,
                "gen": gen,
                "missingEngine": "latex",
                "error": "LaTeX / dvisvgm не установлены (рекомендуем sudo pacman -S typst)",
            }
        hex_bare = color_hex.lstrip("#").upper()
        inner = code
        if inner.startswith("$$") and inner.endswith("$$"):
            inner = inner[2:-2].strip()
        elif inner.startswith("$") and inner.endswith("$"):
            inner = inner[1:-1].strip()
        tex_src = (
            "\\documentclass[preview,border=6pt]{standalone}\n"
            "\\usepackage{amsmath,amssymb,amsfonts,xcolor}\n"
            "\\begin{document}\n"
            f"\\color[HTML]{{{hex_bare}}}\n"
            f"\\[{inner}\\]\n"
            "\\end{document}\n"
        )
        with tempfile.TemporaryDirectory(dir=work_dir, prefix=f"{tag}_") as td:
            tex_file = os.path.join(td, "formula.tex")
            dvi_file = os.path.join(td, "formula.dvi")
            svg_file = out_file if fmt == "svg" else os.path.join(td, "formula.svg")
            atomic_write_text(tex_file, tex_src)
            tex_env = os.environ.copy()
            tex_env["openin_any"] = "p"
            tex_env["openout_any"] = "p"
            tex_env["shell_escape"] = "f"
            try:
                res = subprocess.run(
                    [latex_bin, "-no-shell-escape", "-interaction=nonstopmode", "-halt-on-error", f"-output-directory={td}", tex_file],
                    capture_output=True, text=True, env=tex_env, timeout=20,
                )
            except subprocess.TimeoutExpired:
                return {"ok": False, "gen": gen, "error": "Таймаут рендера LaTeX", "errorLine": 0}
            if res.returncode != 0 or not os.path.isfile(dvi_file):
                return {
                    "ok": False,
                    "gen": gen,
                    "error": _clean_err(res.stderr, res.stdout),
                    "errorLine": _extract_error_line(res.stdout + "\n" + res.stderr),
                    "stderr": (res.stdout or res.stderr)[:600],
                }
            try:
                res2 = subprocess.run(
                    [dvisvgm_bin, "--no-fonts", "--exact-bbox", "--scale=1.6", "-o", svg_file, dvi_file],
                    capture_output=True, text=True, timeout=15,
                )
            except subprocess.TimeoutExpired:
                return {"ok": False, "gen": gen, "error": "Таймаут рендера LaTeX", "errorLine": 0}
            if res2.returncode != 0 or not os.path.isfile(svg_file):
                return {"ok": False, "gen": gen, "error": _clean_err(res2.stderr, res2.stdout), "errorLine": 0}
            if fmt == "png":
                conv = convert_svg_to_png(svg_file, out_file, dpi=dpi)
                if not conv.get("ok"):
                    return {"ok": False, "gen": gen, "error": conv.get("error", "Ошибка конвертации PNG"), "errorLine": 0}
        return {
            "ok": True,
            "gen": gen,
            "engine": "latex",
            "format": fmt,
            "outPath": out_file,
            "elapsedMs": round((time.perf_counter() - t0) * 1000, 1),
        }

    return {"ok": False, "gen": gen, "error": f"Неизвестный движок формул: {engine}", "errorLine": 0}


def main() -> None:
    if len(sys.argv) < 3:
        print(json.dumps({"ok": False, "error": "usage"}))
        return
    cmd = sys.argv[1]
    try:
        if cmd == "--render-diagram":
            out = cmd_render_diagram(json.loads(sys.argv[2]))
        elif cmd == "--render-formula":
            out = cmd_render_formula(json.loads(sys.argv[2]))
        elif cmd == "--copy-png":
            out = copy_png_to_clipboard(sys.argv[2])
        elif cmd == "--convert-svg-png":
            svg_p = sys.argv[2]
            png_p = sys.argv[3]
            val = float(sys.argv[4]) if len(sys.argv) > 4 else 2.0
            is_dpi = (len(sys.argv) > 5 and sys.argv[5] == "dpi")
            out = convert_svg_to_png(svg_p, png_p, scale=(1.0 if is_dpi else val), dpi=(int(val) if is_dpi else 0))
        elif cmd == "--write-text":
            atomic_write_text(sys.argv[2], sys.argv[3] if len(sys.argv) > 3 else "")
            out = {"ok": True, "path": os.path.abspath(os.path.expanduser(sys.argv[2]))}
        else:
            out = {"ok": False, "error": f"unknown command: {cmd}"}
    except Exception as exc:
        out = {"ok": False, "error": str(exc)}
    print(json.dumps(out, ensure_ascii=False))


if __name__ == "__main__":
    main()
