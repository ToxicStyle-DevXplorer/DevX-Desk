// =========================================================================
// [UI] EDITOR TOP BAR — Window Controls, Back to Files, Tabs & Quick Tools
// =========================================================================
import QtQuick
import QtQuick.Layouts
import "../../theme"
import "../../services"
import "../Shared"

Rectangle {
    id: topBar

    required property var editor

    Layout.fillWidth: true
    Layout.preferredHeight: 42
    color: editor.cBarBg
    border.width: 0

    // Bottom hairline divider
    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: 1
        color: editor.cBorder
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 12
        anchors.rightMargin: 10
        spacing: 8

        // Left-side macOS-style DevX Window Controls (single close system)
        WindowControls_UI {
            Layout.alignment: Qt.AlignVCenter
            showWindowControls: true
            windowClass: "devx-codeeditor"
            windowTitle: "DevX CodeEditor"
            isMaximized: EditorService.sizeMode === "max"
            onCloseRequested: editor.requestCloseEditor()
            onMinimizeRequested: EditorService.requestHide()
            onMaximizeToggled: EditorService.toggleMaxMode()
        }

        // Seamless Back to FileManager button (visible when opened from FileManager)
        Rectangle {
            visible: EditorService.openedFromFileManager
            Layout.preferredHeight: 26
            Layout.preferredWidth: backRow.implicitWidth + 16
            radius: editor.rSmall
            color: backM.containsMouse ? Qt.alpha(editor.cAccent, 0.20) : Qt.alpha(editor.cText, 0.06)
            border.width: 1
            border.color: backM.containsMouse ? editor.cAccent : editor.cBorder

            Row {
                id: backRow
                anchors.centerIn: parent
                spacing: 5
                Text {
                    text: "←"
                    color: editor.cAccent
                    font.family: Theme.uiFontMono
                    font.pixelSize: 12
                    font.bold: true
                    anchors.verticalCenter: parent.verticalCenter
                }
                Text {
                    text: "Файлы"
                    color: editor.cText
                    font.family: Theme.uiFontDisplay
                    font.pixelSize: 11
                    font.weight: Font.DemiBold
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            MouseArea {
                id: backM
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: editor.requestCloseEditor()
            }
        }

        // Scrollable Tabs Strip
        Flickable {
            id: tabsFlick
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentWidth: tabsRow.implicitWidth + 4
            contentHeight: height
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            Row {
                id: tabsRow
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4

                Repeater {
                    model: EditorService.tabs
                    delegate: Rectangle {
                        id: tabPill
                        required property var modelData
                        required property int index
                        readonly property bool isAct: index === EditorService.activeTabIndex

                        height: 28
                        width: Math.min(185, tabInner.implicitWidth + 18)
                        radius: editor.rSmall
                        color: isAct
                               ? Qt.alpha(editor.cAccent, editor.isDark ? 0.20 : 0.14)
                               : (tabM.containsMouse ? Qt.alpha(editor.cText, 0.07) : "transparent")
                        border.width: 1
                        border.color: isAct ? Qt.alpha(editor.cAccent, 0.62) : (tabM.containsMouse ? editor.cBorder : "transparent")

                        // Active top accent bar
                        Rectangle {
                            visible: tabPill.isAct
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.leftMargin: 6
                            anchors.rightMargin: 6
                            height: 2
                            radius: 1
                            color: editor.cAccent
                        }

                        Row {
                            id: tabInner
                            anchors.centerIn: parent
                            spacing: 6

                            // Dirty indicator dot
                            Rectangle {
                                visible: !!tabPill.modelData.isDirty
                                width: 6
                                height: 6
                                radius: 3
                                color: editor.cAccent
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                text: tabPill.modelData.name || "Untitled"
                                color: tabPill.isAct ? editor.cText : editor.cTextDim
                                font.family: Theme.uiFontDisplay
                                font.pixelSize: 11
                                font.weight: tabPill.isAct ? Font.DemiBold : Font.Normal
                                elide: Text.ElideRight
                                width: Math.min(120, implicitWidth)
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            // RO micro badge inside tab
                            Text {
                                visible: !!tabPill.modelData.isReadOnly
                                text: "RO"
                                color: Theme.uiWarning
                                font.family: Theme.uiFontMono
                                font.pixelSize: 9
                                font.bold: true
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                text: "×"
                                color: tabClsM.containsMouse ? Theme.uiDanger : editor.cTextDim
                                font.family: Theme.uiFontMono
                                font.pixelSize: 12
                                font.bold: true
                                anchors.verticalCenter: parent.verticalCenter
                                MouseArea {
                                    id: tabClsM
                                    anchors.fill: parent
                                    anchors.margins: -4
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: editor.requestCloseTab(tabPill.index)
                                }
                            }
                        }

                        MouseArea {
                            id: tabM
                            anchors.fill: parent
                            anchors.rightMargin: 18
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                            cursorShape: Qt.PointingHandCursor
                            onClicked: (mouse) => {
                                if (mouse.button === Qt.MiddleButton) editor.requestCloseTab(tabPill.index);
                                else EditorService.switchTab(tabPill.index);
                            }
                        }
                    }
                }

                // New scratch tab button '+'
                Rectangle {
                    width: 26
                    height: 26
                    anchors.verticalCenter: parent.verticalCenter
                    radius: editor.rSmall
                    color: newTabM.containsMouse ? Qt.alpha(editor.cAccent, 0.16) : "transparent"
                    border.width: 1
                    border.color: newTabM.containsMouse ? Qt.alpha(editor.cAccent, 0.5) : "transparent"
                    Text {
                        anchors.centerIn: parent
                        text: "+"
                        color: newTabM.containsMouse ? editor.cAccent : editor.cTextDim
                        font.family: Theme.uiFontMono
                        font.pixelSize: 13
                        font.bold: true
                    }
                    MouseArea {
                        id: newTabM
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: EditorService.openScratchTab("", "")
                    }
                }
            }
        }

        // Right-side Tool Strip
        Row {
            Layout.alignment: Qt.AlignVCenter
            spacing: 5

            // Archive Context Badge («ВНУТРИ АРХИВА»)
            Rectangle {
                visible: EditorService.activeTab !== null && !!EditorService.activeTab.archiveContext
                height: 24
                width: archBadgeTxt.implicitWidth + 14
                radius: editor.rSmall
                color: Qt.alpha(editor.cAccent, 0.20)
                border.width: 1
                border.color: editor.cAccent
                Text {
                    id: archBadgeTxt
                    anchors.centerIn: parent
                    text: "\uf1c6 ВНУТРИ АРХИВА"
                    color: editor.cAccent
                    font.family: Theme.uiFontMono
                    font.pixelSize: 10
                    font.bold: true
                }
            }

            // RO Badge
            Rectangle {
                visible: EditorService.activeTab !== null && !!EditorService.activeTab.isReadOnly
                height: 24
                width: 30
                radius: editor.rSmall
                color: Qt.alpha(Theme.uiWarning, 0.18)
                border.width: 1
                border.color: Qt.alpha(Theme.uiWarning, 0.62)
                Text {
                    anchors.centerIn: parent
                    text: "RO"
                    color: Theme.uiWarning
                    font.family: Theme.uiFontMono
                    font.pixelSize: 10
                    font.bold: true
                }
            }

            // Language Badge
            TopToolBtn {
                visible: EditorService.activeTab !== null
                label: EditorService.activeTab ? (EditorService.activeTab.manualLanguage || EditorService.activeTab.language || "Text") : ""
                highlighted: editor.stylePickerOpen
                onTriggered: editor.stylePickerOpen = !editor.stylePickerOpen
            }

            // Clipboard Open
            TopIconBtn {
                glyph: "\uf0ea"
                tip: "Из буфера"
                onTriggered: EditorService.openFromClipboard()
            }

            // Style Picker
            TopIconBtn {
                glyph: "\uf1fc"
                tip: "Стиль"
                highlighted: editor.stylePickerOpen
                onTriggered: editor.stylePickerOpen = !editor.stylePickerOpen
            }

            // Cycle Size (compact / expanded / max)
            TopToolBtn {
                label: EditorService.sizeMode === "compact" ? "CMP" : (EditorService.sizeMode === "expanded" ? "EXP" : "MAX")
                onTriggered: EditorService.cycleSizeMode()
            }

            // Open in VS Code
            TopToolBtn {
                visible: EditorService.activeTab !== null && EditorService.activeTab.path !== ""
                label: "VS Code"
                onTriggered: EditorService.openInVsCode(EditorService.activeTab.path)
            }
        }
    }

    component TopIconBtn: Rectangle {
        id: ib
        property string glyph: ""
        property string tip: ""
        property bool highlighted: false
        signal triggered()

        width: 28
        height: 26
        radius: editor.rSmall
        color: (ibM.containsMouse || highlighted) ? Qt.alpha(editor.cAccent, 0.18) : Qt.alpha(editor.cText, 0.05)
        border.width: 1
        border.color: (ibM.containsMouse || highlighted) ? Qt.alpha(editor.cAccent, 0.65) : editor.cBorder

        Text {
            anchors.centerIn: parent
            text: ib.glyph
            color: (ibM.containsMouse || ib.highlighted) ? editor.cAccent : editor.cText
            font.family: Theme.uiFontMono
            font.pixelSize: 11
        }
        MouseArea {
            id: ibM
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: ib.triggered()
        }
    }

    component TopToolBtn: Rectangle {
        id: tb
        property string label: ""
        property bool highlighted: false
        signal triggered()

        height: 26
        width: tbTxt.implicitWidth + 14
        radius: editor.rSmall
        color: (tbM.containsMouse || highlighted) ? Qt.alpha(editor.cAccent, 0.18) : Qt.alpha(editor.cText, 0.05)
        border.width: 1
        border.color: (tbM.containsMouse || highlighted) ? Qt.alpha(editor.cAccent, 0.65) : editor.cBorder

        Text {
            id: tbTxt
            anchors.centerIn: parent
            text: tb.label
            color: (tbM.containsMouse || tb.highlighted) ? editor.cAccent : editor.cText
            font.family: Theme.uiFontMono
            font.pixelSize: 10
            font.bold: true
        }
        MouseArea {
            id: tbM
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: tb.triggered()
        }
    }
}
