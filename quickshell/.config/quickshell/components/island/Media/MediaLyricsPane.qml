pragma ComponentBehavior: Bound
import QtQuick
import "../../../theme"

Rectangle {
    id: lyricsBox
    required property var mediaRoot
    readonly property var sty: mediaRoot.sty
    radius: lyricsBox.sty.rad(8)
    color: lyricsBox.sty.card
    border.width: 1
    border.color: lyricsBox.sty.border
    clip: true

    // Статус поиска + кнопка повторного сканирования
    Row {
        visible: lyricsBox.mediaRoot.lyricLines.length === 0
        anchors.centerIn: parent
        spacing: 6

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: lyricsBox.mediaRoot.lyricsProc.running ? "FETCHING LYRICS..." : "NO LYRICS FOUND"
            textFormat: Text.PlainText
            font.family: lyricsBox.sty.fontMono
            font.pixelSize: 8
            color: lyricsBox.sty.textDim
        }

        Rectangle {
            visible: !lyricsBox.mediaRoot.lyricsProc.running
            anchors.verticalCenter: parent.verticalCenter
            height: 18
            width: retryTxt.implicitWidth + 10
            radius: lyricsBox.sty.rad(5)
            color: lyricsBox.sty.elevated
            border.width: 1
            border.color: lyricsBox.sty.border

            Text {
                id: retryTxt
                anchors.centerIn: parent
                text: "↻ RETRY"
                textFormat: Text.PlainText
                font.family: lyricsBox.sty.fontMono
                font.pixelSize: 7
                font.bold: true
                color: lyricsBox.sty.accent
            }
            MouseArea {
                anchors.fill: parent
                hoverEnabled: false
                cursorShape: Qt.PointingHandCursor
                onClicked: lyricsBox.mediaRoot.requestLyricsLoad(true)
            }
        }
    }

    // Скользящее 5-слотовое окно предложений на GPU Translate (0 пересозданий даже при 300 строках)
    Item {
        id: lyricViewport
        visible: lyricsBox.mediaRoot.lyricLines.length > 0
        anchors.fill: parent
        anchors.leftMargin: 10
        anchors.rightMargin: 10
        anchors.topMargin: 3
        anchors.bottomMargin: 3
        clip: true

        readonly property real lineHeight: 16
        readonly property real centerY: (height - lineHeight) * 0.5
        readonly property int totalLines: lyricsBox.mediaRoot.lyricLines.length
        readonly property int baseIdx: totalLines > 0 ? Math.max(0, Math.min(totalLines - 1, lyricsBox.mediaRoot.activeLyricIndex)) : 0
        readonly property int displayIdx: totalLines > 0 ? Math.max(0, Math.min(totalLines - 1, baseIdx + lyricsBox.mediaRoot.manualLyricOffset)) : 0

        WheelHandler {
            enabled: lyricViewport.totalLines > 0
            onWheel: (event) => {
                if (lyricViewport.totalLines === 0) return;
                let step = event.angleDelta.y > 0 ? -1 : 1;
                let nextOff = lyricsBox.mediaRoot.manualLyricOffset + step;
                let target = lyricViewport.baseIdx + nextOff;
                if (target >= 0 && target < lyricViewport.totalLines) {
                    lyricsBox.mediaRoot.manualLyricOffset = nextOff;
                }
            }
        }

        Repeater {
            model: 5
            delegate: Item {
                id: lineDelegate
                required property int index
                width: lyricViewport.width
                height: lyricViewport.lineHeight

                // Кольцевой слот: строка плавно скользит вверх без пересоздания делегатов
                readonly property int rawMod: ((index - (lyricViewport.displayIdx % 5)) % 5 + 5) % 5
                readonly property int rel: rawMod > 2 ? rawMod - 5 : rawMod
                readonly property int dist: Math.abs(rel)
                readonly property int lineIdx: lyricViewport.displayIdx + rel
                readonly property bool validLine: lineIdx >= 0 && lineIdx < lyricViewport.totalLines
                readonly property var lineObj: validLine ? lyricsBox.mediaRoot.lyricLines[lineIdx] : null
                readonly property string lineText: lineObj ? String(lineObj.text || "") : ""
                readonly property real lineTimeSec: lineObj ? Number(lineObj.timeSec) : -1
                readonly property bool isCurrent: rel === 0

                visible: validLine && dist <= 2
                y: 0
                transform: Translate {
                    y: lyricViewport.centerY + (lineDelegate.rel * lyricViewport.lineHeight)
                    Behavior on y {
                        enabled: lyricsBox.sty.allowAnims && lineDelegate.dist < 2
                        NumberAnimation {
                            duration: 340
                            easing.type: Easing.OutQuint
                        }
                    }
                }
                opacity: validLine ? (isCurrent ? 1.0 : (dist === 1 ? 0.36 : 0.0)) : 0.0
                scale: isCurrent ? 1.0 : 0.88
                transformOrigin: Item.Center

                Behavior on opacity {
                    enabled: lyricsBox.sty.allowAnims
                    NumberAnimation {
                        duration: 240
                        easing.type: Easing.OutCubic
                    }
                }
                Behavior on scale {
                    enabled: lyricsBox.sty.allowAnims
                    NumberAnimation {
                        duration: 300
                        easing.type: Easing.OutQuint
                    }
                }

                // Мягкий неоновый ореол активного предложения
                Text {
                    visible: lineDelegate.isCurrent && !Theme.uiPerfMode
                    anchors.centerIn: parent
                    anchors.horizontalCenterOffset: 0.6
                    anchors.verticalCenterOffset: -0.5
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    text: lineDelegate.lineText
                    textFormat: Text.PlainText
                    font.family: lyricsBox.sty.fontMono
                    font.pixelSize: 9
                    font.bold: true
                    color: Qt.alpha(lyricsBox.sty.accent, 0.34)
                }

                // Основной текст предложения
                Text {
                    anchors.centerIn: parent
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    text: lineDelegate.lineText
                    textFormat: Text.PlainText
                    font.family: lyricsBox.sty.fontMono
                    font.pixelSize: 9
                    font.bold: lineDelegate.isCurrent
                    color: lineDelegate.isCurrent ? lyricsBox.sty.text : lyricsBox.sty.textDim

                    Behavior on color { enabled: lyricsBox.sty.allowAnims; ColorAnimation { duration: 220 } }
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: false
                    enabled: lineDelegate.validLine && lyricsBox.mediaRoot.lyricsSynced && lineDelegate.lineTimeSec >= 0
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        lyricsBox.mediaRoot.manualLyricOffset = 0;
                        lyricsBox.mediaRoot.seekToSeconds(lineDelegate.lineTimeSec);
                    }
                }
            }
        }
    }
}
