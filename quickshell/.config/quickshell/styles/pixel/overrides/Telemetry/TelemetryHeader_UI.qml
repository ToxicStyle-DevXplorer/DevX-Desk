pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../../../../theme"
import "../../../../services"
import "../../../../components/Shared"

Rectangle {
    id: hdrRoot
    property alias logoCanvas: logoCanvas
    required property var dash
    Layout.fillWidth: true
    Layout.preferredHeight: 42
    radius: dash.r(14)
    color: dash.cCard85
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
                renderStrategy: Canvas.Cooperative

                onPaint: {
                    if (!visible) return;
                    const w = width;
                    const h = height;
                    if (w <= 4 || h <= 4) return;
                    const ctx = getContext("2d");
                    ctx.clearRect(0, 0, w, h);

                    const cx = w * 0.5;
                    const cy = h * 0.5;
                    const col = hdrRoot.dash.fanBoostActive ? Qt.color("#38BDF8") : hdrRoot.dash.cpuAccent;
                    const ang = hdrRoot.dash.turbineAngle;

                    ctx.strokeStyle = Qt.rgba(col.r, col.g, col.b, hdrRoot.dash.fanBoostActive ? 0.85 : 0.45);
                    ctx.lineWidth = 1.3;
                    ctx.lineCap = "round";
                    ctx.beginPath();
                    for (let p = -1; p <= 1; p++) {
                        const off = p * 5.0;
                        ctx.moveTo(cx + off, 1.5); ctx.lineTo(cx + off, 4.0);
                        ctx.moveTo(cx + off, h - 1.5); ctx.lineTo(cx + off, h - 4.0);
                        ctx.moveTo(1.5, cy + off); ctx.lineTo(4.0, cy + off);
                        ctx.moveTo(w - 1.5, cy + off); ctx.lineTo(w - 4.0, cy + off);
                    }
                    ctx.stroke();

                    ctx.beginPath();
                    ctx.roundedRect(4.5, 4.5, w - 9.0, h - 9.0, 5.5, 5.5);
                    ctx.fillStyle = "rgba(255, 255, 255, 0.04)";
                    ctx.fill();
                    ctx.lineWidth = 1.3;
                    ctx.strokeStyle = col;
                    ctx.stroke();

                    ctx.beginPath();
                    ctx.arc(cx, cy, 8.6, 0, 6.2831853);
                    ctx.lineWidth = 1.0;
                    ctx.strokeStyle = "rgba(255, 255, 255, 0.16)";
                    ctx.stroke();

                    const blades = 7;
                    const bladeStep = 6.2831853 / blades;
                    const r1 = 2.6, r2 = 7.8, rc = (r1 + r2) * 0.55;
                    ctx.lineWidth = 1.6;
                    ctx.lineCap = "round";
                    for (let b = 0; b < blades; b++) {
                        const a = ang + b * bladeStep;
                        ctx.beginPath();
                        ctx.moveTo(cx + Math.cos(a) * r1, cy + Math.sin(a) * r1);
                        ctx.quadraticCurveTo(
                            cx + Math.cos(a + 0.38) * rc, cy + Math.sin(a + 0.38) * rc,
                            cx + Math.cos(a + 0.62) * r2, cy + Math.sin(a + 0.62) * r2
                        );
                        ctx.strokeStyle = (b % 2 === 0) ? col : "rgba(255, 255, 255, 0.72)";
                        ctx.stroke();
                    }

                    ctx.beginPath();
                    ctx.arc(cx, cy, 2.5, 0, 6.2831853);
                    ctx.fillStyle = col;
                    ctx.fill();
                }
            }

            MouseArea {
                anchors.fill: parent
                hoverEnabled: false
                cursorShape: Qt.PointingHandCursor
                onClicked: hdrRoot.dash.setFanMode(hdrRoot.dash.fanBoostActive ? 0 : 60)
            }
        }

        Text {
            text: "DevX-Desk"
            textFormat: Text.PlainText
            font.family: Theme.fontMono
            font.pixelSize: hdrRoot.dash.fs13
            font.bold: true
            font.letterSpacing: 0.6
            color: hdrRoot.dash.cText
        }

        Rectangle {
            Layout.preferredWidth: Math.max(82, kBadge.implicitWidth + 26)
            Layout.preferredHeight: 22
            radius: hdrRoot.dash.r(7)
            color: hdrRoot.dash.cAccent12
            border.width: 1
            border.color: hdrRoot.dash.cAccent45

            Text {
                id: kBadge
                anchors.centerIn: parent
                text: hdrRoot.dash.kernelShort
                textFormat: Text.PlainText
                font.family: Theme.fontMono
                font.pixelSize: hdrRoot.dash.fs9
                font.bold: true
                font.letterSpacing: 0.5
                color: hdrRoot.dash.cAccent
            }
        }

        Rectangle {
            visible: hdrRoot.dash.failedUnitsCount > 0
            Layout.preferredWidth: fBadge.implicitWidth + 16
            Layout.preferredHeight: 22
            radius: hdrRoot.dash.r(7)
            color: hdrRoot.dash.cDanger16
            border.width: 1
            border.color: "#F43F5E"

            Text {
                id: fBadge
                anchors.centerIn: parent
                text: hdrRoot.dash.failedUnitsCount + " FAILED"
                textFormat: Text.PlainText
                font.family: Theme.fontMono
                font.pixelSize: hdrRoot.dash.fs9
                font.bold: true
                color: "#F43F5E"
            }
        }

        Rectangle {
            Layout.preferredWidth: 1
            Layout.preferredHeight: 14
            color: hdrRoot.dash.cBorder
        }

        Text {
            text: "UP " + (SystemState.uptimeStr || "0m") + "  ·  LOAD " + hdrRoot.dash.loadAvgText + "  ·  TASKS " + hdrRoot.dash.procsCountText
            textFormat: Text.PlainText
            font.family: Theme.fontMono
            font.pixelSize: hdrRoot.dash.fs9
            color: hdrRoot.dash.cSubtext
        }

        Item { Layout.fillWidth: true }

        Rectangle {
            visible: typeof SystemState.openTaskManager === "function"
            Layout.preferredHeight: 28
            Layout.preferredWidth: tmTxt.implicitWidth + 16
            radius: hdrRoot.dash.r(14)
            color: tmMouse.containsMouse ? hdrRoot.dash.cElev90 : "transparent"
            border.width: 1
            border.color: tmMouse.containsMouse ? hdrRoot.dash.cBorderActive : hdrRoot.dash.cBorder

            Text {
                id: tmTxt
                anchors.centerIn: parent
                text: "Tasks ↗"
                textFormat: Text.PlainText
                font.family: Theme.fontMono
                font.pixelSize: hdrRoot.dash.fs9
                font.bold: true
                color: tmMouse.containsMouse ? hdrRoot.dash.cAccent : hdrRoot.dash.cSubtext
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
            radius: hdrRoot.dash.r(14)
            color: syncMouse.containsMouse ? hdrRoot.dash.cElev90 : "transparent"
            border.width: 1
            border.color: syncMouse.containsMouse ? hdrRoot.dash.cBorderActive : hdrRoot.dash.cBorder

            Text {
                anchors.centerIn: parent
                text: "↻"
                textFormat: Text.PlainText
                font.family: Theme.fontMono
                font.pixelSize: hdrRoot.dash.fs13
                font.bold: true
                rotation: hdrRoot.dash.syncSpin
                color: syncMouse.containsMouse ? hdrRoot.dash.cAccent : hdrRoot.dash.cSubtext
            }

            MouseArea {
                id: syncMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: hdrRoot.dash.triggerRefresh()
            }
        }

        StyleTriggerBtn_UI {
            Layout.alignment: Qt.AlignVCenter
            moduleId: "devx-telemetry"
            moduleTitle: "Telemetry"
            btnSize: 28
        }

        Rectangle {
            Layout.preferredWidth: 28
            Layout.preferredHeight: 28
            radius: hdrRoot.dash.r(14)
            color: closeBtnMouse.containsMouse ? hdrRoot.dash.cElev90 : "transparent"
            border.width: 1
            border.color: closeBtnMouse.containsMouse ? hdrRoot.dash.cBorderActive : hdrRoot.dash.cBorder

            scale: closeBtnMouse.pressed ? 0.9 : 1.0
            Behavior on scale {
                enabled: !hdrRoot.dash.perfMode && !hdrRoot.dash.reduceMotion && hdrRoot.dash.durMul > 0
                NumberAnimation { duration: hdrRoot.dash.dur(100) }
            }

            Text {
                anchors.centerIn: parent
                text: "✕"
                textFormat: Text.PlainText
                font.family: Theme.fontMono
                font.pixelSize: hdrRoot.dash.fs11
                rotation: closeBtnMouse.containsMouse ? 90 : 0
                color: closeBtnMouse.containsMouse ? hdrRoot.dash.cText : hdrRoot.dash.cSubtext
                Behavior on rotation {
                    enabled: !hdrRoot.dash.perfMode && !hdrRoot.dash.reduceMotion && hdrRoot.dash.durMul > 0
                    NumberAnimation { duration: hdrRoot.dash.dur(180); easing.type: Easing.OutBack }
                }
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
