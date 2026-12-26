// =========================================================================
// [UI] DEVX COMPONENT STYLE TRIGGER — Compact Brush Button (26x26)
// Targeted signal updates: only THIS button refreshes when its moduleId
// changes (0 cascade across 20+ other buttons). 0 Timers, 0 Canvas, 0 clip.
// =========================================================================
pragma ComponentBehavior: Bound
import QtQuick
import "../../theme"

Item {
    id: btnRoot

    required property string moduleId
    property string moduleTitle: ""
    property int btnSize: 26

    property var st: Theme.resolveStyle(moduleId)
    readonly property bool hasOverride: st.hasOverride
    readonly property bool animOk: !Theme.uiPerfMode && !Theme.uiReduceMotion && st.allowAnims

    // Кэшированные цвета состояний (0 Qt.alpha в биндингах при ховере/нажатии)
    readonly property color cPressedBg: Qt.alpha(st.accent, st.isDark ? 0.28 : 0.22)
    readonly property color cHoverBg: Qt.alpha(st.accent, st.isDark ? 0.18 : 0.14)
    readonly property color cActiveBg: Qt.alpha(st.accent, st.isDark ? 0.14 : 0.11)
    readonly property color cNormalBg: Qt.alpha(st.text, st.isDark ? 0.06 : 0.05)
    readonly property color cBorderActive: Qt.alpha(st.accent, 0.65)
    readonly property color cBorderHover: Qt.alpha(st.accent, 0.45)

    onModuleIdChanged: st = Theme.resolveStyle(moduleId)

    Connections {
        target: Theme
        function onComponentOverrideChanged(id: string): void {
            if (id === "" || id === btnRoot.moduleId) {
                btnRoot.st = Theme.resolveStyle(btnRoot.moduleId);
            }
        }
    }

    implicitWidth: btnSize
    implicitHeight: btnSize
    width: btnSize
    height: btnSize

    Rectangle {
        id: face
        anchors.fill: parent
        radius: btnRoot.st.rad(8)
        color: btnMouse.pressed
               ? btnRoot.cPressedBg
               : (btnHover.hovered
                  ? btnRoot.cHoverBg
                  : (btnRoot.hasOverride ? btnRoot.cActiveBg : btnRoot.cNormalBg))
        border.width: 1
        border.color: btnRoot.hasOverride
                      ? btnRoot.cBorderActive
                      : (btnHover.hovered ? btnRoot.cBorderHover : btnRoot.st.border)

        scale: btnMouse.pressed ? 0.92 : (btnHover.hovered && btnRoot.animOk ? 1.04 : 1.0)

        Behavior on scale {
            enabled: btnRoot.animOk
            NumberAnimation {
                duration: btnRoot.st.dur(140)
                easing.type: btnRoot.st.easeEmph
                easing.overshoot: Math.min(1.6, Math.max(1.0, btnRoot.st.overshoot))
            }
        }
        Behavior on color {
            enabled: btnRoot.animOk
            ColorAnimation { duration: btnRoot.st.dur(120) }
        }
        Behavior on border.color {
            enabled: btnRoot.animOk
            ColorAnimation { duration: btnRoot.st.dur(120) }
        }

        Text {
            anchors.centerIn: parent
            text: "\uf1fc"
            textFormat: Text.PlainText
            font.family: Theme.uiFontMono
            font.pixelSize: 12
            color: (btnRoot.hasOverride || btnHover.hovered) ? btnRoot.st.accent : btnRoot.st.textDim
            Behavior on color {
                enabled: btnRoot.animOk
                ColorAnimation { duration: btnRoot.st.dur(120) }
            }
        }

        // Индикатор активного персонального стиля
        Rectangle {
            visible: btnRoot.hasOverride
            width: 5
            height: 5
            radius: 2.5
            anchors.top: parent.top
            anchors.right: parent.right
            anchors.topMargin: 3
            anchors.rightMargin: 3
            color: btnRoot.st.accent
        }
    }

    HoverHandler {
        id: btnHover
        enabled: btnRoot.visible
    }

    MouseArea {
        id: btnMouse
        anchors.fill: parent
        hoverEnabled: false
        cursorShape: Qt.PointingHandCursor
        onClicked: Theme.openComponentStyle(btnRoot.moduleId, btnRoot.moduleTitle !== "" ? btnRoot.moduleTitle : btnRoot.moduleId)
    }
}
