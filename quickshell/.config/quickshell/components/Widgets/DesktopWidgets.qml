pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../../theme"
import "../../services"
import "OneUI"
import "MaterialYou"

Scope {
    id: scope

    property var devices: []
    property var sysStats: ({ memUsed: 6.5, memTotal: 16.0, memPct: 40, diskUsed: 90.1, diskTotal: 256.0, diskPct: 35, batPct: -1, isCharging: false, batVolt: "3.8V", batCap: "5000mAh", batHealth: "Good", devName: "DevX" })
    property var screenData: ({ totalSeconds: 0, apps: [], otherSeconds: 0 })
    property var widgets: []
    property var reminders: []
    property bool editMode: false

    property bool pickerOpen: false
    property string pickerTargetId: ""
    property var availableImages: []

    property bool addModalOpen: false

    readonly property string homeDir: Quickshell.env("HOME")
    readonly property string helperPath: homeDir + "/.config/quickshell/scripts/widgets_helper"

    readonly property var widgetPathMap: ({
        "photo": "OneUI/PhotoWidget.qml",
        "screentime": "OneUI/ScreenTimeWidget.qml",
        "month": "OneUI/MonthCalendarWidget.qml",
        "today": "OneUI/TodayCalendarWidget.qml",
        "reminders": "OneUI/RemindersWidget.qml",
        "activity": "OneUI/ActivityWidget.qml",
        "analog": "OneUI/AnalogClockWidget.qml",
        "dualclock": "OneUI/DualClockWidget.qml",
        "dualanalog": "OneUI/DualAnalogWidget.qml",
        "calpack": "OneUI/CalendarPackWidget.qml",
        "batpack": "OneUI/BatteryPackWidget.qml",
        "clockpack": "OneUI/ClockPackWidget.qml",
        "digitalpack": "OneUI/DigitalClockPackWidget.qml",
        "stpack": "OneUI/ScreenTimePackWidget.qml",
        "gamespack": "OneUI/GamesPackWidget.qml",
        "musicpack": "OneUI/MusicPackWidget.qml",
        "weatherpack": "OneUI/WeatherPackWidget.qml",
        "calcpack": "OneUI/CalculatorPackWidget.qml",
        "telpack": "OneUI/TelemetryPackWidget.qml",
        "githubpack": "OneUI/GitHubPackWidget.qml",
        "skillspack": "OneUI/SkillsPackWidget.qml",
        "m3batpack": "MaterialYou/M3BatteryPackWidget.qml",
        "m3calpack": "MaterialYou/M3CalendarPackWidget.qml",
        "m3musicpack": "MaterialYou/M3MusicPackWidget.qml",
        "m3shapespack": "MaterialYou/M3ShapesPackWidget.qml",
        "m3stpack": "MaterialYou/M3ScreenTimePackWidget.qml",
        "m3weatherpack": "MaterialYou/M3WeatherPackWidget.qml"
    })

    readonly property var cornerHandles: [
        { ax: -1, ay: -1, cur: Qt.SizeFDiagCursor },
        { ax:  1, ay: -1, cur: Qt.SizeBDiagCursor },
        { ax: -1, ay:  1, cur: Qt.SizeBDiagCursor },
        { ax:  1, ay:  1, cur: Qt.SizeFDiagCursor }
    ]

    function componentForType(wType: string): Component {
        switch (wType) {
            case "photo":         return photoComp;
            case "screentime":    return stComp;
            case "month":         return monthComp;
            case "today":         return todayComp;
            case "reminders":     return remComp;
            case "activity":      return actComp;
            case "analog":        return analogComp;
            case "dualclock":     return dualComp;
            case "dualanalog":    return dualAnaComp;
            case "calpack":       return calPackComp;
            case "batpack":       return batPackComp;
            case "clockpack":     return clockPackComp;
            case "digitalpack":   return digitalPackComp;
            case "stpack":        return stPackComp;
            case "gamespack":     return gamesPackComp;
            case "musicpack":     return musicPackComp;
            case "weatherpack":   return weatherPackComp;
            case "calcpack":      return calcPackComp;
            case "telpack":       return telPackComp;
            case "githubpack":    return githubPackComp;
            case "skillspack":    return skillsPackComp;
            case "m3batpack":     return m3BatPackComp;
            case "m3calpack":     return m3CalPackComp;
            case "m3musicpack":   return m3MusicPackComp;
            case "m3shapespack":  return m3ShapesPackComp;
            case "m3stpack":      return m3StPackComp;
            case "m3weatherpack": return m3WeatherPackComp;
            case "custom_json":   return customJsonComp;
            case "custom_qml":    return customQmlComp;
            default:              return batComp;
        }
    }

    function reloadAll(): void {
        cfgProc.running = false; cfgProc.running = true;
        devProc.running = false; devProc.running = true;
        remGetProc.running = false; remGetProc.running = true;
    }

    function persistWidgets(): void {
        saveDebounce.restart();
    }

    function persistReminders(items): void {
        scope.reminders = items;
        remSaveDebounce.restart();
    }

    Timer {
        id: saveDebounce
        interval: 150
        onTriggered: {
            if (saveProc.running) { restart(); return; }
            saveProc.pendingStdin = JSON.stringify({ editMode: scope.editMode, widgets: scope.widgets });
            saveProc.running = true;
        }
    }

    Timer {
        id: remSaveDebounce
        interval: 150
        onTriggered: {
            if (remSaveProc.running) { restart(); return; }
            remSaveProc.pendingStdin = JSON.stringify(scope.reminders);
            remSaveProc.running = true;
        }
    }

    function addReminder(title: string, timeStr: string): void {
        if (!title.trim()) return;
        const arr = scope.reminders.slice();
        arr.unshift({ id: "r_" + Date.now(), title: title.trim(), time: timeStr.trim() || "Today", done: false });
        persistReminders(arr);
    }

    function toggleReminder(id: string): void {
        const arr = scope.reminders.map(r => r.id === id ? Object.assign({}, r, { done: !r.done }) : r);
        persistReminders(arr);
    }

    function updateWidgetPos(id: string, nx: real, ny: real): void {
        const arr = scope.widgets.slice();
        for (let i = 0; i < arr.length; i++) {
            if (arr[i].id === id) { arr[i] = Object.assign({}, arr[i], { x: Math.round(nx), y: Math.round(ny) }); break; }
        }
        scope.widgets = arr;
        scope.persistWidgets();
    }

    function updateWidgetImage(id: string, imgPath: string): void {
        const arr = scope.widgets.slice();
        for (let i = 0; i < arr.length; i++) {
            if (arr[i].id === id) { arr[i] = Object.assign({}, arr[i], { imagePath: imgPath }); break; }
        }
        scope.widgets = arr;
        scope.persistWidgets();
    }

    function updateWidgetScale(id: string, ns: real): void {
        const clamped = Math.max(0.5, Math.min(2.0, Math.round(ns * 10) / 10));
        const arr = scope.widgets.slice();
        for (let i = 0; i < arr.length; i++) {
            if (arr[i].id === id) { arr[i] = Object.assign({}, arr[i], { scale: clamped }); break; }
        }
        scope.widgets = arr;
        scope.persistWidgets();
    }

    function removeWidget(id: string): void {
        scope.widgets = scope.widgets.filter(w => w.id !== id);
        scope.persistWidgets();
    }

    function openPhotoPicker(widgetId: string): void {
        scope.pickerTargetId = widgetId;
        imgListProc.running = false;
        imgListProc.running = true;
        scope.pickerOpen = true;
    }

    function widgetSourceQmlPath(wData): string {
        const base = homeDir + "/.config/quickshell/components/Widgets/";
        if (!wData) return base + "DesktopWidgets.qml";
        if (wData.type === "custom_qml" && wData.qmlPath) return wData.qmlPath;
        if (wData.type === "custom_json" && wData.specPath) return wData.specPath;
        return base + (widgetPathMap[wData.type] || "OneUI/BatteryCirclesWidget.qml");
    }

    Component.onCompleted: reloadAll()

    Component.onDestruction: {
        pollTimer.stop();
        saveDebounce.stop();
        remSaveDebounce.stop();
        if (cfgProc.running) cfgProc.running = false;
        if (devProc.running) devProc.running = false;
        if (remGetProc.running) remGetProc.running = false;
        if (imgListProc.running) imgListProc.running = false;
        if (saveProc.running) saveProc.running = false;
        if (remSaveProc.running) remSaveProc.running = false;
    }

    IpcHandler {
        target: "widgets"
        function reload(): void { scope.reloadAll(); }
        function toggleEdit(): void {
            scope.editMode = !scope.editMode;
            scope.persistWidgets();
        }
    }

    Timer {
        id: pollTimer
        interval: 8000
        running: scope.widgets.length > 0
        repeat: true
        onTriggered: { if (!devProc.running) devProc.running = true; }
    }

    Process {
        id: cfgProc
        command: [scope.helperPath, "--get-config"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(this.text);
                    scope.editMode = !!data.editMode;
                    scope.widgets = data.widgets || [];
                } catch (e) {}
            }
        }
    }

    Process {
        id: devProc
        command: [scope.helperPath]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(this.text);
                    scope.devices = data.devices || [];
                    scope.sysStats = data.sys || scope.sysStats;
                    scope.screenData = data.screentime || ({ totalSeconds: 0, apps: [], otherSeconds: 0 });
                } catch (e) {}
            }
        }
    }

    Process {
        id: remGetProc
        command: [scope.helperPath, "--get-reminders"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { scope.reminders = JSON.parse(this.text).reminders || []; } catch (e) {}
            }
        }
    }

    Process {
        id: imgListProc
        command: [scope.helperPath, "--list-images"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { scope.availableImages = JSON.parse(this.text).images || []; } catch (e) {}
            }
        }
    }

    Process {
        id: saveProc
        property string pendingStdin: ""
        command: [scope.helperPath, "--save-config-stdin"]
        stdinEnabled: true
        onRunningChanged: {
            if (running && pendingStdin !== "") {
                write(pendingStdin + "\n");
                pendingStdin = "";
            }
        }
    }

    Process {
        id: remSaveProc
        property string pendingStdin: ""
        command: [scope.helperPath, "--save-reminders-stdin"]
        stdinEnabled: true
        onRunningChanged: {
            if (running && pendingStdin !== "") {
                write(pendingStdin + "\n");
                pendingStdin = "";
            }
        }
    }

    // =========================================================================
    // ЕДИНЫЙ РЕЕСТР 30 КОМПОНЕНТОВ ВИДЖЕТОВ (ОБЩИЙ ДЛЯ DESKTOP И EDIT MODE)
    // =========================================================================
    Component {
        id: batComp
        BatteryCirclesWidget {
            readonly property var h: parent
            readonly property var d: (h && h.wData) ? h.wData : ({})
            devices: scope.devices
            sizeMode: d.size || "2x2"
            styleMode: d.styleMode || "auto"
            surfaceOpacity: d.opacity !== undefined ? d.opacity : 0.92
            border.width: (h && h.isEdit) ? 2 : 0
            border.color: Theme.accentPrimary
        }
    }
    Component {
        id: photoComp
        PhotoWidget {
            readonly property var h: parent
            readonly property var d: (h && h.wData) ? h.wData : ({})
            sizeMode: d.size || "2x2"
            styleMode: d.styleMode || "auto"
            surfaceOpacity: d.opacity !== undefined ? d.opacity : 0.92
            imagePath: d.imagePath || ""
        }
    }
    Component {
        id: stComp
        ScreenTimeWidget {
            readonly property var h: parent
            readonly property var d: (h && h.wData) ? h.wData : ({})
            sizeMode: d.size || "2x2"
            styleMode: d.styleMode || "auto"
            surfaceOpacity: d.opacity !== undefined ? d.opacity : 0.92
            screenData: scope.screenData
        }
    }
    Component {
        id: monthComp
        MonthCalendarWidget {
            readonly property var h: parent
            readonly property var d: (h && h.wData) ? h.wData : ({})
            sizeMode: d.size || "2x2"
            styleMode: d.styleMode || "auto"
            surfaceOpacity: d.opacity !== undefined ? d.opacity : 0.92
        }
    }
    Component {
        id: todayComp
        TodayCalendarWidget {
            readonly property var h: parent
            readonly property var d: (h && h.wData) ? h.wData : ({})
            sizeMode: d.size || "2x2"
            styleMode: d.styleMode || "auto"
            surfaceOpacity: d.opacity !== undefined ? d.opacity : 0.92
            reminders: scope.reminders
            onAddRequested: if (!(h && h.isEdit)) scope.addModalOpen = true
        }
    }
    Component {
        id: remComp
        RemindersWidget {
            readonly property var h: parent
            readonly property var d: (h && h.wData) ? h.wData : ({})
            sizeMode: d.size || "2x2"
            styleMode: d.styleMode || "auto"
            surfaceOpacity: d.opacity !== undefined ? d.opacity : 0.92
            reminders: scope.reminders
            onAddRequested: if (!(h && h.isEdit)) scope.addModalOpen = true
            onToggleDone: (rid) => { if (!(h && h.isEdit)) scope.toggleReminder(rid); }
        }
    }
    Component {
        id: actComp
        ActivityWidget {
            readonly property var h: parent
            readonly property var d: (h && h.wData) ? h.wData : ({})
            sizeMode: d.size || "2x2"
            styleMode: d.styleMode || "auto"
            surfaceOpacity: d.opacity !== undefined ? d.opacity : 0.92
        }
    }
    Component {
        id: analogComp
        AnalogClockWidget {
            readonly property var h: parent
            readonly property var d: (h && h.wData) ? h.wData : ({})
            sizeMode: d.size || "2x2"
            styleMode: d.styleMode || "auto"
            surfaceOpacity: d.opacity !== undefined ? d.opacity : 0.92
        }
    }
    Component {
        id: dualComp
        DualClockWidget {
            readonly property var h: parent
            readonly property var d: (h && h.wData) ? h.wData : ({})
            sizeMode: d.size || "4x2"
            styleMode: d.styleMode || "auto"
            surfaceOpacity: d.opacity !== undefined ? d.opacity : 0.94
        }
    }
    Component {
        id: dualAnaComp
        DualAnalogWidget {
            readonly property var h: parent
            readonly property var d: (h && h.wData) ? h.wData : ({})
            styleMode: d.styleMode || "auto"
            surfaceOpacity: d.opacity !== undefined ? d.opacity : 0.94
        }
    }
    Component {
        id: batPackComp
        BatteryPackWidget {
            readonly property var h: parent
            readonly property var d: (h && h.wData) ? h.wData : ({})
            variant: d.size || "bat_prog"
            styleMode: d.styleMode || "auto"
            surfaceOpacity: d.opacity !== undefined ? d.opacity : 0.92
            devices: scope.devices
            sysStats: scope.sysStats
        }
    }
    Component {
        id: clockPackComp
        ClockPackWidget {
            readonly property var h: parent
            readonly property var d: (h && h.wData) ? h.wData : ({})
            variant: d.style || d.size || "analog_day"
            styleMode: d.styleMode || "auto"
            surfaceOpacity: d.opacity !== undefined ? d.opacity : 0.92
            devices: scope.devices
        }
    }
    Component {
        id: digitalPackComp
        DigitalClockPackWidget {
            readonly property var h: parent
            readonly property var d: (h && h.wData) ? h.wData : ({})
            sizeMode: d.size || "2x2"
            variant: d.style || "digital_red"
            styleMode: d.styleMode || "auto"
            surfaceOpacity: d.opacity !== undefined ? d.opacity : 0.92
        }
    }
    Component {
        id: stPackComp
        ScreenTimePackWidget {
            readonly property var h: parent
            readonly property var d: (h && h.wData) ? h.wData : ({})
            variant: d.size || "st_bar"
            styleMode: d.styleMode || "auto"
            surfaceOpacity: d.opacity !== undefined ? d.opacity : 0.92
            screenData: scope.screenData
        }
    }
    Component {
        id: gamesPackComp
        GamesPackWidget {
            readonly property var h: parent
            readonly property var d: (h && h.wData) ? h.wData : ({})
            variant: d.size || "ttt_ai"
            styleMode: d.styleMode || "auto"
            surfaceOpacity: d.opacity !== undefined ? d.opacity : 0.92
        }
    }
    Component {
        id: musicPackComp
        MusicPackWidget {
            readonly property var h: parent
            readonly property var d: (h && h.wData) ? h.wData : ({})
            variant: d.size || "music_player"
            styleMode: d.styleMode || "auto"
            surfaceOpacity: d.opacity !== undefined ? d.opacity : 0.92
        }
    }
    Component {
        id: weatherPackComp
        WeatherPackWidget {
            readonly property var h: parent
            readonly property var d: (h && h.wData) ? h.wData : ({})
            variant: d.size || "w_location"
            styleMode: d.styleMode || "auto"
            surfaceOpacity: d.opacity !== undefined ? d.opacity : 0.92
        }
    }
    Component {
        id: calcPackComp
        CalculatorPackWidget {
            readonly property var h: parent
            readonly property var d: (h && h.wData) ? h.wData : ({})
            variant: d.size || "calc_1"
            styleMode: d.styleMode || "auto"
            surfaceOpacity: d.opacity !== undefined ? d.opacity : 0.92
        }
    }
    Component {
        id: telPackComp
        TelemetryPackWidget {
            readonly property var h: parent
            readonly property var d: (h && h.wData) ? h.wData : ({})
            variant: d.size || "tel_mem_1x1"
            styleMode: d.styleMode || "auto"
            surfaceOpacity: d.opacity !== undefined ? d.opacity : 0.92
            sysStats: scope.sysStats
        }
    }
    Component {
        id: githubPackComp
        GitHubPackWidget {
            readonly property var h: parent
            readonly property var d: (h && h.wData) ? h.wData : ({})
            variant: d.size || "gh_overview"
            styleMode: d.styleMode || "auto"
            surfaceOpacity: d.opacity !== undefined ? d.opacity : 0.92
        }
    }
    Component {
        id: skillsPackComp
        SkillsPackWidget {
            readonly property var h: parent
            readonly property var d: (h && h.wData) ? h.wData : ({})
            variant: d.size || "sk_cpp"
            styleMode: d.styleMode || "auto"
            surfaceOpacity: d.opacity !== undefined ? d.opacity : 0.92
        }
    }
    Component {
        id: calPackComp
        CalendarPackWidget {
            readonly property var h: parent
            readonly property var d: (h && h.wData) ? h.wData : ({})
            variant: d.size || "date_big"
            styleMode: d.styleMode || "auto"
            surfaceOpacity: d.opacity !== undefined ? d.opacity : 0.94
            reminders: scope.reminders
            onAddRequested: if (!(h && h.isEdit)) scope.addModalOpen = true
        }
    }
    Component {
        id: m3BatPackComp
        M3BatteryPackWidget {
            readonly property var h: parent
            readonly property var d: (h && h.wData) ? h.wData : ({})
            variant: d.size || "m3_bat_progress"
            styleMode: d.styleMode || "auto"
            surfaceOpacity: d.opacity !== undefined ? d.opacity : 1.0
            devices: scope.devices
            sysStats: scope.sysStats
        }
    }
    Component {
        id: m3MusicPackComp
        M3MusicPackWidget {
            readonly property var h: parent
            readonly property var d: (h && h.wData) ? h.wData : ({})
            variant: d.size || "m3_music_compact"
            styleMode: d.styleMode || "auto"
            surfaceOpacity: d.opacity !== undefined ? d.opacity : 1.0
        }
    }
    Component {
        id: m3StPackComp
        M3ScreenTimePackWidget {
            readonly property var h: parent
            readonly property var d: (h && h.wData) ? h.wData : ({})
            variant: d.size || "m3_st_bar"
            styleMode: d.styleMode || "auto"
            surfaceOpacity: d.opacity !== undefined ? d.opacity : 1.0
            screenData: scope.screenData
        }
    }
    Component {
        id: m3WeatherPackComp
        M3WeatherPackWidget {
            readonly property var h: parent
            readonly property var d: (h && h.wData) ? h.wData : ({})
            variant: d.size || "m3_w_detailed"
            styleMode: d.styleMode || "auto"
            surfaceOpacity: d.opacity !== undefined ? d.opacity : 1.0
        }
    }
    Component {
        id: m3ShapesPackComp
        M3ShapesPackWidget {
            readonly property var h: parent
            readonly property var d: (h && h.wData) ? h.wData : ({})
            variant: d.size || "m3_shape_hexagon"
            styleMode: d.styleMode || "auto"
            surfaceOpacity: d.opacity !== undefined ? d.opacity : 1.0
            imagePath: d.imagePath || ""
        }
    }
    Component {
        id: m3CalPackComp
        M3CalendarPackWidget {
            readonly property var h: parent
            readonly property var d: (h && h.wData) ? h.wData : ({})
            variant: d.size || "m3_three_date"
            styleMode: d.styleMode || "auto"
            surfaceOpacity: d.opacity !== undefined ? d.opacity : 1.0
        }
    }
    Component {
        id: customJsonComp
        CustomWidgetRenderer {
            readonly property var h: parent
            readonly property var d: (h && h.wData) ? h.wData : ({})
            specPath: d.specPath || ""
            sysStats: scope.sysStats
            surfaceOpacity: d.opacity !== undefined ? d.opacity : 0.94
            allowCommands: !(h && h.isEdit) && !!d.allowCommands
        }
    }
    Component {
        id: customQmlComp
        CustomWidgetRenderer {
            readonly property var h: parent
            readonly property var d: (h && h.wData) ? h.wData : ({})
            qmlFilePath: d.qmlPath || ""
            sysStats: scope.sysStats
            surfaceOpacity: d.opacity !== undefined ? d.opacity : 0.94
        }
    }

    // =========================================================================
    // ЗАКРЕПЛЁННЫЕ ВИДЖЕТЫ НА РАБОЧЕМ СТОЛЕ (Variants)
    // =========================================================================
    Variants {
        model: scope.widgets
        PanelWindow {
            id: pinWin
            required property var modelData
            visible: !scope.editMode
            color: "transparent"
            anchors { top: true; left: true }
            margins.left: modelData.x || 48
            margins.top: modelData.y || 48

            readonly property real wScale: modelData.scale !== undefined ? modelData.scale : 1.0
            readonly property var loadedItem: loader.item
            readonly property real baseW: loadedItem ? loadedItem.implicitWidth : 180
            readonly property real baseH: loadedItem ? loadedItem.implicitHeight : 180
            implicitWidth: Math.round(baseW * wScale)
            implicitHeight: Math.round(baseH * wScale)

            WlrLayershell.namespace: "devx-widget-" + modelData.id
            WlrLayershell.layer: WlrLayer.Bottom
            WlrLayershell.exclusiveZone: -1
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            Loader {
                id: loader
                readonly property var wData: pinWin.modelData
                readonly property bool isEdit: false
                transformOrigin: Item.TopLeft
                scale: pinWin.wScale
                sourceComponent: scope.componentForType(String(pinWin.modelData.type || "battery"))
            }

            MouseArea {
                anchors.fill: parent
                hoverEnabled: false
                enabled: pinWin.modelData.type === "photo" || pinWin.modelData.type === "m3shapespack"
                acceptedButtons: Qt.LeftButton
                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: scope.openPhotoPicker(pinWin.modelData.id)
            }
        }
    }

    // =========================================================================
    // ЛЕНИВЫЕ МОДАЛЬНЫЕ ОКНА (0 Wayland PanelWindow и 0 узлов в покое!)
    // =========================================================================
    Loader {
        active: scope.editMode
        sourceComponent: Component {
            PanelWindow {
                id: editWin
                visible: scope.editMode
                color: Qt.rgba(0, 0, 0, 0.25)
                anchors { top: true; bottom: true; left: true; right: true }
                WlrLayershell.namespace: "devx-widget-edit"
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.exclusiveZone: -1
                WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

                FocusScope {
                    anchors.fill: parent
                    focus: true
                    Keys.onEscapePressed: { scope.editMode = false; scope.persistWidgets(); }
                }

                Rectangle {
                    anchors.top: parent.top
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.topMargin: 24
                    height: 44
                    width: topBarRow.implicitWidth + 28
                    radius: 22
                    color: Qt.alpha(Theme.uiBg, 0.92)
                    border.width: 1
                    border.color: Qt.alpha(Theme.uiText, 0.12)

                    RowLayout {
                        id: topBarRow
                        anchors.centerIn: parent
                        spacing: 14
                        Text {
                            text: "Drag widgets 1:1 · Click × to remove"
                            textFormat: Text.PlainText
                            color: Theme.uiText
                            font.family: "sans-serif"
                            font.pixelSize: 13
                            font.weight: Font.Medium
                        }
                        Rectangle {
                            Layout.preferredHeight: 30
                            Layout.preferredWidth: doneTxt.implicitWidth + 24
                            radius: 15
                            color: Theme.uiAccent
                            Text {
                                id: doneTxt
                                anchors.centerIn: parent
                                text: "Pin All"
                                textFormat: Text.PlainText
                                color: Theme.uiOnAccent
                                font.family: "sans-serif"
                                font.pixelSize: 12
                                font.bold: true
                            }
                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: false
                                cursorShape: Qt.PointingHandCursor
                                onClicked: { scope.editMode = false; scope.persistWidgets(); }
                            }
                        }
                    }
                }

                Repeater {
                    model: scope.widgets
                    delegate: Item {
                        id: dragItem
                        required property var modelData
                        x: modelData.x || 48
                        y: modelData.y || 48
                        readonly property real wScale: modelData.scale !== undefined ? modelData.scale : 1.0
                        readonly property var eLoaded: eLoader.item
                        readonly property real baseW: eLoaded ? eLoaded.implicitWidth : 180
                        readonly property real baseH: eLoaded ? eLoaded.implicitHeight : 180
                        width: Math.round(baseW * wScale)
                        height: Math.round(baseH * wScale)

                        Loader {
                            id: eLoader
                            readonly property var wData: dragItem.modelData
                            readonly property bool isEdit: true
                            transformOrigin: Item.TopLeft
                            scale: dragItem.wScale
                            sourceComponent: scope.componentForType(String(dragItem.modelData.type || "battery"))
                        }

                        HoverHandler { id: wEditHover }

                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: false
                            cursorShape: drag.active ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                            drag.target: dragItem
                            drag.axis: Drag.XAndYAxis
                            drag.minimumX: 0
                            drag.maximumX: Math.max(0, editWin.width - dragItem.width)
                            drag.minimumY: 0
                            drag.maximumY: Math.max(0, editWin.height - dragItem.height)
                            onReleased: scope.updateWidgetPos(dragItem.modelData.id, dragItem.x, dragItem.y)
                        }

                        Canvas {
                            anchors.fill: parent
                            anchors.margins: -6
                            renderStrategy: Canvas.Cooperative
                            layer.enabled: true
                            onWidthChanged: requestPaint()
                            onHeightChanged: requestPaint()
                            onPaint: {
                                const ctx = getContext("2d");
                                ctx.reset();
                                const w = width, h = height, c = 16, r = 10;
                                ctx.strokeStyle = Qt.rgba(1, 1, 1, 0.25);
                                ctx.lineWidth = 1.5;
                                ctx.strokeRect(1, 1, w - 2, h - 2);
                                ctx.strokeStyle = "#ffffff";
                                ctx.lineWidth = 3.5;
                                ctx.lineCap = "round";
                                ctx.beginPath();
                                ctx.moveTo(2, c); ctx.lineTo(2, r); ctx.quadraticCurveTo(2, 2, r, 2); ctx.lineTo(c, 2);
                                ctx.moveTo(w - c, 2); ctx.lineTo(w - r, 2); ctx.quadraticCurveTo(w - 2, 2, w - 2, r); ctx.lineTo(w - 2, c);
                                ctx.moveTo(2, h - c); ctx.lineTo(2, h - r); ctx.quadraticCurveTo(2, h - 2, r, h - 2); ctx.lineTo(c, h - 2);
                                ctx.moveTo(w - c, h - 2); ctx.lineTo(w - r, h - 2); ctx.quadraticCurveTo(w - 2, h - 2, w - 2, h - r); ctx.lineTo(w - 2, h - c);
                                ctx.stroke();
                            }
                        }

                        Repeater {
                            model: scope.cornerHandles
                            delegate: Item {
                                id: cHandle
                                required property var modelData
                                width: 24; height: 24
                                x: modelData.ax < 0 ? -12 : dragItem.width - 12
                                y: modelData.ay < 0 ? -12 : dragItem.height - 12
                                MouseArea {
                                    anchors.fill: parent
                                    hoverEnabled: false
                                    preventStealing: true
                                    cursorShape: cHandle.modelData.cur
                                    property real startX: 0
                                    property real startScale: 1.0
                                    onPressed: (m) => {
                                        startX = mapToItem(editWin.contentItem, m.x, m.y).x;
                                        startScale = dragItem.wScale;
                                    }
                                    onPositionChanged: (m) => {
                                        if (!pressed) return;
                                        const curX = mapToItem(editWin.contentItem, m.x, m.y).x;
                                        const dx = (curX - startX) * cHandle.modelData.ax;
                                        const ns = Math.max(0.5, Math.min(2.0, Math.round((startScale + dx / 160.0) * 20) / 20));
                                        dragItem.width = Math.round(dragItem.baseW * ns);
                                        dragItem.height = Math.round(dragItem.baseH * ns);
                                        eLoader.scale = ns;
                                    }
                                    onReleased: (m) => {
                                        const curX = mapToItem(editWin.contentItem, m.x, m.y).x;
                                        const dx = (curX - startX) * cHandle.modelData.ax;
                                        const ns = Math.max(0.5, Math.min(2.0, Math.round((startScale + dx / 160.0) * 20) / 20));
                                        scope.updateWidgetScale(dragItem.modelData.id, ns);
                                    }
                                }
                            }
                        }

                        Rectangle {
                            width: 24; height: 24; radius: 12
                            anchors.top: parent.top; anchors.right: parent.right; anchors.margins: -8
                            color: "#ef4444"
                            Text { anchors.centerIn: parent; text: "×"; textFormat: Text.PlainText; color: "#ffffff"; font.pixelSize: 14; font.bold: true }
                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: false
                                cursorShape: Qt.PointingHandCursor
                                onClicked: scope.removeWidget(dragItem.modelData.id)
                            }
                        }

                        Rectangle {
                            id: editHoverBar
                            anchors.bottom: parent.top
                            anchors.bottomMargin: 8
                            anchors.horizontalCenter: parent.horizontalCenter
                            z: 45
                            visible: opacity > 0.01
                            opacity: (wEditHover.hovered || barHover.hovered) ? 1.0 : 0.0
                            height: 28
                            width: ehRow.implicitWidth + 12
                            radius: Theme.uiRad(8)
                            color: Qt.alpha(Theme.uiBg, 0.94)
                            border.width: 1
                            border.color: Theme.uiAccent

                            Behavior on opacity {
                                enabled: !Theme.uiPerfMode && !Theme.uiReduceMotion
                                NumberAnimation { duration: 130; easing.type: Easing.OutCubic }
                            }
                            HoverHandler { id: barHover }

                            Row {
                                id: ehRow
                                anchors.centerIn: parent
                                spacing: 4

                                Rectangle {
                                    height: 20; width: ehEdTxt.implicitWidth + 10; radius: Theme.uiRad(5)
                                    color: ehEdM.containsMouse ? Theme.uiAccent : Qt.alpha(Theme.uiAccent, 0.16)
                                    Text { id: ehEdTxt; anchors.centerIn: parent; text: "Править в WidgetEditor"; textFormat: Text.PlainText; color: ehEdM.containsMouse ? Theme.uiOnAccent : Theme.uiAccent; font.family: Theme.uiFontDisplay; font.pixelSize: 10; font.bold: true }
                                    MouseArea {
                                        id: ehEdM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            scope.editMode = false;
                                            scope.persistWidgets();
                                            StudioRouter.openWith("WidgetEditor", dragItem.modelData.specPath || "");
                                        }
                                    }
                                }

                                Rectangle {
                                    height: 20; width: ehCodeTxt.implicitWidth + 10; radius: Theme.uiRad(5)
                                    color: ehCodeM.containsMouse ? Theme.uiAccent : Qt.alpha(Theme.uiText, 0.08)
                                    Text { id: ehCodeTxt; anchors.centerIn: parent; text: "Код QML"; textFormat: Text.PlainText; color: ehCodeM.containsMouse ? Theme.uiOnAccent : Theme.uiText; font.family: Theme.uiFontMono; font.pixelSize: 10 }
                                    MouseArea {
                                        id: ehCodeM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            scope.editMode = false;
                                            scope.persistWidgets();
                                            EditorService.openFile(scope.widgetSourceQmlPath(dragItem.modelData), 0);
                                        }
                                    }
                                }

                                Rectangle {
                                    height: 20; width: ehHideTxt.implicitWidth + 10; radius: Theme.uiRad(5)
                                    color: ehHideM.containsMouse ? Theme.uiDanger : Qt.alpha(Theme.uiDanger, 0.16)
                                    Text { id: ehHideTxt; anchors.centerIn: parent; text: "Скрыть"; textFormat: Text.PlainText; color: ehHideM.containsMouse ? "#ffffff" : Theme.uiDanger; font.family: Theme.uiFontDisplay; font.pixelSize: 10; font.bold: true }
                                    MouseArea {
                                        id: ehHideM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onClicked: scope.removeWidget(dragItem.modelData.id)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    Loader {
        active: scope.addModalOpen
        sourceComponent: Component {
            PanelWindow {
                id: addRemWin
                visible: scope.addModalOpen
                color: Qt.rgba(0, 0, 0, 0.45)
                anchors { top: true; bottom: true; left: true; right: true }
                WlrLayershell.namespace: "devx-add-reminder"
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

                MouseArea { anchors.fill: parent; hoverEnabled: false; onClicked: scope.addModalOpen = false }

                Rectangle {
                    anchors.centerIn: parent; width: 400; height: 230; radius: 28
                    color: Qt.alpha(Theme.uiBg, 0.96); border.width: 1; border.color: Qt.alpha(Theme.uiText, 0.1)
                    MouseArea { anchors.fill: parent; hoverEnabled: false }

                    FocusScope {
                        anchors.fill: parent
                        focus: true
                        Keys.onEscapePressed: scope.addModalOpen = false

                        ColumnLayout {
                            anchors.fill: parent; anchors.margins: 20; spacing: 12
                            Text { text: "New Event / Reminder"; textFormat: Text.PlainText; color: Theme.uiText; font.family: "sans-serif"; font.pixelSize: 16; font.bold: true }

                            Rectangle {
                                Layout.fillWidth: true; Layout.preferredHeight: 42; radius: 16; color: Qt.alpha(Theme.uiElevated, 0.8)
                                TextInput {
                                    id: remTitleIn; anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 14
                                    verticalAlignment: TextInput.AlignVCenter; color: Theme.uiText; font.family: "sans-serif"; font.pixelSize: 13; clip: true
                                    Text { visible: remTitleIn.text === ""; anchors.verticalCenter: parent.verticalCenter; text: "Title (e.g. Meeting)..."; textFormat: Text.PlainText; color: Theme.uiTextDim; opacity: 0.6; font.family: "sans-serif"; font.pixelSize: 13 }
                                }
                            }

                            Rectangle {
                                Layout.fillWidth: true; Layout.preferredHeight: 42; radius: 16; color: Qt.alpha(Theme.uiElevated, 0.8)
                                TextInput {
                                    id: remTimeIn; anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 14
                                    verticalAlignment: TextInput.AlignVCenter; color: Theme.uiText; font.family: "sans-serif"; font.pixelSize: 13; clip: true
                                    Text { visible: remTimeIn.text === ""; anchors.verticalCenter: parent.verticalCenter; text: "Time (e.g. Today, 18:00)..."; textFormat: Text.PlainText; color: Theme.uiTextDim; opacity: 0.6; font.family: "sans-serif"; font.pixelSize: 13 }
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true; spacing: 10
                                Item { Layout.fillWidth: true }
                                Rectangle {
                                    Layout.preferredHeight: 36; Layout.preferredWidth: 90; radius: 18; color: Qt.alpha(Theme.uiElevated, 0.8)
                                    Text { anchors.centerIn: parent; text: "Cancel"; textFormat: Text.PlainText; color: Theme.uiTextDim; font.family: "sans-serif"; font.pixelSize: 12 }
                                    MouseArea { anchors.fill: parent; hoverEnabled: false; cursorShape: Qt.PointingHandCursor; onClicked: scope.addModalOpen = false }
                                }
                                Rectangle {
                                    Layout.preferredHeight: 36; Layout.preferredWidth: 120; radius: 18; color: "#4f86f7"
                                    Text { anchors.centerIn: parent; text: "Add"; textFormat: Text.PlainText; color: "#ffffff"; font.family: "sans-serif"; font.pixelSize: 12; font.bold: true }
                                    MouseArea {
                                        anchors.fill: parent; hoverEnabled: false; cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            scope.addReminder(remTitleIn.text, remTimeIn.text);
                                            remTitleIn.text = ""; remTimeIn.text = "";
                                            scope.addModalOpen = false;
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

    Loader {
        active: scope.pickerOpen
        sourceComponent: Component {
            PanelWindow {
                id: photoPickerWin
                visible: scope.pickerOpen
                color: Qt.rgba(0, 0, 0, 0.45)
                anchors { top: true; bottom: true; left: true; right: true }
                WlrLayershell.namespace: "devx-photo-picker"
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

                MouseArea { anchors.fill: parent; hoverEnabled: false; onClicked: scope.pickerOpen = false }

                Rectangle {
                    anchors.centerIn: parent; width: 560; height: 460; radius: 28
                    color: Qt.alpha(Theme.uiBg, 0.95); border.width: 1; border.color: Qt.alpha(Theme.uiText, 0.1)
                    MouseArea { anchors.fill: parent; hoverEnabled: false }

                    FocusScope {
                        anchors.fill: parent
                        focus: true
                        Keys.onEscapePressed: scope.pickerOpen = false

                        ColumnLayout {
                            anchors.fill: parent; anchors.margins: 20; spacing: 14
                            RowLayout {
                                Layout.fillWidth: true
                                ColumnLayout {
                                    spacing: 2
                                    Text { text: "Choose Photo"; textFormat: Text.PlainText; color: Theme.uiText; font.family: "sans-serif"; font.pixelSize: 18; font.bold: true }
                                    Text { text: "~/Downloads & ~/Pictures"; textFormat: Text.PlainText; color: Theme.uiTextDim; font.family: "sans-serif"; font.pixelSize: 11 }
                                }
                                Item { Layout.fillWidth: true }
                                Rectangle {
                                    Layout.preferredHeight: 32; Layout.preferredWidth: 72; radius: 16; color: Qt.alpha(Theme.uiElevated, 0.8)
                                    Text { anchors.centerIn: parent; text: "Clear"; textFormat: Text.PlainText; color: Theme.uiTextDim; font.family: "sans-serif"; font.pixelSize: 12 }
                                    MouseArea { anchors.fill: parent; hoverEnabled: false; cursorShape: Qt.PointingHandCursor; onClicked: { scope.updateWidgetImage(scope.pickerTargetId, ""); scope.pickerOpen = false; } }
                                }
                                Rectangle {
                                    Layout.preferredWidth: 34; Layout.preferredHeight: 34; radius: 17; color: Qt.alpha(Theme.uiElevated, 0.8)
                                    Text { anchors.centerIn: parent; text: "×"; textFormat: Text.PlainText; color: Theme.uiText; font.pixelSize: 16 }
                                    MouseArea { anchors.fill: parent; hoverEnabled: false; cursorShape: Qt.PointingHandCursor; onClicked: scope.pickerOpen = false }
                                }
                            }

                            GridView {
                                Layout.fillWidth: true; Layout.fillHeight: true
                                cellWidth: 128; cellHeight: 128; clip: true
                                reuseItems: true
                                pixelAligned: true
                                cacheBuffer: 260
                                boundsBehavior: Flickable.StopAtBounds
                                model: scope.availableImages
                                delegate: Item {
                                    id: photoTile
                                    required property var modelData
                                    width: 124; height: 124
                                    Rectangle {
                                        anchors.fill: parent; anchors.margins: 4; radius: 18; color: Qt.alpha(Theme.uiElevated, 0.6); clip: true
                                        Image {
                                            anchors.fill: parent
                                            source: "file://" + photoTile.modelData.path
                                            fillMode: Image.PreserveAspectCrop
                                            asynchronous: true
                                            cache: true
                                            sourceSize: Qt.size(160, 160)
                                        }
                                        Rectangle {
                                            anchors.bottom: parent.bottom; anchors.left: parent.left; anchors.right: parent.right; height: 24; color: Qt.rgba(0, 0, 0, 0.55)
                                            Text {
                                                anchors.centerIn: parent; width: parent.width - 10
                                                elide: Text.ElideRight; horizontalAlignment: Text.AlignHCenter
                                                text: photoTile.modelData.name
                                                textFormat: Text.PlainText
                                                color: "#ffffff"; font.family: "sans-serif"; font.pixelSize: 10
                                            }
                                        }
                                        MouseArea {
                                            anchors.fill: parent; hoverEnabled: false; cursorShape: Qt.PointingHandCursor
                                            onClicked: { scope.updateWidgetImage(scope.pickerTargetId, photoTile.modelData.path); scope.pickerOpen = false; }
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
