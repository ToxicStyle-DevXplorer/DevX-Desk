import QtQuick
import Quickshell
import Quickshell.Wayland
import "./components/Screenshot"

ShellRoot {
    PanelWindow {
        id: shotWin
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "devx-screenshot"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"

        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }

        ScreenshotOverlay {
            anchors.fill: parent
            onRequestQuit: Qt.quit()
        }
    }
}
