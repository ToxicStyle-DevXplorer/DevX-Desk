import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "../../theme"
import "../../services"

PanelWindow {
    id: wallWindow
    property alias keyScope: keyScope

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

    color: peekMode ? "#14000000" : "#A604060A"
    Behavior on color { ColorAnimation { duration: 150 } }

    // =========================================================================
    // ТОЛЬКО ЭТИ ДВЕ ДИРЕКТОРИИ СКАНИРУЮТСЯ ПИКЕРОМ
    // =========================================================================
    readonly property var wallpaperDirs: [
        Quickshell.env("HOME") + "/Projects/DevX-Desk/wallpapers/Pictures/Wallpapers",
        Quickshell.env("HOME") + "/Projects/DevX-Desk/wallpapers/Pictures/LiveWallpapers"
    ]

    // =========================================================================
    // СОСТОЯНИЕ И ДАННЫЕ
    // =========================================================================
    property var allWallpapers: []
    property var wallpapers: []
    property var filterClusters: []
    property var pendingWallpapers: []
    property var pendingClusters: []
    property int scanQueueIndex: 0

    property int currentIndex: 0
    property int hoveredIndex: -1
    property string selectedClusterHex: ""
    property string searchQuery: ""
    property bool searchOpen: false
    property bool peekMode: false
    property bool isScanning: false
    property bool isCropping: false

    // Состояние удаления, избранного и фильтрации
    property bool confirmDelete: false
    property string deleteTargetPath: ""
    property var favoritePaths: ({})
    property bool onlyFavorites: false
    property string mediaFilter: "all" // "all" | "static" | "live"
    property string statusFlashText: ""

    // Состояние плавного перехода в Hero Preview
    property string heroPrevThumb: ""
    property string heroCurrThumb: ""
    property string heroCurrAnimPath: ""
    property bool heroCurrIsAnim: false
    property real heroTransitionProgress: 1.0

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

    // Информация о мониторе и воркспейсах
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
                                            : 1200)

    readonly property var transitionEffects: ["grow", "wipe", "fade", "outer", "wave"]
    property int transitionIndex: 0
    readonly property string currentTransition: transitionEffects[transitionIndex]
    property int targetWorkspace: 0
    property var wsWallpaperMap: ({})
    property string defaultGlobalWallpaper: ""

    readonly property string analyzerScript: Quickshell.env("HOME") + "/.config/quickshell/scripts/wall_analyzer.py"
    readonly property var activeItem: (currentIndex >= 0 && currentIndex < wallpapers.length) ? wallpapers[currentIndex] : null
    readonly property var activePalette: (activeItem && activeItem.palette) ? activeItem.palette : []
    readonly property string previewAccent: selectedAccentHex !== ""
                                            ? selectedAccentHex
                                            : (activePalette.length > 0 ? String(activePalette[0]) : Theme.accentPrimary)
    readonly property bool isActiveFavorite: Boolean(activeItem && activeItem.path && favoritePaths[activeItem.path])

    function syncHeroPreview() {
        let rawThumb = activeItem ? (activeItem.thumbPath || (!activeItem.isVideo ? activeItem.path : "")) : "";
        let nextThumb = (activeItem && !activeItem.broken && rawThumb)
                        ? ("file://" + rawThumb)
                        : "";
        let nextIsAnim = Boolean(activeItem && activeItem.isAnimated && !activeItem.broken);
        let nextAnimPath = nextIsAnim ? ("file://" + activeItem.path) : "";

        if (nextThumb === heroCurrThumb && nextAnimPath === heroCurrAnimPath) return;

        heroPrevThumb = heroCurrThumb;
        heroCurrThumb = nextThumb;
        heroCurrIsAnim = nextIsAnim;
        heroCurrAnimPath = nextAnimPath;

        if (heroPrevThumb !== "" && heroCurrThumb !== "") {
            heroFadeAnim.stop();
            heroTransitionProgress = 0.0;
            heroFadeAnim.start();
        } else {
            heroTransitionProgress = 1.0;
        }
    }

    onActiveItemChanged: syncHeroPreview()

    NumberAnimation {
        id: heroFadeAnim
        target: wallWindow
        property: "heroTransitionProgress"
        from: 0.0
        to: 1.0
        duration: 220
        easing.type: Easing.OutCubic
    }

    function flashStatus(msg) {
        statusFlashText = msg;
        statusFlashTimer.restart();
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

    function isAchromaticHex(hex) {
        if (!hex || hex.length < 7) return false;
        let h = hex.charAt(0) === "#" ? hex.slice(1) : hex;
        let r = parseInt(h.slice(0, 2), 16) / 255.0;
        let g = parseInt(h.slice(2, 4), 16) / 255.0;
        let b = parseInt(h.slice(4, 6), 16) / 255.0;
        let maxC = Math.max(r, g, b);
        let minC = Math.min(r, g, b);
        let sat = maxC === 0 ? 0 : (maxC - minC) / maxC;
        return sat < 0.15;
    }

    readonly property int effectiveSchemeIndex: (!userOverrodeScheme && isAchromaticHex(previewAccent)) ? 4 : schemeIndex

    // =========================================================================
    // ПЕРЦЕПТИВНАЯ МАТЕМАТИКА CIELAB ДЛЯ ФИЛЬТРАЦИИ ПО ЦВЕТУ
    // =========================================================================
    function hexToLab(hex) {
        if (!hex || hex.length < 7) return [0, 0, 0];
        let h = hex.charAt(0) === "#" ? hex.slice(1) : hex;
        let r = parseInt(h.slice(0, 2), 16) / 255.0;
        let g = parseInt(h.slice(2, 4), 16) / 255.0;
        let b = parseInt(h.slice(4, 6), 16) / 255.0;

        let rl = r <= 0.04045 ? r / 12.92 : Math.pow((r + 0.055) / 1.055, 2.4);
        let gl = g <= 0.04045 ? g / 12.92 : Math.pow((g + 0.055) / 1.055, 2.4);
        let bl = b <= 0.04045 ? b / 12.92 : Math.pow((b + 0.055) / 1.055, 2.4);

        let x = (rl * 0.4124564 + gl * 0.3575761 + bl * 0.1804375) / 0.95047;
        let y = (rl * 0.2126729 + gl * 0.7151522 + bl * 0.0721750) / 1.00000;
        let z = (rl * 0.0193339 + gl * 0.1191920 + bl * 0.9503041) / 1.08883;

        let fx = x > 0.008856 ? Math.cbrt(x) : (7.787 * x + 16.0 / 116.0);
        let fy = y > 0.008856 ? Math.cbrt(y) : (7.787 * y + 16.0 / 116.0);
        let fz = z > 0.008856 ? Math.cbrt(z) : (7.787 * z + 16.0 / 116.0);

        return [116.0 * fy - 16.0, 500.0 * (fx - fy), 200.0 * (fy - fz)];
    }

    function labDistance(lab1, lab2) {
        let dl = lab1[0] - lab2[0];
        let da = lab1[1] - lab2[1];
        let db = lab1[2] - lab2[2];
        return Math.sqrt(dl * dl + da * da + db * db);
    }

    function isAllowedPath(filePath) {
        if (!filePath) return false;
        for (let i = 0; i < wallpaperDirs.length; i++) {
            let dir = wallpaperDirs[i].replace(/\/+$/, "");
            let prefix = dir + "/";
            if (filePath.indexOf(prefix) === 0) return true;
        }
        return false;
    }

    function enrichWallpapersWithLab(list) {
        if (!Array.isArray(list)) return [];
        for (let i = 0; i < list.length; i++) {
            let item = list[i];
            if (item && !item._labPalette) {
                let pal = item.palette || [];
                let labs = new Array(pal.length);
                for (let j = 0; j < pal.length; j++) labs[j] = hexToLab(pal[j]);
                item._labPalette = labs;
            }
        }
        return list;
    }

    function rebuildFilteredList() {
        let q = searchQuery.trim().toLowerCase();
        let hasCluster = selectedClusterHex !== "";
        let targetLab = hasCluster ? hexToLab(selectedClusterHex) : null;

        wallpapers = allWallpapers.filter(item => {
            if (!isAllowedPath(item.path)) return false;
            if (onlyFavorites && !favoritePaths[item.path]) return false;
            if (mediaFilter === "static" && (item.isVideo || item.isAnimated)) return false;
            if (mediaFilter === "live" && !item.isVideo && !item.isAnimated) return false;
            if (q !== "") {
                let fname = (item.path || "").split("/").pop().toLowerCase();
                if (fname.indexOf(q) === -1) return false;
            }
            if (hasCluster) {
                if (item.broken) return false;
                let labs = item._labPalette || [];
                let matched = false;
                for (let i = 0; i < labs.length; i++) {
                    if (labDistance(targetLab, labs[i]) <= 32.0) { matched = true; break; }
                }
                if (!matched) return false;
            }
            return true;
        });

        if (currentIndex >= wallpapers.length) currentIndex = Math.max(0, wallpapers.length - 1);
        syncHeroPreview();
        wallpaperGridPaneInst.grid.positionViewAtIndex(currentIndex, GridView.Contain);
    }

    onSelectedClusterHexChanged: {
        selectedAccentHex = "";
        rebuildFilteredList();
    }
    onSearchQueryChanged: rebuildFilteredList()
    onOnlyFavoritesChanged: rebuildFilteredList()
    onMediaFilterChanged: rebuildFilteredList()

    onCurrentIndexChanged: {
        confirmDelete = false;
        deleteTargetPath = "";
        if (activeItem && selectedAccentHex !== "") {
            let pal = activeItem.palette || [];
            if (pal.indexOf(selectedAccentHex) === -1) {
                selectedAccentHex = "";
            }
        }
        wallpaperGridPaneInst.grid.positionViewAtIndex(currentIndex, GridView.Contain);
    }

    Component.onCompleted: {
        indexCacheView.reload();
        wsCacheView.reload();
    }

    onVisibleChanged: {
        if (visible) {
            peekMode = false;
            confirmDelete = false;
            deleteTargetPath = "";
            selectedAccentHex = "";
            userOverrodeScheme = false;
            if (allWallpapers.length === 0) indexCacheView.reload();
            loadWsBindings();
            startScan();
            keyScope.forceActiveFocus();
        } else {
            hoveredIndex = -1;
            peekMode = false;
            confirmDelete = false;
            searchOpen = false;
        }
    }

    // =========================================================================
    // ВНЕШНИЙ PYTHON-АНАЛИЗАТОР (СКАНИРУЕТ ПО ОЧЕРЕДИ ТОЛЬКО 2 ПАПКИ), КРОП И УДАЛЕНИЕ
    // =========================================================================
    property int scanGen: 0

    function saveIndexCache(walls, clusters) {
        let payload = JSON.stringify({ wallpapers: walls, filterClusters: clusters }, (k, v) => k === "_labPalette" ? undefined : v);
        Quickshell.execDetached(["sh", "-c", "mkdir -p \"$HOME/.cache\" && TMP=\"$HOME/.cache/devx-wall-index.json.tmp.$$\" && printf '%s' \"$1\" > \"$TMP\" && mv -f \"$TMP\" \"$HOME/.cache/devx-wall-index.json\"", "sh", payload]);
    }

    FileView {
        id: indexCacheView
        path: Quickshell.env("HOME") + "/.cache/devx-wall-index.json"
        blockLoading: false
        onLoaded: {
            if (wallWindow.allWallpapers.length > 0) return;
            try {
                let parsed = JSON.parse(text().trim() || "{}");
                let cachedWalls = Array.isArray(parsed.wallpapers) ? parsed.wallpapers : [];
                let cachedClusters = Array.isArray(parsed.filterClusters) ? parsed.filterClusters : [];
                if (cachedWalls.length > 0) {
                    wallWindow.allWallpapers = wallWindow.enrichWallpapersWithLab(cachedWalls);
                    wallWindow.filterClusters = cachedClusters;
                    wallWindow.rebuildFilteredList();
                }
            } catch (e) {}
        }
    }

    function startScan() {
        scanGen += 1;
        scanProc.running = false;
        isScanning = true;
        pendingWallpapers = [];
        pendingClusters = [];
        scanQueueIndex = 0;
        Qt.callLater(scanNextDir);
    }

    function scanNextDir() {
        if (scanQueueIndex >= wallpaperDirs.length) {
            let seenPaths = {};
            let mergedWalls = [];
            for (let i = 0; i < pendingWallpapers.length; i++) {
                let item = pendingWallpapers[i];
                if (item && item.path && isAllowedPath(item.path) && !seenPaths[item.path]) {
                    seenPaths[item.path] = true;
                    mergedWalls.push(item);
                }
            }
            let seenHex = {};
            let mergedClusters = [];
            for (let j = 0; j < pendingClusters.length; j++) {
                let c = pendingClusters[j];
                if (c && c.hex && !seenHex[c.hex]) {
                    seenHex[c.hex] = true;
                    mergedClusters.push(c);
                }
            }
            allWallpapers = enrichWallpapersWithLab(mergedWalls);
            filterClusters = mergedClusters;
            isScanning = false;
            rebuildFilteredList();
            saveIndexCache(mergedWalls, mergedClusters);
            return;
        }
        if (scanProc.running) return;
        let targetDir = wallpaperDirs[scanQueueIndex].replace(/\/+$/, "");
        scanProc.runGen = scanGen;
        scanProc.stdoutBuf = "";
        scanProc.command = ["python3", analyzerScript, targetDir];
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
                let parsed = JSON.parse((scanProc.stdoutBuf || "").trim() || "{}");
                wallWindow.pendingWallpapers = wallWindow.pendingWallpapers.concat(Array.isArray(parsed.wallpapers) ? parsed.wallpapers : []);
                wallWindow.pendingClusters = wallWindow.pendingClusters.concat(Array.isArray(parsed.filterClusters) ? parsed.filterClusters : []);
            } catch (e) {}
            wallWindow.scanQueueIndex += 1;
            Qt.callLater(wallWindow.scanNextDir);
        }
    }

    function cropToMonitor(item) {
        if (!item || !item.path || item.isVideo || isCropping) return;
        isCropping = true;
        cropProc.command = [
            "python3",
            analyzerScript,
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
    }

    function requestDeleteWallpaper(item) {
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

    function executeDeleteWallpaper(item) {
        if (!item || !item.path) return;
        let targetPath = item.path;
        let thumbPath = item.thumbPath || "";

        Quickshell.execDetached([
            "sh",
            "-c",
            "if command -v gio >/dev/null 2>&1; then gio trash \"$1\" 2>/dev/null || rm -f \"$1\"; else rm -f \"$1\"; fi; [ -n \"$2\" ] && rm -f \"$2\"",
            "sh",
            targetPath,
            thumbPath
        ]);

        let nextMap = Object.assign({}, wsWallpaperMap);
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
            let nextFavs = Object.assign({}, favoritePaths);
            delete nextFavs[targetPath];
            favoritePaths = nextFavs;
            stateChanged = true;
        }

        if (stateChanged) saveWsBindings();

        allWallpapers = allWallpapers.filter(w => w.path !== targetPath);
        rebuildFilteredList();
        flashStatus("DELETED // " + targetPath.split("/").pop());
        rescanTimer.restart();
    }

    function toggleFavorite(item) {
        if (!item || !item.path) return;
        let nextFavs = Object.assign({}, favoritePaths);
        if (nextFavs[item.path]) {
            delete nextFavs[item.path];
            flashStatus("REMOVED FROM FAVORITES");
        } else {
            nextFavs[item.path] = true;
            flashStatus("ADDED TO FAVORITES ★");
        }
        favoritePaths = nextFavs;
        saveWsBindings();
        if (onlyFavorites) rebuildFilteredList();
    }

    function copyWallpaperPath(item) {
        if (!item || !item.path) return;
        Quickshell.execDetached(["sh", "-c", "printf '%s' \"$1\" | wl-copy", "sh", item.path]);
        flashStatus("PATH COPIED TO CLIPBOARD");
    }

    // =========================================================================
    // ПРИВЯЗКИ К ВОРКСПЕЙСАМ И ЗАПУСК DEVX-WALL НА ВСЮ СИСТЕМУ
    // =========================================================================
    function loadWsBindings() {
        wsCacheView.reload();
    }

    function saveWsBindings() {
        let payload = JSON.stringify({ defaultWall: defaultGlobalWallpaper, workspaces: wsWallpaperMap, favorites: favoritePaths });
        Quickshell.execDetached(["sh", "-c", "mkdir -p \"$HOME/.cache\" && TMP=\"$HOME/.cache/devx-wall-ws.json.tmp.$$\" && printf '%s' \"$1\" > \"$TMP\" && mv -f \"$TMP\" \"$HOME/.cache/devx-wall-ws.json\"", "sh", payload]);
    }

    FileView {
        id: wsCacheView
        path: Quickshell.env("HOME") + "/.cache/devx-wall-ws.json"
        blockLoading: false
        onLoaded: {
            try {
                let parsed = JSON.parse(text().trim() || "{}");
                wallWindow.defaultGlobalWallpaper = parsed.defaultWall || "";
                wallWindow.wsWallpaperMap = parsed.workspaces || {};
                wallWindow.favoritePaths = parsed.favorites || {};
                wallWindow.rebuildFilteredList();
            } catch (e) {
                wallWindow.wsWallpaperMap = {};
                wallWindow.favoritePaths = {};
            }
        }
    }

    Connections {
        target: Hyprland
        function onFocusedWorkspaceChanged() {
            if (!Hyprland.focusedWorkspace) return;
            let wsKey = String(Hyprland.focusedWorkspace.id);
            let boundPath = wallWindow.wsWallpaperMap[wsKey];
            if (boundPath && boundPath !== "") {
                wallWindow.dispatchWallpaperBackend(boundPath, "0.50,0.50", true, currentTransition, false);
            } else if (wallWindow.defaultGlobalWallpaper !== "" && Object.keys(wallWindow.wsWallpaperMap).length > 0) {
                wallWindow.dispatchWallpaperBackend(wallWindow.defaultGlobalWallpaper, "0.50,0.50", true, currentTransition, false);
            }
        }
    }

    function dispatchWallpaperBackend(path, normPos, skipMatugen, transitionOverride, onlyMatugen) {
        let script = Quickshell.env("HOME") + "/.local/bin/devx-wall";
        let scheme = matugenSchemes[effectiveSchemeIndex].value;
        let effectiveHex = selectedAccentHex !== "" ? selectedAccentHex : previewAccent;
        let trType = transitionOverride || currentTransition;

        Quickshell.execDetached([
            "env",
            "DEVX_TRANSITION_TYPE=" + trType,
            "DEVX_TRANSITION_POS=" + normPos,
            "DEVX_TRANSITION_DURATION=0.7",
            "DEVX_TRANSITION_FPS=60",
            "DEVX_MONITOR=" + monitorName,
            "DEVX_SKIP_MATUGEN=" + (skipMatugen ? "1" : "0"),
            "DEVX_ONLY_MATUGEN=" + (onlyMatugen ? "1" : "0"),
            "DEVX_ACCENT_HEX=" + effectiveHex,
            "DEVX_MATUGEN_TYPE=" + scheme,
            "DEVX_MATUGEN_MODE=" + matugenMode,
            script,
            path
        ]);
    }

    // Мгновенное применение выбранного цвета палитры без перезапуска видеообоев
    function applySystemPalette(hex) {
        selectedAccentHex = hex;
        if (!activeItem || !activeItem.path) return;
        dispatchWallpaperBackend(activeItem.path, "0.50,0.50", false, "none", true);
    }

    function applyWallpaper(itemOrPath, normPos) {
        let path = (typeof itemOrPath === "string") ? itemOrPath : (itemOrPath ? itemOrPath.path : "");
        if (!path) return;
        let nPos = normPos || "0.50,0.50";

        if (targetWorkspace > 0) {
            let nextMap = Object.assign({}, wsWallpaperMap);
            nextMap[String(targetWorkspace)] = path;
            wsWallpaperMap = nextMap;
            saveWsBindings();

            let activeWs = Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : targetWorkspace;
            if (activeWs === targetWorkspace) {
                dispatchWallpaperBackend(path, nPos, false, currentTransition, false);
            }
        } else {
            defaultGlobalWallpaper = path;
            saveWsBindings();
            dispatchWallpaperBackend(path, nPos, false, currentTransition, false);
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
        selectedAccentHex = "";
        applyWallpaper(wallpapers[idx], "0.50,0.50");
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

    function workspaceForPath(p) {
        for (let k in wsWallpaperMap) {
            if (wsWallpaperMap[k] === p) return k;
        }
        return "";
    }

    function closeSearchOrPicker() {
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
        } else {
            SystemState.wallpaperPickerOpen = false;
        }
    }

    MouseArea {
        anchors.fill: parent
        onClicked: SystemState.wallpaperPickerOpen = false
    }

    // =========================================================================
    // ОСНОВНОЕ ОКНО (SPLIT HERO + GALLERY В СТИЛЕ DEVX-DESK)
    // =========================================================================
    Rectangle {
        id: modalBox
        anchors.centerIn: parent
        width: Math.min(parent.width - 72, 1080)
        height: Math.min(parent.height - 110, 620)
        radius: 24
        color: Theme.bgBase
        border.width: 1
        border.color: Theme.borderActive
        opacity: wallWindow.peekMode ? 0.10 : 1.0

        Behavior on opacity { NumberAnimation { duration: 140 } }

        MouseArea { anchors.fill: parent }

        FocusScope {
            id: keyScope
            anchors.fill: parent
            focus: true

            Keys.onEscapePressed: wallWindow.closeSearchOrPicker()
            Keys.onReturnPressed: wallWindow.applyWallpaper(wallWindow.activeItem)
            Keys.onLeftPressed: if (wallWindow.currentIndex > 0) wallWindow.currentIndex--
            Keys.onRightPressed: if (wallWindow.currentIndex < wallWindow.wallpapers.length - 1) wallWindow.currentIndex++
            Keys.onUpPressed: if (wallWindow.currentIndex >= 2) wallWindow.currentIndex -= 2
            Keys.onDownPressed: if (wallWindow.currentIndex + 2 < wallWindow.wallpapers.length) wallWindow.currentIndex += 2

            Keys.onPressed: (event) => {
                if (wallpaperHeaderInst.searchInput.activeFocus) return;

                if (event.key === Qt.Key_Space && !event.isAutoRepeat) {
                    wallWindow.peekMode = true;
                    event.accepted = true;
                } else if (event.key === Qt.Key_Slash) {
                    wallWindow.searchOpen = true;
                    wallpaperHeaderInst.searchInput.forceActiveFocus();
                    event.accepted = true;
                } else if (event.key === Qt.Key_H) {
                    if (wallWindow.currentIndex > 0) wallWindow.currentIndex--;
                    event.accepted = true;
                } else if (event.key === Qt.Key_L) {
                    if (wallWindow.currentIndex < wallWindow.wallpapers.length - 1) wallWindow.currentIndex++;
                    event.accepted = true;
                } else if (event.key === Qt.Key_K) {
                    if (wallWindow.currentIndex >= 2) wallWindow.currentIndex -= 2;
                    event.accepted = true;
                } else if (event.key === Qt.Key_J) {
                    if (wallWindow.currentIndex + 2 < wallWindow.wallpapers.length) wallWindow.currentIndex += 2;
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

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 20
                spacing: 14

                // =============================================================
                // ВЕРХНЯЯ ПАНЕЛЬ: ЗАГОЛОВОК + ПАЛИТРА + ФИЛЬТРЫ + ПОИСК/RANDOM
                // =============================================================
                WallpaperHeader {
                    id: wallpaperHeaderInst
                    wall: wallWindow 
                }

                // =============================================================
                // ОСНОВНАЯ ОБЛАСТЬ: СЛЕВА HERO PREVIEW, СПРАВА СЕТКА ОБОЕВ
                // =============================================================
                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 16

                    // ---------------------------------------------------------
                    // ЛЕВАЯ КОЛОНКА: HERO PREVIEW И МИКРО-ПАЛИТРА
                    // ---------------------------------------------------------
                    WallpaperHeroPane { wall: wallWindow }

                    // ---------------------------------------------------------
                    // ПРАВАЯ КОЛОНКА: ГАЛЕРЕЯ ОБОЕВ (2 КОЛОНКИ, ПРОПОРЦИИ 16:10)
                    // ---------------------------------------------------------
                    WallpaperGridPane {
                        id: wallpaperGridPaneInst
                        wall: wallWindow 
                    }
                }
            }
        }
    }
}
