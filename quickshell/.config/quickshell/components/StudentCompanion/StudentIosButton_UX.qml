pragma ComponentBehavior: Bound

// =========================================================================
// [UX] STUDENT COMPANION — iOS Spring Tactile Button
// Drop-in replacement for SettingsKit_UI.SButton with always-on smooth
// iOS spring scale physics, concentric pill radius, and crisp contrast.
// =========================================================================
import QtQuick

Item {
    id: bt

    required property var ui
    property string text: ""
    property string icon: ""
    property bool primary: true
    property color tint: "transparent"

    signal clicked()

    readonly property bool allowAnim: !ui.reduceMotion && !ui.perfMode && ui.durMul > 0
    readonly property color base: tint.a > 0 ? tint : ui.accent
    readonly property color fgColor: primary ? ui.onColor(base) : (tint.a > 0 ? base : ui.cText)

    // Cached state colors (0 Qt.alpha / Qt.darker / Qt.lighter calls on hover/press)
    readonly property int btnRadius: Math.max(8, ui.r(14))
    readonly property color cPrimPressed: Qt.darker(base, 1.08)
    readonly property color cPrimHover: Qt.lighter(base, 1.05)
    readonly property color cPrimBorder: Qt.alpha(ui.onColor(base), 0.12)
    readonly property color cSecPressed: Qt.alpha(base, ui.isDark ? 0.24 : 0.16)
    readonly property color cSecHover: Qt.alpha(ui.cText, ui.isDark ? 0.12 : 0.085)
    readonly property color cSecNormal: Qt.alpha(ui.cText, ui.isDark ? 0.07 : 0.048)
    readonly property color cSecBorderHover: Qt.alpha(ui.cText, ui.isDark ? 0.18 : 0.14)
    readonly property color cSecBorderNormal: Qt.alpha(ui.cText, ui.isDark ? 0.11 : 0.09)

    implicitHeight: Math.round(36 * ui.densK)
    implicitWidth: btRow.implicitWidth + 32

    opacity: enabled ? (btM.pressed ? 0.86 : 1.0) : 0.44
    scale: !enabled ? 1.0 : (btM.pressed ? 0.94 : (btM.containsMouse ? 1.025 : 1.0))
    transformOrigin: Item.Center

    Behavior on scale {
        enabled: bt.allowAnim
        NumberAnimation {
            duration: btM.pressed ? 95 : 230
            easing.type: btM.pressed ? Easing.OutQuad : Easing.OutBack
            easing.overshoot: 1.18
        }
    }
    Behavior on opacity {
        enabled: bt.allowAnim
        NumberAnimation { duration: 110; easing.type: Easing.OutCubic }
    }

    Rectangle {
        anchors.fill: parent
        radius: bt.btnRadius
        color: bt.primary
               ? (btM.pressed ? bt.cPrimPressed : (btM.containsMouse ? bt.cPrimHover : bt.base))
               : (btM.pressed ? bt.cSecPressed : (btM.containsMouse ? bt.cSecHover : bt.cSecNormal))
        border.width: 1
        border.color: bt.primary
                      ? bt.cPrimBorder
                      : (btM.containsMouse ? bt.cSecBorderHover : bt.cSecBorderNormal)

        Behavior on color {
            enabled: bt.allowAnim
            ColorAnimation { duration: 140 }
        }
        Behavior on border.color {
            enabled: bt.allowAnim
            ColorAnimation { duration: 140 }
        }

        Row {
            id: btRow
            anchors.centerIn: parent
            spacing: 7

            Text {
                visible: bt.icon !== ""
                anchors.verticalCenter: parent.verticalCenter
                text: bt.icon
                textFormat: Text.PlainText
                color: bt.fgColor
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: Math.max(11, bt.ui.fs(12))
            }

            Text {
                visible: bt.text !== ""
                anchors.verticalCenter: parent.verticalCenter
                text: bt.text
                textFormat: Text.PlainText
                color: bt.fgColor
                font.family: bt.ui.fontUi
                font.pixelSize: bt.ui.fs(12)
                font.weight: bt.primary ? Font.DemiBold : Font.Medium
                font.bold: bt.primary
            }
        }
    }

    MouseArea {
        id: btM
        anchors.fill: parent
        hoverEnabled: true
        enabled: bt.enabled
        cursorShape: Qt.PointingHandCursor
        onClicked: bt.clicked()
    }
}
