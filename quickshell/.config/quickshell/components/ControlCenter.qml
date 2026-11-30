import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../theme"
import "../services"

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

    property string activePopover: "" // "", "wifi", "bt", "audio"
    property string rightTab: "media" // "media", "notifs"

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
                spacing: 8

                // =============================================================
                // 1A. ПЕРВЫЙ РЯД БЫСТРЫХ КНОПОК: WI-FI, BT, AUDIO, NIGHT, DND
                // =============================================================
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    // Wi-Fi пилюля
                    Rectangle {
                        Layout.preferredHeight: 26
                        Layout.preferredWidth: Math.min(118, wifiRow.implicitWidth + 14)
                        radius: 8
                        color: SystemState.wifiEnabled ? Theme.accentPrimary : Theme.bgCard
                        border.width: 1
                        border.color: ccWindow.activePopover === "wifi" ? Theme.textPrimary
                                    : (SystemState.wifiEnabled ? Theme.accentPrimary : Theme.borderDefault)

                        Row {
                            id: wifiRow
                            anchors.centerIn: parent
                            spacing: 4

                            Text {
                                width: Math.min(82, implicitWidth)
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
                                if (mouse.button === Qt.RightButton || mouse.x > width - 22) {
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
                        Layout.preferredHeight: 26
                        Layout.preferredWidth: btRow.implicitWidth + 14
                        radius: 8
                        color: SystemState.btEnabled ? Theme.accentPrimary : Theme.bgCard
                        border.width: 1
                        border.color: ccWindow.activePopover === "bt" ? Theme.textPrimary
                                    : (SystemState.btEnabled ? Theme.accentPrimary : Theme.borderDefault)

                        Row {
                            id: btRow
                            anchors.centerIn: parent
                            spacing: 4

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
                                if (mouse.button === Qt.RightButton || mouse.x > width - 22) {
                                    ccWindow.activePopover = (ccWindow.activePopover === "bt") ? "" : "bt";
                                    if (ccWindow.activePopover === "bt") SystemState.refreshControlCenter();
                                } else {
                                    ccWindow.activePopover = "";
                                    SystemState.toggleBluetooth();
                                }
                            }
                        }
                    }

                    // Выбор аудиовыхода
                    Rectangle {
                        Layout.preferredHeight: 26
                        Layout.preferredWidth: Math.min(116, audioRow.implicitWidth + 14)
                        radius: 8
                        color: ccWindow.activePopover === "audio" ? Theme.bgElevated : Theme.bgCard
                        border.width: 1
                        border.color: ccWindow.activePopover === "audio" ? Theme.accentPrimary : Theme.borderDefault

                        Row {
                            id: audioRow
                            anchors.centerIn: parent
                            spacing: 4

                            Text {
                                width: Math.min(82, implicitWidth)
                                elide: Text.ElideRight
                                text: "󰓃 " + SystemState.activeSinkName
                                font.family: Theme.fontMono
                                font.pixelSize: 9
                                font.bold: true
                                color: Theme.textPrimary
                            }

                            Text {
                                text: ccWindow.activePopover === "audio" ? "▴" : "▾"
                                font.family: Theme.fontMono
                                font.pixelSize: 9
                                color: Theme.accentPrimary
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                ccWindow.pendingWifiSsid = "";
                                ccWindow.activePopover = (ccWindow.activePopover === "audio") ? "" : "audio";
                                if (ccWindow.activePopover === "audio") SystemState.refreshControlCenter();
                            }
                        }
                    }

                    Item { Layout.fillWidth: true }

                    // Фильтр синего света (hyprsunset)
                    Rectangle {
                        Layout.preferredHeight: 26
                        Layout.preferredWidth: nightTxt.implicitWidth + 14
                        radius: 8
                        color: SystemState.nightLightEnabled ? Theme.accentPrimary : Theme.bgCard
                        border.width: 1
                        border.color: SystemState.nightLightEnabled ? Theme.accentPrimary : Theme.borderDefault

                        Text {
                            id: nightTxt
                            anchors.centerIn: parent
                            text: "󰖔 NIGHT"
                            font.family: Theme.fontMono
                            font.pixelSize: 9
                            font.bold: true
                            color: SystemState.nightLightEnabled ? Theme.bgBase : Theme.textSecondary
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: SystemState.toggleNightLight()
                        }
                    }

                    // Режим «Не беспокоить» (DND)
                    Rectangle {
                        Layout.preferredHeight: 26
                        Layout.preferredWidth: dndTxt.implicitWidth + 14
                        radius: 8
                        color: NotifService.dndEnabled ? Theme.accentPrimary : Theme.bgCard
                        border.width: 1
                        border.color: NotifService.dndEnabled ? Theme.accentPrimary : Theme.borderDefault

                        Text {
                            id: dndTxt
                            anchors.centerIn: parent
                            text: NotifService.dndEnabled ? "󰂛 DND" : "󰂚 DND"
                            font.family: Theme.fontMono
                            font.pixelSize: 9
                            font.bold: true
                            color: NotifService.dndEnabled ? Theme.bgBase : Theme.textSecondary
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: NotifService.toggleDnd()
                        }
                    }
                }

                // =============================================================
                // 1B. ВТОРОЙ РЯД: ПИТАНИЕ, ЛИМИТ ЗАРЯДА, ЗАПИСЬ ЭКРАНА, ОБОИ
                // =============================================================
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Rectangle {
                        Layout.preferredHeight: 26
                        Layout.preferredWidth: profPillTxt.implicitWidth + 16
                        radius: 8
                        color: Theme.bgCard
                        border.width: 1
                        border.color: Theme.borderDefault

                        Text {
                            id: profPillTxt
                            anchors.centerIn: parent
                            text: SystemState.powerProfile === "performance" ? "󱐋 PERF"
                                : (SystemState.powerProfile === "power-saver" ? "󰌪 SAVER" : "󰓅 BAL")
                            font.family: Theme.fontMono
                            font.pixelSize: 9
                            font.bold: true
                            color: Theme.textPrimary
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                let next = SystemState.powerProfile === "balanced" ? "performance"
                                         : (SystemState.powerProfile === "performance" ? "power-saver" : "balanced");
                                SystemState.setPowerProfile(next);
                            }
                        }
                    }

                    Rectangle {
                        visible: SystemState.hasBattery
                        Layout.preferredHeight: 26
                        Layout.preferredWidth: limPillTxt.implicitWidth + 16
                        radius: 8
                        color: SystemState.chargeThreshold === 75 ? Theme.accentPrimary : Theme.bgCard
                        border.width: 1
                        border.color: SystemState.chargeThreshold === 75 ? Theme.accentPrimary : Theme.borderDefault

                        Text {
                            id: limPillTxt
                            anchors.centerIn: parent
                            text: "󰂄 " + SystemState.chargeThreshold + "%"
                            font.family: Theme.fontMono
                            font.pixelSize: 9
                            font.bold: true
                            color: SystemState.chargeThreshold === 75 ? Theme.bgBase : Theme.textPrimary
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: SystemState.toggleChargeLimit()
                        }
                    }

                    Rectangle {
                        Layout.preferredHeight: 26
                        Layout.preferredWidth: recPillTxt.implicitWidth + 16
                        radius: 8
                        color: SystemState.isRecording ? "#ff5555" : Theme.bgCard
                        border.width: 1
                        border.color: SystemState.isRecording ? "#ff5555" : Theme.borderDefault

                        Text {
                            id: recPillTxt
                            anchors.centerIn: parent
                            text: SystemState.isRecording
                                  ? ("󰑋 " + SystemState.formatTimeSec(SystemState.recordingSeconds))
                                  : "󰑋 REC"
                            font.family: Theme.fontMono
                            font.pixelSize: 9
                            font.bold: true
                            color: SystemState.isRecording ? Theme.bgBase : Theme.textPrimary
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: SystemState.toggleScreenRecord()
                        }
                    }

                    Item { Layout.fillWidth: true }

                    Rectangle {
                        Layout.preferredHeight: 26
                        Layout.preferredWidth: wallPillTxt.implicitWidth + 16
                        radius: 8
                        color: Theme.bgCard
                        border.width: 1
                        border.color: Theme.borderDefault

                        Text {
                            id: wallPillTxt
                            anchors.centerIn: parent
                            text: "WALLS [W]"
                            font.family: Theme.fontMono
                            font.pixelSize: 9
                            font.bold: true
                            color: Theme.accentPrimary
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: SystemState.toggleWallpaperPicker()
                        }
                    }
                }

                // =============================================================
                // 2. СРЕДНИЙ BENTO-БЛОК (2 РОВНЫЕ КОЛОНКИ ПО 227px)
                // =============================================================
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    // ЛЕВАЯ КОЛОНКА: ЧАСЫ/ДАТА + ПОГОДА + КАЛЕНДАРЬ
                    ColumnLayout {
                        Layout.preferredWidth: 227
                        Layout.maximumWidth: 227
                        spacing: 10

                        // Часы и дата
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 82
                            radius: Theme.radiusInner
                            color: Theme.bgCard
                            border.width: 1
                            border.color: Theme.borderDefault

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 11
                                spacing: 2

                                Row {
                                    spacing: 4
                                    Text {
                                        text: Qt.formatTime(ccWindow.now, SystemState.cfgTime24h ? "HH:mm" : "hh:mm AP")
                                        font.family: Theme.fontMono
                                        font.pixelSize: SystemState.cfgTime24h ? 28 : 22
                                        font.bold: true
                                        color: Theme.textPrimary
                                    }
                                    Text {
                                        anchors.bottom: parent.bottom
                                        anchors.bottomMargin: 15
                                        text: Qt.formatTime(ccWindow.now, "ss")
                                        font.family: Theme.fontMono
                                        font.pixelSize: 12
                                        font.bold: true
                                        color: Theme.accentPrimary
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

                        // Погода и дождь
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 92
                            radius: Theme.radiusInner
                            color: Theme.bgCard
                            border.width: 1
                            border.color: Theme.borderDefault

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 11
                                spacing: 4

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

                                    Rectangle {
                                        Layout.preferredHeight: 18
                                        Layout.preferredWidth: rainBadgeTxt.implicitWidth + 10
                                        radius: 5
                                        color: SystemState.rainChance >= 40 ? Theme.accentPrimary : Theme.bgElevated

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

                        // Календарь
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 158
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
                        Layout.preferredHeight: 352
                        radius: Theme.radiusInner
                        color: Theme.bgCard
                        border.width: 1
                        border.color: Theme.borderDefault
                        clip: true

                        // Фиксированный сегментированный переключатель со скользящей пилюлей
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

                            // Скользящая пилюля с пружинной анимацией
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

                        // Область контента вкладок со слайдом и кроссфейдом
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
                            // ВКЛАДКА A: МЕДИАПЛЕЕР + ПРОГРЕСС + СЛАЙДЕРЫ + LYRICS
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
                                        clip: true

                                        Image {
                                            anchors.fill: parent
                                            source: SystemState.activeTrackArt
                                            fillMode: Image.PreserveAspectCrop
                                        }

                                        Text {
                                            anchors.centerIn: parent
                                            visible: SystemState.activeTrackArt === ""
                                            text: "󰎆"
                                            font.family: Theme.fontMono
                                            font.pixelSize: 18
                                            color: Theme.accentPrimary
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
                                            Layout.topMargin: 1

                                            Text {
                                                text: "⏮"
                                                font.pixelSize: 11
                                                color: Theme.textPrimary
                                                MouseArea {
                                                    anchors.fill: parent
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: SystemState.prevTrack()
                                                }
                                            }

                                            Rectangle {
                                                width: 19
                                                height: 19
                                                radius: 9.5
                                                color: Theme.accentPrimary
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

                                // Слайдеры звука и яркости
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 4

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 6

                                        Text {
                                            text: SystemState.muted || SystemState.volume === 0 ? "󰖁" : "󰕾"
                                            font.family: Theme.fontMono
                                            font.pixelSize: 11
                                            color: Theme.accentPrimary
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: SystemState.toggleMute()
                                            }
                                        }

                                        Item {
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: 11

                                            Rectangle {
                                                anchors.verticalCenter: parent.verticalCenter
                                                width: parent.width
                                                height: 3
                                                radius: 1.5
                                                color: Theme.bgElevated

                                                Rectangle {
                                                    width: parent.width * Math.min(100, Math.max(0, SystemState.muted ? 0 : SystemState.volume)) / 100
                                                    height: parent.height
                                                    radius: 1.5
                                                    color: Theme.accentPrimary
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
                                            color: Theme.textSecondary
                                        }
                                    }

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 6

                                        Text {
                                            text: "󰃠"
                                            font.family: Theme.fontMono
                                            font.pixelSize: 11
                                            color: Theme.accentPrimary
                                        }

                                        Item {
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: 11

                                            Rectangle {
                                                anchors.verticalCenter: parent.verticalCenter
                                                width: parent.width
                                                height: 3
                                                radius: 1.5
                                                color: Theme.bgElevated

                                                Rectangle {
                                                    width: parent.width * Math.min(100, Math.max(0, SystemState.brightness)) / 100
                                                    height: parent.height
                                                    radius: 1.5
                                                    color: Theme.accentPrimary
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
                // 3. НИЖНЯЯ ПОЛОСА: ДИСПЕТЧЕР ЗАДАЧ
                // =============================================================
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 54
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
                                    width: 34
                                    height: 34
                                    property int drawnVal: -1
                                    readonly property int val: modelData.pct

                                    onValChanged: {
                                        if (val !== drawnVal) {
                                            drawnVal = val;
                                            requestPaint();
                                        }
                                    }
                                    Component.onCompleted: {
                                        drawnVal = val;
                                        requestPaint();
                                    }

                                    onPaint: {
                                        let ctx = getContext("2d");
                                        ctx.clearRect(0, 0, width, height);
                                        let cx = width / 2;
                                        let cy = height / 2;
                                        let r = 13;

                                        ctx.lineWidth = 3;
                                        ctx.strokeStyle = Theme.bgElevated;
                                        ctx.beginPath();
                                        ctx.arc(cx, cy, r, 0, Math.PI * 2);
                                        ctx.stroke();

                                        let endAngle = -Math.PI / 2 + (Math.PI * 2 * Math.min(100, Math.max(0, val)) / 100);
                                        ctx.strokeStyle = Theme.accentPrimary;
                                        ctx.lineCap = "round";
                                        ctx.beginPath();
                                        ctx.arc(cx, cy, r, -Math.PI / 2, endAngle);
                                        ctx.stroke();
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
            // 4. ПРОКРУЧИВАЕМЫЙ ПОПОВЕР WI-FI / BLUETOOTH / AUDIO
            // =================================================================
            Rectangle {
                id: popoverCard
                visible: ccWindow.activePopover !== ""
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.leftMargin: ccWindow.activePopover === "bt" ? 102 : (ccWindow.activePopover === "audio" ? 164 : 14)
                anchors.topMargin: 44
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
                            text: ccWindow.activePopover === "wifi" ? "WI-FI NETWORKS"
                                : (ccWindow.activePopover === "bt" ? "BLUETOOTH" : "AUDIO OUTPUT")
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
                                      || (ccWindow.activePopover === "audio" && SystemState.audioSinks.length === 0)
                                Layout.fillWidth: true
                                text: ccWindow.activePopover === "wifi"
                                      ? (SystemState.wifiEnabled ? "SCANNING NETWORKS..." : "WI-FI IS DISABLED")
                                      : (ccWindow.activePopover === "bt"
                                         ? (SystemState.btEnabled ? "NO DEVICES — TAP SCAN" : "BLUETOOTH IS DISABLED")
                                         : "NO AUDIO SINKS FOUND")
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

                            // Audio
                            Repeater {
                                model: ccWindow.activePopover === "audio" ? SystemState.audioSinks : []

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
                                            text: modelData.active ? "󰓃" : "󰓄"
                                            font.family: Theme.fontMono
                                            font.pixelSize: 11
                                            color: modelData.active ? Theme.accentPrimary : Theme.textSecondary
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: modelData.name
                                            font.family: Theme.fontMono
                                            font.pixelSize: 9
                                            font.bold: modelData.active
                                            color: Theme.textPrimary
                                            elide: Text.ElideRight
                                        }

                                        Text {
                                            visible: modelData.active
                                            text: "ACTIVE"
                                            font.family: Theme.fontMono
                                            font.pixelSize: 8
                                            font.bold: true
                                            color: Theme.accentPrimary
                                        }
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            SystemState.setAudioSink(modelData.id);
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
