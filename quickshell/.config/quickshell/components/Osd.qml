import QtQuick
import Quickshell
import Quickshell.Wayland
import "../theme"
import "../services"

PanelWindow {
    id: osdWindow

    visible: SystemState.osdVisible
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.exclusionMode: ExclusionMode.Ignore

    anchors {
        bottom: true
    }

    margins {
        bottom: 42
    }

    implicitWidth: 280
    implicitHeight: 54
    color: "transparent"

    Rectangle {
        anchors.fill: parent
        radius: Theme.radiusOuter
        color: Theme.bgBase
        border.width: 1
        border.color: Theme.borderActive

        Column {
            anchors.centerIn: parent
            width: parent.width - 32
            spacing: 8

            // Верхняя строка: метка + процент
            Row {
                width: parent.width

                Text {
                    width: parent.width * 0.65
                    text: {
                        if (SystemState.osdType === "brightness") return "BRIGHTNESS";
                        return SystemState.muted ? "AUDIO [MUTED]" : "VOLUME";
                    }
                    font.family: Theme.fontMono
                    font.pixelSize: 11
                    font.bold: true
                    color: Theme.textSecondary
                }

                Text {
                    width: parent.width * 0.35
                    horizontalAlignment: Text.AlignRight
                    text: {
                        let val = SystemState.osdType === "brightness" ? SystemState.brightness : SystemState.volume;
                        return val + "%";
                    }
                    font.family: Theme.fontMono
                    font.pixelSize: 11
                    font.bold: true
                    color: Theme.textPrimary
                }
            }

            // Dot-Matrix шкала из 20 сегментов
            Row {
                spacing: 4
                anchors.horizontalCenter: parent.horizontalCenter

                Repeater {
                    model: 20
                    delegate: Rectangle {
                        property int val: SystemState.osdType === "brightness" ? SystemState.brightness : SystemState.volume
                        property bool active: !SystemState.muted || SystemState.osdType === "brightness"
                        property bool lit: active && ((index + 1) * 5 <= val)

                        width: 8
                        height: 8
                        radius: 4
                        color: lit ? Theme.accentPrimary : Theme.matrixOff

                        Behavior on color { ColorAnimation { duration: 80 } }
                    }
                }
            }
        }
    }
}
