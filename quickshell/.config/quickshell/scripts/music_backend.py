#!/usr/bin/env python3
"""
DevX Music Player Backend (devx-musicplayer)
- Library scanner with incremental cache (~/.cache/devx-music/library_index.json)
- Universal metadata, BPM, cover extraction & caching
- Universal synchronized/word/plain lyrics extractor (FLAC, MP4/M4A/ALAC, MP3 SYLT/USLT,
  OGG/Opus, WAV/AIFF, APE/WavPack, WMA, MKV/WebM + sidecar .elrc/.lrc/.srt/.vtt/.ass)
- 160-bar waveform peak generator via ffmpeg + array (no numpy required)
- Export .lrc with user offset
- Event-driven mpv JSON IPC bridge (--daemon) using observe_property (0% polling)
"""

import argparse
import array
import base64
import hashlib
import json
import math
import os
import re
import select
import shutil
import signal
import socket
import subprocess
import sys
import threading
import time
import urllib.parse
import urllib.request
from pathlib import Path

try:
    import mutagen
    from mutagen.id3 import ID3
    from mutagen.flac import FLAC
    from mutagen.mp4 import MP4
    from mutagen.oggvorbis import OggVorbis
    from mutagen.oggopus import OggOpus
    from mutagen.apev2 import APEv2
    from mutagen.asf import ASF
    HAS_MUTAGEN = True
except Exception:
    HAS_MUTAGEN = False

HOME = Path.home()
CACHE_ROOT = HOME / ".cache" / "devx-music"
COVER_CACHE = CACHE_ROOT / "covers"
LYRICS_CACHE = CACHE_ROOT / "lyrics"
WAVE_CACHE = CACHE_ROOT / "wave"
INDEX_CACHE = CACHE_ROOT / "library_index.json"
MPV_SOCK = "/tmp/devx-music-mpv.sock"

AUDIO_EXTS = {
    ".flac", ".mp3", ".m4a", ".mp4", ".m4v", ".alac", ".ogg", ".opus",
    ".wav", ".aiff", ".aif", ".wv", ".ape", ".wma", ".mkv", ".webm", ".aac"
}
VIDEO_EXTS = {".mp4", ".m4v", ".mkv", ".webm"}
COVER_NAMES = ("cover", "folder", "front", "album", "artwork", "thumb")
COVER_EXTS = (".jpg", ".jpeg", ".png", ".webp")
ENCODINGS = ("utf-8-sig", "utf-8", "utf-16", "shift_jis", "cp1251", "latin-1")

LRC_TS_RE = re.compile(r"\[(\d{1,2}):(\d{2})(?:[:.](\d{1,3}))?\]|\[(\d{1,2}):(\d{2}):(\d{2})(?:[:.](\d{1,3}))?\]")
WORD_TS_RE = re.compile(r"<(\d{1,2}):(\d{2})(?:[:.](\d{1,3}))?>")
META_TAG_RE = re.compile(r"^\s*\[(ti|ar|al|by|re|ve|length|au|lr):([^\]]*)\]\s*$", re.IGNORECASE)
OFFSET_TAG_RE = re.compile(r"^\s*\[offset:\s*([+-]?\d+)\s*\]\s*$", re.IGNORECASE)
HTML_ASS_TAG_RE = re.compile(r"\{\\[^}]*\}|<[^>]+>")


def ensure_dirs():
    for d in (CACHE_ROOT, COVER_CACHE, LYRICS_CACHE, WAVE_CACHE):
        d.mkdir(parents=True, exist_ok=True)


def sha1_str(s: str) -> str:
    return hashlib.sha1(s.encode("utf-8", "ignore")).hexdigest()


def decode_bytes(raw: bytes) -> str:
    if not raw:
        return ""
    for enc in ENCODINGS:
        try:
            return raw.decode(enc)
        except Exception:
            continue
    return raw.decode("utf-8", "replace")


def read_text_file(p: Path) -> str:
    try:
        return decode_bytes(p.read_bytes())
    except Exception:
        return ""


def parse_frac_ms(frac: str | None) -> int:
    if not frac:
        return 0
    if len(frac) == 1:
        return int(frac) * 100
    if len(frac) == 2:
        return int(frac) * 10
    return int(frac[:3])


def ts_to_ms(h: int, m: int, s: int, ms: int) -> int:
    return ((h * 3600) + (m * 60) + s) * 1000 + ms


def parse_lrc_or_plain(text: str) -> tuple[str, int, list[dict]]:
    """
    Returns (mode, file_offset_ms, lines)
    mode: 'word' | 'line' | 'plain' | 'none'
    """
    if not text or not text.strip():
        return "none", 0, []

    file_offset = 0
    raw_entries: list[tuple[int, str, list[dict]]] = []
    plain_lines: list[str] = []
    has_word_ts = False

    for raw_line in text.replace("\r\n", "\n").replace("\r", "\n").split("\n"):
        line = raw_line.strip()
        if not line:
            continue
        m_off = OFFSET_TAG_RE.match(line)
        if m_off:
            try:
                file_offset = int(m_off.group(1))
            except Exception:
                pass
            continue
        if META_TAG_RE.match(line):
            continue

        matches = list(LRC_TS_RE.finditer(line))
        if matches:
            timestamps = []
            for m in matches:
                if m.group(1) is not None:
                    t = ts_to_ms(0, int(m.group(1)), int(m.group(2)), parse_frac_ms(m.group(3)))
                else:
                    t = ts_to_ms(int(m.group(4)), int(m.group(5)), int(m.group(6)), parse_frac_ms(m.group(7)))
                timestamps.append(t)
            body = LRC_TS_RE.sub("", line).strip()

            # Check Enhanced LRC word timestamps <mm:ss.xx>
            words = []
            w_matches = list(WORD_TS_RE.finditer(body))
            if w_matches:
                has_word_ts = True
                clean_parts = []
                for idx, wm in enumerate(w_matches):
                    wt = ts_to_ms(0, int(wm.group(1)), int(wm.group(2)), parse_frac_ms(wm.group(3)))
                    seg_start = wm.end()
                    seg_end = w_matches[idx + 1].start() if idx + 1 < len(w_matches) else len(body)
                    w_txt = body[seg_start:seg_end]
                    if w_txt:
                        words.append({"tMs": wt, "endMs": 0, "text": w_txt})
                        clean_parts.append(w_txt)
                # Fill word endMs
                for i in range(len(words)):
                    if i + 1 < len(words):
                        words[i]["endMs"] = max(words[i]["tMs"] + 80, words[i + 1]["tMs"])
                    else:
                        words[i]["endMs"] = words[i]["tMs"] + 900
                body_clean = "".join(clean_parts).strip()
            else:
                body_clean = body

            for t in timestamps:
                shifted_words = []
                if words:
                    delta = t - timestamps[0]
                    for w in words:
                        shifted_words.append({
                            "tMs": max(0, w["tMs"] + delta),
                            "endMs": max(0, w["endMs"] + delta),
                            "text": w["text"],
                        })
                raw_entries.append((t, body_clean, shifted_words))
        else:
            plain_lines.append(line)

    if raw_entries:
        raw_entries.sort(key=lambda x: x[0])
        merged: list[dict] = []
        for t, txt, words in raw_entries:
            # Merge bilingual/translation lines within 80ms
            if merged and abs(t - merged[-1]["tMs"]) <= 80:
                if txt and txt != merged[-1]["text"]:
                    if not merged[-1]["text"]:
                        merged[-1]["text"] = txt
                        if words and not merged[-1]["words"]:
                            merged[-1]["words"] = words
                    elif not merged[-1]["altText"]:
                        merged[-1]["altText"] = txt
                    else:
                        merged[-1]["altText"] += " / " + txt
                continue
            merged.append({
                "tMs": max(0, t),
                "endMs": 0,
                "text": txt,
                "altText": "",
                "words": words,
            })

        # Compute line endMs
        for i in range(len(merged)):
            if i + 1 < len(merged):
                merged[i]["endMs"] = max(merged[i]["tMs"] + 250, merged[i + 1]["tMs"])
            else:
                merged[i]["endMs"] = merged[i]["tMs"] + 4500
            if merged[i]["words"]:
                last_w = merged[i]["words"][-1]
                last_w["endMs"] = max(last_w["tMs"] + 150, merged[i]["endMs"])

        # Remove trailing pure-empty markers if there are lyrics, keep instrumental markers as ""
        mode = "word" if has_word_ts else "line"
        return mode, file_offset, merged

    if plain_lines:
        lines = [{"tMs": 0, "endMs": 0, "text": ln, "altText": "", "words": []} for ln in plain_lines]
        return "plain", 0, lines

    return "none", 0, []


