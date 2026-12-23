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

    readonly property bool allowAnim: !ui.reduceMotion
    readonly property color base: tint.a > 0 ? tint : ui.accent
    readonly property color fgColor: primary ? ui.onColor(base) : (tint.a > 0 ? base : ui.cText)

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
        radius: Math.max(8, bt.ui.r(14))
        color: bt.primary
               ? (btM.pressed ? Qt.darker(bt.base, 1.08) : (btM.containsMouse ? Qt.lighter(bt.base, 1.05) : bt.base))
               : (btM.pressed
                  ? Qt.alpha(bt.base, bt.ui.isDark ? 0.24 : 0.16)
                  : (btM.containsMouse
                     ? Qt.alpha(bt.ui.cText, bt.ui.isDark ? 0.12 : 0.085)
                     : (bt.ui.isDark ? Qt.alpha(bt.ui.cText, 0.07) : Qt.alpha(bt.ui.cText, 0.048))))
        border.width: 1
        border.color: bt.primary
                      ? Qt.alpha(bt.ui.onColor(bt.base), 0.12)
                      : (btM.containsMouse
                         ? Qt.alpha(bt.ui.cText, bt.ui.isDark ? 0.18 : 0.14)
                         : Qt.alpha(bt.ui.cText, bt.ui.isDark ? 0.11 : 0.09))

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
                color: bt.fgColor
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: Math.max(11, bt.ui.fs(12))
            }

            Text {
                visible: bt.text !== ""
                anchors.verticalCenter: parent.verticalCenter
                text: bt.text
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
