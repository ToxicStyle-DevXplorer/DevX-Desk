// =========================================================================
// [UI] EDITOR STYLE PICKER — Shell Presets, Syntax Themes, Language & Fonts
// =========================================================================
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "../../theme"
import "../../services"

Rectangle {
    id: pickerRoot

    required property var editor

    visible: editor.stylePickerOpen
    width: 348
    height: Math.min(parent.height - 96, pickerCol.implicitHeight + 28)
    radius: editor.rOuter
    color: editor.isDark ? Qt.alpha("#0C0D12", 0.98) : Qt.alpha(Theme.uiBg, 0.98)
    border.width: 1.5
    border.color: Qt.alpha(editor.cAccent, 0.65)
    clip: true
    z: 80

    // Top accent hairline
    Rectangle {
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: 2
        color: editor.cAccent
    }

    Flickable {
        anchors.fill: parent
        anchors.margins: 14
        contentHeight: pickerCol.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

        ColumnLayout {
            id: pickerCol
            width: parent.width
            spacing: 12

            // Header
            RowLayout {
                Layout.fillWidth: true
                Text {
                    Layout.fillWidth: true
                    text: "Стиль и подсветка"
                    color: editor.cText
                    font.family: Theme.uiFontDisplay
                    font.pixelSize: 13
                    font.bold: true
                }
                Text {
                    text: "×"
                    color: closePickM.containsMouse ? Theme.uiDanger : editor.cTextDim
                    font.family: Theme.uiFontMono
                    font.pixelSize: 14
                    font.bold: true
                    MouseArea {
                        id: closePickM
                        anchors.fill: parent
                        anchors.margins: -5
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: editor.stylePickerOpen = false
                    }
                }
            }

            // 1. Shell Visual Preset (5 presets)
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 6
                Text {
                    text: "ПРЕСЕТ ОБОЛОЧКИ"
                    color: editor.cTextDim
                    font.family: Theme.uiFontMono
                    font.pixelSize: 10
                    font.bold: true
                }
                GridLayout {
                    Layout.fillWidth: true
                    columns: 2
                    columnSpacing: 6
                    rowSpacing: 6

                    Repeater {
                        model: [
                            { id: "devx",  name: "DevX Default",  sub: "Из текущей Theme" },
                            { id: "oled",  name: "OLED Minimal",  sub: "#000000 · чистый код" },
                            { id: "hud",   name: "Tactical HUD",  sub: "Острые грани · разметка" },
                            { id: "glass", name: "Frosted Glass", sub: "Полупрозрачный блюр" },
                            { id: "soft",  name: "Soft Contrast", sub: "Мягкий ночной матовый" }
                        ]
                        delegate: Rectangle {
                            id: pCard
                            required property var modelData
                            readonly property bool isSel: EditorService.stylePreset === modelData.id
                            Layout.fillWidth: true
                            Layout.preferredHeight: 44
                            radius: editor.rSmall
                            color: isSel ? Qt.alpha(editor.cAccent, 0.20) : Qt.alpha(editor.cText, 0.05)
                            border.width: isSel ? 1.5 : 1
                            border.color: isSel ? editor.cAccent : editor.cBorder

                            Column {
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.leftMargin: 9
                                anchors.rightMargin: 8
                                spacing: 1
                                Text {
                                    width: parent.width
                                    text: pCard.modelData.name
                                    color: pCard.isSel ? editor.cAccent : editor.cText
                                    font.family: Theme.uiFontDisplay
                                    font.pixelSize: 11
                                    font.bold: true
                                    elide: Text.ElideRight
                                }
                                Text {
                                    width: parent.width
                                    text: pCard.modelData.sub
                                    color: editor.cTextDim
                                    font.family: Theme.uiFontDisplay
                                    font.pixelSize: 9
                                    elide: Text.ElideRight
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: EditorService.stylePreset = pCard.modelData.id
                            }
                        }
                    }
                }
            }

            // 2. Syntax Highlighting Theme (KF6 Repository.themes or install hint)
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 6
                Text {
                    text: "ПАЛИТРА ПОДСВЕТКИ СИНТАКСИСА"
                    color: editor.cTextDim
                    font.family: Theme.uiFontMono
                    font.pixelSize: 10
                    font.bold: true
                }

                // Fallback hint if syntax-highlighting package is not installed
                Rectangle {
                    visible: !EditorService.syntaxHighlightingAvailable
                    Layout.fillWidth: true
                    Layout.preferredHeight: hintCol.implicitHeight + 14
                    radius: editor.rSmall
                    color: Qt.alpha(Theme.uiWarning, 0.14)
                    border.width: 1
                    border.color: Qt.alpha(Theme.uiWarning, 0.55)
                    Column {
                        id: hintCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.margins: 8
                        spacing: 3
                        Text {
                            width: parent.width
                            text: "Модуль org.kde.syntaxhighlighting не найден"
                            color: Theme.uiWarning
                            font.family: Theme.uiFontDisplay
                            font.pixelSize: 11
                            font.bold: true
                            wrapMode: Text.WordWrap
                        }
                        Text {
                            width: parent.width
                            text: "sudo pacman -S syntax-highlighting qt6-declarative"
                            color: editor.cText
                            font.family: Theme.uiFontMono
                            font.pixelSize: 10
                            wrapMode: Text.WordWrap
                        }
                    }
                }

                // Scrollable list of available KDE syntax themes
                Rectangle {
                    visible: EditorService.syntaxHighlightingAvailable
                    Layout.fillWidth: true
                    Layout.preferredHeight: 132
                    radius: editor.rSmall
                    color: Qt.alpha(editor.cText, 0.04)
                    border.width: 1
                    border.color: editor.cBorder
                    clip: true

                    ListView {
                        anchors.fill: parent
                        anchors.margins: 4
                        spacing: 2
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
                        model: ["auto"].concat(EditorService.availableSyntaxThemes)

                        delegate: Rectangle {
                            id: thRow
                            required property string modelData
                            readonly property bool isSel: EditorService.syntaxTheme === modelData
                            width: ListView.view.width
                            height: 26
                            radius: Math.max(3, editor.rSmall - 2)
                            color: isSel ? Qt.alpha(editor.cAccent, 0.22) : (thM.containsMouse ? Qt.alpha(editor.cText, 0.07) : "transparent")
                            border.width: isSel ? 1 : 0
                            border.color: Qt.alpha(editor.cAccent, 0.55)

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.leftMargin: 8
                                anchors.rightMargin: 8
                                text: thRow.modelData === "auto" ? "Auto (по теме Dark / Light)" : thRow.modelData
                                color: thRow.isSel ? editor.cAccent : editor.cText
                                font.family: Theme.uiFontDisplay
                                font.pixelSize: 11
                                font.weight: thRow.isSel ? Font.DemiBold : Font.Normal
                                elide: Text.ElideRight
                            }

                            MouseArea {
                                id: thM
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: EditorService.syntaxTheme = thRow.modelData
                            }
                        }
                    }
                }
            }

            // 3. Language Override
            ColumnLayout {
                visible: EditorService.activeTab !== null
                Layout.fillWidth: true
                spacing: 6
                Text {
                    text: "ЯЗЫК ПОДСВЕТКИ"
                    color: editor.cTextDim
                    font.family: Theme.uiFontMono
                    font.pixelSize: 10
                    font.bold: true
                }
                Flow {
                    Layout.fillWidth: true
                    spacing: 5
                    Repeater {
                        model: ["Auto", "QML", "Lua", "Python", "Bash", "JSON", "C++", "JavaScript", "TypeScript", "CSS", "HTML", "Markdown", "INI Files", "YAML", "TOML"]
                        delegate: Rectangle {
                            id: lChip
                            required property string modelData
                            readonly property string curLang: EditorService.activeTab ? (EditorService.activeTab.manualLanguage || "Auto") : "Auto"
                            readonly property bool isSel: curLang === modelData
                            height: 24
                            width: lTxt.implicitWidth + 14
                            radius: editor.rSmall
                            color: isSel ? Qt.alpha(editor.cAccent, 0.22) : Qt.alpha(editor.cText, 0.05)
                            border.width: 1
                            border.color: isSel ? editor.cAccent : editor.cBorder

                            Text {
                                id: lTxt
                                anchors.centerIn: parent
                                text: lChip.modelData
                                color: lChip.isSel ? editor.cAccent : editor.cText
                                font.family: Theme.uiFontMono
                                font.pixelSize: 10
                                font.bold: lChip.isSel
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: EditorService.setActiveLanguage(lChip.modelData === "Auto" ? "" : lChip.modelData)
                            }
                        }
                    }
                }
            }

            // 4. Typography (Monospace font, integer size, tab width, wrap)
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 8
                Text {
                    text: "ТИПОГРАФИКА И ОТСТУПЫ"
                    color: editor.cTextDim
                    font.family: Theme.uiFontMono
                    font.pixelSize: 10
                    font.bold: true
                }

                Flow {
                    Layout.fillWidth: true
                    spacing: 5
                    Repeater {
                        model: EditorService.installedMonoFonts.slice(0, 8)
                        delegate: Rectangle {
                            id: fChip
                            required property string modelData
                            readonly property bool isSel: EditorService.fontFamily === modelData
                            height: 24
                            width: fTxt.implicitWidth + 14
                            radius: editor.rSmall
                            color: isSel ? Qt.alpha(editor.cAccent, 0.22) : Qt.alpha(editor.cText, 0.05)
                            border.width: 1
                            border.color: isSel ? editor.cAccent : editor.cBorder

                            Text {
                                id: fTxt
                                anchors.centerIn: parent
                                text: fChip.modelData
                                color: fChip.isSel ? editor.cAccent : editor.cText
                                font.family: fChip.modelData
                                font.pixelSize: 10
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: EditorService.fontFamily = fChip.modelData
                            }
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Text {
                        text: "Размер: " + Math.round(EditorService.fontSize) + " px"
                        color: editor.cText
                        font.family: Theme.uiFontMono
                        font.pixelSize: 11
                        Layout.fillWidth: true
                    }

                    SmallBtn {
                        label: "−"
                        onTriggered: EditorService.fontSize = Math.max(9, Math.round(EditorService.fontSize) - 1)
                    }
                    SmallBtn {
                        label: "13"
                        onTriggered: EditorService.fontSize = 13
                    }
                    SmallBtn {
                        label: "+"
                        onTriggered: EditorService.fontSize = Math.min(28, Math.round(EditorService.fontSize) + 1)
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Text {
                        text: "Отступ:"
                        color: editor.cTextDim
                        font.family: Theme.uiFontMono
                        font.pixelSize: 11
                    }
                    SmallBtn {
                        label: "2"
                        active: EditorService.tabWidth === 2
                        onTriggered: EditorService.tabWidth = 2
                    }
                    SmallBtn {
                        label: "4"
                        active: EditorService.tabWidth === 4
                        onTriggered: EditorService.tabWidth = 4
                    }
                    Item { Layout.fillWidth: true }
                    SmallBtn {
                        label: EditorService.wordWrap ? "Wrap: ON" : "Wrap: OFF"
                        active: EditorService.wordWrap
                        onTriggered: EditorService.wordWrap = !EditorService.wordWrap
                    }
                }
            }
        }
    }

    component SmallBtn: Rectangle {
        id: sb
        property string label: ""
        property bool active: false
        signal triggered()

        height: 24
        width: Math.max(28, sbTxt.implicitWidth + 14)
        radius: editor.rSmall
        color: active ? Qt.alpha(editor.cAccent, 0.22) : (sbM.containsMouse ? Qt.alpha(editor.cText, 0.10) : Qt.alpha(editor.cText, 0.05))
        border.width: 1
        border.color: active ? editor.cAccent : editor.cBorder

        Text {
            id: sbTxt
            anchors.centerIn: parent
            text: sb.label
            color: sb.active ? editor.cAccent : editor.cText
            font.family: Theme.uiFontMono
            font.pixelSize: 10
            font.bold: sb.active
        }
        MouseArea {
            id: sbM
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: sb.triggered()
        }
    }
}
