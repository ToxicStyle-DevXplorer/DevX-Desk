// =========================================================================
// [UI] STUDENT COMPANION — Inverted Monochrome Ink Hourglass Timer
// Backed by StudentService (continues ticking even when overlay is closed).
// =========================================================================
import QtQuick
import QtQuick.Layouts
import "../../theme"
import "../../services"

Rectangle {
    id: card

    readonly property color bgBase: "#0E0E0F"
    readonly property color bgInk: "#050505"
    readonly property color bgCard: "#121214"
    readonly property color bgElevated: "#18181B"
    readonly property color paperWhite: "#F2F2F0"
    readonly property color borderDefault: "#F2F2F0"
    readonly property color borderActive: "#FFFFFF"
    readonly property color textPrimary: "#F2F2F0"
    readonly property color textSecondary: "#A3A3A8"

    property bool flashInverted: false

    readonly property int totalMs: StudentService.hourglassTotalMs
    readonly property int remainingMs: StudentService.hourglassRemainingMs
    readonly property bool isRunning: StudentService.hourglassRunning
    readonly property bool isFinished: StudentService.hourglassFinished
    readonly property bool isPaused: !card.isRunning && !card.isFinished && card.remainingMs < card.totalMs
    readonly property real progress: card.totalMs > 0 ? Math.max(0.0, Math.min(1.0, 1.0 - (card.remainingMs / card.totalMs))) : 0.0

    readonly property int dispHours: Math.floor(Math.round(card.totalMs / 60000) / 60)
    readonly property int dispMinutes: Math.round(card.totalMs / 60000) % 60

    readonly property string formattedTime: {
        const totalSec = Math.max(0, Math.ceil(card.remainingMs / 1000));
        const h = Math.floor(totalSec / 3600);
        const m = Math.floor((totalSec % 3600) / 60);
        const s = totalSec % 60;
        const pad = (n) => (n < 10 ? "0" : "") + n;
        return pad(h) + ":" + pad(m) + ":" + pad(s);
    }

    readonly property color fgCol: card.flashInverted ? card.bgBase : card.textPrimary
    readonly property color fgDimCol: card.flashInverted ? card.bgInk : card.textSecondary
    readonly property color bgCol: card.flashInverted ? card.paperWhite : card.bgCard
    readonly property color frameCol: card.flashInverted ? card.bgBase : card.borderDefault

    color: card.bgCol
    radius: 0
    border.width: 2
    border.color: card.frameCol
    clip: true

    onProgressChanged: hourglassCanvas.requestPaint()
    onIsRunningChanged: hourglassCanvas.requestPaint()
    onIsFinishedChanged: hourglassCanvas.requestPaint()
    onFlashInvertedChanged: hourglassCanvas.requestPaint()

    Connections {
        target: StudentService
        function onHourglassCompleted() {
            if (!StudentService.reduceMotion) {
                card.flashInverted = true;
                flashSnapTimer.restart();
            }
            hourglassCanvas.requestPaint();
        }
    }

    Timer {
        id: flashSnapTimer
        interval: 120
        repeat: false
        onTriggered: card.flashInverted = false
    }

    // Visual-only repaint timer while hourglass is visible and running
    Timer {
        interval: 50
        repeat: true
        running: card.visible && card.isRunning
        onTriggered: hourglassCanvas.requestPaint()
    }

    // Corner crop brackets
    Item {
        anchors.fill: parent
        anchors.margins: 4
        z: 5
        Rectangle { x: 0; y: 0; width: 8; height: 2; color: card.frameCol }
        Rectangle { x: 0; y: 0; width: 2; height: 8; color: card.frameCol }
        Rectangle { anchors.right: parent.right; y: 0; width: 8; height: 2; color: card.frameCol }
        Rectangle { anchors.right: parent.right; y: 0; width: 2; height: 8; color: card.frameCol }
        Rectangle { x: 0; anchors.bottom: parent.bottom; width: 8; height: 2; color: card.frameCol }
        Rectangle { x: 0; anchors.bottom: parent.bottom; width: 2; height: 8; color: card.frameCol }
        Rectangle { anchors.right: parent.right; anchors.bottom: parent.bottom; width: 8; height: 2; color: card.frameCol }
        Rectangle { anchors.right: parent.right; anchors.bottom: parent.bottom; width: 2; height: 8; color: card.frameCol }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 10
        spacing: 7

        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Text {
                text: "TIMER // INK"
                color: card.fgCol
                font.family: Theme.fontDisplay
                font.pixelSize: 11
                font.bold: true
                font.letterSpacing: 1.0
                Layout.fillWidth: true
            }

            Rectangle {
                radius: 0
                color: (card.isRunning || card.isFinished || card.isPaused) ? card.fgCol : "transparent"
                border.width: 1
                border.color: card.frameCol
                implicitWidth: badgeTxt.implicitWidth + 10
                implicitHeight: 18

                Text {
                    id: badgeTxt
                    anchors.centerIn: parent
                    text: card.isFinished ? "TIME UP" : (card.isRunning ? "RUN" : (card.isPaused ? "PAUSED" : "READY"))
                    color: (card.isRunning || card.isFinished || card.isPaused) ? card.bgCol : card.fgDimCol
                    font.family: Theme.fontMono
                    font.pixelSize: 9
                    font.bold: true
                    font.letterSpacing: 0.8
                }
            }
        }

        // Paper-white bulb cavity with black draining ink
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 168
            color: card.flashInverted ? card.paperWhite : card.bgBase
            border.width: 2
            border.color: card.frameCol
            radius: 0

            StudentInkFx_UI {
                anchors.fill: parent
                mode: "screentone"
                corner: "allCorners"
                inkColor: card.flashInverted ? card.bgInk : card.paperWhite
                baseOpacity: 0.14
                step: 7
                spreadFactor: 0.45
            }

            Canvas {
                id: hourglassCanvas
                anchors.centerIn: parent
                width: 136
                height: 158

                onPaint: {
                    const ctx = getContext("2d");
                    ctx.reset();

                    const cx = width * 0.5;
                    const topY = 16;
                    const botY = height - 16;
                    const midY = (topY + botY) * 0.5;
                    const halfW = 40;
                    const neckW = 5;
                    const p = card.progress;

                    const traceUpper = () => {
                        ctx.beginPath();
                        ctx.moveTo(cx - halfW, topY);
                        ctx.lineTo(cx + halfW, topY);
                        ctx.lineTo(cx + neckW, midY);
                        ctx.lineTo(cx - neckW, midY);
                        ctx.closePath();
                    };

                    const traceLower = () => {
                        ctx.beginPath();
                        ctx.moveTo(cx - neckW, midY);
                        ctx.lineTo(cx + neckW, midY);
                        ctx.lineTo(cx + halfW, botY);
                        ctx.lineTo(cx - halfW, botY);
                        ctx.closePath();
                    };

                    ctx.fillStyle = "#F2F2F0";
                    traceUpper();
                    ctx.fill();
                    traceLower();
                    ctx.fill();

                    const upperRemain = Math.max(0.0, 1.0 - p);
                    if (upperRemain > 0.002) {
                        const upperH = (midY - topY - 4) * upperRemain;
                        const surfaceY = midY - upperH;
                        ctx.save();
                        traceUpper();
                        ctx.clip();
                        ctx.fillStyle = "#050505";
                        ctx.fillRect(cx - halfW - 2, surfaceY, (halfW + 2) * 2, midY - surfaceY + 2);
                        if (card.isRunning) {
                            ctx.fillStyle = "#F2F2F0";
                            ctx.beginPath();
                            ctx.moveTo(cx - 10, surfaceY);
                            ctx.lineTo(cx, surfaceY + 5);
                            ctx.lineTo(cx + 10, surfaceY);
                            ctx.closePath();
                            ctx.fill();
                        }
                        ctx.restore();
                    }

                    if (p > 0.002) {
                        const maxFillH = botY - midY - 6;
                        const fillH = maxFillH * p;
                        const baseY = botY - fillH;
                        const moundPeak = Math.min(11, Math.sin(Math.min(1.0, p) * Math.PI) * 12 + (1.0 - p) * 4);
                        ctx.save();
                        traceLower();
                        ctx.clip();
                        ctx.fillStyle = "#050505";
                        ctx.beginPath();
                        ctx.moveTo(cx - halfW - 2, botY + 2);
                        ctx.lineTo(cx - halfW - 2, baseY + 3);
                        ctx.lineTo(cx, Math.max(midY + 4, baseY - moundPeak));
                        ctx.lineTo(cx + halfW + 2, baseY + 3);
                        ctx.lineTo(cx + halfW + 2, botY + 2);
                        ctx.closePath();
                        ctx.fill();
                        ctx.restore();
                    }

                    if (card.isRunning && p < 0.999) {
                        const streamBottom = Math.min(botY - 2, botY - (botY - midY - 6) * p);
                        ctx.strokeStyle = "#050505";
                        ctx.lineWidth = 1.8;
                        ctx.beginPath();
                        ctx.moveTo(cx, midY - 1);
                        ctx.lineTo(cx, streamBottom);
                        ctx.stroke();

                        const phase = 1.0 - ((Date.now() % 1000) / 1000.0);
                        ctx.fillStyle = "#050505";
                        for (let i = 0; i < 3; i++) {
                            const frac = (phase + i * 0.33) % 1.0;
                            const gy = midY + frac * Math.max(4, streamBottom - midY);
                            ctx.beginPath();
                            ctx.arc(cx + (i % 2 === 0 ? -1.4 : 1.4), gy, 1.35, 0, Math.PI * 2);
                            ctx.fill();
                        }
                    }

                    ctx.strokeStyle = card.flashInverted ? "#050505" : "#FFFFFF";
                    ctx.lineWidth = 2.5;
                    traceUpper();
                    ctx.stroke();
                    traceLower();
                    ctx.stroke();

                    ctx.strokeStyle = "#0E0E0F";
                    ctx.lineWidth = 1.5;
                    ctx.beginPath();
                    ctx.moveTo(cx - halfW + 10, topY + 6);
                    ctx.lineTo(cx - neckW - 8, midY - 12);
                    ctx.stroke();

                    ctx.fillStyle = card.flashInverted ? "#050505" : "#F2F2F0";
                    ctx.fillRect(cx - halfW - 9, topY - 9, (halfW + 9) * 2, 9);
                    ctx.fillRect(cx - halfW - 9, botY, (halfW + 9) * 2, 9);
                    ctx.fillStyle = card.flashInverted ? "#F2F2F0" : "#0E0E0F";
                    ctx.fillRect(cx - halfW - 5, topY - 6, (halfW + 5) * 2, 3);
                    ctx.fillRect(cx - halfW - 5, botY + 3, (halfW + 5) * 2, 3);
                }

                Component.onCompleted: requestPaint()
            }

            Rectangle {
                visible: card.isFinished
                anchors.centerIn: parent
                rotation: -7
                color: card.bgBase
                border.width: 2
                border.color: card.borderActive
                radius: 0
                implicitWidth: timeUpInner.implicitWidth + 10
                implicitHeight: timeUpInner.implicitHeight + 10
                z: 10

                Rectangle {
                    id: timeUpInner
                    anchors.centerIn: parent
                    color: card.paperWhite
                    border.width: 1
                    border.color: card.bgInk
                    radius: 0
                    implicitWidth: timeUpLbl.implicitWidth + 16
                    implicitHeight: timeUpLbl.implicitHeight + 6

                    Text {
                        id: timeUpLbl
                        anchors.centerIn: parent
                        text: "TIME UP"
                        color: card.bgBase
                        font.family: Theme.fontMono
                        font.pixelSize: 13
                        font.bold: true
                        font.letterSpacing: 2.0
                    }
                }
            }
        }

        // Countdown readout
        Text {
            Layout.alignment: Qt.AlignHCenter
            text: card.formattedTime
            color: card.fgCol
            font.family: Theme.fontMono
            font.pixelSize: 22
            font.bold: true
            font.letterSpacing: 1.5
        }

        // Mechanical Hours (0-12) and Minutes (0-59) steppers
        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2
                Text {
                    text: "ЧАСЫ (0–12)"
                    color: card.fgDimCol
                    font.family: Theme.fontMono
                    font.pixelSize: 9
                }
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 28
                    color: card.bgBase
                    border.width: 2
                    border.color: card.frameCol
                    radius: 0
                    opacity: card.isRunning ? 0.5 : 1.0

                    RowLayout {
                        anchors.fill: parent
                        spacing: 0
                        Rectangle {
                            Layout.preferredWidth: 26
                            Layout.fillHeight: true
                            color: hMinusM.containsMouse ? card.paperWhite : card.bgCard
                            border.width: 1
                            border.color: card.frameCol
                            Text {
                                anchors.centerIn: parent
                                text: "−"
                                color: hMinusM.containsMouse ? card.bgBase : card.fgCol
                                font.family: Theme.fontMono
                                font.pixelSize: 12
                                font.bold: true
                            }
                            MouseArea {
                                id: hMinusM
                                anchors.fill: parent
                                hoverEnabled: true
                                enabled: !card.isRunning
                                cursorShape: Qt.PointingHandCursor
                                onClicked: StudentService.setHourglassDuration(Math.max(0, card.dispHours - 1), card.dispMinutes)
                            }
                        }
                        Text {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            text: String(card.dispHours)
                            color: card.textPrimary
                            font.family: Theme.fontMono
                            font.pixelSize: 12
                            font.bold: true
                        }
                        Rectangle {
                            Layout.preferredWidth: 26
                            Layout.fillHeight: true
                            color: hPlusM.containsMouse ? card.paperWhite : card.bgCard
                            border.width: 1
                            border.color: card.frameCol
                            Text {
                                anchors.centerIn: parent
                                text: "+"
                                color: hPlusM.containsMouse ? card.bgBase : card.fgCol
                                font.family: Theme.fontMono
                                font.pixelSize: 12
                                font.bold: true
                            }
                            MouseArea {
                                id: hPlusM
                                anchors.fill: parent
                                hoverEnabled: true
                                enabled: !card.isRunning
                                cursorShape: Qt.PointingHandCursor
                                onClicked: StudentService.setHourglassDuration(Math.min(12, card.dispHours + 1), card.dispMinutes)
                            }
                        }
                    }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2
                Text {
                    text: "МИН (0–59)"
                    color: card.fgDimCol
                    font.family: Theme.fontMono
                    font.pixelSize: 9
                }
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 28
                    color: card.bgBase
                    border.width: 2
                    border.color: card.frameCol
                    radius: 0
                    opacity: card.isRunning ? 0.5 : 1.0

                    RowLayout {
                        anchors.fill: parent
                        spacing: 0
                        Rectangle {
                            Layout.preferredWidth: 26
                            Layout.fillHeight: true
                            color: mMinusM.containsMouse ? card.paperWhite : card.bgCard
                            border.width: 1
                            border.color: card.frameCol
                            Text {
                                anchors.centerIn: parent
                                text: "−"
                                color: mMinusM.containsMouse ? card.bgBase : card.fgCol
                                font.family: Theme.fontMono
                                font.pixelSize: 12
                                font.bold: true
                            }
                            MouseArea {
                                id: mMinusM
                                anchors.fill: parent
                                hoverEnabled: true
                                enabled: !card.isRunning
                                cursorShape: Qt.PointingHandCursor
                                onClicked: StudentService.setHourglassDuration(card.dispHours, (card.dispMinutes + 59) % 60)
                            }
                        }
                        Text {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            text: (card.dispMinutes < 10 ? "0" : "") + card.dispMinutes
                            color: card.textPrimary
                            font.family: Theme.fontMono
                            font.pixelSize: 12
                            font.bold: true
                        }
                        Rectangle {
                            Layout.preferredWidth: 26
                            Layout.fillHeight: true
                            color: mPlusM.containsMouse ? card.paperWhite : card.bgCard
                            border.width: 1
                            border.color: card.frameCol
                            Text {
                                anchors.centerIn: parent
                                text: "+"
                                color: mPlusM.containsMouse ? card.bgBase : card.fgCol
                                font.family: Theme.fontMono
                                font.pixelSize: 12
                                font.bold: true
                            }
                            MouseArea {
                                id: mPlusM
                                anchors.fill: parent
                                hoverEnabled: true
                                enabled: !card.isRunning
                                cursorShape: Qt.PointingHandCursor
                                onClicked: StudentService.setHourglassDuration(card.dispHours, (card.dispMinutes + 1) % 60)
                            }
                        }
                    }
                }
            }
        }

        // Quick presets: 5 / 15 / 25 / 45 min
        RowLayout {
            Layout.fillWidth: true
            spacing: 4

            Repeater {
                model: [5, 15, 25, 45]
                delegate: Rectangle {
                    id: presetBtn
                    required property int modelData
                    readonly property bool isActive: card.totalMs === presetBtn.modelData * 60000
                    Layout.fillWidth: true
                    implicitHeight: 24
                    radius: 0
                    color: presetBtn.isActive ? card.paperWhite : (presetM.containsMouse ? card.bgElevated : card.bgBase)
                    border.width: presetBtn.isActive ? 2 : 1
                    border.color: presetBtn.isActive ? card.borderActive : card.frameCol
                    opacity: card.isRunning ? 0.45 : 1.0
                    Behavior on color { ColorAnimation { duration: 70 } }

                    Text {
                        anchors.centerIn: parent
                        text: presetBtn.modelData + "М"
                        color: presetBtn.isActive ? card.bgBase : card.fgCol
                        font.family: Theme.fontMono
                        font.pixelSize: 10
                        font.bold: true
                    }
                    MouseArea {
                        id: presetM
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: !card.isRunning
                        cursorShape: Qt.PointingHandCursor
                        onClicked: StudentService.setHourglassDuration(0, presetBtn.modelData)
                    }
                }
            }
        }

        // Controls: START / PAUSE / RESET
        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 32
                radius: 0
                color: spMouse.containsMouse ? card.bgBase : card.paperWhite
                border.width: 2
                border.color: card.borderActive
                Behavior on color { ColorAnimation { duration: 70 } }
                Text {
                    anchors.centerIn: parent
                    text: card.isRunning ? "ПАУЗА" : "СТАРТ"
                    color: spMouse.containsMouse ? card.textPrimary : card.bgBase
                    font.family: Theme.fontMono
                    font.pixelSize: 11
                    font.bold: true
                    font.letterSpacing: 1.0
                }
                MouseArea {
                    id: spMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (card.isRunning) StudentService.pauseHourglass();
                        else StudentService.startHourglass();
                    }
                }
            }

            Rectangle {
                Layout.preferredWidth: 74
                implicitHeight: 32
                radius: 0
                color: rstMouse.containsMouse ? card.paperWhite : card.bgBase
                border.width: 2
                border.color: card.frameCol
                Behavior on color { ColorAnimation { duration: 70 } }
                Text {
                    anchors.centerIn: parent
                    text: "СБРОС"
                    color: rstMouse.containsMouse ? card.bgBase : card.fgCol
                    font.family: Theme.fontMono
                    font.pixelSize: 10
                    font.bold: true
                    font.letterSpacing: 0.8
                }
                MouseArea {
                    id: rstMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: StudentService.resetHourglass()
                }
            }
        }
    }
}
