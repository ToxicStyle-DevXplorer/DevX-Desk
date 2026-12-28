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
import "../../../../theme"
import "../../../../services"
import "../../../../components/Shared"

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
    visible: EditorService.visible || _morphAnimating || frameOpacity > 0.01

    // Precision Wayland mask: clicks outside editorFrame pass straight through to desktop
    mask: Region {
        item: editorFrame
    }

    // --- UI Popups & Inline Banner State ---
    property bool stylePickerOpen: false
    property bool _stylePickerLoadedOnce: false
    onStylePickerOpenChanged: if (stylePickerOpen) _stylePickerLoadedOnce = true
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

    // --- Cached Service / Perf State ---
    readonly property var actTab: EditorService.activeTab
    readonly property bool fastPerf: Theme.uiPerfMode
    readonly property bool showArchiveBanner: Boolean(archiveSyncPromptOpen && archiveSyncTab && archiveSyncTab.archiveContext)
    readonly property bool showExternalBanner: actTab !== null && Boolean(actTab.externalChanged)
    readonly property bool showGuardCard: actTab !== null && actTab.blockedReason !== ""
    readonly property bool showEmptyState: actTab === null

    // --- Visual Style Preset Tokens (synchronized with Theme + per-component override) ---
    property var sty: Theme.resolveStyle("code-editor")
    Connections {
        target: Theme
        function onComponentOverrideChanged(id: string): void {
            if (id === "" || id === "code-editor") editorWin.sty = Theme.resolveStyle("code-editor");
        }
    }
    readonly property string preset: EditorService.stylePreset
    readonly property bool isDark: (preset === "oled" || preset === "hud") ? true : sty.isDark
    readonly property color cAccent: sty.accent
    readonly property color cText: {
        if (preset === "oled") return "#F4F4F7";
        if (preset === "hud") return "#E8ECF5";
        if (preset === "soft") return isDark ? "#DCDFE8" : "#22242C";
        return sty.text;
    }
    readonly property color cTextDim: {
        if (preset === "oled") return "#8A8D9A";
        if (preset === "hud") return "#7D889E";
        if (preset === "soft") return isDark ? "#8E94A6" : "#646878";
        return sty.textDim;
    }
    readonly property color cBg: {
        if (preset === "oled") return "#000000";
        if (preset === "hud") return Qt.alpha("#090B10", 0.96);
        if (preset === "glass") return Qt.alpha(sty.bg, isDark ? 0.72 : 0.76);
        if (preset === "soft") return isDark ? "#191B22" : "#EFECE6";
        return Qt.alpha(sty.bg, Math.max(0.90, sty.alpha));
    }
    readonly property color cBarBg: {
        if (preset === "oled") return "#070709";
        if (preset === "hud") return Qt.alpha("#0E1118", 0.98);
        if (preset === "glass") return Qt.alpha(sty.card, isDark ? 0.62 : 0.70);
        if (preset === "soft") return isDark ? "#1F222B" : "#E6E2DA";
        return Qt.alpha(sty.card, Math.max(0.92, sty.alpha));
    }
    readonly property color cGutterBg: {
        if (preset === "oled") return "#040406";
        if (preset === "hud") return Qt.alpha("#0B0D14", 0.95);
        if (preset === "glass") return Qt.alpha(sty.card, isDark ? 0.36 : 0.42);
        if (preset === "soft") return isDark ? "#16181F" : "#E9E5DD";
        return Qt.alpha(sty.card, isDark ? 0.55 : 0.65);
    }
    readonly property color cBorder: {
        if (preset === "oled") return Qt.rgba(1, 1, 1, 0.14);
        if (preset === "hud") return Qt.alpha(sty.accent, 0.45);
        if (preset === "glass") return Qt.alpha(cText, isDark ? 0.16 : 0.14);
        if (preset === "soft") return Qt.alpha(cText, 0.11);
        return sty.border;
    }
    readonly property color cActiveLineBg: {
        if (preset === "hud") return Qt.alpha(sty.accent, 0.13);
        if (preset === "oled") return Qt.rgba(1, 1, 1, 0.055);
        return Qt.alpha(sty.accent, isDark ? 0.08 : 0.07);
    }
    readonly property int rOuter: preset === "hud" ? 4 : (preset === "oled" ? 10 : sty.radOuter)
    readonly property int rSmall: preset === "hud" ? 3 : Math.max(4, sty.rad(7))

    // --- Cached Alpha Colors (shared across all 5 editor files; 0 per-delegate Qt.alpha) ---
    readonly property color cShadow: isDark ? Qt.rgba(0, 0, 0, 0.56) : Qt.alpha(sty.text, 0.14)
    readonly property color cSelection: Qt.alpha(cAccent, isDark ? 0.34 : 0.28)
    readonly property color cWarnBg: Qt.alpha(sty.warning, isDark ? 0.18 : 0.14)
    readonly property color cWarnBgStrong: Qt.alpha(sty.warning, isDark ? 0.20 : 0.15)
    readonly property color cWarnBorder: Qt.alpha(Theme.uiWarning, 0.62)
    readonly property color cWarnBorder55: Qt.alpha(Theme.uiWarning, 0.55)
    readonly property color cDangerBg: Qt.alpha(Theme.uiDanger, isDark ? 0.20 : 0.14)
    readonly property color cAccentBg14: Qt.alpha(cAccent, 0.14)
    readonly property color cAccentBg16: Qt.alpha(cAccent, 0.16)
    readonly property color cAccentBg18: Qt.alpha(cAccent, 0.18)
    readonly property color cAccentBg20: Qt.alpha(cAccent, 0.20)
    readonly property color cAccentBg22: Qt.alpha(cAccent, 0.22)
    readonly property color cAccentBannerBg: Qt.alpha(cAccent, isDark ? 0.18 : 0.13)
    readonly property color cAccentBorder50: Qt.alpha(cAccent, 0.50)
    readonly property color cAccentBorder55: Qt.alpha(cAccent, 0.55)
    readonly property color cAccentBorder62: Qt.alpha(cAccent, 0.62)
    readonly property color cAccentBorder65: Qt.alpha(cAccent, 0.65)
    readonly property color cTextHover04: Qt.alpha(cText, 0.04)
    readonly property color cTextHover05: Qt.alpha(cText, 0.05)
    readonly property color cTextHover06: Qt.alpha(cText, 0.06)
    readonly property color cTextHover07: Qt.alpha(cText, 0.07)
    readonly property color cTextHover10: Qt.alpha(cText, 0.10)
    readonly property color cTextHover14: Qt.alpha(cText, 0.14)
    readonly property color cPickerBg: isDark ? Qt.alpha("#0C0D12", 0.98) : Qt.alpha(Theme.uiBg, 0.98)

    // --- Target Geometry Calculation (clamped safely away from Bar & Dock) ---
    readonly property real sw: Math.max(640, editorWin.width > 0 ? editorWin.width : (screen ? screen.width : 1920))
    readonly property real sh: Math.max(480, editorWin.height > 0 ? editorWin.height : (screen ? screen.height : 1200))
    readonly property real safeLeft: EditorService.sizeMode === "max" ? 68 : 74
    readonly property real safeRight: EditorService.sizeMode === "max" ? 18 : 22
    readonly property real safeTop: EditorService.sizeMode === "max" ? 18 : 22
    readonly property real safeBottom: EditorService.sizeMode === "max" ? 20 : 76

    function computeTargetRect(): var {
        const availW = Math.max(520, sw - safeLeft - safeRight);
        const availH = Math.max(380, sh - safeTop - safeBottom);
        let w = 0;
        let h = 0;
        let cx = safeLeft + availW * 0.5;
        let cy = safeTop + availH * 0.5;

        if (EditorService.sizeMode === "max") {
            w = Math.round(availW);
            h = Math.round(availH);
        } else if (EditorService.sizeMode === "compact") {
            w = Math.round(Math.max(720, Math.min(availW, sw * 0.58)));
            h = Math.round(Math.max(480, Math.min(availH, sh * 0.64)));
        } else {
            const sr = EditorService.sourceRect;
            if (EditorService.openedFromFileManager && sr && sr.width > 100 && sr.height > 100) {
                w = Math.round(Math.max(1040, Math.min(sw * 0.90, sr.width * 1.32, availW)));
                h = Math.round(Math.max(680, Math.min(sh * 0.88, sr.height * 1.26, availH)));
                cx = sr.x + sr.width * 0.5;
                cy = sr.y + sr.height * 0.5;
            } else {
                w = Math.round(Math.max(1040, Math.min(availW, sw * 0.86)));
                h = Math.round(Math.max(680, Math.min(availH, sh * 0.88)));
            }
        }

        const x = Math.round(Math.max(safeLeft, Math.min(sw - safeRight - w, cx - w * 0.5)));
        const y = Math.round(Math.max(safeTop, Math.min(sh - safeBottom - h, cy - h * 0.5)));
        return { x: x, y: y, width: w, height: h };
    }

    // GPU-composited morph state properties (zero per-frame TextEdit relayout!)
    property real frameX: 100
    property real frameY: 50
    property real frameW: 1120
    property real frameH: 740
    property real frameOpacity: 0.0
    property real morphOffsetX: 0.0
    property real morphOffsetY: 0.0
    property real morphScaleX: 1.0
    property real morphScaleY: 1.0
    property bool _morphAnimating: false

    function startMorphOpen(): void {
        const tgt = computeTargetRect();
        const sr = EditorService.sourceRect;
        const fromFm = EditorService.openedFromFileManager && sr && sr.width > 100 && sr.height > 100;

        morphCloseAnim.stop();
        morphOpenAnim.stop();

        frameX = Math.round(tgt.x);
        frameY = Math.round(tgt.y);
        frameW = Math.round(tgt.width);
        frameH = Math.round(tgt.height);

        if (fromFm) {
            const srCx = sr.x + sr.width * 0.5;
            const srCy = sr.y + sr.height * 0.5;
            const tgtCx = tgt.x + tgt.width * 0.5;
            const tgtCy = tgt.y + tgt.height * 0.5;
            morphOffsetX = srCx - tgtCx;
            morphOffsetY = srCy - tgtCy;
            morphScaleX = Math.max(0.45, Math.min(1.4, sr.width / Math.max(1, tgt.width)));
            morphScaleY = Math.max(0.45, Math.min(1.4, sr.height / Math.max(1, tgt.height)));
            frameOpacity = 0.28;
        } else {
            morphOffsetX = 0;
            morphOffsetY = 10;
            morphScaleX = 0.955;
            morphScaleY = 0.955;
            frameOpacity = 0.0;
        }

        _morphAnimating = true;
        morphOpenAnim.restart();
    }

    function startMorphResize(): void {
        if (!EditorService.visible) return;
        const oldCx = frameX + frameW * 0.5;
        const oldCy = frameY + frameH * 0.5;
        const oldW = Math.max(1, frameW);
        const oldH = Math.max(1, frameH);
        const tgt = computeTargetRect();

        morphCloseAnim.stop();
        morphOpenAnim.stop();

        frameX = Math.round(tgt.x);
        frameY = Math.round(tgt.y);
        frameW = Math.round(tgt.width);
        frameH = Math.round(tgt.height);

        morphOffsetX = oldCx - (tgt.x + tgt.width * 0.5);
        morphOffsetY = oldCy - (tgt.y + tgt.height * 0.5);
        morphScaleX = Math.max(0.55, Math.min(1.45, oldW / Math.max(1, tgt.width)));
        morphScaleY = Math.max(0.55, Math.min(1.45, oldH / Math.max(1, tgt.height)));
        _morphAnimating = true;
        morphOpenAnim.restart();
    }

    function startMorphClose(): void {
        const sr = EditorService.sourceRect;
        const toFm = EditorService.openedFromFileManager && sr && sr.width > 100 && sr.height > 100;
        morphOpenAnim.stop();
        morphCloseAnim.stop();

        if (toFm) {
            const srCx = sr.x + sr.width * 0.5;
            const srCy = sr.y + sr.height * 0.5;
            const curCx = frameX + frameW * 0.5;
            const curCy = frameY + frameH * 0.5;
            closeOffXAnim.to = srCx - curCx;
            closeOffYAnim.to = srCy - curCy;
            closeScaleXAnim.to = Math.max(0.45, Math.min(1.4, sr.width / Math.max(1, frameW)));
            closeScaleYAnim.to = Math.max(0.45, Math.min(1.4, sr.height / Math.max(1, frameH)));
        } else {
            closeOffXAnim.to = 0;
            closeOffYAnim.to = 8;
            closeScaleXAnim.to = 0.955;
            closeScaleYAnim.to = 0.955;
        }
        _morphAnimating = true;
        morphCloseAnim.restart();
    }

    ParallelAnimation {
        id: morphOpenAnim
        NumberAnimation { target: editorWin; property: "morphOffsetX"; to: 0.0; duration: editorWin.fastPerf ? 85 : 220; easing.type: Easing.OutExpo }
        NumberAnimation { target: editorWin; property: "morphOffsetY"; to: 0.0; duration: editorWin.fastPerf ? 85 : 220; easing.type: Easing.OutExpo }
        NumberAnimation { target: editorWin; property: "morphScaleX"; to: 1.0; duration: editorWin.fastPerf ? 85 : 220; easing.type: Easing.OutExpo }
        NumberAnimation { target: editorWin; property: "morphScaleY"; to: 1.0; duration: editorWin.fastPerf ? 85 : 220; easing.type: Easing.OutExpo }
        NumberAnimation { target: editorWin; property: "frameOpacity"; to: 1.0; duration: editorWin.fastPerf ? 70 : 165; easing.type: Easing.OutCubic }
        onFinished: {
            editorWin._morphAnimating = false;
            if (EditorService.visible) editorCanvas.focusEdit();
        }
    }

    ParallelAnimation {
        id: morphCloseAnim
        NumberAnimation { id: closeOffXAnim; target: editorWin; property: "morphOffsetX"; duration: editorWin.fastPerf ? 75 : 185; easing.type: Easing.OutCubic }
        NumberAnimation { id: closeOffYAnim; target: editorWin; property: "morphOffsetY"; duration: editorWin.fastPerf ? 75 : 185; easing.type: Easing.OutCubic }
        NumberAnimation { id: closeScaleXAnim; target: editorWin; property: "morphScaleX"; duration: editorWin.fastPerf ? 75 : 185; easing.type: Easing.OutCubic }
        NumberAnimation { id: closeScaleYAnim; target: editorWin; property: "morphScaleY"; duration: editorWin.fastPerf ? 75 : 185; easing.type: Easing.OutCubic }
        NumberAnimation { target: editorWin; property: "frameOpacity"; to: 0.0; duration: editorWin.fastPerf ? 65 : 160; easing.type: Easing.OutQuad }
        onFinished: {
            editorWin._morphAnimating = false;
            editorWin.morphOffsetX = 0;
            editorWin.morphOffsetY = 0;
            editorWin.morphScaleX = 1.0;
            editorWin.morphScaleY = 1.0;
            const returnToStudio = !EditorService.openedFromFileManager && StudioRouter.navStack.length > 0;
            EditorService.completeMorphClose();
            if (returnToStudio) {
                StudioRouter.completeMorphClose();
            }
        }
    }

    Timer {
        id: searchDebounceTimer
        interval: 90
        repeat: false
        onTriggered: {
            editorWin.searchMatchTotal = editorCanvas.countMatches(editorWin.searchQuery);
            editorWin.searchMatchCur = 0;
        }
    }

    signal searchFocusRequested(bool selectExisting)
    signal gotoFocusRequested(string initialLine)

    // --- Helper Actions & Priority Esc Chain ---
    function flushCanvasContent(): void {
        editorCanvas.flushPendingContent();
    }

    function openSearchBar(): void {
        flushCanvasContent();
        gotoOpen = false;
        const sel = editorCanvas.selectedShortText();
        if (sel !== "") {
            searchQuery = sel;
        }
        searchOpen = true;
        Qt.callLater(() => editorWin.searchFocusRequested(sel !== ""));
    }

    function openGotoBar(): void {
        searchOpen = false;
        gotoOpen = true;
        Qt.callLater(() => editorWin.gotoFocusRequested(String(editorCanvas.cursorLine)));
    }

    // Unified global shortcut handler (Latin + Cyrillic layout) used by both editorKeyScope and codeEdit
    function handleGlobalShortcut(ev: var): bool {
        const ctrl = Boolean(ev.modifiers & Qt.ControlModifier);
        const shift = Boolean(ev.modifiers & Qt.ShiftModifier);
        const k = ev.key;
        if (k === Qt.Key_Escape) {
            handleEscape();
            return true;
        }
        if ((ctrl && shift && k === Qt.Key_M) || k === Qt.Key_F11) {
            if (k === Qt.Key_F11) EditorService.toggleMaxMode();
            else EditorService.cycleSizeMode();
            return true;
        }
        if (ctrl && (k === Qt.Key_S || k === 0x044b || k === 0x042b)) {
            saveAllDirtyTabs();
            return true;
        }
        if (ctrl && (k === Qt.Key_F || k === 0x0430 || k === 0x0410)) {
            openSearchBar();
            return true;
        }
        if (ctrl && (k === Qt.Key_G || k === 0x043f || k === 0x041f)) {
            openGotoBar();
            return true;
        }
        if (ctrl && (k === Qt.Key_W || k === 0x0446 || k === 0x0426) && EditorService.activeTab) {
            requestCloseTab(EditorService.activeTabIndex);
            return true;
        }
        if (ctrl && k === Qt.Key_Tab) {
            flushCanvasContent();
            if (shift) EditorService.prevTab();
            else EditorService.nextTab();
            return true;
        }
        if (ctrl && k === Qt.Key_Backtab) {
            flushCanvasContent();
            EditorService.prevTab();
            return true;
        }
        return false;
    }

    function saveTabAt(idx: int): void {
        flushCanvasContent();
        if (idx < 0 || idx >= EditorService.tabs.length) return;
        if (idx === EditorService.activeTabIndex) {
            EditorService.saveActiveTab();
            return;
        }
        const prev = EditorService.activeTabIndex;
        EditorService.switchTab(idx);
        EditorService.saveActiveTab();
        EditorService.switchTab(prev);
    }

    function saveAllDirtyTabs(): void {
        flushCanvasContent();
        const prev = EditorService.activeTabIndex;
        for (let i = 0; i < EditorService.tabs.length; i++) {
            const t = EditorService.tabs[i];
            if (t && t.isDirty) saveTabAt(i);
        }
        if (prev >= 0 && prev < EditorService.tabs.length && EditorService.activeTabIndex !== prev) {
            EditorService.switchTab(prev);
        }
        dirtyPromptOpen = false;
    }

    function requestCloseTab(idx: int): void {
        flushCanvasContent();
        if (idx < 0 || idx >= EditorService.tabs.length) return;
        const t = EditorService.tabs[idx];
        if (t && t.isDirty) {
            dirtyPromptTabIdx = idx;
            dirtyPromptOpen = true;
            return;
        }
        EditorService.closeTabForce(idx);
    }

    function requestCloseEditor(): void {
        flushCanvasContent();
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

    function handleEscape(): void {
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

    Component.onDestruction: {
        morphOpenAnim.stop();
        morphCloseAnim.stop();
        searchDebounceTimer.stop();
    }

    // =========================================================================
    // MORPHING EDITOR WINDOW FRAME
    // =========================================================================
    Item {
        id: editorFrame
        x: Math.round(editorWin.frameX)
        y: Math.round(editorWin.frameY)
        width: Math.round(editorWin.frameW)
        height: Math.round(editorWin.frameH)
        opacity: editorWin.frameOpacity
        layer.enabled: editorWin._morphAnimating
        layer.smooth: true
        transform: [
            Scale {
                origin.x: editorFrame.width * 0.5
                origin.y: editorFrame.height * 0.5
                xScale: editorWin.morphScaleX
                yScale: editorWin.morphScaleY
            },
            Translate {
                x: editorWin.morphOffsetX
                y: editorWin.morphOffsetY
            }
        ]

        // Crisp hard offset drop shadow
        Rectangle {
            visible: editorWin.preset !== "glass"
            x: 3
            y: 4
            width: parent.width
            height: parent.height
            radius: editorWin.rOuter
            color: editorWin.cShadow
        }

        Rectangle {
            id: surfaceCard
            anchors.fill: parent
            radius: editorWin.rOuter
            color: editorWin.cBg
            border.width: editorWin.preset === "hud" ? 1.5 : 1
            border.color: editorWin.dropActive ? editorWin.cAccent : editorWin.cBorder
            clip: true

            // Optional MangaEditChrome accents — loaded ONLY for DevX Default & Tactical HUD
            Loader {
                anchors.fill: parent
                active: EditorService.visible && (editorWin.preset === "devx" || editorWin.preset === "hud")
                sourceComponent: Component {
                    MangaEditChrome_UI {
                        accent: editorWin.cAccent
                        radius: editorWin.rOuter
                        isDark: editorWin.isDark
                        perfMode: editorWin.fastPerf || editorWin._morphAnimating
                        fxEnabled: !editorWin.fastPerf && !editorWin._morphAnimating
                        showHalftone: editorWin.preset === "devx"
                        showBrackets: editorWin.preset === "hud"
                        showBeams: editorWin.preset === "hud" || editorWin.preset === "devx"
                        showAmbient: editorWin.preset === "devx"
                        tagText: editorWin.preset === "hud" ? "HUD // CODE" : ""
                    }
                }
            }

            // Keyboard container (handles hotkeys even when no tab is open)
            FocusScope {
                id: editorKeyScope
                anchors.fill: parent
                focus: true

                Keys.onPressed: (ev) => {
                    if (editorWin.handleGlobalShortcut(ev)) {
                        ev.accepted = true;
                    }
                }

                ColumnLayout {
                    anchors.fill: parent
                    spacing: 0

                    // 1. Top Bar (z: 30 — strictly above scrolled TextEdit hit-testing)
                    EditorTopBar {
                        editor: editorWin
                        z: 30
                    }

                    // 1b. Inline Banner: Update Inside Archive or Save Copy Beside Archive (lazy)
                    Loader {
                        z: 20
                        active: editorWin.showArchiveBanner
                        visible: active
                        Layout.fillWidth: true
                        Layout.preferredHeight: active ? 38 : 0
                        sourceComponent: Component {
                            Rectangle {
                                color: editorWin.cAccentBannerBg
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
                                        textFormat: Text.PlainText
                                        color: editorWin.cText
                                        font.family: Theme.uiFontDisplay
                                        font.pixelSize: 11
                                        font.weight: Font.DemiBold
                                        elide: Text.ElideRight
                                    }
                                    BannerBtn {
                                        visible: Boolean(editorWin.archiveSyncTab && editorWin.archiveSyncTab.archiveContext && editorWin.archiveSyncTab.archiveContext.updatable)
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
                        }
                    }

                    // 2. Inline Banner: External File Modified on Disk (lazy)
                    Loader {
                        z: 20
                        active: editorWin.showExternalBanner
                        visible: active
                        Layout.fillWidth: true
                        Layout.preferredHeight: active ? 36 : 0
                        sourceComponent: Component {
                            Rectangle {
                                color: editorWin.cWarnBg
                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 12
                                    anchors.rightMargin: 12
                                    spacing: 8

                                    Text {
                                        Layout.fillWidth: true
                                        text: "Файл изменён на диске (есть несохранённые правки):"
                                        textFormat: Text.PlainText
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
                        }
                    }

                    // 3. Inline Banner: Read-Only pkexec tee Save Confirmation (lazy)
                    Loader {
                        z: 20
                        active: editorWin.pkexecPromptOpen
                        visible: active
                        Layout.fillWidth: true
                        Layout.preferredHeight: active ? 36 : 0
                        sourceComponent: Component {
                            Rectangle {
                                color: editorWin.cWarnBgStrong
                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 12
                                    anchors.rightMargin: 12
                                    spacing: 8

                                    Text {
                                        Layout.fillWidth: true
                                        text: "Только для чтения (" + EditorService.shortenPath(editorWin.pkexecPromptPath) + ") — сохранить через pkexec tee?"
                                        textFormat: Text.PlainText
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
                        }
                    }

                    // 4. Inline Banner: Dirty Close / Return to FileManager Prompt (lazy)
                    Loader {
                        z: 20
                        active: editorWin.dirtyPromptOpen
                        visible: active
                        Layout.fillWidth: true
                        Layout.preferredHeight: active ? 38 : 0
                        sourceComponent: Component {
                            Rectangle {
                                color: editorWin.cDangerBg
                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 12
                                    anchors.rightMargin: 12
                                    spacing: 8

                                    Text {
                                        Layout.fillWidth: true
                                        text: "Есть несохранённые изменения. Сохранить перед закрытием?"
                                        textFormat: Text.PlainText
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
                                            const idx = editorWin.dirtyPromptTabIdx;
                                            editorWin.dirtyPromptOpen = false;
                                            if (idx === -2) {
                                                editorWin.saveAllDirtyTabs();
                                                if (EditorService.openedFromFileManager) EditorService.returnToFileManager();
                                                else editorWin.startMorphClose();
                                            } else if (idx >= 0) {
                                                editorWin.saveTabAt(idx);
                                                EditorService.closeTabForce(idx);
                                            }
                                        }
                                    }
                                    BannerBtn {
                                        label: "Выйти без сохранения"
                                        accentColor: Theme.uiDanger
                                        onTriggered: {
                                            const idx = editorWin.dirtyPromptTabIdx;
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
                        }
                    }

                    // 5. Inline Ctrl+F Search Bar (lazy)
                    Loader {
                        id: searchBarLoader
                        z: 20
                        active: editorWin.searchOpen
                        visible: active
                        Layout.fillWidth: true
                        Layout.preferredHeight: active ? 36 : 0
                        sourceComponent: Component {
                            Rectangle {
                                id: searchBarRect
                                color: editorWin.cBarBg

                                function focusInput(selectExisting: bool): void {
                                    if (searchField.text !== editorWin.searchQuery) {
                                        searchField.text = editorWin.searchQuery;
                                    }
                                    searchField.forceActiveFocus();
                                    if (selectExisting) searchField.selectAll();
                                }

                                Component.onCompleted: Qt.callLater(() => searchBarRect.focusInput(editorWin.searchQuery !== ""))

                                Connections {
                                    target: editorWin
                                    function onSearchFocusRequested(selectExisting) {
                                        searchBarRect.focusInput(selectExisting);
                                    }
                                }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 12
                                    anchors.rightMargin: 12
                                    spacing: 8

                                    Text {
                                        text: "\uf002"
                                        textFormat: Text.PlainText
                                        color: editorWin.cAccent
                                        font.family: Theme.uiFontMono
                                        font.pixelSize: 11
                                    }
                                    TextInput {
                                        id: searchField
                                        Layout.fillWidth: true
                                        text: editorWin.searchQuery
                                        color: editorWin.cText
                                        selectionColor: editorWin.cSelection
                                        font.family: Theme.uiFontMono
                                        font.pixelSize: 12
                                        clip: true
                                        onTextEdited: {
                                            editorWin.searchQuery = text;
                                            searchDebounceTimer.restart();
                                        }
                                        Keys.onPressed: (ev) => {
                                            if (ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter || ev.key === Qt.Key_F3) {
                                                searchDebounceTimer.stop();
                                                const back = Boolean(ev.modifiers & Qt.ShiftModifier);
                                                const r = editorCanvas.findMatch(text, !back);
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
                                            textFormat: Text.PlainText
                                            color: editorWin.cTextDim
                                            opacity: 0.7
                                            font.family: Theme.uiFontMono
                                            font.pixelSize: 11
                                        }
                                    }
                                    Text {
                                        text: editorWin.searchMatchTotal > 0 ? (editorWin.searchMatchCur + " / " + editorWin.searchMatchTotal) : (searchField.text !== "" ? "0" : "")
                                        textFormat: Text.PlainText
                                        color: editorWin.searchMatchTotal > 0 ? editorWin.cAccent : Theme.uiDanger
                                        font.family: Theme.uiFontMono
                                        font.pixelSize: 10
                                        font.bold: true
                                    }
                                    BannerBtn {
                                        label: "↑"
                                        onTriggered: {
                                            searchDebounceTimer.stop();
                                            const r = editorCanvas.findMatch(searchField.text, false);
                                            editorWin.searchMatchTotal = r.total;
                                            editorWin.searchMatchCur = r.current;
                                        }
                                    }
                                    BannerBtn {
                                        label: "↓"
                                        onTriggered: {
                                            searchDebounceTimer.stop();
                                            const r = editorCanvas.findMatch(searchField.text, true);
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
                        }
                    }

                    // 6. Inline Ctrl+G Go-To-Line Bar (lazy)
                    Loader {
                        id: gotoBarLoader
                        z: 20
                        active: editorWin.gotoOpen
                        visible: active
                        Layout.fillWidth: true
                        Layout.preferredHeight: active ? 36 : 0
                        sourceComponent: Component {
                            Rectangle {
                                id: gotoBarRect
                                color: editorWin.cBarBg

                                function focusInput(initialLine: string): void {
                                    gotoField.text = initialLine;
                                    gotoField.forceActiveFocus();
                                    gotoField.selectAll();
                                }

                                Component.onCompleted: Qt.callLater(() => gotoBarRect.focusInput(String(editorCanvas.cursorLine)))

                                Connections {
                                    target: editorWin
                                    function onGotoFocusRequested(initialLine) {
                                        gotoBarRect.focusInput(initialLine);
                                    }
                                }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 12
                                    anchors.rightMargin: 12
                                    spacing: 8

                                    Text {
                                        text: "Строка (1.." + editorCanvas.totalLines + "):"
                                        textFormat: Text.PlainText
                                        color: editorWin.cAccent
                                        font.family: Theme.uiFontMono
                                        font.pixelSize: 11
                                        font.bold: true
                                    }
                                    TextInput {
                                        id: gotoField
                                        Layout.preferredWidth: 110
                                        color: editorWin.cText
                                        selectionColor: editorWin.cSelection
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
                        }
                    }

                    // 7. Main Body: EditorCanvas OR Binary/Large Card OR Empty Recent-Files Start Screen
                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        z: 1
                        clip: true

                        // Active text canvas
                        EditorCanvas {
                            id: editorCanvas
                            anchors.fill: parent
                            editor: editorWin
                            visible: editorWin.actTab !== null && editorWin.actTab.blockedReason === ""
                        }

                        // Guard Card: Binary / Media / >1.5 MB File (lazy)
                        Loader {
                            anchors.fill: parent
                            active: editorWin.showGuardCard
                            visible: active
                            sourceComponent: Component {
                                Item {
                                    Rectangle {
                                        anchors.centerIn: parent
                                        width: Math.round(Math.min(parent.width - 48, 460))
                                        height: Math.round(guardCol.implicitHeight + 36)
                                        radius: editorWin.rOuter
                                        color: editorWin.cBarBg
                                        border.width: 1
                                        border.color: editorWin.cWarnBorder55

                                        ColumnLayout {
                                            id: guardCol
                                            anchors.left: parent.left
                                            anchors.right: parent.right
                                            anchors.verticalCenter: parent.verticalCenter
                                            anchors.margins: 18
                                            spacing: 10

                                            Text {
                                                text: "\uf071  Файл не открыт в микро-редакторе"
                                                textFormat: Text.PlainText
                                                color: Theme.uiWarning
                                                font.family: Theme.uiFontDisplay
                                                font.pixelSize: 14
                                                font.bold: true
                                            }
                                            Text {
                                                Layout.fillWidth: true
                                                text: editorWin.actTab ? (editorWin.actTab.name + " · " + editorWin.actTab.blockedReason) : ""
                                                textFormat: Text.PlainText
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
                                                    onTriggered: if (editorWin.actTab) EditorService.openInVsCode(editorWin.actTab.path)
                                                }
                                                BannerBtn {
                                                    label: "Открыть системно"
                                                    onTriggered: if (editorWin.actTab) EditorService.openSystemDefault(editorWin.actTab.path)
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // Empty State / Recent Files Start Screen (lazy)
                        Loader {
                            anchors.fill: parent
                            active: editorWin.showEmptyState
                            visible: active
                            sourceComponent: Component {
                                Item {
                                    id: emptyStateItem
                                    readonly property var topRecent: EditorService.recentFiles.slice(0, 6)

                                    ColumnLayout {
                                        anchors.centerIn: parent
                                        width: Math.round(Math.min(parent.width - 56, 520))
                                        spacing: 14

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 4
                                            Text {
                                                text: "DEVX // CODE MICRO-EDITOR"
                                                textFormat: Text.PlainText
                                                color: editorWin.cAccent
                                                font.family: Theme.uiFontMono
                                                font.pixelSize: 11
                                                font.bold: true
                                                font.letterSpacing: 1.4
                                            }
                                            Text {
                                                text: "Перетащите файл сюда, выберите из недавних или создайте временный буфер"
                                                textFormat: Text.PlainText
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
                                            visible: emptyStateItem.topRecent.length > 0
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: Math.round(Math.min(240, recentCol.implicitHeight + 16))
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
                                                    textFormat: Text.PlainText
                                                    color: editorWin.cTextDim
                                                    font.family: Theme.uiFontMono
                                                    font.pixelSize: 9
                                                    font.bold: true
                                                    Layout.leftMargin: 4
                                                    Layout.bottomMargin: 2
                                                }

                                                Repeater {
                                                    model: emptyStateItem.topRecent
                                                    delegate: Rectangle {
                                                        id: recRow
                                                        required property var modelData
                                                        Layout.fillWidth: true
                                                        Layout.preferredHeight: 32
                                                        radius: editorWin.rSmall
                                                        color: recM.containsMouse ? editorWin.cAccentBg16 : "transparent"

                                                        RowLayout {
                                                            anchors.fill: parent
                                                            anchors.leftMargin: 8
                                                            anchors.rightMargin: 8
                                                            spacing: 8
                                                            Text {
                                                                text: recRow.modelData.name
                                                                textFormat: Text.PlainText
                                                                color: recM.containsMouse ? editorWin.cAccent : editorWin.cText
                                                                font.family: Theme.uiFontDisplay
                                                                font.pixelSize: 12
                                                                font.weight: Font.Medium
                                                            }
                                                            Text {
                                                                Layout.fillWidth: true
                                                                horizontalAlignment: Text.AlignRight
                                                                text: EditorService.shortenPath(recRow.modelData.path)
                                                                textFormat: Text.PlainText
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
                        }
                    }

                    // 8. Bottom Status Bar (z: 30 — strictly above scrolled TextEdit hit-testing)
                    EditorStatusBar {
                        editor: editorWin
                        cursorLine: editorCanvas.cursorLine
                        cursorCol: editorCanvas.cursorCol
                        z: 30
                    }
                }
            }

            // Floating Style & Syntax Theme Picker (lazy-loaded on first open)
            Loader {
                id: stylePickerLoader
                active: editorWin._stylePickerLoadedOnce || editorWin.stylePickerOpen
                anchors.top: parent.top
                anchors.right: parent.right
                anchors.topMargin: 46
                anchors.rightMargin: 10
                width: 348
                height: surfaceCard.height
                z: 80
                sourceComponent: Component {
                    EditorStylePicker {
                        editor: editorWin
                    }
                }
            }

            // Drag & Drop Area (active only when editor is visible)
            DropArea {
                anchors.fill: parent
                enabled: EditorService.visible
                onEntered: (drag) => {
                    if (drag.hasUrls) editorWin.dropActive = true;
                }
                onExited: editorWin.dropActive = false
                onDropped: (drop) => {
                    editorWin.dropActive = false;
                    if (!drop.hasUrls) return;
                    editorWin.flushCanvasContent();
                    for (let i = 0; i < drop.urls.length; i++) {
                        const raw = String(drop.urls[i] || "");
                        if (raw) EditorService.openFile(raw, 0);
                    }
                }
            }

            // Visual Drop Overlay (lazy)
            Loader {
                anchors.fill: parent
                z: 90
                active: editorWin.dropActive
                sourceComponent: Component {
                    Rectangle {
                        color: editorWin.cAccentBg14
                        border.width: 2
                        border.color: editorWin.cAccent
                        radius: editorWin.rOuter
                        Text {
                            anchors.fill: parent
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            text: "Отпустите файл для открытия"
                            textFormat: Text.PlainText
                            color: editorWin.cAccent
                            font.family: Theme.uiFontDisplay
                            font.pixelSize: 16
                            font.bold: true
                        }
                    }
                }
            }
        }
    }

    component BannerBtn: Rectangle {
        id: bBtn
        property string label: ""
        property color accentColor: "transparent"
        readonly property bool hasAccent: accentColor.a > 0.01
        signal triggered()

        height: 24
        width: Math.round(bTxt.implicitWidth + 16)
        radius: editorWin.rSmall
        color: bM.containsMouse
               ? (hasAccent ? Qt.alpha(accentColor, 0.30) : editorWin.cTextHover14)
               : (hasAccent ? Qt.alpha(accentColor, 0.18) : editorWin.cTextHover07)
        border.width: 1
        border.color: hasAccent ? Qt.alpha(accentColor, 0.72) : editorWin.cBorder

        Text {
            id: bTxt
            anchors.fill: parent
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            text: bBtn.label
            textFormat: Text.PlainText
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
