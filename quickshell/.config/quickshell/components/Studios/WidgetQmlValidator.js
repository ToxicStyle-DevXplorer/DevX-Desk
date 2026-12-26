.pragma library

// =========================================================================
// [Validator & Codegen] DEVX WIDGET QML VALIDATOR & GENERATOR
// - Validates generated/edited QML before loading into DesktopWidgets Loader:
//     * Balanced {}, [], () outside strings and comments
//     * Zero fractional font.pixelSize (rejects float literals & unrounded math)
//     * Basic QML structure check
// - Generates clean, Theme-bound standalone QML widgets from .widget.json
// =========================================================================

var _RE_IMPORT_QTQUICK = /\bimport\s+QtQuick\b/;
var _RE_IMP = /(?:^|[;\n{}])\s*import\s+([^;\n{}]+)/g;
var _RE_AS = /\s+as\s+[A-Za-z_][A-Za-z0-9_]*$/;
var _RE_QUOTED = /^(['"])([^'"]+)\1$/;
var _RE_MOD = /^([A-Za-z_][A-Za-z0-9_.]*)(?:\s+\d+(?:\.\d+)?)?$/;
var _RE_PS = /\bpixelSize\s*:\s*([^;\n}]+)/g;
var _RE_FLOAT = /\b\d+\.\d+\b/;
var _ALLOWED_MODULES = {
    "QtQuick": true,
    "QtQuick.Layouts": true,
    "QtQuick.Shapes": true,
    "QtQuick.Effects": true
};
var _DENY_CHECKS = [
    { re: /\bimport\s+Quickshell(?:\.[A-Za-z0-9_]+)*/i, label: "Запрещённый import Quickshell" },
    { re: /\b(Process|FileView|Socket|IpcHandler|ShellRoot|PanelWindow|FloatingWindow|Quickshell|XMLHttpRequest|WebSocket|WorkerScript|Loader)\b/, label: "Запрещённый тип/объект QML" },
    { re: /\bexecDetached\b/, label: "Запрещён вызов execDetached" },
    { re: /\bopenUrlExternally\b/, label: "Запрещён вызов openUrlExternally" },
    { re: /\bfetch\s*\(/, label: "Запрещён вызов fetch()" },
    { re: /\bQt\.(createQmlObject|createComponent|openUrlExternally|quit|exit)\b/, label: "Запрещён опасный вызов Qt.*" },
    { re: /\beval\b/, label: "Запрещён вызов eval" },
    { re: /\bFunction\s*\(/, label: "Запрещён конструктор Function()" }
];
var _TOKEN_MAP = {
    uiBg: "Theme.uiBg",
    uiCard: "Theme.uiCard",
    uiElevated: "Theme.uiElevated",
    uiAccent: "Theme.uiAccent",
    uiOnAccent: "Theme.uiOnAccent",
    uiText: "Theme.uiText",
    uiTextDim: "Theme.uiTextDim",
    uiBorder: "Theme.uiBorder",
    uiSuccess: "Theme.uiSuccess",
    uiWarning: "Theme.uiWarning",
    uiDanger: "Theme.uiDanger",
    transparent: "\"transparent\""
};

function validateQmlSource(src) {
    var errors = [];
    var code = String(src || "");
    if (!code.trim()) {
        return { ok: false, errors: ["Пустой QML-файл"] };
    }
    if (!_RE_IMPORT_QTQUICK.test(code)) {
        errors.push("Отсутствует 'import QtQuick'");
    }

    // 1. Strip strings & comments while checking delimiter balance
    var stack = [];
    var pairs = { "{": "}", "[": "]", "(": ")" };
    var closers = { "}": "{", "]": "[", ")": "(" };
    var inLineComment = false;
    var inBlockComment = false;
    var inStr = "";
    var lineNo = 1;
    var hasBrace = false;
    var noComments = "";
    var noCommentsNoStrings = "";

    for (var i = 0; i < code.length; i++) {
        var ch = code.charAt(i);
        var nxt = (i + 1 < code.length) ? code.charAt(i + 1) : "";

        if (ch === "\n") {
            lineNo++;
            inLineComment = false;
            noComments += "\n";
            noCommentsNoStrings += "\n";
            continue;
        }
        if (inLineComment) continue;
        if (inBlockComment) {
            if (ch === "*" && nxt === "/") { inBlockComment = false; i++; }
            continue;
        }
        if (inStr !== "") {
            noComments += ch;
            if (ch === "\\") {
                if (i + 1 < code.length) noComments += code.charAt(i + 1);
                i++;
                continue;
            }
            if (ch === inStr) {
                inStr = "";
                noCommentsNoStrings += "\"\"";
            }
            continue;
        }
        if (ch === "/" && nxt === "/") { inLineComment = true; i++; continue; }
        if (ch === "/" && nxt === "*") { inBlockComment = true; i++; continue; }
        if (ch === "\"" || ch === "'") { inStr = ch; noComments += ch; continue; }

        noComments += ch;
        noCommentsNoStrings += ch;

        if (pairs[ch]) {
            if (ch === "{") hasBrace = true;
            stack.push({ ch: ch, line: lineNo });
        } else if (closers[ch]) {
            if (stack.length === 0 || stack[stack.length - 1].ch !== closers[ch]) {
                errors.push("Несбалансированная скобка '" + ch + "' на строке " + lineNo);
            } else {
                stack.pop();
            }
        }
    }

    if (inStr !== "") errors.push("Незакрытая строковая константа");
    if (inBlockComment) errors.push("Незакрытый блочный комментарий /* */");
    if (stack.length > 0) {
        var top = stack[stack.length - 1];
        errors.push("Незакрытая скобка '" + top.ch + "' (открыта на строке " + top.line + ")");
    }
    if (!hasBrace) errors.push("Отсутствует корневой QML-блок { ... }");

    // 2. Strict import allowlist (parsed from comment-stripped code; forbids ../ and Quickshell.Io)
    _RE_IMP.lastIndex = 0;
    var impM;
    while ((impM = _RE_IMP.exec(noComments)) !== null) {
        var spec = impM[1].trim();
        var withoutAs = spec.replace(_RE_AS, "").trim();
        if (withoutAs.indexOf("../") !== -1 || withoutAs.indexOf("..\\") !== -1) {
            errors.push("Запрещён относительный path-traversal '../' в import: " + spec);
            continue;
        }
        var qm = _RE_QUOTED.exec(withoutAs);
        if (qm) {
            errors.push("Запрещённый import пути: " + spec);
        } else {
            var mm = _RE_MOD.exec(withoutAs);
            if (!mm || !_ALLOWED_MODULES[mm[1]]) {
                errors.push("Запрещённый import модуля: " + spec);
            }
        }
    }

    // 3. Dangerous API / type denylist (checked outside strings & comments)
    for (var di = 0; di < _DENY_CHECKS.length; di++) {
        var dm = _DENY_CHECKS[di].re.exec(noCommentsNoStrings);
        if (dm) {
            errors.push(_DENY_CHECKS[di].label + ": " + dm[0]);
        }
    }

    // 4. Strictly reject fractional pixelSize literals or unrounded division expressions
    //    Matches both `font.pixelSize: ...` and `font { pixelSize: ... }`
    var psLines = noCommentsNoStrings.split("\n");
    for (var li = 0; li < psLines.length; li++) {
        var ln = psLines[li];
        _RE_PS.lastIndex = 0;
        var m;
        while ((m = _RE_PS.exec(ln)) !== null) {
            var expr = m[1].trim();
            var hasRounded = expr.indexOf("Math.round") !== -1 || expr.indexOf("Math.floor") !== -1 || expr.indexOf("Math.ceil") !== -1;
            if (!hasRounded && (_RE_FLOAT.test(expr) || expr.indexOf("/") !== -1)) {
                errors.push("Дробный pixelSize на строке " + (li + 1) + ": " + expr + " (оберните в Math.round или используйте целое число)");
            }
        }
    }

    return { ok: errors.length === 0, errors: errors };
}

function tokenExpr(tok, fallback) {
    return _TOKEN_MAP[tok] || _TOKEN_MAP[fallback] || "Theme.uiText";
}

function escStr(s) {
    return JSON.stringify(String(s || ""));
}

function generateStandaloneQml(spec) {
    var s = spec || {};
    var w = Math.max(80, Math.round(Number(s.width) || 280));
    var h = Math.max(60, Math.round(Number(s.height) || 156));
    var rad = Math.max(0, Math.round(Number(s.radius) || 18));
    var op = Math.max(0.1, Math.min(1.0, Number(s.opacity !== undefined ? s.opacity : 0.94)));
    var bgExpr = tokenExpr(s.bgToken || "uiCard", "uiCard");
    var bdExpr = tokenExpr(s.borderToken || "uiBorder", "uiBorder");
    var bdW = Math.max(0, Math.round(Number(s.borderWidth !== undefined ? s.borderWidth : 1)));
    var elems = Array.isArray(s.elements) ? s.elements : [];

    var needsClock = elems.some(function(e) { return e.type === "clock"; });

    var out = [];
    out.push("// Generated by DevX WidgetEditor — Theme-bound standalone QML widget");
    out.push("import QtQuick");
    out.push("import \"../../../theme\"");
    out.push("import \"../../../services\"");
    out.push("");
    out.push("Rectangle {");
    out.push("    id: customRoot");
    out.push("    implicitWidth: " + w);
    out.push("    implicitHeight: " + h);
    out.push("    width: implicitWidth");
    out.push("    height: implicitHeight");
    out.push("    radius: Theme.uiRad(" + rad + ")");
    out.push("    color: Qt.alpha(" + bgExpr + ", " + op.toFixed(2) + ")");
    out.push("    border.width: " + bdW);
    out.push("    border.color: " + bdExpr);
    out.push("    clip: true");
    out.push("");

    if (needsClock) {
        out.push("    property date nowDate: new Date()");
        out.push("    Timer { interval: 1000; running: true; repeat: true; onTriggered: customRoot.nowDate = new Date() }");
        out.push("");
    }

    for (var i = 0; i < elems.length; i++) {
        var el = elems[i];
        var ex = Math.round(Number(el.x) || 0);
        var ey = Math.round(Number(el.y) || 0);
        var ew = Math.max(16, Math.round(Number(el.w) || 120));
        var eh = Math.max(16, Math.round(Number(el.h) || 32));
        var fs = Math.max(8, Math.round(Number(el.fontSize) || 14));
        var colExpr = tokenExpr(el.colorToken || "uiText", "uiText");
        var eBgExpr = tokenExpr(el.bgToken || "transparent", "transparent");
        var eRad = Math.max(0, Math.round(Number(el.radius) || 8));
        var eOp = Math.max(0.05, Math.min(1.0, Number(el.opacity !== undefined ? el.opacity : 1.0)));
        var fam = el.fontFamily ? escStr(el.fontFamily) : "Theme.uiFontDisplay";
        var hAlign = el.align === "center" ? "Text.AlignHCenter" : (el.align === "right" ? "Text.AlignRight" : "Text.AlignLeft");
        var weight = el.weight === "bold" ? "Font.Bold" : (el.weight === "medium" ? "Font.Medium" : "Font.Normal");

        if (el.type === "container") {
            out.push("    Rectangle {");
            out.push("        x: " + ex + "; y: " + ey + "; width: " + ew + "; height: " + eh);
            out.push("        radius: Theme.uiRad(" + eRad + ")");
            out.push("        color: " + (eBgExpr === "\"transparent\"" ? "\"transparent\"" : ("Qt.alpha(" + eBgExpr + ", " + eOp.toFixed(2) + ")")));
            out.push("        border.width: " + Math.round(Number(el.borderWidth) || 1));
            out.push("        border.color: " + tokenExpr(el.borderToken || "uiBorder", "uiBorder"));
            out.push("    }");
        } else if (el.type === "clock") {
            var fmtStr = escStr(el.format || "HH:mm");
            out.push("    Text {");
            out.push("        x: " + ex + "; y: " + ey + "; width: " + ew + "; height: " + eh);
            out.push("        text: Qt.formatDateTime(customRoot.nowDate, " + fmtStr + ")");
            out.push("        color: " + colExpr);
            out.push("        opacity: " + eOp.toFixed(2));
            out.push("        horizontalAlignment: " + hAlign + "; verticalAlignment: Text.AlignVCenter");
            out.push("        font.family: " + fam + "; font.pixelSize: " + fs + "; font.weight: " + weight);
            out.push("    }");
        } else if (el.type === "icon") {
            out.push("    Text {");
            out.push("        x: " + ex + "; y: " + ey + "; width: " + ew + "; height: " + eh);
            out.push("        text: " + escStr(el.glyph || "\uf013"));
            out.push("        color: " + colExpr);
            out.push("        opacity: " + eOp.toFixed(2));
            out.push("        horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter");
            out.push("        font.family: Theme.uiFontMono; font.pixelSize: " + fs);
            out.push("    }");
        } else if (el.type === "bar") {
            var metric = String(el.metric || "battery");
            var valExpr = metric === "volume" ? "(SystemState.volume / 100.0)" : (metric === "battery" ? "(SystemState.batteryPercent / 100.0)" : String(Math.max(0, Math.min(1, Number(el.value !== undefined ? el.value : 0.65)))));
            out.push("    Rectangle {");
            out.push("        x: " + ex + "; y: " + ey + "; width: " + ew + "; height: " + eh);
            out.push("        radius: Math.round(height / 2)");
            out.push("        color: Qt.alpha(Theme.uiText, 0.14)");
            out.push("        Rectangle {");
            out.push("            width: Math.round(parent.width * Math.max(0, Math.min(1, " + valExpr + ")))");
            out.push("            height: parent.height; radius: parent.radius; color: " + colExpr);
            out.push("        }");
            out.push("    }");
        } else if (el.type === "ring") {
            var rMet = String(el.metric || "battery");
            var rExpr = rMet === "volume" ? "(SystemState.volume / 100.0)" : (rMet === "battery" ? "(SystemState.batteryPercent / 100.0)" : String(Math.max(0, Math.min(1, Number(el.value !== undefined ? el.value : 0.72)))));
            out.push("    Canvas {");
            out.push("        id: ring_" + i);
            out.push("        x: " + ex + "; y: " + ey + "; width: " + ew + "; height: " + eh);
            out.push("        property real progress: Math.max(0, Math.min(1, " + rExpr + "))");
            out.push("        onProgressChanged: requestPaint()");
            out.push("        onPaint: {");
            out.push("            var ctx = getContext(\"2d\"); ctx.clearRect(0, 0, width, height);");
            out.push("            var cx = width / 2, cy = height / 2, r = Math.min(cx, cy) - 5;");
            out.push("            ctx.lineWidth = 5; ctx.lineCap = \"round\";");
            out.push("            ctx.strokeStyle = Qt.alpha(Theme.uiText, 0.14).toString();");
            out.push("            ctx.beginPath(); ctx.arc(cx, cy, r, 0, Math.PI * 2); ctx.stroke();");
            out.push("            ctx.strokeStyle = (" + colExpr + ").toString();");
            out.push("            ctx.beginPath(); ctx.arc(cx, cy, r, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * progress); ctx.stroke();");
            out.push("        }");
            out.push("    }");
        } else {
            // text (static only in standalone QML sandbox)
            var hasCmd = Array.isArray(el.cmdArgs) && el.cmdArgs.length > 0;
            if (hasCmd) {
                out.push("    // Command polling omitted in standalone QML sandbox (use .widget.json with allowCommands)");
            }
            out.push("    Text {");
            out.push("        x: " + ex + "; y: " + ey + "; width: " + ew + "; height: " + eh);
            out.push("        text: " + escStr(el.text || "Text"));
            out.push("        color: " + colExpr + "; opacity: " + eOp.toFixed(2));
            out.push("        horizontalAlignment: " + hAlign + "; verticalAlignment: Text.AlignVCenter; elide: Text.ElideRight");
            out.push("        font.family: " + fam + "; font.pixelSize: " + fs + "; font.weight: " + weight);
            out.push("    }");
        }
    }

    out.push("}");
    return out.join("\n") + "\n";
}
