pragma ComponentBehavior: Bound

// =========================================================================
// [Widget] CUSTOM WIDGET RENDERER — Renders .widget.json & Safe Custom .qml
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

    readonly property var _blockedCmdBins: ({
        "sh": true, "bash": true, "zsh": true, "fish": true, "dash": true, "ksh": true, "ash": true,
        "python": true, "python3": true, "perl": true, "ruby": true, "node": true, "php": true, "lua": true,
        "env": true, "eval": true, "exec": true, "xargs": true, "find": true, "awk": true,
        "rm": true, "dd": true, "mkfs": true, "sudo": true, "pkexec": true, "su": true, "doas": true,
        "curl": true, "wget": true, "nc": true, "ncat": true, "socat": true, "ssh": true, "scp": true,
        "chmod": true, "chown": true, "mv": true, "cp": true, "tee": true, "kill": true, "killall": true, "pkill": true
    })

    function isSafeCmdArgs(args) {
        if (!Array.isArray(args) || args.length === 0) return false;
        const rawBin = String(args[0] || "").trim();
        if (!rawBin || rawBin.indexOf("..") !== -1) return false;
        const slash = rawBin.lastIndexOf("/");
        const base = (slash >= 0 ? rawBin.slice(slash + 1) : rawBin).toLowerCase();
        if (!base || _blockedCmdBins[base]) return false;
        return true;
    }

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
    readonly property var qmlLoadedItem: qmlLoader.item

    readonly property bool hasClockElement: {
        if (!activeSpec || !Array.isArray(activeSpec.elements)) return false;
        const els = activeSpec.elements;
        for (let i = 0; i < els.length; i++) {
            if (els[i] && els[i].type === "clock") return true;
        }
        return false;
    }

    implicitWidth: activeSpec ? Math.max(80, Math.round(Number(activeSpec.width) || 280)) : (qmlLoadedItem ? qmlLoadedItem.implicitWidth : 240)
    implicitHeight: activeSpec ? Math.max(60, Math.round(Number(activeSpec.height) || 156)) : (qmlLoadedItem ? qmlLoadedItem.implicitHeight : 140)
    width: implicitWidth
    height: implicitHeight

    // Live / Forced Dark-Light Theme Token Resolver (O(1) lookup)
    readonly property bool effectiveDark: previewThemeMode === "live" ? Theme.uiIsDark : (previewThemeMode === "dark")

    readonly property var tokenMap: {
        if (previewThemeMode === "live") {
            return {
                "uiBg": Theme.uiBg, "uiCard": Theme.uiCard, "uiElevated": Theme.uiElevated,
                "uiAccent": Theme.uiAccent, "uiOnAccent": Theme.uiOnAccent,
                "uiText": Theme.uiText, "uiTextDim": Theme.uiTextDim, "uiBorder": Theme.uiBorder,
                "uiSuccess": Theme.uiSuccess, "uiWarning": Theme.uiWarning, "uiDanger": Theme.uiDanger
            };
        }
        const d = effectiveDark;
        return {
            "uiBg": d ? "#111319" : "#f5f4f0",
            "uiCard": d ? "#1a1d26" : "#ffffff",
            "uiElevated": d ? "#242836" : "#ebeae5",
            "uiAccent": Theme.uiAccent,
            "uiOnAccent": Theme.uiOnAccent,
            "uiText": d ? "#f2f3f7" : "#16171d",
            "uiTextDim": d ? "#9297a6" : "#5e6270",
            "uiBorder": d ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(0, 0, 0, 0.14),
            "uiSuccess": Theme.uiSuccess,
            "uiWarning": Theme.uiWarning,
            "uiDanger": Theme.uiDanger
        };
    }

    function resolveToken(tok: string, fallback: string): var {
        const k = tok || fallback || "uiText";
        if (k === "transparent") return "transparent";
        const v = tokenMap[k];
        return v !== undefined ? v : tokenMap["uiText"];
    }

    function metricValue(metricName: string, customVal): real {
        const m = String(metricName || "custom").toLowerCase();
        if (m === "battery") return Math.max(0, Math.min(1, (Number(SystemState.batteryPercent) || 0) / 100.0));
        if (m === "volume") return Math.max(0, Math.min(1, (Number(SystemState.volume) || 0) / 100.0));
        if (m === "ram") return Math.max(0, Math.min(1, (Number(sysStats && sysStats.memPct) || 40) / 100.0));
        if (m === "cpu") return Math.max(0, Math.min(1, (Number(sysStats && sysStats.cpuPct) || 28) / 100.0));
        return Math.max(0, Math.min(1, Number(customVal !== undefined ? customVal : 0.68)));
    }

    property date nowDate: new Date()
    Timer {
        id: clockTickTimer
        interval: 1000
        running: rendererRoot.visible && rendererRoot.hasClockElement
        repeat: true
        onTriggered: rendererRoot.nowDate = new Date()
    }

    Timer {
        id: specReloadDebounce
        interval: 50
        repeat: false
        onTriggered: specFileView.reload()
    }

    Timer {
        id: qmlReloadDebounce
        interval: 50
        repeat: false
        onTriggered: customQmlGuardFile.reload()
    }

    Component.onDestruction: {
        clockTickTimer.stop();
        specReloadDebounce.stop();
        qmlReloadDebounce.stop();
    }

    FileView {
        id: specFileView
        path: (rendererRoot.widgetSpec === null && rendererRoot.specPath !== "") ? rendererRoot.specPath : ""
        watchChanges: true
        blockLoading: false
        onFileChanged: specReloadDebounce.restart()
        onLoaded: {
            try {
                rendererRoot._loadedSpec = JSON.parse((text() || "").trim() || "{}");
            } catch (e) {
                rendererRoot._loadedSpec = null;
            }
        }
    }

    // Единые компоненты для 6 типов элементов (Loader создаёт только 1 нужный тип!)
    Component {
        id: containerElComp
        Rectangle {
            readonly property var h: parent
            readonly property var el: (h && h.el) ? h.el : ({})
            radius: Theme.uiRad(Math.round(Number(el.radius) || 10))
            color: {
                const c = rendererRoot.resolveToken(el.bgToken || "uiElevated", "uiElevated");
                return c === "transparent" ? "transparent" : Qt.alpha(c, 0.72);
            }
            border.width: Math.max(0, Math.round(Number(el.borderWidth !== undefined ? el.borderWidth : 1)))
            border.color: rendererRoot.resolveToken(el.borderToken || "uiBorder", "uiBorder")
        }
    }

    Component {
        id: clockElComp
        Text {
            readonly property var h: parent
            readonly property var el: (h && h.el) ? h.el : ({})
            anchors.margins: Math.round(Number(el.padding) || 0)
            text: Qt.formatDateTime(rendererRoot.nowDate, String(el.format || "HH:mm"))
            textFormat: Text.PlainText
            renderType: Text.QtRendering
            color: rendererRoot.resolveToken(el.colorToken || "uiText", "uiText")
            horizontalAlignment: h ? h.hAlign : Text.AlignLeft
            verticalAlignment: Text.AlignVCenter
            font.family: h ? h.fam : Theme.uiFontDisplay
            font.pixelSize: h ? h.fsInt : 14
            font.weight: h ? h.fWeight : Font.Normal
        }
    }

    Component {
        id: iconElComp
        Text {
            readonly property var h: parent
            readonly property var el: (h && h.el) ? h.el : ({})
            text: String(el.glyph || "\uf013")
            textFormat: Text.PlainText
            renderType: Text.QtRendering
            color: rendererRoot.resolveToken(el.colorToken || "uiAccent", "uiAccent")
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            font.family: Theme.uiFontMono
            font.pixelSize: h ? h.fsInt : 14
        }
    }

    Component {
        id: textElComp
        Text {
            id: dynText
            readonly property var h: parent
            readonly property var el: (h && h.el) ? h.el : ({})
            anchors.margins: Math.round(Number(el.padding) || 0)
            property string polledVal: ""
            readonly property bool hasCmd: Array.isArray(el.cmdArgs) && el.cmdArgs.length > 0
            readonly property bool cmdSafe: hasCmd && rendererRoot.isSafeCmdArgs(el.cmdArgs)
            text: polledVal !== "" ? polledVal : (hasCmd && (!rendererRoot.allowCommands || !cmdSafe) ? String(el.text || (!cmdSafe ? "[cmd blocked]" : "[cmd disabled]")) : String(el.text || "Text"))
            textFormat: Text.PlainText
            renderType: Text.QtRendering
            color: rendererRoot.resolveToken(el.colorToken || "uiText", "uiText")
            horizontalAlignment: h ? h.hAlign : Text.AlignLeft
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
            font.family: h ? h.fam : Theme.uiFontDisplay
            font.pixelSize: h ? h.fsInt : 14
            font.weight: h ? h.fWeight : Font.Normal

            Loader {
                active: rendererRoot.allowCommands && dynText.cmdSafe
                sourceComponent: Component {
                    Item {
                        Process {
                            id: textPollProc
                            command: dynText.el.cmdArgs || ["true"]
                            stdout: StdioCollector {
                                onStreamFinished: {
                                    const raw = (text || "").trim();
                                    if (!raw) return;
                                    const jf = String(dynText.el.jsonField || "").trim();
                                    if (jf !== "") {
                                        try {
                                            const obj = JSON.parse(raw);
                                            if (obj && obj[jf] !== undefined) { dynText.polledVal = String(obj[jf]); return; }
                                        } catch (e) {}
                                    }
                                    dynText.polledVal = raw.split("\n")[0];
                                }
                            }
                        }
                        Timer {
                            running: rendererRoot.visible
                            interval: Math.max(1000, Math.round(Number(dynText.el.pollMs) || 5000))
                            repeat: true
                            triggeredOnStart: true
                            onTriggered: {
                                textPollProc.running = false;
                                textPollProc.running = true;
                            }
                        }
                    }
                }
            }
        }
    }

    Component {
        id: barElComp
        Rectangle {
            readonly property var h: parent
            readonly property var el: (h && h.el) ? h.el : ({})
            radius: Math.max(2, Math.round(height * 0.5))
            color: Qt.alpha(rendererRoot.resolveToken("uiText", "uiText"), 0.14)
            Rectangle {
                readonly property real prog: rendererRoot.metricValue(parent.el.metric, parent.el.value)
                width: Math.round(parent.width * prog)
                height: parent.height
                radius: parent.radius
                color: rendererRoot.resolveToken(parent.el.colorToken || "uiAccent", "uiAccent")
            }
        }
    }

    Component {
        id: ringElComp
        Canvas {
            id: ringCanvas
            readonly property var h: parent
            readonly property var el: (h && h.el) ? h.el : ({})
            readonly property real prog: rendererRoot.metricValue(el.metric, el.value)
            readonly property color ringCol: rendererRoot.resolveToken(el.colorToken || "uiAccent", "uiAccent")
            readonly property color trackCol: Qt.alpha(rendererRoot.resolveToken("uiText", "uiText"), 0.14)
            renderStrategy: Canvas.Cooperative
            onProgChanged: requestPaint()
            onRingColChanged: requestPaint()
            onTrackColChanged: requestPaint()
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            onPaint: {
                if (!visible || width <= 0 || height <= 0) return;
                const ctx = getContext("2d");
                ctx.clearRect(0, 0, width, height);
                const cx = width * 0.5, cy = height * 0.5;
                const r = Math.max(4, Math.min(cx, cy) - 5);
                ctx.lineWidth = 5;
                ctx.lineCap = "round";
                ctx.strokeStyle = trackCol.toString();
                ctx.beginPath();
                ctx.arc(cx, cy, r, 0, 6.2831853);
                ctx.stroke();
                ctx.strokeStyle = ringCol.toString();
                ctx.beginPath();
                ctx.arc(cx, cy, r, -1.5707963, -1.5707963 + 6.2831853 * prog);
                ctx.stroke();
            }
            Text {
                anchors.centerIn: parent
                text: Math.round(ringCanvas.prog * 100) + "%"
                textFormat: Text.PlainText
                renderType: Text.QtRendering
                color: rendererRoot.resolveToken("uiText", "uiText")
                font.family: Theme.uiFontMono
                font.pixelSize: Math.max(9, Math.round(Math.min(ringCanvas.width, ringCanvas.height) * 0.24))
                font.bold: true
            }
        }
    }

    function compForElType(t: string): Component {
        switch (t) {
            case "container": return containerElComp;
            case "clock":     return clockElComp;
            case "icon":      return iconElComp;
            case "text":      return textElComp;
            case "bar":       return barElComp;
            case "ring":      return ringElComp;
            default:          return null;
        }
    }

    // --- 1. JSON PRESET RENDERER (*.widget.json) ---
    Rectangle {
        visible: rendererRoot.activeSpec !== null
        anchors.fill: parent
        readonly property var sp: rendererRoot.activeSpec || ({})
        radius: Theme.uiRad(Math.round(Number(sp.radius !== undefined ? sp.radius : 18)))
        color: {
            const bg = rendererRoot.resolveToken(sp.bgToken || "uiCard", "uiCard");
            const op = Math.max(0.05, Math.min(1.0, Number(sp.opacity !== undefined ? sp.opacity : rendererRoot.surfaceOpacity)));
            return bg === "transparent" ? "transparent" : Qt.alpha(bg, op);
        }
        border.width: Math.max(0, Math.round(Number(sp.borderWidth !== undefined ? sp.borderWidth : 1)))
        border.color: rendererRoot.resolveToken(sp.borderToken || "uiBorder", "uiBorder")
        clip: true

        Repeater {
            model: (rendererRoot.activeSpec && Array.isArray(rendererRoot.activeSpec.elements)) ? rendererRoot.activeSpec.elements : []
            delegate: Loader {
                required property var modelData
                readonly property var el: modelData || ({})
                readonly property int fsInt: Math.max(8, Math.round(Number(el.fontSize) || 14))
                readonly property int hAlign: el.align === "center" ? Text.AlignHCenter : (el.align === "right" ? Text.AlignRight : Text.AlignLeft)
                readonly property int fWeight: el.weight === "bold" ? Font.Bold : (el.weight === "medium" ? Font.Medium : Font.Normal)
                readonly property string fam: el.fontFamily ? String(el.fontFamily) : (el.type === "icon" ? Theme.uiFontMono : Theme.uiFontDisplay)

                x: Math.round(Number(el.x) || 0)
                y: Math.round(Number(el.y) || 0)
                width: Math.max(16, Math.round(Number(el.w) || 120))
                height: Math.max(16, Math.round(Number(el.h) || 32))
                opacity: Math.max(0.05, Math.min(1.0, Number(el.opacity !== undefined ? el.opacity : 1.0)))
                sourceComponent: rendererRoot.compForElType(String(el.type || ""))
            }
        }
    }

    // --- 2. SAFE STANDALONE QML LOADER ---
    FileView {
        id: customQmlGuardFile
        path: (rendererRoot.activeSpec === null && rendererRoot.qmlFilePath !== "") ? rendererRoot.qmlFilePath : ""
        watchChanges: true
        blockLoading: false
        onFileChanged: qmlReloadDebounce.restart()
        onLoadFailed: {
            rendererRoot._qmlValidated = false;
            rendererRoot._validatedQmlPath = "";
            rendererRoot._qmlRejectReason = "Не удалось прочитать QML-файл виджета";
        }
        onLoaded: {
            const p = String(rendererRoot.qmlFilePath || "");
            if (/^[a-zA-Z]+:\/\//.test(p) || !p.toLowerCase().endsWith(".qml") || p.indexOf("..") !== -1) {
                rendererRoot._qmlValidated = false;
                rendererRoot._validatedQmlPath = "";
                rendererRoot._qmlRejectReason = "Заблокирован небезопасный путь к QML";
                return;
            }
            const res = Validator.validateQmlSource(text() || "");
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
            textFormat: Text.PlainText
            renderType: Text.QtRendering
            color: Theme.uiDanger
            font.family: Theme.uiFontMono
            font.pixelSize: 10
            wrapMode: Text.WordWrap
        }
    }
}
