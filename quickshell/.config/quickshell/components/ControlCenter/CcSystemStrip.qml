import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../../theme"
import "../../services"

Rectangle {
    required property var cc
    Layout.fillWidth: true
    Layout.preferredHeight: 56
    radius: Theme.radiusInner
    color: Theme.bgCard
    border.width: 1
    border.color: Theme.borderDefault

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: SystemState.openTaskManager()
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 12
        anchors.rightMargin: 12
        spacing: 8

        Repeater {
            model: [
                { "label": "CPU",  "pct": SystemState.cpuUsage,       "sub": SystemState.cpuTemp + "°C" },
                { "label": "RAM",  "pct": SystemState.ramPercent,     "sub": SystemState.ramUsedGb + "G" },
                { "label": "DISK", "pct": SystemState.diskPercent,    "sub": SystemState.diskPercent + "%" },
                { "label": "BAT",  "pct": SystemState.batteryPercent, "sub": SystemState.batteryStatus === "Charging" ? "CHG" : "DIS" }
            ]

            delegate: Row {
                Layout.fillWidth: true
                spacing: 7

                Canvas {
                    id: ringCanvas
                    width: 46
                    height: 46
                    anchors.verticalCenter: parent.verticalCenter
                    property int drawnVal: -1
                    readonly property int val: modelData.pct
                    readonly property color accentCol: Theme.accentPrimary

                    onValChanged: {
                        if (val !== drawnVal) {
                            drawnVal = val;
                            if (SystemState.controlCenterOpen && ringCanvas.visible) requestPaint();
                        }
                    }
                    onAccentColChanged: if (SystemState.controlCenterOpen && ringCanvas.visible) requestPaint()
                    onVisibleChanged: if (visible) requestPaint()
                    Component.onCompleted: {
                        drawnVal = val;
                        if (SystemState.controlCenterOpen && ringCanvas.visible) requestPaint();
                    }

                    onPaint: {
                        let ctx = getContext("2d");
                        ctx.clearRect(0, 0, width, height);
                        let cx = width / 2;
                        let cy = height / 2;
                        let r = 13.5;

                        // Фоновое кольцо
                        ctx.save();
                        ctx.lineWidth = 3;
                        ctx.strokeStyle = Theme.bgElevated;
                        ctx.beginPath();
                        ctx.arc(cx, cy, r, 0, Math.PI * 2);
                        ctx.stroke();
                        ctx.restore();

                        let endAngle = -Math.PI / 2 + (Math.PI * 2 * Math.min(100, Math.max(0, val)) / 100);

                        // Внешний круговой неоновый ореол (не упирается в края 46x46)
                        ctx.save();
                        ctx.globalAlpha = 0.24;
                        ctx.shadowColor = accentCol;
                        ctx.shadowBlur = 6;
                        ctx.lineWidth = 6.5;
                        ctx.strokeStyle = accentCol;
                        ctx.lineCap = "round";
                        ctx.beginPath();
                        ctx.arc(cx, cy, r, -Math.PI / 2, endAngle);
                        ctx.stroke();
                        ctx.restore();

                        // Чёткая основная дуга прогресса
                        ctx.save();
                        ctx.shadowColor = accentCol;
                        ctx.shadowBlur = 4;
                        ctx.lineWidth = 3;
                        ctx.strokeStyle = accentCol;
                        ctx.lineCap = "round";
                        ctx.beginPath();
                        ctx.arc(cx, cy, r, -Math.PI / 2, endAngle);
                        ctx.stroke();
                        ctx.restore();
                    }

                    Text {
                        anchors.centerIn: parent
                        text: modelData.pct + "%"
                        font.family: Theme.fontMono
                        font.pixelSize: 8
                        font.bold: true
                        color: Theme.textPrimary
                    }
                }

                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 1
                    Text {
                        text: modelData.label
                        font.family: Theme.fontMono
                        font.pixelSize: 9
                        font.bold: true
                        color: Theme.textPrimary
                    }
                    Text {
                        text: modelData.sub
                        font.family: Theme.fontMono
                        font.pixelSize: 8
                        color: Theme.textSecondary
                    }
                }
            }
        }

        Text {
            text: "󰍉"
            font.family: Theme.fontMono
            font.pixelSize: 13
            color: Theme.accentPrimary
        }
    }
}
