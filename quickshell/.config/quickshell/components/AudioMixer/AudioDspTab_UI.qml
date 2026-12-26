// =========================================================================
// [UI] DEVX AUDIO MIXER — LAZY DSP / MIC FX TAB (RNNOISE + EASYEFFECTS)
// =========================================================================
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../../theme"

Flickable {
    id: dspRoot
    required property var host

    readonly property bool animOn: !Theme.uiPerfMode && !Theme.uiReduceMotion && host.d(100) > 0
    property bool busy: false
    property bool eeInstalled: false
    property bool eeRunning: false
    property bool rnnoiseActive: false
    property bool rnnoiseAvailable: false
    property string rnnoiseBackend: "none"
    property string activeOutputPreset: ""
    property string activeInputPreset: ""
    property string installHint: "sudo pacman -S easyeffects lsp-plugins"
    property var outputPresets: []
    property var inputPresets: []

    contentWidth: width
    contentHeight: dspCol.implicitHeight
    interactive: contentHeight > height
    pixelAligned: true
    clip: true
    boundsBehavior: Flickable.StopAtBounds

    Component.onCompleted: refreshDsp()
    Component.onDestruction: {
        if (dspProc.running) dspProc.running = false;
    }

    function applyPayload(raw: string): void {
        const s = (raw || "").trim();
        if (!s) return;
        try {
            const d = JSON.parse(s);
            if (d.installed !== undefined) eeInstalled = Boolean(d.installed);
            if (d.running !== undefined) eeRunning = Boolean(d.running);
            if (d.rnnoiseActive !== undefined) rnnoiseActive = Boolean(d.rnnoiseActive);
            if (d.rnnoiseAvailable !== undefined) rnnoiseAvailable = Boolean(d.rnnoiseAvailable);
            if (d.rnnoiseBackend !== undefined) rnnoiseBackend = String(d.rnnoiseBackend);
            if (d.activeOutputPreset !== undefined) activeOutputPreset = String(d.activeOutputPreset);
            if (d.activeInputPreset !== undefined) activeInputPreset = String(d.activeInputPreset);
            if (d.installHint !== undefined && d.installHint !== "") installHint = String(d.installHint);
            if (Array.isArray(d.outputPresets)) outputPresets = d.outputPresets;
            if (Array.isArray(d.inputPresets)) inputPresets = d.inputPresets;
            if (d.ok === false && d.error) {
                host.errorText = String(d.error);
            } else {
                host.errorText = "";
            }
        } catch (e) {
            host.errorText = "Failed to parse DSP status";
        }
    }

    function refreshDsp(): void {
        if (dspProc.running) return;
        busy = true;
        dspProc.command = [host.helperPath, "--dsp-status"];
        dspProc.running = true;
    }

    function toggleRnnoise(): void {
        if (busy || dspProc.running) return;
        const nextOn = !rnnoiseActive;
        busy = true;
        host.errorText = "";
        host.setTransientStatus(nextOn ? "Enabling RNNoise…" : "Disabling RNNoise…");
        dspProc.command = [host.helperPath, "--dsp-rnnoise", nextOn ? "on" : "off"];
        dspProc.running = true;
    }

    function applyPreset(name: string): void {
        if (!name || busy || dspProc.running) return;
        busy = true;
        host.errorText = "";
        host.setTransientStatus("Applying preset → " + name);
        dspProc.command = [host.helperPath, "--dsp-preset", name];
        dspProc.running = true;
    }

    function copyInstallHint(): void {
        Quickshell.execDetached(["wl-copy", installHint]);
        host.setTransientStatus("Copied: " + installHint);
    }

    Process {
        id: dspProc
        onRunningChanged: if (!running) dspRoot.busy = false
        stdout: StdioCollector {
            onStreamFinished: {
                dspRoot.busy = false;
                dspRoot.applyPayload(text);
            }
        }
        stderr: StdioCollector {
            onStreamFinished: {
                const err = (text || "").trim();
                if (err && dspRoot.host.errorText === "") dspRoot.host.errorText = err.slice(0, 140);
            }
        }
    }

    ColumnLayout {
        id: dspCol
        width: dspRoot.width
        spacing: 10

        // Hero Toggle Card: Mic Noise Suppression (RNNoise)
        Rectangle {
            id: rnnoiseCard
            Layout.fillWidth: true
            implicitHeight: rnnoiseRow.implicitHeight + 24
            radius: dspRoot.host.rad14
            color: dspRoot.rnnoiseActive ? dspRoot.host.cSuccessTint : dspRoot.host.cCard
            border.width: 1
            border.color: dspRoot.rnnoiseActive ? dspRoot.host.cSuccess : dspRoot.host.cBorder
            opacity: dspRoot.busy ? 0.72 : 1.0
            scale: (dspRoot.animOn && rnnoiseMa.pressed) ? 0.97 : 1.0

            Behavior on scale {
                enabled: dspRoot.animOn
                NumberAnimation {
                    duration: rnnoiseMa.pressed ? 80 : dspRoot.host.d(180)
                    easing.type: rnnoiseMa.pressed ? Easing.OutQuad : Easing.OutBack
                    easing.overshoot: 1.2
                }
            }
            Behavior on color {
                enabled: dspRoot.animOn
                ColorAnimation { duration: dspRoot.host.d(150) }
            }

            RowLayout {
                id: rnnoiseRow
                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 14; rightMargin: 14 }
                spacing: 12

                Rectangle {
                    Layout.preferredWidth: 38
                    Layout.preferredHeight: 38
                    radius: dspRoot.host.rad10
                    color: dspRoot.rnnoiseActive ? dspRoot.host.cSuccess : dspRoot.host.cElevated

                    Text {
                        anchors.centerIn: parent
                        text: dspRoot.rnnoiseActive ? "󰍬" : "󰍭"
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        font.family: dspRoot.host.fMono
                        font.pixelSize: 16
                        color: dspRoot.rnnoiseActive ? "#FFFFFF" : dspRoot.host.cTextDim
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        Text {
                            text: "Mic Noise Suppression (RNNoise)"
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: dspRoot.host.fDisplay
                            font.pixelSize: dspRoot.host.fs12
                            font.bold: true
                            color: dspRoot.host.cText
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }

                        Rectangle {
                            Layout.preferredHeight: 18
                            Layout.preferredWidth: badgeLbl.implicitWidth + 12
                            radius: 9
                            color: dspRoot.rnnoiseActive ? dspRoot.host.cSuccess : dspRoot.host.cElevated

                            Text {
                                id: badgeLbl
                                anchors.centerIn: parent
                                text: dspRoot.rnnoiseActive ? "ACTIVE" : "OFF"
                                textFormat: Text.PlainText
                                renderType: Text.QtRendering
                                font.family: dspRoot.host.fMono
                                font.pixelSize: 9
                                font.bold: true
                                color: dspRoot.rnnoiseActive ? "#FFFFFF" : dspRoot.host.cTextDim
                            }
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        text: {
                            if (dspRoot.rnnoiseBackend === "pipewire") return "PipeWire RNNoise filter-chain · instant mic switch";
                            if (dspRoot.eeInstalled) {
                                return dspRoot.eeRunning
                                    ? "EasyEffects service active · neural voice isolation"
                                    : "EasyEffects ready · starts automatically on toggle";
                            }
                            return "Requires EasyEffects or PipeWire RNNoise filter-chain";
                        }
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        font.family: dspRoot.host.fMono
                        font.pixelSize: dspRoot.host.fs10
                        color: dspRoot.host.cTextDim
                        elide: Text.ElideRight
                    }
                }

                // Tactile iOS toggle switch
                Rectangle {
                    id: rnSwitch
                    Layout.preferredWidth: 44
                    Layout.preferredHeight: 24
                    radius: 12
                    color: dspRoot.rnnoiseActive ? dspRoot.host.cSuccess : dspRoot.host.cElevated
                    border.width: 1
                    border.color: dspRoot.rnnoiseActive ? dspRoot.host.cSuccess : dspRoot.host.cBorder

                    Rectangle {
                        width: 18
                        height: 18
                        radius: 9
                        anchors.verticalCenter: parent.verticalCenter
                        x: 3
                        color: dspRoot.rnnoiseActive ? "#FFFFFF" : dspRoot.host.cTextDim
                        transform: Translate {
                            x: dspRoot.rnnoiseActive ? 20 : 0
                            Behavior on x {
                                enabled: dspRoot.animOn
                                NumberAnimation { duration: dspRoot.host.d(190); easing.type: Easing.OutBack; easing.overshoot: 0.9 }
                            }
                        }
                    }
                }
            }

            MouseArea {
                id: rnnoiseMa
                anchors.fill: parent
                enabled: !dspRoot.busy
                hoverEnabled: false
                cursorShape: Qt.PointingHandCursor
                onClicked: dspRoot.toggleRnnoise()
            }
        }

        // Install Hint Banner (shown when EasyEffects is not installed)
        Rectangle {
            visible: !dspRoot.eeInstalled
            Layout.fillWidth: true
            implicitHeight: hintCol.implicitHeight + 20
            radius: dspRoot.host.rad12
            color: dspRoot.host.cCard
            border.width: 1
            border.color: dspRoot.host.cBorder

            ColumnLayout {
                id: hintCol
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 10 }
                spacing: 6

                Text {
                    text: "EASYEFFECTS NOT INSTALLED"
                    textFormat: Text.PlainText
                    renderType: Text.QtRendering
                    font.family: dspRoot.host.fMono
                    font.pixelSize: 10
                    font.bold: true
                    color: dspRoot.host.cWarning
                }

                Text {
                    Layout.fillWidth: true
                    wrapMode: Text.WordWrap
                    text: "Install EasyEffects + LSP Plugins to unlock 30-band Output EQ, Bass Enhancer, Compressor & RNNoise mic presets."
                    textFormat: Text.PlainText
                    renderType: Text.QtRendering
                    font.family: dspRoot.host.fDisplay
                    font.pixelSize: dspRoot.host.fs11
                    color: dspRoot.host.cTextDim
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 30
                    radius: dspRoot.host.rad8
                    color: dspRoot.host.cElevated
                    border.width: 1
                    border.color: dspRoot.host.cBorder
                    scale: (dspRoot.animOn && copyHintMa.pressed) ? 0.97 : 1.0

                    Behavior on scale {
                        enabled: dspRoot.animOn
                        NumberAnimation { duration: 120; easing.type: Easing.OutCubic }
                    }

                    RowLayout {
                        anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                        spacing: 6

                        Text {
                            Layout.fillWidth: true
                            text: dspRoot.installHint
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: dspRoot.host.fMono
                            font.pixelSize: 10
                            color: dspRoot.host.cText
                            elide: Text.ElideRight
                        }

                        Text {
                            text: "COPY"
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: dspRoot.host.fMono
                            font.pixelSize: 9
                            font.bold: true
                            color: dspRoot.host.cAccent
                        }
                    }

                    MouseArea {
                        id: copyHintMa
                        anchors.fill: parent
                        hoverEnabled: false
                        cursorShape: Qt.PointingHandCursor
                        onClicked: dspRoot.copyInstallHint()
                    }
                }
            }
        }

        // Output EQ Presets Section
        RowLayout {
            Layout.fillWidth: true
            Layout.topMargin: 2
            spacing: 6

            Text {
                text: "OUTPUT EQ PRESETS (" + dspRoot.outputPresets.length + ")"
                textFormat: Text.PlainText
                renderType: Text.QtRendering
                font.family: dspRoot.host.fMono
                font.pixelSize: 10
                font.bold: true
                color: dspRoot.host.cAccent
            }

            Item { Layout.fillWidth: true }

            Text {
                visible: dspRoot.activeOutputPreset !== ""
                text: "ACTIVE: " + dspRoot.activeOutputPreset
                textFormat: Text.PlainText
                renderType: Text.QtRendering
                font.family: dspRoot.host.fMono
                font.pixelSize: 9
                color: dspRoot.host.cTextDim
            }
        }

        Rectangle {
            visible: dspRoot.outputPresets.length === 0
            Layout.fillWidth: true
            Layout.preferredHeight: 44
            radius: dspRoot.host.rad12
            color: dspRoot.host.cCard
            border.width: 1
            border.color: dspRoot.host.cBorder

            Text {
                anchors.fill: parent
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                text: dspRoot.eeInstalled
                    ? "No Output EQ presets in ~/.config/easyeffects/output"
                    : "Presets appear here after installing EasyEffects"
                textFormat: Text.PlainText
                renderType: Text.QtRendering
                font.family: dspRoot.host.fMono
                font.pixelSize: 10
                color: dspRoot.host.cTextDim
            }
        }

        GridLayout {
            visible: dspRoot.outputPresets.length > 0
            Layout.fillWidth: true
            columns: 2
            columnSpacing: 8
            rowSpacing: 8

            Repeater {
                model: dspRoot.outputPresets
                delegate: Rectangle {
                    id: outCard
                    required property string modelData
                    readonly property bool isActive: dspRoot.activeOutputPreset === modelData

                    Layout.fillWidth: true
                    Layout.preferredHeight: 40
                    radius: dspRoot.host.rad10
                    color: isActive ? dspRoot.host.cAccent : dspRoot.host.cCard
                    border.width: 1
                    border.color: isActive ? dspRoot.host.cAccent : dspRoot.host.cBorder
                    scale: (dspRoot.animOn && outMa.pressed) ? 0.95 : 1.0

                    Behavior on scale {
                        enabled: dspRoot.animOn
                        NumberAnimation {
                            duration: outMa.pressed ? 70 : dspRoot.host.d(170)
                            easing.type: outMa.pressed ? Easing.OutQuad : Easing.OutBack
                            easing.overshoot: 1.3
                        }
                    }

                    RowLayout {
                        anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                        spacing: 6

                        Text {
                            text: "󰺢"
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: dspRoot.host.fMono
                            font.pixelSize: 12
                            color: outCard.isActive ? dspRoot.host.cOnAccent : dspRoot.host.cAccent
                        }

                        Text {
                            Layout.fillWidth: true
                            text: outCard.modelData
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: dspRoot.host.fDisplay
                            font.pixelSize: dspRoot.host.fs11
                            font.bold: outCard.isActive
                            color: outCard.isActive ? dspRoot.host.cOnAccent : dspRoot.host.cText
                            elide: Text.ElideRight
                        }
                    }

                    MouseArea {
                        id: outMa
                        anchors.fill: parent
                        enabled: !dspRoot.busy
                        hoverEnabled: false
                        cursorShape: Qt.PointingHandCursor
                        onClicked: dspRoot.applyPreset(outCard.modelData)
                    }
                }
            }
        }

        // Input Mic Presets Section
        RowLayout {
            Layout.fillWidth: true
            Layout.topMargin: 2
            spacing: 6

            Text {
                text: "INPUT MIC PRESETS (" + dspRoot.inputPresets.length + ")"
                textFormat: Text.PlainText
                renderType: Text.QtRendering
                font.family: dspRoot.host.fMono
                font.pixelSize: 10
                font.bold: true
                color: dspRoot.host.cSuccess
            }

            Item { Layout.fillWidth: true }

            Text {
                visible: dspRoot.activeInputPreset !== ""
                text: "ACTIVE: " + dspRoot.activeInputPreset
                textFormat: Text.PlainText
                renderType: Text.QtRendering
                font.family: dspRoot.host.fMono
                font.pixelSize: 9
                color: dspRoot.host.cTextDim
            }
        }

        Rectangle {
            visible: dspRoot.inputPresets.length === 0
            Layout.fillWidth: true
            Layout.preferredHeight: 44
            radius: dspRoot.host.rad12
            color: dspRoot.host.cCard
            border.width: 1
            border.color: dspRoot.host.cBorder

            Text {
                anchors.fill: parent
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                text: dspRoot.eeInstalled
                    ? "No Input presets yet (toggle RNNoise to auto-create DevX-RNNoise)"
                    : "No Input mic presets detected"
                textFormat: Text.PlainText
                renderType: Text.QtRendering
                font.family: dspRoot.host.fMono
                font.pixelSize: 10
                color: dspRoot.host.cTextDim
            }
        }

        GridLayout {
            visible: dspRoot.inputPresets.length > 0
            Layout.fillWidth: true
            columns: 2
            columnSpacing: 8
            rowSpacing: 8

            Repeater {
                model: dspRoot.inputPresets
                delegate: Rectangle {
                    id: inCard
                    required property string modelData
                    readonly property bool isActive: dspRoot.activeInputPreset === modelData

                    Layout.fillWidth: true
                    Layout.preferredHeight: 40
                    radius: dspRoot.host.rad10
                    color: isActive ? dspRoot.host.cSuccess : dspRoot.host.cCard
                    border.width: 1
                    border.color: isActive ? dspRoot.host.cSuccess : dspRoot.host.cBorder
                    scale: (dspRoot.animOn && inMa.pressed) ? 0.95 : 1.0

                    Behavior on scale {
                        enabled: dspRoot.animOn
                        NumberAnimation {
                            duration: inMa.pressed ? 70 : dspRoot.host.d(170)
                            easing.type: inMa.pressed ? Easing.OutQuad : Easing.OutBack
                            easing.overshoot: 1.3
                        }
                    }

                    RowLayout {
                        anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                        spacing: 6

                        Text {
                            text: "󰍬"
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: dspRoot.host.fMono
                            font.pixelSize: 12
                            color: inCard.isActive ? "#FFFFFF" : dspRoot.host.cSuccess
                        }

                        Text {
                            Layout.fillWidth: true
                            text: inCard.modelData
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: dspRoot.host.fDisplay
                            font.pixelSize: dspRoot.host.fs11
                            font.bold: inCard.isActive
                            color: inCard.isActive ? "#FFFFFF" : dspRoot.host.cText
                            elide: Text.ElideRight
                        }
                    }

                    MouseArea {
                        id: inMa
                        anchors.fill: parent
                        enabled: !dspRoot.busy
                        hoverEnabled: false
                        cursorShape: Qt.PointingHandCursor
                        onClicked: dspRoot.applyPreset(inCard.modelData)
                    }
                }
            }
        }

        // Bottom Action Row: Open EasyEffects + Refresh DSP
        RowLayout {
            Layout.fillWidth: true
            Layout.topMargin: 4
            spacing: 8

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 36
                radius: dspRoot.host.rad10
                color: dspRoot.eeInstalled ? dspRoot.host.cAccent : dspRoot.host.cElevated
                border.width: 1
                border.color: dspRoot.eeInstalled ? dspRoot.host.cAccent : dspRoot.host.cBorder
                opacity: dspRoot.eeInstalled ? 1.0 : 0.65
                scale: (dspRoot.animOn && openEeMa.pressed) ? 0.96 : 1.0

                Behavior on scale {
                    enabled: dspRoot.animOn
                    NumberAnimation {
                        duration: openEeMa.pressed ? 70 : dspRoot.host.d(170)
                        easing.type: openEeMa.pressed ? Easing.OutQuad : Easing.OutBack
                        easing.overshoot: 1.3
                    }
                }

                Text {
                    anchors.centerIn: parent
                    text: dspRoot.eeInstalled ? "Open EasyEffects EQ" : "EasyEffects Not Found"
                    textFormat: Text.PlainText
                    renderType: Text.QtRendering
                    font.family: dspRoot.host.fDisplay
                    font.pixelSize: dspRoot.host.fs11
                    font.bold: true
                    color: dspRoot.eeInstalled ? dspRoot.host.cOnAccent : dspRoot.host.cTextDim
                }

                MouseArea {
                    id: openEeMa
                    anchors.fill: parent
                    hoverEnabled: false
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (dspRoot.eeInstalled) {
                            Quickshell.execDetached(["easyeffects"]);
                            dspRoot.host.setTransientStatus("Launching EasyEffects…");
                        } else {
                            dspRoot.copyInstallHint();
                        }
                    }
                }
            }

            Rectangle {
                Layout.preferredWidth: 88
                Layout.preferredHeight: 36
                radius: dspRoot.host.rad10
                color: dspRoot.host.cCard
                border.width: 1
                border.color: dspRoot.host.cBorder
                opacity: dspRoot.busy ? 0.5 : 1.0
                scale: (dspRoot.animOn && refDspMa.pressed) ? 0.95 : 1.0

                Behavior on scale {
                    enabled: dspRoot.animOn
                    NumberAnimation {
                        duration: refDspMa.pressed ? 70 : dspRoot.host.d(170)
                        easing.type: refDspMa.pressed ? Easing.OutQuad : Easing.OutBack
                        easing.overshoot: 1.3
                    }
                }

                Text {
                    anchors.centerIn: parent
                    text: "󰑐 Refresh"
                    textFormat: Text.PlainText
                    renderType: Text.QtRendering
                    font.family: dspRoot.host.fMono
                    font.pixelSize: 10
                    font.bold: true
                    color: dspRoot.host.cText
                }

                MouseArea {
                    id: refDspMa
                    anchors.fill: parent
                    enabled: !dspRoot.busy
                    hoverEnabled: false
                    cursorShape: Qt.PointingHandCursor
                    onClicked: dspRoot.refreshDsp()
                }
            }
        }
    }
}