def parse_srt_vtt(text: str) -> list[dict]:
    if not text:
        return []
    ts_re = re.compile(
        r"(\d{1,2}):(\d{2}):(\d{2})[,.](\d{1,3})\s*-->\s*(\d{1,2}):(\d{2}):(\d{2})[,.](\d{1,3})"
        r"|(\d{1,2}):(\d{2})[,.](\d{1,3})\s*-->\s*(\d{1,2}):(\d{2})[,.](\d{1,3})"
    )
    blocks = re.split(r"\r?\n\r?\n+", text.strip())
    entries = []
    for blk in blocks:
        lines = [ln.strip() for ln in blk.splitlines() if ln.strip()]
        if not lines:
            continue
        m = None
        start_idx = 0
        for idx, ln in enumerate(lines[:3]):
            m = ts_re.search(ln)
            if m:
                start_idx = idx + 1
                break
        if not m:
            continue
        if m.group(1) is not None:
            t0 = ts_to_ms(int(m.group(1)), int(m.group(2)), int(m.group(3)), parse_frac_ms(m.group(4)))
            t1 = ts_to_ms(int(m.group(5)), int(m.group(6)), int(m.group(7)), parse_frac_ms(m.group(8)))
        else:
            t0 = ts_to_ms(0, int(m.group(9)), int(m.group(10)), parse_frac_ms(m.group(11)))
            t1 = ts_to_ms(0, int(m.group(12)), int(m.group(13)), parse_frac_ms(m.group(14)))
        txt_lines = [HTML_ASS_TAG_RE.sub("", ln).strip() for ln in lines[start_idx:]]
        txt_lines = [ln for ln in txt_lines if ln]
        if not txt_lines:
            continue
        main_txt = txt_lines[0]
        alt_txt = " ".join(txt_lines[1:]) if len(txt_lines) > 1 else ""
        entries.append({
            "tMs": t0,
            "endMs": max(t0 + 250, t1),
            "text": main_txt,
            "altText": alt_txt,
            "words": [],
        })
    entries.sort(key=lambda x: x["tMs"])
    return entries


def parse_ass(text: str) -> list[dict]:
    if not text:
        return []
    entries = []
    for ln in text.splitlines():
        if not ln.startswith("Dialogue:"):
            continue
        parts = ln.split(",", 9)
        if len(parts) < 10:
            continue
        def _ass_t(s: str) -> int:
            m = re.match(r"(\d+):(\d{2}):(\d{2})[.](\d{1,3})", s.strip())
            if not m:
                return 0
            return ts_to_ms(int(m.group(1)), int(m.group(2)), int(m.group(3)), parse_frac_ms(m.group(4)))
        t0 = _ass_t(parts[1])
        t1 = _ass_t(parts[2])
        raw = parts[9].replace("\\N", "\n").replace("\\n", "\n")
        clean_lines = [HTML_ASS_TAG_RE.sub("", x).strip() for x in raw.split("\n")]
        clean_lines = [x for x in clean_lines if x]
        if not clean_lines:
            continue
        entries.append({
            "tMs": t0,
            "endMs": max(t0 + 250, t1),
            "text": clean_lines[0],
            "altText": " ".join(clean_lines[1:]) if len(clean_lines) > 1 else "",
            "words": [],
        })
    entries.sort(key=lambda x: x["tMs"])
    return entries


def find_case_insensitive_sidecar(track: Path, suffixes: tuple[str, ...]) -> Path | None:
    stem_low = track.stem.lower()
    parent = track.parent
    try:
        for child in parent.iterdir():
            if not child.is_file():
                continue
            name_low = child.name.lower()
            for suf in suffixes:
                if name_low == stem_low + suf:
                    return child
    except Exception:
        pass
    return None


def ffprobe_info(path: Path) -> dict:
    try:
        out = subprocess.check_output(
            ["ffprobe", "-v", "error", "-print_format", "json", "-show_format", "-show_streams", str(path)],
            stderr=subprocess.DEVNULL,
            timeout=6,
        )
        return json.loads(out.decode("utf-8", "replace"))
    except Exception:
        return {}


def parse_sylt_frame(frame, sample_rate: int = 44100) -> list[dict]:
    """Parse ID3 SYLT (synchronised lyrics) into line/word entries."""
    pairs = getattr(frame, "text", None) or []
    fmt = getattr(frame, "format", 2)  # 2 = ms, 1 = MPEG frames
    if not pairs:
        return []
    lines: list[dict] = []
    cur_words: list[dict] = []
    cur_start: int | None = None

    def to_ms(ts: int) -> int:
        if fmt == 2:
            return int(ts)
        # MPEG-1 Layer III frame = 1152 samples
        fps = (sample_rate / 1152.0) if sample_rate > 0 else 38.28125
        return int((ts / fps) * 1000.0)

    def flush_line(next_t: int | None = None):
        nonlocal cur_words, cur_start
        if not cur_words:
            return
        text_joined = "".join(w["text"] for w in cur_words).strip()
        if text_joined:
            for i in range(len(cur_words)):
                if i + 1 < len(cur_words):
                    cur_words[i]["endMs"] = max(cur_words[i]["tMs"] + 80, cur_words[i + 1]["tMs"])
                else:
                    cur_words[i]["endMs"] = max(cur_words[i]["tMs"] + 250, next_t or (cur_words[i]["tMs"] + 1500))
            end_ms = next_t if (next_t and next_t > (cur_start or 0)) else ((cur_start or 0) + 3500)
            lines.append({
                "tMs": cur_start or 0,
                "endMs": end_ms,
                "text": text_joined,
                "altText": "",
                "words": cur_words if len(cur_words) > 1 else [],
            })
        cur_words = []
        cur_start = None

    for txt, raw_ts in pairs:
        t_ms = max(0, to_ms(raw_ts))
        piece = str(txt)
        if "\n" in piece or "\r" in piece:
            parts = re.split(r"\r?\n|\r", piece)
            for idx, p in enumerate(parts):
                if idx > 0:
                    flush_line(t_ms)
                if p:
                    if cur_start is None:
                        cur_start = t_ms
                    cur_words.append({"tMs": t_ms, "endMs": t_ms + 300, "text": p})
        else:
            if cur_start is None:
                cur_start = t_ms
            cur_words.append({"tMs": t_ms, "endMs": t_ms + 300, "text": piece})
    flush_line(None)
    return lines


def extract_embedded_lyrics_candidates(path: Path) -> list[dict]:
    """
    Returns ordered list of candidate dicts:
    { "id": str, "synced_hint": bool, "mode": str, "fileOffsetMs": int, "lines": list }
    """
    ext = path.suffix.lower()
    candidates: list[dict] = []
    seen_ids: set[str] = set()

    def add_text_candidate(src_id: str, raw_text: str, synced_hint: bool = False):
        if not raw_text or not raw_text.strip() or src_id in seen_ids:
            return
        mode, f_off, lines = parse_lrc_or_plain(raw_text)
        if mode != "none" and lines:
            seen_ids.add(src_id)
            candidates.append({
                "id": src_id,
                "synced_hint": synced_hint or (mode in ("word", "line")),
                "mode": mode,
                "fileOffsetMs": f_off,
                "lines": lines,
            })

    if HAS_MUTAGEN:
        try:
            mf = mutagen.File(str(path))
        except Exception:
            mf = None

        if mf is not None and mf.tags is not None:
            tags = mf.tags
            sr = getattr(getattr(mf, "info", None), "sample_rate", 44100) or 44100

            # 1) ID3 (MP3 / WAV / AIFF)
            if isinstance(tags, ID3) or ext in (".mp3", ".wav", ".aiff", ".aif"):
                try:
                    for key in list(tags.keys()):
                        if key.startswith("SYLT"):
                            sylt_lines = parse_sylt_frame(tags[key], sr)
                            if sylt_lines:
                                has_words = any(len(x.get("words", [])) > 1 for x in sylt_lines)
                                cid = f"{ext.lstrip('.')}:SYLT"
                                if cid not in seen_ids:
                                    seen_ids.add(cid)
                                    candidates.append({
                                        "id": cid,
                                        "synced_hint": True,
                                        "mode": "word" if has_words else "line",
                                        "fileOffsetMs": 0,
                                        "lines": sylt_lines,
                                    })
                    for key in list(tags.keys()):
                        if key.startswith("USLT"):
                            fr = tags[key]
                            txt = getattr(fr, "text", "") or str(fr)
                            add_text_candidate(f"{ext.lstrip('.')}:{key}", txt)
                    for key in list(tags.keys()):
                        if key.upper() in ("TXXX:SYNCEDLYRICS", "TXXX:LYRICS", "TXXX:UNSYNCEDLYRICS"):
                            fr = tags[key]
                            vals = getattr(fr, "text", []) or []
                            txt = "\n".join(str(v) for v in vals)
                            add_text_candidate(f"{ext.lstrip('.')}:{key}", txt, "SYNCED" in key.upper())
                except Exception:
                    pass

            # 2) MP4 / M4A / ALAC
            elif isinstance(mf, MP4) or ext in (".mp4", ".m4a", ".m4v", ".alac"):
                try:
                    for atom in (
                        "----:com.apple.iTunes:SYNCEDLYRICS",
                        "----:com.apple.iTunes:LRC",
                        "\xa9lyr",
                        "----:com.apple.iTunes:LYRICS",
                        "----:com.apple.iTunes:UNSYNCEDLYRICS",
                    ):
                        if atom in tags:
                            vals = tags[atom]
                            if not isinstance(vals, list):
                                vals = [vals]
                            parts = []
                            for v in vals:
                                if isinstance(v, (bytes, bytearray)):
                                    parts.append(decode_bytes(bytes(v)))
                                else:
                                    parts.append(str(v))
                            label = "mp4:©lyr" if atom == "\xa9lyr" else f"mp4:{atom.split(':')[-1]}"
                            add_text_candidate(label, "\n".join(parts), "SYNCED" in atom or "LRC" in atom)
                except Exception:
                    pass

            # 3) FLAC / OGG / Opus (Vorbis comments)
            elif isinstance(mf, (FLAC, OggVorbis, OggOpus)) or ext in (".flac", ".ogg", ".opus"):
                try:
                    tag_map = {k.upper(): v for k, v in tags.items()}
                    for k in ("SYNCEDLYRICS", "LYRICS", "LYRIC", "ITUNESLYRICS", "UNSYNCEDLYRICS", "UNSYNCED LYRICS"):
                        if k in tag_map:
                            v = tag_map[k]
                            txt = "\n".join(str(x) for x in v) if isinstance(v, list) else str(v)
                            add_text_candidate(f"{ext.lstrip('.')}:{k}", txt, k == "SYNCEDLYRICS")
                except Exception:
                    pass

            # 4) WMA / ASF
            elif isinstance(mf, ASF) or ext == ".wma":
                try:
                    for k in ("WM/Lyrics_Synchronised", "WM/Lyrics"):
                        if k in tags:
                            vals = tags[k]
                            txt = "\n".join(str(v) for v in vals)
                            add_text_candidate(f"wma:{k}", txt, "Synchronised" in k)
                except Exception:
                    pass

            # 5) APE / WavPack / generic dict tags
            else:
                try:
                    for k in list(tags.keys()):
                        ku = str(k).upper()
                        if "LYRIC" in ku:
                            v = tags[k]
                            txt = "\n".join(str(x) for x in v) if isinstance(v, list) else str(v)
                            add_text_candidate(f"{ext.lstrip('.')}:{k}", txt, "SYNCED" in ku)
                except Exception:
                    pass

    # Fallback / supplement via ffprobe tags & embedded subtitle streams
    if not candidates or ext in VIDEO_EXTS or not HAS_MUTAGEN:
        info = ffprobe_info(path)
        fmt_tags = (info.get("format", {}) or {}).get("tags", {}) or {}
        for k, v in fmt_tags.items():
            ku = k.upper()
            if "LYRIC" in ku or ku in ("©LYR", "USLT", "SYLT"):
                add_text_candidate(f"{ext.lstrip('.')}:{k}", str(v), "SYNCED" in ku)

        # Embedded subtitle streams (mov_text / tx3g / subrip / webvtt / ass / ssa)
        streams = info.get("streams", []) or []
        sub_codecs = {"mov_text", "tx3g", "subrip", "srt", "webvtt", "ass", "ssa", "text"}
        sub_idx = 0
        for st in streams:
            if st.get("codec_type") == "subtitle":
                cname = (st.get("codec_name") or "").lower()
                if cname in sub_codecs:
                    cid = f"{ext.lstrip('.')}:sub({cname})"
                    if cid not in seen_ids:
                        try:
                            raw_srt = subprocess.check_output(
                                ["ffmpeg", "-v", "error", "-i", str(path), "-map", f"0:s:{sub_idx}", "-f", "srt", "-"],
                                stderr=subprocess.DEVNULL,
                                timeout=8,
                            )
                            s_lines = parse_srt_vtt(decode_bytes(raw_srt))
                            if s_lines:
                                seen_ids.add(cid)
                                candidates.append({
                                    "id": cid,
                                    "synced_hint": True,
                                    "mode": "line",
                                    "fileOffsetMs": 0,
                                    "lines": s_lines,
                                })
                        except Exception:
                            pass
                sub_idx += 1

    return candidates


