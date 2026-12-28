// =========================================================================
// [UI] EDITOR TOP BAR — Window Controls, Back to Files, Tabs & Quick Tools
// =========================================================================
import QtQuick
import QtQuick.Layouts
import "../../../../theme"
import "../../../../services"
import "../../../../components/Shared"

Rectangle {
    id: topBar

    required property var editor

    readonly property var actTab: EditorService.activeTab

    Layout.fillWidth: true
    Layout.preferredHeight: 42
    color: editor.cBarBg
    border.width: 0
    clip: true

    // Shield top bar from scrolled TextEdit hover/IBeam bleed-through
    MouseArea {
        anchors.fill: parent
        z: -1
        hoverEnabled: true
        cursorShape: Qt.ArrowCursor
    }

    function ensureActiveTabVisible(): void {
        const idx = EditorService.activeTabIndex;
        if (idx < 0 || idx >= tabsRep.count) return;
        const item = tabsRep.itemAt(idx);
        if (!item) return;
        const maxX = Math.max(0, tabsFlick.contentWidth - tabsFlick.width);
        if (maxX <= 0) {
            tabsFlick.contentX = 0;
            return;
        }
        const left = item.x;
        const right = item.x + item.width;
        if (left < tabsFlick.contentX) {
            tabsFlick.contentX = Math.max(0, left - 4);
        } else if (right > tabsFlick.contentX + tabsFlick.width) {
            tabsFlick.contentX = Math.min(maxX, right - tabsFlick.width + 6);
        }
    }

    Connections {
        target: EditorService
        function onActiveTabIndexChanged() {
            Qt.callLater(() => topBar.ensureActiveTabVisible());
        }
    }

    // Bottom hairline divider
    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: 1
        color: topBar.editor.cBorder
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
            styleModuleId: "code-editor"
            styleModuleTitle: "Code Editor"
            isMaximized: EditorService.sizeMode === "max"
            onCloseRequested: topBar.editor.requestCloseEditor()
            onMinimizeRequested: {
                if (EditorService.sizeMode === "compact") EditorService.setSizeMode("expanded");
                else EditorService.setSizeMode("compact");
            }
            onMaximizeToggled: EditorService.toggleMaxMode()
        }

        // Seamless Back to FileManager button (visible when opened from FileManager)
        Rectangle {
            visible: EditorService.openedFromFileManager
            Layout.preferredHeight: 26
            Layout.preferredWidth: Math.round(backRow.implicitWidth + 16)
            radius: topBar.editor.rSmall
            color: backM.containsMouse ? topBar.editor.cAccentBg20 : topBar.editor.cTextHover06
            border.width: 1
            border.color: backM.containsMouse ? topBar.editor.cAccent : topBar.editor.cBorder

            Row {
                id: backRow
                anchors.centerIn: parent
                spacing: 5
                Text {
                    text: "←"
                    textFormat: Text.PlainText
                    color: topBar.editor.cAccent
                    font.family: Theme.uiFontMono
                    font.pixelSize: 12
                    font.bold: true
                    anchors.verticalCenter: parent.verticalCenter
                }
                Text {
                    text: "Файлы"
                    textFormat: Text.PlainText
                    color: topBar.editor.cText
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
                onClicked: topBar.editor.requestCloseEditor()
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
            pixelAligned: true
            interactive: contentWidth > width
            boundsBehavior: Flickable.StopAtBounds

            WheelHandler {
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                onWheel: (ev) => {
                    const maxX = Math.max(0, tabsFlick.contentWidth - tabsFlick.width);
                    if (maxX <= 0) return;
                    const delta = ev.angleDelta.y !== 0 ? ev.angleDelta.y : ev.angleDelta.x;
                    tabsFlick.contentX = Math.max(0, Math.min(maxX, tabsFlick.contentX - Math.round(delta * 0.45)));
                    ev.accepted = true;
                }
            }

            Row {
                id: tabsRow
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4

                Repeater {
                    id: tabsRep
                    model: EditorService.tabs
                    delegate: Rectangle {
                        id: tabPill
                        required property var modelData
                        required property int index
                        readonly property bool isAct: index === EditorService.activeTabIndex
                        readonly property bool isDirty: Boolean(modelData && modelData.isDirty)
                        readonly property bool isRo: Boolean(modelData && modelData.isReadOnly)

                        height: 28
                        width: Math.round(Math.min(185, tabInner.implicitWidth + 18))
                        radius: topBar.editor.rSmall
                        color: isAct
                               ? (topBar.editor.isDark ? topBar.editor.cAccentBg20 : topBar.editor.cAccentBg14)
                               : (tabM.containsMouse ? topBar.editor.cTextHover07 : "transparent")
                        border.width: 1
                        border.color: isAct ? topBar.editor.cAccentBorder62 : (tabM.containsMouse ? topBar.editor.cBorder : "transparent")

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
                            color: topBar.editor.cAccent
                        }

                        Row {
                            id: tabInner
                            anchors.centerIn: parent
                            spacing: 6

                            // Dirty indicator dot
                            Rectangle {
                                visible: tabPill.isDirty
                                width: 6
                                height: 6
                                radius: 3
                                color: topBar.editor.cAccent
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                text: tabPill.modelData ? (tabPill.modelData.name || "Untitled") : "Untitled"
                                textFormat: Text.PlainText
                                color: tabPill.isAct ? topBar.editor.cText : topBar.editor.cTextDim
                                font.family: Theme.uiFontDisplay
                                font.pixelSize: 11
                                font.weight: tabPill.isAct ? Font.DemiBold : Font.Normal
                                elide: Text.ElideRight
                                width: Math.round(Math.min(120, implicitWidth))
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            // RO micro badge inside tab
                            Text {
                                visible: tabPill.isRo
                                text: "RO"
                                textFormat: Text.PlainText
                                color: topBar.editor.sty.warning
                                font.family: topBar.editor.sty.fontMono
                                font.pixelSize: 9
                                font.bold: true
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                text: "×"
                                textFormat: Text.PlainText
                                color: tabClsM.containsMouse ? topBar.editor.sty.danger : topBar.editor.cTextDim
                                font.family: topBar.editor.sty.fontMono
                                font.pixelSize: 12
                                font.bold: true
                                anchors.verticalCenter: parent.verticalCenter
                                MouseArea {
                                    id: tabClsM
                                    anchors.fill: parent
                                    anchors.margins: -4
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: topBar.editor.requestCloseTab(tabPill.index)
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
                                if (mouse.button === Qt.MiddleButton) topBar.editor.requestCloseTab(tabPill.index);
                                else {
                                    topBar.editor.flushCanvasContent();
                                    EditorService.switchTab(tabPill.index);
                                }
                            }
                        }
                    }
                }

                // New scratch tab button '+'
                Rectangle {
                    width: 26
                    height: 26
                    anchors.verticalCenter: parent.verticalCenter
                    radius: topBar.editor.rSmall
                    color: newTabM.containsMouse ? topBar.editor.cAccentBg16 : "transparent"
                    border.width: 1
                    border.color: newTabM.containsMouse ? topBar.editor.cAccentBorder50 : "transparent"
                    Text {
                        anchors.fill: parent
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        text: "+"
                        textFormat: Text.PlainText
                        color: newTabM.containsMouse ? topBar.editor.cAccent : topBar.editor.cTextDim
                        font.family: Theme.uiFontMono
                        font.pixelSize: 13
                        font.bold: true
                    }
                    MouseArea {
                        id: newTabM
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            topBar.editor.flushCanvasContent();
                            EditorService.openScratchTab("", "");
                        }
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
                visible: topBar.actTab !== null && Boolean(topBar.actTab.archiveContext)
                height: 24
                width: Math.round(archBadgeTxt.implicitWidth + 14)
                radius: topBar.editor.rSmall
                color: topBar.editor.cAccentBg20
                border.width: 1
                border.color: topBar.editor.cAccent
                Text {
                    id: archBadgeTxt
                    anchors.fill: parent
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    text: "\uf1c6 ВНУТРИ АРХИВА"
                    textFormat: Text.PlainText
                    color: topBar.editor.cAccent
                    font.family: Theme.uiFontMono
                    font.pixelSize: 10
                    font.bold: true
                }
            }

            // RO Badge
            Rectangle {
                visible: topBar.actTab !== null && Boolean(topBar.actTab.isReadOnly)
                height: 24
                width: 30
                radius: topBar.editor.rSmall
                color: topBar.editor.cWarnBg
                border.width: 1
                border.color: topBar.editor.cWarnBorder
                Text {
                    anchors.fill: parent
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    text: "RO"
                    textFormat: Text.PlainText
                    color: topBar.editor.sty.warning
                    font.family: topBar.editor.sty.fontMono
                    font.pixelSize: 10
                    font.bold: true
                }
            }

            // Language Badge
            TopToolBtn {
                visible: topBar.actTab !== null
                label: topBar.actTab ? (topBar.actTab.manualLanguage || topBar.actTab.language || "Text") : ""
                highlighted: topBar.editor.stylePickerOpen
                onTriggered: topBar.editor.stylePickerOpen = !topBar.editor.stylePickerOpen
            }

            // Clipboard Open
            TopIconBtn {
                glyph: "\uf0ea"
                tip: "Из буфера"
                onTriggered: {
                    topBar.editor.flushCanvasContent();
                    EditorService.openFromClipboard();
                }
            }

            // Style Picker
            TopIconBtn {
                glyph: "\uf1fc"
                tip: "Стиль"
                highlighted: topBar.editor.stylePickerOpen
                onTriggered: topBar.editor.stylePickerOpen = !topBar.editor.stylePickerOpen
            }

            // Cycle Size (compact / expanded / max)
            TopToolBtn {
                label: EditorService.sizeMode === "compact" ? "CMP" : (EditorService.sizeMode === "expanded" ? "EXP" : "MAX")
                onTriggered: EditorService.cycleSizeMode()
            }

            // Open in VS Code
            TopToolBtn {
                visible: topBar.actTab !== null && topBar.actTab.path !== ""
                label: "VS Code"
                onTriggered: if (topBar.actTab) EditorService.openInVsCode(topBar.actTab.path)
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
        radius: topBar.editor.rSmall
        color: (ibM.containsMouse || highlighted) ? topBar.editor.cAccentBg18 : topBar.editor.cTextHover05
        border.width: 1
        border.color: (ibM.containsMouse || highlighted) ? topBar.editor.cAccentBorder65 : topBar.editor.cBorder

        Text {
            anchors.fill: parent
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            text: ib.glyph
            textFormat: Text.PlainText
            color: (ibM.containsMouse || ib.highlighted) ? topBar.editor.cAccent : topBar.editor.cText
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
        width: Math.round(tbTxt.implicitWidth + 14)
        radius: topBar.editor.rSmall
        color: (tbM.containsMouse || highlighted) ? topBar.editor.cAccentBg18 : topBar.editor.cTextHover05
        border.width: 1
        border.color: (tbM.containsMouse || highlighted) ? topBar.editor.cAccentBorder65 : topBar.editor.cBorder

        Text {
            id: tbTxt
            anchors.fill: parent
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            text: tb.label
            textFormat: Text.PlainText
            color: (tbM.containsMouse || tb.highlighted) ? topBar.editor.cAccent : topBar.editor.cText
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
