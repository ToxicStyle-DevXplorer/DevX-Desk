pragma ComponentBehavior: Bound

import QtQuick
import "../../../theme"

Item {
    id: root
    property string variant: "calc_1"
    property string styleMode: "auto"
    property real surfaceOpacity: 1.0
    property bool previewMode: false

    readonly property bool isWide: variant === "calc_2"
    implicitWidth: isWide ? 372 : 276
    implicitHeight: isWide ? 180 : 340
    width: implicitWidth
    height: implicitHeight

    function isBright(c) { return (0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b) > 0.56 }
    readonly property color sysCard: Qt.rgba(Theme.uiCard.r, Theme.uiCard.g, Theme.uiCard.b, 1.0)
    readonly property color sysText: Qt.rgba(Theme.uiText.r, Theme.uiText.g, Theme.uiText.b, 1.0)
    readonly property color _sysAccRaw: Qt.rgba(Theme.uiAccent.r, Theme.uiAccent.g, Theme.uiAccent.b, 1.0)
    readonly property bool useDark: styleMode === "dark" || (styleMode === "auto" && !isBright(sysCard))
    readonly property color sysAcc: (!useDark && _sysAccRaw.hslLightness > 0.48)
        ? Qt.hsla(_sysAccRaw.hslHue, Math.min(1, _sysAccRaw.hslSaturation * 1.08), 0.40, 1.0)
        : _sysAccRaw
    readonly property color _bgCardRaw: styleMode === "auto" ? sysCard : (useDark ? "#1c1f26" : "#f3f4f6")
    readonly property color bgCard: root.surfaceOpacity <= 0.01 ? "transparent" : Qt.rgba(_bgCardRaw.r, _bgCardRaw.g, _bgCardRaw.b, root.surfaceOpacity)
    readonly property color fgPrimary: styleMode === "auto" ? sysText : (useDark ? "#f4f6fa" : "#111318")
    readonly property color btnBg: styleMode === "auto" ? Qt.rgba(fgPrimary.r, fgPrimary.g, fgPrimary.b, 0.09) : (useDark ? "#2a2f3a" : "#ffffff")
    readonly property color fnBg: styleMode === "auto" ? Qt.rgba(fgPrimary.r, fgPrimary.g, fgPrimary.b, 0.18) : (useDark ? "#3b4252" : "#d8dce3")
    readonly property color opCol: styleMode === "auto" ? sysAcc : "#2563eb"
    readonly property color eqCol: styleMode === "auto" ? Qt.darker(sysAcc, 1.25) : "#10b981"
    readonly property color onAcc: isBright(opCol) ? "#111318" : "#ffffff"
    readonly property color fgMuted: Qt.rgba(fgPrimary.r, fgPrimary.g, fgPrimary.b, 0.52)

    readonly property var calc1Keys: [
        { t: "C", c: "fn" }, { t: "+/-", c: "fn" }, { t: "%", c: "fn" }, { t: "÷", c: "op" },
        { t: "7", c: "n" },  { t: "8", c: "n" },    { t: "9", c: "n" },  { t: "×", c: "op" },
        { t: "4", c: "n" },  { t: "5", c: "n" },    { t: "6", c: "n" },  { t: "-", c: "op" },
        { t: "1", c: "n" },  { t: "2", c: "n" },    { t: "3", c: "n" },  { t: "+", c: "op" },
        { t: "0", c: "n" },  { t: ".", c: "n" },    { t: "⌫", c: "n" },  { t: "=", c: "eq" }
    ]
    readonly property var calc2Keys: [
        { t: "5", c: "n" },  { t: "6", c: "n" }, { t: "7", c: "n" },  { t: "8", c: "n" }, { t: "9", c: "n" }, { t: "%", c: "op" }, { t: "-", c: "op" },
        { t: "0", c: "n" },  { t: "1", c: "n" }, { t: "2", c: "n" },  { t: "3", c: "n" }, { t: "4", c: "n" }, { t: "÷", c: "op" }, { t: "+", c: "op" },
        { t: "CE", c: "n" }, { t: "C", c: "n" }, { t: "+/-", c: "n" },{ t: ".", c: "n" }, { t: "⌫", c: "n" }, { t: "×", c: "op" }, { t: "=", c: "eq" }
    ]

    property string expr: "0"
    property string historyLine: ""
    property bool justEvaluated: false

    function isOp(ch) { return ch === "+" || ch === "-" || ch === "×" || ch === "÷" }

    function evalExpr(s) {
        var clean = s.replace(/×/g, "*").replace(/÷/g, "/").replace(/\s+/g, "")
        while (clean.length > 0 && "+-*/.".indexOf(clean[clean.length - 1]) !== -1) {
            clean = clean.slice(0, -1)
        }
        if (clean === "") return 0

        var tokens = []
        var i = 0
        while (i < clean.length) {
            var ch = clean[i]
            var isUnaryMinus = (ch === "-" && (i === 0 || "+-*/".indexOf(clean[i - 1]) !== -1))
            if (isUnaryMinus || (ch >= "0" && ch <= "9") || ch === ".") {
                var num = ch
                i++
                while (i < clean.length && ((clean[i] >= "0" && clean[i] <= "9") || clean[i] === ".")) {
                    num += clean[i]
                    i++
                }
                if (num !== "-" && num !== ".") tokens.push(num)
            } else if ("+-*/".indexOf(ch) !== -1) {
                tokens.push(ch)
                i++
            } else {
                i++
            }
        }
        if (tokens.length === 0) return 0

        var vals = [], ops = []
        var prec = { "+": 1, "-": 1, "*": 2, "/": 2 }
        function applyOp() {
            if (vals.length < 2) return
            var op = ops.pop(), b = vals.pop(), a = vals.pop()
            if (op === "+") vals.push(a + b)
            else if (op === "-") vals.push(a - b)
            else if (op === "*") vals.push(a * b)
            else if (op === "/") vals.push(b !== 0 ? a / b : 0)
        }
        for (var j = 0; j < tokens.length; j++) {
            var tk = tokens[j]
            if (prec[tk]) {
                while (ops.length > 0 && prec[ops[ops.length - 1]] >= prec[tk]) applyOp()
                ops.push(tk)
            } else {
                vals.push(parseFloat(tk))
            }
        }
        while (ops.length > 0) applyOp()
        return (vals.length > 0 && !isNaN(vals[0])) ? vals[0] : 0
    }

    function pressKey(k) {
        if (previewMode) return
        if (k === "C") { expr = "0"; historyLine = ""; justEvaluated = false; return }
        if (k === "CE") {
            var m = expr.match(/^(.*[+\-×÷])([^+\-×÷]*)$/)
            expr = m ? m[1] : "0"
            justEvaluated = false
            return
        }
        if (k === "⌫") {
            if (justEvaluated) { expr = "0"; justEvaluated = false; return }
            expr = expr.length > 1 ? expr.slice(0, -1) : "0"
            return
        }
        if (k === "+/-") {
            if (expr === "0") { expr = "-"; justEvaluated = false; return }
            var m2 = expr.match(/^(.*?)(\(?-?\d+(?:\.\d+)?)$/)
            if (m2) {
                var num = m2[2]
                expr = num.startsWith("-") ? (m2[1] + num.slice(1)) : (m2[1] + "-" + num)
            }
            justEvaluated = false
            return
        }
        if (k === "%") {
            var m3 = expr.match(/^(.*?)(\d+(?:\.\d+)?)$/)
            if (m3) expr = m3[1] + parseFloat((parseFloat(m3[2]) / 100.0).toFixed(8))
            return
        }
        if (k === ".") {
            if (justEvaluated) { expr = "0."; justEvaluated = false; return }
            var tail = expr.split(/[+\-×÷]/).pop()
            if (tail.indexOf(".") === -1) expr += (tail === "" ? "0." : ".")
            return
        }
        if (isOp(k)) {
            justEvaluated = false
            var last = expr[expr.length - 1]
            if (expr === "0" && k === "-") { expr = "-"; return }
            if (isOp(last)) {
                if (k === "-" && (last === "×" || last === "÷")) expr += "-"
                else expr = expr.slice(0, -1) + k
            } else {
                expr += k
            }
            return
        }
        if (k === "=") {
            historyLine = expr
            var res = evalExpr(expr)
            expr = "" + parseFloat(res.toFixed(8))
            justEvaluated = true
            return
        }
        if (justEvaluated || expr === "0") { expr = k; justEvaluated = false }
        else if (expr.length < 22) expr += k
    }

    Loader {
        anchors.fill: parent
        sourceComponent: root.variant === "calc_2" ? compCalc2 : compCalc1
    }

    // 1. CALCULATOR 1 (3x2: 276x340)
    Component {
        id: compCalc1
        Rectangle {
            radius: 26; color: root.bgCard
            border.color: Qt.rgba(root.fgPrimary.r, root.fgPrimary.g, root.fgPrimary.b, 0.08); border.width: 1

            Rectangle {
                x: 12; y: 12; width: 252; height: 54; radius: 14; color: root.btnBg; clip: true
                Text {
                    visible: root.historyLine !== ""
                    anchors.right: parent.right; anchors.rightMargin: 14; anchors.top: parent.top; anchors.topMargin: 5
                    textFormat: Text.PlainText; text: root.historyLine; color: root.fgMuted; font.pixelSize: 10
                }
                Text {
                    anchors.right: parent.right; anchors.rightMargin: 14
                    anchors.bottom: parent.bottom; anchors.bottomMargin: root.historyLine !== "" ? 6 : 12
                    width: parent.width - 28; horizontalAlignment: Text.AlignRight; elide: Text.ElideLeft; textFormat: Text.PlainText
                    text: root.expr; color: root.fgPrimary; font.pixelSize: root.expr.length > 11 ? 18 : 23; font.weight: Font.Bold
                }
            }
            Grid {
                x: 12; y: 74; columns: 4; spacing: 8
                Repeater {
                    model: root.calc1Keys
                    delegate: Rectangle {
                        required property var modelData
                        width: 57; height: 44; radius: 12
                        color: modelData.c === "op" ? root.opCol : (modelData.c === "eq" ? root.eqCol : (modelData.c === "fn" ? root.fnBg : root.btnBg))
                        Text {
                            anchors.centerIn: parent; textFormat: Text.PlainText; text: parent.modelData.t
                            color: (parent.modelData.c === "op" || parent.modelData.c === "eq") ? root.onAcc : root.fgPrimary
                            font.pixelSize: 15; font.weight: Font.Bold
                        }
                        MouseArea { anchors.fill: parent; onClicked: root.pressKey(parent.modelData.t) }
                    }
                }
            }
        }
    }

    // 2. CALCULATOR 2 (4x2: 372x180)
    Component {
        id: compCalc2
        Rectangle {
            radius: 24; color: root.bgCard
            border.color: Qt.rgba(root.fgPrimary.r, root.fgPrimary.g, root.fgPrimary.b, 0.08); border.width: 1

            Rectangle {
                x: 10; y: 10; width: 352; height: 36; radius: 12; color: root.btnBg; clip: true
                Text {
                    visible: root.historyLine !== ""
                    anchors.left: parent.left; anchors.leftMargin: 12; anchors.verticalCenter: parent.verticalCenter
                    textFormat: Text.PlainText; text: root.historyLine + " ="; color: root.fgMuted; font.pixelSize: 11
                }
                Text {
                    anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 110; horizontalAlignment: Text.AlignRight; elide: Text.ElideLeft; textFormat: Text.PlainText
                    text: root.expr; color: root.fgPrimary; font.pixelSize: 18; font.weight: Font.Bold
                }
            }
            Grid {
                x: 10; y: 54; columns: 7; spacing: 6
                Repeater {
                    model: root.calc2Keys
                    delegate: Rectangle {
                        required property var modelData
                        width: 45; height: 34; radius: 9
                        color: modelData.c === "op" ? root.fnBg : (modelData.c === "eq" ? root.opCol : root.btnBg)
                        Text {
                            anchors.centerIn: parent; textFormat: Text.PlainText; text: parent.modelData.t
                            color: (parent.modelData.c === "op" || parent.modelData.c === "eq") ? root.onAcc : root.fgPrimary
                            font.pixelSize: 12; font.weight: Font.Bold
                        }
                        MouseArea { anchors.fill: parent; onClicked: root.pressKey(parent.modelData.t) }
                    }
                }
            }
        }
    }
}