def clean_query_text(s: str) -> str:
    if not s:
        return ""
    out = s.replace("_", " ").strip()
    out = re.sub(r"^\s*\d{1,3}\s*[-._)]\s*", "", out)
    out = re.sub(
        r"\s*[\(\[][^\)\]]*(?:official|video|audio|lyrics?|hd|4k|mv|visualizer|parody|animation|slowed|reverb|sped\s*up|nightcore|remaster|hd|hq|explicit|clean|version|edit)[^\)\]]*[\)\]]",
        "",
        out,
        flags=re.IGNORECASE,
    )
    out = re.sub(r"\s+(?:feat\.?|ft\.?)\s+.*$", "", out, flags=re.IGNORECASE)
    out = re.sub(r"\s+\b(?:XL|MV|HD|HQ)\b\s*$", "", out, flags=re.IGNORECASE)
    out = re.sub(r"\s+", " ", out).strip(" -–—|")
    return out


def _http_get_json(url: str, timeout: float = 4.0):
    req = urllib.request.Request(
        url,
        headers={
            "User-Agent": "DevX-MusicPlayer/1.0 (https://github.com/ToxicStyle-DevXplorer/DevX-Desk)",
            "Accept": "application/json",
        },
    )
    with urllib.request.urlopen(req, timeout=timeout) as resp:
        if resp.status == 200:
            return json.loads(resp.read().decode("utf-8", "replace"))
    return None


def _plain_to_auto_timed(plain_lines: list[dict], duration_ms: int) -> list[dict]:
    """Distribute plain lyrics evenly across track duration so all lyric animations work."""
    n = len(plain_lines)
    if n == 0 or duration_ms <= 8000:
        return []
    intro = min(12000, int(duration_ms * 0.06))
    outro = min(10000, int(duration_ms * 0.05))
    usable = max(4000, duration_ms - intro - outro)
    step = usable / float(n)
    out = []
    for i, ln in enumerate(plain_lines):
        t0 = int(intro + i * step)
        t1 = int(intro + (i + 1) * step)
        out.append({
            "tMs": t0,
            "endMs": max(t0 + 400, t1),
            "text": ln.get("text", ""),
            "altText": ln.get("altText", ""),
            "words": [],
        })
    return out


def fetch_online_lyrics_candidates(artist: str, title: str, album: str, duration_ms: int, custom_query: str = "") -> list[dict]:
    candidates: list[dict] = []
    seen_ids: set[str] = set()
    dur_sec = int(round(duration_ms / 1000.0)) if duration_ms > 0 else 0

    raw_artist = "" if (not artist or artist.lower() == "unknown artist") else artist.strip()
    raw_title = (title or "").strip()
    c_artist = clean_query_text(raw_artist)
    c_title = clean_query_text(raw_title)

    def add_lrclib_item(item: dict, tag_prefix: str = "lrclib"):
        if not isinstance(item, dict):
            return
        synced_raw = (item.get("syncedLyrics") or "").strip()
        plain_raw = (item.get("plainLyrics") or "").strip()
        if synced_raw:
            mode, f_off, lines = parse_lrc_or_plain(synced_raw)
            cid = f"{tag_prefix}:synced"
            if mode != "none" and lines and cid not in seen_ids:
                seen_ids.add(cid)
                candidates.append({"id": cid, "mode": mode, "fileOffsetMs": f_off, "lines": lines})
        if plain_raw:
            _, _, p_lines = parse_lrc_or_plain(plain_raw)
            if p_lines:
                if duration_ms > 8000:
                    auto_cid = f"{tag_prefix}:auto"
                    if auto_cid not in seen_ids:
                        seen_ids.add(auto_cid)
                        candidates.append({
                            "id": auto_cid,
                            "mode": "line",
                            "fileOffsetMs": 0,
                            "lines": _plain_to_auto_timed(p_lines, duration_ms),
                        })
                plain_cid = f"{tag_prefix}:plain"
                if plain_cid not in seen_ids:
                    seen_ids.add(plain_cid)
                    candidates.append({"id": plain_cid, "mode": "plain", "fileOffsetMs": 0, "lines": p_lines})

    # 1. Exact LRCLIB /api/get (when not using custom free-text query)
    if not custom_query and c_artist and c_title:
        params = {"artist_name": c_artist, "track_name": c_title}
        if album:
            params["album_name"] = album
        if dur_sec > 0:
            params["duration"] = str(dur_sec)
        try:
            data = _http_get_json("https://lrclib.net/api/get?" + urllib.parse.urlencode(params), timeout=3.5)
            if data:
                add_lrclib_item(data, "lrclib")
        except Exception:
            pass

    # 2. LRCLIB /api/search cascade (picks best synced + closest duration)
    if not any(c["id"] == "lrclib:synced" for c in candidates):
        queries: list[str] = []
        if custom_query.strip():
            queries.append(custom_query.strip())
        else:
            for q in (
                f"{c_artist} {c_title}".strip(),
                f"{raw_artist} {raw_title}".strip(),
                c_title,
                raw_title.replace("_", " ").strip(),
            ):
                if q and len(q) >= 3 and q not in queries:
                    # Skip pure numeric telegram IDs like "2 5321232504265416127"
                    if re.fullmatch(r"[\d\s_-]+", q):
                        continue
                    queries.append(q)

        for q in queries[:3]:
            try:
                arr = _http_get_json("https://lrclib.net/api/search?" + urllib.parse.urlencode({"q": q}), timeout=4.0)
                if not isinstance(arr, list) or not arr:
                    continue

                def score_item(it: dict) -> float:
                    sc = 0.0
                    if it.get("syncedLyrics"):
                        sc += 100.0
                    elif it.get("plainLyrics"):
                        sc += 40.0
                    else:
                        return -999.0
                    if dur_sec > 0 and isinstance(it.get("duration"), (int, float)):
                        diff = abs(float(it["duration"]) - dur_sec)
                        sc -= min(60.0, diff * 1.2)
                    if c_artist and c_artist.lower() in str(it.get("artistName", "")).lower():
                        sc += 25.0
                    if c_title and c_title.lower() in str(it.get("trackName", "")).lower():
                        sc += 25.0
                    return sc

                best = max(arr, key=score_item)
                if score_item(best) > -100:
                    add_lrclib_item(best, "lrclib")
                    if any(c["id"] == "lrclib:synced" for c in candidates):
                        break
            except Exception:
                continue

    # 3. Fallback: lyrics.ovh (plain -> auto-timed + plain)
    if not candidates:
        q_artist = c_artist
        q_title = c_title
        if custom_query.strip() and " - " in custom_query:
            parts = custom_query.split(" - ", 1)
            q_artist, q_title = parts[0].strip(), parts[1].strip()
        if q_artist and q_title:
            try:
                url = f"https://api.lyrics.ovh/v1/{urllib.parse.quote(q_artist)}/{urllib.parse.quote(q_title)}"
                data = _http_get_json(url, timeout=3.5)
                raw_txt = (data or {}).get("lyrics") or ""
                if raw_txt.strip():
                    _, _, p_lines = parse_lrc_or_plain(raw_txt)
                    if p_lines:
                        if duration_ms > 8000:
                            candidates.append({
                                "id": "ovh:auto",
                                "mode": "line",
                                "fileOffsetMs": 0,
                                "lines": _plain_to_auto_timed(p_lines, duration_ms),
                            })
                        candidates.append({"id": "ovh:plain", "mode": "plain", "fileOffsetMs": 0, "lines": p_lines})
            except Exception:
                pass

    return candidates


