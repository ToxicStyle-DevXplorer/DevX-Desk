// =========================================================================
// [Core] DEVX CODE EDITOR OVERLAY — Surgical Micro-Editor (Morphing Window)
// - Seamless morph from FileManager (exact sourceRect -> expanded target) & back
// - 3 animated size modes: compact | expanded | max (preserves cursor & scroll)
// - 5 shell visual presets + optional KDE SyntaxHighlighter + Drag & Drop
// - Inline guards: external change, read-only pkexec tee, dirty close, binary/large card
// =========================================================================
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../../theme"
import "../../services"
import "../Shared"

PanelWindow {
    id: editorWin

    WlrLayershell.namespace: "devx-codeeditor"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: EditorService.visible ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "transparent"
    visible: EditorService.visible || frameOpacity > 0.01

    // Precision Wayland mask: clicks outside editorFrame pass straight through to desktop
    mask: Region {
        item: editorFrame
    }

    // --- UI Popups & Inline Banner State ---
    property bool stylePickerOpen: false
    property bool searchOpen: false
    property bool gotoOpen: false
    property string searchQuery: ""
    property int searchMatchCur: 0
    property int searchMatchTotal: 0
    property bool pkexecPromptOpen: false
    property string pkexecPromptPath: ""
    property bool dirtyPromptOpen: false
    property int dirtyPromptTabIdx: -1 // -2 means closing entire editor
    property bool archiveSyncPromptOpen: false
    property var archiveSyncTab: null
    property bool dropActive: false

    // --- Visual Style Preset Tokens (synchronized with Theme) ---
    readonly property string preset: EditorService.stylePreset
    readonly property bool isDark: (preset === "oled" || preset === "hud") ? true : Theme.uiIsDark
    readonly property color cAccent: Theme.uiAccent
    readonly property color cText: {
        if (preset === "oled") return "#F4F4F7";
        if (preset === "hud") return "#E8ECF5";
        if (preset === "soft") return isDark ? "#DCDFE8" : "#22242C";
        return Theme.uiText;
    }
    readonly property color cTextDim: {
        if (preset === "oled") return "#8A8D9A";
        if (preset === "hud") return "#7D889E";
        if (preset === "soft") return isDark ? "#8E94A6" : "#646878";
        return Theme.uiTextDim;
    }
    readonly property color cBg: {
        if (preset === "oled") return "#000000";
        if (preset === "hud") return Qt.alpha("#090B10", 0.96);
        if (preset === "glass") return Qt.alpha(Theme.uiBg, isDark ? 0.72 : 0.76);
        if (preset === "soft") return isDark ? "#191B22" : "#EFECE6";
        return Qt.alpha(Theme.uiBg, Math.max(0.90, Theme.uiAlpha));
    }
    readonly property color cBarBg: {
        if (preset === "oled") return "#070709";
        if (preset === "hud") return Qt.alpha("#0E1118", 0.98);
        if (preset === "glass") return Qt.alpha(Theme.uiCard, isDark ? 0.62 : 0.70);
        if (preset === "soft") return isDark ? "#1F222B" : "#E6E2DA";
        return Qt.alpha(Theme.uiCard, Math.max(0.92, Theme.uiAlpha));
    }
    readonly property color cGutterBg: {
        if (preset === "oled") return "#040406";
        if (preset === "hud") return Qt.alpha("#0B0D14", 0.95);
        if (preset === "glass") return Qt.alpha(Theme.uiCard, isDark ? 0.36 : 0.42);
        if (preset === "soft") return isDark ? "#16181F" : "#E9E5DD";
        return Qt.alpha(Theme.uiCard, isDark ? 0.55 : 0.65);
    }
    readonly property color cBorder: {
        if (preset === "oled") return Qt.rgba(1, 1, 1, 0.14);
        if (preset === "hud") return Qt.alpha(Theme.uiAccent, 0.45);
        if (preset === "glass") return Qt.alpha(cText, isDark ? 0.16 : 0.14);
        if (preset === "soft") return Qt.alpha(cText, 0.11);
        return Theme.uiBorder;
    }
    readonly property color cActiveLineBg: {
        if (preset === "hud") return Qt.alpha(Theme.uiAccent, 0.13);
        if (preset === "oled") return Qt.rgba(1, 1, 1, 0.055);
        return Qt.alpha(Theme.uiAccent, isDark ? 0.08 : 0.07);
    }
    readonly property int rOuter: preset === "hud" ? 4 : (preset === "oled" ? 10 : Theme.uiRadOuter)
    readonly property int rSmall: preset === "hud" ? 3 : Math.max(4, Theme.uiRad(7))

    // --- Target Geometry Calculation (clamped safely away from Bar & Dock) ---
    readonly property real sw: Math.max(640, editorWin.width > 0 ? editorWin.width : (screen ? screen.width : 1920))
    readonly property real sh: Math.max(480, editorWin.height > 0 ? editorWin.height : (screen ? screen.height : 1200))
    readonly property real safeLeft: 74
    readonly property real safeRight: 22
    readonly property real safeTop: 22
    readonly property real safeBottom: 82

    function computeTargetRect() {
        let availW = Math.max(520, sw - safeLeft - safeRight);
        let availH = Math.max(380, sh - safeTop - safeBottom);
        let w = 0;
        let h = 0;
        let cx = safeLeft + availW * 0.5;
        let cy = safeTop + availH * 0.5;

        if (EditorService.sizeMode === "max") {
            w = Math.round(availW);
            h = Math.round(availH);
        } else if (EditorService.sizeMode === "compact") {
            w = Math.round(Math.max(640, Math.min(availW, sw * 0.55)));
            h = Math.round(Math.max(440, Math.min(availH, sh * 0.60)));
        } else {
            // expanded (or expanded morph from FileManager)
            let sr = EditorService.sourceRect;
            if (EditorService.openedFromFileManager && sr && sr.width > 100 && sr.height > 100) {
                w = Math.round(Math.max(860, Math.min(sw * 0.88, sr.width * 1.28, availW)));
                h = Math.round(Math.max(600, Math.min(sh * 0.84, sr.height * 1.22, availH)));
                cx = sr.x + sr.width * 0.5;
                cy = sr.y + sr.height * 0.5;
            } else {
                w = Math.round(Math.max(840, Math.min(availW, sw * 0.78)));
                h = Math.round(Math.max(560, Math.min(availH, sh * 0.82)));
            }
        }

        let x = Math.round(Math.max(safeLeft, Math.min(sw - safeRight - w, cx - w * 0.5)));
        let y = Math.round(Math.max(safeTop, Math.min(sh - safeBottom - h, cy - h * 0.5)));
        return { x: x, y: y, width: w, height: h };
    }

    // Animated morph state properties
    property real frameX: 120
    property real frameY: 80
    property real frameW: 960
    property real frameH: 640
    property real frameOpacity: 0.0
    property real contentScale: 1.0
    property bool _morphAnimating: false

    function startMorphOpen() {
        let tgt = computeTargetRect();
        let sr = EditorService.sourceRect;
        let fromFm = EditorService.openedFromFileManager && sr && sr.width > 100 && sr.height > 100;

        morphCloseAnim.stop();
        morphOpenAnim.stop();

        if (fromFm) {
            // Start 1-to-1 on exact FileManager geometry on the very same millisecond!
            frameX = sr.x;
            frameY = sr.y;
            frameW = sr.width;
            frameH = sr.height;
            frameOpacity = 0.25;
            contentScale = 0.965;
        } else {
            frameX = tgt.x + Math.round(tgt.width * 0.03);
            frameY = tgt.y + Math.round(tgt.height * 0.03);
            frameW = Math.round(tgt.width * 0.94);
            frameH = Math.round(tgt.height * 0.94);
            frameOpacity = 0.0;
            contentScale = 0.97;
        }

        openXAnim.to = tgt.x;
        openYAnim.to = tgt.y;
        openWAnim.to = tgt.width;
        openHAnim.to = tgt.height;
        _morphAnimating = true;
        morphOpenAnim.restart();
    }

    function startMorphResize() {
        if (!EditorService.visible) return;
        let tgt = computeTargetRect();
        morphCloseAnim.stop();
        morphOpenAnim.stop();
        openXAnim.to = tgt.x;
        openYAnim.to = tgt.y;
        openWAnim.to = tgt.width;
        openHAnim.to = tgt.height;
        _morphAnimating = true;
        morphOpenAnim.restart();
    }

    function startMorphClose() {
        let sr = EditorService.sourceRect;
        let toFm = EditorService.openedFromFileManager && sr && sr.width > 100 && sr.height > 100;
        morphOpenAnim.stop();
        morphCloseAnim.stop();

        if (toFm) {
            closeXAnim.to = sr.x;
            closeYAnim.to = sr.y;
            closeWAnim.to = sr.width;
            closeHAnim.to = sr.height;
        } else {
            closeXAnim.to = frameX + Math.round(frameW * 0.025);
            closeYAnim.to = frameY + Math.round(frameH * 0.025);
            closeWAnim.to = Math.round(frameW * 0.95);
            closeHAnim.to = Math.round(frameH * 0.95);
        }
        _morphAnimating = true;
        morphCloseAnim.restart();
    }

    ParallelAnimation {
        id: morphOpenAnim
        NumberAnimation { id: openXAnim; target: editorWin; property: "frameX"; duration: Theme.uiPerfMode ? 90 : 255; easing.type: Easing.OutExpo }
        NumberAnimation { id: openYAnim; target: editorWin; property: "frameY"; duration: Theme.uiPerfMode ? 90 : 255; easing.type: Easing.OutExpo }
        NumberAnimation { id: openWAnim; target: editorWin; property: "frameW"; duration: Theme.uiPerfMode ? 90 : 255; easing.type: Easing.OutExpo }
        NumberAnimation { id: openHAnim; target: editorWin; property: "frameH"; duration: Theme.uiPerfMode ? 90 : 255; easing.type: Easing.OutExpo }
        NumberAnimation { target: editorWin; property: "frameOpacity"; to: 1.0; duration: Theme.uiPerfMode ? 70 : 185; easing.type: Easing.OutCubic }
        NumberAnimation { target: editorWin; property: "contentScale"; to: 1.0; duration: Theme.uiPerfMode ? 70 : 240; easing.type: Easing.OutCubic }
        onFinished: {
            editorWin._morphAnimating = false;
            editorCanvas.focusEdit();
        }
    }

    ParallelAnimation {
        id: morphCloseAnim
        NumberAnimation { id: closeXAnim; target: editorWin; property: "frameX"; duration: Theme.uiPerfMode ? 80 : 210; easing.type: Easing.OutCubic }
        NumberAnimation { id: closeYAnim; target: editorWin; property: "frameY"; duration: Theme.uiPerfMode ? 80 : 210; easing.type: Easing.OutCubic }
        NumberAnimation { id: closeWAnim; target: editorWin; property: "frameW"; duration: Theme.uiPerfMode ? 80 : 210; easing.type: Easing.OutCubic }
        NumberAnimation { id: closeHAnim; target: editorWin; property: "frameH"; duration: Theme.uiPerfMode ? 80 : 210; easing.type: Easing.OutCubic }
        NumberAnimation { target: editorWin; property: "frameOpacity"; to: 0.0; duration: Theme.uiPerfMode ? 70 : 180; easing.type: Easing.OutQuad }
        NumberAnimation { target: editorWin; property: "contentScale"; to: 0.965; duration: Theme.uiPerfMode ? 70 : 190; easing.type: Easing.OutQuad }
        onFinished: {
            editorWin._morphAnimating = false;
            let returnToStudio = !EditorService.openedFromFileManager && StudioRouter.navStack.length > 0;
            EditorService.completeMorphClose();
            if (returnToStudio) {
                StudioRouter.completeMorphClose();
            }
        }
    }

    // --- Helper Actions & Priority Esc Chain ---
    function openSearchBar() {
        gotoOpen = false;
        searchOpen = true;
        Qt.callLater(() => searchField.forceActiveFocus());
    }

    function openGotoBar() {
        searchOpen = false;
        gotoOpen = true;
        gotoField.text = String(editorCanvas.cursorLine);
        Qt.callLater(() => {
            gotoField.forceActiveFocus();
            gotoField.selectAll();
        });
    }

    function requestCloseTab(idx) {
        if (idx < 0 || idx >= EditorService.tabs.length) return;
        let t = EditorService.tabs[idx];
        if (t && t.isDirty) {
            dirtyPromptTabIdx = idx;
            dirtyPromptOpen = true;
            return;
        }
        EditorService.closeTabForce(idx);
    }

    function requestCloseEditor() {
        if (EditorService.hasAnyDirtyTabs()) {
            dirtyPromptTabIdx = -2;
            dirtyPromptOpen = true;
            return;
        }
        stylePickerOpen = false;
        searchOpen = false;
        gotoOpen = false;
        pkexecPromptOpen = false;
        dirtyPromptOpen = false;
        if (EditorService.openedFromFileManager) {
            EditorService.returnToFileManager();
        } else {
            startMorphClose();
        }
    }

    function handleEscape() {
        if (archiveSyncPromptOpen) { archiveSyncPromptOpen = false; editorCanvas.focusEdit(); return; }
        if (dirtyPromptOpen) { dirtyPromptOpen = false; editorCanvas.focusEdit(); return; }
        if (pkexecPromptOpen) { pkexecPromptOpen = false; editorCanvas.focusEdit(); return; }
        if (stylePickerOpen) { stylePickerOpen = false; editorCanvas.focusEdit(); return; }
        if (searchOpen) { searchOpen = false; editorCanvas.focusEdit(); return; }
        if (gotoOpen) { gotoOpen = false; editorCanvas.focusEdit(); return; }
        requestCloseEditor();
    }

    Connections {
        target: EditorService
        function onMorphOpenRequested() {
            editorWin.startMorphOpen();
        }
        function onMorphCloseRequested() {
            editorWin.startMorphClose();
        }
        function onSizeModeChanged() {
            editorWin.startMorphResize();
        }
        function onVisibleChanged() {
            if (!EditorService.visible && editorWin.frameOpacity > 0.01 && !morphCloseAnim.running) {
                editorWin.frameOpacity = 0.0;
            }
        }
        function onPromptPkexecSave(filePath) {
            editorWin.pkexecPromptPath = filePath;
            editorWin.pkexecPromptOpen = true;
        }
        function onPromptArchiveSync(tabObj) {
            editorWin.archiveSyncTab = tabObj;
            editorWin.archiveSyncPromptOpen = true;
        }
    }

    // =========================================================================
    // MORPHING EDITOR WINDOW FRAME
    // =========================================================================
    Item {
        id: editorFrame
        x: editorWin.frameX
        y: editorWin.frameY
        width: editorWin.frameW
        height: editorWin.frameH
        opacity: editorWin.frameOpacity

        // Crisp hard offset drop shadow
        Rectangle {
            visible: editorWin.preset !== "glass"
            x: 3
            y: 4
            width: parent.width
            height: parent.height
            radius: editorWin.rOuter
            color: editorWin.isDark ? Qt.rgba(0, 0, 0, 0.56) : Qt.alpha(Theme.uiText, 0.14)
        }

        Rectangle {
            id: surfaceCard
            anchors.fill: parent
            radius: editorWin.rOuter
            color: editorWin.cBg
            border.width: editorWin.preset === "hud" ? 1.5 : 1
            border.color: editorWin.dropActive ? editorWin.cAccent : editorWin.cBorder
            clip: true

            // Optional MangaEditChrome accents for DevX Default & Tactical HUD
            MangaEditChrome_UI {
                visible: editorWin.preset === "devx" || editorWin.preset === "hud"
                accent: editorWin.cAccent
                radius: editorWin.rOuter
                isDark: editorWin.isDark
                perfMode: Theme.uiPerfMode
                fxEnabled: !Theme.uiPerfMode
                showHalftone: editorWin.preset === "devx"
                showBrackets: editorWin.preset === "hud"
                showBeams: editorWin.preset === "hud" || editorWin.preset === "devx"
                showAmbient: editorWin.preset === "devx"
                tagText: editorWin.preset === "hud" ? "HUD // CODE" : ""
            }

            // Keyboard container (handles hotkeys even when no tab is open)
            FocusScope {
                id: editorKeyScope
                anchors.fill: parent
                scale: editorWin.contentScale
                transformOrigin: Item.Center
                focus: true

                Keys.onPressed: (ev) => {
                    const ctrl = Boolean(ev.modifiers & Qt.ControlModifier);
                    const shift = Boolean(ev.modifiers & Qt.ShiftModifier);
                    if (ev.key === Qt.Key_Escape) {
                        editorWin.handleEscape();
                        ev.accepted = true;
                    } else if ((ctrl && shift && ev.key === Qt.Key_M) || ev.key === Qt.Key_F11) {
                        if (ev.key === Qt.Key_F11) EditorService.toggleMaxMode();
                        else EditorService.cycleSizeMode();
                        ev.accepted = true;
                    } else if (ctrl && ev.key === Qt.Key_S) {
                        EditorService.saveActiveTab();
                        ev.accepted = true;
                    } else if (ctrl && ev.key === Qt.Key_F) {
                        editorWin.openSearchBar();
                        ev.accepted = true;
                    } else if (ctrl && ev.key === Qt.Key_G) {
                        editorWin.openGotoBar();
                        ev.accepted = true;
                    } else if (ctrl && ev.key === Qt.Key_W && EditorService.activeTab) {
                        editorWin.requestCloseTab(EditorService.activeTabIndex);
                        ev.accepted = true;
                    } else if (ctrl && ev.key === Qt.Key_Tab) {
                        if (shift) EditorService.prevTab();
                        else EditorService.nextTab();
                        ev.accepted = true;
                    }
                }

                ColumnLayout {
                    anchors.fill: parent
                    spacing: 0

                    // 1. Top Bar
                    EditorTopBar {
                        editor: editorWin
                    }

                    // 1b. Inline Banner: Update Inside Archive or Save Copy Beside Archive
                    Rectangle {
                        visible: editorWin.archiveSyncPromptOpen && editorWin.archiveSyncTab !== null && !!editorWin.archiveSyncTab.archiveContext
                        Layout.fillWidth: true
                        Layout.preferredHeight: 38
                        color: Qt.alpha(editorWin.cAccent, editorWin.isDark ? 0.18 : 0.13)

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            spacing: 8

                            Text {
                                Layout.fillWidth: true
                                readonly property var ctx: (editorWin.archiveSyncTab && editorWin.archiveSyncTab.archiveContext) ? editorWin.archiveSyncTab.archiveContext : null
                                text: ctx
                                      ? (ctx.updatable
                                         ? ("Файл из архива («" + ctx.innerPath + "»): обновить внутри архива?")
                                         : ("Архив только для чтения («" + ctx.innerPath + "»): сохранить копию рядом?"))
                                      : ""
                                color: editorWin.cText
                                font.family: Theme.uiFontDisplay
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                                elide: Text.ElideRight
                            }
                            BannerBtn {
                                visible: editorWin.archiveSyncTab !== null && editorWin.archiveSyncTab.archiveContext && !!editorWin.archiveSyncTab.archiveContext.updatable
                                label: "Обновить внутри архива"
                                accentColor: editorWin.cAccent
                                onTriggered: {
                                    EditorService.updateArchiveFromTab(editorWin.archiveSyncTab);
                                    editorWin.archiveSyncPromptOpen = false;
                                }
                            }
                            BannerBtn {
                                label: "Сохранить копию рядом"
                                accentColor: Theme.uiSuccess
                                onTriggered: {
                                    EditorService.saveArchiveCopyFromTab(editorWin.archiveSyncTab);
                                    editorWin.archiveSyncPromptOpen = false;
                                }
                            }
                            BannerBtn {
                                label: "Закрыть"
                                onTriggered: editorWin.archiveSyncPromptOpen = false
                            }
                        }
                    }

                    // 2. Inline Banner: External File Modified on Disk
                    Rectangle {
                        visible: EditorService.activeTab !== null && !!EditorService.activeTab.externalChanged
                        Layout.fillWidth: true
                        Layout.preferredHeight: 36
                        color: Qt.alpha(Theme.uiWarning, editorWin.isDark ? 0.18 : 0.14)
                        border.width: 0

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            spacing: 8

                            Text {
                                Layout.fillWidth: true
                                text: "Файл изменён на диске (есть несохранённые правки):"
                                color: editorWin.cText
                                font.family: Theme.uiFontDisplay
                                font.pixelSize: 11
                                font.weight: Font.Medium
                                elide: Text.ElideRight
                            }
                            BannerBtn {
                                label: "Перезагрузить"
                                accentColor: Theme.uiWarning
                                onTriggered: EditorService.reloadActiveFromDisk()
                            }
                            BannerBtn {
                                label: "Оставить"
                                onTriggered: EditorService.keepLocalChanges()
                            }
                        }
                    }

                    // 3. Inline Banner: Read-Only pkexec tee Save Confirmation
                    Rectangle {
                        visible: editorWin.pkexecPromptOpen
                        Layout.fillWidth: true
                        Layout.preferredHeight: 36
                        color: Qt.alpha(Theme.uiWarning, editorWin.isDark ? 0.20 : 0.15)

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            spacing: 8

                            Text {
                                Layout.fillWidth: true
                                text: "Только для чтения (" + EditorService.shortenPath(editorWin.pkexecPromptPath) + ") — сохранить через pkexec tee?"
                                color: editorWin.cText
                                font.family: Theme.uiFontDisplay
                                font.pixelSize: 11
                                font.weight: Font.Medium
                                elide: Text.ElideRight
                            }
                            BannerBtn {
                                label: "Сохранить (pkexec)"
                                accentColor: editorWin.cAccent
                                onTriggered: {
                                    editorWin.pkexecPromptOpen = false;
                                    EditorService.saveActiveWithPkexec();
                                }
                            }
                            BannerBtn {
                                label: "Отмена"
                                onTriggered: editorWin.pkexecPromptOpen = false
                            }
                        }
                    }

                    // 4. Inline Banner: Dirty Close / Return to FileManager Prompt
                    Rectangle {
                        visible: editorWin.dirtyPromptOpen
                        Layout.fillWidth: true
                        Layout.preferredHeight: 38
                        color: Qt.alpha(Theme.uiDanger, editorWin.isDark ? 0.20 : 0.14)

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            spacing: 8

                            Text {
                                Layout.fillWidth: true
                                text: "Есть несохранённые изменения. Сохранить перед закрытием?"
                                color: editorWin.cText
                                font.family: Theme.uiFontDisplay
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                                elide: Text.ElideRight
                            }
                            BannerBtn {
                                label: "Сохранить"
                                accentColor: Theme.uiSuccess
                                onTriggered: {
                                    EditorService.saveActiveTab();
                                    let idx = editorWin.dirtyPromptTabIdx;
                                    editorWin.dirtyPromptOpen = false;
                                    if (idx === -2) {
                                        if (EditorService.openedFromFileManager) EditorService.returnToFileManager();
                                        else editorWin.startMorphClose();
                                    } else if (idx >= 0) {
                                        EditorService.closeTabForce(idx);
                                    }
                                }
                            }
                            BannerBtn {
                                label: "Выйти без сохранения"
                                accentColor: Theme.uiDanger
                                onTriggered: {
                                    let idx = editorWin.dirtyPromptTabIdx;
                                    editorWin.dirtyPromptOpen = false;
                                    if (idx === -2) {
                                        if (EditorService.openedFromFileManager) EditorService.returnToFileManager();
                                        else editorWin.startMorphClose();
                                    } else if (idx >= 0) {
                                        EditorService.closeTabForce(idx);
                                    }
                                }
                            }
                            BannerBtn {
                                label: "Отмена"
                                onTriggered: editorWin.dirtyPromptOpen = false
                            }
                        }
                    }

                    // 5. Inline Ctrl+F Search Bar
                    Rectangle {
                        visible: editorWin.searchOpen
                        Layout.fillWidth: true
                        Layout.preferredHeight: 36
                        color: editorWin.cBarBg

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            spacing: 8

                            Text {
                                text: "\uf002"
                                color: editorWin.cAccent
                                font.family: Theme.uiFontMono
                                font.pixelSize: 11
                            }
                            TextInput {
                                id: searchField
                                Layout.fillWidth: true
                                color: editorWin.cText
                                selectionColor: Qt.alpha(editorWin.cAccent, 0.35)
                                font.family: Theme.uiFontMono
                                font.pixelSize: 12
                                clip: true
                                onTextChanged: {
                                    editorWin.searchQuery = text;
                                    editorWin.searchMatchTotal = editorCanvas.countMatches(text);
                                    editorWin.searchMatchCur = 0;
                                }
                                Keys.onPressed: (ev) => {
                                    if (ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter) {
                                        let back = Boolean(ev.modifiers & Qt.ShiftModifier);
                                        let r = editorCanvas.findMatch(text, !back);
                                        editorWin.searchMatchTotal = r.total;
                                        editorWin.searchMatchCur = r.current;
                                        ev.accepted = true;
                                    } else if (ev.key === Qt.Key_Escape) {
                                        editorWin.searchOpen = false;
                                        editorCanvas.focusEdit();
                                        ev.accepted = true;
                                    }
                                }
                                Text {
                                    visible: searchField.text === ""
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "Найти в файле (Enter — далее, Shift+Enter — назад)..."
                                    color: editorWin.cTextDim
                                    opacity: 0.7
                                    font.family: Theme.uiFontMono
                                    font.pixelSize: 11
                                }
                            }
                            Text {
                                text: editorWin.searchMatchTotal > 0 ? (editorWin.searchMatchCur + " / " + editorWin.searchMatchTotal) : (searchField.text !== "" ? "0" : "")
                                color: editorWin.searchMatchTotal > 0 ? editorWin.cAccent : Theme.uiDanger
                                font.family: Theme.uiFontMono
                                font.pixelSize: 10
                                font.bold: true
                            }
                            BannerBtn {
                                label: "↑"
                                onTriggered: {
                                    let r = editorCanvas.findMatch(searchField.text, false);
                                    editorWin.searchMatchTotal = r.total;
                                    editorWin.searchMatchCur = r.current;
                                }
                            }
                            BannerBtn {
                                label: "↓"
                                onTriggered: {
                                    let r = editorCanvas.findMatch(searchField.text, true);
                                    editorWin.searchMatchTotal = r.total;
                                    editorWin.searchMatchCur = r.current;
                                }
                            }
                            BannerBtn {
                                label: "×"
                                onTriggered: {
                                    editorWin.searchOpen = false;
                                    editorCanvas.focusEdit();
                                }
                            }
                        }
                    }

                    // 6. Inline Ctrl+G Go-To-Line Bar
                    Rectangle {
                        visible: editorWin.gotoOpen
                        Layout.fillWidth: true
                        Layout.preferredHeight: 36
                        color: editorWin.cBarBg

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            spacing: 8

                            Text {
                                text: "Строка (1.." + editorCanvas.totalLines + "):"
                                color: editorWin.cAccent
                                font.family: Theme.uiFontMono
                                font.pixelSize: 11
                                font.bold: true
                            }
                            TextInput {
                                id: gotoField
                                Layout.preferredWidth: 110
                                color: editorWin.cText
                                selectionColor: Qt.alpha(editorWin.cAccent, 0.35)
                                font.family: Theme.uiFontMono
                                font.pixelSize: 12
                                validator: IntValidator { bottom: 1; top: 9999999 }
                                Keys.onPressed: (ev) => {
                                    if (ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter) {
                                        editorWin.gotoOpen = false;
                                        editorCanvas.gotoLine(parseInt(text) || 1);
                                        ev.accepted = true;
                                    } else if (ev.key === Qt.Key_Escape) {
                                        editorWin.gotoOpen = false;
                                        editorCanvas.focusEdit();
                                        ev.accepted = true;
                                    }
                                }
                            }
                            BannerBtn {
                                label: "Перейти"
                                accentColor: editorWin.cAccent
                                onTriggered: {
                                    editorWin.gotoOpen = false;
                                    editorCanvas.gotoLine(parseInt(gotoField.text) || 1);
                                }
                            }
                            Item { Layout.fillWidth: true }
                            BannerBtn {
                                label: "×"
                                onTriggered: {
                                    editorWin.gotoOpen = false;
                                    editorCanvas.focusEdit();
                                }
                            }
                        }
                    }

                    // 7. Main Body: EditorCanvas OR Binary/Large Card OR Empty Recent-Files Start Screen
                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        // Active text canvas
                        EditorCanvas {
                            id: editorCanvas
                            anchors.fill: parent
                            editor: editorWin
                            visible: EditorService.activeTab !== null && EditorService.activeTab.blockedReason === ""
                        }

                        // Guard Card: Binary / Media / >1.5 MB File
                        Item {
                            visible: EditorService.activeTab !== null && EditorService.activeTab.blockedReason !== ""
                            anchors.fill: parent

                            Rectangle {
                                anchors.centerIn: parent
                                width: Math.min(parent.width - 48, 460)
                                height: guardCol.implicitHeight + 36
                                radius: editorWin.rOuter
                                color: editorWin.cBarBg
                                border.width: 1
                                border.color: Qt.alpha(Theme.uiWarning, 0.55)

                                ColumnLayout {
                                    id: guardCol
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    anchors.margins: 18
                                    spacing: 10

                                    Text {
                                        text: "\uf071  Файл не открыт в микро-редакторе"
                                        color: Theme.uiWarning
                                        font.family: Theme.uiFontDisplay
                                        font.pixelSize: 14
                                        font.bold: true
                                    }
                                    Text {
                                        Layout.fillWidth: true
                                        text: EditorService.activeTab ? (EditorService.activeTab.name + " · " + EditorService.activeTab.blockedReason) : ""
                                        color: editorWin.cText
                                        font.family: Theme.uiFontMono
                                        font.pixelSize: 11
                                        wrapMode: Text.WordWrap
                                    }
                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 8
                                        BannerBtn {
                                            label: "Открыть в VS Code"
                                            accentColor: editorWin.cAccent
                                            onTriggered: if (EditorService.activeTab) EditorService.openInVsCode(EditorService.activeTab.path)
                                        }
                                        BannerBtn {
                                            label: "Открыть системно"
                                            onTriggered: if (EditorService.activeTab) EditorService.openSystemDefault(EditorService.activeTab.path)
                                        }
                                    }
                                }
                            }
                        }

                        // Empty State / Recent Files Start Screen
                        Item {
                            visible: EditorService.activeTab === null
                            anchors.fill: parent

                            ColumnLayout {
                                anchors.centerIn: parent
                                width: Math.min(parent.width - 56, 520)
                                spacing: 14

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 4
                                    Text {
                                        text: "DEVX // CODE MICRO-EDITOR"
                                        color: editorWin.cAccent
                                        font.family: Theme.uiFontMono
                                        font.pixelSize: 11
                                        font.bold: true
                                        font.letterSpacing: 1.4
                                    }
                                    Text {
                                        text: "Перетащите файл сюда, выберите из недавних или создайте временный буфер"
                                        color: editorWin.cTextDim
                                        font.family: Theme.uiFontDisplay
                                        font.pixelSize: 12
                                        wrapMode: Text.WordWrap
                                        Layout.fillWidth: true
                                    }
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 8
                                    BannerBtn {
                                        label: "+ Новый временный файл"
                                        accentColor: editorWin.cAccent
                                        onTriggered: EditorService.openScratchTab("", "")
                                    }
                                    BannerBtn {
                                        label: "Открыть из буфера"
                                        onTriggered: EditorService.openFromClipboard()
                                    }
                                    BannerBtn {
                                        label: "Стиль и шрифт"
                                        onTriggered: editorWin.stylePickerOpen = true
                                    }
                                }

                                // Recent Files List
                                Rectangle {
                                    visible: EditorService.recentFiles.length > 0
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: Math.min(240, recentCol.implicitHeight + 16)
                                    radius: editorWin.rSmall
                                    color: editorWin.cBarBg
                                    border.width: 1
                                    border.color: editorWin.cBorder
                                    clip: true

                                    ColumnLayout {
                                        id: recentCol
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        anchors.top: parent.top
                                        anchors.margins: 8
                                        spacing: 3

                                        Text {
                                            text: "НЕДАВНИЕ ФАЙЛЫ"
                                            color: editorWin.cTextDim
                                            font.family: Theme.uiFontMono
                                            font.pixelSize: 9
                                            font.bold: true
                                            Layout.leftMargin: 4
                                            Layout.bottomMargin: 2
                                        }

                                        Repeater {
                                            model: EditorService.recentFiles.slice(0, 6)
                                            delegate: Rectangle {
                                                id: recRow
                                                required property var modelData
                                                Layout.fillWidth: true
                                                Layout.preferredHeight: 32
                                                radius: editorWin.rSmall
                                                color: recM.containsMouse ? Qt.alpha(editorWin.cAccent, 0.16) : "transparent"

                                                RowLayout {
                                                    anchors.fill: parent
                                                    anchors.leftMargin: 8
                                                    anchors.rightMargin: 8
                                                    spacing: 8
                                                    Text {
                                                        text: recRow.modelData.name
                                                        color: recM.containsMouse ? editorWin.cAccent : editorWin.cText
                                                        font.family: Theme.uiFontDisplay
                                                        font.pixelSize: 12
                                                        font.weight: Font.Medium
                                                    }
                                                    Text {
                                                        Layout.fillWidth: true
                                                        horizontalAlignment: Text.AlignRight
                                                        text: EditorService.shortenPath(recRow.modelData.path)
                                                        color: editorWin.cTextDim
                                                        font.family: Theme.uiFontMono
                                                        font.pixelSize: 10
                                                        elide: Text.ElideMiddle
                                                    }
                                                }
                                                MouseArea {
                                                    id: recM
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: EditorService.openFile(recRow.modelData.path, 0)
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // 8. Bottom Status Bar
                    EditorStatusBar {
                        editor: editorWin
                        cursorLine: editorCanvas.cursorLine
                        cursorCol: editorCanvas.cursorCol
                    }
                }
            }

            // Floating Style & Syntax Theme Picker
            EditorStylePicker {
                editor: editorWin
                anchors.top: parent.top
                anchors.right: parent.right
                anchors.topMargin: 46
                anchors.rightMargin: 10
            }

            // Drag & Drop Area (supports file:// with spaces & Cyrillic via decodeURIComponent)
            DropArea {
                anchors.fill: parent
                onEntered: (drag) => {
                    if (drag.hasUrls) editorWin.dropActive = true;
                }
                onExited: editorWin.dropActive = false
                onDropped: (drop) => {
                    editorWin.dropActive = false;
                    if (!drop.hasUrls) return;
                    for (let i = 0; i < drop.urls.length; i++) {
                        let raw = String(drop.urls[i] || "");
                        if (raw) EditorService.openFile(raw, 0);
                    }
                }
            }

            // Visual Drop Overlay
            Rectangle {
                visible: editorWin.dropActive
                anchors.fill: parent
                color: Qt.alpha(editorWin.cAccent, 0.14)
                border.width: 2
                border.color: editorWin.cAccent
                radius: editorWin.rOuter
                z: 90
                Text {
                    anchors.centerIn: parent
                    text: "Отпустите файл для открытия"
                    color: editorWin.cAccent
                    font.family: Theme.uiFontDisplay
                    font.pixelSize: 16
                    font.bold: true
                }
            }
        }
    }

    component BannerBtn: Rectangle {
        id: bBtn
        property string label: ""
        property color accentColor: "transparent"
        readonly property bool hasAccent: accentColor !== Qt.rgba(0, 0, 0, 0)
        signal triggered()

        height: 24
        width: bTxt.implicitWidth + 16
        radius: editorWin.rSmall
        color: bM.containsMouse
               ? (hasAccent ? Qt.alpha(accentColor, 0.30) : Qt.alpha(editorWin.cText, 0.14))
               : (hasAccent ? Qt.alpha(accentColor, 0.18) : Qt.alpha(editorWin.cText, 0.07))
        border.width: 1
        border.color: hasAccent ? Qt.alpha(accentColor, 0.72) : editorWin.cBorder

        Text {
            id: bTxt
            anchors.centerIn: parent
            text: bBtn.label
            color: bBtn.hasAccent ? bBtn.accentColor : editorWin.cText
            font.family: Theme.uiFontDisplay
            font.pixelSize: 11
            font.bold: bBtn.hasAccent
        }
        MouseArea {
            id: bM
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: bBtn.triggered()
        }
    }
}
