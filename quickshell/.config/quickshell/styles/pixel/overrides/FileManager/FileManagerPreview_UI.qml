pragma ComponentBehavior: Bound
// =========================================================================
// [UI] FILE MANAGER PREVIEW — Runeforge Guild "Inspect Item" Ledger Card
// Matches the right parchment panel: carved walnut header, framed mat,
// dark sepia metadata grid, and 4 stacked parchment-bevel action buttons.
// =========================================================================
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls

Rectangle {
    id: previewRoot
    required property var host

    readonly property var curItem: host.selectedItem
    readonly property bool isEditable: curItem !== null && host.canOpenInCodeEditor(curItem)
    readonly property string previewMode: {
        if (!curItem) return "none";
        if (curItem.category === "image") return "image";
        if (host.previewText && host.previewText !== "" && (curItem.category === "code" || curItem.category === "text")) return "text";
        return "icon";
    }

    readonly property string itemTypeLabel: {
        if (!curItem) return "—";
        const cat = curItem.category || "file";
        if (curItem.isDir) return "Guild Folder";
        if (cat === "code") return "Code Scroll (" + (curItem.ext || "src") + ")";
        if (cat === "text") return "Guild Document";
        if (cat === "image") return "Cartography Image";
        if (cat === "pdf") return "Bounty / PDF Ledger";
        if (cat === "archive") return "Loot Archive";
        if (cat === "video") return "Scrying Crystal (Video)";
        if (cat === "audio") return "Bardic Recording";
        return "Guild Artifact";
    }

    readonly property string itemRarity: {
        if (!curItem) return "—";
        const cat = curItem.category || "file";
        if (cat === "code" || cat === "pdf") return "Rank S";
        if (curItem.isDir || cat === "image" || cat === "archive") return "Rank A";
        if (cat === "text") return "Rank B";
        return "Common";
    }

    readonly property string itemStatus: {
        if (!curItem) return "Idle";
        if (curItem.isDir) return "Active Directory";
        if (isEditable) return "Editable · Runeforge IDE";
        return "Ready to Inspect";
    }

    anchors.fill: parent
    color: "#3B2314"
    border.width: 2
    border.color: "#7D582E"
    clip: true

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 2
        spacing: 0

        // 1. Carved Walnut Header Bar ("Inspect Item")
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 30
            color: "#4A2F1D"

            Rectangle {
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                height: 2
                color: "#9E723C"
            }

            // Decorative side rivets
            Rectangle { anchors.left: parent.left; anchors.leftMargin: 8; anchors.verticalCenter: parent.verticalCenter; width: 4; height: 4; color: "#C99955" }
            Rectangle { anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter; width: 4; height: 4; color: "#C99955" }

            Text {
                anchors.centerIn: parent
                text: "Inspect Item"
                textFormat: Text.PlainText
                renderType: Text.QtRendering
                color: "#F5E9CE"
                font.family: previewRoot.host.fontUi
                font.pixelSize: 13
                font.bold: true
            }
        }

        // 2. Aged Parchment Ledger Body
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            border.width: 1
            border.color: "#241309"
            gradient: Gradient {
                GradientStop { position: 0.0; color: "#F4E9CE" }
                GradientStop { position: 0.5; color: "#EFE0BE" }
                GradientStop { position: 1.0; color: "#E3CDA1" }
            }

            // Inner decorative hairline border
            Rectangle {
                anchors.fill: parent
                anchors.margins: 5
                color: "transparent"
                border.width: 1
                border.color: "#C4A775"
            }

            // Empty hint if no item selected
            Text {
                visible: previewRoot.curItem === null
                anchors.centerIn: parent
                width: parent.width - 32
                horizontalAlignment: Text.AlignHCenter
                text: "Select a scroll or folder to inspect"
                textFormat: Text.PlainText
                renderType: Text.QtRendering
                color: "#6E5032"
                font.family: previewRoot.host.fontUi
                font.pixelSize: 12
                wrapMode: Text.WordWrap
            }

            ColumnLayout {
                visible: previewRoot.curItem !== null
                anchors.fill: parent
                anchors.margins: 12
                spacing: 10

                // Framed Preview Mat
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 168
                    color: "#DFC89A"
                    border.width: 2
                    border.color: "#8C6130"
                    clip: true

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 2
                        color: "transparent"
                        border.width: 1
                        border.color: "#F7ECD5"
                        opacity: 0.65
                    }

                    Loader {
                        anchors.fill: parent
                        anchors.margins: 8
                        active: previewRoot.curItem !== null
                        sourceComponent: {
                            const m = previewRoot.previewMode;
                            if (m === "image") return imageComp;
                            if (m === "text") return textComp;
                            return iconComp;
                        }
                    }
                }

                // 2-Column Sepia Metadata Grid
                GridLayout {
                    Layout.fillWidth: true
                    columns: 2
                    columnSpacing: 8
                    rowSpacing: 4

                    MetaKey { text: "File:" }
                    MetaVal { text: previewRoot.curItem ? previewRoot.curItem.name : "—"; bold: true }

                    MetaKey { text: "Type:" }
                    MetaVal { text: previewRoot.itemTypeLabel }

                    MetaKey { text: "Size:" }
                    MetaVal { text: previewRoot.curItem ? (previewRoot.curItem.isDir ? "Directory" : (previewRoot.curItem.sizeText || "0 B")) : "—" }

                    MetaKey { text: "Rarity:" }
                    MetaVal { text: previewRoot.itemRarity }

                    MetaKey { text: "Modified:" }
                    MetaVal { text: previewRoot.curItem ? previewRoot.host.formatMtime(previewRoot.curItem.mtime) : "—" }

                    MetaKey { text: "Status:" }
                    MetaVal { text: previewRoot.itemStatus }
                }

                Item { Layout.fillHeight: true }

                // 4 Stacked Parchment-Bevel Action Buttons (exact screenshot layout!)
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    GuildInspectBtn {
                        label: previewRoot.curItem && previewRoot.curItem.isDir
                               ? "Open Folder"
                               : (previewRoot.isEditable ? "Edit in Runeforge IDE" : "Open Scroll")
                        iconGlyph: previewRoot.isEditable ? "\uf121" : "\uf15c"
                        accentHighlight: previewRoot.isEditable
                        onTriggered: previewRoot.host.activateItem(previewRoot.curItem)
                    }

                    GuildInspectBtn {
                        label: "Duplicate / Copy"
                        iconGlyph: "\uf0c5"
                        onTriggered: previewRoot.host.copyOrCutTargets("copy")
                    }

                    GuildInspectBtn {
                        label: "Rename (F2)"
                        iconGlyph: "\uf044"
                        onTriggered: previewRoot.host.startAction("rename")
                    }

                    GuildInspectBtn {
                        label: "Incinerate (Delete)"
                        iconGlyph: "\uf06d"
                        iconColor: "#C84336"
                        dangerHover: true
                        onTriggered: previewRoot.host.startAction("trash")
                    }
                }
            }
        }
    }

    Component {
        id: imageComp
        Image {
            source: previewRoot.curItem
                    ? ("file://" + encodeURI(previewRoot.curItem.path).replace(/#/g, "%23").replace(/\?/g, "%3F"))
                    : ""
            fillMode: Image.PreserveAspectFit
            asynchronous: true
            cache: true
            smooth: true
            mipmap: true
            sourceSize: Qt.size(480, 480)
        }
    }

    Component {
        id: textComp
        ScrollView {
            clip: true
            TextArea {
                readOnly: true
                selectByMouse: true
                textFormat: TextEdit.PlainText
                wrapMode: TextEdit.Wrap
                color: "#2B190C"
                font.family: previewRoot.host.fontMono
                font.pixelSize: 10
                background: null
                text: previewRoot.host.previewText || ""
            }
        }
    }

    Component {
        id: iconComp
        Image {
            source: previewRoot.host.guildIconFor(previewRoot.curItem)
            fillMode: Image.PreserveAspectFit
            asynchronous: true
            cache: true
            smooth: true
            mipmap: true
            sourceSize: Qt.size(192, 192)
        }
    }

    component MetaKey: Text {
        textFormat: Text.PlainText
        renderType: Text.QtRendering
        color: "#26160B"
        font.family: previewRoot.host.fontUi
        font.pixelSize: 11
        font.bold: true
        Layout.alignment: Qt.AlignTop
    }

    component MetaVal: Text {
        property bool bold: false
        Layout.fillWidth: true
        textFormat: Text.PlainText
        renderType: Text.QtRendering
        color: bold ? "#26160B" : "#4E341C"
        font.family: previewRoot.host.fontUi
        font.pixelSize: 11
        font.bold: bold
        elide: Text.ElideRight
    }

    component GuildInspectBtn: Rectangle {
        id: ib
        property string label: ""
        property string iconGlyph: ""
        property color iconColor: "#5E4229"
        property bool accentHighlight: false
        property bool dangerHover: false
        signal triggered()

        Layout.fillWidth: true
        Layout.preferredHeight: 30
        color: ibMa.containsMouse
               ? (ib.dangerHover ? "#F0CFC5" : (ib.accentHighlight ? "#E5C689" : "#F8EED8"))
               : (ib.accentHighlight ? "#DEC18A" : "#EFE0BE")
        border.width: 2
        border.color: ibMa.containsMouse && ib.dangerHover
                      ? "#9B2C24"
                      : (ib.accentHighlight ? "#8C6130" : "#6E4920")

        Rectangle {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: 1
            height: 1
            color: "#FFF8E6"
            opacity: 0.72
        }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            spacing: 7

            Text {
                text: ib.iconGlyph
                textFormat: Text.PlainText
                renderType: Text.QtRendering
                color: ibMa.containsMouse && ib.dangerHover ? "#9B2C24" : ib.iconColor
                font.family: previewRoot.host.fontMono
                font.pixelSize: 11
            }

            Text {
                Layout.fillWidth: true
                text: ib.label
                textFormat: Text.PlainText
                renderType: Text.QtRendering
                color: "#26160B"
                font.family: previewRoot.host.fontUi
                font.pixelSize: 11
                font.bold: true
                elide: Text.ElideRight
            }
        }

        MouseArea {
            id: ibMa
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: ib.triggered()
        }
    }
}