def _lookup_track_meta(p: Path) -> tuple[str, str, str, int]:
    """Fast lookup of (artist, title, album, durationMs) from index cache or probe."""
    ps = str(p)
    if INDEX_CACHE.exists():
        try:
            idx = json.loads(INDEX_CACHE.read_text("utf-8"))
            for item in idx.get("tracks", []):
                if item.get("path") == ps:
                    return (
                        item.get("artist", ""),
                        item.get("title", p.stem),
                        item.get("album", ""),
                        int(item.get("durationMs", 0) or 0),
                    )
        except Exception:
            pass
    try:
        pr = probe_track(p)
        return pr.get("artist", ""), pr.get("title", p.stem), pr.get("album", ""), int(pr.get("durationMs", 0) or 0)
    except Exception:
        return "", p.stem, "", 0


def get_lyrics(path_str: str, preferred_source: str = "", force_online: bool = False, custom_query: str = "") -> dict:
    ensure_dirs()
    p = Path(path_str)
    if not p.exists():
        return {"ok": False, "mode": "none", "source": "", "availableSources": [], "fileOffsetMs": 0, "lines": []}

    st = p.stat()
    sc_mtimes = []
    for suf in (".elrc", ".synced.lrc", ".lrc", ".srt", ".vtt", ".ass"):
        sc = find_case_insensitive_sidecar(p, (suf,))
        if sc:
            try:
                sc_mtimes.append(f"{sc.name}:{sc.stat().st_mtime_ns}")
            except Exception:
                pass
    cache_key = sha1_str(f"{p}|{st.st_size}|{st.st_mtime_ns}|{preferred_source}|{'|'.join(sc_mtimes)}|v2")
    cache_file = LYRICS_CACHE / f"{cache_key}.json"
    if cache_file.exists() and not force_online and not custom_query:
        try:
            cached = json.loads(cache_file.read_text("utf-8"))
            # Don't stick forever on an empty 'none' cache (5 min TTL)
            if cached.get("mode") != "none" or (time.time() - cache_file.stat().st_mtime) < 300:
                return cached
        except Exception:
            pass

    ordered: list[dict] = []

    # 1. External Enhanced LRC
    elrc = find_case_insensitive_sidecar(p, (".elrc", ".synced.lrc"))
    if elrc:
        mode, f_off, lines = parse_lrc_or_plain(read_text_file(elrc))
        if mode != "none" and lines:
            ordered.append({"id": f"sidecar:{elrc.suffix.lower()}", "mode": mode, "fileOffsetMs": f_off, "lines": lines})

    # 2. External LRC
    lrc = find_case_insensitive_sidecar(p, (".lrc",))
    if lrc and (not elrc or lrc != elrc):
        mode, f_off, lines = parse_lrc_or_plain(read_text_file(lrc))
        if mode != "none" and lines:
            ordered.append({"id": "sidecar:.lrc", "mode": mode, "fileOffsetMs": f_off, "lines": lines})

    # 3. External SRT / VTT / ASS
    for suf in (".srt", ".vtt", ".ass"):
        sc = find_case_insensitive_sidecar(p, (suf,))
        if sc:
            raw = read_text_file(sc)
            s_lines = parse_ass(raw) if suf == ".ass" else parse_srt_vtt(raw)
            if s_lines:
                ordered.append({"id": f"sidecar:{suf}", "mode": "line", "fileOffsetMs": 0, "lines": s_lines})

    # 4 & 5. Embedded tags & container subtitles
    emb = extract_embedded_lyrics_candidates(p)
    emb_synced = [c for c in emb if c["mode"] in ("word", "line") and ":sub(" not in c["id"]]
    emb_subs = [c for c in emb if ":sub(" in c["id"]]
    emb_plain = [c for c in emb if c["mode"] == "plain"]
    ordered.extend(emb_synced)
    ordered.extend(emb_subs)

    # 6. Online lookup (LRCLIB + lyrics.ovh) whenever we don't have synced lyrics yet OR forced/custom query
    has_local_synced = len(ordered) > 0
    if not has_local_synced or force_online or custom_query or preferred_source.startswith(("lrclib:", "ovh:")):
        artist, title, album, dur_ms = _lookup_track_meta(p)
        online = fetch_online_lyrics_candidates(artist, title, album, dur_ms, custom_query)
        online_synced = [c for c in online if c["id"] == "lrclib:synced"]
        online_other = [c for c in online if c["id"] != "lrclib:synced"]
        # Online synced lyrics beat unsynced plain tags!
        ordered.extend(online_synced)
        ordered.extend(emb_plain)
        ordered.extend(online_other)
    else:
        ordered.extend(emb_plain)

    # If user explicitly typed a custom query, prioritize the online hit!
    if custom_query:
        ordered.sort(key=lambda c: 0 if c["id"].startswith(("lrclib:", "ovh:")) else 1)

    avail = [c["id"] for c in ordered]
    chosen = None
    if preferred_source and not custom_query:
        for c in ordered:
            if c["id"] == preferred_source:
                chosen = c
                break
    if chosen is None and ordered:
        chosen = ordered[0]

    if chosen:
        res = {
            "ok": True,
            "mode": chosen["mode"],
            "source": chosen["id"],
            "availableSources": avail,
            "fileOffsetMs": chosen["fileOffsetMs"],
            "lines": chosen["lines"],
        }
    else:
        res = {
            "ok": True,
            "mode": "none",
            "source": "",
            "availableSources": [],
            "fileOffsetMs": 0,
            "lines": [],
        }

    try:
        tmp = cache_file.with_suffix(".tmp")
        tmp.write_text(json.dumps(res, ensure_ascii=False), encoding="utf-8")
        tmp.replace(cache_file)
    except Exception:
        pass
    return res


def format_lrc_ts(ms: int) -> str:
    ms = max(0, int(ms))
    m = ms // 60000
    s = (ms % 60000) // 1000
    cs = (ms % 1000) // 10
    return f"[{m:02d}:{s:02d}.{cs:02d}]"


def export_lrc(path_str: str, offset_ms: int = 0, preferred_source: str = "") -> dict:
    p = Path(path_str)
    data = get_lyrics(path_str, preferred_source)
    if not data.get("ok") or data.get("mode") == "none" or not data.get("lines"):
        return {"ok": False, "error": "No lyrics to export"}
    out_path = p.with_suffix(".lrc")
    total_off = int(data.get("fileOffsetMs", 0)) + int(offset_ms)
    out_lines = []
    if data["mode"] in ("word", "line"):
        for ln in data["lines"]:
            t = max(0, int(ln["tMs"]) + total_off)
            if ln.get("words"):
                w_str = "".join(
                    f"<{max(0, w['tMs'] + total_off) // 60000:02d}:"
                    f"{(max(0, w['tMs'] + total_off) % 60000) // 1000:02d}."
                    f"{(max(0, w['tMs'] + total_off) % 1000) // 10:02d}>{w['text']}"
                    for w in ln["words"]
                )
                out_lines.append(f"{format_lrc_ts(t)}{w_str}")
            else:
                out_lines.append(f"{format_lrc_ts(t)}{ln.get('text', '')}")
            if ln.get("altText"):
                out_lines.append(f"{format_lrc_ts(t)}{ln['altText']}")
    else:
        for ln in data["lines"]:
            out_lines.append(ln.get("text", ""))
    try:
        out_path.write_text("\n".join(out_lines) + "\n", encoding="utf-8")
        return {"ok": True, "outPath": str(out_path)}
    except Exception as e:
        return {"ok": False, "error": str(e)}


