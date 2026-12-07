#!/usr/bin/env bash
set -euo pipefail

# Если оверлей уже открыт — закрываем его (повторное нажатие Super+Shift+S)
if pgrep -f "quickshell.*screenshot\.qml" >/dev/null 2>&1; then
    pkill -f "quickshell.*screenshot\.qml" || true
    python3 "$HOME/.config/scripts/screenshot_action.py" --action cleanup || true
    exit 0
fi

FREEZE_IMG="/tmp/devx-shot-freeze.png"
META_JSON="/tmp/devx-shot-meta.json"

# Собираем данные о мониторе и окнах Hyprland + замораживаем экран до открытия UI
python3 - << 'PY'
import json, subprocess

mon_raw = subprocess.run(["hyprctl", "monitors", "-j"], capture_output=True, text=True).stdout
cli_raw = subprocess.run(["hyprctl", "clients", "-j"], capture_output=True, text=True).stdout

monitors = json.loads(mon_raw) if mon_raw.strip() else []
clients = json.loads(cli_raw) if cli_raw.strip() else []

active_mon = None
for m in monitors:
    if m.get("focused"):
        active_mon = m
        break
if not active_mon and monitors:
    active_mon = monitors[0]

mon_name = active_mon.get("name", "") if active_mon else ""
mx = active_mon.get("x", 0) if active_mon else 0
my = active_mon.get("y", 0) if active_mon else 0
mw = active_mon.get("width", 1920) if active_mon else 1920
mh = active_mon.get("height", 1080) if active_mon else 1080
scale = float(active_mon.get("scale", 1.0)) if active_mon else 1.0
active_ws = active_mon.get("activeWorkspace", {}).get("id", -1) if active_mon else -1

# Логические размеры монитора
log_w = mw / scale if scale > 0 else mw
log_h = mh / scale if scale > 0 else mh

win_list = []
for c in clients:
    if not c.get("mapped") or c.get("hidden"):
        continue
    if c.get("workspace", {}).get("id") != active_ws:
        continue
    at = c.get("at", [0, 0])
    sz = c.get("size", [0, 0])
    wx = (at[0] - mx) * scale
    wy = (at[1] - my) * scale
    ww = sz[0] * scale
    wh = sz[1] * scale
    if ww <= 4 or wh <= 4:
        continue
    # Обрезаем по границам монитора
    x0 = max(0.0, min(float(mw), wx))
    y0 = max(0.0, min(float(mh), wy))
    x1 = max(0.0, min(float(mw), wx + ww))
    y1 = max(0.0, min(float(mh), wy + wh))
    if x1 - x0 > 4 and y1 - y0 > 4:
        win_list.append({
            "class": c.get("class") or c.get("initialClass") or "Window",
            "title": c.get("title") or "",
            "floating": bool(c.get("floating")),
            "focusHistoryID": c.get("focusHistoryID", 999),
            "x": round(x0),
            "y": round(y0),
            "w": round(x1 - x0),
            "h": round(y1 - y0),
        })

# Плавающие окна и более свежие в фокусе проверяем первыми
win_list.sort(key=lambda item: (0 if item["floating"] else 1, item["focusHistoryID"]))

meta = {
    "monitor": mon_name,
    "width": mw,
    "height": mh,
    "scale": scale,
    "windows": win_list,
}
with open("/tmp/devx-shot-meta.json", "w", encoding="utf-8") as f:
    json.dump(meta, f, ensure_ascii=False)
PY

MON_NAME=$(python3 -c 'import json; print(json.load(open("/tmp/devx-shot-meta.json")).get("monitor",""))' 2>/dev/null || echo "")

if [ -n "$MON_NAME" ]; then
    grim -o "$MON_NAME" "$FREEZE_IMG"
else
    grim "$FREEZE_IMG"
fi

exec quickshell -p "$HOME/.config/quickshell/screenshot.qml"
