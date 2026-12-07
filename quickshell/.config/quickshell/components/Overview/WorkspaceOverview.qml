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
    id: ovWindow
    visible: SystemState.overviewOpen
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    WlrLayershell.exclusionMode: ExclusionMode.Ignore

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "#B804060A"

    property var clientsList: []
    property var workspacesList: []
    property var monitorsMap: ({})
    property var wsWallMap: ({})
    property string defaultWall: ""
    property int thumbRevision: 0

    property string searchQuery: ""
    property int selectedWindowIdx: 0
    property string draggedAddress: ""
    property int hoveredWsId: -1
    property int activeWsId: Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : 1

    readonly property var filteredClients: {
        let q = searchQuery.trim().toLowerCase();
        let list = clientsList.filter(c => c && c.mapped && !c.hidden && c.workspace && c.workspace.id > 0);
        if (q !== "") {
            list = list.filter(c => {
                let title = (c.title || "").toLowerCase();
                let cls = (c.class || "").toLowerCase();
                let wsStr = String(c.workspace.id);
                return title.indexOf(q) !== -1 || cls.indexOf(q) !== -1 || ("ws " + wsStr).indexOf(q) !== -1 || wsStr === q;
            });
        }
        list.sort((a, b) => (a.workspace.id - b.workspace.id) || (a.focusHistoryID - b.focusHistoryID));
        return list;
    }

    onFilteredClientsChanged: {
        if (selectedWindowIdx >= filteredClients.length) {
            selectedWindowIdx = Math.max(0, filteredClients.length - 1);
        }
    }

    onVisibleChanged: {
        if (visible) {
            searchQuery = "";
            selectedWindowIdx = 0;
            draggedAddress = "";
            hoveredWsId = -1;
            wsWallFile.reload();
            refreshHyprState();
            Qt.callLater(() => searchInput.forceActiveFocus());
        } else {
            draggedAddress = "";
            hoveredWsId = -1;
        }
    }

    function luaStr(val) {
        return "'" + String(val).replace(/\\/g, "\\\\").replace(/'/g, "\\'") + "'";
    }

    function hyprWorkspace(wsArg) {
        const arg = luaStr(wsArg);
        Hyprland.dispatch(
            "function() " +
            "local d = hl.dsp; local w = d.workspace; " +
            "if type(w) == 'function' or (getmetatable(w) and getmetatable(w).__call) then hl.dispatch(w(" + arg + ")) " +
            "elseif type(w) == 'table' then local fn = w.focus or w['goto'] or w.switch or w.open or w.set; if fn then hl.dispatch(fn(" + arg + ")) end " +
            "elseif d.workspace_focus then hl.dispatch(d.workspace_focus(" + arg + ")) end " +
            "end"
        );
    }

    function hyprFocusWindow(addr, fallbackWs) {
        const arg = luaStr(addr);
        const ws = (fallbackWs && fallbackWs > 0) ? luaStr(fallbackWs) : "";
        Hyprland.dispatch(
            "function() " +
            "local d = hl.dsp; local win = d.window; " +
            "if type(win) == 'table' and win.focus then hl.dispatch(win.focus(" + arg + ")) " +
            "elseif d.focuswindow then hl.dispatch(d.focuswindow(" + arg + ")) " +
            (ws !== "" ? "elseif type(d.workspace) == 'function' or (getmetatable(d.workspace) and getmetatable(d.workspace).__call) then hl.dispatch(d.workspace(" + ws + ")) " : "") +
            "end end"
        );
    }

    function hyprCloseWindow(addr) {
        const arg = luaStr(addr);
        Hyprland.dispatch(
            "function() " +
            "local d = hl.dsp; local win = d.window; " +
            "if type(win) == 'table' and win.close then hl.dispatch(win.close(" + arg + ")) " +
            "elseif d.closewindow then hl.dispatch(d.closewindow(" + arg + ")) end " +
            "end"
        );
    }

    function closeOverview() {
        SystemState.overviewOpen = false;
    }

    function refreshHyprState() {
        if (!hyprQueryProc.running) hyprQueryProc.running = true;
    }

    function focusClient(client) {
        if (!client) return;
        const rawAddr = String(client.address || "");
        const targetWs = (client.workspace && client.workspace.id) ? client.workspace.id : -1;
        const waylandWin = findWaylandToplevel(client);

        closeOverview();

        Qt.callLater(() => {
            if (rawAddr !== "") {
                const addr = rawAddr.startsWith("0x") ? rawAddr : ("0x" + rawAddr);
                hyprFocusWindow("address:" + addr, targetWs);
            } else if (targetWs > 0) {
                hyprWorkspace(targetWs);
            }
            if (waylandWin && typeof waylandWin.activate === "function") {
                waylandWin.activate();
            }
        });
    }

    function closeWindow(rawAddr) {
        if (!rawAddr) return;
        const addr = String(rawAddr).startsWith("0x") ? String(rawAddr) : ("0x" + String(rawAddr));
        hyprCloseWindow("address:" + addr);
        refreshDelayTimer.restart();
    }

    function forceKillWindow(pid, rawAddr) {
        if (pid && pid > 0) {
            Quickshell.execDetached(["kill", "-9", String(pid)]);
            refreshDelayTimer.restart();
        } else if (rawAddr) {
            closeWindow(rawAddr);
        }
    }

    function switchWorkspace(wsId) {
        if (wsId < 1) return;
        closeOverview();
        Qt.callLater(() => hyprWorkspace(wsId));
    }

    function moveWindowToWorkspace(rawAddr, wsId) {
        if (!rawAddr || wsId < 1) return;
        const addr = String(rawAddr).startsWith("0x") ? String(rawAddr) : ("0x" + String(rawAddr));
        Quickshell.execDetached(["hyprctl", "dispatch", "movetoworkspacesilent", String(wsId) + ",address:" + addr]);
        refreshDelayTimer.restart();
    }

    function isVideoPath(p) {
        return /\.(mp4|mkv|webm|mov|avi|gif)$/i.test(p || "");
    }

    function videoThumbPath(p) {
        let base = (p || "").split("/").pop().replace(/[^a-zA-Z0-9._-]/g, "_");
        return Quickshell.env("HOME") + "/.cache/devx-wall-thumbs/" + base + ".jpg";
    }

    function extractMissingVideoThumbs() {
        let paths = [];
        if (isVideoPath(defaultWall)) paths.push(defaultWall);
        for (let k in wsWallMap) {
            let v = wsWallMap[k];
            if (isVideoPath(v) && paths.indexOf(v) === -1) paths.push(v);
        }
        if (paths.length === 0) return;

        let thumbDir = Quickshell.env("HOME") + "/.cache/devx-wall-thumbs";
        let cmds = ["mkdir -p '" + thumbDir.replace(/'/g, "'\\''") + "'"];
        for (let vp of paths) {
            let tp = videoThumbPath(vp);
            let escV = vp.replace(/'/g, "'\\''");
            let escT = tp.replace(/'/g, "'\\''");
            cmds.push("[ -s '" + escT + "' ] || ffmpeg -loglevel error -y -ss 00:00:00.1 -i '" + escV + "' -frames:v 1 -q:v 4 '" + escT + "'");
        }
        thumbExtractProc.command = ["sh", "-c", cmds.join(" && ")];
        if (!thumbExtractProc.running) thumbExtractProc.running = true;
    }

    function wallForWorkspace(wsId) {
        let rev = thumbRevision;
        let p = wsWallMap[String(wsId)] || defaultWall || "";
        if (isVideoPath(p)) {
            p = videoThumbPath(p);
        }
        if (!p) {
            p = Quickshell.env("HOME") + "/.cache/devx-current-wall.img";
        }
        return p.startsWith("file://") ? p : ("file://" + p);
    }

    function modelToArray(m) {
        if (!m) return [];
        if (m.values !== undefined) return m.values;
        let arr = [];
        if (typeof m.count === "number" && typeof m.get === "function") {
            for (let i = 0; i < m.count; i++) arr.push(m.get(i));
        }
        return arr;
    }

    function findWaylandToplevel(client) {
        if (!client) return null;
        let cleanAddr = String(client.address || "").replace(/^0x/i, "").toLowerCase();
        let hyprTops = modelToArray(Hyprland.toplevels);
        for (let i = 0; i < hyprTops.length; i++) {
            let ht = hyprTops[i];
            if (!ht) continue;
            let hAddr = String(ht.address || "").replace(/^0x/i, "").toLowerCase();
            if (hAddr !== "" && hAddr === cleanAddr && ht.wayland) {
                return ht.wayland;
            }
        }
        let waylandTops = modelToArray(ToplevelManager.toplevels);
        let cls = (client.class || "").toLowerCase();
        let title = client.title || "";
        for (let i = 0; i < waylandTops.length; i++) {
            let tl = waylandTops[i];
            if (!tl) continue;
            if ((tl.appId || "").toLowerCase() === cls && tl.title === title) {
                return tl;
            }
        }
        return null;
    }

    function appGlyph(cls) {
        let c = (cls || "").toLowerCase();
        if (c.indexOf("kitty") !== -1 || c.indexOf("alacritty") !== -1 || c.indexOf("foot") !== -1 || c.indexOf("wezterm") !== -1) return "󰆍";
        if (c.indexOf("firefox") !== -1 || c.indexOf("zen") !== -1 || c.indexOf("chrom") !== -1 || c.indexOf("brave") !== -1) return "󰈹";
        if (c.indexOf("code") !== -1 || c.indexOf("cursor") !== -1 || c.indexOf("nvim") !== -1 || c.indexOf("zed") !== -1) return "󰨞";
        if (c.indexOf("telegram") !== -1 || c.indexOf("discord") !== -1) return "󰭹";
        if (c.indexOf("spotify") !== -1 || c.indexOf("mpv") !== -1 || c.indexOf("vlc") !== -1) return "󰎈";
        if (c.indexOf("thunar") !== -1 || c.indexOf("nautilus") !== -1 || c.indexOf("dolphin") !== -1) return "󰉋";
        if (c.indexOf("obsidian") !== -1) return "󱓧";
        return "󰣆";
    }

    function appAccent(cls) {
        let c = (cls || "").toLowerCase();
        if (c.indexOf("kitty") !== -1 || c.indexOf("alacritty") !== -1 || c.indexOf("foot") !== -1) return "#22C55E";
        if (c.indexOf("firefox") !== -1 || c.indexOf("zen") !== -1 || c.indexOf("chrom") !== -1) return "#38BDF8";
        if (c.indexOf("code") !== -1 || c.indexOf("cursor") !== -1 || c.indexOf("zed") !== -1) return "#60A5FA";
        if (c.indexOf("telegram") !== -1 || c.indexOf("discord") !== -1) return "#818CF8";
        if (c.indexOf("spotify") !== -1 || c.indexOf("mpv") !== -1) return "#F472B6";
        return Theme.accentPrimary;
    }

    Timer {
        id: refreshDelayTimer
        interval: 120
        onTriggered: ovWindow.refreshHyprState()
    }

    Process {
        id: thumbExtractProc
        onExited: ovWindow.thumbRevision++
    }

    FileView {
        id: wsWallFile
        path: Quickshell.env("HOME") + "/.cache/devx-wall-ws.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                let parsed = JSON.parse(text().trim() || "{}");
                ovWindow.defaultWall = parsed.defaultWall || "";
                ovWindow.wsWallMap = parsed.workspaces || {};
                ovWindow.extractMissingVideoThumbs();
            } catch (e) {}
        }
    }

    Process {
        id: hyprQueryProc
        command: ["sh", "-c", "printf '{\"clients\":'; hyprctl -j clients; printf ',\"workspaces\":'; hyprctl -j workspaces; printf ',\"monitors\":'; hyprctl -j monitors; printf ',\"active\":'; hyprctl -j activeworkspace; printf '}'"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let data = JSON.parse(text.trim() || "{}");
                    let mMap = {};
                    for (let m of (data.monitors || [])) {
                        mMap[m.id] = {
                            x: m.x || 0,
                            y: m.y || 0,
                            w: Math.max(1, m.width || 1920),
                            h: Math.max(1, m.height || 1080)
                        };
                    }
                    ovWindow.monitorsMap = mMap;
                    ovWindow.workspacesList = data.workspaces || [];
                    ovWindow.clientsList = data.clients || [];
                    if (data.active && data.active.id) {
                        ovWindow.activeWsId = data.active.id;
                    }
                } catch (e) {
                    console.warn("Overview hyprctl parse failed:", e);
                }
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        onClicked: ovWindow.closeOverview()
    }

    FocusScope {
        id: containerBox
        anchors.centerIn: parent
        width: Math.min(parent.width - 64, 1340)
        height: Math.min(parent.height - 84, 780)
        focus: true

        Keys.onReturnPressed: {
            if (ovWindow.filteredClients.length > 0) {
                ovWindow.focusClient(ovWindow.filteredClients[ovWindow.selectedWindowIdx]);
            }
        }
        Keys.onEnterPressed: {
            if (ovWindow.filteredClients.length > 0) {
                ovWindow.focusClient(ovWindow.filteredClients[ovWindow.selectedWindowIdx]);
            }
        }
        Keys.onEscapePressed: ovWindow.closeOverview()

        Rectangle {
            anchors.fill: parent
            radius: 24
            color: Theme.bgBase
            border.width: 1
            border.color: Theme.borderActive

            MouseArea { anchors.fill: parent }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 20
                spacing: 16

                // =================================================================
                // ВЕРХНЯЯ ПАНЕЛЬ: ЗАГОЛОВОК + РАСШИРЕННЫЙ ПОИСК ОКОН + ЗАКРЫТЬ
                // =================================================================
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12

                    Rectangle {
                        Layout.preferredWidth: badgeRow.implicitWidth + 24
                        Layout.preferredHeight: 36
                        radius: 18
                        color: Theme.accentPrimary

                        Row {
                            id: badgeRow
                            anchors.centerIn: parent
                            spacing: 8

                            Text {
                                text: "󱂬 OVERVIEW"
                                font.family: Theme.fontMono
                                font.pixelSize: 11
                                font.bold: true
                                color: Theme.bgBase
                            }

                            Text {
                                text: ovWindow.filteredClients.length + " WIN"
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                font.bold: true
                                color: Theme.bgBase
                            }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 36
                        radius: 18
                        color: Theme.bgCard
                        border.width: 1
                        border.color: searchInput.activeFocus ? Theme.accentPrimary : Theme.borderDefault

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 16
                            anchors.rightMargin: 14
                            spacing: 10

                            Text {
                                text: "󰍉"
                                font.family: Theme.fontMono
                                font.pixelSize: 13
                                color: Theme.accentPrimary
                            }

                            TextInput {
                                id: searchInput
                                Layout.fillWidth: true
                                focus: true
                                text: ovWindow.searchQuery
                                font.family: Theme.fontMono
                                font.pixelSize: 12
                                color: Theme.textPrimary
                                clip: true
                                selectByMouse: true
                                onTextChanged: ovWindow.searchQuery = text

                                Text {
                                    anchors.fill: parent
                                    verticalAlignment: Text.AlignVCenter
                                    text: "Search windows by title, app class or workspace..."
                                    font.family: Theme.fontMono
                                    font.pixelSize: 12
                                    color: Theme.textSecondary
                                    visible: searchInput.text === ""
                                }

                                Keys.onEscapePressed: {
                                    if (ovWindow.searchQuery !== "") ovWindow.searchQuery = "";
                                    else ovWindow.closeOverview();
                                }
                                Keys.onReturnPressed: {
                                    if (ovWindow.filteredClients.length > 0) {
                                        ovWindow.focusClient(ovWindow.filteredClients[ovWindow.selectedWindowIdx]);
                                    }
                                }
                                Keys.onEnterPressed: {
                                    if (ovWindow.filteredClients.length > 0) {
                                        ovWindow.focusClient(ovWindow.filteredClients[ovWindow.selectedWindowIdx]);
                                    }
                                }
                                Keys.onDownPressed: {
                                    if (ovWindow.filteredClients.length > 0) {
                                        ovWindow.selectedWindowIdx = (ovWindow.selectedWindowIdx + 1) % ovWindow.filteredClients.length;
                                    }
                                }
                                Keys.onUpPressed: {
                                    if (ovWindow.filteredClients.length > 0) {
                                        ovWindow.selectedWindowIdx = (ovWindow.selectedWindowIdx - 1 + ovWindow.filteredClients.length) % ovWindow.filteredClients.length;
                                    }
                                }
                                Keys.onRightPressed: (event) => {
                                    if (searchInput.text === "" && ovWindow.filteredClients.length > 0) {
                                        ovWindow.selectedWindowIdx = (ovWindow.selectedWindowIdx + 1) % ovWindow.filteredClients.length;
                                        event.accepted = true;
                                    }
                                }
                                Keys.onLeftPressed: (event) => {
                                    if (searchInput.text === "" && ovWindow.filteredClients.length > 0) {
                                        ovWindow.selectedWindowIdx = (ovWindow.selectedWindowIdx - 1 + ovWindow.filteredClients.length) % ovWindow.filteredClients.length;
                                        event.accepted = true;
                                    }
                                }
                                Keys.onTabPressed: {
                                    if (ovWindow.filteredClients.length > 0) {
                                        ovWindow.selectedWindowIdx = (ovWindow.selectedWindowIdx + 1) % ovWindow.filteredClients.length;
                                    }
                                }
                                Keys.onPressed: (event) => {
                                    if (event.key >= Qt.Key_1 && event.key <= Qt.Key_9 && ((event.modifiers & Qt.AltModifier) || searchInput.text === "")) {
                                        ovWindow.switchWorkspace(event.key - Qt.Key_0);
                                        event.accepted = true;
                                    } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_W) {
                                        if (ovWindow.filteredClients.length > 0) {
                                            ovWindow.closeWindow(ovWindow.filteredClients[ovWindow.selectedWindowIdx].address);
                                        }
                                        event.accepted = true;
                                    }
                                }
                            }

                            Text {
                                visible: ovWindow.searchQuery !== ""
                                text: "✕"
                                font.family: Theme.fontMono
                                font.pixelSize: 11
                                color: Theme.textSecondary
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: ovWindow.searchQuery = ""
                                }
                            }
                        }
                    }

                    Rectangle {
                        Layout.preferredWidth: 36
                        Layout.preferredHeight: 36
                        radius: 18
                        color: closeMa.containsMouse ? "#33F43F5E" : Theme.bgCard
                        border.width: 1
                        border.color: closeMa.containsMouse ? "#F43F5E" : Theme.borderDefault

                        Text {
                            anchors.centerIn: parent
                            text: "✕"
                            font.family: Theme.fontMono
                            font.pixelSize: 12
                            font.bold: true
                            color: closeMa.containsMouse ? "#F43F5E" : Theme.textSecondary
                        }

                        MouseArea {
                            id: closeMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: ovWindow.closeOverview()
                        }
                    }
                }

                // =================================================================
                // ОСНОВНАЯ ОБЛАСТЬ: СЕТКА ВОРКСПЕЙСОВ (СЛЕВА) + СПИСОК ОКОН (СПРАВА)
                // =================================================================
                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 16

                    GridLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        columns: 3
                        rowSpacing: 12
                        columnSpacing: 12

                        Repeater {
                            model: 9

                            delegate: Rectangle {
                                id: wsCard
                                readonly property int wsId: index + 1
                                readonly property bool isActiveWs: wsId === ovWindow.activeWsId
                                readonly property bool isDropTarget: ovWindow.hoveredWsId === wsId && ovWindow.draggedAddress !== ""
                                readonly property string bgWallSource: ovWindow.wallForWorkspace(wsId)
                                readonly property var wsClients: ovWindow.filteredClients.filter(c => c.workspace && c.workspace.id === wsId)
                                readonly property bool dimmedBySearch: ovWindow.searchQuery.trim() !== "" && wsClients.length === 0
                                property bool hasDraggingChild: false

                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: 16
                                color: Theme.bgCard
                                border.width: isDropTarget ? 2 : (isActiveWs ? 2 : 1)
                                border.color: isDropTarget ? "#22C55E" : (isActiveWs ? Theme.accentPrimary : Theme.borderDefault)
                                opacity: dimmedBySearch ? 0.35 : 1.0
                                z: hasDraggingChild ? 100 : (isDropTarget ? 10 : 1)

                                Behavior on opacity { NumberAnimation { duration: 140 } }

                                // Скруглённая маска для фоновых обоев карточки
                                ShaderEffectSource {
                                    id: wallMaskSource
                                    hideSource: true
                                    live: true
                                    sourceItem: Rectangle {
                                        width: Math.max(1, wsCard.width - 2)
                                        height: Math.max(1, wsCard.height - 2)
                                        radius: 15
                                        color: "#FFFFFF"
                                    }
                                }

                                Image {
                                    id: wsBgImage
                                    anchors.fill: parent
                                    anchors.margins: 1
                                    source: wsCard.bgWallSource
                                    fillMode: Image.PreserveAspectCrop
                                    asynchronous: true
                                    cache: false
                                    sourceSize: Qt.size(520, 325)
                                    visible: false
                                }

                                MultiEffect {
                                    anchors.fill: wsBgImage
                                    source: wsBgImage
                                    maskEnabled: true
                                    maskSource: wallMaskSource
                                    maskThresholdMin: 0.5
                                    maskSpreadAtMin: 1.0
                                    opacity: wsBgImage.status === Image.Ready ? 0.62 : 0.0
                                }

                                Rectangle {
                                    anchors.fill: parent
                                    anchors.margins: 1
                                    radius: 15
                                    color: Qt.rgba(0.02, 0.03, 0.05, 0.28)
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: ovWindow.switchWorkspace(wsCard.wsId)
                                }

                                DropArea {
                                    anchors.fill: parent
                                    onEntered: ovWindow.hoveredWsId = wsCard.wsId
                                    onExited: if (ovWindow.hoveredWsId === wsCard.wsId) ovWindow.hoveredWsId = -1
                                    onDropped: (drop) => {
                                        if (ovWindow.draggedAddress !== "") {
                                            ovWindow.moveWindowToWorkspace(ovWindow.draggedAddress, wsCard.wsId);
                                        }
                                        ovWindow.draggedAddress = "";
                                        ovWindow.hoveredWsId = -1;
                                        drop.accept();
                                    }
                                }

                                RowLayout {
                                    id: wsCardHeader
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.top: parent.top
                                    anchors.margins: 10
                                    height: 22
                                    z: 5

                                    Rectangle {
                                        width: wsNumTxt.implicitWidth + 12
                                        height: 20
                                        radius: 6
                                        color: wsCard.isActiveWs ? Theme.accentPrimary : "#CC090D14"
                                        border.width: 1
                                        border.color: wsCard.isActiveWs ? Theme.accentPrimary : Theme.borderActive

                                        Text {
                                            id: wsNumTxt
                                            anchors.centerIn: parent
                                            text: "WS 0" + wsCard.wsId
                                            font.family: Theme.fontMono
                                            font.pixelSize: 9
                                            font.bold: true
                                            color: wsCard.isActiveWs ? Theme.bgBase : Theme.textPrimary
                                        }
                                    }

                                    Item { Layout.fillWidth: true }

                                    Rectangle {
                                        visible: wsCard.wsClients.length > 0
                                        width: wsCntTxt.implicitWidth + 10
                                        height: 18
                                        radius: 6
                                        color: "#CC090D14"

                                        Text {
                                            id: wsCntTxt
                                            anchors.centerIn: parent
                                            text: wsCard.wsClients.length + (wsCard.wsClients.length === 1 ? " app" : " apps")
                                            font.family: Theme.fontMono
                                            font.pixelSize: 8
                                            color: Theme.textSecondary
                                        }
                                    }
                                }

                                Item {
                                    id: stageCanvas
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.top: wsCardHeader.bottom
                                    anchors.bottom: parent.bottom
                                    anchors.margins: 10
                                    anchors.topMargin: 6
                                    z: wsCard.hasDraggingChild ? 20 : 2

                                    Text {
                                        anchors.centerIn: parent
                                        visible: wsCard.wsClients.length === 0 && wsBgImage.status !== Image.Ready
                                        text: "EMPTY"
                                        font.family: Theme.fontMono
                                        font.pixelSize: 10
                                        color: Qt.rgba(1, 1, 1, 0.28)
                                    }

                                    Repeater {
                                        model: wsCard.wsClients

                                        delegate: Item {
                                            id: winTile
                                            required property var modelData
                                            readonly property var mon: ovWindow.monitorsMap[modelData.monitor] || { x: 0, y: 0, w: 1920, h: 1080 }
                                            readonly property real relX: Math.max(0, Math.min(0.85, ((modelData.at ? modelData.at[0] : 0) - mon.x) / mon.w))
                                            readonly property real relY: Math.max(0, Math.min(0.85, ((modelData.at ? modelData.at[1] : 0) - mon.y) / mon.h))
                                            readonly property real relW: Math.max(0.18, Math.min(1.0 - relX, (modelData.size ? modelData.size[0] : 600) / mon.w))
                                            readonly property real relH: Math.max(0.22, Math.min(1.0 - relY, (modelData.size ? modelData.size[1] : 400) / mon.h))
                                            readonly property int homeX: Math.round(relX * stageCanvas.width) + 2
                                            readonly property int homeY: Math.round(relY * stageCanvas.height) + 2
                                            readonly property var waylandToplevel: ovWindow.findWaylandToplevel(modelData)
                                            readonly property bool isGlobalSelected: ovWindow.filteredClients.length > 0
                                                                                   && ovWindow.filteredClients[ovWindow.selectedWindowIdx]
                                                                                   && ovWindow.filteredClients[ovWindow.selectedWindowIdx].address === modelData.address

                                            x: homeX
                                            y: homeY
                                            width: Math.max(44, Math.round(relW * stageCanvas.width) - 4)
                                            height: Math.max(32, Math.round(relH * stageCanvas.height) - 4)
                                            z: winDragMa.drag.active ? 50 : (isGlobalSelected || winDragMa.containsMouse ? 10 : 2)

                                            Drag.active: winDragMa.drag.active
                                            Drag.hotSpot.x: width / 2
                                            Drag.hotSpot.y: height / 2

                                            Rectangle {
                                                id: tileFrame
                                                anchors.fill: parent
                                                radius: 8
                                                clip: true
                                                color: isGlobalSelected ? Qt.alpha(Theme.accentPrimary, 0.24) : "#E610131C"
                                                border.width: (isGlobalSelected || winDragMa.containsMouse) ? 1.5 : 1
                                                border.color: (isGlobalSelected || winDragMa.containsMouse) ? Theme.accentPrimary : ovWindow.appAccent(modelData.class)

                                                // Живой захват содержимого окна, растянутый ровно под выделенный блок
                                                ScreencopyView {
                                                    id: liveWindowCapture
                                                    anchors.fill: parent
                                                    anchors.margins: 1
                                                    anchors.topMargin: 20
                                                    captureSource: winTile.waylandToplevel
                                                    live: ovWindow.visible
                                                    paintCursor: false
                                                    constraintSize: Qt.size(Math.max(1, Math.round(width)), Math.max(1, Math.round(height)))
                                                    visible: hasContent
                                                }

                                                // Запасная карточка, если окно на неактивном столе ещё не отдало буфер
                                                ColumnLayout {
                                                    anchors.fill: parent
                                                    anchors.margins: 5
                                                    anchors.topMargin: 22
                                                    spacing: 2
                                                    visible: !liveWindowCapture.hasContent

                                                    Text {
                                                        Layout.fillWidth: true
                                                        Layout.fillHeight: true
                                                        text: modelData.title || ""
                                                        font.family: Theme.fontMono
                                                        font.pixelSize: 8
                                                        color: Theme.textSecondary
                                                        wrapMode: Text.Wrap
                                                        elide: Text.ElideRight
                                                        visible: winTile.height >= 44
                                                    }
                                                }

                                                // Верхняя шапка миниатюры окна
                                                Rectangle {
                                                    anchors.left: parent.left
                                                    anchors.right: parent.right
                                                    anchors.top: parent.top
                                                    anchors.margins: 1
                                                    height: 19
                                                    radius: 6
                                                    color: "#E60A0D14"

                                                    RowLayout {
                                                        anchors.fill: parent
                                                        anchors.leftMargin: 6
                                                        anchors.rightMargin: 22
                                                        spacing: 4

                                                        Text {
                                                            text: ovWindow.appGlyph(modelData.class)
                                                            font.family: Theme.fontMono
                                                            font.pixelSize: 10
                                                            color: ovWindow.appAccent(modelData.class)
                                                        }

                                                        Text {
                                                            Layout.fillWidth: true
                                                            text: modelData.title || modelData.class || "app"
                                                            font.family: Theme.fontMono
                                                            font.pixelSize: 8
                                                            font.bold: true
                                                            color: Theme.textPrimary
                                                            elide: Text.ElideRight
                                                        }
                                                    }
                                                }
                                            }

                                            // Перетаскивание и переход по клику ЛКМ (как в topIsland)
                                            MouseArea {
                                                id: winDragMa
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: drag.active ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                                                acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                                                drag.target: winTile
                                                drag.threshold: 12

                                                Connections {
                                                    target: winDragMa.drag
                                                    function onActiveChanged() {
                                                        wsCard.hasDraggingChild = winDragMa.drag.active;
                                                    }
                                                }

                                                onEntered: {
                                                    for (let i = 0; i < ovWindow.filteredClients.length; i++) {
                                                        if (ovWindow.filteredClients[i].address === modelData.address) {
                                                            ovWindow.selectedWindowIdx = i;
                                                            break;
                                                        }
                                                    }
                                                }
                                                onPressed: (mouse) => {
                                                    if (mouse.button === Qt.MiddleButton) {
                                                        ovWindow.closeWindow(modelData.address);
                                                        return;
                                                    }
                                                    ovWindow.draggedAddress = modelData.address;
                                                }
                                                onClicked: (mouse) => {
                                                    if (mouse.button === Qt.LeftButton) {
                                                        ovWindow.focusClient(modelData);
                                                    }
                                                }
                                                onReleased: {
                                                    if (winDragMa.drag.active) {
                                                        winTile.Drag.drop();
                                                        ovWindow.refreshHyprState();
                                                    }
                                                    wsCard.hasDraggingChild = false;
                                                    winTile.x = Qt.binding(() => winTile.homeX);
                                                    winTile.y = Qt.binding(() => winTile.homeY);
                                                    ovWindow.draggedAddress = "";
                                                    ovWindow.hoveredWsId = -1;
                                                }
                                            }

                                            // Кнопка закрытия / принудительного завершения в правом верхнем углу миниатюры
                                            Rectangle {
                                                id: tileCloseBtn
                                                anchors.top: parent.top
                                                anchors.right: parent.right
                                                anchors.margins: 2
                                                width: 17
                                                height: 17
                                                radius: 5
                                                z: 25
                                                color: tileCloseMa.containsMouse ? "#E11D48" : "#B3181C28"
                                                border.width: 1
                                                border.color: tileCloseMa.containsMouse ? "#FB7185" : "#44FFFFFF"

                                                Text {
                                                    anchors.centerIn: parent
                                                    text: "✕"
                                                    font.family: Theme.fontMono
                                                    font.pixelSize: 8
                                                    font.bold: true
                                                    color: tileCloseMa.containsMouse ? "#FFFFFF" : Theme.textPrimary
                                                }

                                                MouseArea {
                                                    id: tileCloseMa
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: (mouse) => {
                                                        if (mouse.button === Qt.RightButton || (mouse.modifiers & Qt.ShiftModifier)) {
                                                            ovWindow.forceKillWindow(modelData.pid, modelData.address);
                                                        } else {
                                                            ovWindow.closeWindow(modelData.address);
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // ПРАВАЯ ПАНЕЛЬ: БЫСТРЫЙ СПИСОК НАЙДЕННЫХ ОКОН
                    Rectangle {
                        Layout.preferredWidth: 300
                        Layout.fillHeight: true
                        radius: 16
                        color: Theme.bgCard
                        border.width: 1
                        border.color: Theme.borderDefault

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 12
                            spacing: 8

                            Text {
                                text: "ACTIVE WINDOWS (" + ovWindow.filteredClients.length + ")"
                                font.family: Theme.fontMono
                                font.pixelSize: 9
                                font.bold: true
                                color: Theme.textSecondary
                            }

                            ListView {
                                id: windowListView
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                clip: true
                                spacing: 6
                                model: ovWindow.filteredClients
                                currentIndex: ovWindow.selectedWindowIdx

                                delegate: Rectangle {
                                    id: winRow
                                    required property var modelData
                                    required property int index
                                    readonly property bool isSel: index === ovWindow.selectedWindowIdx

                                    width: windowListView.width
                                    height: 48
                                    radius: 10
                                    color: isSel ? Qt.alpha(Theme.accentPrimary, 0.16) : (rowMa.containsMouse ? Theme.bgElevated : Theme.bgBase)
                                    border.width: 1
                                    border.color: isSel ? Theme.accentPrimary : Theme.borderDefault

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 10
                                        anchors.rightMargin: 8
                                        spacing: 8

                                        Text {
                                            text: ovWindow.appGlyph(modelData.class)
                                            font.family: Theme.fontMono
                                            font.pixelSize: 14
                                            color: ovWindow.appAccent(modelData.class)
                                        }

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 1

                                            Text {
                                                Layout.fillWidth: true
                                                text: modelData.title || modelData.class || "Window"
                                                font.family: Theme.fontMono
                                                font.pixelSize: 10
                                                font.bold: isSel
                                                color: Theme.textPrimary
                                                elide: Text.ElideRight
                                            }

                                            Text {
                                                Layout.fillWidth: true
                                                text: (modelData.class || "") + " • WS 0" + (modelData.workspace ? modelData.workspace.id : 1)
                                                font.family: Theme.fontMono
                                                font.pixelSize: 9
                                                color: Theme.textSecondary
                                                elide: Text.ElideRight
                                            }
                                        }

                                        Rectangle {
                                            width: 20
                                            height: 20
                                            radius: 6
                                            color: closeWinMa.containsMouse ? "#33F43F5E" : "transparent"

                                            Text {
                                                anchors.centerIn: parent
                                                text: "✕"
                                                font.family: Theme.fontMono
                                                font.pixelSize: 9
                                                color: closeWinMa.containsMouse ? "#F43F5E" : Theme.textSecondary
                                            }

                                            MouseArea {
                                                id: closeWinMa
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: (mouse) => {
                                                    if (mouse.button === Qt.RightButton || (mouse.modifiers & Qt.ShiftModifier)) {
                                                        ovWindow.forceKillWindow(modelData.pid, modelData.address);
                                                    } else {
                                                        ovWindow.closeWindow(modelData.address);
                                                    }
                                                }
                                            }
                                        }
                                    }

                                    MouseArea {
                                        id: rowMa
                                        anchors.fill: parent
                                        anchors.rightMargin: 28
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onEntered: ovWindow.selectedWindowIdx = index
                                        onClicked: ovWindow.focusClient(modelData)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}