pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Services.Pipewire
import "../../theme"
import "../Shared"

PanelWindow {
    id: root

    // IPC: quickshell ipc call audiomixer toggle | open | close
    property bool overlayVisible: false
    property bool animShown: false
    property int currentTab: 0      // 0 = Streams & Mic, 1 = Devices & Profiles

    readonly property string helperPath: decodeURIComponent(
        Qt.resolvedUrl("../../scripts/audio_cards_helper.py").toString().replace(/^file:\/\//, "")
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
    function d(ms) { return Theme.uiDur(ms); }
    function fs(n) { return Math.max(9, Math.round(n * Theme.uiFontScale)); }

    property var cards: []
    property string errorText: ""
    property string statusText: ""
    property bool cardsBusy: false

    // Filtered PipeWire nodes
    readonly property var allNodes: (Pipewire.ready && Pipewire.nodes && Pipewire.nodes.values) ? Pipewire.nodes.values : []
    readonly property var streamNodes: {
        let out = [];
        for (let i = 0; i < allNodes.length; i++) {
            const n = allNodes[i];
            if (n && n.audio && n.isStream && n.isSink) out.push(n);
        }
        return out;
    }
    readonly property var sinkNodes: {
        let out = [];
        for (let i = 0; i < allNodes.length; i++) {
            const n = allNodes[i];
            if (n && n.audio && !n.isStream && n.isSink) out.push(n);
        }
        return out;
    }
    readonly property var sourceNodes: {
        let out = [];
        for (let i = 0; i < allNodes.length; i++) {
            const n = allNodes[i];
            if (n && n.audio && !n.isStream && !n.isSink && String(n.name || "").indexOf(".monitor") === -1) out.push(n);
        }
        return out;
    }

    // Track nodes only while overlay is open to avoid idle overhead
    PwObjectTracker {
        objects: root.overlayVisible ? root.allNodes : []
    }

    // Live microphone peak monitor — disabled completely when closed (0% CPU)
    PwNodePeakMonitor {
        id: micPeak
        node: Pipewire.defaultAudioSource
        enabled: root.overlayVisible && Pipewire.defaultAudioSource !== null
    }

    visible: overlayVisible || winBox.opacity > 0.01
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }

    WlrLayershell.namespace: "devx-audiomixer"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: overlayVisible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.exclusionMode: ExclusionMode.Ignore

    function nodeLabel(n) {
        if (!n) return "Unknown";
        const props = n.properties || ({});
        return String(props["application.name"] || props["media.name"] || n.nickname || n.description || n.name || "Audio Node");
    }

    function open() {
        overlayVisible = true;
        animShown = true;
        errorText = "";
        refreshCards();
        keyCatcher.forceActiveFocus();
        if (Theme.uiIsManga) mangaChrome.triggerImpact();
    }

    function close() {
        overlayVisible = false;
        animShown = false;
    }

    function toggle() {
        if (overlayVisible) close();
        else open();
    }

    function refreshCards() {
        if (cardsBusy) return;
        cardsBusy = true;
        cardsProc.command = ["python3", root.helperPath, "cards"];
        cardsProc.running = true;
    }

    function setCardProfile(cardName, profileName) {
        if (cardsBusy) return;
        cardsBusy = true;
        statusText = "Switching profile → " + profileName;
        cardsProc.command = ["python3", root.helperPath, "set-profile", cardName, profileName];
        cardsProc.running = true;
    }

    function setDefaultSink(node) {
        if (!node) return;
        Pipewire.preferredDefaultAudioSink = node;
        Quickshell.execDetached(["wpctl", "set-default", String(node.id)]);
        statusText = "Output → " + nodeLabel(node);
    }

    function setDefaultSource(node) {
        if (!node) return;
        Pipewire.preferredDefaultAudioSource = node;
        Quickshell.execDetached(["wpctl", "set-default", String(node.id)]);
        statusText = "Input → " + nodeLabel(node);
    }

    Process {
        id: cardsProc
        stdout: StdioCollector {
            onStreamFinished: {
                root.cardsBusy = false;
                try {
                    const data = JSON.parse((text || "").trim() || "{}");
                    if (Array.isArray(data.cards)) root.cards = data.cards;
                    root.errorText = data.error ? String(data.error) : "";
                } catch (e) {
                    root.errorText = "Failed to parse audio cards";
                }
            }
        }
    }

    // Inline sharp volume slider component
    component VolBar: Item {
        id: vb
        property real value: 0.0
        property real maxValue: 1.5
        property bool muted: false
        property color fillColor: root.cAccent
        signal moved(real newVal)

        implicitHeight: 22
        Layout.fillWidth: true

        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            height: 6
            radius: 3
            color: Qt.alpha(root.cText, root.isDark ? 0.14 : 0.12)

            Rectangle {
                height: parent.height
                width: Math.max(0, Math.min(parent.width, parent.width * (vb.value / Math.max(0.1, vb.maxValue))))
                radius: 3
                color: vb.muted ? root.cTextDim : vb.fillColor
            }

            // 100% unity marker tick
            Rectangle {
                x: Math.round(parent.width * (1.0 / Math.max(0.1, vb.maxValue)))
                anchors.verticalCenter: parent.verticalCenter
                width: 1
                height: 10
                color: Qt.alpha(root.cText, 0.35)
            }
        }

        Rectangle {
            x: Math.max(0, Math.min(parent.width - width, parent.width * (vb.value / Math.max(0.1, vb.maxValue)) - width * 0.5))
            anchors.verticalCenter: parent.verticalCenter
            width: 12
            height: 12
            radius: 6
            color: vb.muted ? root.cTextDim : vb.fillColor
            border.width: 1.5
            border.color: root.cBg
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            function updateFromX(mx) {
                const ratio = Math.max(0, Math.min(1, mx / Math.max(1, width)));
                vb.moved(ratio * vb.maxValue);
            }
            onPressed: (mouse) => updateFromX(mouse.x)
            onPositionChanged: (mouse) => { if (pressed) updateFromX(mouse.x); }
        }
    }

    Item {
        id: keyCatcher
        anchors.fill: parent
        focus: root.overlayVisible

        Keys.onEscapePressed: root.close()
        Keys.onPressed: (event) => {
            if (event.key === Qt.Key_1) { root.currentTab = 0; event.accepted = true; }
            else if (event.key === Qt.Key_2) { root.currentTab = 1; event.accepted = true; }
            else if (event.key === Qt.Key_R) { root.refreshCards(); event.accepted = true; }
        }

        Rectangle {
            anchors.fill: parent
            color: Qt.alpha("#000000", root.isDark ? 0.48 : 0.24)
            opacity: winBox.opacity
            MouseArea { anchors.fill: parent; onClicked: root.close() }
        }

        Rectangle {
            id: winBox
            width: Math.min(640, parent.width - 36)
            height: Math.min(720, parent.height - 44)
            anchors.centerIn: parent
            radius: root.r(22)
            color: Qt.alpha(root.cBg, Theme.uiSolid ? 1.0 : Math.max(0.84, Theme.uiAlpha))
            border.width: 1
            border.color: root.cBorder
            clip: true

            opacity: root.animShown ? 1.0 : 0.0
            scale: root.animShown ? 1.0 : Theme.uiOpenScale
            Behavior on opacity { NumberAnimation { duration: root.d(170); easing.type: Theme.uiEaseStd } }
            Behavior on scale { NumberAnimation { duration: root.d(210); easing.type: Theme.uiEaseEmph; easing.overshoot: Theme.uiOvershoot * 0.5 } }

            MouseArea { anchors.fill: parent }

            MangaEditChrome_UI {
                id: mangaChrome
                visible: root.overlayVisible && Theme.uiIsManga
                fxEnabled: root.overlayVisible && Theme.uiFxEnabled
                accent: root.cAccent
                radius: winBox.radius
                isDark: root.isDark
                perfMode: Theme.uiPerfMode
                tagText: "DEVX // AUDIO MIXER"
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
                        onCloseRequested: root.close()
                        onMinimizeRequested: root.close()
                        onMaximizeToggled: {}
                    }

                    Column {
                        spacing: 1
                        Text {
                            text: "Audio Mixer"
                            font.family: root.fDisplay; font.pixelSize: root.fs(16); font.bold: true; color: root.cText
                        }
                        Text {
                            text: Pipewire.ready ? ("PIPEWIRE · " + root.streamNodes.length + " STREAMS") : "CONNECTING TO PIPEWIRE…"
                            font.family: root.fMono; font.pixelSize: root.fs(10); color: root.cTextDim
                        }
                    }

                    Item { Layout.fillWidth: true }

                    Rectangle {
                        height: 28; width: refT.implicitWidth + 16; radius: root.r(8)
                        color: root.cElevated; border.width: 1; border.color: root.cBorder
                        Text { id: refT; anchors.centerIn: parent; text: "󰑐"; font.family: root.fMono; font.pixelSize: 12; color: root.cText }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.refreshCards() }
                    }
                }

                // Tabs
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    Repeater {
                        model: [
                            { idx: 0, label: "Mixer & Mic" },
                            { idx: 1, label: "Devices & Profiles (" + root.cards.length + ")" }
                        ]
                        delegate: Rectangle {
                            required property var modelData
                            readonly property bool sel: root.currentTab === modelData.idx
                            Layout.fillWidth: true; Layout.preferredHeight: 32; radius: root.r(10)
                            color: sel ? root.cAccent : root.cCard
                            border.width: 1; border.color: sel ? root.cAccent : root.cBorder
                            Text {
                                anchors.centerIn: parent; text: modelData.label
                                font.family: root.fMono; font.pixelSize: root.fs(10); font.bold: sel
                                color: sel ? root.cOnAccent : root.cTextDim
                            }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.currentTab = modelData.idx }
                        }
                    }
                }

                // Content
                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    // TAB 0: Master Output + Mic + Per-App Streams
                    Flickable {
                        visible: root.currentTab === 0
                        anchors.fill: parent
                        contentHeight: mixCol.implicitHeight
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds

                        ColumnLayout {
                            id: mixCol
                            width: parent.width
                            spacing: 10

                            // Master Output
                            Rectangle {
                                visible: Pipewire.defaultAudioSink !== null && Pipewire.defaultAudioSink.audio !== null
                                Layout.fillWidth: true; implicitHeight: sinkCol.implicitHeight + 20; radius: root.r(14)
                                color: root.cCard; border.width: 1; border.color: root.cBorder
                                ColumnLayout {
                                    id: sinkCol
                                    anchors.fill: parent; anchors.margins: 10; spacing: 6
                                    RowLayout {
                                        Layout.fillWidth: true; spacing: 8
                                        Text { text: "OUTPUT"; font.family: root.fMono; font.pixelSize: 9; font.bold: true; color: root.cAccent }
                                        Text { Layout.fillWidth: true; text: root.nodeLabel(Pipewire.defaultAudioSink); font.family: root.fDisplay; font.pixelSize: root.fs(12); font.bold: true; color: root.cText; elide: Text.ElideRight }
                                        Text {
                                            text: (Pipewire.defaultAudioSink && Pipewire.defaultAudioSink.audio) ? (Math.round(Pipewire.defaultAudioSink.audio.volume * 100) + "%") : "0%"
                                            font.family: root.fMono; font.pixelSize: 11; font.bold: true; color: root.cText
                                        }
                                        Rectangle {
                                            height: 24; width: 42; radius: root.r(6)
                                            color: (Pipewire.defaultAudioSink && Pipewire.defaultAudioSink.audio && Pipewire.defaultAudioSink.audio.muted) ? root.cDanger : root.cElevated
                                            Text {
                                                anchors.centerIn: parent
                                                text: (Pipewire.defaultAudioSink && Pipewire.defaultAudioSink.audio && Pipewire.defaultAudioSink.audio.muted) ? "MUTE" : "󰕾"
                                                font.family: root.fMono; font.pixelSize: 10; font.bold: true
                                                color: (Pipewire.defaultAudioSink && Pipewire.defaultAudioSink.audio && Pipewire.defaultAudioSink.audio.muted) ? "#FFFFFF" : root.cText
                                            }
                                            MouseArea {
                                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                onClicked: if (Pipewire.defaultAudioSink && Pipewire.defaultAudioSink.audio) Pipewire.defaultAudioSink.audio.muted = !Pipewire.defaultAudioSink.audio.muted
                                            }
                                        }
                                    }
                                    VolBar {
                                        value: (Pipewire.defaultAudioSink && Pipewire.defaultAudioSink.audio) ? Pipewire.defaultAudioSink.audio.volume : 0
                                        muted: (Pipewire.defaultAudioSink && Pipewire.defaultAudioSink.audio) ? Pipewire.defaultAudioSink.audio.muted : false
                                        onMoved: (v) => { if (Pipewire.defaultAudioSink && Pipewire.defaultAudioSink.audio) Pipewire.defaultAudioSink.audio.volume = v; }
                                    }
                                }
                            }

                            // Microphone Gain & Live Peak Meter
                            Rectangle {
                                visible: Pipewire.defaultAudioSource !== null && Pipewire.defaultAudioSource.audio !== null
                                Layout.fillWidth: true; implicitHeight: micCol.implicitHeight + 20; radius: root.r(14)
                                color: root.cCard; border.width: 1; border.color: root.cBorder
                                ColumnLayout {
                                    id: micCol
                                    anchors.fill: parent; anchors.margins: 10; spacing: 6
                                    RowLayout {
                                        Layout.fillWidth: true; spacing: 8
                                        Text { text: "MIC"; font.family: root.fMono; font.pixelSize: 9; font.bold: true; color: root.cSuccess }
                                        Text { Layout.fillWidth: true; text: root.nodeLabel(Pipewire.defaultAudioSource); font.family: root.fDisplay; font.pixelSize: root.fs(12); font.bold: true; color: root.cText; elide: Text.ElideRight }
                                        Text {
                                            text: (Pipewire.defaultAudioSource && Pipewire.defaultAudioSource.audio) ? (Math.round(Pipewire.defaultAudioSource.audio.volume * 100) + "%") : "0%"
                                            font.family: root.fMono; font.pixelSize: 11; font.bold: true; color: root.cText
                                        }
                                        Rectangle {
                                            height: 24; width: 42; radius: root.r(6)
                                            color: (Pipewire.defaultAudioSource && Pipewire.defaultAudioSource.audio && Pipewire.defaultAudioSource.audio.muted) ? root.cDanger : root.cElevated
                                            Text {
                                                anchors.centerIn: parent
                                                text: (Pipewire.defaultAudioSource && Pipewire.defaultAudioSource.audio && Pipewire.defaultAudioSource.audio.muted) ? "MUTE" : "󰍬"
                                                font.family: root.fMono; font.pixelSize: 10; font.bold: true
                                                color: (Pipewire.defaultAudioSource && Pipewire.defaultAudioSource.audio && Pipewire.defaultAudioSource.audio.muted) ? "#FFFFFF" : root.cText
                                            }
                                            MouseArea {
                                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                onClicked: if (Pipewire.defaultAudioSource && Pipewire.defaultAudioSource.audio) Pipewire.defaultAudioSource.audio.muted = !Pipewire.defaultAudioSource.audio.muted
                                            }
                                        }
                                    }
                                    VolBar {
                                        fillColor: root.cSuccess
                                        value: (Pipewire.defaultAudioSource && Pipewire.defaultAudioSource.audio) ? Pipewire.defaultAudioSource.audio.volume : 0
                                        muted: (Pipewire.defaultAudioSource && Pipewire.defaultAudioSource.audio) ? Pipewire.defaultAudioSource.audio.muted : false
                                        onMoved: (v) => { if (Pipewire.defaultAudioSource && Pipewire.defaultAudioSource.audio) Pipewire.defaultAudioSource.audio.volume = v; }
                                    }
                                    // Live segmented peak meter
                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 3
                                        Repeater {
                                            model: 24
                                            delegate: Rectangle {
                                                required property int index
                                                readonly property real thresh: (index + 1) / 24.0
                                                readonly property bool lit: micPeak.peak >= thresh
                                                Layout.fillWidth: true
                                                Layout.preferredHeight: 5
                                                radius: 2
                                                color: lit ? (thresh > 0.85 ? root.cDanger : (thresh > 0.65 ? root.cWarning : root.cSuccess))
                                                           : Qt.alpha(root.cText, 0.10)
                                            }
                                        }
                                    }
                                }
                            }

                            Text {
                                Layout.topMargin: 4
                                text: "APPLICATIONS (" + root.streamNodes.length + ")"
                                font.family: root.fMono; font.pixelSize: 10; font.bold: true; color: root.cAccent
                            }

                            Rectangle {
                                visible: root.streamNodes.length === 0
                                Layout.fillWidth: true; Layout.preferredHeight: 50; radius: root.r(12)
                                color: root.cCard; border.width: 1; border.color: root.cBorder
                                Text {
                                    anchors.centerIn: parent
                                    text: "No active audio playback streams"
                                    font.family: root.fMono; font.pixelSize: 10; color: root.cTextDim
                                }
                            }

                            Repeater {
                                model: root.streamNodes
                                delegate: Rectangle {
                                    id: appRow
                                    required property var modelData
                                    Layout.fillWidth: true; implicitHeight: appCol.implicitHeight + 18; radius: root.r(12)
                                    color: root.cCard; border.width: 1; border.color: root.cBorder
                                    ColumnLayout {
                                        id: appCol
                                        anchors.fill: parent; anchors.margins: 9; spacing: 5
                                        RowLayout {
                                            Layout.fillWidth: true; spacing: 8
                                            Text { text: "󰎆"; font.family: root.fMono; font.pixelSize: 13; color: root.cAccent }
                                            Text {
                                                Layout.fillWidth: true
                                                text: root.nodeLabel(appRow.modelData)
                                                font.family: root.fDisplay; font.pixelSize: root.fs(12); font.bold: true
                                                color: root.cText; elide: Text.ElideRight
                                            }
                                            Text {
                                                text: Math.round((appRow.modelData.audio ? appRow.modelData.audio.volume : 0) * 100) + "%"
                                                font.family: root.fMono; font.pixelSize: 10; font.bold: true; color: root.cTextDim
                                            }
                                            Rectangle {
                                                height: 22; width: 38; radius: root.r(6)
                                                color: (appRow.modelData.audio && appRow.modelData.audio.muted) ? root.cDanger : root.cElevated
                                                Text {
                                                    anchors.centerIn: parent
                                                    text: (appRow.modelData.audio && appRow.modelData.audio.muted) ? "OFF" : "ON"
                                                    font.family: root.fMono; font.pixelSize: 9; font.bold: true
                                                    color: (appRow.modelData.audio && appRow.modelData.audio.muted) ? "#FFFFFF" : root.cText
                                                }
                                                MouseArea {
                                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                    onClicked: if (appRow.modelData.audio) appRow.modelData.audio.muted = !appRow.modelData.audio.muted
                                                }
                                            }
                                        }
                                        VolBar {
                                            fillColor: root.cInfo
                                            value: appRow.modelData.audio ? appRow.modelData.audio.volume : 0
                                            muted: appRow.modelData.audio ? appRow.modelData.audio.muted : false
                                            onMoved: (v) => { if (appRow.modelData.audio) appRow.modelData.audio.volume = v; }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // TAB 1: Outputs / Inputs / Card Profiles
                    Flickable {
                        visible: root.currentTab === 1
                        anchors.fill: parent
                        contentHeight: devCol.implicitHeight
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds

                        ColumnLayout {
                            id: devCol
                            width: parent.width
                            spacing: 10

                            Text { text: "OUTPUT DEVICES"; font.family: root.fMono; font.pixelSize: 10; font.bold: true; color: root.cAccent }
                            Repeater {
                                model: root.sinkNodes
                                delegate: Rectangle {
                                    required property var modelData
                                    readonly property bool isDef: Pipewire.defaultAudioSink !== null && Pipewire.defaultAudioSink.id === modelData.id
                                    Layout.fillWidth: true; Layout.preferredHeight: 44; radius: root.r(10)
                                    color: isDef ? Qt.alpha(root.cAccent, 0.14) : root.cCard
                                    border.width: 1; border.color: isDef ? root.cAccent : root.cBorder
                                    RowLayout {
                                        anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12; spacing: 8
                                        Text { text: isDef ? "󰕾" : "󰖁"; font.family: root.fMono; font.pixelSize: 14; color: isDef ? root.cAccent : root.cTextDim }
                                        Text { Layout.fillWidth: true; text: root.nodeLabel(modelData); font.family: root.fDisplay; font.pixelSize: root.fs(12); font.bold: isDef; color: root.cText; elide: Text.ElideRight }
                                        Text { visible: isDef; text: "DEFAULT"; font.family: root.fMono; font.pixelSize: 9; font.bold: true; color: root.cAccent }
                                    }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.setDefaultSink(modelData) }
                                }
                            }

                            Text { Layout.topMargin: 4; text: "INPUT DEVICES"; font.family: root.fMono; font.pixelSize: 10; font.bold: true; color: root.cSuccess }
                            Repeater {
                                model: root.sourceNodes
                                delegate: Rectangle {
                                    required property var modelData
                                    readonly property bool isDef: Pipewire.defaultAudioSource !== null && Pipewire.defaultAudioSource.id === modelData.id
                                    Layout.fillWidth: true; Layout.preferredHeight: 44; radius: root.r(10)
                                    color: isDef ? Qt.alpha(root.cSuccess, 0.14) : root.cCard
                                    border.width: 1; border.color: isDef ? root.cSuccess : root.cBorder
                                    RowLayout {
                                        anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12; spacing: 8
                                        Text { text: isDef ? "󰍬" : "󰍭"; font.family: root.fMono; font.pixelSize: 14; color: isDef ? root.cSuccess : root.cTextDim }
                                        Text { Layout.fillWidth: true; text: root.nodeLabel(modelData); font.family: root.fDisplay; font.pixelSize: root.fs(12); font.bold: isDef; color: root.cText; elide: Text.ElideRight }
                                        Text { visible: isDef; text: "DEFAULT"; font.family: root.fMono; font.pixelSize: 9; font.bold: true; color: root.cSuccess }
                                    }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.setDefaultSource(modelData) }
                                }
                            }

                            Text { Layout.topMargin: 4; text: "CARD & HEADSET PROFILES (A2DP / HFP / OFF)"; font.family: root.fMono; font.pixelSize: 10; font.bold: true; color: root.cAccent }
                            Repeater {
                                model: root.cards
                                delegate: Rectangle {
                                    id: cardBox
                                    required property var modelData
                                    Layout.fillWidth: true; implicitHeight: cInner.implicitHeight + 18; radius: root.r(12)
                                    color: root.cCard; border.width: 1; border.color: root.cBorder
                                    ColumnLayout {
                                        id: cInner
                                        anchors.fill: parent; anchors.margins: 9; spacing: 6
                                        RowLayout {
                                            Layout.fillWidth: true
                                            Text { text: cardBox.modelData.isBluetooth ? "󰋋" : "󰓃"; font.family: root.fMono; font.pixelSize: 13; color: root.cAccent }
                                            Text { Layout.fillWidth: true; text: cardBox.modelData.description; font.family: root.fDisplay; font.pixelSize: root.fs(11); font.bold: true; color: root.cText; elide: Text.ElideRight }
                                        }
                                        Flow {
                                            Layout.fillWidth: true
                                            spacing: 5
                                            Repeater {
                                                model: cardBox.modelData.profiles || []
                                                delegate: Rectangle {
                                                    id: profPill
                                                    required property var modelData
                                                    height: 24; width: profT.implicitWidth + 14; radius: root.r(6)
                                                    color: modelData.active ? root.cAccent : root.cElevated
                                                    border.width: 1; border.color: modelData.active ? root.cAccent : root.cBorder
                                                    Text {
                                                        id: profT; anchors.centerIn: parent
                                                        text: profPill.modelData.label
                                                        font.family: root.fMono; font.pixelSize: 9; font.bold: profPill.modelData.active
                                                        color: profPill.modelData.active ? root.cOnAccent : root.cTextDim
                                                    }
                                                    MouseArea {
                                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                        onClicked: root.setCardProfile(cardBox.modelData.name, profPill.modelData.name)
                                                    }
                                                }
                                            }
                                        }
                                    }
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
