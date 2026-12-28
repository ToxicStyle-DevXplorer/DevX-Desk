pragma ComponentBehavior: Bound
// =========================================================================
// [UI] EDITOR STATUS BAR — Short Path, Ln:Col, Size, Status & Quick Toggles
// =========================================================================
import QtQuick
import QtQuick.Layouts
import "../../../../theme"
import "../../../../services"

Rectangle {
    id: statusBar

    required property var editor
    property int cursorLine: 1
    property int cursorCol: 1

    readonly property var actTab: EditorService.activeTab
    readonly property bool hasEditableTab: actTab !== null && actTab.blockedReason === ""
    readonly property string shortPath: actTab
                                        ? (actTab.path ? EditorService.shortenPath(actTab.path) : (actTab.name + " (scratch)"))
                                        : "DevX Micro-Editor"
    readonly property string sizeLabel: actTab ? EditorService.formatBytes(actTab.fileSize) : ""
    readonly property string stateText: {
        if (EditorService.statusMessage !== "") return EditorService.statusMessage;
        if (!actTab) return "";
        if (actTab.isReadOnly) return "RO";
        if (actTab.isDirty) return "Modified";
        return "Saved";
    }
    readonly property color stateColor: {
        if (EditorService.statusIsError) return editor.sty.danger;
        if (EditorService.statusMessage !== "") return editor.sty.success;
        if (actTab && actTab.isReadOnly) return editor.sty.warning;
        if (actTab && actTab.isDirty) return editor.cAccent;
        return editor.cTextDim;
    }

    Layout.fillWidth: true
    Layout.preferredHeight: 28
    color: editor.cBarBg
    clip: true

    // Shield status bar from scrolled TextEdit hover/IBeam bleed-through
    MouseArea {
        anchors.fill: parent
        z: -1
        hoverEnabled: true
        cursorShape: Qt.ArrowCursor
    }

    Rectangle {
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: 1
        color: statusBar.editor.cBorder
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 12
        anchors.rightMargin: 12
        spacing: 12

        // Shortened Path (~/)
        Text {
            Layout.fillWidth: true
            text: statusBar.shortPath
            textFormat: Text.PlainText
            color: statusBar.editor.cTextDim
            font.family: Theme.uiFontMono
            font.pixelSize: 10
            elide: Text.ElideMiddle
        }

        // Transient status / Saved / Modified / RO badge
        Text {
            visible: statusBar.stateText !== ""
            text: statusBar.stateText
            textFormat: Text.PlainText
            color: statusBar.stateColor
            font.family: Theme.uiFontMono
            font.pixelSize: 10
            font.bold: true
        }

        // Ln:Col (click opens Ctrl+G jump)
        Text {
            visible: statusBar.hasEditableTab
            text: "Ln " + statusBar.cursorLine + ", Col " + statusBar.cursorCol
            textFormat: Text.PlainText
            color: lnM.containsMouse ? statusBar.editor.cAccent : statusBar.editor.cTextDim
            font.family: Theme.uiFontMono
            font.pixelSize: 10
            MouseArea {
                id: lnM
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: statusBar.editor.openGotoBar()
            }
        }

        // File size
        Text {
            visible: statusBar.actTab !== null
            text: statusBar.sizeLabel
            textFormat: Text.PlainText
            color: statusBar.editor.cTextDim
            font.family: Theme.uiFontMono
            font.pixelSize: 10
        }

        // Tab width toggle (2 / 4 spaces)
        Text {
            text: "Spaces: " + EditorService.tabWidth
            textFormat: Text.PlainText
            color: tabWM.containsMouse ? statusBar.editor.cAccent : statusBar.editor.cTextDim
            font.family: Theme.uiFontMono
            font.pixelSize: 10
            MouseArea {
                id: tabWM
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: EditorService.tabWidth = (EditorService.tabWidth === 4 ? 2 : 4)
            }
        }

        // Wrap toggle
        Text {
            text: EditorService.wordWrap ? "Wrap: ON" : "Wrap: OFF"
            textFormat: Text.PlainText
            color: EditorService.wordWrap ? statusBar.editor.cAccent : (wrapM.containsMouse ? statusBar.editor.cText : statusBar.editor.cTextDim)
            font.family: Theme.uiFontMono
            font.pixelSize: 10
            MouseArea {
                id: wrapM
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: EditorService.wordWrap = !EditorService.wordWrap
            }
        }

        // Language selector shortcut
        Text {
            visible: statusBar.actTab !== null
            text: statusBar.actTab ? (statusBar.actTab.manualLanguage || statusBar.actTab.language || "Normal") : ""
            textFormat: Text.PlainText
            color: langM.containsMouse ? statusBar.editor.cAccent : statusBar.editor.cText
            font.family: Theme.uiFontMono
            font.pixelSize: 10
            font.bold: true
            MouseArea {
                id: langM
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: statusBar.editor.stylePickerOpen = !statusBar.editor.stylePickerOpen
            }
        }
    }
}
