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
        Qt.resolvedUrl("../../scripts/devports_helper").toString().replace(/^file:\/\//, "")
    )

    property var sty: Theme.resolveStyle("dev-ports")
    Connections {
        target: Theme
        function onComponentOverrideChanged(id: string): void {
            if (id === "" || id === "dev-ports") root.sty = Theme.resolveStyle("dev-ports");
        }
    }
    readonly property bool isDark: sty.isDark
    readonly property color cBg: sty.bg
    readonly property color cCard: sty.card
    readonly property color cElevated: sty.elevated
    readonly property color cText: sty.text
    readonly property color cTextDim: sty.textDim
    readonly property color cAccent: sty.accent
    readonly property color cOnAccent: sty.onAccent
    readonly property color cBorder: sty.border
    readonly property color cDanger: sty.danger
    readonly property color cSuccess: sty.success
    readonly property color cInfo: sty.info
    readonly property string fDisplay: sty.fontDisplay
    readonly property string fMono: sty.fontMono

    // Cached alpha colors (0 per-delegate Qt.alpha calls)
    readonly property color cBackdrop: Qt.alpha("#000000", isDark ? 0.48 : 0.24)
    readonly property color cPanelBg: Qt.alpha(cBg, sty.solid ? 1.0 : Math.max(0.86, sty.alpha))
    readonly property color cDevRowBg: Qt.alpha(cAccent, isDark ? 0.14 : 0.10)
    readonly property color cRunningBg: Qt.alpha(cSuccess, 0.12)

    // Cached radii & font sizes
    readonly property int rad6: r(6)
    readonly property int rad8: r(8)
    readonly property int rad10: r(10)
    readonly property int rad12: r(12)
    readonly property int rad22: r(22)
    readonly property int fs10: fs(10)
    readonly property int fs12: fs(12)
    readonly property int fs16: fs(16)

    readonly property var emptyList: []
    readonly property var tabMeta: [
        { idx: 0, title: "Ports" },
        { idx: 1, title: "Docker" },
        { idx: 2, title: "Systemd" }
    ]

    function r(n: real): int { return sty.rad(n); }
    function fs(n: real): int { return sty.fs(n); }
    function dur(ms: int): int { return sty.dur(ms); }

    property var ports: []
    property var dockerInfo: ({ available: false, error: "", containers: [] })
    property var systemdUser: []
    property var systemdSys: []
    property string confirmStopKey: ""
    property string logsTitle: ""
    property string logsText: ""
    property string statusText: ""
    property string errorText: ""
    property string _lastPortsJson: ""
    property string _lastDockerJson: ""
    property string _lastSysUserJson: ""
    property string _lastSysSysJson: ""
    property bool _lastScanUdp: false

    readonly property bool scanning: scanProc.running
    readonly property bool logsLoading: logsProc.running

    signal logsUpdated()
    signal mangaImpactRequested()

    readonly property var filteredPorts: {
        const q = searchQuery.trim().toLowerCase();
        if (!devOnly && q === "") return ports;
        const out = [];
        for (let i = 0; i < ports.length; i++) {
            const p = ports[i];
            if (devOnly && !p.isDev) continue;
            if (q !== "" && p._searchKey.indexOf(q) === -1) continue;
            out.push(p);
        }
        return out;
    }

    visible: overlayVisible
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }

    WlrLayershell.namespace: "devx-devports"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: overlayVisible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.exclusionMode: ExclusionMode.Ignore

    onCurrentTabChanged: {
        if (currentTab !== 0 && searchField.activeFocus) {
            searchField.focus = false;
            keyCatcher.forceActiveFocus();
        }
    }

    Timer {
        id: confirmResetTimer
        interval: 3500
        repeat: false
        onTriggered: root.confirmStopKey = ""
    }

    Timer {
        id: statusClearTimer
        interval: 3000
        repeat: false
        onTriggered: root.statusText = ""
    }

    Timer {
        id: pollTimer
        interval: 5000
        repeat: true
        running: root.overlayVisible
        onTriggered: root.refresh(false)
    }

    function setTransientStatus(msg: string): void {
        statusText = msg;
        if (msg !== "") statusClearTimer.restart();
        else statusClearTimer.stop();
    }

    function open(): void {
        if (overlayVisible) return;
        overlayVisible = true;
        confirmStopKey = "";
        errorText = "";
        refresh(true);
        if (Theme.uiIsManga) mangaImpactRequested();
        Qt.callLater(() => {
            if (root.overlayVisible) keyCatcher.forceActiveFocus();
        });
    }

    function close(): void {
        overlayVisible = false;
        confirmStopKey = "";
        confirmResetTimer.stop();
        statusClearTimer.stop();
        scanProc.running = false;
        logsProc.running = false;
    }

    function toggle(): void {
        if (overlayVisible) close();
        else open();
    }

    // Copies full single- or multi-line text directly via wl-copy (0 Python overhead)
    function copyText(txt: string, label: string): void {
        if (!txt || txt === "") return;
        Quickshell.execDetached(["wl-copy", "--", txt]);
        setTransientStatus("Copied " + label);
    }

    function refresh(force: bool): void {
        const wantUdp = includeUdp;
        if (scanProc.running) {
            if (!force && wantUdp === _lastScanUdp) return;
            scanProc.running = false;
        }
        _lastScanUdp = wantUdp;
        errorText = "";
        scanProc.command = [root.helperPath, "scan", wantUdp ? "1" : "0"];
        scanProc.running = true;
    }

    function loadLogs(kind: string, id: var, title: string): void {
        errorText = "";
        logsTitle = title;
        logsText = "Loading logs…";
        logsProc.running = false;
        logsProc.command = [root.helperPath, "logs", kind, String(id)];
        logsProc.running = true;
    }

    function closeLogs(): void {
        logsProc.running = false;
        logsTitle = "";
        logsText = "";
    }

    function requestStop(kind: string, id: var, key: string): void {
        if (confirmStopKey !== key) {
            confirmStopKey = key;
            confirmResetTimer.restart();
            return;
        }
        confirmStopKey = "";
        confirmResetTimer.stop();
        errorText = "";
        stopProc.running = false;
        stopProc.command = [root.helperPath, "stop", kind, String(id)];
        stopProc.running = true;
    }

    Process {
        id: scanProc
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const d = JSON.parse((this.text || "").trim() || "{}");
                    if (Array.isArray(d.ports)) {
                        const pj = JSON.stringify(d.ports);
                        if (pj !== root._lastPortsJson) {
                            root._lastPortsJson = pj;
                            const enriched = [];
                            for (let i = 0; i < d.ports.length; i++) {
                                const p = d.ports[i];
                                p._searchKey = (String(p.port) + " " + String(p.process || "")).toLowerCase();
                                enriched.push(p);
                            }
                            root.ports = enriched;
                        }
                    }
                    if (d.docker) {
                        const dj = JSON.stringify(d.docker);
                        if (dj !== root._lastDockerJson) {
                            root._lastDockerJson = dj;
                            root.dockerInfo = d.docker;
                        }
                    }
                    if (d.systemd) {
                        const uList = Array.isArray(d.systemd.user) ? d.systemd.user : [];
                        const uj = JSON.stringify(uList);
                        if (uj !== root._lastSysUserJson) {
                            root._lastSysUserJson = uj;
                            root.systemdUser = uList;
                        }
                        const sList = Array.isArray(d.systemd.system) ? d.systemd.system : [];
                        const sj = JSON.stringify(sList);
                        if (sj !== root._lastSysSysJson) {
                            root._lastSysSysJson = sj;
                            root.systemdSys = sList;
                        }
                    }
                } catch (e) {
                    root.errorText = "Failed to parse scan output";
                }
            }
        }
    }

    Process {
        id: logsProc
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const res = JSON.parse((this.text || "").trim() || "{}");
                    root.logsText = res.logs || "No logs";
                } catch (e) {
                    root.logsText = "Log parse error";
                }
                root.logsUpdated();
            }
        }
    }

    Process {
        id: stopProc
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const res = JSON.parse((this.text || "").trim() || "{}");
                    if (res.ok) root.setTransientStatus(res.message || "Stopped");
                    else root.errorText = res.error || "Stop failed";
                } catch (e) {
                    root.errorText = "Stop response parse error";
                }
                root.refresh(true);
            }
        }
    }

    Component.onDestruction: {
        scanProc.running = false;
        logsProc.running = false;
        stopProc.running = false;
        pollTimer.stop();
        confirmResetTimer.stop();
        statusClearTimer.stop();
    }

    component ActionBtn: Rectangle {
        id: ab
        property string label: ""
        property color labelColor: root.cText
        property int btnWidth: 46
        property int btnHeight: 24
        property bool armed: false
        property bool danger: false
        signal triggered()

        Layout.preferredHeight: btnHeight
        Layout.preferredWidth: btnWidth
        radius: root.rad6
        color: armed ? root.cDanger : (danger ? "transparent" : root.cElevated)
        border.width: 1
        border.color: armed ? root.cDanger : root.cBorder

        Text {
            anchors.fill: parent
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            text: ab.label
            textFormat: Text.PlainText
            font.family: root.fMono
            font.pixelSize: 9
            font.bold: ab.armed
            color: ab.armed ? "#FFFFFF" : ab.labelColor
        }
        MouseArea {
            anchors.fill: parent
            hoverEnabled: false
            cursorShape: Qt.PointingHandCursor
            onClicked: ab.triggered()
        }
    }

    Item {
        id: keyCatcher
        anchors.fill: parent
        focus: root.overlayVisible

        Keys.onEscapePressed: {
            if (root.logsTitle !== "") root.closeLogs();
            else if (root.confirmStopKey !== "") { root.confirmStopKey = ""; confirmResetTimer.stop(); }
            else root.close();
        }
        Keys.onPressed: (event) => {
            if (searchField.activeFocus) return;
            const ctrl = Boolean(event.modifiers & Qt.ControlModifier);
            if (event.key === Qt.Key_1) { root.currentTab = 0; event.accepted = true; }
            else if (event.key === Qt.Key_2) { root.currentTab = 1; event.accepted = true; }
            else if (event.key === Qt.Key_3) { root.currentTab = 2; event.accepted = true; }
            else if (event.key === Qt.Key_R && !ctrl) { root.refresh(true); event.accepted = true; }
            else if ((event.key === Qt.Key_Slash && !ctrl) || (ctrl && event.key === Qt.Key_F)) {
                root.currentTab = 0;
                Qt.callLater(() => searchField.forceActiveFocus());
                event.accepted = true;
            }
        }

        Rectangle {
            anchors.fill: parent
            color: root.cBackdrop
            MouseArea {
                anchors.fill: parent
                hoverEnabled: false
                onClicked: root.close()
            }
        }

        Rectangle {
            id: mainCard
            property bool isMaximized: false
            width: Math.round(isMaximized ? Math.max(640, parent.width - 24) : Math.max(760, Math.min(1120, parent.width - 40)))
            height: Math.round(isMaximized ? Math.max(520, parent.height - 28) : Math.max(580, Math.min(820, parent.height - 48)))
            anchors.centerIn: parent
            Behavior on width { enabled: !Theme.uiPerfMode && !Theme.uiReduceMotion; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            Behavior on height { enabled: !Theme.uiPerfMode && !Theme.uiReduceMotion; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            radius: root.rad22
            color: root.cPanelBg
            border.width: 1
            border.color: root.cBorder

            MouseArea {
                anchors.fill: parent
                hoverEnabled: false
            }

            Loader {
                id: mangaLoader
                anchors.fill: parent
                active: root.overlayVisible && root.sty.isManga && !Theme.uiPerfMode
                asynchronous: true
                sourceComponent: Component {
                    MangaEditChrome_UI {
                        id: mangaChrome
                        visible: root.overlayVisible && root.sty.isManga
                        fxEnabled: root.overlayVisible && Theme.uiFxEnabled && !Theme.uiPerfMode
                        accent: root.cAccent
                        radius: mainCard.radius
                        isDark: root.isDark
                        perfMode: Theme.uiPerfMode
                        tagText: "DEVX // DEV PORTS"
                        Connections {
                            target: root
                            function onMangaImpactRequested() {
                                mangaChrome.triggerImpact();
                            }
                        }
                    }
                }
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 16
                spacing: 10
                z: 2

                // Header
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10
                    WindowControls_UI {
                        styleModuleId: "dev-ports"
                        styleModuleTitle: "DevPorts"
                        isMaximized: mainCard.isMaximized
                        onCloseRequested: root.close()
                        onMinimizeRequested: root.close()
                        onMaximizeToggled: mainCard.isMaximized = !mainCard.isMaximized
                    }
                    Column {
                        spacing: 1
                        Text {
                            text: "DevPorts"
                            textFormat: Text.PlainText
                            font.family: root.fDisplay
                            font.pixelSize: root.fs16
                            font.bold: true
                            color: root.cText
                        }
                        Text {
                            text: root.ports.length + " PORTS · " + root.systemdUser.length + " USER UNITS"
                            textFormat: Text.PlainText
                            font.family: root.fMono
                            font.pixelSize: 10
                            color: root.cTextDim
                        }
                    }
                    Item { Layout.fillWidth: true }
                    Rectangle {
                        Layout.preferredHeight: 28
                        Layout.preferredWidth: 32
                        radius: root.rad8
                        color: root.cElevated
                        border.width: 1
                        border.color: root.cBorder
                        opacity: root.scanning ? 0.45 : 1.0
                        Text {
                            anchors.fill: parent
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            text: "󰑐"
                            textFormat: Text.PlainText
                            font.family: root.fMono
                            font.pixelSize: 12
                            color: root.cText
                        }
                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: false
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.refresh(true)
                        }
                    }
                }

                // Tabs (static model — 0 delegate churn on search/scan)
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    Repeater {
                        model: root.tabMeta
                        delegate: Rectangle {
                            id: tabBtn
                            required property var modelData
                            readonly property bool sel: root.currentTab === modelData.idx
                            readonly property string tabLabel: modelData.idx === 0
                                                               ? ("Ports (" + root.filteredPorts.length + ")")
                                                               : (modelData.idx === 1
                                                                  ? ("Docker (" + (root.dockerInfo.containers ? root.dockerInfo.containers.length : 0) + ")")
                                                                  : "Systemd")
                            Layout.fillWidth: true
                            Layout.preferredHeight: 32
                            radius: root.rad10
                            color: sel ? root.cAccent : root.cCard
                            border.width: 1
                            border.color: sel ? root.cAccent : root.cBorder
                            Text {
                                anchors.fill: parent
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                                text: tabBtn.tabLabel
                                textFormat: Text.PlainText
                                font.family: root.fMono
                                font.pixelSize: root.fs10
                                font.bold: tabBtn.sel
                                color: tabBtn.sel ? root.cOnAccent : root.cTextDim
                            }
                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: false
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.currentTab = tabBtn.modelData.idx
                            }
                        }
                    }
                }

                // Filter bar on Ports tab
                RowLayout {
                    visible: root.currentTab === 0
                    Layout.fillWidth: true
                    spacing: 6
                    TextField {
                        id: searchField
                        Layout.fillWidth: true
                        implicitHeight: 28
                        selectByMouse: true
                        clip: true
                        placeholderText: "Filter by port or process… (/)"
                        onTextEdited: root.searchQuery = text
                        font.family: root.fMono
                        font.pixelSize: 11
                        color: root.cText
                        placeholderTextColor: root.cTextDim
                        background: Rectangle {
                            radius: root.rad8
                            color: root.cCard
                            border.width: 1
                            border.color: searchField.activeFocus ? root.cAccent : root.cBorder
                        }
                        Keys.onEscapePressed: {
                            if (root.searchQuery !== "") {
                                root.searchQuery = "";
                                searchField.text = "";
                            } else {
                                searchField.focus = false;
                                keyCatcher.forceActiveFocus();
                            }
                        }
                    }
                    ActionBtn {
                        visible: root.searchQuery !== ""
                        label: "×"
                        btnWidth: 28
                        btnHeight: 28
                        onTriggered: {
                            root.searchQuery = "";
                            searchField.text = "";
                            keyCatcher.forceActiveFocus();
                        }
                    }
                    Rectangle {
                        Layout.preferredHeight: 28
                        Layout.preferredWidth: 72
                        radius: root.rad8
                        color: root.devOnly ? root.cAccent : root.cCard
                        border.width: 1
                        border.color: root.devOnly ? root.cAccent : root.cBorder
                        Text {
                            anchors.fill: parent
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            text: "DEV ONLY"
                            textFormat: Text.PlainText
                            font.family: root.fMono
                            font.pixelSize: 9
                            font.bold: true
                            color: root.devOnly ? root.cOnAccent : root.cTextDim
                        }
                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: false
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.devOnly = !root.devOnly
                        }
                    }
                    Rectangle {
                        Layout.preferredHeight: 28
                        Layout.preferredWidth: 54
                        radius: root.rad8
                        color: root.includeUdp ? root.cInfo : root.cCard
                        border.width: 1
                        border.color: root.includeUdp ? root.cInfo : root.cBorder
                        Text {
                            anchors.fill: parent
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            text: "+UDP"
                            textFormat: Text.PlainText
                            font.family: root.fMono
                            font.pixelSize: 9
                            font.bold: true
                            color: root.includeUdp ? "#111216" : root.cTextDim
                        }
                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: false
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.includeUdp = !root.includeUdp;
                                root.refresh(true);
                            }
                        }
                    }
                }

                // Body
                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    // TAB 0: Ports
                    Item {
                        visible: root.currentTab === 0
                        anchors.fill: parent

                        Rectangle {
                            visible: root.filteredPorts.length === 0
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.right: parent.right
                            height: 48
                            radius: root.rad10
                            color: root.cCard
                            border.width: 1
                            border.color: root.cBorder
                            Text {
                                anchors.fill: parent
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                                text: "No listening ports match filter"
                                textFormat: Text.PlainText
                                font.family: root.fMono
                                font.pixelSize: 10
                                color: root.cTextDim
                            }
                        }

                        ListView {
                            visible: root.filteredPorts.length > 0
                            anchors.fill: parent
                            clip: true
                            reuseItems: true
                            cacheBuffer: 320
                            pixelAligned: true
                            interactive: contentHeight > height
                            spacing: 6
                            model: root.filteredPorts
                            boundsBehavior: Flickable.StopAtBounds

                            delegate: Rectangle {
                                id: pRow
                                required property var modelData
                                readonly property bool isDev: Boolean(modelData.isDev)
                                readonly property bool hasPid: modelData.pid > 0
                                readonly property string stopKey: "pid:" + modelData.pid + ":" + modelData.port

                                width: ListView.view ? ListView.view.width : 0
                                height: 48
                                radius: root.rad10
                                color: isDev ? root.cDevRowBg : root.cCard
                                border.width: 1
                                border.color: isDev ? root.cAccent : root.cBorder

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 12
                                    anchors.rightMargin: 10
                                    spacing: 8

                                    Rectangle {
                                        Layout.preferredHeight: 22
                                        Layout.preferredWidth: 56
                                        radius: root.rad6
                                        color: pRow.isDev ? root.cAccent : root.cElevated
                                        Text {
                                            anchors.fill: parent
                                            horizontalAlignment: Text.AlignHCenter
                                            verticalAlignment: Text.AlignVCenter
                                            text: ":" + pRow.modelData.port
                                            textFormat: Text.PlainText
                                            font.family: root.fMono
                                            font.pixelSize: 10
                                            font.bold: true
                                            color: pRow.isDev ? root.cOnAccent : root.cText
                                        }
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 1
                                        Text {
                                            Layout.fillWidth: true
                                            elide: Text.ElideRight
                                            text: pRow.modelData.process + (pRow.hasPid ? ("  (PID " + pRow.modelData.pid + ")") : "")
                                            textFormat: Text.PlainText
                                            font.family: root.fDisplay
                                            font.pixelSize: root.fs12
                                            font.bold: true
                                            color: root.cText
                                        }
                                        Text {
                                            Layout.fillWidth: true
                                            elide: Text.ElideRight
                                            text: pRow.modelData.proto + " · " + pRow.modelData.addr + ":" + pRow.modelData.port
                                            textFormat: Text.PlainText
                                            font.family: root.fMono
                                            font.pixelSize: 9
                                            color: root.cTextDim
                                        }
                                    }

                                    ActionBtn {
                                        label: "COPY"
                                        onTriggered: root.copyText(pRow.modelData.url, pRow.modelData.url)
                                    }
                                    ActionBtn {
                                        label: "OPEN"
                                        labelColor: root.cInfo
                                        onTriggered: {
                                            if (pRow.modelData.url) Quickshell.execDetached(["xdg-open", pRow.modelData.url]);
                                        }
                                    }
                                    ActionBtn {
                                        visible: pRow.hasPid
                                        label: "LOGS"
                                        onTriggered: root.loadLogs("pid", pRow.modelData.pid, pRow.modelData.process + " (PID " + pRow.modelData.pid + ")")
                                    }
                                    ActionBtn {
                                        visible: pRow.hasPid
                                        danger: true
                                        armed: root.confirmStopKey === pRow.stopKey
                                        btnWidth: armed ? 64 : 46
                                        label: armed ? "KILL?" : "STOP"
                                        labelColor: root.cDanger
                                        onTriggered: root.requestStop("pid", pRow.modelData.pid, pRow.stopKey)
                                    }
                                }
                            }
                        }
                    }

                    // TAB 1: Docker (lazy Loader)
                    Loader {
                        anchors.fill: parent
                        active: root.overlayVisible && root.currentTab === 1
                        visible: active
                        sourceComponent: Component {
                            Flickable {
                                id: dkFlick
                                readonly property var containers: root.dockerInfo.containers || root.emptyList
                                clip: true
                                pixelAligned: true
                                interactive: contentHeight > height
                                contentHeight: dkCol.implicitHeight
                                boundsBehavior: Flickable.StopAtBounds

                                ColumnLayout {
                                    id: dkCol
                                    width: dkFlick.width
                                    spacing: 8

                                    Rectangle {
                                        visible: !root.dockerInfo.available
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 68
                                        radius: root.rad12
                                        color: root.cCard
                                        border.width: 1
                                        border.color: root.cBorder
                                        Column {
                                            anchors.centerIn: parent
                                            spacing: 4
                                            Text {
                                                anchors.horizontalCenter: parent.horizontalCenter
                                                text: "Docker unavailable"
                                                textFormat: Text.PlainText
                                                font.family: root.fDisplay
                                                font.pixelSize: 13
                                                font.bold: true
                                                color: root.cText
                                            }
                                            Text {
                                                anchors.horizontalCenter: parent.horizontalCenter
                                                text: root.dockerInfo.error || "sudo pacman -S docker"
                                                textFormat: Text.PlainText
                                                font.family: root.fMono
                                                font.pixelSize: 10
                                                color: root.cTextDim
                                            }
                                        }
                                    }

                                    Rectangle {
                                        visible: root.dockerInfo.available && dkFlick.containers.length === 0
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 48
                                        radius: root.rad10
                                        color: root.cCard
                                        border.width: 1
                                        border.color: root.cBorder
                                        Text {
                                            anchors.fill: parent
                                            horizontalAlignment: Text.AlignHCenter
                                            verticalAlignment: Text.AlignVCenter
                                            text: "No Docker containers"
                                            textFormat: Text.PlainText
                                            font.family: root.fMono
                                            font.pixelSize: 10
                                            color: root.cTextDim
                                        }
                                    }

                                    Repeater {
                                        model: dkFlick.containers
                                        delegate: Rectangle {
                                            id: dkRow
                                            required property var modelData
                                            readonly property bool running: modelData.state === "running"
                                            readonly property string stopKey: "docker:" + modelData.id
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: 54
                                            radius: root.rad10
                                            color: running ? root.cRunningBg : root.cCard
                                            border.width: 1
                                            border.color: running ? root.cSuccess : root.cBorder
                                            RowLayout {
                                                anchors.fill: parent
                                                anchors.leftMargin: 12
                                                anchors.rightMargin: 10
                                                spacing: 8
                                                ColumnLayout {
                                                    Layout.fillWidth: true
                                                    spacing: 2
                                                    Text {
                                                        Layout.fillWidth: true
                                                        elide: Text.ElideRight
                                                        text: dkRow.modelData.name + "  (" + dkRow.modelData.image + ")"
                                                        textFormat: Text.PlainText
                                                        font.family: root.fDisplay
                                                        font.pixelSize: 12
                                                        font.bold: true
                                                        color: root.cText
                                                    }
                                                    Text {
                                                        Layout.fillWidth: true
                                                        elide: Text.ElideRight
                                                        text: dkRow.modelData.status + (dkRow.modelData.ports ? " · " + dkRow.modelData.ports : "")
                                                        textFormat: Text.PlainText
                                                        font.family: root.fMono
                                                        font.pixelSize: 9
                                                        color: root.cTextDim
                                                    }
                                                }
                                                ActionBtn {
                                                    label: "LOGS"
                                                    onTriggered: root.loadLogs("docker", dkRow.modelData.id, dkRow.modelData.name)
                                                }
                                                ActionBtn {
                                                    visible: dkRow.running
                                                    danger: true
                                                    armed: root.confirmStopKey === dkRow.stopKey
                                                    btnWidth: armed ? 60 : 46
                                                    label: armed ? "STOP?" : "STOP"
                                                    labelColor: root.cDanger
                                                    onTriggered: root.requestStop("docker", dkRow.modelData.id, dkRow.stopKey)
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // TAB 2: Systemd units (lazy Loader)
                    Loader {
                        anchors.fill: parent
                        active: root.overlayVisible && root.currentTab === 2
                        visible: active
                        sourceComponent: Component {
                            Flickable {
                                id: sdFlick
                                clip: true
                                pixelAligned: true
                                interactive: contentHeight > height
                                contentHeight: sdCol.implicitHeight
                                boundsBehavior: Flickable.StopAtBounds

                                ColumnLayout {
                                    id: sdCol
                                    width: sdFlick.width
                                    spacing: 6

                                    Text {
                                        text: "SYSTEM DEV SERVICES"
                                        textFormat: Text.PlainText
                                        font.family: root.fMono
                                        font.pixelSize: 10
                                        font.bold: true
                                        color: root.cAccent
                                    }

                                    Text {
                                        visible: root.systemdSys.length === 0
                                        text: "No tracked system dev services found"
                                        textFormat: Text.PlainText
                                        font.family: root.fMono
                                        font.pixelSize: 9
                                        color: root.cTextDim
                                    }

                                    Repeater {
                                        model: root.systemdSys
                                        delegate: Rectangle {
                                            id: suRow
                                            required property var modelData
                                            readonly property bool act: modelData.active === "active"
                                            readonly property string unitName: String(modelData.unit || "")
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: 40
                                            radius: root.rad8
                                            color: root.cCard
                                            border.width: 1
                                            border.color: act ? root.cSuccess : root.cBorder
                                            RowLayout {
                                                anchors.fill: parent
                                                anchors.leftMargin: 10
                                                anchors.rightMargin: 8
                                                spacing: 8
                                                Text {
                                                    Layout.fillWidth: true
                                                    elide: Text.ElideRight
                                                    text: suRow.unitName
                                                    textFormat: Text.PlainText
                                                    font.family: root.fMono
                                                    font.pixelSize: 10
                                                    font.bold: suRow.act
                                                    color: root.cText
                                                }
                                                Text {
                                                    text: suRow.modelData.active
                                                    textFormat: Text.PlainText
                                                    font.family: root.fMono
                                                    font.pixelSize: 9
                                                    color: suRow.act ? root.cSuccess : root.cTextDim
                                                }
                                                ActionBtn {
                                                    btnHeight: 22
                                                    btnWidth: 42
                                                    label: "LOGS"
                                                    onTriggered: root.loadLogs("sys_unit", suRow.unitName, suRow.unitName)
                                                }
                                            }
                                        }
                                    }

                                    Text {
                                        Layout.topMargin: 6
                                        text: "USER SERVICES"
                                        textFormat: Text.PlainText
                                        font.family: root.fMono
                                        font.pixelSize: 10
                                        font.bold: true
                                        color: root.cAccent
                                    }

                                    Text {
                                        visible: root.systemdUser.length === 0
                                        text: "No user services found"
                                        textFormat: Text.PlainText
                                        font.family: root.fMono
                                        font.pixelSize: 9
                                        color: root.cTextDim
                                    }

                                    Repeater {
                                        model: root.systemdUser
                                        delegate: Rectangle {
                                            id: uuRow
                                            required property var modelData
                                            readonly property bool act: modelData.active === "active"
                                            readonly property string unitName: String(modelData.unit || "")
                                            readonly property string stopKey: "user:" + unitName
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: 40
                                            radius: root.rad8
                                            color: root.cCard
                                            border.width: 1
                                            border.color: act ? root.cInfo : root.cBorder
                                            RowLayout {
                                                anchors.fill: parent
                                                anchors.leftMargin: 10
                                                anchors.rightMargin: 8
                                                spacing: 8
                                                Text {
                                                    Layout.fillWidth: true
                                                    elide: Text.ElideRight
                                                    text: uuRow.unitName
                                                    textFormat: Text.PlainText
                                                    font.family: root.fMono
                                                    font.pixelSize: 10
                                                    font.bold: uuRow.act
                                                    color: root.cText
                                                }
                                                Text {
                                                    text: uuRow.modelData.active
                                                    textFormat: Text.PlainText
                                                    font.family: root.fMono
                                                    font.pixelSize: 9
                                                    color: uuRow.act ? root.cInfo : root.cTextDim
                                                }
                                                ActionBtn {
                                                    btnHeight: 22
                                                    btnWidth: 42
                                                    label: "LOGS"
                                                    onTriggered: root.loadLogs("user_unit", uuRow.unitName, uuRow.unitName)
                                                }
                                                ActionBtn {
                                                    visible: uuRow.act
                                                    danger: true
                                                    armed: root.confirmStopKey === uuRow.stopKey
                                                    btnHeight: 22
                                                    btnWidth: armed ? 52 : 42
                                                    label: armed ? "STOP?" : "STOP"
                                                    labelColor: root.cDanger
                                                    onTriggered: root.requestStop("user_unit", uuRow.unitName, uuRow.stopKey)
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // Inline collapsible logs viewer (lazy Loader)
                Loader {
                    active: root.logsTitle !== ""
                    visible: active
                    Layout.fillWidth: true
                    Layout.preferredHeight: active ? 160 : 0
                    sourceComponent: Component {
                        Rectangle {
                            radius: root.rad10
                            color: root.cElevated
                            border.width: 1
                            border.color: root.cAccent

                            Connections {
                                target: root
                                function onLogsUpdated() {
                                    Qt.callLater(() => {
                                        logsFlick.contentY = Math.max(0, logsFlick.contentHeight - logsFlick.height);
                                    });
                                }
                            }

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 8
                                spacing: 4
                                RowLayout {
                                    Layout.fillWidth: true
                                    Text {
                                        Layout.fillWidth: true
                                        text: "LOGS // " + root.logsTitle
                                        textFormat: Text.PlainText
                                        font.family: root.fMono
                                        font.pixelSize: 10
                                        font.bold: true
                                        color: root.cAccent
                                        elide: Text.ElideRight
                                    }
                                    Text {
                                        text: "COPY"
                                        textFormat: Text.PlainText
                                        font.family: root.fMono
                                        font.pixelSize: 9
                                        color: root.cTextDim
                                        MouseArea {
                                            anchors.fill: parent
                                            hoverEnabled: false
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.copyText(root.logsText, "logs")
                                        }
                                    }
                                    Text {
                                        text: "  ×"
                                        textFormat: Text.PlainText
                                        font.family: root.fMono
                                        font.pixelSize: 12
                                        color: root.cTextDim
                                        MouseArea {
                                            anchors.fill: parent
                                            hoverEnabled: false
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.closeLogs()
                                        }
                                    }
                                }
                                Flickable {
                                    id: logsFlick
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    clip: true
                                    pixelAligned: true
                                    interactive: contentHeight > height
                                    boundsBehavior: Flickable.StopAtBounds
                                    contentWidth: width
                                    contentHeight: logOut.implicitHeight
                                    opacity: root.logsLoading ? 0.6 : 1.0

                                    TextEdit {
                                        id: logOut
                                        width: logsFlick.width
                                        readOnly: true
                                        selectByMouse: true
                                        textFormat: TextEdit.PlainText
                                        wrapMode: TextEdit.Wrap
                                        text: root.logsText
                                        font.family: root.fMono
                                        font.pixelSize: 9
                                        color: root.cText
                                        selectionColor: root.cDevRowBg
                                        selectedTextColor: root.cText
                                    }
                                }
                            }
                        }
                    }
                }

                Text {
                    visible: root.errorText !== "" || root.statusText !== ""
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    text: root.errorText !== "" ? root.errorText : root.statusText
                    textFormat: Text.PlainText
                    font.family: root.fMono
                    font.pixelSize: 10
                    color: root.errorText !== "" ? root.cDanger : root.cTextDim
                }
            }
        }
    }
}
