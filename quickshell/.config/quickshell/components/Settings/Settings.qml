import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../../theme"
import "../Widgets"

PanelWindow {
    id: root

    IpcHandler {
        target: "settings"
        function toggle(): void { root.toggle() }
    }

    property bool open: false
    property int currentTab: 0
    property real tabReveal: 1.0
    property string statusMsg: ""

    // --- Экран ---
    property var monitors: []
    property int selectedMonitorIndex: 0
    readonly property var activeMonitor: (selectedMonitorIndex >= 0 && selectedMonitorIndex < monitors.length) ? monitors[selectedMonitorIndex] : null
    property string draftMode: ""
    property real draftScale: 1.0
    property string hzFilter: "ALL"

    // --- Курсор ---
    property var cursorThemes: []
    property string activeCursorTheme: ""
    property int activeCursorSize: 24
    property string draftCursorTheme: ""
    property int draftCursorSize: 24
    property string cursorSearch: ""

    // --- Хоткеи ---
    property string mainModName: "SUPER"
    property var keybinds: []
    property string bindSearch: ""
    property int editingBindLine: -1
    property string editingBindTitle: ""
    property bool capturingKeys: false
    property string capturedCombo: ""

    // --- Виджеты (Файловый менеджер паков: "" -> корень, "galaxy" -> Galaxy OneStyle) ---
    property string widgetFolder: ""
    property string ghUserInput: ""
    Process { id: ghSaveProc }
    property string widgetSubType: "battery"
    property var activeWidgets: []
    property var widgetDevices: []
    property bool wEnabled: true
    property string wSize: "2x2"
    property bool wEditMode: false
    property string wStyle: "auto"
    property real wOpacity: 0.92
    property int wPosX: 48
    property int wPosY: 48

    readonly property string scriptPath: Quickshell.env("HOME") + "/.config/quickshell/scripts/settings_manager.py"
    readonly property string widgetsScriptPath: Quickshell.env("HOME") + "/.config/quickshell/scripts/widgets_devices.py"

    readonly property var navItems: [
        { title: "Display",     sub: "Resolution & scale", icon: "\uf108", badge: "#3b82f6" },
        { title: "Cursor",      sub: "Themes & size",      icon: "\uf245", badge: "#8b5cf6" },
        { title: "Keybindings", sub: "Shortcuts",          icon: "\uf11c", badge: "#f59e0b" },
        { title: "Widgets",     sub: "Widget packs",       icon: "\uf07b", badge: "#10b981" }
    ]

    readonly property var widgetPacks: [
        {
            id: "galaxy",
            name: "Galaxy OneStyle",
            subtitle: "One UI 7 · Battery & System",
            count: "9 widgets · One UI 7",
            accent: "#1ed760",
            icon: "\uf07b"
        }
    ]

    readonly property var upscalePresets: [1.0, 1.25, 1.5, 1.75, 2.0]
    readonly property var cursorSizes: [16, 20, 24, 28, 32, 40, 48]

    function glass(c, alpha) { return Qt.alpha(c, alpha) }
    function notify(msg) { statusMsg = msg; statusClearTimer.restart() }

    function toggle() {
        open = !open
        if (open) { reloadState(); reloadWidgetsState(); keyScope.forceActiveFocus() }
        else cancelCapture()
    }

    function switchTab(idx) {
        if (currentTab === idx) return
        cancelCapture(); currentTab = idx; tabReveal = 0.0; tabRevealAnim.restart()
        if (idx === 3) reloadWidgetsState()
    }

    function reloadState() { stateProc.running = false; stateProc.running = true }
    function reloadWidgetsState() {
        wCfgProc.running = false; wCfgProc.running = true
        wDevProc.running = false; wDevProc.running = true
    }

    function saveWidgetSettings(extra) {
        const payload = Object.assign({
            editMode: root.wEditMode,
            widgets: root.activeWidgets
        }, extra || {})
        wSaveProc.command = ["python3", root.widgetsScriptPath, "--save-config", JSON.stringify(payload)]
        wSaveProc.running = false; wSaveProc.running = true
    }

    function addWidgetToDesktop(wType, wSize, wStyle) {
        const obj = {
            type: wType,
            size: wSize,
            styleMode: root.wStyle,
            opacity: root.wOpacity
        }
        if (wStyle) obj.style = wStyle
        const payload = JSON.stringify(obj)
        wAddProc.command = ["python3", root.widgetsScriptPath, "--add-widget", payload]
        wAddProc.running = false; wAddProc.running = true
    }

    function selectMonitor(idx) {
        if (idx < 0 || idx >= monitors.length) return
        selectedMonitorIndex = idx
        draftMode = monitors[idx].currentMode; draftScale = monitors[idx].scale; hzFilter = "ALL"
    }

    function filteredModes() {
        if (!activeMonitor || !activeMonitor.modes) return []
        return hzFilter === "ALL" ? activeMonitor.modes : activeMonitor.modes.filter(m => m.hz === hzFilter)
    }

    function filteredCursors() {
        const q = cursorSearch.trim().toLowerCase()
        return q === "" ? cursorThemes : cursorThemes.filter(t => t.name.toLowerCase().includes(q) || t.id.toLowerCase().includes(q))
    }

    function filteredKeybinds() {
        const q = bindSearch.trim().toLowerCase()
        return q === "" ? keybinds : keybinds.filter(b => b.title.toLowerCase().includes(q) || b.combo.toLowerCase().includes(q))
    }

    function startCapture(bindItem) {
        editingBindLine = bindItem.line; editingBindTitle = bindItem.title
        capturedCombo = ""; capturingKeys = true; captureBox.forceActiveFocus()
    }

    function cancelCapture() {
        capturingKeys = false; editingBindLine = -1; capturedCombo = ""; keyScope.forceActiveFocus()
    }

    function mapKeyEventToHypr(event) {
        const k = event.key
        if (k === Qt.Key_Super_L || k === Qt.Key_Super_R || k === Qt.Key_Meta ||
            k === Qt.Key_Shift || k === Qt.Key_Control || k === Qt.Key_Alt || k === Qt.Key_AltGr) return ""
        let mods = []
        if (event.modifiers & Qt.MetaModifier) mods.push(root.mainModName)
        if (event.modifiers & Qt.ControlModifier) mods.push("CTRL")
        if (event.modifiers & Qt.AltModifier) mods.push("ALT")
        if (event.modifiers & Qt.ShiftModifier) mods.push("SHIFT")
        const specialMap = {}
        specialMap[Qt.Key_Return] = "Return"; specialMap[Qt.Key_Enter] = "Return"; specialMap[Qt.Key_Space] = "Space"
        specialMap[Qt.Key_Tab] = "Tab"; specialMap[Qt.Key_Backspace] = "BackSpace"; specialMap[Qt.Key_Delete] = "Delete"
        specialMap[Qt.Key_Left] = "left"; specialMap[Qt.Key_Right] = "right"; specialMap[Qt.Key_Up] = "up"; specialMap[Qt.Key_Down] = "down"
        let keyName = ""
        if (specialMap[k] !== undefined) keyName = specialMap[k]
        else if (k >= Qt.Key_F1 && k <= Qt.Key_F12) keyName = "F" + (k - Qt.Key_F1 + 1)
        else if ((k >= Qt.Key_A && k <= Qt.Key_Z) || (k >= Qt.Key_0 && k <= Qt.Key_9)) keyName = String.fromCharCode(k)
        if (!keyName) return ""
        mods.push(keyName); return mods.join(" + ")
    }

    function applyDisplaySettings() {
        if (!activeMonitor) return
        applyProc.actionLabel = "Display saved"
        applyProc.command = ["python3", root.scriptPath, "--set-display", "--monitor", activeMonitor.name, "--mode", draftMode, "--scale", draftScale.toFixed(2)]
        applyProc.running = false; applyProc.running = true
    }

    function applyCursorSettings() {
        if (!draftCursorTheme) return
        applyProc.actionLabel = "Cursor updated"
        applyProc.command = ["python3", root.scriptPath, "--set-cursor", "--theme", draftCursorTheme, "--size", String(draftCursorSize)]
        applyProc.running = false; applyProc.running = true
    }

    function saveCapturedKeybind() {
        if (editingBindLine < 1 || !capturedCombo) return
        applyProc.actionLabel = "Shortcut updated"
        applyProc.command = ["python3", root.scriptPath, "--set-keybind", "--line", String(editingBindLine), "--combo", capturedCombo]
        applyProc.running = false; applyProc.running = true; cancelCapture()
    }

    visible: open || container.opacity > 0.01
    color: "transparent"
    implicitWidth: Math.min((root.screen ? root.screen.width : 1920) * 0.84, 1180)
    implicitHeight: Math.min((root.screen ? root.screen.height : 1200) * 0.84, 800)
    WlrLayershell.namespace: "devx-settings"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    Timer { id: statusClearTimer; interval: 2800; onTriggered: root.statusMsg = "" }
    NumberAnimation { id: tabRevealAnim; target: root; property: "tabReveal"; from: 0.0; to: 1.0; duration: 220; easing.type: Easing.OutCubic }

    Process {
        id: stateProc; command: ["python3", root.scriptPath, "--state"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(this.text)
                    root.monitors = data.monitors || []
                    if (root.monitors.length > 0) root.selectMonitor(Math.min(root.selectedMonitorIndex, root.monitors.length - 1))
                    if (data.cursors) {
                        root.cursorThemes = data.cursors.themes || []; root.activeCursorTheme = data.cursors.currentTheme || ""
                        root.activeCursorSize = data.cursors.currentSize || 24; root.draftCursorTheme = root.activeCursorTheme; root.draftCursorSize = root.activeCursorSize
                    }
                    if (data.keybinds) { root.mainModName = data.keybinds.mainMod || "SUPER"; root.keybinds = data.keybinds.binds || [] }
                } catch (e) {}
            }
        }
    }

    Process {
        id: applyProc; property string actionLabel: "Saved"
        stdout: StdioCollector { onStreamFinished: { try { if (JSON.parse(this.text).ok) { root.notify(applyProc.actionLabel); root.reloadState() } } catch (e) {} } }
    }

    Process {
        id: wCfgProc; command: ["python3", root.widgetsScriptPath, "--get-config"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(this.text)
                    root.wEditMode = !!data.editMode
                    root.activeWidgets = data.widgets || []
                } catch (e) {}
            }
        }
    }
    Process {
        id: wAddProc
        stdout: StdioCollector {
            onStreamFinished: {
                Quickshell.execDetached(["quickshell", "ipc", "call", "widgets", "reload"])
                root.reloadWidgetsState()
                root.notify("Widget added to desktop")
            }
        }
    }

    Process {
        id: wDevProc; command: ["python3", root.widgetsScriptPath]
        stdout: StdioCollector { onStreamFinished: { try { root.widgetDevices = JSON.parse(this.text).devices || [] } catch (e) {} } }
    }

    Process {
        id: wSaveProc
        stdout: StdioCollector {
            onStreamFinished: {
                Quickshell.execDetached(["quickshell", "ipc", "call", "widgets", "reload"])
                root.notify("Saved")
            }
        }
    }

    FocusScope {
        id: keyScope; anchors.fill: parent; focus: true
        Keys.onPressed: (event) => {
            if (root.capturingKeys) return
            if (event.key === Qt.Key_Escape) { root.open = false; event.accepted = true }
            else if (event.key === Qt.Key_1 && (event.modifiers & Qt.ControlModifier)) { root.switchTab(0); event.accepted = true }
            else if (event.key === Qt.Key_2 && (event.modifiers & Qt.ControlModifier)) { root.switchTab(1); event.accepted = true }
            else if (event.key === Qt.Key_3 && (event.modifiers & Qt.ControlModifier)) { root.switchTab(2); event.accepted = true }
            else if (event.key === Qt.Key_4 && (event.modifiers & Qt.ControlModifier)) { root.switchTab(3); event.accepted = true }
        }

        // Главный One UI экран настроек
        Rectangle {
            id: container
            anchors.fill: parent
            radius: 32
            color: root.glass(Theme.bgBase, 0.92)
            border.width: 1
            border.color: root.glass(Theme.textPrimary, 0.07)
            clip: true

            opacity: root.open ? 1.0 : 0.0
            scale: root.open ? 1.0 : 0.95
            Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: 300; easing.type: Easing.OutBack; easing.overshoot: 1.04 } }

            RowLayout {
                anchors.fill: parent
                anchors.margins: 16
                spacing: 16

                // === ЛЕВАЯ ПАНЕЛЬ ONE UI ===
                Rectangle {
                    Layout.preferredWidth: 256
                    Layout.fillHeight: true
                    radius: 26
                    color: root.glass(Theme.bgElevated, 0.55)

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 14
                        spacing: 12

                        // Крупный заголовок One UI
                        ColumnLayout {
                            Layout.leftMargin: 8
                            Layout.topMargin: 8
                            Layout.bottomMargin: 6
                            spacing: 2
                            Text {
                                text: "Settings"
                                color: Theme.textPrimary
                                font.family: "sans-serif"
                                font.pixelSize: 24
                                font.bold: true
                            }
                            Text {
                                text: "DevX · One UI"
                                color: Theme.textSecondary
                                font.family: "sans-serif"
                                font.pixelSize: 12
                            }
                        }

                        // Сгруппированное меню категорий One UI
                        Rectangle {
                            Layout.fillWidth: true
                            height: root.navItems.length * 60 + 12
                            radius: 24
                            color: root.glass(Theme.bgBase, 0.55)

                            Column {
                                anchors.fill: parent
                                anchors.margins: 6
                                spacing: 2

                                Repeater {
                                    model: root.navItems
                                    delegate: Rectangle {
                                        required property var modelData
                                        required property int index
                                        width: parent.width
                                        height: 58
                                        radius: 20
                                        readonly property bool isSel: index === root.currentTab
                                        color: isSel ? root.glass(Theme.accentPrimary, 0.16) : (navM.containsMouse ? root.glass(Theme.textPrimary, 0.05) : "transparent")
                                        Behavior on color { ColorAnimation { duration: 150 } }

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 12
                                            anchors.rightMargin: 12
                                            spacing: 12

                                            // Цветная круглая иконка One UI
                                            Rectangle {
                                                width: 34; height: 34; radius: 17
                                                color: modelData.badge
                                                Text {
                                                    anchors.centerIn: parent
                                                    text: modelData.icon
                                                    color: "#ffffff"
                                                    font.family: "JetBrainsMono Nerd Font"
                                                    font.pixelSize: 14
                                                }
                                            }

                                            ColumnLayout {
                                                Layout.fillWidth: true
                                                spacing: 1
                                                Text {
                                                    text: modelData.title
                                                    color: isSel ? Theme.accentPrimary : Theme.textPrimary
                                                    font.family: "sans-serif"
                                                    font.pixelSize: 14
                                                    font.bold: isSel
                                                }
                                                Text {
                                                    text: modelData.sub
                                                    color: Theme.textSecondary
                                                    font.family: "sans-serif"
                                                    font.pixelSize: 11
                                                }
                                            }
                                        }

                                        MouseArea {
                                            id: navM
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            onClicked: root.switchTab(index)
                                        }
                                    }
                                }
                            }
                        }

                        Item { Layout.fillHeight: true }

                        // Нижняя группа системных действий One UI
                        Rectangle {
                            Layout.fillWidth: true
                            height: 86
                            radius: 22
                            color: root.glass(Theme.bgBase, 0.55)

                            Column {
                                anchors.fill: parent
                                anchors.margins: 6
                                spacing: 2

                                Rectangle {
                                    width: parent.width; height: 36; radius: 18
                                    color: rhM.containsMouse ? root.glass(Theme.textPrimary, 0.06) : "transparent"
                                    Text { anchors.centerIn: parent; text: "Reload Hyprland"; color: Theme.textPrimary; font.family: "sans-serif"; font.pixelSize: 12; font.weight: Font.Medium }
                                    MouseArea { id: rhM; anchors.fill: parent; hoverEnabled: true; onClicked: { Quickshell.execDetached(["hyprctl", "reload"]); root.notify("Hyprland reloaded") } }
                                }
                                Rectangle { width: parent.width - 24; height: 1; anchors.horizontalCenter: parent.horizontalCenter; color: root.glass(Theme.textPrimary, 0.06) }
                                Rectangle {
                                    width: parent.width; height: 36; radius: 18
                                    color: rqM.containsMouse ? root.glass(Theme.textPrimary, 0.06) : "transparent"
                                    Text { anchors.centerIn: parent; text: "Restart Quickshell"; color: Theme.textPrimary; font.family: "sans-serif"; font.pixelSize: 12; font.weight: Font.Medium }
                                    MouseArea { id: rqM; anchors.fill: parent; hoverEnabled: true; onClicked: Quickshell.execDetached(["sh", "-c", "sleep 0.15 && pkill -x quickshell; quickshell &"]) }
                                }
                            }
                        }
                    }
                }

                // === ПРАВАЯ ОБЛАСТЬ ONE UI ===
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 12

                    // Верхний заголовок текущей вкладки + кнопка закрытия
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.leftMargin: 6
                        Layout.rightMargin: 4
                        Layout.topMargin: 4

                        Text {
                            text: root.navItems[root.currentTab].title
                            color: Theme.textPrimary
                            font.family: "sans-serif"
                            font.pixelSize: 22
                            font.bold: true
                        }

                        Item { Layout.fillWidth: true }

                        Rectangle {
                            visible: root.statusMsg !== ""
                            height: 30; width: stText.implicitWidth + 24; radius: 15
                            color: root.glass(Theme.accentPrimary, 0.16)
                            Text { id: stText; anchors.centerIn: parent; text: root.statusMsg; color: Theme.accentPrimary; font.family: "sans-serif"; font.pixelSize: 12; font.bold: true }
                        }

                        Rectangle {
                            width: 36; height: 36; radius: 18
                            color: clsM.containsMouse ? Qt.rgba(0.95, 0.35, 0.45, 0.2) : root.glass(Theme.bgElevated, 0.7)
                            Text { anchors.centerIn: parent; text: "\uf00d"; color: Theme.textPrimary; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 13 }
                            MouseArea { id: clsM; anchors.fill: parent; hoverEnabled: true; onClicked: root.open = false }
                        }
                    }

                    // Контент вкладок
                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        // ВКЛАДКА 0: DISPLAY
                        ColumnLayout {
                            visible: root.currentTab === 0; anchors.fill: parent; spacing: 12; opacity: root.tabReveal
                            RowLayout {
                                Layout.fillWidth: true; spacing: 10
                                Repeater {
                                    model: root.monitors
                                    delegate: Rectangle {
                                        required property var modelData; required property int index
                                        Layout.fillWidth: true; height: 68; radius: 24
                                        readonly property bool isSel: index === root.selectedMonitorIndex
                                        color: isSel ? root.glass(Theme.accentPrimary, 0.16) : root.glass(Theme.bgElevated, 0.55)
                                        border.width: isSel ? 1.5 : 0; border.color: Theme.accentPrimary
                                        ColumnLayout {
                                            anchors.verticalCenter: parent.verticalCenter; anchors.left: parent.left; anchors.leftMargin: 18; spacing: 2
                                            Text { text: modelData.name + " · " + modelData.currentMode; color: Theme.textPrimary; font.family: "sans-serif"; font.pixelSize: 14; font.bold: true }
                                            Text { text: modelData.description; color: Theme.textSecondary; font.family: "sans-serif"; font.pixelSize: 11 }
                                        }
                                        MouseArea { anchors.fill: parent; onClicked: root.selectMonitor(index) }
                                    }
                                }
                            }
                            Rectangle {
                                Layout.fillWidth: true; height: 92; radius: 26; color: root.glass(Theme.bgElevated, 0.55)
                                ColumnLayout {
                                    anchors.fill: parent; anchors.margins: 16; spacing: 10
                                    Text { text: "Scale Factor (" + root.draftScale + "x)"; color: Theme.textPrimary; font.family: "sans-serif"; font.pixelSize: 13; font.bold: true }
                                    RowLayout {
                                        Layout.fillWidth: true; spacing: 8
                                        Repeater {
                                            model: root.upscalePresets
                                            delegate: Rectangle {
                                                required property real modelData; Layout.fillWidth: true; height: 36; radius: 18
                                                readonly property bool isSel: Math.abs(root.draftScale - modelData) < 0.01
                                                color: isSel ? Theme.accentPrimary : root.glass(Theme.bgBase, 0.6)
                                                Text { anchors.centerIn: parent; text: modelData + "x"; color: isSel ? Theme.bgBase : Theme.textPrimary; font.family: "sans-serif"; font.pixelSize: 12; font.bold: true }
                                                MouseArea { anchors.fill: parent; onClicked: root.draftScale = modelData }
                                            }
                                        }
                                    }
                                }
                            }
                            Rectangle {
                                Layout.fillWidth: true; Layout.fillHeight: true; radius: 26; color: root.glass(Theme.bgElevated, 0.55); clip: true
                                ListView {
                                    id: modeList; anchors.fill: parent; anchors.margins: 12; spacing: 4; model: root.filteredModes(); clip: true
                                    delegate: Rectangle {
                                        required property var modelData; width: modeList.width; height: 42; radius: 21
                                        readonly property bool isDraft: root.draftMode === modelData.raw
                                        color: isDraft ? Theme.accentPrimary : "transparent"
                                        Text { anchors.verticalCenter: parent.verticalCenter; anchors.left: parent.left; anchors.leftMargin: 16; text: modelData.label; color: isDraft ? Theme.bgBase : Theme.textPrimary; font.family: "sans-serif"; font.pixelSize: 13; font.bold: isDraft }
                                        MouseArea { anchors.fill: parent; onClicked: root.draftMode = modelData.raw }
                                    }
                                }
                            }
                            RowLayout {
                                Layout.fillWidth: true; Item { Layout.fillWidth: true }
                                Rectangle {
                                    width: 190; height: 42; radius: 21; color: Theme.accentPrimary
                                    Text { anchors.centerIn: parent; text: "Apply Display"; color: Theme.bgBase; font.family: "sans-serif"; font.pixelSize: 13; font.bold: true }
                                    MouseArea { anchors.fill: parent; onClicked: root.applyDisplaySettings() }
                                }
                            }
                        }

                        // ВКЛАДКА 1: CURSOR
                        ColumnLayout {
                            visible: root.currentTab === 1; anchors.fill: parent; spacing: 12; opacity: root.tabReveal
                            Rectangle {
                                Layout.fillWidth: true; height: 92; radius: 26; color: root.glass(Theme.bgElevated, 0.55)
                                ColumnLayout {
                                    anchors.fill: parent; anchors.margins: 16; spacing: 10
                                    Text { text: "Cursor Size (" + root.draftCursorSize + " px)"; color: Theme.textPrimary; font.family: "sans-serif"; font.pixelSize: 13; font.bold: true }
                                    RowLayout {
                                        Layout.fillWidth: true; spacing: 8
                                        Repeater {
                                            model: root.cursorSizes
                                            delegate: Rectangle {
                                                required property int modelData; Layout.fillWidth: true; height: 36; radius: 18
                                                readonly property bool isSel: root.draftCursorSize === modelData
                                                color: isSel ? Theme.accentPrimary : root.glass(Theme.bgBase, 0.6)
                                                Text { anchors.centerIn: parent; text: modelData + "px"; color: isSel ? Theme.bgBase : Theme.textPrimary; font.family: "sans-serif"; font.pixelSize: 12; font.bold: isSel }
                                                MouseArea { anchors.fill: parent; onClicked: root.draftCursorSize = modelData }
                                            }
                                        }
                                    }
                                }
                            }
                            Rectangle {
                                Layout.fillWidth: true; Layout.fillHeight: true; radius: 26; color: root.glass(Theme.bgElevated, 0.55); clip: true
                                ListView {
                                    id: cursorList; anchors.fill: parent; anchors.margins: 12; spacing: 4; model: root.filteredCursors(); clip: true
                                    delegate: Rectangle {
                                        required property var modelData; width: cursorList.width; height: 46; radius: 22
                                        readonly property bool isDraft: root.draftCursorTheme === modelData.id
                                        color: isDraft ? Theme.accentPrimary : "transparent"
                                        Text { anchors.verticalCenter: parent.verticalCenter; anchors.left: parent.left; anchors.leftMargin: 16; text: modelData.name; color: isDraft ? Theme.bgBase : Theme.textPrimary; font.family: "sans-serif"; font.pixelSize: 13; font.bold: isDraft }
                                        MouseArea { anchors.fill: parent; onClicked: root.draftCursorTheme = modelData.id }
                                    }
                                }
                            }
                            RowLayout {
                                Layout.fillWidth: true; Item { Layout.fillWidth: true }
                                Rectangle {
                                    width: 180; height: 42; radius: 21; color: Theme.accentPrimary
                                    Text { anchors.centerIn: parent; text: "Apply Cursor"; color: Theme.bgBase; font.family: "sans-serif"; font.pixelSize: 13; font.bold: true }
                                    MouseArea { anchors.fill: parent; onClicked: root.applyCursorSettings() }
                                }
                            }
                        }

                        // ВКЛАДКА 2: KEYBINDINGS
                        ColumnLayout {
                            visible: root.currentTab === 2; anchors.fill: parent; spacing: 12; opacity: root.tabReveal
                            Rectangle {
                                id: captureBox; visible: root.capturingKeys; Layout.fillWidth: true; height: 76; radius: 24; color: root.glass(Theme.accentPrimary, 0.15); focus: root.capturingKeys
                                Keys.onPressed: (event) => {
                                    if (event.key === Qt.Key_Escape && event.modifiers === Qt.NoModifier) { root.cancelCapture(); event.accepted = true; return }
                                    const mapped = root.mapKeyEventToHypr(event); if (mapped !== "") root.capturedCombo = mapped; event.accepted = true
                                }
                                RowLayout {
                                    anchors.fill: parent; anchors.margins: 16; spacing: 10
                                    Text { Layout.fillWidth: true; text: root.capturedCombo !== "" ? root.capturedCombo : ("Press keys: " + root.editingBindTitle); color: Theme.textPrimary; font.family: "sans-serif"; font.pixelSize: 13; font.bold: true }
                                    Rectangle {
                                        width: 100; height: 34; radius: 17; color: Theme.accentPrimary
                                        Text { anchors.centerIn: parent; text: "Save"; color: Theme.bgBase; font.family: "sans-serif"; font.pixelSize: 12; font.bold: true }
                                        MouseArea { anchors.fill: parent; onClicked: root.saveCapturedKeybind() }
                                    }
                                    Rectangle {
                                        width: 80; height: 34; radius: 17; color: root.glass(Theme.bgBase, 0.6)
                                        Text { anchors.centerIn: parent; text: "Cancel"; color: Theme.textSecondary; font.family: "sans-serif"; font.pixelSize: 12 }
                                        MouseArea { anchors.fill: parent; onClicked: root.cancelCapture() }
                                    }
                                }
                            }
                            Rectangle {
                                Layout.fillWidth: true; Layout.fillHeight: true; radius: 26; color: root.glass(Theme.bgElevated, 0.55); clip: true
                                ListView {
                                    id: bindsList; anchors.fill: parent; anchors.margins: 12; spacing: 4; model: root.filteredKeybinds(); clip: true
                                    delegate: Rectangle {
                                        required property var modelData; width: bindsList.width; height: 48; radius: 20; color: "transparent"
                                        RowLayout {
                                            anchors.fill: parent; anchors.leftMargin: 16; anchors.rightMargin: 16
                                            Text { Layout.fillWidth: true; text: modelData.title; color: Theme.textPrimary; font.family: "sans-serif"; font.pixelSize: 13; font.weight: Font.Medium }
                                            Rectangle { height: 28; width: kbT.implicitWidth + 20; radius: 14; color: root.glass(Theme.bgBase, 0.7); Text { id: kbT; anchors.centerIn: parent; text: modelData.combo; color: Theme.accentPrimary; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11; font.bold: true } }
                                        }
                                        MouseArea { anchors.fill: parent; enabled: modelData.editable; onClicked: root.startCapture(modelData) }
                                    }
                                }
                            }
                        }

                        // ==========================================
                        // ВКЛАДКА 3: WIDGETS (ФАЙЛОВЫЙ МЕНЕДЖЕР ПАПОК)
                        // ==========================================
                        Item {
                            visible: root.currentTab === 3
                            anchors.fill: parent
                            opacity: root.tabReveal

                            // УРОВЕНЬ 1: Список папок стилей (как в файловом менеджере)
                            ColumnLayout {
                                visible: root.widgetFolder === ""
                                anchors.fill: parent
                                spacing: 14

                                Rectangle {
                                    Layout.fillWidth: true
                                    height: 54
                                    radius: 22
                                    color: root.glass(Theme.bgElevated, 0.55)
                                    RowLayout {
                                        anchors.fill: parent; anchors.leftMargin: 18; anchors.rightMargin: 18
                                        Text { text: "Widget Packs"; color: Theme.textPrimary; font.family: "sans-serif"; font.pixelSize: 14; font.bold: true }
                                        Item { Layout.fillWidth: true }
                                        Text { text: "~/.config/quickshell/components/Widgets"; color: Theme.textSecondary; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11 }
                                    }
                                }

                                GridLayout {
                                    Layout.fillWidth: true
                                    columns: 2
                                    columnSpacing: 14
                                    rowSpacing: 14

                                    Repeater {
                                        model: root.widgetPacks
                                        delegate: Rectangle {
                                            required property var modelData
                                            Layout.fillWidth: true
                                            height: 120
                                            radius: 26
                                            color: packM.containsMouse ? root.glass(Theme.accentPrimary, 0.14) : root.glass(Theme.bgElevated, 0.58)
                                            Behavior on color { ColorAnimation { duration: 150 } }

                                            RowLayout {
                                                anchors.fill: parent
                                                anchors.margins: 20
                                                spacing: 16

                                                Rectangle {
                                                    width: 58; height: 58; radius: 20
                                                    color: Qt.alpha(modelData.accent, 0.18)
                                                    Text {
                                                        anchors.centerIn: parent
                                                        text: modelData.icon
                                                        color: modelData.accent
                                                        font.family: "JetBrainsMono Nerd Font"
                                                        font.pixelSize: 24
                                                    }
                                                }

                                                ColumnLayout {
                                                    Layout.fillWidth: true
                                                    spacing: 3
                                                    Text { text: modelData.name; color: Theme.textPrimary; font.family: "sans-serif"; font.pixelSize: 16; font.bold: true }
                                                    Text { text: modelData.subtitle; color: Theme.textSecondary; font.family: "sans-serif"; font.pixelSize: 12 }
                                                    Text { text: modelData.count; color: Theme.accentPrimary; font.family: "sans-serif"; font.pixelSize: 11; font.bold: true }
                                                }

                                                Text {
                                                    text: "\uf054"
                                                    color: Theme.textSecondary
                                                    font.family: "JetBrainsMono Nerd Font"
                                                    font.pixelSize: 14
                                                }
                                            }

                                            MouseArea {
                                                id: packM
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                onClicked: root.widgetFolder = modelData.id
                                            }
                                        }
                                    }
                                }

                                Item { Layout.fillHeight: true }
                            }

                            // УРОВЕНЬ 2: Внутри папки "Galaxy OneStyle"
                            ColumnLayout {
                                visible: root.widgetFolder === "galaxy"
                                anchors.fill: parent
                                spacing: 12

                                                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: navFlow.implicitHeight + 20
                                    radius: 24
                                    color: root.glass(Theme.bgElevated, 0.58)

                                    Flow {
                                        id: navFlow
                                        anchors.left: parent.left; anchors.right: parent.right
                                        anchors.verticalCenter: parent.verticalCenter
                                        anchors.leftMargin: 12; anchors.rightMargin: 12; spacing: 6

                                        Rectangle {
                                            height: 32; width: backR.implicitWidth + 18; radius: 16; color: root.glass(Theme.bgBase, 0.7)
                                            RowLayout {
                                                id: backR; anchors.centerIn: parent; spacing: 6
                                                Text { text: "\uf053"; color: Theme.textPrimary; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 10 }
                                                Text { text: "Packs"; color: Theme.textPrimary; font.family: "sans-serif"; font.pixelSize: 12; font.bold: true }
                                            }
                                            MouseArea { anchors.fill: parent; onClicked: root.widgetFolder = "" }
                                        }

                                        Repeater {
                                            model: [
                                                { id: "battery", label: "Battery" },
                                                { id: "photo", label: "Images" },
                                                { id: "screentime", label: "Screen Time" },
                                                { id: "calendar", label: "Calendar" },
                                                { id: "today", label: "Today" },
                                                { id: "reminders", label: "Reminders" },
                                                { id: "activity", label: "Activity" },
                                                { id: "analog", label: "Clock" },
                                                { id: "dualclock", label: "Dual Clock" },
                                                { id: "games", label: "Games" },
                                                { id: "music", label: "Music" },
                                                { id: "Weather", label: "Weather" },
                                                { id: "Calculator", label: "Calculator" },
                                                { id: "Telemetry", label: "Telemetry" },
                                                { id: "GitHub", label: "GitHub" },
                                                { id: "Skills", label: "Skills" }
                                            ]
                                            delegate: Rectangle {
                                                required property var modelData
                                                height: 32; width: tLbl.implicitWidth + 20; radius: 16
                                                readonly property bool act: root.widgetSubType === modelData.id
                                                color: act ? Theme.accentPrimary : root.glass(Theme.bgBase, 0.5)
                                                Text { id: tLbl; anchors.centerIn: parent; text: modelData.label; color: act ? Theme.bgBase : Theme.textPrimary; font.family: "sans-serif"; font.pixelSize: 11; font.bold: act }
                                                MouseArea { anchors.fill: parent; onClicked: root.widgetSubType = modelData.id }
                                            }
                                        }

                                        Rectangle {
                                            height: 32; width: cntLbl.implicitWidth + 20; radius: 16
                                            color: root.glass(Theme.accentPrimary, 0.14)
                                            Text { id: cntLbl; anchors.centerIn: parent; text: "On desktop: " + root.activeWidgets.length; color: Theme.accentPrimary; font.family: "sans-serif"; font.pixelSize: 11; font.bold: true }
                                        }
                                    }
                                }

                                Flickable {
                                    Layout.fillWidth: true; Layout.fillHeight: true
                                    contentHeight: galCol.implicitHeight; clip: true

                                    ColumnLayout {
                                        id: galCol; width: parent.width; spacing: 12

                                        ColumnLayout {
                                            visible: root.widgetSubType === "battery"
                                            Layout.fillWidth: true; spacing: 12
                                            RowLayout {
                                                Layout.fillWidth: true; spacing: 12
                                                Rectangle {
                                                    Layout.fillWidth: true; Layout.preferredHeight: 136; radius: 26; color: root.glass(Theme.bgElevated, 0.55)
                                                    ColumnLayout {
                                                        anchors.centerIn: parent; spacing: 8
                                                        BatteryCirclesWidget { Layout.alignment: Qt.AlignHCenter; devices: root.widgetDevices; sizeMode: "2x1"; styleMode: root.wStyle; surfaceOpacity: root.wOpacity; cellSize: 52; cellGap: 10 }
                                                        Text { Layout.alignment: Qt.AlignHCenter; text: "+ Add 2X1"; color: Theme.accentPrimary; font.family: "sans-serif"; font.pixelSize: 12; font.bold: true }
                                                    }
                                                    MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("battery", "2x1") }
                                                }
                                                Rectangle {
                                                    Layout.fillWidth: true; Layout.preferredHeight: 190; radius: 26; color: root.glass(Theme.bgElevated, 0.55)
                                                    ColumnLayout {
                                                        anchors.centerIn: parent; spacing: 8
                                                        BatteryCirclesWidget { Layout.alignment: Qt.AlignHCenter; devices: root.widgetDevices; sizeMode: "2x2"; styleMode: root.wStyle; surfaceOpacity: root.wOpacity; cellSize: 52; cellGap: 10 }
                                                        Text { Layout.alignment: Qt.AlignHCenter; text: "+ Add 2X2"; color: Theme.accentPrimary; font.family: "sans-serif"; font.pixelSize: 12; font.bold: true }
                                                    }
                                                    MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("battery", "2x2") }
                                                }
                                            }
                                            Rectangle {
                                                Layout.fillWidth: true; Layout.preferredHeight: 128; radius: 26; color: root.glass(Theme.bgElevated, 0.55)
                                                ColumnLayout {
                                                    anchors.centerIn: parent; spacing: 8
                                                    BatteryCirclesWidget { Layout.alignment: Qt.AlignHCenter; devices: root.widgetDevices; sizeMode: "4x1"; styleMode: root.wStyle; surfaceOpacity: root.wOpacity; cellSize: 52; cellGap: 12 }
                                                    Text { Layout.alignment: Qt.AlignHCenter; text: "+ Add 4X1"; color: Theme.accentPrimary; font.family: "sans-serif"; font.pixelSize: 12; font.bold: true }
                                                }
                                                MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("battery", "4x1") }
                                            }
                                            Rectangle {
                                                Layout.fillWidth: true; Layout.preferredHeight: 190; radius: 26; color: root.glass(Theme.bgElevated, 0.55)
                                                ColumnLayout {
                                                    anchors.centerIn: parent; spacing: 8
                                                    BatteryCirclesWidget { Layout.alignment: Qt.AlignHCenter; devices: root.widgetDevices; sizeMode: "4x2"; styleMode: root.wStyle; surfaceOpacity: root.wOpacity; cellSize: 52; cellGap: 12 }
                                                    Text { Layout.alignment: Qt.AlignHCenter; text: "+ Add 4X2"; color: Theme.accentPrimary; font.family: "sans-serif"; font.pixelSize: 12; font.bold: true }
                                                }
                                                MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("battery", "4x2") }
                                            }
                                            GridLayout {
                                                Layout.fillWidth: true; columns: 2; columnSpacing: 12; rowSpacing: 12
                                                Repeater {
                                                    model: [
                                                        { v: "dev_info", name: "Device Info 2x2", sc: 0.78 },
                                                        { v: "bat_prog", name: "Battery Progress 2x2", sc: 0.78 },
                                                        { v: "bat_cells", name: "Battery Cells 2x2", sc: 0.78 },
                                                        { v: "bat_matrix", name: "Battery Matrix 2x2", sc: 0.78 },
                                                        { v: "bat_bar", name: "Battery Bar 2x1", sc: 0.85 },
                                                        { v: "bat_oval", name: "Battery Oval 2x1", sc: 0.85 },
                                                        { v: "bat_oval2", name: "Battery Oval 2 (2x1)", sc: 0.85 },
                                                        { v: "bat_oval3", name: "Battery Oval 3 (2x1)", sc: 0.85 },
                                                        { v: "bat_oval4", name: "Battery Oval 4 (2x1)", sc: 0.85 },
                                                        { v: "bat_horiz", name: "Battery Horizontal", sc: 0.85 },
                                                        { v: "bat_vert", name: "Battery Vertical", sc: 0.78 }
                                                    ]
                                                    delegate: Rectangle {
                                                        required property var modelData
                                                        Layout.fillWidth: true; Layout.preferredHeight: 190; radius: 26; color: root.glass(Theme.bgElevated, 0.55)
                                                        ColumnLayout {
                                                            anchors.centerIn: parent; spacing: 6
                                                            BatteryPackWidget { Layout.alignment: Qt.AlignHCenter; variant: modelData.v; styleMode: root.wStyle; devices: root.widgetDevices; scale: modelData.sc }
                                                            Text { Layout.alignment: Qt.AlignHCenter; text: "+ " + modelData.name; color: Theme.accentPrimary; font.family: "sans-serif"; font.pixelSize: 11; font.bold: true }
                                                        }
                                                        MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("batpack", modelData.v) }
                                                    }
                                                }
                                            }
                                            Repeater {
                                                model: [
                                                    { v: "dev_info_wide_c", name: "Device Info Wide (Circles) 4x2" },
                                                    { v: "dev_info_wide_b", name: "Device Info Wide (Bars) 4x2" },
                                                    { v: "bat_info_bar", name: "Battery Info Bar 4x1" },
                                                    { v: "bat_dev_name", name: "Battery With Device Name 4x2" }
                                                ]
                                                delegate: Rectangle {
                                                    required property var modelData
                                                    Layout.fillWidth: true; Layout.preferredHeight: 190; radius: 26; color: root.glass(Theme.bgElevated, 0.55)
                                                    ColumnLayout {
                                                        anchors.centerIn: parent; spacing: 6
                                                        BatteryPackWidget { Layout.alignment: Qt.AlignHCenter; variant: modelData.v; styleMode: root.wStyle; devices: root.widgetDevices; scale: 0.82 }
                                                        Text { Layout.alignment: Qt.AlignHCenter; text: "+ " + modelData.name; color: Theme.accentPrimary; font.family: "sans-serif"; font.pixelSize: 12; font.bold: true }
                                                    }
                                                    MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("batpack", modelData.v) }
                                                }
                                            }
                                        }

                                        ColumnLayout {
                                            visible: root.widgetSubType === "photo"
                                            Layout.fillWidth: true; spacing: 12
                                            RowLayout {
                                                Layout.fillWidth: true; spacing: 12
                                                Rectangle {
                                                    Layout.fillWidth: true; Layout.preferredHeight: 140; radius: 26; color: root.glass(Theme.bgElevated, 0.55)
                                                    ColumnLayout {
                                                        anchors.centerIn: parent; spacing: 8
                                                        PhotoWidget { Layout.alignment: Qt.AlignHCenter; sizeMode: "2x1"; styleMode: root.wStyle; surfaceOpacity: root.wOpacity; previewMode: true; scale: 0.85 }
                                                        Text { Layout.alignment: Qt.AlignHCenter; text: "+ Add 2X1"; color: Theme.accentPrimary; font.family: "sans-serif"; font.pixelSize: 12; font.bold: true }
                                                    }
                                                    MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("photo", "2x1") }
                                                }
                                                Rectangle {
                                                    Layout.fillWidth: true; Layout.preferredHeight: 200; radius: 26; color: root.glass(Theme.bgElevated, 0.55)
                                                    ColumnLayout {
                                                        anchors.centerIn: parent; spacing: 8
                                                        PhotoWidget { Layout.alignment: Qt.AlignHCenter; sizeMode: "2x2"; styleMode: root.wStyle; surfaceOpacity: root.wOpacity; previewMode: true; scale: 0.78 }
                                                        Text { Layout.alignment: Qt.AlignHCenter; text: "+ Add 2X2 (Square)"; color: Theme.accentPrimary; font.family: "sans-serif"; font.pixelSize: 12; font.bold: true }
                                                    }
                                                    MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("photo", "2x2") }
                                                }
                                            }
                                            Rectangle {
                                                Layout.fillWidth: true; Layout.preferredHeight: 205; radius: 26; color: root.glass(Theme.bgElevated, 0.55)
                                                ColumnLayout {
                                                    anchors.centerIn: parent; spacing: 8
                                                    PhotoWidget { Layout.alignment: Qt.AlignHCenter; sizeMode: "4x2"; styleMode: root.wStyle; surfaceOpacity: root.wOpacity; previewMode: true; scale: 0.82 }
                                                    Text { Layout.alignment: Qt.AlignHCenter; text: "+ Add 4X2"; color: Theme.accentPrimary; font.family: "sans-serif"; font.pixelSize: 12; font.bold: true }
                                                }
                                                MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("photo", "4x2") }
                                            }
                                        }

                                        ColumnLayout {
                                            visible: root.widgetSubType === "screentime"
                                            Layout.fillWidth: true; spacing: 12
                                            RowLayout {
                                                Layout.fillWidth: true; spacing: 12
                                                Rectangle {
                                                    Layout.fillWidth: true; Layout.preferredHeight: 136; radius: 26; color: root.glass(Theme.bgElevated, 0.55)
                                                    ColumnLayout {
                                                        anchors.centerIn: parent; spacing: 6
                                                        ScreenTimeWidget { Layout.alignment: Qt.AlignHCenter; sizeMode: "2x1"; styleMode: root.wStyle; surfaceOpacity: root.wOpacity; scale: 0.85 }
                                                        Text { Layout.alignment: Qt.AlignHCenter; text: "+ Add 2X1"; color: Theme.accentPrimary; font.family: "sans-serif"; font.pixelSize: 12; font.bold: true }
                                                    }
                                                    MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("screentime", "2x1") }
                                                }
                                                Rectangle {
                                                    Layout.fillWidth: true; Layout.preferredHeight: 200; radius: 26; color: root.glass(Theme.bgElevated, 0.55)
                                                    ColumnLayout {
                                                        anchors.centerIn: parent; spacing: 6
                                                        ScreenTimeWidget { Layout.alignment: Qt.AlignHCenter; sizeMode: "2x2"; styleMode: root.wStyle; surfaceOpacity: root.wOpacity; scale: 0.78 }
                                                        Text { Layout.alignment: Qt.AlignHCenter; text: "+ Add 2X2"; color: Theme.accentPrimary; font.family: "sans-serif"; font.pixelSize: 12; font.bold: true }
                                                    }
                                                    MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("screentime", "2x2") }
                                                }
                                            }
                                            Rectangle {
                                                Layout.fillWidth: true; Layout.preferredHeight: 136; radius: 26; color: root.glass(Theme.bgElevated, 0.55)
                                                ColumnLayout {
                                                    anchors.centerIn: parent; spacing: 6
                                                    ScreenTimeWidget { Layout.alignment: Qt.AlignHCenter; sizeMode: "4x1"; styleMode: root.wStyle; surfaceOpacity: root.wOpacity; scale: 0.85 }
                                                    Text { Layout.alignment: Qt.AlignHCenter; text: "+ Add 4X1"; color: Theme.accentPrimary; font.family: "sans-serif"; font.pixelSize: 12; font.bold: true }
                                                }
                                                MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("screentime", "4x1") }
                                            }
                                            Rectangle {
                                                Layout.fillWidth: true; Layout.preferredHeight: 205; radius: 26; color: root.glass(Theme.bgElevated, 0.55)
                                                ColumnLayout {
                                                    anchors.centerIn: parent; spacing: 6
                                                    ScreenTimeWidget { Layout.alignment: Qt.AlignHCenter; sizeMode: "4x2"; styleMode: root.wStyle; surfaceOpacity: root.wOpacity; scale: 0.82 }
                                                    Text { Layout.alignment: Qt.AlignHCenter; text: "+ Add 4X2"; color: Theme.accentPrimary; font.family: "sans-serif"; font.pixelSize: 12; font.bold: true }
                                                }
                                                MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("screentime", "4x2") }
                                            }
                                            GridLayout {
                                                Layout.fillWidth: true; columns: 2; columnSpacing: 12; rowSpacing: 12
                                                Repeater {
                                                    model: [
                                                        { v: "st_bar", lbl: "Screen Time Bar 2x2", sc: 0.78 },
                                                        { v: "st_ring", lbl: "Screen Time Ring 2x2", sc: 0.78 },
                                                        { v: "st_oval", lbl: "Screen Time Oval 2x1", sc: 0.85 },
                                                        { v: "st_oval_2", lbl: "Screen Time Oval 2 (2x1)", sc: 0.85 }
                                                    ]
                                                    delegate: Rectangle {
                                                        required property var modelData
                                                        Layout.fillWidth: true; Layout.preferredHeight: 195; radius: 26; color: root.glass(Theme.bgElevated, 0.55)
                                                        ColumnLayout {
                                                            anchors.centerIn: parent; spacing: 6
                                                            ScreenTimePackWidget { Layout.alignment: Qt.AlignHCenter; variant: modelData.v; styleMode: root.wStyle; scale: modelData.sc }
                                                            Text { Layout.alignment: Qt.AlignHCenter; text: "+ " + modelData.lbl; color: Theme.accentPrimary; font.family: "sans-serif"; font.pixelSize: 11; font.bold: true }
                                                        }
                                                        MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("stpack", modelData.v) }
                                                    }
                                                }
                                            }
                                        }

                                                                                
                                        ColumnLayout {
                                            visible: root.widgetSubType === "games"; Layout.fillWidth: true; spacing: 12
                                            GridLayout {
                                                Layout.fillWidth: true; columns: 2; columnSpacing: 12; rowSpacing: 12
                                                Repeater {
                                                    model: [
                                                        { v: "ttt_ai", lbl: "Tic Tac Toe (AI) 2x2", sc: 0.78 },
                                                        { v: "ttt_2p", lbl: "Tic Tac Toe (2P) 2x2", sc: 0.78 },
                                                        { v: "dino", lbl: "Dino Game 2x2", sc: 0.78 },
                                                        { v: "truth_dare", lbl: "Truth & Dare 2x2", sc: 0.78 },
                                                        { v: "dice_2x2", lbl: "Dice 2x2", sc: 0.78 },
                                                        { v: "dice_1x1", lbl: "Dice Small 1x1", sc: 1.0 }
                                                    ]
                                                    delegate: Rectangle {
                                                        required property var modelData
                                                        Layout.fillWidth: true; Layout.preferredHeight: 195; radius: 26; color: root.glass(Theme.bgElevated, 0.55)
                                                        ColumnLayout {
                                                            anchors.centerIn: parent; spacing: 6
                                                            GamesPackWidget { Layout.alignment: Qt.AlignHCenter; variant: modelData.v; styleMode: root.wStyle; scale: modelData.sc }
                                                            Text { Layout.alignment: Qt.AlignHCenter; text: "+ " + modelData.lbl; color: Theme.accentPrimary; font.family: "sans-serif"; font.pixelSize: 11; font.bold: true }
                                                        }
                                                        MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("gamespack", modelData.v) }
                                                    }
                                                }
                                            }
                                        }

                                        ColumnLayout {
                                            visible: root.widgetSubType === "music"; Layout.fillWidth: true; spacing: 12
                                            GridLayout {
                                                Layout.fillWidth: true; columns: 2; columnSpacing: 12; rowSpacing: 12
                                                Repeater {
                                                    model: [
                                                        { v: "music_player", lbl: "Music Player 2x2" },
                                                        { v: "music_compact", lbl: "Music Compact 2x2" },
                                                        { v: "music_simple", lbl: "Music Simple 2x2" },
                                                        { v: "music_disk", lbl: "Music Disk 2x2" }
                                                    ]
                                                    delegate: Rectangle {
                                                        required property var modelData
                                                        Layout.fillWidth: true; Layout.preferredHeight: 195; radius: 26; color: root.glass(Theme.bgElevated, 0.55)
                                                        ColumnLayout {
                                                            anchors.centerIn: parent; spacing: 6
                                                            MusicPackWidget { Layout.alignment: Qt.AlignHCenter; variant: modelData.v; styleMode: root.wStyle; previewMode: true; scale: 0.78 }
                                                            Text { Layout.alignment: Qt.AlignHCenter; text: "+ " + modelData.lbl; color: Theme.accentPrimary; font.family: "sans-serif"; font.pixelSize: 11; font.bold: true }
                                                        }
                                                        MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("musicpack", modelData.v) }
                                                    }
                                                }
                                            }
                                            Repeater {
                                                model: [
                                                    { v: "music_large_2", lbl: "Music Large 2 (4x2)" },
                                                    { v: "music_bar_2", lbl: "Music Bar 2 (4x2)" },
                                                    { v: "music_large", lbl: "Music Large 4x2" },
                                                    { v: "music_bar", lbl: "Music Bar 4x2" }
                                                ]
                                                delegate: Rectangle {
                                                    required property var modelData
                                                    Layout.fillWidth: true; Layout.preferredHeight: 195; radius: 26; color: root.glass(Theme.bgElevated, 0.55)
                                                    ColumnLayout {
                                                        anchors.centerIn: parent; spacing: 6
                                                        MusicPackWidget { Layout.alignment: Qt.AlignHCenter; variant: modelData.v; styleMode: root.wStyle; previewMode: true; scale: 0.82 }
                                                        Text { Layout.alignment: Qt.AlignHCenter; text: "+ " + modelData.lbl; color: Theme.accentPrimary; font.family: "sans-serif"; font.pixelSize: 12; font.bold: true }
                                                    }
                                                    MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("musicpack", modelData.v) }
                                                }
                                            }
                                        }

                                        
                                        // WEATHER PACK
                                        ColumnLayout {
                                            visible: root.widgetSubType === "Weather"; Layout.fillWidth: true; spacing: 14
                                            GridLayout {
                                                Layout.fillWidth: true; columns: 2; columnSpacing: 14; rowSpacing: 14
                                                Repeater {
                                                    model: [
                                                        { v: "w_location", lbl: "Weather Location 2x2", sc: 0.78 },
                                                        { v: "w_forecast", lbl: "Weather Forecast 2x2", sc: 0.78 },
                                                        { v: "w_aqi", lbl: "Air Quality 2x2", sc: 0.78 },
                                                        { v: "w_uv", lbl: "UV Index 2x2", sc: 0.78 },
                                                        { v: "w_humidity", lbl: "Humidity 2x2", sc: 0.78 },
                                                        { v: "w_visibility", lbl: "Visibility 2x2", sc: 0.78 },
                                                        { v: "w_wind", lbl: "Wind Speed 2x2", sc: 0.78 },
                                                        { v: "w_sun_dual", lbl: "Sunset/SunRise 2x2", sc: 0.78 },
                                                        { v: "w_moon_2x2", lbl: "Moonphase 2x2", sc: 0.78 },
                                                        { v: "w_moon_1x1", lbl: "Moonphase 1x1", sc: 0.95 },
                                                        { v: "w_oval", lbl: "Weather Oval 2x1", sc: 0.9 },
                                                        { v: "w_sunrise", lbl: "SunRise 2x1", sc: 0.9 },
                                                        { v: "w_sunset", lbl: "Sunset 2x1", sc: 0.9 },
                                                        { v: "w_moonrise", lbl: "Moonrise 2x1", sc: 0.9 },
                                                        { v: "w_moonset", lbl: "Moonset 2x1", sc: 0.9 }
                                                    ]
                                                    delegate: Rectangle {
                                                        required property var modelData
                                                        Layout.fillWidth: true; Layout.preferredHeight: 195; radius: 26; color: root.glass(Theme.bgElevated, 0.55)
                                                        ColumnLayout {
                                                            anchors.centerIn: parent; spacing: 6
                                                            WeatherPackWidget { Layout.alignment: Qt.AlignHCenter; variant: modelData.v; styleMode: root.wStyle; previewMode: true; scale: modelData.sc }
                                                            Text { Layout.alignment: Qt.AlignHCenter; text: "+ " + modelData.lbl; color: Theme.accentPrimary; font.family: "sans-serif"; font.pixelSize: 11; font.bold: true }
                                                        }
                                                        MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("weatherpack", modelData.v) }
                                                    }
                                                }
                                            }
                                            Repeater {
                                                model: [
                                                    { v: "w_long", lbl: "Weather Long 4x2" },
                                                    { v: "w_large", lbl: "Weather Large 4x2" },
                                                    { v: "w_large_detail", lbl: "Weather Large Detail 4x2" },
                                                    { v: "w_moon_dual", lbl: "Moonset/MoonRise 4x2" }
                                                ]
                                                delegate: Rectangle {
                                                    required property var modelData
                                                    Layout.fillWidth: true; Layout.preferredHeight: 195; radius: 26; color: root.glass(Theme.bgElevated, 0.55)
                                                    ColumnLayout {
                                                        anchors.centerIn: parent; spacing: 6
                                                        WeatherPackWidget { Layout.alignment: Qt.AlignHCenter; variant: modelData.v; styleMode: root.wStyle; previewMode: true; scale: 0.82 }
                                                        Text { Layout.alignment: Qt.AlignHCenter; text: "+ " + modelData.lbl; color: Theme.accentPrimary; font.family: "sans-serif"; font.pixelSize: 12; font.bold: true }
                                                    }
                                                    MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("weatherpack", modelData.v) }
                                                }
                                            }
                                        }

                                        // CALCULATOR PACK
                                        ColumnLayout {
                                            visible: root.widgetSubType === "Calculator"; Layout.fillWidth: true; spacing: 14
                                            Rectangle {
                                                Layout.fillWidth: true; Layout.preferredHeight: 280; radius: 26; color: root.glass(Theme.bgElevated, 0.55)
                                                ColumnLayout {
                                                    anchors.centerIn: parent; spacing: 8
                                                    CalculatorPackWidget { Layout.alignment: Qt.AlignHCenter; variant: "calc_1"; styleMode: root.wStyle; previewMode: true; scale: 0.68 }
                                                    Text { Layout.alignment: Qt.AlignHCenter; text: "+ Calculator 1 (3x2)"; color: Theme.accentPrimary; font.family: "sans-serif"; font.pixelSize: 12; font.bold: true }
                                                }
                                                MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("calcpack", "calc_1") }
                                            }
                                            Rectangle {
                                                Layout.fillWidth: true; Layout.preferredHeight: 195; radius: 26; color: root.glass(Theme.bgElevated, 0.55)
                                                ColumnLayout {
                                                    anchors.centerIn: parent; spacing: 6
                                                    CalculatorPackWidget { Layout.alignment: Qt.AlignHCenter; variant: "calc_2"; styleMode: root.wStyle; previewMode: true; scale: 0.82 }
                                                    Text { Layout.alignment: Qt.AlignHCenter; text: "+ Calculator 2 (4x2)"; color: Theme.accentPrimary; font.family: "sans-serif"; font.pixelSize: 12; font.bold: true }
                                                }
                                                MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("calcpack", "calc_2") }
                                            }
                                        }

                                        // TELEMETRY & COUNTERS PACK
                                        ColumnLayout {
                                            visible: root.widgetSubType === "Telemetry"; Layout.fillWidth: true; spacing: 14
                                            GridLayout {
                                                Layout.fillWidth: true; columns: 2; columnSpacing: 14; rowSpacing: 14
                                                Repeater {
                                                    model: [
                                                        { v: "tel_mem_1x1", lbl: "Memory Small 1x1", sc: 0.95 },
                                                        { v: "tel_disk_1x1", lbl: "Storage Small 1x1", sc: 0.95 },
                                                        { v: "tel_mem_2x1", lbl: "Memory 1 (2x1)", sc: 0.9 },
                                                        { v: "tel_disk_2x1", lbl: "Storage 1 (2x1)", sc: 0.9 },
                                                        { v: "tel_dual_2x1", lbl: "Memory/Storage 2x1", sc: 0.9 },
                                                        { v: "tel_cpu_1x1", lbl: "CPU Small 1x1", sc: 0.95 },
                                                        { v: "tel_gpu_1x1", lbl: "GPU Small 1x1", sc: 0.95 },
                                                        { v: "tel_cpu_2x1", lbl: "CPU 1 (2x1)", sc: 0.9 },
                                                        { v: "tel_gpu_2x1", lbl: "GPU 1 (2x1)", sc: 0.9 },
                                                        { v: "cnt_square", lbl: "Tap Counter Square 2x2", sc: 0.78 },
                                                        { v: "cnt_oval_2", lbl: "Tap Counter Oval 2 (2x1)", sc: 0.9 },
                                                        { v: "cnt_vert", lbl: "Tap Counter Vertical 1x2", sc: 0.78 },
                                                        { v: "cnt_oval", lbl: "Tap Counter Oval 2x1", sc: 0.9 },
                                                        { v: "cnt_dark", lbl: "Tap Counter 2x2", sc: 0.78 },
                                                        { v: "age_tracker", lbl: "Age Tracker 2x2", sc: 0.78 }
                                                    ]
                                                    delegate: Rectangle {
                                                        required property var modelData
                                                        Layout.fillWidth: true; Layout.preferredHeight: 195; radius: 26; color: root.glass(Theme.bgElevated, 0.55)
                                                        ColumnLayout {
                                                            anchors.centerIn: parent; spacing: 6
                                                            TelemetryPackWidget { Layout.alignment: Qt.AlignHCenter; variant: modelData.v; styleMode: root.wStyle; previewMode: true; scale: modelData.sc }
                                                            Text { Layout.alignment: Qt.AlignHCenter; text: "+ " + modelData.lbl; color: Theme.accentPrimary; font.family: "sans-serif"; font.pixelSize: 11; font.bold: true }
                                                        }
                                                        MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("telpack", modelData.v) }
                                                    }
                                                }
                                            }
                                        }

                                        
                                        // GITHUB PACK
                                        ColumnLayout {
                                            visible: root.widgetSubType === "GitHub"; Layout.fillWidth: true; spacing: 14
                                            Rectangle {
                                                Layout.fillWidth: true; Layout.preferredHeight: 54; radius: 18; color: root.glass(Theme.bgElevated, 0.7)
                                                RowLayout {
                                                    anchors.fill: parent; anchors.margins: 10; spacing: 10
                                                    Text { text: "GitHub:"; color: Theme.textPrimary; font.family: "sans-serif"; font.pixelSize: 12; font.bold: true }
                                                    Rectangle {
                                                        Layout.fillWidth: true; Layout.fillHeight: true; radius: 12; color: root.glass(Theme.bgBase, 0.7)
                                                        TextInput {
                                                            id: ghIn; anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12
                                                            verticalAlignment: TextInput.AlignVCenter; color: Theme.textPrimary; font.family: "sans-serif"; font.pixelSize: 12; clip: true
                                                            onTextChanged: root.ghUserInput = text
                                                            Text { visible: ghIn.text === ""; anchors.verticalCenter: parent.verticalCenter; text: "Enter GitHub username..."; color: Theme.textSecondary; opacity: 0.6; font.pixelSize: 12 }
                                                        }
                                                    }
                                                    Rectangle {
                                                        width: 88; Layout.fillHeight: true; radius: 12; color: Theme.accentPrimary
                                                        Text { anchors.centerIn: parent; text: "Connect"; color: Theme.bgBase; font.family: "sans-serif"; font.pixelSize: 12; font.bold: true }
                                                        MouseArea {
                                                            anchors.fill: parent
                                                            onClicked: {
                                                                var u = ghIn.text.trim()
                                                                if (u !== "") {
                                                                    ghSaveProc.command = ["sh", "-c", "mkdir -p ~/.config/quickshell && printf '%s' '" + u + "' > ~/.config/quickshell/github_user.txt && rm -f /tmp/devx_gh_*.json"]
                                                                    ghSaveProc.running = true
                                                                    root.ghUserInput = u
                                                                }
                                                            }
                                                        }
                                                    }
                                                }
                                            }
                                            Repeater {
                                                model: [
                                                    { v: "gh_overview", lbl: "GitHub Overview 4x2" },
                                                    { v: "gh_heatmap", lbl: "GitHub Contributions 4x2" },
                                                    { v: "gh_streak", lbl: "GitHub Streak 4x2" },
                                                    { v: "gh_pinned", lbl: "GitHub Pinned Repos 4x2" }
                                                ]
                                                delegate: Rectangle {
                                                    required property var modelData
                                                    Layout.fillWidth: true; Layout.preferredHeight: 195; radius: 26; color: root.glass(Theme.bgElevated, 0.55)
                                                    ColumnLayout {
                                                        anchors.centerIn: parent; spacing: 6
                                                        GitHubPackWidget { Layout.alignment: Qt.AlignHCenter; variant: modelData.v; styleMode: root.wStyle; previewMode: root.ghUserInput === ""; usernameOverride: root.ghUserInput; scale: 0.82 }
                                                        Text { Layout.alignment: Qt.AlignHCenter; text: "+ " + modelData.lbl; color: Theme.accentPrimary; font.family: "sans-serif"; font.pixelSize: 12; font.bold: true }
                                                    }
                                                    MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("githubpack", modelData.v) }
                                                }
                                            }
                                        }

                                        // SKILLS PACK (43 x 1x1)
                                        ColumnLayout {
                                            visible: root.widgetSubType === "Skills"; Layout.fillWidth: true; spacing: 14
                                            GridLayout {
                                                Layout.fillWidth: true; columns: 4; columnSpacing: 12; rowSpacing: 12
                                                Repeater {
                                                    model: [
                                                        { v: "sk_cpp", lbl: "C++" }, { v: "sk_python", lbl: "Python" }, { v: "sk_js", lbl: "JS" }, { v: "sk_html", lbl: "HTML5" },
                                                        { v: "sk_css", lbl: "CSS3" }, { v: "sk_tailwind", lbl: "Tailwind" }, { v: "sk_sqlite", lbl: "SQLite" }, { v: "sk_godot", lbl: "Godot" },
                                                        { v: "sk_arch", lbl: "Arch" }, { v: "sk_linux", lbl: "Linux" }, { v: "sk_nvim", lbl: "Neovim" }, { v: "sk_git", lbl: "Git" },
                                                        { v: "sk_obsidian", lbl: "Obsidian" }, { v: "sk_ts", lbl: "TypeScript" }, { v: "sk_rust", lbl: "Rust" }, { v: "sk_go", lbl: "Go" },
                                                        { v: "sk_c", lbl: "C" }, { v: "sk_qt", lbl: "Qt/QML" }, { v: "sk_bash", lbl: "Bash" }, { v: "sk_react", lbl: "React" },
                                                        { v: "sk_next", lbl: "Next.js" }, { v: "sk_vue", lbl: "Vue" }, { v: "sk_node", lbl: "Node.js" }, { v: "sk_docker", lbl: "Docker" },
                                                        { v: "sk_k8s", lbl: "K8s" }, { v: "sk_pg", lbl: "Postgres" }, { v: "sk_redis", lbl: "Redis" }, { v: "sk_hypr", lbl: "Hyprland" },
                                                        { v: "sk_wayland", lbl: "Wayland" }, { v: "sk_cmake", lbl: "CMake" }, { v: "sk_llvm", lbl: "LLVM" }, { v: "sk_verilog", lbl: "Verilog" },
                                                        { v: "sk_matlab", lbl: "MATLAB" }, { v: "sk_pytorch", lbl: "PyTorch" }, { v: "sk_tf", lbl: "TF" }, { v: "sk_vite", lbl: "Vite" },
                                                        { v: "sk_svelte", lbl: "Svelte" }, { v: "sk_graphql", lbl: "GraphQL" }, { v: "sk_nginx", lbl: "Nginx" }, { v: "sk_figma", lbl: "Figma" },
                                                        { v: "sk_blender", lbl: "Blender" }, { v: "sk_vscode", lbl: "VSCode" }, { v: "sk_gh", lbl: "GitHub" }
                                                    ]
                                                    delegate: Rectangle {
                                                        required property var modelData
                                                        Layout.fillWidth: true; Layout.preferredHeight: 132; radius: 22; color: root.glass(Theme.bgElevated, 0.55)
                                                        ColumnLayout {
                                                            anchors.centerIn: parent; spacing: 6
                                                            SkillsPackWidget { Layout.alignment: Qt.AlignHCenter; variant: modelData.v; styleMode: root.wStyle; previewMode: true; scale: 0.9 }
                                                            Text { Layout.alignment: Qt.AlignHCenter; text: "+ " + modelData.lbl; color: Theme.accentPrimary; font.family: "sans-serif"; font.pixelSize: 10; font.bold: true }
                                                        }
                                                        MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("skillspack", modelData.v) }
                                                    }
                                                }
                                            }
                                        }

                                        // 4) CALENDAR (все 20+ виджетов календаря)
                                        ColumnLayout {
                                            visible: root.widgetSubType === "calendar"
                                            Layout.fillWidth: true; spacing: 12

                                            GridLayout {
                                                Layout.fillWidth: true; columns: 2; columnSpacing: 12; rowSpacing: 12
                                                Repeater {
                                                    model: [
                                                        { id: "month_2x2", name: "Month 2x2", wtype: "month", wsize: "2x2", sc: 0.78 },
                                                        { id: "date_big", name: "Date Big 2x2", wtype: "calpack", wsize: "date_big", sc: 0.78 },
                                                        { id: "date_time_box", name: "Date Time Box 2x2", wtype: "calpack", wsize: "date_time_box", sc: 0.78 },
                                                        { id: "date_time_block", name: "Date Time Block 2x2", wtype: "calpack", wsize: "date_time_block", sc: 0.78 },
                                                        { id: "date_dot_2", name: "Date Dot Matrix 2x2", wtype: "calpack", wsize: "date_dot_2", sc: 0.78 },
                                                        { id: "day_stack", name: "Day Stack 2x2", wtype: "calpack", wsize: "day_stack", sc: 0.78 },
                                                        { id: "cal_day", name: "Calendar Day 2x2", wtype: "calpack", wsize: "cal_day", sc: 0.78 },
                                                        { id: "date_slash", name: "Date Slash 2x2", wtype: "calpack", wsize: "date_slash", sc: 0.78 },
                                                        { id: "flip_date", name: "Flip Date 2x2", wtype: "calpack", wsize: "flip_date", sc: 0.78 },
                                                        { id: "day_prog", name: "Day Progress 2x2", wtype: "calpack", wsize: "day_prog", sc: 0.78 },
                                                        { id: "month_prog", name: "Month Progress 2x2", wtype: "calpack", wsize: "month_prog", sc: 0.78 },
                                                        { id: "year_prog", name: "Year Progress 2x2", wtype: "calpack", wsize: "year_prog", sc: 0.78 },
                                                        { id: "cal_mini", name: "Calendar Mini 1x1", wtype: "calpack", wsize: "cal_mini", sc: 1.0 },
                                                        { id: "day_oval", name: "Day Oval 2x1", wtype: "calpack", wsize: "day_oval", sc: 0.85 },
                                                        { id: "date_oval", name: "Date Oval 2x1", wtype: "calpack", wsize: "date_oval", sc: 0.85 },
                                                        { id: "date_oval_2", name: "Date Oval 2 (2x1)", wtype: "calpack", wsize: "date_oval_2", sc: 0.85 }
                                                    ]
                                                    delegate: Rectangle {
                                                        required property var modelData
                                                        Layout.fillWidth: true; Layout.preferredHeight: 195; radius: 26; color: root.glass(Theme.bgElevated, 0.55)
                                                        ColumnLayout {
                                                            anchors.centerIn: parent; spacing: 6
                                                            MonthCalendarWidget { visible: modelData.wtype === "month"; Layout.alignment: Qt.AlignHCenter; sizeMode: "2x2"; styleMode: root.wStyle; surfaceOpacity: root.wOpacity; scale: modelData.sc }
                                                            CalendarPackWidget { visible: modelData.wtype === "calpack"; Layout.alignment: Qt.AlignHCenter; variant: modelData.wsize; styleMode: root.wStyle; surfaceOpacity: root.wOpacity; scale: modelData.sc }
                                                            Text { Layout.alignment: Qt.AlignHCenter; text: "+ " + modelData.name; color: Theme.accentPrimary; font.family: "sans-serif"; font.pixelSize: 11; font.bold: true }
                                                        }
                                                        MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop(modelData.wtype, modelData.wsize) }
                                                    }
                                                }
                                            }

                                            // Широкие 4x2 календарные виджеты
                                            Repeater {
                                                model: [
                                                    { id: "two_cal", name: "Two Calendars 4x2", wtype: "month", wsize: "4x2" },
                                                    { id: "five_days", name: "5 Days Calendar 4x2", wtype: "calpack", wsize: "five_days" },
                                                    { id: "cal_month", name: "Calendar Month 4x2", wtype: "calpack", wsize: "cal_month" },
                                                    { id: "event_cal", name: "Event Calendar 4x2", wtype: "calpack", wsize: "event_cal" },
                                                    { id: "cal_large", name: "Calendar Large 4x2", wtype: "calpack", wsize: "cal_large" },
                                                    { id: "cal_bar", name: "Calendar Bar 4x2", wtype: "calpack", wsize: "cal_bar" },
                                                    { id: "cal_bar_2", name: "Calendar Bar 2 (4x2)", wtype: "calpack", wsize: "cal_bar_2" }
                                                ]
                                                delegate: Rectangle {
                                                    required property var modelData
                                                    Layout.fillWidth: true; Layout.preferredHeight: 195; radius: 26; color: root.glass(Theme.bgElevated, 0.55)
                                                    ColumnLayout {
                                                        anchors.centerIn: parent; spacing: 6
                                                        MonthCalendarWidget { visible: modelData.wtype === "month"; Layout.alignment: Qt.AlignHCenter; sizeMode: "4x2"; styleMode: root.wStyle; surfaceOpacity: root.wOpacity; scale: 0.82 }
                                                        CalendarPackWidget { visible: modelData.wtype === "calpack"; Layout.alignment: Qt.AlignHCenter; variant: modelData.wsize; styleMode: root.wStyle; surfaceOpacity: root.wOpacity; scale: 0.82 }
                                                        Text { Layout.alignment: Qt.AlignHCenter; text: "+ " + modelData.name; color: Theme.accentPrimary; font.family: "sans-serif"; font.pixelSize: 12; font.bold: true }
                                                    }
                                                    MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop(modelData.wtype, modelData.wsize) }
                                                }
                                            }
                                        }


                                        // 5) TODAY (2x1, 2x2, 4x2)
                                        ColumnLayout {
                                            visible: root.widgetSubType === "today"
                                            Layout.fillWidth: true; spacing: 12
                                            RowLayout {
                                                Layout.fillWidth: true; spacing: 12
                                                Rectangle {
                                                    Layout.fillWidth: true; Layout.preferredHeight: 136; radius: 26; color: root.glass(Theme.bgElevated, 0.55)
                                                    ColumnLayout {
                                                        anchors.centerIn: parent; spacing: 6
                                                        TodayCalendarWidget { Layout.alignment: Qt.AlignHCenter; sizeMode: "2x1"; styleMode: root.wStyle; surfaceOpacity: root.wOpacity; scale: 0.85 }
                                                        Text { Layout.alignment: Qt.AlignHCenter; text: "+ Add 2X1"; color: Theme.accentPrimary; font.family: "sans-serif"; font.pixelSize: 12; font.bold: true }
                                                    }
                                                    MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("today", "2x1") }
                                                }
                                                Rectangle {
                                                    Layout.fillWidth: true; Layout.preferredHeight: 200; radius: 26; color: root.glass(Theme.bgElevated, 0.55)
                                                    ColumnLayout {
                                                        anchors.centerIn: parent; spacing: 6
                                                        TodayCalendarWidget { Layout.alignment: Qt.AlignHCenter; sizeMode: "2x2"; styleMode: root.wStyle; surfaceOpacity: root.wOpacity; scale: 0.78 }
                                                        Text { Layout.alignment: Qt.AlignHCenter; text: "+ Add 2X2"; color: Theme.accentPrimary; font.family: "sans-serif"; font.pixelSize: 12; font.bold: true }
                                                    }
                                                    MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("today", "2x2") }
                                                }
                                            }
                                            Rectangle {
                                                Layout.fillWidth: true; Layout.preferredHeight: 205; radius: 26; color: root.glass(Theme.bgElevated, 0.55)
                                                ColumnLayout {
                                                    anchors.centerIn: parent; spacing: 6
                                                    TodayCalendarWidget { Layout.alignment: Qt.AlignHCenter; sizeMode: "4x2"; styleMode: root.wStyle; surfaceOpacity: root.wOpacity; scale: 0.82 }
                                                    Text { Layout.alignment: Qt.AlignHCenter; text: "+ Add 4X2"; color: Theme.accentPrimary; font.family: "sans-serif"; font.pixelSize: 12; font.bold: true }
                                                }
                                                MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("today", "4x2") }
                                            }
                                        }

                                        // 6) REMINDERS (2x1, 2x2, 4x2)
                                        ColumnLayout {
                                            visible: root.widgetSubType === "reminders"
                                            Layout.fillWidth: true; spacing: 12
                                            RowLayout {
                                                Layout.fillWidth: true; spacing: 12
                                                Rectangle {
                                                    Layout.fillWidth: true; Layout.preferredHeight: 136; radius: 26; color: root.glass(Theme.bgElevated, 0.55)
                                                    ColumnLayout {
                                                        anchors.centerIn: parent; spacing: 6
                                                        RemindersWidget { Layout.alignment: Qt.AlignHCenter; sizeMode: "2x1"; styleMode: root.wStyle; surfaceOpacity: root.wOpacity; scale: 0.85 }
                                                        Text { Layout.alignment: Qt.AlignHCenter; text: "+ Add 2X1"; color: Theme.accentPrimary; font.family: "sans-serif"; font.pixelSize: 12; font.bold: true }
                                                    }
                                                    MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("reminders", "2x1") }
                                                }
                                                Rectangle {
                                                    Layout.fillWidth: true; Layout.preferredHeight: 200; radius: 26; color: root.glass(Theme.bgElevated, 0.55)
                                                    ColumnLayout {
                                                        anchors.centerIn: parent; spacing: 6
                                                        RemindersWidget { Layout.alignment: Qt.AlignHCenter; sizeMode: "2x2"; styleMode: root.wStyle; surfaceOpacity: root.wOpacity; scale: 0.78 }
                                                        Text { Layout.alignment: Qt.AlignHCenter; text: "+ Add 2X2"; color: Theme.accentPrimary; font.family: "sans-serif"; font.pixelSize: 12; font.bold: true }
                                                    }
                                                    MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("reminders", "2x2") }
                                                }
                                            }
                                            Rectangle {
                                                Layout.fillWidth: true; Layout.preferredHeight: 205; radius: 26; color: root.glass(Theme.bgElevated, 0.55)
                                                ColumnLayout {
                                                    anchors.centerIn: parent; spacing: 6
                                                    RemindersWidget { Layout.alignment: Qt.AlignHCenter; sizeMode: "4x2"; styleMode: root.wStyle; surfaceOpacity: root.wOpacity; scale: 0.82 }
                                                    Text { Layout.alignment: Qt.AlignHCenter; text: "+ Add 4X2"; color: Theme.accentPrimary; font.family: "sans-serif"; font.pixelSize: 12; font.bold: true }
                                                }
                                                MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("reminders", "4x2") }
                                            }
                                        }

                                        // 7) ACTIVITY (2x1, 2x2, 4x2)
                                        ColumnLayout {
                                            visible: root.widgetSubType === "activity"
                                            Layout.fillWidth: true; spacing: 12
                                            RowLayout {
                                                Layout.fillWidth: true; spacing: 12
                                                Rectangle {
                                                    Layout.fillWidth: true; Layout.preferredHeight: 136; radius: 26; color: root.glass(Theme.bgElevated, 0.55)
                                                    ColumnLayout {
                                                        anchors.centerIn: parent; spacing: 6
                                                        ActivityWidget { Layout.alignment: Qt.AlignHCenter; sizeMode: "2x1"; styleMode: root.wStyle; surfaceOpacity: root.wOpacity; scale: 0.85 }
                                                        Text { Layout.alignment: Qt.AlignHCenter; text: "+ Add 2X1"; color: Theme.accentPrimary; font.family: "sans-serif"; font.pixelSize: 12; font.bold: true }
                                                    }
                                                    MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("activity", "2x1") }
                                                }
                                                Rectangle {
                                                    Layout.fillWidth: true; Layout.preferredHeight: 200; radius: 26; color: root.glass(Theme.bgElevated, 0.55)
                                                    ColumnLayout {
                                                        anchors.centerIn: parent; spacing: 6
                                                        ActivityWidget { Layout.alignment: Qt.AlignHCenter; sizeMode: "2x2"; styleMode: root.wStyle; surfaceOpacity: root.wOpacity; scale: 0.78 }
                                                        Text { Layout.alignment: Qt.AlignHCenter; text: "+ Add 2X2"; color: Theme.accentPrimary; font.family: "sans-serif"; font.pixelSize: 12; font.bold: true }
                                                    }
                                                    MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("activity", "2x2") }
                                                }
                                            }
                                            Rectangle {
                                                Layout.fillWidth: true; Layout.preferredHeight: 205; radius: 26; color: root.glass(Theme.bgElevated, 0.55)
                                                ColumnLayout {
                                                    anchors.centerIn: parent; spacing: 6
                                                    ActivityWidget { Layout.alignment: Qt.AlignHCenter; sizeMode: "4x2"; styleMode: root.wStyle; surfaceOpacity: root.wOpacity; scale: 0.82 }
                                                    Text { Layout.alignment: Qt.AlignHCenter; text: "+ Add 4X2"; color: Theme.accentPrimary; font.family: "sans-serif"; font.pixelSize: 12; font.bold: true }
                                                }
                                                MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("activity", "4x2") }
                                            }
                                        }

                                        // 8) ANALOG CLOCK (2x1, 2x2)
                                        ColumnLayout {
                                            visible: root.widgetSubType === "analog"
                                            Layout.fillWidth: true; spacing: 12
                                            RowLayout {
                                                Layout.fillWidth: true; spacing: 12
                                                Rectangle {
                                                    Layout.fillWidth: true; Layout.preferredHeight: 140; radius: 26; color: root.glass(Theme.bgElevated, 0.55)
                                                    ColumnLayout {
                                                        anchors.centerIn: parent; spacing: 6
                                                        AnalogClockWidget { Layout.alignment: Qt.AlignHCenter; sizeMode: "2x1"; styleMode: root.wStyle; surfaceOpacity: root.wOpacity; scale: 0.85 }
                                                        Text { Layout.alignment: Qt.AlignHCenter; text: "+ Add 2X1"; color: Theme.accentPrimary; font.family: "sans-serif"; font.pixelSize: 12; font.bold: true }
                                                    }
                                                    MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("analog", "2x1") }
                                                }
                                                Rectangle {
                                                    Layout.fillWidth: true; Layout.preferredHeight: 200; radius: 26; color: root.glass(Theme.bgElevated, 0.55)
                                                    ColumnLayout {
                                                        anchors.centerIn: parent; spacing: 6
                                                        AnalogClockWidget { Layout.alignment: Qt.AlignHCenter; sizeMode: "2x2"; styleMode: root.wStyle; surfaceOpacity: root.wOpacity; scale: 0.78 }
                                                        Text { Layout.alignment: Qt.AlignHCenter; text: "+ Add 2X2"; color: Theme.accentPrimary; font.family: "sans-serif"; font.pixelSize: 12; font.bold: true }
                                                    }
                                                    MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("analog", "2x2") }
                                                }
                                            }
                                            GridLayout {
                                                Layout.fillWidth: true; columns: 2; columnSpacing: 12; rowSpacing: 12
                                                Repeater {
                                                    model: [
                                                        { v: "analog_day", name: "Analog Day 2x2", sc: 0.78 },
                                                        { v: "analog_clean", name: "Analog Clean 2x2", sc: 0.78 },
                                                        { v: "analog_dots", name: "Analog Dots 2x2", sc: 0.78 },
                                                        { v: "week_days", name: "Week Days 2x2", sc: 0.78 },
                                                        { v: "analog_rays", name: "Analog Rays 2x2", sc: 0.78 },
                                                        { v: "analog_big_nums", name: "Analog Big Nums 2x2", sc: 0.78 },
                                                        { v: "analog_conc", name: "Matrix BCD 2x2", sc: 0.78 },
                                                        { v: "hybrid_oval", name: "Hybrid Clock Oval 2x1", sc: 0.85 }
                                                    ]
                                                    delegate: Rectangle {
                                                        required property var modelData
                                                        Layout.fillWidth: true; Layout.preferredHeight: 195; radius: 26; color: root.glass(Theme.bgElevated, 0.55)
                                                        ColumnLayout {
                                                            anchors.centerIn: parent; spacing: 6
                                                            ClockPackWidget { Layout.alignment: Qt.AlignHCenter; variant: modelData.v; styleMode: root.wStyle; devices: root.widgetDevices; scale: modelData.sc }
                                                            Text { Layout.alignment: Qt.AlignHCenter; text: "+ " + modelData.name; color: Theme.accentPrimary; font.family: "sans-serif"; font.pixelSize: 11; font.bold: true }
                                                        }
                                                        MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("clockpack", modelData.v) }
                                                    }
                                                }
                                            }
                                            Repeater {
                                                model: [
                                                    { v: "analog_with_day", name: "Analog Clock With Day 4x2" },
                                                    { v: "hybrid_large", name: "Hybrid Clock Large 4x2" }
                                                ]
                                                delegate: Rectangle {
                                                    required property var modelData
                                                    Layout.fillWidth: true; Layout.preferredHeight: 195; radius: 26; color: root.glass(Theme.bgElevated, 0.55)
                                                    ColumnLayout {
                                                        anchors.centerIn: parent; spacing: 6
                                                        ClockPackWidget { Layout.alignment: Qt.AlignHCenter; variant: modelData.v; styleMode: root.wStyle; devices: root.widgetDevices; scale: 0.82 }
                                                        Text { Layout.alignment: Qt.AlignHCenter; text: "+ " + modelData.name; color: Theme.accentPrimary; font.family: "sans-serif"; font.pixelSize: 12; font.bold: true }
                                                    }
                                                    MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("clockpack", modelData.v) }
                                                }
                                            }
                                        }

                                        // 9) DUAL CLOCK (2x1, 2x2, 4x1, 4x2)
                                    ColumnLayout {
                                        visible: root.widgetSubType === "dualclock"; Layout.fillWidth: true; spacing: 12

                                        GridLayout {
                                            Layout.fillWidth: true; columns: 2; columnSpacing: 12; rowSpacing: 12
                                            Repeater {
                                                model: [
                                                    { st: "digital_red", sz: "2x2", lbl: "Digital Red 2x2" },
                                                    { st: "digital_boxed", sz: "2x2", lbl: "Digital Boxed 2x2" },
                                                    { st: "digital_3d", sz: "2x2", lbl: "Digital 3D 2x2" },
                                                    { st: "clock_calendar", sz: "2x2", lbl: "Clock Calendar 2x2" },
                                                    { st: "time_stack", sz: "2x2", lbl: "Time Stack 2x2" },
                                                    { st: "digital_geo", sz: "2x2", lbl: "Digital Geo 2x2" },
                                                    { st: "digital_tall", sz: "2x2", lbl: "Digital Tall 2x2" },
                                                    { st: "digital_block", sz: "2x2", lbl: "Digital Block 2x2" },
                                                    { st: "clock_mini", sz: "1x1", lbl: "Clock Mini 1x1" },
                                                    { st: "clock_vert", sz: "1x2", lbl: "Clock Vertical 1x2" },
                                                    { st: "time_ampm", sz: "2x1", lbl: "Time AM/PM 2x1" },
                                                    { st: "time_horiz", sz: "2x1", lbl: "Time Horizontal 2x1" },
                                                    { st: "its_time", sz: "2x1", lbl: "It's Time 2x1" },
                                                    { st: "time_pill", sz: "2x1", lbl: "Time Pill 2x1" },
                                                    { st: "digital_sketch", sz: "2x2", lbl: "Digital Sketch 2x2" },
                                                    { st: "digital_solid", sz: "2x2", lbl: "Digital Solid 2x2" },
                                                    { st: "digital_nested", sz: "2x2", lbl: "Digital Nested 2x2" },
                                                    { st: "digital_outline", sz: "2x2", lbl: "Digital Outline 2x2" },
                                                    { st: "digital_serif", sz: "2x2", lbl: "Digital Serif 2x2" }
                                                ]
                                                delegate: Rectangle {
                                                    required property var modelData
                                                    Layout.fillWidth: true; Layout.preferredHeight: 200; radius: 22; color: root.glass(Theme.bgBase, 0.45)
                                                    ColumnLayout {
                                                        anchors.fill: parent; anchors.margins: 10; spacing: 6
                                                        Item {
                                                            Layout.fillWidth: true; Layout.fillHeight: true
                                                            DigitalClockPackWidget { anchors.centerIn: parent; sizeMode: modelData.sz; variant: modelData.st; styleMode: root.wStyle; surfaceOpacity: 1.0; scale: 0.82 }
                                                        }
                                                        Text { Layout.alignment: Qt.AlignHCenter; text: "+ " + modelData.lbl; color: Theme.accentPrimary; font.family: "sans-serif"; font.pixelSize: 11; font.bold: true }
                                                    }
                                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.addWidgetToDesktop("digitalpack", modelData.sz, modelData.st) }
                                                }
                                            }
                                        }
                                        Repeater {
                                            model: [
                                                { st: "digital_large", sz: "4x2", lbl: "Digital Large 4x2" },
                                                { st: "digital_stencil", sz: "4x2", lbl: "Digital Stencil 4x2" },
                                                { st: "digital_thin", sz: "4x2", lbl: "Digital Thin 4x2" },
                                                { st: "clock_mixed", sz: "4x2", lbl: "Clock Mixed 4x2" },
                                                { st: "clock_bold", sz: "4x2", lbl: "Clock Bold 4x2" }
                                            ]
                                            delegate: Rectangle {
                                                required property var modelData
                                                Layout.fillWidth: true; Layout.preferredHeight: 190; radius: 22; color: root.glass(Theme.bgBase, 0.45)
                                                ColumnLayout {
                                                    anchors.fill: parent; anchors.margins: 10; spacing: 6
                                                    Item {
                                                        Layout.fillWidth: true; Layout.fillHeight: true
                                                        DigitalClockPackWidget { anchors.centerIn: parent; sizeMode: modelData.sz; variant: modelData.st; styleMode: root.wStyle; surfaceOpacity: 1.0; scale: 0.80 }
                                                    }
                                                    Text { Layout.alignment: Qt.AlignHCenter; text: "+ " + modelData.lbl; color: Theme.accentPrimary; font.family: "sans-serif"; font.pixelSize: 11; font.bold: true }
                                                }
                                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.addWidgetToDesktop("digitalpack", modelData.sz, modelData.st) }
                                            }
                                        }
                                            Rectangle {
                                                Layout.fillWidth: true; Layout.preferredHeight: 205; radius: 26; color: root.glass(Theme.bgElevated, 0.55)
                                                ColumnLayout {
                                                    anchors.centerIn: parent; spacing: 6
                                                    DualAnalogWidget { Layout.alignment: Qt.AlignHCenter; styleMode: root.wStyle; surfaceOpacity: root.wOpacity; scale: 0.82 }
                                                    Text { Layout.alignment: Qt.AlignHCenter; text: "+ Add 4X2 (Analog)"; color: Theme.accentPrimary; font.family: "sans-serif"; font.pixelSize: 12; font.bold: true }
                                                }
                                                MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("dualanalog", "4x2") }
                                            }
                                            RowLayout {
                                                Layout.fillWidth: true; spacing: 12
                                                Rectangle {
                                                    Layout.fillWidth: true; Layout.preferredHeight: 136; radius: 26; color: root.glass(Theme.bgElevated, 0.55)
                                                    ColumnLayout {
                                                        anchors.centerIn: parent; spacing: 6
                                                        DualClockWidget { Layout.alignment: Qt.AlignHCenter; sizeMode: "2x1"; styleMode: root.wStyle; surfaceOpacity: root.wOpacity; scale: 0.85 }
                                                        Text { Layout.alignment: Qt.AlignHCenter; text: "+ Add 2X1"; color: Theme.accentPrimary; font.family: "sans-serif"; font.pixelSize: 12; font.bold: true }
                                                    }
                                                    MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("dualclock", "2x1") }
                                                }
                                                Rectangle {
                                                    Layout.fillWidth: true; Layout.preferredHeight: 200; radius: 26; color: root.glass(Theme.bgElevated, 0.55)
                                                    ColumnLayout {
                                                        anchors.centerIn: parent; spacing: 6
                                                        DualClockWidget { Layout.alignment: Qt.AlignHCenter; sizeMode: "2x2"; styleMode: root.wStyle; surfaceOpacity: root.wOpacity; scale: 0.78 }
                                                        Text { Layout.alignment: Qt.AlignHCenter; text: "+ Add 2X2"; color: Theme.accentPrimary; font.family: "sans-serif"; font.pixelSize: 12; font.bold: true }
                                                    }
                                                    MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("dualclock", "2x2") }
                                                }
                                            }
                                            Rectangle {
                                                Layout.fillWidth: true; Layout.preferredHeight: 136; radius: 26; color: root.glass(Theme.bgElevated, 0.55)
                                                ColumnLayout {
                                                    anchors.centerIn: parent; spacing: 6
                                                    DualClockWidget { Layout.alignment: Qt.AlignHCenter; sizeMode: "4x1"; styleMode: root.wStyle; surfaceOpacity: root.wOpacity; scale: 0.85 }
                                                    Text { Layout.alignment: Qt.AlignHCenter; text: "+ Add 4X1"; color: Theme.accentPrimary; font.family: "sans-serif"; font.pixelSize: 12; font.bold: true }
                                                }
                                                MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("dualclock", "4x1") }
                                            }
                                            Rectangle {
                                                Layout.fillWidth: true; Layout.preferredHeight: 205; radius: 26; color: root.glass(Theme.bgElevated, 0.55)
                                                ColumnLayout {
                                                    anchors.centerIn: parent; spacing: 6
                                                    DualClockWidget { Layout.alignment: Qt.AlignHCenter; sizeMode: "4x2"; styleMode: root.wStyle; surfaceOpacity: root.wOpacity; scale: 0.82 }
                                                    Text { Layout.alignment: Qt.AlignHCenter; text: "+ Add 4X2"; color: Theme.accentPrimary; font.family: "sans-serif"; font.pixelSize: 12; font.bold: true }
                                                }
                                                MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("dualclock", "4x2") }
                                            }
                                        }
                                    }
                                }

                                RowLayout {
                                    Layout.fillWidth: true; spacing: 10
                                    RowLayout {
                                        spacing: 6
                                        Repeater {
                                            model: ["auto", "light", "dark"]
                                            delegate: Rectangle {
                                                required property string modelData
                                                height: 36; width: 68; radius: 18
                                                readonly property bool isSel: root.wStyle === modelData
                                                color: isSel ? Theme.accentPrimary : root.glass(Theme.bgElevated, 0.65)
                                                Text { anchors.centerIn: parent; text: modelData.toUpperCase(); color: isSel ? Theme.bgBase : Theme.textPrimary; font.family: "sans-serif"; font.pixelSize: 11; font.bold: true }
                                                MouseArea { anchors.fill: parent; onClicked: {
                                                    root.wStyle = modelData
                                                    root.activeWidgets = root.activeWidgets.map(w => Object.assign({}, w, { styleMode: modelData }))
                                                    root.saveWidgetSettings({ widgets: root.activeWidgets })
                                                } }
                                            }
                                        }
                                    }
                                    Item { Layout.fillWidth: true }
                                    Rectangle {
                                        height: 40; width: 210; radius: 20; color: Theme.accentPrimary
                                        Text { anchors.centerIn: parent; text: "Move on Desktop"; color: Theme.bgBase; font.family: "sans-serif"; font.pixelSize: 13; font.bold: true }
                                        MouseArea {
                                            anchors.fill: parent
                                            onClicked: {
                                                root.wEditMode = true
                                                root.saveWidgetSettings({ editMode: true })
                                                root.open = false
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
}