def extract_cover(path: Path) -> str:
    ensure_dirs()
    st = path.stat()
    cid = sha1_str(f"{path}|{st.st_size}|{st.st_mtime_ns}")
    out_jpg = COVER_CACHE / f"{cid}.jpg"
    if out_jpg.exists() and out_jpg.stat().st_size > 100:
        return str(out_jpg)

    raw_img: bytes | None = None
    if HAS_MUTAGEN:
        try:
            mf = mutagen.File(str(path))
            if mf is not None:
                if isinstance(mf, FLAC) and mf.pictures:
                    raw_img = mf.pictures[0].data
                elif mf.tags is not None:
                    tags = mf.tags
                    if isinstance(tags, ID3):
                        for k in tags.keys():
                            if k.startswith("APIC"):
                                raw_img = tags[k].data
                                break
                    elif isinstance(mf, MP4) and "covr" in tags and tags["covr"]:
                        raw_img = bytes(tags["covr"][0])
                    elif "metadata_block_picture" in tags:
                        try:
                            from mutagen.flac import Picture
                            pic = Picture(base64.b64decode(tags["metadata_block_picture"][0]))
                            raw_img = pic.data
                        except Exception:
                            pass
        except Exception:
            pass

    if raw_img:
        tmp_in = COVER_CACHE / f"{cid}.raw"
        try:
            tmp_in.write_bytes(raw_img)
            subprocess.run(
                [
                    "ffmpeg", "-v", "error", "-y", "-i", str(tmp_in),
                    "-vf", "scale='min(512,iw)':'min(512,ih)':force_original_aspect_ratio=decrease",
                    "-q:v", "4", str(out_jpg)
                ],
                stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=5
            )
            tmp_in.unlink(missing_ok=True)
            if out_jpg.exists() and out_jpg.stat().st_size > 100:
                return str(out_jpg)
        except Exception:
            tmp_in.unlink(missing_ok=True)

    # Check sidecar cover image in same folder
    try:
        for child in path.parent.iterdir():
            if child.is_file() and child.suffix.lower() in COVER_EXTS:
                if child.stem.lower() in COVER_NAMES:
                    subprocess.run(
                        [
                            "ffmpeg", "-v", "error", "-y", "-i", str(child),
                            "-vf", "scale='min(512,iw)':'min(512,ih)':force_original_aspect_ratio=decrease",
                            "-q:v", "4", str(out_jpg)
                        ],
                        stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=5
                    )
                    if out_jpg.exists() and out_jpg.stat().st_size > 100:
                        return str(out_jpg)
    except Exception:
        pass

    # Fallback: ffmpeg attached pic OR video frame (at 15%) for MP4/MKV/WebM or when mutagen is absent
    try:
        if path.suffix.lower() in VIDEO_EXTS:
            subprocess.run(
                [
                    "ffmpeg", "-v", "error", "-y", "-ss", "00:00:08", "-i", str(path),
                    "-vframes", "1",
                    "-vf", "scale='min(512,iw)':'min(512,ih)':force_original_aspect_ratio=decrease",
                    "-q:v", "4", str(out_jpg)
                ],
                stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=6
            )
        else:
            subprocess.run(
                [
                    "ffmpeg", "-v", "error", "-y", "-i", str(path),
                    "-an", "-vframes", "1",
                    "-vf", "scale='min(512,iw)':'min(512,ih)':force_original_aspect_ratio=decrease",
                    "-q:v", "4", str(out_jpg)
                ],
                stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=5
            )
        if out_jpg.exists() and out_jpg.stat().st_size > 100:
            return str(out_jpg)
    except Exception:
        pass

    return ""


def parse_bpm_val(val) -> int:
    if val is None:
        return 0
    if isinstance(val, list) and val:
        val = val[0]
    m = re.search(r"(\d+(?:\.\d+)?)", str(val))
    if not m:
        return 0
    try:
        v = int(round(float(m.group(1))))
        return v if 30 <= v <= 300 else 0
    except Exception:
        return 0


def probe_track(path: Path) -> dict:
    st = path.stat()
    ext = path.suffix.lower()
    title = path.stem
    artist = ""
    album = ""
    year = ""
    track_num = 0
    codec = ext.lstrip(".").upper()
    bit_depth = 0
    sample_rate = 0.0
    bitrate = 0
    duration_ms = 0
    bpm = 0
    has_emb_lyrics = False
    emb_lyrics_kind = ""
    has_video = ext in VIDEO_EXTS

    if HAS_MUTAGEN:
        try:
            mf = mutagen.File(str(path))
            if mf is not None:
                info = getattr(mf, "info", None)
                if info is not None:
                    duration_ms = int(round((getattr(info, "length", 0) or 0) * 1000))
                    sr = getattr(info, "sample_rate", 0) or 0
                    if sr:
                        sample_rate = round(sr / 1000.0, 1)
                    bit_depth = int(getattr(info, "bits_per_sample", 0) or 0)
                    br = getattr(info, "bitrate", 0) or 0
                    if br:
                        bitrate = int(round(br / 1000.0))
                tags = mf.tags
                if tags is not None:
                    if isinstance(tags, ID3):
                        if "TIT2" in tags: title = str(tags["TIT2"])
                        if "TPE1" in tags: artist = str(tags["TPE1"])
                        if "TALB" in tags: album = str(tags["TALB"])
                        if "TDRC" in tags: year = str(tags["TDRC"])[:4]
                        elif "TYER" in tags: year = str(tags["TYER"])[:4]
                        if "TRCK" in tags:
                            m = re.match(r"(\d+)", str(tags["TRCK"]))
                            if m: track_num = int(m.group(1))
                        if "TBPM" in tags: bpm = parse_bpm_val(tags["TBPM"])
                        for k in tags.keys():
                            if k.startswith("SYLT"):
                                has_emb_lyrics = True
                                emb_lyrics_kind = "L"
                            elif k.startswith("USLT") or k.upper() in ("TXXX:LYRICS", "TXXX:SYNCEDLYRICS"):
                                txt = str(getattr(tags[k], "text", tags[k]))
                                if txt.strip():
                                    has_emb_lyrics = True
                                    if WORD_TS_RE.search(txt): emb_lyrics_kind = "W"
                                    elif LRC_TS_RE.search(txt) and emb_lyrics_kind != "W": emb_lyrics_kind = "L"
                                    elif not emb_lyrics_kind: emb_lyrics_kind = "T"
                    elif isinstance(mf, MP4):
                        if "\xa9nam" in tags: title = str(tags["\xa9nam"][0])
                        if "\xa9ART" in tags: artist = str(tags["\xa9ART"][0])
                        if "\xa9alb" in tags: album = str(tags["\xa9alb"][0])
                        if "\xa9day" in tags: year = str(tags["\xa9day"][0])[:4]
                        if "trkn" in tags and tags["trkn"]: track_num = int(tags["trkn"][0][0] or 0)
                        if "tmpo" in tags: bpm = parse_bpm_val(tags["tmpo"])
                        for k in ("\xa9lyr", "----:com.apple.iTunes:LYRICS", "----:com.apple.iTunes:SYNCEDLYRICS"):
                            if k in tags:
                                val = tags[k][0]
                                txt = decode_bytes(bytes(val)) if isinstance(val, (bytes, bytearray)) else str(val)
                                if txt.strip():
                                    has_emb_lyrics = True
                                    if WORD_TS_RE.search(txt): emb_lyrics_kind = "W"
                                    elif LRC_TS_RE.search(txt) and emb_lyrics_kind != "W": emb_lyrics_kind = "L"
                                    elif not emb_lyrics_kind: emb_lyrics_kind = "T"
                    else:
                        tmap = {str(k).upper(): v for k, v in tags.items()}
                        def _first(key):
                            v = tmap.get(key)
                            if not v: return ""
                            return str(v[0]) if isinstance(v, list) else str(v)
                        if _first("TITLE"): title = _first("TITLE")
                        if _first("ARTIST"): artist = _first("ARTIST")
                        if _first("ALBUM"): album = _first("ALBUM")
                        if _first("DATE"): year = _first("DATE")[:4]
                        elif _first("YEAR"): year = _first("YEAR")[:4]
                        if _first("TRACKNUMBER"):
                            m = re.match(r"(\d+)", _first("TRACKNUMBER"))
                            if m: track_num = int(m.group(1))
                        bpm = parse_bpm_val(_first("BPM") or _first("TBPM") or _first("FBPM"))
                        for lk in ("SYNCEDLYRICS", "LYRICS", "LYRIC", "UNSYNCEDLYRICS", "WM/LYRICS_SYNCHRONISED", "WM/LYRICS"):
                            if lk in tmap:
                                raw_v = tmap[lk]
                                txt = "\n".join(str(x) for x in raw_v) if isinstance(raw_v, list) else str(raw_v)
                                if txt.strip():
                                    has_emb_lyrics = True
                                    if WORD_TS_RE.search(txt): emb_lyrics_kind = "W"
                                    elif LRC_TS_RE.search(txt) or "SYNC" in lk: emb_lyrics_kind = "L" if emb_lyrics_kind != "W" else "W"
                                    elif not emb_lyrics_kind: emb_lyrics_kind = "T"
        except Exception:
            pass

    # Fallback via ffprobe when mutagen is missing or duration is 0
    if duration_ms == 0 or not HAS_MUTAGEN:
        info = ffprobe_info(path)
        fmt = info.get("format", {}) or {}
        if fmt.get("duration"):
            try:
                duration_ms = int(round(float(fmt["duration"]) * 1000))
            except Exception:
                pass
        if fmt.get("bit_rate") and bitrate == 0:
            try:
                bitrate = int(round(int(fmt["bit_rate"]) / 1000.0))
            except Exception:
                pass
        ftags = {k.upper(): v for k, v in (fmt.get("tags", {}) or {}).items()}
        if ftags.get("TITLE"): title = str(ftags["TITLE"])
        if ftags.get("ARTIST"): artist = str(ftags["ARTIST"])
        if ftags.get("ALBUM"): album = str(ftags["ALBUM"])
        if ftags.get("DATE"): year = str(ftags["DATE"])[:4]
        if not bpm:
            bpm = parse_bpm_val(ftags.get("BPM") or ftags.get("TBPM") or ftags.get("TMPO"))
        for k, v in ftags.items():
            if "LYRIC" in k:
                txt = str(v)
                if txt.strip():
                    has_emb_lyrics = True
                    if WORD_TS_RE.search(txt): emb_lyrics_kind = "W"
                    elif LRC_TS_RE.search(txt): emb_lyrics_kind = "L" if emb_lyrics_kind != "W" else "W"
                    elif not emb_lyrics_kind: emb_lyrics_kind = "T"
        for strm in (info.get("streams", []) or []):
            if strm.get("codec_type") == "audio":
                if strm.get("codec_name"):
                    codec = str(strm["codec_name"]).upper()
                    if codec.startswith("PCM_"): codec = "WAV"
                if strm.get("sample_rate") and sample_rate == 0:
                    try:
                        sample_rate = round(int(strm["sample_rate"]) / 1000.0, 1)
                    except Exception:
                        pass
                if strm.get("bits_per_raw_sample") and bit_depth == 0:
                    try:
                        bit_depth = int(strm["bits_per_raw_sample"])
                    except Exception:
                        pass
                elif strm.get("bits_per_sample") and bit_depth == 0:
                    try:
                        bit_depth = int(strm["bits_per_sample"])
                    except Exception:
                        pass
            elif strm.get("codec_type") == "video" and strm.get("disposition", {}).get("attached_pic", 0) == 0:
                has_video = True
            elif strm.get("codec_type") == "subtitle":
                has_emb_lyrics = True
                if not emb_lyrics_kind:
                    emb_lyrics_kind = "L"

    # Sidecar lyrics check
    sc_elrc = find_case_insensitive_sidecar(path, (".elrc", ".synced.lrc"))
    sc_lrc = find_case_insensitive_sidecar(path, (".lrc", ".srt", ".vtt", ".ass"))
    has_sidecar = bool(sc_elrc or sc_lrc)
    lyrics_kind = "—"
    if sc_elrc:
        lyrics_kind = "W"
    elif sc_lrc:
        if sc_lrc.suffix.lower() == ".lrc":
            raw_sc = read_text_file(sc_lrc)
            lyrics_kind = "W" if WORD_TS_RE.search(raw_sc) else ("L" if LRC_TS_RE.search(raw_sc) else "T")
        else:
            lyrics_kind = "L"
    elif emb_lyrics_kind:
        lyrics_kind = emb_lyrics_kind

    if not artist and " - " in title:
        parts = title.split(" - ", 1)
        artist = parts[0].strip()
        title = parts[1].strip()

    cover_path = extract_cover(path)

    return {
        "path": str(path),
        "folder": str(path.parent),
        "folderName": path.parent.name,
        "title": title or path.stem,
        "artist": artist or "Unknown Artist",
        "album": album or "",
        "year": year,
        "trackNum": track_num,
        "codec": codec,
        "bitDepth": bit_depth,
        "sampleRate": sample_rate,
        "bitrate": bitrate,
        "durationMs": duration_ms,
        "bpm": bpm,
        "hasEmbeddedLyrics": has_emb_lyrics,
        "hasSidecarLyrics": has_sidecar,
        "lyricsKind": lyrics_kind,
        "coverPath": cover_path,
        "hasVideo": has_video,
        "size": st.st_size,
        "mtime": st.st_mtime_ns,
    }


