import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "../theme"
import "../services"

PanelWindow {
    id: wallWindow

    visible: SystemState.wallpaperPickerOpen
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    WlrLayershell.exclusionMode: ExclusionMode.Ignore

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "#99000000"

    // Данные обоев и фильтрации
    property var allWallpapers: []
    property var wallpapers: []
    property int currentIndex: 0
    property int hoveredIndex: -1
    property string selectedColorFilter: ""
    property bool isScanning: false
    property bool isCropping: false

    // Информация о мониторе и активном воркспейсе
    readonly property string monitorName: (Hyprland.focusedMonitor && Hyprland.focusedMonitor.name)
                                          ? Hyprland.focusedMonitor.name
                                          : ((wallWindow.screen && wallWindow.screen.name) ? wallWindow.screen.name : "eDP-1")
    readonly property int monitorWidth: (Hyprland.focusedMonitor && Hyprland.focusedMonitor.width > 0)
                                        ? Hyprland.focusedMonitor.width
                                        : ((wallWindow.screen && wallWindow.screen.width > 0)
                                           ? Math.round(wallWindow.screen.width * (wallWindow.screen.devicePixelRatio || 1))
                                           : 1920)
    readonly property int monitorHeight: (Hyprland.focusedMonitor && Hyprland.focusedMonitor.height > 0)
                                         ? Hyprland.focusedMonitor.height
                                         : ((wallWindow.screen && wallWindow.screen.height > 0)
                                            ? Math.round(wallWindow.screen.height * (wallWindow.screen.devicePixelRatio || 1))
                                            : 1080)

    // Настройки перехода swww / hyprpaper и привязки к воркспейсу
    readonly property var transitionEffects: ["grow", "wipe", "fade", "outer", "wave"]
    property int transitionIndex: 0
    readonly property string currentTransition: transitionEffects[transitionIndex]
    property int targetWorkspace: 0 // 0 = ALL WS, 1..9 = конкретный воркспейс
    property var wsWallpaperMap: ({})
    property string defaultGlobalWallpaper: ""

    // Live-палитра Matugen для карточки под курсором
    property var hoveredPalette: []
    property string hoveredPalettePath: ""

    // 8 базовых цветов для фильтра в шапке
    readonly property var colorFilterItems: [
        { id: "red",    label: "RED",    hex: "#EF4444" },
        { id: "orange", label: "ORANGE", hex: "#F97316" },
        { id: "green",  label: "GREEN",  hex: "#22C55E" },
        { id: "cyan",   label: "CYAN",   hex: "#06B6D4" },
        { id: "blue",   label: "BLUE",   hex: "#3B82F6" },
        { id: "purple", label: "PURPLE", hex: "#A855F7" },
        { id: "dark",   label: "DARK",   hex: "#18181B" },
        { id: "light",  label: "LIGHT",  hex: "#F4F4F5" }
    ]

    function rebuildFilteredList() {
        if (selectedColorFilter === "") {
            wallpapers = allWallpapers.slice();
        } else {
            wallpapers = allWallpapers.filter(item => item.color === selectedColorFilter);
        }
        if (currentIndex >= wallpapers.length) {
            currentIndex = Math.max(0, wallpapers.length - 1);
        }
        grid.positionViewAtIndex(currentIndex, GridView.Contain);
    }

    onSelectedColorFilterChanged: rebuildFilteredList()

    onCurrentIndexChanged: {
        grid.positionViewAtIndex(currentIndex, GridView.Contain);
    }

    onHoveredIndexChanged: {
        if (hoveredIndex >= 0 && hoveredIndex < wallpapers.length) {
            paletteDebounce.restart();
        } else {
            paletteDebounce.stop();
            hoveredPalette = [];
            hoveredPalettePath = "";
        }
    }

    onVisibleChanged: {
        if (visible) {
            loadWsBindings();
            startScan();
            keyScope.forceActiveFocus();
        } else {
            hoveredIndex = -1;
            paletteDebounce.stop();
        }
    }

    // Встроенный Python-воркер для кэша превью (~/.cache/devx-wall-thumbs),
    // извлечения размеров, пропорций, доминирующего цвета и кадров видео через ffmpegthumbnailer
    readonly property string pythonIndexerScript:
        "import os, sys, json, hashlib, subprocess, colorsys\n" +
        "from concurrent.futures import ThreadPoolExecutor\n" +
        "try:\n" +
        "    from PIL import Image\n" +
        "    HAS_PIL = True\n" +
        "except Exception:\n" +
        "    HAS_PIL = False\n" +
        "wall_dir = os.path.expanduser(sys.argv[1])\n" +
        "cache_dir = os.path.expanduser('~/.cache/devx-wall-thumbs')\n" +
        "os.makedirs(cache_dir, exist_ok=True)\n" +
        "img_exts = {'.jpg', '.jpeg', '.png', '.webp', '.gif'}\n" +
        "vid_exts = {'.mp4', '.mkv', '.webm', '.mov'}\n" +
        "files = []\n" +
        "if os.path.isdir(wall_dir):\n" +
        "    for root, dirs, fnames in os.walk(wall_dir):\n" +
        "        rel = os.path.relpath(root, wall_dir)\n" +
        "        depth = 0 if rel == '.' else rel.count(os.sep) + 1\n" +
        "        if depth >= 2:\n" +
        "            dirs[:] = []\n" +
        "        for fn in fnames:\n" +
        "            ext = os.path.splitext(fn)[1].lower()\n" +
        "            if ext in img_exts or ext in vid_exts:\n" +
        "                files.append(os.path.join(root, fn))\n" +
        "files.sort()\n" +
        "def classify_rgb(r, g, b):\n" +
        "    h, s, v = colorsys.rgb_to_hsv(r/255.0, g/255.0, b/255.0)\n" +
        "    deg = h * 360.0\n" +
        "    if v < 0.22: return 'dark'\n" +
        "    if v > 0.80 and s < 0.22: return 'light'\n" +
        "    if s < 0.14: return 'dark' if v < 0.5 else 'light'\n" +
        "    if deg < 22 or deg >= 338: return 'red'\n" +
        "    if deg < 55: return 'orange'\n" +
        "    if deg < 165: return 'green'\n" +
        "    if deg < 205: return 'cyan'\n" +
        "    if deg < 265: return 'blue'\n" +
        "    return 'purple'\n" +
        "def analyze_thumb(tpath):\n" +
        "    if not HAS_PIL or not os.path.exists(tpath): return 'dark'\n" +
        "    try:\n" +
        "        with Image.open(tpath) as im:\n" +
        "            sm = im.convert('RGB').resize((24, 24))\n" +
        "            px = list(sm.getdata())\n" +
        "            counts = {}\n" +
        "            for r, g, b in px:\n" +
        "                c = classify_rgb(r, g, b)\n" +
        "                counts[c] = counts.get(c, 0) + 1\n" +
        "            return max(counts.items(), key=lambda x: x[1])[0]\n" +
        "    except Exception:\n" +
        "        return 'dark'\n" +
        "def process_one(p):\n" +
        "    try:\n" +
        "        st = os.stat(p)\n" +
        "        key = hashlib.md5(f'{p}:{st.st_mtime_ns}:{st.st_size}'.encode()).hexdigest()\n" +
        "    except Exception:\n" +
        "        return None\n" +
        "    meta_p = os.path.join(cache_dir, key + '.json')\n" +
        "    thumb_p = os.path.join(cache_dir, key + '.webp')\n" +
        "    if os.path.exists(meta_p) and os.path.exists(thumb_p):\n" +
        "        try:\n" +
        "            with open(meta_p, 'r') as f:\n" +
        "                d = json.load(f)\n" +
        "                d['path'] = p\n" +
        "                d['thumbPath'] = thumb_p\n" +
        "                return d\n" +
        "        except Exception:\n" +
        "            pass\n" +
        "    ext = os.path.splitext(p)[1].lower()\n" +
        "    is_vid = ext in vid_exts\n" +
        "    is_anim = False\n" +
        "    broken = False\n" +
        "    w, h = 0, 0\n" +
        "    if is_vid:\n" +
        "        try:\n" +
        "            out = subprocess.check_output(['ffprobe', '-v', 'error', '-select_streams', 'v:0', '-show_entries', 'stream=width,height', '-of', 'csv=p=0:s=x', p], timeout=3).decode().strip()\n" +
        "            if 'x' in out:\n" +
        "                w, h = map(int, out.split('x')[:2])\n" +
        "        except Exception:\n" +
        "            pass\n" +
        "        ok = False\n" +
        "        try:\n" +
        "            subprocess.run(['ffmpegthumbnailer', '-i', p, '-o', thumb_p, '-s', '400', '-q', '8'], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=5, check=True)\n" +
        "            ok = os.path.exists(thumb_p)\n" +
        "        except Exception:\n" +
        "            pass\n" +
        "        if not ok:\n" +
        "            try:\n" +
        "                subprocess.run(['ffmpeg', '-y', '-ss', '00:00:01', '-i', p, '-vframes', '1', '-vf', 'scale=400:250:force_original_aspect_ratio=increase,crop=400:250', thumb_p], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=6)\n" +
        "                ok = os.path.exists(thumb_p)\n" +
        "            except Exception:\n" +
        "                pass\n" +
        "        if not ok:\n" +
        "            broken = True\n" +
        "    else:\n" +
        "        if HAS_PIL:\n" +
        "            try:\n" +
        "                with Image.open(p) as im:\n" +
        "                    w, h = im.size\n" +
        "                    is_anim = bool(getattr(im, 'is_animated', False) and getattr(im, 'n_frames', 1) > 1)\n" +
        "                    frame = im.convert('RGB')\n" +
        "                    tw, th = 400, 250\n" +
        "                    scale = max(tw / max(1, w), th / max(1, h))\n" +
        "                    nw, nh = max(1, int(w * scale)), max(1, int(h * scale))\n" +
        "                    frame = frame.resize((nw, nh), Image.Resampling.LANCZOS)\n" +
        "                    left, top = (nw - tw) // 2, (nh - th) // 2\n" +
        "                    frame = frame.crop((left, top, left + tw, top + th))\n" +
        "                    frame.save(thumb_p, 'WEBP', quality=82)\n" +
        "            except Exception:\n" +
        "                broken = True\n" +
        "        else:\n" +
        "            try:\n" +
        "                subprocess.run(['magick', p + '[0]', '-thumbnail', '400x250^', '-gravity', 'center', '-extent', '400x250', thumb_p], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=5, check=True)\n" +
        "            except Exception:\n" +
        "                thumb_p = p\n" +
        "    color = analyze_thumb(thumb_p) if not broken else 'dark'\n" +
        "    meta = {'w': w, 'h': h, 'color': color, 'isVideo': is_vid, 'isAnimated': is_anim, 'broken': broken}\n" +
        "    try:\n" +
        "        with open(meta_p, 'w') as f:\n" +
        "            json.dump(meta, f)\n" +
        "    except Exception:\n" +
        "        pass\n" +
        "    meta['path'] = p\n" +
        "    meta['thumbPath'] = thumb_p if os.path.exists(thumb_p) else p\n" +
        "    return meta\n" +
        "with ThreadPoolExecutor(max_workers=8) as ex:\n" +
        "    res = [x for x in ex.map(process_one, files) if x is not None]\n" +
        "print(json.dumps(res))\n"

    function startScan() {
        isScanning = true;
        scanProc.command = ["python3", "-c", pythonIndexerScript, SystemState.cfgWallpaperDir];
        scanProc.running = true;
    }

    Process {
        id: scanProc
        stdout: StdioCollector {
            onStreamFinished: {
                wallWindow.isScanning = false;
                try {
                    let parsed = JSON.parse(text.trim() || "[]");
                    wallWindow.allWallpapers = parsed;
                    wallWindow.rebuildFilteredList();
                } catch (e) {
                    wallWindow.allWallpapers = [];
                    wallWindow.wallpapers = [];
                }
            }
        }
    }

    // Генерация Live-палитры Matugen на лету при наведении на картинку
    Timer {
        id: paletteDebounce
        interval: 150
        onTriggered: {
            if (wallWindow.hoveredIndex < 0 || wallWindow.hoveredIndex >= wallWindow.wallpapers.length) return;
            let item = wallWindow.wallpapers[wallWindow.hoveredIndex];
            if (!item || item.broken) return;
            wallWindow.hoveredPalettePath = item.path;
            let pyPal =
                "import os, sys, json, hashlib, subprocess, colorsys\n" +
                "src, thumb = sys.argv[1], sys.argv[2]\n" +
                "cdir = os.path.expanduser('~/.cache/devx-wall-thumbs')\n" +
                "key = hashlib.md5(src.encode()).hexdigest()\n" +
                "pfile = os.path.join(cdir, key + '.pal.json')\n" +
                "if os.path.exists(pfile):\n" +
                "    print(open(pfile).read().strip())\n" +
                "    sys.exit(0)\n" +
                "cols = []\n" +
                "try:\n" +
                "    target = thumb if os.path.exists(thumb) else src\n" +
                "    out = subprocess.check_output(['matugen', 'image', target, '--json', 'hex', '--dry-run'], stderr=subprocess.DEVNULL, timeout=3).decode()\n" +
                "    data = json.loads(out)\n" +
                "    cobj = data.get('colors', {}).get('dark', data.get('colors', {}))\n" +
                "    for k in ['primary', 'secondary', 'tertiary', 'surface_container_high', 'on_primary_container']:\n" +
                "        v = cobj.get(k)\n" +
                "        if isinstance(v, dict): v = v.get('default') or v.get('dark')\n" +
                "        if isinstance(v, str) and v.startswith('#'): cols.append(v)\n" +
                "except Exception:\n" +
                "    pass\n" +
                "if len(cols) < 4:\n" +
                "    try:\n" +
                "        from PIL import Image\n" +
                "        target = thumb if os.path.exists(thumb) else src\n" +
                "        with Image.open(target) as im:\n" +
                "            q = im.convert('RGB').resize((64, 64)).quantize(colors=5, method=2).convert('RGB')\n" +
                "            pal = sorted(set(q.getdata()), key=lambda rgb: colorsys.rgb_to_hsv(rgb[0]/255., rgb[1]/255., rgb[2]/255.)[1], reverse=True)\n" +
                "            cols = [f'#{r:02x}{g:02x}{b:02x}' for r, g, b in pal[:5]]\n" +
                "    except Exception:\n" +
                "        cols = ['#7AA2F7', '#BB9AF7', '#7DCFFF', '#1A1B26', '#C0CAF5']\n" +
                "while len(cols) < 5: cols.append(cols[-1])\n" +
                "res = json.dumps(cols[:5])\n" +
                "try: open(pfile, 'w').write(res)\n" +
                "except Exception: pass\n" +
                "print(res)\n";
            paletteProc.command = ["python3", "-c", pyPal, item.path, item.thumbPath || item.path];
            paletteProc.running = true;
        }
    }

    Process {
        id: paletteProc
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let arr = JSON.parse(text.trim() || "[]");
                    if (Array.isArray(arr) && arr.length > 0) {
                        wallWindow.hoveredPalette = arr;
                    }
                } catch (e) {
                    wallWindow.hoveredPalette = [];
                }
            }
        }
    }

    // Авто-кроп / апскейл под точное соотношение сторон и разрешение монитора
    function cropToMonitor(item) {
        if (!item || !item.path || item.isVideo || isCropping) return;
        isCropping = true;
        let pyCrop =
            "import os, sys\n" +
            "from PIL import Image\n" +
            "src, tw, th = sys.argv[1], int(sys.argv[2]), int(sys.argv[3])\n" +
            "base, ext = os.path.splitext(src)\n" +
            "if ext.lower() == '.gif': ext = '.png'\n" +
            "dst = f'{base}_{tw}x{th}{ext}'\n" +
            "with Image.open(src) as im:\n" +
            "    rgb = im.convert('RGB')\n" +
            "    w, h = rgb.size\n" +
            "    target_ratio = tw / max(1, th)\n" +
            "    src_ratio = w / max(1, h)\n" +
            "    if src_ratio > target_ratio:\n" +
            "        nw = int(h * target_ratio)\n" +
            "        left = (w - nw) // 2\n" +
            "        cropped = rgb.crop((left, 0, left + nw, h))\n" +
            "    else:\n" +
            "        nh = int(w / target_ratio)\n" +
            "        top = (h - nh) // 2\n" +
            "        cropped = rgb.crop((0, top, w, top + nh))\n" +
            "    if cropped.width < tw or cropped.height < th:\n" +
            "        cropped = cropped.resize((tw, th), Image.Resampling.LANCZOS)\n" +
            "    cropped.save(dst, quality=95)\n" +
            "print(dst)\n";
        cropProc.command = ["python3", "-c", pyCrop, item.path, String(monitorWidth), String(monitorHeight)];
        cropProc.running = true;
    }

    Process {
        id: cropProc
        stdout: StdioCollector {
            onStreamFinished: {
                wallWindow.isCropping = false;
                let outPath = text.trim();
                if (outPath !== "") {
                    wallWindow.startScan();
                }
            }
        }
    }

    // Удаление битого файла
    function deleteBrokenFile(item) {
        if (!item || !item.path) return;
        Quickshell.execDetached(["sh", "-c", "gio trash \"$1\" 2>/dev/null || rm -f \"$1\"", "sh", item.path]);
        allWallpapers = allWallpapers.filter(w => w.path !== item.path);
        rebuildFilteredList();
    }

    // Сохранение и загрузка per-workspace привязок
    function loadWsBindings() {
        wsLoadProc.command = ["sh", "-c", "cat \"$HOME/.cache/devx-wall-ws.json\" 2>/dev/null || echo '{}'"];
        wsLoadProc.running = true;
    }

    function saveWsBindings() {
        let payload = JSON.stringify({
            defaultWall: defaultGlobalWallpaper,
            workspaces: wsWallpaperMap
        });
        Quickshell.execDetached(["sh", "-c", "mkdir -p \"$HOME/.cache\" && printf '%s' \"$1\" > \"$HOME/.cache/devx-wall-ws.json\"", "sh", payload]);
    }

    Process {
        id: wsLoadProc
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let parsed = JSON.parse(text.trim() || "{}");
                    wallWindow.defaultGlobalWallpaper = parsed.defaultWall || "";
                    wallWindow.wsWallpaperMap = parsed.workspaces || {};
                } catch (e) {
                    wallWindow.wsWallpaperMap = {};
                }
            }
        }
    }

    // Автоматическое переключение обоев при смене воркспейса Hyprland (для per-workspace привязок)
    Connections {
        target: Hyprland
        function onFocusedWorkspaceChanged() {
            if (!Hyprland.focusedWorkspace) return;
            let wsKey = String(Hyprland.focusedWorkspace.id);
            let boundPath = wallWindow.wsWallpaperMap[wsKey];
            if (boundPath && boundPath !== "") {
                wallWindow.dispatchWallpaperBackend(boundPath, "0.5,0.5", "960,540", true);
            } else if (wallWindow.defaultGlobalWallpaper !== "" && Object.keys(wallWindow.wsWallpaperMap).length > 0) {
                wallWindow.dispatchWallpaperBackend(wallWindow.defaultGlobalWallpaper, "0.5,0.5", "960,540", true);
            }
        }
    }

    function dispatchWallpaperBackend(path, normPos, pxPos, skipMatugen) {
        let script = Quickshell.env("HOME") + "/.local/bin/devx-wall";
        Quickshell.execDetached([
            "env",
            "DEVX_TRANSITION_TYPE=" + currentTransition,
            "DEVX_TRANSITION_POS=" + normPos,
            "DEVX_TRANSITION_POS_PX=" + pxPos,
            "DEVX_MONITOR=" + monitorName,
            "DEVX_SKIP_MATUGEN=" + (skipMatugen ? "1" : "0"),
            script,
            path
        ]);
    }

    function applyWallpaper(itemOrPath, normPos, pxPos) {
        let path = (typeof itemOrPath === "string") ? itemOrPath : (itemOrPath ? itemOrPath.path : "");
        if (!path) return;

        let nPos = normPos || "0.50,0.50";
        let pPos = pxPos || (Math.round(monitorWidth / 2) + "," + Math.round(monitorHeight / 2));

        if (targetWorkspace > 0) {
            let nextMap = Object.assign({}, wsWallpaperMap);
            nextMap[String(targetWorkspace)] = path;
            wsWallpaperMap = nextMap;
            saveWsBindings();

            let activeWs = Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : targetWorkspace;
            if (activeWs === targetWorkspace) {
                dispatchWallpaperBackend(path, nPos, pPos, false);
            }
        } else {
            defaultGlobalWallpaper = path;
            saveWsBindings();
            dispatchWallpaperBackend(path, nPos, pPos, false);
        }

        SystemState.wallpaperPickerOpen = false;
    }

    function applyRandomWallpaper() {
        if (wallpapers.length === 0) return;
        let idx = Math.floor(Math.random() * wallpapers.length);
        if (wallpapers.length > 1 && idx === currentIndex) {
            idx = (idx + 1) % wallpapers.length;
        }
        currentIndex = idx;
        applyWallpaper(wallpapers[idx], "0.50,0.50", Math.round(monitorWidth / 2) + "," + Math.round(monitorHeight / 2));
    }

    function resolutionMeta(w, h) {
        let maxD = Math.max(w || 0, h || 0);
        let minD = Math.min(w || 0, h || 0);
        if (maxD === 0) return { tag: "", color: Theme.textSecondary };
        if (maxD >= 3800 || minD >= 2100) return { tag: "4K", color: "#22C55E" };
        if (maxD >= 2500 || minD >= 1400) return { tag: "2K", color: "#38BDF8" };
        if (maxD >= 1900 && minD >= 1000) return { tag: "FHD", color: Theme.textPrimary };
        return { tag: "LOW", color: "#FACC15" };
    }

    function aspectMeta(w, h) {
        if (!w || !h) return "";
        if (h > w) return "VERTICAL";
        let r = w / h;
        if (Math.abs(r - 32 / 9) < 0.2) return "32:9";
        if (Math.abs(r - 21 / 9) < 0.15) return "21:9";
        if (Math.abs(r - 16 / 9) < 0.08) return "16:9";
        if (Math.abs(r - 16 / 10) < 0.06) return "16:10";
        if (Math.abs(r - 4 / 3) < 0.06) return "4:3";
        return (Math.round(r * 10) / 10) + ":1";
    }

    function workspaceForPath(p) {
        for (let k in wsWallpaperMap) {
            if (wsWallpaperMap[k] === p) return k;
        }
        return "";
    }

    MouseArea {
        anchors.fill: parent
        onClicked: SystemState.wallpaperPickerOpen = false
    }

    Rectangle {
        id: modalBox
        anchors.centerIn: parent
        width: Math.min(parent.width - 64, 980)
        height: Math.min(parent.height - 96, 610)
        radius: Theme.radiusOuter
        color: Theme.bgBase
        border.width: 1
        border.color: Theme.borderActive

        MouseArea { anchors.fill: parent }

        FocusScope {
            id: keyScope
            anchors.fill: parent
            focus: true

            Keys.onEscapePressed: SystemState.wallpaperPickerOpen = false
            Keys.onReturnPressed: wallWindow.applyWallpaper(wallWindow.wallpapers[wallWindow.currentIndex])
            Keys.onLeftPressed: if (wallWindow.currentIndex > 0) wallWindow.currentIndex--
            Keys.onRightPressed: if (wallWindow.currentIndex < wallWindow.wallpapers.length - 1) wallWindow.currentIndex++
            Keys.onUpPressed: if (wallWindow.currentIndex >= 3) wallWindow.currentIndex -= 3
            Keys.onDownPressed: if (wallWindow.currentIndex + 3 < wallWindow.wallpapers.length) wallWindow.currentIndex += 3
            Keys.onPressed: (event) => {
                if (event.key === Qt.Key_R) {
                    wallWindow.applyRandomWallpaper();
                    event.accepted = true;
                } else if (event.key === Qt.Key_T) {
                    wallWindow.transitionIndex = (wallWindow.transitionIndex + 1) % wallWindow.transitionEffects.length;
                    event.accepted = true;
                } else if (event.key === Qt.Key_C) {
                    wallWindow.cropToMonitor(wallWindow.wallpapers[wallWindow.currentIndex]);
                    event.accepted = true;
                }
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 18
                spacing: 10

                // =============================================================
                // ВЕРХНЯЯ СТРОКА: ЗАГОЛОВОК, СЧЁТЧИК, МОНИТОР, RANDOM
                // =============================================================
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Text {
                        text: "WALLPAPER SELECTOR // MATUGEN SYNC"
                        font.family: Theme.fontMono
                        font.pixelSize: 12
                        font.bold: true
                        color: Theme.accentPrimary
                    }

                    // Счётчик найденных обоев (42 / 180)
                    Rectangle {
                        height: 20
                        width: countTxt.implicitWidth + 12
                        radius: 6
                        color: Theme.bgElevated
                        border.width: 1
                        border.color: Theme.borderDefault

                        Text {
                            id: countTxt
                            anchors.centerIn: parent
                            text: wallWindow.isScanning
                                  ? "INDEXING..."
                                  : (wallWindow.wallpapers.length + " / " + wallWindow.allWallpapers.length)
                            font.family: Theme.fontMono
                            font.pixelSize: 9
                            font.bold: true
                            color: Theme.textPrimary
                        }
                    }

                    // Подсказка имени и разрешения активного монитора
                    Rectangle {
                        height: 20
                        width: monTxt.implicitWidth + 12
                        radius: 6
                        color: Theme.bgCard
                        border.width: 1
                        border.color: Theme.borderDefault

                        Text {
                            id: monTxt
                            anchors.centerIn: parent
                            text: "󰍹 " + wallWindow.monitorName + " • " + wallWindow.monitorWidth + "x" + wallWindow.monitorHeight
                            font.family: Theme.fontMono
                            font.pixelSize: 9
                            color: Theme.textSecondary
                        }
                    }

                    Item { Layout.fillWidth: true }

                    Rectangle {
                        height: 22
                        width: rndTxt.implicitWidth + 14
                        radius: 6
                        color: rndMouse.containsMouse ? Theme.accentPrimary : Theme.bgCard
                        border.width: 1
                        border.color: Theme.accentPrimary

                        Text {
                            id: rndTxt
                            anchors.centerIn: parent
                            text: "󰒟 RANDOM [R]"
                            font.family: Theme.fontMono
                            font.pixelSize: 9
                            font.bold: true
                            color: rndMouse.containsMouse ? Theme.bgBase : Theme.accentPrimary
                        }

                        MouseArea {
                            id: rndMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: wallWindow.applyRandomWallpaper()
                        }
                    }

                    Text {
                        text: "[←↑↓→] [ENTER] [ESC]"
                        font.family: Theme.fontMono
                        font.pixelSize: 9
                        color: Theme.textSecondary
                    }
                }

                // =============================================================
                // ВТОРАЯ СТРОКА: 8-ЦВЕТОВОЙ ФИЛЬТР, ЭФФЕКТ ПЕРЕХОДА, ВОРКСПЕЙС, КРОП
                // =============================================================
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    // Палитра из 8 базовых цветов для фильтрации
                    Rectangle {
                        height: 26
                        width: colorRow.implicitWidth + 14
                        radius: 8
                        color: Theme.bgCard
                        border.width: 1
                        border.color: wallWindow.selectedColorFilter !== "" ? Theme.accentPrimary : Theme.borderDefault

                        Row {
                            id: colorRow
                            anchors.centerIn: parent
                            spacing: 6

                            // Кнопка сброса фильтра
                            Rectangle {
                                width: 14
                                height: 14
                                radius: 7
                                color: wallWindow.selectedColorFilter === "" ? Theme.accentPrimary : Theme.bgElevated
                                border.width: 1
                                border.color: Theme.borderActive

                                Text {
                                    anchors.centerIn: parent
                                    text: "✦"
                                    font.pixelSize: 8
                                    color: wallWindow.selectedColorFilter === "" ? Theme.bgBase : Theme.textSecondary
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: wallWindow.selectedColorFilter = ""
                                }
                            }

                            Repeater {
                                model: wallWindow.colorFilterItems

                                delegate: Rectangle {
                                    required property var modelData
                                    readonly property bool active: wallWindow.selectedColorFilter === modelData.id

                                    width: 14
                                    height: 14
                                    radius: 7
                                    color: modelData.hex
                                    border.width: active ? 2 : 1
                                    border.color: active ? "#FFFFFF" : Qt.rgba(1, 1, 1, 0.25)
                                    scale: active ? 1.18 : (cDotMouse.containsMouse ? 1.12 : 1.0)

                                    Behavior on scale { NumberAnimation { duration: 110 } }

                                    MouseArea {
                                        id: cDotMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            wallWindow.selectedColorFilter = active ? "" : modelData.id;
                                        }
                                    }
                                }
                            }
                        }
                    }

                    Item { Layout.fillWidth: true }

                    // Выбор типа анимации перехода (grow, wipe, fade, outer, wave)
                    Rectangle {
                        height: 26
                        width: fxTxt.implicitWidth + 14
                        radius: 8
                        color: fxMouse.containsMouse ? Theme.bgElevated : Theme.bgCard
                        border.width: 1
                        border.color: fxMouse.containsMouse ? Theme.accentPrimary : Theme.borderDefault

                        Text {
                            id: fxTxt
                            anchors.centerIn: parent
                            text: "󰿣 FX: " + wallWindow.currentTransition.toUpperCase() + " [T]"
                            font.family: Theme.fontMono
                            font.pixelSize: 9
                            font.bold: true
                            color: Theme.textPrimary
                        }

                        MouseArea {
                            id: fxMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            onClicked: (mouse) => {
                                let len = wallWindow.transitionEffects.length;
                                if (mouse.button === Qt.RightButton) {
                                    wallWindow.transitionIndex = (wallWindow.transitionIndex - 1 + len) % len;
                                } else {
                                    wallWindow.transitionIndex = (wallWindow.transitionIndex + 1) % len;
                                }
                            }
                        }
                    }

                    // Привязка обоев к конкретному воркспейсу Hyprland
                    Rectangle {
                        height: 26
                        width: wsTargetTxt.implicitWidth + 14
                        radius: 8
                        color: wallWindow.targetWorkspace > 0 ? Qt.alpha(Theme.accentPrimary, 0.16) : Theme.bgCard
                        border.width: 1
                        border.color: wallWindow.targetWorkspace > 0 ? Theme.accentPrimary : Theme.borderDefault

                        Text {
                            id: wsTargetTxt
                            anchors.centerIn: parent
                            text: wallWindow.targetWorkspace === 0
                                  ? "󰖯 TARGET: ALL WS"
                                  : ("󰖯 BIND: WS 0" + wallWindow.targetWorkspace)
                            font.family: Theme.fontMono
                            font.pixelSize: 9
                            font.bold: true
                            color: wallWindow.targetWorkspace > 0 ? Theme.accentPrimary : Theme.textPrimary
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            onClicked: (mouse) => {
                                if (mouse.button === Qt.RightButton) {
                                    wallWindow.targetWorkspace = 0;
                                } else {
                                    wallWindow.targetWorkspace = (wallWindow.targetWorkspace + 1) % 10;
                                }
                            }
                        }
                    }

                    // Кнопка авто-кропа/апскейла выбранных обоев под разрешение монитора
                    Rectangle {
                        height: 26
                        width: cropBtnTxt.implicitWidth + 14
                        radius: 8
                        color: cropBtnMouse.containsMouse ? Theme.bgElevated : Theme.bgCard
                        border.width: 1
                        border.color: cropBtnMouse.containsMouse ? Theme.accentPrimary : Theme.borderDefault
                        opacity: wallWindow.wallpapers.length > 0 ? 1.0 : 0.45

                        Text {
                            id: cropBtnTxt
                            anchors.centerIn: parent
                            text: wallWindow.isCropping ? "󰆞 CROPPING..." : "󰆞 FIT MONITOR [C]"
                            font.family: Theme.fontMono
                            font.pixelSize: 9
                            font.bold: true
                            color: cropBtnMouse.containsMouse ? Theme.accentPrimary : Theme.textPrimary
                        }

                        MouseArea {
                            id: cropBtnMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (wallWindow.wallpapers.length > 0) {
                                    wallWindow.cropToMonitor(wallWindow.wallpapers[wallWindow.currentIndex]);
                                }
                            }
                        }
                    }
                }

                // =============================================================
                // СЕТКА ОБОЕВ (3 КОЛОНКИ)
                // =============================================================
                GridView {
                    id: grid
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    cacheBuffer: 480
                    cellWidth: Math.floor(width / 3)
                    cellHeight: 162
                    model: wallWindow.wallpapers
                    currentIndex: wallWindow.currentIndex

                    delegate: Item {
                        id: cardItem
                        required property var modelData
                        required property int index

                        width: grid.cellWidth
                        height: grid.cellHeight

                        readonly property bool isSelected: index === wallWindow.currentIndex
                        readonly property bool isHovered: index === wallWindow.hoveredIndex
                        readonly property string fileName: (modelData.path || "").split("/").pop()
                        readonly property var resInfo: wallWindow.resolutionMeta(modelData.w, modelData.h)
                        readonly property string aspectTag: wallWindow.aspectMeta(modelData.w, modelData.h)
                        readonly property string boundWs: wallWindow.workspaceForPath(modelData.path)
                        readonly property bool isBroken: Boolean(modelData.broken) || thumbImg.status === Image.Error

                        Rectangle {
                            id: cardBox
                            anchors.fill: parent
                            anchors.margins: 5
                            radius: Theme.radiusInner
                            color: Theme.bgCard
                            border.width: isSelected ? 2 : 1
                            border.color: isBroken
                                          ? "#F43F5E"
                                          : (isSelected ? Theme.accentPrimary : Theme.borderDefault)
                            clip: true

                            // 1. Пульсирующий скелетон при декодировании (Image.Loading)
                            Rectangle {
                                id: skeletonBox
                                anchors.fill: parent
                                anchors.margins: 3
                                radius: Math.max(4, Theme.radiusInner - 2)
                                visible: thumbImg.status === Image.Loading
                                gradient: Gradient {
                                    orientation: Gradient.Horizontal
                                    GradientStop { position: 0.0; color: Theme.bgCard }
                                    GradientStop { position: 0.5; color: Theme.bgElevated }
                                    GradientStop { position: 1.0; color: Theme.bgCard }
                                }

                                SequentialAnimation on opacity {
                                    running: skeletonBox.visible
                                    loops: Animation.Infinite
                                    NumberAnimation { to: 0.35; duration: 650; easing.type: Easing.InOutSine }
                                    NumberAnimation { to: 1.0; duration: 650; easing.type: Easing.InOutSine }
                                }
                            }

                            // 2. Статичное кэшированное превью из ~/.cache/devx-wall-thumbs
                            Image {
                                id: thumbImg
                                anchors.fill: parent
                                anchors.margins: 3
                                source: (!modelData.broken && modelData.thumbPath) ? ("file://" + modelData.thumbPath) : ""
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                cache: true
                                sourceSize: Qt.size(320, 200)
                                visible: !cardItem.isBroken && status === Image.Ready
                                opacity: status === Image.Ready ? 1.0 : 0.0
                                Behavior on opacity { NumberAnimation { duration: 180 } }
                            }

                            // 3. Живое воспроизведение GIF / WebP при наведении
                            Loader {
                                anchors.fill: parent
                                anchors.margins: 3
                                active: Boolean(modelData.isAnimated) && (cardItem.isHovered || cardItem.isSelected) && !cardItem.isBroken
                                sourceComponent: AnimatedImage {
                                    source: "file://" + modelData.path
                                    fillMode: Image.PreserveAspectCrop
                                    playing: true
                                    cache: false
                                }
                            }

                            // 4. Заглушка для битых файлов с кнопкой удаления
                            Rectangle {
                                anchors.fill: parent
                                anchors.margins: 3
                                color: "#1A0B10"
                                visible: cardItem.isBroken
                                z: 8

                                Column {
                                    anchors.centerIn: parent
                                    spacing: 6

                                    Text {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        text: "󰀦"
                                        font.family: Theme.fontMono
                                        font.pixelSize: 22
                                        color: "#F43F5E"
                                    }

                                    Text {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        text: "CORRUPT FILE"
                                        font.family: Theme.fontMono
                                        font.pixelSize: 8
                                        font.bold: true
                                        color: "#FDA4AF"
                                    }

                                    Rectangle {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        height: 20
                                        width: delTxt.implicitWidth + 12
                                        radius: 5
                                        color: delMouse.containsMouse ? "#F43F5E" : Qt.alpha("#F43F5E", 0.22)
                                        border.width: 1
                                        border.color: "#F43F5E"

                                        Text {
                                            id: delTxt
                                            anchors.centerIn: parent
                                            text: "󰆴 DELETE"
                                            font.family: Theme.fontMono
                                            font.pixelSize: 8
                                            font.bold: true
                                            color: "#FFFFFF"
                                        }

                                        MouseArea {
                                            id: delMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: wallWindow.deleteBrokenFile(modelData)
                                        }
                                    }
                                }
                            }

                            // 5. Верхние бейджи: Разрешение (4K/2K/FHD/LOW), Пропорции (16:9/21:9/VERTICAL), GIF/MP4
                            Row {
                                anchors.left: parent.left
                                anchors.top: parent.top
                                anchors.margins: 7
                                spacing: 4
                                visible: !cardItem.isBroken
                                z: 5

                                // Бейдж качества разрешения
                                Rectangle {
                                    visible: cardItem.resInfo.tag !== ""
                                    height: 15
                                    width: resTagTxt.implicitWidth + 8
                                    radius: 4
                                    color: "#CC0B0D12"
                                    border.width: 1
                                    border.color: cardItem.resInfo.color

                                    Text {
                                        id: resTagTxt
                                        anchors.centerIn: parent
                                        text: cardItem.resInfo.tag
                                        font.family: Theme.fontMono
                                        font.pixelSize: 7
                                        font.bold: true
                                        color: cardItem.resInfo.color
                                    }
                                }

                                // Бейдж соотношения сторон
                                Rectangle {
                                    visible: cardItem.aspectTag !== ""
                                    height: 15
                                    width: aspTagTxt.implicitWidth + 8
                                    radius: 4
                                    color: "#CC0B0D12"
                                    border.width: 1
                                    border.color: cardItem.aspectTag === "VERTICAL" ? "#C084FC" : Theme.borderDefault

                                    Text {
                                        id: aspTagTxt
                                        anchors.centerIn: parent
                                        text: cardItem.aspectTag
                                        font.family: Theme.fontMono
                                        font.pixelSize: 7
                                        font.bold: true
                                        color: cardItem.aspectTag === "VERTICAL" ? "#C084FC" : Theme.textSecondary
                                    }
                                }

                                // Бейдж анимированных или видео-обоев
                                Rectangle {
                                    visible: Boolean(modelData.isVideo || modelData.isAnimated)
                                    height: 15
                                    width: mediaTagTxt.implicitWidth + 8
                                    radius: 4
                                    color: "#CC0B0D12"
                                    border.width: 1
                                    border.color: Theme.accentPrimary

                                    Text {
                                        id: mediaTagTxt
                                        anchors.centerIn: parent
                                        text: modelData.isVideo ? "󰕧 MP4" : "GIF"
                                        font.family: Theme.fontMono
                                        font.pixelSize: 7
                                        font.bold: true
                                        color: Theme.accentPrimary
                                    }
                                }
                            }

                            // Бейдж привязанного воркспейса в правом верхнем углу
                            Rectangle {
                                visible: cardItem.boundWs !== "" && !cardItem.isBroken
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.margins: 7
                                height: 15
                                width: wsPinTxt.implicitWidth + 8
                                radius: 4
                                color: Theme.accentPrimary
                                z: 5

                                Text {
                                    id: wsPinTxt
                                    anchors.centerIn: parent
                                    text: "WS 0" + cardItem.boundWs
                                    font.family: Theme.fontMono
                                    font.pixelSize: 7
                                    font.bold: true
                                    color: Theme.bgBase
                                }
                            }

                            // 6. Live-превью палитры Matugen (5 цветовых кружков при наведении)
                            Rectangle {
                                id: palettePill
                                visible: cardItem.isHovered
                                         && !cardItem.isBroken
                                         && wallWindow.hoveredPalettePath === modelData.path
                                         && wallWindow.hoveredPalette.length > 0
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.bottom: titleBar.top
                                anchors.bottomMargin: 5
                                height: 22
                                width: swatchRow.implicitWidth + 12
                                radius: 11
                                color: "#D90B0D12"
                                border.width: 1
                                border.color: Theme.borderActive
                                z: 6

                                Row {
                                    id: swatchRow
                                    anchors.centerIn: parent
                                    spacing: 5

                                    Repeater {
                                        model: wallWindow.hoveredPalette

                                        delegate: Rectangle {
                                            required property string modelData
                                            width: 12
                                            height: 12
                                            radius: 6
                                            color: modelData
                                            border.width: 1
                                            border.color: Qt.rgba(1, 1, 1, 0.35)
                                        }
                                    }
                                }
                            }

                            // 7. Нижняя полоса с именем файла
                            Rectangle {
                                id: titleBar
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                anchors.margins: 3
                                height: 22
                                color: "#CC000000"
                                z: 5

                                Text {
                                    anchors.centerIn: parent
                                    width: parent.width - 12
                                    horizontalAlignment: Text.AlignHCenter
                                    text: cardItem.fileName
                                    font.family: Theme.fontMono
                                    font.pixelSize: 9
                                    font.bold: cardItem.isSelected
                                    color: cardItem.isSelected ? Theme.accentPrimary : Theme.textPrimary
                                    elide: Text.ElideMiddle
                                }
                            }

                            // Клик по карточке (с расчётом позиции курсора для анимации перехода swww)
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                hoverEnabled: true
                                visible: !cardItem.isBroken
                                z: 4

                                onEntered: {
                                    wallWindow.currentIndex = index;
                                    wallWindow.hoveredIndex = index;
                                }
                                onExited: {
                                    if (wallWindow.hoveredIndex === index) {
                                        wallWindow.hoveredIndex = -1;
                                    }
                                }
                                onClicked: (mouse) => {
                                    let winPt = mapToItem(null, mouse.x, mouse.y);
                                    let nx = Math.max(0.0, Math.min(1.0, winPt.x / Math.max(1, wallWindow.width))).toFixed(2);
                                    let ny = Math.max(0.0, Math.min(1.0, winPt.y / Math.max(1, wallWindow.height))).toFixed(2);
                                    let px = Math.round(nx * wallWindow.monitorWidth) + "," + Math.round(ny * wallWindow.monitorHeight);
                                    wallWindow.applyWallpaper(modelData, nx + "," + ny, px);
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}