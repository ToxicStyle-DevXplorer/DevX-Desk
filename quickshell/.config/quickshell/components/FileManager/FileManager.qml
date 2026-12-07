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
        target: "filemanager"
        function toggle(): void { root.toggle() }
    }

    property bool open: false
    property string currentPath: Quickshell.env("HOME")
    property string parentPath: ""
    property bool showHidden: false
    property string sortBy: "name" // "name" | "size" | "mtime"
    property bool gridView: false
    property string searchQuery: ""

    property var allItems: []
    property var filteredItems: []
    property int selectedIndex: -1
    property var selectedItem: (selectedIndex >= 0 && selectedIndex < filteredItems.length) ? filteredItems[selectedIndex] : null

    property string previewText: ""
    property bool previewLoading: false

    // Внутренний буфер обмена файлами
    property string clipboardPath: ""
    property string clipboardMode: "" // "copy" | "cut"

    // Режим нижнего инлайн-инпута: "" | "mkdir" | "rename" | "trash"
    property string actionMode: ""
    property string statusError: ""

    // Анимация переключения каталогов
    property real listReveal: 1.0

    readonly property string scriptPath: Quickshell.env("HOME") + "/.config/quickshell/scripts/file_manager.py"

    readonly property var bookmarks: [
        { name: "Home",      icon: "󰋜", path: Quickshell.env("HOME") },
        { name: "DevX-Desk", icon: "󰣇", path: Quickshell.env("HOME") + "/Projects/DevX-Desk" },
        { name: ".config",   icon: "󰒓", path: Quickshell.env("HOME") + "/.config" },
        { name: "Downloads", icon: "󰇚", path: Quickshell.env("HOME") + "/Downloads" },
        { name: "Pictures",  icon: "󰋩", path: Quickshell.env("HOME") + "/Pictures" },
        { name: "Documents", icon: "󰈙", path: Quickshell.env("HOME") + "/Documents" },
        { name: "Tmp",       icon: "󰃢", path: "/tmp" }
    ]

    function glass(c, alpha) {
        return Qt.alpha(c, alpha)
    }

    function pathSegments() {
        const homeDir = Quickshell.env("HOME")
        let p = root.currentPath || ""
        let segs = []
        if (p === homeDir || p.startsWith(homeDir + "/")) {
            segs.push({ label: "~", path: homeDir })
            const rest = p.slice(homeDir.length).split("/").filter(s => s.length > 0)
            let acc = homeDir
            for (let i = 0; i < rest.length; i++) {
                acc += "/" + rest[i]
                segs.push({ label: rest[i], path: acc })
            }
        } else {
            segs.push({ label: "/", path: "/" })
            const rest = p.split("/").filter(s => s.length > 0)
            let acc = ""
            for (let i = 0; i < rest.length; i++) {
                acc += "/" + rest[i]
                segs.push({ label: rest[i], path: acc })
            }
        }
        return segs
    }

    visible: open || container.opacity > 0.01
    color: "transparent"
    implicitWidth: Math.min((root.screen ? root.screen.width : 1920) * 0.82, 1240)
    implicitHeight: Math.min((root.screen ? root.screen.height : 1200) * 0.80, 800)
    WlrLayershell.namespace: "devx-filemanager"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    function toggle() {
        open = !open
        if (open) {
            loadDirectory(currentPath)
            keyScope.forceActiveFocus()
        }
    }

    function loadDirectory(path) {
        statusError = ""
        actionMode = ""
        listReveal = 0.0
        listProc.targetPath = path
        listProc.running = false
        listProc.running = true
    }

    function applyFilter() {
        const q = searchQuery.trim().toLowerCase()
        if (q === "") {
            filteredItems = allItems
        } else {
            filteredItems = allItems.filter(item => item.name.toLowerCase().includes(q))
        }
        selectedIndex = filteredItems.length > 0 ? 0 : -1
        updatePreview()
        revealAnim.restart()
    }

    function updatePreview() {
        previewText = ""
        if (!selectedItem) return
        if (selectedItem.category === "code" || selectedItem.category === "text") {
            previewLoading = true
            previewProc.targetPath = selectedItem.path
            previewProc.running = false
            previewProc.running = true
        }
    }

    function activateItem(item) {
        if (!item) return
        if (item.isDir) {
            searchQuery = ""
            loadDirectory(item.path)
        } else {
            Quickshell.execDetached(["xdg-open", item.path])
        }
    }

    function iconFor(item) {
        switch (item.category) {
            case "dir":     return "󰉋"
            case "image":   return "󰋩"
            case "video":   return "󰕧"
            case "audio":   return "󰎆"
            case "archive": return "󰗄"
            case "code":    return "󰈮"
            case "pdf":     return "󰈦"
            case "text":    return "󰈙"
            default:        return "󰈔"
        }
    }

    function runShellOp(cmdArray) {
        opProc.command = cmdArray
        opProc.running = false
        opProc.running = true
    }

    function startAction(mode) {
        if ((mode === "rename" || mode === "trash") && !selectedItem) return
        actionMode = mode
        if (mode === "rename") {
            actionInput.text = selectedItem.name
            actionInput.forceActiveFocus()
            actionInput.selectAll()
        } else if (mode === "mkdir") {
            actionInput.text = ""
            actionInput.forceActiveFocus()
        } else if (mode === "trash") {
            keyScope.forceActiveFocus()
        }
    }

    function commitAction() {
        if (actionMode === "mkdir") {
            const name = actionInput.text.trim()
            if (name !== "") runShellOp(["mkdir", "-p", currentPath + "/" + name])
        } else if (actionMode === "rename" && selectedItem) {
            const name = actionInput.text.trim()
            if (name !== "" && name !== selectedItem.name) {
                runShellOp(["mv", selectedItem.path, currentPath + "/" + name])
            }
        } else if (actionMode === "trash" && selectedItem) {
            runShellOp(["python3", root.scriptPath, "--trash", selectedItem.path])
        }
        actionMode = ""
        keyScope.forceActiveFocus()
    }

    function pasteClipboard() {
        if (clipboardPath === "") return
        const baseName = clipboardPath.split("/").pop()
        const dest = currentPath + "/" + baseName
        if (clipboardMode === "copy") {
            runShellOp(["cp", "-r", clipboardPath, dest])
        } else if (clipboardMode === "cut") {
            runShellOp(["mv", clipboardPath, dest])
            clipboardPath = ""
            clipboardMode = ""
        }
    }

    NumberAnimation {
        id: revealAnim
        target: root
        property: "listReveal"
        from: 0.0
        to: 1.0
        duration: 210
        easing.type: Easing.OutCubic
    }

    // --- Процессы ---
    Process {
        id: listProc
        property string targetPath: root.currentPath
        command: {
            let cmd = ["python3", root.scriptPath, "--list", targetPath, "--sort", root.sortBy]
            if (root.showHidden) cmd.push("--hidden")
            return cmd
        }
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const res = JSON.parse(this.text)
                    if (res.error) {
                        root.statusError = res.error
                        root.listReveal = 1.0
                        return
                    }
                    root.currentPath = res.path
                    root.parentPath = res.parent
                    root.allItems = res.items
                    root.applyFilter()
                } catch (e) {
                    root.statusError = "Parse error"
                    root.listReveal = 1.0
                }
            }
        }
    }

    Process {
        id: previewProc
        property string targetPath: ""
        command: ["python3", root.scriptPath, "--preview", targetPath]
        stdout: StdioCollector {
            onStreamFinished: {
                root.previewLoading = false
                try {
                    const res = JSON.parse(this.text)
                    root.previewText = res.ok ? res.content : (res.error || "")
                } catch (e) {
                    root.previewText = ""
                }
            }
        }
    }

    Process {
        id: opProc
        onExited: (exitCode) => {
            if (exitCode !== 0) root.statusError = "Operation failed (" + exitCode + ")"
            root.loadDirectory(root.currentPath)
        }
    }


    // Главное Liquid Glass окно
    FocusScope {
        id: keyScope
        anchors.fill: parent
        focus: true

        Keys.onPressed: (event) => {
            if (event.key === Qt.Key_Escape) {
                if (root.actionMode !== "") { root.actionMode = ""; event.accepted = true; return }
                if (root.searchQuery !== "") { root.searchQuery = ""; root.applyFilter(); event.accepted = true; return }
                root.open = false
                event.accepted = true
            } else if (event.key === Qt.Key_Slash) {
                searchInput.forceActiveFocus()
                event.accepted = true
            } else if (event.key === Qt.Key_Backspace && root.parentPath !== "") {
                root.loadDirectory(root.parentPath)
                event.accepted = true
            } else if (event.key === Qt.Key_H && (event.modifiers & Qt.ControlModifier)) {
                root.showHidden = !root.showHidden
                root.loadDirectory(root.currentPath)
                event.accepted = true
            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                if (root.actionMode === "trash") root.commitAction()
                else root.activateItem(root.selectedItem)
                event.accepted = true
            } else if (event.key === Qt.Key_Down || event.key === Qt.Key_J) {
                if (root.selectedIndex < root.filteredItems.length - 1) {
                    root.selectedIndex++
                    root.updatePreview()
                }
                event.accepted = true
            } else if (event.key === Qt.Key_Up || event.key === Qt.Key_K) {
                if (root.selectedIndex > 0) {
                    root.selectedIndex--
                    root.updatePreview()
                }
                event.accepted = true
            } else if (event.key === Qt.Key_F2) {
                root.startAction("rename")
                event.accepted = true
            } else if (event.key === Qt.Key_Delete) {
                root.startAction("trash")
                event.accepted = true
            } else if (event.key === Qt.Key_C && (event.modifiers & Qt.ControlModifier) && root.selectedItem) {
                root.clipboardPath = root.selectedItem.path
                root.clipboardMode = "copy"
                event.accepted = true
            } else if (event.key === Qt.Key_X && (event.modifiers & Qt.ControlModifier) && root.selectedItem) {
                root.clipboardPath = root.selectedItem.path
                root.clipboardMode = "cut"
                event.accepted = true
            } else if (event.key === Qt.Key_V && (event.modifiers & Qt.ControlModifier)) {
                root.pasteClipboard()
                event.accepted = true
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

            MouseArea {
                anchors.fill: parent
                onClicked: keyScope.forceActiveFocus()
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 14
                spacing: 10

                // --- ВЕРХНЯЯ ПАНЕЛЬ ---
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    // Кнопка Назад / Вверх
                    Rectangle {
                        width: 36; height: 36; radius: 11
                        color: upMouse.containsMouse ? root.glass(Theme.accentPrimary, 0.18) : root.glass(Theme.bgElevated, 0.52)
                        border.width: 1
                        border.color: upMouse.containsMouse ? root.glass(Theme.accentPrimary, 0.45) : root.glass(Theme.borderDefault, 0.45)
                        scale: upMouse.pressed ? 0.92 : 1.0
                        Behavior on color { ColorAnimation { duration: 150 } }
                        Behavior on scale { NumberAnimation { duration: 110 } }

                        Text {
                            anchors.centerIn: parent
                            text: "󰁝"
                            color: root.parentPath !== "" ? Theme.textPrimary : Theme.textSecondary
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 15
                        }
                        MouseArea {
                            id: upMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: if (root.parentPath !== "") root.loadDirectory(root.parentPath)
                        }
                    }

                    // Интерактивные хлебные крошки пути
                    Rectangle {
                        Layout.fillWidth: true
                        height: 36
                        radius: 11
                        color: root.glass(Theme.bgElevated, 0.52)
                        border.width: 1
                        border.color: root.glass(Theme.borderDefault, 0.45)
                        clip: true

                        Row {
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            anchors.leftMargin: 8
                            spacing: 2

                            Repeater {
                                model: root.pathSegments()
                                delegate: Row {
                                    required property var modelData
                                    required property int index
                                    spacing: 2

                                    Text {
                                        visible: index > 0
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: "›"
                                        color: Theme.textSecondary
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 13
                                    }

                                    Rectangle {
                                        height: 24
                                        width: segText.implicitWidth + 14
                                        radius: 7
                                        anchors.verticalCenter: parent.verticalCenter
                                        color: segMouse.containsMouse ? root.glass(Theme.accentPrimary, 0.22) : "transparent"
                                        Behavior on color { ColorAnimation { duration: 140 } }

                                        Text {
                                            id: segText
                                            anchors.centerIn: parent
                                            text: modelData.label
                                            color: segMouse.containsMouse ? Theme.accentPrimary : Theme.textPrimary
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 12
                                            font.bold: modelData.path === root.currentPath
                                            Behavior on color { ColorAnimation { duration: 140 } }
                                        }

                                        MouseArea {
                                            id: segMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            onClicked: {
                                                root.searchQuery = ""
                                                root.loadDirectory(modelData.path)
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Поиск / фильтр
                    Rectangle {
                        Layout.preferredWidth: searchInput.activeFocus ? 250 : 205
                        height: 36
                        radius: 11
                        color: root.glass(Theme.bgElevated, 0.56)
                        border.width: 1
                        border.color: searchInput.activeFocus ? Theme.accentPrimary : root.glass(Theme.borderDefault, 0.45)
                        Behavior on Layout.preferredWidth { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                        Behavior on border.color { ColorAnimation { duration: 160 } }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            spacing: 6

                            Text {
                                text: "󰍉"
                                color: searchInput.activeFocus ? Theme.accentPrimary : Theme.textSecondary
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 13
                            }
                            TextInput {
                                id: searchInput
                                Layout.fillWidth: true
                                color: Theme.textPrimary
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 12
                                clip: true
                                text: root.searchQuery
                                onTextChanged: {
                                    root.searchQuery = text
                                    root.applyFilter()
                                }
                                Keys.onPressed: (event) => {
                                    if (event.key === Qt.Key_Delete) {
                                        root.startAction("trash")
                                        event.accepted = true
                                    } else if (event.key === Qt.Key_F2) {
                                        root.startAction("rename")
                                        event.accepted = true
                                    } else if (event.key === Qt.Key_Down) {
                                        if (root.selectedIndex < root.filteredItems.length - 1) {
                                            root.selectedIndex++
                                            root.updatePreview()
                                        }
                                        event.accepted = true
                                    } else if (event.key === Qt.Key_Up) {
                                        if (root.selectedIndex > 0) {
                                            root.selectedIndex--
                                            root.updatePreview()
                                        }
                                        event.accepted = true
                                    } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                        if (root.actionMode === "trash") root.commitAction()
                                        else root.activateItem(root.selectedItem)
                                        event.accepted = true
                                    } else if (event.key === Qt.Key_Escape) {
                                        if (root.actionMode !== "") {
                                            root.actionMode = ""
                                        } else if (root.searchQuery !== "") {
                                            searchInput.text = ""
                                            root.searchQuery = ""
                                            root.applyFilter()
                                        }
                                        keyScope.forceActiveFocus()
                                        event.accepted = true
                                    }
                                }

                                Text {
                                    visible: searchInput.text === "" && !searchInput.activeFocus
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "Filter (/)"
                                    color: Theme.textSecondary
                                    opacity: 0.65
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 11
                                }
                            }
                        }
                    }

                    // Сортировка
                    Rectangle {
                        width: 74; height: 36; radius: 11
                        color: sortMouse.containsMouse ? root.glass(Theme.accentPrimary, 0.18) : root.glass(Theme.bgElevated, 0.52)
                        border.width: 1; border.color: root.glass(Theme.borderDefault, 0.45)
                        scale: sortMouse.pressed ? 0.94 : 1.0
                        Behavior on color { ColorAnimation { duration: 150 } }
                        Behavior on scale { NumberAnimation { duration: 110 } }

                        Text {
                            anchors.centerIn: parent
                            text: root.sortBy.toUpperCase()
                            color: Theme.textPrimary
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 11
                            font.bold: true
                        }
                        MouseArea {
                            id: sortMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: {
                                root.sortBy = root.sortBy === "name" ? "mtime" : (root.sortBy === "mtime" ? "size" : "name")
                                root.loadDirectory(root.currentPath)
                            }
                        }
                    }

                    // Скрытые файлы
                    Rectangle {
                        width: 36; height: 36; radius: 11
                        color: root.showHidden ? Theme.accentPrimary : (hidMouse.containsMouse ? root.glass(Theme.accentPrimary, 0.18) : root.glass(Theme.bgElevated, 0.52))
                        border.width: 1; border.color: root.showHidden ? Theme.accentPrimary : root.glass(Theme.borderDefault, 0.45)
                        scale: hidMouse.pressed ? 0.92 : 1.0
                        Behavior on color { ColorAnimation { duration: 160 } }
                        Behavior on scale { NumberAnimation { duration: 110 } }

                        Text {
                            anchors.centerIn: parent
                            text: "󰘓"
                            color: root.showHidden ? Theme.bgBase : Theme.textPrimary
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 14
                        }
                        MouseArea {
                            id: hidMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: {
                                root.showHidden = !root.showHidden
                                root.loadDirectory(root.currentPath)
                            }
                        }
                    }

                    // Grid / List
                    Rectangle {
                        width: 36; height: 36; radius: 11
                        color: viewMouse.containsMouse ? root.glass(Theme.accentPrimary, 0.18) : root.glass(Theme.bgElevated, 0.52)
                        border.width: 1; border.color: root.glass(Theme.borderDefault, 0.45)
                        scale: viewMouse.pressed ? 0.92 : 1.0
                        Behavior on color { ColorAnimation { duration: 150 } }
                        Behavior on scale { NumberAnimation { duration: 110 } }

                        Text {
                            anchors.centerIn: parent
                            text: root.gridView ? "󰕰" : "󰉹"
                            color: Theme.textPrimary
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 14
                        }
                        MouseArea {
                            id: viewMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: root.gridView = !root.gridView
                        }
                    }

                    // Открыть в Yazi (Kitty)
                    Rectangle {
                        width: 86; height: 36; radius: 11
                        color: yaziMouse.containsMouse ? root.glass(Theme.accentPrimary, 0.22) : root.glass(Theme.bgElevated, 0.52)
                        border.width: 1; border.color: yaziMouse.containsMouse ? Theme.accentPrimary : root.glass(Theme.borderDefault, 0.45)
                        scale: yaziMouse.pressed ? 0.94 : 1.0
                        Behavior on color { ColorAnimation { duration: 150 } }
                        Behavior on scale { NumberAnimation { duration: 110 } }

                        Text {
                            anchors.centerIn: parent
                            text: "󰆍 Yazi"
                            color: Theme.textPrimary
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 12
                        }
                        MouseArea {
                            id: yaziMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: {
                                Quickshell.execDetached(["kitty", "-e", "yazi", root.currentPath])
                                root.open = false
                            }
                        }
                    }

                    // Открыть в Thunar
                    Rectangle {
                        width: 98; height: 36; radius: 11
                        color: thunarMouse.containsMouse ? root.glass(Theme.accentPrimary, 0.22) : root.glass(Theme.bgElevated, 0.52)
                        border.width: 1; border.color: thunarMouse.containsMouse ? Theme.accentPrimary : root.glass(Theme.borderDefault, 0.45)
                        scale: thunarMouse.pressed ? 0.94 : 1.0
                        Behavior on color { ColorAnimation { duration: 150 } }
                        Behavior on scale { NumberAnimation { duration: 110 } }

                        Text {
                            anchors.centerIn: parent
                            text: "󰀻 Thunar"
                            color: Theme.textPrimary
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 12
                        }
                        MouseArea {
                            id: thunarMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: {
                                Quickshell.execDetached(["thunar", root.currentPath])
                                root.open = false
                            }
                        }
                    }
                    // Кнопка закрытия окна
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

                // --- ОСНОВНАЯ ЗОНА (3 колонки) ---
                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 10

                    // 1. Левая панель закладок
                    Rectangle {
                        Layout.preferredWidth: 190
                        Layout.fillHeight: true
                        radius: 14
                        color: root.glass(Theme.bgElevated, 0.46)
                        border.width: 1
                        border.color: root.glass(Theme.borderDefault, 0.38)

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 9
                            spacing: 4

                            Text {
                                text: "PLACES"
                                color: Theme.textSecondary
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 10
                                font.bold: true
                                Layout.leftMargin: 8
                                Layout.bottomMargin: 4
                            }

                            Repeater {
                                model: root.bookmarks
                                delegate: Rectangle {
                                    required property var modelData
                                    Layout.fillWidth: true
                                    height: 34
                                    radius: 10
                                    readonly property bool active: root.currentPath === modelData.path
                                    color: active ? Theme.accentPrimary : (bmMouse.containsMouse ? root.glass(Theme.accentPrimary, 0.14) : "transparent")
                                    scale: bmMouse.pressed ? 0.96 : 1.0
                                    Behavior on color { ColorAnimation { duration: 160 } }
                                    Behavior on scale { NumberAnimation { duration: 110 } }

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 10
                                        anchors.rightMargin: 8
                                        spacing: 9
                                        Text {
                                            text: modelData.icon
                                            color: active ? Theme.bgBase : Theme.accentPrimary
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 14
                                        }
                                        Text {
                                            Layout.fillWidth: true
                                            text: modelData.name
                                            elide: Text.ElideRight
                                            color: active ? Theme.bgBase : Theme.textPrimary
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 12
                                            font.bold: active
                                        }
                                    }
                                    MouseArea {
                                        id: bmMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        onClicked: {
                                            root.searchQuery = ""
                                            root.loadDirectory(modelData.path)
                                        }
                                    }
                                }
                            }

                            Item { Layout.fillHeight: true }

                            // Индикатор буфера (Copy/Cut)
                            Rectangle {
                                visible: root.clipboardPath !== ""
                                Layout.fillWidth: true
                                height: 48
                                radius: 10
                                color: root.glass(Theme.accentPrimary, 0.14)
                                border.width: 1
                                border.color: Theme.accentPrimary

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.margins: 7
                                    spacing: 2
                                    Text {
                                        text: root.clipboardMode === "cut" ? "CUT READY (Ctrl+V)" : "COPY READY (Ctrl+V)"
                                        color: Theme.accentPrimary
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 9
                                        font.bold: true
                                    }
                                    Text {
                                        Layout.fillWidth: true
                                        text: root.clipboardPath.split("/").pop()
                                        elide: Text.ElideRight
                                        color: Theme.textPrimary
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 11
                                    }
                                }
                            }
                        }
                    }

                    // 2. Центр: Список / Сетка файлов
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: 14
                        color: root.glass(Theme.bgElevated, 0.44)
                        border.width: 1
                        border.color: root.glass(Theme.borderDefault, 0.38)
                        clip: true

                        // Пустая папка
                        Column {
                            visible: root.filteredItems.length === 0
                            anchors.centerIn: parent
                            spacing: 6
                            opacity: root.listReveal
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: "󰉖"
                                color: Theme.textSecondary
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 32
                                opacity: 0.6
                            }
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: root.searchQuery !== "" ? "No matches found" : "Folder is empty"
                                color: Theme.textSecondary
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 12
                            }
                        }

                        ListView {
                            id: fileList
                            visible: !root.gridView && root.filteredItems.length > 0
                            anchors.fill: parent
                            anchors.margins: 8
                            spacing: 3
                            model: root.filteredItems
                            currentIndex: root.selectedIndex
                            clip: true
                            opacity: root.listReveal
                            transform: Translate { y: (1.0 - root.listReveal) * 8 }

                            highlightFollowsCurrentItem: false
                            highlight: Rectangle {
                                width: fileList.width
                                height: 34
                                radius: 10
                                color: Theme.accentPrimary
                                y: fileList.currentItem ? fileList.currentItem.y : 0
                                visible: root.selectedIndex >= 0
                                Behavior on y {
                                    SpringAnimation { spring: 4.2; damping: 0.32; mass: 0.6 }
                                }
                            }

                            ScrollBar.vertical: ScrollBar {
                                width: 4
                                policy: ScrollBar.AsNeeded
                                contentItem: Rectangle {
                                    radius: 2
                                    color: root.glass(Theme.accentPrimary, 0.45)
                                }
                            }

                            delegate: Item {
                                required property var modelData
                                required property int index
                                width: fileList.width
                                height: 34
                                readonly property bool isSel: index === root.selectedIndex

                                Rectangle {
                                    anchors.fill: parent
                                    radius: 10
                                    color: (!isSel && rowMouse.containsMouse) ? root.glass(Theme.accentPrimary, 0.12) : "transparent"
                                    Behavior on color { ColorAnimation { duration: 130 } }
                                }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 12
                                    anchors.rightMargin: 12
                                    spacing: 10

                                    Text {
                                        text: root.iconFor(modelData)
                                        color: isSel ? Theme.bgBase : (modelData.isDir ? Theme.accentPrimary : Theme.textSecondary)
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 15
                                        Behavior on color { ColorAnimation { duration: 140 } }
                                    }
                                    Text {
                                        Layout.fillWidth: true
                                        text: modelData.name + (modelData.isSymlink ? " →" : "")
                                        elide: Text.ElideRight
                                        color: isSel ? Theme.bgBase : Theme.textPrimary
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 12
                                        font.bold: isSel
                                        opacity: modelData.hidden ? 0.65 : 1.0
                                        Behavior on color { ColorAnimation { duration: 140 } }
                                    }
                                    Text {
                                        text: modelData.sizeText
                                        color: isSel ? Theme.bgBase : Theme.textSecondary
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 11
                                        Behavior on color { ColorAnimation { duration: 140 } }
                                    }
                                }

                                MouseArea {
                                    id: rowMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    onClicked: {
                                        root.selectedIndex = index
                                        root.updatePreview()
                                    }
                                    onDoubleClicked: root.activateItem(modelData)
                                }
                            }
                        }

                        GridView {
                            id: fileGrid
                            visible: root.gridView && root.filteredItems.length > 0
                            anchors.fill: parent
                            anchors.margins: 10
                            cellWidth: 118
                            cellHeight: 98
                            model: root.filteredItems
                            currentIndex: root.selectedIndex
                            clip: true
                            opacity: root.listReveal
                            transform: Translate { y: (1.0 - root.listReveal) * 8 }

                            highlightFollowsCurrentItem: false
                            highlight: Rectangle {
                                width: 110
                                height: 90
                                radius: 12
                                color: Theme.accentPrimary
                                x: fileGrid.currentItem ? fileGrid.currentItem.x : 0
                                y: fileGrid.currentItem ? fileGrid.currentItem.y : 0
                                visible: root.selectedIndex >= 0
                                Behavior on x { SpringAnimation { spring: 4.2; damping: 0.32; mass: 0.6 } }
                                Behavior on y { SpringAnimation { spring: 4.2; damping: 0.32; mass: 0.6 } }
                            }

                            ScrollBar.vertical: ScrollBar {
                                width: 4
                                policy: ScrollBar.AsNeeded
                                contentItem: Rectangle {
                                    radius: 2
                                    color: root.glass(Theme.accentPrimary, 0.45)
                                }
                            }

                            delegate: Item {
                                required property var modelData
                                required property int index
                                width: 110; height: 90
                                readonly property bool isSel: index === root.selectedIndex

                                Rectangle {
                                    anchors.fill: parent
                                    radius: 12
                                    color: (!isSel && gridMouse.containsMouse) ? root.glass(Theme.accentPrimary, 0.12) : "transparent"
                                    Behavior on color { ColorAnimation { duration: 130 } }
                                }

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.margins: 8
                                    spacing: 4
                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: root.iconFor(modelData)
                                        color: isSel ? Theme.bgBase : (modelData.isDir ? Theme.accentPrimary : Theme.textSecondary)
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 28
                                        scale: gridMouse.containsMouse ? 1.08 : 1.0
                                        Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                                        Behavior on color { ColorAnimation { duration: 140 } }
                                    }
                                    Text {
                                        Layout.fillWidth: true
                                        horizontalAlignment: Text.AlignHCenter
                                        text: modelData.name
                                        elide: Text.ElideRight
                                        maximumLineCount: 2
                                        wrapMode: Text.WrapAnywhere
                                        color: isSel ? Theme.bgBase : Theme.textPrimary
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 11
                                        font.bold: isSel
                                        Behavior on color { ColorAnimation { duration: 140 } }
                                    }
                                }

                                MouseArea {
                                    id: gridMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    onClicked: {
                                        root.selectedIndex = index
                                        root.updatePreview()
                                    }
                                    onDoubleClicked: root.activateItem(modelData)
                                }
                            }
                        }
                    }

                    // 3. Правая панель предпросмотра с плавным выездом
                    Rectangle {
                        Layout.preferredWidth: root.selectedItem !== null ? 305 : 0
                        Layout.fillHeight: true
                        radius: 14
                        color: root.glass(Theme.bgElevated, 0.50)
                        border.width: root.selectedItem !== null ? 1 : 0
                        border.color: root.glass(Theme.borderDefault, 0.42)
                        opacity: root.selectedItem !== null ? 1.0 : 0.0
                        visible: Layout.preferredWidth > 4
                        clip: true

                        Behavior on Layout.preferredWidth { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
                        Behavior on opacity { NumberAnimation { duration: 200 } }

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 12
                            spacing: 10

                            Text {
                                Layout.fillWidth: true
                                text: root.selectedItem ? root.selectedItem.name : ""
                                elide: Text.ElideMiddle
                                color: Theme.textPrimary
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 13
                                font.bold: true
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                Text {
                                    Layout.fillWidth: true
                                    text: root.selectedItem ? (root.selectedItem.category.toUpperCase() + " · " + root.selectedItem.sizeText) : ""
                                    color: Theme.textSecondary
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 11
                                }
                                Rectangle {
                                    visible: root.selectedItem !== null && (root.selectedItem.category === "code" || root.selectedItem.category === "text")
                                    width: 58; height: 22; radius: 6
                                    color: zedMouse.containsMouse ? Theme.accentPrimary : root.glass(Theme.accentPrimary, 0.16)
                                    Behavior on color { ColorAnimation { duration: 140 } }
                                    Text {
                                        anchors.centerIn: parent
                                        text: "Zed ↗"
                                        color: zedMouse.containsMouse ? Theme.bgBase : Theme.accentPrimary
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 10
                                        font.bold: true
                                    }
                                    MouseArea {
                                        id: zedMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        onClicked: if (root.selectedItem) Quickshell.execDetached(["zeditor", root.selectedItem.path])
                                    }
                                }
                            }

                            // Превью картинки с плавным проявлением
                            Rectangle {
                                visible: root.selectedItem !== null && root.selectedItem.category === "image"
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: 10
                                color: root.glass(Theme.bgBase, 0.55)
                                clip: true

                                Image {
                                    anchors.fill: parent
                                    anchors.margins: 6
                                    fillMode: Image.PreserveAspectFit
                                    asynchronous: true
                                    sourceSize.width: 512
                                    sourceSize.height: 512
                                    source: (root.selectedItem && root.selectedItem.category === "image") ? ("file://" + root.selectedItem.path) : ""
                                    opacity: status === Image.Ready ? 1.0 : 0.0
                                    Behavior on opacity { NumberAnimation { duration: 220 } }
                                }
                            }

                            // Превью текста / кода
                            ScrollView {
                                visible: root.selectedItem !== null && (root.selectedItem.category === "code" || root.selectedItem.category === "text")
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                clip: true

                                TextArea {
                                    readOnly: true
                                    text: root.previewLoading ? "Loading..." : root.previewText
                                    color: Theme.textPrimary
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 11
                                    wrapMode: Text.WrapAnywhere
                                    background: Rectangle {
                                        color: root.glass(Theme.bgBase, 0.55)
                                        radius: 10
                                    }
                                }
                            }

                            Item {
                                visible: root.selectedItem !== null && root.selectedItem.category !== "image" && root.selectedItem.category !== "code" && root.selectedItem.category !== "text"
                                Layout.fillHeight: true
                            }

                            // Быстрые действия над файлом
                            GridLayout {
                                Layout.fillWidth: true
                                columns: 2
                                columnSpacing: 6
                                rowSpacing: 6

                                Repeater {
                                    model: [
                                        { label: "New Dir", action: "mkdir" },
                                        { label: "Rename",  action: "rename" },
                                        { label: "Copy",    action: "copy" },
                                        { label: "Trash",   action: "trash" }
                                    ]
                                    delegate: Rectangle {
                                        required property var modelData
                                        Layout.fillWidth: true
                                        height: 32; radius: 9
                                        color: actMouse.containsMouse ? root.glass(Theme.accentPrimary, 0.20) : root.glass(Theme.bgBase, 0.52)
                                        border.width: 1
                                        border.color: actMouse.containsMouse ? Theme.accentPrimary : root.glass(Theme.borderDefault, 0.42)
                                        scale: actMouse.pressed ? 0.94 : 1.0
                                        Behavior on color { ColorAnimation { duration: 140 } }
                                        Behavior on scale { NumberAnimation { duration: 100 } }

                                        Text {
                                            anchors.centerIn: parent
                                            text: modelData.label
                                            color: Theme.textPrimary
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 11
                                        }
                                        MouseArea {
                                            id: actMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            onClicked: {
                                                if (modelData.action === "copy" && root.selectedItem) {
                                                    root.clipboardPath = root.selectedItem.path
                                                    root.clipboardMode = "copy"
                                                } else {
                                                    root.startAction(modelData.action)
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // --- НИЖНЯЯ ПАНЕЛЬ ДЕЙСТВИЙ / СТАТУСА ---
                Rectangle {
                    Layout.fillWidth: true
                    height: 36
                    radius: 11
                    color: root.glass(Theme.bgElevated, 0.52)
                    border.width: 1
                    border.color: root.actionMode !== "" ? Theme.accentPrimary : root.glass(Theme.borderDefault, 0.42)
                    Behavior on border.color { ColorAnimation { duration: 160 } }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 10

                        Text {
                            visible: root.actionMode === ""
                            Layout.fillWidth: true
                            text: root.statusError !== "" ? ("Error: " + root.statusError)
                                  : (root.filteredItems.length + " items · Enter: Open · /: Search · F2: Rename · Del: Trash · Ctrl+H: Hidden")
                            color: root.statusError !== "" ? "#f38ba8" : Theme.textSecondary
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 11
                            elide: Text.ElideRight
                        }

                        Text {
                            visible: root.actionMode === "mkdir" || root.actionMode === "rename"
                            text: root.actionMode === "mkdir" ? "New folder:" : "Rename to:"
                            color: Theme.accentPrimary
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 11
                            font.bold: true
                        }
                        TextInput {
                            id: actionInput
                            visible: root.actionMode === "mkdir" || root.actionMode === "rename"
                            Layout.fillWidth: true
                            color: Theme.textPrimary
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 12
                            Keys.onReturnPressed: root.commitAction()
                            Keys.onEscapePressed: { root.actionMode = ""; keyScope.forceActiveFocus() }
                        }

                        RowLayout {
                            visible: root.actionMode === "trash"
                            Layout.fillWidth: true
                            spacing: 8

                            Text {
                                Layout.fillWidth: true
                                text: root.selectedItem ? ("Move '" + root.selectedItem.name + "' to Trash?") : ""
                                color: Theme.accentPrimary
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 11
                                font.bold: true
                                elide: Text.ElideRight
                            }

                            Rectangle {
                                width: 96; height: 24; radius: 7
                                color: confirmTrashMouse.containsMouse ? Theme.accentPrimary : root.glass(Theme.accentPrimary, 0.22)
                                Text {
                                    anchors.centerIn: parent
                                    text: "Confirm ↵"
                                    color: confirmTrashMouse.containsMouse ? Theme.bgBase : Theme.accentPrimary
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 10
                                    font.bold: true
                                }
                                MouseArea {
                                    id: confirmTrashMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    onClicked: root.commitAction()
                                }
                            }

                            Rectangle {
                                width: 84; height: 24; radius: 7
                                color: cancelTrashMouse.containsMouse ? root.glass(Theme.textSecondary, 0.25) : "transparent"
                                border.width: 1
                                border.color: root.glass(Theme.borderDefault, 0.5)
                                Text {
                                    anchors.centerIn: parent
                                    text: "Cancel"
                                    color: Theme.textSecondary
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 10
                                }
                                MouseArea {
                                    id: cancelTrashMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    onClicked: { root.actionMode = ""; keyScope.forceActiveFocus() }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
