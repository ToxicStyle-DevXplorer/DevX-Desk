// =========================================================================
// [Studio] WIDGET EDITOR — Visual Desktop Widget Constructor for DevX-Desk
// - Snap-to-grid (8/16 px), live Dark/Light/Live theme preview switcher
// - Elements: Clock/Date, Text/Command (array args + pollMs + jsonField),
//   Ring/Arc Meter, Progress Bar, Icon/Glyph, Container/Group
// - Semantic Theme.qml token bindings (auto-recolors on theme switch)
// - Dual Export: *.widget.json (rendered by CustomWidgetRenderer) AND
//   validated standalone *.qml (WidgetQmlValidator.js + Open in CodeEditor)
// - Pin directly to DesktopWidgets (widgets.json + IPC widgets reload)
// =========================================================================
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import "../../theme"
import "../../services"
import "../Widgets"
import "WidgetQmlValidator.js" as Validator

Item {
    id: weRoot
    anchors.fill: parent

    readonly property string renderScript: Quickshell.env("HOME") + "/.config/quickshell/scripts/studio_render.py"
    readonly property string widgetDevicesScript: Quickshell.env("HOME") + "/.config/quickshell/scripts/widgets_devices.py"
    readonly property string customDir: Quickshell.env("HOME") + "/.config/quickshell/components/Widgets/Custom"
    readonly property string activePath: StudioRouter.activePath

    // --- Widget Spec State ---
    property var widgetSpec: ({
        name: "DevX Telemetry Card",
        width: 288,
        height: 152,
        grid: 8,
        radius: 18,
        opacity: 0.94,
        borderWidth: 1,
        bgToken: "uiCard",
        borderToken: "uiBorder",
        elements: [
            { id: "el_1", type: "icon",  x: 16, y: 16, w: 32, h: 32, glyph: "\uf2db", colorToken: "uiAccent", fontSize: 18, opacity: 1.0 },
            { id: "el_2", type: "clock", x: 56, y: 16, w: 120, h: 32, format: "HH:mm", colorToken: "uiText", fontSize: 22, weight: "bold", align: "left", opacity: 1.0 },
            { id: "el_3", type: "text",  x: 16, y: 56, w: 160, h: 24, text: "DEVX // SYSTEM", colorToken: "uiTextDim", fontSize: 11, weight: "medium", align: "left", opacity: 0.9, cmdArgs: [], pollMs: 5000, jsonField: "" },
            { id: "el_4", type: "bar",   x: 16, y: 92, w: 160, h: 10, metric: "battery", value: 0.76, colorToken: "uiAccent", opacity: 1.0 },
            { id: "el_5", type: "ring",  x: 200, y: 32, w: 72, h: 72, metric: "ram", value: 0.48, colorToken: "uiAccent", opacity: 1.0 }
        ]
    })

    property int selectedElIdx: 0
    readonly property var selectedEl: (widgetSpec && Array.isArray(widgetSpec.elements) && selectedElIdx >= 0 && selectedElIdx < widgetSpec.elements.length)
                                      ? widgetSpec.elements[selectedElIdx] : null

    property int snapStep: 8              // 8 | 16
    property string previewTheme: "live"  // "live" | "dark" | "light"
    property bool runPreviewCommands: false
    property string lastExportedQmlPath: ""
    property string lastSavedJsonPath: ""
    property string validationError: ""
    property string statusMsg: ""
    property bool statusIsErr: false

    readonly property var colorTokens: ["uiText", "uiTextDim", "uiAccent", "uiOnAccent", "uiBg", "uiCard", "uiElevated", "uiBorder", "uiSuccess", "uiWarning", "uiDanger", "transparent"]
    readonly property var fontChoices: {
        let base = [Theme.uiFontDisplay, Theme.uiFontMono];
        let installed = EditorService.installedMonoFonts || [];
        for (let i = 0; i < installed.length; i++) {
            if (base.indexOf(installed[i]) === -1) base.push(installed[i]);
        }
        return base;
    }

    function showStatus(msg, isErr) {
        statusMsg = msg || "";
        statusIsErr = !!isErr;
        if (msg) statusTimer.restart();
    }

    Timer {
        id: statusTimer
        interval: 4000
        repeat: false
        onTriggered: { weRoot.statusMsg = ""; weRoot.statusIsErr = false; }
    }

    function mutateSpec(fn) {
        let copy = JSON.parse(JSON.stringify(widgetSpec));
        fn(copy);
        widgetSpec = copy;
        StudioRouter.activeDirty = true;
    }

    function snapVal(v) {
        return Math.max(0, Math.round(v / snapStep) * snapStep);
    }

    function addElement(elType) {
        mutateSpec((sp) => {
            let els = sp.elements || [];
            let id = "el_" + (Date.now() % 100000) + "_" + els.length;
            let base = { id: id, type: elType, x: 16, y: 16, w: 128, h: 32, radius: 10, padding: 0, opacity: 1.0, borderWidth: 1, colorToken: "uiText", bgToken: "uiElevated", borderToken: "uiBorder", fontSize: 14, weight: "medium", align: "left", fontFamily: "" };
            if (elType === "clock") { base.format = "HH:mm"; base.fontSize = 24; base.weight = "bold"; base.h = 36; }
            else if (elType === "text") { base.text = "Label"; base.cmdArgs = []; base.pollMs = 5000; base.jsonField = ""; }
            else if (elType === "ring") { base.w = 64; base.h = 64; base.metric = "battery"; base.value = 0.72; base.colorToken = "uiAccent"; }
            else if (elType === "bar") { base.w = 160; base.h = 10; base.metric = "volume"; base.value = 0.65; base.colorToken = "uiAccent"; }
            else if (elType === "icon") { base.w = 32; base.h = 32; base.glyph = "\uf005"; base.fontSize = 18; base.colorToken = "uiAccent"; }
            else if (elType === "container") { base.w = 144; base.h = 72; base.bgToken = "uiElevated"; }
            els.push(base);
            sp.elements = els;
        });
        selectedElIdx = widgetSpec.elements.length - 1;
    }

    function removeSelectedElement() {
        if (selectedElIdx < 0 || selectedElIdx >= widgetSpec.elements.length) return;
        let idx = selectedElIdx;
        mutateSpec((sp) => sp.elements.splice(idx, 1));
        selectedElIdx = Math.min(idx, widgetSpec.elements.length - 1);
    }

    function updateSel(field, val) {
        if (selectedElIdx < 0) return;
        let idx = selectedElIdx;
        mutateSpec((sp) => { sp.elements[idx][field] = val; });
    }

    function cycleToken(curTok) {
        let i = colorTokens.indexOf(curTok);
        return colorTokens[(i + 1) % colorTokens.length];
    }

    function saveWidgetJson() {
        let slug = (widgetSpec.name || "custom_widget").toLowerCase().replace(/[^a-z0-9_-]+/g, "_");
        let targetP = (activePath && activePath.toLowerCase().endsWith(".widget.json"))
            ? activePath
            : (customDir + "/" + slug + ".widget.json");
        let payload = JSON.stringify(widgetSpec, null, 2) + "\n";
        saveJsonProc.targetPath = targetP;
        saveJsonProc.command = ["python3", renderScript, "--write-text", targetP, payload];
        saveJsonProc.running = false;
        saveJsonProc.running = true;
    }

    function exportStandaloneQml() {
        let qmlSrc = Validator.generateStandaloneQml(widgetSpec);
        let check = Validator.validateQmlSource(qmlSrc);
        if (!check.ok) {
            validationError = check.errors.join("; ");
            showStatus("Валидация QML провалена: " + validationError, true);
            return;
        }
        validationError = "";
        let pascal = (widgetSpec.name || "CustomWidget").replace(/[^a-zA-Z0-9]+/g, " ").trim().split(/\s+/).map(w => w.charAt(0).toUpperCase() + w.slice(1)).join("") || "CustomWidget";
        let targetP = customDir + "/" + pascal + "Widget.qml";
        exportQmlProc.targetPath = targetP;
        exportQmlProc.command = ["python3", renderScript, "--write-text", targetP, qmlSrc];
        exportQmlProc.running = false;
        exportQmlProc.running = true;
    }

    function pinCurrentWidgetToDesktop() {
        let jsonP = lastSavedJsonPath || (activePath && activePath.toLowerCase().endsWith(".widget.json") ? activePath : "");
        if (!jsonP) {
            // Save JSON first, then pin
            pinAfterSave = true;
            saveWidgetJson();
            return;
        }
        // Single locked read-modify-write inside widgets_devices.py (dedups custom_json by specPath)
        pinProc.command = [
            "python3", widgetDevicesScript, "--add-widget",
            JSON.stringify({ id: "wc_" + Date.now(), type: "custom_json", specPath: jsonP, x: 120, y: 120, scale: 1.0, opacity: 0.94, styleMode: "auto", allowCommands: weRoot.runPreviewCommands })
        ];
        pinProc.running = false;
        pinProc.running = true;
    }

    property bool pinAfterSave: false

    function initFromRouter() {
        validationError = "";
        runPreviewCommands = false;
        if (activePath && activePath.toLowerCase().endsWith(".widget.json")) {
            lastSavedJsonPath = activePath;
            specFileView.reload();
        }
    }

    onActivePathChanged: initFromRouter()
    Component.onCompleted: initFromRouter()

    FileView {
        id: specFileView
        path: (weRoot.activePath && weRoot.activePath.toLowerCase().endsWith(".widget.json")) ? weRoot.activePath : ""
        blockLoading: false
        onLoaded: {
            try {
                let d = JSON.parse((text() || "").trim() || "{}");
                if (d && Array.isArray(d.elements)) {
                    weRoot.widgetSpec = d;
                    weRoot.selectedElIdx = d.elements.length > 0 ? 0 : -1;
                    StudioRouter.activeDirty = false;
                }
            } catch (e) {}
        }
    }

    Process {
        id: saveJsonProc
        property string targetPath: ""
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let res = JSON.parse((text || "").trim() || "{}");
                    if (res.ok) {
                        StudioRouter.activeDirty = false;
                        weRoot.lastSavedJsonPath = res.path || saveJsonProc.targetPath;
                        if (StudioRouter.activePath === "") {
                            StudioRouter.activePath = weRoot.lastSavedJsonPath;
                            StudioRouter.recordRecent("WidgetEditor", weRoot.lastSavedJsonPath);
                        }
                        weRoot.showStatus("Сохранён JSON-пресет: " + StudioRouter.shortenPath(weRoot.lastSavedJsonPath), false);
                        if (weRoot.pinAfterSave) {
                            weRoot.pinAfterSave = false;
                            weRoot.pinCurrentWidgetToDesktop();
                        }
                    }
                } catch (e) {}
            }
        }
    }

    Process {
        id: exportQmlProc
        property string targetPath: ""
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let res = JSON.parse((text || "").trim() || "{}");
                    if (res.ok) {
                        weRoot.lastExportedQmlPath = res.path || exportQmlProc.targetPath;
                        weRoot.showStatus("Экспортирован QML (валидация OK): " + StudioRouter.shortenPath(weRoot.lastExportedQmlPath), false);
                    }
                } catch (e) {}
            }
        }
    }

    Process {
        id: pinProc
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let res = JSON.parse((text || "").trim() || "{}");
                    if (res.ok) {
                        Quickshell.execDetached(["qs", "ipc", "call", "widgets", "reload"]);
                        weRoot.showStatus("Виджет добавлен на рабочий стол (DesktopWidgets перезагружен)", false);
                    }
                } catch (e) {}
            }
        }
    }

    Connections {
        target: StudioRouter
        function onSaveActiveStudioRequested() {
            if (StudioRouter.activeStudioId === "WidgetEditor") weRoot.saveWidgetJson();
        }
    }

    // =========================================================================
    // MAIN UI LAYOUT
    // =========================================================================
    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        // 1. Top Toolbar
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 42
            color: Qt.alpha(Theme.uiCard, 0.68)
            Rectangle { anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom; height: 1; color: Theme.uiBorder }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10; anchors.rightMargin: 10
                spacing: 6

                WeBtn {
                    label: "Сетка: " + weRoot.snapStep + "px"
                    mono: true
                    onTriggered: weRoot.snapStep = (weRoot.snapStep === 8 ? 16 : 8)
                }

                // Live / Dark / Light Theme Preview Switcher
                Repeater {
                    model: [
                        { id: "live",  label: "Live Theme" },
                        { id: "dark",  label: "Dark" },
                        { id: "light", label: "Light" }
                    ]
                    delegate: WeBtn {
                        required property var modelData
                        label: modelData.label
                        primary: weRoot.previewTheme === modelData.id
                        onTriggered: weRoot.previewTheme = modelData.id
                    }
                }

                WeBtn {
                    label: weRoot.runPreviewCommands ? "Cmd: ON" : "Cmd: OFF (safe)"
                    primary: weRoot.runPreviewCommands
                    mono: true
                    onTriggered: weRoot.runPreviewCommands = !weRoot.runPreviewCommands
                }

                Item { Layout.fillWidth: true }

                WeBtn { label: "Сохранить JSON"; onTriggered: weRoot.saveWidgetJson() }
                WeBtn { label: "На рабочий стол"; primary: true; onTriggered: weRoot.pinCurrentWidgetToDesktop() }
                WeBtn { label: "Экспорт .qml"; onTriggered: weRoot.exportStandaloneQml() }
                WeBtn {
                    visible: weRoot.lastExportedQmlPath !== ""
                    label: "Открыть в CodeEditor"
                    onTriggered: {
                        StudioRouter.visible = false;
                        EditorService.openFile(weRoot.lastExportedQmlPath, 0);
                    }
                }
            }
        }

        // 2. Main Split: Left Palette & Layers | Center Snap Canvas | Right Property Inspector
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 0

            // LEFT PALETTE & LAYERS
            Rectangle {
                Layout.preferredWidth: 192
                Layout.fillHeight: true
                color: Qt.alpha(Theme.uiCard, 0.72)
                Rectangle { anchors.right: parent.right; anchors.top: parent.top; anchors.bottom: parent.bottom; width: 1; color: Theme.uiBorder }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 8
                    spacing: 8

                    Text { text: "ДОБАВИТЬ ЭЛЕМЕНТ"; color: Theme.uiAccent; font.family: Theme.uiFontMono; font.pixelSize: 9; font.bold: true }

                    GridLayout {
                        Layout.fillWidth: true
                        columns: 2
                        columnSpacing: 4; rowSpacing: 4
                        WeBtn { Layout.fillWidth: true; label: "Clock/Date"; onTriggered: weRoot.addElement("clock") }
                        WeBtn { Layout.fillWidth: true; label: "Text/Cmd";   onTriggered: weRoot.addElement("text") }
                        WeBtn { Layout.fillWidth: true; label: "Ring Meter"; onTriggered: weRoot.addElement("ring") }
                        WeBtn { Layout.fillWidth: true; label: "Progress";   onTriggered: weRoot.addElement("bar") }
                        WeBtn { Layout.fillWidth: true; label: "Icon/Glyph"; onTriggered: weRoot.addElement("icon") }
                        WeBtn { Layout.fillWidth: true; label: "Container";  onTriggered: weRoot.addElement("container") }
                    }

                    Text { text: "СЛОИ (" + (weRoot.widgetSpec.elements ? weRoot.widgetSpec.elements.length : 0) + ")"; color: Theme.uiAccent; font.family: Theme.uiFontMono; font.pixelSize: 9; font.bold: true }

                    ListView {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        spacing: 3
                        model: weRoot.widgetSpec.elements || []
                        delegate: Rectangle {
                            id: layRow
                            required property var modelData
                            required property int index
                            readonly property bool isSel: index === weRoot.selectedElIdx
                            width: ListView.view.width
                            height: 26
                            radius: Theme.uiRad(6)
                            color: isSel ? Qt.alpha(Theme.uiAccent, 0.22) : Qt.alpha(Theme.uiBg, 0.45)
                            border.width: isSel ? 1 : 0; border.color: Theme.uiAccent

                            RowLayout {
                                anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 6
                                Text {
                                    Layout.fillWidth: true
                                    text: (layRow.modelData.type || "el").toUpperCase() + " · " + (layRow.modelData.text || layRow.modelData.format || layRow.modelData.metric || layRow.modelData.glyph || layRow.modelData.id)
                                    color: layRow.isSel ? Theme.uiAccent : Theme.uiText
                                    font.family: Theme.uiFontMono; font.pixelSize: 9; elide: Text.ElideRight
                                }
                            }
                            MouseArea {
                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                onClicked: weRoot.selectedElIdx = layRow.index
                            }
                        }
                    }
                }
            }

            // CENTER STAGE: Desktop Backdrop + Dotted Snap Grid + Live CustomWidgetRenderer + Interactive Handles
            Rectangle {
                id: previewStage
                Layout.fillWidth: true
                Layout.fillHeight: true
                readonly property bool stageDark: weRoot.previewTheme === "live" ? Theme.uiIsDark : (weRoot.previewTheme === "dark")
                color: stageDark ? "#0b0d13" : "#e6e4de"
                clip: true

                // Subtle simulated wallpaper gradient + snap dot grid
                Canvas {
                    anchors.fill: parent
                    onPaint: {
                        let ctx = getContext("2d");
                        ctx.clearRect(0, 0, width, height);
                        let g = ctx.createLinearGradient(0, 0, width, height);
                        if (previewStage.stageDark) {
                            g.addColorStop(0, "#0d1018");
                            g.addColorStop(1, "#181525");
                        } else {
                            g.addColorStop(0, "#edeae4");
                            g.addColorStop(1, "#dfe3ec");
                        }
                        ctx.fillStyle = g;
                        ctx.fillRect(0, 0, width, height);
                        ctx.fillStyle = previewStage.stageDark ? "rgba(255,255,255,0.08)" : "rgba(0,0,0,0.08)";
                        let st = weRoot.snapStep;
                        for (let x = st; x < width; x += st * 2) {
                            for (let y = st; y < height; y += st * 2) {
                                ctx.fillRect(x, y, 1.5, 1.5);
                            }
                        }
                    }
                    Connections {
                        target: weRoot
                        function onPreviewThemeChanged() { parent.requestPaint(); }
                        function onSnapStepChanged() { parent.requestPaint(); }
                    }
                }

                // Centered Interactive Widget Frame
                Item {
                    id: widgetFrame
                    anchors.centerIn: parent
                    width: Math.max(80, Math.round(Number(weRoot.widgetSpec.width) || 288))
                    height: Math.max(60, Math.round(Number(weRoot.widgetSpec.height) || 152))

                    // Live Widget Renderer (exact same component DesktopWidgets.qml uses!)
                    CustomWidgetRenderer {
                        anchors.fill: parent
                        widgetSpec: weRoot.widgetSpec
                        previewThemeMode: weRoot.previewTheme
                        allowCommands: weRoot.runPreviewCommands
                    }

                    // Interactive Drag & Resize Selection Overlays for each element
                    Repeater {
                        model: weRoot.widgetSpec.elements || []
                        delegate: Rectangle {
                            id: elOverlay
                            required property var modelData
                            required property int index
                            readonly property bool isSel: index === weRoot.selectedElIdx

                            x: Math.round(Number(modelData.x) || 0)
                            y: Math.round(Number(modelData.y) || 0)
                            width: Math.max(16, Math.round(Number(modelData.w) || 120))
                            height: Math.max(16, Math.round(Number(modelData.h) || 32))
                            color: "transparent"
                            border.width: isSel ? 1.5 : (elM.containsMouse ? 1 : 0)
                            border.color: isSel ? Theme.uiAccent : Qt.alpha(Theme.uiAccent, 0.45)
                            z: isSel ? 20 : 10

                            MouseArea {
                                id: elM
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                                property real sx: 0
                                property real sy: 0
                                property int origX: 0
                                property int origY: 0
                                onPressed: (m) => {
                                    weRoot.selectedElIdx = elOverlay.index;
                                    let pt = mapToItem(widgetFrame, m.x, m.y);
                                    sx = pt.x; sy = pt.y;
                                    origX = elOverlay.x; origY = elOverlay.y;
                                }
                                onPositionChanged: (m) => {
                                    if (!pressed) return;
                                    let pt = mapToItem(widgetFrame, m.x, m.y);
                                    let nx = weRoot.snapVal(origX + (pt.x - sx));
                                    let ny = weRoot.snapVal(origY + (pt.y - sy));
                                    elOverlay.x = nx; elOverlay.y = ny;
                                    weRoot.mutateSpec((sp) => {
                                        sp.elements[elOverlay.index].x = nx;
                                        sp.elements[elOverlay.index].y = ny;
                                    });
                                }
                            }

                            // Bottom-right Resize Handle
                            Rectangle {
                                visible: elOverlay.isSel
                                anchors.right: parent.right; anchors.bottom: parent.bottom
                                anchors.margins: -4
                                width: 10; height: 10; radius: 3
                                color: Theme.uiAccent
                                MouseArea {
                                    anchors.fill: parent; anchors.margins: -4
                                    cursorShape: Qt.SizeFDiagCursor
                                    property real sx: 0
                                    property real sy: 0
                                    property int origW: 0
                                    property int origH: 0
                                    onPressed: (m) => {
                                        let pt = mapToItem(widgetFrame, m.x, m.y);
                                        sx = pt.x; sy = pt.y;
                                        origW = elOverlay.width; origH = elOverlay.height;
                                    }
                                    onPositionChanged: (m) => {
                                        if (!pressed) return;
                                        let pt = mapToItem(widgetFrame, m.x, m.y);
                                        let nw = Math.max(16, weRoot.snapVal(origW + (pt.x - sx)));
                                        let nh = Math.max(8, weRoot.snapVal(origH + (pt.y - sy)));
                                        weRoot.mutateSpec((sp) => {
                                            sp.elements[elOverlay.index].w = nw;
                                            sp.elements[elOverlay.index].h = nh;
                                        });
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // RIGHT PROPERTY INSPECTOR
            Rectangle {
                Layout.preferredWidth: 310
                Layout.fillHeight: true
                color: Qt.alpha(Theme.uiCard, 0.85)
                Rectangle { anchors.left: parent.left; anchors.top: parent.top; anchors.bottom: parent.bottom; width: 1; color: Theme.uiBorder }

                Flickable {
                    anchors.fill: parent
                    anchors.margins: 10
                    contentHeight: inspCol.implicitHeight + 20
                    clip: true

                    ColumnLayout {
                        id: inspCol
                        width: parent.width
                        spacing: 8

                        // Widget Canvas Properties
                        Text { text: "КАРТОЧКА ВИДЖЕТА"; color: Theme.uiAccent; font.family: Theme.uiFontMono; font.pixelSize: 10; font.bold: true }

                        InspField {
                            label: "Имя"
                            val: weRoot.widgetSpec.name || ""
                            onCommitted: (v) => weRoot.mutateSpec(sp => sp.name = v)
                        }

                        RowLayout {
                            Layout.fillWidth: true; spacing: 6
                            InspNum { label: "W"; val: weRoot.widgetSpec.width; onStepped: (d) => weRoot.mutateSpec(sp => sp.width = Math.max(96, Math.round(sp.width + d * 16))) }
                            InspNum { label: "H"; val: weRoot.widgetSpec.height; onStepped: (d) => weRoot.mutateSpec(sp => sp.height = Math.max(64, Math.round(sp.height + d * 16))) }
                            InspNum { label: "R"; val: weRoot.widgetSpec.radius; onStepped: (d) => weRoot.mutateSpec(sp => sp.radius = Math.max(0, Math.round(sp.radius + d * 2))) }
                        }

                        RowLayout {
                            Layout.fillWidth: true; spacing: 4
                            WeBtn { Layout.fillWidth: true; label: "Фон: " + (weRoot.widgetSpec.bgToken || "uiCard"); mono: true; onTriggered: weRoot.mutateSpec(sp => sp.bgToken = weRoot.cycleToken(sp.bgToken)) }
                            WeBtn { Layout.fillWidth: true; label: "Борд: " + (weRoot.widgetSpec.borderToken || "uiBorder"); mono: true; onTriggered: weRoot.mutateSpec(sp => sp.borderToken = weRoot.cycleToken(sp.borderToken)) }
                        }

                        Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.uiBorder }

                        // Selected Element Properties
                        RowLayout {
                            visible: weRoot.selectedEl !== null
                            Layout.fillWidth: true
                            Text {
                                text: "ЭЛЕМЕНТ: " + (weRoot.selectedEl ? weRoot.selectedEl.type.toUpperCase() : "")
                                color: Theme.uiAccent; font.family: Theme.uiFontMono; font.pixelSize: 10; font.bold: true
                            }
                            WeBtn {
                    label: weRoot.runPreviewCommands ? "Cmd: ON" : "Cmd: OFF (safe)"
                    primary: weRoot.runPreviewCommands
                    mono: true
                    onTriggered: weRoot.runPreviewCommands = !weRoot.runPreviewCommands
                }

                Item { Layout.fillWidth: true }
                            WeBtn { label: "Удалить"; onTriggered: weRoot.removeSelectedElement() }
                        }

                        ColumnLayout {
                            visible: weRoot.selectedEl !== null
                            Layout.fillWidth: true
                            spacing: 6

                            RowLayout {
                                Layout.fillWidth: true; spacing: 4
                                InspNum { label: "X"; val: weRoot.selectedEl ? weRoot.selectedEl.x : 0; onStepped: (d) => weRoot.updateSel("x", Math.max(0, Math.round(weRoot.selectedEl.x + d * weRoot.snapStep))) }
                                InspNum { label: "Y"; val: weRoot.selectedEl ? weRoot.selectedEl.y : 0; onStepped: (d) => weRoot.updateSel("y", Math.max(0, Math.round(weRoot.selectedEl.y + d * weRoot.snapStep))) }
                            }
                            RowLayout {
                                Layout.fillWidth: true; spacing: 4
                                InspNum { label: "W"; val: weRoot.selectedEl ? weRoot.selectedEl.w : 100; onStepped: (d) => weRoot.updateSel("w", Math.max(16, Math.round(weRoot.selectedEl.w + d * weRoot.snapStep))) }
                                InspNum { label: "H"; val: weRoot.selectedEl ? weRoot.selectedEl.h : 32; onStepped: (d) => weRoot.updateSel("h", Math.max(8, Math.round(weRoot.selectedEl.h + d * weRoot.snapStep))) }
                            }

                            RowLayout {
                                Layout.fillWidth: true; spacing: 4
                                WeBtn {
                                    Layout.fillWidth: true
                                    label: "Цвет: " + (weRoot.selectedEl ? (weRoot.selectedEl.colorToken || "uiText") : "")
                                    mono: true
                                    onTriggered: weRoot.updateSel("colorToken", weRoot.cycleToken(weRoot.selectedEl.colorToken))
                                }
                                InspNum {
                                    label: "px"
                                    val: weRoot.selectedEl ? Math.round(Number(weRoot.selectedEl.fontSize) || 14) : 14
                                    onStepped: (d) => weRoot.updateSel("fontSize", Math.max(8, Math.min(48, Math.round((weRoot.selectedEl.fontSize || 14) + d))))
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true; spacing: 4
                                WeBtn {
                                    Layout.fillWidth: true
                                    label: "Вес: " + (weRoot.selectedEl ? (weRoot.selectedEl.weight || "medium") : "")
                                    onTriggered: {
                                        const ws = ["normal", "medium", "bold"];
                                        let cur = weRoot.selectedEl.weight || "medium";
                                        weRoot.updateSel("weight", ws[(ws.indexOf(cur) + 1) % ws.length]);
                                    }
                                }
                                WeBtn {
                                    Layout.fillWidth: true
                                    label: "Выр: " + (weRoot.selectedEl ? (weRoot.selectedEl.align || "left") : "")
                                    onTriggered: {
                                        const al = ["left", "center", "right"];
                                        let cur = weRoot.selectedEl.align || "left";
                                        weRoot.updateSel("align", al[(al.indexOf(cur) + 1) % al.length]);
                                    }
                                }
                            }

                            // Installed Font Family Cycler
                            WeBtn {
                                Layout.fillWidth: true
                                label: "Шрифт: " + (weRoot.selectedEl && weRoot.selectedEl.fontFamily ? weRoot.selectedEl.fontFamily : "Theme Default")
                                mono: true
                                onTriggered: {
                                    let cur = weRoot.selectedEl.fontFamily || "";
                                    let idx = weRoot.fontChoices.indexOf(cur);
                                    weRoot.updateSel("fontFamily", weRoot.fontChoices[(idx + 1) % weRoot.fontChoices.length]);
                                }
                            }

                            // Element-specific fields
                            InspField {
                                visible: weRoot.selectedEl && weRoot.selectedEl.type === "clock"
                                label: "Формат"
                                val: weRoot.selectedEl ? (weRoot.selectedEl.format || "HH:mm") : ""
                                onCommitted: (v) => weRoot.updateSel("format", v)
                            }
                            InspField {
                                visible: weRoot.selectedEl && weRoot.selectedEl.type === "icon"
                                label: "Глиф"
                                val: weRoot.selectedEl ? (weRoot.selectedEl.glyph || "") : ""
                                onCommitted: (v) => weRoot.updateSel("glyph", v)
                            }
                            InspField {
                                visible: weRoot.selectedEl && weRoot.selectedEl.type === "text"
                                label: "Текст"
                                val: weRoot.selectedEl ? (weRoot.selectedEl.text || "") : ""
                                onCommitted: (v) => weRoot.updateSel("text", v)
                            }
                            InspField {
                                visible: weRoot.selectedEl && weRoot.selectedEl.type === "text"
                                label: "Cmd[]"
                                val: (weRoot.selectedEl && Array.isArray(weRoot.selectedEl.cmdArgs)) ? weRoot.selectedEl.cmdArgs.join(" ") : ""
                                onCommitted: (v) => {
                                    let parts = v.trim() ? v.trim().split(/\s+/) : [];
                                    weRoot.updateSel("cmdArgs", parts);
                                }
                            }
                            InspField {
                                visible: weRoot.selectedEl && weRoot.selectedEl.type === "text"
                                label: "JSON key"
                                val: weRoot.selectedEl ? (weRoot.selectedEl.jsonField || "") : ""
                                onCommitted: (v) => weRoot.updateSel("jsonField", v.trim())
                            }
                            WeBtn {
                                visible: weRoot.selectedEl && (weRoot.selectedEl.type === "ring" || weRoot.selectedEl.type === "bar")
                                Layout.fillWidth: true
                                label: "Метрика: " + (weRoot.selectedEl ? (weRoot.selectedEl.metric || "battery") : "")
                                mono: true
                                onTriggered: {
                                    const ms = ["cpu", "ram", "battery", "volume", "custom"];
                                    let cur = weRoot.selectedEl.metric || "battery";
                                    weRoot.updateSel("metric", ms[(ms.indexOf(cur) + 1) % ms.length]);
                                }
                            }
                        }

                        // Status / Validation Banner
                        Rectangle {
                            visible: weRoot.statusMsg !== "" || weRoot.validationError !== ""
                            Layout.fillWidth: true
                            Layout.preferredHeight: stTxt.implicitHeight + 12
                            radius: Theme.uiRad(7)
                            color: (weRoot.statusIsErr || weRoot.validationError !== "") ? Qt.alpha(Theme.uiDanger, 0.18) : Qt.alpha(Theme.uiSuccess, 0.18)
                            border.width: 1
                            border.color: (weRoot.statusIsErr || weRoot.validationError !== "") ? Theme.uiDanger : Theme.uiSuccess
                            Text {
                                id: stTxt
                                anchors.fill: parent; anchors.margins: 6
                                text: weRoot.validationError !== "" ? weRoot.validationError : weRoot.statusMsg
                                color: (weRoot.statusIsErr || weRoot.validationError !== "") ? Theme.uiDanger : Theme.uiSuccess
                                font.family: Theme.uiFontDisplay; font.pixelSize: 10; wrapMode: Text.WordWrap
                            }
                        }
                    }
                }
            }
        }
    }

    component InspField: RowLayout {
        id: inf
        property string label: ""
        property string val: ""
        signal committed(string newVal)
        Layout.fillWidth: true
        spacing: 6
        Text { Layout.preferredWidth: 54; text: inf.label; color: Theme.uiTextDim; font.family: Theme.uiFontMono; font.pixelSize: 9 }
        Rectangle {
            Layout.fillWidth: true; Layout.preferredHeight: 24; radius: Theme.uiRad(5)
            color: Qt.alpha(Theme.uiBg, 0.78); border.width: 1; border.color: infIn.activeFocus ? Theme.uiAccent : Theme.uiBorder
            TextInput {
                id: infIn
                anchors.fill: parent; anchors.leftMargin: 6; anchors.rightMargin: 6
                verticalAlignment: Text.AlignVCenter
                text: inf.val
                color: Theme.uiText; font.family: Theme.uiFontMono; font.pixelSize: 10; clip: true
                onEditingFinished: inf.committed(text)
            }
        }
    }

    component InspNum: Rectangle {
        id: inum
        property string label: ""
        property int val: 0
        signal stepped(int delta)
        Layout.fillWidth: true
        Layout.preferredHeight: 24
        radius: Theme.uiRad(5)
        color: Qt.alpha(Theme.uiBg, 0.72)
        border.width: 1; border.color: Theme.uiBorder
        RowLayout {
            anchors.fill: parent; anchors.leftMargin: 5; anchors.rightMargin: 4; spacing: 3
            Text { text: inum.label; color: Theme.uiTextDim; font.family: Theme.uiFontMono; font.pixelSize: 9 }
            Text { Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; text: String(inum.val); color: Theme.uiText; font.family: Theme.uiFontMono; font.pixelSize: 10; font.bold: true }
            Text { text: "−"; color: Theme.uiAccent; font.family: Theme.uiFontMono; font.pixelSize: 11; MouseArea { anchors.fill: parent; anchors.margins: -3; cursorShape: Qt.PointingHandCursor; onClicked: inum.stepped(-1) } }
            Text { text: "+"; color: Theme.uiAccent; font.family: Theme.uiFontMono; font.pixelSize: 11; MouseArea { anchors.fill: parent; anchors.margins: -3; cursorShape: Qt.PointingHandCursor; onClicked: inum.stepped(1) } }
        }
    }

    component WeBtn: Rectangle {
        id: wb
        property string label: ""
        property bool primary: false
        property bool mono: false
        signal triggered()

        Layout.preferredHeight: 24
        Layout.preferredWidth: wbTxt.implicitWidth + 12
        radius: Theme.uiRad(5)
        color: primary
               ? (wbM.containsMouse ? Qt.lighter(Theme.uiAccent, 1.08) : Theme.uiAccent)
               : (wbM.containsMouse ? Qt.alpha(Theme.uiAccent, 0.16) : Qt.alpha(Theme.uiText, 0.06))
        border.width: 1
        border.color: primary ? Theme.uiAccent : (wbM.containsMouse ? Theme.uiAccent : Theme.uiBorder)

        Text {
            id: wbTxt
            anchors.centerIn: parent
            text: wb.label
            color: wb.primary ? Theme.uiOnAccent : Theme.uiText
            font.family: wb.mono ? Theme.uiFontMono : Theme.uiFontDisplay
            font.pixelSize: 9
            font.bold: wb.primary
        }
        MouseArea {
            id: wbM
            anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
            onClicked: wb.triggered()
        }
    }
}
