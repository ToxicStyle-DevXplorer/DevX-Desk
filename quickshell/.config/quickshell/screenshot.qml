import QtQuick
import Quickshell
import Quickshell.Wayland
import "./theme"
import "./components/Shared"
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

        StyleSlot_UX {
            id: shotSlot
            anchors.fill: parent
            slotName: "Screenshot"
            allowDisable: false
            when: Theme.stylePacksLoaded
            defaultComponent: Component {
                ScreenshotOverlay {
                    anchors.fill: parent
                    onRequestQuit: Qt.quit()
                }
            }
        }

        Connections {
            target: shotSlot.item
            ignoreUnknownSignals: true
            function onRequestQuit(): void { Qt.quit(); }
        }
    }
}
