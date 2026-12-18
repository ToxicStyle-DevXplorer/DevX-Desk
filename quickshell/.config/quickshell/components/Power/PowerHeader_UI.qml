import QtQuick
import QtQuick.Layouts
import "../../theme"
import "../../services"

Rectangle {
    id: hdr
    property alias powerLogoCanvas: powerLogoCanvas
    required property var power

    Layout.fillWidth: true
    Layout.preferredHeight: 54
    Layout.maximumHeight: 54
    radius: power.r(18)
    color: (power.isConfirming || power.isGraceActive) ? Qt.alpha(power.cDanger, 0.14) : power.cCard
    border.width: 1
    border.color: (power.isConfirming || power.isGraceActive) ? power.cDanger : power.cBorder
    Behavior on color { ColorAnimation { duration: power.dur(160) } }
    Behavior on border.color { ColorAnimation { duration: power.dur(160) } }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 14
        anchors.rightMargin: 12
        spacing: 12

        // Орбитальный логотип питания
        Item {
            Layout.preferredWidth: 34
            Layout.preferredHeight: 34

            Canvas {
                id: powerLogoCanvas
                anchors.fill: parent
                antialiasing: true
                property color accCol: power.cAccent
                property color txtCol: power.cText
                property color dngCol: power.cDanger
                onAccColChanged: requestPaint()
                onTxtColChanged: requestPaint()
                Component.onCompleted: requestPaint()

                onPaint: {
                    let w = width, h = height;
                    if (w <= 4 || h <= 4) return;
                    let ctx = getContext("2d");
                    ctx.clearRect(0, 0, w, h);

                    let cx = w * 0.5, cy = h * 0.5;
                    let isAlert = power.isConfirming || power.isGraceActive;
                    let col = isAlert ? dngCol : accCol;
                    let ang = power.corePulseAngle;

                    ctx.beginPath();
                    ctx.arc(cx, cy, 13.5, 0, Math.PI * 2);
                    ctx.lineWidth = 1.2;
                    ctx.strokeStyle = Qt.rgba(txtCol.r, txtCol.g, txtCol.b, 0.14);
                    ctx.stroke();

                    ctx.beginPath();
                    ctx.arc(cx, cy, 13.5, ang, ang + Math.PI * 1.15);
                    ctx.lineWidth = 2.0;
                    ctx.lineCap = "round";
                    ctx.strokeStyle = col;
                    ctx.stroke();

                    ctx.beginPath();
                    ctx.arc(cx, cy, 6.2, -Math.PI * 0.28, Math.PI * 1.28);
                    ctx.lineWidth = 1.8;
                    ctx.strokeStyle = isAlert ? dngCol : txtCol;
                    ctx.stroke();

                    ctx.beginPath();
                    ctx.moveTo(cx, cy - 8.2);
                    ctx.lineTo(cx, cy - 1.8);
                    ctx.lineWidth = 1.8;
                    ctx.strokeStyle = col;
                    ctx.stroke();
                }
            }
        }

        Column {
            spacing: 0
            Text {
                text: "DevX Power"
                font.family: power.fontUi
                font.pixelSize: power.fs(15)
                font.bold: true
                color: power.cText
            }
            Text {
                text: "CONSOLE  //  " + power.compositor.toUpperCase()
                font.family: power.fontMono
                font.pixelSize: 9
                font.letterSpacing: 1.0
                color: power.cTextDim
            }
        }

        Rectangle {
            Layout.preferredWidth: hostBadge.implicitWidth + 18
            Layout.preferredHeight: 24
            radius: power.r(8)
            color: Qt.alpha(power.cAccent, 0.12)
            border.width: 1
            border.color: Qt.alpha(power.cAccent, 0.36)

            Text {
                id: hostBadge
                anchors.centerIn: parent
                text: power.userHostLabel
                font.family: power.fontMono
                font.pixelSize: 10
                font.bold: true
                color: power.cAccent
            }
        }

        Rectangle {
            Layout.preferredWidth: 1
            Layout.preferredHeight: 18
            color: power.cBorder
        }

        // Живой статус-тикер
        Text {
            Layout.fillWidth: true
            elide: Text.ElideRight
            text: power.isGraceActive
                  ? (power.graceReasonText + " → " + power.gracePendingAction.toUpperCase() + " IN " + power.graceRemainingSec + "S")
                  : (power.isConfirming
                     ? ("CONFIRM " + power.selectedAction.title + "? (" + (power.confirmRemainingMs / 1000).toFixed(1) + "S)")
                     : (power.statusFlashText !== ""
                        ? power.statusFlashText
                        : (power.keepAwake
                           ? ("CAFFEINE ACTIVE" + (power.keepAwakeUntil > 0 ? " · UNTIL " + power.fmtClock(power.keepAwakeUntil) : ""))
                           : (power.clockTimeStr + "  ·  " + power.clockDateStr + "  ·  " + power.uptimeLabel))))
            font.family: power.fontMono
            font.pixelSize: power.fs(11)
            font.bold: power.isGraceActive || power.isConfirming || power.statusFlashText !== "" || power.keepAwake
            color: (power.isConfirming || power.isGraceActive)
                   ? power.cDanger
                   : ((power.statusFlashText !== "" || power.keepAwake) ? power.cAccent : power.cTextDim)
        }

        // Кнопка мгновенной отмены при отсчёте
        Rectangle {
            visible: power.isGraceActive || power.isConfirming
            Layout.preferredHeight: 30
            Layout.preferredWidth: escTxt.implicitWidth + 20
            radius: power.r(14)
            color: power.cDanger

            Text {
                id: escTxt
                anchors.centerIn: parent
                text: "CANCEL [ESC]"
                font.family: power.fontMono
                font.pixelSize: 10
                font.bold: true
                color: "#ffffff"
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: power.handleEscape()
            }
        }

        // Кнопка Peek (прозрачный просмотр рабочего стола)
        Rectangle {
            Layout.preferredWidth: 34
            Layout.preferredHeight: 34
            radius: power.r(12)
            color: peekMouse.containsMouse ? power.cElevated : "transparent"
            border.width: 1
            border.color: peekMouse.containsMouse ? power.cBorderActive : power.cBorder
            scale: peekMouse.pressed ? 0.90 : ((power.hoverFx && peekMouse.containsMouse) ? 1.06 : 1.0)
            Behavior on scale { NumberAnimation { duration: power.dur(150); easing.type: power.easeEmph; easing.overshoot: power.overshoot } }
            Behavior on color { ColorAnimation { duration: power.dur(130) } }

            Text {
                anchors.centerIn: parent
                text: "󰈈"
                font.family: power.fontMono
                font.pixelSize: 14
                color: peekMouse.containsMouse ? power.cAccent : power.cTextDim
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

        // Кнопка закрытия
        Rectangle {
            Layout.preferredWidth: 34
            Layout.preferredHeight: 34
            radius: power.r(12)
            color: closeBtnMouse.containsMouse ? Qt.alpha(power.cDanger, 0.16) : "transparent"
            border.width: 1
            border.color: closeBtnMouse.containsMouse ? power.cDanger : power.cBorder
            scale: closeBtnMouse.pressed ? 0.90 : ((power.hoverFx && closeBtnMouse.containsMouse) ? 1.06 : 1.0)
            Behavior on scale { NumberAnimation { duration: power.dur(150); easing.type: power.easeEmph; easing.overshoot: power.overshoot } }
            Behavior on color { ColorAnimation { duration: power.dur(130) } }

            Text {
                anchors.centerIn: parent
                text: "✕"
                font.family: power.fontMono
                font.pixelSize: 12
                font.bold: true
                color: closeBtnMouse.containsMouse ? power.cDanger : power.cTextDim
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

    // Полоса обратного отсчёта по нижней кромке шапки
    Rectangle {
        visible: power.isConfirming || power.isGraceActive
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.leftMargin: 16
        anchors.rightMargin: 16
        height: 3
        radius: 1.5
        color: Qt.alpha(power.cDanger, 0.2)

        Rectangle {
            width: parent.width * (power.isGraceActive ? power.graceProgress : power.confirmProgress)
            height: parent.height
            radius: 1.5
            color: power.cDanger
        }
    }
}
