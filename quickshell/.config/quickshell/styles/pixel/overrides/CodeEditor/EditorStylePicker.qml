pragma ComponentBehavior: Bound
// =========================================================================
// [UI] EDITOR STYLE PICKER — Runeforge Oak & Brass Theme/Font Picker
// =========================================================================
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "../../../../theme"
import "../../../../services"

Rectangle {
    id: pickerRoot

    required property var editor

    readonly property var shellPresets: [
        { id: "devx",  name: "DevX Default",  sub: "Из текущей Theme" },
        { id: "oled",  name: "OLED Minimal",  sub: "#000000 · чистый код" },
        { id: "hud",   name: "Tactical HUD",  sub: "Острые грани · разметка" },
        { id: "glass", name: "Frosted Glass", sub: "Полупрозрачный блюр" },
        { id: "soft",  name: "Soft Contrast", sub: "Мягкий ночной матовый" }
    ]
    readonly property var langChoices: ["Auto", "QML", "Lua", "Python", "Bash", "JSON", "C++", "JavaScript", "TypeScript", "CSS", "HTML", "Markdown", "INI Files", "YAML", "TOML"]
    readonly property var themeModel: ["auto"].concat(EditorService.availableSyntaxThemes)
    readonly property var fontModel: EditorService.installedMonoFonts.slice(0, 8)
    readonly property string activeLang: EditorService.activeTab ? (EditorService.activeTab.manualLanguage || "Auto") : "Auto"

    visible: editor.stylePickerOpen
    width: 348
    height: Math.round(Math.min(parent ? parent.height - 96 : 560, pickerCol.implicitHeight + 28))
    radius: 2
    color: "#26170E"
    border.width: 2
    border.color: "#C99955"
    z: 80

    // Top accent hairline
    Rectangle {
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: Math.min(8, pickerRoot.editor.rOuter)
        anchors.rightMargin: Math.min(8, pickerRoot.editor.rOuter)
        height: 2
        radius: 1
        color: pickerRoot.editor.cAccent
    }

    Flickable {
        anchors.fill: parent
        anchors.margins: 14
        contentHeight: pickerCol.implicitHeight
        clip: true
        pixelAligned: true
        interactive: contentHeight > height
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
                    textFormat: Text.PlainText
                    renderType: Text.QtRendering
                    color: pickerRoot.editor.cText
                    font.family: Theme.uiFontDisplay
                    font.pixelSize: 13
                    font.bold: true
                }
                Text {
                    text: "×"
                    textFormat: Text.PlainText
                    renderType: Text.QtRendering
                    color: closePickM.containsMouse ? "#E85D5D" : pickerRoot.editor.cTextDim
                    font.family: Theme.uiFontMono
                    font.pixelSize: 14
                    font.bold: true
                    MouseArea {
                        id: closePickM
                        anchors.fill: parent
                        anchors.margins: -5
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: pickerRoot.editor.stylePickerOpen = false
                    }
                }
            }

            // 1. Shell Visual Preset (5 presets)
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 6
                Text {
                    text: "ПРЕСЕТ ОБОЛОЧКИ"
                    textFormat: Text.PlainText
                    color: pickerRoot.editor.cTextDim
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
                        model: pickerRoot.shellPresets
                        delegate: Rectangle {
                            id: pCard
                            required property var modelData
                            readonly property bool isSel: EditorService.stylePreset === modelData.id
                            Layout.fillWidth: true
                            Layout.preferredHeight: 44
                            radius: pickerRoot.editor.rSmall
                            color: isSel ? pickerRoot.editor.cAccentBg20 : pickerRoot.editor.cTextHover05
                            border.width: isSel ? 2 : 1
                            border.color: isSel ? pickerRoot.editor.cAccent : pickerRoot.editor.cBorder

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
                                    textFormat: Text.PlainText
                                    renderType: Text.QtRendering
                                    color: pCard.isSel ? pickerRoot.editor.cAccent : pickerRoot.editor.cText
                                    font.family: Theme.uiFontDisplay
                                    font.pixelSize: 11
                                    font.bold: true
                                    elide: Text.ElideRight
                                }
                                Text {
                                    width: parent.width
                                    text: pCard.modelData.sub
                                    textFormat: Text.PlainText
                                    renderType: Text.QtRendering
                                    color: pickerRoot.editor.cTextDim
                                    font.family: Theme.uiFontDisplay
                                    font.pixelSize: 9
                                    elide: Text.ElideRight
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: false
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
                    textFormat: Text.PlainText
                    color: pickerRoot.editor.cTextDim
                    font.family: Theme.uiFontMono
                    font.pixelSize: 10
                    font.bold: true
                }

                // Fallback hint if syntax-highlighting package is not installed
                Rectangle {
                    visible: !EditorService.syntaxHighlightingAvailable
                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.round(hintCol.implicitHeight + 14)
                    radius: pickerRoot.editor.rSmall
                    color: pickerRoot.editor.cWarnBg
                    border.width: 1
                    border.color: pickerRoot.editor.cWarnBorder55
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
                            textFormat: Text.PlainText
                            color: Theme.uiWarning
                            font.family: Theme.uiFontDisplay
                            font.pixelSize: 11
                            font.bold: true
                            wrapMode: Text.WordWrap
                        }
                        Text {
                            width: parent.width
                            text: "sudo pacman -S syntax-highlighting qt6-declarative"
                            textFormat: Text.PlainText
                            color: pickerRoot.editor.cText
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
                    radius: pickerRoot.editor.rSmall
                    color: pickerRoot.editor.cTextHover04
                    border.width: 1
                    border.color: pickerRoot.editor.cBorder

                    ListView {
                        anchors.fill: parent
                        anchors.margins: 4
                        spacing: 2
                        clip: true
                        reuseItems: true
                        pixelAligned: true
                        cacheBuffer: 160
                        interactive: contentHeight > height
                        boundsBehavior: Flickable.StopAtBounds
                        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
                        model: pickerRoot.themeModel

                        delegate: Rectangle {
                            id: thRow
                            required property string modelData
                            readonly property bool isSel: EditorService.syntaxTheme === modelData
                            width: ListView.view ? ListView.view.width : 0
                            height: 26
                            radius: Math.max(3, pickerRoot.editor.rSmall - 2)
                            color: isSel ? pickerRoot.editor.cAccentBg22 : (thM.containsMouse ? pickerRoot.editor.cTextHover07 : "transparent")
                            border.width: isSel ? 1 : 0
                            border.color: pickerRoot.editor.cAccentBorder55

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.leftMargin: 8
                                anchors.rightMargin: 8
                                text: thRow.modelData === "auto" ? "Auto (по теме Dark / Light)" : thRow.modelData
                                textFormat: Text.PlainText
                                color: thRow.isSel ? pickerRoot.editor.cAccent : pickerRoot.editor.cText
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
                    textFormat: Text.PlainText
                    color: pickerRoot.editor.cTextDim
                    font.family: Theme.uiFontMono
                    font.pixelSize: 10
                    font.bold: true
                }
                Flow {
                    Layout.fillWidth: true
                    spacing: 5
                    Repeater {
                        model: pickerRoot.langChoices
                        delegate: Rectangle {
                            id: lChip
                            required property string modelData
                            readonly property bool isSel: pickerRoot.activeLang === modelData
                            height: 24
                            width: Math.round(lTxt.implicitWidth + 14)
                            radius: pickerRoot.editor.rSmall
                            color: isSel ? pickerRoot.editor.cAccentBg22 : pickerRoot.editor.cTextHover05
                            border.width: 1
                            border.color: isSel ? pickerRoot.editor.cAccent : pickerRoot.editor.cBorder

                            Text {
                                id: lTxt
                                anchors.fill: parent
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                                text: lChip.modelData
                                textFormat: Text.PlainText
                                color: lChip.isSel ? pickerRoot.editor.cAccent : pickerRoot.editor.cText
                                font.family: Theme.uiFontMono
                                font.pixelSize: 10
                                font.bold: lChip.isSel
                            }
                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: false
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
                    textFormat: Text.PlainText
                    color: pickerRoot.editor.cTextDim
                    font.family: Theme.uiFontMono
                    font.pixelSize: 10
                    font.bold: true
                }

                Flow {
                    Layout.fillWidth: true
                    spacing: 5
                    Repeater {
                        model: pickerRoot.fontModel
                        delegate: Rectangle {
                            id: fChip
                            required property string modelData
                            readonly property bool isSel: EditorService.fontFamily === modelData
                            height: 24
                            width: Math.round(fTxt.implicitWidth + 14)
                            radius: pickerRoot.editor.rSmall
                            color: isSel ? pickerRoot.editor.cAccentBg22 : pickerRoot.editor.cTextHover05
                            border.width: 1
                            border.color: isSel ? pickerRoot.editor.cAccent : pickerRoot.editor.cBorder

                            Text {
                                id: fTxt
                                anchors.fill: parent
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                                text: fChip.modelData
                                textFormat: Text.PlainText
                                color: fChip.isSel ? pickerRoot.editor.cAccent : pickerRoot.editor.cText
                                font.family: fChip.modelData
                                font.pixelSize: 10
                            }
                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: false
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
                        textFormat: Text.PlainText
                        color: pickerRoot.editor.cText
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
                        textFormat: Text.PlainText
                        color: pickerRoot.editor.cTextDim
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
        width: Math.round(Math.max(28, sbTxt.implicitWidth + 14))
        radius: pickerRoot.editor.rSmall
        color: active ? pickerRoot.editor.cAccentBg22 : (sbM.containsMouse ? pickerRoot.editor.cTextHover10 : pickerRoot.editor.cTextHover05)
        border.width: 1
        border.color: active ? pickerRoot.editor.cAccent : pickerRoot.editor.cBorder

        Text {
            id: sbTxt
            anchors.fill: parent
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            text: sb.label
            textFormat: Text.PlainText
            color: sb.active ? pickerRoot.editor.cAccent : pickerRoot.editor.cText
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
