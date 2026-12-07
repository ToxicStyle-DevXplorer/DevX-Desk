import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import "../../../../theme"
import "../../../../services"
import ".."

Rectangle {
    required property var mediaRoot
    id: lyricsBox
    readonly property bool isOpen: mediaRoot.activeDrawer === "lyrics"
    Layout.fillWidth: true
    Layout.preferredHeight: isOpen ? 56 : 0
    visible: isOpen
    enabled: isOpen
    opacity: isOpen ? 1.0 : 0.0
    radius: 8
    color: Theme.bgElevated
    border.width: 1
    border.color: Theme.borderDefault
    clip: true

    Behavior on opacity { NumberAnimation { duration: mediaRoot.animFast; easing.type: Easing.OutCubic } }

    // Статус поиска + кнопка повторного сканирования
    Row {
        visible: mediaRoot.lyricLines.length === 0
        anchors.centerIn: parent
        spacing: 6

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: mediaRoot.lyricsProc.running ? "FETCHING LYRICS..." : "NO LYRICS FOUND"
            font.family: Theme.fontMono
            font.pixelSize: 8
            color: Theme.textSecondary
        }

        Rectangle {
            visible: !mediaRoot.lyricsProc.running
            anchors.verticalCenter: parent.verticalCenter
            height: 18
            width: retryTxt.implicitWidth + 10
            radius: 5
            color: Theme.bgCard
            border.width: 1
            border.color: Theme.borderDefault

            Text {
                id: retryTxt
                anchors.centerIn: parent
                text: "↻ RETRY"
                font.family: Theme.fontMono
                font.pixelSize: 7
                font.bold: true
                color: Theme.accentPrimary
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: mediaRoot.requestLyricsLoad(true)
            }
        }
    }

    // Сцена предложений (прямое Y-позиционирование без схлопывания Column)
    Item {
        id: lyricViewport
        visible: mediaRoot.lyricLines.length > 0
        anchors.fill: parent
        anchors.leftMargin: 10
        anchors.rightMargin: 10
        anchors.topMargin: 3
        anchors.bottomMargin: 3
        clip: true

        readonly property real lineHeight: 16
        readonly property real centerY: (height - lineHeight) * 0.5
        readonly property int baseIdx: Math.max(0, Math.min(mediaRoot.lyricLines.length - 1, mediaRoot.activeLyricIndex))
        readonly property int displayIdx: Math.max(0, Math.min(mediaRoot.lyricLines.length - 1, baseIdx + mediaRoot.manualLyricOffset))

        WheelHandler {
            onWheel: (event) => {
                if (mediaRoot.lyricLines.length === 0) return;
                let step = event.angleDelta.y > 0 ? -1 : 1;
                let nextOff = mediaRoot.manualLyricOffset + step;
                let target = lyricViewport.baseIdx + nextOff;
                if (target >= 0 && target < mediaRoot.lyricLines.length) {
                    mediaRoot.manualLyricOffset = nextOff;
                }
            }
        }

        Repeater {
            model: mediaRoot.activeDrawer === "lyrics" ? mediaRoot.lyricLines : []
            delegate: Item {
                id: lineDelegate
                width: lyricViewport.width
                height: lyricViewport.lineHeight

                readonly property int rel: index - lyricViewport.displayIdx
                readonly property int dist: Math.abs(rel)
                readonly property bool isCurrent: rel === 0

                visible: dist <= 2
                y: lyricViewport.centerY + (rel * lyricViewport.lineHeight)
                opacity: isCurrent ? 1.0 : (dist === 1 ? 0.36 : 0.0)
                scale: isCurrent ? 1.0 : 0.88
                transformOrigin: Item.Center

                Behavior on y {
                    NumberAnimation {
                        duration: 340
                        easing.type: Easing.OutQuint
                    }
                }
                Behavior on opacity {
                    NumberAnimation {
                        duration: 240
                        easing.type: Easing.OutCubic
                    }
                }
                Behavior on scale {
                    NumberAnimation {
                        duration: 300
                        easing.type: Easing.OutQuint
                    }
                }

                // Мягкий неоновый ореол активного предложения
                Text {
                    visible: lineDelegate.isCurrent
                    anchors.centerIn: parent
                    anchors.horizontalCenterOffset: 0.6
                    anchors.verticalCenterOffset: -0.5
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    text: modelData.text
                    font.family: Theme.fontMono
                    font.pixelSize: 9
                    font.bold: true
                    color: Qt.rgba(Theme.accentPrimary.r, Theme.accentPrimary.g, Theme.accentPrimary.b, 0.34)
                }

                // Основной текст предложения
                Text {
                    anchors.centerIn: parent
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    text: modelData.text
                    font.family: Theme.fontMono
                    font.pixelSize: 9
                    font.bold: lineDelegate.isCurrent
                    color: lineDelegate.isCurrent ? Theme.textPrimary : Theme.textSecondary

                    Behavior on color { ColorAnimation { duration: 220 } }
                }

                MouseArea {
                    anchors.fill: parent
                    enabled: mediaRoot.lyricsSynced && modelData.timeSec >= 0
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        mediaRoot.manualLyricOffset = 0;
                        mediaRoot.seekToSeconds(modelData.timeSec);
                    }
                }
            }
        }
    }
}
