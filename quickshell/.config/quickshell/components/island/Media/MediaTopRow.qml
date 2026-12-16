import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import "../../../theme"
import "../../../services"
import ".."

RowLayout {
    required property var mediaRoot
    Layout.fillWidth: true
    spacing: 8

    // Орбитальный аудио-реактор с двумя встречными орбитами и 5-полосным спектром
    Item {
        Layout.preferredWidth: 44
        Layout.preferredHeight: 44
        scale: coreMouse.pressed ? 0.90 : (coreMouse.containsMouse ? 1.05 : 1.0)
        Behavior on scale { NumberAnimation { duration: mediaRoot.animFast; easing.type: Easing.OutBack } }

        // Пульсирующая басовая волна
        Rectangle {
            anchors.centerIn: parent
            width: 44
            height: 44
            radius: 22
            color: Qt.alpha(Theme.uiAccent, mediaRoot.isPlaying ? (0.04 + mediaRoot.bassEnergy * 0.12) : 0.0)
            border.width: 1
            border.color: Theme.uiAccent
            opacity: mediaRoot.isPlaying ? (0.18 + mediaRoot.bassEnergy * 0.52) : 0.0
            scale: mediaRoot.isPlaying ? (0.86 + mediaRoot.bassEnergy * 0.22) : 0.80
            Behavior on scale { NumberAnimation { duration: 85; easing.type: Easing.OutQuad } }
            Behavior on opacity { NumberAnimation { duration: 120 } }
        }

        // Внешняя орбита с маркерами (вращается по часовой)
        Item {
            anchors.fill: parent
            RotationAnimator on rotation {
                running: (mediaRoot.isPlaying && mediaRoot.isCurrentTab) && Theme.uiAllowAnims
                from: 0; to: 360; duration: 7500; loops: Animation.Infinite
            }

            Repeater {
                model: 6
                delegate: Item {
                    anchors.fill: parent
                    rotation: index * 60
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.top: parent.top
                        anchors.topMargin: 1.5
                        width: mediaRoot.isPlaying ? 3.5 : 2.0
                        height: 1.5
                        radius: 0.75
                        color: mediaRoot.isPlaying ? Theme.uiAccent : Theme.uiMatrixOff
                        Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutQuint } }
                    }
                }
            }
        }

        // Внутренняя встречная орбита (вращается против часовой)
        Item {
            anchors.fill: parent
            anchors.margins: 4
            RotationAnimator on rotation {
                running: (mediaRoot.isPlaying && mediaRoot.isCurrentTab) && Theme.uiAllowAnims
                from: 360; to: 0; duration: 5200; loops: Animation.Infinite
            }

            Repeater {
                model: 4
                delegate: Item {
                    anchors.fill: parent
                    rotation: index * 90 + 45
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.top: parent.top
                        width: 1.6
                        height: 1.6
                        radius: 0.8
                        color: Theme.uiTextDim
                        opacity: mediaRoot.isPlaying ? 0.75 : 0.25
                    }
                }
            }
        }

        // Дуга прогресса трека
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            antialiasing: true

            ShapePath {
                strokeWidth: 2.0
                strokeColor: Theme.uiMatrixOff
                fillColor: "transparent"
                PathAngleArc { centerX: 22; centerY: 22; radiusX: 17; radiusY: 17; startAngle: -90; sweepAngle: 360 }
            }

            ShapePath {
                strokeWidth: 2.0
                strokeColor: Theme.uiAccent
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                PathAngleArc {
                    centerX: 22; centerY: 22; radiusX: 17; radiusY: 17
                    startAngle: -90; sweepAngle: mediaRoot.playbackProgress * 360
                }
            }
        }

        // Центральная капсула с живым 5-полосным спектром
        Rectangle {
            width: 28
            height: 28
            radius: 14
            anchors.centerIn: parent
            color: Theme.uiCard
            border.width: 1
            border.color: mediaRoot.isPlaying ? Theme.uiAccent : Theme.uiBorder
            Behavior on border.color { ColorAnimation { duration: mediaRoot.animSmooth } }

            Row {
                anchors.centerIn: parent
                spacing: 2
                height: 14

                Repeater {
                    model: [
                        mediaRoot.highEnergy * 0.85,
                        mediaRoot.midEnergy,
                        mediaRoot.bassEnergy,
                        mediaRoot.midEnergy * 0.95,
                        mediaRoot.highEnergy * 0.80
                    ]
                    delegate: Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 2.0
                        height: mediaRoot.isPlaying
                                ? Math.max(3.5, 14 * Math.min(1.0, modelData))
                                : (index === 2 ? 7 : 3.5)
                        radius: 1.0
                        color: index === 2 ? Theme.uiText : Theme.uiAccent
                        Behavior on height { NumberAnimation { duration: 75; easing.type: Easing.OutQuad } }
                    }
                }
            }
        }

        MouseArea {
            id: coreMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: mediaRoot.togglePlaySmooth()
        }
    }

    // Метаданные трека с анимацией выезда при смене песни
    ColumnLayout {
        id: metaBox
        Layout.fillWidth: true
        spacing: 2

        property real slideOffset: 0
        property real slideAlpha: 1.0

        Connections {
            target: mediaRoot
            function onTrackTitleChanged() {
                trackSwitchAnim.restart();
            }
        }

        ParallelAnimation {
            id: trackSwitchAnim
            NumberAnimation { target: metaBox; property: "slideOffset"; from: 10; to: 0; duration: 280; easing.type: Easing.OutExpo }
            NumberAnimation { target: metaBox; property: "slideAlpha"; from: 0.15; to: 1.0; duration: 240; easing.type: Easing.OutCubic }
        }

        Item {
            Layout.fillWidth: true
            implicitHeight: titleCore.implicitHeight
            opacity: metaBox.slideAlpha
            transform: Translate { x: metaBox.slideOffset }

            Text {
                visible: mediaRoot.isPlaying
                anchors.fill: parent
                anchors.leftMargin: 0.7
                anchors.topMargin: -0.5
                elide: Text.ElideRight
                text: mediaRoot.trackTitle
                font.family: Theme.uiFontMono
                font.pixelSize: 11
                font.bold: true
                color: Qt.rgba(Theme.uiAccent.r, Theme.uiAccent.g, Theme.uiAccent.b, 0.34)
            }
            Text {
                id: titleCore
                anchors.fill: parent
                elide: Text.ElideRight
                text: mediaRoot.trackTitle
                font.family: Theme.uiFontMono
                font.pixelSize: 11
                font.bold: true
                color: Theme.uiText
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: mediaRoot.gridGap
            opacity: metaBox.slideAlpha
            transform: Translate { x: metaBox.slideOffset * 0.6 }

            Text {
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: mediaRoot.trackArtist
                font.family: Theme.uiFontMono
                font.pixelSize: 8
                color: Theme.uiTextDim
            }

            Rectangle {
                visible: mediaRoot.currentPlayerName !== ""
                height: 15
                width: plTxt.implicitWidth + 8
                radius: Theme.uiRad(4)
                color: Theme.uiCard
                border.width: 1
                border.color: mediaRoot.availablePlayers.length > 1 ? Theme.uiAccent : Theme.uiBorder

                Text {
                    id: plTxt
                    anchors.centerIn: parent
                    text: mediaRoot.currentPlayerName.split(".")[0].toUpperCase()
                    font.family: Theme.uiFontMono; font.pixelSize: 7; font.bold: true
                    color: Theme.uiAccent
                }

                WheelHandler { onWheel: mediaRoot.cyclePlayer() }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: mediaRoot.cyclePlayer()
                }
            }
        }
    }

    // Правый блок пиллов: LYRICS + SPEED
    ColumnLayout {
        spacing: 4

        Rectangle {
            Layout.preferredHeight: 16
            Layout.preferredWidth: 50
            radius: Theme.uiRad(5)
            color: mediaRoot.activeDrawer === "lyrics" ? Theme.uiAccent : Theme.uiCard
            border.width: 1
            border.color: (mediaRoot.activeDrawer === "lyrics" || mediaRoot.lyricLines.length > 0) ? Theme.uiAccent : Theme.uiBorder
            scale: lyricsBtnMa.pressed ? 0.94 : 1.0

            Behavior on color { ColorAnimation { duration: mediaRoot.animFast } }
            Behavior on scale { NumberAnimation { duration: mediaRoot.animFast; easing.type: Easing.OutQuint } }

            Row {
                anchors.centerIn: parent
                spacing: 3
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: mediaRoot.lyricLines.length > 0 || mediaRoot.lyricsProc.running
                    width: 4; height: 4; radius: 2
                    color: mediaRoot.activeDrawer === "lyrics"
                           ? Theme.uiOnAccent
                           : (mediaRoot.lyricsProc.running ? "#F59E0B" : "#22C55E")
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "LYRICS"
                    font.family: Theme.uiFontMono; font.pixelSize: 7; font.bold: true
                    color: mediaRoot.activeDrawer === "lyrics" ? Theme.uiOnAccent : (mediaRoot.lyricLines.length > 0 ? Theme.uiAccent : Theme.uiTextDim)
                }
            }
            MouseArea {
                id: lyricsBtnMa
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: mediaRoot.activeDrawer = (mediaRoot.activeDrawer === "lyrics" ? "" : "lyrics")
            }
        }

        Rectangle {
            Layout.preferredHeight: 16
            Layout.preferredWidth: 50
            radius: Theme.uiRad(5)
            color: mediaRoot.speedIdx > 0 ? Theme.uiAccent : Theme.uiCard
            border.width: 1
            border.color: mediaRoot.speedIdx > 0 ? Theme.uiAccent : Theme.uiBorder
            scale: speedBtnMa.pressed ? 0.94 : 1.0

            Behavior on color { ColorAnimation { duration: mediaRoot.animFast } }
            Behavior on scale { NumberAnimation { duration: mediaRoot.animFast; easing.type: Easing.OutQuint } }

            Text {
                anchors.centerIn: parent
                text: mediaRoot.playbackRate + "x"
                font.family: Theme.uiFontMono; font.pixelSize: 7; font.bold: true
                color: mediaRoot.speedIdx > 0 ? Theme.uiOnAccent : Theme.uiText
            }
            MouseArea {
                id: speedBtnMa
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: mediaRoot.cycleSpeed()
            }
        }
    }
}
