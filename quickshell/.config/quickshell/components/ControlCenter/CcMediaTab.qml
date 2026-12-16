import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../../theme"
import "../../services"

ColumnLayout {
    id: mediaTabPage
    required property var cc
    readonly property bool active: cc.rightTab === "media"
    x: active ? 0 : -18
    scale: active ? 1.0 : 0.96
    width: parent.width
    height: parent.height
    opacity: active ? 1.0 : 0.0
    visible: opacity > 0.01
    spacing: 7

    Behavior on x { NumberAnimation { duration: cc.uiDur(210); easing.type: cc.uiEaseStd } }
    Behavior on scale { NumberAnimation { duration: cc.uiDur(200); easing.type: cc.uiEaseStd } }
    Behavior on opacity { NumberAnimation { duration: cc.uiDur(160); easing.type: cc.uiEaseStd } }

    RowLayout {
        Layout.fillWidth: true
        spacing: 8

        Rectangle {
            Layout.preferredWidth: 50
            Layout.preferredHeight: 50
            radius: cc.uiRad(8)
            color: cc.uiElevated
            border.width: 1
            border.color: Qt.alpha(cc.uiAccent, 0.45)
            clip: true

            Image {
                anchors.fill: parent
                source: SystemState.activeTrackArt
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                sourceSize: Qt.size(96, 96)
            }

            Item {
                anchors.fill: parent
                visible: SystemState.activeTrackArt === ""

                Rectangle {
                    anchors.centerIn: parent
                    width: 24
                    height: 24
                    rotation: 45
                    radius: 4
                    color: Qt.alpha(cc.uiAccent, 0.16)
                    border.width: 1
                    border.color: cc.uiAccent
                }

                Text {
                    anchors.centerIn: parent
                    text: "󰎆"
                    font.family: cc.uiFontMono
                    font.pixelSize: 15
                    color: cc.uiAccent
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
                    font.family: cc.uiFontDisplay
                    font.pixelSize: cc.uiFs(11)
                    font.bold: true
                    color: titleCopyMouse.containsMouse ? cc.uiAccent : cc.uiText
                    elide: Text.ElideRight

                    MouseArea {
                        id: titleCopyMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            const line = (SystemState.activeTrackArtist ? (SystemState.activeTrackArtist + " — ") : "") + SystemState.activeTrackTitle;
                            cc.copyText(line, "TRACK", "right");
                        }
                    }
                }

                Row {
                    visible: SystemState.playerCount > 1
                    spacing: 3

                    Text {
                        text: "‹"
                        font.family: cc.uiFontMono
                        font.pixelSize: cc.uiFs(11)
                        font.bold: true
                        color: cc.uiAccent
                        scale: prevPlMouse.pressed ? 0.88 : 1.0
                        Behavior on scale { NumberAnimation { duration: 90 } }
                        MouseArea {
                            id: prevPlMouse
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: SystemState.prevPlayer()
                        }
                    }

                    Text {
                        text: (SystemState.playerIndex + 1) + "/" + SystemState.playerCount
                        font.family: cc.uiFontMono
                        font.pixelSize: cc.uiFs(8)
                        color: cc.uiTextDim
                    }

                    Text {
                        text: "›"
                        font.family: cc.uiFontMono
                        font.pixelSize: cc.uiFs(11)
                        font.bold: true
                        color: cc.uiAccent
                        scale: nextPlMouse.pressed ? 0.88 : 1.0
                        Behavior on scale { NumberAnimation { duration: 90 } }
                        MouseArea {
                            id: nextPlMouse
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
                font.family: cc.uiFontMono
                font.pixelSize: cc.uiFs(9)
                color: artistCopyMouse.containsMouse ? cc.uiAccent : cc.uiTextDim
                elide: Text.ElideRight

                MouseArea {
                    id: artistCopyMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        const line = (SystemState.activeTrackArtist ? (SystemState.activeTrackArtist + " — ") : "") + SystemState.activeTrackTitle;
                        cc.copyText(line, "TRACK", "right");
                    }
                }
            }

            Row {
                spacing: 12
                Layout.topMargin: 2

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "⏮"
                    font.pixelSize: 11
                    color: prevTrkMouse.containsMouse ? cc.uiAccent : cc.uiText
                    scale: prevTrkMouse.pressed ? 0.90 : 1.0
                    Behavior on scale { NumberAnimation { duration: 90 } }
                    MouseArea {
                        id: prevTrkMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: SystemState.prevTrack()
                    }
                }

                Rectangle {
                    width: 21
                    height: 21
                    radius: cc.uiRad(6)
                    color: cc.uiAccent
                    border.width: 1
                    border.color: "#ffffff"
                    clip: true
                    scale: playMouse.pressed ? 0.91 : 1.0
                    Behavior on scale { NumberAnimation { duration: 90 } }

                    Rectangle {
                        x: parent.width - 10
                        y: -4
                        width: 6
                        height: parent.height + 8
                        rotation: 25
                        color: Qt.rgba(1, 1, 1, 0.35)
                    }

                    Text {
                        anchors.centerIn: parent
                        text: SystemState.activeTrackPlaying ? "⏸" : "▶"
                        font.pixelSize: 9
                        color: cc.uiOnAccent
                    }
                    MouseArea {
                        id: playMouse
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            cc.triggerRightEdgePulse();
                            SystemState.togglePlayPause();
                        }
                    }
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "⏭"
                    font.pixelSize: 11
                    color: nextTrkMouse.containsMouse ? cc.uiAccent : cc.uiText
                    scale: nextTrkMouse.pressed ? 0.90 : 1.0
                    Behavior on scale { NumberAnimation { duration: 90 } }
                    MouseArea {
                        id: nextTrkMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: SystemState.nextTrack()
                    }
                }
            }
        }
    }

    // Полоса прогресса трека с ромбом ◆
    RowLayout {
        Layout.fillWidth: true
        spacing: 5

        Text {
            text: SystemState.formatTimeSec(SystemState.activeTrackPos)
            font.family: cc.uiFontMono
            font.pixelSize: cc.uiFs(8)
            color: cc.uiTextDim
        }

        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: 12

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width
                height: 3
                radius: 1
                color: cc.uiElevated

                Rectangle {
                    id: trackFill
                    width: parent.width * Math.min(1, Math.max(0, SystemState.activeTrackRatio))
                    height: parent.height
                    radius: 1
                    color: cc.uiAccent

                    Rectangle {
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: 2
                        color: "#ffffff"
                    }
                }

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    x: Math.max(0, Math.min(parent.width - width, trackFill.width - width / 2))
                    width: 6
                    height: 6
                    rotation: 45
                    color: "#ffffff"
                    border.width: 1
                    border.color: cc.uiAccent
                    antialiasing: true
                }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: (m) => SystemState.seekPlayerRatio(Math.max(0, Math.min(1, m.x / width)))
            }
        }

        Text {
            text: SystemState.formatTimeSec(SystemState.activeTrackLen)
            font.family: cc.uiFontMono
            font.pixelSize: cc.uiFs(8)
            color: cc.uiTextDim
        }
    }

    // Слайдеры звука и яркости
    ColumnLayout {
        Layout.fillWidth: true
        spacing: 5

        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Text {
                text: SystemState.muted || SystemState.volume === 0 ? "󰖁" : "󰕾"
                font.family: cc.uiFontMono
                font.pixelSize: cc.uiFs(12)
                color: cc.uiAccent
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
                    radius: 1
                    color: cc.uiElevated

                    Rectangle {
                        id: volFill
                        width: parent.width * Math.min(100, Math.max(0, SystemState.muted ? 0 : SystemState.volume)) / 100
                        height: parent.height
                        radius: 1
                        color: cc.uiAccent

                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: -2
                            radius: 3
                            color: cc.uiAccent
                            opacity: 0.24
                        }

                        Rectangle {
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            width: 2
                            color: "#ffffff"
                        }
                    }

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        x: Math.max(0, Math.min(parent.width - width, volFill.width - width / 2))
                        width: 7
                        height: 7
                        rotation: 45
                        color: "#ffffff"
                        border.width: 1
                        border.color: cc.uiAccent
                        antialiasing: true
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    function setVol(mx) {
                        SystemState.setVolumePercent(Math.max(0, Math.min(100, (mx / width) * 100)));
                    }
                    onPressed: (m) => setVol(m.x)
                    onPositionChanged: (m) => { if (pressed) setVol(m.x); }
                }
            }

            Text {
                Layout.preferredWidth: 26
                horizontalAlignment: Text.AlignRight
                text: SystemState.muted ? "MUTE" : (SystemState.volume + "%")
                font.family: cc.uiFontMono
                font.pixelSize: cc.uiFs(8)
                font.bold: true
                color: cc.uiTextDim
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Text {
                text: "󰃠"
                font.family: cc.uiFontMono
                font.pixelSize: cc.uiFs(12)
                color: cc.uiAccent
            }

            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: 12

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width
                    height: 3.5
                    radius: 1
                    color: cc.uiElevated

                    Rectangle {
                        id: briFill
                        width: parent.width * Math.min(100, Math.max(0, SystemState.brightness)) / 100
                        height: parent.height
                        radius: 1
                        color: cc.uiAccent

                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: -2
                            radius: 3
                            color: cc.uiAccent
                            opacity: 0.24
                        }

                        Rectangle {
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            width: 2
                            color: "#ffffff"
                        }
                    }

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        x: Math.max(0, Math.min(parent.width - width, briFill.width - width / 2))
                        width: 7
                        height: 7
                        rotation: 45
                        color: "#ffffff"
                        border.width: 1
                        border.color: cc.uiAccent
                        antialiasing: true
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    function setBri(mx) {
                        SystemState.setBrightnessPercent(Math.max(0, Math.min(100, (mx / width) * 100)));
                    }
                    onPressed: (m) => setBri(m.x)
                    onPositionChanged: (m) => { if (pressed) setBri(m.x); }
                }
            }

            Text {
                Layout.preferredWidth: 26
                horizontalAlignment: Text.AlignRight
                text: SystemState.brightness + "%"
                font.family: cc.uiFontMono
                font.pixelSize: cc.uiFs(8)
                font.bold: true
                color: cc.uiTextDim
            }
        }
    }

    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 1
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: cc.uiAccent }
            GradientStop { position: 0.5; color: cc.uiElevated }
            GradientStop { position: 1.0; color: "transparent" }
        }
    }

    RowLayout {
        Layout.fillWidth: true

        Text {
            text: "LYRICS // LIVE"
            font.family: cc.uiFontMono
            font.pixelSize: cc.uiFs(8)
            font.bold: true
            color: cc.uiAccent

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onDoubleClicked: {
                    if (SystemState.lyricsText && SystemState.lyricsText !== "") {
                        cc.copyText(SystemState.lyricsText, "LYRICS", "right");
                    }
                }
            }
        }

        Item { Layout.fillWidth: true }

        Text {
            text: "↻"
            font.family: cc.uiFontMono
            font.pixelSize: cc.uiFs(10)
            color: lyricsRefMouse.containsMouse ? cc.uiAccent : cc.uiTextDim
            MouseArea {
                id: lyricsRefMouse
                anchors.fill: parent
                hoverEnabled: true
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
            font.family: cc.uiFontDisplay
            font.pixelSize: cc.uiFs(10)
            lineHeight: 1.28
            color: cc.uiText
            wrapMode: Text.Wrap
        }

        MouseArea {
            anchors.fill: parent
            propagateComposedEvents: true
            onDoubleClicked: {
                if (SystemState.lyricsText && SystemState.lyricsText !== "") {
                    cc.copyText(SystemState.lyricsText, "LYRICS", "right");
                }
            }
            onClicked: (m) => { m.accepted = false; }
            onPressed: (m) => { m.accepted = false; }
        }
    }
}