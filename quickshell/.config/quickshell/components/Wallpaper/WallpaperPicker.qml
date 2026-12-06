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
        let nextThumb = (activeItem && !activeItem.broken && activeItem.thumbPath)
                        ? ("file://" + activeItem.thumbPath)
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
                let pal = item.palette || [];
                let matched = false;
                for (let i = 0; i < pal.length; i++) {
                    if (labDistance(targetLab, hexToLab(pal[i])) <= 32.0) {
                        matched = true;
                        break;
                    }
                }
                if (!matched) return false;
            }
            return true;
        });

        if (currentIndex >= wallpapers.length) {
            currentIndex = Math.max(0, wallpapers.length - 1);
        }
        syncHeroPreview();
        grid.positionViewAtIndex(currentIndex, GridView.Contain);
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
        grid.positionViewAtIndex(currentIndex, GridView.Contain);
    }

    onVisibleChanged: {
        if (visible) {
            peekMode = false;
            confirmDelete = false;
            deleteTargetPath = "";
            selectedAccentHex = "";
            userOverrodeScheme = false;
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
    function startScan() {
        scanProc.running = false;
        isScanning = true;
        pendingWallpapers = [];
        pendingClusters = [];
        scanQueueIndex = 0;
        scanNextDir();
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

            allWallpapers = mergedWalls;
            filterClusters = mergedClusters;
            isScanning = false;
            rebuildFilteredList();
            return;
        }

        let targetDir = wallpaperDirs[scanQueueIndex].replace(/\/+$/, "");
        scanProc.command = ["python3", analyzerScript, targetDir];
        scanProc.running = true;
    }

    Process {
        id: scanProc
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let parsed = JSON.parse(text.trim() || "{}");
                    let walls = Array.isArray(parsed.wallpapers) ? parsed.wallpapers : [];
                    let clusters = Array.isArray(parsed.filterClusters) ? parsed.filterClusters : [];
                    wallWindow.pendingWallpapers = wallWindow.pendingWallpapers.concat(walls);
                    wallWindow.pendingClusters = wallWindow.pendingClusters.concat(clusters);
                } catch (e) {}

                wallWindow.scanQueueIndex += 1;
                wallWindow.scanNextDir();
            }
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
        wsLoadProc.command = ["sh", "-c", "cat \"$HOME/.cache/devx-wall-ws.json\" 2>/dev/null || echo '{}'"];
        wsLoadProc.running = true;
    }

    function saveWsBindings() {
        let payload = JSON.stringify({
            defaultWall: defaultGlobalWallpaper,
            workspaces: wsWallpaperMap,
            favorites: favoritePaths
        });
        Quickshell.execDetached([
            "sh",
            "-c",
            "mkdir -p \"$HOME/.cache\" && printf '%s' \"$1\" > \"$HOME/.cache/devx-wall-ws.json\"",
            "sh",
            payload
        ]);
    }

    function unbindWorkspace(wsKey) {
        if (!wsKey || !wsWallpaperMap[wsKey]) return;
        let nextMap = Object.assign({}, wsWallpaperMap);
        delete nextMap[wsKey];
        wsWallpaperMap = nextMap;
        saveWsBindings();
        flashStatus("UNBOUND WS 0" + wsKey);
    }

    Process {
        id: wsLoadProc
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let parsed = JSON.parse(text.trim() || "{}");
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
                if (searchInput.activeFocus) return;

                if (event.key === Qt.Key_Space && !event.isAutoRepeat) {
                    wallWindow.peekMode = true;
                    event.accepted = true;
                } else if (event.key === Qt.Key_Slash) {
                    wallWindow.searchOpen = true;
                    searchInput.forceActiveFocus();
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
                RowLayout {
                    id: topBarRow
                    Layout.fillWidth: true
                    spacing: 8

                    Rectangle {
                        id: titlePill
                        Layout.preferredWidth: titlePillRow.implicitWidth + 24
                        Layout.minimumWidth: titlePillRow.implicitWidth + 24
                        Layout.preferredHeight: 30
                        radius: 15
                        color: Theme.accentPrimary

                        Row {
                            id: titlePillRow
                            anchors.centerIn: parent
                            spacing: 8

                            Text {
                                text: "󰸉 WALLPAPERS"
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                font.bold: true
                                color: Theme.bgBase
                            }

                            Text {
                                text: wallWindow.isScanning
                                      ? "..."
                                      : (wallWindow.wallpapers.length + "/" + wallWindow.allWallpapers.length)
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                font.bold: true
                                color: Theme.bgBase
                            }
                        }
                    }

                    Rectangle {
                        id: filterPill
                        readonly property int naturalWidth: allBtn.width + 8 + dotsRow.implicitWidth + 16
                        readonly property int maxAllowedWidth: Math.max(
                            110,
                            topBarRow.width - titlePill.width - favPill.width - mediaPill.width - searchPill.width - rndPill.width - closePill.width - 56
                        )

                        Layout.preferredWidth: Math.min(naturalWidth, maxAllowedWidth)
                        Layout.minimumWidth: Math.min(naturalWidth, 110)
                        Layout.preferredHeight: 30
                        radius: 15
                        color: Theme.bgCard
                        border.width: 1
                        border.color: wallWindow.selectedClusterHex !== "" ? Theme.accentPrimary : Theme.borderDefault

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 6
                            anchors.rightMargin: 8
                            spacing: 6

                            Rectangle {
                                id: allBtn
                                Layout.preferredWidth: allTxt.implicitWidth + 12
                                Layout.minimumWidth: allTxt.implicitWidth + 12
                                Layout.preferredHeight: 20
                                radius: 10
                                color: wallWindow.selectedClusterHex === "" ? Theme.accentPrimary : Theme.bgElevated

                                Text {
                                    id: allTxt
                                    anchors.centerIn: parent
                                    text: "ALL"
                                    font.family: Theme.fontMono
                                    font.pixelSize: 9
                                    font.bold: true
                                    color: wallWindow.selectedClusterHex === "" ? Theme.bgBase : Theme.textSecondary
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: wallWindow.selectedClusterHex = ""
                                }
                            }

                            Flickable {
                                id: clusterFlick
                                Layout.fillWidth: true
                                Layout.preferredHeight: 22
                                contentWidth: dotsRow.implicitWidth
                                contentHeight: 22
                                clip: true
                                interactive: contentWidth > width
                                boundsBehavior: Flickable.StopAtBounds

                                WheelHandler {
                                    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                                    onWheel: (event) => {
                                        if (clusterFlick.contentWidth <= clusterFlick.width) return;
                                        let delta = event.angleDelta.y !== 0 ? event.angleDelta.y : event.angleDelta.x;
                                        let nextX = clusterFlick.contentX - delta * 0.4;
                                        clusterFlick.contentX = Math.max(0, Math.min(clusterFlick.contentWidth - clusterFlick.width, nextX));
                                    }
                                }

                                Row {
                                    id: dotsRow
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 6

                                    Repeater {
                                        model: wallWindow.filterClusters

                                        delegate: Rectangle {
                                            required property var modelData
                                            readonly property bool active: wallWindow.selectedClusterHex === modelData.hex

                                            width: 16
                                            height: 16
                                            anchors.verticalCenter: parent.verticalCenter
                                            radius: 8
                                            color: modelData.hex
                                            border.width: active ? 2 : 1
                                            border.color: active ? "#FFFFFF" : Qt.rgba(1, 1, 1, 0.25)
                                            scale: active ? 1.15 : (cDotMouse.containsMouse ? 1.10 : 1.0)

                                            Behavior on scale { NumberAnimation { duration: 110 } }

                                            MouseArea {
                                                id: cDotMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: wallWindow.selectedClusterHex = active ? "" : modelData.hex
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Фильтр избранного ★
                    Rectangle {
                        id: favPill
                        Layout.preferredWidth: 30
                        Layout.minimumWidth: 30
                        Layout.preferredHeight: 30
                        radius: 15
                        color: wallWindow.onlyFavorites ? Qt.alpha("#FACC15", 0.20) : Theme.bgCard
                        border.width: 1
                        border.color: wallWindow.onlyFavorites ? "#FACC15" : Theme.borderDefault

                        Text {
                            anchors.centerIn: parent
                            text: "★"
                            font.family: Theme.fontMono
                            font.pixelSize: 12
                            color: wallWindow.onlyFavorites ? "#FACC15" : Theme.textSecondary
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: wallWindow.onlyFavorites = !wallWindow.onlyFavorites
                        }
                    }

                    // Фильтр типа медиа (ALL / STATIC / LIVE)
                    Rectangle {
                        id: mediaPill
                        Layout.preferredWidth: mediaTypeTxt.implicitWidth + 18
                        Layout.minimumWidth: mediaTypeTxt.implicitWidth + 18
                        Layout.preferredHeight: 30
                        radius: 15
                        color: wallWindow.mediaFilter !== "all" ? Qt.alpha(Theme.accentPrimary, 0.18) : Theme.bgCard
                        border.width: 1
                        border.color: wallWindow.mediaFilter !== "all" ? Theme.accentPrimary : Theme.borderDefault

                        Text {
                            id: mediaTypeTxt
                            anchors.centerIn: parent
                            text: wallWindow.mediaFilter === "all" ? "TYPE" : wallWindow.mediaFilter.toUpperCase()
                            font.family: Theme.fontMono
                            font.pixelSize: 9
                            font.bold: true
                            color: wallWindow.mediaFilter !== "all" ? Theme.accentPrimary : Theme.textSecondary
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (wallWindow.mediaFilter === "all") wallWindow.mediaFilter = "static";
                                else if (wallWindow.mediaFilter === "static") wallWindow.mediaFilter = "live";
                                else wallWindow.mediaFilter = "all";
                            }
                        }
                    }

                    Item { Layout.fillWidth: true }

                    Rectangle {
                        id: searchPill
                        Layout.preferredWidth: (wallWindow.searchOpen || wallWindow.searchQuery !== "") ? 175 : (searchIconTxt.implicitWidth + 18)
                        Layout.minimumWidth: (wallWindow.searchOpen || wallWindow.searchQuery !== "") ? 175 : (searchIconTxt.implicitWidth + 18)
                        Layout.preferredHeight: 30
                        radius: 15
                        color: Theme.bgCard
                        border.width: 1
                        border.color: searchInput.activeFocus ? Theme.accentPrimary : Theme.borderDefault

                        Behavior on Layout.preferredWidth { NumberAnimation { duration: 150 } }

                        Text {
                            id: searchIconTxt
                            anchors.centerIn: parent
                            visible: !wallWindow.searchOpen && wallWindow.searchQuery === ""
                            text: "󰍉 SEARCH"
                            font.family: Theme.fontMono
                            font.pixelSize: 9
                            font.bold: true
                            color: Theme.textSecondary
                        }

                        MouseArea {
                            anchors.fill: parent
                            visible: !wallWindow.searchOpen && wallWindow.searchQuery === ""
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                wallWindow.searchOpen = true;
                                searchInput.forceActiveFocus();
                            }
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 8
                            spacing: 6
                            visible: wallWindow.searchOpen || wallWindow.searchQuery !== ""

                            Text {
                                text: "󰍉"
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                color: Theme.accentPrimary
                            }

                            TextInput {
                                id: searchInput
                                Layout.fillWidth: true
                                text: wallWindow.searchQuery
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                color: Theme.textPrimary
                                clip: true
                                selectByMouse: true
                                onTextChanged: wallWindow.searchQuery = text
                                Keys.onEscapePressed: wallWindow.closeSearchOrPicker()
                                Keys.onReturnPressed: {
                                    keyScope.forceActiveFocus();
                                    wallWindow.applyWallpaper(wallWindow.activeItem);
                                }
                            }
                        }
                    }

                    Rectangle {
                        id: rndPill
                        Layout.preferredWidth: rndTxt.implicitWidth + 18
                        Layout.minimumWidth: rndTxt.implicitWidth + 18
                        Layout.preferredHeight: 30
                        radius: 15
                        color: rndMouse.containsMouse ? Theme.bgElevated : Theme.bgCard
                        border.width: 1
                        border.color: rndMouse.containsMouse ? Theme.accentPrimary : Theme.borderDefault

                        Text {
                            id: rndTxt
                            anchors.centerIn: parent
                            text: "󰒟 RANDOM"
                            font.family: Theme.fontMono
                            font.pixelSize: 9
                            font.bold: true
                            color: Theme.textPrimary
                        }

                        MouseArea {
                            id: rndMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: wallWindow.applyRandomWallpaper()
                        }
                    }

                    Rectangle {
                        id: closePill
                        Layout.preferredWidth: 30
                        Layout.minimumWidth: 30
                        Layout.preferredHeight: 30
                        radius: 15
                        color: closeMouse.containsMouse ? "#33F43F5E" : Theme.bgCard
                        border.width: 1
                        border.color: closeMouse.containsMouse ? "#F43F5E" : Theme.borderDefault

                        Text {
                            anchors.centerIn: parent
                            text: "✕"
                            font.family: Theme.fontMono
                            font.pixelSize: 11
                            font.bold: true
                            color: closeMouse.containsMouse ? "#F43F5E" : Theme.textSecondary
                        }

                        MouseArea {
                            id: closeMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: SystemState.wallpaperPickerOpen = false
                        }
                    }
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
                    Rectangle {
                        Layout.preferredWidth: 380
                        Layout.fillHeight: true
                        radius: 18
                        color: Theme.bgCard
                        border.width: 1
                        border.color: Theme.borderDefault

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 14
                            spacing: 12

                            // Крупное превью с плавным переходом между статичными и живыми обоями
                            Item {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 220

                                Rectangle {
                                    anchors.fill: parent
                                    radius: 14
                                    color: Theme.bgBase
                                }

                                Item {
                                    id: heroSource
                                    anchors.fill: parent
                                    anchors.margins: 1.5
                                    visible: false

                                    Image {
                                        anchors.fill: parent
                                        source: wallWindow.heroPrevThumb
                                        fillMode: Image.PreserveAspectCrop
                                        asynchronous: true
                                        cache: true
                                        visible: wallWindow.heroTransitionProgress < 1.0 && wallWindow.heroPrevThumb !== ""
                                        opacity: 1.0 - wallWindow.heroTransitionProgress
                                    }

                                    Item {
                                        anchors.fill: parent
                                        opacity: wallWindow.heroTransitionProgress
                                        scale: 0.96 + 0.04 * wallWindow.heroTransitionProgress

                                        Image {
                                            anchors.fill: parent
                                            source: wallWindow.heroCurrThumb
                                            fillMode: Image.PreserveAspectCrop
                                            asynchronous: true
                                            cache: true
                                        }

                                        Loader {
                                            anchors.fill: parent
                                            active: wallWindow.heroCurrIsAnim && wallWindow.heroCurrAnimPath !== ""
                                            sourceComponent: AnimatedImage {
                                                source: wallWindow.heroCurrAnimPath
                                                fillMode: Image.PreserveAspectCrop
                                                playing: true
                                                cache: false
                                            }
                                        }
                                    }
                                }

                                Rectangle {
                                    id: heroMask
                                    anchors.fill: heroSource
                                    radius: 12.5
                                    visible: false
                                    layer.enabled: true
                                }

                                MultiEffect {
                                    anchors.fill: heroSource
                                    source: heroSource
                                    maskEnabled: true
                                    maskSource: heroMask
                                    maskThresholdMin: 0.5
                                    maskSpreadAtMin: 1.0
                                }

                                Rectangle {
                                    visible: wallWindow.activeItem !== null
                                    anchors.left: parent.left
                                    anchors.top: parent.top
                                    anchors.margins: 10
                                    height: 20
                                    width: heroMetaTxt.implicitWidth + 12
                                    radius: 6
                                    color: "#CC070A0F"
                                    border.width: 1
                                    border.color: Theme.borderActive
                                    z: 5

                                    Text {
                                        id: heroMetaTxt
                                        anchors.centerIn: parent
                                        text: wallWindow.activeItem
                                              ? ((wallWindow.activeItem.w || 0) + "×" + (wallWindow.activeItem.h || 0)
                                                 + (wallWindow.activeItem.isVideo ? " • VIDEO" : ""))
                                              : ""
                                        font.family: Theme.fontMono
                                        font.pixelSize: 9
                                        font.bold: true
                                        color: Theme.textPrimary
                                    }
                                }

                                // Кнопка избранного ★ прямо в углу превью
                                Rectangle {
                                    visible: wallWindow.activeItem !== null
                                    anchors.right: parent.right
                                    anchors.top: parent.top
                                    anchors.margins: 10
                                    width: 24
                                    height: 24
                                    radius: 8
                                    color: "#CC070A0F"
                                    border.width: 1
                                    border.color: wallWindow.isActiveFavorite ? "#FACC15" : Theme.borderActive
                                    z: 11

                                    Text {
                                        anchors.centerIn: parent
                                        text: wallWindow.isActiveFavorite ? "★" : "☆"
                                        font.family: Theme.fontMono
                                        font.pixelSize: 12
                                        color: wallWindow.isActiveFavorite ? "#FACC15" : Theme.textSecondary
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: wallWindow.toggleFavorite(wallWindow.activeItem)
                                    }
                                }

                                Rectangle {
                                    anchors.fill: parent
                                    radius: 14
                                    color: "transparent"
                                    border.width: 1.5
                                    border.color: wallWindow.confirmDelete ? "#F43F5E" : wallWindow.previewAccent
                                    z: 10
                                }
                            }

                            // Имя файла и текущий активный акцент / статус
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2

                                Text {
                                    Layout.fillWidth: true
                                    text: wallWindow.activeItem
                                          ? (wallWindow.activeItem.path || "").split("/").pop()
                                          : "NO WALLPAPER"
                                    font.family: Theme.fontMono
                                    font.pixelSize: 12
                                    font.bold: true
                                    color: Theme.textPrimary
                                    elide: Text.ElideMiddle
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: wallWindow.confirmDelete
                                          ? "PRESS DEL/X AGAIN TO TRASH FILE (ESC TO CANCEL)"
                                          : (wallWindow.statusFlashText !== ""
                                             ? wallWindow.statusFlashText
                                             : (wallWindow.selectedAccentHex === ""
                                                ? ("AUTO ACCENT // " + wallWindow.previewAccent)
                                                : ("SYSTEM ACCENT // " + wallWindow.selectedAccentHex)))
                                    font.family: Theme.fontMono
                                    font.pixelSize: 9
                                    font.bold: true
                                    color: wallWindow.confirmDelete ? "#F43F5E" : wallWindow.previewAccent
                                    elide: Text.ElideRight
                                }
                            }

                            // Микро-палитра: клик по любому кружку сразу применяет цвет во всей системе
                            Rectangle {
                                Layout.fillWidth: true
                                height: 48
                                radius: 12
                                color: Theme.bgBase
                                border.width: 1
                                border.color: Theme.borderDefault

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 12
                                    anchors.rightMargin: 12
                                    spacing: 8

                                    Rectangle {
                                        Layout.preferredWidth: autoBtnTxt.implicitWidth + 16
                                        Layout.preferredHeight: 26
                                        radius: 8
                                        color: wallWindow.selectedAccentHex === "" ? Theme.accentPrimary : Theme.bgElevated
                                        border.width: 1
                                        border.color: wallWindow.selectedAccentHex === "" ? Theme.accentPrimary : Theme.borderDefault

                                        Text {
                                            id: autoBtnTxt
                                            anchors.centerIn: parent
                                            text: "AUTO"
                                            font.family: Theme.fontMono
                                            font.pixelSize: 9
                                            font.bold: true
                                            color: wallWindow.selectedAccentHex === "" ? Theme.bgBase : Theme.textSecondary
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: wallWindow.applySystemPalette("")
                                        }
                                    }

                                    Item { Layout.fillWidth: true }

                                    Row {
                                        spacing: 8
                                        Layout.alignment: Qt.AlignVCenter

                                        Repeater {
                                            model: wallWindow.activePalette

                                            delegate: Rectangle {
                                                required property var modelData
                                                readonly property string hexStr: String(modelData)
                                                readonly property bool isChosen: wallWindow.selectedAccentHex === hexStr

                                                width: 24
                                                height: 24
                                                radius: 12
                                                color: hexStr
                                                border.width: isChosen ? 2.5 : 1
                                                border.color: isChosen ? "#FFFFFF" : Qt.rgba(1, 1, 1, 0.35)
                                                scale: isChosen ? 1.15 : (heroSwMouse.containsMouse ? 1.08 : 1.0)

                                                Behavior on scale { NumberAnimation { duration: 100 } }

                                                MouseArea {
                                                    id: heroSwMouse
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: wallWindow.applySystemPalette(isChosen ? "" : hexStr)
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            // Сетка параметров: Схема Matugen, Тема Dark/Light, Переход, Воркспейс
                            GridLayout {
                                Layout.fillWidth: true
                                columns: 2
                                columnSpacing: 8
                                rowSpacing: 8

                                Rectangle {
                                    Layout.fillWidth: true
                                    height: 32
                                    radius: 10
                                    color: schMa.containsMouse ? Theme.bgElevated : Theme.bgBase
                                    border.width: 1
                                    border.color: schMa.containsMouse ? Theme.accentPrimary : Theme.borderDefault

                                    Text {
                                        anchors.centerIn: parent
                                        text: "󰏘 " + wallWindow.matugenSchemes[wallWindow.effectiveSchemeIndex].label
                                        font.family: Theme.fontMono
                                        font.pixelSize: 9
                                        font.bold: true
                                        color: Theme.textPrimary
                                    }

                                    MouseArea {
                                        id: schMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            wallWindow.userOverrodeScheme = true;
                                            wallWindow.schemeIndex = (wallWindow.effectiveSchemeIndex + 1) % wallWindow.matugenSchemes.length;
                                            wallWindow.applySystemPalette(wallWindow.selectedAccentHex);
                                        }
                                    }
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    height: 32
                                    radius: 10
                                    color: wallWindow.matugenMode === "light" ? Qt.alpha(Theme.accentPrimary, 0.18) : Theme.bgBase
                                    border.width: 1
                                    border.color: wallWindow.matugenMode === "light" ? Theme.accentPrimary : Theme.borderDefault

                                    Text {
                                        anchors.centerIn: parent
                                        text: wallWindow.matugenMode === "dark" ? "󰖔 DARK" : "󰖨 LIGHT"
                                        font.family: Theme.fontMono
                                        font.pixelSize: 9
                                        font.bold: true
                                        color: Theme.textPrimary
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            wallWindow.matugenMode = (wallWindow.matugenMode === "dark") ? "light" : "dark";
                                            wallWindow.applySystemPalette(wallWindow.selectedAccentHex);
                                        }
                                    }
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    height: 32
                                    radius: 10
                                    color: trMa.containsMouse ? Theme.bgElevated : Theme.bgBase
                                    border.width: 1
                                    border.color: Theme.borderDefault

                                    Text {
                                        anchors.centerIn: parent
                                        text: "󰿣 " + wallWindow.currentTransition.toUpperCase()
                                        font.family: Theme.fontMono
                                        font.pixelSize: 9
                                        color: Theme.textSecondary
                                    }

                                    MouseArea {
                                        id: trMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: wallWindow.transitionIndex = (wallWindow.transitionIndex + 1) % wallWindow.transitionEffects.length
                                    }
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    height: 32
                                    radius: 10
                                    color: wallWindow.targetWorkspace > 0 ? Qt.alpha(Theme.accentPrimary, 0.16) : Theme.bgBase
                                    border.width: 1
                                    border.color: wallWindow.targetWorkspace > 0 ? Theme.accentPrimary : Theme.borderDefault

                                    Text {
                                        anchors.centerIn: parent
                                        text: wallWindow.targetWorkspace === 0 ? "WS: ALL" : ("WS: 0" + wallWindow.targetWorkspace)
                                        font.family: Theme.fontMono
                                        font.pixelSize: 9
                                        font.bold: true
                                        color: wallWindow.targetWorkspace > 0 ? Theme.accentPrimary : Theme.textSecondary
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                                        onClicked: (m) => {
                                            if (m.button === Qt.RightButton) {
                                                if (wallWindow.targetWorkspace > 0) {
                                                    wallWindow.unbindWorkspace(String(wallWindow.targetWorkspace));
                                                }
                                                wallWindow.targetWorkspace = 0;
                                            } else {
                                                wallWindow.targetWorkspace = (wallWindow.targetWorkspace + 1) % 10;
                                            }
                                        }
                                    }
                                }
                            }

                            Item { Layout.fillHeight: true }

                            // Кнопки действия: DEL [X], FIT [C] и APPLY
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8

                                Rectangle {
                                    Layout.preferredWidth: wallWindow.confirmDelete ? 88 : 74
                                    height: 38
                                    radius: 11
                                    color: wallWindow.confirmDelete
                                           ? "#F43F5E"
                                           : (delMa.containsMouse ? "#33F43F5E" : Theme.bgBase)
                                    border.width: 1
                                    border.color: (wallWindow.confirmDelete || delMa.containsMouse) ? "#F43F5E" : Theme.borderDefault
                                    opacity: wallWindow.activeItem ? 1.0 : 0.45

                                    Behavior on Layout.preferredWidth { NumberAnimation { duration: 120 } }

                                    Text {
                                        anchors.centerIn: parent
                                        text: wallWindow.confirmDelete ? "CONFIRM?" : "󰆴 DEL [X]"
                                        font.family: Theme.fontMono
                                        font.pixelSize: 9
                                        font.bold: true
                                        color: wallWindow.confirmDelete
                                               ? "#FFFFFF"
                                               : (delMa.containsMouse ? "#F43F5E" : Theme.textSecondary)
                                    }

                                    MouseArea {
                                        id: delMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: wallWindow.requestDeleteWallpaper(wallWindow.activeItem)
                                    }
                                }

                                Rectangle {
                                    Layout.preferredWidth: 86
                                    height: 38
                                    radius: 11
                                    color: fitMa.containsMouse ? Theme.bgElevated : Theme.bgBase
                                    border.width: 1
                                    border.color: fitMa.containsMouse ? Theme.accentPrimary : Theme.borderDefault
                                    opacity: wallWindow.activeItem && !wallWindow.activeItem.isVideo ? 1.0 : 0.45

                                    Text {
                                        anchors.centerIn: parent
                                        text: wallWindow.isCropping ? "CROP..." : "󰆞 FIT [C]"
                                        font.family: Theme.fontMono
                                        font.pixelSize: 9
                                        font.bold: true
                                        color: Theme.textPrimary
                                    }

                                    MouseArea {
                                        id: fitMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: wallWindow.cropToMonitor(wallWindow.activeItem)
                                    }
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    height: 38
                                    radius: 11
                                    color: applyMa.containsMouse ? Qt.lighter(Theme.accentPrimary, 1.1) : Theme.accentPrimary
                                    opacity: wallWindow.activeItem ? 1.0 : 0.45

                                    Text {
                                        anchors.centerIn: parent
                                        text: "APPLY"
                                        font.family: Theme.fontMono
                                        font.pixelSize: 10
                                        font.bold: true
                                        color: Theme.bgBase
                                    }

                                    MouseArea {
                                        id: applyMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: wallWindow.applyWallpaper(wallWindow.activeItem)
                                    }
                                }
                            }
                        }
                    }

                    // ---------------------------------------------------------
                    // ПРАВАЯ КОЛОНКА: ГАЛЕРЕЯ ОБОЕВ (2 КОЛОНКИ, ПРОПОРЦИИ 16:10)
                    // ---------------------------------------------------------
                    GridView {
                        id: grid
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        cacheBuffer: 480
                        cellWidth: Math.floor(width / 2)
                        cellHeight: Math.max(165, Math.round(cellWidth * 0.60))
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
                            readonly property string boundWs: wallWindow.workspaceForPath(modelData.path)
                            readonly property bool isFav: Boolean(modelData.path && wallWindow.favoritePaths[modelData.path])
                            readonly property bool isBroken: Boolean(modelData.broken) || thumbImg.status === Image.Error
                            readonly property var itemPalette: (modelData && modelData.palette) ? modelData.palette : []

                            Item {
                                anchors.fill: parent
                                anchors.margins: 5

                                Rectangle {
                                    anchors.fill: parent
                                    radius: 14
                                    color: Theme.bgCard
                                }

                                Item {
                                    id: cardSource
                                    anchors.fill: parent
                                    anchors.margins: 1.5
                                    visible: false

                                    Image {
                                        id: thumbImg
                                        anchors.fill: parent
                                        source: (!modelData.broken && modelData.thumbPath) ? ("file://" + modelData.thumbPath) : ""
                                        fillMode: Image.PreserveAspectCrop
                                        asynchronous: true
                                        cache: true
                                        sourceSize: Qt.size(400, 250)
                                        visible: !cardItem.isBroken && status === Image.Ready
                                        opacity: status === Image.Ready ? 1.0 : 0.0
                                        Behavior on opacity { NumberAnimation { duration: 150 } }
                                    }

                                    Loader {
                                        anchors.fill: parent
                                        active: Boolean(modelData.isAnimated) && (cardItem.isHovered || cardItem.isSelected) && !cardItem.isBroken
                                        sourceComponent: AnimatedImage {
                                            source: "file://" + modelData.path
                                            fillMode: Image.PreserveAspectCrop
                                            playing: true
                                            cache: false
                                        }
                                    }

                                    Rectangle {
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        anchors.bottom: parent.bottom
                                        height: 24
                                        color: "#D905070B"

                                        Text {
                                            anchors.centerIn: parent
                                            width: parent.width - 14
                                            horizontalAlignment: Text.AlignHCenter
                                            text: (cardItem.isFav ? "★ " : "") + cardItem.fileName
                                            font.family: Theme.fontMono
                                            font.pixelSize: 9
                                            font.bold: cardItem.isSelected
                                            color: cardItem.isSelected ? Theme.accentPrimary : Theme.textPrimary
                                            elide: Text.ElideMiddle
                                        }
                                    }
                                }

                                Rectangle {
                                    id: cardMask
                                    anchors.fill: cardSource
                                    radius: 12.5
                                    visible: false
                                    layer.enabled: true
                                }

                                MultiEffect {
                                    anchors.fill: cardSource
                                    source: cardSource
                                    maskEnabled: true
                                    maskSource: cardMask
                                    maskThresholdMin: 0.5
                                    maskSpreadAtMin: 1.0
                                }

                                Row {
                                    anchors.left: parent.left
                                    anchors.top: parent.top
                                    anchors.margins: 8
                                    spacing: 4
                                    visible: !cardItem.isBroken
                                    z: 5

                                    Rectangle {
                                        visible: cardItem.resInfo.tag !== ""
                                        height: 16
                                        width: resTagTxt.implicitWidth + 8
                                        radius: 5
                                        color: "#CC070A0F"
                                        border.width: 1
                                        border.color: cardItem.resInfo.color

                                        Text {
                                            id: resTagTxt
                                            anchors.centerIn: parent
                                            text: cardItem.resInfo.tag
                                            font.family: Theme.fontMono
                                            font.pixelSize: 8
                                            font.bold: true
                                            color: cardItem.resInfo.color
                                        }
                                    }

                                    Rectangle {
                                        visible: Boolean(modelData.isVideo || modelData.isAnimated)
                                        height: 16
                                        width: mediaTagTxt.implicitWidth + 8
                                        radius: 5
                                        color: "#CC070A0F"
                                        border.width: 1
                                        border.color: Theme.accentPrimary

                                        Text {
                                            id: mediaTagTxt
                                            anchors.centerIn: parent
                                            text: modelData.isVideo ? "VIDEO" : "GIF"
                                            font.family: Theme.fontMono
                                            font.pixelSize: 8
                                            font.bold: true
                                            color: Theme.accentPrimary
                                        }
                                    }
                                }

                                // Бейдж воркспейса (клик снимает привязку)
                                Rectangle {
                                    visible: cardItem.boundWs !== "" && !cardItem.isBroken
                                    anchors.right: parent.right
                                    anchors.top: parent.top
                                    anchors.margins: 8
                                    height: 16
                                    width: wsPinTxt.implicitWidth + 8
                                    radius: 5
                                    color: wsPinMa.containsMouse ? "#F43F5E" : Theme.accentPrimary
                                    z: 6

                                    Text {
                                        id: wsPinTxt
                                        anchors.centerIn: parent
                                        text: wsPinMa.containsMouse ? "✕ WS 0" + cardItem.boundWs : "WS 0" + cardItem.boundWs
                                        font.family: Theme.fontMono
                                        font.pixelSize: 8
                                        font.bold: true
                                        color: Theme.bgBase
                                    }

                                    MouseArea {
                                        id: wsPinMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: wallWindow.unbindWorkspace(cardItem.boundWs)
                                    }
                                }

                                // Кликабельная мини-палитра на карточке
                                Rectangle {
                                    visible: !cardItem.isBroken && cardItem.itemPalette.length > 0
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    anchors.bottom: parent.bottom
                                    anchors.bottomMargin: 30
                                    height: 22
                                    width: cardItem.itemPalette.length * 18 + 8
                                    radius: 11
                                    color: "#D9070A0F"
                                    border.width: 1
                                    border.color: cardItem.isSelected ? Theme.accentPrimary : Qt.rgba(1, 1, 1, 0.16)
                                    z: 7

                                    Row {
                                        anchors.centerIn: parent
                                        spacing: 5

                                        Repeater {
                                            model: cardItem.itemPalette

                                            delegate: Rectangle {
                                                required property var modelData
                                                readonly property string hexStr: String(modelData)
                                                readonly property bool isChosen: wallWindow.selectedAccentHex === hexStr

                                                width: 13
                                                height: 13
                                                radius: 6.5
                                                color: hexStr
                                                border.width: isChosen ? 2 : 1
                                                border.color: isChosen ? "#FFFFFF" : Qt.rgba(1, 1, 1, 0.35)

                                                MouseArea {
                                                    anchors.fill: parent
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: {
                                                        wallWindow.currentIndex = cardItem.index;
                                                        wallWindow.applySystemPalette(isChosen ? "" : hexStr);
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    hoverEnabled: true
                                    visible: !cardItem.isBroken
                                    z: 4

                                    onEntered: wallWindow.hoveredIndex = index
                                    onExited: if (wallWindow.hoveredIndex === index) wallWindow.hoveredIndex = -1
                                    onClicked: {
                                        wallWindow.currentIndex = index;
                                        keyScope.forceActiveFocus();
                                    }
                                    onDoubleClicked: (mouse) => {
                                        let winPt = mapToItem(null, mouse.x, mouse.y);
                                        let nx = Math.max(0.0, Math.min(1.0, winPt.x / Math.max(1, wallWindow.width))).toFixed(2);
                                        let ny = Math.max(0.0, Math.min(1.0, winPt.y / Math.max(1, wallWindow.height))).toFixed(2);
                                        wallWindow.applyWallpaper(modelData, nx + "," + ny);
                                    }
                                }

                                Rectangle {
                                    anchors.fill: parent
                                    radius: 14
                                    color: "transparent"
                                    border.width: isSelected ? 2 : 1
                                    border.color: isBroken
                                                  ? "#F43F5E"
                                                  : (isSelected ? Theme.accentPrimary : (isHovered ? Theme.borderActive : Theme.borderDefault))
                                    z: 10
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
