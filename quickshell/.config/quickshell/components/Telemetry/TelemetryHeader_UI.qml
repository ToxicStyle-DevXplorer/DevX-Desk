import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../../theme"
import "../../services"

Rectangle {
    property alias logoCanvas: logoCanvas
    required property var dash
    Layout.fillWidth: true
    Layout.preferredHeight: 42
    radius: dash.r(14)
    color: dash.glass(dash.cBgCard, 0.85)
    border.width: 1
    border.color: dash.cBorder

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 10
        anchors.rightMargin: 7
        spacing: 10

        // Анимированный логотип-турбина GPU/CPU
        Item {
            Layout.preferredWidth: 32
            Layout.preferredHeight: 32

            Canvas {
                id: logoCanvas
                anchors.fill: parent
                antialiasing: true

                onPaint: {
                    let w = width;
                    let h = height;
                    if (w <= 4 || h <= 4) return;
                    let ctx = getContext("2d");
                    ctx.clearRect(0, 0, w, h);

                    let cx = w * 0.5;
                    let cy = h * 0.5;
                    let col = dash.fanBoostActive ? "#38BDF8" : dash.cpuAccent;
                    let ang = dash.turbineAngle;

                    ctx.strokeStyle = Qt.rgba(col.r, col.g, col.b, dash.fanBoostActive ? 0.85 : 0.45);
                    ctx.lineWidth = 1.3;
                    ctx.lineCap = "round";
                    for (let p = -1; p <= 1; p++) {
                        let off = p * 5.0;
                        ctx.beginPath(); ctx.moveTo(cx + off, 1.5); ctx.lineTo(cx + off, 4.0); ctx.stroke();
                        ctx.beginPath(); ctx.moveTo(cx + off, h - 1.5); ctx.lineTo(cx + off, h - 4.0); ctx.stroke();
                        ctx.beginPath(); ctx.moveTo(1.5, cy + off); ctx.lineTo(4.0, cy + off); ctx.stroke();
                        ctx.beginPath(); ctx.moveTo(w - 1.5, cy + off); ctx.lineTo(w - 4.0, cy + off); ctx.stroke();
                    }

                    ctx.beginPath();
                    ctx.roundedRect(4.5, 4.5, w - 9.0, h - 9.0, 5.5, 5.5);
                    ctx.fillStyle = "rgba(255, 255, 255, 0.04)";
                    ctx.fill();
                    ctx.lineWidth = 1.3;
                    ctx.strokeStyle = col;
                    ctx.stroke();

                    ctx.beginPath();
                    ctx.arc(cx, cy, 8.6, 0, Math.PI * 2);
                    ctx.lineWidth = 1.0;
                    ctx.strokeStyle = "rgba(255, 255, 255, 0.16)";
                    ctx.stroke();

                    let blades = 7;
                    ctx.lineWidth = 1.6;
                    ctx.lineCap = "round";
                    for (let b = 0; b < blades; b++) {
                        let a = ang + (b * Math.PI * 2) / blades;
                        let r1 = 2.6;
                        let r2 = 7.8;
                        let x1 = cx + Math.cos(a) * r1;
                        let y1 = cy + Math.sin(a) * r1;
                        let xc = cx + Math.cos(a + 0.38) * ((r1 + r2) * 0.55);
                        let yc = cy + Math.sin(a + 0.38) * ((r1 + r2) * 0.55);
                        let x2 = cx + Math.cos(a + 0.62) * r2;
                        let y2 = cy + Math.sin(a + 0.62) * r2;

                        ctx.beginPath();
                        ctx.moveTo(x1, y1);
                        ctx.quadraticCurveTo(xc, yc, x2, y2);
                        ctx.strokeStyle = (b % 2 === 0) ? col : "rgba(255, 255, 255, 0.72)";
                        ctx.stroke();
                    }

                    ctx.beginPath();
                    ctx.arc(cx, cy, 2.5, 0, Math.PI * 2);
                    ctx.fillStyle = col;
                    ctx.fill();
                }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: dash.setFanMode(dash.fanBoostActive ? 0 : 60)
            }
        }

        Text {
            text: "DevX-Desk"
            font.family: Theme.fontMono
            font.pixelSize: dash.fs(13)
            font.bold: true
            font.letterSpacing: 0.6
            color: dash.cText
        }

        Rectangle {
            Layout.preferredWidth: Math.max(82, kBadge.implicitWidth + 26)
            Layout.preferredHeight: 22
            radius: dash.r(7)
            color: Qt.rgba(dash.cAccent.r, dash.cAccent.g, dash.cAccent.b, 0.12)
            border.width: 1
            border.color: Qt.rgba(dash.cAccent.r, dash.cAccent.g, dash.cAccent.b, 0.45)

            Text {
                id: kBadge
                anchors.centerIn: parent
                text: dash.kernelShort
                font.family: Theme.fontMono
                font.pixelSize: dash.fs(9)
                font.bold: true
                font.letterSpacing: 0.5
                color: dash.cAccent
            }
        }

        Rectangle {
            visible: dash.failedUnitsCount > 0
            Layout.preferredWidth: fBadge.implicitWidth + 16
            Layout.preferredHeight: 22
            radius: dash.r(7)
            color: Qt.rgba(0.96, 0.25, 0.37, 0.16)
            border.width: 1
            border.color: "#F43F5E"

            Text {
                id: fBadge
                anchors.centerIn: parent
                text: dash.failedUnitsCount + " FAILED"
                font.family: Theme.fontMono
                font.pixelSize: dash.fs(9)
                font.bold: true
                color: "#F43F5E"
            }
        }

        Rectangle {
            Layout.preferredWidth: 1
            Layout.preferredHeight: 14
            color: dash.cBorder
        }

        Text {
            text: "UP " + (SystemState.uptimeStr || "0m")
            font.family: Theme.fontMono
            font.pixelSize: dash.fs(9)
            color: dash.cSubtext
        }

        Text {
            text: "·"
            font.family: Theme.fontMono
            font.pixelSize: dash.fs(9)
            color: dash.cSubtext
        }

        Text {
            text: "LOAD " + dash.loadAvgText
            font.family: Theme.fontMono
            font.pixelSize: dash.fs(9)
            color: dash.cSubtext
        }

        Text {
            text: "·"
            font.family: Theme.fontMono
            font.pixelSize: dash.fs(9)
            color: dash.cSubtext
        }

        Text {
            text: "TASKS " + dash.procsCountText
            font.family: Theme.fontMono
            font.pixelSize: dash.fs(9)
            color: dash.cSubtext
        }

        Item { Layout.fillWidth: true }

        Rectangle {
            visible: typeof SystemState.openTaskManager === "function"
            Layout.preferredHeight: 28
            Layout.preferredWidth: tmTxt.implicitWidth + 16
            radius: dash.r(14)
            color: tmMouse.containsMouse ? dash.glass(dash.cBgElevated, 0.9) : "transparent"
            border.width: 1
            border.color: tmMouse.containsMouse ? dash.cBorderActive : dash.cBorder

            Text {
                id: tmTxt
                anchors.centerIn: parent
                text: "Tasks ↗"
                font.family: Theme.fontMono
                font.pixelSize: dash.fs(9)
                font.bold: true
                color: tmMouse.containsMouse ? dash.cAccent : dash.cSubtext
            }

            MouseArea {
                id: tmMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    SystemState.dashboardOpen = false;
                    SystemState.openTaskManager();
                }
            }
        }

        Rectangle {
            Layout.preferredWidth: 28
            Layout.preferredHeight: 28
            radius: dash.r(14)
            color: syncMouse.containsMouse ? dash.glass(dash.cBgElevated, 0.9) : "transparent"
            border.width: 1
            border.color: syncMouse.containsMouse ? dash.cBorderActive : dash.cBorder

            Text {
                anchors.centerIn: parent
                text: "↻"
                font.family: Theme.fontMono
                font.pixelSize: dash.fs(13)
                font.bold: true
                rotation: dash.syncSpin
                color: syncMouse.containsMouse ? dash.cAccent : dash.cSubtext
            }

            MouseArea {
                id: syncMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: dash.triggerRefresh()
            }
        }

        Rectangle {
            Layout.preferredWidth: 28
            Layout.preferredHeight: 28
            radius: dash.r(14)
            color: closeBtnMouse.containsMouse ? dash.glass(dash.cBgElevated, 0.9) : "transparent"
            border.width: 1
            border.color: closeBtnMouse.containsMouse ? dash.cBorderActive : dash.cBorder

            scale: closeBtnMouse.pressed ? 0.9 : 1.0
            Behavior on scale { NumberAnimation { duration: dash.dur(100) } }

            Text {
                anchors.centerIn: parent
                text: "✕"
                font.family: Theme.fontMono
                font.pixelSize: dash.fs(11)
                rotation: closeBtnMouse.containsMouse ? 90 : 0
                color: closeBtnMouse.containsMouse ? dash.cText : dash.cSubtext
                Behavior on rotation { NumberAnimation { duration: dash.dur(180); easing.type: Easing.OutBack } }
            }

            MouseArea {
                id: closeBtnMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: SystemState.dashboardOpen = false
            }
        }
    }
}
