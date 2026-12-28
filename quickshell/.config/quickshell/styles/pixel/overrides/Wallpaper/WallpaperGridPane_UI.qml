pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../../../../theme"

GridView {
    id: grid
    property alias grid: grid
    required property var wall
    Layout.fillWidth: true
    Layout.fillHeight: true
    clip: true
    reuseItems: true
    pixelAligned: true
    boundsBehavior: Flickable.StopAtBounds
    interactive: contentHeight > height
    cacheBuffer: 480
    cellWidth: Math.floor(width / 2)
    cellHeight: Math.max(165, Math.round(cellWidth * 0.60))
    model: wall.wallpapers
    currentIndex: wall.currentIndex

    delegate: Item {
        id: cardItem
        required property var modelData
        required property int index

        width: grid.cellWidth
        height: grid.cellHeight

        readonly property bool isSelected: index === grid.wall.currentIndex
        readonly property bool isHovered: index === grid.wall.hoveredIndex
        readonly property string fileName: modelData ? (modelData._fileName || "") : ""
        readonly property var resInfo: modelData ? grid.wall.resolutionMeta(modelData.w, modelData.h) : ({ tag: "", color: grid.wall.cSubtext })
        readonly property string boundWs: modelData ? grid.wall.workspaceForPath(modelData.path) : ""
        readonly property bool isFav: Boolean(modelData && modelData.path && grid.wall.favoritePaths[modelData.path])
        readonly property bool isBroken: Boolean(modelData && modelData.broken) || thumbImg.status === Image.Error
        readonly property var itemPalette: (modelData && modelData.palette) ? modelData.palette : []
        readonly property string thumbUrl: (modelData && !modelData.broken)
                                           ? (modelData._fileUrl || ((modelData.thumbPath || modelData.path) ? ("file://" + (modelData.thumbPath || modelData.path)) : ""))
                                           : ""

        Item {
            anchors.fill: parent
            anchors.margins: 5

            Rectangle {
                anchors.fill: parent
                radius: grid.wall.rad14
                color: grid.wall.cCard85
            }

            Item {
                id: cardSource
                anchors.fill: parent
                anchors.margins: 1.5
                clip: true

                Image {
                    id: thumbImg
                    anchors.fill: parent
                    source: cardItem.thumbUrl
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: true
                    sourceSize: Qt.size(400, 250)
                    visible: !cardItem.isBroken && status === Image.Ready
                    opacity: status === Image.Ready ? 1.0 : 0.0
                    Behavior on opacity {
                        enabled: !grid.wall.perfMode && !grid.wall.reduceMotion && grid.wall.durMul > 0
                        NumberAnimation { duration: grid.wall.dur(150) }
                    }
                }

                Loader {
                    anchors.fill: parent
                    active: grid.wall.visible && !grid.wall.peekMode && Boolean(cardItem.modelData && cardItem.modelData.isAnimated) && (cardItem.isHovered || cardItem.isSelected) && !cardItem.isBroken
                    sourceComponent: Component {
                        AnimatedImage {
                            source: cardItem.modelData ? ("file://" + cardItem.modelData.path) : ""
                            fillMode: Image.PreserveAspectCrop
                            playing: grid.wall.visible && !grid.wall.peekMode
                            cache: false
                        }
                    }
                }

                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    height: 24
                    color: "#D905070B"

                    Text {
                        anchors.centerIn: parent
                        width: parent.width - 14
                        horizontalAlignment: Text.AlignHCenter
                        text: (cardItem.isFav ? "★ " : "") + cardItem.fileName
                        textFormat: Text.PlainText
                        font.family: Theme.fontMono
                        font.pixelSize: grid.wall.fs9
                        font.bold: cardItem.isSelected
                        color: cardItem.isSelected ? grid.wall.cAccent : grid.wall.cText
                        elide: Text.ElideMiddle
                    }
                }
            }

            Rectangle {
                anchors.fill: parent
                anchors.margins: -4
                radius: grid.wall.rad18
                color: "transparent"
                border.width: 5.5
                border.color: grid.wall.cBgBase
                z: 9
            }

            Row {
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.margins: 8
                spacing: 4
                visible: !cardItem.isBroken
                z: 5

                Rectangle {
                    visible: cardItem.resInfo.tag !== ""
                    height: 16
                    width: resTagTxt.implicitWidth + 8
                    radius: grid.wall.rad5
                    color: "#CC070A0F"
                    border.width: 1
                    border.color: cardItem.resInfo.color

                    Text {
                        id: resTagTxt
                        anchors.centerIn: parent
                        text: cardItem.resInfo.tag
                        textFormat: Text.PlainText
                        font.family: Theme.fontMono
                        font.pixelSize: grid.wall.fs8
                        font.bold: true
                        color: cardItem.resInfo.color
                    }
                }

                Rectangle {
                    visible: Boolean(cardItem.modelData && (cardItem.modelData.isVideo || cardItem.modelData.isAnimated))
                    height: 16
                    width: mediaTagTxt.implicitWidth + 8
                    radius: grid.wall.rad5
                    color: "#CC070A0F"
                    border.width: 1
                    border.color: grid.wall.cAccent

                    Text {
                        id: mediaTagTxt
                        anchors.centerIn: parent
                        text: (cardItem.modelData && cardItem.modelData.isVideo) ? "VIDEO" : "GIF"
                        textFormat: Text.PlainText
                        font.family: Theme.fontMono
                        font.pixelSize: grid.wall.fs8
                        font.bold: true
                        color: grid.wall.cAccent
                    }
                }
            }

            // Бейдж воркспейса (клик снимает привязку)
            Rectangle {
                visible: cardItem.boundWs !== "" && !cardItem.isBroken
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 8
                height: 16
                width: wsPinTxt.implicitWidth + 8
                radius: grid.wall.rad5
                color: wsPinMa.containsMouse ? "#F43F5E" : grid.wall.cAccent
                z: 6

                Text {
                    id: wsPinTxt
                    anchors.centerIn: parent
                    text: wsPinMa.containsMouse ? "✕ WS 0" + cardItem.boundWs : "WS 0" + cardItem.boundWs
                    textFormat: Text.PlainText
                    font.family: Theme.fontMono
                    font.pixelSize: grid.wall.fs8
                    font.bold: true
                    color: grid.wall.onAccent
                }

                MouseArea {
                    id: wsPinMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: grid.wall.unbindWorkspace(cardItem.boundWs)
                }
            }

            // Кликабельная мини-палитра на карточке (статичная модель 5)
            Rectangle {
                visible: !cardItem.isBroken && cardItem.itemPalette.length > 0
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 30
                height: 22
                width: Math.min(5, cardItem.itemPalette.length) * 18 + 8
                radius: grid.wall.rad11
                color: "#D9070A0F"
                border.width: 1
                border.color: cardItem.isSelected ? grid.wall.cAccent : Qt.rgba(1, 1, 1, 0.16)
                z: 7

                Row {
                    anchors.centerIn: parent
                    spacing: 5

                    Repeater {
                        model: 5

                        delegate: Rectangle {
                            id: miniPalDot
                            required property int index
                            readonly property bool hasCol: index < cardItem.itemPalette.length
                            readonly property string hexStr: hasCol ? String(cardItem.itemPalette[index]) : "#000000"
                            readonly property bool isChosen: hasCol && grid.wall.selectedAccentHex === hexStr

                            visible: hasCol
                            width: 13
                            height: 13
                            radius: grid.wall.r(6.5)
                            color: hexStr
                            border.width: isChosen ? 2 : 1
                            border.color: isChosen ? "#FFFFFF" : grid.wall.cWhite35

                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: false
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    grid.wall.currentIndex = cardItem.index;
                                    grid.wall.applySystemPalette(miniPalDot.isChosen ? "" : miniPalDot.hexStr);
                                }
                            }
                        }
                    }
                }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                hoverEnabled: true
                visible: !cardItem.isBroken
                z: 4

                onEntered: grid.wall.hoveredIndex = cardItem.index
                onExited: if (grid.wall.hoveredIndex === cardItem.index) grid.wall.hoveredIndex = -1
                onClicked: {
                    grid.wall.currentIndex = cardItem.index;
                    grid.wall.keyScope.forceActiveFocus();
                }
                onDoubleClicked: (mouse) => {
                    const winPt = mapToItem(null, mouse.x, mouse.y);
                    const nx = Math.max(0.0, Math.min(1.0, winPt.x / Math.max(1, grid.wall.width))).toFixed(2);
                    const ny = Math.max(0.0, Math.min(1.0, winPt.y / Math.max(1, grid.wall.height))).toFixed(2);
                    grid.wall.applyWallpaper(cardItem.modelData, nx + "," + ny);
                }
            }

            Rectangle {
                anchors.fill: parent
                radius: grid.wall.rad14
                color: "transparent"
                border.width: cardItem.isSelected ? 2 : 1
                border.color: cardItem.isBroken
                              ? "#F43F5E"
                              : (cardItem.isSelected ? grid.wall.cAccent : (cardItem.isHovered ? grid.wall.cBorderActive : grid.wall.cBorder))
                z: 10
            }
        }
    }
}
