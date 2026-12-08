import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../../theme"

PanelWindow {
    id: root

    IpcHandler {
        target: "settings"
        function toggle(): void { root.toggle() }
    }

    property bool open: false
    property int currentTab: 0 // 0: Display, 1: Cursor, 2: Keybinds, 3: Widgets
    property real tabReveal: 1.0

    property string statusMsg: ""
    property bool statusIsError: false

    // --- Данные экрана ---
    property var monitors: []
    property int selectedMonitorIndex: 0
    readonly property var activeMonitor: (selectedMonitorIndex >= 0 && selectedMonitorIndex < monitors.length) ? monitors[selectedMonitorIndex] : null
    property string draftMode: ""
    property real draftScale: 1.0
    property string hzFilter: "ALL"

    // --- Данные курсора ---
    property var cursorThemes: []
    property string activeCursorTheme: ""
    property int activeCursorSize: 24
    property string draftCursorTheme: ""
    property int draftCursorSize: 24
    property string cursorSearch: ""

    // --- Данные горячих клавиш ---
    property string mainModName: "SUPER"
    property var keybinds: []
    property string bindSearch: ""
    property int editingBindLine: -1
    property string editingBindTitle: ""
    property string editingBindOldCombo: ""
    property bool capturingKeys: false
    property string capturedCombo: ""
    property string liveHeldPreview: ""

    readonly property string scriptPath: Quickshell.env("HOME") + "/.config/quickshell/scripts/settings_manager.py"

    readonly property var navItems: [
        { title: "Display & Scale", sub: "Resolution & Upscale", icon: "󰍹" },
        { title: "Cursor",          sub: "Themes & Size",        icon: "󰇀" },
        { title: "Keybindings",     sub: "Dynamic Shortcuts",    icon: "󰌌" },
        { title: "Widgets",         sub: "Editor & Modules",     icon: "󰜬" }
    ]

    readonly property var upscalePresets: [1.0, 1.25, 1.5, 1.75, 2.0]
    readonly property var cursorSizes: [16, 20, 24, 28, 32, 40, 48]

    function glass(c, alpha) {
        return Qt.alpha(c, alpha)
    }

    function notify(msg, isErr) {
        statusMsg = msg
        statusIsError = !!isErr
        statusClearTimer.restart()
    }

    function toggle() {
        open = !open
        if (open) {
            reloadState()
            keyScope.forceActiveFocus()
        } else {
            cancelCapture()
        }
    }

    function switchTab(idx) {
        if (currentTab === idx) return
        cancelCapture()
        currentTab = idx
        tabReveal = 0.0
        tabRevealAnim.restart()
    }

    function reloadState() {
        stateProc.running = false
        stateProc.running = true
    }

    function selectMonitor(idx) {
        if (idx < 0 || idx >= monitors.length) return
        selectedMonitorIndex = idx
        const m = monitors[idx]
        draftMode = m.currentMode
        draftScale = m.scale
        hzFilter = "ALL"
    }

    function filteredModes() {
        if (!activeMonitor || !activeMonitor.modes) return []
        if (hzFilter === "ALL") return activeMonitor.modes
        return activeMonitor.modes.filter(m => m.hz === hzFilter)
    }

    function availableHzList() {
        if (!activeMonitor || !activeMonitor.modes) return ["ALL"]
        let set = { "ALL": true }
        let list = ["ALL"]
        for (let i = 0; i < activeMonitor.modes.length; i++) {
            const hz = activeMonitor.modes[i].hz
            if (!set[hz]) {
                set[hz] = true
                list.push(hz)
            }
        }
        return list
    }

    function filteredCursors() {
        const q = cursorSearch.trim().toLowerCase()
        if (q === "") return cursorThemes
        return cursorThemes.filter(t =>
            t.name.toLowerCase().includes(q) || t.id.toLowerCase().includes(q)
        )
    }

    function filteredKeybinds() {
        const q = bindSearch.trim().toLowerCase()
        if (q === "") return keybinds
        return keybinds.filter(b =>
            b.title.toLowerCase().includes(q) ||
            b.combo.toLowerCase().includes(q) ||
            b.command.toLowerCase().includes(q)
        )
    }

    function findConflict(combo, ignoreLine) {
        const norm = combo.trim().toUpperCase()
        if (!norm) return null
        for (let i = 0; i < keybinds.length; i++) {
            const b = keybinds[i]
            if (b.line !== ignoreLine && b.combo.trim().toUpperCase() === norm) {
                return b
            }
        }
        return null
    }

    function startCapture(bindItem) {
        editingBindLine = bindItem.line
        editingBindTitle = bindItem.title
        editingBindOldCombo = bindItem.combo
        capturedCombo = ""
        liveHeldPreview = ""
        capturingKeys = true
        captureBox.forceActiveFocus()
    }

    function cancelCapture() {
        capturingKeys = false
        editingBindLine = -1
        capturedCombo = ""
        liveHeldPreview = ""
        keyScope.forceActiveFocus()
    }

    function mapKeyEventToHypr(event) {
        const k = event.key
        // Игнорируем одиночные модификаторы
        if (k === Qt.Key_Super_L || k === Qt.Key_Super_R || k === Qt.Key_Meta ||
            k === Qt.Key_Shift || k === Qt.Key_Control || k === Qt.Key_Alt || k === Qt.Key_AltGr) {
            return ""
        }

        let mods = []
        if (event.modifiers & Qt.MetaModifier) mods.push(root.mainModName)
        if (event.modifiers & Qt.ControlModifier) mods.push("CTRL")
        if (event.modifiers & Qt.AltModifier) mods.push("ALT")
        if (event.modifiers & Qt.ShiftModifier) mods.push("SHIFT")

        const specialMap = {}
        specialMap[Qt.Key_Return] = "Return"
        specialMap[Qt.Key_Enter] = "Return"
        specialMap[Qt.Key_Space] = "Space"
        specialMap[Qt.Key_Tab] = "Tab"
        specialMap[Qt.Key_Backtab] = "Tab"
        specialMap[Qt.Key_Backspace] = "BackSpace"
        specialMap[Qt.Key_Delete] = "Delete"
        specialMap[Qt.Key_Insert] = "Insert"
        specialMap[Qt.Key_Home] = "Home"
        specialMap[Qt.Key_End] = "End"
        specialMap[Qt.Key_PageUp] = "Page_Up"
        specialMap[Qt.Key_PageDown] = "Page_Down"
        specialMap[Qt.Key_Left] = "left"
        specialMap[Qt.Key_Right] = "right"
        specialMap[Qt.Key_Up] = "up"
        specialMap[Qt.Key_Down] = "down"
        specialMap[Qt.Key_Print] = "Print"
        specialMap[Qt.Key_QuoteLeft] = "grave"
        specialMap[Qt.Key_AsciiTilde] = "grave"
        specialMap[Qt.Key_BracketLeft] = "bracketleft"
        specialMap[Qt.Key_BracketRight] = "bracketright"
        specialMap[Qt.Key_Minus] = "minus"
        specialMap[Qt.Key_Equal] = "equal"
        specialMap[Qt.Key_Comma] = "comma"
        specialMap[Qt.Key_Period] = "period"
        specialMap[Qt.Key_Slash] = "slash"
        specialMap[Qt.Key_Backslash] = "backslash"
        specialMap[Qt.Key_Semicolon] = "semicolon"
        specialMap[Qt.Key_Apostrophe] = "apostrophe"

        let keyName = ""
        if (specialMap[k] !== undefined) {
            keyName = specialMap[k]
        } else if (k >= Qt.Key_F1 && k <= Qt.Key_F12) {
            keyName = "F" + (k - Qt.Key_F1 + 1)
        } else if (k >= Qt.Key_A && k <= Qt.Key_Z) {
            keyName = String.fromCharCode(k)
        } else if (k >= Qt.Key_0 && k <= Qt.Key_9) {
            keyName = String.fromCharCode(k)
        } else {
            // Поддержка ввода при активной русской раскладке
            const ruMap = {
                "й":"Q","ц":"W","у":"E","к":"R","е":"T","н":"Y","г":"U","ш":"I","щ":"O","з":"P",
                "х":"bracketleft","ъ":"bracketright","ф":"A","ы":"S","в":"D","а":"F","п":"G",
                "р":"H","о":"J","л":"K","д":"L","ж":"semicolon","э":"apostrophe","я":"Z",
                "ч":"X","с":"C","м":"V","и":"B","т":"N","ь":"M","б":"comma","ю":"period","ё":"grave"
            }
            const ch = (event.text || "").toLowerCase()
            if (ruMap[ch]) {
                keyName = ruMap[ch]
            } else if (ch.length === 1 && /[a-z0-9]/.test(ch)) {
                keyName = ch.toUpperCase()
            }
        }

        if (!keyName) return ""
        mods.push(keyName)
        return mods.join(" + ")
    }

    function applyDisplaySettings() {
        if (!activeMonitor) return
        applyProc.actionLabel = "Display settings saved & applied"
        applyProc.command = [
            "python3", root.scriptPath,
            "--set-display",
            "--monitor", activeMonitor.name,
            "--mode", draftMode,
            "--scale", draftScale.toFixed(2)
        ]
        applyProc.running = false
        applyProc.running = true
    }

    function applyCursorSettings() {
        if (!draftCursorTheme) return
        applyProc.actionLabel = "Cursor updated: " + draftCursorTheme + " (" + draftCursorSize + "px)"
        applyProc.command = [
            "python3", root.scriptPath,
            "--set-cursor",
            "--theme", draftCursorTheme,
            "--size", String(draftCursorSize)
        ]
        applyProc.running = false
        applyProc.running = true
    }

    function saveCapturedKeybind() {
        if (editingBindLine < 1 || !capturedCombo) return
        applyProc.actionLabel = "Shortcut updated: " + capturedCombo
        applyProc.command = [
            "python3", root.scriptPath,
            "--set-keybind",
            "--line", String(editingBindLine),
            "--combo", capturedCombo
        ]
        applyProc.running = false
        applyProc.running = true
        cancelCapture()
    }

    visible: open || container.opacity > 0.01
    color: "transparent"
    implicitWidth: Math.min((root.screen ? root.screen.width : 1920) * 0.80, 1180)
    implicitHeight: Math.min((root.screen ? root.screen.height : 1200) * 0.80, 780)
    WlrLayershell.namespace: "devx-settings"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    Timer {
        id: statusClearTimer
        interval: 3500
        onTriggered: root.statusMsg = ""
    }

    NumberAnimation {
        id: tabRevealAnim
        target: root
        property: "tabReveal"
        from: 0.0
        to: 1.0
        duration: 210
        easing.type: Easing.OutCubic
    }

    // --- Процессы ---
    Process {
        id: stateProc
        command: ["python3", root.scriptPath, "--state"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(this.text)
                    root.monitors = data.monitors || []
                    if (root.monitors.length > 0) {
                        const idx = Math.min(root.selectedMonitorIndex, root.monitors.length - 1)
                        root.selectMonitor(idx >= 0 ? idx : 0)
                    }
                    if (data.cursors) {
                        root.cursorThemes = data.cursors.themes || []
                        root.activeCursorTheme = data.cursors.currentTheme || ""
                        root.activeCursorSize = data.cursors.currentSize || 24
                        root.draftCursorTheme = root.activeCursorTheme
                        root.draftCursorSize = root.activeCursorSize
                    }
                    if (data.keybinds) {
                        root.mainModName = data.keybinds.mainMod || "SUPER"
                        root.keybinds = data.keybinds.binds || []
                    }
                } catch (e) {
                    root.notify("Failed to load system state", true)
                }
            }
        }
    }

    Process {
        id: applyProc
        property string actionLabel: "Saved"
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const res = JSON.parse(this.text)
                    if (res.ok) {
                        root.notify(applyProc.actionLabel, false)
                        root.reloadState()
                    } else {
                        root.notify(res.error || "Failed to apply", true)
                    }
                } catch (e) {
                    root.notify("Error parsing response", true)
                }
            }
        }
    }

    // Главный контейнер с Liquid Glass стилем
    FocusScope {
        id: keyScope
        anchors.fill: parent
        focus: true

        Keys.onPressed: (event) => {
            if (root.capturingKeys) return
            if (event.key === Qt.Key_Escape) {
                root.open = false
                event.accepted = true
            } else if (event.key === Qt.Key_1 && (event.modifiers & Qt.ControlModifier)) {
                root.switchTab(0); event.accepted = true
            } else if (event.key === Qt.Key_2 && (event.modifiers & Qt.ControlModifier)) {
                root.switchTab(1); event.accepted = true
            } else if (event.key === Qt.Key_3 && (event.modifiers & Qt.ControlModifier)) {
                root.switchTab(2); event.accepted = true
            } else if (event.key === Qt.Key_4 && (event.modifiers & Qt.ControlModifier)) {
                root.switchTab(3); event.accepted = true
            }
        }

        Rectangle {
            id: container
            anchors.fill: parent
            radius: 22
            color: root.glass(Theme.bgBase, 0.72)
            border.width: 1
            border.color: root.glass(Theme.accentPrimary, 0.28)
            clip: true

            opacity: root.open ? 1.0 : 0.0
            scale: root.open ? 1.0 : 0.94
            transform: Translate {
                y: root.open ? 0 : 18
                Behavior on y { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }
            }
            Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: 340; easing.type: Easing.OutBack; easing.overshoot: 1.1 } }

            MouseArea {
                anchors.fill: parent
                onClicked: if (!root.capturingKeys) keyScope.forceActiveFocus()
            }

            // Верхний световой градиент Liquid Glass
            Rectangle {
                anchors.fill: parent
                radius: parent.radius
                gradient: Gradient {
                    GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.07) }
                    GradientStop { position: 0.25; color: Qt.rgba(1, 1, 1, 0.015) }
                    GradientStop { position: 1.0; color: "transparent" }
                }
            }

            // Тонкая верхняя грань-блик
            Rectangle {
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: 28
                anchors.rightMargin: 28
                height: 1
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: "transparent" }
                    GradientStop { position: 0.5; color: Qt.rgba(1, 1, 1, 0.28) }
                    GradientStop { position: 1.0; color: "transparent" }
                }
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 14
                spacing: 10

                // --- ВЕРХНЯЯ ШАПКА ---
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Rectangle {
                        width: 36; height: 36; radius: 11
                        color: root.glass(Theme.accentPrimary, 0.16)
                        border.width: 1
                        border.color: root.glass(Theme.accentPrimary, 0.4)
                        Text {
                            anchors.centerIn: parent
                            text: "󰒓"
                            color: Theme.accentPrimary
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 16
                        }
                    }

                    ColumnLayout {
                        spacing: 1
                        Text {
                            text: "DevX Settings"
                            color: Theme.textPrimary
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 14
                            font.bold: true
                        }
                        Text {
                            text: "Hyprland · Quickshell Environment"
                            color: Theme.textSecondary
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 10
                        }
                    }

                    Item { Layout.fillWidth: true }

                    // Индикатор уведомлений / статуса сохранения
                    Rectangle {
                        visible: root.statusMsg !== ""
                        height: 30
                        width: statusText.implicitWidth + 22
                        radius: 9
                        color: root.statusIsError ? Qt.rgba(0.95, 0.35, 0.45, 0.22) : root.glass(Theme.accentPrimary, 0.18)
                        border.width: 1
                        border.color: root.statusIsError ? "#f38ba8" : Theme.accentPrimary

                        Text {
                            id: statusText
                            anchors.centerIn: parent
                            text: root.statusMsg
                            color: root.statusIsError ? "#f38ba8" : Theme.accentPrimary
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 11
                            font.bold: true
                        }
                    }

                    // Кнопка закрытия
                    Rectangle {
                        width: 36; height: 36; radius: 11
                        color: closeMouse.containsMouse ? Qt.rgba(0.95, 0.35, 0.45, 0.28) : root.glass(Theme.bgElevated, 0.52)
                        border.width: 1
                        border.color: closeMouse.containsMouse ? Qt.rgba(0.95, 0.35, 0.45, 0.75) : root.glass(Theme.borderDefault, 0.45)
                        scale: closeMouse.pressed ? 0.92 : 1.0
                        Behavior on color { ColorAnimation { duration: 150 } }
                        Behavior on scale { NumberAnimation { duration: 110 } }

                        Text {
                            anchors.centerIn: parent
                            text: "󰅖"
                            color: closeMouse.containsMouse ? "#f38ba8" : Theme.textPrimary
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 15
                        }
                        MouseArea {
                            id: closeMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: root.open = false
                        }
                    }
                }

                // --- ОСНОВНАЯ РАБОЧАЯ ЗОНА ---
                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 12

                    // 1. Левая навигационная панель со скользящим индикатором
                    Rectangle {
                        Layout.preferredWidth: 225
                        Layout.fillHeight: true
                        radius: 15
                        color: root.glass(Theme.bgElevated, 0.46)
                        border.width: 1
                        border.color: root.glass(Theme.borderDefault, 0.38)

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 10
                            spacing: 6

                            Text {
                                text: "CATEGORIES"
                                color: Theme.textSecondary
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 10
                                font.bold: true
                                Layout.leftMargin: 8
                                Layout.bottomMargin: 2
                            }

                            Item {
                                Layout.fillWidth: true
                                height: root.navItems.length * 54

                                // Скользящая подсветка активной вкладки
                                Rectangle {
                                    width: parent.width
                                    height: 48
                                    radius: 12
                                    color: Theme.accentPrimary
                                    y: root.currentTab * 54
                                    Behavior on y {
                                        SpringAnimation { spring: 4.5; damping: 0.34; mass: 0.6 }
                                    }
                                }

                                Column {
                                    anchors.fill: parent
                                    spacing: 6

                                    Repeater {
                                        model: root.navItems
                                        delegate: Item {
                                            required property var modelData
                                            required property int index
                                            width: parent.width
                                            height: 48
                                            readonly property bool isSel: index === root.currentTab

                                            Rectangle {
                                                anchors.fill: parent
                                                radius: 12
                                                color: (!isSel && navMouse.containsMouse) ? root.glass(Theme.accentPrimary, 0.14) : "transparent"
                                                Behavior on color { ColorAnimation { duration: 140 } }
                                            }

                                            RowLayout {
                                                anchors.fill: parent
                                                anchors.leftMargin: 12
                                                anchors.rightMargin: 10
                                                spacing: 10

                                                Text {
                                                    text: modelData.icon
                                                    color: isSel ? Theme.bgBase : Theme.accentPrimary
                                                    font.family: "JetBrainsMono Nerd Font"
                                                    font.pixelSize: 16
                                                    Behavior on color { ColorAnimation { duration: 150 } }
                                                }

                                                ColumnLayout {
                                                    Layout.fillWidth: true
                                                    spacing: 1
                                                    Text {
                                                        text: modelData.title
                                                        color: isSel ? Theme.bgBase : Theme.textPrimary
                                                        font.family: "JetBrainsMono Nerd Font"
                                                        font.pixelSize: 12
                                                        font.bold: true
                                                        Behavior on color { ColorAnimation { duration: 150 } }
                                                    }
                                                    Text {
                                                        text: modelData.sub
                                                        color: isSel ? Qt.alpha(Theme.bgBase, 0.8) : Theme.textSecondary
                                                        font.family: "JetBrainsMono Nerd Font"
                                                        font.pixelSize: 10
                                                        Behavior on color { ColorAnimation { duration: 150 } }
                                                    }
                                                }
                                            }

                                            MouseArea {
                                                id: navMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                onClicked: root.switchTab(index)
                                            }
                                        }
                                    }
                                }
                            }

                            Item { Layout.fillHeight: true }

                            // Служебные кнопки перезагрузки конфига/оболочки
                            Rectangle {
                                Layout.fillWidth: true
                                height: 34
                                radius: 10
                                color: relHyprMouse.containsMouse ? root.glass(Theme.accentPrimary, 0.18) : root.glass(Theme.bgBase, 0.45)
                                border.width: 1
                                border.color: root.glass(Theme.borderDefault, 0.4)
                                scale: relHyprMouse.pressed ? 0.96 : 1.0
                                Behavior on color { ColorAnimation { duration: 140 } }

                                Text {
                                    anchors.centerIn: parent
                                    text: "󰑓 Reload Hyprland"
                                    color: Theme.textPrimary
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 11
                                }
                                MouseArea {
                                    id: relHyprMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    onClicked: {
                                        Quickshell.execDetached(["hyprctl", "reload"])
                                        root.notify("Hyprland reloaded", false)
                                    }
                                }
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                height: 34
                                radius: 10
                                color: relQsMouse.containsMouse ? root.glass(Theme.accentPrimary, 0.18) : root.glass(Theme.bgBase, 0.45)
                                border.width: 1
                                border.color: root.glass(Theme.borderDefault, 0.4)
                                scale: relQsMouse.pressed ? 0.96 : 1.0
                                Behavior on color { ColorAnimation { duration: 140 } }

                                Text {
                                    anchors.centerIn: parent
                                    text: "󰜉 Restart Quickshell"
                                    color: Theme.textPrimary
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 11
                                }
                                MouseArea {
                                    id: relQsMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    onClicked: {
                                        const sc = root.draftScale.toFixed(2).replace(/\.?0+$/, "")
                                        Quickshell.execDetached([
                                            "sh", "-c",
                                            "sleep 0.15 && pkill -x quickshell; QT_SCALE_FACTOR=" + sc + " quickshell &"
                                        ])
                                    }
                                }
                            }
                        }
                    }

                    // 2. Правая область контента вкладок
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: 15
                        color: root.glass(Theme.bgElevated, 0.44)
                        border.width: 1
                        border.color: root.glass(Theme.borderDefault, 0.38)
                        clip: true

                        // ==========================================
                        // ВКЛАДКА 0: DISPLAY & UPSCALE
                        // ==========================================
                        ColumnLayout {
                            visible: root.currentTab === 0
                            anchors.fill: parent
                            anchors.margins: 16
                            spacing: 14
                            opacity: root.tabReveal
                            transform: Translate { y: (1.0 - root.tabReveal) * 10 }

                            // Карточки мониторов
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 10

                                Repeater {
                                    model: root.monitors
                                    delegate: Rectangle {
                                        required property var modelData
                                        required property int index
                                        Layout.fillWidth: true
                                        height: 64
                                        radius: 12
                                        readonly property bool isSel: index === root.selectedMonitorIndex
                                        color: isSel ? root.glass(Theme.accentPrimary, 0.18) : root.glass(Theme.bgBase, 0.48)
                                        border.width: 1
                                        border.color: isSel ? Theme.accentPrimary : root.glass(Theme.borderDefault, 0.4)
                                        Behavior on color { ColorAnimation { duration: 150 } }

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.margins: 12
                                            spacing: 10

                                            Text {
                                                text: "󰍹"
                                                color: isSel ? Theme.accentPrimary : Theme.textSecondary
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: 22
                                            }
                                            ColumnLayout {
                                                Layout.fillWidth: true
                                                spacing: 2
                                                Text {
                                                    text: modelData.name + "  ·  " + modelData.currentMode + "  (" + modelData.scale + "x)"
                                                    color: Theme.textPrimary
                                                    font.family: "JetBrainsMono Nerd Font"
                                                    font.pixelSize: 12
                                                    font.bold: true
                                                }
                                                Text {
                                                    Layout.fillWidth: true
                                                    text: modelData.description
                                                    elide: Text.ElideRight
                                                    color: Theme.textSecondary
                                                    font.family: "JetBrainsMono Nerd Font"
                                                    font.pixelSize: 10
                                                }
                                            }
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            onClicked: root.selectMonitor(index)
                                        }
                                    }
                                }
                            }

                            // Блок Upscale (1x .. 2x)
                            Rectangle {
                                Layout.fillWidth: true
                                height: 96
                                radius: 13
                                color: root.glass(Theme.bgBase, 0.45)
                                border.width: 1
                                border.color: root.glass(Theme.borderDefault, 0.35)

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.margins: 12
                                    spacing: 8

                                    RowLayout {
                                        Layout.fillWidth: true
                                        Text {
                                            text: "UI & DISPLAY UPSCALE"
                                            color: Theme.textSecondary
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 10
                                            font.bold: true
                                        }
                                        Item { Layout.fillWidth: true }
                                        Text {
                                            text: {
                                                const parts = (root.draftMode || "1920x1200@60").split("@")[0].split("x")
                                                const lw = Math.round(parseInt(parts[0] || 1920) / root.draftScale)
                                                const lh = Math.round(parseInt(parts[1] || 1200) / root.draftScale)
                                                return "Logical workspace: " + lw + "×" + lh + "  (" + root.draftScale.toFixed(2).replace(/\.?0+$/, "") + "x)"
                                            }
                                            color: Theme.accentPrimary
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 11
                                        }
                                    }

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 8

                                        Repeater {
                                            model: root.upscalePresets
                                            delegate: Rectangle {
                                                required property real modelData
                                                Layout.fillWidth: true
                                                height: 38
                                                radius: 10
                                                readonly property bool isSel: Math.abs(root.draftScale - modelData) < 0.01
                                                color: isSel ? Theme.accentPrimary : (scMouse.containsMouse ? root.glass(Theme.accentPrimary, 0.16) : root.glass(Theme.bgElevated, 0.6))
                                                border.width: 1
                                                border.color: isSel ? Theme.accentPrimary : root.glass(Theme.borderDefault, 0.4)
                                                scale: scMouse.pressed ? 0.95 : 1.0
                                                Behavior on color { ColorAnimation { duration: 150 } }

                                                Text {
                                                    anchors.centerIn: parent
                                                    text: modelData + "x"
                                                    color: isSel ? Theme.bgBase : Theme.textPrimary
                                                    font.family: "JetBrainsMono Nerd Font"
                                                    font.pixelSize: 12
                                                    font.bold: true
                                                }
                                                MouseArea {
                                                    id: scMouse
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    onClicked: root.draftScale = modelData
                                                }
                                            }
                                        }

                                        // Тонкая настройка -0.05 / +0.05
                                        Rectangle {
                                            width: 38; height: 38; radius: 10
                                            color: root.glass(Theme.bgElevated, 0.6)
                                            border.width: 1; border.color: root.glass(Theme.borderDefault, 0.4)
                                            Text { anchors.centerIn: parent; text: "−"; color: Theme.textPrimary; font.pixelSize: 15 }
                                            MouseArea {
                                                anchors.fill: parent
                                                onClicked: root.draftScale = Math.max(0.75, Math.round((root.draftScale - 0.05) * 100) / 100)
                                            }
                                        }
                                        Rectangle {
                                            width: 38; height: 38; radius: 10
                                            color: root.glass(Theme.bgElevated, 0.6)
                                            border.width: 1; border.color: root.glass(Theme.borderDefault, 0.4)
                                            Text { anchors.centerIn: parent; text: "+"; color: Theme.textPrimary; font.pixelSize: 15 }
                                            MouseArea {
                                                anchors.fill: parent
                                                onClicked: root.draftScale = Math.min(2.5, Math.round((root.draftScale + 0.05) * 100) / 100)
                                            }
                                        }
                                    }
                                }
                            }

                            // Заголовок и фильтр герцовки для списка разрешений
                            RowLayout {
                                Layout.fillWidth: true
                                Text {
                                    text: "SUPPORTED RESOLUTIONS & REFRESH RATES"
                                    color: Theme.textSecondary
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 10
                                    font.bold: true
                                }
                                Item { Layout.fillWidth: true }

                                Repeater {
                                    model: root.availableHzList()
                                    delegate: Rectangle {
                                        required property string modelData
                                        height: 24
                                        width: hzLbl.implicitWidth + 16
                                        radius: 7
                                        readonly property bool active: root.hzFilter === modelData
                                        color: active ? Theme.accentPrimary : root.glass(Theme.bgBase, 0.5)
                                        border.width: 1
                                        border.color: active ? Theme.accentPrimary : root.glass(Theme.borderDefault, 0.35)

                                        Text {
                                            id: hzLbl
                                            anchors.centerIn: parent
                                            text: modelData === "ALL" ? "All Hz" : (modelData + " Hz")
                                            color: active ? Theme.bgBase : Theme.textSecondary
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 10
                                            font.bold: active
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            onClicked: root.hzFilter = modelData
                                        }
                                    }
                                }
                            }

                            // Динамический список разрешений
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: 13
                                color: root.glass(Theme.bgBase, 0.45)
                                border.width: 1
                                border.color: root.glass(Theme.borderDefault, 0.35)
                                clip: true

                                ListView {
                                    id: modeList
                                    anchors.fill: parent
                                    anchors.margins: 8
                                    spacing: 4
                                    model: root.filteredModes()
                                    clip: true

                                    ScrollBar.vertical: ScrollBar {
                                        width: 4
                                        policy: ScrollBar.AsNeeded
                                        contentItem: Rectangle { radius: 2; color: root.glass(Theme.accentPrimary, 0.45) }
                                    }

                                    delegate: Rectangle {
                                        required property var modelData
                                        required property int index
                                        width: modeList.width
                                        height: 38
                                        radius: 10
                                        readonly property bool isDraft: root.draftMode === modelData.raw
                                        readonly property bool isCurrent: root.activeMonitor && root.activeMonitor.currentMode === modelData.raw
                                        color: isDraft ? Theme.accentPrimary : (mRowMouse.containsMouse ? root.glass(Theme.accentPrimary, 0.14) : "transparent")
                                        Behavior on color { ColorAnimation { duration: 130 } }

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 12
                                            anchors.rightMargin: 12
                                            spacing: 10

                                            Text {
                                                text: isDraft ? "󰄬" : "󰍹"
                                                color: isDraft ? Theme.bgBase : Theme.accentPrimary
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: 14
                                            }
                                            Text {
                                                Layout.fillWidth: true
                                                text: modelData.label
                                                color: isDraft ? Theme.bgBase : Theme.textPrimary
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: 12
                                                font.bold: isDraft
                                            }
                                            Rectangle {
                                                visible: index === 0 && root.hzFilter === "ALL"
                                                height: 20; width: 62; radius: 6
                                                color: isDraft ? Qt.alpha(Theme.bgBase, 0.2) : root.glass(Theme.accentPrimary, 0.16)
                                                Text {
                                                    anchors.centerIn: parent
                                                    text: "NATIVE"
                                                    color: isDraft ? Theme.bgBase : Theme.accentPrimary
                                                    font.family: "JetBrainsMono Nerd Font"
                                                    font.pixelSize: 9
                                                    font.bold: true
                                                }
                                            }
                                            Rectangle {
                                                visible: isCurrent
                                                height: 20; width: 68; radius: 6
                                                color: isDraft ? Qt.alpha(Theme.bgBase, 0.25) : root.glass(Theme.textSecondary, 0.2)
                                                Text {
                                                    anchors.centerIn: parent
                                                    text: "ACTIVE"
                                                    color: isDraft ? Theme.bgBase : Theme.textPrimary
                                                    font.family: "JetBrainsMono Nerd Font"
                                                    font.pixelSize: 9
                                                    font.bold: true
                                                }
                                            }
                                        }

                                        MouseArea {
                                            id: mRowMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            onClicked: root.draftMode = modelData.raw
                                        }
                                    }
                                }
                            }

                            // Кнопка применения настроек экрана
                            RowLayout {
                                Layout.fillWidth: true
                                Text {
                                    Layout.fillWidth: true
                                    text: "Selected: " + root.draftMode + " · Upscale " + root.draftScale + "x"
                                    color: Theme.textSecondary
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 11
                                }
                                Rectangle {
                                    width: 210; height: 38; radius: 11
                                    color: appDispMouse.containsMouse ? Qt.lighter(Theme.accentPrimary, 1.1) : Theme.accentPrimary
                                    scale: appDispMouse.pressed ? 0.96 : 1.0
                                    Behavior on color { ColorAnimation { duration: 140 } }

                                    Text {
                                        anchors.centerIn: parent
                                        text: "󰄬 Apply Display & Scale"
                                        color: Theme.bgBase
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 12
                                        font.bold: true
                                    }
                                    MouseArea {
                                        id: appDispMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        onClicked: root.applyDisplaySettings()
                                    }
                                }
                            }
                        }

                        // ==========================================
                        // ВКЛАДКА 1: CURSOR
                        // ==========================================
                        ColumnLayout {
                            visible: root.currentTab === 1
                            anchors.fill: parent
                            anchors.margins: 16
                            spacing: 14
                            opacity: root.tabReveal
                            transform: Translate { y: (1.0 - root.tabReveal) * 10 }

                            // Выбор размера курсора
                            Rectangle {
                                Layout.fillWidth: true
                                height: 84
                                radius: 13
                                color: root.glass(Theme.bgBase, 0.45)
                                border.width: 1
                                border.color: root.glass(Theme.borderDefault, 0.35)

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.margins: 12
                                    spacing: 8

                                    Text {
                                        text: "CURSOR SIZE (" + root.draftCursorSize + " PX)"
                                        color: Theme.textSecondary
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 10
                                        font.bold: true
                                    }

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 8

                                        Repeater {
                                            model: root.cursorSizes
                                            delegate: Rectangle {
                                                required property int modelData
                                                Layout.fillWidth: true
                                                height: 34
                                                radius: 9
                                                readonly property bool isSel: root.draftCursorSize === modelData
                                                color: isSel ? Theme.accentPrimary : (csMouse.containsMouse ? root.glass(Theme.accentPrimary, 0.16) : root.glass(Theme.bgElevated, 0.6))
                                                border.width: 1
                                                border.color: isSel ? Theme.accentPrimary : root.glass(Theme.borderDefault, 0.4)
                                                Behavior on color { ColorAnimation { duration: 140 } }

                                                Text {
                                                    anchors.centerIn: parent
                                                    text: modelData + "px"
                                                    color: isSel ? Theme.bgBase : Theme.textPrimary
                                                    font.family: "JetBrainsMono Nerd Font"
                                                    font.pixelSize: 11
                                                    font.bold: isSel
                                                }
                                                MouseArea {
                                                    id: csMouse
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    onClicked: root.draftCursorSize = modelData
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            // Поиск по темам курсоров
                            RowLayout {
                                Layout.fillWidth: true
                                Text {
                                    text: "INSTALLED CURSOR THEMES (" + root.filteredCursors().length + ")"
                                    color: Theme.textSecondary
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 10
                                    font.bold: true
                                }
                                Item { Layout.fillWidth: true }

                                Rectangle {
                                    width: 220; height: 32; radius: 9
                                    color: root.glass(Theme.bgBase, 0.55)
                                    border.width: 1
                                    border.color: curSearchInput.activeFocus ? Theme.accentPrimary : root.glass(Theme.borderDefault, 0.4)

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 9; anchors.rightMargin: 9
                                        spacing: 6
                                        Text { text: "󰍉"; color: Theme.textSecondary; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 12 }
                                        TextInput {
                                            id: curSearchInput
                                            Layout.fillWidth: true
                                            color: Theme.textPrimary
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 11
                                            clip: true
                                            onTextChanged: root.cursorSearch = text
                                            Text {
                                                visible: curSearchInput.text === "" && !curSearchInput.activeFocus
                                                anchors.verticalCenter: parent.verticalCenter
                                                text: "Search cursor theme..."
                                                color: Theme.textSecondary
                                                opacity: 0.6
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: 11
                                            }
                                        }
                                    }
                                }
                            }

                            // Список тем курсоров
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: 13
                                color: root.glass(Theme.bgBase, 0.45)
                                border.width: 1
                                border.color: root.glass(Theme.borderDefault, 0.35)
                                clip: true

                                ListView {
                                    id: cursorList
                                    anchors.fill: parent
                                    anchors.margins: 8
                                    spacing: 5
                                    model: root.filteredCursors()
                                    clip: true

                                    ScrollBar.vertical: ScrollBar {
                                        width: 4
                                        policy: ScrollBar.AsNeeded
                                        contentItem: Rectangle { radius: 2; color: root.glass(Theme.accentPrimary, 0.45) }
                                    }

                                    delegate: Rectangle {
                                        required property var modelData
                                        width: cursorList.width
                                        height: 50
                                        radius: 11
                                        readonly property bool isDraft: root.draftCursorTheme === modelData.id
                                        readonly property bool isActive: root.activeCursorTheme === modelData.id
                                        color: isDraft ? Theme.accentPrimary : (cItemMouse.containsMouse ? root.glass(Theme.accentPrimary, 0.14) : "transparent")
                                        Behavior on color { ColorAnimation { duration: 140 } }

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 12
                                            anchors.rightMargin: 12
                                            spacing: 12

                                            Text {
                                                text: "󰇀"
                                                color: isDraft ? Theme.bgBase : Theme.accentPrimary
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: 18
                                            }

                                            ColumnLayout {
                                                Layout.fillWidth: true
                                                spacing: 2
                                                Text {
                                                    text: modelData.name
                                                    color: isDraft ? Theme.bgBase : Theme.textPrimary
                                                    font.family: "JetBrainsMono Nerd Font"
                                                    font.pixelSize: 12
                                                    font.bold: true
                                                }
                                                Text {
                                                    Layout.fillWidth: true
                                                    text: modelData.comment !== "" ? modelData.comment : modelData.path
                                                    elide: Text.ElideRight
                                                    color: isDraft ? Qt.alpha(Theme.bgBase, 0.8) : Theme.textSecondary
                                                    font.family: "JetBrainsMono Nerd Font"
                                                    font.pixelSize: 10
                                                }
                                            }

                                            Rectangle {
                                                visible: modelData.hasHyprcursor
                                                height: 20; width: 82; radius: 6
                                                color: isDraft ? Qt.alpha(Theme.bgBase, 0.2) : root.glass(Theme.accentPrimary, 0.16)
                                                Text {
                                                    anchors.centerIn: parent
                                                    text: "HYPRCURSOR"
                                                    color: isDraft ? Theme.bgBase : Theme.accentPrimary
                                                    font.family: "JetBrainsMono Nerd Font"
                                                    font.pixelSize: 9
                                                    font.bold: true
                                                }
                                            }

                                            Rectangle {
                                                visible: isActive
                                                height: 20; width: 62; radius: 6
                                                color: isDraft ? Qt.alpha(Theme.bgBase, 0.25) : root.glass(Theme.textSecondary, 0.2)
                                                Text {
                                                    anchors.centerIn: parent
                                                    text: "ACTIVE"
                                                    color: isDraft ? Theme.bgBase : Theme.textPrimary
                                                    font.family: "JetBrainsMono Nerd Font"
                                                    font.pixelSize: 9
                                                    font.bold: true
                                                }
                                            }
                                        }

                                        MouseArea {
                                            id: cItemMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            onClicked: root.draftCursorTheme = modelData.id
                                            onDoubleClicked: {
                                                root.draftCursorTheme = modelData.id
                                                root.applyCursorSettings()
                                            }
                                        }
                                    }
                                }
                            }

                            // Кнопка применения курсора
                            RowLayout {
                                Layout.fillWidth: true
                                Text {
                                    Layout.fillWidth: true
                                    text: "Theme: " + (root.draftCursorTheme || "none") + " · Size: " + root.draftCursorSize + "px"
                                    color: Theme.textSecondary
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 11
                                }
                                Rectangle {
                                    width: 190; height: 38; radius: 11
                                    color: appCurMouse.containsMouse ? Qt.lighter(Theme.accentPrimary, 1.1) : Theme.accentPrimary
                                    scale: appCurMouse.pressed ? 0.96 : 1.0
                                    Behavior on color { ColorAnimation { duration: 140 } }

                                    Text {
                                        anchors.centerIn: parent
                                        text: "󰄬 Apply Cursor"
                                        color: Theme.bgBase
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 12
                                        font.bold: true
                                    }
                                    MouseArea {
                                        id: appCurMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        onClicked: root.applyCursorSettings()
                                    }
                                }
                            }
                        }

                        // ==========================================
                        // ВКЛАДКА 2: KEYBINDINGS
                        // ==========================================
                        ColumnLayout {
                            visible: root.currentTab === 2
                            anchors.fill: parent
                            anchors.margins: 16
                            spacing: 12
                            opacity: root.tabReveal
                            transform: Translate { y: (1.0 - root.tabReveal) * 10 }

                            // Заголовок + поиск по биндам
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 10

                                ColumnLayout {
                                    spacing: 1
                                    Text {
                                        text: "HYPRLAND KEYBINDINGS"
                                        color: Theme.textPrimary
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 12
                                        font.bold: true
                                    }
                                    Text {
                                        text: "Click any shortcut to record a new key combination live"
                                        color: Theme.textSecondary
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 10
                                    }
                                }

                                Item { Layout.fillWidth: true }

                                Rectangle {
                                    width: 240; height: 34; radius: 10
                                    color: root.glass(Theme.bgBase, 0.55)
                                    border.width: 1
                                    border.color: bindSearchInput.activeFocus ? Theme.accentPrimary : root.glass(Theme.borderDefault, 0.4)

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 10; anchors.rightMargin: 10
                                        spacing: 6
                                        Text { text: "󰍉"; color: Theme.textSecondary; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 13 }
                                        TextInput {
                                            id: bindSearchInput
                                            Layout.fillWidth: true
                                            color: Theme.textPrimary
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 11
                                            clip: true
                                            onTextChanged: root.bindSearch = text
                                            Text {
                                                visible: bindSearchInput.text === "" && !bindSearchInput.activeFocus
                                                anchors.verticalCenter: parent.verticalCenter
                                                text: "Filter action or key..."
                                                color: Theme.textSecondary
                                                opacity: 0.6
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: 11
                                            }
                                        }
                                    }
                                }
                            }

                            // Интерактивная панель записи комбинации клавиш
                            Rectangle {
                                id: captureBox
                                visible: root.capturingKeys
                                Layout.fillWidth: true
                                height: 114
                                radius: 14
                                color: root.glass(Theme.accentPrimary, 0.14)
                                border.width: 1
                                border.color: Theme.accentPrimary
                                focus: root.capturingKeys

                                Keys.onPressed: (event) => {
                                    if (event.key === Qt.Key_Escape && event.modifiers === Qt.NoModifier) {
                                        root.cancelCapture()
                                        event.accepted = true
                                        return
                                    }

                                    // Показываем зажатые модификаторы в реальном времени
                                    let held = []
                                    if (event.modifiers & Qt.MetaModifier) held.push(root.mainModName)
                                    if (event.modifiers & Qt.ControlModifier) held.push("CTRL")
                                    if (event.modifiers & Qt.AltModifier) held.push("ALT")
                                    if (event.modifiers & Qt.ShiftModifier) held.push("SHIFT")
                                    root.liveHeldPreview = held.length > 0 ? (held.join(" + ") + " + ...") : ""

                                    const mapped = root.mapKeyEventToHypr(event)
                                    if (mapped !== "") {
                                        root.capturedCombo = mapped
                                        root.liveHeldPreview = ""
                                    }
                                    event.accepted = true
                                }

                                Keys.onReleased: (event) => {
                                    if (event.modifiers === Qt.NoModifier) {
                                        root.liveHeldPreview = ""
                                    }
                                }

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.margins: 12
                                    spacing: 8

                                    RowLayout {
                                        Layout.fillWidth: true
                                        Text {
                                            text: "RECORDING: " + root.editingBindTitle
                                            color: Theme.accentPrimary
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 11
                                            font.bold: true
                                        }
                                        Item { Layout.fillWidth: true }
                                        Text {
                                            text: "Current: " + root.editingBindOldCombo
                                            color: Theme.textSecondary
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 10
                                        }
                                    }

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 10

                                        Rectangle {
                                            Layout.fillWidth: true
                                            height: 40
                                            radius: 10
                                            color: root.glass(Theme.bgBase, 0.65)
                                            border.width: 1
                                            border.color: root.capturedCombo !== "" ? Theme.accentPrimary : root.glass(Theme.borderDefault, 0.5)

                                            Text {
                                                anchors.centerIn: parent
                                                text: root.capturedCombo !== "" ? root.capturedCombo
                                                      : (root.liveHeldPreview !== "" ? root.liveHeldPreview : "Press keys on keyboard (e.g. Super + Shift + K)...")
                                                color: root.capturedCombo !== "" ? Theme.textPrimary : Theme.textSecondary
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: 12
                                                font.bold: root.capturedCombo !== ""
                                            }
                                        }

                                        Rectangle {
                                            width: 130; height: 40; radius: 10
                                            opacity: root.capturedCombo !== "" ? 1.0 : 0.45
                                            color: Theme.accentPrimary
                                            Text {
                                                anchors.centerIn: parent
                                                text: "󰄬 Save & Reload"
                                                color: Theme.bgBase
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: 11
                                                font.bold: true
                                            }
                                            MouseArea {
                                                anchors.fill: parent
                                                enabled: root.capturedCombo !== ""
                                                onClicked: root.saveCapturedKeybind()
                                            }
                                        }

                                        Rectangle {
                                            width: 82; height: 40; radius: 10
                                            color: root.glass(Theme.bgBase, 0.55)
                                            border.width: 1; border.color: root.glass(Theme.borderDefault, 0.45)
                                            Text {
                                                anchors.centerIn: parent
                                                text: "Cancel"
                                                color: Theme.textSecondary
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: 11
                                            }
                                            MouseArea {
                                                anchors.fill: parent
                                                onClicked: root.cancelCapture()
                                            }
                                        }
                                    }

                                    // Предупреждение о конфликте комбинации
                                    Text {
                                        readonly property var conflict: root.findConflict(root.capturedCombo, root.editingBindLine)
                                        visible: conflict !== null
                                        text: conflict ? ("⚠ Already assigned to: " + conflict.title + " (line " + conflict.line + ")") : ""
                                        color: "#f9e2af"
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 10
                                    }
                                }
                            }

                            // Список горячих клавиш
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: 13
                                color: root.glass(Theme.bgBase, 0.45)
                                border.width: 1
                                border.color: root.glass(Theme.borderDefault, 0.35)
                                clip: true

                                ListView {
                                    id: bindsList
                                    anchors.fill: parent
                                    anchors.margins: 8
                                    spacing: 4
                                    model: root.filteredKeybinds()
                                    clip: true

                                    ScrollBar.vertical: ScrollBar {
                                        width: 4
                                        policy: ScrollBar.AsNeeded
                                        contentItem: Rectangle { radius: 2; color: root.glass(Theme.accentPrimary, 0.45) }
                                    }

                                    delegate: Rectangle {
                                        required property var modelData
                                        width: bindsList.width
                                        height: 46
                                        radius: 10
                                        readonly property bool isEditing: root.editingBindLine === modelData.line
                                        color: isEditing ? root.glass(Theme.accentPrimary, 0.20)
                                               : (bRowMouse.containsMouse && modelData.editable ? root.glass(Theme.accentPrimary, 0.12) : "transparent")
                                        Behavior on color { ColorAnimation { duration: 130 } }

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 12
                                            anchors.rightMargin: 12
                                            spacing: 10

                                            ColumnLayout {
                                                Layout.fillWidth: true
                                                spacing: 2
                                                Text {
                                                    text: modelData.title
                                                    color: Theme.textPrimary
                                                    font.family: "JetBrainsMono Nerd Font"
                                                    font.pixelSize: 12
                                                    font.bold: true
                                                }
                                                Text {
                                                    Layout.fillWidth: true
                                                    text: modelData.command
                                                    elide: Text.ElideRight
                                                    color: Theme.textSecondary
                                                    font.family: "JetBrainsMono Nerd Font"
                                                    font.pixelSize: 10
                                                }
                                            }

                                            // Клавиши (Keycap badge)
                                            Rectangle {
                                                height: 28
                                                width: keyBadgeText.implicitWidth + 20
                                                radius: 8
                                                color: isEditing ? Theme.accentPrimary : root.glass(Theme.bgElevated, 0.72)
                                                border.width: 1
                                                border.color: isEditing ? Theme.accentPrimary : root.glass(Theme.accentPrimary, 0.35)

                                                Text {
                                                    id: keyBadgeText
                                                    anchors.centerIn: parent
                                                    text: modelData.combo
                                                    color: isEditing ? Theme.bgBase : Theme.accentPrimary
                                                    font.family: "JetBrainsMono Nerd Font"
                                                    font.pixelSize: 11
                                                    font.bold: true
                                                }
                                            }
                                        }

                                        MouseArea {
                                            id: bRowMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            enabled: modelData.editable
                                            onClicked: root.startCapture(modelData)
                                        }
                                    }
                                }
                            }
                        }

                        // ==========================================
                        // ВКЛАДКА 3: WIDGETS EDITOR (ПУСТАЯ ЗАГОТОВКА)
                        // ==========================================
                        Item {
                            visible: root.currentTab === 3
                            anchors.fill: parent
                            anchors.margins: 16
                            opacity: root.tabReveal
                            transform: Translate { y: (1.0 - root.tabReveal) * 10 }

                            Rectangle {
                                anchors.fill: parent
                                radius: 14
                                color: root.glass(Theme.bgBase, 0.36)
                                border.width: 1
                                border.color: root.glass(Theme.borderDefault, 0.35)

                                Column {
                                    anchors.centerIn: parent
                                    spacing: 10

                                    Rectangle {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        width: 54; height: 54; radius: 16
                                        color: root.glass(Theme.accentPrimary, 0.14)
                                        border.width: 1
                                        border.color: root.glass(Theme.accentPrimary, 0.35)

                                        Text {
                                            anchors.centerIn: parent
                                            text: "󰜬"
                                            color: Theme.accentPrimary
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 24
                                        }
                                    }

                                    Text {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        text: "Widgets Editor"
                                        color: Theme.textPrimary
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 14
                                        font.bold: true
                                    }

                                    Text {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        text: "~/.config/quickshell/components/Widgets"
                                        color: Theme.textSecondary
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 11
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
