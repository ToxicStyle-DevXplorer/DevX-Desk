pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../../../theme"

Item {
    id: root
    property string variant: "st_bar"
    property string styleMode: "auto"
    property real surfaceOpacity: 1.0
    property var screenData: ({ totalSeconds: 5400, apps: [{ name: "YouTube", seconds: 2400 }, { name: "Telegram", seconds: 1800 }, { name: "Browser", seconds: 1200 }], otherSeconds: 0 })

    readonly property bool is2x1: variant === "st_oval" || variant === "st_oval_2"
    implicitWidth: 180
    implicitHeight: is2x1 ? 86 : 180
    width: implicitWidth
    height: implicitHeight

    function isBright(c) { return (0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b) > 0.56 }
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
    readonly property color trackBg: useDark ? "#2c313c" : "#e2e6ed"
    readonly property color greenCol: "#10b981"
    readonly property color blueCol: styleMode === "auto" ? sysAcc : "#3b82f6"
    readonly property color tealCol: "#06b6d4"

    readonly property int totSec: (screenData && screenData.totalSeconds > 0) ? screenData.totalSeconds : 4800
    readonly property string timeStr: {
        var h = Math.floor(totSec / 3600)
        var m = Math.floor((totSec % 3600) / 60)
        return h + "h " + m + "m"
    }
    readonly property var topApps: (screenData && screenData.apps && screenData.apps.length > 0) ? screenData.apps.slice(0, 3) : [{ name: "YouTube", seconds: 2000 }, { name: "Browser", seconds: 1600 }, { name: "Code", seconds: 1200 }]
    readonly property real fillRatio: Math.min(1.0, Math.max(0.18, totSec / 28800))

    Rectangle {
        anchors.fill: parent
        radius: root.is2x1 ? height / 2 : 26
        color: root.bgCard
        border.color: Qt.rgba(root.fgPrimary.r, root.fgPrimary.g, root.fgPrimary.b, 0.08)
        border.width: 1

        Loader {
            anchors.fill: parent
            sourceComponent: {
                switch (root.variant) {
                case "st_bar": return compBar
                case "st_ring": return compRing
                case "st_oval": return compOval
                case "st_oval_2": return compOval2
                default: return compBar
                }
            }
        }
    }

    // 1. Screen Time Bar (2x2)
    Component {
        id: compBar
        ColumnLayout {
            anchors.fill: parent; anchors.margins: 18; spacing: 8
            Text { textFormat: Text.PlainText; text: "Screen Time"; color: root.greenCol; font.pixelSize: 15; font.weight: Font.Black }
            Item { Layout.fillHeight: true }
            Text { textFormat: Text.PlainText; text: root.timeStr; color: root.fgPrimary; font.pixelSize: 22; font.weight: Font.Black }
            Rectangle {
                Layout.fillWidth: true; Layout.preferredHeight: 24; radius: 12; color: root.trackBg
                Rectangle { width: parent.width * root.fillRatio; height: parent.height; radius: 12; color: root.greenCol }
            }
        }
    }

    // 2. Screen Time Ring (2x2)
    Component {
        id: compRing
        ColumnLayout {
            anchors.fill: parent; anchors.margins: 18; spacing: 6
            Column {
                spacing: 4
                Repeater {
                    model: root.topApps
                    delegate: Row {
                        required property var modelData
                        required property int index
                        spacing: 6
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 6; height: 6; radius: 3
                            color: parent.index === 0 ? root.greenCol : (parent.index === 1 ? root.blueCol : root.tealCol)
                        }
                        Text {
                            textFormat: Text.PlainText; text: parent.modelData.name || "App"; color: root.fgPrimary; font.pixelSize: 11; font.bold: true
                            elide: Text.ElideRight; width: 120
                        }
                    }
                }
            }
            Item { Layout.fillHeight: true }
            Text { textFormat: Text.PlainText; text: root.timeStr; color: root.fgPrimary; font.pixelSize: 22; font.weight: Font.Black }
            Rectangle {
                Layout.fillWidth: true; Layout.preferredHeight: 22; radius: 11; color: root.trackBg; clip: true
                Row {
                    anchors.left: parent.left; anchors.top: parent.top; anchors.bottom: parent.bottom
                    width: parent.width * 0.85
                    Rectangle { width: parent.width * 0.45; height: parent.height; radius: 11; color: root.greenCol }
                    Rectangle { width: parent.width * 0.35; height: parent.height; color: root.blueCol }
                    Rectangle { width: parent.width * 0.20; height: parent.height; radius: 11; color: root.tealCol }
                }
            }
        }
    }

    // 3. Screen Time Oval (2x1 - segmented)
    Component {
        id: compOval
        ColumnLayout {
            anchors.fill: parent; anchors.leftMargin: 18; anchors.rightMargin: 18; anchors.topMargin: 14; anchors.bottomMargin: 14; spacing: 6
            Text { Layout.alignment: Qt.AlignHCenter; textFormat: Text.PlainText; text: root.timeStr; color: root.fgPrimary; font.pixelSize: 18; font.weight: Font.Black }
            Rectangle {
                Layout.fillWidth: true; Layout.preferredHeight: 18; radius: 9; color: root.trackBg; clip: true
                Row {
                    anchors.left: parent.left; anchors.top: parent.top; anchors.bottom: parent.bottom
                    width: parent.width * 0.85
                    Rectangle { width: parent.width * 0.45; height: parent.height; radius: 9; color: root.greenCol }
                    Rectangle { width: parent.width * 0.35; height: parent.height; color: root.blueCol }
                    Rectangle { width: parent.width * 0.20; height: parent.height; radius: 9; color: root.tealCol }
                }
            }
        }
    }

    // 4. Screen Time Oval 2 (2x1 - single green bar)
    Component {
        id: compOval2
        ColumnLayout {
            anchors.fill: parent; anchors.leftMargin: 18; anchors.rightMargin: 18; anchors.topMargin: 14; anchors.bottomMargin: 14; spacing: 6
            Text { Layout.alignment: Qt.AlignHCenter; textFormat: Text.PlainText; text: root.timeStr; color: root.fgPrimary; font.pixelSize: 18; font.weight: Font.Black }
            Rectangle {
                Layout.fillWidth: true; Layout.preferredHeight: 18; radius: 9; color: root.trackBg
                Rectangle { width: parent.width * root.fillRatio; height: parent.height; radius: 9; color: root.greenCol }
            }
        }
    }
}