def scan_library(dirs: list[str]) -> dict:
    ensure_dirs()
    old_index: dict[str, dict] = {}
    if INDEX_CACHE.exists():
        try:
            raw = json.loads(INDEX_CACHE.read_text("utf-8"))
            for item in raw.get("tracks", []):
                old_index[item["path"]] = item
        except Exception:
            pass

    tracks = []
    folders_set = set()
    seen_paths = set()

    scan_roots = [Path(d).expanduser() for d in dirs if d] or [HOME / "Music"]
    for root_dir in scan_roots:
        if not root_dir.exists():
            continue
        for dirpath, dirnames, filenames in os.walk(root_dir, followlinks=True):
            dirnames[:] = sorted(d for d in dirnames if not d.startswith("."))
            for fn in sorted(filenames):
                if fn.startswith("."):
                    continue
                p = Path(dirpath) / fn
                if p.suffix.lower() not in AUDIO_EXTS:
                    continue
                ps = str(p)
                if ps in seen_paths:
                    continue
                seen_paths.add(ps)
                try:
                    st = p.stat()
                except Exception:
                    continue
                cached = old_index.get(ps)
                if (
                    cached
                    and cached.get("size") == st.st_size
                    and cached.get("mtime") == st.st_mtime_ns
                    and (not cached.get("coverPath") or Path(cached["coverPath"]).exists())
                ):
                    # Refresh sidecar lyrics status cheaply
                    sc_elrc = find_case_insensitive_sidecar(p, (".elrc", ".synced.lrc"))
                    sc_lrc = find_case_insensitive_sidecar(p, (".lrc", ".srt", ".vtt", ".ass"))
                    cached["hasSidecarLyrics"] = bool(sc_elrc or sc_lrc)
                    if sc_elrc:
                        cached["lyricsKind"] = "W"
                    elif sc_lrc and cached.get("lyricsKind") == "—":
                        cached["lyricsKind"] = "L"
                    tracks.append(cached)
                else:
                    try:
                        tracks.append(probe_track(p))
                    except Exception:
                        continue
                folders_set.add(str(p.parent))

    tracks.sort(key=lambda x: (x["artist"].lower(), x["album"].lower(), x["trackNum"], x["title"].lower()))
    folders = [{"path": f, "name": Path(f).name} for f in sorted(folders_set)]
    res = {"ok": True, "tracks": tracks, "folders": folders, "hasMutagen": HAS_MUTAGEN}

    try:
        tmp = INDEX_CACHE.with_suffix(".tmp")
        tmp.write_text(json.dumps(res, ensure_ascii=False), encoding="utf-8")
        tmp.replace(INDEX_CACHE)
    except Exception:
        pass
    return res


