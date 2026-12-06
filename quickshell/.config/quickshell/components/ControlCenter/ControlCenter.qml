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
                CcConnectivityRow { cc: ccWindow }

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
                        CcClockCard { cc: ccWindow }

                        // -----------------------------------------------------
                        // КАРТОЧКА ПОГОДЫ С ЖИВОЙ АНИМАЦИЕЙ СОСТОЯНИЙ
                        // -----------------------------------------------------
                        CcWeatherCard { cc: ccWindow }

                        // -----------------------------------------------------
                        // КАЛЕНДАРЬ
                        // -----------------------------------------------------
                        CcCalendarCard { cc: ccWindow }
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
                            CcMediaTab { cc: ccWindow }

                            // =================================================
                            // ВКЛАДКА B: ИСТОРИЯ УВЕДОМЛЕНИЙ
                            // =================================================
                            CcNotifsTab { cc: ccWindow }
                        }
                    }
                }

                // =============================================================
                // 3. НИЖНЯЯ ПОЛОСА: ДИСПЕТЧЕР ЗАДАЧ С НЕОНОВЫМИ КОЛЬЦАМИ
                // =============================================================
                CcSystemStrip { cc: ccWindow }
            }

            // =================================================================
            // 4. ПРОКРУЧИВАЕМЫЙ ПОПОВЕР WI-FI / BLUETOOTH
            // =================================================================
            CcNetworkPopover { cc: ccWindow }
        }
    }
}
