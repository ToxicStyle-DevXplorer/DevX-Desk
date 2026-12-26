pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import "../../theme"
import "../Shared"
import "ColorMath.js" as ColorMath

Item {
    id: stRoot

    // IPC: quickshell ipc call screentools toggle | open | close | picker | ruler | ocr
    property bool overlayVisible: false
    property bool rulerOpen: false
    property int currentTab: 0          // 0 = Color Picker, 1 = Ruler, 2 = OCR & Translate

    readonly property string homeDir: Quickshell.env("HOME") || ""
    readonly property string helperPath: homeDir + "/.config/quickshell/scripts/screentools_helper"

    property var st: Theme.resolveStyle("devx-screentools")
    Connections {
        target: Theme
        function onComponentOverrideChanged(id: string): void {
            if (id === "" || id === "devx-screentools") stRoot.st = Theme.resolveStyle("devx-screentools");
        }
    }
    readonly property bool isDark: st.isDark
    readonly property color cBg: st.bg
    readonly property color cCard: st.card
    readonly property color cElevated: st.elevated
    readonly property color cText: st.text
    readonly property color cTextDim: st.textDim
    readonly property color cAccent: st.accent
    readonly property color cOnAccent: st.onAccent
    readonly property color cBorder: st.border
    readonly property color cDanger: st.danger
    readonly property color cBackdrop: Qt.alpha("#000000", isDark ? 0.45 : 0.22)
    readonly property color cPanelBg: Qt.alpha(cBg, st.solid ? 1.0 : Math.max(0.86, st.alpha))

    readonly property string fDisplay: st.fontDisplay
    readonly property string fMono: st.fontMono

    function r(n: real): int { return st.rad(n); }
    function fs(n: real): int { return st.fs(n); }

    // Cached radii & font sizes
    readonly property int rad6: r(6)
    readonly property int rad7: r(7)
    readonly property int rad8: r(8)
    readonly property int rad10: r(10)
    readonly property int rad14: r(14)
    readonly property int rad22: r(22)
    readonly property int fs10: fs(10)
    readonly property int fs16: fs(16)

    // Static models (never recreated)
    readonly property var tabMeta: [
        { "idx": 0, "label": "Color [P]" },
        { "idx": 1, "label": "Ruler [R]" },
        { "idx": 2, "label": "OCR / Trans [O]" }
    ]
    readonly property var colorFormatKeys: [
        { "key": "hex",   "label": "HEX"   },
        { "key": "rgb",   "label": "RGB"   },
        { "key": "oklch", "label": "OKLCH" }
    ]
    readonly property var ocrLangOptions: ["eng+rus", "eng", "rus"]
    readonly property var translateTargets: ["ru", "en", "de", "ja"]

    // Capabilities & state
    property bool capsLoaded: false
    property var caps: ({ hyprpicker: true, grim: true, slurp: true, tesseract: true, trans: false, langs: ["eng"] })
    property string currentHex: "#E11D48"
    readonly property var curColorInfo: ColorMath.analyzeHex(currentHex)
    property var colorHistory: []
    property string ocrLang: "eng"
    property string ocrText: ""
    property string translateTarget: "ru"
    property string translateCmd: ""
    property string translatedText: ""
    property string lastMeasure: "No measurement yet"
    property string statusText: ""
    property string errorText: ""
    property bool busy: false
    property string _activeJob: ""

    function setStatus(msg: string): void {
        statusText = msg;
        if (msg !== "") statusTimer.restart();
        else statusTimer.stop();
    }

    function open(): void {
        if (overlayVisible) {
            Qt.callLater(() => { if (stRoot.overlayVisible) keyCatcher.forceActiveFocus(); });
            return;
        }
        overlayVisible = true;
        errorText = "";
        if (!capsLoaded) loadCaps();
        if (Theme.uiIsManga && mangaLoader.item) mangaLoader.item.triggerImpact();
        Qt.callLater(() => { if (stRoot.overlayVisible) keyCatcher.forceActiveFocus(); });
    }

    function close(): void {
        overlayVisible = false;
        if (capsProc.running) capsProc.running = false;
    }

    function toggle(): void {
        if (overlayVisible) close();
        else open();
    }

    function openRuler(): void {
        overlayVisible = false;
        rulerOpen = true;
    }

    function isInputFocused(): bool {
        return !!(ocrTabLoader.item && ocrTabLoader.item.hasInputFocus);
    }

    // Direct wl-copy via stdin (0 helper spawn, ~1ms)
    function copyText(txt: string, label: string): void {
        if (txt === undefined || txt === null || txt === "") return;
        if (copyProc.running) copyProc.running = false;
        copyProc.stdinEnabled = true;
        copyProc.command = ["wl-copy"];
        copyProc.running = true;
        copyProc.write(String(txt));
        copyProc.stdinEnabled = false;
        setStatus("Copied " + (label || ""));
    }

    function loadCaps(): void {
        if (capsProc.running) return;
        capsProc.running = true;
    }

    function saveCfg(): void {
        saveCfgTimer.restart();
    }

    function pickColor(): void {
        if (busy || !caps.hyprpicker) return;
        busy = true;
        _activeJob = "pick";
        overlayVisible = false;
        jobProc.stdinEnabled = false;
        jobProc.command = [stRoot.helperPath, "pick"];
        jobProc.running = true;
    }

    function runOcr(): void {
        if (busy) return;
        busy = true;
        _activeJob = "ocr";
        overlayVisible = false;
        jobProc.stdinEnabled = false;
        jobProc.command = [stRoot.helperPath, "ocr", stRoot.ocrLang];
        jobProc.running = true;
    }

    function runTranslate(): void {
        if (busy || stRoot.ocrText.trim() === "") return;
        busy = true;
        _activeJob = "translate";
        errorText = "";
        statusText = "Translating…";
        statusTimer.stop();
        let payload = JSON.stringify({
            text: stRoot.ocrText,
            target: stRoot.translateTarget,
            customCmd: stRoot.translateCmd
        }) + "\n";
        jobProc.stdinEnabled = true;
        jobProc.command = [stRoot.helperPath, "translate-stdin"];
        jobProc.running = true;
        jobProc.write(payload);
        jobProc.stdinEnabled = false;
    }

    // =========================================================================
    // STATIC REUSABLE PROCESSES & TIMERS (0 dynamic createObject, 0 SplitParser)
    // =========================================================================
    Timer {
        id: statusTimer
        interval: 3000
        repeat: false
        onTriggered: stRoot.statusText = ""
    }

    Timer {
        id: saveCfgTimer
        interval: 150
        repeat: false
        onTriggered: {
            let payload = JSON.stringify({
                translateCmd: stRoot.translateCmd,
                history: stRoot.colorHistory,
                lastOcrLang: stRoot.ocrLang
            }) + "\n";
            if (saveCfgProc.running) saveCfgProc.running = false;
            saveCfgProc.stdinEnabled = true;
            saveCfgProc.command = [stRoot.helperPath, "save-config-stdin"];
            saveCfgProc.running = true;
            saveCfgProc.write(payload);
            saveCfgProc.stdinEnabled = false;
        }
    }

    Process { id: copyProc }
    Process { id: saveCfgProc }

    Process {
        id: capsProc
        command: [stRoot.helperPath, "caps"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const res = JSON.parse((text || "").trim() || "{}");
                    stRoot.caps = res;
                    stRoot.capsLoaded = true;
                    if (Array.isArray(res.history)) {
                        stRoot.colorHistory = res.history;
                        if (res.history.length > 0 && stRoot.currentHex === "#E11D48") {
                            stRoot.currentHex = res.history[0];
                        }
                    }
                    if (res.translateCmd !== undefined) stRoot.translateCmd = String(res.translateCmd || "");
                    if (res.lastOcrLang) stRoot.ocrLang = String(res.lastOcrLang);
                    else if (Array.isArray(res.langs)) {
                        if (res.langs.indexOf("eng") >= 0 && res.langs.indexOf("rus") >= 0) stRoot.ocrLang = "eng+rus";
                        else if (res.langs.length > 0) stRoot.ocrLang = res.langs[0];
                    }
                } catch (e) {}
            }
        }
    }

    Process {
        id: jobProc
        onRunningChanged: {
            if (!running) stRoot.busy = false;
        }
        stdout: StdioCollector {
            onStreamFinished: {
                const job = stRoot._activeJob;
                stRoot._activeJob = "";
                stRoot.busy = false;
                try {
                    const res = JSON.parse((text || "").trim() || "{}");
                    if (job === "pick") {
                        if (res.ok && res.hex) {
                            stRoot.currentHex = res.hex;
                            let hist = [res.hex].concat(stRoot.colorHistory.filter(c => c !== res.hex)).slice(0, 12);
                            stRoot.colorHistory = hist;
                            stRoot.saveCfg();
                            stRoot.setStatus("Picked & copied " + res.hex);
                            stRoot.errorText = "";
                        } else {
                            stRoot.errorText = res.error || "Pick failed";
                        }
                        stRoot.currentTab = 0;
                        stRoot.overlayVisible = true;
                        Qt.callLater(() => { if (stRoot.overlayVisible) keyCatcher.forceActiveFocus(); });
                    } else if (job === "ocr") {
                        if (res.ok) {
                            stRoot.ocrText = res.text || "";
                            stRoot.setStatus(stRoot.ocrText !== "" ? ("OCR complete (" + stRoot.ocrLang + ")") : "No text recognized");
                            stRoot.errorText = "";
                            stRoot.saveCfg();
                        } else {
                            stRoot.errorText = res.error || "OCR failed";
                        }
                        stRoot.currentTab = 2;
                        stRoot.overlayVisible = true;
                        Qt.callLater(() => { if (stRoot.overlayVisible) keyCatcher.forceActiveFocus(); });
                    } else if (job === "translate") {
                        if (res.ok) {
                            stRoot.translatedText = res.translated || "";
                            stRoot.setStatus("Translated → " + stRoot.translateTarget);
                        } else {
                            stRoot.errorText = res.error || "Translation failed";
                        }
                    }
                } catch (e) {
                    stRoot.errorText = job + " parse error";
                    if (job === "pick" || job === "ocr") stRoot.overlayVisible = true;
                }
            }
        }
    }

    Component.onDestruction: {
        statusTimer.stop();
        saveCfgTimer.stop();
        if (capsProc.running) capsProc.running = false;
        if (saveCfgProc.running) saveCfgProc.running = false;
        if (jobProc.running) jobProc.running = false;
        if (copyProc.running) copyProc.running = false;
    }

    // Lazy fullscreen pixel ruler (0 Wayland surface / VRAM when rulerOpen === false)
    Loader {
        id: rulerLoader
        active: stRoot.rulerOpen
        sourceComponent: ScreenRulerOverlay_UI {
            active: stRoot.rulerOpen
        }
    }

    Connections {
        target: rulerLoader.item
        ignoreUnknownSignals: true
        function onRulerClosed(): void {
            stRoot.rulerOpen = false;
        }
        function onMeasured(w: int, h: int, dx: int, dy: int, angle: real): void {
            stRoot.lastMeasure = w + "×" + h + " px (dx:" + dx + ", dy:" + dy + ", " + angle.toFixed(1) + "°)";
            stRoot.copyText(w + "x" + h, "dimensions");
        }
    }

    // Main ScreenTools panel
    PanelWindow {
        id: mainWin
        visible: stRoot.overlayVisible
        color: "transparent"
        anchors { top: true; bottom: true; left: true; right: true }

        WlrLayershell.namespace: "devx-screentools"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: stRoot.overlayVisible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        WlrLayershell.exclusionMode: ExclusionMode.Ignore

        Item {
            id: keyCatcher
            anchors.fill: parent
            focus: stRoot.overlayVisible

            Keys.onEscapePressed: stRoot.close()
            Keys.onTabPressed: {
                if (stRoot.isInputFocused()) return;
                stRoot.currentTab = (stRoot.currentTab + 1) % 3;
            }
            Keys.onBacktabPressed: {
                if (stRoot.isInputFocused()) return;
                stRoot.currentTab = (stRoot.currentTab + 2) % 3;
            }
            Keys.onPressed: (event) => {
                if (stRoot.isInputFocused()) return;
                if (event.key === Qt.Key_1) { stRoot.currentTab = 0; event.accepted = true; }
                else if (event.key === Qt.Key_2) { stRoot.currentTab = 1; event.accepted = true; }
                else if (event.key === Qt.Key_3) { stRoot.currentTab = 2; event.accepted = true; }
                else if (event.key === Qt.Key_P) { stRoot.pickColor(); event.accepted = true; }
                else if (event.key === Qt.Key_R) { stRoot.openRuler(); event.accepted = true; }
                else if (event.key === Qt.Key_O) { stRoot.runOcr(); event.accepted = true; }
            }

            Rectangle {
                anchors.fill: parent
                color: stRoot.cBackdrop
                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: false
                    onClicked: stRoot.close()
                }
            }

            Rectangle {
                id: mainCard
                width: Math.round(Math.min(620, keyCatcher.width - 36))
                height: Math.round(Math.min(660, keyCatcher.height - 44))
                anchors.centerIn: parent
                radius: stRoot.rad22
                color: stRoot.cPanelBg
                border.width: 1
                border.color: stRoot.cBorder

                MouseArea { anchors.fill: parent; hoverEnabled: false }

                Loader {
                    id: mangaLoader
                    anchors.fill: parent
                    active: stRoot.overlayVisible && Theme.uiIsManga
                    asynchronous: true
                    sourceComponent: MangaEditChrome_UI {
                        visible: stRoot.overlayVisible && Theme.uiIsManga
                        fxEnabled: stRoot.overlayVisible && Theme.uiFxEnabled
                        accent: stRoot.cAccent
                        radius: mainCard.radius
                        isDark: stRoot.isDark
                        perfMode: Theme.uiPerfMode
                        tagText: "DEVX // SCREEN TOOLS"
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
                            windowClass: "devx-screentools"
                            windowTitle: "Screen Tools"
                            onCloseRequested: stRoot.close()
                            onMinimizeRequested: stRoot.close()
                        }
                        Column {
                            spacing: 1
                            Text {
                                text: "Screen Tools"
                                textFormat: Text.PlainText
                                font.family: stRoot.fDisplay
                                font.pixelSize: stRoot.fs16
                                font.bold: true
                                color: stRoot.cText
                            }
                            Text {
                                text: "PICKER · PIXEL RULER · OCR & TRANSLATE"
                                textFormat: Text.PlainText
                                font.family: stRoot.fMono
                                font.pixelSize: 10
                                color: stRoot.cTextDim
                            }
                        }
                        Item { Layout.fillWidth: true }
                    }

                    // Tabs
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        Repeater {
                            model: stRoot.tabMeta
                            delegate: Rectangle {
                                id: tabBtn
                                required property var modelData
                                readonly property bool sel: stRoot.currentTab === modelData.idx
                                Layout.fillWidth: true
                                Layout.preferredHeight: 32
                                radius: stRoot.rad10
                                color: sel ? stRoot.cAccent : stRoot.cCard
                                border.width: 1
                                border.color: sel ? stRoot.cAccent : stRoot.cBorder

                                Text {
                                    anchors.fill: parent
                                    horizontalAlignment: Text.AlignHCenter
                                    verticalAlignment: Text.AlignVCenter
                                    text: tabBtn.modelData.label
                                    textFormat: Text.PlainText
                                    font.family: stRoot.fMono
                                    font.pixelSize: stRoot.fs10
                                    font.bold: tabBtn.sel
                                    color: tabBtn.sel ? stRoot.cOnAccent : stRoot.cTextDim
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    hoverEnabled: false
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: stRoot.currentTab = tabBtn.modelData.idx
                                }
                            }
                        }
                    }

                    // Body
                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        // TAB 0: Color Picker
                        ColumnLayout {
                            visible: stRoot.currentTab === 0
                            anchors.fill: parent
                            spacing: 10

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 12

                                Rectangle {
                                    Layout.preferredWidth: 104
                                    Layout.preferredHeight: 104
                                    radius: stRoot.rad14
                                    color: stRoot.currentHex
                                    border.width: 1
                                    border.color: stRoot.cBorder

                                    Text {
                                        anchors.centerIn: parent
                                        text: stRoot.curColorInfo.hex
                                        textFormat: Text.PlainText
                                        font.family: stRoot.fMono
                                        font.pixelSize: 10
                                        font.bold: true
                                        color: stRoot.curColorInfo.isLight ? "#111216" : "#FAFAFC"
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 6

                                    // Static 3 format rows (never destroyed on currentHex change!)
                                    Repeater {
                                        model: stRoot.colorFormatKeys
                                        delegate: Rectangle {
                                            id: fmtRow
                                            required property var modelData
                                            readonly property string valStr: stRoot.curColorInfo[modelData.key] || ""
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: 30
                                            radius: stRoot.rad8
                                            color: stRoot.cCard
                                            border.width: 1
                                            border.color: stRoot.cBorder

                                            RowLayout {
                                                anchors.fill: parent
                                                anchors.leftMargin: 10
                                                anchors.rightMargin: 10
                                                Text {
                                                    text: fmtRow.modelData.label
                                                    textFormat: Text.PlainText
                                                    font.family: stRoot.fMono
                                                    font.pixelSize: 9
                                                    font.bold: true
                                                    color: stRoot.cAccent
                                                    Layout.preferredWidth: 44
                                                }
                                                Text {
                                                    Layout.fillWidth: true
                                                    text: fmtRow.valStr
                                                    textFormat: Text.PlainText
                                                    font.family: stRoot.fMono
                                                    font.pixelSize: 11
                                                    color: stRoot.cText
                                                    elide: Text.ElideRight
                                                }
                                                Text {
                                                    text: "COPY"
                                                    textFormat: Text.PlainText
                                                    font.family: stRoot.fMono
                                                    font.pixelSize: 9
                                                    color: stRoot.cTextDim
                                                }
                                            }

                                            MouseArea {
                                                anchors.fill: parent
                                                hoverEnabled: false
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: stRoot.copyText(fmtRow.valStr, fmtRow.modelData.label)
                                            }
                                        }
                                    }
                                }
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 38
                                radius: stRoot.rad10
                                color: stRoot.caps.hyprpicker ? stRoot.cAccent : stRoot.cElevated
                                opacity: (!stRoot.busy && stRoot.caps.hyprpicker) ? 1.0 : 0.55

                                Text {
                                    anchors.fill: parent
                                    horizontalAlignment: Text.AlignHCenter
                                    verticalAlignment: Text.AlignVCenter
                                    text: stRoot.caps.hyprpicker
                                          ? "PICK PIXEL FROM SCREEN (HYPRPICKER)"
                                          : "hyprpicker MISSING (sudo pacman -S hyprpicker)"
                                    textFormat: Text.PlainText
                                    font.family: stRoot.fMono
                                    font.pixelSize: 11
                                    font.bold: true
                                    color: stRoot.caps.hyprpicker ? stRoot.cOnAccent : stRoot.cTextDim
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    hoverEnabled: false
                                    enabled: stRoot.caps.hyprpicker && !stRoot.busy
                                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    onClicked: stRoot.pickColor()
                                }
                            }

                            Text {
                                text: "HISTORY"
                                textFormat: Text.PlainText
                                font.family: stRoot.fMono
                                font.pixelSize: 10
                                font.bold: true
                                color: stRoot.cTextDim
                            }

                            Text {
                                visible: stRoot.colorHistory.length === 0
                                text: "No colors picked yet"
                                textFormat: Text.PlainText
                                font.family: stRoot.fMono
                                font.pixelSize: 11
                                color: stRoot.cTextDim
                            }

                            Flow {
                                visible: stRoot.colorHistory.length > 0
                                Layout.fillWidth: true
                                spacing: 8
                                Repeater {
                                    model: stRoot.colorHistory
                                    delegate: Rectangle {
                                        id: swatch
                                        required property string modelData
                                        width: 44
                                        height: 44
                                        radius: stRoot.rad10
                                        color: modelData
                                        border.width: stRoot.currentHex === modelData ? 2 : 1
                                        border.color: stRoot.currentHex === modelData ? stRoot.cAccent : stRoot.cBorder

                                        MouseArea {
                                            anchors.fill: parent
                                            hoverEnabled: false
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                stRoot.currentHex = swatch.modelData;
                                                stRoot.copyText(swatch.modelData, "HEX");
                                            }
                                        }
                                    }
                                }
                            }

                            Item { Layout.fillHeight: true }
                        }

                        // TAB 1: Pixel Ruler (lazy Loader)
                        Loader {
                            id: rulerTabLoader
                            anchors.fill: parent
                            active: stRoot.overlayVisible && stRoot.currentTab === 1
                            visible: active
                            sourceComponent: ColumnLayout {
                                spacing: 12

                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 96
                                    radius: stRoot.rad14
                                    color: stRoot.cCard
                                    border.width: 1
                                    border.color: stRoot.cBorder

                                    Column {
                                        anchors.centerIn: parent
                                        spacing: 6
                                        Text {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            text: "LAST MEASUREMENT"
                                            textFormat: Text.PlainText
                                            font.family: stRoot.fMono
                                            font.pixelSize: 10
                                            color: stRoot.cTextDim
                                        }
                                        Text {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            text: stRoot.lastMeasure
                                            textFormat: Text.PlainText
                                            font.family: stRoot.fMono
                                            font.pixelSize: 14
                                            font.bold: true
                                            color: stRoot.cText
                                        }
                                    }
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 42
                                    radius: stRoot.rad10
                                    color: stRoot.cAccent

                                    Text {
                                        anchors.fill: parent
                                        horizontalAlignment: Text.AlignHCenter
                                        verticalAlignment: Text.AlignVCenter
                                        text: "LAUNCH PIXEL RULER OVERLAY"
                                        textFormat: Text.PlainText
                                        font.family: stRoot.fMono
                                        font.pixelSize: 11
                                        font.bold: true
                                        color: stRoot.cOnAccent
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        hoverEnabled: false
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: stRoot.openRuler()
                                    }
                                }

                                Text {
                                    Layout.fillWidth: true
                                    wrapMode: Text.WordWrap
                                    text: "Drag on screen to measure W×H, dx, dy, diagonal distance and angle (hold Shift to snap). Press Enter to copy dimensions or Esc / Right-Click to close."
                                    textFormat: Text.PlainText
                                    font.family: stRoot.fMono
                                    font.pixelSize: 11
                                    color: stRoot.cTextDim
                                }

                                Item { Layout.fillHeight: true }
                            }
                        }

                        // TAB 2: OCR & Translate (lazy Loader)
                        Loader {
                            id: ocrTabLoader
                            anchors.fill: parent
                            active: stRoot.overlayVisible && stRoot.currentTab === 2
                            visible: active
                            sourceComponent: ColumnLayout {
                                id: ocrCol
                                spacing: 8
                                readonly property bool hasInputFocus: ocrEdit.activeFocus || transCmdField.activeFocus

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 6

                                    Repeater {
                                        model: stRoot.ocrLangOptions
                                        delegate: Rectangle {
                                            id: langBtn
                                            required property string modelData
                                            readonly property bool sel: stRoot.ocrLang === modelData
                                            Layout.preferredHeight: 26
                                            Layout.preferredWidth: lT.implicitWidth + 14
                                            radius: stRoot.rad7
                                            color: sel ? stRoot.cAccent : stRoot.cCard
                                            border.width: 1
                                            border.color: sel ? stRoot.cAccent : stRoot.cBorder

                                            Text {
                                                id: lT
                                                anchors.fill: parent
                                                horizontalAlignment: Text.AlignHCenter
                                                verticalAlignment: Text.AlignVCenter
                                                text: langBtn.modelData
                                                textFormat: Text.PlainText
                                                font.family: stRoot.fMono
                                                font.pixelSize: 10
                                                font.bold: true
                                                color: langBtn.sel ? stRoot.cOnAccent : stRoot.cTextDim
                                            }

                                            MouseArea {
                                                anchors.fill: parent
                                                hoverEnabled: false
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: stRoot.ocrLang = langBtn.modelData
                                            }
                                        }
                                    }

                                    Item { Layout.fillWidth: true }

                                    Rectangle {
                                        Layout.preferredHeight: 28
                                        Layout.preferredWidth: capT.implicitWidth + 20
                                        radius: stRoot.rad8
                                        color: stRoot.cAccent
                                        opacity: !stRoot.busy ? 1.0 : 0.55

                                        Text {
                                            id: capT
                                            anchors.fill: parent
                                            horizontalAlignment: Text.AlignHCenter
                                            verticalAlignment: Text.AlignVCenter
                                            text: "CAPTURE OCR"
                                            textFormat: Text.PlainText
                                            font.family: stRoot.fMono
                                            font.pixelSize: 10
                                            font.bold: true
                                            color: stRoot.cOnAccent
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            hoverEnabled: false
                                            enabled: !stRoot.busy
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: stRoot.runOcr()
                                        }
                                    }
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    Layout.minimumHeight: 110
                                    radius: stRoot.rad10
                                    color: stRoot.cCard
                                    border.width: 1
                                    border.color: stRoot.cBorder

                                    ScrollView {
                                        anchors.fill: parent
                                        anchors.margins: 8
                                        TextArea {
                                            id: ocrEdit
                                            textFormat: TextEdit.PlainText
                                            wrapMode: TextEdit.Wrap
                                            placeholderText: "Captured OCR text appears here (editable)…"
                                            font.family: stRoot.fMono
                                            font.pixelSize: 11
                                            color: stRoot.cText
                                            placeholderTextColor: stRoot.cTextDim
                                            background: null
                                            Component.onCompleted: text = stRoot.ocrText
                                            onTextChanged: if (stRoot.ocrText !== text) stRoot.ocrText = text
                                        }
                                    }
                                }

                                Connections {
                                    target: stRoot
                                    function onOcrTextChanged(): void {
                                        if (ocrEdit.text !== stRoot.ocrText) ocrEdit.text = stRoot.ocrText;
                                    }
                                    function onTranslateCmdChanged(): void {
                                        if (transCmdField.text !== stRoot.translateCmd) transCmdField.text = stRoot.translateCmd;
                                    }
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 6

                                    Text {
                                        text: "TO:"
                                        textFormat: Text.PlainText
                                        font.family: stRoot.fMono
                                        font.pixelSize: 10
                                        color: stRoot.cTextDim
                                    }

                                    Repeater {
                                        model: stRoot.translateTargets
                                        delegate: Rectangle {
                                            id: tgtBtn
                                            required property string modelData
                                            readonly property bool sel: stRoot.translateTarget === modelData
                                            Layout.preferredHeight: 24
                                            Layout.preferredWidth: 34
                                            radius: stRoot.rad6
                                            color: sel ? stRoot.cAccent : stRoot.cCard

                                            Text {
                                                anchors.fill: parent
                                                horizontalAlignment: Text.AlignHCenter
                                                verticalAlignment: Text.AlignVCenter
                                                text: tgtBtn.modelData
                                                textFormat: Text.PlainText
                                                font.family: stRoot.fMono
                                                font.pixelSize: 10
                                                font.bold: true
                                                color: tgtBtn.sel ? stRoot.cOnAccent : stRoot.cTextDim
                                            }

                                            MouseArea {
                                                anchors.fill: parent
                                                hoverEnabled: false
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: stRoot.translateTarget = tgtBtn.modelData
                                            }
                                        }
                                    }

                                    Item { Layout.fillWidth: true }

                                    Rectangle {
                                        Layout.preferredHeight: 26
                                        Layout.preferredWidth: 60
                                        radius: stRoot.rad7
                                        color: stRoot.cElevated
                                        border.width: 1
                                        border.color: stRoot.cBorder
                                        opacity: stRoot.ocrText.trim() !== "" ? 1.0 : 0.45

                                        Text {
                                            anchors.fill: parent
                                            horizontalAlignment: Text.AlignHCenter
                                            verticalAlignment: Text.AlignVCenter
                                            text: "COPY"
                                            textFormat: Text.PlainText
                                            font.family: stRoot.fMono
                                            font.pixelSize: 10
                                            color: stRoot.cText
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            hoverEnabled: false
                                            enabled: stRoot.ocrText.trim() !== ""
                                            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                            onClicked: stRoot.copyText(stRoot.ocrText, "OCR")
                                        }
                                    }

                                    Rectangle {
                                        Layout.preferredHeight: 26
                                        Layout.preferredWidth: 88
                                        radius: stRoot.rad7
                                        color: stRoot.cAccent
                                        opacity: (!stRoot.busy && stRoot.ocrText.trim() !== "") ? 1.0 : 0.45

                                        Text {
                                            anchors.fill: parent
                                            horizontalAlignment: Text.AlignHCenter
                                            verticalAlignment: Text.AlignVCenter
                                            text: "TRANSLATE"
                                            textFormat: Text.PlainText
                                            font.family: stRoot.fMono
                                            font.pixelSize: 10
                                            font.bold: true
                                            color: stRoot.cOnAccent
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            hoverEnabled: false
                                            enabled: !stRoot.busy && stRoot.ocrText.trim() !== ""
                                            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                            onClicked: stRoot.runTranslate()
                                        }
                                    }
                                }

                                TextField {
                                    id: transCmdField
                                    Layout.fillWidth: true
                                    implicitHeight: 28
                                    visible: !stRoot.caps.trans
                                    placeholderText: "Optional custom translator CLI (or install translate-shell)"
                                    font.family: stRoot.fMono
                                    font.pixelSize: 10
                                    color: stRoot.cText
                                    placeholderTextColor: stRoot.cTextDim
                                    Component.onCompleted: text = stRoot.translateCmd
                                    onTextEdited: stRoot.translateCmd = text
                                    onAccepted: stRoot.saveCfg()
                                    background: Rectangle {
                                        radius: stRoot.rad7
                                        color: stRoot.cElevated
                                        border.width: 1
                                        border.color: stRoot.cBorder
                                    }
                                }

                                Rectangle {
                                    visible: stRoot.translatedText !== ""
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 96
                                    radius: stRoot.rad10
                                    color: stRoot.cElevated
                                    border.width: 1
                                    border.color: stRoot.cAccent

                                    ScrollView {
                                        anchors.fill: parent
                                        anchors.margins: 8
                                        anchors.rightMargin: 64
                                        Text {
                                            width: parent.width
                                            wrapMode: Text.WordWrap
                                            text: stRoot.translatedText
                                            textFormat: Text.PlainText
                                            font.family: stRoot.fMono
                                            font.pixelSize: 11
                                            color: stRoot.cText
                                        }
                                    }

                                    Rectangle {
                                        anchors.top: parent.top
                                        anchors.right: parent.right
                                        anchors.margins: 6
                                        width: 50
                                        height: 22
                                        radius: stRoot.rad6
                                        color: stRoot.cCard
                                        border.width: 1
                                        border.color: stRoot.cBorder

                                        Text {
                                            anchors.fill: parent
                                            horizontalAlignment: Text.AlignHCenter
                                            verticalAlignment: Text.AlignVCenter
                                            text: "COPY"
                                            textFormat: Text.PlainText
                                            font.family: stRoot.fMono
                                            font.pixelSize: 9
                                            font.bold: true
                                            color: stRoot.cAccent
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            hoverEnabled: false
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: stRoot.copyText(stRoot.translatedText, "translation")
                                        }
                                    }
                                }
                            }
                        }
                    }

                    Text {
                        visible: stRoot.errorText !== "" || stRoot.statusText !== ""
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        text: stRoot.errorText !== "" ? stRoot.errorText : stRoot.statusText
                        textFormat: Text.PlainText
                        font.family: stRoot.fMono
                        font.pixelSize: 10
                        color: stRoot.errorText !== "" ? stRoot.cDanger : stRoot.cTextDim
                    }
                }
            }
        }
    }
}
