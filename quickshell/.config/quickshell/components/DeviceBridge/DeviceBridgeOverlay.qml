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

    // IPC: quickshell ipc call devicebridge toggle | open | close
    property bool overlayVisible: false
    readonly property string helperPath: decodeURIComponent(
        Qt.resolvedUrl("../../scripts/device_bridge_helper.py").toString().replace(/^file:\/\//, "")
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

    property var backends: ({ kdeconnect: false, localsend: false, scrcpy: false, adb: false })
    property var kdeDevices: []
    property var adbDevices: []
    property var peripherals: []
    property string statusText: ""
    property string errorText: ""

    visible: overlayVisible
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }

    WlrLayershell.namespace: "devx-devicebridge"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: overlayVisible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.exclusionMode: ExclusionMode.Ignore

    function open() {
        overlayVisible = true;
        errorText = "";
        refresh();
        if (Theme.uiIsManga) mangaChrome.triggerImpact();
    }

    function close() {
        overlayVisible = false;
    }

    function toggle() {
        if (overlayVisible) close();
        else open();
    }

    function refresh() {
        if (!statusProc.running) statusProc.running = true;
    }

    function runAction(args, stdinObj) {
        const p = procFactory.createObject(root, {
            command: ["python3", root.helperPath].concat(args),
            stdinEnabled: stdinObj !== null && stdinObj !== undefined
        });
        p.done.connect(out => {
            try {
                const res = JSON.parse((out || "").trim() || "{}");
                if (res.ok) { root.statusText = res.message || "Done"; root.errorText = ""; }
                else root.errorText = res.error || "Action failed";
            } catch (e) {}
            p.destroy();
        });
        if (stdinObj !== null && stdinObj !== undefined) {
            p.started.connect(() => { p.write(JSON.stringify(stdinObj) + "\n"); });
        }
        p.running = true;
    }

    function copyText(txt) {
        const p = procFactory.createObject(root, {
            command: ["python3", "-c", "import sys,subprocess; subprocess.run(['wl-copy'], input=sys.stdin.readline().rstrip('\\n').encode(), check=False)"],
            stdinEnabled: true
        });
        p.done.connect(() => { root.statusText = "Copied install command"; p.destroy(); });
        p.started.connect(() => { p.write(txt + "\n"); });
        p.running = true;
    }

    Process {
        id: statusProc
        command: ["python3", root.helperPath, "status"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const d = JSON.parse((text || "").trim() || "{}");
                    if (d.backends) root.backends = d.backends;
                    root.kdeDevices = Array.isArray(d.kdeDevices) ? d.kdeDevices : [];
                    root.adbDevices = Array.isArray(d.adbDevices) ? d.adbDevices : [];
                    root.peripherals = Array.isArray(d.peripherals) ? d.peripherals : [];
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
            stdout: SplitParser { splitMarker: ""; onRead: chunk => { p.buf += chunk; } }
            onExited: p.done(p.buf)
        }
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
            width: Math.min(640, parent.width - 36)
            height: Math.min(680, parent.height - 44)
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
                tagText: "DEVX // DEVICE BRIDGE"
            }

            ColumnLayout {
                anchors.fill: parent; anchors.margins: 16; spacing: 12; z: 2

                // Header
                RowLayout {
                    Layout.fillWidth: true; spacing: 10
                    WindowControls_UI { onCloseRequested: root.close(); onMinimizeRequested: root.close(); onMaximizeToggled: {} }
                    Column {
                        spacing: 1
                        Text { text: "Device Bridge"; font.family: root.fDisplay; font.pixelSize: root.fs(16); font.bold: true; color: root.cText }
                        Text { text: "KDE CONNECT · LOCALSEND · SCRCPY · ADB"; font.family: root.fMono; font.pixelSize: 10; color: root.cTextDim }
                    }
                    Item { Layout.fillWidth: true }
                    Rectangle {
                        height: 28; width: 32; radius: root.r(8); color: root.cElevated; border.width: 1; border.color: root.cBorder
                        Text { anchors.centerIn: parent; text: "󰑐"; font.family: root.fMono; font.pixelSize: 12; color: root.cText }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.refresh() }
                    }
                }

                // Backends availability strip
                RowLayout {
                    Layout.fillWidth: true; spacing: 6
                    Repeater {
                        model: [
                            { name: "KDE Connect", ok: root.backends.kdeconnect },
                            { name: "LocalSend",   ok: root.backends.localsend },
                            { name: "scrcpy",      ok: root.backends.scrcpy },
                            { name: "ADB",         ok: root.backends.adb }
                        ]
                        delegate: Rectangle {
                            required property var modelData
                            Layout.fillWidth: true; Layout.preferredHeight: 34; radius: root.r(8)
                            color: modelData.ok ? Qt.alpha(root.cSuccess, 0.14) : root.cCard
                            border.width: 1; border.color: modelData.ok ? root.cSuccess : root.cBorder
                            Column {
                                anchors.centerIn: parent; spacing: 1
                                Text { anchors.horizontalCenter: parent.horizontalCenter; text: modelData.name; font.family: root.fMono; font.pixelSize: 9; font.bold: true; color: root.cText }
                                Text { anchors.horizontalCenter: parent.horizontalCenter; text: modelData.ok ? "READY" : "MISSING"; font.family: root.fMono; font.pixelSize: 8; color: modelData.ok ? root.cSuccess : root.cWarning }
                            }
                        }
                    }
                }

                // Install hint if any backend missing
                Rectangle {
                    visible: !root.backends.kdeconnect || !root.backends.scrcpy || !root.backends.adb || !root.backends.localsend
                    Layout.fillWidth: true; implicitHeight: instCol.implicitHeight + 14; radius: root.r(10)
                    color: Qt.alpha(root.cWarning, 0.10); border.width: 1; border.color: Qt.alpha(root.cWarning, 0.45)
                    RowLayout {
                        anchors.fill: parent; anchors.margins: 7; spacing: 8
                        Column {
                            id: instCol; Layout.fillWidth: true; spacing: 2
                            Text { text: "Install missing Arch backends:"; font.family: root.fMono; font.pixelSize: 9; font.bold: true; color: root.cWarning }
                            Text {
                                text: "sudo pacman -S kdeconnect scrcpy android-tools   |   yay -S localsend-bin"
                                font.family: root.fMono; font.pixelSize: 9; color: root.cText
                            }
                        }
                        Rectangle {
                            height: 24; width: 48; radius: root.r(6); color: root.cCard; border.width: 1; border.color: root.cBorder
                            Text { anchors.centerIn: parent; text: "COPY"; font.family: root.fMono; font.pixelSize: 9; color: root.cText }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.copyText("sudo pacman -S kdeconnect scrcpy android-tools") }
                        }
                    }
                }

                // Quick launch row (scrcpy / LocalSend)
                RowLayout {
                    Layout.fillWidth: true; spacing: 8
                    Rectangle {
                        Layout.fillWidth: true; Layout.preferredHeight: 36; radius: root.r(10)
                        color: root.backends.scrcpy ? root.cAccent : root.cCard
                        border.width: 1; border.color: root.backends.scrcpy ? root.cAccent : root.cBorder
                        Text {
                            anchors.centerIn: parent; text: "MIRROR PHONE (SCRCPY)"
                            font.family: root.fMono; font.pixelSize: 10; font.bold: true
                            color: root.backends.scrcpy ? root.cOnAccent : root.cTextDim
                        }
                        MouseArea {
                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            onClicked: root.runAction(["launch-scrcpy", root.adbDevices.length > 0 ? root.adbDevices[0].serial : ""], null)
                        }
                    }
                    Rectangle {
                        Layout.fillWidth: true; Layout.preferredHeight: 36; radius: root.r(10)
                        color: root.backends.localsend ? root.cElevated : root.cCard
                        border.width: 1; border.color: root.cBorder
                        Text {
                            anchors.centerIn: parent; text: "OPEN LOCALSEND"
                            font.family: root.fMono; font.pixelSize: 10; font.bold: true
                            color: root.backends.localsend ? root.cText : root.cTextDim
                        }
                        MouseArea {
                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            onClicked: root.runAction(["launch-localsend"], null)
                        }
                    }
                }

                // Devices & Share inputs
                Flickable {
                    Layout.fillWidth: true; Layout.fillHeight: true; clip: true
                    contentHeight: dvCol.implicitHeight
                    boundsBehavior: Flickable.StopAtBounds

                    ColumnLayout {
                        id: dvCol; width: parent.width; spacing: 8

                        Text { text: "PAIRED PHONES (" + root.kdeDevices.length + ")"; font.family: root.fMono; font.pixelSize: 10; font.bold: true; color: root.cAccent }

                        Rectangle {
                            visible: root.kdeDevices.length === 0
                            Layout.fillWidth: true; Layout.preferredHeight: 46; radius: root.r(10)
                            color: root.cCard; border.width: 1; border.color: root.cBorder
                            Text {
                                anchors.centerIn: parent
                                text: root.backends.kdeconnect ? "No reachable KDE Connect devices" : "KDE Connect not installed"
                                font.family: root.fMono; font.pixelSize: 10; color: root.cTextDim
                            }
                        }

                        Repeater {
                            model: root.kdeDevices
                            delegate: Rectangle {
                                id: phCard
                                required property var modelData
                                Layout.fillWidth: true; implicitHeight: phCol.implicitHeight + 18; radius: root.r(12)
                                color: root.cCard; border.width: 1; border.color: root.cAccent
                                ColumnLayout {
                                    id: phCol; anchors.fill: parent; anchors.margins: 9; spacing: 6
                                    RowLayout {
                                        Layout.fillWidth: true; spacing: 8
                                        Text { text: "󰄜"; font.family: root.fMono; font.pixelSize: 16; color: root.cAccent }
                                        Text { Layout.fillWidth: true; text: phCard.modelData.name; font.family: root.fDisplay; font.pixelSize: 13; font.bold: true; color: root.cText }
                                        Text {
                                            visible: phCard.modelData.battery >= 0
                                            text: phCard.modelData.battery + "%" + (phCard.modelData.charging ? " ⚡" : "")
                                            font.family: root.fMono; font.pixelSize: 11; font.bold: true; color: root.cSuccess
                                        }
                                        Rectangle {
                                            height: 24; width: 58; radius: root.r(6); color: root.cAccent
                                            Text { anchors.centerIn: parent; text: "RING"; font.family: root.fMono; font.pixelSize: 9; font.bold: true; color: root.cOnAccent }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.runAction(["ring", phCard.modelData.id], null) }
                                        }
                                        Rectangle {
                                            height: 24; width: 78; radius: root.r(6); color: root.cElevated; border.width: 1; border.color: root.cBorder
                                            Text { anchors.centerIn: parent; text: "CLIPBOARD"; font.family: root.fMono; font.pixelSize: 9; color: root.cText }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.runAction(["send-clipboard", phCard.modelData.id], null) }
                                        }
                                    }
                                    RowLayout {
                                        Layout.fillWidth: true; spacing: 6
                                        TextField {
                                            id: shareTxt
                                            Layout.fillWidth: true; implicitHeight: 26
                                            placeholderText: "Link or text to share…"
                                            font.family: root.fMono; font.pixelSize: 10; color: root.cText; placeholderTextColor: root.cTextDim
                                            background: Rectangle { radius: root.r(6); color: root.cElevated; border.width: 1; border.color: root.cBorder }
                                        }
                                        Rectangle {
                                            height: 26; width: 62; radius: root.r(6); color: root.cElevated; border.width: 1; border.color: root.cBorder
                                            Text { anchors.centerIn: parent; text: "SHARE"; font.family: root.fMono; font.pixelSize: 9; color: root.cText }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.runAction(["share-text-stdin", phCard.modelData.id], { text: shareTxt.text }) }
                                        }
                                    }
                                    RowLayout {
                                        Layout.fillWidth: true; spacing: 6
                                        TextField {
                                            id: shareFile
                                            Layout.fillWidth: true; implicitHeight: 26
                                            placeholderText: "/path/to/file to send…"
                                            font.family: root.fMono; font.pixelSize: 10; color: root.cText; placeholderTextColor: root.cTextDim
                                            background: Rectangle { radius: root.r(6); color: root.cElevated; border.width: 1; border.color: root.cBorder }
                                        }
                                        Rectangle {
                                            height: 26; width: 62; radius: root.r(6); color: root.cElevated; border.width: 1; border.color: root.cBorder
                                            Text { anchors.centerIn: parent; text: "SEND"; font.family: root.fMono; font.pixelSize: 9; color: root.cText }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.runAction(["share-file", phCard.modelData.id, shareFile.text], null) }
                                        }
                                    }
                                }
                            }
                        }

                        Text { Layout.topMargin: 6; text: "LINKED PERIPHERALS (" + root.peripherals.length + ")"; font.family: root.fMono; font.pixelSize: 10; font.bold: true; color: root.cAccent }
                        Repeater {
                            model: root.peripherals
                            delegate: Rectangle {
                                required property var modelData
                                Layout.fillWidth: true; Layout.preferredHeight: 38; radius: root.r(9)
                                color: root.cCard; border.width: 1; border.color: root.cBorder
                                RowLayout {
                                    anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10
                                    Text { text: modelData.kind === "bluetooth" ? "󰋋" : "󰍽"; font.family: root.fMono; font.pixelSize: 13; color: root.cAccent }
                                    Text { Layout.fillWidth: true; text: modelData.name; font.family: root.fDisplay; font.pixelSize: 11; color: root.cText }
                                    Text { text: modelData.percent >= 0 ? (modelData.percent + "%") : "Connected"; font.family: root.fMono; font.pixelSize: 10; font.bold: true; color: root.cSuccess }
                                }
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
