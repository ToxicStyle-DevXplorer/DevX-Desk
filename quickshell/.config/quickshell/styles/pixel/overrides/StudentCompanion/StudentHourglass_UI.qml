pragma ComponentBehavior: Bound

// =========================================================================
// [UI] STUDENT COMPANION — Adaptive Hourglass Timer (SettingsKit_UI Native)
// Supports both compactMode (sidebar widget on Schedule tab) and full tab.
// Backed by StudentService (continues ticking even when overlay is closed).
// =========================================================================
import QtQuick
import QtQuick.Layouts
import "../../../../services"
import "../../../../components/Settings"

Item {
    id: card

    required property var ui
    property bool compactMode: true
    property bool flashSuccess: false

    readonly property int totalMs: StudentService.hourglassTotalMs
    readonly property int remainingMs: StudentService.hourglassRemainingMs
    readonly property bool isRunning: StudentService.hourglassRunning
    readonly property bool isFinished: StudentService.hourglassFinished
    readonly property bool isPaused: !card.isRunning && !card.isFinished && card.remainingMs < card.totalMs
    readonly property real progress: card.totalMs > 0 ? Math.max(0.0, Math.min(1.0, 1.0 - (card.remainingMs / card.totalMs))) : 0.0

    readonly property var compactPresets: [
        { value: 5, label: "5м" },
        { value: 15, label: "15м" },
        { value: 25, label: "25м" },
        { value: 45, label: "45м" }
    ]
    readonly property var fullPresets: [
        { value: 5, label: "5м" },
        { value: 15, label: "15м" },
        { value: 25, label: "25м" },
        { value: 45, label: "45м" },
        { value: 60, label: "60м" }
    ]
    readonly property bool allowAnim: !StudentService.reduceMotion && !card.ui.reduceMotion && !card.ui.perfMode

    readonly property int dispHours: Math.floor(Math.round(card.totalMs / 60000) / 60)
    readonly property int dispMinutes: Math.round(card.totalMs / 60000) % 60

    readonly property color sandColor: card.isFinished
                                       ? card.ui.cSuccess
                                       : (card.isPaused ? card.ui.cWarning : card.ui.accent)

    readonly property string formattedTime: {
        const totalSec = Math.max(0, Math.ceil(card.remainingMs / 1000));
        const h = Math.floor(totalSec / 3600);
        const m = Math.floor((totalSec % 3600) / 60);
        const s = totalSec % 60;
        const pad = (n) => (n < 10 ? "0" : "") + n;
        return pad(h) + ":" + pad(m) + ":" + pad(s);
    }

    onProgressChanged: hourglassCanvas.requestPaint()
    onIsRunningChanged: hourglassCanvas.requestPaint()
    onIsFinishedChanged: hourglassCanvas.requestPaint()
    onIsPausedChanged: hourglassCanvas.requestPaint()
    onSandColorChanged: hourglassCanvas.requestPaint()

    Connections {
        target: card.ui
        function onAccentChanged() { hourglassCanvas.requestPaint(); }
        function onIsDarkChanged() { hourglassCanvas.requestPaint(); }
        function onCTextChanged() { hourglassCanvas.requestPaint(); }
        function onCBgChanged() { hourglassCanvas.requestPaint(); }
    }

    Connections {
        target: StudentService
        function onHourglassCompleted() {
            if (!StudentService.reduceMotion) {
                card.flashSuccess = true;
                flashSnapTimer.restart();
            }
            hourglassCanvas.requestPaint();
        }
    }

    Timer { id: flashSnapTimer; interval: 260; repeat: false; onTriggered: card.flashSuccess = false }

    RotationAnimation {
        id: flipAnim
        target: hourglassCanvas
        from: 0
        to: 180
        duration: 250
        easing.type: Easing.OutCubic
        onFinished: hourglassCanvas.rotation = 0
    }

    function triggerFlip(): void {
        if (!card.allowAnim) return;
        flipAnim.restart();
    }

    Timer {
        interval: 50
        repeat: true
        running: card.visible && card.isRunning && !card.ui.perfMode && !card.ui.reduceMotion
        onTriggered: hourglassCanvas.requestPaint()
    }

    Rectangle {
        visible: card.ui.isManga
        x: 2; y: 2
        width: parent.width; height: parent.height
        radius: card.ui.r(20)
        color: card.ui.hardShadow
    }

    Rectangle {
        anchors.fill: parent
        radius: card.ui.isManga ? card.ui.r(20) : card.ui.r(26)
        color: card.flashSuccess ? Qt.alpha(card.ui.cSuccess, card.ui.isDark ? 0.20 : 0.14) : card.ui.cardColor
        border.width: card.isRunning ? 1.5 : (card.ui.isManga ? 1 : card.ui.cardBorderW)
        border.color: card.isFinished
                      ? card.ui.cSuccess
                      : (card.isRunning ? Qt.alpha(card.ui.accent, 0.65) : (card.ui.isManga ? card.ui.inkBorder : card.ui.glass(card.ui.cText, 0.07)))
        clip: true

        Behavior on color { enabled: card.allowAnim; ColorAnimation { duration: card.ui.dur(150) } }
        Behavior on border.color { enabled: card.allowAnim; ColorAnimation { duration: card.ui.dur(150) } }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: card.compactMode ? 14 : 20
            spacing: card.compactMode ? 8 : 14

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Text {
                    text: "Песочные часы"
                    color: card.ui.cText
                    font.family: card.ui.fontUi
                    font.pixelSize: card.ui.fs(card.compactMode ? 14 : 16)
                    font.bold: true
                    Layout.fillWidth: true
                }

                Rectangle {
                    radius: card.ui.r(10)
                    color: card.isFinished
                           ? card.ui.cSuccess
                           : (card.isRunning
                              ? card.ui.accent
                              : (card.isPaused ? Qt.alpha(card.ui.cWarning, 0.18) : card.ui.glass(card.ui.cText, 0.08)))
                    implicitWidth: badgeTxt.implicitWidth + 14
                    implicitHeight: 22

                    Text {
                        id: badgeTxt
                        anchors.centerIn: parent
                        text: card.isFinished ? "Готово" : (card.isRunning ? "Идёт" : (card.isPaused ? "Пауза" : "Готов"))
                        color: card.isFinished
                               ? card.ui.onColor(card.ui.cSuccess)
                               : (card.isRunning ? card.ui.onAccent : (card.isPaused ? card.ui.cWarning : card.ui.cTextDim))
                        font.family: card.ui.fontUi
                        font.pixelSize: card.ui.fs(10)
                        font.bold: true
                    }
                }
            }

            // Glass hourglass viewport
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: !card.compactMode
                Layout.preferredHeight: card.compactMode ? 124 : 240
                radius: card.ui.r(18)
                color: card.ui.isManga ? card.ui.cSurface : card.ui.glass(card.ui.cBg, 0.60)
                border.width: 1
                border.color: card.isRunning ? Qt.alpha(card.ui.accent, 0.45) : card.ui.glass(card.ui.cText, 0.08)
                clip: true

                Canvas {
                    id: hourglassCanvas
                    anchors.centerIn: parent
                    width: card.compactMode ? 114 : 210
                    height: card.compactMode ? 112 : 210
                    renderStrategy: Canvas.Cooperative

                    onPaint: {
                        if (!card.visible || width <= 0 || height <= 0) return;
                        const ctx = getContext("2d");
                        ctx.reset();

                        const cx = width * 0.5;
                        const pad = Math.round(height * 0.11);
                        const topY = pad;
                        const botY = height - pad;
                        const midY = (topY + botY) * 0.5;
                        const halfW = Math.round(width * 0.28);
                        const neckW = Math.max(4, Math.round(width * 0.04));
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

                        // Glass cavity tint
                        ctx.fillStyle = Qt.alpha(card.sandColor, card.ui.isDark ? 0.11 : 0.08);
                        traceUpper();
                        ctx.fill();
                        traceLower();
                        ctx.fill();

                        // Upper sand chamber
                        const upperRemain = Math.max(0.0, 1.0 - p);
                        if (upperRemain > 0.002) {
                            const upperH = (midY - topY - 4) * upperRemain;
                            const surfaceY = midY - upperH;
                            ctx.save();
                            traceUpper();
                            ctx.clip();
                            ctx.fillStyle = card.sandColor;
                            ctx.globalAlpha = card.ui.isDark ? 0.88 : 0.84;
                            ctx.fillRect(cx - halfW - 2, surfaceY, (halfW + 2) * 2, midY - surfaceY + 2);
                            if (card.isRunning) {
                                ctx.fillStyle = card.ui.cBg;
                                ctx.globalAlpha = 0.78;
                                ctx.beginPath();
                                ctx.moveTo(cx - Math.max(7, halfW * 0.25), surfaceY);
                                ctx.lineTo(cx, surfaceY + Math.max(4, halfW * 0.14));
                                ctx.lineTo(cx + Math.max(7, halfW * 0.25), surfaceY);
                                ctx.closePath();
                                ctx.fill();
                            }
                            ctx.restore();
                        }

                        // Lower sand mound
                        if (p > 0.002) {
                            const maxFillH = botY - midY - 5;
                            const fillH = maxFillH * p;
                            const baseY = botY - fillH;
                            const moundPeak = Math.min(12, Math.sin(Math.min(1.0, p) * Math.PI) * 11 + (1.0 - p) * 3);
                            ctx.save();
                            traceLower();
                            ctx.clip();
                            ctx.fillStyle = card.sandColor;
                            ctx.globalAlpha = card.ui.isDark ? 0.92 : 0.88;
                            ctx.beginPath();
                            ctx.moveTo(cx - halfW - 2, botY + 2);
                            ctx.lineTo(cx - halfW - 2, baseY + 2);
                            ctx.lineTo(cx, Math.max(midY + 3, baseY - moundPeak));
                            ctx.lineTo(cx + halfW + 2, baseY + 2);
                            ctx.lineTo(cx + halfW + 2, botY + 2);
                            ctx.closePath();
                            ctx.fill();
                            ctx.restore();
                        }

                        // Active stream + grains
                        if (card.isRunning && p < 0.999) {
                            const streamBottom = Math.min(botY - 2, botY - (botY - midY - 5) * p);
                            ctx.strokeStyle = card.sandColor;
                            ctx.lineWidth = card.compactMode ? 1.6 : 2.2;
                            ctx.beginPath();
                            ctx.moveTo(cx, midY - 1);
                            ctx.lineTo(cx, streamBottom);
                            ctx.stroke();

                            const phase = 1.0 - ((Date.now() % 900) / 900.0);
                            ctx.fillStyle = card.sandColor;
                            for (let i = 0; i < 4; i++) {
                                const frac = (phase + i * 0.25) % 1.0;
                                const gy = midY + frac * Math.max(4, streamBottom - midY);
                                ctx.beginPath();
                                ctx.arc(cx + (i % 2 === 0 ? -1.4 : 1.4), gy, card.compactMode ? 1.2 : 1.7, 0, Math.PI * 2);
                                ctx.fill();
                            }
                        }

                        // Glass contour
                        ctx.strokeStyle = Qt.alpha(card.ui.cText, card.ui.isDark ? 0.72 : 0.58);
                        ctx.lineWidth = card.compactMode ? 1.8 : 2.4;
                        traceUpper();
                        ctx.stroke();
                        traceLower();
                        ctx.stroke();

                        // Specular streak
                        ctx.strokeStyle = Qt.alpha(card.ui.cText, 0.26);
                        ctx.lineWidth = 1.3;
                        ctx.beginPath();
                        ctx.moveTo(cx - halfW + 8, topY + 6);
                        ctx.lineTo(cx - neckW - 6, midY - 9);
                        ctx.stroke();

                        // Top & bottom caps
                        const capH = card.compactMode ? 6 : 8;
                        const capExt = card.compactMode ? 6 : 9;
                        ctx.fillStyle = card.sandColor;
                        ctx.fillRect(cx - halfW - capExt, topY - capH, (halfW + capExt) * 2, capH);
                        ctx.fillRect(cx - halfW - capExt, botY, (halfW + capExt) * 2, capH);
                    }

                    Component.onCompleted: requestPaint()
                }

                Rectangle {
                    visible: card.isFinished
                    anchors.centerIn: parent
                    rotation: card.ui.isManga ? -6 : 0
                    radius: card.ui.r(12)
                    color: card.ui.cSuccess
                    implicitWidth: timeUpLbl.implicitWidth + 24
                    implicitHeight: timeUpLbl.implicitHeight + 10
                    z: 10
                    Text {
                        id: timeUpLbl
                        anchors.centerIn: parent
                        text: "TIME UP"
                        color: card.ui.onColor(card.ui.cSuccess)
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: card.ui.fs(13)
                        font.bold: true
                        font.letterSpacing: 1.8
                    }
                }
            }

            // Countdown readout
            Text {
                Layout.alignment: Qt.AlignHCenter
                text: card.formattedTime
                color: card.isFinished ? card.ui.cSuccess : card.ui.cText
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: card.ui.fs(card.compactMode ? 22 : 34)
                font.bold: true
            }

            // Steppers: Hours (0-12) & Minutes (0-59) matching Settings SStepper shape
            RowLayout {
                Layout.fillWidth: true
                Layout.maximumWidth: card.compactMode ? 999 : 420
                Layout.alignment: Qt.AlignHCenter
                spacing: 8

                // Hours stepper
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: card.compactMode ? 32 : 38
                    radius: card.ui.r(18)
                    color: card.ui.isManga ? card.ui.cSurface : card.ui.glass(card.ui.cBg, 0.6)
                    border.width: card.ui.isManga ? 1 : 0
                    border.color: card.ui.inkBorder
                    opacity: card.isRunning ? 0.45 : 1.0

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 3
                        spacing: 0
                        Rectangle {
                            Layout.preferredWidth: card.compactMode ? 26 : 32
                            Layout.fillHeight: true
                            radius: card.ui.r(15)
                            color: hMinM.containsMouse ? card.ui.glass(card.ui.accent, 0.22) : "transparent"
                            scale: hMinM.pressed ? 0.86 : (hMinM.containsMouse ? 1.06 : 1.0)
                            Behavior on scale {
                                enabled: !card.ui.reduceMotion
                                NumberAnimation { duration: hMinM.pressed ? 90 : 210; easing.type: hMinM.pressed ? Easing.OutQuad : Easing.OutBack; easing.overshoot: 1.25 }
                            }
                            Behavior on color { ColorAnimation { duration: 120 } }
                            Text { anchors.centerIn: parent; text: "−"; color: card.ui.cText; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 13; font.bold: true }
                            MouseArea {
                                id: hMinM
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
                            text: card.dispHours + " ч"
                            color: card.ui.cText
                            font.family: card.ui.fontUi
                            font.pixelSize: card.ui.fs(12)
                            font.bold: true
                            MouseArea {
                                anchors.fill: parent
                                enabled: !card.isRunning
                                onWheel: (w) => {
                                    const d = w.angleDelta.y > 0 ? 1 : -1;
                                    StudentService.setHourglassDuration(Math.max(0, Math.min(12, card.dispHours + d)), card.dispMinutes);
                                }
                            }
                        }
                        Rectangle {
                            Layout.preferredWidth: card.compactMode ? 26 : 32
                            Layout.fillHeight: true
                            radius: card.ui.r(15)
                            color: hPlsM.containsMouse ? card.ui.glass(card.ui.accent, 0.22) : "transparent"
                            scale: hPlsM.pressed ? 0.86 : (hPlsM.containsMouse ? 1.06 : 1.0)
                            Behavior on scale {
                                enabled: !card.ui.reduceMotion
                                NumberAnimation { duration: hPlsM.pressed ? 90 : 210; easing.type: hPlsM.pressed ? Easing.OutQuad : Easing.OutBack; easing.overshoot: 1.25 }
                            }
                            Behavior on color { ColorAnimation { duration: 120 } }
                            Text { anchors.centerIn: parent; text: "+"; color: card.ui.cText; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 13; font.bold: true }
                            MouseArea {
                                id: hPlsM
                                anchors.fill: parent
                                hoverEnabled: true
                                enabled: !card.isRunning
                                cursorShape: Qt.PointingHandCursor
                                onClicked: StudentService.setHourglassDuration(Math.min(12, card.dispHours + 1), card.dispMinutes)
                            }
                        }
                    }
                }

                // Minutes stepper
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: card.compactMode ? 32 : 38
                    radius: card.ui.r(18)
                    color: card.ui.isManga ? card.ui.cSurface : card.ui.glass(card.ui.cBg, 0.6)
                    border.width: card.ui.isManga ? 1 : 0
                    border.color: card.ui.inkBorder
                    opacity: card.isRunning ? 0.45 : 1.0

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 3
                        spacing: 0
                        Rectangle {
                            Layout.preferredWidth: card.compactMode ? 26 : 32
                            Layout.fillHeight: true
                            radius: card.ui.r(15)
                            color: mMinM.containsMouse ? card.ui.glass(card.ui.accent, 0.22) : "transparent"
                            scale: mMinM.pressed ? 0.86 : (mMinM.containsMouse ? 1.06 : 1.0)
                            Behavior on scale {
                                enabled: !card.ui.reduceMotion
                                NumberAnimation { duration: mMinM.pressed ? 90 : 210; easing.type: mMinM.pressed ? Easing.OutQuad : Easing.OutBack; easing.overshoot: 1.25 }
                            }
                            Behavior on color { ColorAnimation { duration: 120 } }
                            Text { anchors.centerIn: parent; text: "−"; color: card.ui.cText; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 13; font.bold: true }
                            MouseArea {
                                id: mMinM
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
                            text: (card.dispMinutes < 10 ? "0" : "") + card.dispMinutes + " мин"
                            color: card.ui.cText
                            font.family: card.ui.fontUi
                            font.pixelSize: card.ui.fs(12)
                            font.bold: true
                            MouseArea {
                                anchors.fill: parent
                                enabled: !card.isRunning
                                onWheel: (w) => {
                                    const d = w.angleDelta.y > 0 ? 1 : -1;
                                    StudentService.setHourglassDuration(card.dispHours, (card.dispMinutes + d + 60) % 60);
                                }
                            }
                        }
                        Rectangle {
                            Layout.preferredWidth: card.compactMode ? 26 : 32
                            Layout.fillHeight: true
                            radius: card.ui.r(15)
                            color: mPlsM.containsMouse ? card.ui.glass(card.ui.accent, 0.22) : "transparent"
                            scale: mPlsM.pressed ? 0.86 : (mPlsM.containsMouse ? 1.06 : 1.0)
                            Behavior on scale {
                                enabled: !card.ui.reduceMotion
                                NumberAnimation { duration: mPlsM.pressed ? 90 : 210; easing.type: mPlsM.pressed ? Easing.OutQuad : Easing.OutBack; easing.overshoot: 1.25 }
                            }
                            Behavior on color { ColorAnimation { duration: 120 } }
                            Text { anchors.centerIn: parent; text: "+"; color: card.ui.cText; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 13; font.bold: true }
                            MouseArea {
                                id: mPlsM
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

            // Presets row (iOS sliding-pill segmented bar + "До конца пары" chip)
            RowLayout {
                Layout.fillWidth: true
                Layout.maximumWidth: card.compactMode ? 999 : 540
                Layout.alignment: Qt.AlignHCenter
                spacing: 8
                opacity: card.isRunning ? 0.45 : 1.0

                StudentSegmentedBar_UX {
                    ui: card.ui
                    Layout.fillWidth: true
                    proportionalWidth: false
                    trackHeight: card.compactMode ? 30 : 34
                    fontSize: card.ui.fs(11)
                    enabled: !card.isRunning
                    currentValue: Math.round(card.totalMs / 60000)
                    items: card.compactMode ? card.compactPresets : card.fullPresets
                    onSelected: (v) => StudentService.setHourglassDuration(0, Number(v))
                }

                SettingsKit_UI.SChip {
                    ui: card.ui
                    visible: StudentService.statusState === "in_class" && StudentService.countdownSeconds > 0
                    enabled: !card.isRunning
                    implicitHeight: card.compactMode ? 30 : 34
                    text: "До конца пары"
                    onClicked: StudentService.startHourglassSeconds(StudentService.countdownSeconds)
                }
            }

            // Action buttons (iOS spring buttons)
            RowLayout {
                Layout.fillWidth: true
                Layout.maximumWidth: card.compactMode ? 999 : 540
                Layout.alignment: Qt.AlignHCenter
                spacing: 8

                StudentIosButton_UX {
                    ui: card.ui
                    Layout.fillWidth: true
                    implicitHeight: card.compactMode ? 34 : 40
                    primary: !card.isRunning
                    tint: card.isRunning ? card.ui.cWarning : card.ui.accent
                    text: card.isRunning ? "Пауза" : "Старт"
                    onClicked: {
                        if (card.isRunning) {
                            StudentService.pauseHourglass();
                        } else {
                            if (card.isFinished) card.triggerFlip();
                            StudentService.startHourglass();
                        }
                    }
                }

                StudentIosButton_UX {
                    ui: card.ui
                    Layout.preferredWidth: card.compactMode ? 88 : 112
                    implicitHeight: card.compactMode ? 34 : 40
                    primary: false
                    text: "Сброс"
                    onClicked: {
                        card.triggerFlip();
                        StudentService.resetHourglass();
                    }
                }
            }
        }
    }
}
