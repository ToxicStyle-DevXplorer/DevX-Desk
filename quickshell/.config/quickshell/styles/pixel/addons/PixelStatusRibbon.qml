// =========================================================================
// [ADDON] PIXEL OS CONCEPT — PixelStatusRibbon (8-bit CRT Corner HUD)
// Isolated Concept Pack addon mounted ONLY when the `pixel` style is active.
// 60-144 FPS: 0 Canvas/FBO, Text.QtRendering, integer font.pixelSize,
// 0% CPU when hidden or when another style is selected, Dark/Light contrast.
// Contract: open, addonId, toggle(), open(), close(), handleAction(name, arg)
// =========================================================================
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import "../../../theme"

PanelWindow {
    id: hudWin

    property string addonId: "pixel-hud"
    property bool open: true
    property bool compact: false
    property string clockText: Qt.formatTime(new Date(), "HH:mm")

    function toggle(): void { hudWin.open = !hudWin.open; }
    function openHud(): void { hudWin.open = true; }
    function close(): void { hudWin.open = false; }
    function handleAction(actionName: string, payload: string): void {
        if (actionName === "toggle") hudWin.toggle();
        else if (actionName === "open") hudWin.open = true;
        else if (actionName === "close") hudWin.open = false;
        else if (actionName === "compact") hudWin.compact = (payload === "true") ? true : (payload === "false" ? false : !hudWin.compact);
    }

    readonly property var st: Theme.resolveStyle("pixel-hud")
    readonly property int activeWs: (Hyprland.focusedWorkspace && Hyprland.focusedWorkspace.id > 0) ? Hyprland.focusedWorkspace.id : 1
    readonly property string wsTag: activeWs < 10 ? ("WS0" + activeWs) : ("WS" + activeWs)

    anchors {
        top: true
        right: true
    }

    margins {
        top: 10
        right: 52
    }

    implicitWidth: Math.round(ribbonRow.implicitWidth + 24)
    implicitHeight: 28
    visible: hudWin.open
    color: "transparent"

    WlrLayershell.namespace: "devx-pixel-hud"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore

    Timer {
        interval: 15000
        repeat: true
        running: hudWin.open
        triggeredOnStart: true
        onTriggered: hudWin.clockText = Qt.formatTime(new Date(), "HH:mm")
    }

    // Crisp 8-bit hard offset shadow (pure Rectangle, zero FBO)
    Rectangle {
        x: 3
        y: 3
        width: ribbonFrame.width
        height: ribbonFrame.height
        color: Qt.alpha(hudWin.st.accent, hudWin.st.isDark ? 0.28 : 0.22)
    }

    Rectangle {
        id: ribbonFrame
        anchors.fill: parent
        anchors.rightMargin: 3
        anchors.bottomMargin: 3
        color: Qt.alpha(hudWin.st.bg, hudWin.st.alpha)
        border.width: 2
        border.color: hudWin.st.accent

        Row {
            id: ribbonRow
            anchors.centerIn: parent
            spacing: 8

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 7
                height: 7
                color: hudWin.st.accent
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: hudWin.compact ? hudWin.wsTag : ("PX // " + hudWin.wsTag)
                textFormat: Text.PlainText
                color: hudWin.st.accent
                font.family: Theme.uiFontMono
                font.pixelSize: 10
                font.bold: true
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "::"
                textFormat: Text.PlainText
                color: hudWin.st.textDim
                font.family: Theme.uiFontMono
                font.pixelSize: 10
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: hudWin.clockText
                textFormat: Text.PlainText
                color: hudWin.st.text
                font.family: Theme.uiFontMono
                font.pixelSize: 10
                font.bold: true
            }

            Text {
                visible: !hudWin.compact
                anchors.verticalCenter: parent.verticalCenter
                text: "PIXEL CONCEPT"
                textFormat: Text.PlainText
                color: hudWin.st.textDim
                font.family: Theme.uiFontMono
                font.pixelSize: 9
                font.bold: true
            }
        }

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.PointingHandCursor
            onClicked: function(mouse) {
                if (mouse.button === Qt.RightButton) hudWin.close();
                else hudWin.compact = !hudWin.compact;
            }
        }
    }
}
