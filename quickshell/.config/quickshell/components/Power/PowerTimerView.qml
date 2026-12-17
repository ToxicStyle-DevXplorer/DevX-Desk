import QtQuick
import QtQuick.Layouts
import "../../theme"
import "../../services"

ColumnLayout {
    id: timerView
    required property var power
    visible: power.centerTab === 2
    spacing: 10

    // Выбор целевого действия (со скользящей плашкой как в шапке)
    RowLayout {
        Layout.fillWidth: true
        spacing: 8
        Text { text: "Действие:"; font.family: power.fontUi; font.pixelSize: power.fs(12); font.bold: true; color: power.cTextDim }

        Rectangle {
            Layout.fillWidth: true
            height: 36
            radius: power.r(12)
            color: power.cElevated
            border.width: 1
            border.color: power.cBorder

            Rectangle {
                readonly property int selIdx: {
                    for (let i = 0; i < power.automationActions.length; i++) {
                        if (power.automationActions[i].id === power.timerTargetAction) return i;
                    }
                    return 0;
                }
                readonly property Item targetBtn: tActRep.count > selIdx ? tActRep.itemAt(selIdx) : null
                readonly property color targetTint: power.automationActions[selIdx] ? power.automationActions[selIdx].tint : power.cAccent
                visible: targetBtn !== null
                x: targetBtn ? (4 + targetBtn.x) : 4
                y: 4
                width: targetBtn ? targetBtn.width : 0
                height: 28
                radius: power.r(9)
                color: targetTint

                Behavior on x {
                    enabled: power.animTabs && power.dur(220) > 0
                    NumberAnimation {
                        duration: power.dur(260)
                        easing.type: power.easeEmph
                        easing.overshoot: power.overshoot * 0.85
                    }
                }
                Behavior on width {
                    enabled: power.animTabs && power.dur(220) > 0
                    NumberAnimation {
                        duration: power.dur(220)
                        easing.type: power.easeStd
                    }
                }
                Behavior on color { ColorAnimation { duration: power.dur(180) } }
            }

            RowLayout {
                anchors.fill: parent
                anchors.margins: 4
                spacing: 4
                Repeater {
                    id: tActRep
                    model: power.automationActions
                    delegate: Item {
                        required property var modelData
                        readonly property bool sel: power.timerTargetAction === modelData.id
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        scale: tActMa.pressed ? 0.95 : ((power.hoverFx && tActMa.containsMouse && !sel) ? 1.02 : 1.0)
                        Behavior on scale { NumberAnimation { duration: power.dur(160); easing.type: power.easeEmph; easing.overshoot: power.overshoot } }
                        Text {
                            anchors.centerIn: parent
                            text: modelData.label
                            font.family: power.fontUi
                            font.pixelSize: power.fs(11)
                            font.bold: sel
                            color: sel ? "#ffffff" : (tActMa.containsMouse ? power.cText : power.cTextDim)
                            Behavior on color { ColorAnimation { duration: power.dur(150) } }
                        }
                        MouseArea { id: tActMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: power.timerTargetAction = modelData.id }
                    }
                }
            }
        }
    }

    // Режим: Через время / В точное время (со скользящим индикатором)
    RowLayout {
        Layout.fillWidth: true
        spacing: 8
        Text { text: "Когда выполнить"; font.family: power.fontUi; font.pixelSize: power.fs(12); color: power.cTextDim }
        Item { Layout.fillWidth: true }

        Rectangle {
            height: 34
            width: tmModeRow.implicitWidth + 8
            radius: power.r(11)
            color: power.cElevated
            border.width: 1
            border.color: power.cBorder

            Rectangle {
                readonly property int selIdx: power.timerMode === "at" ? 1 : 0
                readonly property Item targetBtn: tmModeRep.count > selIdx ? tmModeRep.itemAt(selIdx) : null
                visible: targetBtn !== null
                x: targetBtn ? (4 + targetBtn.x) : 4
                y: 4
                width: targetBtn ? targetBtn.width : 0
                height: 26
                radius: power.r(8)
                color: power.cAccent

                Behavior on x {
                    enabled: power.animTabs && power.dur(220) > 0
                    NumberAnimation {
                        duration: power.dur(240)
                        easing.type: power.easeEmph
                        easing.overshoot: power.overshoot * 0.75
                    }
                }
                Behavior on width {
                    enabled: power.animTabs && power.dur(220) > 0
                    NumberAnimation {
                        duration: power.dur(220)
                        easing.type: power.easeStd
                    }
                }
            }

            Row {
                id: tmModeRow
                anchors.centerIn: parent
                spacing: 4
                Repeater {
                    id: tmModeRep
                    model: [ { id: "in", label: "Через время" }, { id: "at", label: "В точное время" } ]
                    delegate: Item {
                        required property var modelData
                        readonly property bool sel: power.timerMode === modelData.id
                        height: 26
                        width: tmModeLbl.implicitWidth + 20
                        Text {
                            id: tmModeLbl
                            anchors.centerIn: parent
                            text: modelData.label
                            font.family: power.fontUi
                            font.pixelSize: power.fs(11)
                            font.bold: sel
                            color: sel ? power.onAccent : power.cTextDim
                            Behavior on color { ColorAnimation { duration: power.dur(140) } }
                        }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: power.timerMode = modelData.id }
                    }
                }
            }
        }
    }

    // Сцена таймера с кольцом прогресса
    Rectangle {
        Layout.fillWidth: true
        Layout.fillHeight: true
        radius: power.r(16)
        color: power.cElevated
        border.width: 1
        border.color: power.timerRunning ? power.cAccent : power.cBorder

        ColumnLayout {
            anchors.centerIn: parent
            width: parent.width - 28
            spacing: 12

            Item {
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: 170
                Layout.preferredHeight: 170

                Canvas {
                    anchors.fill: parent
                    antialiasing: true
                    property real prog: power.timerProgress
                    property color cAcc: power.cAccent
                    property color cTrk: Qt.alpha(power.cText, 0.12)
                    onProgChanged: requestPaint()
                    onCAccChanged: requestPaint()
                    onCTrkChanged: requestPaint()
                    Component.onCompleted: requestPaint()
                    onPaint: {
                        let ctx = getContext("2d");
                        ctx.clearRect(0, 0, width, height);
                        let cx = width / 2, cy = height / 2, rr = Math.min(width, height) / 2 - 10;
                        ctx.lineWidth = 9;
                        ctx.lineCap = "round";
                        ctx.strokeStyle = cTrk;
                        ctx.beginPath(); ctx.arc(cx, cy, rr, 0, Math.PI * 2); ctx.stroke();

                        let sweep = power.timerRunning ? (1.0 - prog) : 1.0;
                        if (sweep > 0.005) {
                            ctx.strokeStyle = cAcc;
                            ctx.beginPath();
                            ctx.arc(cx, cy, rr, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * sweep);
                            ctx.stroke();
                        }
                    }
                }

                Column {
                    anchors.centerIn: parent
                    spacing: 2
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: power.timerRunning ? "ИДЁТ ОТСЧЁТ" : "ГОТОВ"
                        font.family: power.fontUi
                        font.pixelSize: 10
                        font.bold: true
                        color: power.timerRunning ? power.cAccent : power.cTextDim
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: power.timerMode === "at" && !power.timerRunning
                              ? (power.pad2(power.timerAtH) + ":" + power.pad2(power.timerAtM))
                              : power.formatDuration(power.timerRemainingSec)
                        font.family: power.fontMono
                        font.pixelSize: 26
                        font.bold: true
                        color: power.cText
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: power.actionLabel(power.timerTargetAction) + (power.timerMode === "at" && !power.timerRunning ? "" : (" в " + power.formatEta(power.timerRemainingSec)))
                        font.family: power.fontUi
                        font.pixelSize: 10
                        color: power.cTextDim
                    }
                }
            }

            RowLayout {
                visible: power.timerMode === "in" || power.timerRunning
                Layout.fillWidth: true
                spacing: 6
                Repeater {
                    model: [
                        { "label": "-15м", "delta": -900 },
                        { "label": "-5м",  "delta": -300 },
                        { "label": "-1м",  "delta": -60 },
                        { "label": "+1м",  "delta": 60 },
                        { "label": "+5м",  "delta": 300 },
                        { "label": "+15м", "delta": 900 }
                    ]
                    delegate: Rectangle {
                        required property var modelData
                        Layout.fillWidth: true
                        height: 28
                        radius: power.r(8)
                        color: stepM.containsMouse ? power.cCard : Qt.alpha(power.cBg, 0.5)
                        border.width: 1
                        border.color: stepM.containsMouse ? power.cBorderActive : power.cBorder
                        scale: stepM.pressed ? 0.92 : ((power.hoverFx && stepM.containsMouse) ? 1.04 : 1.0)
                        Behavior on scale { NumberAnimation { duration: power.dur(150); easing.type: power.easeEmph; easing.overshoot: power.overshoot } }
                        Behavior on color { ColorAnimation { duration: power.dur(140) } }
                        Behavior on border.color { ColorAnimation { duration: power.dur(140) } }
                        Text { anchors.centerIn: parent; text: modelData.label; font.family: power.fontUi; font.pixelSize: 10; font.bold: true; color: power.cText }
                        MouseArea {
                            id: stepM
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                let next = Math.max(60, power.timerRemainingSec + modelData.delta);
                                power.timerRemainingSec = next;
                                if (!power.timerRunning) power.timerDurationSec = next;
                            }
                        }
                    }
                }
            }

            RowLayout {
                visible: power.timerMode === "at" && !power.timerRunning
                Layout.alignment: Qt.AlignHCenter
                spacing: 10
                Rectangle {
                    height: 34; width: 96; radius: power.r(10); color: power.cCard; border.width: 1; border.color: power.cBorder
                    RowLayout {
                        anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10
                        Text { text: "-"; color: power.cTextDim; font.pixelSize: 15; font.bold: true; MouseArea { anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor; onClicked: power.timerAtH = (power.timerAtH + 23) % 24 } }
                        Text { Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; text: power.pad2(power.timerAtH) + " ч"; color: power.cText; font.family: power.fontMono; font.pixelSize: 12; font.bold: true }
                        Text { text: "+"; color: power.cTextDim; font.pixelSize: 15; font.bold: true; MouseArea { anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor; onClicked: power.timerAtH = (power.timerAtH + 1) % 24 } }
                    }
                }
                Text { text: ":"; color: power.cTextDim; font.pixelSize: 18; font.bold: true }
                Rectangle {
                    height: 34; width: 96; radius: power.r(10); color: power.cCard; border.width: 1; border.color: power.cBorder
                    RowLayout {
                        anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10
                        Text { text: "-"; color: power.cTextDim; font.pixelSize: 15; font.bold: true; MouseArea { anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor; onClicked: power.timerAtM = (power.timerAtM + 55) % 60 } }
                        Text { Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; text: power.pad2(power.timerAtM) + " м"; color: power.cText; font.family: power.fontMono; font.pixelSize: 12; font.bold: true }
                        Text { text: "+"; color: power.cTextDim; font.pixelSize: 15; font.bold: true; MouseArea { anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor; onClicked: power.timerAtM = (power.timerAtM + 5) % 60 } }
                    }
                }
            }
        }
    }

    // Пресеты длительности (со скользящим индикатором)
    PowerSegmentedTrack {
        visible: power.timerMode === "in"
        power: timerView.power
        trackHeight: 32
        active: !power.timerRunning
        currentValue: power.timerDurationSec
        items: [
            { value: 900,   label: "15м" },
            { value: 1800,  label: "30м" },
            { value: 2700,  label: "45м" },
            { value: 3600,  label: "1ч" },
            { value: 7200,  label: "2ч" },
            { value: 10800, label: "3ч" }
        ]
        onSelected: (v) => {
            power.timerRunning = false;
            power.timerDurationSec = v;
            power.timerRemainingSec = v;
        }
    }

    // Кнопки управления
    RowLayout {
        Layout.fillWidth: true
        spacing: 8

        Rectangle {
            Layout.preferredWidth: 96
            height: 40
            radius: power.r(12)
            color: rstMa.containsMouse ? Qt.alpha(power.cText, 0.06) : power.cElevated
            border.width: 1
            border.color: rstMa.containsMouse ? power.cBorderActive : power.cBorder
            scale: rstMa.pressed ? 0.94 : ((power.hoverFx && rstMa.containsMouse) ? 1.03 : 1.0)
            Behavior on scale { NumberAnimation { duration: power.dur(160); easing.type: power.easeEmph; easing.overshoot: power.overshoot } }
            Behavior on color { ColorAnimation { duration: power.dur(140) } }
            Text { anchors.centerIn: parent; text: "Сброс"; font.family: power.fontUi; font.pixelSize: power.fs(12); font.bold: true; color: rstMa.containsMouse ? power.cText : power.cTextDim }
            MouseArea {
                id: rstMa
                anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                onClicked: { power.timerRunning = false; power.timerRemainingSec = power.timerDurationSec; power.flashStatus("Таймер сброшен"); }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            height: 40
            radius: power.r(12)
            color: power.timerRunning ? power.cWarning : power.cAccent
            scale: startMa.pressed ? 0.96 : ((power.hoverFx && startMa.containsMouse) ? 1.015 : 1.0)
            Behavior on scale { NumberAnimation { duration: power.dur(160); easing.type: power.easeEmph; easing.overshoot: power.overshoot } }
            Behavior on color { ColorAnimation { duration: power.dur(160) } }
            Text {
                anchors.centerIn: parent
                text: power.timerRunning ? "Пауза" : (power.timerMode === "at" ? "Поставить на " + power.pad2(power.timerAtH) + ":" + power.pad2(power.timerAtM) : "Запустить таймер")
                font.family: power.fontUi; font.pixelSize: power.fs(12); font.bold: true
                color: power.timerRunning ? "#111216" : power.onAccent
            }
            MouseArea {
                id: startMa
                anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (power.timerRunning) { power.timerRunning = false; power.flashStatus("Таймер на паузе"); }
                    else if (power.timerMode === "at") power.startTimerAtTarget();
                    else { if (power.timerRemainingSec <= 0) power.timerRemainingSec = power.timerDurationSec; power.timerRunning = true; power.flashStatus("Таймер запущен"); }
                }
            }
        }
    }
}
