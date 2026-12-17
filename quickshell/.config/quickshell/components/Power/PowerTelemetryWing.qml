import QtQuick
import QtQuick.Layouts
import "../../theme"
import "../../services"

ColumnLayout {
    id: telWing
    required property var power
    spacing: 12

    readonly property bool onBattery: SystemState.hasBattery && SystemState.batteryStatus.toLowerCase() === "discharging"

    // 1. КОМПАКТНАЯ КАРТОЧКА БАТАРЕИ И ПИТАНИЯ
    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 126
        radius: power.r(20)
        color: power.cCard
        border.width: 1
        border.color: power.cBorder

        RowLayout {
            anchors.fill: parent
            anchors.margins: 14
            spacing: 14

            Item {
                Layout.preferredWidth: 88
                Layout.preferredHeight: 88

                Canvas {
                    id: batRing
                    anchors.fill: parent
                    antialiasing: true
                    property int pct: SystemState.hasBattery ? SystemState.batteryPercent : 100
                    property color fgCol: telWing.onBattery ? (pct <= 20 ? power.cDanger : power.cWarning) : power.cSuccess
                    property color trkCol: Qt.alpha(power.cText, 0.12)
                    onPctChanged: requestPaint()
                    onFgColChanged: requestPaint()
                    onTrkColChanged: requestPaint()
                    Component.onCompleted: requestPaint()
                    onPaint: {
                        let ctx = getContext("2d");
                        ctx.clearRect(0, 0, width, height);
                        let cx = width / 2, cy = height / 2, r = 36;
                        ctx.lineWidth = 8;
                        ctx.lineCap = "round";
                        ctx.strokeStyle = trkCol;
                        ctx.beginPath(); ctx.arc(cx, cy, r, 0, Math.PI * 2); ctx.stroke();

                        ctx.strokeStyle = fgCol;
                        ctx.beginPath();
                        ctx.arc(cx, cy, r, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * Math.max(0.02, pct / 100.0));
                        ctx.stroke();
                    }
                }

                Column {
                    anchors.centerIn: parent
                    spacing: 0
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: SystemState.hasBattery ? (SystemState.batteryPercent + "%") : "AC"
                        font.family: power.fontMono
                        font.pixelSize: 16
                        font.bold: true
                        color: power.cText
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: telWing.onBattery ? "БАТ" : "СЕТЬ"
                        font.family: power.fontUi
                        font.pixelSize: 9
                        font.bold: true
                        color: power.cTextDim
                    }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 3
                Text {
                    text: "Питание"
                    font.family: power.fontUi
                    font.pixelSize: 11
                    color: power.cTextDim
                }
                Text {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    text: SystemState.hasBattery ? (telWing.onBattery ? "От батареи" : "Заряжается") : "От сети"
                    font.family: power.fontUi
                    font.pixelSize: power.fs(15)
                    font.bold: true
                    color: telWing.onBattery ? power.cWarning : power.cSuccess
                }
                Text {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    text: power.kernelLabel
                    font.family: power.fontMono
                    font.pixelSize: 10
                    color: power.cTextDim
                }
                Text {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    text: power.uptimeLabel
                    font.family: power.fontMono
                    font.pixelSize: 10
                    color: power.cAccent
                }
            }
        }
    }

    // 2. КОМПАКТНЫЕ БЫСТРЫЕ ПЕРЕКЛЮЧАТЕЛИ (СТРОКИ ВМЕСТО ГИГАНТСКИХ КОРОБОК!)
    Rectangle {
        Layout.fillWidth: true
        implicitHeight: quickCol.implicitHeight + 28
        radius: power.r(20)
        color: power.cCard
        border.width: 1
        border.color: power.cBorder

        ColumnLayout {
            id: quickCol
            anchors.fill: parent
            anchors.margins: 14
            spacing: 10

            Text {
                text: "Быстрые режимы"
                font.family: power.fontUi
                font.pixelSize: power.fs(13)
                font.bold: true
                color: power.cText
            }

            // Профиль питания
            Rectangle {
                Layout.fillWidth: true
                height: 46
                radius: power.r(12)
                color: profMa.containsMouse ? Qt.alpha(power.cText, 0.05) : power.cElevated
                border.width: 1
                border.color: SystemState.powerProfile === "performance" ? power.cAccent : (profMa.containsMouse ? power.cBorderActive : power.cBorder)
                scale: profMa.pressed ? 0.96 : ((power.hoverFx && profMa.containsMouse) ? 1.015 : 1.0)
                Behavior on scale { NumberAnimation { duration: power.dur(160); easing.type: power.easeEmph; easing.overshoot: power.overshoot } }
                Behavior on color { ColorAnimation { duration: power.dur(140) } }
                Behavior on border.color { ColorAnimation { duration: power.dur(140) } }

                RowLayout {
                    anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12
                    ColumnLayout {
                        Layout.fillWidth: true; spacing: 0
                        Text { text: "Профиль ЦП"; font.family: power.fontUi; font.pixelSize: power.fs(12); font.bold: true; color: power.cText }
                        Text { text: "Нажми, чтобы переключить"; font.family: power.fontUi; font.pixelSize: 10; color: power.cTextDim }
                    }
                    Rectangle {
                        height: 24; width: profT.implicitWidth + 14; radius: power.r(8)
                        color: Qt.alpha(SystemState.powerProfile === "performance" ? power.cAccent : (SystemState.powerProfile === "power-saver" ? power.cSuccess : power.cText), 0.14)
                        Behavior on color { ColorAnimation { duration: power.dur(150) } }
                        Text {
                            id: profT
                            anchors.centerIn: parent
                            text: SystemState.powerProfile === "power-saver" ? "Эко" : (SystemState.powerProfile === "performance" ? "Турбо" : "Баланс")
                            font.family: power.fontUi; font.pixelSize: 11; font.bold: true
                            color: SystemState.powerProfile === "performance" ? power.cAccent : (SystemState.powerProfile === "power-saver" ? power.cSuccess : power.cText)
                        }
                    }
                }
                MouseArea { id: profMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: power.cyclePowerProfile() }
            }

            // Ночной Eco-режим Hyprland
            Rectangle {
                Layout.fillWidth: true
                height: 46
                radius: power.r(12)
                color: power.hyprEcoMode ? Qt.alpha(power.cSuccess, 0.12) : power.cElevated
                border.width: 1
                border.color: power.hyprEcoMode ? power.cSuccess : power.cBorder

                RowLayout {
                    anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12
                    ColumnLayout {
                        Layout.fillWidth: true; spacing: 0
                        Text { text: "Hypr Eco"; font.family: power.fontUi; font.pixelSize: power.fs(12); font.bold: true; color: power.cText }
                        Text { text: "Убрать блюр и тени"; font.family: power.fontUi; font.pixelSize: 10; color: power.cTextDim }
                    }
                    PowerToggle {
                        power: telWing.power
                        checked: power.hyprEcoMode
                        onToggled: () => power.toggleHyprEcoMode()
                    }
                }
            }

            // Защита от случайного нажатия
            Rectangle {
                Layout.fillWidth: true
                height: 46
                radius: power.r(12)
                color: power.cElevated
                border.width: 1
                border.color: power.cBorder

                RowLayout {
                    anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12
                    ColumnLayout {
                        Layout.fillWidth: true; spacing: 0
                        Text { text: "Защита нажатия"; font.family: power.fontUi; font.pixelSize: power.fs(12); font.bold: true; color: power.cText }
                        Text { text: power.requireConfirm ? "Повторный клик за " + power.confirmSec + "с" : "Выполнять сразу"; font.family: power.fontUi; font.pixelSize: 10; color: power.cTextDim }
                    }
                    PowerToggle {
                        power: telWing.power
                        checked: power.requireConfirm
                        onToggled: (v) => {
                            power.requireConfirm = v;
                            power.confirmSec = v ? 4 : 0;
                            power.cancelConfirmation();
                            power.savePowerCfg();
                        }
                    }
                }
            }
        }
    }

    // 3. СВОДКА АКТИВНЫХ ПРАВИЛ (ЗАПОЛНЯЕТ НИЗ ПРАВОЙ КОЛОНКИ АККУРАТНО)
    Rectangle {
        Layout.fillWidth: true
        Layout.fillHeight: true
        radius: power.r(20)
        color: power.cCard
        border.width: 1
        border.color: power.cBorder

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 14
            spacing: 8

            Text {
                text: "Активные правила"
                font.family: power.fontUi
                font.pixelSize: power.fs(13)
                font.bold: true
                color: power.cText
            }

            RowLayout {
                Layout.fillWidth: true
                Text { text: "Гасить экран"; font.family: power.fontUi; font.pixelSize: power.fs(11); color: power.cTextDim }
                Item { Layout.fillWidth: true }
                Text { text: power.idleActive ? power.fmtDur(power.effScreenOff) : "На паузе"; font.family: power.fontMono; font.pixelSize: 11; font.bold: true; color: power.cText }
            }
            RowLayout {
                Layout.fillWidth: true
                Text { text: "Блокировка"; font.family: power.fontUi; font.pixelSize: power.fs(11); color: power.cTextDim }
                Item { Layout.fillWidth: true }
                Text { text: power.idleActive ? power.fmtDur(power.lockSec) : "На паузе"; font.family: power.fontMono; font.pixelSize: 11; font.bold: true; color: power.cText }
            }
            RowLayout {
                Layout.fillWidth: true
                Text { text: "Автосон"; font.family: power.fontUi; font.pixelSize: power.fs(11); color: power.cTextDim }
                Item { Layout.fillWidth: true }
                Text { text: power.idleActive ? power.fmtDur(power.suspendSec) : "На паузе"; font.family: power.fontMono; font.pixelSize: 11; font.bold: true; color: power.cText }
            }

            Rectangle { Layout.fillWidth: true; height: 1; color: power.cBorder }

            RowLayout {
                Layout.fillWidth: true
                Text { text: "Триггер"; font.family: power.fontUi; font.pixelSize: power.fs(11); color: power.cTextDim }
                Item { Layout.fillWidth: true }
                Text {
                    text: power.watcherArmed
                          ? (power.watcherMode === "torrent" ? "Торрент" : (power.watcherMode === "wifi_stop" ? "Wi-Fi " + power.wifiStopMinutes + "м" : (power.watcherMode === "process" ? power.watchedProcessName : "Бат " + power.batteryThresholdPct + "%")))
                          : "Выкл"
                    font.family: power.fontUi; font.pixelSize: 11; font.bold: true
                    color: power.watcherArmed ? power.cAccent : power.cTextDim
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Text { text: "Таймер"; font.family: power.fontUi; font.pixelSize: power.fs(11); color: power.cTextDim }
                Item { Layout.fillWidth: true }
                Text {
                    text: power.timerRunning ? power.formatDuration(power.timerRemainingSec) : "Выкл"
                    font.family: power.fontMono; font.pixelSize: 11; font.bold: true
                    color: power.timerRunning ? power.cAccent : power.cTextDim
                }
            }

            Item { Layout.fillHeight: true }
        }
    }
}
