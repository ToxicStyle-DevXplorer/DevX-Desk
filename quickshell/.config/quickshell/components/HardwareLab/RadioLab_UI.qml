pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import "../../theme"

Item {
    id: radioRoot

    required property var host
    required property var keyFocusTarget

    readonly property bool allowAnims: !Theme.uiPerfMode && !Theme.uiReduceMotion
    readonly property int maxLogLines: 450
    readonly property var baudList: [9600, 115200, 460800, 921600]
    readonly property var flashOffsets: ["0x0", "0x1000", "0x10000"]
    readonly property var modeMeta: [
        { idx: 0, icon: "󰆍", title: "Serial COM" },
        { idx: 1, icon: "󰍛", title: "ESP32 Flash" },
        { idx: 2, icon: "󰖩", title: "LoRa / Meshtastic" },
        { idx: 3, icon: "󰐻", title: "RTL-SDR" }
    ]

    property int activeMode: 0          // 0=Serial COM, 1=ESP32 Flash, 2=LoRa/Meshtastic, 3=RTL-SDR
    property var portList: []           // [{ dev, name, accessible }]
    property string selectedDev: ""
    property int baudRate: 115200
    property string binPath: ""
    property string flashOffset: "0x0"
    property string sdrFreq: ""
    property bool autoScroll: true
    property bool sessionActive: false
    property bool portMenuOpen: false
    property bool isDragHover: false
    property bool _userStopped: false
    property string _pendingCopyText: ""
    property var _rxQueue: []
    property var _txHistory: []
    property int _txHistIdx: -1

    readonly property color cInfo: host.sty.info
    readonly property color cAccent14: Qt.alpha(host.cAccent, 0.14)
    readonly property color cDanger14: Qt.alpha(host.cDanger, 0.14)
    readonly property color cSuccess14: Qt.alpha(host.cSuccess, 0.14)
    readonly property color cInfo14: Qt.alpha(cInfo, 0.14)

    readonly property string selectedPortLabel: {
        if (selectedDev === "") return "No COM ports detected";
        for (let i = 0; i < portList.length; i++) {
            const p = portList[i];
            if (p && p.dev === selectedDev) {
                return p.dev + (p.name && p.name !== "" ? (" · " + p.name) : "");
            }
        }
        return selectedDev;
    }

    function classifyLine(raw: string): string {
        const s = (raw || "").trim();
        if (s === "") return "RX";
        if (s.indexOf("[ERR]") === 0 || s.indexOf("[SERIAL ERROR") === 0 || s.indexOf("[PERMISSION DENIED") === 0
            || s.indexOf("Error:") >= 0 || s.indexOf("ERROR") === 0 || s.indexOf("Fatal error") >= 0
            || s.indexOf("Traceback") === 0 || s.indexOf("Exception:") >= 0) {
            return "ERR";
        }
        if (s.indexOf("[OK]") === 0 || s.charAt(0) === "{"
            || (activeMode === 2 && (s.indexOf("Received") >= 0 || s.indexOf("packet") >= 0 || s.indexOf("fromId") >= 0 || s.indexOf("text:") >= 0))
            || (activeMode === 3 && (s.indexOf("\"model\"") >= 0 || s.indexOf("time") >= 0))) {
            return "PKT";
        }
        if (s.indexOf("[INFO]") === 0 || s.indexOf("[CONNECTED") === 0 || s.indexOf("[DISCONNECTED") === 0 || s.indexOf("[CLOSED]") === 0) {
            return "SYS";
        }
        return "RX";
    }

    function appendImmediate(kind: string, textLine: string): void {
        logModel.append({ kind: kind, line: textLine });
        if (logModel.count > maxLogLines) {
            logModel.remove(0, logModel.count - maxLogLines);
        }
        if (autoScroll) radioLogView.positionViewAtEnd();
    }

    function flushQueue(): void {
        if (_rxQueue.length === 0) return;
        const batch = _rxQueue;
        _rxQueue = [];
        const startIdx = batch.length > maxLogLines ? (batch.length - maxLogLines) : 0;
        for (let i = startIdx; i < batch.length; i++) {
            const txt = batch[i];
            logModel.append({ kind: classifyLine(txt), line: txt });
        }
        if (logModel.count > maxLogLines) {
            logModel.remove(0, logModel.count - maxLogLines);
        }
        if (autoScroll) radioLogView.positionViewAtEnd();
    }

    function refreshPorts(): void {
        if (portListProc.running) return;
        portListProc.command = [radioRoot.host.helperPath, "--serial-list"];
        portListProc.running = true;
    }

    function stopSession(): void {
        _userStopped = true;
        rxFlushTimer.stop();
        flushQueue();
        if (streamProc.running) {
            streamProc.running = false;
        }
        sessionActive = false;
    }

    function startSession(extraArg: string): void {
        if (streamProc.running) stopSession();
        _userStopped = false;
        portMenuOpen = false;

        let cmd = [];
        let needsStdin = false;

        if (activeMode === 0) {
            if (selectedDev === "") {
                appendImmediate("ERR", "[ERR] Select a COM port first (click ↻ to rescan)");
                return;
            }
            cmd = [host.helperPath, "--serial-monitor", selectedDev, String(baudRate)];
            needsStdin = true;
        } else if (activeMode === 1) {
            if (selectedDev === "") {
                appendImmediate("ERR", "[ERR] Select an ESP32 COM port before flashing");
                return;
            }
            const cleanBin = binPath.trim();
            if (cleanBin === "") {
                appendImmediate("ERR", "[ERR] Specify or drag & drop a .bin firmware file");
                return;
            }
            cmd = [host.helperPath, "--esp-flash", selectedDev, String(baudRate), cleanBin, flashOffset];
            needsStdin = false;
        } else if (activeMode === 2) {
            cmd = [host.helperPath, "--radio-listen", "meshtastic"];
            if (extraArg !== "") cmd.push(extraArg);
            else if (selectedDev !== "") cmd.push(selectedDev);
            needsStdin = false;
        } else if (activeMode === 3) {
            cmd = [host.helperPath, "--radio-listen", "rtlsdr"];
            if (extraArg !== "") cmd.push(extraArg);
            else if (sdrFreq.trim() !== "") cmd.push(sdrFreq.trim());
            needsStdin = false;
        }

        streamProc.command = cmd;
        streamProc.stdinEnabled = needsStdin;
        streamProc.running = true;
        sessionActive = true;
    }

    function selectMode(idx: int): void {
        if (activeMode === idx) return;
        if (sessionActive) stopSession();
        activeMode = idx;
        portMenuOpen = false;
        if (idx === 1 && baudRate === 9600) {
            baudRate = 460800;
        }
    }

    function sendCommand(): void {
        if (activeMode !== 0 || !streamProc.running) {
            appendImmediate("ERR", "[ERR] Connect to a COM port in Serial COM mode to transmit");
            return;
        }
        const txt = txInput.text;
        if (txt.length === 0) return;
        streamProc.write(txt + "\n");
        appendImmediate("TX", txt);
        if (_txHistory.length === 0 || _txHistory[_txHistory.length - 1] !== txt) {
            _txHistory.push(txt);
            if (_txHistory.length > 15) _txHistory.shift();
        }
        _txHistIdx = -1;
        txInput.text = "";
    }

    function clearLog(): void {
        rxFlushTimer.stop();
        _rxQueue = [];
        logModel.clear();
        host.setStatus("Radio log cleared", true);
    }

    function copyLog(): void {
        flushQueue();
        if (logModel.count === 0) return;
        let out = new Array(logModel.count);
        for (let i = 0; i < logModel.count; i++) {
            const row = logModel.get(i);
            out[i] = "[" + row.kind + "] " + row.line;
        }
        _pendingCopyText = out.join("\n") + "\n";
        if (copyProc.running) copyProc.running = false;
        copyProc.stdinEnabled = true;
        copyProc.running = true;
    }

    function decodeDroppedUrl(urlObj: var): string {
        let s = String(urlObj || "");
        if (s.indexOf("file://") === 0) {
            s = decodeURIComponent(s.slice(7));
        }
        return s.trim();
    }

    Component.onCompleted: refreshPorts()

    Component.onDestruction: {
        rxFlushTimer.stop();
        if (streamProc.running) streamProc.running = false;
        if (portListProc.running) portListProc.running = false;
        if (copyProc.running) copyProc.running = false;
        sessionActive = false;
    }

    ListModel { id: logModel }

    Timer {
        id: rxFlushTimer
        interval: 33
        repeat: false
        onTriggered: radioRoot.flushQueue()
    }

    Process {
        id: portListProc
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const parsed = JSON.parse((text || "").trim() || "{}");
                    const list = Array.isArray(parsed.ports) ? parsed.ports : [];
                    radioRoot.portList = list;
                    if (!radioRoot.sessionActive) {
                        let found = false;
                        for (let i = 0; i < list.length; i++) {
                            if (list[i] && list[i].dev === radioRoot.selectedDev) {
                                found = true;
                                break;
                            }
                        }
                        if (!found) {
                            radioRoot.selectedDev = (list.length > 0 && list[0]) ? list[0].dev : "";
                        }
                    }
                } catch (e) {
                    radioRoot.appendImmediate("ERR", "[ERR] Failed to parse --serial-list output");
                }
            }
        }
    }

    Process {
        id: streamProc
        stdinEnabled: false
        stdout: SplitParser {
            onRead: (line) => {
                radioRoot._rxQueue.push(line);
                if (!rxFlushTimer.running) rxFlushTimer.start();
            }
        }
        onExited: (exitCode) => {
            rxFlushTimer.stop();
            radioRoot.flushQueue();
            radioRoot.sessionActive = false;
            if (!radioRoot._userStopped && exitCode !== 0 && radioRoot.host.overlayVisible) {
                radioRoot.host.setStatus("Radio process exited (" + exitCode + ")", true);
            }
        }
    }

    Process {
        id: copyProc
        command: ["wl-copy"]
        stdinEnabled: true
        onStarted: {
            if (radioRoot._pendingCopyText !== "") {
                write(radioRoot._pendingCopyText);
                radioRoot._pendingCopyText = "";
            }
            stdinEnabled = false;
        }
        onExited: (exitCode) => {
            if (exitCode === 0) radioRoot.host.setStatus("Copied log to clipboard", true);
        }
    }

    // Drag & Drop .bin firmware directly onto panel
    DropArea {
        id: binDropArea
        anchors.fill: parent
        z: 50
        onEntered: (drag) => {
            if (drag.hasUrls) {
                radioRoot.isDragHover = true;
                drag.acceptProposedAction();
            }
        }
        onExited: radioRoot.isDragHover = false
        onDropped: (drop) => {
            radioRoot.isDragHover = false;
            if (!drop.hasUrls || drop.urls.length === 0) return;
            const path = radioRoot.decodeDroppedUrl(drop.urls[0]);
            if (path === "") return;
            radioRoot.binPath = path;
            if (radioRoot.activeMode !== 1) radioRoot.selectMode(1);
            radioRoot.appendImmediate("SYS", "[INFO] Loaded firmware: " + path);
            radioRoot.host.setStatus("Firmware selected: " + path.split("/").pop(), true);
        }
    }

    // Drag overlay visual indicator
    Rectangle {
        visible: radioRoot.isDragHover
        anchors.fill: parent
        z: 45
        radius: radioRoot.host.rad14
        color: radioRoot.cAccent14
        border.width: 2
        border.color: radioRoot.host.cAccent

        Text {
            anchors.centerIn: parent
            text: "󰍛  Drop .bin firmware here to flash ESP32"
            textFormat: Text.PlainText
            renderType: Text.QtRendering
            font.family: radioRoot.host.fDisplay
            font.pixelSize: radioRoot.host.fs(14)
            font.bold: true
            color: radioRoot.host.cAccent
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 10

        // 1. Mode Switcher (Serial COM | ESP32 Flash | LoRa / Meshtastic | RTL-SDR) with GPU iOS capsule
        Rectangle {
            id: modeTrack
            Layout.fillWidth: true
            Layout.preferredHeight: 36
            radius: radioRoot.host.rad10
            color: radioRoot.host.cCard
            border.width: 1
            border.color: radioRoot.host.cBorder

            readonly property real innerW: Math.max(4, width - 6)
            readonly property real slotW: innerW / 4.0

            Rectangle {
                y: 3
                height: parent.height - 6
                width: Math.max(0, modeTrack.slotW)
                radius: radioRoot.host.rad8
                color: radioRoot.host.cAccent
                transform: Translate {
                    x: 3 + radioRoot.activeMode * modeTrack.slotW
                    Behavior on x {
                        enabled: radioRoot.allowAnims
                        NumberAnimation {
                            duration: radioRoot.host.dur(230)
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
                    model: radioRoot.modeMeta
                    delegate: Item {
                        id: mBtn
                        required property var modelData
                        readonly property bool sel: radioRoot.activeMode === modelData.idx
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        scale: mBtnMa.pressed ? 0.94 : 1.0
                        Behavior on scale {
                            enabled: radioRoot.allowAnims
                            NumberAnimation { duration: radioRoot.host.dur(170); easing.type: Easing.OutBack; easing.overshoot: 1.15 }
                        }

                        Row {
                            anchors.centerIn: parent
                            spacing: 5
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: mBtn.modelData.icon
                                textFormat: Text.PlainText
                                renderType: Text.QtRendering
                                font.family: radioRoot.host.fMono
                                font.pixelSize: 11
                                color: mBtn.sel ? radioRoot.host.cOnAccent : radioRoot.host.cTextDim
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: mBtn.modelData.title
                                textFormat: Text.PlainText
                                renderType: Text.QtRendering
                                font.family: radioRoot.host.fMono
                                font.pixelSize: 10
                                font.bold: mBtn.sel
                                color: mBtn.sel ? radioRoot.host.cOnAccent : radioRoot.host.cText
                            }
                        }

                        MouseArea {
                            id: mBtnMa
                            anchors.fill: parent
                            hoverEnabled: false
                            cursorShape: Qt.PointingHandCursor
                            onClicked: radioRoot.selectMode(mBtn.modelData.idx)
                        }
                    }
                }
            }
        }

        // 2. Top Controls Card (COM port dropdown, refresh, baud, Connect/Disconnect, log actions)
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: ctrlCol.implicitHeight + 18
            radius: radioRoot.host.rad14
            color: radioRoot.host.cCard
            border.width: 1
            border.color: radioRoot.sessionActive ? radioRoot.host.cSuccess : radioRoot.host.cBorder
            z: 10

            ColumnLayout {
                id: ctrlCol
                anchors.fill: parent
                anchors.margins: 9
                spacing: 8

                // Row A: COM port dropdown + refresh + baud rates + Connect/Disconnect
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    // COM Port Dropdown Trigger (hidden in RTL-SDR mode; replaced by optional freq input)
                    Rectangle {
                        id: portDropdownBtn
                        visible: radioRoot.activeMode !== 3
                        Layout.fillWidth: true
                        Layout.preferredHeight: 30
                        radius: radioRoot.host.rad8
                        color: radioRoot.host.cElevated
                        border.width: 1
                        border.color: radioRoot.portMenuOpen ? radioRoot.host.cAccent : radioRoot.host.cBorder
                        scale: pdMa.pressed ? 0.98 : 1.0
                        Behavior on scale { enabled: radioRoot.allowAnims; NumberAnimation { duration: radioRoot.host.dur(140); easing.type: Easing.OutBack } }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 8
                            spacing: 6

                            Text {
                                text: "󰚦"
                                textFormat: Text.PlainText
                                renderType: Text.QtRendering
                                font.family: radioRoot.host.fMono
                                font.pixelSize: 11
                                color: radioRoot.selectedDev !== "" ? radioRoot.host.cAccent : radioRoot.host.cTextDim
                            }
                            Text {
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                                text: radioRoot.selectedPortLabel
                                textFormat: Text.PlainText
                                renderType: Text.QtRendering
                                font.family: radioRoot.host.fMono
                                font.pixelSize: 10
                                color: radioRoot.selectedDev !== "" ? radioRoot.host.cText : radioRoot.host.cTextDim
                            }
                            Text {
                                text: radioRoot.portMenuOpen ? "▴" : "▾"
                                textFormat: Text.PlainText
                                renderType: Text.QtRendering
                                font.family: radioRoot.host.fMono
                                font.pixelSize: 10
                                color: radioRoot.host.cTextDim
                            }
                        }

                        MouseArea {
                            id: pdMa
                            anchors.fill: parent
                            hoverEnabled: false
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                radioRoot.portMenuOpen = !radioRoot.portMenuOpen;
                                if (radioRoot.portMenuOpen) radioRoot.refreshPorts();
                            }
                        }

                        // Inline dropdown popup menu
                        Rectangle {
                            visible: radioRoot.portMenuOpen
                            anchors.top: parent.bottom
                            anchors.topMargin: 4
                            anchors.left: parent.left
                            anchors.right: parent.right
                            height: Math.min(180, portDropCol.implicitHeight + 10)
                            radius: radioRoot.host.rad8
                            color: radioRoot.host.cPanelBg
                            border.width: 1
                            border.color: radioRoot.host.cAccent
                            z: 30
                            clip: true

                            Flickable {
                                anchors.fill: parent
                                anchors.margins: 5
                                contentHeight: portDropCol.implicitHeight
                                clip: true
                                boundsBehavior: Flickable.StopAtBounds

                                ColumnLayout {
                                    id: portDropCol
                                    width: parent.width
                                    spacing: 4

                                    Text {
                                        visible: radioRoot.portList.length === 0
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 26
                                        horizontalAlignment: Text.AlignHCenter
                                        verticalAlignment: Text.AlignVCenter
                                        text: "No /dev/ttyUSB* or /dev/ttyACM* devices"
                                        textFormat: Text.PlainText
                                        renderType: Text.QtRendering
                                        font.family: radioRoot.host.fMono
                                        font.pixelSize: 10
                                        color: radioRoot.host.cTextDim
                                    }

                                    Repeater {
                                        model: radioRoot.portList
                                        delegate: Rectangle {
                                            id: pOpt
                                            required property var modelData
                                            readonly property bool isSel: radioRoot.selectedDev === modelData.dev
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: 28
                                            radius: radioRoot.host.rad6
                                            color: isSel ? radioRoot.host.cAccent : (pOptMa.containsMouse ? radioRoot.host.cElevated : "transparent")

                                            RowLayout {
                                                anchors.fill: parent
                                                anchors.leftMargin: 8
                                                anchors.rightMargin: 8
                                                spacing: 6
                                                Text {
                                                    text: pOpt.modelData.dev
                                                    textFormat: Text.PlainText
                                                    renderType: Text.QtRendering
                                                    font.family: radioRoot.host.fMono
                                                    font.pixelSize: 10
                                                    font.bold: true
                                                    color: pOpt.isSel ? radioRoot.host.cOnAccent : radioRoot.host.cAccent
                                                }
                                                Text {
                                                    Layout.fillWidth: true
                                                    elide: Text.ElideRight
                                                    text: pOpt.modelData.name || ""
                                                    textFormat: Text.PlainText
                                                    renderType: Text.QtRendering
                                                    font.family: radioRoot.host.fMono
                                                    font.pixelSize: 10
                                                    color: pOpt.isSel ? radioRoot.host.cOnAccent : radioRoot.host.cText
                                                }
                                            }
                                            MouseArea {
                                                id: pOptMa
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    radioRoot.selectedDev = pOpt.modelData.dev;
                                                    radioRoot.portMenuOpen = false;
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // RTL-SDR optional frequency field (mode 3)
                    TextField {
                        id: sdrFreqField
                        visible: radioRoot.activeMode === 3
                        Layout.fillWidth: true
                        Layout.preferredHeight: 30
                        text: radioRoot.sdrFreq
                        onTextEdited: radioRoot.sdrFreq = text
                        placeholderText: "Frequency (optional, e.g. 433.92M or 868M)…"
                        font.family: radioRoot.host.fMono
                        font.pixelSize: 10
                        color: radioRoot.host.cText
                        placeholderTextColor: radioRoot.host.cTextDim
                        selectByMouse: true
                        clip: true
                        background: Rectangle {
                            radius: radioRoot.host.rad8
                            color: radioRoot.host.cElevated
                            border.width: 1
                            border.color: sdrFreqField.activeFocus ? radioRoot.host.cAccent : radioRoot.host.cBorder
                        }
                        Keys.onEscapePressed: {
                            focus = false;
                            if (radioRoot.keyFocusTarget) radioRoot.keyFocusTarget.forceActiveFocus();
                        }
                    }

                    // Refresh ports button (↻)
                    Rectangle {
                        visible: radioRoot.activeMode !== 3
                        Layout.preferredWidth: 30
                        Layout.preferredHeight: 30
                        radius: radioRoot.host.rad8
                        color: radioRoot.host.cElevated
                        border.width: 1
                        border.color: refMa.containsMouse ? radioRoot.host.cAccent : radioRoot.host.cBorder
                        opacity: portListProc.running ? 0.5 : 1.0
                        scale: refMa.pressed ? 0.92 : 1.0
                        Behavior on scale { enabled: radioRoot.allowAnims; NumberAnimation { duration: radioRoot.host.dur(170); easing.type: Easing.OutBack; easing.overshoot: 1.15 } }

                        Text {
                            anchors.centerIn: parent
                            text: "↻"
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: radioRoot.host.fMono
                            font.pixelSize: 13
                            font.bold: true
                            color: radioRoot.host.cText
                        }
                        MouseArea {
                            id: refMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: radioRoot.refreshPorts()
                        }
                    }

                    // Quick rtl_test button in RTL-SDR mode
                    Rectangle {
                        visible: radioRoot.activeMode === 3
                        Layout.preferredHeight: 30
                        Layout.preferredWidth: Math.ceil(rtlTestTxt.implicitWidth) + 16
                        radius: radioRoot.host.rad8
                        color: radioRoot.host.cElevated
                        border.width: 1
                        border.color: rtlTestMa.containsMouse ? radioRoot.host.cAccent : radioRoot.host.cBorder
                        scale: rtlTestMa.pressed ? 0.94 : 1.0
                        Behavior on scale { enabled: radioRoot.allowAnims; NumberAnimation { duration: radioRoot.host.dur(170); easing.type: Easing.OutBack; easing.overshoot: 1.15 } }

                        Text {
                            id: rtlTestTxt
                            anchors.centerIn: parent
                            text: "Test Tuner"
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: radioRoot.host.fMono
                            font.pixelSize: 10
                            font.bold: true
                            color: radioRoot.host.cText
                        }
                        MouseArea {
                            id: rtlTestMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: radioRoot.startSession("test")
                        }
                    }

                    // Quick --info button in Meshtastic mode
                    Rectangle {
                        visible: radioRoot.activeMode === 2
                        Layout.preferredHeight: 30
                        Layout.preferredWidth: Math.ceil(meshInfoTxt.implicitWidth) + 16
                        radius: radioRoot.host.rad8
                        color: radioRoot.host.cElevated
                        border.width: 1
                        border.color: meshInfoMa.containsMouse ? radioRoot.host.cAccent : radioRoot.host.cBorder
                        scale: meshInfoMa.pressed ? 0.94 : 1.0
                        Behavior on scale { enabled: radioRoot.allowAnims; NumberAnimation { duration: radioRoot.host.dur(170); easing.type: Easing.OutBack; easing.overshoot: 1.15 } }

                        Text {
                            id: meshInfoTxt
                            anchors.centerIn: parent
                            text: "Node Info"
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: radioRoot.host.fMono
                            font.pixelSize: 10
                            font.bold: true
                            color: radioRoot.host.cText
                        }
                        MouseArea {
                            id: meshInfoMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: radioRoot.startSession("--info")
                        }
                    }

                    // Primary Connect / Disconnect (or Flash / Abort) button
                    Rectangle {
                        Layout.preferredHeight: 30
                        Layout.preferredWidth: Math.max(92, Math.ceil(connTxt.implicitWidth) + 22)
                        radius: radioRoot.host.rad8
                        color: radioRoot.sessionActive ? radioRoot.host.cDanger : radioRoot.host.cSuccess
                        scale: connMa.pressed ? 0.94 : 1.0
                        Behavior on scale { enabled: radioRoot.allowAnims; NumberAnimation { duration: radioRoot.host.dur(170); easing.type: Easing.OutBack; easing.overshoot: 1.15 } }
                        Behavior on color { enabled: radioRoot.allowAnims; ColorAnimation { duration: radioRoot.host.dur(140) } }

                        Text {
                            id: connTxt
                            anchors.centerIn: parent
                            text: radioRoot.sessionActive
                                  ? (radioRoot.activeMode === 1 ? "Abort" : "Disconnect")
                                  : (radioRoot.activeMode === 1 ? "Flash" : "Connect")
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: radioRoot.host.fMono
                            font.pixelSize: 10
                            font.bold: true
                            color: "#FFFFFF"
                        }
                        MouseArea {
                            id: connMa
                            anchors.fill: parent
                            hoverEnabled: false
                            cursorShape: Qt.PointingHandCursor
                            onClicked: radioRoot.sessionActive ? radioRoot.stopSession() : radioRoot.startSession("")
                        }
                    }
                }

                // Row B: Baud selector (for Serial & ESP32) + Log utility actions
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Text {
                        visible: radioRoot.activeMode === 0 || radioRoot.activeMode === 1
                        text: "BAUD"
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        font.family: radioRoot.host.fMono
                        font.pixelSize: 9
                        font.bold: true
                        color: radioRoot.host.cTextDim
                    }

                    Repeater {
                        model: (radioRoot.activeMode === 0 || radioRoot.activeMode === 1) ? radioRoot.baudList : []
                        delegate: Rectangle {
                            id: bChip
                            required property int modelData
                            readonly property bool sel: radioRoot.baudRate === modelData
                            Layout.preferredHeight: 24
                            Layout.preferredWidth: Math.ceil(bChipTxt.implicitWidth) + 14
                            radius: radioRoot.host.rad6
                            color: sel ? radioRoot.host.cAccent : radioRoot.host.cElevated
                            border.width: 1
                            border.color: sel ? radioRoot.host.cAccent : radioRoot.host.cBorder
                            scale: bChipMa.pressed ? 0.94 : 1.0
                            Behavior on scale { enabled: radioRoot.allowAnims; NumberAnimation { duration: radioRoot.host.dur(160); easing.type: Easing.OutBack } }

                            Text {
                                id: bChipTxt
                                anchors.centerIn: parent
                                text: String(bChip.modelData)
                                textFormat: Text.PlainText
                                renderType: Text.QtRendering
                                font.family: radioRoot.host.fMono
                                font.pixelSize: 9
                                font.bold: bChip.sel
                                color: bChip.sel ? radioRoot.host.cOnAccent : radioRoot.host.cTextDim
                            }
                            MouseArea {
                                id: bChipMa
                                anchors.fill: parent
                                hoverEnabled: false
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    radioRoot.baudRate = bChip.modelData;
                                    if (radioRoot.activeMode === 0 && radioRoot.sessionActive) {
                                        radioRoot.stopSession();
                                        radioRoot.startSession("");
                                    }
                                }
                            }
                        }
                    }

                    Item { Layout.fillWidth: true }

                    // Auto-scroll toggle
                    Rectangle {
                        Layout.preferredHeight: 24
                        Layout.preferredWidth: Math.ceil(autoTxt.implicitWidth) + 14
                        radius: radioRoot.host.rad6
                        color: radioRoot.autoScroll ? radioRoot.host.cAccent : radioRoot.host.cElevated
                        border.width: 1
                        border.color: radioRoot.autoScroll ? radioRoot.host.cAccent : radioRoot.host.cBorder
                        scale: autoMa.pressed ? 0.94 : 1.0
                        Behavior on scale { enabled: radioRoot.allowAnims; NumberAnimation { duration: radioRoot.host.dur(160); easing.type: Easing.OutBack } }

                        Text {
                            id: autoTxt
                            anchors.centerIn: parent
                            text: radioRoot.autoScroll ? "Auto-scroll ON" : "Auto-scroll OFF"
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: radioRoot.host.fMono
                            font.pixelSize: 9
                            font.bold: radioRoot.autoScroll
                            color: radioRoot.autoScroll ? radioRoot.host.cOnAccent : radioRoot.host.cTextDim
                        }
                        MouseArea {
                            id: autoMa
                            anchors.fill: parent
                            hoverEnabled: false
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                radioRoot.autoScroll = !radioRoot.autoScroll;
                                if (radioRoot.autoScroll) radioLogView.positionViewAtEnd();
                            }
                        }
                    }

                    // Copy log button
                    Rectangle {
                        Layout.preferredHeight: 24
                        Layout.preferredWidth: Math.ceil(cpTxt.implicitWidth) + 14
                        radius: radioRoot.host.rad6
                        color: radioRoot.host.cElevated
                        border.width: 1
                        border.color: cpMa.containsMouse ? radioRoot.host.cAccent : radioRoot.host.cBorder
                        opacity: logModel.count > 0 ? 1.0 : 0.45
                        scale: cpMa.pressed ? 0.94 : 1.0
                        Behavior on scale { enabled: radioRoot.allowAnims; NumberAnimation { duration: radioRoot.host.dur(160); easing.type: Easing.OutBack } }

                        Text {
                            id: cpTxt
                            anchors.centerIn: parent
                            text: "Copy log"
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: radioRoot.host.fMono
                            font.pixelSize: 9
                            color: radioRoot.host.cText
                        }
                        MouseArea {
                            id: cpMa
                            anchors.fill: parent
                            hoverEnabled: true
                            enabled: logModel.count > 0
                            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: radioRoot.copyLog()
                        }
                    }

                    // Clear log button
                    Rectangle {
                        Layout.preferredHeight: 24
                        Layout.preferredWidth: Math.ceil(clrTxt.implicitWidth) + 14
                        radius: radioRoot.host.rad6
                        color: radioRoot.host.cElevated
                        border.width: 1
                        border.color: clrMa.containsMouse ? radioRoot.host.cDanger : radioRoot.host.cBorder
                        opacity: logModel.count > 0 ? 1.0 : 0.45
                        scale: clrMa.pressed ? 0.94 : 1.0
                        Behavior on scale { enabled: radioRoot.allowAnims; NumberAnimation { duration: radioRoot.host.dur(160); easing.type: Easing.OutBack } }

                        Text {
                            id: clrTxt
                            anchors.centerIn: parent
                            text: "Clear log"
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: radioRoot.host.fMono
                            font.pixelSize: 9
                            color: clrMa.containsMouse ? radioRoot.host.cDanger : radioRoot.host.cTextDim
                        }
                        MouseArea {
                            id: clrMa
                            anchors.fill: parent
                            hoverEnabled: true
                            enabled: logModel.count > 0
                            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: radioRoot.clearLog()
                        }
                    }
                }

                // Row C: ESP32 Firmware path & offset (visible ONLY in ESP32 Flash mode)
                RowLayout {
                    visible: radioRoot.activeMode === 1
                    Layout.fillWidth: true
                    spacing: 6

                    TextField {
                        id: binPathField
                        Layout.fillWidth: true
                        Layout.preferredHeight: 30
                        text: radioRoot.binPath
                        onTextEdited: radioRoot.binPath = text
                        placeholderText: "Path to firmware .bin (or Drag & Drop .bin onto panel)…"
                        font.family: radioRoot.host.fMono
                        font.pixelSize: 10
                        color: radioRoot.host.cText
                        placeholderTextColor: radioRoot.host.cTextDim
                        selectByMouse: true
                        clip: true
                        background: Rectangle {
                            radius: radioRoot.host.rad8
                            color: radioRoot.host.cElevated
                            border.width: 1
                            border.color: binPathField.activeFocus ? radioRoot.host.cAccent : radioRoot.host.cBorder
                        }
                        onAccepted: radioRoot.startSession("")
                        Keys.onEscapePressed: {
                            focus = false;
                            if (radioRoot.keyFocusTarget) radioRoot.keyFocusTarget.forceActiveFocus();
                        }
                    }

                    Repeater {
                        model: radioRoot.flashOffsets
                        delegate: Rectangle {
                            id: offChip
                            required property string modelData
                            readonly property bool sel: radioRoot.flashOffset === modelData
                            Layout.preferredHeight: 28
                            Layout.preferredWidth: Math.ceil(offTxt.implicitWidth) + 12
                            radius: radioRoot.host.rad7
                            color: sel ? radioRoot.host.cAccent : radioRoot.host.cElevated
                            border.width: 1
                            border.color: sel ? radioRoot.host.cAccent : radioRoot.host.cBorder
                            scale: offMa.pressed ? 0.94 : 1.0
                            Behavior on scale { enabled: radioRoot.allowAnims; NumberAnimation { duration: radioRoot.host.dur(160); easing.type: Easing.OutBack } }

                            Text {
                                id: offTxt
                                anchors.centerIn: parent
                                text: offChip.modelData
                                textFormat: Text.PlainText
                                renderType: Text.QtRendering
                                font.family: radioRoot.host.fMono
                                font.pixelSize: 9
                                font.bold: offChip.sel
                                color: offChip.sel ? radioRoot.host.cOnAccent : radioRoot.host.cTextDim
                            }
                            MouseArea {
                                id: offMa
                                anchors.fill: parent
                                hoverEnabled: false
                                cursorShape: Qt.PointingHandCursor
                                onClicked: radioRoot.flashOffset = offChip.modelData
                            }
                        }
                    }
                }
            }
        }

        // 3. Streaming Log / Packet Monitor (ListView ring buffer, 0% idle overhead)
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: radioRoot.host.rad14
            color: radioRoot.host.cTermBg
            border.width: 1
            border.color: radioRoot.host.cBorder

            Text {
                visible: logModel.count === 0
                anchors.centerIn: parent
                horizontalAlignment: Text.AlignHCenter
                text: radioRoot.activeMode === 0
                      ? "Select a COM port & baud rate, then click Connect to stream Serial I/O…"
                      : (radioRoot.activeMode === 1
                         ? "Drop a .bin firmware image anywhere on this panel and click Flash…"
                         : (radioRoot.activeMode === 2
                            ? "Click Connect to listen for LoRa / Meshtastic packets (or Node Info)…"
                            : "Click Connect to stream rtl_433 JSON packets (or Test Tuner)…"))
                textFormat: Text.PlainText
                renderType: Text.QtRendering
                font.family: radioRoot.host.fMono
                font.pixelSize: 10
                color: radioRoot.host.cTextDim
            }

            ListView {
                id: radioLogView
                anchors.fill: parent
                anchors.margins: 10
                clip: true
                model: logModel
                reuseItems: true
                cacheBuffer: 320
                pixelAligned: true
                boundsBehavior: Flickable.StopAtBounds
                interactive: contentHeight > height
                spacing: 3

                delegate: RowLayout {
                    id: logItem
                    required property string kind
                    required property string line
                    width: radioLogView.width
                    spacing: 7

                    readonly property color badgeBg: kind === "TX" ? radioRoot.cAccent14
                                                   : (kind === "ERR" ? radioRoot.cDanger14
                                                   : (kind === "PKT" ? radioRoot.cSuccess14
                                                   : (kind === "SYS" ? radioRoot.cInfo14 : "transparent")))
                    readonly property color badgeFg: kind === "TX" ? radioRoot.host.cAccent
                                                   : (kind === "ERR" ? radioRoot.host.cDanger
                                                   : (kind === "PKT" ? radioRoot.host.cSuccess
                                                   : (kind === "SYS" ? radioRoot.cInfo : radioRoot.host.cTextDim)))

                    Rectangle {
                        Layout.preferredWidth: 34
                        Layout.preferredHeight: 16
                        Layout.alignment: Qt.AlignTop
                        Layout.topMargin: 1
                        radius: 4
                        color: logItem.badgeBg
                        border.width: logItem.kind === "RX" ? 1 : 0
                        border.color: radioRoot.host.cBorder

                        Text {
                            anchors.centerIn: parent
                            text: logItem.kind
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: radioRoot.host.fMono
                            font.pixelSize: 8
                            font.bold: true
                            color: logItem.badgeFg
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        text: logItem.line
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        wrapMode: Text.WrapAnywhere
                        font.family: radioRoot.host.fMono
                        font.pixelSize: 10
                        color: logItem.kind === "ERR" ? radioRoot.host.cDanger
                             : (logItem.kind === "TX" ? radioRoot.host.cAccent
                             : (logItem.kind === "PKT" ? radioRoot.host.cSuccess
                             : (logItem.kind === "SYS" ? radioRoot.host.cTextDim : radioRoot.host.cText)))
                    }
                }
            }
        }

        // 4. Bottom TX Command Bar (Serial COM transmit)
        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            TextField {
                id: txInput
                Layout.fillWidth: true
                Layout.preferredHeight: 30
                enabled: radioRoot.activeMode === 0
                placeholderText: radioRoot.activeMode === 0
                                 ? (radioRoot.sessionActive ? "Send command to COM port (Enter)…" : "Connect COM port to transmit…")
                                 : "Transmit input available in Serial COM mode"
                font.family: radioRoot.host.fMono
                font.pixelSize: 10
                color: radioRoot.host.cText
                placeholderTextColor: radioRoot.host.cTextDim
                selectByMouse: true
                clip: true
                background: Rectangle {
                    radius: radioRoot.host.rad8
                    color: radioRoot.host.cElevated
                    border.width: 1
                    border.color: txInput.activeFocus ? radioRoot.host.cAccent : radioRoot.host.cBorder
                }
                onAccepted: radioRoot.sendCommand()
                Keys.onEscapePressed: {
                    focus = false;
                    if (radioRoot.keyFocusTarget) radioRoot.keyFocusTarget.forceActiveFocus();
                }
                Keys.onUpPressed: {
                    if (radioRoot._txHistory.length === 0) return;
                    radioRoot._txHistIdx = (radioRoot._txHistIdx < 0)
                        ? (radioRoot._txHistory.length - 1)
                        : Math.max(0, radioRoot._txHistIdx - 1);
                    txInput.text = radioRoot._txHistory[radioRoot._txHistIdx];
                }
                Keys.onDownPressed: {
                    if (radioRoot._txHistIdx < 0) return;
                    if (radioRoot._txHistIdx >= radioRoot._txHistory.length - 1) {
                        radioRoot._txHistIdx = -1;
                        txInput.text = "";
                    } else {
                        radioRoot._txHistIdx++;
                        txInput.text = radioRoot._txHistory[radioRoot._txHistIdx];
                    }
                }
            }

            Rectangle {
                Layout.preferredWidth: 64
                Layout.preferredHeight: 30
                radius: radioRoot.host.rad8
                color: (radioRoot.activeMode === 0 && radioRoot.sessionActive) ? radioRoot.host.cAccent : radioRoot.host.cElevated
                border.width: 1
                border.color: (radioRoot.activeMode === 0 && radioRoot.sessionActive) ? radioRoot.host.cAccent : radioRoot.host.cBorder
                opacity: (radioRoot.activeMode === 0 && radioRoot.sessionActive) ? 1.0 : 0.45
                scale: sendMa.pressed ? 0.94 : 1.0
                Behavior on scale { enabled: radioRoot.allowAnims; NumberAnimation { duration: radioRoot.host.dur(160); easing.type: Easing.OutBack } }

                Text {
                    anchors.centerIn: parent
                    text: "Send"
                    textFormat: Text.PlainText
                    renderType: Text.QtRendering
                    font.family: radioRoot.host.fMono
                    font.pixelSize: 10
                    font.bold: true
                    color: (radioRoot.activeMode === 0 && radioRoot.sessionActive) ? radioRoot.host.cOnAccent : radioRoot.host.cTextDim
                }
                MouseArea {
                    id: sendMa
                    anchors.fill: parent
                    hoverEnabled: false
                    enabled: radioRoot.activeMode === 0 && radioRoot.sessionActive
                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: radioRoot.sendCommand()
                }
            }
        }
    }
}