def compute_waveform(path_str: str, bars: int = 160) -> dict:
    ensure_dirs()
    p = Path(path_str)
    if not p.exists():
        return {"ok": False, "peaks": [0.15] * bars}
    st = p.stat()
    key = sha1_str(f"{p}|{st.st_size}|{st.st_mtime_ns}|{bars}")
    cache_file = WAVE_CACHE / f"{key}.json"
    if cache_file.exists():
        try:
            return json.loads(cache_file.read_text("utf-8"))
        except Exception:
            pass

    peaks = [0.15] * bars
    try:
        proc = subprocess.Popen(
            ["ffmpeg", "-v", "error", "-i", str(p), "-ac", "1", "-ar", "4000", "-f", "s16le", "-"],
            stdout=subprocess.PIPE, stderr=subprocess.DEVNULL
        )
        raw, _ = proc.communicate(timeout=18)
        samples = array.array("h")
        samples.frombytes(raw[: len(raw) - (len(raw) % 2)])
        total = len(samples)
        if total >= bars:
            step = total / float(bars)
            raw_vals = []
            for i in range(bars):
                a = int(i * step)
                b = max(a + 1, int((i + 1) * step))
                # Subsample inside bucket for fast RMS+peak blend
                stride = max(1, (b - a) // 96)
                sq_sum = 0.0
                pk = 0
                cnt = 0
                for j in range(a, b, stride):
                    v = abs(samples[j])
                    if v > pk:
                        pk = v
                    sq_sum += v * v
                    cnt += 1
                rms = math.sqrt(sq_sum / max(1, cnt)) / 32768.0
                pnorm = pk / 32768.0
                raw_vals.append(rms * 0.55 + pnorm * 0.45)
            mx = max(raw_vals) if raw_vals else 1.0
            if mx < 0.01:
                mx = 1.0
            peaks = [round(max(0.06, min(1.0, (v / mx) ** 0.85)), 3) for v in raw_vals]
    except Exception:
        pass

    res = {"ok": True, "path": path_str, "peaks": peaks}
    try:
        tmp = cache_file.with_suffix(".tmp")
        tmp.write_text(json.dumps(res), encoding="utf-8")
        tmp.replace(cache_file)
    except Exception:
        pass
    return res


def run_mpv_daemon():
    """Event-driven mpv JSON IPC bridge (observe_property -> JSON lines on stdout)."""
    def emit(obj: dict):
        sys.stdout.write(json.dumps(obj, ensure_ascii=False) + "\n")
        sys.stdout.flush()

    sock_path = MPV_SOCK
    try:
        if os.path.exists(sock_path):
            os.unlink(sock_path)
    except Exception:
        pass

    mpv_cmd = [
        "mpv",
        "--no-video",
        "--no-terminal",
        "--idle=yes",
        "--force-window=no",
        "--audio-display=no",
        "--keep-open=no",
        "--audio-pitch-correction=yes",
        f"--input-ipc-server={sock_path}",
    ]
    mpv_proc = subprocess.Popen(mpv_cmd, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)

    def cleanup(*_):
        try:
            mpv_proc.terminate()
            mpv_proc.wait(timeout=1.5)
        except Exception:
            try:
                mpv_proc.kill()
            except Exception:
                pass
        try:
            if os.path.exists(sock_path):
                os.unlink(sock_path)
        except Exception:
            pass
        sys.exit(0)

    signal.signal(signal.SIGTERM, cleanup)
    signal.signal(signal.SIGINT, cleanup)

    sock = None
    for _ in range(60):
        if os.path.exists(sock_path):
            try:
                s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
                s.connect(sock_path)
                s.setblocking(False)
                sock = s
                break
            except Exception:
                pass
        time.sleep(0.05)

    if sock is None:
        emit({"event": "error", "msg": "Failed to connect to mpv IPC socket"})
        cleanup()

    send_lock = threading.Lock()
    state = {
        "volume": 80.0,
        "paused": True,
        "stopped": True,
        "reverb": False,
        "speed": 1.0,
        "pos_sec": 0.0,
        "dur_sec": 0.0,
        "shuffle": False,
        "loop": "all",
        "path": "",
        "title": "",
        "artist": "",
        "album": "",
        "cover": "",
        "track_seq": 1,
    }

    def send_mpv(cmd_list: list):
        payload = (json.dumps({"command": cmd_list}) + "\n").encode("utf-8")
        with send_lock:
            try:
                sock.sendall(payload)
            except Exception:
                pass

    def do_pause(want_pause: bool):
        base_vol = state["volume"]
        if want_pause and not state["paused"]:
            for f in (0.65, 0.3, 0.05):
                send_mpv(["set_property", "volume", max(0.0, base_vol * f)])
                time.sleep(0.024)
            send_mpv(["set_property", "pause", True])
            send_mpv(["set_property", "volume", base_vol])
        elif not want_pause and state["paused"]:
            send_mpv(["set_property", "volume", max(0.0, base_vol * 0.15)])
            send_mpv(["set_property", "pause", False])
            for f in (0.45, 0.78, 1.0):
                time.sleep(0.024)
                send_mpv(["set_property", "volume", base_vol * f])
        else:
            send_mpv(["set_property", "pause", want_pause])

    # --- Native MPRIS2 D-Bus Server (org.mpris.MediaPlayer2.devx_music) ---
    # Connects DevX MusicPlayer seamlessly to Dynamic Island, ControlCenter,
    # LockScreen, Desktop Widgets, playerctl, and hardware media keys!
    mpris_notify = lambda props: None
    mpris_seeked = lambda pos_us: None

    try:
        from gi.repository import Gio, GLib

        MPRIS_XML = """
        <node>
          <interface name="org.mpris.MediaPlayer2">
            <method name="Raise"/>
            <method name="Quit"/>
            <property name="CanQuit" type="b" access="read"/>
            <property name="CanRaise" type="b" access="read"/>
            <property name="HasTrackList" type="b" access="read"/>
            <property name="Identity" type="s" access="read"/>
            <property name="DesktopEntry" type="s" access="read"/>
            <property name="SupportedUriSchemes" type="as" access="read"/>
            <property name="SupportedMimeTypes" type="as" access="read"/>
          </interface>
          <interface name="org.mpris.MediaPlayer2.Player">
            <method name="Next"/>
            <method name="Previous"/>
            <method name="Pause"/>
            <method name="PlayPause"/>
            <method name="Stop"/>
            <method name="Play"/>
            <method name="Seek"><arg direction="in" name="Offset" type="x"/></method>
            <method name="SetPosition">
              <arg direction="in" name="TrackId" type="o"/>
              <arg direction="in" name="Position" type="x"/>
            </method>
            <method name="OpenUri"><arg direction="in" name="Uri" type="s"/></method>
            <signal name="Seeked"><arg name="Position" type="x"/></signal>
            <property name="PlaybackStatus" type="s" access="read"/>
            <property name="LoopStatus" type="s" access="readwrite"/>
            <property name="Rate" type="d" access="readwrite"/>
            <property name="Shuffle" type="b" access="readwrite"/>
            <property name="Metadata" type="a{sv}" access="read"/>
            <property name="Volume" type="d" access="readwrite"/>
            <property name="Position" type="x" access="read"/>
            <property name="MinimumRate" type="d" access="read"/>
            <property name="MaximumRate" type="d" access="read"/>
            <property name="CanGoNext" type="b" access="read"/>
            <property name="CanGoPrevious" type="b" access="read"/>
            <property name="CanPlay" type="b" access="read"/>
            <property name="CanPause" type="b" access="read"/>
            <property name="CanSeek" type="b" access="read"/>
            <property name="CanControl" type="b" access="read"/>
          </interface>
        </node>
        """

        def _playback_status() -> str:
            if state["stopped"] or not state["path"]:
                return "Stopped"
            return "Paused" if state["paused"] else "Playing"

        def _loop_status() -> str:
            lm = state["loop"]
            if lm == "one":
                return "Track"
            if lm == "all":
                return "Playlist"
            return "None"

        def _build_metadata_dict() -> dict:
            tid = f"/org/devx/music/track/{state['track_seq']}"
            md = {
                "mpris:trackid": GLib.Variant("o", tid),
                "mpris:length": GLib.Variant("x", max(0, int(round(state["dur_sec"] * 1_000_000)))),
                "xesam:title": GLib.Variant("s", state["title"] or (Path(state["path"]).stem if state["path"] else "")),
                "xesam:artist": GLib.Variant("as", [state["artist"] or "Unknown Artist"]),
            }
            if state["album"]:
                md["xesam:album"] = GLib.Variant("s", state["album"])
            if state["path"]:
                md["xesam:url"] = GLib.Variant("s", Path(state["path"]).as_uri())
            if state["cover"] and os.path.exists(state["cover"]):
                md["mpris:artUrl"] = GLib.Variant("s", Path(state["cover"]).as_uri())
            return md

        def _get_player_prop(prop_name: str):
            if prop_name == "PlaybackStatus":
                return GLib.Variant("s", _playback_status())
            if prop_name == "LoopStatus":
                return GLib.Variant("s", _loop_status())
            if prop_name == "Rate":
                return GLib.Variant("d", float(state["speed"]))
            if prop_name == "Shuffle":
                return GLib.Variant("b", bool(state["shuffle"]))
            if prop_name == "Metadata":
                return GLib.Variant("a{sv}", _build_metadata_dict())
            if prop_name == "Volume":
                return GLib.Variant("d", max(0.0, min(1.3, state["volume"] / 100.0)))
            if prop_name == "Position":
                return GLib.Variant("x", max(0, int(round(state["pos_sec"] * 1_000_000))))
            if prop_name == "MinimumRate":
                return GLib.Variant("d", 0.5)
            if prop_name == "MaximumRate":
                return GLib.Variant("d", 2.0)
            if prop_name in ("CanGoNext", "CanGoPrevious", "CanPlay", "CanPause", "CanSeek", "CanControl"):
                return GLib.Variant("b", True)
            return None

        mpris_conn_box = {"conn": None}

        def _on_method(conn, sender, obj_path, iface, method, params, invocation):
            if iface == "org.mpris.MediaPlayer2":
                if method == "Raise":
                    emit({"event": "mpris_cmd", "action": "raise"})
                invocation.return_value(None)
                return
            if iface == "org.mpris.MediaPlayer2.Player":
                if method == "Play":
                    if state["path"]:
                        threading.Thread(target=do_pause, args=(False,), daemon=True).start()
                    else:
                        emit({"event": "mpris_cmd", "action": "play_pause"})
                elif method == "Pause":
                    threading.Thread(target=do_pause, args=(True,), daemon=True).start()
                elif method == "PlayPause":
                    if state["path"]:
                        threading.Thread(target=do_pause, args=(not state["paused"],), daemon=True).start()
                    else:
                        emit({"event": "mpris_cmd", "action": "play_pause"})
                elif method == "Stop":
                    state["stopped"] = True
                    state["paused"] = True
                    send_mpv(["stop"])
                    mpris_notify(["PlaybackStatus"])
                elif method == "Next":
                    emit({"event": "mpris_cmd", "action": "next"})
                elif method == "Previous":
                    emit({"event": "mpris_cmd", "action": "prev"})
                elif method == "Seek":
                    off_us = params.unpack()[0]
                    target_sec = max(0.0, state["pos_sec"] + (off_us / 1_000_000.0))
                    state["pos_sec"] = target_sec
                    send_mpv(["seek", target_sec, "absolute", "exact"])
                    mpris_seeked(int(target_sec * 1_000_000))
                elif method == "SetPosition":
                    _, pos_us = params.unpack()
                    target_sec = max(0.0, pos_us / 1_000_000.0)
                    state["pos_sec"] = target_sec
                    send_mpv(["seek", target_sec, "absolute", "exact"])
                    mpris_seeked(int(target_sec * 1_000_000))
                elif method == "OpenUri":
                    uri = params.unpack()[0]
                    if uri.startswith("file://"):
                        emit({"event": "mpris_cmd", "action": "open_file", "path": urllib.parse.unquote(uri[7:])})
                invocation.return_value(None)

        def _on_get_prop(conn, sender, obj_path, iface, prop_name):
            if iface == "org.mpris.MediaPlayer2":
                if prop_name == "CanQuit": return GLib.Variant("b", False)
                if prop_name == "CanRaise": return GLib.Variant("b", True)
                if prop_name == "HasTrackList": return GLib.Variant("b", False)
                if prop_name == "Identity": return GLib.Variant("s", "DevX Music")
                if prop_name == "DesktopEntry": return GLib.Variant("s", "devx-musicplayer")
                if prop_name == "SupportedUriSchemes": return GLib.Variant("as", ["file"])
                if prop_name == "SupportedMimeTypes":
                    return GLib.Variant("as", ["audio/flac", "audio/mpeg", "audio/mp4", "audio/ogg", "audio/opus", "audio/wav", "video/mp4"])
                return None
            if iface == "org.mpris.MediaPlayer2.Player":
                return _get_player_prop(prop_name)
            return None

        def _on_set_prop(conn, sender, obj_path, iface, prop_name, value):
            if iface != "org.mpris.MediaPlayer2.Player":
                return False
            val = value.unpack()
            if prop_name == "Volume":
                vol = max(0.0, min(130.0, float(val) * 100.0))
                state["volume"] = vol
                send_mpv(["set_property", "volume", vol])
                emit({"event": "mpris_cmd", "action": "volume", "value": vol})
                mpris_notify(["Volume"])
                return True
            if prop_name == "Rate":
                sp = max(0.5, min(2.0, float(val)))
                state["speed"] = sp
                send_mpv(["set_property", "speed", sp])
                mpris_notify(["Rate"])
                return True
            if prop_name == "Shuffle":
                state["shuffle"] = bool(val)
                emit({"event": "mpris_cmd", "action": "shuffle", "value": bool(val)})
                mpris_notify(["Shuffle"])
                return True
            if prop_name == "LoopStatus":
                lm = "one" if val == "Track" else ("all" if val == "Playlist" else "off")
                state["loop"] = lm
                emit({"event": "mpris_cmd", "action": "loop", "value": lm})
                mpris_notify(["LoopStatus"])
                return True
            return False

        def _emit_props_idle(prop_names):
            conn = mpris_conn_box["conn"]
            if not conn:
                return False
            changed = {}
            for pn in prop_names:
                v = _get_player_prop(pn)
                if v is not None:
                    changed[pn] = v
            if changed:
                try:
                    conn.emit_signal(
                        None,
                        "/org/mpris/MediaPlayer2",
                        "org.freedesktop.DBus.Properties",
                        "PropertiesChanged",
                        GLib.Variant("(sa{sv}as)", ("org.mpris.MediaPlayer2.Player", changed, [])),
                    )
                except Exception:
                    pass
            return False

        def _emit_seeked_idle(pos_us):
            conn = mpris_conn_box["conn"]
            if conn:
                try:
                    conn.emit_signal(
                        None,
                        "/org/mpris/MediaPlayer2",
                        "org.mpris.MediaPlayer2.Player",
                        "Seeked",
                        GLib.Variant("(x)", (int(pos_us),)),
                    )
                except Exception:
                    pass
            return False

        mpris_notify = lambda props: GLib.idle_add(_emit_props_idle, list(props))
        mpris_seeked = lambda pos_us: GLib.idle_add(_emit_seeked_idle, int(pos_us))

        def _start_mpris():
            try:
                node_info = Gio.DBusNodeInfo.new_for_xml(MPRIS_XML)
                conn = Gio.bus_get_sync(Gio.BusType.SESSION, None)
                mpris_conn_box["conn"] = conn
                for iface_info in node_info.interfaces:
                    conn.register_object(
                        "/org/mpris/MediaPlayer2",
                        iface_info,
                        _on_method,
                        _on_get_prop,
                        _on_set_prop,
                    )
                Gio.bus_own_name_on_connection(
                    conn,
                    "org.mpris.MediaPlayer2.devx_music",
                    Gio.BusNameOwnerFlags.REPLACE | Gio.BusNameOwnerFlags.ALLOW_REPLACEMENT,
                    None,
                    None,
                )
                GLib.MainLoop().run()
            except Exception:
                pass

        threading.Thread(target=_start_mpris, daemon=True).start()
    except Exception:
        pass

    # Observe properties — zero polling!
    props = ["time-pos", "duration", "pause", "volume", "mute", "speed", "eof-reached", "path"]
    for idx, prop in enumerate(props, start=1):
        send_mpv(["observe_property", idx, prop])

    emit({"event": "ready"})

    # Stdin command reader thread
    def stdin_loop():
        for raw_line in sys.stdin:
            raw_line = raw_line.strip()
            if not raw_line:
                continue
            try:
                cmd = json.loads(raw_line)
            except Exception:
                continue
            action = cmd.get("cmd", "")
            if action == "load":
                path = cmd.get("path", "")
                if path:
                    state["path"] = path
                    state["stopped"] = False
                    state["paused"] = False
                    state["pos_sec"] = 0.0
                    state["track_seq"] += 1
                    state["title"] = cmd.get("title") or Path(path).stem
                    state["artist"] = cmd.get("artist") or "Unknown Artist"
                    state["album"] = cmd.get("album") or ""
                    state["cover"] = cmd.get("coverPath") or ""
                    if cmd.get("durationMs"):
                        state["dur_sec"] = float(cmd["durationMs"]) / 1000.0
                    send_mpv(["set_property", "volume", state["volume"]])
                    send_mpv(["loadfile", path, "replace"])
                    send_mpv(["set_property", "pause", False])
                    mpris_notify(["Metadata", "PlaybackStatus"])
            elif action == "pause":
                want_pause = bool(cmd.get("value", True))
                do_pause(want_pause)
            elif action == "seek":
                sec = max(0.0, float(cmd.get("sec", 0.0)))
                state["pos_sec"] = sec
                send_mpv(["seek", sec, "absolute", "exact"])
                mpris_seeked(int(sec * 1_000_000))
            elif action == "volume":
                vol = max(0.0, min(130.0, float(cmd.get("value", 80.0))))
                state["volume"] = vol
                send_mpv(["set_property", "volume", vol])
                mpris_notify(["Volume"])
            elif action == "mute":
                send_mpv(["set_property", "mute", bool(cmd.get("value", False))])
            elif action == "speed":
                sp = max(0.5, min(2.0, float(cmd.get("value", 1.0))))
                state["speed"] = sp
                send_mpv(["set_property", "speed", sp])
                mpris_notify(["Rate"])
            elif action == "shuffle":
                state["shuffle"] = bool(cmd.get("value", False))
                mpris_notify(["Shuffle"])
            elif action == "loop":
                state["loop"] = str(cmd.get("value", "off"))
                mpris_notify(["LoopStatus"])
            elif action == "pitch_lock":
                send_mpv(["set_property", "audio-pitch-correction", bool(cmd.get("value", True))])
            elif action == "reverb":
                on = bool(cmd.get("value", False))
                state["reverb"] = on
                if on:
                    send_mpv(["set_property", "af", "lavfi=[aecho=0.8:0.88:60:0.25]"])
                else:
                    send_mpv(["set_property", "af", ""])
            elif action == "stop":
                state["stopped"] = True
                state["paused"] = True
                send_mpv(["stop"])
                mpris_notify(["PlaybackStatus"])
            elif action == "quit":
                cleanup()

    t = threading.Thread(target=stdin_loop, daemon=True)
    t.start()

    buf = b""
    last_time_emit = 0.0
    try:
        while mpv_proc.poll() is None:
            r, _, _ = select.select([sock], [], [], 0.25)
            if not r:
                continue
            chunk = sock.recv(65536)
            if not chunk:
                break
            buf += chunk
            while b"\n" in buf:
                line_b, buf = buf.split(b"\n", 1)
                if not line_b:
                    continue
                try:
                    ev = json.loads(line_b.decode("utf-8", "replace"))
                except Exception:
                    continue
                ename = ev.get("event")
                if ename == "property-change":
                    pname = ev.get("name")
                    pdata = ev.get("data")
                    if pname == "pause" and isinstance(pdata, bool):
                        state["paused"] = pdata
                        mpris_notify(["PlaybackStatus"])
                    elif pname == "duration" and isinstance(pdata, (int, float)) and pdata > 0:
                        state["dur_sec"] = float(pdata)
                        mpris_notify(["Metadata"])
                    elif pname == "time-pos" and isinstance(pdata, (int, float)):
                        state["pos_sec"] = max(0.0, float(pdata))
                        now = time.monotonic()
                        if now - last_time_emit < 0.045:
                            continue
                        last_time_emit = now
                    emit({"event": "prop", "name": pname, "data": pdata})
                elif ename == "end-file":
                    reason = ev.get("reason", "")
                    if reason == "eof":
                        emit({"event": "eof"})
                    elif reason == "error":
                        emit({"event": "error", "msg": "mpv playback error"})
    finally:
        cleanup()


def main():
    parser = argparse.ArgumentParser(description="DevX Music Player Backend")
    parser.add_argument("--scan", nargs="*", help="Scan music directories")
    parser.add_argument("--probe", type=str, help="Probe a single audio/video file")
    parser.add_argument("--lyrics", type=str, help="Extract lyrics for a file")
    parser.add_argument("--source", type=str, default="", help="Preferred lyrics source")
    parser.add_argument("--force-online", action="store_true", help="Force online lyrics lookup")
    parser.add_argument("--query", type=str, default="", help="Custom Artist - Title query for online lyrics")
    parser.add_argument("--export-lrc", type=str, help="Export lyrics to .lrc next to file")
    parser.add_argument("--offset", type=int, default=0, help="User offset in ms for export")
    parser.add_argument("--waveform", type=str, help="Compute 160-bar waveform peaks")
    parser.add_argument("--daemon", action="store_true", help="Run event-driven mpv IPC daemon")
    args = parser.parse_args()

    if args.daemon:
        run_mpv_daemon()
    elif args.scan is not None:
        print(json.dumps(scan_library(args.scan), ensure_ascii=False))
    elif args.probe:
        p = Path(args.probe).expanduser()
        if p.exists():
            print(json.dumps({"ok": True, "track": probe_track(p)}, ensure_ascii=False))
        else:
            print(json.dumps({"ok": False, "error": "File not found"}))
    elif args.lyrics:
        print(json.dumps(get_lyrics(args.lyrics, args.source, args.force_online, args.query), ensure_ascii=False))
    elif args.export_lrc:
        print(json.dumps(export_lrc(args.export_lrc, args.offset, args.source), ensure_ascii=False))
    elif args.waveform:
        print(json.dumps(compute_waveform(args.waveform), ensure_ascii=False))
    else:
        parser.print_help()


if __name__ == "__main__":
    main()
