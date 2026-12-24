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
        Qt.resolvedUrl("../../scripts/hardware_helper.py").toString().replace(/^file:\/\//, "")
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
    readonly property string fDisplay: Theme.uiFontDisplay
    readonly property string fMono: Theme.uiFontMono
    function r(n) { return Theme.uiRad(n); }
    function fs(n) { return Math.max(9, Math.round(n * Theme.uiFontScale)); }

    property var ports: []
    property bool inUucp: true
    property var batteries: []
    property string selectedPort: ""
    property int baudRate: 115200
    property bool serialConnected: false
    property bool autoScroll: true
    property string serialLog: ""
    property string statusText: ""
    property string kbLayerPath: Quickshell.env("HOME") + "/.cache/devx-kb-layer"
    property string kbLayerText: ""

    visible: overlayVisible
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }

    WlrLayershell.namespace: "devx-hardwarelab"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: overlayVisible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.exclusionMode: ExclusionMode.Ignore

    function open() {
        overlayVisible = true;
        refresh();
        if (Theme.uiIsManga) mangaChrome.triggerImpact();
    }

    function close() {
        stopSerial();
        overlayVisible = false;
    }

    function toggle() {
        if (overlayVisible) close();
        else open();
    }

    function refresh() {
        if (!statusProc.running) {
            statusProc.command = ["python3", root.helperPath, "status", root.kbLayerPath];
            statusProc.running = true;
        }
    }

    function startSerial() {
        if (selectedPort === "" || serialConnected) return;
        serialProc.command = ["python3", root.helperPath, "serial", selectedPort, String(baudRate)];
        serialProc.running = true;
        serialConnected = true;
    }

    function stopSerial() {
        if (serialProc.running) {
            serialProc.running = false;
        }
        serialConnected = false;
    }

    function sendSerial() {
        if (!serialProc.running || txField.text === "") return;
        serialProc.write(txField.text + "\n");
        serialLog += "> " + txField.text + "\n";
        txField.text = "";
        if (autoScroll) logFlick.contentY = Math.max(0, logFlick.contentHeight - logFlick.height);
    }

    function saveSerialLog() {
        if (serialLog === "") return;
        const p = saveProcFactory.createObject(root, {
            command: ["python3", root.helperPath, "save-log-stdin"],
            stdinEnabled: true
        });
        p.done.connect(out => {
            try {
                const res = JSON.parse((out || "").trim() || "{}");
                root.statusText = res.ok ? ("Saved: " + res.path) : (res.error || "Save failed");
            } catch (e) {}
            p.destroy();
        });
        p.started.connect(() => {
            p.write(JSON.stringify({ port: root.selectedPort || "serial", text: root.serialLog }) + "\n");
        });
        p.running = true;
    }

    Component.onDestruction: stopSerial()

    Process {
        id: statusProc
        command: ["python3", root.helperPath, "status"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const d = JSON.parse((text || "").trim() || "{}");
                    root.ports = Array.isArray(d.ports) ? d.ports : [];
                    root.inUucp = d.inUucp !== undefined ? !!d.inUucp : true;
                    root.batteries = Array.isArray(d.batteries) ? d.batteries : [];
                    root.kbLayerText = d.kbLayer ? String(d.kbLayer) : "";
                    if (root.selectedPort === "" && root.ports.length > 0) root.selectedPort = root.ports[0].path;
                } catch (e) {}
            }
        }
    }

    Process {
        id: serialProc
        stdinEnabled: true
        stdout: SplitParser {
            onRead: (line) => {
                let next = root.serialLog + line + "\n";
                if (next.length > 24000) next = next.slice(-18000);
                root.serialLog = next;
                if (root.autoScroll) {
                    Qt.callLater(() => {
                        logFlick.contentY = Math.max(0, logFlick.contentHeight - logFlick.height);
                    });
                }
            }
        }
        onExited: root.serialConnected = false
    }

    Component {
        id: saveProcFactory
        Process {
            id: p
            property string buf: ""
            signal done(string output)
            stdout: SplitParser { splitMarker: ""; onRead: chunk => { p.buf += chunk; } }
            onExited: p.done(p.buf)
        }
    }

    Timer {
        interval: 6000
        repeat: true
        running: root.overlayVisible && !root.serialConnected
        onTriggered: root.refresh()
    }

    Item {
        anchors.fill: parent
        focus: root.overlayVisible
        Keys.onEscapePressed: root.close()

        Rectangle {
            anchors.fill: parent
            color: Qt.alpha("#000000", root.isDark ? 0.48 : 0.24)
            MouseArea { anchors.fill: parent; onClicked: root.close() }
        }

        Rectangle {
            width: Math.min(760, parent.width - 36)
            height: Math.min(700, parent.height - 44)
            anchors.centerIn: parent
            radius: root.r(22)
            color: Qt.alpha(root.cBg, Theme.uiSolid ? 1.0 : Math.max(0.86, Theme.uiAlpha))
            border.width: 1; border.color: root.cBorder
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
                tagText: "DEVX // HARDWARE LAB"
            }

            ColumnLayout {
                anchors.fill: parent; anchors.margins: 16; spacing: 12; z: 2

                // Header
                RowLayout {
                    Layout.fillWidth: true; spacing: 10
                    WindowControls_UI { onCloseRequested: root.close(); onMinimizeRequested: root.close(); onMaximizeToggled: {} }
                    Column {
                        spacing: 1
                        Text { text: "Hardware Lab"; font.family: root.fDisplay; font.pixelSize: root.fs(16); font.bold: true; color: root.cText }
                        Text { text: "SERIAL MONITOR · PERIPHERAL BATTERIES · KB LAYER"; font.family: root.fMono; font.pixelSize: 10; color: root.cTextDim }
                    }
                    Item { Layout.fillWidth: true }
                    Rectangle {
                        height: 28; width: 32; radius: root.r(8); color: root.cElevated; border.width: 1; border.color: root.cBorder
                        Text { anchors.centerIn: parent; text: "󰑐"; font.family: root.fMono; font.pixelSize: 12; color: root.cText }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.refresh() }
                    }
                }

                // Serial monitor section
                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.minimumHeight: 260
                    radius: root.r(14)
                    color: root.cCard; border.width: 1; border.color: root.serialConnected ? root.cSuccess : root.cBorder

                    ColumnLayout {
                        anchors.fill: parent; anchors.margins: 12; spacing: 8

                        RowLayout {
                            Layout.fillWidth: true; spacing: 6
                            Text { text: "SERIAL"; font.family: root.fMono; font.pixelSize: 10; font.bold: true; color: root.cAccent }
                            Text {
                                Layout.fillWidth: true
                                text: root.ports.length > 0 ? root.selectedPort : "No /dev/ttyUSB* or /dev/ttyACM* detected"
                                font.family: root.fMono; font.pixelSize: 10; color: root.ports.length > 0 ? root.cText : root.cTextDim; elide: Text.ElideRight
                            }
                            Repeater {
                                model: [9600, 115200, 921600]
                                delegate: Rectangle {
                                    required property int modelData
                                    height: 22; width: bTxt.implicitWidth + 10; radius: root.r(5)
                                    color: root.baudRate === modelData ? root.cAccent : root.cElevated
                                    Text { id: bTxt; anchors.centerIn: parent; text: String(modelData); font.family: root.fMono; font.pixelSize: 9; font.bold: true; color: root.baudRate === modelData ? root.cOnAccent : root.cTextDim }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.baudRate = modelData }
                                }
                            }
                            Rectangle {
                                height: 24; width: 68; radius: root.r(6)
                                color: root.serialConnected ? root.cDanger : (root.ports.length > 0 ? root.cSuccess : root.cElevated)
                                Text {
                                    anchors.centerIn: parent
                                    text: root.serialConnected ? "STOP" : "OPEN"
                                    font.family: root.fMono; font.pixelSize: 9; font.bold: true
                                    color: (root.serialConnected || root.ports.length > 0) ? "#FFFFFF" : root.cTextDim
                                }
                                MouseArea {
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: root.serialConnected ? root.stopSerial() : root.startSerial()
                                }
                            }
                        }

                        // Port selector chips if multiple
                        Flow {
                            visible: root.ports.length > 0
                            Layout.fillWidth: true; spacing: 6
                            Repeater {
                                model: root.ports
                                delegate: Rectangle {
                                    required property var modelData
                                    height: 22; width: ptT.implicitWidth + 12; radius: root.r(6)
                                    color: root.selectedPort === modelData.path ? root.cAccent : root.cElevated
                                    Text { id: ptT; anchors.centerIn: parent; text: modelData.label; font.family: root.fMono; font.pixelSize: 9; color: root.selectedPort === modelData.path ? root.cOnAccent : root.cText }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.selectedPort = modelData.path }
                                }
                            }
                        }

                        // uucp permission warning
                        Rectangle {
                            visible: !root.inUucp
                            Layout.fillWidth: true; Layout.preferredHeight: 24; radius: root.r(6)
                            color: Qt.alpha(root.cWarning, 0.16)
                            Text {
                                anchors.centerIn: parent
                                text: "Hint: user not in 'uucp' group — run: sudo usermod -aG uucp $USER"
                                font.family: root.fMono; font.pixelSize: 9; color: root.cWarning
                            }
                        }

                        // Terminal output area
                        Rectangle {
                            Layout.fillWidth: true; Layout.fillHeight: true; radius: root.r(8)
                            color: Qt.alpha("#000000", root.isDark ? 0.35 : 0.06)
                            border.width: 1; border.color: root.cBorder
                            Flickable {
                                id: logFlick
                                anchors.fill: parent; anchors.margins: 8; clip: true
                                contentWidth: width; contentHeight: serText.implicitHeight
                                Text {
                                    id: serText; width: parent.width; wrapMode: Text.WrapAnywhere
                                    text: root.serialLog !== "" ? root.serialLog : "Serial output will stream here…"
                                    font.family: root.fMono; font.pixelSize: 10
                                    color: root.serialLog !== "" ? root.cText : root.cTextDim
                                }
                            }
                        }

                        // TX & controls bar
                        RowLayout {
                            Layout.fillWidth: true; spacing: 6
                            TextField {
                                id: txField
                                Layout.fillWidth: true; implicitHeight: 28
                                placeholderText: "Send line to serial port…"
                                font.family: root.fMono; font.pixelSize: 10; color: root.cText; placeholderTextColor: root.cTextDim
                                background: Rectangle { radius: root.r(7); color: root.cElevated; border.width: 1; border.color: txField.activeFocus ? root.cAccent : root.cBorder }
                                onAccepted: root.sendSerial()
                            }
                            Rectangle {
                                height: 28; width: 52; radius: root.r(7); color: root.cElevated; border.width: 1; border.color: root.cBorder
                                Text { anchors.centerIn: parent; text: "SEND"; font.family: root.fMono; font.pixelSize: 9; color: root.cText }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.sendSerial() }
                            }
                            Rectangle {
                                height: 28; width: 58; radius: root.r(7); color: root.autoScroll ? root.cAccent : root.cElevated
                                Text { anchors.centerIn: parent; text: root.autoScroll ? "AUTO" : "PAUSE"; font.family: root.fMono; font.pixelSize: 9; font.bold: true; color: root.autoScroll ? root.cOnAccent : root.cTextDim }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.autoScroll = !root.autoScroll }
                            }
                            Rectangle {
                                height: 28; width: 48; radius: root.r(7); color: root.cElevated
                                Text { anchors.centerIn: parent; text: "CLR"; font.family: root.fMono; font.pixelSize: 9; color: root.cTextDim }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.serialLog = "" }
                            }
                            Rectangle {
                                height: 28; width: 48; radius: root.r(7); color: root.cElevated
                                Text { anchors.centerIn: parent; text: "SAVE"; font.family: root.fMono; font.pixelSize: 9; color: root.cText }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.saveSerialLog() }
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
                        Layout.fillWidth: true; Layout.fillHeight: true; radius: root.r(14)
                        color: root.cCard; border.width: 1; border.color: root.cBorder
                        ColumnLayout {
                            anchors.fill: parent; anchors.margins: 12; spacing: 6
                            Text { text: "WIRELESS & SYSTEM BATTERIES (" + root.batteries.length + ")"; font.family: root.fMono; font.pixelSize: 9; font.bold: true; color: root.cAccent }
                            Flickable {
                                Layout.fillWidth: true; Layout.fillHeight: true; clip: true
                                contentHeight: batCol.implicitHeight
                                ColumnLayout {
                                    id: batCol; width: parent.width; spacing: 5
                                    Repeater {
                                        model: root.batteries
                                        delegate: RowLayout {
                                            required property var modelData
                                            Layout.fillWidth: true; spacing: 8
                                            Text {
                                                text: modelData.kind === "mouse" ? "󰍽" : (modelData.kind === "keyboard" ? "󰌌" : (modelData.kind === "audio" ? "󰋋" : "󰁹"))
                                                font.family: root.fMono; font.pixelSize: 13; color: root.cAccent
                                            }
                                            Text { Layout.fillWidth: true; text: modelData.name; font.family: root.fDisplay; font.pixelSize: 11; color: root.cText; elide: Text.ElideRight }
                                            Rectangle {
                                                width: 60; height: 6; radius: 3; color: Qt.alpha(root.cText, 0.12)
                                                Rectangle {
                                                    width: Math.max(2, parent.width * (modelData.percent / 100.0)); height: parent.height; radius: 3
                                                    color: modelData.percent <= 20 ? root.cDanger : root.cSuccess
                                                }
                                            }
                                            Text { text: modelData.percent + "%"; font.family: root.fMono; font.pixelSize: 10; font.bold: true; color: root.cText; Layout.preferredWidth: 34; horizontalAlignment: Text.AlignRight }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Keyboard Layer indicator
                    Rectangle {
                        Layout.preferredWidth: 230; Layout.fillHeight: true; radius: root.r(14)
                        color: root.cCard; border.width: 1; border.color: root.cBorder
                        ColumnLayout {
                            anchors.fill: parent; anchors.margins: 12; spacing: 6
                            Text { text: "SPLIT KB LAYER"; font.family: root.fMono; font.pixelSize: 9; font.bold: true; color: root.cAccent }
                            Item { Layout.fillHeight: true }
                            Text {
                                Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter
                                text: root.kbLayerText !== "" ? root.kbLayerText : "Not connected"
                                font.family: root.fMono; font.pixelSize: 13; font.bold: true
                                color: root.kbLayerText !== "" ? root.cSuccess : root.cTextDim
                            }
                            Text {
                                Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap
                                text: "~/.cache/devx-kb-layer\n(text or {\"layer\":\"NAV\"})"
                                font.family: root.fMono; font.pixelSize: 9; color: root.cTextDim
                            }
                            Item { Layout.fillHeight: true }
                        }
                    }
                }

                Text {
                    visible: root.statusText !== ""
                    Layout.fillWidth: true; elide: Text.ElideRight
                    text: root.statusText; font.family: root.fMono; font.pixelSize: 10; color: root.cTextDim
                }
            }
        }
    }
}
