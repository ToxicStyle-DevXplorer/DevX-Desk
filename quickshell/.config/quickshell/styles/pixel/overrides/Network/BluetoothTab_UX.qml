pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io

Item {
    id: btRoot

    required property var host
    required property bool tabActive

    readonly property string helperPath: decodeURIComponent(
        Qt.resolvedUrl("../../../../scripts/blueteeth_helper").toString().replace(/^file:\/\//, "")
    )
    readonly property var emptyList: []

    property bool adapterAvailable: true
    property bool btPowered: false
    property string adapterName: "Bluetooth"
    property var devices: []
    property var sinks: []
    property var activeSink: null
    property int connectedCount: 0
    property int localVol: 0

    property bool busy: false
    property bool scanning: false
    property string busyMac: ""
    property string forgetConfirmMac: ""
    property string statusText: ""
    property string errorText: ""

    property string _lastDevicesJson: ""
    property string _lastSinksJson: ""
    property int _pendingVolPct: -1
    property bool _volDragging: false

    function setTransientStatus(msg: string): void {
        statusText = msg;
        if (msg !== "") statusClearTimer.restart();
        else statusClearTimer.stop();
    }

    function armForget(mac: string): void {
        forgetConfirmMac = mac;
        if (mac !== "") forgetResetTimer.restart();
        else forgetResetTimer.stop();
    }

    function applyPayload(data: var): void {
        if (!data) return;
        if (data.error) {
            errorText = String(data.error);
            return;
        }
        errorText = "";
        if (data.message) setTransientStatus(String(data.message));

        if (data.controller) {
            adapterAvailable = Boolean(data.controller.available);
            btPowered = Boolean(data.controller.powered);
            adapterName = data.controller.name || "Bluetooth";
        }
        if (Array.isArray(data.devices)) {
            const dj = JSON.stringify(data.devices);
            if (dj !== _lastDevicesJson) {
                _lastDevicesJson = dj;
                devices = data.devices;
                let c = 0;
                for (let i = 0; i < data.devices.length; i++) {
                    if (data.devices[i] && data.devices[i].connected) c++;
                }
                connectedCount = c;
            }
        }
        if (Array.isArray(data.sinks)) {
            const sj = JSON.stringify(data.sinks);
            if (sj !== _lastSinksJson) {
                _lastSinksJson = sj;
                sinks = data.sinks;
            }
        }
        if (data.activeSink !== undefined) {
            activeSink = data.activeSink || null;
            if (activeSink && !_volDragging) {
                localVol = Math.min(100, Number(activeSink.volume) || 0);
            }
        }
    }

    function runCmd(args: var, onDone: var): void {
        const proc = helperFactory.createObject(btRoot, {
            command: [btRoot.helperPath].concat(args)
        });
        proc.finished.connect(function(out) {
            let parsed = null;
            try {
                const raw = (out || "").trim();
                if (raw) parsed = JSON.parse(raw);
            } catch (e) {
                btRoot.errorText = "Bluetooth helper parse error";
            }
            if (parsed) btRoot.applyPayload(parsed);
            if (onDone) onDone(parsed);
            proc.destroy();
        });
        proc.running = true;
    }

    function sendAudioCmd(args: var): void {
        if (audioProc.running) audioProc.running = false;
        audioProc.command = [btRoot.helperPath].concat(args);
        audioProc.running = true;
    }

    function refreshStatus(): void {
        if (statusProc.running) return;
        errorText = "";
        statusProc.command = [btRoot.helperPath, "status"];
        statusProc.running = true;
    }

    function togglePower(): void {
        if (busy) return;
        busy = true;
        errorText = "";
        statusClearTimer.stop();
        statusText = btPowered ? "Turning Bluetooth off…" : "Turning Bluetooth on…";
        runCmd(["power", btPowered ? "off" : "on"], function() { btRoot.busy = false; });
    }

    function startScan(): void {
        if (scanning || !btPowered) return;
        scanning = true;
        errorText = "";
        statusClearTimer.stop();
        statusText = "Scanning for nearby devices (6s)…";
        runCmd(["scan"], function() { btRoot.scanning = false; });
    }

    function toggleDevice(dev: var): void {
        if (!dev || busyMac !== "") return;
        busyMac = dev.mac;
        errorText = "";
        statusClearTimer.stop();
        const action = dev.connected ? "disconnect" : "connect";
        statusText = (dev.connected ? "Disconnecting " : "Connecting to ") + dev.name + "…";
        runCmd([action, dev.mac], function() { btRoot.busyMac = ""; });
    }

    function forgetDevice(dev: var): void {
        if (!dev || busyMac !== "") return;
        busyMac = dev.mac;
        errorText = "";
        armForget("");
        statusClearTimer.stop();
        statusText = "Removing " + dev.name + "…";
        runCmd(["remove", dev.mac], function() { btRoot.busyMac = ""; });
    }

    function switchSink(sink: var): void {
        if (!sink || sink.isDefault) return;
        errorText = "";
        setTransientStatus("Switched audio output to " + sink.name);
        sendAudioCmd(["set-sink", String(sink.id), "--audio-only"]);
    }

    function scheduleVolume(pct: real, immediate: bool): void {
        const clamped = Math.max(0, Math.min(100, Math.round(pct)));
        localVol = clamped;
        if (immediate) {
            volThrottleTimer.stop();
            _pendingVolPct = -1;
            sendAudioCmd(["set-volume", String(clamped), "--audio-only"]);
        } else {
            _pendingVolPct = clamped;
            if (!volThrottleTimer.running) volThrottleTimer.start();
        }
    }

    function toggleMute(): void {
        errorText = "";
        sendAudioCmd(["toggle-mute", "--audio-only"]);
    }

    function deviceGlyph(dev: var): string {
        const ic = (dev && dev.icon ? String(dev.icon) : "").toLowerCase();
        if (ic.indexOf("head") >= 0 || (dev && dev.isAudio)) return "\uf025";
        if (ic.indexOf("keyboard") >= 0) return "\uf11c";
        if (ic.indexOf("mouse") >= 0) return "\uf245";
        if (ic.indexOf("phone") >= 0) return "\uf10b";
        if (ic.indexOf("gaming") >= 0 || ic.indexOf("joypad") >= 0) return "\uf11b";
        return "\uf293";
    }

    function sinkGlyph(sink: var): string {
        if (!sink) return "\uf028";
        if (sink.kind === "bluetooth") return "\uf025";
        if (sink.kind === "external") return "\uf108";
        return "\uf109";
    }

    onTabActiveChanged: {
        if (tabActive) {
            openRefreshTimer.restart();
        } else {
            openRefreshTimer.stop();
            statusClearTimer.stop();
            forgetResetTimer.stop();
            volThrottleTimer.stop();
            if (statusProc.running) statusProc.running = false;
            armForget("");
        }
    }

    Component.onCompleted: {
        if (tabActive) openRefreshTimer.restart();
    }

    Component.onDestruction: {
        openRefreshTimer.stop();
        statusClearTimer.stop();
        forgetResetTimer.stop();
        volThrottleTimer.stop();
        pollTimer.stop();
        if (statusProc.running) statusProc.running = false;
        if (audioProc.running) audioProc.running = false;
    }

    Timer {
        id: openRefreshTimer
        interval: 60
        repeat: false
        onTriggered: if (btRoot.tabActive) btRoot.refreshStatus()
    }

    Timer {
        id: pollTimer
        interval: 4500
        repeat: true
        running: btRoot.tabActive && btRoot.host.overlayVisible && !btRoot.scanning && btRoot.busyMac === ""
        onTriggered: btRoot.refreshStatus()
    }

    Timer {
        id: statusClearTimer
        interval: 3200
        repeat: false
        onTriggered: if (!btRoot.busy && !btRoot.scanning && btRoot.busyMac === "") btRoot.statusText = ""
    }

    Timer {
        id: forgetResetTimer
        interval: 3500
        repeat: false
        onTriggered: btRoot.forgetConfirmMac = ""
    }

    Timer {
        id: volThrottleTimer
        interval: 60
        repeat: false
        onTriggered: {
            if (btRoot._pendingVolPct >= 0) {
                const v = btRoot._pendingVolPct;
                btRoot._pendingVolPct = -1;
                btRoot.sendAudioCmd(["set-volume", String(v), "--audio-only"]);
            }
        }
    }

    Process {
        id: statusProc
        stdout: StdioCollector {
            onStreamFinished: {
                const raw = (text || "").trim();
                if (!raw) return;
                try { btRoot.applyPayload(JSON.parse(raw)); } catch (e) {}
            }
        }
    }

    Process {
        id: audioProc
        stdout: StdioCollector {
            onStreamFinished: {
                const raw = (text || "").trim();
                if (!raw) return;
                try { btRoot.applyPayload(JSON.parse(raw)); } catch (e) {}
            }
        }
    }

    Component {
        id: helperFactory
        Process {
            id: p
            property string outBuf: ""
            property bool outDone: false
            property bool exitedDone: false
            signal finished(string output)
            function tryEmit(): void {
                if (outDone && exitedDone) p.finished(p.outBuf);
            }
            stdout: StdioCollector {
                onStreamFinished: {
                    p.outBuf = text || "";
                    p.outDone = true;
                    p.tryEmit();
                }
            }
            onExited: {
                p.exitedDone = true;
                p.tryEmit();
            }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 10

        // Adapter summary & quick controls
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 54
            radius: btRoot.host.rad12
            color: btRoot.host.cCard
            border.width: 1
            border.color: btRoot.host.cBorder

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 14
                anchors.rightMargin: 12
                spacing: 10

                Rectangle {
                    Layout.preferredWidth: 32
                    Layout.preferredHeight: 32
                    radius: btRoot.host.rad9
                    color: btRoot.btPowered ? btRoot.host.cAccent14 : btRoot.host.cElevated
                    border.width: 1
                    border.color: btRoot.btPowered ? btRoot.host.cAccent40 : btRoot.host.cBorder

                    Text {
                        anchors.centerIn: parent
                        text: btRoot.btPowered ? "󰂯" : "󰂲"
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        font.family: btRoot.host.fMono
                        font.pixelSize: btRoot.host.fs15
                        color: btRoot.btPowered ? btRoot.host.cAccent : btRoot.host.cTextDim
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2
                    Text {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        text: btRoot.adapterName
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        font.family: btRoot.host.fDisplay
                        font.pixelSize: btRoot.host.fs12
                        font.bold: true
                        color: btRoot.host.cText
                    }
                    Text {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        text: !btRoot.adapterAvailable
                              ? "No Bluetooth adapter detected"
                              : (btRoot.btPowered
                                 ? (btRoot.connectedCount > 0
                                    ? (btRoot.connectedCount + (btRoot.connectedCount === 1 ? " device connected" : " devices connected"))
                                    : "Powered on · Ready to connect")
                                 : "Bluetooth is turned off")
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        font.family: btRoot.host.fMono
                        font.pixelSize: btRoot.host.fs10
                        color: btRoot.btPowered && btRoot.connectedCount > 0 ? btRoot.host.cAccent : btRoot.host.cTextDim
                    }
                }

                // Scan button
                Rectangle {
                    Layout.preferredHeight: 30
                    Layout.preferredWidth: Math.ceil(scanBtnTxt.implicitWidth) + 20
                    radius: btRoot.host.rad9
                    color: btRoot.scanning ? btRoot.host.cAccent14 : btRoot.host.cElevated
                    border.width: 1
                    border.color: (btRoot.scanning || scanBtnMa.containsMouse) ? btRoot.host.cAccent : btRoot.host.cBorder
                    opacity: btRoot.btPowered ? 1.0 : 0.45
                    scale: scanBtnMa.pressed ? 0.94 : 1.0
                    Behavior on scale { enabled: btRoot.host.allowAnims; NumberAnimation { duration: btRoot.host.d(180); easing.type: Easing.OutBack; easing.overshoot: 1.15 } }
                    Behavior on color { enabled: btRoot.host.allowAnims; ColorAnimation { duration: btRoot.host.d(130) } }

                    Text {
                        id: scanBtnTxt
                        anchors.centerIn: parent
                        text: btRoot.scanning ? "󰑐 Scanning…" : "󰑐 Scan"
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        font.family: btRoot.host.fMono
                        font.pixelSize: btRoot.host.fs10
                        font.bold: true
                        color: btRoot.scanning ? btRoot.host.cAccent : btRoot.host.cText
                    }
                    MouseArea {
                        id: scanBtnMa
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: btRoot.btPowered && !btRoot.scanning
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: btRoot.startScan()
                    }
                }

                // Power toggle
                Rectangle {
                    Layout.preferredHeight: 30
                    Layout.preferredWidth: Math.ceil(pwrTxt.implicitWidth) + 20
                    radius: btRoot.host.rad9
                    color: btRoot.btPowered ? btRoot.host.cAccent : btRoot.host.cElevated
                    border.width: 1
                    border.color: btRoot.btPowered ? btRoot.host.cAccent : btRoot.host.cBorder
                    opacity: btRoot.adapterAvailable ? 1.0 : 0.45
                    scale: pwrMa.pressed ? 0.94 : 1.0
                    Behavior on scale { enabled: btRoot.host.allowAnims; NumberAnimation { duration: btRoot.host.d(180); easing.type: Easing.OutBack; easing.overshoot: 1.15 } }
                    Behavior on color { enabled: btRoot.host.allowAnims; ColorAnimation { duration: btRoot.host.d(130) } }

                    Text {
                        id: pwrTxt
                        anchors.centerIn: parent
                        text: btRoot.btPowered ? "󰂯 ON" : "󰂲 OFF"
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        font.family: btRoot.host.fMono
                        font.pixelSize: btRoot.host.fs10
                        font.bold: true
                        color: btRoot.btPowered ? btRoot.host.cOnAccent : btRoot.host.cTextDim
                    }
                    MouseArea {
                        id: pwrMa
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: btRoot.adapterAvailable && !btRoot.busy
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: btRoot.togglePower()
                    }
                }
            }
        }

        // Status / Error line
        Rectangle {
            visible: btRoot.errorText !== "" || btRoot.statusText !== ""
            Layout.fillWidth: true
            Layout.preferredHeight: 28
            radius: btRoot.host.rad8
            color: btRoot.errorText !== "" ? btRoot.host.cDanger14 : btRoot.host.cAccent14
            border.width: 1
            border.color: btRoot.errorText !== "" ? btRoot.host.cDanger40 : btRoot.host.cAccent40

            Text {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                verticalAlignment: Text.AlignVCenter
                elide: Text.ElideRight
                text: btRoot.errorText !== "" ? btRoot.errorText : btRoot.statusText
                textFormat: Text.PlainText
                renderType: Text.QtRendering
                font.family: btRoot.host.fMono
                font.pixelSize: btRoot.host.fs10
                color: btRoot.errorText !== "" ? btRoot.host.cDanger : btRoot.host.cText
            }
        }

        // Devices list header
        RowLayout {
            Layout.fillWidth: true
            Text {
                Layout.fillWidth: true
                text: "DEVICES (" + btRoot.devices.length + ")"
                textFormat: Text.PlainText
                renderType: Text.QtRendering
                font.family: btRoot.host.fMono
                font.pixelSize: btRoot.host.fs10
                font.bold: true
                color: btRoot.host.cTextDim
            }
            Text {
                visible: btRoot.btPowered
                text: "Press R to scan"
                textFormat: Text.PlainText
                renderType: Text.QtRendering
                font.family: btRoot.host.fMono
                font.pixelSize: btRoot.host.fs9
                color: btRoot.host.cTextDim
            }
        }

        // Devices ListView
        ListView {
            id: devList
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: 7
            model: btRoot.devices
            reuseItems: true
            cacheBuffer: 320
            pixelAligned: true
            interactive: contentHeight > height
            boundsBehavior: Flickable.StopAtBounds

            Text {
                anchors.centerIn: parent
                visible: btRoot.devices.length === 0
                text: !btRoot.adapterAvailable
                      ? "Bluetooth adapter unavailable"
                      : (btRoot.btPowered
                         ? (btRoot.scanning ? "Scanning for nearby Bluetooth devices…" : "No Bluetooth devices found — click Scan")
                         : "Turn on Bluetooth to see paired and nearby devices")
                textFormat: Text.PlainText
                renderType: Text.QtRendering
                font.family: btRoot.host.fMono
                font.pixelSize: btRoot.host.fs11
                color: btRoot.host.cTextDim
            }

            delegate: Rectangle {
                id: devRow
                required property var modelData
                required property int index
                readonly property bool isConn: Boolean(modelData && modelData.connected)
                readonly property bool isPaired: Boolean(modelData && modelData.paired)
                readonly property bool isBusy: Boolean(modelData && btRoot.busyMac === modelData.mac)
                readonly property int battVal: (modelData && modelData.battery !== undefined && modelData.battery !== null) ? Number(modelData.battery) : -1

                width: ListView.view ? ListView.view.width : 0
                height: 60
                radius: btRoot.host.rad12
                color: isConn ? btRoot.host.cActiveRowBg : (devMa.containsMouse ? btRoot.host.cElevated : btRoot.host.cCard)
                border.width: 1
                border.color: isConn ? btRoot.host.cAccent : (devMa.containsMouse ? btRoot.host.cBorderActive : btRoot.host.cBorder)

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 14
                    anchors.rightMargin: 12
                    spacing: 12

                    Rectangle {
                        Layout.preferredWidth: 34
                        Layout.preferredHeight: 34
                        radius: btRoot.host.rad9
                        color: devRow.isConn ? btRoot.host.cAccent14 : btRoot.host.cElevated
                        border.width: 1
                        border.color: devRow.isConn ? btRoot.host.cAccent40 : btRoot.host.cBorder

                        Text {
                            anchors.centerIn: parent
                            text: btRoot.deviceGlyph(devRow.modelData)
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: btRoot.host.fMono
                            font.pixelSize: btRoot.host.fs15
                            color: devRow.isConn ? btRoot.host.cAccent : btRoot.host.cText
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 3

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            Text {
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                                text: devRow.modelData ? (devRow.modelData.name || devRow.modelData.mac) : ""
                                textFormat: Text.PlainText
                                renderType: Text.QtRendering
                                font.family: btRoot.host.fDisplay
                                font.pixelSize: btRoot.host.fs12
                                font.bold: true
                                color: btRoot.host.cText
                            }

                            Rectangle {
                                visible: devRow.battVal >= 0
                                Layout.preferredHeight: 18
                                Layout.preferredWidth: Math.ceil(battTxt.implicitWidth) + 10
                                radius: btRoot.host.rad4
                                color: devRow.battVal <= 20 ? btRoot.host.cDanger14 : btRoot.host.cSuccess18
                                Text {
                                    id: battTxt
                                    anchors.centerIn: parent
                                    text: "󰁹 " + devRow.battVal + "%"
                                    textFormat: Text.PlainText
                                    renderType: Text.QtRendering
                                    font.family: btRoot.host.fMono
                                    font.pixelSize: btRoot.host.fs9
                                    font.bold: true
                                    color: devRow.battVal <= 20 ? btRoot.host.cDanger : btRoot.host.cSuccess
                                }
                            }

                            Rectangle {
                                visible: devRow.isConn
                                Layout.preferredHeight: 18
                                Layout.preferredWidth: Math.ceil(connTagTxt.implicitWidth) + 10
                                radius: btRoot.host.rad4
                                color: btRoot.host.cSuccess18
                                Text {
                                    id: connTagTxt
                                    anchors.centerIn: parent
                                    text: "CONNECTED"
                                    textFormat: Text.PlainText
                                    renderType: Text.QtRendering
                                    font.family: btRoot.host.fMono
                                    font.pixelSize: btRoot.host.fs9
                                    font.bold: true
                                    color: btRoot.host.cSuccess
                                }
                            }

                            Rectangle {
                                visible: devRow.isPaired && !devRow.isConn
                                Layout.preferredHeight: 18
                                Layout.preferredWidth: Math.ceil(pairTagTxt.implicitWidth) + 10
                                radius: btRoot.host.rad4
                                color: btRoot.host.cText08
                                Text {
                                    id: pairTagTxt
                                    anchors.centerIn: parent
                                    text: "PAIRED"
                                    textFormat: Text.PlainText
                                    renderType: Text.QtRendering
                                    font.family: btRoot.host.fMono
                                    font.pixelSize: btRoot.host.fs9
                                    color: btRoot.host.cTextDim
                                }
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            text: devRow.modelData
                                  ? (devRow.modelData.mac + (devRow.modelData.isAudio ? " · Audio" : ""))
                                  : ""
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: btRoot.host.fMono
                            font.pixelSize: btRoot.host.fs10
                            color: btRoot.host.cTextDim
                        }
                    }

                    // Forget / Remove paired device (2-step confirmation)
                    Rectangle {
                        id: rmBtn
                        visible: devRow.isPaired
                        readonly property bool armed: Boolean(devRow.modelData && btRoot.forgetConfirmMac === devRow.modelData.mac)
                        Layout.preferredHeight: 28
                        Layout.preferredWidth: Math.ceil(rmTxt.implicitWidth) + 14
                        radius: btRoot.host.rad7
                        color: armed ? btRoot.host.cDanger : "transparent"
                        border.width: 1
                        border.color: armed ? btRoot.host.cDanger : btRoot.host.cBorder
                        scale: rmMa.pressed ? 0.94 : 1.0
                        Behavior on scale { enabled: btRoot.host.allowAnims; NumberAnimation { duration: btRoot.host.d(180); easing.type: Easing.OutBack; easing.overshoot: 1.15 } }

                        Text {
                            id: rmTxt
                            anchors.centerIn: parent
                            text: rmBtn.armed ? "Confirm?" : "󰆴"
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: btRoot.host.fMono
                            font.pixelSize: btRoot.host.fs10
                            font.bold: rmBtn.armed
                            color: rmBtn.armed ? "#FFFFFF" : btRoot.host.cTextDim
                        }
                        MouseArea {
                            id: rmMa
                            anchors.fill: parent
                            hoverEnabled: false
                            enabled: btRoot.busyMac === ""
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                const mac = devRow.modelData.mac;
                                if (btRoot.forgetConfirmMac === mac) {
                                    btRoot.forgetDevice(devRow.modelData);
                                } else {
                                    btRoot.armForget(mac);
                                }
                            }
                        }
                    }

                    // Connect / Disconnect button
                    Rectangle {
                        Layout.preferredHeight: 28
                        Layout.preferredWidth: Math.ceil(actBtnTxt.implicitWidth) + 18
                        radius: btRoot.host.rad7
                        color: devRow.isConn ? btRoot.host.cElevated : btRoot.host.cAccent
                        border.width: 1
                        border.color: devRow.isConn ? btRoot.host.cBorder : btRoot.host.cAccent
                        opacity: devRow.isBusy ? 0.65 : 1.0
                        scale: actBtnMa.pressed ? 0.94 : 1.0
                        Behavior on scale { enabled: btRoot.host.allowAnims; NumberAnimation { duration: btRoot.host.d(180); easing.type: Easing.OutBack; easing.overshoot: 1.15 } }

                        Text {
                            id: actBtnTxt
                            anchors.centerIn: parent
                            text: devRow.isBusy ? "…" : (devRow.isConn ? "Disconnect" : "Connect")
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: btRoot.host.fMono
                            font.pixelSize: btRoot.host.fs10
                            font.bold: true
                            color: devRow.isConn ? btRoot.host.cText : btRoot.host.cOnAccent
                        }
                        MouseArea {
                            id: actBtnMa
                            anchors.fill: parent
                            hoverEnabled: false
                            enabled: btRoot.busyMac === ""
                            cursorShape: Qt.PointingHandCursor
                            onClicked: btRoot.toggleDevice(devRow.modelData)
                        }
                    }
                }

                MouseArea {
                    id: devMa
                    anchors.fill: parent
                    z: -1
                    hoverEnabled: true
                    onDoubleClicked: btRoot.toggleDevice(devRow.modelData)
                }
            }
        }

        // Audio output switcher & volume control
        Rectangle {
            visible: btRoot.sinks.length > 0 || btRoot.activeSink !== null
            Layout.fillWidth: true
            Layout.preferredHeight: audioCol.implicitHeight + 20
            radius: btRoot.host.rad12
            color: btRoot.host.cCard
            border.width: 1
            border.color: btRoot.host.cBorder

            ColumnLayout {
                id: audioCol
                anchors.fill: parent
                anchors.margins: 10
                spacing: 8

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Text {
                        text: "AUDIO OUTPUT"
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        font.family: btRoot.host.fMono
                        font.pixelSize: btRoot.host.fs9
                        font.bold: true
                        color: btRoot.host.cTextDim
                    }

                    Text {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        text: btRoot.activeSink ? btRoot.activeSink.name : ""
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        font.family: btRoot.host.fMono
                        font.pixelSize: btRoot.host.fs10
                        color: btRoot.host.cAccent
                    }

                    // Mute button
                    Rectangle {
                        visible: btRoot.activeSink !== null
                        Layout.preferredHeight: 24
                        Layout.preferredWidth: Math.ceil(muteTxt.implicitWidth) + 14
                        radius: btRoot.host.rad7
                        color: (btRoot.activeSink && btRoot.activeSink.muted) ? btRoot.host.cDanger14 : btRoot.host.cElevated
                        border.width: 1
                        border.color: (btRoot.activeSink && btRoot.activeSink.muted) ? btRoot.host.cDanger40 : btRoot.host.cBorder
                        scale: muteMa.pressed ? 0.94 : 1.0
                        Behavior on scale { enabled: btRoot.host.allowAnims; NumberAnimation { duration: btRoot.host.d(180); easing.type: Easing.OutBack; easing.overshoot: 1.15 } }

                        Text {
                            id: muteTxt
                            anchors.centerIn: parent
                            text: (btRoot.activeSink && btRoot.activeSink.muted) ? "󰖁 Muted" : ("󰕾 " + btRoot.localVol + "%")
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: btRoot.host.fMono
                            font.pixelSize: btRoot.host.fs10
                            font.bold: true
                            color: (btRoot.activeSink && btRoot.activeSink.muted) ? btRoot.host.cDanger : btRoot.host.cText
                        }
                        MouseArea {
                            id: muteMa
                            anchors.fill: parent
                            hoverEnabled: false
                            cursorShape: Qt.PointingHandCursor
                            onClicked: btRoot.toggleMute()
                        }
                    }
                }

                // Volume slider
                Slider {
                    id: volSlider
                    visible: btRoot.activeSink !== null
                    Layout.fillWidth: true
                    Layout.preferredHeight: 20
                    from: 0
                    to: 100
                    stepSize: 1
                    value: btRoot.localVol
                    onPressedChanged: {
                        btRoot._volDragging = pressed;
                        if (!pressed) btRoot.scheduleVolume(value, true);
                    }
                    onMoved: btRoot.scheduleVolume(value, false)

                    background: Rectangle {
                        x: volSlider.leftPadding
                        y: volSlider.topPadding + volSlider.availableHeight / 2 - height / 2
                        width: volSlider.availableWidth
                        height: 6
                        radius: 3
                        color: btRoot.host.cElevated

                        Rectangle {
                            width: volSlider.visualPosition * parent.width
                            height: parent.height
                            radius: 3
                            color: (btRoot.activeSink && btRoot.activeSink.muted) ? btRoot.host.cTextDim : btRoot.host.cAccent
                        }
                    }

                    handle: Rectangle {
                        x: volSlider.leftPadding + volSlider.visualPosition * (volSlider.availableWidth - width)
                        y: volSlider.topPadding + volSlider.availableHeight / 2 - height / 2
                        width: 14
                        height: 14
                        radius: 7
                        color: btRoot.host.cAccent
                        border.width: 2
                        border.color: btRoot.host.cPanelBg
                        scale: volSlider.pressed ? 1.15 : 1.0
                        Behavior on scale { enabled: btRoot.host.allowAnims; NumberAnimation { duration: btRoot.host.d(140); easing.type: Easing.OutBack } }
                    }
                }

                // Sinks row
                Flow {
                    Layout.fillWidth: true
                    spacing: 6

                    Repeater {
                        model: btRoot.sinks
                        delegate: Rectangle {
                            id: sinkPill
                            required property var modelData
                            readonly property bool isDef: Boolean(modelData && modelData.isDefault)
                            height: 26
                            width: Math.min(260, Math.ceil(sinkRow.implicitWidth) + 18)
                            radius: btRoot.host.rad8
                            color: isDef ? btRoot.host.cAccent : btRoot.host.cElevated
                            border.width: 1
                            border.color: isDef ? btRoot.host.cAccent : btRoot.host.cBorder
                            scale: sinkMa.pressed ? 0.94 : 1.0
                            Behavior on scale { enabled: btRoot.host.allowAnims; NumberAnimation { duration: btRoot.host.d(180); easing.type: Easing.OutBack; easing.overshoot: 1.15 } }

                            Row {
                                id: sinkRow
                                anchors.centerIn: parent
                                spacing: 6
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: btRoot.sinkGlyph(sinkPill.modelData)
                                    textFormat: Text.PlainText
                                    renderType: Text.QtRendering
                                    font.family: btRoot.host.fMono
                                    font.pixelSize: btRoot.host.fs10
                                    color: sinkPill.isDef ? btRoot.host.cOnAccent : btRoot.host.cAccent
                                }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: Math.min(implicitWidth, 210)
                                    elide: Text.ElideRight
                                    text: sinkPill.modelData ? sinkPill.modelData.name : ""
                                    textFormat: Text.PlainText
                                    renderType: Text.QtRendering
                                    font.family: btRoot.host.fMono
                                    font.pixelSize: btRoot.host.fs10
                                    font.bold: sinkPill.isDef
                                    color: sinkPill.isDef ? btRoot.host.cOnAccent : btRoot.host.cText
                                }
                            }
                            MouseArea {
                                id: sinkMa
                                anchors.fill: parent
                                hoverEnabled: false
                                cursorShape: Qt.PointingHandCursor
                                onClicked: btRoot.switchSink(sinkPill.modelData)
                            }
                        }
                    }
                }
            }
        }
    }
}
