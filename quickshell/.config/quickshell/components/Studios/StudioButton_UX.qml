pragma ComponentBehavior: Bound
import QtQuick
import "../../theme"

// =========================================================================
// [UX] DEVX STUDIO BUTTON — Tactile iOS Spring Physics (strictly Theme colors)
// Zero glass/blur; pure GPU scale + cached Theme colors.
// =========================================================================
Rectangle {
    id: btn

    property string label: ""
    property string icon: ""
    property bool primary: false
    property bool danger: false
    property bool active: false
    property bool mono: false
    property bool compact: false
    property int hPad: compact ? 7 : 10
    property int fontSize: Math.round((compact ? 9 : 11) * Theme.uiFontScale)
    property int iconSize: Math.round((compact ? 10 : 11) * Theme.uiFontScale)
    signal triggered()

    readonly property bool allowAnim: !Theme.uiPerfMode && !Theme.uiReduceMotion && Theme.uiAllowAnims
    readonly property color accentCol: Theme.uiAccent
    readonly property color dangerCol: Theme.uiDanger
    readonly property color fgOnAccent: Theme.uiOnAccent
    readonly property color textCol: Theme.uiText
    readonly property color textDimCol: Theme.uiTextDim

    readonly property color bgRest: primary
        ? accentCol
        : (danger
            ? Qt.alpha(dangerCol, 0.16)
            : (active ? Qt.alpha(accentCol, 0.18) : Qt.alpha(textCol, 0.06)))
    readonly property color bgHover: primary
        ? Qt.lighter(accentCol, 1.09)
        : (danger
            ? Qt.alpha(dangerCol, 0.28)
            : (active ? Qt.alpha(accentCol, 0.25) : Qt.alpha(textCol, 0.12)))
    readonly property color borderRest: primary
        ? accentCol
        : (danger
            ? Qt.alpha(dangerCol, 0.45)
            : (active ? Qt.alpha(accentCol, 0.50) : Qt.alpha(textCol, 0.11)))
    readonly property color borderHover: primary
        ? Qt.lighter(accentCol, 1.12)
        : (danger
            ? Qt.alpha(dangerCol, 0.68)
            : (active ? Qt.alpha(accentCol, 0.72) : Qt.alpha(textCol, 0.22)))

    implicitHeight: compact ? 24 : 28
    implicitWidth: Math.max(implicitHeight, row.implicitWidth + hPad * 2)
    radius: Theme.uiRad(compact ? 6 : 8)
    color: btnM.containsMouse && btn.enabled ? bgHover : bgRest
    border.width: 1
    border.color: btnM.containsMouse && btn.enabled ? borderHover : borderRest
    opacity: btn.enabled ? (btnM.pressed ? 0.86 : 1.0) : 0.42
    scale: !btn.enabled ? 1.0 : (btnM.pressed ? 0.94 : (btnM.containsMouse ? 1.025 : 1.0))

    Behavior on scale {
        enabled: btn.allowAnim
        NumberAnimation {
            duration: btnM.pressed ? 90 : 220
            easing.type: btnM.pressed ? Easing.OutQuad : Easing.OutBack
            easing.overshoot: 1.18
        }
    }
    Behavior on color {
        enabled: btn.allowAnim
        ColorAnimation { duration: 130 }
    }
    Behavior on border.color {
        enabled: btn.allowAnim
        ColorAnimation { duration: 130 }
    }

    Row {
        id: row
        anchors.centerIn: parent
        spacing: (btn.icon !== "" && btn.label !== "") ? 5 : 0

        Text {
            visible: btn.icon !== ""
            text: btn.icon
            textFormat: Text.PlainText
            anchors.verticalCenter: parent.verticalCenter
            color: btn.primary ? btn.fgOnAccent : (btn.danger ? btn.dangerCol : (btn.active ? btn.accentCol : btn.textCol))
            font.family: Theme.uiFontMono
            font.pixelSize: btn.iconSize
        }

        Text {
            visible: btn.label !== ""
            text: btn.label
            textFormat: Text.PlainText
            anchors.verticalCenter: parent.verticalCenter
            color: btn.primary ? btn.fgOnAccent : (btn.danger ? btn.dangerCol : (btn.active ? btn.accentCol : btn.textCol))
            font.family: btn.mono ? Theme.uiFontMono : Theme.uiFontDisplay
            font.pixelSize: btn.fontSize
            font.bold: btn.primary || btn.active
        }
    }

    MouseArea {
        id: btnM
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: btn.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: if (btn.enabled) btn.triggered()
    }
}
