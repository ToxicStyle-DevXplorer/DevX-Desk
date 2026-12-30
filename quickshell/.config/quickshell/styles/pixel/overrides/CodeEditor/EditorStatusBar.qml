pragma ComponentBehavior: Bound
// =========================================================================
// [UI] EDITOR STATUS BAR — Forged Dark Oak & Brass Telemetry Bar
// Displays ONLINE · READY, git branch, lines/size, TODO/error badge,
// live CPU/forge HEAT (°C), encoding, language, tab width, wrap & Ln/Col.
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
    property int totalLines: 1

    readonly property var actTab: EditorService.activeTab
    readonly property bool hasEditableTab: actTab !== null && actTab.blockedReason === ""
    readonly property string forgeFont: editor.forgeFont
    readonly property string sizeLabel: actTab ? EditorService.formatBytes(actTab.fileSize) : "0 B"
    readonly property int todoCount: Array.isArray(editor.todoItems) ? editor.todoItems.length : 0

    readonly property string statusText: {
        if (EditorService.statusMessage !== "") return EditorService.statusMessage.toUpperCase();
        if (!actTab) return "ONLINE · READY";
        if (actTab.isReadOnly) return "READ-ONLY";
        if (actTab.isDirty) return "MODIFIED";
        return "ONLINE · READY";
    }
    readonly property color statusColor: {
        if (EditorService.statusIsError) return "#E85D5D";
        if (EditorService.statusMessage !== "") return "#F5C754";
        if (actTab && actTab.isReadOnly) return "#F0A840";
        if (actTab && actTab.isDirty) return "#F5C754";
        return "#86D96B";
    }

    Layout.fillWidth: true
    Layout.preferredHeight: 32
    color: "#2B190E"
    clip: true

    // Shield status bar from scrolled TextEdit hover/IBeam bleed-through
    MouseArea {
        anchors.fill: parent
        z: -1
        hoverEnabled: true
        cursorShape: Qt.ArrowCursor
        acceptedButtons: Qt.NoButton
    }

    // Top brass rail
    Rectangle {
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: 2
        color: "#9B6E36"
    }
    Rectangle {
        anchors.top: parent.top
        anchors.topMargin: 2
        anchors.left: parent.left
        anchors.right: parent.right
        height: 1
        color: "#1E120A"
    }

    // Bottom dark oak bevel
    Rectangle {
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        height: 2
        color: "#1E120A"
    }

    RowLayout {
        anchors.fill: parent
        anchors.topMargin: 3
        anchors.bottomMargin: 2
        anchors.leftMargin: 12
        anchors.rightMargin: 12
        spacing: 10

        // LEFT: ONLINE · READY status
        Row {
            spacing: 6
            Layout.alignment: Qt.AlignVCenter
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "⚒"
                textFormat: Text.PlainText
                renderType: Text.QtRendering
                color: statusBar.statusColor
                font.family: Theme.uiFontMono
                font.pixelSize: 11
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: statusBar.statusText
                textFormat: Text.PlainText
                renderType: Text.QtRendering
                color: statusBar.statusColor
                font.family: statusBar.forgeFont
                font.pixelSize: 10
                font.bold: true
            }
        }

        StatusSep { visible: statusBar.editor.gitBranch !== "" }

        // Git branch
        Text {
            visible: statusBar.editor.gitBranch !== ""
            text: "\uf126 " + statusBar.editor.gitBranch
            textFormat: Text.PlainText
            renderType: Text.QtRendering
            color: "#D6B892"
            font.family: statusBar.forgeFont
            font.pixelSize: 10
        }

        StatusSep { visible: statusBar.actTab !== null }

        // Lines & file size
        Text {
            visible: statusBar.actTab !== null
            text: "LINES: " + statusBar.totalLines + " · " + statusBar.sizeLabel
            textFormat: Text.PlainText
            renderType: Text.QtRendering
            color: "#C9AD88"
            font.family: statusBar.forgeFont
            font.pixelSize: 10
        }

        StatusSep {}

        // Shield / Warning badge (TODO count or 0 ERRORS)
        Text {
            text: statusBar.todoCount > 0
                  ? ("▲ " + statusBar.todoCount + " TODO")
                  : "🛡 0 ERRORS"
            textFormat: Text.PlainText
            renderType: Text.QtRendering
            color: statusBar.todoCount > 0 ? "#F5C754" : "#B8A99A"
            font.family: statusBar.forgeFont
            font.pixelSize: 10
            font.bold: statusBar.todoCount > 0
        }

        StatusSep {}

        // Forge HEAT (real CPU thermal reading, fallback 1420°C)
        Text {
            text: "HEAT: " + statusBar.editor.forgeHeatText
            textFormat: Text.PlainText
            renderType: Text.QtRendering
            color: "#F0A840"
            font.family: statusBar.forgeFont
            font.pixelSize: 10
            font.bold: true
        }

        // Spacer
        Item { Layout.fillWidth: true }

        // RIGHT: Archive badge if active
        Text {
            visible: statusBar.actTab !== null && Boolean(statusBar.actTab.archiveContext)
            text: "\uf1c6 ARCHIVE"
            textFormat: Text.PlainText
            renderType: Text.QtRendering
            color: "#F5C754"
            font.family: statusBar.forgeFont
            font.pixelSize: 10
            font.bold: true
        }

        // UTF-8
        Text {
            text: "UTF-8"
            textFormat: Text.PlainText
            renderType: Text.QtRendering
            color: "#C9AD88"
            font.family: statusBar.forgeFont
            font.pixelSize: 10
        }

        Text { text: "·"; textFormat: Text.PlainText; renderType: Text.QtRendering; color: "#7D5B34"; font.pixelSize: 10 }

        // Language selector shortcut
        Text {
            visible: statusBar.actTab !== null
            text: statusBar.actTab ? (statusBar.actTab.manualLanguage || statusBar.actTab.language || "Normal") : ""
            textFormat: Text.PlainText
            renderType: Text.QtRendering
            color: langM.containsMouse ? "#FFE08A" : "#E5D3B3"
            font.family: statusBar.forgeFont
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

        Text { visible: statusBar.actTab !== null; text: "·"; textFormat: Text.PlainText; renderType: Text.QtRendering; color: "#7D5B34"; font.pixelSize: 10 }

        // Tab width toggle (2 / 4)
        Text {
            text: "Spaces:" + EditorService.tabWidth
            textFormat: Text.PlainText
            renderType: Text.QtRendering
            color: tabWM.containsMouse ? "#FFE08A" : "#C9AD88"
            font.family: statusBar.forgeFont
            font.pixelSize: 10
            MouseArea {
                id: tabWM
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: EditorService.tabWidth = (EditorService.tabWidth === 4 ? 2 : 4)
            }
        }

        Text { text: "·"; textFormat: Text.PlainText; renderType: Text.QtRendering; color: "#7D5B34"; font.pixelSize: 10 }

        // Wrap toggle
        Text {
            text: EditorService.wordWrap ? "Wrap:ON" : "Wrap:OFF"
            textFormat: Text.PlainText
            renderType: Text.QtRendering
            color: EditorService.wordWrap ? "#F5C754" : (wrapM.containsMouse ? "#FFE08A" : "#C9AD88")
            font.family: statusBar.forgeFont
            font.pixelSize: 10
            MouseArea {
                id: wrapM
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: EditorService.wordWrap = !EditorService.wordWrap
            }
        }

        Text { visible: statusBar.hasEditableTab; text: "·"; textFormat: Text.PlainText; renderType: Text.QtRendering; color: "#7D5B34"; font.pixelSize: 10 }

        // Line & Col (click opens Ctrl+G jump)
        Text {
            visible: statusBar.hasEditableTab
            text: "Line " + statusBar.cursorLine + ", Col " + statusBar.cursorCol
            textFormat: Text.PlainText
            renderType: Text.QtRendering
            color: lnM.containsMouse ? "#FFE08A" : "#F5C754"
            font.family: statusBar.forgeFont
            font.pixelSize: 10
            font.bold: true
            MouseArea {
                id: lnM
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: statusBar.editor.openGotoBar()
            }
        }
    }

    component StatusSep: Rectangle {
        Layout.preferredWidth: 2
        Layout.preferredHeight: 16
        Layout.alignment: Qt.AlignVCenter
        color: "#1E120A"
        Rectangle {
            x: 1
            width: 1
            height: parent.height
            color: "#6E4920"
        }
    }
}
