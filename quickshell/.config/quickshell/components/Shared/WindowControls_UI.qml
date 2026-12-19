// =========================================================================
// [UI] DEVX WINDOW CONTROLS — Left-Aligned Red / Yellow / Green Controls
// Manga-edit stylized traffic-light controls (Close / Minimize / Maximize)
// Selective hiding:
//   1) Per-window toggle: showWindowControls: false
//   2) Global exclusion list in ~/.config/quickshell/devx-ui.json:
//      "hiddenWindowControlsClasses": ["TARGET_WINDOW_CLASS", "title:Some Title"]
// =========================================================================
import QtQuick
import "../../theme"

Item {
    id: wcRoot

    property bool showWindowControls: true
    property string windowClass: ""
    property string windowTitle: ""
    property bool isMaximized: false
    property int buttonSize: 15
    property int buttonSpacing: 7

    readonly property bool controlsVisible: showWindowControls && !Theme.isWindowControlsHidden(windowClass, windowTitle)
    readonly property bool groupHovered: groupHover.hovered

    signal closeRequested()
    signal minimizeRequested()
    signal maximizeToggled()

    visible: controlsVisible
    implicitWidth: controlsVisible ? btnRow.implicitWidth : 0
    implicitHeight: controlsVisible ? (buttonSize + 8) : 0

    HoverHandler {
        id: groupHover
        enabled: wcRoot.controlsVisible
    }

    Row {
        id: btnRow
        anchors.verticalCenter: parent.verticalCenter
        spacing: wcRoot.buttonSpacing

        // 1. RED — Закрыть (Close)
        WcDotBtn {
            dotColor: "#FF3B5C"
            glyph: "×"
            tooltipText: "Закрыть"
            onTriggered: wcRoot.closeRequested()
        }

        // 2. YELLOW — Свернуть (Minimize)
        WcDotBtn {
            dotColor: "#F5B700"
            glyph: "−"
            tooltipText: "Свернуть"
            onTriggered: wcRoot.minimizeRequested()
        }

        // 3. GREEN — Развернуть / Уменьшить (Maximize / Restore)
        WcDotBtn {
            dotColor: "#22C55E"
            glyph: wcRoot.isMaximized ? "↙" : "+"
            tooltipText: wcRoot.isMaximized ? "Уменьшить" : "Развернуть"
            onTriggered: wcRoot.maximizeToggled()
        }
    }

    component WcDotBtn: Rectangle {
        id: dotBtn
        required property color dotColor
        required property string glyph
        property string tooltipText: ""
        signal triggered()

        width: wcRoot.buttonSize
        height: wcRoot.buttonSize
        // Manga-edit sharp-chamfered look when Manga style active, crisp circle/squircle on other OS styles
        radius: Theme.uiIsManga ? Math.max(3, Math.round(width * 0.28)) : Math.round(width * 0.5)
        color: dotMouse.pressed
               ? Qt.darker(dotColor, 1.18)
               : (dotMouse.containsMouse || wcRoot.groupHovered ? dotColor : Qt.alpha(dotColor, Theme.uiIsDark ? 0.86 : 0.92))
        border.width: 1
        border.color: dotMouse.containsMouse
                      ? (Theme.uiIsDark ? "#FFFFFF" : "#111216")
                      : Qt.darker(dotColor, 1.32)

        scale: dotMouse.pressed ? 0.88 : (dotMouse.containsMouse ? 1.14 : 1.0)
        Behavior on scale {
            enabled: !Theme.uiPerfMode && !Theme.uiReduceMotion
            NumberAnimation { duration: Theme.uiDur(120); easing.type: Easing.OutBack; easing.overshoot: 1.5 }
        }
        Behavior on color { ColorAnimation { duration: Theme.uiDur(100) } }

        // Crisp hover glyph (× / − / + or ↙)
        Text {
            anchors.centerIn: parent
            text: dotBtn.glyph
            visible: wcRoot.groupHovered || dotMouse.containsMouse
            color: "#0D0E12"
            font.family: Theme.uiFontMono
            font.pixelSize: Math.max(9, Math.round(dotBtn.width * 0.66))
            font.bold: true
            opacity: dotMouse.containsMouse ? 1.0 : 0.82
        }

        MouseArea {
            id: dotMouse
            anchors.fill: parent
            anchors.margins: -3
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: dotBtn.triggered()
        }
    }
}
