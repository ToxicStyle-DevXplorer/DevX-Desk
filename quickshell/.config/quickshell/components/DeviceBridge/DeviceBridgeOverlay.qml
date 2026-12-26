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
        Qt.resolvedUrl("../../scripts/device_bridge_helper").toString().replace(/^file:\/\//, "")
    )

    property var sty: Theme.resolveStyle("device-bridge")
    Connections {
        target: Theme
        function onComponentOverrideChanged(id: string): void {
            if (id === "" || id === "device-bridge") root.sty = Theme.resolveStyle("device-bridge");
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

    // Cached alpha colors (0 per-delegate Qt.alpha allocations)
    readonly property color cBackdrop: Qt.alpha("#000000", isDark ? 0.48 : 0.24)
    readonly property color cPanelBg: Qt.alpha(cBg, sty.solid ? 1.0 : Math.max(0.86, sty.alpha))
    readonly property color cSuccessTint: Qt.alpha(cSuccess, 0.14)
    readonly property color cWarningTint: Qt.alpha(cWarning, 0.10)
    readonly property color cWarningBorder: Qt.alpha(cWarning, 0.45)

    // Cached radii & font sizes
    readonly property int rad6: r(6)
    readonly property int rad8: r(8)
    readonly property int rad9: r(9)
    readonly property int rad10: r(10)
    readonly property int rad12: r(12)
    readonly property int rad22: r(22)
    readonly property int fs16: fs(16)

    readonly property var backendMeta: [
        { key: "kdeconnect", name: "KDE Connect" },
        { key: "localsend",  name: "LocalSend" },
        { key: "scrcpy",     name: "scrcpy" },
        { key: "adb",        name: "ADB" }
    ]

    function r(n: real): int { return sty.rad(n); }
    function fs(n: real): int { return sty.fs(n); }
    function dur(ms: int): int { return sty.dur(ms); }

    property var backends: ({ kdeconnect: false, localsend: false, scrcpy: false, adb: false })
    property var kdeDevices: []
    property var adbDevices: []
    property var peripherals: []
    property string statusText: ""
    property string errorText: ""
    property bool refreshing: statusProc.running
    property double lastRefreshMs: 0
    property string _lastKdeJson: ""
    property string _lastAdbJson: ""
    property string _lastPeriphJson: ""

    readonly property bool hasMissingBackend: !backends.kdeconnect || !backends.scrcpy || !backends.adb || !backends.localsend
    readonly property string firstAdbSerial: (adbDevices.length > 0 && adbDevices[0]) ? String(adbDevices[0].serial || "") : ""

    visible: overlayVisible
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }

    WlrLayershell.namespace: "devx-devicebridge"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: overlayVisible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.exclusionMode: ExclusionMode.Ignore

    Timer {
        id: statusClearTimer
        interval: 3000
        repeat: false
        onTriggered: root.statusText = ""
    }

    function setTransientStatus(msg: string): void {
        statusText = msg;
        if (msg !== "") statusClearTimer.restart();
        else statusClearTimer.stop();
    }

    function open(): void {
        if (overlayVisible) return;
        overlayVisible = true;
        errorText = "";
        const now = Date.now();
        if (now - lastRefreshMs > 2000 || _lastKdeJson === "") {
            refresh();
        }
        if (Theme.uiIsManga && mangaLoader.item) {
            const m = mangaLoader.item;
            if (typeof m["triggerImpact"] === "function") m["triggerImpact"]();
        }
        Qt.callLater(() => {
            if (root.overlayVisible) keyCatcher.forceActiveFocus();
        });
    }

    function close(): void {
        overlayVisible = false;
        statusProc.running = false;
        statusClearTimer.stop();
    }

    function toggle(): void {
        if (overlayVisible) close();
        else open();
    }

    function refresh(): void {
        if (statusProc.running) return;
        lastRefreshMs = Date.now();
        statusProc.running = true;
    }

    function runAction(args: var, stdinObj: var, onSuccess: var): void {
        const hasStdin = stdinObj !== null && stdinObj !== undefined;
        const p = procFactory.createObject(root, {
            command: [root.helperPath].concat(args),
            stdinEnabled: hasStdin
        });
        if (!p) return;
        p.done.connect((out) => {
            try {
                const res = JSON.parse((out || "").trim() || "{}");
                if (res.ok) {
                    root.setTransientStatus(res.message || "Done");
                    root.errorText = "";
                    if (typeof onSuccess === "function") onSuccess();
                } else {
                    root.errorText = res.error || "Action failed";
                }
            } catch (e) {
                root.errorText = "Failed to parse helper response";
            }
            p.destroy();
        });
        if (hasStdin) {
            p.started.connect(() => { p.write(JSON.stringify(stdinObj) + "\n"); });
        }
        p.running = true;
    }

    function copyText(txt: string): void {
        if (!txt || txt === "") return;
        Quickshell.execDetached(["wl-copy", "--", txt]);
        setTransientStatus("Copied install command");
    }

    Process {
        id: statusProc
        command: [root.helperPath, "status"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const d = JSON.parse((this.text || "").trim() || "{}");
                    if (d.backends) root.backends = d.backends;

                    const nextKde = Array.isArray(d.kdeDevices) ? d.kdeDevices : [];
                    const kdeJson = JSON.stringify(nextKde);
                    if (kdeJson !== root._lastKdeJson) {
                        root._lastKdeJson = kdeJson;
                        root.kdeDevices = nextKde;
                    }

                    const nextAdb = Array.isArray(d.adbDevices) ? d.adbDevices : [];
                    const adbJson = JSON.stringify(nextAdb);
                    if (adbJson !== root._lastAdbJson) {
                        root._lastAdbJson = adbJson;
                        root.adbDevices = nextAdb;
                    }

                    const nextPer = Array.isArray(d.peripherals) ? d.peripherals : [];
                    const perJson = JSON.stringify(nextPer);
                    if (perJson !== root._lastPeriphJson) {
                        root._lastPeriphJson = perJson;
                        root.peripherals = nextPer;
                    }
                    root.errorText = "";
                } catch (e) {
                    root.errorText = "Failed to query device status";
                }
            }
        }
    }

    Component {
        id: procFactory
        Process {
            id: p
            signal done(string output)
            stdout: StdioCollector {
                onStreamFinished: p.done(this.text)
            }
        }
    }

    Component.onDestruction: {
        statusProc.running = false;
        statusClearTimer.stop();
    }

    Item {
        id: keyCatcher
        anchors.fill: parent
        focus: root.overlayVisible
        Keys.onEscapePressed: root.close()
        Keys.onPressed: (ev) => {
            if (ev.key === Qt.Key_R && !(ev.modifiers & (Qt.ControlModifier | Qt.AltModifier))) {
                root.refresh();
                ev.accepted = true;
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
            width: Math.round(isMaximized ? Math.max(600, parent.width - 24) : Math.max(680, Math.min(960, parent.width - 40)))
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
                        visible: root.overlayVisible && root.sty.isManga
                        fxEnabled: root.overlayVisible && Theme.uiFxEnabled && !Theme.uiPerfMode
                        accent: root.cAccent
                        radius: mainCard.radius
                        isDark: root.isDark
                        perfMode: Theme.uiPerfMode
                        tagText: "DEVX // DEVICE BRIDGE"
                    }
                }
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 16
                spacing: 12
                z: 2

                // Header
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10
                    WindowControls_UI {
                        styleModuleId: "device-bridge"
                        styleModuleTitle: "Device Bridge"
                        isMaximized: mainCard.isMaximized
                        onCloseRequested: root.close()
                        onMinimizeRequested: root.close()
                        onMaximizeToggled: mainCard.isMaximized = !mainCard.isMaximized
                    }
                    Column {
                        spacing: 1
                        Text {
                            text: "Device Bridge"
                            textFormat: Text.PlainText
                            font.family: root.fDisplay
                            font.pixelSize: root.fs16
                            font.bold: true
                            color: root.cText
                        }
                        Text {
                            text: "KDE CONNECT · LOCALSEND · SCRCPY · ADB"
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
                        opacity: root.refreshing ? 0.45 : 1.0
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
                            enabled: !root.refreshing
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.refresh()
                        }
                    }
                }

                // Backends availability strip (static model — 0 delegate churn on refresh)
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    Repeater {
                        model: root.backendMeta
                        delegate: Rectangle {
                            id: bTile
                            required property var modelData
                            readonly property bool isOk: Boolean(root.backends && root.backends[modelData.key])
                            Layout.fillWidth: true
                            Layout.preferredHeight: 34
                            radius: root.rad8
                            color: isOk ? root.cSuccessTint : root.cCard
                            border.width: 1
                            border.color: isOk ? root.cSuccess : root.cBorder
                            Column {
                                anchors.centerIn: parent
                                spacing: 1
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: bTile.modelData.name
                                    textFormat: Text.PlainText
                                    font.family: root.fMono
                                    font.pixelSize: 9
                                    font.bold: true
                                    color: root.cText
                                }
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: bTile.isOk ? "READY" : "MISSING"
                                    textFormat: Text.PlainText
                                    font.family: root.fMono
                                    font.pixelSize: 8
                                    color: bTile.isOk ? root.cSuccess : root.cWarning
                                }
                            }
                        }
                    }
                }

                // Install hint if any backend missing (lazy Loader)
                Loader {
                    active: root.hasMissingBackend
                    visible: active
                    Layout.fillWidth: true
                    sourceComponent: Component {
                        Rectangle {
                            implicitHeight: Math.round(instCol.implicitHeight + 14)
                            radius: root.rad10
                            color: root.cWarningTint
                            border.width: 1
                            border.color: root.cWarningBorder
                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: 7
                                spacing: 8
                                Column {
                                    id: instCol
                                    Layout.fillWidth: true
                                    spacing: 2
                                    Text {
                                        width: parent.width
                                        text: "Install missing Arch backends:"
                                        textFormat: Text.PlainText
                                        font.family: root.fMono
                                        font.pixelSize: 9
                                        font.bold: true
                                        color: root.cWarning
                                    }
                                    Text {
                                        width: parent.width
                                        elide: Text.ElideRight
                                        text: "sudo pacman -S kdeconnect scrcpy android-tools   |   yay -S localsend-bin"
                                        textFormat: Text.PlainText
                                        font.family: root.fMono
                                        font.pixelSize: 9
                                        color: root.cText
                                    }
                                }
                                Rectangle {
                                    Layout.preferredHeight: 24
                                    Layout.preferredWidth: 48
                                    radius: root.rad6
                                    color: root.cCard
                                    border.width: 1
                                    border.color: root.cBorder
                                    Text {
                                        anchors.fill: parent
                                        horizontalAlignment: Text.AlignHCenter
                                        verticalAlignment: Text.AlignVCenter
                                        text: "COPY"
                                        textFormat: Text.PlainText
                                        font.family: root.fMono
                                        font.pixelSize: 9
                                        color: root.cText
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        hoverEnabled: false
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.copyText("sudo pacman -S kdeconnect scrcpy android-tools")
                                    }
                                }
                            }
                        }
                    }
                }

                // Quick launch row (scrcpy / LocalSend)
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 36
                        radius: root.rad10
                        color: root.backends.scrcpy ? root.cAccent : root.cCard
                        border.width: 1
                        border.color: root.backends.scrcpy ? root.cAccent : root.cBorder
                        Text {
                            anchors.fill: parent
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            text: root.adbDevices.length > 0
                                  ? ("MIRROR PHONE (SCRCPY · " + root.adbDevices.length + ")")
                                  : "MIRROR PHONE (SCRCPY)"
                            textFormat: Text.PlainText
                            font.family: root.fMono
                            font.pixelSize: 10
                            font.bold: true
                            color: root.backends.scrcpy ? root.cOnAccent : root.cTextDim
                        }
                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: false
                            enabled: Boolean(root.backends.scrcpy)
                            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: root.runAction(["launch-scrcpy", root.firstAdbSerial], null, null)
                        }
                    }
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 36
                        radius: root.rad10
                        color: root.backends.localsend ? root.cElevated : root.cCard
                        border.width: 1
                        border.color: root.cBorder
                        Text {
                            anchors.fill: parent
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            text: "OPEN LOCALSEND"
                            textFormat: Text.PlainText
                            font.family: root.fMono
                            font.pixelSize: 10
                            font.bold: true
                            color: root.backends.localsend ? root.cText : root.cTextDim
                        }
                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: false
                            enabled: Boolean(root.backends.localsend)
                            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: root.runAction(["launch-localsend"], null, null)
                        }
                    }
                }

                // Devices & Share inputs
                Flickable {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    pixelAligned: true
                    interactive: contentHeight > height
                    contentHeight: dvCol.implicitHeight
                    boundsBehavior: Flickable.StopAtBounds

                    ColumnLayout {
                        id: dvCol
                        width: parent.width
                        spacing: 8

                        Text {
                            text: "PAIRED PHONES (" + root.kdeDevices.length + ")"
                            textFormat: Text.PlainText
                            font.family: root.fMono
                            font.pixelSize: 10
                            font.bold: true
                            color: root.cAccent
                        }

                        Rectangle {
                            visible: root.kdeDevices.length === 0
                            Layout.fillWidth: true
                            Layout.preferredHeight: 46
                            radius: root.rad10
                            color: root.cCard
                            border.width: 1
                            border.color: root.cBorder
                            Text {
                                anchors.fill: parent
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                                text: root.backends.kdeconnect ? "No reachable KDE Connect devices" : "KDE Connect not installed"
                                textFormat: Text.PlainText
                                font.family: root.fMono
                                font.pixelSize: 10
                                color: root.cTextDim
                            }
                        }

                        Repeater {
                            model: root.kdeDevices
                            delegate: Rectangle {
                                id: phCard
                                required property var modelData
                                readonly property string devId: String(modelData.id || "")
                                readonly property int bat: modelData.battery !== undefined ? modelData.battery : -1

                                Layout.fillWidth: true
                                implicitHeight: Math.round(phCol.implicitHeight + 18)
                                radius: root.rad12
                                color: root.cCard
                                border.width: 1
                                border.color: root.cAccent

                                Column {
                                    id: phCol
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.top: parent.top
                                    anchors.margins: 9
                                    spacing: 6

                                    RowLayout {
                                        width: parent.width
                                        spacing: 8
                                        Text {
                                            text: "󰄜"
                                            textFormat: Text.PlainText
                                            font.family: root.fMono
                                            font.pixelSize: 16
                                            color: root.cAccent
                                        }
                                        Text {
                                            Layout.fillWidth: true
                                            elide: Text.ElideRight
                                            text: phCard.modelData.name
                                            textFormat: Text.PlainText
                                            font.family: root.fDisplay
                                            font.pixelSize: 13
                                            font.bold: true
                                            color: root.cText
                                        }
                                        Text {
                                            visible: phCard.bat >= 0
                                            text: phCard.bat + "%" + (phCard.modelData.charging ? " ⚡" : "")
                                            textFormat: Text.PlainText
                                            font.family: root.fMono
                                            font.pixelSize: 11
                                            font.bold: true
                                            color: root.cSuccess
                                        }
                                        Rectangle {
                                            Layout.preferredHeight: 24
                                            Layout.preferredWidth: 58
                                            radius: root.rad6
                                            color: root.cAccent
                                            Text {
                                                anchors.fill: parent
                                                horizontalAlignment: Text.AlignHCenter
                                                verticalAlignment: Text.AlignVCenter
                                                text: "RING"
                                                textFormat: Text.PlainText
                                                font.family: root.fMono
                                                font.pixelSize: 9
                                                font.bold: true
                                                color: root.cOnAccent
                                            }
                                            MouseArea {
                                                anchors.fill: parent
                                                hoverEnabled: false
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    root.setTransientStatus("Ringing " + phCard.modelData.name + "…");
                                                    root.runAction(["ring", phCard.devId], null, null);
                                                }
                                            }
                                        }
                                        Rectangle {
                                            Layout.preferredHeight: 24
                                            Layout.preferredWidth: 78
                                            radius: root.rad6
                                            color: root.cElevated
                                            border.width: 1
                                            border.color: root.cBorder
                                            Text {
                                                anchors.fill: parent
                                                horizontalAlignment: Text.AlignHCenter
                                                verticalAlignment: Text.AlignVCenter
                                                text: "CLIPBOARD"
                                                textFormat: Text.PlainText
                                                font.family: root.fMono
                                                font.pixelSize: 9
                                                color: root.cText
                                            }
                                            MouseArea {
                                                anchors.fill: parent
                                                hoverEnabled: false
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    root.setTransientStatus("Sending clipboard…");
                                                    root.runAction(["send-clipboard", phCard.devId], null, null);
                                                }
                                            }
                                        }
                                    }

                                    RowLayout {
                                        width: parent.width
                                        spacing: 6
                                        TextField {
                                            id: shareTxt
                                            Layout.fillWidth: true
                                            implicitHeight: 26
                                            selectByMouse: true
                                            clip: true
                                            placeholderText: "Link or text to share…"
                                            font.family: root.fMono
                                            font.pixelSize: 10
                                            color: root.cText
                                            placeholderTextColor: root.cTextDim
                                            background: Rectangle {
                                                radius: root.rad6
                                                color: root.cElevated
                                                border.width: 1
                                                border.color: root.cBorder
                                            }
                                            Keys.onEscapePressed: {
                                                focus = false;
                                                keyCatcher.forceActiveFocus();
                                            }
                                            onAccepted: {
                                                if (text.trim() === "") return;
                                                root.runAction(["share-text-stdin", phCard.devId], { text: text }, () => { shareTxt.text = ""; });
                                            }
                                        }
                                        Rectangle {
                                            Layout.preferredHeight: 26
                                            Layout.preferredWidth: 62
                                            radius: root.rad6
                                            color: root.cElevated
                                            border.width: 1
                                            border.color: root.cBorder
                                            Text {
                                                anchors.fill: parent
                                                horizontalAlignment: Text.AlignHCenter
                                                verticalAlignment: Text.AlignVCenter
                                                text: "SHARE"
                                                textFormat: Text.PlainText
                                                font.family: root.fMono
                                                font.pixelSize: 9
                                                color: root.cText
                                            }
                                            MouseArea {
                                                anchors.fill: parent
                                                hoverEnabled: false
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    if (shareTxt.text.trim() === "") return;
                                                    root.runAction(["share-text-stdin", phCard.devId], { text: shareTxt.text }, () => { shareTxt.text = ""; });
                                                }
                                            }
                                        }
                                    }

                                    RowLayout {
                                        width: parent.width
                                        spacing: 6
                                        TextField {
                                            id: shareFile
                                            Layout.fillWidth: true
                                            implicitHeight: 26
                                            selectByMouse: true
                                            clip: true
                                            placeholderText: "/path/to/file to send…"
                                            font.family: root.fMono
                                            font.pixelSize: 10
                                            color: root.cText
                                            placeholderTextColor: root.cTextDim
                                            background: Rectangle {
                                                radius: root.rad6
                                                color: root.cElevated
                                                border.width: 1
                                                border.color: root.cBorder
                                            }
                                            Keys.onEscapePressed: {
                                                focus = false;
                                                keyCatcher.forceActiveFocus();
                                            }
                                            onAccepted: {
                                                if (text.trim() === "") return;
                                                root.runAction(["share-file", phCard.devId, text.trim()], null, () => { shareFile.text = ""; });
                                            }
                                        }
                                        Rectangle {
                                            Layout.preferredHeight: 26
                                            Layout.preferredWidth: 62
                                            radius: root.rad6
                                            color: root.cElevated
                                            border.width: 1
                                            border.color: root.cBorder
                                            Text {
                                                anchors.fill: parent
                                                horizontalAlignment: Text.AlignHCenter
                                                verticalAlignment: Text.AlignVCenter
                                                text: "SEND"
                                                textFormat: Text.PlainText
                                                font.family: root.fMono
                                                font.pixelSize: 9
                                                color: root.cText
                                            }
                                            MouseArea {
                                                anchors.fill: parent
                                                hoverEnabled: false
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    if (shareFile.text.trim() === "") return;
                                                    root.runAction(["share-file", phCard.devId, shareFile.text.trim()], null, () => { shareFile.text = ""; });
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        Text {
                            Layout.topMargin: 6
                            text: "LINKED PERIPHERALS (" + root.peripherals.length + ")"
                            textFormat: Text.PlainText
                            font.family: root.fMono
                            font.pixelSize: 10
                            font.bold: true
                            color: root.cAccent
                        }

                        Rectangle {
                            visible: root.peripherals.length === 0
                            Layout.fillWidth: true
                            Layout.preferredHeight: 38
                            radius: root.rad9
                            color: root.cCard
                            border.width: 1
                            border.color: root.cBorder
                            Text {
                                anchors.fill: parent
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                                text: "No linked peripherals detected"
                                textFormat: Text.PlainText
                                font.family: root.fMono
                                font.pixelSize: 10
                                color: root.cTextDim
                            }
                        }

                        Repeater {
                            model: root.peripherals
                            delegate: Rectangle {
                                id: perRow
                                required property var modelData
                                readonly property int pct: modelData.percent !== undefined ? modelData.percent : -1
                                Layout.fillWidth: true
                                Layout.preferredHeight: 38
                                radius: root.rad9
                                color: root.cCard
                                border.width: 1
                                border.color: root.cBorder
                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 10
                                    anchors.rightMargin: 10
                                    Text {
                                        text: perRow.modelData.kind === "bluetooth" ? "󰋋" : "󰍽"
                                        textFormat: Text.PlainText
                                        font.family: root.fMono
                                        font.pixelSize: 13
                                        color: root.cAccent
                                    }
                                    Text {
                                        Layout.fillWidth: true
                                        elide: Text.ElideRight
                                        text: perRow.modelData.name
                                        textFormat: Text.PlainText
                                        font.family: root.fDisplay
                                        font.pixelSize: 11
                                        color: root.cText
                                    }
                                    Text {
                                        text: perRow.pct >= 0 ? (perRow.pct + "%") : "Connected"
                                        textFormat: Text.PlainText
                                        font.family: root.fMono
                                        font.pixelSize: 10
                                        font.bold: true
                                        color: root.cSuccess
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
