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

    readonly property string helperPath: decodeURIComponent(
        Qt.resolvedUrl("../../scripts/screentools_helper.py").toString().replace(/^file:\/\//, "")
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
    function d(ms) { return Theme.uiDur(ms); }
    function fs(n) { return Math.max(9, Math.round(n * Theme.uiFontScale)); }

    // Capabilities & state
    property var caps: ({ hyprpicker: true, grim: true, slurp: true, tesseract: true, trans: false, langs: ["eng"] })
    property string currentHex: "#E11D48"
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

    function open() {
        overlayVisible = true;
        errorText = "";
        loadCaps();
        if (Theme.uiIsManga) mangaChrome.triggerImpact();
    }

    function close() {
        overlayVisible = false;
    }

    function toggle() {
        if (overlayVisible) close();
        else open();
    }

    function openRuler() {
        overlayVisible = false;
        rulerOpen = true;
    }

    function copyText(txt, label) {
        const p = procFactory.createObject(stRoot, {
            command: ["python3", stRoot.helperPath, "copy-stdin"],
            stdinEnabled: true
        });
        p.done.connect(() => {
            stRoot.statusText = "Copied " + (label || "");
            p.destroy();
        });
        p.started.connect(() => { p.write(JSON.stringify({ text: txt }) + "\n"); });
        p.running = true;
    }

    function loadCaps() {
        const p = procFactory.createObject(stRoot, {
            command: ["python3", stRoot.helperPath, "caps"]
        });
        p.done.connect(out => {
            try {
                const res = JSON.parse((out || "").trim() || "{}");
                stRoot.caps = res;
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
            p.destroy();
        });
        p.running = true;
    }

    function saveCfg() {
        const p = procFactory.createObject(stRoot, {
            command: ["python3", stRoot.helperPath, "save-config-stdin"],
            stdinEnabled: true
        });
        p.done.connect(() => { p.destroy(); });
        p.started.connect(() => {
            p.write(JSON.stringify({
                translateCmd: stRoot.translateCmd,
                history: stRoot.colorHistory,
                lastOcrLang: stRoot.ocrLang
            }) + "\n");
        });
        p.running = true;
    }

    function pickColor() {
        if (busy) return;
        busy = true;
        overlayVisible = false;
        const p = procFactory.createObject(stRoot, {
            command: ["python3", stRoot.helperPath, "pick"]
        });
        p.done.connect(out => {
            stRoot.busy = false;
            try {
                const res = JSON.parse((out || "").trim() || "{}");
                if (res.ok && res.hex) {
                    stRoot.currentHex = res.hex;
                    let hist = [res.hex].concat(stRoot.colorHistory.filter(c => c !== res.hex)).slice(0, 12);
                    stRoot.colorHistory = hist;
                    stRoot.saveCfg();
                    stRoot.statusText = "Picked & copied " + res.hex;
                    stRoot.errorText = "";
                } else {
                    stRoot.errorText = res.error || "Pick failed";
                }
            } catch (e) { stRoot.errorText = "Pick parse error"; }
            stRoot.currentTab = 0;
            stRoot.overlayVisible = true;
            p.destroy();
        });
        p.running = true;
    }

    function runOcr() {
        if (busy) return;
        busy = true;
        overlayVisible = false;
        const p = procFactory.createObject(stRoot, {
            command: ["python3", stRoot.helperPath, "ocr", stRoot.ocrLang]
        });
        p.done.connect(out => {
            stRoot.busy = false;
            try {
                const res = JSON.parse((out || "").trim() || "{}");
                if (res.ok) {
                    stRoot.ocrText = res.text || "";
                    stRoot.statusText = stRoot.ocrText !== "" ? "OCR complete (" + stRoot.ocrLang + ")" : "No text recognized";
                    stRoot.errorText = "";
                    stRoot.saveCfg();
                } else {
                    stRoot.errorText = res.error || "OCR failed";
                }
            } catch (e) { stRoot.errorText = "OCR parse error"; }
            stRoot.currentTab = 2;
            stRoot.overlayVisible = true;
            p.destroy();
        });
        p.running = true;
    }

    function runTranslate() {
        if (busy || stRoot.ocrText.trim() === "") return;
        busy = true;
        stRoot.errorText = "";
        stRoot.statusText = "Translating…";
        const p = procFactory.createObject(stRoot, {
            command: ["python3", stRoot.helperPath, "translate-stdin"],
            stdinEnabled: true
        });
        p.done.connect(out => {
            stRoot.busy = false;
            try {
                const res = JSON.parse((out || "").trim() || "{}");
                if (res.ok) {
                    stRoot.translatedText = res.translated || "";
                    stRoot.statusText = "Translated → " + stRoot.translateTarget;
                } else {
                    stRoot.errorText = res.error || "Translation failed";
                }
            } catch (e) { stRoot.errorText = "Translate parse error"; }
            p.destroy();
        });
        p.started.connect(() => {
            p.write(JSON.stringify({
                text: stRoot.ocrText,
                target: stRoot.translateTarget,
                customCmd: stRoot.translateCmd
            }) + "\n");
        });
        p.running = true;
    }

    Component {
        id: procFactory
        Process {
            id: p
            property string buf: ""
            signal done(string output)
            stdout: SplitParser {
                splitMarker: ""
                onRead: chunk => { p.buf += chunk; }
            }
            onExited: p.done(p.buf)
        }
    }

    // Transparent fullscreen pixel ruler
    ScreenRulerOverlay_UI {
        active: stRoot.rulerOpen
        onRulerClosed: {
            stRoot.rulerOpen = false;
        }
        onMeasured: (w, h, dx, dy, angle) => {
            const summary = w + "×" + h + " px (dx:" + dx + ", dy:" + dy + ", " + angle.toFixed(1) + "°)";
            stRoot.lastMeasure = summary;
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
            anchors.fill: parent
            focus: stRoot.overlayVisible

            Keys.onEscapePressed: stRoot.close()
            Keys.onPressed: (event) => {
                if (ocrEdit.activeFocus || transCmdField.activeFocus) return;
                if (event.key === Qt.Key_1) { stRoot.currentTab = 0; event.accepted = true; }
                else if (event.key === Qt.Key_2) { stRoot.currentTab = 1; event.accepted = true; }
                else if (event.key === Qt.Key_3) { stRoot.currentTab = 2; event.accepted = true; }
                else if (event.key === Qt.Key_P) { stRoot.pickColor(); event.accepted = true; }
                else if (event.key === Qt.Key_R) { stRoot.openRuler(); event.accepted = true; }
                else if (event.key === Qt.Key_O) { stRoot.runOcr(); event.accepted = true; }
            }

            Rectangle {
                anchors.fill: parent
                color: Qt.alpha("#000000", stRoot.isDark ? 0.45 : 0.22)
                MouseArea { anchors.fill: parent; onClicked: stRoot.close() }
            }

            Rectangle {
                width: Math.min(620, parent.width - 36)
                height: Math.min(660, parent.height - 44)
                anchors.centerIn: parent
                radius: stRoot.r(22)
                color: Qt.alpha(stRoot.cBg, Theme.uiSolid ? 1.0 : Math.max(0.86, Theme.uiAlpha))
                border.width: 1
                border.color: stRoot.cBorder
                clip: true

                MouseArea { anchors.fill: parent }

                MangaEditChrome_UI {
                    id: mangaChrome
                    visible: stRoot.overlayVisible && Theme.uiIsManga
                    fxEnabled: stRoot.overlayVisible && Theme.uiFxEnabled
                    accent: stRoot.cAccent
                    radius: parent.radius
                    isDark: stRoot.isDark
                    perfMode: Theme.uiPerfMode
                    tagText: "DEVX // SCREEN TOOLS"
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
                            onCloseRequested: stRoot.close()
                            onMinimizeRequested: stRoot.close()
                            onMaximizeToggled: {}
                        }
                        Column {
                            spacing: 1
                            Text { text: "Screen Tools"; font.family: stRoot.fDisplay; font.pixelSize: stRoot.fs(16); font.bold: true; color: stRoot.cText }
                            Text { text: "PICKER · PIXEL RULER · OCR & TRANSLATE"; font.family: stRoot.fMono; font.pixelSize: 10; color: stRoot.cTextDim }
                        }
                        Item { Layout.fillWidth: true }
                    }

                    // Tabs
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        Repeater {
                            model: [
                                { idx: 0, label: "Color [P]" },
                                { idx: 1, label: "Ruler [R]" },
                                { idx: 2, label: "OCR / Trans [O]" }
                            ]
                            delegate: Rectangle {
                                required property var modelData
                                readonly property bool sel: stRoot.currentTab === modelData.idx
                                Layout.fillWidth: true; Layout.preferredHeight: 32; radius: stRoot.r(10)
                                color: sel ? stRoot.cAccent : stRoot.cCard
                                border.width: 1; border.color: sel ? stRoot.cAccent : stRoot.cBorder
                                Text {
                                    anchors.centerIn: parent; text: modelData.label
                                    font.family: stRoot.fMono; font.pixelSize: stRoot.fs(10); font.bold: sel
                                    color: sel ? stRoot.cOnAccent : stRoot.cTextDim
                                }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: stRoot.currentTab = modelData.idx }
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
                                    radius: stRoot.r(14)
                                    color: stRoot.currentHex
                                    border.width: 1
                                    border.color: stRoot.cBorder
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 6

                                    Repeater {
                                        model: [
                                            { label: "HEX",   val: stRoot.currentHex },
                                            { label: "RGB",   val: ColorMath.formatRgb(stRoot.currentHex) },
                                            { label: "OKLCH", val: ColorMath.formatOklch(stRoot.currentHex) }
                                        ]
                                        delegate: Rectangle {
                                            required property var modelData
                                            Layout.fillWidth: true; Layout.preferredHeight: 30; radius: stRoot.r(8)
                                            color: stRoot.cCard; border.width: 1; border.color: stRoot.cBorder
                                            RowLayout {
                                                anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10
                                                Text { text: modelData.label; font.family: stRoot.fMono; font.pixelSize: 9; font.bold: true; color: stRoot.cAccent; Layout.preferredWidth: 44 }
                                                Text { Layout.fillWidth: true; text: modelData.val; font.family: stRoot.fMono; font.pixelSize: 11; color: stRoot.cText; elide: Text.ElideRight }
                                                Text { text: "COPY"; font.family: stRoot.fMono; font.pixelSize: 9; color: stRoot.cTextDim }
                                            }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: stRoot.copyText(modelData.val, modelData.label) }
                                        }
                                    }
                                }
                            }

                            Rectangle {
                                Layout.fillWidth: true; Layout.preferredHeight: 38; radius: stRoot.r(10)
                                color: stRoot.caps.hyprpicker ? stRoot.cAccent : stRoot.cElevated
                                Text {
                                    anchors.centerIn: parent
                                    text: stRoot.caps.hyprpicker ? "PICK PIXEL FROM SCREEN (HYPRPICKER)" : "hyprpicker MISSING (sudo pacman -S hyprpicker)"
                                    font.family: stRoot.fMono; font.pixelSize: 11; font.bold: true
                                    color: stRoot.caps.hyprpicker ? stRoot.cOnAccent : stRoot.cTextDim
                                }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: stRoot.pickColor() }
                            }

                            Text { text: "HISTORY"; font.family: stRoot.fMono; font.pixelSize: 10; font.bold: true; color: stRoot.cTextDim }
                            Flow {
                                Layout.fillWidth: true
                                spacing: 8
                                Repeater {
                                    model: stRoot.colorHistory
                                    delegate: Rectangle {
                                        required property string modelData
                                        width: 44; height: 44; radius: stRoot.r(10)
                                        color: modelData
                                        border.width: stRoot.currentHex === modelData ? 2 : 1
                                        border.color: stRoot.currentHex === modelData ? stRoot.cAccent : stRoot.cBorder
                                        MouseArea {
                                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                            onClicked: { stRoot.currentHex = modelData; stRoot.copyText(modelData, "HEX"); }
                                        }
                                    }
                                }
                            }

                            Item { Layout.fillHeight: true }
                        }

                        // TAB 1: Pixel Ruler
                        ColumnLayout {
                            visible: stRoot.currentTab === 1
                            anchors.fill: parent
                            spacing: 12

                            Rectangle {
                                Layout.fillWidth: true; Layout.preferredHeight: 96; radius: stRoot.r(14)
                                color: stRoot.cCard; border.width: 1; border.color: stRoot.cBorder
                                Column {
                                    anchors.centerIn: parent; spacing: 6
                                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: "LAST MEASUREMENT"; font.family: stRoot.fMono; font.pixelSize: 10; color: stRoot.cTextDim }
                                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: stRoot.lastMeasure; font.family: stRoot.fMono; font.pixelSize: 14; font.bold: true; color: stRoot.cText }
                                }
                            }

                            Rectangle {
                                Layout.fillWidth: true; Layout.preferredHeight: 42; radius: stRoot.r(10)
                                color: stRoot.cAccent
                                Text {
                                    anchors.centerIn: parent
                                    text: "LAUNCH PIXEL RULER OVERLAY"
                                    font.family: stRoot.fMono; font.pixelSize: 11; font.bold: true; color: stRoot.cOnAccent
                                }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: stRoot.openRuler() }
                            }

                            Text {
                                Layout.fillWidth: true; wrapMode: Text.WordWrap
                                text: "Drag on screen to measure W×H, dx, dy, diagonal distance and angle. Press Enter to copy dimensions or Esc / Right-Click to close."
                                font.family: stRoot.fMono; font.pixelSize: 11; color: stRoot.cTextDim
                            }

                            Item { Layout.fillHeight: true }
                        }

                        // TAB 2: OCR & Translate
                        ColumnLayout {
                            visible: stRoot.currentTab === 2
                            anchors.fill: parent
                            spacing: 8

                            RowLayout {
                                Layout.fillWidth: true; spacing: 6
                                Repeater {
                                    model: ["eng+rus", "eng", "rus"]
                                    delegate: Rectangle {
                                        required property string modelData
                                        height: 26; width: lT.implicitWidth + 14; radius: stRoot.r(7)
                                        color: stRoot.ocrLang === modelData ? stRoot.cAccent : stRoot.cCard
                                        border.width: 1; border.color: stRoot.ocrLang === modelData ? stRoot.cAccent : stRoot.cBorder
                                        Text { id: lT; anchors.centerIn: parent; text: modelData; font.family: stRoot.fMono; font.pixelSize: 10; font.bold: true; color: stRoot.ocrLang === modelData ? stRoot.cOnAccent : stRoot.cTextDim }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: stRoot.ocrLang = modelData }
                                    }
                                }
                                Item { Layout.fillWidth: true }
                                Rectangle {
                                    height: 28; width: capT.implicitWidth + 20; radius: stRoot.r(8)
                                    color: stRoot.cAccent
                                    Text { id: capT; anchors.centerIn: parent; text: "CAPTURE OCR"; font.family: stRoot.fMono; font.pixelSize: 10; font.bold: true; color: stRoot.cOnAccent }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: stRoot.runOcr() }
                                }
                            }

                            Rectangle {
                                Layout.fillWidth: true; Layout.fillHeight: true; Layout.minimumHeight: 110; radius: stRoot.r(10)
                                color: stRoot.cCard; border.width: 1; border.color: stRoot.cBorder
                                ScrollView {
                                    anchors.fill: parent; anchors.margins: 8
                                    TextArea {
                                        id: ocrEdit
                                        text: stRoot.ocrText
                                        onTextChanged: stRoot.ocrText = text
                                        wrapMode: TextEdit.Wrap
                                        placeholderText: "Captured OCR text appears here (editable)…"
                                        font.family: stRoot.fMono; font.pixelSize: 11; color: stRoot.cText; placeholderTextColor: stRoot.cTextDim
                                        background: null
                                    }
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true; spacing: 6
                                Text { text: "TO:"; font.family: stRoot.fMono; font.pixelSize: 10; color: stRoot.cTextDim }
                                Repeater {
                                    model: ["ru", "en", "de", "ja"]
                                    delegate: Rectangle {
                                        required property string modelData
                                        height: 24; width: 34; radius: stRoot.r(6)
                                        color: stRoot.translateTarget === modelData ? stRoot.cAccent : stRoot.cCard
                                        Text { anchors.centerIn: parent; text: modelData; font.family: stRoot.fMono; font.pixelSize: 10; font.bold: true; color: stRoot.translateTarget === modelData ? stRoot.cOnAccent : stRoot.cTextDim }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: stRoot.translateTarget = modelData }
                                    }
                                }
                                Item { Layout.fillWidth: true }
                                Rectangle {
                                    height: 26; width: 60; radius: stRoot.r(7); color: stRoot.cElevated; border.width: 1; border.color: stRoot.cBorder
                                    Text { anchors.centerIn: parent; text: "COPY"; font.family: stRoot.fMono; font.pixelSize: 10; color: stRoot.cText }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: stRoot.copyText(stRoot.ocrText, "OCR") }
                                }
                                Rectangle {
                                    height: 26; width: 88; radius: stRoot.r(7); color: stRoot.cAccent
                                    Text { anchors.centerIn: parent; text: "TRANSLATE"; font.family: stRoot.fMono; font.pixelSize: 10; font.bold: true; color: stRoot.cOnAccent }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: stRoot.runTranslate() }
                                }
                            }

                            TextField {
                                id: transCmdField
                                Layout.fillWidth: true; implicitHeight: 28
                                visible: !stRoot.caps.trans
                                text: stRoot.translateCmd
                                onTextChanged: stRoot.translateCmd = text
                                onAccepted: stRoot.saveCfg()
                                placeholderText: "Optional custom translator CLI (or install translate-shell)"
                                font.family: stRoot.fMono; font.pixelSize: 10; color: stRoot.cText; placeholderTextColor: stRoot.cTextDim
                                background: Rectangle { radius: stRoot.r(7); color: stRoot.cElevated; border.width: 1; border.color: stRoot.cBorder }
                            }

                            Rectangle {
                                visible: stRoot.translatedText !== ""
                                Layout.fillWidth: true; Layout.preferredHeight: 90; radius: stRoot.r(10)
                                color: stRoot.cElevated; border.width: 1; border.color: stRoot.cAccent
                                ScrollView {
                                    anchors.fill: parent; anchors.margins: 8
                                    Text {
                                        width: parent.width; wrapMode: Text.WordWrap
                                        text: stRoot.translatedText
                                        font.family: stRoot.fMono; font.pixelSize: 11; color: stRoot.cText
                                    }
                                }
                            }
                        }
                    }

                    Text {
                        visible: stRoot.errorText !== "" || stRoot.statusText !== ""
                        Layout.fillWidth: true; elide: Text.ElideRight
                        text: stRoot.errorText !== "" ? stRoot.errorText : stRoot.statusText
                        font.family: stRoot.fMono; font.pixelSize: 10
                        color: stRoot.errorText !== "" ? stRoot.cDanger : stRoot.cTextDim
                    }
                }
            }
        }
    }
}
