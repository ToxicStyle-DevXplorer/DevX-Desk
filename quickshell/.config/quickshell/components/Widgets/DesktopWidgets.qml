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
    property var sysStats: ({ memUsed: 6.5, memTotal: 16.0, memPct: 40, diskUsed: 90.1, diskTotal: 256.0, diskPct: 35 })
    property var screenData: ({ totalSeconds: 0, apps: [], otherSeconds: 0 })
    property var widgets: []
    property var reminders: []
    property bool editMode: false

    property bool pickerOpen: false
    property string pickerTargetId: ""
    property var availableImages: []

    property bool addModalOpen: false

    readonly property string scriptPath: Quickshell.env("HOME") + "/.config/quickshell/scripts/widgets_devices.py"

    function reloadAll() {
        cfgProc.running = false; cfgProc.running = true
        devProc.running = false; devProc.running = true
        remGetProc.running = false; remGetProc.running = true
    }

    function persistWidgets() {
        saveDebounce.restart()
    }

    function persistReminders(items) {
        scope.reminders = items
        remSaveDebounce.restart()
    }

    Timer {
        id: saveDebounce; interval: 150
        onTriggered: {
            if (saveProc.running) { restart(); return }
            saveProc.pendingStdin = JSON.stringify({ editMode: scope.editMode, widgets: scope.widgets })
            saveProc.command = ["python3", scope.scriptPath, "--save-config", "-"]
            saveProc.running = true
        }
    }
    Timer {
        id: remSaveDebounce; interval: 150
        onTriggered: {
            if (remSaveProc.running) { restart(); return }
            remSaveProc.pendingStdin = JSON.stringify(scope.reminders)
            remSaveProc.command = ["python3", scope.scriptPath, "--save-reminders", "-"]
            remSaveProc.running = true
        }
    }

    function addReminder(title, timeStr) {
        if (!title.trim()) return
        let arr = scope.reminders.slice()
        arr.unshift({ id: "r_" + Date.now(), title: title.trim(), time: timeStr.trim() || "Today", done: false })
        persistReminders(arr)
    }

    function toggleReminder(id) {
        let arr = scope.reminders.map(r => r.id === id ? Object.assign({}, r, { done: !r.done }) : r)
        persistReminders(arr)
    }

    function updateWidgetPos(id, nx, ny) {
        let arr = scope.widgets.slice()
        for (let i = 0; i < arr.length; i++) {
            if (arr[i].id === id) { arr[i] = Object.assign({}, arr[i], { x: Math.round(nx), y: Math.round(ny) }); break }
        }
        scope.widgets = arr; scope.persistWidgets()
    }

    function updateWidgetImage(id, imgPath) {
        let arr = scope.widgets.slice()
        for (let i = 0; i < arr.length; i++) {
            if (arr[i].id === id) { arr[i] = Object.assign({}, arr[i], { imagePath: imgPath }); break }
        }
        scope.widgets = arr; scope.persistWidgets()
    }

    function updateWidgetScale(id, ns) {
        let clamped = Math.max(0.5, Math.min(2.0, Math.round(ns * 10) / 10))
        let arr = scope.widgets.slice()
        for (let i = 0; i < arr.length; i++) {
            if (arr[i].id === id) { arr[i] = Object.assign({}, arr[i], { scale: clamped }); break }
        }
        scope.widgets = arr; scope.persistWidgets()
    }

    function removeWidget(id) {
        scope.widgets = scope.widgets.filter(w => w.id !== id)
        scope.persistWidgets()
    }

    function openPhotoPicker(widgetId) {
        scope.pickerTargetId = widgetId
        imgListProc.running = false; imgListProc.running = true
        scope.pickerOpen = true
    }

    function widgetSourceQmlPath(wData) {
        const base = Quickshell.env("HOME") + "/.config/quickshell/components/Widgets/"
        if (!wData) return base + "DesktopWidgets.qml"
        if (wData.type === "custom_qml" && wData.qmlPath) return wData.qmlPath
        if (wData.type === "custom_json" && wData.specPath) return wData.specPath
        const map = {
            photo: "OneUI/PhotoWidget.qml", screentime: "OneUI/ScreenTimeWidget.qml",
            month: "OneUI/MonthCalendarWidget.qml", today: "OneUI/TodayCalendarWidget.qml",
            reminders: "OneUI/RemindersWidget.qml", activity: "OneUI/ActivityWidget.qml",
            analog: "OneUI/AnalogClockWidget.qml", dualclock: "OneUI/DualClockWidget.qml",
            dualanalog: "OneUI/DualAnalogWidget.qml", calpack: "OneUI/CalendarPackWidget.qml",
            batpack: "OneUI/BatteryPackWidget.qml", clockpack: "OneUI/ClockPackWidget.qml",
            digitalpack: "OneUI/DigitalClockPackWidget.qml", stpack: "OneUI/ScreenTimePackWidget.qml",
            gamespack: "OneUI/GamesPackWidget.qml", musicpack: "OneUI/MusicPackWidget.qml",
            weatherpack: "OneUI/WeatherPackWidget.qml", calcpack: "OneUI/CalculatorPackWidget.qml",
            telpack: "OneUI/TelemetryPackWidget.qml", githubpack: "OneUI/GitHubPackWidget.qml",
            skillspack: "OneUI/SkillsPackWidget.qml",
            m3batpack: "MaterialYou/M3BatteryPackWidget.qml", m3calpack: "MaterialYou/M3CalendarPackWidget.qml",
            m3musicpack: "MaterialYou/M3MusicPackWidget.qml", m3shapespack: "MaterialYou/M3ShapesPackWidget.qml",
            m3stpack: "MaterialYou/M3ScreenTimePackWidget.qml", m3weatherpack: "MaterialYou/M3WeatherPackWidget.qml"
        }
        return base + (map[wData.type] || "OneUI/BatteryCirclesWidget.qml")
    }

    Component.onCompleted: reloadAll()

    IpcHandler {
        target: "widgets"
        function reload(): void { scope.reloadAll() }
        function toggleEdit(): void {
            scope.editMode = !scope.editMode;
            scope.persistWidgets();
        }
    }

    Timer {
        interval: 8000; running: scope.widgets.length > 0; repeat: true
        onTriggered: { if (!devProc.running) devProc.running = true }
    }

    Process {
        id: cfgProc; command: ["python3", scope.scriptPath, "--get-config"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(this.text)
                    scope.editMode = !!data.editMode
                    scope.widgets = data.widgets || []
                } catch (e) {}
            }
        }
    }

    Process {
        id: devProc; command: ["python3", scope.scriptPath]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(this.text)
                    scope.devices = data.devices || []
                    scope.sysStats = data.sys || scope.sysStats
                    scope.screenData = data.screentime || ({ totalSeconds: 0, apps: [], otherSeconds: 0 })
                } catch (e) {}
            }
        }
    }

    Process {
        id: remGetProc; command: ["python3", scope.scriptPath, "--get-reminders"]
        stdout: StdioCollector {
            onStreamFinished: { try { scope.reminders = JSON.parse(this.text).reminders || [] } catch (e) {} }
        }
    }

    Process {
        id: imgListProc; command: ["python3", scope.scriptPath, "--list-images"]
        stdout: StdioCollector {
            onStreamFinished: { try { scope.availableImages = JSON.parse(this.text).images || [] } catch (e) {} }
        }
    }

    Process {
        id: saveProc
        property string pendingStdin: ""
        stdinEnabled: true
        onStarted: { if (pendingStdin !== "") { write(pendingStdin + "\n"); pendingStdin = "" } }
    }
    Process {
        id: remSaveProc
        property string pendingStdin: ""
        stdinEnabled: true
        onStarted: { if (pendingStdin !== "") { write(pendingStdin + "\n"); pendingStdin = "" } }
    }

    // Закреплённые виджеты (Variants)
    Variants {
        model: scope.widgets
        PanelWindow {
            required property var modelData
            visible: !scope.editMode
            color: "transparent"
            anchors { top: true; left: true }
            margins.left: modelData.x || 48
            margins.top: modelData.y || 48

            readonly property real wScale: modelData.scale !== undefined ? modelData.scale : 1.0
            readonly property real baseW: loader.item ? loader.item.implicitWidth : 180
            readonly property real baseH: loader.item ? loader.item.implicitHeight : 180
            implicitWidth: Math.round(baseW * wScale)
            implicitHeight: Math.round(baseH * wScale)

            WlrLayershell.namespace: "devx-widget-" + modelData.id
            WlrLayershell.layer: WlrLayer.Bottom
            WlrLayershell.exclusiveZone: -1
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            Loader {
                id: loader
                transformOrigin: Item.TopLeft
                scale: wScale
                sourceComponent: {
                    switch (modelData.type) {
                        case "photo":      return photoComp
                        case "screentime": return stComp
                        case "month":      return monthComp
                        case "today":      return todayComp
                        case "reminders":  return remComp
                        case "activity":   return actComp
                        case "analog":     return analogComp
                        case "dualclock":  return dualComp
                        case "dualanalog": return dualAnaComp
                        case "calpack":    return calPackComp
                        case "batpack":    return batPackComp
                        case "clockpack":  return clockPackComp
                        case "digitalpack": return digitalPackComp
                        case "stpack":      return stPackComp
                        case "gamespack":   return gamesPackComp
                        case "musicpack":   return musicPackComp
                        case "weatherpack": return weatherPackComp
                        case "calcpack":    return calcPackComp
                        case "telpack":     return telPackComp
                        case "githubpack":  return githubPackComp
                        case "skillspack":  return skillsPackComp
                        
                                    case "m3batpack": return m3BatPackComp;
                                    case "m3calpack": return m3CalPackComp;
                                    case "m3musicpack": return m3MusicPackComp;
                                    case "m3shapespack": return m3ShapesPackComp;
                                    case "m3stpack": return m3StPackComp;
                                    case "m3weatherpack": return m3WeatherPackComp;
                                    case "custom_json": return customJsonComp;
                                    case "custom_qml": return customQmlComp;
                                    default:           return batComp
                    }
                }
            }
            Component { id: batComp; BatteryCirclesWidget { devices: scope.devices; sizeMode: modelData.size || "2x2"; styleMode: modelData.styleMode || "auto"; surfaceOpacity: modelData.opacity !== undefined ? modelData.opacity : 0.92 } }
            Component { id: photoComp; PhotoWidget { sizeMode: modelData.size || "2x2"; styleMode: modelData.styleMode || "auto"; surfaceOpacity: modelData.opacity !== undefined ? modelData.opacity : 0.92; imagePath: modelData.imagePath || "" } }
            Component { id: stComp; ScreenTimeWidget { sizeMode: modelData.size || "2x2"; styleMode: modelData.styleMode || "auto"; surfaceOpacity: modelData.opacity !== undefined ? modelData.opacity : 0.92; screenData: scope.screenData } }
            Component { id: monthComp; MonthCalendarWidget { sizeMode: modelData.size || "2x2"; styleMode: modelData.styleMode || "auto"; surfaceOpacity: modelData.opacity !== undefined ? modelData.opacity : 0.92 } }
            Component {
                id: todayComp
                TodayCalendarWidget {
                    sizeMode: modelData.size || "2x2"; styleMode: modelData.styleMode || "auto"; surfaceOpacity: modelData.opacity !== undefined ? modelData.opacity : 0.92
                    reminders: scope.reminders
                    onAddRequested: scope.addModalOpen = true
                }
            }
            Component {
                id: remComp
                RemindersWidget {
                    sizeMode: modelData.size || "2x2"; styleMode: modelData.styleMode || "auto"; surfaceOpacity: modelData.opacity !== undefined ? modelData.opacity : 0.92
                    reminders: scope.reminders
                    onAddRequested: scope.addModalOpen = true
                    onToggleDone: (rid) => scope.toggleReminder(rid)
                }
            }
            Component { id: actComp; ActivityWidget { sizeMode: modelData.size || "2x2"; styleMode: modelData.styleMode || "auto"; surfaceOpacity: modelData.opacity !== undefined ? modelData.opacity : 0.92 } }
            Component { id: analogComp; AnalogClockWidget { sizeMode: modelData.size || "2x2"; styleMode: modelData.styleMode || "auto"; surfaceOpacity: modelData.opacity !== undefined ? modelData.opacity : 0.92 } }
            Component { id: dualComp; DualClockWidget { sizeMode: modelData.size || "4x2"; styleMode: modelData.styleMode || "auto"; surfaceOpacity: modelData.opacity !== undefined ? modelData.opacity : 0.94 } }
            Component { id: dualAnaComp; DualAnalogWidget { styleMode: modelData.styleMode || "auto"; surfaceOpacity: modelData.opacity !== undefined ? modelData.opacity : 0.94 } }
            Component { id: batPackComp; BatteryPackWidget { variant: modelData.size || "bat_prog"; styleMode: modelData.styleMode || "auto"; surfaceOpacity: modelData.opacity !== undefined ? modelData.opacity : 0.92; devices: scope.devices; sysStats: scope.sysStats } }
            Component { id: clockPackComp; ClockPackWidget { variant: modelData.style || modelData.size || "analog_day"; styleMode: modelData.styleMode || "auto"; surfaceOpacity: modelData.opacity !== undefined ? modelData.opacity : 0.92; devices: scope.devices } }
            Component { id: digitalPackComp; DigitalClockPackWidget { sizeMode: modelData.size || "2x2"; variant: modelData.style || "digital_red"; styleMode: modelData.styleMode || "auto"; surfaceOpacity: modelData.opacity !== undefined ? modelData.opacity : 0.92 } }
            Component { id: stPackComp; ScreenTimePackWidget { variant: modelData.size || "st_bar"; styleMode: modelData.styleMode || "auto"; surfaceOpacity: modelData.opacity !== undefined ? modelData.opacity : 0.92; screenData: scope.screenData } }
            Component { id: gamesPackComp; GamesPackWidget { variant: modelData.size || "ttt_ai"; styleMode: modelData.styleMode || "auto"; surfaceOpacity: modelData.opacity !== undefined ? modelData.opacity : 0.92 } }
            Component { id: musicPackComp; MusicPackWidget { variant: modelData.size || "music_player"; styleMode: modelData.styleMode || "auto"; surfaceOpacity: modelData.opacity !== undefined ? modelData.opacity : 0.92 } }
            Component { id: weatherPackComp; WeatherPackWidget { variant: modelData.size || "w_location"; styleMode: modelData.styleMode || "auto"; surfaceOpacity: modelData.opacity !== undefined ? modelData.opacity : 0.92 } }
            Component { id: calcPackComp; CalculatorPackWidget { variant: modelData.size || "calc_1"; styleMode: modelData.styleMode || "auto"; surfaceOpacity: modelData.opacity !== undefined ? modelData.opacity : 0.92 } }
            Component { id: telPackComp; TelemetryPackWidget { variant: modelData.size || "tel_mem_1x1"; styleMode: modelData.styleMode || "auto"; surfaceOpacity: modelData.opacity !== undefined ? modelData.opacity : 0.92; sysStats: scope.sysStats } }
            Component { id: githubPackComp; GitHubPackWidget { variant: modelData.size || "gh_overview"; styleMode: modelData.styleMode || "auto"; surfaceOpacity: modelData.opacity !== undefined ? modelData.opacity : 0.92 } }
            Component { id: skillsPackComp; SkillsPackWidget { variant: modelData.size || "sk_cpp"; styleMode: modelData.styleMode || "auto"; surfaceOpacity: modelData.opacity !== undefined ? modelData.opacity : 0.92 } }
            Component { id: m3BatPackComp; M3BatteryPackWidget { variant: modelData.size || "m3_bat_progress"; styleMode: modelData.styleMode || "auto"; surfaceOpacity: modelData.opacity !== undefined ? modelData.opacity : 1.0 } }
            Component { id: m3MusicPackComp; M3MusicPackWidget { variant: modelData.size || "m3_music_compact"; styleMode: modelData.styleMode || "auto"; surfaceOpacity: modelData.opacity !== undefined ? modelData.opacity : 1.0 } }
            Component { id: m3StPackComp; M3ScreenTimePackWidget { variant: modelData.size || "m3_st_bar"; styleMode: modelData.styleMode || "auto"; surfaceOpacity: modelData.opacity !== undefined ? modelData.opacity : 1.0; screenData: scope.screenData } }
            Component { id: m3WeatherPackComp; M3WeatherPackWidget { variant: modelData.size || "m3_w_detailed"; styleMode: modelData.styleMode || "auto"; surfaceOpacity: modelData.opacity !== undefined ? modelData.opacity : 1.0 } }
            Component { id: m3ShapesPackComp; M3ShapesPackWidget { variant: modelData.size || "m3_shape_hexagon"; styleMode: modelData.styleMode || "auto"; surfaceOpacity: modelData.opacity !== undefined ? modelData.opacity : 1.0; imagePath: modelData.imagePath || "" } }
            Component { id: m3CalPackComp; M3CalendarPackWidget { variant: modelData.size || "m3_three_date"; styleMode: modelData.styleMode || "auto"; surfaceOpacity: modelData.opacity !== undefined ? modelData.opacity : 1.0 } }
    Component { id: calPackComp; CalendarPackWidget { variant: modelData.size || "date_big"; styleMode: modelData.styleMode || "auto"; surfaceOpacity: modelData.opacity !== undefined ? modelData.opacity : 0.94; reminders: scope.reminders; onAddRequested: scope.addModalOpen = true } }
            Component { id: customJsonComp; CustomWidgetRenderer { specPath: modelData.specPath || ""; sysStats: scope.sysStats; surfaceOpacity: modelData.opacity !== undefined ? modelData.opacity : 0.94; allowCommands: !!modelData.allowCommands } }
            Component { id: customQmlComp; CustomWidgetRenderer { qmlFilePath: modelData.qmlPath || ""; sysStats: scope.sysStats; surfaceOpacity: modelData.opacity !== undefined ? modelData.opacity : 0.94 } }

            MouseArea {
                anchors.fill: parent
                enabled: modelData.type === "photo" || modelData.type === "m3shapespack"
                acceptedButtons: Qt.LeftButton
                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: scope.openPhotoPicker(modelData.id)
            }
        }
    }

    // Режим редактирования 1:1
    PanelWindow {
        id: editWin
        visible: scope.editMode
        color: Qt.rgba(0, 0, 0, 0.25)
        anchors { top: true; bottom: true; left: true; right: true }
        WlrLayershell.namespace: "devx-widget-edit"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.exclusiveZone: -1
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

        Rectangle {
            anchors.top: parent.top; anchors.horizontalCenter: parent.horizontalCenter; anchors.topMargin: 24
            height: 44; width: topBarRow.implicitWidth + 28; radius: 22
            color: Qt.alpha(Theme.uiBg, 0.92); border.width: 1; border.color: Qt.alpha(Theme.uiText, 0.12)
            RowLayout {
                id: topBarRow; anchors.centerIn: parent; spacing: 14
                Text { text: "Drag widgets 1:1 · Click × to remove"; color: Theme.uiText; font.family: "sans-serif"; font.pixelSize: 13; font.weight: Font.Medium }
                Rectangle {
                    height: 30; width: doneTxt.implicitWidth + 24; radius: 15; color: Theme.uiAccent
                    Text { id: doneTxt; anchors.centerIn: parent; text: "Pin All"; color: Theme.uiOnAccent; font.family: "sans-serif"; font.pixelSize: 12; font.bold: true }
                    MouseArea { anchors.fill: parent; onClicked: { scope.editMode = false; scope.persistWidgets() } }
                }
            }
        }

        Repeater {
            model: scope.editMode ? scope.widgets : []
            delegate: Item {
                id: dragItem
                required property var modelData
                x: modelData.x || 48; y: modelData.y || 48
                readonly property real wScale: modelData.scale !== undefined ? modelData.scale : 1.0
                readonly property real baseW: eLoader.item ? eLoader.item.implicitWidth : 180
                readonly property real baseH: eLoader.item ? eLoader.item.implicitHeight : 180
                width: Math.round(baseW * wScale)
                height: Math.round(baseH * wScale)

                Loader {
                    id: eLoader
                    transformOrigin: Item.TopLeft
                    scale: dragItem.wScale
                    sourceComponent: {
                        switch (modelData.type) {
                            case "photo":      return ePhotoComp
                            case "screentime": return eStComp
                            case "month":      return eMonthComp
                            case "today":      return eTodayComp
                            case "reminders":  return eRemComp
                            case "activity":   return eActComp
                            case "analog":     return eAnalogComp
                            case "dualclock":  return eDualComp
                            case "dualanalog": return eDualAnaComp
                            case "calpack":    return eCalPackComp
                            case "batpack":    return eBatPackComp
                            case "clockpack":  return eClockPackComp
                            case "digitalpack": return eDigitalPackComp
                            case "stpack":      return eStPackComp
                            case "gamespack":   return eGamesPackComp
                            case "musicpack":   return eMusicPackComp
                            case "weatherpack": return eWeatherPackComp
                            case "calcpack":    return eCalcPackComp
                            case "telpack":     return eTelPackComp
                            case "githubpack":  return eGithubPackComp
                            case "skillspack":  return eSkillsPackComp
                            
                                    case "m3batpack": return eM3BatPackComp;
                                    case "m3calpack": return eM3CalPackComp;
                            case "m3musicpack": return eM3MusicPackComp;
                            case "m3shapespack": return eM3ShapesPackComp;
                            case "m3stpack": return eM3StPackComp;
                            case "m3weatherpack": return eM3WeatherPackComp;
                            case "custom_json": return eCustomJsonComp;
                            case "custom_qml": return eCustomQmlComp;
                            default:           return eBatComp
                        }
                    }
                }
                Component { id: eBatComp; BatteryCirclesWidget { devices: scope.devices; sizeMode: modelData.size || "2x2"; styleMode: modelData.styleMode || "auto"; surfaceOpacity: modelData.opacity !== undefined ? modelData.opacity : 0.92; border.width: 2; border.color: Theme.accentPrimary } }
                Component { id: ePhotoComp; PhotoWidget { sizeMode: modelData.size || "2x2"; styleMode: modelData.styleMode || "auto"; surfaceOpacity: modelData.opacity !== undefined ? modelData.opacity : 0.92; imagePath: modelData.imagePath || "" } }
                Component { id: eStComp; ScreenTimeWidget { sizeMode: modelData.size || "2x2"; styleMode: modelData.styleMode || "auto"; surfaceOpacity: modelData.opacity !== undefined ? modelData.opacity : 0.92; screenData: scope.screenData } }
                Component { id: eMonthComp; MonthCalendarWidget { sizeMode: modelData.size || "2x2"; styleMode: modelData.styleMode || "auto"; surfaceOpacity: modelData.opacity !== undefined ? modelData.opacity : 0.92 } }
                Component { id: eTodayComp; TodayCalendarWidget { sizeMode: modelData.size || "2x2"; styleMode: modelData.styleMode || "auto"; surfaceOpacity: modelData.opacity !== undefined ? modelData.opacity : 0.92; reminders: scope.reminders } }
                Component { id: eRemComp; RemindersWidget { sizeMode: modelData.size || "2x2"; styleMode: modelData.styleMode || "auto"; surfaceOpacity: modelData.opacity !== undefined ? modelData.opacity : 0.92; reminders: scope.reminders } }
                Component { id: eActComp; ActivityWidget { sizeMode: modelData.size || "2x2"; styleMode: modelData.styleMode || "auto"; surfaceOpacity: modelData.opacity !== undefined ? modelData.opacity : 0.92 } }
                Component { id: eAnalogComp; AnalogClockWidget { sizeMode: modelData.size || "2x2"; styleMode: modelData.styleMode || "auto"; surfaceOpacity: modelData.opacity !== undefined ? modelData.opacity : 0.92 } }
                Component { id: eDualComp; DualClockWidget { sizeMode: modelData.size || "4x2"; styleMode: modelData.styleMode || "auto"; surfaceOpacity: modelData.opacity !== undefined ? modelData.opacity : 0.94 } }
                Component { id: eDualAnaComp; DualAnalogWidget { styleMode: modelData.styleMode || "auto"; surfaceOpacity: modelData.opacity !== undefined ? modelData.opacity : 0.94 } }
                Component { id: eBatPackComp; BatteryPackWidget { variant: modelData.size || "bat_prog"; styleMode: modelData.styleMode || "auto"; surfaceOpacity: modelData.opacity !== undefined ? modelData.opacity : 0.92; devices: scope.devices; sysStats: scope.sysStats } }
                Component { id: eClockPackComp; ClockPackWidget { variant: modelData.style || modelData.size || "analog_day"; styleMode: modelData.styleMode || "auto"; surfaceOpacity: modelData.opacity !== undefined ? modelData.opacity : 0.92; devices: scope.devices } }
                Component { id: eDigitalPackComp; DigitalClockPackWidget { sizeMode: modelData.size || "2x2"; variant: modelData.style || "digital_red"; styleMode: modelData.styleMode || "auto"; surfaceOpacity: modelData.opacity !== undefined ? modelData.opacity : 0.92 } }
                Component { id: eStPackComp; ScreenTimePackWidget { variant: modelData.size || "st_bar"; styleMode: modelData.styleMode || "auto"; surfaceOpacity: modelData.opacity !== undefined ? modelData.opacity : 0.92; screenData: scope.screenData } }
                Component { id: eGamesPackComp; GamesPackWidget { variant: modelData.size || "ttt_ai"; styleMode: modelData.styleMode || "auto"; surfaceOpacity: modelData.opacity !== undefined ? modelData.opacity : 0.92 } }
                Component { id: eMusicPackComp; MusicPackWidget { variant: modelData.size || "music_player"; styleMode: modelData.styleMode || "auto"; surfaceOpacity: modelData.opacity !== undefined ? modelData.opacity : 0.92 } }
                Component { id: eWeatherPackComp; WeatherPackWidget { variant: modelData.size || "w_location"; styleMode: modelData.styleMode || "auto"; surfaceOpacity: modelData.opacity !== undefined ? modelData.opacity : 0.92 } }
                Component { id: eCalcPackComp; CalculatorPackWidget { variant: modelData.size || "calc_1"; styleMode: modelData.styleMode || "auto"; surfaceOpacity: modelData.opacity !== undefined ? modelData.opacity : 0.92 } }
                Component { id: eTelPackComp; TelemetryPackWidget { variant: modelData.size || "tel_mem_1x1"; styleMode: modelData.styleMode || "auto"; surfaceOpacity: modelData.opacity !== undefined ? modelData.opacity : 0.92; sysStats: scope.sysStats } }
                Component { id: eGithubPackComp; GitHubPackWidget { variant: modelData.size || "gh_overview"; styleMode: modelData.styleMode || "auto"; surfaceOpacity: modelData.opacity !== undefined ? modelData.opacity : 0.92 } }
                Component { id: eSkillsPackComp; SkillsPackWidget { variant: modelData.size || "sk_cpp"; styleMode: modelData.styleMode || "auto"; surfaceOpacity: modelData.opacity !== undefined ? modelData.opacity : 0.92 } }
                Component { id: eCalPackComp; CalendarPackWidget { variant: modelData.size || "date_big"; styleMode: modelData.styleMode || "auto"; surfaceOpacity: modelData.opacity !== undefined ? modelData.opacity : 0.94; reminders: scope.reminders } }
                Component { id: eM3BatPackComp; M3BatteryPackWidget { variant: modelData.size || "m3_bat_progress"; styleMode: modelData.styleMode || "auto"; surfaceOpacity: modelData.opacity !== undefined ? modelData.opacity : 1.0 } }
                Component { id: eM3MusicPackComp; M3MusicPackWidget { variant: modelData.size || "m3_music_compact"; styleMode: modelData.styleMode || "auto"; surfaceOpacity: modelData.opacity !== undefined ? modelData.opacity : 1.0 } }
                Component { id: eM3StPackComp; M3ScreenTimePackWidget { variant: modelData.size || "m3_st_bar"; styleMode: modelData.styleMode || "auto"; surfaceOpacity: modelData.opacity !== undefined ? modelData.opacity : 1.0; screenData: scope.screenData } }
                Component { id: eM3WeatherPackComp; M3WeatherPackWidget { variant: modelData.size || "m3_w_detailed"; styleMode: modelData.styleMode || "auto"; surfaceOpacity: modelData.opacity !== undefined ? modelData.opacity : 1.0 } }
                Component { id: eM3ShapesPackComp; M3ShapesPackWidget { variant: modelData.size || "m3_shape_hexagon"; styleMode: modelData.styleMode || "auto"; surfaceOpacity: modelData.opacity !== undefined ? modelData.opacity : 1.0; imagePath: modelData.imagePath || "" } }
                Component { id: eM3CalPackComp; M3CalendarPackWidget { variant: modelData.size || "m3_three_date"; styleMode: modelData.styleMode || "auto"; surfaceOpacity: modelData.opacity !== undefined ? modelData.opacity : 1.0 } }
                Component { id: eCustomJsonComp; CustomWidgetRenderer { specPath: modelData.specPath || ""; sysStats: scope.sysStats; surfaceOpacity: modelData.opacity !== undefined ? modelData.opacity : 0.94; allowCommands: false } }
                Component { id: eCustomQmlComp; CustomWidgetRenderer { qmlFilePath: modelData.qmlPath || ""; sysStats: scope.sysStats; surfaceOpacity: modelData.opacity !== undefined ? modelData.opacity : 0.94 } }

                HoverHandler { id: wEditHover }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: drag.active ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                    drag.target: dragItem; drag.axis: Drag.XAndYAxis
                    drag.minimumX: 0; drag.maximumX: Math.max(0, editWin.width - dragItem.width)
                    drag.minimumY: 0; drag.maximumY: Math.max(0, editWin.height - dragItem.height)
                    onReleased: scope.updateWidgetPos(modelData.id, dragItem.x, dragItem.y)
                }

                // Рамка с 4 угловыми скобками для изменения размера
                Canvas {
                    anchors.fill: parent
                    anchors.margins: -6
                    onWidthChanged: requestPaint()
                    onHeightChanged: requestPaint()
                    onPaint: {
                        var ctx = getContext("2d")
                        ctx.reset()
                        var w = width, h = height, c = 16, r = 10
                        ctx.strokeStyle = Qt.rgba(1, 1, 1, 0.25)
                        ctx.lineWidth = 1.5
                        ctx.strokeRect(1, 1, w - 2, h - 2)
                        ctx.strokeStyle = "#ffffff"
                        ctx.lineWidth = 3.5
                        ctx.lineCap = "round"
                        // Top-Left
                        ctx.beginPath(); ctx.moveTo(2, c); ctx.lineTo(2, r); ctx.quadraticCurveTo(2, 2, r, 2); ctx.lineTo(c, 2); ctx.stroke()
                        // Top-Right
                        ctx.beginPath(); ctx.moveTo(w - c, 2); ctx.lineTo(w - r, 2); ctx.quadraticCurveTo(w - 2, 2, w - 2, r); ctx.lineTo(w - 2, c); ctx.stroke()
                        // Bottom-Left
                        ctx.beginPath(); ctx.moveTo(2, h - c); ctx.lineTo(2, h - r); ctx.quadraticCurveTo(2, h - 2, r, h - 2); ctx.lineTo(c, h - 2); ctx.stroke()
                        // Bottom-Right
                        ctx.beginPath(); ctx.moveTo(w - c, h - 2); ctx.lineTo(w - r, h - 2); ctx.quadraticCurveTo(w - 2, h - 2, w - 2, h - r); ctx.lineTo(w - 2, h - c); ctx.stroke()
                    }
                }

                // Ручки по 4 углам (тянешь мышкой от центра — меняется масштаб)
                Repeater {
                    model: [
                        { ax: -1, ay: -1, cur: Qt.SizeFDiagCursor },
                        { ax:  1, ay: -1, cur: Qt.SizeBDiagCursor },
                        { ax: -1, ay:  1, cur: Qt.SizeBDiagCursor },
                        { ax:  1, ay:  1, cur: Qt.SizeFDiagCursor }
                    ]
                    delegate: Item {
                        required property var modelData
                        width: 24; height: 24
                        x: modelData.ax < 0 ? -12 : dragItem.width - 12
                        y: modelData.ay < 0 ? -12 : dragItem.height - 12
                        MouseArea {
                            anchors.fill: parent
                            preventStealing: true
                            cursorShape: modelData.cur
                            property real startX: 0
                            property real startScale: 1.0
                            onPressed: (m) => {
                                startX = mapToItem(editWin.contentItem, m.x, m.y).x
                                startScale = dragItem.wScale
                            }
                            onPositionChanged: (m) => {
                                if (!pressed) return
                                var curX = mapToItem(editWin.contentItem, m.x, m.y).x
                                var dx = (curX - startX) * modelData.ax
                                var ns = Math.max(0.5, Math.min(2.0, Math.round((startScale + dx / 160.0) * 20) / 20))
                                dragItem.width = Math.round(dragItem.baseW * ns)
                                dragItem.height = Math.round(dragItem.baseH * ns)
                                eLoader.scale = ns
                            }
                            onReleased: (m) => {
                                var curX = mapToItem(editWin.contentItem, m.x, m.y).x
                                var dx = (curX - startX) * modelData.ax
                                var ns = Math.max(0.5, Math.min(2.0, Math.round((startScale + dx / 160.0) * 20) / 20))
                                scope.updateWidgetScale(dragItem.modelData.id, ns)
                            }
                        }
                    }
                }

                Rectangle {
                    width: 24; height: 24; radius: 12
                    anchors.top: parent.top; anchors.right: parent.right; anchors.margins: -8
                    color: "#ef4444"
                    Text { anchors.centerIn: parent; text: "×"; color: "#ffffff"; font.pixelSize: 14; font.bold: true }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: scope.removeWidget(modelData.id) }
                }

                // Hover mini-bar in Edit Widgets mode: [Править в WidgetEditor] [Код QML] [Скрыть]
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

                    Behavior on opacity { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
                    HoverHandler { id: barHover }

                    Row {
                        id: ehRow
                        anchors.centerIn: parent
                        spacing: 4

                        Rectangle {
                            height: 20; width: ehEdTxt.implicitWidth + 10; radius: Theme.uiRad(5)
                            color: ehEdM.containsMouse ? Theme.uiAccent : Qt.alpha(Theme.uiAccent, 0.16)
                            Text { id: ehEdTxt; anchors.centerIn: parent; text: "Править в WidgetEditor"; color: ehEdM.containsMouse ? Theme.uiOnAccent : Theme.uiAccent; font.family: Theme.uiFontDisplay; font.pixelSize: 10; font.bold: true }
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
                            Text { id: ehCodeTxt; anchors.centerIn: parent; text: "Код QML"; color: ehCodeM.containsMouse ? Theme.uiOnAccent : Theme.uiText; font.family: Theme.uiFontMono; font.pixelSize: 10 }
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
                            Text { id: ehHideTxt; anchors.centerIn: parent; text: "Скрыть"; color: ehHideM.containsMouse ? "#ffffff" : Theme.uiDanger; font.family: Theme.uiFontDisplay; font.pixelSize: 10; font.bold: true }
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

    // Модалка добавления события / напоминания (открывается по "+" на Today 4x2 или Reminders)
    PanelWindow {
        id: addRemWin
        visible: scope.addModalOpen
        color: Qt.rgba(0, 0, 0, 0.45)
        anchors { top: true; bottom: true; left: true; right: true }
        WlrLayershell.namespace: "devx-add-reminder"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

        MouseArea { anchors.fill: parent; onClicked: scope.addModalOpen = false }

        Rectangle {
            anchors.centerIn: parent; width: 400; height: 230; radius: 28
            color: Qt.alpha(Theme.uiBg, 0.96); border.width: 1; border.color: Qt.alpha(Theme.uiText, 0.1)
            MouseArea { anchors.fill: parent }

            ColumnLayout {
                anchors.fill: parent; anchors.margins: 20; spacing: 12
                Text { text: "New Event / Reminder"; color: Theme.uiText; font.family: "sans-serif"; font.pixelSize: 16; font.bold: true }

                Rectangle {
                    Layout.fillWidth: true; height: 42; radius: 16; color: Qt.alpha(Theme.uiElevated, 0.8)
                    TextInput {
                        id: remTitleIn; anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 14
                        verticalAlignment: TextInput.AlignVCenter; color: Theme.uiText; font.family: "sans-serif"; font.pixelSize: 13; clip: true
                        Text { visible: remTitleIn.text === ""; anchors.verticalCenter: parent.verticalCenter; text: "Title (e.g. Meeting)..."; color: Theme.uiTextDim; opacity: 0.6; font.family: "sans-serif"; font.pixelSize: 13 }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true; height: 42; radius: 16; color: Qt.alpha(Theme.uiElevated, 0.8)
                    TextInput {
                        id: remTimeIn; anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 14
                        verticalAlignment: TextInput.AlignVCenter; color: Theme.uiText; font.family: "sans-serif"; font.pixelSize: 13; clip: true
                        Text { visible: remTimeIn.text === ""; anchors.verticalCenter: parent.verticalCenter; text: "Time (e.g. Today, 18:00)..."; color: Theme.uiTextDim; opacity: 0.6; font.family: "sans-serif"; font.pixelSize: 13 }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true; spacing: 10
                    Item { Layout.fillWidth: true }
                    Rectangle {
                        height: 36; width: 90; radius: 18; color: Qt.alpha(Theme.uiElevated, 0.8)
                        Text { anchors.centerIn: parent; text: "Cancel"; color: Theme.uiTextDim; font.family: "sans-serif"; font.pixelSize: 12 }
                        MouseArea { anchors.fill: parent; onClicked: scope.addModalOpen = false }
                    }
                    Rectangle {
                        height: 36; width: 120; radius: 18; color: "#4f86f7"
                        Text { anchors.centerIn: parent; text: "Add"; color: "#ffffff"; font.family: "sans-serif"; font.pixelSize: 12; font.bold: true }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                scope.addReminder(remTitleIn.text, remTimeIn.text)
                                remTitleIn.text = ""; remTimeIn.text = ""
                                scope.addModalOpen = false
                            }
                        }
                    }
                }
            }
        }
    }

    // Выбор фото из Downloads / Pictures
    PanelWindow {
        id: photoPickerWin
        visible: scope.pickerOpen
        color: Qt.rgba(0, 0, 0, 0.45)
        anchors { top: true; bottom: true; left: true; right: true }
        WlrLayershell.namespace: "devx-photo-picker"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

        MouseArea { anchors.fill: parent; onClicked: scope.pickerOpen = false }

        Rectangle {
            anchors.centerIn: parent; width: 560; height: 460; radius: 28
            color: Qt.alpha(Theme.uiBg, 0.95); border.width: 1; border.color: Qt.alpha(Theme.uiText, 0.1)
            MouseArea { anchors.fill: parent }

            ColumnLayout {
                anchors.fill: parent; anchors.margins: 20; spacing: 14
                RowLayout {
                    Layout.fillWidth: true
                    ColumnLayout {
                        spacing: 2
                        Text { text: "Choose Photo"; color: Theme.uiText; font.family: "sans-serif"; font.pixelSize: 18; font.bold: true }
                        Text { text: "~/Downloads & ~/Pictures"; color: Theme.uiTextDim; font.family: "sans-serif"; font.pixelSize: 11 }
                    }
                    Item { Layout.fillWidth: true }
                    Rectangle {
                        height: 32; width: 72; radius: 16; color: Qt.alpha(Theme.uiElevated, 0.8)
                        Text { anchors.centerIn: parent; text: "Clear"; color: Theme.uiTextDim; font.family: "sans-serif"; font.pixelSize: 12 }
                        MouseArea { anchors.fill: parent; onClicked: { scope.updateWidgetImage(scope.pickerTargetId, ""); scope.pickerOpen = false } }
                    }
                    Rectangle {
                        width: 34; height: 34; radius: 17; color: Qt.alpha(Theme.uiElevated, 0.8)
                        Text { anchors.centerIn: parent; text: "×"; color: Theme.uiText; font.pixelSize: 16 }
                        MouseArea { anchors.fill: parent; onClicked: scope.pickerOpen = false }
                    }
                }

                GridView {
                    Layout.fillWidth: true; Layout.fillHeight: true
                    cellWidth: 128; cellHeight: 128; clip: true
                    model: scope.availableImages
                    delegate: Item {
                        required property var modelData
                        width: 124; height: 124
                        Rectangle {
                            anchors.fill: parent; anchors.margins: 4; radius: 18; color: Qt.alpha(Theme.uiElevated, 0.6); clip: true
                            Image { anchors.fill: parent; source: "file://" + modelData.path; fillMode: Image.PreserveAspectCrop; asynchronous: true }
                            Rectangle {
                                anchors.bottom: parent.bottom; anchors.left: parent.left; anchors.right: parent.right; height: 24; color: Qt.rgba(0, 0, 0, 0.55)
                                Text { anchors.centerIn: parent; width: parent.width - 10; elide: Text.ElideRight; horizontalAlignment: Text.AlignHCenter; text: modelData.name; color: "#ffffff"; font.family: "sans-serif"; font.pixelSize: 10 }
                            }
                            MouseArea { anchors.fill: parent; onClicked: { scope.updateWidgetImage(scope.pickerTargetId, modelData.path); scope.pickerOpen = false } }
                        }
                    }
                }
            }
        }
    }
}
