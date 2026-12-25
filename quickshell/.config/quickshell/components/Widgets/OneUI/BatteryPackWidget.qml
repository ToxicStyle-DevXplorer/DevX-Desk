pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../../../theme"

Item {
    id: root

    property string variant: "bat_prog"
    property string styleMode: "auto"
    property real surfaceOpacity: 1.0
    property var devices: []
    property var sysStats: ({ memUsed: 6.5, memTotal: 16.0, memPct: 40, diskUsed: 90.1, diskTotal: 256.0, diskPct: 35 })

    readonly property var d1: devices.length > 0 ? devices[0] : ({ name: "This PC", percentage: 75, charging: false })
    readonly property var d2: devices.length > 1 ? devices[1] : ({ name: "Bluetooth", percentage: 90, charging: false })
    readonly property int pct: d1.percentage !== undefined ? d1.percentage : 75
    readonly property bool chg: !!d1.charging

    function isBright(c) { return (0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b) > 0.56 }
    function onAcc(c) { return isBright(c) ? "#111318" : "#ffffff" }

    readonly property color _cardBgRaw: styleMode === "dark" ? "#1c1e24" : (styleMode === "light" ? "#fafafb" : Qt.rgba(Theme.uiCard.r, Theme.uiCard.g, Theme.uiCard.b, 1.0))
    readonly property bool useDark: styleMode === "dark" || (styleMode === "auto" && !isBright(_cardBgRaw))
    readonly property color _sysAccRaw: Qt.rgba(Theme.uiAccent.r, Theme.uiAccent.g, Theme.uiAccent.b, 1.0)
    readonly property color sysAcc: (!useDark && _sysAccRaw.hslLightness > 0.48)
        ? Qt.hsla(_sysAccRaw.hslHue, Math.min(1, _sysAccRaw.hslSaturation * 1.08), 0.40, 1.0)
        : _sysAccRaw

    readonly property color cardBg: root.surfaceOpacity <= 0.01 ? "transparent" : Qt.rgba(_cardBgRaw.r, _cardBgRaw.g, _cardBgRaw.b, root.surfaceOpacity)
    readonly property color fgMain: styleMode === "dark" ? "#f9fafb" : (styleMode === "light" ? "#111318" : Theme.uiText)
    readonly property color fgSub: styleMode === "dark" ? "#9ca3af" : (styleMode === "light" ? "#6b7280" : Theme.uiTextDim)
    readonly property color trackBg: styleMode === "light" ? "#e5e7eb" : Qt.rgba(fgMain.r, fgMain.g, fgMain.b, 0.14)
    readonly property color greenAcc: styleMode === "auto" ? sysAcc : "#10b981"
    readonly property color cyanAcc: styleMode === "auto" ? Qt.darker(sysAcc, 1.15) : "#06b6d4"
    readonly property color blueAcc: styleMode === "auto" ? Qt.lighter(sysAcc, 1.18) : "#3b82f6"

    readonly property bool is2x1: variant === "bat_bar" || variant === "bat_oval" || variant === "bat_oval2" || variant === "bat_oval3" || variant === "bat_oval4" || variant === "bat_horiz"
    readonly property bool is1x2: variant === "bat_vert"
    readonly property bool is4x1: variant === "bat_info_bar"
    readonly property bool is4x2: variant === "dev_info_wide_c" || variant === "dev_info_wide_b" || variant === "bat_dev_name"

    implicitWidth: is1x2 ? 84 : (is4x1 || is4x2 ? 370 : 178)
    implicitHeight: (is2x1 || is4x1) ? 84 : 178

    Loader {
        anchors.fill: parent
        sourceComponent: {
            switch (root.variant) {
            case "dev_info": return compDevInfo
            case "bat_prog": return compBatProg
            case "bat_cells": return compBatCells
            case "bat_matrix": return compBatMatrix
            case "dev_info_wide_c": return compWideCircles
            case "dev_info_wide_b": return compWideBars
            case "bat_bar": return compBatBar
            case "bat_info_bar": return compBatInfoBar
            case "bat_vert": return compBatVert
            case "bat_horiz": return compBatHoriz
            case "bat_oval":
            case "bat_oval4": return compBatOval
            case "bat_oval2": return compBatOval2
            case "bat_oval3": return compBatOval3
            case "bat_dev_name": return compBatDevName
            default: return compBatProg
            }
        }
    }

    // 1. DEVICE INFO (2x2)
    Component {
        id: compDevInfo
        Rectangle {
            radius: 32; color: root.cardBg
            ColumnLayout {
                anchors.fill: parent; anchors.margins: 14; spacing: 7
                Repeater {
                    model: 4
                    delegate: Rectangle {
                        required property int index
                        readonly property real p: index === 0 ? root.pct : (index === 1 ? root.d2.percentage : (index === 2 ? (root.sysStats.diskPct || 35) : (root.sysStats.memPct || 40)))
                        readonly property string txt: index === 0 ? (root.pct + "%") : (index === 1 ? (root.d2.percentage + "%") : (index === 2 ? ((root.sysStats.diskUsed || 90) + " GB") : ((root.sysStats.memUsed || 6.5) + " GB")))
                        readonly property color col: index < 2 ? root.greenAcc : (index === 2 ? root.cyanAcc : root.blueAcc)
                        Layout.fillWidth: true; Layout.fillHeight: true; radius: 14; color: root.trackBg; clip: true
                        Rectangle { width: Math.max(20, parent.width * (parent.p / 100)); height: parent.height; radius: 14; color: parent.col }
                        Text { anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter; textFormat: Text.PlainText; text: parent.txt; color: root.fgMain; font.family: "sans-serif"; font.pixelSize: 10; font.bold: true }
                    }
                }
            }
        }
    }

    // 2. BATTERY PROGRESS (2x2)
    Component {
        id: compBatProg
        Rectangle {
            radius: 32; color: root.cardBg
            ColumnLayout {
                anchors.fill: parent; anchors.margins: 18; spacing: 4
                Text { textFormat: Text.PlainText; text: "Battery"; color: root.greenAcc; font.family: "sans-serif"; font.pixelSize: 16; font.bold: true }
                Item { Layout.fillHeight: true }
                Text { textFormat: Text.PlainText; text: root.pct + "%"; color: root.fgMain; font.family: "sans-serif"; font.pixelSize: 24; font.bold: true }
                Text { textFormat: Text.PlainText; text: root.chg ? "Charging" : "Standard Level"; color: root.fgSub; font.family: "sans-serif"; font.pixelSize: 11 }
                Rectangle {
                    Layout.fillWidth: true; Layout.preferredHeight: 22; radius: 11; color: root.trackBg
                    Rectangle { width: Math.max(22, parent.width * (root.pct / 100)); height: parent.height; radius: 11; color: root.greenAcc }
                }
            }
        }
    }

    // 3. BATTERY CELLS (2x2)
    Component {
        id: compBatCells
        Rectangle {
            radius: 32; color: root.cardBg
            ColumnLayout {
                anchors.fill: parent; anchors.margins: 16; spacing: 10
                Text { Layout.alignment: Qt.AlignHCenter; textFormat: Text.PlainText; text: root.pct + "%"; color: root.greenAcc; font.family: "sans-serif"; font.pixelSize: 22; font.bold: true }
                RowLayout {
                    Layout.fillWidth: true; Layout.fillHeight: true; spacing: 6
                    Repeater {
                        model: 5
                        delegate: Rectangle {
                            required property int index
                            Layout.fillWidth: true; Layout.fillHeight: true; radius: 8; color: root.trackBg; clip: true
                            readonly property real cellFill: Math.max(0, Math.min(1, (root.pct - index * 20) / 20))
                            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: parent.height * parent.cellFill; radius: 8; color: root.greenAcc }
                        }
                    }
                }
                Text { Layout.alignment: Qt.AlignHCenter; textFormat: Text.PlainText; text: root.chg ? "Charging" : "Standard Level"; color: root.fgSub; font.family: "sans-serif"; font.pixelSize: 10 }
            }
        }
    }

    // 4. BATTERY MATRIX (2x2 — single Canvas instead of 25 Rectangles)
    Component {
        id: compBatMatrix
        Rectangle {
            radius: 32; color: root.cardBg
            Canvas {
                anchors.fill: parent; anchors.margins: 16
                renderStrategy: Canvas.Cooperative
                property int p: root.pct
                property color fillC: root.greenAcc
                property color trkC: root.trackBg
                onPChanged: requestPaint(); onFillCChanged: requestPaint(); onTrkCChanged: requestPaint()
                onPaint: {
                    var ctx = getContext("2d"); ctx.clearRect(0, 0, width, height)
                    var gap = 5
                    var cw = (width - gap * 4) / 5
                    var ch = (height - gap * 4) / 5
                    for (var r = 0; r < 5; r++) {
                        var rowFromBottom = 4 - r
                        for (var c = 0; c < 5; c++) {
                            var cellIdx = rowFromBottom * 5 + c
                            ctx.fillStyle = ((cellIdx + 1) * 4 <= p) ? fillC : trkC
                            ctx.beginPath()
                            ctx.roundedRect(c * (cw + gap), r * (ch + gap), cw, ch, 6, 6)
                            ctx.fill()
                        }
                    }
                }
            }
        }
    }

    // 5. DEVICE INFO WIDE CIRCLES (4x2)
    Component {
        id: compWideCircles
        Rectangle {
            radius: 32; color: root.cardBg
            RowLayout {
                anchors.fill: parent; anchors.margins: 18; spacing: 12
                Repeater {
                    model: 4
                    delegate: ColumnLayout {
                        id: wcDel
                        required property int index
                        readonly property real p: index === 0 ? root.pct : (index === 1 ? root.d2.percentage : (index === 2 ? (root.sysStats.diskPct || 35) : (root.sysStats.memPct || 40)))
                        readonly property string val: index === 0 ? String(root.pct) : (index === 1 ? String(root.d2.percentage) : (index === 2 ? String(root.sysStats.diskUsed || 90) : String(root.sysStats.memUsed || 6.5)))
                        readonly property string lbl: index === 0 ? root.d1.name : (index === 1 ? root.d2.name : (index === 2 ? "GB Storage" : "GB Memory"))
                        readonly property color col: index < 2 ? root.greenAcc : (index === 2 ? root.cyanAcc : root.blueAcc)
                        Layout.fillWidth: true; spacing: 4
                        Canvas {
                            Layout.alignment: Qt.AlignHCenter; Layout.preferredWidth: 68; Layout.preferredHeight: 68
                            renderStrategy: Canvas.Cooperative; antialiasing: true
                            property real prog: wcDel.p / 100
                            property color col: wcDel.col
                            property color trk: root.trackBg
                            onProgChanged: requestPaint(); onColChanged: requestPaint(); onTrkChanged: requestPaint()
                            onPaint: {
                                var ctx = getContext("2d"); ctx.reset()
                                var cx = width / 2, cy = height / 2, r = width / 2 - 6
                                ctx.lineCap = "round"; ctx.lineWidth = 6
                                ctx.beginPath(); ctx.arc(cx, cy, r, 138 * Math.PI / 180, 402 * Math.PI / 180); ctx.strokeStyle = trk; ctx.stroke()
                                ctx.beginPath(); ctx.arc(cx, cy, r, 138 * Math.PI / 180, 138 * Math.PI / 180 + 264 * Math.PI / 180 * Math.max(0.05, prog)); ctx.strokeStyle = col; ctx.stroke()
                            }
                            Text { anchors.centerIn: parent; textFormat: Text.PlainText; text: wcDel.val; color: root.fgMain; font.family: "sans-serif"; font.pixelSize: 15; font.bold: true }
                        }
                        Text { Layout.alignment: Qt.AlignHCenter; Layout.preferredWidth: 72; elide: Text.ElideRight; horizontalAlignment: Text.AlignHCenter; textFormat: Text.PlainText; text: wcDel.lbl; color: root.fgSub; font.family: "sans-serif"; font.pixelSize: 10 }
                    }
                }
            }
        }
    }

    // 6. DEVICE INFO WIDE BARS (4x2)
    Component {
        id: compWideBars
        Rectangle {
            radius: 32; color: root.cardBg
            ColumnLayout {
                anchors.fill: parent; anchors.margins: 16; spacing: 8
                Repeater {
                    model: 4
                    delegate: Rectangle {
                        required property int index
                        readonly property real p: index === 0 ? root.pct : (index === 1 ? root.d2.percentage : (index === 2 ? (root.sysStats.diskPct || 35) : (root.sysStats.memPct || 40)))
                        readonly property string name: index === 0 ? root.d1.name : (index === 1 ? root.d2.name : (index === 2 ? "Storage" : "Memory"))
                        readonly property string val: index === 0 ? (root.pct + "%") : (index === 1 ? (root.d2.percentage + "%") : (index === 2 ? ((root.sysStats.diskUsed || 90) + " GB") : ((root.sysStats.memUsed || 6.5) + " GB")))
                        readonly property color col: index < 2 ? root.greenAcc : (index === 2 ? root.cyanAcc : root.blueAcc)
                        Layout.fillWidth: true; Layout.fillHeight: true; radius: 15; color: root.trackBg; clip: true
                        Rectangle { width: Math.max(24, parent.width * (parent.p / 100)); height: parent.height; radius: 15; color: parent.col }
                        Text { anchors.left: parent.left; anchors.leftMargin: 14; anchors.verticalCenter: parent.verticalCenter; textFormat: Text.PlainText; text: parent.name; color: root.onAcc(parent.col); font.family: "sans-serif"; font.pixelSize: 12; font.bold: true }
                        Text { anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; textFormat: Text.PlainText; text: parent.val; color: root.fgMain; font.family: "sans-serif"; font.pixelSize: 11; font.bold: true }
                    }
                }
            }
        }
    }

    // 7. BATTERY BAR (2x1)
    Component {
        id: compBatBar
        Rectangle {
            radius: 42; color: root.cardBg
            ColumnLayout {
                anchors.centerIn: parent; width: parent.width - 32; spacing: 6
                Row {
                    Layout.alignment: Qt.AlignHCenter; spacing: 4
                    Text { id: barPctTxt; textFormat: Text.PlainText; text: root.pct + "%"; color: root.fgMain; font.family: "sans-serif"; font.pixelSize: 16; font.bold: true }
                    Text { anchors.baseline: barPctTxt.baseline; textFormat: Text.PlainText; text: "Battery"; color: root.fgSub; font.family: "sans-serif"; font.pixelSize: 12 }
                }
                Rectangle {
                    Layout.fillWidth: true; Layout.preferredHeight: 18; radius: 9; color: root.trackBg
                    Rectangle { width: Math.max(18, parent.width * (root.pct / 100)); height: parent.height; radius: 9; color: root.greenAcc }
                }
            }
        }
    }

    // 8. BATTERY INFO BAR (4x1)
    Component {
        id: compBatInfoBar
        Rectangle {
            radius: 42; color: root.cardBg
            RowLayout {
                anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 18; spacing: 12
                Rectangle {
                    Layout.preferredWidth: 54; Layout.preferredHeight: 54; radius: 27; color: root.trackBg
                    Text { anchors.centerIn: parent; textFormat: Text.PlainText; text: "\u26a1"; color: root.fgMain; font.pixelSize: 22 }
                }
                Text { textFormat: Text.PlainText; text: root.pct + "%"; color: root.fgMain; font.family: "sans-serif"; font.pixelSize: 24; font.bold: true }
                ColumnLayout {
                    Layout.fillWidth: true; spacing: 6
                    Text { Layout.alignment: Qt.AlignHCenter; textFormat: Text.PlainText; text: root.chg ? "Charging" : "Standard Level"; color: root.fgSub; font.family: "sans-serif"; font.pixelSize: 11 }
                    Rectangle {
                        Layout.fillWidth: true; Layout.preferredHeight: 20; radius: 10; color: root.trackBg
                        Rectangle { width: Math.max(20, parent.width * (root.pct / 100)); height: parent.height; radius: 10; color: root.greenAcc }
                    }
                }
            }
        }
    }

    // 9. BATTERY VERTICAL (1x2)
    Component {
        id: compBatVert
        Rectangle {
            radius: 26; color: root.cardBg; clip: true
            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: parent.height * (root.pct / 100); radius: 26; color: root.greenAcc }
            Column {
                anchors.centerIn: parent; spacing: -2
                Text { anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: String(Math.floor(root.pct / 10)); color: root.onAcc(root.greenAcc); font.family: "sans-serif"; font.pixelSize: 22; font.bold: true }
                Text { anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: String(root.pct % 10); color: root.onAcc(root.greenAcc); font.family: "sans-serif"; font.pixelSize: 22; font.bold: true }
                Text { anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: "%"; color: root.onAcc(root.greenAcc); font.family: "sans-serif"; font.pixelSize: 18; font.bold: true }
            }
        }
    }

    // 10. BATTERY HORIZONTAL (2x1)
    Component {
        id: compBatHoriz
        Rectangle {
            radius: 26; color: root.cardBg; clip: true
            Rectangle { width: parent.width * (root.pct / 100); height: parent.height; radius: 26; color: root.greenAcc }
            Text { anchors.centerIn: parent; textFormat: Text.PlainText; text: root.pct + "%"; color: root.onAcc(root.greenAcc); font.family: "sans-serif"; font.pixelSize: 22; font.bold: true }
        }
    }

    // 11. BATTERY OVAL 1 / 4 (2x1)
    Component {
        id: compBatOval
        Rectangle {
            radius: 42; color: root.cardBg
            RowLayout {
                anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 18; spacing: 12
                Rectangle {
                    Layout.preferredWidth: 56; Layout.preferredHeight: 56; radius: 28; color: root.greenAcc
                    Text { anchors.centerIn: parent; textFormat: Text.PlainText; text: "\u26a1"; color: root.onAcc(root.greenAcc); font.pixelSize: 22 }
                }
                Column {
                    spacing: 0
                    Text { textFormat: Text.PlainText; text: root.pct + "%"; color: root.fgMain; font.family: "sans-serif"; font.pixelSize: root.variant === "bat_oval4" ? 22 : 16; font.bold: true }
                    Text { visible: root.variant === "bat_oval"; textFormat: Text.PlainText; text: "Battery"; color: root.greenAcc; font.family: "sans-serif"; font.pixelSize: 13; font.bold: true }
                }
            }
        }
    }

    // 12. BATTERY OVAL 2 (2x1)
    Component {
        id: compBatOval2
        Rectangle {
            radius: 42; color: root.cardBg
            Rectangle {
                anchors.centerIn: parent; width: parent.width - 36; height: 28; radius: 14; color: root.trackBg
                Rectangle { width: Math.max(28, parent.width * (root.pct / 100)); height: parent.height; radius: 14; color: root.greenAcc }
            }
        }
    }

    // 13. BATTERY OVAL 3 (2x1)
    Component {
        id: compBatOval3
        Rectangle {
            radius: 28; color: root.cardBg
            Text { anchors.centerIn: parent; textFormat: Text.PlainText; text: "BATTERY " + root.pct + "%"; color: root.fgMain; font.family: "sans-serif"; font.pixelSize: 18; font.bold: true }
        }
    }

    // 14. BATTERY WITH DEVICE NAME (4x2)
    Component {
        id: compBatDevName
        Rectangle {
            radius: 32; color: root.cardBg
            RowLayout {
                anchors.fill: parent; anchors.margins: 20; spacing: 16
                ColumnLayout {
                    Layout.fillWidth: true; Layout.fillHeight: true; spacing: 4
                    Text { textFormat: Text.PlainText; text: root.d1.name; color: root.fgMain; font.family: "sans-serif"; font.pixelSize: 15; font.bold: true }
                    Text { textFormat: Text.PlainText; text: root.pct + "%"; color: root.greenAcc; font.family: "sans-serif"; font.pixelSize: 34; font.bold: true }
                    Item { Layout.fillHeight: true }
                    Text { textFormat: Text.PlainText; text: "Status: " + (root.chg ? "Charging" : "Discharging"); color: root.fgSub; font.family: "sans-serif"; font.pixelSize: 11 }
                    Text { textFormat: Text.PlainText; text: "Connected: " + root.devices.length + " devices"; color: root.fgSub; font.family: "sans-serif"; font.pixelSize: 11 }
                }
                Rectangle {
                    Layout.preferredWidth: 48; Layout.fillHeight: true; radius: 24; color: root.trackBg; clip: true
                    Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: parent.height * (root.pct / 100); radius: 24; color: root.greenAcc }
                }
            }
        }
    }
}
