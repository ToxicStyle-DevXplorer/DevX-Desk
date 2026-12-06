import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../../theme"
import "../../services"

PanelWindow {
    id: ccWindow

    visible: SystemState.controlCenterOpen || ccCard.opacity > 0.01
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: SystemState.controlCenterOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    WlrLayershell.exclusionMode: ExclusionMode.Ignore

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "transparent"

    property string activePopover: "" // "", "wifi", "bt"
    property string rightTab: "media" // "media", "notifs"
    property int clockStyleIndex: 0   // 0: MODERN, 1: DIGITAL, 2: PIXEL, 3: DEFAULT
    readonly property var clockStyles: ["MODERN", "DIGITAL", "PIXEL", "DEFAULT"]

    Connections {
        target: SystemState
        function onControlCenterOpenChanged() {
            if (SystemState.controlCenterOpen && SystemState.ccTargetTab !== "") {
                ccWindow.rightTab = SystemState.ccTargetTab;
            }
        }
        function onCcTargetTabChanged() {
            if (SystemState.ccTargetTab !== "") {
                ccWindow.rightTab = SystemState.ccTargetTab;
            }
        }
    }

    property string pendingWifiSsid: ""
    property date now: new Date()
    property int viewYear: now.getFullYear()
    property int viewMonth: now.getMonth()
    property var calDays: []

    readonly property var monthNames: [
        "January", "February", "March", "April", "May", "June",
        "July", "August", "September", "October", "November", "December"
    ]
    readonly property var dayNames: [
        "Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"
    ]

    function rebuildCalendar() {
        let first = new Date(viewYear, viewMonth, 1);
        let startOffset = (first.getDay() + 6) % 7;
        let daysInMonth = new Date(viewYear, viewMonth + 1, 0).getDate();
        let prevMonthDays = new Date(viewYear, viewMonth, 0).getDate();
        let today = new Date();
        let arr = [];

        for (let i = startOffset - 1; i >= 0; i--) {
            arr.push({ "day": prevMonthDays - i, "current": false, "today": false });
        }
        for (let d = 1; d <= daysInMonth; d++) {
            let isToday = (d === today.getDate() && viewMonth === today.getMonth() && viewYear === today.getFullYear());
            arr.push({ "day": d, "current": true, "today": isToday });
        }
        while (arr.length < 35) {
            arr.push({ "day": arr.length - (startOffset + daysInMonth) + 1, "current": false, "today": false });
        }
        calDays = arr.slice(0, 35);
    }

    function prevMonth() {
        if (viewMonth === 0) { viewMonth = 11; viewYear--; }
        else viewMonth--;
        rebuildCalendar();
    }

    function nextMonth() {
        if (viewMonth === 11) { viewMonth = 0; viewYear++; }
        else viewMonth++;
        rebuildCalendar();
    }

    function dayOfYear(d) {
        let start = new Date(d.getFullYear(), 0, 0);
        return Math.floor((d - start) / 86400000);
    }

    function weekNumber(d) {
        let onejan = new Date(d.getFullYear(), 0, 1);
        return Math.ceil((((d - onejan) / 86400000) + onejan.getDay() + 1) / 7);
    }

    Timer {
        interval: 1000
        running: SystemState.controlCenterOpen
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            ccWindow.now = new Date();
            SystemState.tickPlayerPosition();
        }
    }

    Connections {
        target: SystemState
        function onControlCenterOpenChanged() {
            ccWindow.activePopover = "";
            ccWindow.pendingWifiSsid = "";
            if (SystemState.controlCenterOpen) {
                ccWindow.now = new Date();
                ccWindow.viewYear = ccWindow.now.getFullYear();
                ccWindow.viewMonth = ccWindow.now.getMonth();
                ccWindow.rebuildCalendar();
                ccKeyScope.forceActiveFocus();
            }
        }
    }

    Component.onCompleted: rebuildCalendar()

    MouseArea {
        anchors.fill: parent
        enabled: SystemState.controlCenterOpen
        onClicked: {
            if (ccWindow.activePopover !== "") {
                ccWindow.activePopover = "";
                ccWindow.pendingWifiSsid = "";
            } else {
                SystemState.controlCenterOpen = false;
            }
        }
    }

    FocusScope {
        id: ccKeyScope
        anchors.fill: parent
        focus: true

        Keys.onEscapePressed: {
            if (ccWindow.activePopover !== "") {
                ccWindow.activePopover = "";
                ccWindow.pendingWifiSsid = "";
            } else {
                SystemState.controlCenterOpen = false;
            }
        }

        Rectangle {
            id: ccCard
            x: SystemState.controlCenterOpen ? 55 : 18
            opacity: SystemState.controlCenterOpen ? 1.0 : 0.0
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 15
            width: 492
            height: mainCol.implicitHeight + 28
            radius: Theme.radiusOuter
            color: Theme.bgBase
            border.width: 1
            border.color: Theme.borderActive
            clip: true
            antialiasing: true

            Behavior on x {
                NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
            }
            Behavior on opacity {
                NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
            }

            MouseArea {
                anchors.fill: parent
                onClicked: {
                    ccWindow.activePopover = "";
                    ccWindow.pendingWifiSsid = "";
                }
            }

            ColumnLayout {
                id: mainCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 14
                spacing: 10

                // =============================================================
                // 1. ВЕРХНИЙ РЯД: ТОЛЬКО WI-FI И BLUETOOTH (БЕЗ НАГРОМОЖДЕНИЯ)
                // =============================================================
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    // Wi-Fi пилюля с мягким неоновым ореолом при включении
                    Rectangle {
                        Layout.preferredHeight: 28
                        Layout.preferredWidth: Math.min(148, wifiRow.implicitWidth + 18)
                        radius: 9
                        color: SystemState.wifiEnabled ? Theme.accentPrimary : Theme.bgCard
                        border.width: 1
                        border.color: ccWindow.activePopover === "wifi" ? Theme.textPrimary
                                    : (SystemState.wifiEnabled ? Theme.accentPrimary : Theme.borderDefault)

                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: -3
                            radius: 12
                            color: "transparent"
                            border.width: 2
                            border.color: Theme.accentPrimary
                            opacity: SystemState.wifiEnabled ? 0.28 : 0.0
                        }

                        Row {
                            id: wifiRow
                            anchors.centerIn: parent
                            spacing: 5

                            Text {
                                width: Math.min(104, implicitWidth)
                                elide: Text.ElideRight
                                text: SystemState.wifiEnabled ? ("󰤨 " + (SystemState.wifiSsid || "ON")) : "󰤭 OFF"
                                font.family: Theme.fontMono
                                font.pixelSize: 9
                                font.bold: true
                                color: SystemState.wifiEnabled ? Theme.bgBase : Theme.textSecondary
                            }

                            Text {
                                text: ccWindow.activePopover === "wifi" ? "▴" : "▾"
                                font.family: Theme.fontMono
                                font.pixelSize: 9
                                font.bold: true
                                color: SystemState.wifiEnabled ? Theme.bgBase : Theme.textSecondary
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            onClicked: (mouse) => {
                                ccWindow.pendingWifiSsid = "";
                                if (mouse.button === Qt.RightButton || mouse.x > width - 24) {
                                    ccWindow.activePopover = (ccWindow.activePopover === "wifi") ? "" : "wifi";
                                    if (ccWindow.activePopover === "wifi") SystemState.refreshControlCenter();
                                } else {
                                    ccWindow.activePopover = "";
                                    SystemState.toggleWifi();
                                }
                            }
                        }
                    }

                    // Bluetooth пилюля
                    Rectangle {
                        Layout.preferredHeight: 28
                        Layout.preferredWidth: btRow.implicitWidth + 18
                        radius: 9
                        color: SystemState.btEnabled ? Theme.accentPrimary : Theme.bgCard
                        border.width: 1
                        border.color: ccWindow.activePopover === "bt" ? Theme.textPrimary
                                    : (SystemState.btEnabled ? Theme.accentPrimary : Theme.borderDefault)

                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: -3
                            radius: 12
                            color: "transparent"
                            border.width: 2
                            border.color: Theme.accentPrimary
                            opacity: SystemState.btEnabled ? 0.28 : 0.0
                        }

                        Row {
                            id: btRow
                            anchors.centerIn: parent
                            spacing: 5

                            Text {
                                text: SystemState.btEnabled ? "󰂯 BT" : "󰂲 BT"
                                font.family: Theme.fontMono
                                font.pixelSize: 9
                                font.bold: true
                                color: SystemState.btEnabled ? Theme.bgBase : Theme.textSecondary
                            }

                            Text {
                                text: ccWindow.activePopover === "bt" ? "▴" : "▾"
                                font.family: Theme.fontMono
                                font.pixelSize: 9
                                font.bold: true
                                color: SystemState.btEnabled ? Theme.bgBase : Theme.textSecondary
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            onClicked: (mouse) => {
                                ccWindow.pendingWifiSsid = "";
                                if (mouse.button === Qt.RightButton || mouse.x > width - 24) {
                                    ccWindow.activePopover = (ccWindow.activePopover === "bt") ? "" : "bt";
                                    if (ccWindow.activePopover === "bt") SystemState.refreshControlCenter();
                                } else {
                                    ccWindow.activePopover = "";
                                    SystemState.toggleBluetooth();
                                }
                            }
                        }
                    }

                    Item { Layout.fillWidth: true }
                }

                // =============================================================
                // 2. СРЕДНИЙ BENTO-БЛОК (2 РОВНЫЕ КОЛОНКИ ПО 227px)
                // =============================================================
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    // ЛЕВАЯ КОЛОНКА: ЧАСЫ/ДАТА + ЖИВАЯ ПОГОДА + КАЛЕНДАРЬ
                    ColumnLayout {
                        Layout.preferredWidth: 227
                        Layout.maximumWidth: 227
                        spacing: 10

                        // -----------------------------------------------------
                        // КАРТОЧКА ЧАСОВ (4 СТИЛЯ + НЕОНОВЫЕ СЕКУНДЫ + СТРЕЛКИ)
                        // -----------------------------------------------------
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 88
                            radius: Theme.radiusInner
                            color: Theme.bgCard
                            border.width: 1
                            border.color: Theme.borderDefault
                            clip: true

                            // Переключатель стилей часов в правом верхнем углу
                            Row {
                                anchors.top: parent.top
                                anchors.right: parent.right
                                anchors.topMargin: 8
                                anchors.rightMargin: 9
                                spacing: 4
                                z: 10

                                Rectangle {
                                    width: 16
                                    height: 16
                                    radius: 5
                                    color: Theme.bgElevated
                                    border.width: 1
                                    border.color: Theme.borderDefault
                                    Text {
                                        anchors.centerIn: parent
                                        text: "<"
                                        font.family: Theme.fontMono
                                        font.pixelSize: 9
                                        font.bold: true
                                        color: Theme.textSecondary
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: ccWindow.clockStyleIndex = (ccWindow.clockStyleIndex - 1 + ccWindow.clockStyles.length) % ccWindow.clockStyles.length
                                    }
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: ccWindow.clockStyles[ccWindow.clockStyleIndex]
                                    font.family: Theme.fontMono
                                    font.pixelSize: 7
                                    font.bold: true
                                    color: Theme.textSecondary
                                }

                                Rectangle {
                                    width: 16
                                    height: 16
                                    radius: 5
                                    color: Theme.bgElevated
                                    border.width: 1
                                    border.color: Theme.borderDefault
                                    Text {
                                        anchors.centerIn: parent
                                        text: ">"
                                        font.family: Theme.fontMono
                                        font.pixelSize: 9
                                        font.bold: true
                                        color: Theme.textSecondary
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: ccWindow.clockStyleIndex = (ccWindow.clockStyleIndex + 1) % ccWindow.clockStyles.length
                                    }
                                }
                            }

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 10
                                spacing: 3

                                // СТИЛЬ 0: MODERN (Современный крупный + неоновый бейдж секунд + прогресс минуты)
                                Item {
                                    visible: ccWindow.clockStyleIndex === 0
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 38

                                    Row {
                                        anchors.left: parent.left
                                        anchors.verticalCenter: parent.verticalCenter
                                        spacing: 4

                                        Text {
                                            text: Qt.formatTime(ccWindow.now, SystemState.cfgTime24h ? "HH" : "hh")
                                            font.family: Theme.fontDisplay
                                            font.pixelSize: 28
                                            font.bold: true
                                            color: Theme.textPrimary
                                        }

                                        Text {
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: ":"
                                            font.family: Theme.fontDisplay
                                            font.pixelSize: 24
                                            font.bold: true
                                            color: Theme.accentPrimary
                                            opacity: (ccWindow.now.getSeconds() % 2 === 0) ? 1.0 : 0.45
                                        }

                                        Text {
                                            text: Qt.formatTime(ccWindow.now, "mm")
                                            font.family: Theme.fontDisplay
                                            font.pixelSize: 28
                                            font.weight: Font.Medium
                                            color: Theme.textPrimary
                                        }

                                        // Неоновая капсула секунд
                                        Rectangle {
                                            anchors.top: parent.top
                                            anchors.topMargin: 4
                                            width: 22
                                            height: 15
                                            radius: 5
                                            color: Qt.rgba(Theme.accentPrimary.r, Theme.accentPrimary.g, Theme.accentPrimary.b, 0.16)
                                            border.width: 1
                                            border.color: Theme.accentPrimary

                                            Rectangle {
                                                anchors.fill: parent
                                                anchors.margins: -2
                                                radius: 7
                                                color: "transparent"
                                                border.width: 1.5
                                                border.color: Theme.accentPrimary
                                                opacity: 0.35
                                            }

                                            Text {
                                                anchors.centerIn: parent
                                                text: Qt.formatTime(ccWindow.now, "ss")
                                                font.family: Theme.fontMono
                                                font.pixelSize: 9
                                                font.bold: true
                                                color: Theme.accentPrimary
                                            }
                                        }
                                    }

                                    // Тонкая неоновая шкала прогресса текущей минуты
                                    Rectangle {
                                        anchors.left: parent.left
                                        anchors.bottom: parent.bottom
                                        width: 124
                                        height: 2
                                        radius: 1
                                        color: Theme.bgElevated

                                        Rectangle {
                                            width: parent.width * (ccWindow.now.getSeconds() / 59.0)
                                            height: parent.height
                                            radius: 1
                                            color: Theme.accentPrimary
                                        }
                                    }
                                }

                                // СТИЛЬ 1: DIGITAL (Электронное табло с фантомными сегментами 88:88)
                                Item {
                                    visible: ccWindow.clockStyleIndex === 1
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 38

                                    Rectangle {
                                        anchors.left: parent.left
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 138
                                        height: 32
                                        radius: 6
                                        color: Theme.bgBase
                                        border.width: 1
                                        border.color: Qt.rgba(Theme.accentPrimary.r, Theme.accentPrimary.g, Theme.accentPrimary.b, 0.45)

                                        Text {
                                            anchors.left: parent.left
                                            anchors.leftMargin: 8
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: "88:88"
                                            font.family: Theme.fontMono
                                            font.pixelSize: 22
                                            font.bold: true
                                            color: Theme.matrixOff
                                            opacity: 0.45
                                        }

                                        Text {
                                            anchors.left: parent.left
                                            anchors.leftMargin: 8
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: Qt.formatTime(ccWindow.now, SystemState.cfgTime24h ? "HH:mm" : "hh:mm")
                                            font.family: Theme.fontMono
                                            font.pixelSize: 22
                                            font.bold: true
                                            color: Theme.textPrimary
                                        }

                                        // Неоновые секунды справа внутри табло
                                        Text {
                                            anchors.right: parent.right
                                            anchors.rightMargin: 7
                                            anchors.bottom: parent.bottom
                                            anchors.bottomMargin: 5
                                            text: Qt.formatTime(ccWindow.now, "ss")
                                            font.family: Theme.fontMono
                                            font.pixelSize: 11
                                            font.bold: true
                                            color: Theme.accentPrimary
                                            style: Text.Outline
                                            styleColor: Qt.rgba(Theme.accentPrimary.r, Theme.accentPrimary.g, Theme.accentPrimary.b, 0.35)
                                        }
                                    }
                                }

                                // СТИЛЬ 2: PIXEL (Пиксельный ретро-блок с шаговыми точками секунд)
                                Item {
                                    visible: ccWindow.clockStyleIndex === 2
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 38

                                    Row {
                                        anchors.left: parent.left
                                        anchors.verticalCenter: parent.verticalCenter
                                        spacing: 5

                                        Rectangle {
                                            width: 44
                                            height: 30
                                            radius: 3
                                            color: Theme.bgElevated
                                            border.width: 1
                                            border.color: Theme.borderActive
                                            Text {
                                                anchors.centerIn: parent
                                                text: Qt.formatTime(ccWindow.now, SystemState.cfgTime24h ? "HH" : "hh")
                                                font.family: Theme.fontMono
                                                font.pixelSize: 21
                                                font.bold: true
                                                font.letterSpacing: 1.5
                                                color: Theme.textPrimary
                                            }
                                        }

                                        Column {
                                            anchors.verticalCenter: parent.verticalCenter
                                            spacing: 5
                                            Rectangle { width: 4; height: 4; color: Theme.accentPrimary }
                                            Rectangle { width: 4; height: 4; color: Theme.accentPrimary }
                                        }

                                        Rectangle {
                                            width: 44
                                            height: 30
                                            radius: 3
                                            color: Theme.bgElevated
                                            border.width: 1
                                            border.color: Theme.borderActive
                                            Text {
                                                anchors.centerIn: parent
                                                text: Qt.formatTime(ccWindow.now, "mm")
                                                font.family: Theme.fontMono
                                                font.pixelSize: 21
                                                font.bold: true
                                                font.letterSpacing: 1.5
                                                color: Theme.textPrimary
                                            }
                                        }

                                        // Неоновый пиксельный блок секунд
                                        Rectangle {
                                            width: 28
                                            height: 30
                                            radius: 3
                                            color: Qt.rgba(Theme.accentPrimary.r, Theme.accentPrimary.g, Theme.accentPrimary.b, 0.18)
                                            border.width: 1
                                            border.color: Theme.accentPrimary
                                            Text {
                                                anchors.centerIn: parent
                                                text: Qt.formatTime(ccWindow.now, "ss")
                                                font.family: Theme.fontMono
                                                font.pixelSize: 13
                                                font.bold: true
                                                color: Theme.accentPrimary
                                            }
                                        }
                                    }
                                }

                                // СТИЛЬ 3: DEFAULT (Классический как в исходнике + неоновые секунды)
                                Row {
                                    visible: ccWindow.clockStyleIndex === 3
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 38
                                    spacing: 4

                                    Text {
                                        text: Qt.formatTime(ccWindow.now, SystemState.cfgTime24h ? "HH:mm" : "hh:mm AP")
                                        font.family: Theme.fontMono
                                        font.pixelSize: SystemState.cfgTime24h ? 27 : 21
                                        font.bold: true
                                        color: Theme.textPrimary
                                    }

                                    Item {
                                        width: 22
                                        height: 20
                                        Rectangle {
                                            anchors.centerIn: parent
                                            width: 20
                                            height: 15
                                            radius: 4
                                            color: Theme.accentPrimary
                                            opacity: 0.2
                                        }
                                        Text {
                                            anchors.centerIn: parent
                                            text: Qt.formatTime(ccWindow.now, "ss")
                                            font.family: Theme.fontMono
                                            font.pixelSize: 12
                                            font.bold: true
                                            color: Theme.accentPrimary
                                        }
                                    }
                                }

                                Text {
                                    text: ccWindow.dayNames[ccWindow.now.getDay()] + ", " +
                                          ccWindow.now.getDate() + " " + ccWindow.monthNames[ccWindow.now.getMonth()]
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 11
                                    color: Theme.textSecondary
                                }

                                Row {
                                    spacing: 8
                                    Text {
                                        text: "󰃭 Week " + ccWindow.weekNumber(ccWindow.now)
                                        font.family: Theme.fontMono
                                        font.pixelSize: 9
                                        color: Theme.textSecondary
                                    }
                                    Text {
                                        text: "󰥔 Day " + ccWindow.dayOfYear(ccWindow.now) + "/365"
                                        font.family: Theme.fontMono
                                        font.pixelSize: 9
                                        color: Theme.textSecondary
                                    }
                                }
                            }
                        }

                        // -----------------------------------------------------
                        // КАРТОЧКА ПОГОДЫ С ЖИВОЙ АНИМАЦИЕЙ СОСТОЯНИЙ
                        // -----------------------------------------------------
                        Rectangle {
                            id: weatherCard
                            Layout.fillWidth: true
                            Layout.preferredHeight: 96
                            radius: Theme.radiusInner
                            color: Theme.bgCard
                            border.width: 1
                            border.color: Theme.borderDefault
                            clip: true

                            readonly property string cond: (SystemState.weatherCond || "").toUpperCase()
                            readonly property bool isRain: cond === "RAIN" || cond === "STORM" || SystemState.rainStatus === "RAINING NOW"
                            readonly property bool isCloudy: cond === "CLOUDY"
                            readonly property bool isFog: cond === "FOG"
                            readonly property bool isClear: cond === "CLEAR"
                            readonly property bool isSnow: cond === "SNOW"

                            // Фоновый слой погодных эффектов
                            Item {
                                anchors.fill: parent
                                z: 0

                                // 1. ЯСНО (CLEAR): вращающееся неоновое солнышко с ореолом
                                Item {
                                    visible: weatherCard.isClear
                                    anchors.right: parent.right
                                    anchors.top: parent.top
                                    anchors.rightMargin: 18
                                    anchors.topMargin: 16
                                    width: 34
                                    height: 34

                                    Rectangle {
                                        anchors.centerIn: parent
                                        width: 32
                                        height: 32
                                        radius: 16
                                        color: Theme.accentPrimary
                                        opacity: 0.14
                                        SequentialAnimation on scale {
                                            running: weatherCard.isClear && SystemState.controlCenterOpen
                                            loops: Animation.Infinite
                                            NumberAnimation { to: 1.25; duration: 1600; easing.type: Easing.InOutSine }
                                            NumberAnimation { to: 0.95; duration: 1600; easing.type: Easing.InOutSine }
                                        }
                                    }

                                    Text {
                                        anchors.centerIn: parent
                                        text: "󰖙"
                                        font.family: Theme.fontMono
                                        font.pixelSize: 22
                                        color: Theme.accentPrimary
                                        opacity: 0.55
                                        RotationAnimator on rotation {
                                            from: 0; to: 360; duration: 18000
                                            loops: Animation.Infinite
                                            running: weatherCard.isClear && SystemState.controlCenterOpen
                                        }
                                    }
                                }

                                // 2. ОБЛАЧНО (CLOUDY): плавно плывущие облака
                                Item {
                                    visible: weatherCard.isCloudy
                                    anchors.fill: parent

                                    Text {
                                        y: 12
                                        text: "󰖐"
                                        font.family: Theme.fontMono
                                        font.pixelSize: 26
                                        color: Theme.textSecondary
                                        opacity: 0.22
                                        SequentialAnimation on x {
                                            running: weatherCard.isCloudy && SystemState.controlCenterOpen
                                            loops: Animation.Infinite
                                            NumberAnimation { from: 110; to: 185; duration: 6500; easing.type: Easing.InOutSine }
                                            NumberAnimation { from: 185; to: 110; duration: 6500; easing.type: Easing.InOutSine }
                                        }
                                    }
                                    Text {
                                        y: 34
                                        text: "󰖐"
                                        font.family: Theme.fontMono
                                        font.pixelSize: 18
                                        color: Theme.accentPrimary
                                        opacity: 0.18
                                        SequentialAnimation on x {
                                            running: weatherCard.isCloudy && SystemState.controlCenterOpen
                                            loops: Animation.Infinite
                                            NumberAnimation { from: 175; to: 120; duration: 5200; easing.type: Easing.InOutSine }
                                            NumberAnimation { from: 120; to: 175; duration: 5200; easing.type: Easing.InOutSine }
                                        }
                                    }
                                }

                                // 3. ТУМАН (FOG): дрейфующие полосы тумана
                                Column {
                                    visible: weatherCard.isFog
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    anchors.rightMargin: 10
                                    spacing: 7
                                    opacity: 0.32

                                    Repeater {
                                        model: 4
                                        delegate: Rectangle {
                                            width: 68 - index * 8
                                            height: 3
                                            radius: 1.5
                                            color: Theme.textSecondary
                                            SequentialAnimation on x {
                                                running: weatherCard.isFog && SystemState.controlCenterOpen
                                                loops: Animation.Infinite
                                                NumberAnimation { to: (index % 2 === 0 ? 12 : -12); duration: 2400 + index * 300; easing.type: Easing.InOutSine }
                                                NumberAnimation { to: 0; duration: 2400 + index * 300; easing.type: Easing.InOutSine }
                                            }
                                        }
                                    }
                                }

                                // 4. ДОЖДЬ / ГРОЗА (RAIN / STORM): косые падающие капли
                                Item {
                                    visible: weatherCard.isRain
                                    anchors.fill: parent

                                    Repeater {
                                        model: 12
                                        delegate: Rectangle {
                                            readonly property real baseX: 18 + (index * 17) % 195
                                            x: baseX
                                            width: 1.6
                                            height: 9
                                            radius: 1
                                            rotation: 16
                                            color: Theme.accentPrimary
                                            opacity: 0.45

                                            SequentialAnimation on y {
                                                running: weatherCard.isRain && SystemState.controlCenterOpen
                                                loops: Animation.Infinite
                                                PauseAnimation { duration: (index * 130) % 700 }
                                                NumberAnimation { from: -12; to: 104; duration: 680 + (index % 4) * 90 }
                                            }
                                        }
                                    }
                                }

                                // 5. СНЕГ (SNOW): плавно падающие снежинки
                                Item {
                                    visible: weatherCard.isSnow
                                    anchors.fill: parent

                                    Repeater {
                                        model: 10
                                        delegate: Rectangle {
                                            x: 20 + (index * 19) % 190
                                            width: 3
                                            height: 3
                                            radius: 1.5
                                            color: Theme.textPrimary
                                            opacity: 0.45

                                            SequentialAnimation on y {
                                                running: weatherCard.isSnow && SystemState.controlCenterOpen
                                                loops: Animation.Infinite
                                                PauseAnimation { duration: (index * 210) % 1200 }
                                                NumberAnimation { from: -8; to: 100; duration: 2200 + (index % 3) * 400 }
                                            }
                                        }
                                    }
                                }
                            }

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 11
                                spacing: 4
                                z: 2

                                RowLayout {
                                    Layout.fillWidth: true
                                    Text {
                                        text: "󰍎 " + SystemState.weatherCity
                                        font.family: Theme.fontMono
                                        font.pixelSize: 10
                                        font.bold: true
                                        color: Theme.textPrimary
                                    }
                                    Item { Layout.fillWidth: true }
                                    Text {
                                        text: "󰑐"
                                        font.family: Theme.fontMono
                                        font.pixelSize: 11
                                        color: Theme.textSecondary
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: SystemState.refreshWeather()
                                        }
                                    }
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    Text {
                                        text: (SystemState.rainChance >= 40 ? "󰖗 " : "󰖕 ") + SystemState.weatherTemp
                                        font.family: Theme.fontMono
                                        font.pixelSize: 20
                                        font.bold: true
                                        color: Theme.textPrimary
                                    }
                                    Column {
                                        spacing: 1
                                        Text {
                                            text: SystemState.weatherCond
                                            font.family: Theme.fontMono
                                            font.pixelSize: 9
                                            color: Theme.textSecondary
                                        }
                                        Text {
                                            text: SystemState.weatherHighLow
                                            font.family: Theme.fontMono
                                            font.pixelSize: 9
                                            color: Theme.textSecondary
                                        }
                                    }
                                    Item { Layout.fillWidth: true }
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 6

                                    // Неоновый бейдж вероятности дождя
                                    Rectangle {
                                        Layout.preferredHeight: 19
                                        Layout.preferredWidth: rainBadgeTxt.implicitWidth + 12
                                        radius: 6
                                        color: SystemState.rainChance >= 40
                                               ? Theme.accentPrimary
                                               : Qt.rgba(Theme.accentPrimary.r, Theme.accentPrimary.g, Theme.accentPrimary.b, 0.14)
                                        border.width: 1
                                        border.color: Theme.accentPrimary

                                        Rectangle {
                                            anchors.fill: parent
                                            anchors.margins: -2
                                            radius: 8
                                            color: "transparent"
                                            border.width: 1.5
                                            border.color: Theme.accentPrimary
                                            opacity: 0.32
                                        }

                                        Text {
                                            id: rainBadgeTxt
                                            anchors.centerIn: parent
                                            text: "󰖌 " + SystemState.rainChance + "% " + SystemState.rainStatus
                                            font.family: Theme.fontMono
                                            font.pixelSize: 8
                                            font.bold: true
                                            color: SystemState.rainChance >= 40 ? Theme.bgBase : Theme.accentPrimary
                                        }
                                    }

                                    Text {
                                        text: "󰖝 " + SystemState.weatherWind
                                        font.family: Theme.fontMono
                                        font.pixelSize: 9
                                        color: Theme.textSecondary
                                    }
                                }
                            }
                        }

                        // -----------------------------------------------------
                        // КАЛЕНДАРЬ
                        // -----------------------------------------------------
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 162
                            radius: Theme.radiusInner
                            color: Theme.bgCard
                            border.width: 1
                            border.color: Theme.borderDefault

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 10
                                spacing: 5

                                RowLayout {
                                    Layout.fillWidth: true
                                    Text {
                                        text: ccWindow.monthNames[ccWindow.viewMonth] + " " + ccWindow.viewYear
                                        font.family: Theme.fontMono
                                        font.pixelSize: 10
                                        font.bold: true
                                        color: Theme.textPrimary
                                    }
                                    Item { Layout.fillWidth: true }
                                    Text {
                                        text: "<"
                                        font.family: Theme.fontMono
                                        font.pixelSize: 11
                                        font.bold: true
                                        color: Theme.textSecondary
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: ccWindow.prevMonth()
                                        }
                                    }
                                    Text {
                                        text: ">"
                                        font.family: Theme.fontMono
                                        font.pixelSize: 11
                                        font.bold: true
                                        color: Theme.textSecondary
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: ccWindow.nextMonth()
                                        }
                                    }
                                }

                                Grid {
                                    Layout.fillWidth: true
                                    columns: 7
                                    Repeater {
                                        model: ["M", "T", "W", "T", "F", "S", "S"]
                                        delegate: Item {
                                            width: parent.width / 7
                                            height: 14
                                            Text {
                                                anchors.centerIn: parent
                                                text: modelData
                                                font.family: Theme.fontMono
                                                font.pixelSize: 8
                                                font.bold: true
                                                color: Theme.textSecondary
                                            }
                                        }
                                    }
                                }

                                Grid {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    columns: 7
                                    Repeater {
                                        model: ccWindow.calDays
                                        delegate: Item {
                                            width: parent.width / 7
                                            height: 20

                                            Rectangle {
                                                anchors.centerIn: parent
                                                width: 18
                                                height: 18
                                                radius: 9
                                                color: modelData.today ? Theme.accentPrimary : "transparent"

                                                Text {
                                                    anchors.centerIn: parent
                                                    text: modelData.day
                                                    font.family: Theme.fontMono
                                                    font.pixelSize: 9
                                                    font.bold: modelData.today
                                                    color: modelData.today
                                                           ? Theme.bgBase
                                                           : (modelData.current ? Theme.textPrimary : Theme.matrixOff)
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // ПРАВАЯ КОЛОНКА: ВКЛАДКИ [MEDIA // LYRICS] И [NOTIFS // HISTORY]
                    Rectangle {
                        Layout.preferredWidth: 227
                        Layout.maximumWidth: 227
                        Layout.preferredHeight: 366
                        radius: Theme.radiusInner
                        color: Theme.bgCard
                        border.width: 1
                        border.color: Theme.borderDefault
                        clip: true

                        // Сегментированный переключатель со скользящей неоновой пилюлей
                        Rectangle {
                            id: tabBarContainer
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.margins: 10
                            height: 26
                            radius: 8
                            color: Theme.bgElevated
                            border.width: 1
                            border.color: Theme.borderDefault

                            Rectangle {
                                id: tabSliderPill
                                readonly property real slotW: (parent.width - 6) / 2
                                x: ccWindow.rightTab === "media" ? 3 : (3 + slotW)
                                y: 3
                                width: slotW
                                height: parent.height - 6
                                radius: 6
                                color: Theme.accentPrimary
                                antialiasing: true

                                // Неоновый ореол активной вкладки
                                Rectangle {
                                    anchors.fill: parent
                                    anchors.margins: -2.5
                                    radius: 8.5
                                    color: "transparent"
                                    border.width: 2
                                    border.color: Theme.accentPrimary
                                    opacity: 0.35
                                }

                                Behavior on x {
                                    NumberAnimation {
                                        duration: 280
                                        easing.type: Easing.OutBack
                                        easing.overshoot: 1.15
                                    }
                                }
                            }

                            Row {
                                anchors.fill: parent
                                anchors.margins: 3

                                Item {
                                    width: (parent.width) / 2
                                    height: parent.height

                                    Text {
                                        anchors.centerIn: parent
                                        text: "MEDIA"
                                        font.family: Theme.fontMono
                                        font.pixelSize: 8
                                        font.bold: true
                                        color: ccWindow.rightTab === "media" ? Theme.bgBase : Theme.textSecondary
                                        Behavior on color { ColorAnimation { duration: 160 } }
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: ccWindow.rightTab = "media"
                                    }
                                }

                                Item {
                                    width: (parent.width) / 2
                                    height: parent.height

                                    Text {
                                        anchors.centerIn: parent
                                        text: "NOTIFS (" + NotifService.history.count + ")"
                                        font.family: Theme.fontMono
                                        font.pixelSize: 8
                                        font.bold: true
                                        color: ccWindow.rightTab === "notifs" ? Theme.bgBase : Theme.textSecondary
                                        Behavior on color { ColorAnimation { duration: 160 } }
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: ccWindow.rightTab = "notifs"
                                    }
                                }
                            }
                        }

                        Item {
                            id: tabContentArea
                            anchors.top: tabBarContainer.bottom
                            anchors.topMargin: 8
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            anchors.bottomMargin: 15
                            clip: true

                            // =================================================
                            // ВКЛАДКА A: МЕДИАПЛЕЕР + НЕОНОВЫЕ СЛАЙДЕРЫ + LYRICS
                            // =================================================
                            ColumnLayout {
                                id: mediaTabPage
                                readonly property bool active: ccWindow.rightTab === "media"
                                x: active ? 0 : -24
                                width: parent.width
                                height: parent.height
                                opacity: active ? 1.0 : 0.0
                                visible: opacity > 0.01
                                spacing: 7

                                Behavior on x {
                                    NumberAnimation { duration: 240; easing.type: Easing.OutCubic }
                                }
                                Behavior on opacity {
                                    NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 8

                                    Rectangle {
                                        Layout.preferredWidth: 50
                                        Layout.preferredHeight: 50
                                        radius: 8
                                        color: Theme.bgElevated
                                        border.width: 1
                                        border.color: Qt.rgba(Theme.accentPrimary.r, Theme.accentPrimary.g, Theme.accentPrimary.b, 0.35)
                                        clip: true

                                        Image {
                                            anchors.fill: parent
                                            source: SystemState.activeTrackArt
                                            fillMode: Image.PreserveAspectCrop
                                            asynchronous: true
                                            sourceSize: Qt.size(96, 96)
                                        }

                                        // Неоновый кружок и нота при отсутствии обложки
                                        Item {
                                            anchors.fill: parent
                                            visible: SystemState.activeTrackArt === ""

                                            Rectangle {
                                                anchors.centerIn: parent
                                                width: 28
                                                height: 28
                                                radius: 14
                                                color: Qt.rgba(Theme.accentPrimary.r, Theme.accentPrimary.g, Theme.accentPrimary.b, 0.16)
                                                border.width: 1
                                                border.color: Theme.accentPrimary

                                                Rectangle {
                                                    anchors.fill: parent
                                                    anchors.margins: -3
                                                    radius: 17
                                                    color: "transparent"
                                                    border.width: 2
                                                    border.color: Theme.accentPrimary
                                                    opacity: 0.32
                                                }
                                            }

                                            Text {
                                                anchors.centerIn: parent
                                                text: "󰎆"
                                                font.family: Theme.fontMono
                                                font.pixelSize: 16
                                                color: Theme.accentPrimary
                                            }
                                        }
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        Layout.maximumWidth: 147
                                        spacing: 2

                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: 4

                                            Text {
                                                Layout.fillWidth: true
                                                text: SystemState.activeTrackTitle
                                                font.family: Theme.fontDisplay
                                                font.pixelSize: 11
                                                font.bold: true
                                                color: Theme.textPrimary
                                                elide: Text.ElideRight
                                            }

                                            Row {
                                                visible: SystemState.playerCount > 1
                                                spacing: 3

                                                Text {
                                                    text: "‹"
                                                    font.family: Theme.fontMono
                                                    font.pixelSize: 11
                                                    font.bold: true
                                                    color: Theme.accentPrimary
                                                    MouseArea {
                                                        anchors.fill: parent
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: SystemState.prevPlayer()
                                                    }
                                                }

                                                Text {
                                                    text: (SystemState.playerIndex + 1) + "/" + SystemState.playerCount
                                                    font.family: Theme.fontMono
                                                    font.pixelSize: 8
                                                    color: Theme.textSecondary
                                                }

                                                Text {
                                                    text: "›"
                                                    font.family: Theme.fontMono
                                                    font.pixelSize: 11
                                                    font.bold: true
                                                    color: Theme.accentPrimary
                                                    MouseArea {
                                                        anchors.fill: parent
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: SystemState.nextPlayer()
                                                    }
                                                }
                                            }
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: SystemState.activeTrackArtist
                                            font.family: Theme.fontMono
                                            font.pixelSize: 9
                                            color: Theme.textSecondary
                                            elide: Text.ElideRight
                                        }

                                        Row {
                                            spacing: 12
                                            Layout.topMargin: 2

                                            Text {
                                                anchors.verticalCenter: parent.verticalCenter
                                                text: "⏮"
                                                font.pixelSize: 11
                                                color: Theme.textPrimary
                                                MouseArea {
                                                    anchors.fill: parent
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: SystemState.prevTrack()
                                                }
                                            }

                                            // Неоновая кнопка Play / Pause
                                            Rectangle {
                                                width: 21
                                                height: 21
                                                radius: 10.5
                                                color: Theme.accentPrimary

                                                Rectangle {
                                                    anchors.fill: parent
                                                    anchors.margins: -3
                                                    radius: 13.5
                                                    color: "transparent"
                                                    border.width: 2
                                                    border.color: Theme.accentPrimary
                                                    opacity: 0.42
                                                }

                                                Text {
                                                    anchors.centerIn: parent
                                                    text: SystemState.activeTrackPlaying ? "⏸" : "▶"
                                                    font.pixelSize: 9
                                                    color: Theme.bgBase
                                                }
                                                MouseArea {
                                                    anchors.fill: parent
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: SystemState.togglePlayPause()
                                                }
                                            }

                                            Text {
                                                anchors.verticalCenter: parent.verticalCenter
                                                text: "⏭"
                                                font.pixelSize: 11
                                                color: Theme.textPrimary
                                                MouseArea {
                                                    anchors.fill: parent
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: SystemState.nextTrack()
                                                }
                                            }
                                        }
                                    }
                                }

                                // Полоса прогресса трека
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 5

                                    Text {
                                        text: SystemState.formatTimeSec(SystemState.activeTrackPos)
                                        font.family: Theme.fontMono
                                        font.pixelSize: 8
                                        color: Theme.textSecondary
                                    }

                                    Item {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 10

                                        Rectangle {
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: parent.width
                                            height: 3
                                            radius: 1.5
                                            color: Theme.bgElevated

                                            Rectangle {
                                                width: parent.width * SystemState.activeTrackRatio
                                                height: parent.height
                                                radius: 1.5
                                                color: Theme.accentPrimary
                                            }
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: (m) => SystemState.seekPlayerRatio(m.x / width)
                                        }
                                    }

                                    Text {
                                        text: SystemState.formatTimeSec(SystemState.activeTrackLen)
                                        font.family: Theme.fontMono
                                        font.pixelSize: 8
                                        color: Theme.textSecondary
                                    }
                                }

                                // Неоновые слайдеры звука и яркости
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 5

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 6

                                        Text {
                                            text: SystemState.muted || SystemState.volume === 0 ? "󰖁" : "󰕾"
                                            font.family: Theme.fontMono
                                            font.pixelSize: 12
                                            color: Theme.accentPrimary
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: SystemState.toggleMute()
                                            }
                                        }

                                        Item {
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: 12

                                            Rectangle {
                                                anchors.verticalCenter: parent.verticalCenter
                                                width: parent.width
                                                height: 3.5
                                                radius: 1.75
                                                color: Theme.bgElevated

                                                Rectangle {
                                                    id: volFill
                                                    width: parent.width * Math.min(100, Math.max(0, SystemState.muted ? 0 : SystemState.volume)) / 100
                                                    height: parent.height
                                                    radius: 1.75
                                                    color: Theme.accentPrimary

                                                    // Неоновое свечение полосы громкости
                                                    Rectangle {
                                                        anchors.fill: parent
                                                        anchors.margins: -2
                                                        radius: 3.5
                                                        color: Theme.accentPrimary
                                                        opacity: 0.28
                                                    }
                                                }
                                            }

                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                function setVol(mx) {
                                                    SystemState.setVolumePercent((mx / width) * 100);
                                                }
                                                onPressed: (m) => setVol(m.x)
                                                onPositionChanged: (m) => { if (pressed) setVol(m.x); }
                                            }
                                        }

                                        Text {
                                            Layout.preferredWidth: 26
                                            horizontalAlignment: Text.AlignRight
                                            text: SystemState.muted ? "MUTE" : (SystemState.volume + "%")
                                            font.family: Theme.fontMono
                                            font.pixelSize: 8
                                            font.bold: true
                                            color: Theme.textSecondary
                                        }
                                    }

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 6

                                        Text {
                                            text: "󰃠"
                                            font.family: Theme.fontMono
                                            font.pixelSize: 12
                                            color: Theme.accentPrimary
                                        }

                                        Item {
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: 12

                                            Rectangle {
                                                anchors.verticalCenter: parent.verticalCenter
                                                width: parent.width
                                                height: 3.5
                                                radius: 1.75
                                                color: Theme.bgElevated

                                                Rectangle {
                                                    id: briFill
                                                    width: parent.width * Math.min(100, Math.max(0, SystemState.brightness)) / 100
                                                    height: parent.height
                                                    radius: 1.75
                                                    color: Theme.accentPrimary

                                                    // Неоновое свечение полосы яркости
                                                    Rectangle {
                                                        anchors.fill: parent
                                                        anchors.margins: -2
                                                        radius: 3.5
                                                        color: Theme.accentPrimary
                                                        opacity: 0.28
                                                    }
                                                }
                                            }

                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                function setBri(mx) {
                                                    SystemState.setBrightnessPercent((mx / width) * 100);
                                                }
                                                onPressed: (m) => setBri(m.x)
                                                onPositionChanged: (m) => { if (pressed) setBri(m.x); }
                                            }
                                        }

                                        Text {
                                            Layout.preferredWidth: 26
                                            horizontalAlignment: Text.AlignRight
                                            text: SystemState.brightness + "%"
                                            font.family: Theme.fontMono
                                            font.pixelSize: 8
                                            font.bold: true
                                            color: Theme.textSecondary
                                        }
                                    }
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 1
                                    color: Theme.bgElevated
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    Text {
                                        text: "LYRICS // LIVE"
                                        font.family: Theme.fontMono
                                        font.pixelSize: 8
                                        font.bold: true
                                        color: Theme.accentPrimary
                                    }
                                    Item { Layout.fillWidth: true }
                                    Text {
                                        text: "↻"
                                        font.family: Theme.fontMono
                                        font.pixelSize: 10
                                        color: Theme.textSecondary
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                SystemState._lastLyricsKey = "";
                                                SystemState.checkLyrics();
                                            }
                                        }
                                    }
                                }

                                Flickable {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    contentHeight: lyricsLabel.implicitHeight
                                    clip: true

                                    Text {
                                        id: lyricsLabel
                                        width: parent.width
                                        text: SystemState.lyricsText
                                        font.family: Theme.fontDisplay
                                        font.pixelSize: 10
                                        lineHeight: 1.28
                                        color: Theme.textPrimary
                                        wrapMode: Text.Wrap
                                    }
                                }
                            }

                            // =================================================
                            // ВКЛАДКА B: ИСТОРИЯ УВЕДОМЛЕНИЙ
                            // =================================================
                            ColumnLayout {
                                id: notifsTabPage
                                readonly property bool active: ccWindow.rightTab === "notifs"
                                x: active ? 0 : 24
                                width: parent.width
                                height: parent.height
                                opacity: active ? 1.0 : 0.0
                                visible: opacity > 0.01
                                spacing: 6

                                Behavior on x {
                                    NumberAnimation { duration: 240; easing.type: Easing.OutCubic }
                                }
                                Behavior on opacity {
                                    NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    Layout.minimumHeight: 18
                                    Layout.maximumHeight: 18

                                    Text {
                                        text: "RECENT ALERTS"
                                        font.family: Theme.fontMono
                                        font.pixelSize: 8
                                        font.bold: true
                                        color: Theme.accentPrimary
                                    }

                                    Item { Layout.fillWidth: true }

                                    Rectangle {
                                        visible: NotifService.history.count > 0
                                        Layout.preferredHeight: 16
                                        Layout.preferredWidth: clrTxt.implicitWidth + 10
                                        radius: 5
                                        color: Theme.bgElevated
                                        border.width: 1
                                        border.color: Theme.borderDefault

                                        Text {
                                            id: clrTxt
                                            anchors.centerIn: parent
                                            text: "CLEAR"
                                            font.family: Theme.fontMono
                                            font.pixelSize: 8
                                            font.bold: true
                                            color: Theme.textPrimary
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: NotifService.clearHistory()
                                        }
                                    }
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 1
                                    color: Theme.bgElevated
                                }

                                Item {
                                    visible: NotifService.history.count === 0
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true

                                    Column {
                                        anchors.centerIn: parent
                                        spacing: 4

                                        Text {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            text: NotifService.dndEnabled ? "󰂛" : "󰂚"
                                            font.family: Theme.fontMono
                                            font.pixelSize: 18
                                            color: Theme.matrixOff
                                        }

                                        Text {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            text: NotifService.dndEnabled ? "DND MODE ACTIVE" : "NO NOTIFICATIONS"
                                            font.family: Theme.fontMono
                                            font.pixelSize: 9
                                            color: Theme.textSecondary
                                        }
                                    }
                                }

                                ListView {
                                    visible: NotifService.history.count > 0
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    clip: true
                                    spacing: 6
                                    model: NotifService.history

                                    delegate: Rectangle {
                                        width: ListView.view.width
                                        height: histCol.implicitHeight + 12
                                        radius: 8
                                        color: Theme.bgElevated
                                        border.width: 1
                                        border.color: Theme.borderDefault

                                        Column {
                                            id: histCol
                                            anchors.left: parent.left
                                            anchors.right: parent.right
                                            anchors.top: parent.top
                                            anchors.margins: 6
                                            spacing: 2

                                            RowLayout {
                                                width: parent.width
                                                Text {
                                                    Layout.fillWidth: true
                                                    text: model.appName.toUpperCase()
                                                    font.family: Theme.fontMono
                                                    font.pixelSize: 8
                                                    font.bold: true
                                                    color: Theme.accentPrimary
                                                    elide: Text.ElideRight
                                                }
                                                Text {
                                                    text: model.time
                                                    font.family: Theme.fontMono
                                                    font.pixelSize: 8
                                                    color: Theme.textSecondary
                                                }
                                            }

                                            Text {
                                                width: parent.width
                                                visible: model.summary !== ""
                                                text: model.summary
                                                font.family: Theme.fontDisplay
                                                font.pixelSize: 10
                                                font.bold: true
                                                color: Theme.textPrimary
                                                elide: Text.ElideRight
                                            }

                                            Text {
                                                width: parent.width
                                                visible: model.body !== ""
                                                text: model.body
                                                font.family: Theme.fontDisplay
                                                font.pixelSize: 9
                                                color: Theme.textSecondary
                                                wrapMode: Text.Wrap
                                                maximumLineCount: 2
                                                elide: Text.ElideRight
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // =============================================================
                // 3. НИЖНЯЯ ПОЛОСА: ДИСПЕТЧЕР ЗАДАЧ С НЕОНОВЫМИ КОЛЬЦАМИ
                // =============================================================
                Rectangle {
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
            }

            // =================================================================
            // 4. ПРОКРУЧИВАЕМЫЙ ПОПОВЕР WI-FI / BLUETOOTH
            // =================================================================
            Rectangle {
                id: popoverCard
                visible: ccWindow.activePopover !== ""
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.leftMargin: ccWindow.activePopover === "bt" ? 118 : 14
                anchors.topMargin: 46
                width: 284
                height: Math.min(285, popHeader.implicitHeight + wifiPassBox.height + popScroll.contentHeight + 34)
                radius: Theme.radiusInner
                color: Theme.bgBase
                border.width: 1
                border.color: Theme.accentPrimary
                z: 50
                clip: true

                MouseArea { anchors.fill: parent }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 6

                    RowLayout {
                        id: popHeader
                        Layout.fillWidth: true
                        spacing: 6

                        Text {
                            Layout.fillWidth: true
                            text: ccWindow.activePopover === "wifi" ? "WI-FI NETWORKS" : "BLUETOOTH"
                            font.family: Theme.fontMono
                            font.pixelSize: 9
                            font.bold: true
                            color: Theme.accentPrimary
                            elide: Text.ElideRight
                        }

                        Rectangle {
                            visible: ccWindow.activePopover === "bt"
                            Layout.preferredHeight: 18
                            Layout.preferredWidth: scanTxt.implicitWidth + 12
                            radius: 5
                            color: SystemState.btScanning ? Theme.accentPrimary : Theme.bgElevated
                            border.width: 1
                            border.color: SystemState.btScanning ? Theme.accentPrimary : Theme.borderDefault

                            Text {
                                id: scanTxt
                                anchors.centerIn: parent
                                text: SystemState.btScanning ? "SCANNING" : "SCAN"
                                font.family: Theme.fontMono
                                font.pixelSize: 8
                                font.bold: true
                                color: SystemState.btScanning ? Theme.bgBase : Theme.textPrimary
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: SystemState.scanBluetooth()
                            }
                        }

                        Rectangle {
                            Layout.preferredWidth: 18
                            Layout.preferredHeight: 18
                            radius: 5
                            color: "transparent"

                            Text {
                                anchors.centerIn: parent
                                text: "↻"
                                font.family: Theme.fontMono
                                font.pixelSize: 11
                                color: Theme.textSecondary
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: SystemState.refreshControlCenter()
                            }
                        }

                        Rectangle {
                            Layout.preferredWidth: 18
                            Layout.preferredHeight: 18
                            radius: 5
                            color: "transparent"

                            Text {
                                anchors.centerIn: parent
                                text: "✕"
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                color: Theme.textSecondary
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    ccWindow.activePopover = "";
                                    ccWindow.pendingWifiSsid = "";
                                }
                            }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 1
                        color: Theme.bgElevated
                    }

                    // Форма ввода пароля для новой защищённой Wi-Fi сети
                    Rectangle {
                        id: wifiPassBox
                        visible: ccWindow.activePopover === "wifi" && ccWindow.pendingWifiSsid !== ""
                        Layout.fillWidth: true
                        Layout.preferredHeight: visible ? 52 : 0
                        radius: 8
                        color: Theme.bgCard
                        border.width: 1
                        border.color: Theme.accentPrimary

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 6
                            spacing: 4

                            RowLayout {
                                Layout.fillWidth: true
                                Text {
                                    Layout.fillWidth: true
                                    text: "PASS: " + ccWindow.pendingWifiSsid
                                    font.family: Theme.fontMono
                                    font.pixelSize: 8
                                    font.bold: true
                                    color: Theme.accentPrimary
                                    elide: Text.ElideRight
                                }
                                Text {
                                    text: "CANCEL"
                                    font.family: Theme.fontMono
                                    font.pixelSize: 8
                                    color: Theme.textSecondary
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            ccWindow.pendingWifiSsid = "";
                                            wifiPassInput.text = "";
                                        }
                                    }
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 4

                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 22
                                    radius: 5
                                    color: Theme.bgBase
                                    border.width: 1
                                    border.color: Theme.borderActive

                                    TextInput {
                                        id: wifiPassInput
                                        anchors.fill: parent
                                        anchors.leftMargin: 6
                                        anchors.rightMargin: 6
                                        verticalAlignment: TextInput.AlignVCenter
                                        font.family: Theme.fontMono
                                        font.pixelSize: 9
                                        color: Theme.textPrimary
                                        echoMode: TextInput.Password
                                        clip: true
                                        onAccepted: {
                                            if (text.length > 0) {
                                                SystemState.connectWifi(ccWindow.pendingWifiSsid, text);
                                                text = "";
                                                ccWindow.pendingWifiSsid = "";
                                                ccWindow.activePopover = "";
                                            }
                                        }
                                    }
                                }

                                Rectangle {
                                    Layout.preferredHeight: 22
                                    Layout.preferredWidth: joinTxt.implicitWidth + 10
                                    radius: 5
                                    color: Theme.accentPrimary

                                    Text {
                                        id: joinTxt
                                        anchors.centerIn: parent
                                        text: "JOIN"
                                        font.family: Theme.fontMono
                                        font.pixelSize: 8
                                        font.bold: true
                                        color: Theme.bgBase
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (wifiPassInput.text.length > 0) {
                                                SystemState.connectWifi(ccWindow.pendingWifiSsid, wifiPassInput.text);
                                                wifiPassInput.text = "";
                                                ccWindow.pendingWifiSsid = "";
                                                ccWindow.activePopover = "";
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Прокручиваемый список
                    Flickable {
                        id: popScroll
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        contentHeight: popListCol.implicitHeight
                        clip: true

                        ColumnLayout {
                            id: popListCol
                            width: popScroll.width
                            spacing: 5

                            Text {
                                visible: (ccWindow.activePopover === "wifi" && SystemState.wifiList.length === 0)
                                      || (ccWindow.activePopover === "bt" && SystemState.btDevices.length === 0)
                                Layout.fillWidth: true
                                text: ccWindow.activePopover === "wifi"
                                      ? (SystemState.wifiEnabled ? "SCANNING NETWORKS..." : "WI-FI IS DISABLED")
                                      : (SystemState.btEnabled ? "NO DEVICES — TAP SCAN" : "BLUETOOTH IS DISABLED")
                                font.family: Theme.fontMono
                                font.pixelSize: 9
                                color: Theme.textSecondary
                            }

                            // Wi-Fi
                            Repeater {
                                model: ccWindow.activePopover === "wifi" ? SystemState.wifiList : []

                                delegate: Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 28
                                    radius: 7
                                    color: modelData.active ? Theme.bgElevated : Theme.bgCard
                                    border.width: 1
                                    border.color: modelData.active ? Theme.accentPrimary : Theme.borderDefault

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 8
                                        anchors.rightMargin: 8
                                        spacing: 6

                                        Text {
                                            text: modelData.active ? "󰤨" : (modelData.secured ? "󰤪" : "󰤢")
                                            font.family: Theme.fontMono
                                            font.pixelSize: 11
                                            color: modelData.active ? Theme.accentPrimary : Theme.textSecondary
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: modelData.ssid
                                            font.family: Theme.fontMono
                                            font.pixelSize: 9
                                            font.bold: modelData.active
                                            color: Theme.textPrimary
                                            elide: Text.ElideRight
                                        }

                                        Text {
                                            text: modelData.signal + "%"
                                            font.family: Theme.fontMono
                                            font.pixelSize: 8
                                            color: Theme.textSecondary
                                        }
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (modelData.active || !modelData.secured || SystemState.isWifiSaved(modelData.ssid)) {
                                                SystemState.connectWifi(modelData.ssid, "");
                                                ccWindow.pendingWifiSsid = "";
                                                ccWindow.activePopover = "";
                                            } else {
                                                ccWindow.pendingWifiSsid = modelData.ssid;
                                                wifiPassInput.text = "";
                                                wifiPassInput.forceActiveFocus();
                                            }
                                        }
                                    }
                                }
                            }

                            // Bluetooth
                            Repeater {
                                model: ccWindow.activePopover === "bt" ? SystemState.btDevices : []

                                delegate: Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 28
                                    radius: 7
                                    color: modelData.connected ? Theme.bgElevated : Theme.bgCard
                                    border.width: 1
                                    border.color: modelData.connected ? Theme.accentPrimary : Theme.borderDefault

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 8
                                        anchors.rightMargin: 8
                                        spacing: 6

                                        Text {
                                            text: modelData.connected ? "󰂱" : (modelData.paired ? "󰂯" : "󰂰")
                                            font.family: Theme.fontMono
                                            font.pixelSize: 11
                                            color: modelData.connected ? Theme.accentPrimary : Theme.textSecondary
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: modelData.name
                                            font.family: Theme.fontMono
                                            font.pixelSize: 9
                                            font.bold: modelData.connected
                                            color: Theme.textPrimary
                                            elide: Text.ElideRight
                                        }

                                        Text {
                                            text: modelData.connected ? "CONN" : (modelData.paired ? "SAVED" : "PAIR")
                                            font.family: Theme.fontMono
                                            font.pixelSize: 8
                                            font.bold: modelData.connected
                                            color: modelData.connected ? Theme.accentPrimary : Theme.textSecondary
                                        }
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            SystemState.handleBtDevice(modelData.mac, modelData.paired, modelData.connected);
                                            ccWindow.activePopover = "";
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
