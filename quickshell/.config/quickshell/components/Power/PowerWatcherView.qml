import QtQuick
import QtQuick.Layouts
import "../../theme"
import "../../services"

ColumnLayout {
    id: watchView
    required property var power
    visible: power.centerTab === 0
    spacing: 10

    // 1. ЧТО СДЕЛАТЬ ПРИ СРАБАТЫВАНИИ (СКОЛЬЗЯЩИЙ ИНДИКАТОР КАК В ШАПКЕ)
    RowLayout {
        Layout.fillWidth: true
        spacing: 8
        Text {
            text: "Действие:"
            font.family: power.fontUi
            font.pixelSize: power.fs(12)
            font.bold: true
            color: power.cTextDim
        }

        Rectangle {
            id: actTrack
            Layout.fillWidth: true
            height: 36
            radius: power.r(12)
            color: power.cElevated
            border.width: 1
            border.color: power.cBorder

            // Скользящая цветная плашка выбранного действия
            Rectangle {
                id: actSlider
                readonly property int selIdx: {
                    for (let i = 0; i < power.automationActions.length; i++) {
                        if (power.automationActions[i].id === power.watcherTargetAction) return i;
                    }
                    return 0;
                }
                readonly property Item targetBtn: actRep.count > selIdx ? actRep.itemAt(selIdx) : null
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
                Behavior on color {
                    ColorAnimation { duration: power.dur(180) }
                }
            }

            RowLayout {
                anchors.fill: parent
                anchors.margins: 4
                spacing: 4
                Repeater {
                    id: actRep
                    model: power.automationActions
                    delegate: Item {
                        required property var modelData
                        readonly property bool sel: power.watcherTargetAction === modelData.id
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        scale: actBtnMa.pressed ? 0.95 : ((power.hoverFx && actBtnMa.containsMouse && !sel) ? 1.02 : 1.0)
                        Behavior on scale {
                            NumberAnimation {
                                duration: power.dur(160)
                                easing.type: power.easeEmph
                                easing.overshoot: power.overshoot
                            }
                        }

                        Text {
                            anchors.centerIn: parent
                            text: modelData.label
                            font.family: power.fontUi
                            font.pixelSize: power.fs(11)
                            font.bold: sel
                            color: sel ? "#ffffff" : (actBtnMa.containsMouse ? power.cText : power.cTextDim)
                            Behavior on color { ColorAnimation { duration: power.dur(150) } }
                        }

                        MouseArea {
                            id: actBtnMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: power.watcherTargetAction = modelData.id
                        }
                    }
                }
            }
        }
    }

    // 2. ЖИВОЙ МОНИТОР СЕТИ, WI-FI И ТОРРЕНТОВ
    Rectangle {
        Layout.fillWidth: true
        implicitHeight: monCol.implicitHeight + 20
        radius: power.r(14)
        color: power.watcherArmed ? Qt.alpha(power.cAccent, 0.10) : power.cElevated
        border.width: 1
        border.color: power.watcherArmed ? power.cAccent : power.cBorder

        ColumnLayout {
            id: monCol
            anchors.fill: parent
            anchors.margins: 10
            spacing: 6

            RowLayout {
                Layout.fillWidth: true
                spacing: 10
                Text {
                    text: "↓ " + power.formatSpeed(power.currentRxKBs) + "   ↑ " + power.formatSpeed(power.currentTxKBs)
                    font.family: power.fontMono
                    font.pixelSize: 11
                    font.bold: true
                    color: power.cInfo
                }
                Rectangle {
                    height: 20; width: wfT.implicitWidth + 12; radius: power.r(6)
                    color: Qt.alpha(power.wifiConnected ? power.cSuccess : power.cDanger, 0.14)
                    Text {
                        id: wfT
                        anchors.centerIn: parent
                        text: power.wifiConnected ? ("Wi-Fi: " + (power.wifiSsid || "OK")) : "Wi-Fi: Отключён"
                        font.family: power.fontUi; font.pixelSize: 10; font.bold: true
                        color: power.wifiConnected ? power.cSuccess : power.cDanger
                    }
                }
                Item { Layout.fillWidth: true }
                Text {
                    text: power.torrentClientBusy ? "Загрузка активна" : "Загрузок нет"
                    font.family: power.fontUi
                    font.pixelSize: 11
                    font.bold: true
                    color: power.torrentClientBusy ? power.cWarning : power.cSuccess
                }
            }

            Text {
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: power.watcherArmed
                      ? power.watcherStatusText
                      : ("Процессы: " + power.activeDownloadsList)
                font.family: power.fontUi
                font.pixelSize: power.fs(11)
                font.bold: power.watcherArmed
                color: power.watcherArmed ? power.cAccent : power.cTextDim
            }

            // Прогресс-бар ожидания, когда триггер уже запущен
            Rectangle {
                visible: power.watcherArmed && power.watcherProgress > 0
                Layout.fillWidth: true
                height: 4
                radius: 2
                color: Qt.alpha(power.cText, 0.12)
                Rectangle {
                    width: parent.width * power.watcherProgress
                    height: parent.height
                    radius: 2
                    color: power.cAccent
                    Behavior on width { NumberAnimation { duration: 300 } }
                }
            }
        }
    }

    // 3. ЧЕТЫРЕ ПОНЯТНЫХ УМНЫХ СЦЕНАРИЯ (СЕТКА 2×2 — КОМПАКТНО И ЧИСТО!)
    GridLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        columns: 2
        rowSpacing: 10
        columnSpacing: 10

        // СЦЕНАРИЙ 1: ТОРРЕНТ / ЗАГРУЗКА ЗАВЕРШЕНА
        Rectangle {
            id: cardTor
            readonly property bool sel: power.watcherMode === "torrent"
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: power.r(15)
            color: sel ? Qt.alpha(power.cAccent, 0.11) : power.cElevated
            border.width: sel ? 1.5 : 1
            border.color: sel ? power.cAccent : power.cBorder
            scale: torMa.pressed ? 0.97 : ((power.hoverFx && torMa.containsMouse && !sel) ? 1.015 : 1.0)
            Behavior on scale { NumberAnimation { duration: power.dur(170); easing.type: power.easeEmph; easing.overshoot: power.overshoot } }
            Behavior on border.color { ColorAnimation { duration: power.dur(150) } }
            Behavior on color { ColorAnimation { duration: power.dur(150) } }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 12
                spacing: 6

                RowLayout {
                    Layout.fillWidth: true
                    Text { text: "󰇚"; font.family: power.fontMono; font.pixelSize: 16; color: cardTor.sel ? power.cAccent : power.cTextDim }
                    Text { text: "Торрент завершён"; font.family: power.fontUi; font.pixelSize: power.fs(13); font.bold: true; color: power.cText; Layout.fillWidth: true; elide: Text.ElideRight }
                }

                Text {
                    Layout.fillWidth: true
                    wrapMode: Text.WordWrap
                    text: "Ждёт окончания скачивания qBittorrent, Transmission, Steam или Aria2, затем выключает ПК"
                    font.family: power.fontUi
                    font.pixelSize: power.fs(10)
                    color: power.cTextDim
                }

                Item { Layout.fillHeight: true }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    Text { text: "Пауза:"; font.family: power.fontUi; font.pixelSize: 10; color: power.cTextDim }
                    PowerSegmentedTrack {
                        power: watchView.power
                        trackHeight: 28
                        active: cardTor.sel
                        currentValue: power.torrentHoldSec
                        items: [
                            { value: 30,  label: "30с" },
                            { value: 60,  label: "1м" },
                            { value: 180, label: "3м" }
                        ]
                        onSelected: (v) => {
                            power.watcherMode = "torrent";
                            power.torrentHoldSec = v;
                            power.savePowerCfg();
                        }
                    }
                }
            }
            MouseArea { id: torMa; anchors.fill: parent; z: -1; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: power.watcherMode = "torrent" }
        }

        // СЦЕНАРИЙ 2: WI-FI / СЕТЬ ПОЛНОСТЬЮ ОСТАНОВИЛАСЬ (ИМЕННО НОЛЬ ТРАФИКА!)
        Rectangle {
            id: cardWifi
            readonly property bool sel: power.watcherMode === "wifi_stop"
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: power.r(15)
            color: sel ? Qt.alpha(power.cInfo, 0.11) : power.cElevated
            border.width: sel ? 1.5 : 1
            border.color: sel ? power.cInfo : power.cBorder
            scale: wifiMa.pressed ? 0.97 : ((power.hoverFx && wifiMa.containsMouse && !sel) ? 1.015 : 1.0)
            Behavior on scale { NumberAnimation { duration: power.dur(170); easing.type: power.easeEmph; easing.overshoot: power.overshoot } }
            Behavior on border.color { ColorAnimation { duration: power.dur(150) } }
            Behavior on color { ColorAnimation { duration: power.dur(150) } }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 12
                spacing: 6

                RowLayout {
                    Layout.fillWidth: true
                    Text { text: "󰤮"; font.family: power.fontMono; font.pixelSize: 16; color: cardWifi.sel ? power.cInfo : power.cTextDim }
                    Text { text: "Wi-Fi остановился"; font.family: power.fontUi; font.pixelSize: power.fs(13); font.bold: true; color: power.cText; Layout.fillWidth: true; elide: Text.ElideRight }
                }

                Text {
                    Layout.fillWidth: true
                    wrapMode: Text.WordWrap
                    text: "Срабатывает, только если трафик полностью встал (0 КБ/с) или Wi-Fi пропал на всё выбранное время"
                    font.family: power.fontUi
                    font.pixelSize: power.fs(10)
                    color: power.cTextDim
                }

                Item { Layout.fillHeight: true }

                PowerSegmentedTrack {
                    power: watchView.power
                    trackHeight: 28
                    active: cardWifi.sel
                    pillColor: power.cInfo
                    pillTextColor: "#ffffff"
                    currentValue: power.wifiStopMinutes
                    items: [
                        { value: 5,  label: "5м" },
                        { value: 10, label: "10м" },
                        { value: 15, label: "15м" },
                        { value: 30, label: "30м" }
                    ]
                    onSelected: (v) => {
                        power.watcherMode = "wifi_stop";
                        power.wifiStopMinutes = v;
                        power.savePowerCfg();
                    }
                }
            }
            MouseArea { id: wifiMa; anchors.fill: parent; z: -1; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: power.watcherMode = "wifi_stop" }
        }

        // СЦЕНАРИЙ 3: ЗАВЕРШЕНИЕ ПРОЦЕССА (ОБНОВЛЕНИЕ / РЕНДЕР)
        Rectangle {
            id: cardProc
            readonly property bool sel: power.watcherMode === "process"
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: power.r(15)
            color: sel ? Qt.alpha(power.cWarning, 0.11) : power.cElevated
            border.width: sel ? 1.5 : 1
            border.color: sel ? power.cWarning : power.cBorder
            scale: procMa.pressed ? 0.97 : ((power.hoverFx && procMa.containsMouse && !sel) ? 1.015 : 1.0)
            Behavior on scale { NumberAnimation { duration: power.dur(170); easing.type: power.easeEmph; easing.overshoot: power.overshoot } }
            Behavior on border.color { ColorAnimation { duration: power.dur(150) } }
            Behavior on color { ColorAnimation { duration: power.dur(150) } }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 12
                spacing: 6

                RowLayout {
                    Layout.fillWidth: true
                    Text { text: "󰆍"; font.family: power.fontMono; font.pixelSize: 16; color: cardProc.sel ? power.cWarning : power.cTextDim }
                    Text { text: "Процесс завершён"; font.family: power.fontUi; font.pixelSize: power.fs(13); font.bold: true; color: power.cText; Layout.fillWidth: true; elide: Text.ElideRight }
                }

                Text {
                    Layout.fillWidth: true
                    wrapMode: Text.WordWrap
                    text: "Отслеживает обновления системы, рендер видео или копирование и выключает ПК после выхода"
                    font.family: power.fontUi
                    font.pixelSize: power.fs(10)
                    color: power.cTextDim
                }

                Item { Layout.fillHeight: true }

                PowerSegmentedTrack {
                    power: watchView.power
                    trackHeight: 28
                    active: cardProc.sel
                    pillColor: power.cWarning
                    pillTextColor: "#111216"
                    fontFamily: power.fontMono
                    fontSize: 9
                    currentValue: power.watchedProcessName
                    items: [
                        { value: "pacman", label: "pacman" },
                        { value: "yay",    label: "yay" },
                        { value: "ffmpeg", label: "ffmpeg" },
                        { value: "steam",  label: "steam" },
                        { value: "rsync",  label: "rsync" }
                    ]
                    onSelected: (v) => {
                        power.watcherMode = "process";
                        power.watchedProcessName = v;
                    }
                }
            }
            MouseArea { id: procMa; anchors.fill: parent; z: -1; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: power.watcherMode = "process" }
        }

        // СЦЕНАРИЙ 4: ЗАЩИТА ПО НИЗКОМУ ЗАРЯДУ БАТАРЕИ
        Rectangle {
            id: cardBat
            readonly property bool sel: power.watcherMode === "battery"
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: power.r(15)
            color: sel ? Qt.alpha(power.cSuccess, 0.11) : power.cElevated
            border.width: sel ? 1.5 : 1
            border.color: sel ? power.cSuccess : power.cBorder
            scale: batMa.pressed ? 0.97 : ((power.hoverFx && batMa.containsMouse && !sel) ? 1.015 : 1.0)
            Behavior on scale { NumberAnimation { duration: power.dur(170); easing.type: power.easeEmph; easing.overshoot: power.overshoot } }
            Behavior on border.color { ColorAnimation { duration: power.dur(150) } }
            Behavior on color { ColorAnimation { duration: power.dur(150) } }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 12
                spacing: 6

                RowLayout {
                    Layout.fillWidth: true
                    Text { text: "󰁺"; font.family: power.fontMono; font.pixelSize: 16; color: cardBat.sel ? power.cSuccess : power.cTextDim }
                    Text { text: "Низкий заряд"; font.family: power.fontUi; font.pixelSize: power.fs(13); font.bold: true; color: power.cText; Layout.fillWidth: true; elide: Text.ElideRight }
                }

                Text {
                    Layout.fillWidth: true
                    wrapMode: Text.WordWrap
                    text: "Безопасно усыпит или выключит ноутбук при падении заряда батареи ниже порога"
                    font.family: power.fontUi
                    font.pixelSize: power.fs(10)
                    color: power.cTextDim
                }

                Item { Layout.fillHeight: true }

                PowerSegmentedTrack {
                    power: watchView.power
                    trackHeight: 28
                    active: cardBat.sel
                    pillColor: power.cSuccess
                    pillTextColor: "#ffffff"
                    fontFamily: power.fontMono
                    currentValue: power.batteryThresholdPct
                    items: [
                        { value: 10, label: "10%" },
                        { value: 15, label: "15%" },
                        { value: 20, label: "20%" },
                        { value: 30, label: "30%" }
                    ]
                    onSelected: (v) => {
                        power.watcherMode = "battery";
                        power.batteryThresholdPct = v;
                    }
                }
            }
            MouseArea { id: batMa; anchors.fill: parent; z: -1; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: power.watcherMode = "battery" }
        }
    }

    // 4. ГЛАВНАЯ КНОПКА ЗАПУСКА / ОСТАНОВКИ НАБЛЮДЕНИЯ
    Rectangle {
        Layout.fillWidth: true
        height: 42
        radius: power.r(12)
        color: power.watcherArmed ? power.cDanger : power.cAccent
        scale: armMa.pressed ? 0.97 : ((power.hoverFx && armMa.containsMouse) ? 1.015 : 1.0)
        Behavior on scale { NumberAnimation { duration: power.dur(160); easing.type: power.easeEmph; easing.overshoot: power.overshoot } }
        Behavior on color { ColorAnimation { duration: power.dur(160) } }

        Text {
            anchors.centerIn: parent
            text: power.watcherArmed
                  ? "Остановить наблюдение"
                  : ("Запустить триггер → " + power.actionLabel(power.watcherTargetAction))
            font.family: power.fontUi
            font.pixelSize: power.fs(12)
            font.bold: true
            color: power.watcherArmed ? "#ffffff" : power.onAccent
        }

        MouseArea {
            id: armMa
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                power.watcherArmed = !power.watcherArmed;
                power.idleHoldElapsedSec = 0;
                power.zeroTrafficElapsedSec = 0;
                power.torrentWasBusy = false;
                power.flashStatus(power.watcherArmed ? "Умный триггер запущен" : "Триггер отключён");
            }
        }
    }
}
