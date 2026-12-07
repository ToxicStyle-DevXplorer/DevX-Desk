#!/usr/bin/env python3
import argparse
import json
import re
import shutil
import subprocess
from pathlib import Path

HIST_FILE = Path.home() / ".local/share/quickshell/clipboard/history.json"


def run_tesseract(image_path):
    if not shutil.which("tesseract"):
        return None, "tesseract not installed (sudo pacman -S tesseract tesseract-data-eng tesseract-data-rus)"
    for lang_args in [["-l", "rus+eng"], ["-l", "eng"], []]:
        try:
            proc = subprocess.run(
                ["tesseract", image_path, "stdout", "--psm", "6"] + lang_args,
                capture_output=True,
                text=True,
                timeout=15
            )
            if proc.returncode == 0:
                return proc.stdout.strip(), "tesseract"
        except Exception:
            continue
    return None, "tesseract failed"


def unicode_to_latex(text):
    replacements = [
        ("∫", r"\int "),
        ("∬", r"\iint "),
        ("∑", r"\sum "),
        ("∏", r"\prod "),
        ("√", r"\sqrt"),
        ("∞", r"\infty"),
        ("≤", r"\le "),
        ("≥", r"\ge "),
        ("≠", r"\ne "),
        ("≈", r"\approx "),
        ("±", r"\pm "),
        ("×", r"\times "),
        ("÷", r"\div "),
        ("·", r"\cdot "),
        ("→", r"\to "),
        ("⇒", r"\Rightarrow "),
        ("∈", r"\in "),
        ("∉", r"\notin "),
        ("⊂", r"\subset "),
        ("∪", r"\cup "),
        ("∩", r"\cap "),
        ("∀", r"\forall "),
        ("∃", r"\exists "),
        ("∂", r"\partial "),
        ("∇", r"\nabla "),
        ("α", r"\alpha"),
        ("β", r"\beta"),
        ("γ", r"\gamma"),
        ("δ", r"\delta"),
        ("ε", r"\varepsilon"),
        ("θ", r"\theta"),
        ("λ", r"\lambda"),
        ("μ", r"\mu"),
        ("π", r"\pi"),
        ("σ", r"\sigma"),
        ("φ", r"\varphi"),
        ("ω", r"\omega"),
        ("Ω", r"\Omega"),
        ("Δ", r"\Delta"),
    ]
    out = text
    for src, dst in replacements:
        out = out.replace(src, dst)
    out = re.sub(r"[ \t]+", " ", out)
    return out.strip()


def run_latex_ocr(image_path):
    try:
        from rapid_latex_ocr import LatexOCR
        model = LatexOCR()
        res, _ = model(image_path)
        if res and res.strip():
            return res.strip(), "rapid-latex-ocr"
    except Exception:
        pass

    try:
        from PIL import Image
        from pix2tex.cli import LatexOCR
        model = LatexOCR()
        res = model(Image.open(image_path))
        if res and res.strip():
            return res.strip(), "pix2tex"
    except Exception:
        pass

    txt, err = run_tesseract(image_path)
    if txt is not None:
        return unicode_to_latex(txt), "tesseract-math"
    return None, err


def update_cached_ocr(item_id, mode, result):
    if not item_id or not HIST_FILE.exists():
        return
    try:
        items = json.loads(HIST_FILE.read_text(encoding="utf-8"))
        for it in items:
            if it.get("id") == item_id:
                if mode == "latex":
                    it["ocrLatex"] = result
                else:
                    it["ocrText"] = result
                break
        tmp = HIST_FILE.with_suffix(".tmp")
        tmp.write_text(json.dumps(items, ensure_ascii=False, indent=2), encoding="utf-8")
        tmp.replace(HIST_FILE)
    except Exception:
        pass


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--image", required=True)
    parser.add_argument("--mode", choices=["text", "latex"], default="text")
    parser.add_argument("--id", default="")
    args = parser.parse_args()

    img = Path(args.image)
    if not img.exists():
        print(json.dumps({"ok": False, "engine": "none", "result": "Image file not found"}))
        return

    if args.mode == "latex":
        res, engine = run_latex_ocr(str(img))
    else:
        res, engine = run_tesseract(str(img))

    if res is None:
        print(json.dumps({"ok": False, "engine": engine, "result": engine}))
        return

    update_cached_ocr(args.id, args.mode, res)
    print(json.dumps({"ok": True, "engine": engine, "result": res}, ensure_ascii=False))


if __name__ == "__main__":
    main()
