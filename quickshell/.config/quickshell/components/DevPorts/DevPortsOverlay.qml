pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import "../../theme"
import "../Shared"

PanelWindow {
    id: root

    // IPC: quickshell ipc call devports toggle | open | close
    property bool overlayVisible: false
    property int currentTab: 0      // 0 = Ports, 1 = Docker, 2 = Systemd
    property bool devOnly: false
    property bool includeUdp: false
    property string searchQuery: ""

    readonly property string helperPath: decodeURIComponent(
        Qt.resolvedUrl("../../scripts/devports_helper.py").toString().replace(/^file:\/\//, "")
    )

    readonly property bool isDark: Theme.uiIsDark
    readonly property color cBg: Theme.uiBg
    readonly property color cCard: Theme.uiCard
    readonly property color cElevated: Theme.uiElevated
    readonly property color cText: Theme.uiText
    readonly property color cTextDim: Theme.uiTextDim
    readonly property color cAccent: Theme.uiAccent
    readonly property color cOnAccent: Theme.uiOnAccent
    readonly property color cBorder: Theme.uiBorder
    readonly property color cDanger: Theme.uiDanger
    readonly property color cSuccess: Theme.uiSuccess
    readonly property color cWarning: Theme.uiWarning
    readonly property color cInfo: Theme.uiInfo
    readonly property string fDisplay: Theme.uiFontDisplay
    readonly property string fMono: Theme.uiFontMono
    function r(n) { return Theme.uiRad(n); }
    function fs(n) { return Math.max(9, Math.round(n * Theme.uiFontScale)); }

    property var ports: []
    property var dockerInfo: ({ available: false, error: "", containers: [] })
    property var systemdUser: []
    property var systemdSys: []
    property string confirmStopKey: ""
    property string logsTitle: ""
    property string logsText: ""
    property string statusText: ""
    property string errorText: ""

    readonly property var filteredPorts: {
        const q = searchQuery.trim().toLowerCase();
        return ports.filter(p => {
            if (devOnly && !p.isDev) return false;
            if (q === "") return true;
            return String(p.port).indexOf(q) >= 0 || String(p.process).toLowerCase().indexOf(q) >= 0;
        });
    }

    visible: overlayVisible
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }

    WlrLayershell.namespace: "devx-devports"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: overlayVisible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.exclusionMode: ExclusionMode.Ignore

    function open() {
        overlayVisible = true;
        confirmStopKey = "";
        errorText = "";
        refresh();
        if (Theme.uiIsManga) mangaChrome.triggerImpact();
    }

    function close() {
        overlayVisible = false;
        confirmStopKey = "";
    }

    function toggle() {
        if (overlayVisible) close();
        else open();
    }

    function copyText(txt, label) {
        const p = procFactory.createObject(root, {
            command: ["python3", "-c", "import sys,subprocess; subprocess.run(['wl-copy'], input=sys.stdin.readline().rstrip('\\n').encode(), check=False)"],
            stdinEnabled: true
        });
        p.done.connect(() => { statusText = "Copied " + label; p.destroy(); });
        p.started.connect(() => { p.write(txt + "\n"); });
        p.running = true;
    }

    function refresh() {
        if (!scanProc.running) {
            scanProc.command = ["python3", root.helperPath, "scan", root.includeUdp ? "1" : "0"];
            scanProc.running = true;
        }
    }

    function loadLogs(kind, id, title) {
        logsTitle = title;
        logsText = "Loading logs…";
        const p = procFactory.createObject(root, {
            command: ["python3", root.helperPath, "logs", kind, String(id)]
        });
        p.done.connect(out => {
            try {
                const res = JSON.parse((out || "").trim() || "{}");
                root.logsText = res.logs || "No logs";
            } catch (e) { root.logsText = "Log parse error"; }
            p.destroy();
        });
        p.running = true;
    }

    function requestStop(kind, id, key) {
        if (confirmStopKey !== key) {
            confirmStopKey = key;
            return;
        }
        confirmStopKey = "";
        const p = procFactory.createObject(root, {
            command: ["python3", root.helperPath, "stop", kind, String(id)]
        });
        p.done.connect(out => {
            try {
                const res = JSON.parse((out || "").trim() || "{}");
                if (res.ok) root.statusText = res.message || "Stopped";
                else root.errorText = res.error || "Stop failed";
            } catch (e) {}
            root.refresh();
            p.destroy();
        });
        p.running = true;
    }

    Process {
        id: scanProc
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const d = JSON.parse((text || "").trim() || "{}");
                    if (Array.isArray(d.ports)) root.ports = d.ports;
                    if (d.docker) root.dockerInfo = d.docker;
                    if (d.systemd) {
                        root.systemdUser = Array.isArray(d.systemd.user) ? d.systemd.user : [];
                        root.systemdSys = Array.isArray(d.systemd.system) ? d.systemd.system : [];
                    }
                } catch (e) {}
            }
        }
    }

    Component {
        id: procFactory
        Process {
            id: p
            property string buf: ""
            signal done(string output)
            stdout: SplitParser {
                splitMarker: ""
                onRead: chunk => { p.buf += chunk; }
            }
            onExited: p.done(p.buf)
        }
    }

    Timer {
        interval: 5000
        repeat: true
        running: root.overlayVisible
        onTriggered: root.refresh()
    }

    Item {
        anchors.fill: parent
        focus: root.overlayVisible

        Keys.onEscapePressed: {
            if (root.logsTitle !== "") root.logsTitle = "";
            else if (root.confirmStopKey !== "") root.confirmStopKey = "";
            else root.close();
        }
        Keys.onPressed: (event) => {
            if (searchField.activeFocus) return;
            if (event.key === Qt.Key_1) { root.currentTab = 0; event.accepted = true; }
            else if (event.key === Qt.Key_2) { root.currentTab = 1; event.accepted = true; }
            else if (event.key === Qt.Key_3) { root.currentTab = 2; event.accepted = true; }
            else if (event.key === Qt.Key_R) { root.refresh(); event.accepted = true; }
        }

        Rectangle {
            anchors.fill: parent
            color: Qt.alpha("#000000", root.isDark ? 0.48 : 0.24)
            MouseArea { anchors.fill: parent; onClicked: root.close() }
        }

        Rectangle {
            width: Math.min(820, parent.width - 36)
            height: Math.min(720, parent.height - 44)
            anchors.centerIn: parent
            radius: root.r(22)
            color: Qt.alpha(root.cBg, Theme.uiSolid ? 1.0 : Math.max(0.86, Theme.uiAlpha))
            border.width: 1
            border.color: root.cBorder
            clip: true

            MouseArea { anchors.fill: parent }

            MangaEditChrome_UI {
                id: mangaChrome
                visible: root.overlayVisible && Theme.uiIsManga
                fxEnabled: root.overlayVisible && Theme.uiFxEnabled
                accent: root.cAccent
                radius: parent.radius
                isDark: root.isDark
                perfMode: Theme.uiPerfMode
                tagText: "DEVX // DEV PORTS"
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 16
                spacing: 10
                z: 2

                // Header
                RowLayout {
                    Layout.fillWidth: true; spacing: 10
                    WindowControls_UI { onCloseRequested: root.close(); onMinimizeRequested: root.close(); onMaximizeToggled: {} }
                    Column {
                        spacing: 1
                        Text { text: "DevPorts"; font.family: root.fDisplay; font.pixelSize: root.fs(16); font.bold: true; color: root.cText }
                        Text { text: root.ports.length + " PORTS · " + root.systemdUser.length + " USER UNITS"; font.family: root.fMono; font.pixelSize: 10; color: root.cTextDim }
                    }
                    Item { Layout.fillWidth: true }
                    Rectangle {
                        height: 28; width: 32; radius: root.r(8); color: root.cElevated; border.width: 1; border.color: root.cBorder
                        Text { anchors.centerIn: parent; text: "󰑐"; font.family: root.fMono; font.pixelSize: 12; color: root.cText }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.refresh() }
                    }
                }

                // Tabs
                RowLayout {
                    Layout.fillWidth: true; spacing: 6
                    Repeater {
                        model: [
                            { idx: 0, label: "Ports (" + root.filteredPorts.length + ")" },
                            { idx: 1, label: "Docker (" + (root.dockerInfo.containers ? root.dockerInfo.containers.length : 0) + ")" },
                            { idx: 2, label: "Systemd" }
                        ]
                        delegate: Rectangle {
                            required property var modelData
                            readonly property bool sel: root.currentTab === modelData.idx
                            Layout.fillWidth: true; Layout.preferredHeight: 32; radius: root.r(10)
                            color: sel ? root.cAccent : root.cCard; border.width: 1; border.color: sel ? root.cAccent : root.cBorder
                            Text { anchors.centerIn: parent; text: modelData.label; font.family: root.fMono; font.pixelSize: root.fs(10); font.bold: sel; color: sel ? root.cOnAccent : root.cTextDim }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.currentTab = modelData.idx }
                        }
                    }
                }

                // Filter bar on Ports tab
                RowLayout {
                    visible: root.currentTab === 0
                    Layout.fillWidth: true; spacing: 6
                    TextField {
                        id: searchField
                        Layout.fillWidth: true; implicitHeight: 28
                        placeholderText: "Filter by port or process…"
                        text: root.searchQuery
                        onTextChanged: root.searchQuery = text
                        font.family: root.fMono; font.pixelSize: 11; color: root.cText; placeholderTextColor: root.cTextDim
                        background: Rectangle { radius: root.r(8); color: root.cCard; border.width: 1; border.color: searchField.activeFocus ? root.cAccent : root.cBorder }
                    }
                    Rectangle {
                        height: 28; width: 72; radius: root.r(8)
                        color: root.devOnly ? root.cAccent : root.cCard; border.width: 1; border.color: root.devOnly ? root.cAccent : root.cBorder
                        Text { anchors.centerIn: parent; text: "DEV ONLY"; font.family: root.fMono; font.pixelSize: 9; font.bold: true; color: root.devOnly ? root.cOnAccent : root.cTextDim }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.devOnly = !root.devOnly }
                    }
                    Rectangle {
                        height: 28; width: 54; radius: root.r(8)
                        color: root.includeUdp ? root.cInfo : root.cCard; border.width: 1; border.color: root.includeUdp ? root.cInfo : root.cBorder
                        Text { anchors.centerIn: parent; text: "+UDP"; font.family: root.fMono; font.pixelSize: 9; font.bold: true; color: root.includeUdp ? "#111216" : root.cTextDim }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { root.includeUdp = !root.includeUdp; root.refresh(); } }
                    }
                }

                // Body
                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    // TAB 0: Ports
                    ListView {
                        visible: root.currentTab === 0
                        anchors.fill: parent; clip: true; spacing: 6
                        model: root.filteredPorts
                        boundsBehavior: Flickable.StopAtBounds

                        delegate: Rectangle {
                            id: pRow
                            required property var modelData
                            readonly property string stopKey: "pid:" + modelData.pid + ":" + modelData.port
                            width: parent ? parent.width : 0
                            height: 48; radius: root.r(10)
                            color: modelData.isDev ? Qt.alpha(root.cAccent, root.isDark ? 0.14 : 0.10) : root.cCard
                            border.width: 1; border.color: modelData.isDev ? root.cAccent : root.cBorder

                            RowLayout {
                                anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 10; spacing: 8
                                Rectangle {
                                    height: 22; width: 56; radius: root.r(6)
                                    color: pRow.modelData.isDev ? root.cAccent : root.cElevated
                                    Text {
                                        anchors.centerIn: parent; text: ":" + pRow.modelData.port
                                        font.family: root.fMono; font.pixelSize: 10; font.bold: true
                                        color: pRow.modelData.isDev ? root.cOnAccent : root.cText
                                    }
                                }
                                ColumnLayout {
                                    Layout.fillWidth: true; spacing: 1
                                    Text { text: pRow.modelData.process + (pRow.modelData.pid > 0 ? "  (PID " + pRow.modelData.pid + ")" : ""); font.family: root.fDisplay; font.pixelSize: root.fs(12); font.bold: true; color: root.cText; elide: Text.ElideRight }
                                    Text { text: pRow.modelData.proto + " · " + pRow.modelData.addr + ":" + pRow.modelData.port; font.family: root.fMono; font.pixelSize: 9; color: root.cTextDim }
                                }
                                Rectangle {
                                    height: 24; width: 46; radius: root.r(6); color: root.cElevated; border.width: 1; border.color: root.cBorder
                                    Text { anchors.centerIn: parent; text: "COPY"; font.family: root.fMono; font.pixelSize: 9; color: root.cText }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.copyText(pRow.modelData.url, pRow.modelData.url) }
                                }
                                Rectangle {
                                    height: 24; width: 46; radius: root.r(6); color: root.cElevated; border.width: 1; border.color: root.cBorder
                                    Text { anchors.centerIn: parent; text: "OPEN"; font.family: root.fMono; font.pixelSize: 9; color: root.cInfo }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Quickshell.execDetached(["xdg-open", pRow.modelData.url]) }
                                }
                                Rectangle {
                                    visible: pRow.modelData.pid > 0
                                    height: 24; width: 46; radius: root.r(6); color: root.cElevated; border.width: 1; border.color: root.cBorder
                                    Text { anchors.centerIn: parent; text: "LOGS"; font.family: root.fMono; font.pixelSize: 9; color: root.cText }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.loadLogs("pid", pRow.modelData.pid, pRow.modelData.process + " (PID " + pRow.modelData.pid + ")") }
                                }
                                Rectangle {
                                    id: pStopBtn
                                    visible: pRow.modelData.pid > 0
                                    readonly property bool armed: root.confirmStopKey === pRow.stopKey
                                    height: 24; width: armed ? 64 : 46; radius: root.r(6)
                                    color: armed ? root.cDanger : "transparent"; border.width: 1; border.color: armed ? root.cDanger : root.cBorder
                                    Text { anchors.centerIn: parent; text: pStopBtn.armed ? "KILL?" : "STOP"; font.family: root.fMono; font.pixelSize: 9; font.bold: pStopBtn.armed; color: pStopBtn.armed ? "#FFFFFF" : root.cDanger }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.requestStop("pid", pRow.modelData.pid, pRow.stopKey) }
                                }
                            }
                        }
                    }

                    // TAB 1: Docker
                    Flickable {
                        visible: root.currentTab === 1
                        anchors.fill: parent; clip: true
                        contentHeight: dkCol.implicitHeight
                        boundsBehavior: Flickable.StopAtBounds
                        ColumnLayout {
                            id: dkCol; width: parent.width; spacing: 8
                            Rectangle {
                                visible: !root.dockerInfo.available
                                Layout.fillWidth: true; Layout.preferredHeight: 68; radius: root.r(12)
                                color: root.cCard; border.width: 1; border.color: root.cBorder
                                Column {
                                    anchors.centerIn: parent; spacing: 4
                                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: "Docker unavailable"; font.family: root.fDisplay; font.pixelSize: 13; font.bold: true; color: root.cText }
                                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.dockerInfo.error || "sudo pacman -S docker"; font.family: root.fMono; font.pixelSize: 10; color: root.cTextDim }
                                }
                            }
                            Repeater {
                                model: root.dockerInfo.containers || []
                                delegate: Rectangle {
                                    id: dkRow
                                    required property var modelData
                                    readonly property bool running: modelData.state === "running"
                                    readonly property string stopKey: "docker:" + modelData.id
                                    Layout.fillWidth: true; Layout.preferredHeight: 54; radius: root.r(10)
                                    color: running ? Qt.alpha(root.cSuccess, 0.12) : root.cCard; border.width: 1; border.color: running ? root.cSuccess : root.cBorder
                                    RowLayout {
                                        anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 10; spacing: 8
                                        ColumnLayout {
                                            Layout.fillWidth: true; spacing: 2
                                            Text { text: dkRow.modelData.name + "  (" + dkRow.modelData.image + ")"; font.family: root.fDisplay; font.pixelSize: 12; font.bold: true; color: root.cText; elide: Text.ElideRight }
                                            Text { text: dkRow.modelData.status + (dkRow.modelData.ports ? " · " + dkRow.modelData.ports : ""); font.family: root.fMono; font.pixelSize: 9; color: root.cTextDim; elide: Text.ElideRight }
                                        }
                                        Rectangle {
                                            height: 24; width: 46; radius: root.r(6); color: root.cElevated; border.width: 1; border.color: root.cBorder
                                            Text { anchors.centerIn: parent; text: "LOGS"; font.family: root.fMono; font.pixelSize: 9; color: root.cText }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.loadLogs("docker", dkRow.modelData.id, dkRow.modelData.name) }
                                        }
                                        Rectangle {
                                            id: dkStopBtn
                                            visible: dkRow.running
                                            readonly property bool armed: root.confirmStopKey === dkRow.stopKey
                                            height: 24; width: armed ? 60 : 46; radius: root.r(6); color: armed ? root.cDanger : "transparent"; border.width: 1; border.color: armed ? root.cDanger : root.cBorder
                                            Text { anchors.centerIn: parent; text: dkStopBtn.armed ? "STOP?" : "STOP"; font.family: root.fMono; font.pixelSize: 9; color: dkStopBtn.armed ? "#FFFFFF" : root.cDanger }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.requestStop("docker", dkRow.modelData.id, dkRow.stopKey) }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // TAB 2: Systemd units
                    Flickable {
                        visible: root.currentTab === 2
                        anchors.fill: parent; clip: true
                        contentHeight: sdCol.implicitHeight
                        boundsBehavior: Flickable.StopAtBounds
                        ColumnLayout {
                            id: sdCol; width: parent.width; spacing: 6
                            Text { text: "SYSTEM DEV SERVICES"; font.family: root.fMono; font.pixelSize: 10; font.bold: true; color: root.cAccent }
                            Repeater {
                                model: root.systemdSys
                                delegate: Rectangle {
                                    id: suRow
                                    required property var modelData
                                    readonly property bool act: modelData.active === "active"
                                    Layout.fillWidth: true; Layout.preferredHeight: 40; radius: root.r(8)
                                    color: root.cCard; border.width: 1; border.color: act ? root.cSuccess : root.cBorder
                                    RowLayout {
                                        anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 8; spacing: 8
                                        Text { text: suRow.modelData.unit; font.family: root.fMono; font.pixelSize: 10; font.bold: suRow.act; color: root.cText; Layout.fillWidth: true; elide: Text.ElideRight }
                                        Text { text: suRow.modelData.active; font.family: root.fMono; font.pixelSize: 9; color: suRow.act ? root.cSuccess : root.cTextDim }
                                        Rectangle {
                                            height: 22; width: 42; radius: root.r(6); color: root.cElevated
                                            Text { anchors.centerIn: parent; text: "LOGS"; font.family: root.fMono; font.pixelSize: 9; color: root.cText }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.loadLogs("sys_unit", suRow.modelData.unit, suRow.modelData.unit) }
                                        }
                                    }
                                }
                            }
                            Text { Layout.topMargin: 6; text: "USER SERVICES"; font.family: root.fMono; font.pixelSize: 10; font.bold: true; color: root.cAccent }
                            Repeater {
                                model: root.systemdUser
                                delegate: Rectangle {
                                    id: uuRow
                                    required property var modelData
                                    readonly property bool act: modelData.active === "active"
                                    readonly property string stopKey: "user:" + modelData.unit
                                    Layout.fillWidth: true; Layout.preferredHeight: 40; radius: root.r(8)
                                    color: root.cCard; border.width: 1; border.color: act ? root.cInfo : root.cBorder
                                    RowLayout {
                                        anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 8; spacing: 8
                                        Text { text: uuRow.modelData.unit; font.family: root.fMono; font.pixelSize: 10; font.bold: uuRow.act; color: root.cText; Layout.fillWidth: true; elide: Text.ElideRight }
                                        Text { text: uuRow.modelData.active; font.family: root.fMono; font.pixelSize: 9; color: uuRow.act ? root.cInfo : root.cTextDim }
                                        Rectangle {
                                            height: 22; width: 42; radius: root.r(6); color: root.cElevated
                                            Text { anchors.centerIn: parent; text: "LOGS"; font.family: root.fMono; font.pixelSize: 9; color: root.cText }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.loadLogs("user_unit", uuRow.modelData.unit, uuRow.modelData.unit) }
                                        }
                                        Rectangle {
                                            id: uuStopBtn
                                            visible: uuRow.act
                                            readonly property bool armed: root.confirmStopKey === uuRow.stopKey
                                            height: 22; width: armed ? 52 : 42; radius: root.r(6); color: armed ? root.cDanger : "transparent"; border.width: 1; border.color: armed ? root.cDanger : root.cBorder
                                            Text { anchors.centerIn: parent; text: uuStopBtn.armed ? "STOP?" : "STOP"; font.family: root.fMono; font.pixelSize: 9; color: uuStopBtn.armed ? "#FFFFFF" : root.cDanger }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.requestStop("user_unit", uuRow.modelData.unit, uuRow.stopKey) }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // Inline collapsible logs viewer
                Rectangle {
                    visible: root.logsTitle !== ""
                    Layout.fillWidth: true
                    Layout.preferredHeight: 160
                    radius: root.r(10)
                    color: root.cElevated
                    border.width: 1
                    border.color: root.cAccent

                    ColumnLayout {
                        anchors.fill: parent; anchors.margins: 8; spacing: 4
                        RowLayout {
                            Layout.fillWidth: true
                            Text { Layout.fillWidth: true; text: "LOGS // " + root.logsTitle; font.family: root.fMono; font.pixelSize: 10; font.bold: true; color: root.cAccent; elide: Text.ElideRight }
                            Text {
                                text: "COPY"; font.family: root.fMono; font.pixelSize: 9; color: root.cTextDim
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.copyText(root.logsText, "logs") }
                            }
                            Text {
                                text: "  ×"; font.family: root.fMono; font.pixelSize: 12; color: root.cTextDim
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.logsTitle = "" }
                            }
                        }
                        Flickable {
                            Layout.fillWidth: true; Layout.fillHeight: true; clip: true
                            contentWidth: width; contentHeight: logOut.implicitHeight
                            Text {
                                id: logOut; width: parent.width; wrapMode: Text.WrapAnywhere
                                text: root.logsText; font.family: root.fMono; font.pixelSize: 9; color: root.cText
                            }
                        }
                    }
                }

                Text {
                    visible: root.errorText !== "" || root.statusText !== ""
                    Layout.fillWidth: true; elide: Text.ElideRight
                    text: root.errorText !== "" ? root.errorText : root.statusText
                    font.family: root.fMono; font.pixelSize: 10
                    color: root.errorText !== "" ? root.cDanger : root.cTextDim
                }
            }
        }
    }
}
