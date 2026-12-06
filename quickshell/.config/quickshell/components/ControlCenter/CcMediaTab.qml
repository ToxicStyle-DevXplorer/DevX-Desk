import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../../theme"
import "../../services"

ColumnLayout {
    required property var cc
    id: mediaTabPage
    readonly property bool active: cc.rightTab === "media"
    x: active ? 0 : -24
    width: parent.width
    height: parent.height
    opacity: active ? 1.0 : 0.0
    visible: opacity > 0.01
    spacing: 7

    Behavior on x {
        NumberAnimation { duration: 240; easing.type: Easing.OutCubic }
    }
    Behavior on opacity {
        NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 8

        Rectangle {
            Layout.preferredWidth: 50
            Layout.preferredHeight: 50
            radius: 8
            color: Theme.bgElevated
            border.width: 1
            border.color: Qt.rgba(Theme.accentPrimary.r, Theme.accentPrimary.g, Theme.accentPrimary.b, 0.35)
            clip: true

            Image {
                anchors.fill: parent
                source: SystemState.activeTrackArt
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                sourceSize: Qt.size(96, 96)
            }

            // Неоновый кружок и нота при отсутствии обложки
            Item {
                anchors.fill: parent
                visible: SystemState.activeTrackArt === ""

                Rectangle {
                    anchors.centerIn: parent
                    width: 28
                    height: 28
                    radius: 14
                    color: Qt.rgba(Theme.accentPrimary.r, Theme.accentPrimary.g, Theme.accentPrimary.b, 0.16)
                    border.width: 1
                    border.color: Theme.accentPrimary

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: -3
                        radius: 17
                        color: "transparent"
                        border.width: 2
                        border.color: Theme.accentPrimary
                        opacity: 0.32
                    }
                }

                Text {
                    anchors.centerIn: parent
                    text: "󰎆"
                    font.family: Theme.fontMono
                    font.pixelSize: 16
                    color: Theme.accentPrimary
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.maximumWidth: 147
            spacing: 2

            RowLayout {
                Layout.fillWidth: true
                spacing: 4

                Text {
                    Layout.fillWidth: true
                    text: SystemState.activeTrackTitle
                    font.family: Theme.fontDisplay
                    font.pixelSize: 11
                    font.bold: true
                    color: Theme.textPrimary
                    elide: Text.ElideRight
                }

                Row {
                    visible: SystemState.playerCount > 1
                    spacing: 3

                    Text {
                        text: "‹"
                        font.family: Theme.fontMono
                        font.pixelSize: 11
                        font.bold: true
                        color: Theme.accentPrimary
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: SystemState.prevPlayer()
                        }
                    }

                    Text {
                        text: (SystemState.playerIndex + 1) + "/" + SystemState.playerCount
                        font.family: Theme.fontMono
                        font.pixelSize: 8
                        color: Theme.textSecondary
                    }

                    Text {
                        text: "›"
                        font.family: Theme.fontMono
                        font.pixelSize: 11
                        font.bold: true
                        color: Theme.accentPrimary
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: SystemState.nextPlayer()
                        }
                    }
                }
            }

            Text {
                Layout.fillWidth: true
                text: SystemState.activeTrackArtist
                font.family: Theme.fontMono
                font.pixelSize: 9
                color: Theme.textSecondary
                elide: Text.ElideRight
            }

            Row {
                spacing: 12
                Layout.topMargin: 2

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "⏮"
                    font.pixelSize: 11
                    color: Theme.textPrimary
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: SystemState.prevTrack()
                    }
                }

                // Неоновая кнопка Play / Pause
                Rectangle {
                    width: 21
                    height: 21
                    radius: 10.5
                    color: Theme.accentPrimary

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: -3
                        radius: 13.5
                        color: "transparent"
                        border.width: 2
                        border.color: Theme.accentPrimary
                        opacity: 0.42
                    }

                    Text {
                        anchors.centerIn: parent
                        text: SystemState.activeTrackPlaying ? "⏸" : "▶"
                        font.pixelSize: 9
                        color: Theme.bgBase
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: SystemState.togglePlayPause()
                    }
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "⏭"
                    font.pixelSize: 11
                    color: Theme.textPrimary
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: SystemState.nextTrack()
                    }
                }
            }
        }
    }

    // Полоса прогресса трека
    RowLayout {
        Layout.fillWidth: true
        spacing: 5

        Text {
            text: SystemState.formatTimeSec(SystemState.activeTrackPos)
            font.family: Theme.fontMono
            font.pixelSize: 8
            color: Theme.textSecondary
        }

        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: 10

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width
                height: 3
                radius: 1.5
                color: Theme.bgElevated

                Rectangle {
                    width: parent.width * SystemState.activeTrackRatio
                    height: parent.height
                    radius: 1.5
                    color: Theme.accentPrimary
                }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: (m) => SystemState.seekPlayerRatio(m.x / width)
            }
        }

        Text {
            text: SystemState.formatTimeSec(SystemState.activeTrackLen)
            font.family: Theme.fontMono
            font.pixelSize: 8
            color: Theme.textSecondary
        }
    }

    // Неоновые слайдеры звука и яркости
    ColumnLayout {
        Layout.fillWidth: true
        spacing: 5

        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Text {
                text: SystemState.muted || SystemState.volume === 0 ? "󰖁" : "󰕾"
                font.family: Theme.fontMono
                font.pixelSize: 12
                color: Theme.accentPrimary
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: SystemState.toggleMute()
                }
            }

            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: 12

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width
                    height: 3.5
                    radius: 1.75
                    color: Theme.bgElevated

                    Rectangle {
                        id: volFill
                        width: parent.width * Math.min(100, Math.max(0, SystemState.muted ? 0 : SystemState.volume)) / 100
                        height: parent.height
                        radius: 1.75
                        color: Theme.accentPrimary

                        // Неоновое свечение полосы громкости
                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: -2
                            radius: 3.5
                            color: Theme.accentPrimary
                            opacity: 0.28
                        }
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    function setVol(mx) {
                        SystemState.setVolumePercent((mx / width) * 100);
                    }
                    onPressed: (m) => setVol(m.x)
                    onPositionChanged: (m) => { if (pressed) setVol(m.x); }
                }
            }

            Text {
                Layout.preferredWidth: 26
                horizontalAlignment: Text.AlignRight
                text: SystemState.muted ? "MUTE" : (SystemState.volume + "%")
                font.family: Theme.fontMono
                font.pixelSize: 8
                font.bold: true
                color: Theme.textSecondary
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Text {
                text: "󰃠"
                font.family: Theme.fontMono
                font.pixelSize: 12
                color: Theme.accentPrimary
            }

            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: 12

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width
                    height: 3.5
                    radius: 1.75
                    color: Theme.bgElevated

                    Rectangle {
                        id: briFill
                        width: parent.width * Math.min(100, Math.max(0, SystemState.brightness)) / 100
                        height: parent.height
                        radius: 1.75
                        color: Theme.accentPrimary

                        // Неоновое свечение полосы яркости
                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: -2
                            radius: 3.5
                            color: Theme.accentPrimary
                            opacity: 0.28
                        }
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    function setBri(mx) {
                        SystemState.setBrightnessPercent((mx / width) * 100);
                    }
                    onPressed: (m) => setBri(m.x)
                    onPositionChanged: (m) => { if (pressed) setBri(m.x); }
                }
            }

            Text {
                Layout.preferredWidth: 26
                horizontalAlignment: Text.AlignRight
                text: SystemState.brightness + "%"
                font.family: Theme.fontMono
                font.pixelSize: 8
                font.bold: true
                color: Theme.textSecondary
            }
        }
    }

    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 1
        color: Theme.bgElevated
    }

    RowLayout {
        Layout.fillWidth: true
        Text {
            text: "LYRICS // LIVE"
            font.family: Theme.fontMono
            font.pixelSize: 8
            font.bold: true
            color: Theme.accentPrimary
        }
        Item { Layout.fillWidth: true }
        Text {
            text: "↻"
            font.family: Theme.fontMono
            font.pixelSize: 10
            color: Theme.textSecondary
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    SystemState._lastLyricsKey = "";
                    SystemState.checkLyrics();
                }
            }
        }
    }

    Flickable {
        Layout.fillWidth: true
        Layout.fillHeight: true
        contentHeight: lyricsLabel.implicitHeight
        clip: true

        Text {
            id: lyricsLabel
            width: parent.width
            text: SystemState.lyricsText
            font.family: Theme.fontDisplay
            font.pixelSize: 10
            lineHeight: 1.28
            color: Theme.textPrimary
            wrapMode: Text.Wrap
        }
    }
}
