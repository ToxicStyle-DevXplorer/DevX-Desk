pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../../../theme"

Item {
    id: root
    property string sizeMode: "2x2"
    property string variant: "digital_red"
    property string widgetStyle: variant
    property string styleMode: "auto"
    property real surfaceOpacity: 1.0
    property bool previewMode: false
    property var nowDate: new Date()

    readonly property bool is1x1: sizeMode === "1x1"
    readonly property bool is1x2: sizeMode === "1x2"
    readonly property bool is2x1: sizeMode === "2x1"
    readonly property bool is4x2: sizeMode === "4x2"

    implicitWidth: (is1x1 || is1x2) ? 86 : (is4x2 ? 372 : 180)
    implicitHeight: (is1x1 || is2x1) ? 86 : 180
    width: implicitWidth
    height: implicitHeight

    function isBright(c) { return (0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b) > 0.56 }
    function contrastFor(c) { return isBright(c) ? "#111318" : "#ffffff" }

    readonly property color sysCard: Qt.rgba(Theme.uiCard.r, Theme.uiCard.g, Theme.uiCard.b, 1.0)
    readonly property color sysText: Qt.rgba(Theme.uiText.r, Theme.uiText.g, Theme.uiText.b, 1.0)
    readonly property color sysSub: Qt.rgba(Theme.uiTextDim.r, Theme.uiTextDim.g, Theme.uiTextDim.b, 1.0)
    readonly property color _sysAccRaw: Qt.rgba(Theme.uiAccent.r, Theme.uiAccent.g, Theme.uiAccent.b, 1.0)

    readonly property bool useDark: styleMode === "dark" || (styleMode === "auto" && !isBright(sysCard))
    readonly property color sysAcc: (!useDark && _sysAccRaw.hslLightness > 0.48)
        ? Qt.hsla(_sysAccRaw.hslHue, Math.min(1, _sysAccRaw.hslSaturation * 1.08), 0.40, 1.0)
        : _sysAccRaw
    readonly property color _bgCardRaw: styleMode === "auto" ? sysCard : (useDark ? "#1c1f26" : "#f7f8fa")
    readonly property color bgCard: root.surfaceOpacity <= 0.01 ? "transparent" : Qt.rgba(_bgCardRaw.r, _bgCardRaw.g, _bgCardRaw.b, root.surfaceOpacity)
    readonly property color fgPrimary: styleMode === "auto" ? sysText : (useDark ? "#f4f6fa" : "#15171c")
    readonly property color fgSecondary: styleMode === "auto" ? sysSub : (useDark ? "#9ca3af" : "#64748b")
    readonly property color accent: styleMode === "auto" ? sysAcc : "#3b82f6"
    readonly property color fgOnAccent: contrastFor(accent)
    readonly property color redAccent: "#f43f5e"
    readonly property color fgOnRed: "#ffffff"
    readonly property color pillBg: useDark ? "#2a2e38" : "#ebedf2"

    readonly property var wShort: ["SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT"]
    readonly property var mShort: ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]

    function pad2(n) { return n < 10 ? "0" + n : "" + n }
    readonly property string hh24: pad2(nowDate.getHours())
    readonly property string mm2: pad2(nowDate.getMinutes())
    readonly property int h12Num: (nowDate.getHours() % 12) === 0 ? 12 : (nowDate.getHours() % 12)
    readonly property string hh12: pad2(h12Num)
    readonly property string ampm: nowDate.getHours() >= 12 ? "PM" : "AM"
    readonly property string prevHh: pad2((nowDate.getHours() + 23) % 24)
    readonly property string nextHh: pad2((nowDate.getHours() + 1) % 24)
    readonly property string prevMm: pad2((nowDate.getMinutes() + 59) % 60)
    readonly property string nextMm: pad2((nowDate.getMinutes() + 1) % 60)

    Timer {
        interval: 15000
        running: !root.previewMode
        repeat: true
        onTriggered: root.nowDate = new Date()
    }

    function drawSegDigit(ctx, x, y, w, h, d, style, col, acc) {
        var map = {
            "0": [1, 1, 1, 1, 1, 1, 0], "1": [0, 1, 1, 0, 0, 0, 0], "2": [1, 1, 0, 1, 1, 0, 1],
            "3": [1, 1, 1, 1, 0, 0, 1], "4": [0, 1, 1, 0, 0, 1, 1], "5": [1, 0, 1, 1, 0, 1, 1],
            "6": [1, 0, 1, 1, 1, 1, 1], "7": [1, 1, 1, 0, 0, 0, 0], "8": [1, 1, 1, 1, 1, 1, 1],
            "9": [1, 1, 1, 1, 0, 1, 1]
        }
        var s = map[d] || map["0"]
        var t = Math.max(4, w * 0.22)
        if (style === "lcd") {
            ctx.lineCap = "round"; ctx.lineJoin = "round"
            ctx.fillStyle = col; ctx.strokeStyle = col; ctx.lineWidth = t
            ctx.beginPath()
            if (s[0]) { ctx.moveTo(x + t / 2, y + t / 2); ctx.lineTo(x + w - t / 2, y + t / 2) }
            if (s[1]) { ctx.moveTo(x + w - t / 2, y + t / 2); ctx.lineTo(x + w - t / 2, y + h / 2) }
            if (s[2]) { ctx.moveTo(x + w - t / 2, y + h / 2); ctx.lineTo(x + w - t / 2, y + h - t / 2) }
            if (s[3]) { ctx.moveTo(x + t / 2, y + h - t / 2); ctx.lineTo(x + w - t / 2, y + h - t / 2) }
            if (s[4]) { ctx.moveTo(x + t / 2, y + h / 2); ctx.lineTo(x + t / 2, y + h - t / 2) }
            if (s[5]) { ctx.moveTo(x + t / 2, y + t / 2); ctx.lineTo(x + t / 2, y + h / 2) }
            if (s[6]) { ctx.moveTo(x + t / 2, y + h / 2); ctx.lineTo(x + w - t / 2, y + h / 2) }
            ctx.stroke()
            ctx.strokeStyle = acc; ctx.beginPath()
            if (s[0]) { ctx.moveTo(x + t / 2, y + t / 2); ctx.lineTo(x + w - t / 2, y + t / 2) }
            ctx.stroke()
            return
        }
        if (style === "segment") {
            ctx.fillStyle = col
            ctx.beginPath(); ctx.roundedRect(x, y, w, h, w * 0.18, w * 0.18); ctx.fill()
            ctx.fillStyle = root.bgCard
            if (d === "0") {
                ctx.beginPath(); ctx.moveTo(x + w * 0.32, y + h * 0.68); ctx.lineTo(x + w * 0.68, y + h * 0.32)
                ctx.lineWidth = w * 0.16; ctx.strokeStyle = root.bgCard; ctx.stroke()
            } else {
                if (!s[5] && !s[4]) ctx.fillRect(x - 1, y + h * 0.26, w * 0.48, h * 0.48)
                if (!s[1]) ctx.fillRect(x + w * 0.52, y + h * 0.2, w * 0.5, h * 0.24)
                if (!s[2]) ctx.fillRect(x + w * 0.52, y + h * 0.56, w * 0.5, h * 0.24)
                if (!s[4]) ctx.fillRect(x - 1, y + h * 0.56, w * 0.48, h * 0.24)
                if (!s[5]) ctx.fillRect(x - 1, y + h * 0.2, w * 0.48, h * 0.24)
                if (!s[6]) ctx.fillRect(x + w * 0.28, y + h * 0.26, w * 0.44, h * 0.48)
            }
            return
        }
        if (style === "iso" || style === "isoblue") {
            var depth = w * 0.18
            ctx.lineWidth = Math.max(1.8, w * 0.055); ctx.strokeStyle = col; ctx.fillStyle = style === "iso" ? col : "transparent"
            ctx.save()
            ctx.translate(x + w / 2, y + h / 2); ctx.transform(1, -0.22, 0, 1, 0, 0); ctx.translate(-w / 2, -h / 2)
            if (style === "iso") {
                ctx.beginPath(); ctx.roundedRect(0, 0, w, h, w * 0.15, w * 0.15); ctx.fill()
                ctx.strokeStyle = root.bgCard; ctx.lineWidth = w * 0.14
                if (d === "0") {
                    ctx.beginPath(); ctx.moveTo(w * 0.2, h * 0.25); ctx.lineTo(w * 0.8, h * 0.75); ctx.stroke()
                } else {
                    ctx.beginPath()
                    if (!s[1]) { ctx.moveTo(w * 0.5, h * 0.3); ctx.lineTo(w * 1.05, h * 0.3) }
                    if (!s[4]) { ctx.moveTo(-w * 0.05, h * 0.7); ctx.lineTo(w * 0.5, h * 0.7) }
                    if (!s[5]) { ctx.moveTo(-w * 0.05, h * 0.3); ctx.lineTo(w * 0.5, h * 0.3) }
                    if (!s[2]) { ctx.moveTo(w * 0.5, h * 0.7); ctx.lineTo(w * 1.05, h * 0.7) }
                    ctx.stroke()
                }
            } else {
                for (var layer = 0; layer < 2; layer++) {
                    var ox = layer * depth * 0.55, oy = -layer * depth * 0.35
                    ctx.strokeStyle = col; ctx.lineWidth = Math.max(2, w * 0.06); ctx.beginPath()
                    if (s[0]) { ctx.moveTo(ox + t * 0.3, oy + t * 0.3); ctx.lineTo(ox + w - t * 0.3, oy + t * 0.3) }
                    if (s[1]) { ctx.moveTo(ox + w - t * 0.3, oy + t * 0.3); ctx.lineTo(ox + w - t * 0.3, oy + h / 2) }
                    if (s[2]) { ctx.moveTo(ox + w - t * 0.3, oy + h / 2); ctx.lineTo(ox + w - t * 0.3, oy + h - t * 0.3) }
                    if (s[3]) { ctx.moveTo(ox + t * 0.3, oy + h - t * 0.3); ctx.lineTo(ox + w - t * 0.3, oy + h - t * 0.3) }
                    if (s[4]) { ctx.moveTo(ox + t * 0.3, oy + h / 2); ctx.lineTo(ox + t * 0.3, oy + h - t * 0.3) }
                    if (s[5]) { ctx.moveTo(ox + t * 0.3, oy + t * 0.3); ctx.lineTo(ox + t * 0.3, oy + h / 2) }
                    if (s[6]) { ctx.moveTo(ox + t * 0.3, oy + h / 2); ctx.lineTo(ox + w - t * 0.3, oy + h / 2) }
                    ctx.stroke()
                }
            }
            ctx.restore()
        }
    }

    Rectangle {
        anchors.fill: parent
        radius: root.is1x1 ? 20 : 26
        color: root.widgetStyle === "digital_large" ? root.redAccent :
               (root.widgetStyle === "time_horiz" ? root.accent :
               (root.widgetStyle === "time_ampm" ? "transparent" : root.bgCard))
        border.color: (root.widgetStyle === "time_ampm") ? "transparent" : Qt.rgba(root.fgPrimary.r, root.fgPrimary.g, root.fgPrimary.b, 0.08)
        border.width: 1

        Loader {
            anchors.fill: parent
            sourceComponent: {
                switch (root.widgetStyle) {
                case "digital_red": return compDigitalRed
                case "digital_boxed": return compDigitalBoxed
                case "digital_3d": return compDigital3d
                case "clock_calendar": return compClockCalendar
                case "digital_large": return compDigitalLarge
                case "time_stack": return compTimeStack
                case "digital_geo": return compDigitalGeo
                case "digital_tall": return compDigitalTall
                case "digital_block": return compDigitalBlock
                case "clock_mini": return compClockMini
                case "time_ampm": return compTimeAmPm
                case "time_horiz": return compTimeHoriz
                case "clock_vert": return compClockVert
                case "its_time": return compItsTime
                case "time_pill": return compTimePill
                case "digital_sketch":
                case "digital_nested":
                case "digital_outline": return compStackedCanvas
                case "digital_solid":
                case "digital_serif": return compSolidSerif
                case "digital_stencil":
                case "digital_thin":
                case "clock_mixed":
                case "clock_bold": return compHorizTypo
                case "digital_iso":
                case "digital_iso_blue":
                case "clock_rings":
                case "clock_lcd":
                case "clock_segment":
                case "clock_outline":
                case "clock_varsity": return compHorizCanvas
                default: return compDigitalRed
                }
            }
        }
    }

    Component {
        id: compDigitalRed
        Item {
            Row {
                anchors.centerIn: parent; spacing: 2
                Text { textFormat: Text.PlainText; text: root.hh24; color: root.redAccent; font.family: "sans-serif"; font.pixelSize: 68; font.weight: Font.Black; font.letterSpacing: -6 }
                Text { textFormat: Text.PlainText; text: root.mm2; color: root.fgPrimary; font.family: "sans-serif"; font.pixelSize: 68; font.weight: Font.Black; font.letterSpacing: -6 }
            }
        }
    }

    Component {
        id: compDigitalBoxed
        ColumnLayout {
            anchors.fill: parent; anchors.margins: 18; spacing: 8
            RowLayout {
                Layout.fillWidth: true
                Text { Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; textFormat: Text.PlainText; text: root.prevHh; color: root.fgSecondary; font.pixelSize: 16; font.bold: true }
                Rectangle { Layout.preferredWidth: 1; Layout.preferredHeight: 22; color: Qt.rgba(root.fgSecondary.r, root.fgSecondary.g, root.fgSecondary.b, 0.25) }
                Text { Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; textFormat: Text.PlainText; text: root.prevMm; color: root.fgSecondary; font.pixelSize: 16; font.bold: true }
            }
            Rectangle {
                Layout.fillWidth: true; Layout.preferredHeight: 60; radius: 22; color: root.accent
                RowLayout {
                    anchors.fill: parent
                    Text { Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; textFormat: Text.PlainText; text: root.hh24; color: root.fgOnAccent; font.pixelSize: 32; font.weight: Font.Black }
                    Rectangle { Layout.preferredWidth: 1; Layout.preferredHeight: 54; color: Qt.rgba(root.fgOnAccent.r, root.fgOnAccent.g, root.fgOnAccent.b, 0.35) }
                    Text { Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; textFormat: Text.PlainText; text: root.mm2; color: root.fgOnAccent; font.pixelSize: 32; font.weight: Font.Black }
                }
            }
            RowLayout {
                Layout.fillWidth: true
                Text { Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; textFormat: Text.PlainText; text: root.nextHh; color: root.fgSecondary; font.pixelSize: 16; font.bold: true }
                Rectangle { Layout.preferredWidth: 1; Layout.preferredHeight: 22; color: Qt.rgba(root.fgSecondary.r, root.fgSecondary.g, root.fgSecondary.b, 0.25) }
                Text { Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; textFormat: Text.PlainText; text: root.nextMm; color: root.fgSecondary; font.pixelSize: 16; font.bold: true }
            }
        }
    }

    Component {
        id: compDigital3d
        Canvas {
            renderStrategy: Canvas.Cooperative
            property string tKey: root.hh24 + root.mm2 + root.fgPrimary + root.bgCard
            onTKeyChanged: requestPaint()
            onPaint: {
                var ctx = getContext("2d"); ctx.clearRect(0, 0, width, height)
                ctx.font = "900 60px sans-serif"; ctx.textAlign = "center"; ctx.textBaseline = "middle"
                for (var k = 5; k >= 1; k--) {
                    ctx.strokeStyle = Qt.rgba(root.fgPrimary.r, root.fgPrimary.g, root.fgPrimary.b, 0.35)
                    ctx.lineWidth = 1.5; ctx.strokeText(root.hh24, width / 2 - k, height * 0.31 + k)
                }
                ctx.fillStyle = root.bgCard; ctx.fillText(root.hh24, width / 2, height * 0.31)
                ctx.strokeStyle = root.fgPrimary; ctx.lineWidth = 2; ctx.strokeText(root.hh24, width / 2, height * 0.31)
                for (var j = 6; j >= 1; j--) {
                    ctx.fillStyle = Qt.rgba(root.fgPrimary.r, root.fgPrimary.g, root.fgPrimary.b, 0.4)
                    ctx.fillText(root.mm2, width / 2 - j, height * 0.71 + j)
                }
                ctx.fillStyle = root.fgPrimary; ctx.fillText(root.mm2, width / 2, height * 0.71)
            }
        }
    }

    Component {
        id: compClockCalendar
        Item {
            Column {
                anchors.centerIn: parent; spacing: 8
                Text { anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: root.wShort[root.nowDate.getDay()].charAt(0) + root.wShort[root.nowDate.getDay()].slice(1).toLowerCase() + ", " + root.nowDate.getDate() + " " + root.mShort[root.nowDate.getMonth()]; color: root.fgSecondary; font.pixelSize: 12; font.bold: true }
                Text { anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: root.hh24 + ":" + root.mm2; color: root.fgPrimary; font.pixelSize: 38; font.weight: Font.Black }
            }
        }
    }

    Component {
        id: compDigitalLarge
        RowLayout {
            anchors.fill: parent; anchors.margins: 18; spacing: 14
            Repeater {
                model: 2
                delegate: Rectangle {
                    required property int index
                    Layout.fillWidth: true; Layout.fillHeight: true; radius: 22; color: root.bgCard
                    Text { anchors.centerIn: parent; textFormat: Text.PlainText; text: parent.index === 0 ? root.hh24 : root.mm2; color: root.fgPrimary; font.family: "sans-serif"; font.pixelSize: 90; font.weight: Font.Black; font.letterSpacing: -6 }
                    Rectangle { anchors.verticalCenter: parent.verticalCenter; anchors.left: parent.left; anchors.right: parent.right; height: 3; color: root.redAccent }
                }
            }
        }
    }

    Component {
        id: compTimeStack
        Item {
            Column {
                anchors.centerIn: parent; spacing: 4
                Text { anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: root.hh24; color: root.fgPrimary; font.pixelSize: 48; font.weight: Font.Black }
                Text { anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: "T I M E"; color: root.accent; font.pixelSize: 16; font.weight: Font.Black }
                Text { anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: root.mm2; color: root.fgPrimary; font.pixelSize: 48; font.weight: Font.Black }
            }
        }
    }

    Component {
        id: compDigitalGeo
        ColumnLayout {
            anchors.fill: parent; anchors.margins: 28; spacing: 14
            RowLayout {
                Layout.fillWidth: true; Layout.fillHeight: true; spacing: 14
                Repeater {
                    model: 2
                    delegate: Rectangle {
                        required property int index
                        Layout.fillWidth: true; Layout.fillHeight: true; radius: 14
                        color: "transparent"; border.color: root.fgPrimary; border.width: 3
                        Text { anchors.centerIn: parent; textFormat: Text.PlainText; text: root.hh24[parent.index]; color: root.fgPrimary; font.pixelSize: 38; font.weight: Font.Black }
                    }
                }
            }
            RowLayout {
                Layout.fillWidth: true; Layout.fillHeight: true; spacing: 14
                Repeater {
                    model: 2
                    delegate: Rectangle {
                        required property int index
                        Layout.fillWidth: true; Layout.fillHeight: true; radius: 14; color: root.accent
                        Text { anchors.centerIn: parent; textFormat: Text.PlainText; text: root.mm2[parent.index]; color: root.fgOnAccent; font.pixelSize: 38; font.weight: Font.Black }
                    }
                }
            }
        }
    }

    Component {
        id: compDigitalTall
        Item {
            Row {
                anchors.centerIn: parent; spacing: 2
                Text { textFormat: Text.PlainText; text: root.hh24; color: root.redAccent; font.family: "sans-serif"; font.pixelSize: 66; font.weight: Font.Black; font.letterSpacing: -3 }
                Text { textFormat: Text.PlainText; text: root.mm2; color: root.accent; font.family: "sans-serif"; font.pixelSize: 66; font.weight: Font.Black; font.letterSpacing: -3 }
            }
        }
    }

    Component {
        id: compDigitalBlock
        Item {
            Column {
                anchors.centerIn: parent; spacing: 6
                Text { anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: "TIME"; color: root.fgSecondary; font.pixelSize: 16; font.bold: true }
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter; spacing: 2
                    Text { textFormat: Text.PlainText; text: root.hh12; color: root.fgPrimary; font.pixelSize: 52; font.weight: Font.Black; font.letterSpacing: -4 }
                    Text { textFormat: Text.PlainText; text: root.mm2; color: root.accent; font.pixelSize: 52; font.weight: Font.Black; font.letterSpacing: -4 }
                }
                Text { anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: root.ampm; color: root.fgSecondary; font.pixelSize: 12; font.bold: true }
            }
        }
    }

    Component {
        id: compClockMini
        Item {
            Column {
                anchors.centerIn: parent; spacing: 2
                Text { anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: root.h12Num + ":" + root.mm2; color: root.fgPrimary; font.pixelSize: 22; font.weight: Font.Black }
                Text { anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: root.ampm; color: root.redAccent; font.pixelSize: 12; font.weight: Font.Black }
            }
        }
    }

    Component {
        id: compTimeAmPm
        RowLayout {
            spacing: 10
            Rectangle {
                Layout.fillWidth: true; Layout.fillHeight: true; radius: 26; color: root.bgCard
                border.color: Qt.rgba(root.fgPrimary.r, root.fgPrimary.g, root.fgPrimary.b, 0.08); border.width: 1
                Text { anchors.centerIn: parent; textFormat: Text.PlainText; text: root.hh24; color: root.fgPrimary; font.pixelSize: 36; font.weight: Font.Black }
            }
            Rectangle {
                Layout.fillWidth: true; Layout.fillHeight: true; radius: 26; color: root.redAccent
                Text { anchors.centerIn: parent; textFormat: Text.PlainText; text: root.mm2; color: root.fgOnRed; font.pixelSize: 36; font.weight: Font.Black }
            }
        }
    }

    Component {
        id: compTimeHoriz
        Item {
            Text { anchors.centerIn: parent; textFormat: Text.PlainText; text: root.hh24 + ":" + root.mm2; color: root.fgOnAccent; font.family: "serif"; font.pixelSize: 42; font.weight: Font.Black }
        }
    }

    Component {
        id: compClockVert
        Item {
            Column {
                anchors.centerIn: parent; spacing: 8
                Text { anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: root.hh24; color: root.fgPrimary; font.pixelSize: 44; font.weight: Font.Black }
                Text { anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: root.mm2; color: root.fgPrimary; font.pixelSize: 44; font.weight: Font.Black }
            }
        }
    }

    Component {
        id: compItsTime
        Item {
            Text { anchors.centerIn: parent; textFormat: Text.PlainText; text: "IT'S " + root.h12Num + ":" + root.mm2 + " " + root.ampm; color: root.fgPrimary; font.pixelSize: 18; font.weight: Font.Black }
        }
    }

    Component {
        id: compTimePill
        Item {
            Row {
                anchors.centerIn: parent; spacing: 10
                Text { textFormat: Text.PlainText; text: root.hh24; color: root.fgPrimary; font.pixelSize: 48; font.weight: Font.Black }
                Text { textFormat: Text.PlainText; text: root.mm2; color: root.fgSecondary; font.pixelSize: 32; font.weight: Font.Normal }
            }
        }
    }

    Component {
        id: compStackedCanvas
        Canvas {
            renderStrategy: Canvas.Cooperative
            property string tKey: root.widgetStyle + root.hh24 + root.mm2 + root.fgPrimary
            onTKeyChanged: requestPaint()
            onPaint: {
                var ctx = getContext("2d"); ctx.clearRect(0, 0, width, height)
                ctx.textAlign = "center"; ctx.textBaseline = "middle"
                if (root.widgetStyle === "digital_sketch") {
                    ctx.font = "900 68px serif"
                    ctx.strokeStyle = root.fgPrimary; ctx.lineWidth = 2.5
                    ctx.strokeText(root.hh24, width / 2, height * 0.30); ctx.strokeText(root.mm2, width / 2, height * 0.72)
                    ctx.strokeStyle = Qt.rgba(root.fgPrimary.r, root.fgPrimary.g, root.fgPrimary.b, 0.35); ctx.lineWidth = 1.2
                    ctx.strokeText(root.hh24, width / 2 + 2, height * 0.30 + 2); ctx.strokeText(root.mm2, width / 2 + 2, height * 0.72 + 2)
                } else if (root.widgetStyle === "digital_nested") {
                    ctx.font = "900 66px sans-serif"
                    for (var i = 3; i >= 1; i--) {
                        ctx.strokeStyle = i % 2 === 1 ? root.fgPrimary : root.bgCard; ctx.lineWidth = i * 3.5
                        ctx.strokeText(root.hh24, width / 2, height * 0.30); ctx.strokeText(root.mm2, width / 2, height * 0.72)
                    }
                } else {
                    ctx.font = "300 68px sans-serif"
                    ctx.strokeStyle = root.fgPrimary; ctx.lineWidth = 3
                    ctx.strokeText(root.hh24, width / 2, height * 0.30); ctx.strokeText(root.mm2, width / 2, height * 0.72)
                }
            }
        }
    }

    Component {
        id: compSolidSerif
        Item {
            Column {
                anchors.centerIn: parent; spacing: -14
                Text { anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: root.hh24; color: root.fgPrimary; font.family: "serif"; font.pixelSize: 72; font.weight: Font.Black }
                Text { anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: root.mm2; color: root.fgPrimary; font.family: "serif"; font.pixelSize: 72; font.weight: Font.Black }
            }
        }
    }

    Component {
        id: compHorizTypo
        Item {
            Text {
                anchors.centerIn: parent; textFormat: Text.PlainText
                text: root.hh24 + ":" + root.mm2; color: root.fgPrimary
                font.family: (root.widgetStyle === "clock_mixed" || root.widgetStyle === "digital_stencil") ? "serif" : "sans-serif"
                font.pixelSize: root.widgetStyle === "clock_bold" ? 104 : 92
                font.weight: root.widgetStyle === "digital_thin" ? Font.Light : Font.Black
                font.letterSpacing: root.widgetStyle === "clock_bold" ? -4 : 2
            }
        }
    }

    Component {
        id: compHorizCanvas
        Canvas {
            renderStrategy: Canvas.Cooperative
            property string tKey: root.widgetStyle + root.hh24 + root.mm2 + root.fgPrimary + root.accent
            onTKeyChanged: requestPaint()
            onPaint: {
                var ctx = getContext("2d"); ctx.clearRect(0, 0, width, height)
                var s = root.widgetStyle
                if (s === "digital_iso" || s === "digital_iso_blue" || s === "clock_lcd" || s === "clock_segment") {
                    var dw = 56, dh = 88, gap = 14
                    var mode = s === "digital_iso" ? "iso" : (s === "digital_iso_blue" ? "isoblue" : (s === "clock_lcd" ? "lcd" : "segment"))
                    var colGap = (mode === "lcd" || mode === "segment") ? 24 : 0
                    var totalW = dw * 4 + gap * 3 + colGap
                    var sx = (width - totalW) / 2, sy = (height - dh) / 2
                    var c1 = root.fgPrimary
                    var c2 = (s === "digital_iso_blue") ? root.accent : root.fgPrimary
                    root.drawSegDigit(ctx, sx, sy, dw, dh, root.hh24[0], mode, c1, root.accent)
                    root.drawSegDigit(ctx, sx + dw + gap, sy, dw, dh, root.hh24[1], mode, c1, root.accent)
                    if (colGap > 0) {
                        ctx.fillStyle = root.fgPrimary
                        ctx.beginPath(); ctx.arc(sx + dw * 2 + gap + colGap / 2 + 10, sy + dh * 0.33, 8, 0, Math.PI * 2); ctx.fill()
                        ctx.beginPath(); ctx.arc(sx + dw * 2 + gap + colGap / 2 + 10, sy + dh * 0.67, 8, 0, Math.PI * 2); ctx.fill()
                    }
                    root.drawSegDigit(ctx, sx + dw * 2 + gap * 2 + colGap, sy, dw, dh, root.mm2[0], mode, c2, root.accent)
                    root.drawSegDigit(ctx, sx + dw * 3 + gap * 3 + colGap, sy, dw, dh, root.mm2[1], mode, c2, root.accent)
                } else if (s === "clock_rings") {
                    ctx.textAlign = "center"; ctx.textBaseline = "middle"; ctx.font = "900 88px sans-serif"
                    var txt = root.hh24 + ":" + root.mm2
                    for (var i = 3; i >= 1; i--) {
                        ctx.strokeStyle = i % 2 === 1 ? root.fgPrimary : root.bgCard; ctx.lineWidth = i * 4; ctx.strokeText(txt, width / 2, height / 2)
                    }
                } else if (s === "clock_outline") {
                    ctx.textAlign = "center"; ctx.textBaseline = "middle"; ctx.font = "900 92px sans-serif"
                    for (var j = 2; j >= 1; j--) {
                        ctx.strokeStyle = j === 2 ? root.fgPrimary : root.bgCard; ctx.lineWidth = j * 4; ctx.strokeText(root.hh24, width * 0.33, height / 2)
                        ctx.strokeStyle = j === 2 ? root.accent : root.bgCard; ctx.strokeText(root.mm2, width * 0.67, height / 2)
                    }
                } else if (s === "clock_varsity") {
                    ctx.textAlign = "center"; ctx.textBaseline = "middle"; ctx.font = "900 90px sans-serif"
                    ctx.strokeStyle = root.fgPrimary; ctx.lineWidth = 8; ctx.strokeText(root.hh24 + root.mm2, width / 2, height / 2)
                    ctx.strokeStyle = root.bgCard; ctx.lineWidth = 4; ctx.strokeText(root.hh24 + root.mm2, width / 2, height / 2)
                    ctx.fillStyle = root.fgPrimary; ctx.fillText(root.hh24 + root.mm2, width / 2, height / 2)
                }
            }
        }
    }
}
