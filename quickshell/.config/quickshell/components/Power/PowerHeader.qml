import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../../theme"
import "../../services"
import "../Shared"

Rectangle {
    property alias powerLogoCanvas: powerLogoCanvas
    required property var power
    Layout.fillWidth: true
    Layout.fillHeight: false
    Layout.preferredHeight: 42
    Layout.maximumHeight: 42
    radius: 14
    color: (power.isConfirming || power.isGraceActive) ? Qt.rgba(0.96, 0.25, 0.37, 0.14) : Theme.bgCard
    border.width: 1
    border.color: (power.isConfirming || power.isGraceActive) ? "#F43F5E" : Theme.borderDefault

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 10
        anchors.rightMargin: 7
        spacing: 10

        Item {
            Layout.preferredWidth: 30
            Layout.preferredHeight: 30

            Canvas {
                id: powerLogoCanvas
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
                    let isAlert = power.isConfirming || power.isGraceActive;
                    let col = isAlert ? "#F43F5E" : Theme.accentPrimary;
                    let ang = power.corePulseAngle;

                    ctx.beginPath();
                    ctx.arc(cx, cy, 11.5, 0, Math.PI * 2);
                    ctx.lineWidth = 1.1;
                    ctx.strokeStyle = "rgba(255, 255, 255, 0.12)";
                    ctx.stroke();

                    ctx.beginPath();
                    ctx.arc(cx, cy, 11.5, ang, ang + Math.PI * 1.15);
                    ctx.lineWidth = 1.8;
                    ctx.lineCap = "round";
                    ctx.strokeStyle = col;
                    ctx.stroke();

                    ctx.beginPath();
                    ctx.arc(cx, cy, 5.2, -Math.PI * 0.28, Math.PI * 1.28);
                    ctx.lineWidth = 1.6;
                    ctx.strokeStyle = isAlert ? "#F43F5E" : "rgba(255, 255, 255, 0.85)";
                    ctx.stroke();

                    ctx.beginPath();
                    ctx.moveTo(cx, cy - 6.8);
                    ctx.lineTo(cx, cy - 1.5);
                    ctx.lineWidth = 1.6;
                    ctx.strokeStyle = col;
                    ctx.stroke();
                }
            }
        }

        Text {
            text: "DevX-Power"
            font.family: Theme.fontMono
            font.pixelSize: 13
            font.bold: true
            font.letterSpacing: 0.6
            color: Theme.textPrimary
        }

        Rectangle {
            Layout.preferredWidth: hostBadge.implicitWidth + 18
            Layout.preferredHeight: 22
            radius: 7
            color: Qt.rgba(Theme.accentPrimary.r, Theme.accentPrimary.g, Theme.accentPrimary.b, 0.12)
            border.width: 1
            border.color: Qt.rgba(Theme.accentPrimary.r, Theme.accentPrimary.g, Theme.accentPrimary.b, 0.4)

            Text {
                id: hostBadge
                anchors.centerIn: parent
                text: power.userHostLabel
                font.family: Theme.fontMono
                font.pixelSize: 9
                font.bold: true
                color: Theme.accentPrimary
            }
        }

        Rectangle {
            Layout.preferredWidth: 1
            Layout.preferredHeight: 14
            color: Theme.borderDefault
        }

        Text {
            Layout.fillWidth: true
            elide: Text.ElideRight
            text: power.isGraceActive
                  ? (power.graceReasonText + " → " + power.gracePendingAction.toUpperCase() + " IN " + power.graceRemainingSec + "S")
                  : (power.isConfirming
                     ? ("CONFIRM " + power.selectedAction.title + "? (" + (power.confirmRemainingMs / 1000).toFixed(1) + "S)")
                     : (power.statusFlashText !== ""
                        ? power.statusFlashText
                        : (power.clockTimeStr + " · " + power.clockDateStr + " · " + power.uptimeLabel)))
            font.family: Theme.fontMono
            font.pixelSize: 9
            font.bold: power.isGraceActive || power.isConfirming || power.statusFlashText !== ""
            color: (power.isConfirming || power.isGraceActive)
                   ? "#F43F5E"
                   : (power.statusFlashText !== "" ? Theme.accentPrimary : Theme.textSecondary)
        }

        Rectangle {
            visible: power.isGraceActive || power.isConfirming
            Layout.preferredHeight: 26
            Layout.preferredWidth: escTxt.implicitWidth + 16
            radius: 13
            color: "#F43F5E"

            Text {
                id: escTxt
                anchors.centerIn: parent
                text: "CANCEL [ESC]"
                font.family: Theme.fontMono
                font.pixelSize: 8
                font.bold: true
                color: "#090D16"
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: power.handleEscape()
            }
        }

        Rectangle {
            Layout.preferredWidth: 28
            Layout.preferredHeight: 28
            radius: 14
            color: peekMouse.containsMouse ? Theme.bgElevated : "transparent"
            border.width: 1
            border.color: peekMouse.containsMouse ? Theme.borderActive : Theme.borderDefault

            Text {
                anchors.centerIn: parent
                text: "󰈈"
                font.family: Theme.fontMono
                font.pixelSize: 12
                color: peekMouse.containsMouse ? Theme.accentPrimary : Theme.textSecondary
            }

            MouseArea {
                id: peekMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onPressed: power.peekMode = true
                onReleased: power.peekMode = false
                onCanceled: power.peekMode = false
            }
        }

        Rectangle {
            Layout.preferredWidth: 28
            Layout.preferredHeight: 28
            radius: 14
            color: closeBtnMouse.containsMouse ? Theme.bgElevated : "transparent"
            border.width: 1
            border.color: closeBtnMouse.containsMouse ? Theme.borderActive : Theme.borderDefault

            Text {
                anchors.centerIn: parent
                text: "✕"
                font.family: Theme.fontMono
                font.pixelSize: 11
                color: closeBtnMouse.containsMouse ? Theme.textPrimary : Theme.textSecondary
            }

            MouseArea {
                id: closeBtnMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: SystemState.powerMenuOpen = false
            }
        }
    }

    Rectangle {
        visible: power.isConfirming || power.isGraceActive
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.leftMargin: 14
        anchors.rightMargin: 14
        height: 2
        radius: 1
        color: "transparent"

        Rectangle {
            width: parent.width * (power.isGraceActive ? power.graceProgress : power.confirmProgress)
            height: parent.height
            radius: 1
            color: "#F43F5E"
        }
    }
}
