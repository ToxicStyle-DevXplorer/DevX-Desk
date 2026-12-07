import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

ShellRoot {
    id: root

    property var allLogos: []
    property string filterMode: "all" // "all" | "static" | "anim"
    property string searchQuery: ""
    property int selectedIdx: 0
    property string currentMode: "static"
    property bool applying: false

    // Палитра с автоподхватом из matugen colors.json
    property color cBgBase: "#11131A"
    property color cBgCard: "#181B24"
    property color cBgElevated: "#222634"
    property color cAccent: "#CBA6F7"
    property color cSecondary: "#89B4FA"
    property color cText: "#CDD6F4"
    property color cSubtext: "#9399B2"
    property color cBorder: "#2E3244"

    readonly property string logosDir: Quickshell.env("HOME") + "/Projects/DevX-Desk/fastfetch/.config/fastfetch/logos"
    readonly property string ffDir: Quickshell.env("HOME") + "/Projects/DevX-Desk/fastfetch/.config/fastfetch"

    readonly property var filteredLogos: {
        let q = searchQuery.trim().toLowerCase();
        return allLogos.filter(item => {
            if (filterMode === "anim" && !item.isAnim) return false;
            if (filterMode === "static" && item.isAnim) return false;
            if (q !== "" && item.name.toLowerCase().indexOf(q) === -1) return false;
            return true;
        });
    }

    onFilteredLogosChanged: {
        if (selectedIdx >= filteredLogos.length) {
            selectedIdx = Math.max(0, filteredLogos.length - 1);
        }
    }

    Component.onCompleted: {
        colorsFile.reload();
        modeFile.reload();
        scanProc.running = true;
    }

    function applyLogo(item) {
        if (!item || applying) return;
        applying = true;
        applyProc.command = [Quickshell.env("HOME") + "/.local/bin/fflogo-apply", item.path, "--no-fetch"];
        applyProc.running = true;
    }

    FileView {
        id: colorsFile
        path: Quickshell.env("HOME") + "/.config/quickshell/config/colors.json"
        onLoaded: {
            try {
                let d = JSON.parse(text().trim() || "{}");
                let c = d.colors || d;
                if (c.surface || c.bgBase || c.background) root.cBgBase = c.surface || c.bgBase || c.background;
                if (c.surface_container || c.bgCard) root.cBgCard = c.surface_container || c.bgCard;
                if (c.surface_container_high || c.bgElevated) root.cBgElevated = c.surface_container_high || c.bgElevated;
                if (c.primary || c.accentPrimary) root.cAccent = c.primary || c.accentPrimary;
                if (c.tertiary || c.secondary) root.cSecondary = c.tertiary || c.secondary;
                if (c.on_surface || c.textPrimary) root.cText = c.on_surface || c.textPrimary;
                if (c.on_surface_variant || c.textSecondary) root.cSubtext = c.on_surface_variant || c.textSecondary;
                if (c.outline_variant || c.borderDefault) root.cBorder = c.outline_variant || c.borderDefault;
            } catch (e) {}
        }
    }

    FileView {
        id: modeFile
        path: root.ffDir + "/.mode"
        onLoaded: root.currentMode = text().trim() || "static"
    }

    Process {
        id: scanProc
        command: [
            "sh", "-c",
            "mkdir -p \"$1\" && find \"$1\" -maxdepth 2 -type f \\( -iname '*.png' -o -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.webp' -o -iname '*.gif' \\) | sort",
            "sh", root.logosDir
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                let lines = text.trim().split("\n").filter(l => l.trim() !== "");
                let arr = [];
                for (let p of lines) {
                    let name = p.split("/").pop();
                    let isAnim = /\.gif$/i.test(name);
                    arr.push({ path: p, name: name, isAnim: isAnim });
                }
                root.allLogos = arr;
            }
        }
    }

    Process {
        id: applyProc
        onExited: Qt.quit()
    }

    PanelWindow {
        id: pickerWin
        visible: true
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
        WlrLayershell.exclusionMode: ExclusionMode.Ignore

        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }

        color: "#B804060A"

        MouseArea {
            anchors.fill: parent
            onClicked: Qt.quit()
        }

        FocusScope {
            id: mainScope
            anchors.centerIn: parent
            width: Math.min(parent.width - 80, 980)
            height: Math.min(parent.height - 100, 660)
            focus: true

            Component.onCompleted: searchBox.forceActiveFocus()

            Rectangle {
                anchors.fill: parent
                radius: 22
                color: root.cBgBase
                border.width: 1
                border.color: root.cAccent

                MouseArea { anchors.fill: parent }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 20
                    spacing: 14

                    // --- ВЕРХНЯЯ ПАНЕЛЬ ---
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10

                        Rectangle {
                            Layout.preferredWidth: titleRow.implicitWidth + 22
                            Layout.preferredHeight: 34
                            radius: 17
                            color: root.cAccent

                            Row {
                                id: titleRow
                                anchors.centerIn: parent
                                spacing: 8

                                Text {
                                    text: "󰏘 FASTFETCH LOGO"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 11
                                    font.bold: true
                                    color: root.cBgBase
                                }

                                Text {
                                    text: root.filteredLogos.length
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 10
                                    font.bold: true
                                    color: root.cBgBase
                                }
                            }
                        }

                        // Кнопки фильтрации: ALL / STATIC / ANIMATED
                        Repeater {
                            model: [
                                { id: "all", label: "ALL" },
                                { id: "static", label: "󰋩 STATIC" },
                                { id: "anim", label: "󰵝 ANIMATED" }
                            ]

                            delegate: Rectangle {
                                required property var modelData
                                readonly property bool active: root.filterMode === modelData.id

                                Layout.preferredWidth: tabTxt.implicitWidth + 20
                                Layout.preferredHeight: 34
                                radius: 17
                                color: active ? root.cSecondary : root.cBgCard
                                border.width: 1
                                border.color: active ? root.cSecondary : root.cBorder

                                Text {
                                    id: tabTxt
                                    anchors.centerIn: parent
                                    text: modelData.label
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 10
                                    font.bold: true
                                    color: active ? root.cBgBase : root.cSubtext
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.filterMode = modelData.id;
                                        root.selectedIdx = 0;
                                    }
                                }
                            }
                        }

                        // Строка поиска
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 34
                            radius: 17
                            color: root.cBgCard
                            border.width: 1
                            border.color: searchBox.activeFocus ? root.cAccent : root.cBorder

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 14
                                anchors.rightMargin: 12
                                spacing: 8

                                Text {
                                    text: "󰍉"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 12
                                    color: root.cAccent
                                }

                                TextInput {
                                    id: searchBox
                                    Layout.fillWidth: true
                                    focus: true
                                    text: root.searchQuery
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 11
                                    color: root.cText
                                    clip: true
                                    onTextChanged: root.searchQuery = text

                                    Text {
                                        anchors.fill: parent
                                        verticalAlignment: Text.AlignVCenter
                                        text: "Filter logos..."
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 11
                                        color: root.cSubtext
                                        visible: searchBox.text === ""
                                    }

                                    Keys.onEscapePressed: {
                                        if (root.searchQuery !== "") root.searchQuery = "";
                                        else Qt.quit();
                                    }
                                    Keys.onReturnPressed: {
                                        if (root.filteredLogos.length > 0) root.applyLogo(root.filteredLogos[root.selectedIdx]);
                                    }
                                    Keys.onEnterPressed: {
                                        if (root.filteredLogos.length > 0) root.applyLogo(root.filteredLogos[root.selectedIdx]);
                                    }
                                    Keys.onRightPressed: {
                                        if (root.filteredLogos.length > 0) root.selectedIdx = Math.min(root.filteredLogos.length - 1, root.selectedIdx + 1);
                                    }
                                    Keys.onLeftPressed: {
                                        if (root.filteredLogos.length > 0) root.selectedIdx = Math.max(0, root.selectedIdx - 1);
                                    }
                                    Keys.onDownPressed: {
                                        if (root.filteredLogos.length > 0) {
                                            let cols = Math.max(1, Math.floor(logoGrid.width / logoGrid.cellWidth));
                                            root.selectedIdx = Math.min(root.filteredLogos.length - 1, root.selectedIdx + cols);
                                        }
                                    }
                                    Keys.onUpPressed: {
                                        if (root.filteredLogos.length > 0) {
                                            let cols = Math.max(1, Math.floor(logoGrid.width / logoGrid.cellWidth));
                                            root.selectedIdx = Math.max(0, root.selectedIdx - cols);
                                        }
                                    }
                                }
                            }
                        }

                        // Открыть папку logos в файловом менеджере
                        Rectangle {
                            Layout.preferredWidth: folderTxt.implicitWidth + 18
                            Layout.preferredHeight: 34
                            radius: 17
                            color: folderMa.containsMouse ? root.cBgElevated : root.cBgCard
                            border.width: 1
                            border.color: folderMa.containsMouse ? root.cAccent : root.cBorder

                            Text {
                                id: folderTxt
                                anchors.centerIn: parent
                                text: "󰉋 + ADD"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 10
                                font.bold: true
                                color: root.cText
                            }

                            MouseArea {
                                id: folderMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    Quickshell.execDetached(["xdg-open", root.logosDir]);
                                    Qt.quit();
                                }
                            }
                        }

                        // Закрыть
                        Rectangle {
                            Layout.preferredWidth: 34
                            Layout.preferredHeight: 34
                            radius: 17
                            color: closeMa.containsMouse ? "#33F43F5E" : root.cBgCard
                            border.width: 1
                            border.color: closeMa.containsMouse ? "#F43F5E" : root.cBorder

                            Text {
                                anchors.centerIn: parent
                                text: "✕"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 11
                                font.bold: true
                                color: closeMa.containsMouse ? "#F43F5E" : root.cSubtext
                            }

                            MouseArea {
                                id: closeMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: Qt.quit()
                            }
                        }
                    }

                    // --- СЕТКА ПРЕВЬЮ ЛОГОТИПОВ ---
                    GridView {
                        id: logoGrid
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        cellWidth: Math.floor(width / Math.max(2, Math.floor(width / 185)))
                        cellHeight: 205
                        model: root.filteredLogos
                        currentIndex: root.selectedIdx

                        Text {
                            anchors.centerIn: parent
                            visible: root.filteredLogos.length === 0
                            text: "No logos found in fastfetch/logos"
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 12
                            color: root.cSubtext
                        }

                        delegate: Item {
                            id: cardSlot
                            required property var modelData
                            required property int index
                            readonly property bool isSel: index === root.selectedIdx
                            readonly property string fileUrl: "file://" + modelData.path.replace(/#/g, "%23")

                            width: logoGrid.cellWidth
                            height: logoGrid.cellHeight

                            Rectangle {
                                anchors.fill: parent
                                anchors.margins: 6
                                radius: 14
                                color: isSel ? root.cBgElevated : root.cBgCard
                                border.width: isSel ? 2 : 1
                                border.color: isSel ? root.cAccent : root.cBorder

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.margins: 8
                                    spacing: 8

                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        radius: 10
                                        color: root.cBgBase
                                        clip: true

                                        // Статичное превью
                                        Image {
                                            anchors.fill: parent
                                            visible: !cardSlot.modelData.isAnim
                                            source: cardSlot.modelData.isAnim ? "" : cardSlot.fileUrl
                                            fillMode: Image.PreserveAspectCrop
                                            asynchronous: true
                                            sourceSize: Qt.size(256, 256)
                                        }

                                        // Живое анимированное превью для GIF
                                        AnimatedImage {
                                            anchors.fill: parent
                                            visible: cardSlot.modelData.isAnim
                                            source: cardSlot.modelData.isAnim ? cardSlot.fileUrl : ""
                                            fillMode: Image.PreserveAspectCrop
                                            playing: true
                                            asynchronous: true
                                        }

                                        // Бейдж типа файла (GIF / IMG)
                                        Rectangle {
                                            anchors.top: parent.top
                                            anchors.right: parent.right
                                            anchors.margins: 6
                                            width: typeLbl.implicitWidth + 10
                                            height: 18
                                            radius: 6
                                            color: cardSlot.modelData.isAnim ? root.cAccent : "#CC0A0D14"

                                            Text {
                                                id: typeLbl
                                                anchors.centerIn: parent
                                                text: cardSlot.modelData.isAnim ? "GIF" : "IMG"
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: 8
                                                font.bold: true
                                                color: cardSlot.modelData.isAnim ? root.cBgBase : root.cText
                                            }
                                        }
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        horizontalAlignment: Text.AlignHCenter
                                        text: cardSlot.modelData.name
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 10
                                        font.bold: isSel
                                        color: isSel ? root.cAccent : root.cText
                                        elide: Text.ElideRight
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onEntered: root.selectedIdx = index
                                    onClicked: root.applyLogo(cardSlot.modelData)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
