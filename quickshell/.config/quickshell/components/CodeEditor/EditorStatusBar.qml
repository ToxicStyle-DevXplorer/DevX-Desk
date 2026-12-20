// =========================================================================
// [UI] EDITOR STATUS BAR — Short Path, Ln:Col, Size, Status & Quick Toggles
// =========================================================================
import QtQuick
import QtQuick.Layouts
import "../../theme"
import "../../services"

Rectangle {
    id: statusBar

    required property var editor
    property int cursorLine: 1
    property int cursorCol: 1

    Layout.fillWidth: true
    Layout.preferredHeight: 28
    color: editor.cBarBg

    Rectangle {
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: 1
        color: editor.cBorder
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 12
        anchors.rightMargin: 12
        spacing: 12

        // Shortened Path (~/)
        Text {
            Layout.fillWidth: true
            text: EditorService.activeTab
                  ? (EditorService.activeTab.path ? EditorService.shortenPath(EditorService.activeTab.path) : (EditorService.activeTab.name + " (scratch)"))
                  : "DevX Micro-Editor"
            color: editor.cTextDim
            font.family: Theme.uiFontMono
            font.pixelSize: 10
            elide: Text.ElideMiddle
        }

        // Transient status / Saved / Modified / RO badge
        Text {
            readonly property string stateText: {
                if (EditorService.statusMessage !== "") return EditorService.statusMessage;
                if (!EditorService.activeTab) return "";
                if (EditorService.activeTab.isReadOnly) return "RO";
                if (EditorService.activeTab.isDirty) return "Modified";
                return "Saved";
            }
            visible: stateText !== ""
            text: stateText
            color: {
                if (EditorService.statusIsError) return Theme.uiDanger;
                if (EditorService.statusMessage !== "") return Theme.uiSuccess;
                if (EditorService.activeTab && EditorService.activeTab.isReadOnly) return Theme.uiWarning;
                if (EditorService.activeTab && EditorService.activeTab.isDirty) return editor.cAccent;
                return editor.cTextDim;
            }
            font.family: Theme.uiFontMono
            font.pixelSize: 10
            font.bold: true
        }

        // Ln:Col (click opens Ctrl+G jump)
        Text {
            visible: EditorService.activeTab !== null && EditorService.activeTab.blockedReason === ""
            text: "Ln " + statusBar.cursorLine + ", Col " + statusBar.cursorCol
            color: lnM.containsMouse ? editor.cAccent : editor.cTextDim
            font.family: Theme.uiFontMono
            font.pixelSize: 10
            MouseArea {
                id: lnM
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: editor.openGotoBar()
            }
        }

        // File size
        Text {
            visible: EditorService.activeTab !== null
            text: EditorService.activeTab ? EditorService.formatBytes(EditorService.activeTab.fileSize) : ""
            color: editor.cTextDim
            font.family: Theme.uiFontMono
            font.pixelSize: 10
        }

        // Tab width toggle (2 / 4 spaces)
        Text {
            text: "Spaces: " + EditorService.tabWidth
            color: tabWM.containsMouse ? editor.cAccent : editor.cTextDim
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
            color: EditorService.wordWrap ? editor.cAccent : (wrapM.containsMouse ? editor.cText : editor.cTextDim)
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
            visible: EditorService.activeTab !== null
            text: EditorService.activeTab ? (EditorService.activeTab.manualLanguage || EditorService.activeTab.language || "Normal") : ""
            color: langM.containsMouse ? editor.cAccent : editor.cText
            font.family: Theme.uiFontMono
            font.pixelSize: 10
            font.bold: true
            MouseArea {
                id: langM
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: editor.stylePickerOpen = !editor.stylePickerOpen
            }
        }
    }
}
