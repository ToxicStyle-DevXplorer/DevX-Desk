pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts

Rectangle {
    id: root
    required property var host
    property var searchInput: null
    property alias listRef: ledgerList

    color: "#1b140f"
    border.width: 2
    border.color: "#0d0805"

    Rectangle {
        anchors.fill: parent
        anchors.margins: 2
        color: "transparent"
        border.width: 1
        border.color: "#6e4f23"
        z: 10
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 4
        spacing: 0

        // Table Header
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 28
            color: "#2b1d14"
            border.width: 1
            border.color: "#6e4f23"

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                spacing: 8

                Text {
                    Layout.preferredWidth: 44
                    text: "SLOT"
                    textFormat: Text.PlainText
                    renderType: Text.QtRendering
                    font.family: "Silkscreen"
                    font.pixelSize: 9
                    color: "#f0b64d"
                }
                Text {
                    Layout.preferredWidth: 68
                    text: "TYPE"
                    textFormat: Text.PlainText
                    renderType: Text.QtRendering
                    font.family: "Silkscreen"
                    font.pixelSize: 9
                    color: "#f0b64d"
                }
                Text {
                    Layout.fillWidth: true
                    text: "CONTENT PREVIEW"
                    textFormat: Text.PlainText
                    renderType: Text.QtRendering
                    font.family: "Silkscreen"
                    font.pixelSize: 9
                    color: "#f0b64d"
                }
                Text {
                    Layout.preferredWidth: 72
                    horizontalAlignment: Text.AlignRight
                    text: "TIME"
                    textFormat: Text.PlainText
                    renderType: Text.QtRendering
                    font.family: "Silkscreen"
                    font.pixelSize: 9
                    color: "#f0b64d"
                }
            }
        }

        ListView {
            id: ledgerList
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            reuseItems: true
            pixelAligned: true
            boundsBehavior: Flickable.StopAtBounds
            model: root.host ? root.host.filteredItems : []

            delegate: Rectangle {
                id: rowItem
                required property var modelData
                required property int index
                readonly property bool isSel: root.host && index === root.host.selectedIndex
                readonly property bool isImg: modelData.type === "image"
                readonly property color tagCol: modelData.pinned ? "#649c4f"
                                              : (isImg ? "#57a0d3"
                                              : (modelData._isUrl || modelData.type === "ocr" ? "#b34532" : "#e5a03b"))

                width: ledgerList.width
                height: 44
                color: isSel ? "#3b2a19" : (index % 2 === 0 ? "#18110c" : "#1f1610")
                border.width: isSel ? 2 : 1
                border.color: isSel ? "#f0b64d" : "#2f2218"

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    spacing: 8

                    Text {
                        Layout.preferredWidth: 44
                        text: "#" + (rowItem.index + 1)
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 10
                        font.bold: rowItem.isSel
                        color: rowItem.isSel ? "#f0b64d" : "#a89275"
                    }

                    Rectangle {
                        Layout.preferredWidth: 68
                        Layout.preferredHeight: 20
                        color: "#120d09"
                        border.width: 1
                        border.color: rowItem.tagCol
                        Text {
                            anchors.centerIn: parent
                            text: rowItem.modelData.pinned ? "◆ PIN" : (rowItem.isImg ? "IMG" : (rowItem.modelData._isUrl ? "URL" : (rowItem.modelData._subUpper || "TXT")))
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 9
                            font.bold: true
                            color: rowItem.tagCol
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        text: rowItem.isImg
                              ? ((rowItem.modelData.width > 0 ? (rowItem.modelData.width + "×" + rowItem.modelData.height) : "PNG") + " Bitmap Capture")
                              : (rowItem.modelData._preview || "")
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 11
                        color: rowItem.isSel ? "#f3e8d0" : "#cbb894"
                    }

                    Text {
                        Layout.preferredWidth: 72
                        horizontalAlignment: Text.AlignRight
                        text: String(rowItem.modelData.timestamp || "")
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 10
                        color: "#856f59"
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (!root.host) return;
                        root.host.selectedIndex = rowItem.index;
                    }
                    onDoubleClicked: {
                        if (!root.host) return;
                        root.host.selectedIndex = rowItem.index;
                        root.host.activateCurrentItem(false);
                    }
                }
            }
        }
    }
}
