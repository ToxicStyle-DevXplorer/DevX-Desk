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
    property bool isMaximized: false
    property int currentTab: 0      // 0 = Mixer & Mic, 1 = Devices & Profiles, 2 = DSP / Mic FX
    readonly property bool animOn: !Theme.uiPerfMode && !Theme.uiReduceMotion && d(100) > 0

    readonly property string helperPath: decodeURIComponent(
        Qt.resolvedUrl("../../scripts/audio_cards_helper").toString().replace(/^file:\/\//, "")
    )
    readonly property var emptyArr: []

    // Cached Theme tokens & alpha colors (with per-component override)
    property var sty: Theme.resolveStyle("audio-mixer")
    Connections {
        target: Theme
        function onComponentOverrideChanged(id: string): void {
            if (id === "" || id === "audio-mixer") root.sty = Theme.resolveStyle("audio-mixer");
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
    readonly property color cInfo: sty.info
    readonly property color cBackdrop: Qt.alpha("#000000", isDark ? 0.48 : 0.24)
    readonly property color cDrawerBg: Qt.alpha(cBg, sty.solid ? 1.0 : Math.max(0.84, sty.alpha))
    readonly property color cTrackBg: Qt.alpha(cText, isDark ? 0.14 : 0.12)
    readonly property color cUnityTick: Qt.alpha(cText, 0.35)
    readonly property color cAccentTint: Qt.alpha(cAccent, 0.14)
    readonly property color cSuccessTint: Qt.alpha(cSuccess, 0.14)
    readonly property color cPeakOff: Qt.alpha(cText, 0.10)
    readonly property string fDisplay: sty.fontDisplay
    readonly property string fMono: sty.fontMono

    // Cached radii & font sizes
    readonly property int rad6: r(6)
    readonly property int rad8: r(8)
    readonly property int rad10: r(10)
    readonly property int rad12: r(12)
    readonly property int rad14: r(14)
    readonly property int rad22: r(22)
    readonly property int fs10: fs(10)
    readonly property int fs11: fs(11)
    readonly property int fs12: fs(12)
    readonly property int fs16: fs(16)

    function r(n: real): int { return sty.rad(n); }
    function d(ms: int): int { return Theme.uiPerfMode ? 0 : sty.dur(ms); }
    function fs(n: real): int { return sty.fs(n); }
    function pctText(vol: real): string { return Math.round((vol || 0) * 100) + "%"; }

    property var cards: []
    property string errorText: ""
    property string statusText: ""
    property bool cardsBusy: false
    property double _lastCardsRefreshMs: 0

    // Cached default PipeWire nodes & audio interfaces
    readonly property var defSink: Pipewire.ready ? Pipewire.defaultAudioSink : null
    readonly property var defSource: Pipewire.ready ? Pipewire.defaultAudioSource : null
    readonly property var defSinkAudio: (defSink && defSink.audio) ? defSink.audio : null
    readonly property var defSourceAudio: (defSource && defSource.audio) ? defSource.audio : null

    // Single-pass PipeWire node categorization (0% background CPU when closed)
    readonly property var allNodes: (overlayVisible && Pipewire.ready && Pipewire.nodes && Pipewire.nodes.values)
        ? Pipewire.nodes.values
        : emptyArr

    readonly property var categorizedNodes: {
        if (!overlayVisible || !allNodes || allNodes.length === 0) {
            return { streams: emptyArr, sinks: emptyArr, sources: emptyArr };
        }
        const streams = [];
        const sinks = [];
        const sources = [];
        for (let i = 0; i < allNodes.length; i++) {
            const n = allNodes[i];
            if (!n || !n.audio) continue;
            if (n.isStream) {
                if (n.isSink) streams.push(n);
            } else if (n.isSink) {
                sinks.push(n);
            } else if (!(n.name && n.name.includes(".monitor"))) {
                sources.push(n);
            }
        }
        return { streams: streams, sinks: sinks, sources: sources };
    }
    readonly property var streamNodes: categorizedNodes.streams
    readonly property var sinkNodes: categorizedNodes.sinks
    readonly property var sourceNodes: categorizedNodes.sources

    readonly property var trackedAudioNodes: {
        if (!overlayVisible) return emptyArr;
        const list = [];
        if (defSink) list.push(defSink);
        if (defSource) list.push(defSource);
        for (let i = 0; i < streamNodes.length; i++) list.push(streamNodes[i]);
        for (let i = 0; i < sinkNodes.length; i++) list.push(sinkNodes[i]);
        for (let i = 0; i < sourceNodes.length; i++) list.push(sourceNodes[i]);
        return list;
    }

    // Track only relevant audio nodes while overlay is open
    PwObjectTracker {
        objects: root.trackedAudioNodes
    }

    // Live microphone peak monitor — active ONLY on Tab 0 when overlay is open (0% CPU otherwise)
    PwNodePeakMonitor {
        id: micPeak
        node: root.defSource
        enabled: root.overlayVisible && root.currentTab === 0 && root.defSource !== null
    }

    visible: overlayVisible || winOpacityAnim.running
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }

    WlrLayershell.namespace: "devx-audiomixer"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: overlayVisible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.exclusionMode: ExclusionMode.Ignore

    Component.onDestruction: {
        statusTimer.stop();
        cardsDeferTimer.stop();
        if (cardsProc.running) cardsProc.running = false;
    }

    function nodeLabel(n: var): string {
        if (!n) return "Unknown";
        const props = n.properties;
        if (props) {
            if (props["application.name"]) return String(props["application.name"]);
            if (props["media.name"]) return String(props["media.name"]);
        }
        return String(n.nickname || n.description || n.name || "Audio Node");
    }

    function setTransientStatus(msg: string): void {
        statusText = msg;
        if (msg.length > 0) statusTimer.restart();
        else statusTimer.stop();
    }

    function open(): void {
        if (overlayVisible) {
            Qt.callLater(() => { if (root.overlayVisible) keyCatcher.forceActiveFocus(); });
            return;
        }
        overlayVisible = true;
        animShown = true;
        errorText = "";
        cardsDeferTimer.restart();
        Qt.callLater(() => { if (root.overlayVisible) keyCatcher.forceActiveFocus(); });
        if (Theme.uiIsManga) {
            const mc = mangaLoader.item as MangaEditChrome_UI;
            if (mc) mc.triggerImpact();
        }
    }

    function close(): void {
        overlayVisible = false;
        animShown = false;
        cardsDeferTimer.stop();
        if (cardsProc.running) cardsProc.running = false;
    }

    function toggle(): void {
        if (overlayVisible) close();
        else open();
    }

    function selectTab(idx: int): void {
        if (currentTab === idx) return;
        currentTab = idx;
        if (idx === 1) refreshCards(false);
    }

    function refreshCards(force: bool): void {
        if (cardsBusy || cardsProc.running) return;
        const now = Date.now();
        if (!force && cards.length > 0 && (now - _lastCardsRefreshMs) < 4000) return;
        _lastCardsRefreshMs = now;
        cardsBusy = true;
        cardsProc.command = [root.helperPath, "cards"];
        cardsProc.running = true;
    }

    function setCardProfile(cardName: string, profileName: string, alreadyActive: bool): void {
        if (alreadyActive || !cardName || !profileName || cardsBusy || cardsProc.running) return;
        cardsBusy = true;
        errorText = "";
        setTransientStatus("Switching profile → " + profileName);
        cardsProc.command = [root.helperPath, "set-profile", cardName, profileName];
        cardsProc.running = true;
    }

    function setDefaultSink(node: var): void {
        if (!node) return;
        if (defSink && defSink.id === node.id) return;
        Pipewire.preferredDefaultAudioSink = node;
        Quickshell.execDetached(["wpctl", "set-default", String(node.id)]);
        setTransientStatus("Output → " + nodeLabel(node));
    }

    function setDefaultSource(node: var): void {
        if (!node) return;
        if (defSource && defSource.id === node.id) return;
        Pipewire.preferredDefaultAudioSource = node;
        Quickshell.execDetached(["wpctl", "set-default", String(node.id)]);
        setTransientStatus("Input → " + nodeLabel(node));
    }

    Timer {
        id: statusTimer
        interval: 2500
        onTriggered: root.statusText = ""
    }

    Timer {
        id: cardsDeferTimer
        interval: 220
        onTriggered: if (root.overlayVisible) root.refreshCards(false)
    }

    Process {
        id: cardsProc
        onRunningChanged: if (!running) root.cardsBusy = false
        stdout: StdioCollector {
            onStreamFinished: {
                root.cardsBusy = false;
                const raw = (text || "").trim();
                if (!raw) return;
                try {
                    const data = JSON.parse(raw);
                    if (Array.isArray(data.cards)) root.cards = data.cards;
                    root.errorText = data.error ? String(data.error) : "";
                } catch (e) {
                    root.errorText = "Failed to parse audio cards";
                }
            }
        }
        stderr: StdioCollector {
            onStreamFinished: {
                const err = (text || "").trim();
                if (err && root.errorText === "") root.errorText = err.slice(0, 140);
            }
        }
    }

    // Inline sharp volume slider component (throttled IPC, wheel, double-click 100%, overdrive color)
    component VolBar: Item {
        id: vb
        property real value: 0.0
        property real maxValue: 1.5
        property bool muted: false
        property color fillColor: root.cAccent
        signal moved(real newVal)

        readonly property real safeVal: value || 0.0
        readonly property real normVal: Math.max(0, Math.min(1, safeVal / Math.max(0.1, maxValue)))
        readonly property color activeColor: muted
            ? root.cTextDim
            : (safeVal > 1.30 ? root.cDanger : (safeVal > 1.01 ? root.cWarning : fillColor))

        property double _lastEmitMs: 0

        function setFromX(mx: real, force: bool): void {
            const ratio = Math.max(0, Math.min(1, mx / Math.max(1, width)));
            const stepped = Math.round(ratio * maxValue * 100) / 100;
            const now = Date.now();
            if (!force && (now - _lastEmitMs) < 24) return;
            _lastEmitMs = now;
            vb.moved(stepped);
        }

        implicitHeight: 22
        Layout.fillWidth: true

        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            height: 6
            radius: 3
            color: root.cTrackBg

            Rectangle {
                height: parent.height
                width: Math.round(parent.width * vb.normVal)
                radius: 3
                color: vb.activeColor
            }

            // 100% unity marker tick
            Rectangle {
                x: Math.round(parent.width * (1.0 / Math.max(0.1, vb.maxValue)))
                anchors.verticalCenter: parent.verticalCenter
                width: 1
                height: 10
                color: root.cUnityTick
            }
        }

        Rectangle {
            x: Math.round(Math.max(0, Math.min(parent.width - width, parent.width * vb.normVal - width * 0.5)))
            anchors.verticalCenter: parent.verticalCenter
            width: 12
            height: 12
            radius: 6
            scale: dragArea.pressed ? 1.2 : 1.0
            color: vb.activeColor
            border.width: 1.5
            border.color: root.cBg
            Behavior on scale {
                enabled: !Theme.uiPerfMode
                NumberAnimation { duration: 90 }
            }
        }

        MouseArea {
            id: dragArea
            anchors.fill: parent
            hoverEnabled: false
            preventStealing: true
            cursorShape: Qt.PointingHandCursor
            onPressed: function(mouse) { vb.setFromX(mouse.x, true); }
            onPositionChanged: function(mouse) { if (pressed) vb.setFromX(mouse.x, false); }
            onReleased: function(mouse) { vb.setFromX(mouse.x, true); }
            onDoubleClicked: vb.moved(1.0)
            onWheel: function(wheel) {
                const step = wheel.angleDelta.y > 0 ? 0.05 : -0.05;
                const next = Math.max(0, Math.min(vb.maxValue, Math.round((vb.safeVal + step) * 100) / 100));
                vb.moved(next);
                wheel.accepted = true;
            }
        }
    }

    Item {
        id: keyCatcher
        anchors.fill: parent
        focus: root.overlayVisible

        Keys.onEscapePressed: root.close()
        Keys.onPressed: function(event) {
            if (event.key === Qt.Key_1) {
                root.selectTab(0);
                event.accepted = true;
            } else if (event.key === Qt.Key_2) {
                root.selectTab(1);
                event.accepted = true;
            } else if (event.key === Qt.Key_3) {
                root.selectTab(2);
                event.accepted = true;
            } else if (event.key === Qt.Key_Tab) {
                root.selectTab((root.currentTab + 1) % 3);
                event.accepted = true;
            } else if (event.key === Qt.Key_R) {
                if (root.currentTab === 2 && tab2Loader.item) {
                    (tab2Loader.item as AudioDspTab_UI).refreshDsp();
                } else {
                    root.refreshCards(true);
                }
                event.accepted = true;
            } else if (event.key === Qt.Key_M) {
                if (event.modifiers & Qt.ShiftModifier) {
                    if (root.defSourceAudio) root.defSourceAudio.muted = !root.defSourceAudio.muted;
                } else {
                    if (root.defSinkAudio) root.defSinkAudio.muted = !root.defSinkAudio.muted;
                }
                event.accepted = true;
            }
        }

        Rectangle {
            anchors.fill: parent
            color: root.cBackdrop
            opacity: winBox.opacity
            visible: opacity > 0.001
            MouseArea { anchors.fill: parent; hoverEnabled: false; onClicked: root.close() }
        }

        Rectangle {
            id: winBox
            width: Math.round(root.isMaximized ? Math.max(600, parent.width - 28) : Math.max(620, Math.min(920, parent.width - 40)))
            height: Math.round(root.isMaximized ? Math.max(500, parent.height - 32) : Math.max(560, Math.min(820, parent.height - 48)))
            anchors.centerIn: parent
            Behavior on width { enabled: root.animOn; NumberAnimation { duration: root.d(180); easing.type: Easing.OutCubic } }
            Behavior on height { enabled: root.animOn; NumberAnimation { duration: root.d(180); easing.type: Easing.OutCubic } }
            radius: root.rad22
            color: root.cDrawerBg
            border.width: 1
            border.color: root.cBorder

            opacity: root.animShown ? 1.0 : 0.0
            scale: root.animShown ? 1.0 : Theme.uiOpenScale
            Behavior on opacity { NumberAnimation { id: winOpacityAnim; duration: root.d(170); easing.type: Theme.uiEaseStd } }
            Behavior on scale { NumberAnimation { id: winScaleAnim; duration: root.d(210); easing.type: Theme.uiEaseEmph; easing.overshoot: Theme.uiOvershoot * 0.5 } }
            layer.enabled: winOpacityAnim.running || winScaleAnim.running

            MouseArea { anchors.fill: parent; hoverEnabled: false }

            Loader {
                id: mangaLoader
                anchors.fill: parent
                active: root.overlayVisible && root.sty.isManga && !Theme.uiPerfMode
                asynchronous: true
                sourceComponent: Component {
                    MangaEditChrome_UI {
                        visible: true
                        fxEnabled: root.overlayVisible && Theme.uiFxEnabled
                        accent: root.cAccent
                        radius: root.rad22
                        isDark: root.isDark
                        perfMode: Theme.uiPerfMode
                        tagText: "DEVX // AUDIO MIXER"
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
                        styleModuleId: "audio-mixer"
                        styleModuleTitle: "Audio Mixer"
                        isMaximized: root.isMaximized
                        onCloseRequested: root.close()
                        onMinimizeRequested: root.close()
                        onMaximizeToggled: root.isMaximized = !root.isMaximized
                    }

                    Column {
                        spacing: 1
                        Text {
                            text: "Audio Mixer"
                            textFormat: Text.PlainText
                            font.family: root.fDisplay
                            font.pixelSize: root.fs16
                            font.bold: true
                            color: root.cText
                        }
                        Text {
                            text: Pipewire.ready ? ("PIPEWIRE · " + root.streamNodes.length + " STREAMS") : "CONNECTING TO PIPEWIRE…"
                            textFormat: Text.PlainText
                            font.family: root.fMono
                            font.pixelSize: root.fs10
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
                        opacity: root.cardsBusy ? 0.45 : 1.0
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
                            onClicked: root.refreshCards(true)
                        }
                    }
                }

                // 3-Tab Segmented Switcher (GPU-accelerated sliding iOS capsule, NO Liquid Glass)
                Rectangle {
                    id: tabBarBox
                    Layout.fillWidth: true
                    Layout.preferredHeight: 36
                    radius: root.rad10
                    color: root.cCard
                    border.width: 1
                    border.color: root.cBorder

                    readonly property real segW: Math.max(0, (width - 8) / 3)

                    // GPU sliding capsule
                    Rectangle {
                        id: tabCapsule
                        x: 4
                        y: 4
                        width: Math.round(tabBarBox.segW)
                        height: tabBarBox.height - 8
                        radius: Math.max(6, root.rad10 - 2)
                        color: root.cAccent

                        transform: Translate {
                            x: Math.round(root.currentTab * tabBarBox.segW)
                            Behavior on x {
                                enabled: root.animOn
                                NumberAnimation {
                                    duration: root.d(240)
                                    easing.type: Easing.OutBack
                                    easing.overshoot: 0.85
                                }
                            }
                        }
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 4
                        spacing: 0

                        Item {
                            readonly property bool sel: root.currentTab === 0
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            scale: (root.animOn && tab0Ma.pressed) ? 0.94 : 1.0
                            Behavior on scale {
                                enabled: root.animOn
                                NumberAnimation {
                                    duration: tab0Ma.pressed ? 70 : root.d(170)
                                    easing.type: tab0Ma.pressed ? Easing.OutQuad : Easing.OutBack
                                    easing.overshoot: 1.3
                                }
                            }
                            Text {
                                anchors.fill: parent
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                                text: "Mixer & Mic"
                                textFormat: Text.PlainText
                                renderType: Text.QtRendering
                                font.family: root.fMono
                                font.pixelSize: root.fs10
                                font.bold: parent.sel
                                color: parent.sel ? root.cOnAccent : root.cTextDim
                            }
                            MouseArea {
                                id: tab0Ma
                                anchors.fill: parent
                                hoverEnabled: false
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.selectTab(0)
                            }
                        }

                        Item {
                            readonly property bool sel: root.currentTab === 1
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            scale: (root.animOn && tab1Ma.pressed) ? 0.94 : 1.0
                            Behavior on scale {
                                enabled: root.animOn
                                NumberAnimation {
                                    duration: tab1Ma.pressed ? 70 : root.d(170)
                                    easing.type: tab1Ma.pressed ? Easing.OutQuad : Easing.OutBack
                                    easing.overshoot: 1.3
                                }
                            }
                            Text {
                                anchors.fill: parent
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                                text: "Devices (" + root.cards.length + ")"
                                textFormat: Text.PlainText
                                renderType: Text.QtRendering
                                font.family: root.fMono
                                font.pixelSize: root.fs10
                                font.bold: parent.sel
                                color: parent.sel ? root.cOnAccent : root.cTextDim
                            }
                            MouseArea {
                                id: tab1Ma
                                anchors.fill: parent
                                hoverEnabled: false
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.selectTab(1)
                            }
                        }

                        Item {
                            readonly property bool sel: root.currentTab === 2
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            scale: (root.animOn && tab2Ma.pressed) ? 0.94 : 1.0
                            Behavior on scale {
                                enabled: root.animOn
                                NumberAnimation {
                                    duration: tab2Ma.pressed ? 70 : root.d(170)
                                    easing.type: tab2Ma.pressed ? Easing.OutQuad : Easing.OutBack
                                    easing.overshoot: 1.3
                                }
                            }
                            Text {
                                anchors.fill: parent
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                                text: "DSP / Mic FX"
                                textFormat: Text.PlainText
                                renderType: Text.QtRendering
                                font.family: root.fMono
                                font.pixelSize: root.fs10
                                font.bold: parent.sel
                                color: parent.sel ? root.cOnAccent : root.cTextDim
                            }
                            MouseArea {
                                id: tab2Ma
                                anchors.fill: parent
                                hoverEnabled: false
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.selectTab(2)
                            }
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
                        contentWidth: width
                        contentHeight: mixCol.implicitHeight
                        interactive: contentHeight > height
                        pixelAligned: true
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds

                        ColumnLayout {
                            id: mixCol
                            width: parent.width
                            spacing: 10

                            // Master Output
                            Rectangle {
                                id: sinkCard
                                readonly property bool isMuted: root.defSinkAudio ? root.defSinkAudio.muted : false
                                readonly property real vol: root.defSinkAudio ? (root.defSinkAudio.volume || 0) : 0
                                visible: root.defSinkAudio !== null
                                Layout.fillWidth: true
                                implicitHeight: sinkCol.implicitHeight + 20
                                radius: root.rad14
                                color: root.cCard
                                border.width: 1
                                border.color: root.cBorder

                                Column {
                                    id: sinkCol
                                    anchors { left: parent.left; right: parent.right; top: parent.top; margins: 10 }
                                    spacing: 6

                                    RowLayout {
                                        width: parent.width
                                        spacing: 8
                                        Text {
                                            text: "OUTPUT"
                                            textFormat: Text.PlainText
                                            font.family: root.fMono
                                            font.pixelSize: 9
                                            font.bold: true
                                            color: root.cAccent
                                        }
                                        Text {
                                            Layout.fillWidth: true
                                            text: root.nodeLabel(root.defSink)
                                            textFormat: Text.PlainText
                                            font.family: root.fDisplay
                                            font.pixelSize: root.fs12
                                            font.bold: true
                                            color: root.cText
                                            elide: Text.ElideRight
                                        }
                                        Text {
                                            text: root.pctText(sinkCard.vol)
                                            textFormat: Text.PlainText
                                            font.family: root.fMono
                                            font.pixelSize: 11
                                            font.bold: true
                                            color: root.cText
                                        }
                                        Rectangle {
                                            Layout.preferredHeight: 24
                                            Layout.preferredWidth: 42
                                            radius: root.rad6
                                            color: sinkCard.isMuted ? root.cDanger : root.cElevated
                                            Text {
                                                anchors.fill: parent
                                                horizontalAlignment: Text.AlignHCenter
                                                verticalAlignment: Text.AlignVCenter
                                                text: sinkCard.isMuted ? "MUTE" : "󰕾"
                                                textFormat: Text.PlainText
                                                font.family: root.fMono
                                                font.pixelSize: 10
                                                font.bold: true
                                                color: sinkCard.isMuted ? "#FFFFFF" : root.cText
                                            }
                                            MouseArea {
                                                anchors.fill: parent
                                                hoverEnabled: false
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: if (root.defSinkAudio) root.defSinkAudio.muted = !root.defSinkAudio.muted
                                            }
                                        }
                                    }

                                    VolBar {
                                        width: parent.width
                                        value: sinkCard.vol
                                        muted: sinkCard.isMuted
                                        onMoved: function(v) { if (root.defSinkAudio) root.defSinkAudio.volume = v; }
                                    }
                                }
                            }

                            // Microphone Gain & Single-Node Live Peak Meter
                            Rectangle {
                                id: micCard
                                readonly property bool isMuted: root.defSourceAudio ? root.defSourceAudio.muted : false
                                readonly property real vol: root.defSourceAudio ? (root.defSourceAudio.volume || 0) : 0
                                visible: root.defSourceAudio !== null
                                Layout.fillWidth: true
                                implicitHeight: micCol.implicitHeight + 20
                                radius: root.rad14
                                color: root.cCard
                                border.width: 1
                                border.color: root.cBorder

                                Column {
                                    id: micCol
                                    anchors { left: parent.left; right: parent.right; top: parent.top; margins: 10 }
                                    spacing: 6

                                    RowLayout {
                                        width: parent.width
                                        spacing: 8
                                        Text {
                                            text: "MIC"
                                            textFormat: Text.PlainText
                                            font.family: root.fMono
                                            font.pixelSize: 9
                                            font.bold: true
                                            color: root.cSuccess
                                        }
                                        Text {
                                            Layout.fillWidth: true
                                            text: root.nodeLabel(root.defSource)
                                            textFormat: Text.PlainText
                                            font.family: root.fDisplay
                                            font.pixelSize: root.fs12
                                            font.bold: true
                                            color: root.cText
                                            elide: Text.ElideRight
                                        }
                                        Text {
                                            text: root.pctText(micCard.vol)
                                            textFormat: Text.PlainText
                                            font.family: root.fMono
                                            font.pixelSize: 11
                                            font.bold: true
                                            color: root.cText
                                        }
                                        Rectangle {
                                            Layout.preferredHeight: 24
                                            Layout.preferredWidth: 42
                                            radius: root.rad6
                                            color: micCard.isMuted ? root.cDanger : root.cElevated
                                            Text {
                                                anchors.fill: parent
                                                horizontalAlignment: Text.AlignHCenter
                                                verticalAlignment: Text.AlignVCenter
                                                text: micCard.isMuted ? "MUTE" : "󰍬"
                                                textFormat: Text.PlainText
                                                font.family: root.fMono
                                                font.pixelSize: 10
                                                font.bold: true
                                                color: micCard.isMuted ? "#FFFFFF" : root.cText
                                            }
                                            MouseArea {
                                                anchors.fill: parent
                                                hoverEnabled: false
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: if (root.defSourceAudio) root.defSourceAudio.muted = !root.defSourceAudio.muted
                                            }
                                        }
                                    }

                                    VolBar {
                                        width: parent.width
                                        fillColor: root.cSuccess
                                        value: micCard.vol
                                        muted: micCard.isMuted
                                        onMoved: function(v) { if (root.defSourceAudio) root.defSourceAudio.volume = v; }
                                    }

                                    // Single-node GPU peak meter (replaces 24-delegate Repeater)
                                    Rectangle {
                                        id: peakTrack
                                        width: parent.width
                                        height: 6
                                        radius: 3
                                        color: root.cPeakOff

                                        Item {
                                            anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
                                            width: Math.round(peakTrack.width * Math.max(0, Math.min(1, micPeak.peak || 0)))
                                            clip: true
                                            Behavior on width {
                                                enabled: !Theme.uiPerfMode
                                                NumberAnimation { duration: 45 }
                                            }

                                            Rectangle {
                                                width: peakTrack.width
                                                height: peakTrack.height
                                                radius: 3
                                                gradient: Gradient {
                                                    orientation: Gradient.Horizontal
                                                    GradientStop { position: 0.0; color: root.cSuccess }
                                                    GradientStop { position: 0.65; color: root.cSuccess }
                                                    GradientStop { position: 0.80; color: root.cWarning }
                                                    GradientStop { position: 1.0; color: root.cDanger }
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            Text {
                                Layout.topMargin: 4
                                text: "APPLICATIONS (" + root.streamNodes.length + ")"
                                textFormat: Text.PlainText
                                font.family: root.fMono
                                font.pixelSize: 10
                                font.bold: true
                                color: root.cAccent
                            }

                            Rectangle {
                                visible: root.streamNodes.length === 0
                                Layout.fillWidth: true
                                Layout.preferredHeight: 50
                                radius: root.rad12
                                color: root.cCard
                                border.width: 1
                                border.color: root.cBorder
                                Text {
                                    anchors.fill: parent
                                    horizontalAlignment: Text.AlignHCenter
                                    verticalAlignment: Text.AlignVCenter
                                    text: "No active audio playback streams"
                                    textFormat: Text.PlainText
                                    font.family: root.fMono
                                    font.pixelSize: 10
                                    color: root.cTextDim
                                }
                            }

                            Repeater {
                                model: root.streamNodes
                                delegate: Rectangle {
                                    id: appRow
                                    required property var modelData
                                    readonly property var nodeAudio: modelData ? modelData.audio : null
                                    readonly property bool isMuted: nodeAudio ? nodeAudio.muted : false
                                    readonly property real vol: nodeAudio ? (nodeAudio.volume || 0) : 0
                                    readonly property string label: root.nodeLabel(modelData)

                                    Layout.fillWidth: true
                                    implicitHeight: appCol.implicitHeight + 18
                                    radius: root.rad12
                                    color: root.cCard
                                    border.width: 1
                                    border.color: root.cBorder

                                    Column {
                                        id: appCol
                                        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 9 }
                                        spacing: 5

                                        RowLayout {
                                            width: parent.width
                                            spacing: 8
                                            Text {
                                                text: "󰎆"
                                                textFormat: Text.PlainText
                                                font.family: root.fMono
                                                font.pixelSize: 13
                                                color: root.cAccent
                                            }
                                            Text {
                                                Layout.fillWidth: true
                                                text: appRow.label
                                                textFormat: Text.PlainText
                                                font.family: root.fDisplay
                                                font.pixelSize: root.fs12
                                                font.bold: true
                                                color: root.cText
                                                elide: Text.ElideRight
                                            }
                                            Text {
                                                text: root.pctText(appRow.vol)
                                                textFormat: Text.PlainText
                                                font.family: root.fMono
                                                font.pixelSize: 10
                                                font.bold: true
                                                color: root.cTextDim
                                            }
                                            Rectangle {
                                                Layout.preferredHeight: 22
                                                Layout.preferredWidth: 38
                                                radius: root.rad6
                                                color: appRow.isMuted ? root.cDanger : root.cElevated
                                                Text {
                                                    anchors.fill: parent
                                                    horizontalAlignment: Text.AlignHCenter
                                                    verticalAlignment: Text.AlignVCenter
                                                    text: appRow.isMuted ? "OFF" : "ON"
                                                    textFormat: Text.PlainText
                                                    font.family: root.fMono
                                                    font.pixelSize: 9
                                                    font.bold: true
                                                    color: appRow.isMuted ? "#FFFFFF" : root.cText
                                                }
                                                MouseArea {
                                                    anchors.fill: parent
                                                    hoverEnabled: false
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: if (appRow.nodeAudio) appRow.nodeAudio.muted = !appRow.nodeAudio.muted
                                                }
                                            }
                                        }

                                        VolBar {
                                            width: parent.width
                                            fillColor: root.cInfo
                                            value: appRow.vol
                                            muted: appRow.isMuted
                                            onMoved: function(v) { if (appRow.nodeAudio) appRow.nodeAudio.volume = v; }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // TAB 1: Lazy-loaded Outputs / Inputs / Card Profiles
                    Loader {
                        id: tab1Loader
                        anchors.fill: parent
                        active: root.overlayVisible && root.currentTab === 1
                        visible: active
                        sourceComponent: Component {
                            Flickable {
                                contentWidth: width
                                contentHeight: devCol.implicitHeight
                                interactive: contentHeight > height
                                pixelAligned: true
                                clip: true
                                boundsBehavior: Flickable.StopAtBounds

                                ColumnLayout {
                                    id: devCol
                                    width: parent.width
                                    spacing: 10

                                    Text {
                                        text: "OUTPUT DEVICES"
                                        textFormat: Text.PlainText
                                        font.family: root.fMono
                                        font.pixelSize: 10
                                        font.bold: true
                                        color: root.cAccent
                                    }

                                    Text {
                                        visible: root.sinkNodes.length === 0
                                        text: "No output devices found"
                                        textFormat: Text.PlainText
                                        font.family: root.fMono
                                        font.pixelSize: 10
                                        color: root.cTextDim
                                    }

                                    Repeater {
                                        model: root.sinkNodes
                                        delegate: Rectangle {
                                            id: sinkRow
                                            required property var modelData
                                            readonly property bool isDef: root.defSink !== null && root.defSink.id === modelData.id
                                            readonly property string label: root.nodeLabel(modelData)

                                            Layout.fillWidth: true
                                            Layout.preferredHeight: 44
                                            radius: root.rad10
                                            color: isDef ? root.cAccentTint : root.cCard
                                            border.width: 1
                                            border.color: isDef ? root.cAccent : root.cBorder

                                            RowLayout {
                                                anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
                                                spacing: 8
                                                Text {
                                                    text: sinkRow.isDef ? "󰕾" : "󰖁"
                                                    textFormat: Text.PlainText
                                                    font.family: root.fMono
                                                    font.pixelSize: 14
                                                    color: sinkRow.isDef ? root.cAccent : root.cTextDim
                                                }
                                                Text {
                                                    Layout.fillWidth: true
                                                    text: sinkRow.label
                                                    textFormat: Text.PlainText
                                                    font.family: root.fDisplay
                                                    font.pixelSize: root.fs12
                                                    font.bold: sinkRow.isDef
                                                    color: root.cText
                                                    elide: Text.ElideRight
                                                }
                                                Text {
                                                    visible: sinkRow.isDef
                                                    text: "DEFAULT"
                                                    textFormat: Text.PlainText
                                                    font.family: root.fMono
                                                    font.pixelSize: 9
                                                    font.bold: true
                                                    color: root.cAccent
                                                }
                                            }
                                            MouseArea {
                                                anchors.fill: parent
                                                hoverEnabled: false
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: root.setDefaultSink(sinkRow.modelData)
                                            }
                                        }
                                    }

                                    Text {
                                        Layout.topMargin: 4
                                        text: "INPUT DEVICES"
                                        textFormat: Text.PlainText
                                        font.family: root.fMono
                                        font.pixelSize: 10
                                        font.bold: true
                                        color: root.cSuccess
                                    }

                                    Text {
                                        visible: root.sourceNodes.length === 0
                                        text: "No input devices found"
                                        textFormat: Text.PlainText
                                        font.family: root.fMono
                                        font.pixelSize: 10
                                        color: root.cTextDim
                                    }

                                    Repeater {
                                        model: root.sourceNodes
                                        delegate: Rectangle {
                                            id: srcRow
                                            required property var modelData
                                            readonly property bool isDef: root.defSource !== null && root.defSource.id === modelData.id
                                            readonly property string label: root.nodeLabel(modelData)

                                            Layout.fillWidth: true
                                            Layout.preferredHeight: 44
                                            radius: root.rad10
                                            color: isDef ? root.cSuccessTint : root.cCard
                                            border.width: 1
                                            border.color: isDef ? root.cSuccess : root.cBorder

                                            RowLayout {
                                                anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
                                                spacing: 8
                                                Text {
                                                    text: srcRow.isDef ? "󰍬" : "󰍭"
                                                    textFormat: Text.PlainText
                                                    font.family: root.fMono
                                                    font.pixelSize: 14
                                                    color: srcRow.isDef ? root.cSuccess : root.cTextDim
                                                }
                                                Text {
                                                    Layout.fillWidth: true
                                                    text: srcRow.label
                                                    textFormat: Text.PlainText
                                                    font.family: root.fDisplay
                                                    font.pixelSize: root.fs12
                                                    font.bold: srcRow.isDef
                                                    color: root.cText
                                                    elide: Text.ElideRight
                                                }
                                                Text {
                                                    visible: srcRow.isDef
                                                    text: "DEFAULT"
                                                    textFormat: Text.PlainText
                                                    font.family: root.fMono
                                                    font.pixelSize: 9
                                                    font.bold: true
                                                    color: root.cSuccess
                                                }
                                            }
                                            MouseArea {
                                                anchors.fill: parent
                                                hoverEnabled: false
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: root.setDefaultSource(srcRow.modelData)
                                            }
                                        }
                                    }

                                    Text {
                                        Layout.topMargin: 4
                                        text: "CARD & HEADSET PROFILES (A2DP / HFP / OFF)"
                                        textFormat: Text.PlainText
                                        font.family: root.fMono
                                        font.pixelSize: 10
                                        font.bold: true
                                        color: root.cAccent
                                    }

                                    Text {
                                        visible: root.cards.length === 0 && !root.cardsBusy
                                        text: "No audio cards found"
                                        textFormat: Text.PlainText
                                        font.family: root.fMono
                                        font.pixelSize: 10
                                        color: root.cTextDim
                                    }

                                    Repeater {
                                        model: root.cards
                                        delegate: Rectangle {
                                            id: cardBox
                                            required property var modelData
                                            Layout.fillWidth: true
                                            implicitHeight: cInner.implicitHeight + 18
                                            radius: root.rad12
                                            color: root.cCard
                                            border.width: 1
                                            border.color: root.cBorder

                                            Column {
                                                id: cInner
                                                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 9 }
                                                spacing: 6

                                                RowLayout {
                                                    width: parent.width
                                                    spacing: 8
                                                    Text {
                                                        text: cardBox.modelData.isBluetooth ? "󰋋" : "󰓃"
                                                        textFormat: Text.PlainText
                                                        font.family: root.fMono
                                                        font.pixelSize: 13
                                                        color: root.cAccent
                                                    }
                                                    Text {
                                                        Layout.fillWidth: true
                                                        text: cardBox.modelData.description
                                                        textFormat: Text.PlainText
                                                        font.family: root.fDisplay
                                                        font.pixelSize: root.fs11
                                                        font.bold: true
                                                        color: root.cText
                                                        elide: Text.ElideRight
                                                    }
                                                }

                                                Flow {
                                                    width: parent.width
                                                    spacing: 5
                                                    clip: false
                                                    Repeater {
                                                        model: cardBox.modelData.profiles || root.emptyArr
                                                        delegate: Rectangle {
                                                            id: profPill
                                                            required property var modelData
                                                            readonly property bool isActive: !!modelData.active
                                                            height: 24
                                                            width: profT.implicitWidth + 14
                                                            radius: root.rad6
                                                            color: isActive ? root.cAccent : root.cElevated
                                                            border.width: 1
                                                            border.color: isActive ? root.cAccent : root.cBorder
                                                            Text {
                                                                id: profT
                                                                anchors.fill: parent
                                                                horizontalAlignment: Text.AlignHCenter
                                                                verticalAlignment: Text.AlignVCenter
                                                                text: profPill.modelData.label
                                                                textFormat: Text.PlainText
                                                                font.family: root.fMono
                                                                font.pixelSize: 9
                                                                font.bold: profPill.isActive
                                                                color: profPill.isActive ? root.cOnAccent : root.cTextDim
                                                            }
                                                            MouseArea {
                                                                anchors.fill: parent
                                                                hoverEnabled: false
                                                                cursorShape: Qt.PointingHandCursor
                                                                onClicked: root.setCardProfile(cardBox.modelData.name, profPill.modelData.name, profPill.isActive)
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
                    }

                    // TAB 2: Lazy-loaded DSP / Mic FX (RNNoise + EasyEffects, 0% CPU when inactive)
                    Loader {
                        id: tab2Loader
                        anchors.fill: parent
                        active: root.overlayVisible && root.currentTab === 2
                        visible: active
                        sourceComponent: AudioDspTab_UI {
                            host: root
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
