pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "../../../../theme"
import "../../../../services"

PanelWindow {
    id: wallWindow
    property alias keyScope: keyScope

    visible: SystemState.wallpaperPickerOpen
    WlrLayershell.namespace: "devx-wallpaper-picker"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.exclusionMode: ExclusionMode.Ignore

    // 100% edge-to-edge full-bleed viewport (zero outer margins, zero modal box)
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "transparent"

    // =========================================================================
    // ТОЛЬКО ЭТИ ДВЕ ДИРЕКТОРИИ СКАНИРУЮТСЯ ПИКЕРОМ
    // =========================================================================
    readonly property string homeDir: Quickshell.env("HOME")
    readonly property string wallHelper: homeDir + "/.config/quickshell/scripts/wall_helper"
    readonly property string wsCachePath: homeDir + "/.cache/devx-wall-ws.json"
    readonly property string uiCfgPath: homeDir + "/.config/quickshell/devx-ui.json"

    readonly property var wallpaperDirs: {
        const base = (SystemState.cfgWallpaperDir || (homeDir + "/Pictures/Wallpapers")).replace(/\/+$/, "");
        const live = homeDir + "/Pictures/LiveWallpapers";
        return base === live ? [base] : [base, live];
    }

    // =========================================================================
    // MASTER COLOR PALETTE — 16-BIT PIXEL GRIMOIRE (OBSIDIAN × GOLD × CRIMSON)
    // =========================================================================
    readonly property color cObsidian:      "#0d0c12"
    readonly property color cBurgundy:      "#5c1a28"
    readonly property color cBurgundyDeep:  "#3b0f18"
    readonly property color cBurgundyLit:   "#6f2031"
    readonly property color cWaxCrimson:    "#7d1c2e"
    readonly property color cGold:          "#d4af37"
    readonly property color cGoldBright:    "#f4dc86"
    readonly property color cGoldSpec:      "#f6df8f"
    readonly property color cBronzeMid:     "#b78f2c"
    readonly property color cBronzeDark:    "#8f7222"
    readonly property color cBronzeDeep:    "#4c3910"
    readonly property color cIvory:         "#f5ebd6"
    readonly property color cParchment:     "#efe2c6"
    readonly property color cParchmentMid:  "#e0d2b6"
    readonly property color cParchmentEdge: "#cbb893"
    readonly property color cParchmentAged: "#ad9978"
    readonly property color cInk:           "#2a1a12"

    // Дополнительные токены пиксельного интерфейса
    readonly property bool pixelMode: true
    readonly property bool showRoundMedallions: false
    readonly property color cPixelBgDeep:   "#08070d"
    readonly property color cPixelPanel:    "#14111b"
    readonly property color cPixelSlate:    "#221d2b"
    readonly property color cPixelBevelHi:  "#f9e7a2"
    readonly property color cPixelBevelLo:  "#4c3610"
    readonly property color cPixelGrid:     "#2e2418"
    readonly property color cPixelStatic:   "#7dd3fc"
    readonly property color cPixelLive:     "#ff4d6d"

    readonly property real uiScale: {
        const w = width > 0 ? width : monitorWidth;
        const h = height > 0 ? height : monitorHeight;
        return Math.max(0.66, Math.min(1.0, Math.min(w / 1920, h / 1080)));
    }
    readonly property int px: Math.max(2, Math.round(2 * uiScale))
    property string pixelFont: "monospace"
    readonly property string fontPixel: pixelFont

    function pickPixelFont(): string {
        const wanted = [
            "Silkscreen",
            "Pixelify Sans",
            "Terminus",
            "VT323",
            "Fixedsys Excelsior",
            "JetBrainsMono Nerd Font Mono",
            "JetBrains Mono",
            "Liberation Mono",
            "DejaVu Sans Mono"
        ];
        const installed = Qt.fontFamilies();
        for (let i = 0; i < wanted.length; i++) {
            if (installed.indexOf(wanted[i]) !== -1) return wanted[i];
        }
        return "monospace";
    }

    // =========================================================================
    // ДВИЖОК СТИЛЯ И АНИМАЦИЙ (синхронизируется с Settings devx-ui.json)
    // =========================================================================
    property string stylePreset: "oneui"
    property string colorMode: "dark"
    property int autoDarkFrom: 19
    property int autoDarkTo: 7
    property string accentMode: "preset"
    property color customAccent: "#d4af37"
    property bool dynamicColor: false
    property real radiusOverride: -1
    property real opacityOverride: -1
    property real fontScale: 1.0
    property string density: "normal"
    property string iconStyle: "preset"
    property string selStyle: "preset"
    property string fontOverride: ""
    property real winScale: 1.0
    property bool solidSurfaces: false

    property string animProfile: "auto"
    property real animSpeed: 1.0
    property real overshootMul: 1.0
    property bool reduceMotion: false
    property bool animWindow: true
    property bool animTabs: true
    property bool animHover: true
    property string tabAnimOverride: "auto"
    property bool perfMode: false

    property int nowHour: new Date().getHours()
    property color sysBgBase: Theme.bgBase
    property color sysBgCard: Theme.bgCard
    property color sysBgElevated: Theme.bgElevated
    property color sysAccent: Theme.accentPrimary
    property color sysText: Theme.textPrimary
    property color sysSubtext: Theme.textSecondary
    property color sysBorder: Theme.borderDefault
    property color sysBorderActive: Theme.borderActive

    readonly property var uiCfgKeys: [
        "stylePreset", "colorMode", "autoDarkFrom", "autoDarkTo", "accentMode", "customAccent", "dynamicColor",
        "radiusOverride", "opacityOverride", "fontScale", "density", "iconStyle", "selStyle",
        "fontOverride", "winScale", "solidSurfaces",
        "animProfile", "animSpeed", "overshootMul", "reduceMotion", "animWindow", "animTabs", "animHover", "tabAnimOverride", "perfMode"
    ]

    readonly property var animProfileMap: ({
        "oneui":   { id: "oneui",   mul: 1.0,  std: Easing.OutCubic, emph: Easing.OutBack,  ov: 1.15 },
        "m3":      { id: "m3",      mul: 1.15, std: Easing.OutExpo,  emph: Easing.OutBack,  ov: 1.7  },
        "coloros": { id: "coloros", mul: 1.2,  std: Easing.OutQuint, emph: Easing.OutBack,  ov: 0.9  },
        "hyperos": { id: "hyperos", mul: 0.95, std: Easing.OutExpo,  emph: Easing.OutBack,  ov: 1.0  },
        "ios":     { id: "ios",     mul: 1.1,  std: Easing.OutQuart, emph: Easing.OutBack,  ov: 1.3  },
        "fluent":  { id: "fluent",  mul: 0.8,  std: Easing.OutQuart, emph: Easing.OutCubic, ov: 0.0  },
        "macos":   { id: "macos",   mul: 1.0,  std: Easing.OutCubic, emph: Easing.OutBack,  ov: 0.6  },
        "gnome":   { id: "gnome",   mul: 0.9,  std: Easing.OutCubic, emph: Easing.OutCubic, ov: 0.0  },
        "kde":     { id: "kde",     mul: 0.85, std: Easing.OutQuad,  emph: Easing.OutQuad,  ov: 0.0  },
        "playful": { id: "playful", mul: 1.3,  std: Easing.OutBack,  emph: Easing.OutBack,  ov: 2.4  },
        "minimal": { id: "minimal", mul: 0.6,  std: Easing.OutQuad,  emph: Easing.OutQuad,  ov: 0.0  },
        "off":     { id: "off",     mul: 0.0,  std: Easing.Linear,   emph: Easing.Linear,   ov: 0.0  }
    })

    readonly property var sty: {
        const _r = Theme.stylePacksRev;
        return Theme.presetFor(stylePreset);
    }
    readonly property string effectiveAnimId: reduceMotion ? "minimal" : (animProfile === "auto" ? sty.anim : animProfile)
    readonly property var mot: animProfileMap[effectiveAnimId] || animProfileMap["oneui"]
    readonly property bool isDark: colorMode === "dark" || (colorMode === "auto" && inRange(nowHour, autoDarkFrom, autoDarkTo))
    readonly property color cAccent: cGold
    readonly property color cText: cIvory
    readonly property color cSubtext: cParchmentAged

    readonly property real durMul: mot.mul * animSpeed * (perfMode ? 0.6 : 1.0)
    readonly property int easeStd: mot.std
    readonly property int easeEmph: perfMode ? mot.std : mot.emph
    readonly property real overshoot: mot.ov * overshootMul
    readonly property bool hoverFx: animHover && !perfMode && durMul > 0

    function inRange(h: int, from: int, to: int): bool {
        if (from === to) return false;
        return from < to ? (h >= from && h < to) : (h >= from || h < to);
    }
    function dur(ms: int): int { return Math.round(ms * durMul); }
    function closePicker(): void { SystemState.wallpaperPickerOpen = false; }

    function applyUiCfg(d): void {
        if (!d) return;
        const ov = (d.componentOverrides && d.componentOverrides["devx-wallpaper-picker"] && d.componentOverrides["devx-wallpaper-picker"].enabled === true)
            ? d.componentOverrides["devx-wallpaper-picker"] : null;
        for (let i = 0; i < uiCfgKeys.length; i++) {
            const k = uiCfgKeys[i];
            const rawVal = (ov && ov[k] !== undefined && ov[k] !== null) ? ov[k] : d[k];
            if (rawVal !== undefined && rawVal !== null && wallWindow[k] !== rawVal) {
                wallWindow[k] = rawVal;
            }
        }
    }

    Connections {
        target: Theme
        function onComponentOverrideChanged(id: string): void {
            if ((id === "" || id === "devx-wallpaper-picker") && Theme._rawUiCfg && Object.keys(Theme._rawUiCfg).length > 0) {
                wallWindow.applyUiCfg(Theme._rawUiCfg);
            }
        }
    }

    Timer {
        id: uiCfgReloadDebounce
        interval: 45
        onTriggered: uiCfgFile.reload()
    }

    FileView {
        id: uiCfgFile
        path: wallWindow.uiCfgPath
        blockLoading: false
        watchChanges: true
        property string _lastUiCfgRaw: ""
        onFileChanged: uiCfgReloadDebounce.restart()
        onLoaded: {
            const raw = (text() || "").trim();
            if (!raw || raw === _lastUiCfgRaw) return;
            _lastUiCfgRaw = raw;
            try { wallWindow.applyUiCfg(JSON.parse(raw)); } catch (e) {}
        }
    }

    // =========================================================================
    // СОСТОЯНИЕ И ДАННЫЕ
    // =========================================================================
    property var allWallpapers: []
    property var wallpapers: []
    property var filterClusters: []

    property int currentIndex: 0
    property int hoveredIndex: -1
    property string selectedClusterHex: ""
    property string searchQuery: ""
    property bool searchOpen: false
    property bool peekMode: false
    property bool isScanning: false
    property bool isCropping: false

    // Состояние удаления, избранного и фильтрации (ALL / STATIC / LIVE)
    property bool confirmDelete: false
    property string deleteTargetPath: ""
    property var favoritePaths: ({})
    property bool onlyFavorites: false
    property string mediaFilter: "all" // "all" | "static" | "live"
    property int staticCount: 0
    property int liveCount: 0
    property int totalAllowedCount: 0
    property string statusFlashText: ""

    // Выбор акцента и параметров Matugen ("" = AUTO по первому цвету обоев)
    property string selectedAccentHex: ""
    readonly property var matugenSchemes: [
        { label: "FIDELITY",   value: "scheme-fidelity" },
        { label: "VIBRANT",    value: "scheme-vibrant" },
        { label: "EXPRESSIVE", value: "scheme-expressive" },
        { label: "TONAL",      value: "scheme-tonal-spot" },
        { label: "MONOCHROME", value: "scheme-monochrome" }
    ]
    property int schemeIndex: 0
    property bool userOverrodeScheme: false
    property string matugenMode: "dark"

    // Информация о мониторе и целевые размеры декодирования в высоком разрешении
    readonly property real screenDpr: (wallWindow.screen && wallWindow.screen.devicePixelRatio > 0)
                                      ? wallWindow.screen.devicePixelRatio : 1.0
    readonly property string monitorName: (Hyprland.focusedMonitor && Hyprland.focusedMonitor.name)
                                          ? Hyprland.focusedMonitor.name
                                          : ((wallWindow.screen && wallWindow.screen.name) ? wallWindow.screen.name : "")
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

    readonly property int bgSourceWidth: Math.min(3840, Math.max(1920, monitorWidth))
    readonly property int bgSourceHeight: Math.min(2400, Math.max(1080, monitorHeight))
    // Ландшафтный ограничитель для портретных карточек, чтобы 16:9 фото не сжимались до 232×131
    readonly property int cardSourceWidth: Math.min(1920, Math.max(960, Math.round(960 * screenDpr)))
    readonly property int cardSourceHeight: Math.min(1200, Math.max(640, Math.round(640 * screenDpr)))

    readonly property var transitionEffects: ["grow", "wipe", "fade", "outer", "wave"]
    property int transitionIndex: 0
    readonly property string currentTransition: transitionEffects[transitionIndex]
    property int targetWorkspace: 0
    property var wsWallpaperMap: ({})
    property var _wsByPath: ({})
    property var _wsByBase: ({})
    property string defaultGlobalWallpaper: ""
    property string lastSelectedWall: ""
    property string currentSystemWall: ""
    property bool pendingRestoreLastWall: true
    property bool isRestoringWallIndex: false
    property bool userNavigatedSinceOpen: false
    property bool wsCacheLoaded: false

    readonly property var activeItem: (currentIndex >= 0 && currentIndex < wallpapers.length) ? wallpapers[currentIndex] : null
    readonly property var activePalette: (activeItem && activeItem.palette) ? activeItem.palette : []
    readonly property string previewAccent: selectedAccentHex !== ""
                                            ? selectedAccentHex
                                            : (activePalette.length > 0 ? String(activePalette[0]) : wallWindow.cGold)
    readonly property bool isActiveFavorite: Boolean(activeItem && activeItem.path && favoritePaths[activeItem.path])

    readonly property var modalContentItem: modalContentLoader.item

    function pathBaseName(p: string): string {
        if (!p) return "";
        const s = p.lastIndexOf("/");
        return s >= 0 ? p.slice(s + 1) : p;
    }

    function toFileUrl(p: string): string {
        if (!p) return "";
        return "file://" + p.replace(/%/g, "%25").replace(/#/g, "%23").replace(/\?/g, "%3F");
    }

    function rebuildWsReverseMap(): void {
        const rev = Object.create(null);
        const revBase = Object.create(null);
        for (let k in wsWallpaperMap) {
            const p = wsWallpaperMap[k];
            if (!p) continue;
            if (!rev[p]) rev[p] = k;
            const b = pathBaseName(p);
            if (b && !revBase[b]) revBase[b] = k;
        }
        _wsByPath = rev;
        _wsByBase = revBase;
    }

    onWsWallpaperMapChanged: rebuildWsReverseMap()

    function flashStatus(msg: string): void {
        statusFlashText = msg;
        statusFlashTimer.restart();
    }

    function setMediaFilter(mode: string): void {
        const m = (mode === "static" || mode === "live") ? mode : "all";
        mediaFilter = (m !== "all" && mediaFilter === m) ? "all" : m;
        flashStatus("FILTER // " + mediaFilter.toUpperCase());
    }

    function cycleMediaFilter(): void {
        const order = ["all", "static", "live"];
        const idx = order.indexOf(mediaFilter);
        mediaFilter = order[(idx + 1) % order.length];
        flashStatus("FILTER // " + mediaFilter.toUpperCase());
    }

    Timer {
        id: statusFlashTimer
        interval: 1800
        onTriggered: wallWindow.statusFlashText = ""
    }

    Timer {
        id: deleteConfirmTimer
        interval: 3500
        onTriggered: {
            wallWindow.confirmDelete = false;
            wallWindow.deleteTargetPath = "";
        }
    }

    Timer {
        id: rescanTimer
        interval: 250
        onTriggered: wallWindow.startScan()
    }

    Timer {
        id: searchDebounce
        interval: 60
        repeat: false
        onTriggered: wallWindow.rebuildFilteredList()
    }

    function isAchromaticHex(hex: string): bool {
        if (!hex || hex.length < 7) return false;
        const h = hex.charAt(0) === "#" ? hex.slice(1) : hex;
        const r = parseInt(h.slice(0, 2), 16) / 255.0;
        const g = parseInt(h.slice(2, 4), 16) / 255.0;
        const b = parseInt(h.slice(4, 6), 16) / 255.0;
        const maxC = Math.max(r, g, b);
        const minC = Math.min(r, g, b);
        const sat = maxC === 0 ? 0 : (maxC - minC) / maxC;
        return sat < 0.15;
    }

    readonly property int effectiveSchemeIndex: (!userOverrodeScheme && isAchromaticHex(previewAccent)) ? 4 : schemeIndex

    // =========================================================================
    // ПЕРЦЕПТИВНАЯ МАТЕМАТИКА CIELAB И ФИЛЬТРАЦИЯ (STATIC / LIVE)
    // =========================================================================
    function hexToLab(hex: string): var {
        if (!hex || hex.length < 7) return [0, 0, 0];
        const h = hex.charAt(0) === "#" ? hex.slice(1) : hex;
        const r = parseInt(h.slice(0, 2), 16) / 255.0;
        const g = parseInt(h.slice(2, 4), 16) / 255.0;
        const b = parseInt(h.slice(4, 6), 16) / 255.0;

        const rl = r <= 0.04045 ? r / 12.92 : Math.pow((r + 0.055) / 1.055, 2.4);
        const gl = g <= 0.04045 ? g / 12.92 : Math.pow((g + 0.055) / 1.055, 2.4);
        const bl = b <= 0.04045 ? b / 12.92 : Math.pow((b + 0.055) / 1.055, 2.4);

        const x = (rl * 0.4124564 + gl * 0.3575761 + bl * 0.1804375) / 0.95047;
        const y = (rl * 0.2126729 + gl * 0.7151522 + bl * 0.0721750) / 1.00000;
        const z = (rl * 0.0193339 + gl * 0.1191920 + bl * 0.9503041) / 1.08883;

        const fx = x > 0.008856 ? Math.cbrt(x) : (7.787 * x + 16.0 / 116.0);
        const fy = y > 0.008856 ? Math.cbrt(y) : (7.787 * y + 16.0 / 116.0);
        const fz = z > 0.008856 ? Math.cbrt(z) : (7.787 * z + 16.0 / 116.0);

        return [116.0 * fy - 16.0, 500.0 * (fx - fy), 200.0 * (fy - fz)];
    }

    function isAllowedPath(filePath: string): bool {
        if (!filePath) return false;
        const dirs = wallpaperDirs;
        for (let i = 0; i < dirs.length; i++) {
            const prefix = dirs[i] + "/";
            if (filePath.indexOf(prefix) === 0) return true;
        }
        return false;
    }

    function enrichWallpapers(list) {
        if (!Array.isArray(list)) return [];
        for (let i = 0; i < list.length; i++) {
            const item = list[i];
            if (!item) continue;
            const p = item.path || "";
            const tp = item.thumbPath || "";
            const isVid = Boolean(item.isVideo);
            const isAnim = Boolean(item.isAnimated);

            if (item._fileName === undefined) {
                const slash = p.lastIndexOf("/");
                const fn = slash >= 0 ? p.slice(slash + 1) : p;
                item._fileName = fn;
                item._lowName = fn.toLowerCase();
                item._lowPath = p.toLowerCase();
                item._cleanName = fn.replace(/\.[^/.]+$/, "").replace(/[_\-]+/g, " ").toUpperCase();
            }

            if (item._fullUrl === undefined) {
                const thumbUrl = (!item.broken && tp !== "") ? toFileUrl(tp) : "";
                // Статичные обои загружаем напрямую из оригинала в высоком разрешении;
                // для видео Qt Image использует thumbPath.
                const fullUrl = (!item.broken && !isVid && p !== "") ? toFileUrl(p) : thumbUrl;
                item._thumbUrl = thumbUrl;
                item._fullUrl = fullUrl;
                item._cardUrl = (!item.broken && !isVid && !isAnim && p !== "")
                                ? toFileUrl(p)
                                : (thumbUrl !== "" ? thumbUrl : fullUrl);
                item._fileUrl = fullUrl !== "" ? fullUrl : thumbUrl;
            }

            if (!item._labPalette) {
                if (Array.isArray(item.labPalette) && item.labPalette.length > 0) {
                    item._labPalette = item.labPalette;
                } else {
                    const pal = item.palette || [];
                    const labs = new Array(pal.length);
                    for (let j = 0; j < pal.length; j++) labs[j] = hexToLab(pal[j]);
                    item._labPalette = labs;
                }
            }
        }
        return list;
    }

    function rebuildFilteredList(): void {
        const prevPath = (!pendingRestoreLastWall && activeItem && activeItem.path) ? activeItem.path : "";
        const q = searchQuery.trim().toLowerCase();
        const hasCluster = selectedClusterHex !== "";
        let targetLab = null;
        if (hasCluster) {
            for (let c = 0; c < filterClusters.length; c++) {
                if (filterClusters[c] && filterClusters[c].hex === selectedClusterHex && Array.isArray(filterClusters[c].lab)) {
                    targetLab = filterClusters[c].lab;
                    break;
                }
            }
            if (!targetLab) targetLab = hexToLab(selectedClusterHex);
        }

        const out = [];
        const src = allWallpapers;
        let sCount = 0;
        let lCount = 0;

        for (let i = 0; i < src.length; i++) {
            const item = src[i];
            if (!item || !isAllowedPath(item.path)) continue;

            const isLive = Boolean(item.isVideo || item.isAnimated);
            if (isLive) lCount += 1;
            else sCount += 1;

            if (onlyFavorites && !favoritePaths[item.path]) continue;
            if (mediaFilter === "static" && isLive) continue;
            if (mediaFilter === "live" && !isLive) continue;
            if (q !== "" && (item._lowName || "").indexOf(q) === -1) continue;
            if (hasCluster) {
                if (item.broken) continue;
                const labs = item._labPalette || [];
                let matched = false;
                for (let j = 0; j < labs.length; j++) {
                    const dl = targetLab[0] - labs[j][0];
                    const da = targetLab[1] - labs[j][1];
                    const db = targetLab[2] - labs[j][2];
                    if (dl * dl + da * da + db * db <= 1024.0) { matched = true; break; }
                }
                if (!matched) continue;
            }
            out.push(item);
        }

        staticCount = sCount;
        liveCount = lCount;
        totalAllowedCount = sCount + lCount;
        wallpapers = out;

        if (pendingRestoreLastWall) {
            restoreLastWallpaperIndex();
        } else if (prevPath !== "") {
            let foundIdx = -1;
            for (let k = 0; k < wallpapers.length; k++) {
                if (wallpapers[k] && wallpapers[k].path === prevPath) {
                    foundIdx = k;
                    break;
                }
            }
            if (foundIdx >= 0 && foundIdx !== currentIndex) {
                isRestoringWallIndex = true;
                currentIndex = foundIdx;
                isRestoringWallIndex = false;
            } else if (foundIdx === -1 && wallpapers.length > 0 && currentIndex !== 0) {
                isRestoringWallIndex = true;
                currentIndex = 0;
                isRestoringWallIndex = false;
            }
        }

        if (currentIndex >= wallpapers.length) currentIndex = Math.max(0, wallpapers.length - 1);
    }

    function preferredRememberedWall(): string {
        const wsKey = (Hyprland.focusedWorkspace && Hyprland.focusedWorkspace.id) ? String(Hyprland.focusedWorkspace.id) : "";
        if (wsKey !== "" && wsWallpaperMap[wsKey]) return wsWallpaperMap[wsKey];
        if (currentSystemWall !== "") return currentSystemWall;
        if (defaultGlobalWallpaper !== "") return defaultGlobalWallpaper;
        return lastSelectedWall;
    }

    function restoreLastWallpaperIndex(): void {
        if (!pendingRestoreLastWall || userNavigatedSinceOpen || wallpapers.length === 0) return;
        const target = preferredRememberedWall();
        if (!target) return;
        let idx = -1;
        for (let i = 0; i < wallpapers.length; i++) {
            if (wallpapers[i] && wallpapers[i].path === target) {
                idx = i;
                break;
            }
        }
        if (idx === -1) {
            const targetBase = pathBaseName(target);
            if (targetBase !== "") {
                for (let i = 0; i < wallpapers.length; i++) {
                    if (wallpapers[i] && pathBaseName(wallpapers[i].path) === targetBase) {
                        idx = i;
                        break;
                    }
                }
            }
        }
        if (idx >= 0) {
            pendingRestoreLastWall = false;
            if (currentIndex !== idx) {
                isRestoringWallIndex = true;
                currentIndex = idx;
                isRestoringWallIndex = false;
            }
        }
    }

    function cyclePalette(delta: int): void {
        const pal = activePalette || [];
        if (pal.length === 0) return;
        if (selectedAccentHex === "") {
            applySystemPalette(String(delta > 0 ? pal[0] : pal[pal.length - 1]));
            return;
        }
        const idx = pal.indexOf(selectedAccentHex);
        if (idx === -1) {
            applySystemPalette(String(pal[0]));
            return;
        }
        const next = idx + delta;
        if (next < 0 || next >= pal.length) {
            applySystemPalette("");
        } else {
            applySystemPalette(String(pal[next]));
        }
    }

    onSelectedClusterHexChanged: {
        selectedAccentHex = "";
        rebuildFilteredList();
    }
    onSearchQueryChanged: {
        if (searchQuery === "") {
            searchDebounce.stop();
            rebuildFilteredList();
        } else {
            searchDebounce.restart();
        }
    }
    onOnlyFavoritesChanged: rebuildFilteredList()
    onMediaFilterChanged: rebuildFilteredList()

    onCurrentIndexChanged: {
        confirmDelete = false;
        deleteTargetPath = "";
        if (!isRestoringWallIndex) {
            userNavigatedSinceOpen = true;
            pendingRestoreLastWall = false;
            if (activeItem && activeItem.path) {
                lastSelectedWall = activeItem.path;
                if (wsCacheLoaded) saveLastWallTimer.restart();
            }
        }
        if (activeItem && selectedAccentHex !== "") {
            const pal = activeItem.palette || [];
            if (pal.indexOf(selectedAccentHex) === -1) {
                selectedAccentHex = "";
            }
        }
    }

    Component.onCompleted: {
        pixelFont = pickPixelFont();
        indexCacheView.reload();
        currentWallView.reload();
        wsCacheView.reload();
    }

    Component.onDestruction: {
        uiCfgReloadDebounce.stop();
        statusFlashTimer.stop();
        deleteConfirmTimer.stop();
        rescanTimer.stop();
        searchDebounce.stop();
        saveLastWallTimer.stop();
        if (scanProc.running) scanProc.running = false;
        if (cropProc.running) cropProc.running = false;
        if (saveWsProc.running) saveWsProc.running = false;
        if (copyProc.running) copyProc.running = false;
    }

    onVisibleChanged: {
        if (visible) {
            if (colorMode === "auto") nowHour = new Date().getHours();
            peekMode = false;
            confirmDelete = false;
            deleteTargetPath = "";
            selectedAccentHex = "";
            userOverrodeScheme = false;
            userNavigatedSinceOpen = false;
            pendingRestoreLastWall = true;
            if (allWallpapers.length === 0) indexCacheView.reload();
            currentWallView.reload();
            loadWsBindings();
            startScan();
            Qt.callLater(function() { if (wallWindow.visible) keyScope.forceActiveFocus(); });
        } else {
            deleteConfirmTimer.stop();
            statusFlashTimer.stop();
            rescanTimer.stop();
            searchDebounce.stop();
            if (saveLastWallTimer.running) {
                saveLastWallTimer.stop();
                saveWsBindings();
            }
            hoveredIndex = -1;
            peekMode = false;
            confirmDelete = false;
            searchOpen = false;
        }
    }

    // =========================================================================
    // НАТИВНЫЙ C++20 БЭКЕНД (wall_helper)
    // =========================================================================
    property int scanGen: 0

    FileView {
        id: indexCacheView
        path: wallWindow.homeDir + "/.cache/devx-wall-index.json"
        blockLoading: false
        onLoaded: {
            if (wallWindow.allWallpapers.length > 0) return;
            try {
                const parsed = JSON.parse(text().trim() || "{}");
                const cachedWalls = Array.isArray(parsed.wallpapers) ? parsed.wallpapers : [];
                const cachedClusters = Array.isArray(parsed.filterClusters) ? parsed.filterClusters : [];
                if (cachedWalls.length > 0) {
                    wallWindow.allWallpapers = wallWindow.enrichWallpapers(cachedWalls);
                    wallWindow.filterClusters = cachedClusters;
                    wallWindow.rebuildFilteredList();
                }
            } catch (e) {}
        }
    }

    function startScan(): void {
        scanGen += 1;
        if (scanProc.running) scanProc.running = false;
        isScanning = true;
        scanProc.runGen = scanGen;
        scanProc.stdoutBuf = "";
        scanProc.command = [wallHelper, "--scan"].concat(wallpaperDirs);
        scanProc.running = true;
    }

    Process {
        id: scanProc
        property int runGen: 0
        property string stdoutBuf: ""
        stdout: StdioCollector { onStreamFinished: scanProc.stdoutBuf = text }
        onExited: (exitCode, exitStatus) => {
            if (scanProc.runGen !== wallWindow.scanGen) return;
            try {
                const parsed = JSON.parse((scanProc.stdoutBuf || "").trim() || "{}");
                const walls = Array.isArray(parsed.wallpapers) ? parsed.wallpapers : [];
                const clusters = Array.isArray(parsed.filterClusters) ? parsed.filterClusters : [];
                wallWindow.allWallpapers = wallWindow.enrichWallpapers(walls);
                wallWindow.filterClusters = clusters;
            } catch (e) {}
            wallWindow.isScanning = false;
            wallWindow.rebuildFilteredList();
        }
    }

    function cropToMonitor(item): void {
        if (!item || !item.path || item.isVideo || isCropping) return;
        isCropping = true;
        cropProc.command = [
            wallHelper,
            "--crop",
            item.path,
            String(monitorWidth),
            String(monitorHeight)
        ];
        cropProc.running = true;
    }

    Process {
        id: cropProc
        stdout: StdioCollector {
            onStreamFinished: {
                wallWindow.isCropping = false;
                if (text.trim() !== "") {
                    wallWindow.startScan();
                }
            }
        }
        onExited: (exitCode, exitStatus) => {
            wallWindow.isCropping = false;
        }
    }

    function requestDeleteWallpaper(item): void {
        if (!item || !item.path) return;
        if (confirmDelete && deleteTargetPath === item.path) {
            deleteConfirmTimer.stop();
            confirmDelete = false;
            deleteTargetPath = "";
            executeDeleteWallpaper(item);
        } else {
            deleteTargetPath = item.path;
            confirmDelete = true;
            deleteConfirmTimer.restart();
        }
    }

    function executeDeleteWallpaper(item): void {
        if (!item || !item.path) return;
        const targetPath = item.path;
        const thumbPath = item.thumbPath || "";

        Quickshell.execDetached(
            thumbPath !== "" ? [wallHelper, "--trash", targetPath, thumbPath] : [wallHelper, "--trash", targetPath]
        );

        const nextMap = Object.assign({}, wsWallpaperMap);
        let stateChanged = false;
        for (let k in nextMap) {
            if (nextMap[k] === targetPath) {
                delete nextMap[k];
                stateChanged = true;
            }
        }
        if (stateChanged) wsWallpaperMap = nextMap;

        if (defaultGlobalWallpaper === targetPath) {
            defaultGlobalWallpaper = "";
            stateChanged = true;
        }

        if (favoritePaths[targetPath]) {
            const nextFavs = Object.assign({}, favoritePaths);
            delete nextFavs[targetPath];
            favoritePaths = nextFavs;
            stateChanged = true;
        }

        if (stateChanged) saveWsBindings();

        allWallpapers = allWallpapers.filter(w => w.path !== targetPath);
        rebuildFilteredList();
        flashStatus("DELETED // " + (item._fileName || targetPath.split("/").pop()));
        rescanTimer.restart();
    }

    function toggleFavorite(item): void {
        if (!item || !item.path) return;
        const nextFavs = Object.assign({}, favoritePaths);
        if (nextFavs[item.path]) {
            delete nextFavs[item.path];
            flashStatus("REMOVED FROM FAVORITES");
        } else {
            nextFavs[item.path] = true;
            flashStatus("ADDED TO FAVORITES *");
        }
        favoritePaths = nextFavs;
        saveWsBindings();
        if (onlyFavorites) rebuildFilteredList();
    }

    Process {
        id: copyProc
        stdinEnabled: true
        property string pendingText: ""
        command: [wallWindow.wallHelper, "--copy-text-stdin"]
        onRunningChanged: {
            if (running && pendingText !== "") {
                write(pendingText + "\n");
                pendingText = "";
            }
        }
    }

    function copyWallpaperPath(item): void {
        if (!item || !item.path) return;
        copyProc.pendingText = item.path;
        if (copyProc.running) copyProc.running = false;
        copyProc.running = true;
        flashStatus("PATH COPIED TO CLIPBOARD");
    }

    // =========================================================================
    // ПРИВЯЗКИ К ВОРКСПЕЙСАМ И ЗАПУСК DEVX-WALL
    // =========================================================================
    function loadWsBindings(): void {
        wsCacheView.reload();
    }

    Process {
        id: saveWsProc
        stdinEnabled: true
        property string pendingPayload: ""
        property string queuedPayload: ""
        command: [wallWindow.wallHelper, "--save-json-stdin", wallWindow.wsCachePath]
        onRunningChanged: {
            if (running && pendingPayload !== "") {
                write(pendingPayload + "\n");
                pendingPayload = "";
            }
        }
        onExited: (exitCode, exitStatus) => {
            if (queuedPayload !== "") {
                pendingPayload = queuedPayload;
                queuedPayload = "";
                running = true;
            }
        }
    }

    function saveWsBindings(): void {
        const payload = JSON.stringify({
            defaultWall: defaultGlobalWallpaper,
            workspaces: wsWallpaperMap,
            favorites: favoritePaths,
            lastSelectedWall: lastSelectedWall
        });
        if (saveWsProc.running) {
            saveWsProc.queuedPayload = payload;
        } else {
            saveWsProc.pendingPayload = payload;
            saveWsProc.running = true;
        }
    }

    Timer {
        id: saveLastWallTimer
        interval: 160
        repeat: false
        onTriggered: if (wallWindow.wsCacheLoaded) wallWindow.saveWsBindings()
    }

    FileView {
        id: currentWallView
        path: wallWindow.homeDir + "/.cache/devx-current-wall"
        blockLoading: false
        onLoaded: {
            wallWindow.currentSystemWall = text().trim();
            if (wallWindow._lastDispatchedWall === "" && wallWindow.currentSystemWall !== "") {
                wallWindow._lastDispatchedWall = wallWindow.currentSystemWall;
            }
            wallWindow.restoreLastWallpaperIndex();
        }
    }

    FileView {
        id: wsCacheView
        path: wallWindow.wsCachePath
        blockLoading: false
        onLoaded: {
            wallWindow.wsCacheLoaded = true;
            try {
                const parsed = JSON.parse(text().trim() || "{}");
                wallWindow.defaultGlobalWallpaper = parsed.defaultWall || "";
                wallWindow.wsWallpaperMap = parsed.workspaces || {};
                wallWindow.favoritePaths = parsed.favorites || {};
                if (typeof parsed.lastSelectedWall === "string" && parsed.lastSelectedWall !== "" && !wallWindow.userNavigatedSinceOpen) {
                    wallWindow.lastSelectedWall = parsed.lastSelectedWall;
                }
                wallWindow.rebuildFilteredList();
                wallWindow.restoreLastWallpaperIndex();
            } catch (e) {
                wallWindow.wsWallpaperMap = {};
                wallWindow.favoritePaths = {};
            }
        }
    }

    property string _lastDispatchedWall: ""

    Connections {
        target: Hyprland
        function onFocusedWorkspaceChanged(): void {
            if (!Hyprland.focusedWorkspace) return;
            const wsKey = String(Hyprland.focusedWorkspace.id);
            const boundPath = wallWindow.wsWallpaperMap[wsKey];
            let targetPath = "";
            if (boundPath && boundPath !== "") {
                targetPath = boundPath;
            } else if (wallWindow.defaultGlobalWallpaper !== "" && Object.keys(wallWindow.wsWallpaperMap).length > 0) {
                targetPath = wallWindow.defaultGlobalWallpaper;
            }
            if (targetPath === "" || targetPath === wallWindow._lastDispatchedWall) return;
            wallWindow.dispatchWallpaperBackend(targetPath, "0.50,0.50", true, wallWindow.currentTransition, false);
        }
    }

    function dispatchWallpaperBackend(path: string, normPos: string, skipMatugen: bool, transitionOverride: string, onlyMatugen: bool): void {
        if (!onlyMatugen && path !== "") {
            _lastDispatchedWall = path;
            currentSystemWall = path;
        }
        const script = homeDir + "/.local/bin/devx-wall";
        const scheme = matugenSchemes[effectiveSchemeIndex].value;
        const effectiveHex = selectedAccentHex !== "" ? selectedAccentHex : previewAccent;
        const trType = transitionOverride || currentTransition;

        Quickshell.execDetached([
            "env",
            "DEVX_TRANSITION_TYPE=" + trType,
            "DEVX_TRANSITION_POS=" + normPos,
            "DEVX_TRANSITION_DURATION=0.45",
            "DEVX_TRANSITION_FPS=144",
            "DEVX_MONITOR=",
            "DEVX_SKIP_MATUGEN=" + (skipMatugen ? "1" : "0"),
            "DEVX_ONLY_MATUGEN=" + (onlyMatugen ? "1" : "0"),
            "DEVX_ACCENT_HEX=" + effectiveHex,
            "DEVX_MATUGEN_TYPE=" + scheme,
            "DEVX_MATUGEN_MODE=" + matugenMode,
            script,
            path
        ]);
    }

    function applySystemPalette(hex: string): void {
        selectedAccentHex = hex;
        if (!activeItem || !activeItem.path) return;
        dispatchWallpaperBackend(activeItem.path, "0.50,0.50", false, "none", true);
    }

    function applyWallpaper(itemOrPath, normPos, keepOpen): void {
        const path = (typeof itemOrPath === "string") ? itemOrPath : (itemOrPath ? itemOrPath.path : "");
        if (!path) return;
        const nPos = normPos || "0.50,0.50";
        lastSelectedWall = path;
        saveLastWallTimer.stop();

        if (targetWorkspace > 0) {
            const nextMap = Object.assign({}, wsWallpaperMap);
            nextMap[String(targetWorkspace)] = path;
            wsWallpaperMap = nextMap;
            saveWsBindings();

            const activeWs = Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : targetWorkspace;
            if (activeWs === targetWorkspace) {
                dispatchWallpaperBackend(path, nPos, false, currentTransition, false);
            }
        } else {
            defaultGlobalWallpaper = path;
            const activeWsKey = Hyprland.focusedWorkspace ? String(Hyprland.focusedWorkspace.id) : "";
            if (activeWsKey !== "" && wsWallpaperMap[activeWsKey] !== undefined) {
                const nextMap = Object.assign({}, wsWallpaperMap);
                delete nextMap[activeWsKey];
                wsWallpaperMap = nextMap;
            }
            saveWsBindings();
            dispatchWallpaperBackend(path, nPos, false, currentTransition, false);
        }

        if (!keepOpen) {
            SystemState.wallpaperPickerOpen = false;
        }
    }

    function applyRandomWallpaper(): void {
        if (wallpapers.length === 0) return;
        let idx = Math.floor(Math.random() * wallpapers.length);
        if (wallpapers.length > 1 && idx === currentIndex) {
            idx = (idx + 1) % wallpapers.length;
        }
        currentIndex = idx;
        selectedAccentHex = "";
        applyWallpaper(wallpapers[idx], "0.50,0.50");
    }

    function resolutionMeta(w: int, h: int): var {
        const maxD = Math.max(w || 0, h || 0);
        const minD = Math.min(w || 0, h || 0);
        if (maxD === 0) return { tag: "", color: wallWindow.cParchmentAged };
        if (maxD >= 3800 || minD >= 2100) return { tag: "4K", color: "#4ADE80" };
        if (maxD >= 2500 || minD >= 1400) return { tag: "2K", color: wallWindow.cPixelStatic };
        if (maxD >= 1900 && minD >= 1000) return { tag: "FHD", color: wallWindow.cIvory };
        return { tag: "LOW", color: "#FACC15" };
    }

    function unbindWorkspace(wsKey: string): void {
        const k = String(wsKey || "");
        if (!k) return;
        const nextMap = Object.assign({}, wsWallpaperMap);
        if (nextMap[k] !== undefined) {
            delete nextMap[k];
            wsWallpaperMap = nextMap;
            saveWsBindings();
            flashStatus("UNBOUND WS 0" + k);
        }
    }

    function workspaceForPath(p: string): string {
        if (!p) return "";
        if (_wsByPath[p]) return _wsByPath[p];
        const b = pathBaseName(p);
        return (b && _wsByBase[b]) ? _wsByBase[b] : "";
    }

    function closeSearchOrPicker(): void {
        if (modalContentItem && modalContentItem.revealActive) {
            modalContentItem.finishRevealNow();
            return;
        }
        if (confirmDelete) {
            deleteConfirmTimer.stop();
            confirmDelete = false;
            deleteTargetPath = "";
            return;
        }
        if (searchOpen || searchQuery !== "") {
            searchOpen = false;
            searchQuery = "";
            keyScope.forceActiveFocus();
            return;
        }
        if (modalContentItem && modalContentItem.grimoireOpen) {
            modalContentItem.grimoireOpen = false;
            return;
        }
        SystemState.wallpaperPickerOpen = false;
    }

    // =========================================================================
    // ПОЛНОЭКРАННЫЙ PIXEL GRIMOIRE КОНТЕЙНЕР (100% VIEWPORT)
    // =========================================================================
    FocusScope {
        id: keyScope
        anchors.fill: parent
        focus: true

        Keys.onEscapePressed: wallWindow.closeSearchOrPicker()
        Keys.onReturnPressed: {
            if (wallWindow.modalContentItem) {
                if (wallWindow.modalContentItem.revealActive) wallWindow.modalContentItem.finishRevealNow();
                else wallWindow.modalContentItem.triggerDrop("0.50,0.50");
            }
        }
        Keys.onLeftPressed: (event) => { if (wallWindow.modalContentItem && !wallWindow.modalContentItem.revealActive) wallWindow.modalContentItem.stepDeck((event.modifiers & Qt.ShiftModifier) ? -5 : -1); }
        Keys.onRightPressed: (event) => { if (wallWindow.modalContentItem && !wallWindow.modalContentItem.revealActive) wallWindow.modalContentItem.stepDeck((event.modifiers & Qt.ShiftModifier) ? 5 : 1); }
        Keys.onUpPressed: if (wallWindow.modalContentItem && !wallWindow.modalContentItem.revealActive) wallWindow.modalContentItem.stepDeck(-1)
        Keys.onDownPressed: if (wallWindow.modalContentItem && !wallWindow.modalContentItem.revealActive) wallWindow.modalContentItem.stepDeck(1)

        Keys.onPressed: (event) => {
            if (wallWindow.modalContentItem && wallWindow.modalContentItem.revealActive) {
                event.accepted = (event.key !== Qt.Key_Escape && event.key !== Qt.Key_Return && event.key !== Qt.Key_Enter);
                return;
            }
            if (wallWindow.modalContentItem && wallWindow.modalContentItem.searchFocused) return;

            if (event.key === Qt.Key_Space && !event.isAutoRepeat) {
                wallWindow.peekMode = true;
                event.accepted = true;
            } else if (event.key === Qt.Key_Slash) {
                wallWindow.searchOpen = true;
                if (wallWindow.modalContentItem) wallWindow.modalContentItem.focusSearch();
                event.accepted = true;
            } else if (event.key === Qt.Key_G) {
                if (wallWindow.modalContentItem) {
                    wallWindow.modalContentItem.grimoireOpen = !wallWindow.modalContentItem.grimoireOpen;
                }
                event.accepted = true;
            } else if (event.key === Qt.Key_M) {
                wallWindow.cycleMediaFilter();
                event.accepted = true;
            } else if (event.key === Qt.Key_H) {
                if (wallWindow.modalContentItem) wallWindow.modalContentItem.stepDeck((event.modifiers & Qt.ShiftModifier) ? -5 : -1);
                event.accepted = true;
            } else if (event.key === Qt.Key_L) {
                if (wallWindow.modalContentItem) wallWindow.modalContentItem.stepDeck((event.modifiers & Qt.ShiftModifier) ? 5 : 1);
                event.accepted = true;
            } else if (event.key === Qt.Key_K) {
                wallWindow.cyclePalette(-1);
                event.accepted = true;
            } else if (event.key === Qt.Key_J) {
                wallWindow.cyclePalette(1);
                event.accepted = true;
            } else if (event.key === Qt.Key_PageUp) {
                if (wallWindow.modalContentItem) wallWindow.modalContentItem.stepDeck(-5);
                event.accepted = true;
            } else if (event.key === Qt.Key_PageDown) {
                if (wallWindow.modalContentItem) wallWindow.modalContentItem.stepDeck(5);
                event.accepted = true;
            } else if (event.key === Qt.Key_R) {
                wallWindow.applyRandomWallpaper();
                event.accepted = true;
            } else if (event.key === Qt.Key_T) {
                wallWindow.transitionIndex = (wallWindow.transitionIndex + 1) % wallWindow.transitionEffects.length;
                event.accepted = true;
            } else if (event.key === Qt.Key_C) {
                wallWindow.cropToMonitor(wallWindow.activeItem);
                event.accepted = true;
            } else if (event.key === Qt.Key_A) {
                wallWindow.applySystemPalette("");
                event.accepted = true;
            } else if (event.key === Qt.Key_F) {
                wallWindow.toggleFavorite(wallWindow.activeItem);
                event.accepted = true;
            } else if (event.key === Qt.Key_Y) {
                wallWindow.copyWallpaperPath(wallWindow.activeItem);
                event.accepted = true;
            } else if (event.key === Qt.Key_Delete || event.key === Qt.Key_X) {
                wallWindow.requestDeleteWallpaper(wallWindow.activeItem);
                event.accepted = true;
            }
        }

        Keys.onReleased: (event) => {
            if (event.key === Qt.Key_Space && !event.isAutoRepeat) {
                wallWindow.peekMode = false;
                event.accepted = true;
            }
        }

        Loader {
            id: modalContentLoader
            anchors.fill: parent
            active: wallWindow.visible
            sourceComponent: Component {
                WallpaperTarotView_UX {
                    anchors.fill: parent
                    wall: wallWindow
                }
            }
        }
    }
}