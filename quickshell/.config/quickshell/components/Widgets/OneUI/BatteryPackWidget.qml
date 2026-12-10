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

    readonly property color _cardBgRaw: styleMode === "dark" ? "#1c1e24" : (styleMode === "light" ? "#fafafb" : Qt.rgba(Theme.bgElevated.r, Theme.bgElevated.g, Theme.bgElevated.b, 1.0))
    readonly property color cardBg: root.surfaceOpacity <= 0.01 ? "transparent" : Qt.rgba(_cardBgRaw.r, _cardBgRaw.g, _cardBgRaw.b, root.surfaceOpacity)
    readonly property color fgMain: styleMode === "dark" ? "#f9fafb" : (styleMode === "light" ? "#111318" : Theme.textPrimary)
    readonly property color fgSub: styleMode === "dark" ? "#9ca3af" : (styleMode === "light" ? "#6b7280" : Theme.textSecondary)
    readonly property color trackBg: styleMode === "light" ? "#e5e7eb" : Qt.rgba(fgMain.r, fgMain.g, fgMain.b, 0.14)
    readonly property color greenAcc: styleMode === "auto" ? Theme.accentPrimary : "#10b981"
    readonly property color cyanAcc: styleMode === "auto" ? Qt.darker(Theme.accentPrimary, 1.15) : "#06b6d4"
    readonly property color blueAcc: styleMode === "auto" ? Qt.lighter(Theme.accentPrimary, 1.18) : "#3b82f6"

    function onAcc(c) {
        return (0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b) > 0.55 ? "#111318" : "#ffffff"
    }

    readonly property bool is2x1: variant === "bat_bar" || variant === "bat_oval" || variant === "bat_oval2" || variant === "bat_oval3" || variant === "bat_oval4" || variant === "bat_horiz"
    readonly property bool is1x2: variant === "bat_vert"
    readonly property bool is4x1: variant === "bat_info_bar"
    readonly property bool is4x2: variant === "dev_info_wide_c" || variant === "dev_info_wide_b" || variant === "bat_dev_name"

    implicitWidth: is1x2 ? 84 : (is4x1 || is4x2 ? 370 : 178)
    implicitHeight: (is2x1 || is4x1) ? 84 : 178

    // 1. DEVICE INFO (2x2)
    Rectangle {
        visible: root.variant === "dev_info"
        anchors.fill: parent; radius: 32; color: root.cardBg
        ColumnLayout {
            anchors.fill: parent; anchors.margins: 14; spacing: 7
            Repeater {
                model: [
                    { pct: root.pct, txt: root.pct + "%", col: root.greenAcc },
                    { pct: root.d2.percentage, txt: root.d2.percentage + "%", col: root.greenAcc },
                    { pct: root.sysStats.diskPct || 35, txt: (root.sysStats.diskUsed || 90) + " GB", col: root.cyanAcc },
                    { pct: root.sysStats.memPct || 40, txt: (root.sysStats.memUsed || 6.5) + " GB", col: root.blueAcc }
                ]
                delegate: Rectangle {
                    required property var modelData
                    Layout.fillWidth: true; Layout.fillHeight: true; radius: 14; color: root.trackBg; clip: true
                    Rectangle { width: Math.max(20, parent.width * (modelData.pct / 100)); height: parent.height; radius: 14; color: modelData.col }
                    Text { anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter; text: modelData.txt; color: root.fgMain; font.family: "sans-serif"; font.pixelSize: 10; font.bold: true }
                }
            }
        }
    }

    // 2. BATTERY PROGRESS (2x2)
    Rectangle {
        visible: root.variant === "bat_prog"
        anchors.fill: parent; radius: 32; color: root.cardBg
        ColumnLayout {
            anchors.fill: parent; anchors.margins: 18; spacing: 4
            Text { text: "Battery"; color: root.greenAcc; font.family: "sans-serif"; font.pixelSize: 16; font.bold: true }
            Item { Layout.fillHeight: true }
            Text { text: root.pct + "%"; color: root.fgMain; font.family: "sans-serif"; font.pixelSize: 24; font.bold: true }
            Text { text: root.chg ? "Charging" : "Standard Level"; color: root.fgSub; font.family: "sans-serif"; font.pixelSize: 11 }
            Rectangle {
                Layout.fillWidth: true; height: 22; radius: 11; color: root.trackBg
                Rectangle { width: Math.max(22, parent.width * (root.pct / 100)); height: parent.height; radius: 11; color: root.greenAcc }
            }
        }
    }

    // 3. BATTERY CELLS (2x2)
    Rectangle {
        visible: root.variant === "bat_cells"
        anchors.fill: parent; radius: 32; color: root.cardBg
        ColumnLayout {
            anchors.fill: parent; anchors.margins: 16; spacing: 10
            Text { Layout.alignment: Qt.AlignHCenter; text: root.pct + "%"; color: root.greenAcc; font.family: "sans-serif"; font.pixelSize: 22; font.bold: true }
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
            Text { Layout.alignment: Qt.AlignHCenter; text: root.chg ? "Charging" : "Standard Level"; color: root.fgSub; font.family: "sans-serif"; font.pixelSize: 10 }
        }
    }

    // 4. BATTERY MATRIX (2x2 — 5x5 квадратов)
    Rectangle {
        visible: root.variant === "bat_matrix"
        anchors.fill: parent; radius: 32; color: root.cardBg
        GridLayout {
            anchors.fill: parent; anchors.margins: 16; columns: 5; rowSpacing: 5; columnSpacing: 5
            Repeater {
                model: 25
                delegate: Rectangle {
                    required property int index
                    readonly property int rowFromBottom: 4 - Math.floor(index / 5)
                    readonly property int cellIdx: rowFromBottom * 5 + (index % 5)
                    readonly property bool filled: ((cellIdx + 1) * 4) <= root.pct
                    Layout.fillWidth: true; Layout.fillHeight: true; radius: 6
                    color: filled ? root.greenAcc : root.trackBg
                }
            }
        }
    }

    // 5. DEVICE INFO WIDE CIRCLES (4x2)
    Rectangle {
        visible: root.variant === "dev_info_wide_c"
        anchors.fill: parent; radius: 32; color: root.cardBg
        RowLayout {
            anchors.fill: parent; anchors.margins: 18; spacing: 12
            Repeater {
                model: [
                    { pct: root.pct, val: String(root.pct), lbl: root.d1.name, col: root.greenAcc },
                    { pct: root.d2.percentage, val: String(root.d2.percentage), lbl: root.d2.name, col: root.greenAcc },
                    { pct: root.sysStats.diskPct || 35, val: String(root.sysStats.diskUsed || 90), lbl: "GB Storage", col: root.cyanAcc },
                    { pct: root.sysStats.memPct || 40, val: String(root.sysStats.memUsed || 6.5), lbl: "GB Memory", col: root.blueAcc }
                ]
                delegate: ColumnLayout {
                    required property var modelData
                    Layout.fillWidth: true; spacing: 4
                    Canvas {
                        Layout.alignment: Qt.AlignHCenter; width: 68; height: 68; antialiasing: true
                        property real prog: modelData.pct / 100
                        property color col: modelData.col
                        onProgChanged: requestPaint()
                        onPaint: {
                            var ctx = getContext("2d"); ctx.reset()
                            var cx = width/2, cy = height/2, r = width/2 - 6
                            ctx.lineCap = "round"; ctx.lineWidth = 6
                            ctx.beginPath(); ctx.arc(cx, cy, r, 138*Math.PI/180, 402*Math.PI/180); ctx.strokeStyle = root.trackBg; ctx.stroke()
                            ctx.beginPath(); ctx.arc(cx, cy, r, 138*Math.PI/180, 138*Math.PI/180 + 264*Math.PI/180 * Math.max(0.05, prog)); ctx.strokeStyle = col; ctx.stroke()
                        }
                        Text { anchors.centerIn: parent; text: modelData.val; color: root.fgMain; font.family: "sans-serif"; font.pixelSize: 15; font.bold: true }
                    }
                    Text { Layout.alignment: Qt.AlignHCenter; width: 72; elide: Text.ElideRight; horizontalAlignment: Text.AlignHCenter; text: modelData.lbl; color: root.fgSub; font.family: "sans-serif"; font.pixelSize: 10 }
                }
            }
        }
    }

    // 6. DEVICE INFO WIDE BARS (4x2)
    Rectangle {
        visible: root.variant === "dev_info_wide_b"
        anchors.fill: parent; radius: 32; color: root.cardBg
        ColumnLayout {
            anchors.fill: parent; anchors.margins: 16; spacing: 8
            Repeater {
                model: [
                    { pct: root.pct, name: root.d1.name, val: root.pct + "%", col: root.greenAcc },
                    { pct: root.d2.percentage, name: root.d2.name, val: root.d2.percentage + "%", col: root.greenAcc },
                    { pct: root.sysStats.diskPct || 35, name: "Storage", val: (root.sysStats.diskUsed || 90) + " GB", col: root.cyanAcc },
                    { pct: root.sysStats.memPct || 40, name: "Memory", val: (root.sysStats.memUsed || 6.5) + " GB", col: root.blueAcc }
                ]
                delegate: Rectangle {
                    required property var modelData
                    Layout.fillWidth: true; Layout.fillHeight: true; radius: 15; color: root.trackBg; clip: true
                    Rectangle { width: Math.max(24, parent.width * (modelData.pct / 100)); height: parent.height; radius: 15; color: modelData.col }
                    Text { anchors.left: parent.left; anchors.leftMargin: 14; anchors.verticalCenter: parent.verticalCenter; text: modelData.name; color: root.onAcc(modelData.col); font.family: "sans-serif"; font.pixelSize: 12; font.bold: true }
                    Text { anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; text: modelData.val; color: root.fgMain; font.family: "sans-serif"; font.pixelSize: 11; font.bold: true }
                }
            }
        }
    }

    // 7. BATTERY BAR (2x1)
    Rectangle {
        visible: root.variant === "bat_bar"
        anchors.fill: parent; radius: 42; color: root.cardBg
        ColumnLayout {
            anchors.centerIn: parent; width: parent.width - 32; spacing: 6
            Row {
                anchors.horizontalCenter: parent.horizontalCenter; spacing: 4
                Text { text: root.pct + "%"; color: root.fgMain; font.family: "sans-serif"; font.pixelSize: 16; font.bold: true }
                Text { anchors.baseline: parent.children[0].baseline; text: "Battery"; color: root.fgSub; font.family: "sans-serif"; font.pixelSize: 12 }
            }
            Rectangle {
                Layout.fillWidth: true; height: 18; radius: 9; color: root.trackBg
                Rectangle { width: Math.max(18, parent.width * (root.pct / 100)); height: parent.height; radius: 9; color: root.greenAcc }
            }
        }
    }

    // 8. BATTERY INFO BAR (4x1)
    Rectangle {
        visible: root.variant === "bat_info_bar"
        anchors.fill: parent; radius: 42; color: root.cardBg
        RowLayout {
            anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 18; spacing: 12
            Rectangle {
                width: 54; height: 54; radius: 27; color: root.trackBg
                Text { anchors.centerIn: parent; text: "\u26a1"; color: root.fgMain; font.pixelSize: 22 }
            }
            Text { text: root.pct + "%"; color: root.fgMain; font.family: "sans-serif"; font.pixelSize: 24; font.bold: true }
            ColumnLayout {
                Layout.fillWidth: true; spacing: 6
                Text { Layout.alignment: Qt.AlignHCenter; text: root.chg ? "Charging" : "Standard Level"; color: root.fgSub; font.family: "sans-serif"; font.pixelSize: 11 }
                Rectangle {
                    Layout.fillWidth: true; height: 20; radius: 10; color: root.trackBg
                    Rectangle { width: Math.max(20, parent.width * (root.pct / 100)); height: parent.height; radius: 10; color: root.greenAcc }
                }
            }
        }
    }

    // 9. BATTERY VERTICAL (1x2)
    Rectangle {
        visible: root.variant === "bat_vert"
        anchors.fill: parent; radius: 26; color: root.cardBg; clip: true
        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: parent.height * (root.pct / 100); radius: 26; color: root.greenAcc }
        Column {
            anchors.centerIn: parent; spacing: -2
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: Math.floor(root.pct / 10); color: root.onAcc(root.greenAcc); font.family: "sans-serif"; font.pixelSize: 22; font.bold: true }
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.pct % 10; color: root.onAcc(root.greenAcc); font.family: "sans-serif"; font.pixelSize: 22; font.bold: true }
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: "%"; color: root.onAcc(root.greenAcc); font.family: "sans-serif"; font.pixelSize: 18; font.bold: true }
        }
    }

    // 10. BATTERY HORIZONTAL (2x1)
    Rectangle {
        visible: root.variant === "bat_horiz"
        anchors.fill: parent; radius: 26; color: root.cardBg; clip: true
        Rectangle { width: parent.width * (root.pct / 100); height: parent.height; radius: 26; color: root.greenAcc }
        Text { anchors.centerIn: parent; text: root.pct + "%"; color: root.onAcc(root.greenAcc); font.family: "sans-serif"; font.pixelSize: 22; font.bold: true }
    }

    // 11. BATTERY OVAL 1 / 4 (2x1)
    Rectangle {
        visible: root.variant === "bat_oval" || root.variant === "bat_oval4"
        anchors.fill: parent; radius: 42; color: root.cardBg
        RowLayout {
            anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 18; spacing: 12
            Rectangle {
                width: 56; height: 56; radius: 28; color: root.greenAcc
                Text { anchors.centerIn: parent; text: "\u26a1"; color: root.onAcc(root.greenAcc); font.pixelSize: 22 }
            }
            Column {
                spacing: 0
                Text { text: root.pct + "%"; color: root.fgMain; font.family: "sans-serif"; font.pixelSize: root.variant === "bat_oval4" ? 22 : 16; font.bold: true }
                Text { visible: root.variant === "bat_oval"; text: "Battery"; color: root.greenAcc; font.family: "sans-serif"; font.pixelSize: 13; font.bold: true }
            }
        }
    }

    // 12. BATTERY OVAL 2 (2x1)
    Rectangle {
        visible: root.variant === "bat_oval2"
        anchors.fill: parent; radius: 42; color: root.cardBg
        Rectangle {
            anchors.centerIn: parent; width: parent.width - 36; height: 28; radius: 14; color: root.trackBg
            Rectangle { width: Math.max(28, parent.width * (root.pct / 100)); height: parent.height; radius: 14; color: root.greenAcc }
        }
    }

    // 13. BATTERY OVAL 3 (2x1)
    Rectangle {
        visible: root.variant === "bat_oval3"
        anchors.fill: parent; radius: 28; color: root.cardBg
        Text { anchors.centerIn: parent; text: "BATTERY " + root.pct + "%"; color: root.fgMain; font.family: "sans-serif"; font.pixelSize: 18; font.bold: true }
    }

    // 14. BATTERY WITH DEVICE NAME (4x2)
    Rectangle {
        visible: root.variant === "bat_dev_name"
        anchors.fill: parent; radius: 32; color: root.cardBg
        RowLayout {
            anchors.fill: parent; anchors.margins: 20; spacing: 16
            ColumnLayout {
                Layout.fillWidth: true; Layout.fillHeight: true; spacing: 4
                Text { text: root.d1.name; color: root.fgMain; font.family: "sans-serif"; font.pixelSize: 15; font.bold: true }
                Text { text: root.pct + "%"; color: root.greenAcc; font.family: "sans-serif"; font.pixelSize: 34; font.bold: true }
                Item { Layout.fillHeight: true }
                Text { text: "Status: " + (root.chg ? "Charging" : "Discharging"); color: root.fgSub; font.family: "sans-serif"; font.pixelSize: 11 }
                Text { text: "Connected: " + root.devices.length + " devices"; color: root.fgSub; font.family: "sans-serif"; font.pixelSize: 11 }
            }
            Rectangle {
                width: 48; Layout.fillHeight: true; radius: 24; color: root.trackBg; clip: true
                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: parent.height * (root.pct / 100); radius: 24; color: root.greenAcc }
            }
        }
    }
}
