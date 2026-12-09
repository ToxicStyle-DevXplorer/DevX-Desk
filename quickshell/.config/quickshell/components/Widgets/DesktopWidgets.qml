import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../../theme"

Scope {
    id: scope

    property var devices: []
    property bool enabled: true
    property string sizeMode: "2x2"
    property int posX: 48
    property int posY: 48
    property bool editMode: false
    property string styleMode: "auto"
    property real surfaceOpacity: 0.92

    readonly property string scriptPath: Quickshell.env("HOME") + "/.config/quickshell/scripts/widgets_devices.py"

    function reloadAll() {
        cfgProc.running = false; cfgProc.running = true
        devProc.running = false; devProc.running = true
    }

    function persistConfig() {
        const payload = JSON.stringify({
            enabled: scope.enabled,
            size: scope.sizeMode,
            x: Math.round(scope.posX),
            y: Math.round(scope.posY),
            editMode: scope.editMode,
            styleMode: scope.styleMode,
            opacity: scope.surfaceOpacity
        })
        saveProc.command = ["python3", scope.scriptPath, "--save-config", payload]
        saveProc.running = false; saveProc.running = true
    }

    Component.onCompleted: reloadAll()

    IpcHandler {
        target: "widgets"
        function reload(): void { scope.reloadAll() }
        function setEdit(state: bool): void {
            scope.editMode = state
            scope.persistConfig()
        }
    }

    Timer {
        interval: 8000
        running: scope.enabled
        repeat: true
        onTriggered: { devProc.running = false; devProc.running = true }
    }

    Process {
        id: cfgProc
        command: ["python3", scope.scriptPath, "--get-config"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const bc = JSON.parse(this.text).batteryCircles || {}
                    scope.enabled = bc.enabled !== undefined ? bc.enabled : true
                    scope.sizeMode = bc.size || "2x2"
                    scope.posX = bc.x !== undefined ? bc.x : 48
                    scope.posY = bc.y !== undefined ? bc.y : 48
                    scope.editMode = !!bc.editMode
                    scope.styleMode = bc.styleMode || "auto"
                    scope.surfaceOpacity = bc.opacity !== undefined ? bc.opacity : 0.92
                } catch (e) {}
            }
        }
    }

    Process {
        id: devProc
        command: ["python3", scope.scriptPath]
        stdout: StdioCollector {
            onStreamFinished: {
                try { scope.devices = JSON.parse(this.text).devices || [] } catch (e) {}
            }
        }
    }

    Process { id: saveProc }

    // 1. Закреплённый виджет на рабочем столе (клики не перехватывает, без лишних панелей)
    PanelWindow {
        id: pinnedWin
        visible: scope.enabled && !scope.editMode
        color: "transparent"

        anchors { top: true; left: true }
        margins.left: scope.posX
        margins.top: scope.posY

        implicitWidth: pinnedCard.implicitWidth
        implicitHeight: pinnedCard.implicitHeight

        WlrLayershell.namespace: "devx-widget-battery"
        WlrLayershell.layer: WlrLayer.Bottom
        WlrLayershell.exclusiveZone: -1
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

        BatteryCirclesWidget {
            id: pinnedCard
            devices: scope.devices
            sizeMode: scope.sizeMode
            styleMode: scope.styleMode
            surfaceOpacity: scope.surfaceOpacity
        }
    }

    // 2. Полноэкранный режим редактирования: движение виджета 1:1 с курсором
    PanelWindow {
        id: editWin
        visible: scope.enabled && scope.editMode
        color: Qt.rgba(0, 0, 0, 0.22)

        anchors { top: true; bottom: true; left: true; right: true }

        WlrLayershell.namespace: "devx-widget-edit"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.exclusiveZone: -1
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

        onVisibleChanged: {
            if (visible) {
                dragWrapper.x = scope.posX
                dragWrapper.y = scope.posY
            }
        }

        // Верхняя One UI подсказка-кнопка Pin
        Rectangle {
            anchors.top: parent.top
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.topMargin: 24
            height: 44
            width: topBarRow.implicitWidth + 28
            radius: 22
            color: Qt.alpha(Theme.bgBase, 0.92)
            border.width: 1
            border.color: Qt.alpha(Theme.textPrimary, 0.12)

            RowLayout {
                id: topBarRow
                anchors.centerIn: parent
                spacing: 14

                Text {
                    text: "Drag widget to position"
                    color: Theme.textPrimary
                    font.family: "sans-serif"
                    font.pixelSize: 13
                    font.weight: Font.Medium
                }

                Rectangle {
                    height: 30
                    width: doneBtnTxt.implicitWidth + 24
                    radius: 15
                    color: Theme.accentPrimary
                    Text {
                        id: doneBtnTxt
                        anchors.centerIn: parent
                        text: "Pin to Desktop"
                        color: Theme.bgBase
                        font.family: "sans-serif"
                        font.pixelSize: 12
                        font.bold: true
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            scope.posX = Math.round(dragWrapper.x)
                            scope.posY = Math.round(dragWrapper.y)
                            scope.editMode = false
                            scope.persistConfig()
                        }
                    }
                }
            }
        }

        Item {
            id: dragWrapper
            x: scope.posX
            y: scope.posY
            width: editCard.implicitWidth
            height: editCard.implicitHeight

            BatteryCirclesWidget {
                id: editCard
                devices: scope.devices
                sizeMode: scope.sizeMode
                styleMode: scope.styleMode
                surfaceOpacity: scope.surfaceOpacity
                border.width: 2
                border.color: Theme.accentPrimary
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: drag.active ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                drag.target: dragWrapper
                drag.axis: Drag.XAndYAxis
                drag.minimumX: 0
                drag.maximumX: Math.max(0, editWin.width - dragWrapper.width)
                drag.minimumY: 0
                drag.maximumY: Math.max(0, editWin.height - dragWrapper.height)
                onReleased: {
                    scope.posX = Math.round(dragWrapper.x)
                    scope.posY = Math.round(dragWrapper.y)
                    scope.persistConfig()
                }
            }
        }
    }
}
