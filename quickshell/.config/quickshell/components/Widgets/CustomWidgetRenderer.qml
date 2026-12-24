// =========================================================================
// [Widget] CUSTOM WIDGET RENDERER — Renders .widget.json & Safe Custom .qml
// - Shared by DesktopWidgets.qml (live desktop) AND WidgetEditorView (preview)
// - Semantic Theme.qml token resolver with live Dark / Light preview override
// - Safe Loader guard for custom QML files (displays error card, never crashes)
// =========================================================================
import QtQuick
import Quickshell
import Quickshell.Io
import "../../theme"
import "../../services"
import "../Studios/WidgetQmlValidator.js" as Validator

Item {
    id: rendererRoot

    property var widgetSpec: null
    property string specPath: ""
    property string qmlFilePath: ""
    property bool allowCommands: false
    property string previewThemeMode: "live" // "live" | "dark" | "light"
    property var sysStats: ({ memPct: 42, diskPct: 35 })
    property real surfaceOpacity: 0.94

    property bool _qmlValidated: false
    property string _qmlRejectReason: ""
    property string _validatedQmlPath: ""
    onQmlFilePathChanged: {
        _qmlValidated = false;
        _qmlRejectReason = "";
        _validatedQmlPath = "";
    }

    property var _loadedSpec: null
    readonly property var activeSpec: widgetSpec !== null ? widgetSpec : _loadedSpec

    implicitWidth: activeSpec ? Math.max(80, Math.round(Number(activeSpec.width) || 280)) : (qmlLoader.item ? qmlLoader.item.implicitWidth : 240)
    implicitHeight: activeSpec ? Math.max(60, Math.round(Number(activeSpec.height) || 156)) : (qmlLoader.item ? qmlLoader.item.implicitHeight : 140)
    width: implicitWidth
    height: implicitHeight

    // Live / Forced Dark-Light Theme Token Resolver
    readonly property bool effectiveDark: previewThemeMode === "live" ? Theme.uiIsDark : (previewThemeMode === "dark")

    function resolveToken(tok, fallback) {
        let k = tok || fallback || "uiText";
        if (k === "transparent") return "transparent";
        if (previewThemeMode === "live") {
            switch (k) {
                case "uiBg":       return Theme.uiBg;
                case "uiCard":     return Theme.uiCard;
                case "uiElevated": return Theme.uiElevated;
                case "uiAccent":   return Theme.uiAccent;
                case "uiOnAccent": return Theme.uiOnAccent;
                case "uiText":     return Theme.uiText;
                case "uiTextDim":  return Theme.uiTextDim;
                case "uiBorder":   return Theme.uiBorder;
                case "uiSuccess":  return Theme.uiSuccess;
                case "uiWarning":  return Theme.uiWarning;
                case "uiDanger":   return Theme.uiDanger;
                default:           return Theme.uiText;
            }
        }
        // Forced Dark / Light preview inside WidgetEditor using current accent hue
        let d = effectiveDark;
        switch (k) {
            case "uiBg":       return d ? "#111319" : "#f5f4f0";
            case "uiCard":     return d ? "#1a1d26" : "#ffffff";
            case "uiElevated": return d ? "#242836" : "#ebeae5";
            case "uiAccent":   return Theme.uiAccent;
            case "uiOnAccent": return Theme.uiOnAccent;
            case "uiText":     return d ? "#f2f3f7" : "#16171d";
            case "uiTextDim":  return d ? "#9297a6" : "#5e6270";
            case "uiBorder":   return d ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(0, 0, 0, 0.14);
            case "uiSuccess":  return Theme.uiSuccess;
            case "uiWarning":  return Theme.uiWarning;
            case "uiDanger":   return Theme.uiDanger;
            default:           return d ? "#f2f3f7" : "#16171d";
        }
    }

    function metricValue(metricName, customVal) {
        let m = String(metricName || "custom").toLowerCase();
        if (m === "battery") return Math.max(0, Math.min(1, (Number(SystemState.batteryPercent) || 0) / 100.0));
        if (m === "volume") return Math.max(0, Math.min(1, (Number(SystemState.volume) || 0) / 100.0));
        if (m === "ram") return Math.max(0, Math.min(1, (Number(sysStats && sysStats.memPct) || 40) / 100.0));
        if (m === "cpu") return Math.max(0, Math.min(1, (Number(sysStats && sysStats.cpuPct) || 28) / 100.0));
        return Math.max(0, Math.min(1, Number(customVal !== undefined ? customVal : 0.68)));
    }

    property date nowDate: new Date()
    Timer {
        interval: 1000
        running: rendererRoot.visible && rendererRoot.activeSpec !== null
        repeat: true
        onTriggered: rendererRoot.nowDate = new Date()
    }

    // Async JSON loader when specPath is provided (for DesktopWidgets.qml)
    FileView {
        id: specFileView
        path: (rendererRoot.widgetSpec === null && rendererRoot.specPath !== "") ? rendererRoot.specPath : ""
        watchChanges: true
        blockLoading: false
        onFileChanged: reload()
        onLoaded: {
            try {
                rendererRoot._loadedSpec = JSON.parse((text() || "").trim() || "{}");
            } catch (e) {
                rendererRoot._loadedSpec = null;
            }
        }
    }

    // --- 1. JSON PRESET RENDERER (*.widget.json) ---
    Rectangle {
        visible: rendererRoot.activeSpec !== null
        anchors.fill: parent
        readonly property var sp: rendererRoot.activeSpec || ({})
        radius: Theme.uiRad(Math.round(Number(sp.radius !== undefined ? sp.radius : 18)))
        color: {
            let bg = rendererRoot.resolveToken(sp.bgToken || "uiCard", "uiCard");
            let op = Math.max(0.05, Math.min(1.0, Number(sp.opacity !== undefined ? sp.opacity : rendererRoot.surfaceOpacity)));
            return bg === "transparent" ? "transparent" : Qt.alpha(bg, op);
        }
        border.width: Math.max(0, Math.round(Number(sp.borderWidth !== undefined ? sp.borderWidth : 1)))
        border.color: rendererRoot.resolveToken(sp.borderToken || "uiBorder", "uiBorder")
        clip: true

        Repeater {
            model: (rendererRoot.activeSpec && Array.isArray(rendererRoot.activeSpec.elements)) ? rendererRoot.activeSpec.elements : []
            delegate: Item {
                id: elWrap
                required property var modelData
                readonly property var el: modelData
                readonly property int fsInt: Math.max(8, Math.round(Number(el.fontSize) || 14))
                readonly property int hAlign: el.align === "center" ? Text.AlignHCenter : (el.align === "right" ? Text.AlignRight : Text.AlignLeft)
                readonly property int fWeight: el.weight === "bold" ? Font.Bold : (el.weight === "medium" ? Font.Medium : Font.Normal)
                readonly property string fam: el.fontFamily ? String(el.fontFamily) : (el.type === "icon" ? Theme.uiFontMono : Theme.uiFontDisplay)

                x: Math.round(Number(el.x) || 0)
                y: Math.round(Number(el.y) || 0)
                width: Math.max(16, Math.round(Number(el.w) || 120))
                height: Math.max(16, Math.round(Number(el.h) || 32))
                opacity: Math.max(0.05, Math.min(1.0, Number(el.opacity !== undefined ? el.opacity : 1.0)))

                // Container / Group
                Rectangle {
                    visible: elWrap.el.type === "container"
                    anchors.fill: parent
                    radius: Theme.uiRad(Math.round(Number(elWrap.el.radius) || 10))
                    color: {
                        let c = rendererRoot.resolveToken(elWrap.el.bgToken || "uiElevated", "uiElevated");
                        return c === "transparent" ? "transparent" : Qt.alpha(c, 0.72);
                    }
                    border.width: Math.max(0, Math.round(Number(elWrap.el.borderWidth !== undefined ? elWrap.el.borderWidth : 1)))
                    border.color: rendererRoot.resolveToken(elWrap.el.borderToken || "uiBorder", "uiBorder")
                }

                // Clock / Date
                Text {
                    visible: elWrap.el.type === "clock"
                    anchors.fill: parent
                    anchors.margins: Math.round(Number(elWrap.el.padding) || 0)
                    text: Qt.formatDateTime(rendererRoot.nowDate, String(elWrap.el.format || "HH:mm"))
                    color: rendererRoot.resolveToken(elWrap.el.colorToken || "uiText", "uiText")
                    horizontalAlignment: elWrap.hAlign
                    verticalAlignment: Text.AlignVCenter
                    font.family: elWrap.fam
                    font.pixelSize: elWrap.fsInt
                    font.weight: elWrap.fWeight
                }

                // Icon / Glyph
                Text {
                    visible: elWrap.el.type === "icon"
                    anchors.fill: parent
                    text: String(elWrap.el.glyph || "\uf013")
                    color: rendererRoot.resolveToken(elWrap.el.colorToken || "uiAccent", "uiAccent")
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    font.family: Theme.uiFontMono
                    font.pixelSize: elWrap.fsInt
                }

                // Static Text OR Safe Command-Array Polling Text
                Text {
                    id: dynText
                    visible: elWrap.el.type === "text"
                    anchors.fill: parent
                    anchors.margins: Math.round(Number(elWrap.el.padding) || 0)
                    property string polledVal: ""
                    text: polledVal !== "" ? polledVal : (hasCmd && !rendererRoot.allowCommands ? String(elWrap.el.text || "[cmd disabled]") : String(elWrap.el.text || "Text"))
                    color: rendererRoot.resolveToken(elWrap.el.colorToken || "uiText", "uiText")
                    horizontalAlignment: elWrap.hAlign
                    verticalAlignment: Text.AlignVCenter
                    elide: Text.ElideRight
                    font.family: elWrap.fam
                    font.pixelSize: elWrap.fsInt
                    font.weight: elWrap.fWeight

                    readonly property bool hasCmd: elWrap.el.type === "text" && Array.isArray(elWrap.el.cmdArgs) && elWrap.el.cmdArgs.length > 0
                    Process {
                        id: textPollProc
                        command: (rendererRoot.allowCommands && dynText.hasCmd) ? elWrap.el.cmdArgs : ["true"]
                        stdout: StdioCollector {
                            onStreamFinished: {
                                let raw = (text || "").trim();
                                if (!raw) return;
                                let jf = String(elWrap.el.jsonField || "").trim();
                                if (jf !== "") {
                                    try {
                                        let obj = JSON.parse(raw);
                                        if (obj && obj[jf] !== undefined) { dynText.polledVal = String(obj[jf]); return; }
                                    } catch (e) {}
                                }
                                dynText.polledVal = raw.split("\n")[0];
                            }
                        }
                    }
                    Timer {
                        running: rendererRoot.allowCommands && dynText.hasCmd && rendererRoot.visible
                        interval: Math.max(1000, Math.round(Number(elWrap.el.pollMs) || 5000))
                        repeat: true
                        triggeredOnStart: true
                        onTriggered: {
                            textPollProc.running = false;
                            textPollProc.running = true;
                        }
                    }
                }

                // Progress Bar
                Rectangle {
                    visible: elWrap.el.type === "bar"
                    anchors.fill: parent
                    radius: Math.max(2, Math.round(height / 2))
                    color: Qt.alpha(rendererRoot.resolveToken("uiText", "uiText"), 0.14)
                    Rectangle {
                        readonly property real prog: rendererRoot.metricValue(elWrap.el.metric, elWrap.el.value)
                        width: Math.round(parent.width * prog)
                        height: parent.height
                        radius: parent.radius
                        color: rendererRoot.resolveToken(elWrap.el.colorToken || "uiAccent", "uiAccent")
                    }
                }

                // Ring / Arc Meter
                Canvas {
                    id: ringCanvas
                    visible: elWrap.el.type === "ring"
                    anchors.fill: parent
                    readonly property real prog: rendererRoot.metricValue(elWrap.el.metric, elWrap.el.value)
                    readonly property color ringCol: rendererRoot.resolveToken(elWrap.el.colorToken || "uiAccent", "uiAccent")
                    readonly property color trackCol: Qt.alpha(rendererRoot.resolveToken("uiText", "uiText"), 0.14)
                    onProgChanged: requestPaint()
                    onRingColChanged: requestPaint()
                    onTrackColChanged: requestPaint()
                    onWidthChanged: requestPaint()
                    onHeightChanged: requestPaint()
                    onPaint: {
                        let ctx = getContext("2d");
                        ctx.clearRect(0, 0, width, height);
                        let cx = width * 0.5;
                        let cy = height * 0.5;
                        let r = Math.max(4, Math.min(cx, cy) - 5);
                        ctx.lineWidth = 5;
                        ctx.lineCap = "round";
                        ctx.strokeStyle = trackCol.toString();
                        ctx.beginPath();
                        ctx.arc(cx, cy, r, 0, Math.PI * 2);
                        ctx.stroke();
                        ctx.strokeStyle = ringCol.toString();
                        ctx.beginPath();
                        ctx.arc(cx, cy, r, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * prog);
                        ctx.stroke();
                    }
                    Text {
                        anchors.centerIn: parent
                        text: Math.round(ringCanvas.prog * 100) + "%"
                        color: rendererRoot.resolveToken("uiText", "uiText")
                        font.family: Theme.uiFontMono
                        font.pixelSize: Math.max(9, Math.round(Math.min(parent.width, parent.height) * 0.24))
                        font.bold: true
                    }
                }
            }
        }
    }

    // --- 2. SAFE STANDALONE QML LOADER (Validated before load; never crashes Quickshell!) ---
    FileView {
        id: customQmlGuardFile
        path: (rendererRoot.activeSpec === null && rendererRoot.qmlFilePath !== "") ? rendererRoot.qmlFilePath : ""
        watchChanges: true
        blockLoading: false
        onFileChanged: reload()
        onLoaded: {
            let p = String(rendererRoot.qmlFilePath || "");
            if (/^[a-zA-Z]+:\/\//.test(p) || !p.toLowerCase().endsWith(".qml") || p.indexOf("..") !== -1) {
                rendererRoot._qmlValidated = false;
                rendererRoot._validatedQmlPath = "";
                rendererRoot._qmlRejectReason = "Заблокирован небезопасный путь к QML";
                return;
            }
            let res = Validator.validateQmlSource(text() || "");
            if (res && res.ok) {
                rendererRoot._validatedQmlPath = p;
                rendererRoot._qmlRejectReason = "";
                rendererRoot._qmlValidated = true;
            } else {
                rendererRoot._qmlValidated = false;
                rendererRoot._validatedQmlPath = "";
                rendererRoot._qmlRejectReason = (res && Array.isArray(res.errors) && res.errors.length > 0)
                    ? res.errors.join("\n")
                    : "Валидация QML не пройдена";
            }
        }
    }

    Loader {
        id: qmlLoader
        visible: rendererRoot.activeSpec === null && rendererRoot._qmlValidated && rendererRoot._validatedQmlPath !== ""
        active: visible
        source: active ? ("file://" + rendererRoot._validatedQmlPath) : ""
    }

    // Inline Safe Error Fallback Card when custom QML fails validation or loading
    Rectangle {
        visible: (qmlLoader.active && qmlLoader.status === Loader.Error) || (rendererRoot.activeSpec === null && rendererRoot._qmlRejectReason !== "")
        anchors.fill: parent
        radius: Theme.uiRad(14)
        color: Qt.alpha(Theme.uiDanger, 0.20)
        border.width: 1
        border.color: Theme.uiDanger
        Text {
            anchors.fill: parent
            anchors.margins: 10
            text: "Ошибка кастомного QML-виджета:\n" + (rendererRoot._qmlRejectReason !== "" ? rendererRoot._qmlRejectReason : (qmlLoader.sourceComponent ? "" : "Loader.Error"))
            color: Theme.uiDanger
            font.family: Theme.uiFontMono
            font.pixelSize: 10
            wrapMode: Text.WordWrap
        }
    }
}
