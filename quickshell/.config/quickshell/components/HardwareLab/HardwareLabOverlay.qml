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

    // IPC: quickshell ipc call hardwarelab toggle | open | close
    property bool overlayVisible: false
    readonly property string helperPath: decodeURIComponent(
        Qt.resolvedUrl("../../scripts/hardware_helper").toString().replace(/^file:\/\//, "")
    )

    property var sty: Theme.resolveStyle("hardware-lab")
    Connections {
        target: Theme
        function onComponentOverrideChanged(id: string): void {
            if (id === "" || id === "hardware-lab") root.sty = Theme.resolveStyle("hardware-lab");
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
    readonly property color cWarning: sty.warning
    readonly property string fDisplay: sty.fontDisplay
    readonly property string fMono: sty.fontMono

    // Кэшированные полупрозрачные цвета, радиусы и шрифты
    readonly property color cBackdrop: Qt.alpha("#000000", isDark ? 0.48 : 0.24)
    readonly property color cPanelBg: Qt.alpha(cBg, sty.solid ? 1.0 : Math.max(0.86, sty.alpha))
    readonly property color cWarningTint: Qt.alpha(cWarning, 0.16)
    readonly property color cTermBg: Qt.alpha("#000000", isDark ? 0.35 : 0.06)
    readonly property color cBatTrackBg: Qt.alpha(cText, 0.12)

    readonly property int rad5: r(5)
    readonly property int rad6: r(6)
    readonly property int rad7: r(7)
    readonly property int rad8: r(8)
    readonly property int rad10: r(10)
    readonly property int rad14: r(14)
    readonly property int rad22: r(22)
    readonly property int fs16: fs(16)

    readonly property bool allowAnims: !Theme.uiPerfMode && !Theme.uiReduceMotion
    readonly property var labTabs: [
        { idx: 0, icon: "󰌌", title: "Hardware" },
        { idx: 1, icon: "󰐻", title: "Radio & Embedded" }
    ]
    property int activeMainTab: 0       // 0 = Hardware, 1 = Radio & Embedded (lazy Loader)

    readonly property var baudRates: [9600, 115200, 921600]
    readonly property var batKindIcons: ({ "mouse": "󰍽", "keyboard": "󰌌", "audio": "󰋋" })
    readonly property int maxLogLines: 600

    function r(n: real): int { return sty.rad(n); }
    function fs(n: real): int { return sty.fs(n); }
    function dur(ms: int): int { return sty.dur(ms); }

    property var ports: []
    property bool inUucp: true
    property var batteries: []
    property string selectedPort: ""
    property int baudRate: 115200
    property bool serialConnected: false
    property bool autoScroll: true
    property string statusText: ""
    property string kbLayerPath: Quickshell.env("HOME") + "/.cache/devx-kb-layer"
    property string kbLayerText: ""

    property var _rxBuf: []
    property string _lastPortsJson: ""
    property string _lastBatsJson: ""
    property string _pendingSavePayload: ""
    property var _txHistory: []
    property int _txHistIdx: -1

    visible: overlayVisible
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }

    WlrLayershell.namespace: "devx-hardwarelab"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: overlayVisible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.exclusionMode: ExclusionMode.Ignore

    function setStatus(msg: string, autoClear: bool): void {
        statusText = msg;
        if (autoClear && msg !== "") statusClearTimer.restart();
        else statusClearTimer.stop();
    }

    function parseKbLayer(raw: string): string {
        const s = (raw || "").trim();
        if (s === "") return "";
        try {
            const obj = JSON.parse(s);
            if (obj && typeof obj === "object" && !Array.isArray(obj)) {
                const layer = obj.layer !== undefined ? String(obj.layer) : "Layer";
                return (obj.index !== undefined && obj.index !== null) ? (layer + " [#" + obj.index + "]") : layer;
            }
        } catch (e) {}
        return s.slice(0, 48);
    }

    function selectMainTab(idx: int): void {
        const next = (idx === 1) ? 1 : 0;
        if (activeMainTab === next) return;
        if (next === 1 && serialConnected) stopSerial();
        activeMainTab = next;
    }

    function open(): void {
        if (overlayVisible) return;
        overlayVisible = true;
        refresh();
        kbLayerView.reload();
        if (Theme.uiIsManga && mangaLoader.item) {
            const mc = mangaLoader.item as MangaEditChrome_UI;
            if (mc) mc.triggerImpact();
        }
        Qt.callLater(() => {
            if (root.overlayVisible) keyCatcher.forceActiveFocus();
        });
    }

    function close(): void {
        stopSerial();
        rxFlushTimer.stop();
        statusClearTimer.stop();
        statusProc.running = false;
        saveProc.running = false;
        overlayVisible = false;
    }

    function toggle(): void {
        if (overlayVisible) close();
        else open();
    }

    function refresh(): void {
        if (!statusProc.running) {
            statusProc.command = [root.helperPath, "status", root.kbLayerPath];
            statusProc.running = true;
        }
    }

    function startSerial(): void {
        if (selectedPort === "" || serialConnected) return;
        serialProc.lastErr = "";
        serialProc.command = [root.helperPath, "serial", selectedPort, String(baudRate)];
        serialProc.running = true;
        serialConnected = true;
        setStatus("Connected: " + selectedPort + " @ " + baudRate, true);
    }

    function stopSerial(): void {
        rxFlushTimer.stop();
        flushRxBuffer();
        if (serialProc.running) serialProc.running = false;
        serialConnected = false;
    }

    function selectBaud(rate: int): void {
        if (baudRate === rate) return;
        baudRate = rate;
        if (serialConnected) {
            stopSerial();
            startSerial();
        }
    }

    function selectPort(path: string): void {
        if (selectedPort === path) return;
        selectedPort = path;
        if (serialConnected) {
            stopSerial();
            startSerial();
        }
    }

    function flushRxBuffer(): void {
        if (_rxBuf.length === 0) return;
        const batch = _rxBuf;
        _rxBuf = [];
        const startIdx = batch.length > maxLogLines ? (batch.length - maxLogLines) : 0;
        for (let i = startIdx; i < batch.length; i++) {
            serialModel.append({ line: batch[i], isTx: false });
        }
        if (serialModel.count > maxLogLines) {
            serialModel.remove(0, serialModel.count - maxLogLines);
        }
        if (autoScroll) logList.positionViewAtEnd();
    }

    function clearSerialLog(): void {
        rxFlushTimer.stop();
        _rxBuf = [];
        serialModel.clear();
        setStatus("Log cleared", true);
    }

    function sendSerial(): void {
        if (!serialProc.running) {
            setStatus("Serial port is not open", true);
            return;
        }
        const txt = txField.text;
        if (txt.length === 0) return;
        serialProc.write(txt + "\n");
        serialModel.append({ line: "> " + txt, isTx: true });
        if (serialModel.count > maxLogLines) {
            serialModel.remove(0, serialModel.count - maxLogLines);
        }
        if (_txHistory.length === 0 || _txHistory[_txHistory.length - 1] !== txt) {
            _txHistory.push(txt);
            if (_txHistory.length > 10) _txHistory.shift();
        }
        _txHistIdx = -1;
        txField.text = "";
        if (autoScroll) logList.positionViewAtEnd();
    }

    function saveSerialLog(): void {
        flushRxBuffer();
        if (serialModel.count === 0) return;
        let lines = new Array(serialModel.count);
        for (let i = 0; i < serialModel.count; i++) lines[i] = serialModel.get(i).line;
        _pendingSavePayload = JSON.stringify({
            port: root.selectedPort || "serial",
            text: lines.join("\n") + "\n"
        }) + "\n";
        if (!saveProc.running) {
            saveProc.stdinEnabled = true;
            saveProc.running = true;
        }
    }

    Component.onDestruction: {
        statusTimer.stop();
        rxFlushTimer.stop();
        statusClearTimer.stop();
        stopSerial();
        statusProc.running = false;
        saveProc.running = false;
    }

    ListModel { id: serialModel }

    // Мгновенное обновление SPLIT KB LAYER через inotify (только когда окно открыто и файл существует)
    property bool kbLayerExists: false
    FileView {
        id: kbLayerView
        path: (root.overlayVisible && root.kbLayerExists) ? root.kbLayerPath : ""
        watchChanges: root.overlayVisible && root.kbLayerExists
        blockLoading: false
        onFileChanged: reload()
        onLoaded: root.kbLayerText = root.parseKbLayer(text())
        onLoadFailed: {
            root.kbLayerExists = false;
            root.kbLayerText = "";
        }
    }

    Process {
        id: statusProc
        command: [root.helperPath, "status", root.kbLayerPath]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const d = JSON.parse((text || "").trim() || "{}");
                    const newPorts = Array.isArray(d.ports) ? d.ports : [];
                    const portsJson = JSON.stringify(newPorts);
                    if (portsJson !== root._lastPortsJson) {
                        root._lastPortsJson = portsJson;
                        root.ports = newPorts;
                    }
                    root.inUucp = d.inUucp !== undefined ? !!d.inUucp : true;
                    const newBats = Array.isArray(d.batteries) ? d.batteries : [];
                    const batsJson = JSON.stringify(newBats);
                    if (batsJson !== root._lastBatsJson) {
                        root._lastBatsJson = batsJson;
                        root.batteries = newBats;
                    }
                    if (d.kbLayer !== undefined) {
                        const kl = String(d.kbLayer);
                        root.kbLayerText = kl;
                        root.kbLayerExists = kl.length > 0;
                    }

                    // Авто-выбор / проверка исчезнувшего порта
                    if (!root.serialConnected) {
                        let stillExists = false;
                        for (let i = 0; i < root.ports.length; i++) {
                            if (root.ports[i].path === root.selectedPort) { stillExists = true; break; }
                        }
                        if (!stillExists) {
                            root.selectedPort = root.ports.length > 0 ? root.ports[0].path : "";
                        }
                    } else if (root.selectedPort === "" && root.ports.length > 0) {
                        root.selectedPort = root.ports[0].path;
                    }
                } catch (e) {
                    root.setStatus("Status parse error", true);
                }
            }
        }
    }

    Process {
        id: serialProc
        stdinEnabled: true
        property string lastErr: ""
        stdout: SplitParser {
            onRead: (line) => {
                root._rxBuf.push(line);
                if (!rxFlushTimer.running) rxFlushTimer.start();
            }
        }
        stderr: StdioCollector {
            onStreamFinished: {
                serialProc.lastErr = (text || "").trim();
            }
        }
        onExited: (exitCode) => {
            root.serialConnected = false;
            rxFlushTimer.stop();
            root.flushRxBuffer();
            if (exitCode !== 0 && root.overlayVisible) {
                const detail = serialProc.lastErr !== "" ? serialProc.lastErr : "check uucp permissions";
                root.setStatus("Serial closed (" + detail + ")", false);
            }
        }
    }

    Process {
        id: saveProc
        command: [root.helperPath, "save-log-stdin"]
        stdinEnabled: true
        onStarted: {
            if (root._pendingSavePayload !== "") {
                write(root._pendingSavePayload);
                root._pendingSavePayload = "";
            }
            stdinEnabled = false;
        }
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const res = JSON.parse((text || "").trim() || "{}");
                    root.setStatus(res.ok ? ("Saved: " + res.path) : (res.error || "Save failed"), true);
                } catch (e) {
                    root.setStatus("Save parse error", true);
                }
            }
        }
    }

    Timer {
        id: rxFlushTimer
        interval: 33
        repeat: false
        onTriggered: root.flushRxBuffer()
    }

    Timer {
        id: statusClearTimer
        interval: 3000
        repeat: false
        onTriggered: root.statusText = ""
    }

    Timer {
        id: statusTimer
        interval: 6000
        repeat: true
        running: root.overlayVisible && root.activeMainTab === 0 && !root.serialConnected
        onTriggered: root.refresh()
    }

    Item {
        id: keyCatcher
        anchors.fill: parent
        focus: root.overlayVisible
        Keys.onPressed: (event) => {
            if (event.key === Qt.Key_Escape) {
                root.close();
                event.accepted = true;
            } else if (!txField.activeFocus) {
                const ctrl = Boolean(event.modifiers & Qt.ControlModifier);
                if (event.key === Qt.Key_R && !ctrl) {
                    root.refresh();
                    event.accepted = true;
                } else if (event.key === Qt.Key_L && ctrl) {
                    root.clearSerialLog();
                    event.accepted = true;
                } else if (event.key === Qt.Key_S && ctrl) {
                    root.saveSerialLog();
                    event.accepted = true;
                }
            }
        }

        Rectangle {
            anchors.fill: parent
            color: root.cBackdrop
            MouseArea { anchors.fill: parent; hoverEnabled: false; onClicked: root.close() }
        }

        Rectangle {
            id: panelCard
            property bool isMaximized: false
            width: Math.round(isMaximized ? Math.max(640, parent.width - 24) : Math.max(760, Math.min(1140, parent.width - 40)))
            height: Math.round(isMaximized ? Math.max(520, parent.height - 28) : Math.max(580, Math.min(840, parent.height - 48)))
            anchors.centerIn: parent
            Behavior on width { enabled: !Theme.uiPerfMode && !Theme.uiReduceMotion; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            Behavior on height { enabled: !Theme.uiPerfMode && !Theme.uiReduceMotion; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            radius: root.rad22
            color: root.cPanelBg
            border.width: 1; border.color: root.cBorder

            MouseArea { anchors.fill: parent; hoverEnabled: false }

            Loader {
                id: mangaLoader
                anchors.fill: parent
                active: root.overlayVisible && root.sty.isManga && !Theme.uiPerfMode
                asynchronous: true
                sourceComponent: Component {
                    MangaEditChrome_UI {
                        fxEnabled: root.overlayVisible && Theme.uiFxEnabled && !Theme.uiPerfMode
                        accent: root.cAccent
                        radius: panelCard.radius
                        isDark: root.isDark
                        perfMode: Theme.uiPerfMode
                        tagText: "DEVX // HARDWARE LAB"
                    }
                }
            }

            ColumnLayout {
                anchors.fill: parent; anchors.margins: 16; spacing: 12; z: 2

                // Header
                RowLayout {
                    Layout.fillWidth: true; spacing: 10
                    WindowControls_UI {
                        styleModuleId: "hardware-lab"
                        styleModuleTitle: "Hardware Lab"
                        isMaximized: panelCard.isMaximized
                        onCloseRequested: root.close()
                        onMinimizeRequested: root.close()
                        onMaximizeToggled: panelCard.isMaximized = !panelCard.isMaximized
                    }
                    Column {
                        spacing: 1
                        Text {
                            text: "Hardware Lab"
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: root.fDisplay; font.pixelSize: root.fs16; font.bold: true; color: root.cText
                        }
                        Text {
                            text: root.activeMainTab === 0
                                  ? "SERIAL MONITOR · PERIPHERAL BATTERIES · KB LAYER"
                                  : "ESP32 FLASH · SERIAL COM · LORA MESHTASTIC · RTL-SDR"
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: root.fMono; font.pixelSize: 10; color: root.cTextDim
                        }
                    }
                    Item { Layout.fillWidth: true }
                    Rectangle {
                        visible: root.activeMainTab === 0
                        Layout.preferredWidth: 32; Layout.preferredHeight: 28
                        radius: root.rad8; color: root.cElevated; border.width: 1; border.color: root.cBorder
                        opacity: statusProc.running ? 0.45 : 1.0
                        Text {
                            anchors.fill: parent
                            horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                            text: "󰑐"; textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: root.fMono; font.pixelSize: 12; color: root.cText
                        }
                        MouseArea { anchors.fill: parent; hoverEnabled: false; cursorShape: Qt.PointingHandCursor; onClicked: root.refresh() }
                    }
                }

                // Top-level Tab Switcher (Hardware | Radio & Embedded) — GPU Translate iOS capsule
                Rectangle {
                    id: mainTabTrack
                    Layout.fillWidth: true
                    Layout.preferredHeight: 36
                    radius: root.rad10
                    color: root.cCard
                    border.width: 1
                    border.color: root.cBorder

                    readonly property real innerW: Math.max(2, width - 6)
                    readonly property real slotW: innerW / 2.0

                    Rectangle {
                        y: 3
                        height: parent.height - 6
                        width: Math.max(0, mainTabTrack.slotW)
                        radius: root.rad8
                        color: root.cAccent
                        transform: Translate {
                            x: 3 + root.activeMainTab * mainTabTrack.slotW
                            Behavior on x {
                                enabled: root.allowAnims
                                NumberAnimation {
                                    duration: root.dur(230)
                                    easing.type: Easing.OutBack
                                    easing.overshoot: 0.72
                                }
                            }
                        }
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 3
                        spacing: 0

                        Repeater {
                            model: root.labTabs
                            delegate: Item {
                                id: labTabBtn
                                required property var modelData
                                readonly property bool sel: root.activeMainTab === modelData.idx
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                scale: labTabMa.pressed ? 0.94 : 1.0
                                Behavior on scale {
                                    enabled: root.allowAnims
                                    NumberAnimation { duration: root.dur(170); easing.type: Easing.OutBack; easing.overshoot: 1.15 }
                                }

                                Row {
                                    anchors.centerIn: parent
                                    spacing: 6
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: labTabBtn.modelData.icon
                                        textFormat: Text.PlainText
                                        renderType: Text.QtRendering
                                        font.family: root.fMono
                                        font.pixelSize: 12
                                        color: labTabBtn.sel ? root.cOnAccent : root.cTextDim
                                    }
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: labTabBtn.modelData.title
                                        textFormat: Text.PlainText
                                        renderType: Text.QtRendering
                                        font.family: root.fDisplay
                                        font.pixelSize: 12
                                        font.bold: true
                                        color: labTabBtn.sel ? root.cOnAccent : root.cText
                                    }
                                }
                                MouseArea {
                                    id: labTabMa
                                    anchors.fill: parent
                                    hoverEnabled: false
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.selectMainTab(labTabBtn.modelData.idx)
                                }
                            }
                        }
                    }
                }

                // Tab 0: Hardware (Serial + Batteries + Split KB Layer)
                ColumnLayout {
                    visible: root.activeMainTab === 0
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 12

                // Serial monitor section
                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.minimumHeight: 260
                    radius: root.rad14
                    color: root.cCard; border.width: 1; border.color: root.serialConnected ? root.cSuccess : root.cBorder

                    ColumnLayout {
                        anchors.fill: parent; anchors.margins: 12; spacing: 8

                        RowLayout {
                            Layout.fillWidth: true; spacing: 6
                            Text {
                                text: "SERIAL"; textFormat: Text.PlainText
                                font.family: root.fMono; font.pixelSize: 10; font.bold: true; color: root.cAccent
                            }
                            Text {
                                Layout.fillWidth: true
                                text: root.ports.length > 0 ? root.selectedPort : "No /dev/ttyUSB* or /dev/ttyACM* detected"
                                textFormat: Text.PlainText
                                font.family: root.fMono; font.pixelSize: 10
                                color: root.ports.length > 0 ? root.cText : root.cTextDim
                                elide: Text.ElideRight
                            }
                            Repeater {
                                model: root.baudRates
                                delegate: Rectangle {
                                    id: baudChip
                                    required property int modelData
                                    Layout.preferredWidth: bTxt.implicitWidth + 10
                                    Layout.preferredHeight: 22
                                    radius: root.rad5
                                    color: root.baudRate === baudChip.modelData ? root.cAccent : root.cElevated
                                    Text {
                                        id: bTxt
                                        anchors.fill: parent
                                        horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                                        text: String(baudChip.modelData)
                                        textFormat: Text.PlainText
                                        font.family: root.fMono; font.pixelSize: 9; font.bold: true
                                        color: root.baudRate === baudChip.modelData ? root.cOnAccent : root.cTextDim
                                    }
                                    MouseArea {
                                        anchors.fill: parent; hoverEnabled: false; cursorShape: Qt.PointingHandCursor
                                        onClicked: root.selectBaud(baudChip.modelData)
                                    }
                                }
                            }
                            Rectangle {
                                Layout.preferredWidth: 68; Layout.preferredHeight: 24; radius: root.rad6
                                color: root.serialConnected ? root.cDanger : (root.ports.length > 0 ? root.cSuccess : root.cElevated)
                                Text {
                                    anchors.fill: parent
                                    horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                                    text: root.serialConnected ? "STOP" : "OPEN"
                                    textFormat: Text.PlainText
                                    font.family: root.fMono; font.pixelSize: 9; font.bold: true
                                    color: (root.serialConnected || root.ports.length > 0) ? "#FFFFFF" : root.cTextDim
                                }
                                MouseArea {
                                    anchors.fill: parent; hoverEnabled: false
                                    enabled: root.serialConnected || root.ports.length > 0
                                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    onClicked: root.serialConnected ? root.stopSerial() : root.startSerial()
                                }
                            }
                        }

                        // Port selector chips
                        Flow {
                            visible: root.ports.length > 0
                            Layout.fillWidth: true; spacing: 6
                            Repeater {
                                model: root.ports
                                delegate: Rectangle {
                                    id: portChip
                                    required property var modelData
                                    height: 22
                                    width: Math.min(280, ptT.implicitWidth + 12)
                                    radius: root.rad6
                                    color: root.selectedPort === portChip.modelData.path ? root.cAccent : root.cElevated
                                    Text {
                                        id: ptT
                                        anchors.fill: parent; anchors.leftMargin: 6; anchors.rightMargin: 6
                                        horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                                        text: portChip.modelData.label
                                        textFormat: Text.PlainText
                                        elide: Text.ElideRight
                                        font.family: root.fMono; font.pixelSize: 9
                                        color: root.selectedPort === portChip.modelData.path ? root.cOnAccent : root.cText
                                    }
                                    MouseArea {
                                        anchors.fill: parent; hoverEnabled: false; cursorShape: Qt.PointingHandCursor
                                        onClicked: root.selectPort(portChip.modelData.path)
                                    }
                                }
                            }
                        }

                        // Ленивый баннер uucp с клик-копированием команды
                        Loader {
                            Layout.fillWidth: true
                            Layout.preferredHeight: active ? 24 : 0
                            active: !root.inUucp
                            visible: active
                            sourceComponent: Component {
                                Rectangle {
                                    radius: root.rad6
                                    color: root.cWarningTint
                                    Text {
                                        anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8
                                        horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                                        text: "Hint: user not in 'uucp' group — click to copy: sudo usermod -aG uucp $USER"
                                        textFormat: Text.PlainText
                                        elide: Text.ElideRight
                                        font.family: root.fMono; font.pixelSize: 9; color: root.cWarning
                                    }
                                    MouseArea {
                                        anchors.fill: parent; hoverEnabled: false; cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            Quickshell.execDetached(["wl-copy", "--", "sudo usermod -aG uucp $USER"]);
                                            root.setStatus("Copied: sudo usermod -aG uucp $USER", true);
                                        }
                                    }
                                }
                            }
                        }

                        // Terminal output area (ListView + ListModel ring buffer, 60-144 FPS)
                        Rectangle {
                            Layout.fillWidth: true; Layout.fillHeight: true; radius: root.rad8
                            color: root.cTermBg
                            border.width: 1; border.color: root.cBorder

                            Text {
                                visible: serialModel.count === 0
                                anchors.top: parent.top; anchors.left: parent.left; anchors.margins: 8
                                text: "Serial output will stream here…"
                                textFormat: Text.PlainText
                                font.family: root.fMono; font.pixelSize: 10
                                color: root.cTextDim
                            }

                            ListView {
                                id: logList
                                anchors.fill: parent; anchors.margins: 8
                                clip: true
                                model: serialModel
                                reuseItems: true
                                cacheBuffer: 300
                                pixelAligned: true
                                boundsBehavior: Flickable.StopAtBounds
                                interactive: contentHeight > height
                                spacing: 1

                                delegate: Text {
                                    id: logLine
                                    required property string line
                                    required property bool isTx
                                    width: logList.width
                                    text: logLine.line
                                    textFormat: Text.PlainText
                                    wrapMode: Text.Wrap
                                    font.family: root.fMono
                                    font.pixelSize: 10
                                    color: logLine.isTx ? root.cAccent : root.cText
                                }
                            }
                        }

                        // TX & controls bar
                        RowLayout {
                            Layout.fillWidth: true; spacing: 6
                            TextField {
                                id: txField
                                Layout.fillWidth: true; Layout.preferredHeight: 28
                                placeholderText: "Send line to serial port…"
                                font.family: root.fMono; font.pixelSize: 10; color: root.cText; placeholderTextColor: root.cTextDim
                                selectByMouse: true
                                clip: true
                                background: Rectangle {
                                    radius: root.rad7; color: root.cElevated
                                    border.width: 1; border.color: txField.activeFocus ? root.cAccent : root.cBorder
                                }
                                onAccepted: root.sendSerial()
                                Keys.onEscapePressed: {
                                    txField.focus = false;
                                    keyCatcher.forceActiveFocus();
                                }
                                Keys.onUpPressed: {
                                    if (root._txHistory.length === 0) return;
                                    root._txHistIdx = (root._txHistIdx < 0) ? (root._txHistory.length - 1) : Math.max(0, root._txHistIdx - 1);
                                    txField.text = root._txHistory[root._txHistIdx];
                                }
                                Keys.onDownPressed: {
                                    if (root._txHistIdx < 0) return;
                                    if (root._txHistIdx >= root._txHistory.length - 1) {
                                        root._txHistIdx = -1;
                                        txField.text = "";
                                    } else {
                                        root._txHistIdx++;
                                        txField.text = root._txHistory[root._txHistIdx];
                                    }
                                }
                            }
                            Rectangle {
                                Layout.preferredWidth: 52; Layout.preferredHeight: 28; radius: root.rad7
                                color: root.cElevated; border.width: 1; border.color: root.cBorder
                                opacity: root.serialConnected ? 1.0 : 0.45
                                Text {
                                    anchors.fill: parent
                                    horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                                    text: "SEND"; textFormat: Text.PlainText
                                    font.family: root.fMono; font.pixelSize: 9; color: root.cText
                                }
                                MouseArea { anchors.fill: parent; hoverEnabled: false; cursorShape: Qt.PointingHandCursor; onClicked: root.sendSerial() }
                            }
                            Rectangle {
                                Layout.preferredWidth: 58; Layout.preferredHeight: 28; radius: root.rad7
                                color: root.autoScroll ? root.cAccent : root.cElevated
                                Text {
                                    anchors.fill: parent
                                    horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                                    text: root.autoScroll ? "AUTO" : "PAUSE"
                                    textFormat: Text.PlainText
                                    font.family: root.fMono; font.pixelSize: 9; font.bold: true
                                    color: root.autoScroll ? root.cOnAccent : root.cTextDim
                                }
                                MouseArea {
                                    anchors.fill: parent; hoverEnabled: false; cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.autoScroll = !root.autoScroll;
                                        if (root.autoScroll) logList.positionViewAtEnd();
                                    }
                                }
                            }
                            Rectangle {
                                Layout.preferredWidth: 48; Layout.preferredHeight: 28; radius: root.rad7
                                color: root.cElevated
                                opacity: serialModel.count > 0 ? 1.0 : 0.45
                                Text {
                                    anchors.fill: parent
                                    horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                                    text: "CLR"; textFormat: Text.PlainText
                                    font.family: root.fMono; font.pixelSize: 9; color: root.cTextDim
                                }
                                MouseArea { anchors.fill: parent; hoverEnabled: false; cursorShape: Qt.PointingHandCursor; onClicked: root.clearSerialLog() }
                            }
                            Rectangle {
                                Layout.preferredWidth: 48; Layout.preferredHeight: 28; radius: root.rad7
                                color: root.cElevated
                                opacity: serialModel.count > 0 ? 1.0 : 0.45
                                Text {
                                    anchors.fill: parent
                                    horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                                    text: "SAVE"; textFormat: Text.PlainText
                                    font.family: root.fMono; font.pixelSize: 9; color: root.cText
                                }
                                MouseArea { anchors.fill: parent; hoverEnabled: false; cursorShape: Qt.PointingHandCursor; onClicked: root.saveSerialLog() }
                            }
                        }
                    }
                }

                // Bottom row: Batteries + Keyboard Layer
                RowLayout {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 150
                    spacing: 10

                    // Batteries card
                    Rectangle {
                        Layout.fillWidth: true; Layout.fillHeight: true; radius: root.rad14
                        color: root.cCard; border.width: 1; border.color: root.cBorder
                        ColumnLayout {
                            anchors.fill: parent; anchors.margins: 12; spacing: 6
                            Text {
                                text: "WIRELESS & SYSTEM BATTERIES (" + root.batteries.length + ")"
                                textFormat: Text.PlainText
                                font.family: root.fMono; font.pixelSize: 9; font.bold: true; color: root.cAccent
                            }
                            Text {
                                visible: root.batteries.length === 0
                                Layout.fillWidth: true; Layout.fillHeight: true
                                horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                                text: "No batteries detected"
                                textFormat: Text.PlainText
                                font.family: root.fMono; font.pixelSize: 10; color: root.cTextDim
                            }
                            Flickable {
                                visible: root.batteries.length > 0
                                Layout.fillWidth: true; Layout.fillHeight: true; clip: true
                                contentHeight: batCol.implicitHeight
                                pixelAligned: true
                                boundsBehavior: Flickable.StopAtBounds
                                interactive: contentHeight > height
                                ColumnLayout {
                                    id: batCol; width: parent.width; spacing: 5
                                    Repeater {
                                        model: root.batteries
                                        delegate: RowLayout {
                                            id: batRow
                                            required property var modelData
                                            readonly property int pct: Math.max(0, Math.min(100, Number(modelData.percent) || 0))
                                            Layout.fillWidth: true; spacing: 8
                                            Text {
                                                text: root.batKindIcons[batRow.modelData.kind] || "󰁹"
                                                textFormat: Text.PlainText
                                                font.family: root.fMono; font.pixelSize: 13; color: root.cAccent
                                            }
                                            Text {
                                                Layout.fillWidth: true
                                                text: batRow.modelData.name
                                                textFormat: Text.PlainText
                                                font.family: root.fDisplay; font.pixelSize: 11; color: root.cText
                                                elide: Text.ElideRight
                                            }
                                            Rectangle {
                                                Layout.preferredWidth: 60; Layout.preferredHeight: 6; radius: 3
                                                color: root.cBatTrackBg
                                                Rectangle {
                                                    width: Math.max(2, Math.round(parent.width * (batRow.pct / 100.0)))
                                                    height: parent.height; radius: 3
                                                    color: batRow.pct <= 20 ? root.cDanger : root.cSuccess
                                                }
                                            }
                                            Text {
                                                text: batRow.pct + "%"
                                                textFormat: Text.PlainText
                                                font.family: root.fMono; font.pixelSize: 10; font.bold: true; color: root.cText
                                                Layout.preferredWidth: 34; horizontalAlignment: Text.AlignRight
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Keyboard Layer indicator
                    Rectangle {
                        Layout.preferredWidth: 230; Layout.fillHeight: true; radius: root.rad14
                        color: root.cCard; border.width: 1; border.color: root.cBorder
                        ColumnLayout {
                            anchors.fill: parent; anchors.margins: 12; spacing: 6
                            Text {
                                text: "SPLIT KB LAYER"
                                textFormat: Text.PlainText
                                font.family: root.fMono; font.pixelSize: 9; font.bold: true; color: root.cAccent
                            }
                            Item { Layout.fillHeight: true }
                            Text {
                                Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter
                                text: root.kbLayerText !== "" ? root.kbLayerText : "Not connected"
                                textFormat: Text.PlainText
                                font.family: root.fMono; font.pixelSize: 13; font.bold: true
                                color: root.kbLayerText !== "" ? root.cSuccess : root.cTextDim
                                elide: Text.ElideRight
                            }
                            Text {
                                Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap
                                text: "~/.cache/devx-kb-layer\n(text or {\"layer\":\"NAV\"})"
                                textFormat: Text.PlainText
                                font.family: root.fMono; font.pixelSize: 9; color: root.cTextDim
                            }
                            Item { Layout.fillHeight: true }
                        }
                    }
                }
                } // end Tab 0: Hardware

                // Tab 1: Radio & Embedded (strictly lazy Loader: 0% idle CPU/RAM when closed or inactive)
                Loader {
                    id: radioLabLoader
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    active: root.overlayVisible && root.activeMainTab === 1
                    visible: active
                    sourceComponent: Component {
                        RadioLab_UI {
                            host: root
                            keyFocusTarget: keyCatcher
                        }
                    }
                }

                Text {
                    visible: root.statusText !== ""
                    Layout.fillWidth: true; elide: Text.ElideRight
                    text: root.statusText
                    textFormat: Text.PlainText
                    font.family: root.fMono; font.pixelSize: 10; color: root.cTextDim
                    MouseArea {
                        anchors.fill: parent; hoverEnabled: false; cursorShape: Qt.PointingHandCursor
                        onClicked: Quickshell.execDetached(["wl-copy", "--", root.statusText])
                    }
                }
            }
        }
    }
}
