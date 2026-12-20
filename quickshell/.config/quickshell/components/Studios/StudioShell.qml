// =========================================================================
// [Core] STUDIO SHELL — Unified Morphing Window Frame for all 7 Studios
// - Smooth morph from FileManager / CodeEditor sourceRect (Easing.OutExpo)
// - Unified Top Bar: WindowControls_UI, Back (navStack), Title + dirty dot,
//   linked studio switcher pills ([Данные | Схема], [Визуал | Код]), Size cycle
// - Common hotkeys: Ctrl+S, Ctrl+Shift+M, F11, Ctrl+Z, Ctrl+Shift+Z, Esc
// =========================================================================
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../../theme"
import "../../services"
import "../Shared"

PanelWindow {
    id: studioWin

    WlrLayershell.namespace: "devx-studio"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: StudioRouter.visible ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "transparent"
    visible: StudioRouter.visible || frameOpacity > 0.01

    // Precision Wayland input mask: clicks outside studioFrame pass straight through
    mask: Region {
        item: studioFrame
    }

    readonly property var activeMeta: StudioRouter.studioMeta(StudioRouter.activeStudioId)
    readonly property real sw: Math.max(640, studioWin.width > 0 ? studioWin.width : (screen ? screen.width : 1920))
    readonly property real sh: Math.max(480, studioWin.height > 0 ? studioWin.height : (screen ? screen.height : 1200))
    readonly property real safeLeft: 74
    readonly property real safeRight: 22
    readonly property real safeTop: 22
    readonly property real safeBottom: 82

    property real frameX: 120
    property real frameY: 80
    property real frameW: 1020
    property real frameH: 680
    property real frameOpacity: 0.0
    property real contentScale: 1.0

    function computeTargetRect() {
        let availW = Math.max(560, sw - safeLeft - safeRight);
        let availH = Math.max(400, sh - safeTop - safeBottom);
        let w = 0;
        let h = 0;
        let cx = safeLeft + availW * 0.5;
        let cy = safeTop + availH * 0.5;

        if (StudioRouter.sizeMode === "max") {
            w = Math.round(availW);
            h = Math.round(availH);
        } else if (StudioRouter.sizeMode === "compact") {
            w = Math.round(Math.max(680, Math.min(availW, sw * 0.58)));
            h = Math.round(Math.max(460, Math.min(availH, sh * 0.62)));
        } else {
            let sr = StudioRouter.sourceRect;
            if (sr && sr.width > 100 && sr.height > 100) {
                w = Math.round(Math.max(900, Math.min(sw * 0.88, sr.width * 1.24, availW)));
                h = Math.round(Math.max(620, Math.min(sh * 0.84, sr.height * 1.18, availH)));
                cx = sr.x + sr.width * 0.5;
                cy = sr.y + sr.height * 0.5;
            } else {
                w = Math.round(Math.max(880, Math.min(availW, sw * 0.80)));
                h = Math.round(Math.max(600, Math.min(availH, sh * 0.82)));
            }
        }

        let x = Math.round(Math.max(safeLeft, Math.min(sw - safeRight - w, cx - w * 0.5)));
        let y = Math.round(Math.max(safeTop, Math.min(sh - safeBottom - h, cy - h * 0.5)));
        return { x: x, y: y, width: w, height: h };
    }

    function startMorphOpen() {
        let tgt = computeTargetRect();
        let sr = StudioRouter.sourceRect;
        let hasSrc = sr && sr.width > 100 && sr.height > 100;

        morphCloseAnim.stop();
        morphOpenAnim.stop();

        if (hasSrc) {
            frameX = sr.x;
            frameY = sr.y;
            frameW = sr.width;
            frameH = sr.height;
            frameOpacity = 0.28;
            contentScale = 0.965;
        } else {
            frameX = tgt.x + Math.round(tgt.width * 0.03);
            frameY = tgt.y + Math.round(tgt.height * 0.03);
            frameW = Math.round(tgt.width * 0.94);
            frameH = Math.round(tgt.height * 0.94);
            frameOpacity = 0.0;
            contentScale = 0.97;
        }

        openX.to = tgt.x;
        openY.to = tgt.y;
        openW.to = tgt.width;
        openH.to = tgt.height;
        morphOpenAnim.restart();
    }

    function startMorphResize() {
        if (!StudioRouter.visible) return;
        let tgt = computeTargetRect();
        morphCloseAnim.stop();
        morphOpenAnim.stop();
        openX.to = tgt.x;
        openY.to = tgt.y;
        openW.to = tgt.width;
        openH.to = tgt.height;
        morphOpenAnim.restart();
    }

    function startMorphClose() {
        let stack = StudioRouter.navStack;
        let top = (stack && stack.length > 0) ? stack[stack.length - 1] : null;
        let sr = (top && top.sourceRect && top.sourceRect.width > 100) ? top.sourceRect : StudioRouter.sourceRect;

        morphOpenAnim.stop();
        morphCloseAnim.stop();

        if (sr && sr.width > 100 && sr.height > 100) {
            closeX.to = sr.x;
            closeY.to = sr.y;
            closeW.to = sr.width;
            closeH.to = sr.height;
        } else {
            closeX.to = frameX + Math.round(frameW * 0.025);
            closeY.to = frameY + Math.round(frameH * 0.025);
            closeW.to = Math.round(frameW * 0.95);
            closeH.to = Math.round(frameH * 0.95);
        }
        morphCloseAnim.restart();
    }

    ParallelAnimation {
        id: morphOpenAnim
        NumberAnimation { id: openX; target: studioWin; property: "frameX"; duration: Theme.uiPerfMode ? 90 : 255; easing.type: Easing.OutExpo }
        NumberAnimation { id: openY; target: studioWin; property: "frameY"; duration: Theme.uiPerfMode ? 90 : 255; easing.type: Easing.OutExpo }
        NumberAnimation { id: openW; target: studioWin; property: "frameW"; duration: Theme.uiPerfMode ? 90 : 255; easing.type: Easing.OutExpo }
        NumberAnimation { id: openH; target: studioWin; property: "frameH"; duration: Theme.uiPerfMode ? 90 : 255; easing.type: Easing.OutExpo }
        NumberAnimation { target: studioWin; property: "frameOpacity"; to: 1.0; duration: Theme.uiPerfMode ? 70 : 190; easing.type: Easing.OutCubic }
        NumberAnimation { target: studioWin; property: "contentScale"; to: 1.0; duration: Theme.uiPerfMode ? 70 : 240; easing.type: Easing.OutCubic }
        onFinished: studioKeyScope.forceActiveFocus()
    }

    ParallelAnimation {
        id: morphCloseAnim
        NumberAnimation { id: closeX; target: studioWin; property: "frameX"; duration: Theme.uiPerfMode ? 80 : 210; easing.type: Easing.OutCubic }
        NumberAnimation { id: closeY; target: studioWin; property: "frameY"; duration: Theme.uiPerfMode ? 80 : 210; easing.type: Easing.OutCubic }
        NumberAnimation { id: closeW; target: studioWin; property: "frameW"; duration: Theme.uiPerfMode ? 80 : 210; easing.type: Easing.OutCubic }
        NumberAnimation { id: closeH; target: studioWin; property: "frameH"; duration: Theme.uiPerfMode ? 80 : 210; easing.type: Easing.OutCubic }
        NumberAnimation { target: studioWin; property: "frameOpacity"; to: 0.0; duration: Theme.uiPerfMode ? 70 : 180; easing.type: Easing.OutQuad }
        NumberAnimation { target: studioWin; property: "contentScale"; to: 0.965; duration: Theme.uiPerfMode ? 70 : 190; easing.type: Easing.OutQuad }
        onFinished: StudioRouter.completeMorphClose()
    }

    Connections {
        target: StudioRouter
        function onMorphOpenRequested() { studioWin.startMorphOpen(); }
        function onMorphCloseRequested() { studioWin.startMorphClose(); }
        function onSizeModeChanged() { studioWin.startMorphResize(); }
        function onVisibleChanged() {
            if (!StudioRouter.visible && studioWin.frameOpacity > 0.01 && !morphCloseAnim.running) {
                studioWin.frameOpacity = 0.0;
            }
        }
    }

    // Active studio view source resolver (All 7 DevX Studio Suite views active!)
    function studioViewUrl(studioId) {
        if (studioId === "DataGrid") return Qt.resolvedUrl("DataGridView.qml");
        if (studioId === "SchemaEditor") return Qt.resolvedUrl("SchemaEditorView.qml");
        if (studioId === "ArchiveStudio") return Qt.resolvedUrl("ArchiveStudioView.qml");
        if (studioId === "DiagramEditor") return Qt.resolvedUrl("DiagramEditorView.qml");
        if (studioId === "FormulaEditor") return Qt.resolvedUrl("FormulaEditorView.qml");
        if (studioId === "LogicEditor") return Qt.resolvedUrl("LogicEditorView.qml");
        if (studioId === "WidgetEditor") return Qt.resolvedUrl("WidgetEditorView.qml");
        return Qt.resolvedUrl("StudioPlaceholderView.qml");
    }

    // =========================================================================
    // MORPHING STUDIO WINDOW FRAME
    // =========================================================================
    Item {
        id: studioFrame
        x: studioWin.frameX
        y: studioWin.frameY
        width: studioWin.frameW
        height: studioWin.frameH
        opacity: studioWin.frameOpacity

        Rectangle {
            x: 3
            y: 4
            width: parent.width
            height: parent.height
            radius: Theme.uiRadOuter
            color: Theme.uiIsDark ? Qt.rgba(0, 0, 0, 0.56) : Qt.alpha(Theme.uiText, 0.14)
        }

        Rectangle {
            anchors.fill: parent
            radius: Theme.uiRadOuter
            color: Qt.alpha(Theme.uiBg, Math.max(0.92, Theme.uiAlpha))
            border.width: 1
            border.color: Theme.uiBorder
            clip: true

            MangaEditChrome_UI {
                visible: studioWin.visible
                accent: Theme.uiAccent
                radius: Theme.uiRadOuter
                isDark: Theme.uiIsDark
                perfMode: Theme.uiPerfMode
                fxEnabled: studioWin.visible && !Theme.uiPerfMode
                showHalftone: Theme.uiIsManga
                showBrackets: false
                showBeams: true
                showAmbient: true
                tagText: StudioRouter.activeStudioId ? ("STUDIO // " + StudioRouter.activeStudioId.toUpperCase()) : ""
            }

            FocusScope {
                id: studioKeyScope
                anchors.fill: parent
                scale: studioWin.contentScale
                transformOrigin: Item.Center
                focus: true

                Keys.onPressed: (ev) => {
                    const ctrl = Boolean(ev.modifiers & Qt.ControlModifier);
                    const shift = Boolean(ev.modifiers & Qt.ShiftModifier);
                    if (ev.key === Qt.Key_Escape) {
                        StudioRouter.goBack();
                        ev.accepted = true;
                    } else if ((ctrl && shift && ev.key === Qt.Key_M) || ev.key === Qt.Key_F11) {
                        if (ev.key === Qt.Key_F11) StudioRouter.toggleMaxMode();
                        else StudioRouter.cycleSizeMode();
                        ev.accepted = true;
                    } else if (ctrl && ev.key === Qt.Key_S) {
                        StudioRouter.saveActiveStudioRequested();
                        ev.accepted = true;
                    } else if (ctrl && shift && ev.key === Qt.Key_Z) {
                        StudioRouter.redoActiveStudioRequested();
                        ev.accepted = true;
                    } else if (ctrl && ev.key === Qt.Key_Z) {
                        StudioRouter.undoActiveStudioRequested();
                        ev.accepted = true;
                    }
                }

                ColumnLayout {
                    anchors.fill: parent
                    spacing: 0

                    // --- UNIFIED TOP BAR ---
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 44
                        color: Qt.alpha(Theme.uiCard, Math.max(0.92, Theme.uiAlpha))

                        Rectangle {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            height: 1
                            color: Theme.uiBorder
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            spacing: 10

                            // Single left-side window controls
                            WindowControls_UI {
                                Layout.alignment: Qt.AlignVCenter
                                showWindowControls: true
                                windowClass: "devx-studio"
                                windowTitle: studioWin.activeMeta ? studioWin.activeMeta.name : "DevX Studio"
                                isMaximized: StudioRouter.sizeMode === "max"
                                onCloseRequested: StudioRouter.closeStudio()
                                onMinimizeRequested: StudioRouter.closeStudio()
                                onMaximizeToggled: StudioRouter.toggleMaxMode()
                            }

                            // Back button (navStack)
                            Rectangle {
                                visible: StudioRouter.navStack.length > 0
                                Layout.preferredHeight: 26
                                Layout.preferredWidth: backRow.implicitWidth + 16
                                radius: Theme.uiRad(7)
                                color: backM.containsMouse ? Qt.alpha(Theme.uiAccent, 0.20) : Qt.alpha(Theme.uiText, 0.06)
                                border.width: 1
                                border.color: backM.containsMouse ? Theme.uiAccent : Theme.uiBorder

                                Row {
                                    id: backRow
                                    anchors.centerIn: parent
                                    spacing: 5
                                    Text {
                                        text: "←"
                                        color: Theme.uiAccent
                                        font.family: Theme.uiFontMono
                                        font.pixelSize: 12
                                        font.bold: true
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                    Text {
                                        text: "Назад"
                                        color: Theme.uiText
                                        font.family: Theme.uiFontDisplay
                                        font.pixelSize: 11
                                        font.weight: Font.DemiBold
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                }
                                MouseArea {
                                    id: backM
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: StudioRouter.goBack()
                                }
                            }

                            // Active Studio Icon + File / Canvas Title + Dirty Dot
                            Row {
                                Layout.fillWidth: true
                                Layout.alignment: Qt.AlignVCenter
                                spacing: 7
                                clip: true

                                Text {
                                    text: studioWin.activeMeta ? studioWin.activeMeta.icon : "\uf0ad"
                                    color: Theme.uiAccent
                                    font.family: Theme.uiFontMono
                                    font.pixelSize: 13
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                                Rectangle {
                                    visible: StudioRouter.activeDirty
                                    width: 7
                                    height: 7
                                    radius: 4
                                    color: Theme.uiAccent
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                                Text {
                                    text: (studioWin.activeMeta ? studioWin.activeMeta.name : "Studio") +
                                          (StudioRouter.activePath !== "" ? (" · " + StudioRouter.baseName(StudioRouter.activePath)) : " · Новый холст")
                                    color: Theme.uiText
                                    font.family: Theme.uiFontDisplay
                                    font.pixelSize: 12
                                    font.bold: true
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }

                            // Linked Peer Studio Switcher Pills ([Данные | Схема | Код], [Визуал | Код])
                            Row {
                                visible: studioWin.activeMeta && studioWin.activeMeta.peers && studioWin.activeMeta.peers.length > 1
                                Layout.alignment: Qt.AlignVCenter
                                spacing: 4

                                Repeater {
                                    model: (studioWin.activeMeta && studioWin.activeMeta.peers) ? studioWin.activeMeta.peers : []
                                    delegate: Rectangle {
                                        id: peerPill
                                        required property string modelData
                                        readonly property var pMeta: StudioRouter.studioMeta(modelData)
                                        readonly property bool isCur: modelData === StudioRouter.activeStudioId
                                        readonly property bool isSqliteOrEmpty: {
                                            let p = (StudioRouter.activePath || "").toLowerCase();
                                            return p === "" || p.endsWith(".db") || p.endsWith(".sqlite") || p.endsWith(".sqlite3");
                                        }
                                        readonly property bool canShow: (modelData === "CodeEditor")
                                            ? (StudioRouter.activePath !== "" && EditorService.isLikelyEditableFile(StudioRouter.activePath, ""))
                                            : (modelData === "SchemaEditor" ? isSqliteOrEmpty : true)

                                        visible: canShow && pMeta !== null
                                        height: 26
                                        width: visible ? (pTxt.implicitWidth + 16) : 0
                                        radius: Theme.uiRad(7)
                                        color: isCur ? (Theme.uiIsDark ? Qt.alpha(Theme.uiAccent, 0.22) : Theme.uiAccent) : (pM.containsMouse ? Qt.alpha(Theme.uiText, 0.08) : Qt.alpha(Theme.uiText, 0.04))
                                        border.width: 1
                                        border.color: isCur ? Theme.uiAccent : Theme.uiBorder

                                        Text {
                                            id: pTxt
                                            anchors.centerIn: parent
                                            text: peerPill.pMeta ? peerPill.pMeta.shortName : peerPill.modelData
                                            color: peerPill.isCur ? (Theme.uiIsDark ? Theme.uiAccent : Theme.uiOnAccent) : Theme.uiText
                                            font.family: Theme.uiFontDisplay
                                            font.pixelSize: 11
                                            font.bold: peerPill.isCur
                                        }
                                        MouseArea {
                                            id: pM
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: StudioRouter.switchPeerStudio(peerPill.modelData)
                                        }
                                    }
                                }
                            }

                            // Cycle Size Mode button (CMP / EXP / MAX)
                            Rectangle {
                                Layout.preferredHeight: 26
                                Layout.preferredWidth: szTxt.implicitWidth + 14
                                radius: Theme.uiRad(7)
                                color: szM.containsMouse ? Qt.alpha(Theme.uiAccent, 0.18) : Qt.alpha(Theme.uiText, 0.05)
                                border.width: 1
                                border.color: szM.containsMouse ? Theme.uiAccent : Theme.uiBorder
                                Text {
                                    id: szTxt
                                    anchors.centerIn: parent
                                    text: StudioRouter.sizeMode === "compact" ? "CMP" : (StudioRouter.sizeMode === "expanded" ? "EXP" : "MAX")
                                    color: szM.containsMouse ? Theme.uiAccent : Theme.uiText
                                    font.family: Theme.uiFontMono
                                    font.pixelSize: 10
                                    font.bold: true
                                }
                                MouseArea {
                                    id: szM
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: StudioRouter.cycleSizeMode()
                                }
                            }
                        }
                    }

                    // --- ACTIVE STUDIO CONTENT VIEW (Safe Dynamic Loader) ---
                    Loader {
                        id: studioBodyLoader
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        active: StudioRouter.visible && StudioRouter.activeStudioId !== ""
                        source: active ? studioWin.studioViewUrl(StudioRouter.activeStudioId) : ""
                    }
                }
            }
        }
    }
}
