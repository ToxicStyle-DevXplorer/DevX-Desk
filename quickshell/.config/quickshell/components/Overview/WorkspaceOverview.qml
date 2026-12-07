import QtQuick
import QtQuick.Layouts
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
    property string thumbCacheDir: Quickshell.env("HOME") + "/.cache/devx-wall-thumbs"

    property string searchQuery: ""
    property int selectedWindowIdx: 0
    property string draggedAddress: ""
    property string draggedTitle: ""
    property int hoveredWsId: -1

    readonly property int activeWsId: Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : 1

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
            searchInput.forceActiveFocus();
        } else {
            draggedAddress = "";
            hoveredWsId = -1;
        }
    }

    function closeOverview() {
        SystemState.overviewOpen = false;
    }

    function refreshHyprState() {
        if (!hyprQueryProc.running) hyprQueryProc.running = true;
    }

    function focusWindow(addr) {
        if (!addr) return;
        Quickshell.execDetached(["hyprctl", "dispatch", "focuswindow", "address:" + addr]);
        closeOverview();
    }

    function closeWindow(addr) {
        if (!addr) return;
        Quickshell.execDetached(["hyprctl", "dispatch", "closewindow", "address:" + addr]);
        refreshDelayTimer.restart();
    }

    function switchWorkspace(wsId) {
        if (wsId < 1) return;
        Quickshell.execDetached(["hyprctl", "dispatch", "workspace", String(wsId)]);
        closeOverview();
    }

    function moveWindowToWorkspace(addr, wsId) {
        if (!addr || wsId < 1) return;
        Quickshell.execDetached(["hyprctl", "dispatch", "movetoworkspacesilent", String(wsId) + ",address:" + addr]);
        refreshDelayTimer.restart();
    }

    function wallForWorkspace(wsId) {
        let p = wsWallMap[String(wsId)] || defaultWall || "";
        if (!p) return "";
        return "file://" + p;
    }

    function appGlyph(cls) {
        let c = (cls || "").toLowerCase();
        if (c.indexOf("kitty") !== -1 || c.indexOf("alacritty") !== -1 || c.indexOf("foot") !== -1 || c.indexOf("wezterm") !== -1) return "󰆍";
        if (c.indexOf("firefox") !== -1 || c.indexOf("zen") !== -1 || c.indexOf("chrom") !== -1 || c.indexOf("brave") !== -1) return "󰈹";
        if (c.indexOf("code") !== -1 || c.indexOf("cursor") !== -1 || c.indexOf("nvim") !== -1) return "󰨞";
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
        if (c.indexOf("code") !== -1 || c.indexOf("cursor") !== -1) return "#60A5FA";
        if (c.indexOf("telegram") !== -1 || c.indexOf("discord") !== -1) return "#818CF8";
        if (c.indexOf("spotify") !== -1 || c.indexOf("mpv") !== -1) return "#F472B6";
        return Theme.accentPrimary;
    }

    Timer {
        id: refreshDelayTimer
        interval: 120
        onTriggered: ovWindow.refreshHyprState()
    }

    FileView {
        id: wsWallFile
        path: Quickshell.env("HOME") + "/.cache/devx-wall-ws.json"
        blockLoading: false
        onLoaded: {
            try {
                let parsed = JSON.parse(text().trim() || "{}");
                ovWindow.defaultWall = parsed.defaultWall || "";
                ovWindow.wsWallMap = parsed.workspaces || {};
            } catch (e) {}
        }
    }

    Process {
        id: hyprQueryProc
        command: ["sh", "-c", "printf '{\"clients\":'; hyprctl -j clients; printf ',\"workspaces\":'; hyprctl -j workspaces; printf ',\"monitors\":'; hyprctl -j monitors; printf '}'"]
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

    Rectangle {
        id: containerBox
        anchors.centerIn: parent
        width: Math.min(parent.width - 64, 1340)
        height: Math.min(parent.height - 84, 780)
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
            // ВЕРХНЯЯ ПАНЕЛЬ: ЗАГОЛОВОК + ЖИВОЙ ПОИСК ОКОН + ПОДСКАЗКИ
            // =================================================================
            RowLayout {
                Layout.fillWidth: true
                spacing: 12

                Rectangle {
                    Layout.preferredWidth: badgeRow.implicitWidth + 24
                    Layout.preferredHeight: 34
                    radius: 17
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

                // Поисковая строка по всем окнам и воркспейсам
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 34
                    radius: 17
                    color: Theme.bgCard
                    border.width: 1
                    border.color: searchInput.activeFocus ? Theme.accentPrimary : Theme.borderDefault

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 14
                        anchors.rightMargin: 12
                        spacing: 8

                        Text {
                            text: "󰍉"
                            font.family: Theme.fontMono
                            font.pixelSize: 12
                            color: Theme.accentPrimary
                        }

                        TextInput {
                            id: searchInput
                            Layout.fillWidth: true
                            text: ovWindow.searchQuery
                            font.family: Theme.fontMono
                            font.pixelSize: 11
                            color: Theme.textPrimary
                            clip: true
                            selectByMouse: true
                            onTextChanged: ovWindow.searchQuery = text

                            Text {
                                anchors.fill: parent
                                verticalAlignment: Text.AlignVCenter
                                text: "Search windows by title, app class or workspace (1-9)..."
                                font.family: Theme.fontMono
                                font.pixelSize: 11
                                color: Theme.textSecondary
                                visible: searchInput.text === ""
                            }

                            Keys.onEscapePressed: {
                                if (ovWindow.searchQuery !== "") ovWindow.searchQuery = "";
                                else ovWindow.closeOverview();
                            }
                            Keys.onReturnPressed: {
                                if (ovWindow.filteredClients.length > 0) {
                                    ovWindow.focusWindow(ovWindow.filteredClients[ovWindow.selectedWindowIdx].address);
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
                            Keys.onTabPressed: {
                                if (ovWindow.filteredClients.length > 0) {
                                    ovWindow.selectedWindowIdx = (ovWindow.selectedWindowIdx + 1) % ovWindow.filteredClients.length;
                                }
                            }
                            Keys.onPressed: (event) => {
                                if (searchInput.text === "" && event.key >= Qt.Key_1 && event.key <= Qt.Key_9) {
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
                    Layout.preferredWidth: hintTxt.implicitWidth + 20
                    Layout.preferredHeight: 34
                    radius: 17
                    color: Theme.bgCard
                    border.width: 1
                    border.color: Theme.borderDefault

                    Text {
                        id: hintTxt
                        anchors.centerIn: parent
                        text: "ENTER: FOCUS • DRAG: MOVE • 1-9: WS • ESC: CLOSE"
                        font.family: Theme.fontMono
                        font.pixelSize: 9
                        color: Theme.textSecondary
                    }
                }

                Rectangle {
                    Layout.preferredWidth: 34
                    Layout.preferredHeight: 34
                    radius: 17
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

                // СЕТКА 3x3 ВОРКСПЕЙСОВ HYPRLAND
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

                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: 16
                            color: Theme.bgCard
                            border.width: isDropTarget ? 2 : (isActiveWs ? 2 : 1)
                            border.color: isDropTarget ? "#22C55E" : (isActiveWs ? Theme.accentPrimary : Theme.borderDefault)
                            opacity: dimmedBySearch ? 0.35 : 1.0
                            clip: true

                            Behavior on opacity { NumberAnimation { duration: 140 } }

                            // Фоновые обои воркспейса из wsWallpaperMap
                            Image {
                                anchors.fill: parent
                                anchors.margins: 1.5
                                source: wsCard.bgWallSource
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                cache: true
                                sourceSize: Qt.size(480, 300)
                                opacity: status === Image.Ready ? 0.36 : 0.0
                            }

                            Rectangle {
                                anchors.fill: parent
                                color: Qt.rgba(0.02, 0.03, 0.05, 0.45)
                            }

                            // Клик по пустому месту карточки переключает воркспейс
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: ovWindow.switchWorkspace(wsCard.wsId)
                            }

                            // Зона приёма перетаскиваемых окон (DropArea)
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

                            // Шапка карточки воркспейса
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

                            // Холст миниатюр окон внутри воркспейса с реальными координатами Hyprland
                            Item {
                                id: stageCanvas
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: wsCardHeader.bottom
                                anchors.bottom: parent.bottom
                                anchors.margins: 10
                                anchors.topMargin: 6

                                Text {
                                    anchors.centerIn: parent
                                    visible: wsCard.wsClients.length === 0
                                    text: "EMPTY"
                                    font.family: Theme.fontMono
                                    font.pixelSize: 10
                                    color: Qt.rgba(1, 1, 1, 0.22)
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
                                        readonly property bool isGlobalSelected: ovWindow.filteredClients.length > 0
                                                                               && ovWindow.filteredClients[ovWindow.selectedWindowIdx]
                                                                               && ovWindow.filteredClients[ovWindow.selectedWindowIdx].address === modelData.address

                                        x: Math.round(relX * stageCanvas.width) + 2
                                        y: Math.round(relY * stageCanvas.height) + 2
                                        width: Math.max(36, Math.round(relW * stageCanvas.width) - 4)
                                        height: Math.max(28, Math.round(relH * stageCanvas.height) - 4)
                                        z: winDragMa.drag.active ? 50 : (isGlobalSelected ? 10 : 2)

                                        Drag.active: winDragMa.drag.active
                                        Drag.hotSpot.x: width / 2
                                        Drag.hotSpot.y: height / 2

                                        Rectangle {
                                            anchors.fill: parent
                                            radius: 8
                                            color: isGlobalSelected ? Qt.alpha(Theme.accentPrimary, 0.24) : "#E610131C"
                                            border.width: isGlobalSelected ? 1.5 : 1
                                            border.color: isGlobalSelected ? Theme.accentPrimary : ovWindow.appAccent(modelData.class)

                                            ColumnLayout {
                                                anchors.fill: parent
                                                anchors.margins: 5
                                                spacing: 2

                                                RowLayout {
                                                    Layout.fillWidth: true
                                                    spacing: 4

                                                    Text {
                                                        text: ovWindow.appGlyph(modelData.class)
                                                        font.family: Theme.fontMono
                                                        font.pixelSize: 11
                                                        color: ovWindow.appAccent(modelData.class)
                                                    }

                                                    Text {
                                                        Layout.fillWidth: true
                                                        text: modelData.class || "app"
                                                        font.family: Theme.fontMono
                                                        font.pixelSize: 8
                                                        font.bold: true
                                                        color: Theme.textPrimary
                                                        elide: Text.ElideRight
                                                    }
                                                }

                                                Text {
                                                    Layout.fillWidth: true
                                                    Layout.fillHeight: true
                                                    text: modelData.title || ""
                                                    font.family: Theme.fontMono
                                                    font.pixelSize: 8
                                                    color: Theme.textSecondary
                                                    wrapMode: Text.Wrap
                                                    elide: Text.ElideRight
                                                    visible: winTile.height >= 42
                                                }
                                            }
                                        }

                                        MouseArea {
                                            id: winDragMa
                                            anchors.fill: parent
                                            cursorShape: drag.active ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                                            acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                                            drag.target: winTile
                                            drag.threshold: 6

                                            onPressed: (mouse) => {
                                                if (mouse.button === Qt.MiddleButton) {
                                                    ovWindow.closeWindow(modelData.address);
                                                    return;
                                                }
                                                ovWindow.draggedAddress = modelData.address;
                                                ovWindow.draggedTitle = modelData.title || modelData.class || "";
                                            }
                                            onReleased: {
                                                winTile.Drag.drop();
                                                ovWindow.draggedAddress = "";
                                                ovWindow.hoveredWsId = -1;
                                                ovWindow.refreshHyprState();
                                            }
                                            onClicked: (mouse) => {
                                                if (mouse.button === Qt.LeftButton) {
                                                    ovWindow.focusWindow(modelData.address);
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
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: ovWindow.closeWindow(modelData.address)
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
                                    onClicked: ovWindow.focusWindow(modelData.address)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
