import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "../../theme"
import "../../services"

GridView {
    property alias grid: grid
    required property var wall
    id: grid
    Layout.fillWidth: true
    Layout.fillHeight: true
    clip: true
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

        readonly property bool isSelected: index === wall.currentIndex
        readonly property bool isHovered: index === wall.hoveredIndex
        readonly property string fileName: (modelData.path || "").split("/").pop()
        readonly property var resInfo: wall.resolutionMeta(modelData.w, modelData.h)
        readonly property string boundWs: wall.workspaceForPath(modelData.path)
        readonly property bool isFav: Boolean(modelData.path && wall.favoritePaths[modelData.path])
        readonly property bool isBroken: Boolean(modelData.broken) || thumbImg.status === Image.Error
        readonly property var itemPalette: (modelData && modelData.palette) ? modelData.palette : []

        Item {
            anchors.fill: parent
            anchors.margins: 5

            Rectangle {
                anchors.fill: parent
                radius: 14
                color: Theme.bgCard
            }

            Item {
                id: cardSource
                anchors.fill: parent
                anchors.margins: 1.5
                visible: false

                Image {
                    id: thumbImg
                    anchors.fill: parent
                    source: (!modelData.broken && (modelData.thumbPath || modelData.path)) ? ("file://" + (modelData.thumbPath || modelData.path)) : ""
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: true
                    sourceSize: Qt.size(400, 250)
                    visible: !cardItem.isBroken && status === Image.Ready
                    opacity: status === Image.Ready ? 1.0 : 0.0
                    Behavior on opacity { NumberAnimation { duration: 150 } }
                }

                Loader {
                    anchors.fill: parent
                    active: Boolean(modelData.isAnimated) && (cardItem.isHovered || cardItem.isSelected) && !cardItem.isBroken
                    sourceComponent: AnimatedImage {
                        source: "file://" + modelData.path
                        fillMode: Image.PreserveAspectCrop
                        playing: true
                        cache: false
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
                        font.family: Theme.fontMono
                        font.pixelSize: 9
                        font.bold: cardItem.isSelected
                        color: cardItem.isSelected ? Theme.accentPrimary : Theme.textPrimary
                        elide: Text.ElideMiddle
                    }
                }
            }

            Rectangle {
                id: cardMask
                anchors.fill: cardSource
                radius: 12.5
                visible: false
                layer.enabled: true
            }

            MultiEffect {
                anchors.fill: cardSource
                source: cardSource
                maskEnabled: true
                maskSource: cardMask
                maskThresholdMin: 0.5
                maskSpreadAtMin: 1.0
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
                    radius: 5
                    color: "#CC070A0F"
                    border.width: 1
                    border.color: cardItem.resInfo.color

                    Text {
                        id: resTagTxt
                        anchors.centerIn: parent
                        text: cardItem.resInfo.tag
                        font.family: Theme.fontMono
                        font.pixelSize: 8
                        font.bold: true
                        color: cardItem.resInfo.color
                    }
                }

                Rectangle {
                    visible: Boolean(modelData.isVideo || modelData.isAnimated)
                    height: 16
                    width: mediaTagTxt.implicitWidth + 8
                    radius: 5
                    color: "#CC070A0F"
                    border.width: 1
                    border.color: Theme.accentPrimary

                    Text {
                        id: mediaTagTxt
                        anchors.centerIn: parent
                        text: modelData.isVideo ? "VIDEO" : "GIF"
                        font.family: Theme.fontMono
                        font.pixelSize: 8
                        font.bold: true
                        color: Theme.accentPrimary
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
                radius: 5
                color: wsPinMa.containsMouse ? "#F43F5E" : Theme.accentPrimary
                z: 6

                Text {
                    id: wsPinTxt
                    anchors.centerIn: parent
                    text: wsPinMa.containsMouse ? "✕ WS 0" + cardItem.boundWs : "WS 0" + cardItem.boundWs
                    font.family: Theme.fontMono
                    font.pixelSize: 8
                    font.bold: true
                    color: Theme.bgBase
                }

                MouseArea {
                    id: wsPinMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: wall.unbindWorkspace(cardItem.boundWs)
                }
            }

            // Кликабельная мини-палитра на карточке
            Rectangle {
                visible: !cardItem.isBroken && cardItem.itemPalette.length > 0
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 30
                height: 22
                width: cardItem.itemPalette.length * 18 + 8
                radius: 11
                color: "#D9070A0F"
                border.width: 1
                border.color: cardItem.isSelected ? Theme.accentPrimary : Qt.rgba(1, 1, 1, 0.16)
                z: 7

                Row {
                    anchors.centerIn: parent
                    spacing: 5

                    Repeater {
                        model: cardItem.itemPalette

                        delegate: Rectangle {
                            required property var modelData
                            readonly property string hexStr: String(modelData)
                            readonly property bool isChosen: wall.selectedAccentHex === hexStr

                            width: 13
                            height: 13
                            radius: 6.5
                            color: hexStr
                            border.width: isChosen ? 2 : 1
                            border.color: isChosen ? "#FFFFFF" : Qt.rgba(1, 1, 1, 0.35)

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    wall.currentIndex = cardItem.index;
                                    wall.applySystemPalette(isChosen ? "" : hexStr);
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

                onEntered: wall.hoveredIndex = index
                onExited: if (wall.hoveredIndex === index) wall.hoveredIndex = -1
                onClicked: {
                    wall.currentIndex = index;
                    wall.keyScope.forceActiveFocus();
                }
                onDoubleClicked: (mouse) => {
                    let winPt = mapToItem(null, mouse.x, mouse.y);
                    let nx = Math.max(0.0, Math.min(1.0, winPt.x / Math.max(1, wall.width))).toFixed(2);
                    let ny = Math.max(0.0, Math.min(1.0, winPt.y / Math.max(1, wall.height))).toFixed(2);
                    wall.applyWallpaper(modelData, nx + "," + ny);
                }
            }

            Rectangle {
                anchors.fill: parent
                radius: 14
                color: "transparent"
                border.width: isSelected ? 2 : 1
                border.color: isBroken
                              ? "#F43F5E"
                              : (isSelected ? Theme.accentPrimary : (isHovered ? Theme.borderActive : Theme.borderDefault))
                z: 10
            }
        }
    }
}
