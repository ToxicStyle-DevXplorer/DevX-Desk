pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts

Rectangle {
    id: root
    required property var host
    property var searchInput: null
    property alias listRef: timelineList

    color: "#140e0a"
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
        anchors.margins: 10
        spacing: 8

        // Timeline header ruler
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 26
            color: "#221710"
            border.width: 1
            border.color: "#6e4f23"

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                Text {
                    text: "TIMELINE TRACK · " + (root.host ? root.host.filteredItems.length : 0) + " CLIPS"
                    textFormat: Text.PlainText
                    renderType: Text.QtRendering
                    font.family: "Silkscreen"
                    font.pixelSize: 10
                    color: "#f0b64d"
                }
                Item { Layout.fillWidth: true }
                Text {
                    text: root.host ? root.host.liveTimecode : "TC 00:00:00:00"
                    textFormat: Text.PlainText
                    renderType: Text.QtRendering
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 10
                    color: "#9be084"
                }
            }
        }

        // Horizontal clip deck
        ListView {
            id: timelineList
            Layout.fillWidth: true
            Layout.fillHeight: true
            orientation: ListView.Horizontal
            spacing: 10
            clip: true
            reuseItems: true
            pixelAligned: true
            boundsBehavior: Flickable.StopAtBounds
            model: root.host ? root.host.filteredItems : []

            delegate: Rectangle {
                id: card
                required property var modelData
                required property int index
                readonly property bool isSel: root.host && index === root.host.selectedIndex
                readonly property bool isImg: modelData.type === "image"
                readonly property color accentCol: modelData.pinned ? "#649c4f"
                                                 : (isImg ? "#57a0d3"
                                                 : (modelData._isUrl || modelData.type === "ocr" ? "#b34532" : "#e5a03b"))

                width: 186
                height: Math.max(0, timelineList.height - 6)
                color: isSel ? "#2e2014" : "#1d1510"
                border.width: isSel ? 3 : 2
                border.color: isSel ? "#f0b64d" : "#6e4f23"

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 8
                    spacing: 6

                    // Top color bar + slot
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 20
                        color: "#120c08"
                        border.width: 1
                        border.color: card.accentCol

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 6
                            anchors.rightMargin: 6
                            Text {
                                text: card.modelData.pinned ? "◆ PIN" : (card.isImg ? "IMG" : (card.modelData.type === "ocr" ? "OCR" : (card.modelData._isUrl ? "URL" : "TXT")))
                                textFormat: Text.PlainText
                                renderType: Text.QtRendering
                                font.family: "Silkscreen"
                                font.pixelSize: 9
                                color: card.accentCol
                            }
                            Item { Layout.fillWidth: true }
                            Text {
                                text: "#" + (card.index + 1)
                                textFormat: Text.PlainText
                                renderType: Text.QtRendering
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 9
                                color: "#a89275"
                            }
                        }
                    }

                    // Preview
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        color: "#120e0a"
                        border.width: 1
                        border.color: "#38271b"
                        clip: true

                        Loader {
                            anchors.fill: parent
                            anchors.margins: 4
                            active: card.isImg && Boolean(card.modelData.imagePath)
                            sourceComponent: Component {
                                Image {
                                    source: "file://" + String(card.modelData.imagePath).replace(/%/g, "%25").replace(/#/g, "%23").replace(/\?/g, "%3F")
                                    sourceSize: Qt.size(200, 140)
                                    fillMode: Image.PreserveAspectCrop
                                    asynchronous: true
                                    cache: true
                                    mipmap: false
                                }
                            }
                        }

                        Text {
                            anchors.fill: parent
                            anchors.margins: 8
                            visible: !card.isImg
                            text: card.modelData._preview || ""
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 10
                            color: card.isSel ? "#f3e8d0" : "#cbb894"
                            wrapMode: Text.WordWrap
                            elide: Text.ElideRight
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        text: String(card.modelData.timestamp || "")
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 9
                        color: "#9e8fb0"
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (!root.host) return;
                        root.host.selectedIndex = card.index;
                    }
                    onDoubleClicked: {
                        if (!root.host) return;
                        root.host.selectedIndex = card.index;
                        root.host.activateCurrentItem(false);
                    }
                }
            }
        }
    }
}
