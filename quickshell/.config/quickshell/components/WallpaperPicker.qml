import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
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

    color: peekMode ? "#14000000" : "#A604060A"
    Behavior on color { ColorAnimation { duration: 150 } }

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

    // Выбор акцента и параметров Matugen ("" = AUTO по палитре обоев)
    property string selectedAccentHex: ""
    readonly property var matugenSchemes: [
        { label: "TONAL",      value: "scheme-tonal-spot" },
        { label: "VIBRANT",    value: "scheme-vibrant" },
        { label: "EXPRESSIVE", value: "scheme-expressive" },
        { label: "FIDELITY",   value: "scheme-fidelity" },
        { label: "MONOCHROME", value: "scheme-monochrome" }
    ]
    property int schemeIndex: 0
    property bool userOverrodeScheme: false
    property string matugenMode: "dark"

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
    readonly property var activePalette: (activeItem && Array.isArray(activeItem.palette)) ? activeItem.palette : []
    readonly property string previewAccent: selectedAccentHex !== ""
                                            ? selectedAccentHex
                                            : (activePalette.length > 0 ? String(activePalette[0]) : Theme.accentPrimary)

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

    function rebuildFilteredList() {
        let q = searchQuery.trim().toLowerCase();
        let hasCluster = selectedClusterHex !== "";
        let targetLab = hasCluster ? hexToLab(selectedClusterHex) : null;

        wallpapers = allWallpapers.filter(item => {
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
        grid.positionViewAtIndex(currentIndex, GridView.Contain);
    }

    onSelectedClusterHexChanged: {
        selectedAccentHex = "";
        rebuildFilteredList();
    }
    onSearchQueryChanged: rebuildFilteredList()
    onCurrentIndexChanged: {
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
            selectedAccentHex = "";
            userOverrodeScheme = false;
            loadWsBindings();
            startScan();
            keyScope.forceActiveFocus();
        } else {
            hoveredIndex = -1;
            peekMode = false;
            searchOpen = false;
        }
    }

    // =========================================================================
    // ВНЕШНИЙ PYTHON-АНАЛИЗАТОР И КРОП
    // =========================================================================
    function startScan() {
        isScanning = true;
        scanProc.command = ["python3", analyzerScript, SystemState.cfgWallpaperDir];
        scanProc.running = true;
    }

    Process {
        id: scanProc
        stdout: StdioCollector {
            onStreamFinished: {
                wallWindow.isScanning = false;
                try {
                    let parsed = JSON.parse(text.trim() || "{}");
                    wallWindow.allWallpapers = Array.isArray(parsed.wallpapers) ? parsed.wallpapers : [];
                    wallWindow.filterClusters = Array.isArray(parsed.filterClusters) ? parsed.filterClusters : [];
                    wallWindow.rebuildFilteredList();
                } catch (e) {
                    wallWindow.allWallpapers = [];
                    wallWindow.filterClusters = [];
                    wallWindow.wallpapers = [];
                }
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

    function deleteBrokenFile(item) {
        if (!item || !item.path) return;
        Quickshell.execDetached(["sh", "-c", "gio trash \"$1\" 2>/dev/null || rm -f \"$1\"", "sh", item.path]);
        allWallpapers = allWallpapers.filter(w => w.path !== item.path);
        rebuildFilteredList();
    }

    // =========================================================================
    // ПРИВЯЗКИ К ВОРКСПЕЙСАМ И ЗАПУСК DEVX-WALL
    // =========================================================================
    function loadWsBindings() {
        wsLoadProc.command = ["sh", "-c", "cat \"$HOME/.cache/devx-wall-ws.json\" 2>/dev/null || echo '{}'"];
        wsLoadProc.running = true;
    }

    function saveWsBindings() {
        let payload = JSON.stringify({
            defaultWall: defaultGlobalWallpaper,
            workspaces: wsWallpaperMap
        });
        Quickshell.execDetached([
            "sh",
            "-c",
            "mkdir -p \"$HOME/.cache\" && printf '%s' \"$1\" > \"$HOME/.cache/devx-wall-ws.json\"",
            "sh",
            payload
        ]);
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

    Connections {
        target: Hyprland
        function onFocusedWorkspaceChanged() {
            if (!Hyprland.focusedWorkspace) return;
            let wsKey = String(Hyprland.focusedWorkspace.id);
            let boundPath = wallWindow.wsWallpaperMap[wsKey];
            if (boundPath && boundPath !== "") {
                wallWindow.dispatchWallpaperBackend(boundPath, "0.5,0.5", true);
            } else if (wallWindow.defaultGlobalWallpaper !== "" && Object.keys(wallWindow.wsWallpaperMap).length > 0) {
                wallWindow.dispatchWallpaperBackend(wallWindow.defaultGlobalWallpaper, "0.5,0.5", true);
            }
        }
    }

    function dispatchWallpaperBackend(path, normPos, skipMatugen) {
        let script = Quickshell.env("HOME") + "/.local/bin/devx-wall";
        let scheme = matugenSchemes[effectiveSchemeIndex].value;
        let effectiveHex = selectedAccentHex !== "" ? selectedAccentHex : previewAccent;
        Quickshell.execDetached([
            "env",
            "DEVX_TRANSITION_TYPE=" + currentTransition,
            "DEVX_TRANSITION_POS=" + normPos,
            "DEVX_MONITOR=" + monitorName,
            "DEVX_SKIP_MATUGEN=" + (skipMatugen ? "1" : "0"),
            "DEVX_ACCENT_HEX=" + effectiveHex,
            "DEVX_MATUGEN_TYPE=" + scheme,
            "DEVX_MATUGEN_MODE=" + matugenMode,
            script,
            path
        ]);
    }

    function previewColorLive(hex) {
        selectedAccentHex = hex;
        if (!activeItem || !activeItem.path) return;
        let script = Quickshell.env("HOME") + "/.local/bin/devx-wall";
        let scheme = matugenSchemes[effectiveSchemeIndex].value;
        let effectiveHex = hex !== "" ? hex : previewAccent;
        Quickshell.execDetached([
            "env",
            "DEVX_TRANSITION_TYPE=none",
            "DEVX_MONITOR=" + monitorName,
            "DEVX_SKIP_MATUGEN=0",
            "DEVX_ACCENT_HEX=" + effectiveHex,
            "DEVX_MATUGEN_TYPE=" + scheme,
            "DEVX_MATUGEN_MODE=" + matugenMode,
            script,
            activeItem.path
        ]);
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
                dispatchWallpaperBackend(path, nPos, false);
            }
        } else {
            defaultGlobalWallpaper = path;
            saveWsBindings();
            dispatchWallpaperBackend(path, nPos, false);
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
                    wallWindow.selectedAccentHex = "";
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
                // ВЕРХНЯЯ ПАНЕЛЬ: ЗАГОЛОВОК + АДАПТИВНАЯ ПАЛИТРА + ПОИСК/RANDOM
                // =============================================================
                RowLayout {
                    id: topBarRow
                    Layout.fillWidth: true
                    spacing: 10

                    // Левый бейдж-пилюля в стиле ControlCenter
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

                    // Адаптивный цветовой фильтр по реальной палитре коллекции
                    Rectangle {
                        id: filterPill
                        readonly property int naturalWidth: allBtn.width + 8 + dotsRow.implicitWidth + 16
                        readonly property int maxAllowedWidth: Math.max(120, topBarRow.width - titlePill.width - searchPill.width - rndPill.width - closePill.width - 40)

                        Layout.preferredWidth: Math.min(naturalWidth, maxAllowedWidth)
                        Layout.minimumWidth: Math.min(naturalWidth, 120)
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

                    Item { Layout.fillWidth: true }

                    // Поиск по имени файла
                    Rectangle {
                        id: searchPill
                        Layout.preferredWidth: (wallWindow.searchOpen || wallWindow.searchQuery !== "") ? 190 : (searchIconTxt.implicitWidth + 20)
                        Layout.minimumWidth: (wallWindow.searchOpen || wallWindow.searchQuery !== "") ? 190 : (searchIconTxt.implicitWidth + 20)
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

                    // Random кнопка
                    Rectangle {
                        id: rndPill
                        Layout.preferredWidth: rndTxt.implicitWidth + 20
                        Layout.minimumWidth: rndTxt.implicitWidth + 20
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

                    // Кнопка закрытия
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
                    // ЛЕВАЯ КОЛОНКА: HERO PREVIEW И НАСТРОЙКИ ТЕМЫ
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

                            // Крупное превью с шейдерной маской внутри скруглённой рамки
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
                                        source: (wallWindow.activeItem && !wallWindow.activeItem.broken && wallWindow.activeItem.thumbPath)
                                                ? ("file://" + wallWindow.activeItem.thumbPath)
                                                : ""
                                        fillMode: Image.PreserveAspectCrop
                                        asynchronous: true
                                        cache: true
                                    }

                                    Loader {
                                        anchors.fill: parent
                                        active: Boolean(wallWindow.activeItem && wallWindow.activeItem.isAnimated && !wallWindow.activeItem.broken)
                                        sourceComponent: AnimatedImage {
                                            source: "file://" + wallWindow.activeItem.path
                                            fillMode: Image.PreserveAspectCrop
                                            playing: true
                                            cache: false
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

                                // Бейдж разрешения поверх превью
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

                                // Внешняя рамка поверх скруглённой маски
                                Rectangle {
                                    anchors.fill: parent
                                    radius: 14
                                    color: "transparent"
                                    border.width: 1.5
                                    border.color: wallWindow.previewAccent
                                    z: 10
                                }
                            }

                            // Имя файла и статус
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
                                    text: wallWindow.selectedAccentHex === ""
                                          ? ("AUTO ACCENT // " + wallWindow.previewAccent)
                                          : ("CUSTOM ACCENT // " + wallWindow.selectedAccentHex)
                                    font.family: Theme.fontMono
                                    font.pixelSize: 9
                                    font.bold: true
                                    color: wallWindow.previewAccent
                                }
                            }

                            // Интерактивная палитра из выраженных цветов выбранных обоев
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
                                            onClicked: wallWindow.previewColorLive("")
                                        }
                                    }

                                    Item { Layout.fillWidth: true }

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
                                            border.color: isChosen ? "#FFFFFF" : Qt.rgba(1, 1, 1, 0.3)
                                            scale: isChosen ? 1.12 : (heroSwMouse.containsMouse ? 1.08 : 1.0)

                                            Behavior on scale { NumberAnimation { duration: 100 } }

                                            MouseArea {
                                                id: heroSwMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: wallWindow.previewColorLive(isChosen ? "" : hexStr)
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
                                        onClicked: { wallWindow.userOverrodeScheme = true; wallWindow.schemeIndex = (wallWindow.effectiveSchemeIndex + 1) % wallWindow.matugenSchemes.length; wallWindow.previewColorLive(wallWindow.selectedAccentHex); }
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
                                        onClicked: wallWindow.matugenMode = (wallWindow.matugenMode === "dark") ? "light" : "dark"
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
                                            wallWindow.targetWorkspace = (m.button === Qt.RightButton) ? 0 : ((wallWindow.targetWorkspace + 1) % 10);
                                        }
                                    }
                                }
                            }

                            Item { Layout.fillHeight: true }

                            // Кнопки действия: FIT MONITOR и APPLY
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8

                                Rectangle {
                                    Layout.preferredWidth: 112
                                    height: 38
                                    radius: 11
                                    color: fitMa.containsMouse ? Theme.bgElevated : Theme.bgBase
                                    border.width: 1
                                    border.color: fitMa.containsMouse ? Theme.accentPrimary : Theme.borderDefault
                                    opacity: wallWindow.activeItem && !wallWindow.activeItem.isVideo ? 1.0 : 0.45

                                    Text {
                                        anchors.centerIn: parent
                                        text: wallWindow.isCropping ? "CROPPING..." : "󰆞 FIT [C]"
                                        font.family: Theme.fontMono
                                        font.pixelSize: 10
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
                                        text: "APPLY THEME & WALLPAPER"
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
                            readonly property bool isBroken: Boolean(modelData.broken) || thumbImg.status === Image.Error
                            readonly property var itemPalette: Array.isArray(modelData.palette) ? modelData.palette : []

                            Item {
                                anchors.fill: parent
                                anchors.margins: 5

                                Rectangle {
                                    anchors.fill: parent
                                    radius: 14
                                    color: Theme.bgCard
                                }

                                // Контент карточки, обрезанный шейдерной маской по скруглённым углам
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

                                    // Нижняя подпись с именем файла внутри маски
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
                                            text: cardItem.fileName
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

                                // Верхние бейджи (4K/2K/FHD, VIDEO/GIF)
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

                                Rectangle {
                                    visible: cardItem.boundWs !== "" && !cardItem.isBroken
                                    anchors.right: parent.right
                                    anchors.top: parent.top
                                    anchors.margins: 8
                                    height: 16
                                    width: wsPinTxt.implicitWidth + 8
                                    radius: 5
                                    color: Theme.accentPrimary
                                    z: 5

                                    Text {
                                        id: wsPinTxt
                                        anchors.centerIn: parent
                                        text: "WS 0" + cardItem.boundWs
                                        font.family: Theme.fontMono
                                        font.pixelSize: 8
                                        font.bold: true
                                        color: Theme.bgBase
                                    }
                                }

                                // Кликабельная пилюля с выраженными цветами карточки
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
                                                        wallWindow.selectedAccentHex = isChosen ? "" : hexStr;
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

                                // Внешняя рамка карточки поверх маски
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