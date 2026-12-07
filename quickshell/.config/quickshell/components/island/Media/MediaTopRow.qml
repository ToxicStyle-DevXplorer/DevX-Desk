import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import "../../../../theme"
import "../../../../services"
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
            color: Qt.alpha(Theme.accentPrimary, mediaRoot.isPlaying ? (0.04 + mediaRoot.bassEnergy * 0.12) : 0.0)
            border.width: 1
            border.color: Theme.accentPrimary
            opacity: mediaRoot.isPlaying ? (0.18 + mediaRoot.bassEnergy * 0.52) : 0.0
            scale: mediaRoot.isPlaying ? (0.86 + mediaRoot.bassEnergy * 0.22) : 0.80
            Behavior on scale { NumberAnimation { duration: 85; easing.type: Easing.OutQuad } }
            Behavior on opacity { NumberAnimation { duration: 120 } }
        }

        // Внешняя орбита с маркерами (вращается по часовой)
        Item {
            anchors.fill: parent
            RotationAnimator on rotation {
                running: mediaRoot.isPlaying && mediaRoot.isCurrentTab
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
                        color: mediaRoot.isPlaying ? Theme.accentPrimary : Theme.matrixOff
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
                running: mediaRoot.isPlaying && mediaRoot.isCurrentTab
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
                        color: Theme.textSecondary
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
                strokeColor: Theme.matrixOff
                fillColor: "transparent"
                PathAngleArc { centerX: 22; centerY: 22; radiusX: 17; radiusY: 17; startAngle: -90; sweepAngle: 360 }
            }

            ShapePath {
                strokeWidth: 2.0
                strokeColor: Theme.accentPrimary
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
            color: Theme.bgElevated
            border.width: 1
            border.color: mediaRoot.isPlaying ? Theme.accentPrimary : Theme.borderDefault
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
                        color: index === 2 ? Theme.textPrimary : Theme.accentPrimary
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
                font.family: Theme.fontMono
                font.pixelSize: 11
                font.bold: true
                color: Qt.rgba(Theme.accentPrimary.r, Theme.accentPrimary.g, Theme.accentPrimary.b, 0.34)
            }
            Text {
                id: titleCore
                anchors.fill: parent
                elide: Text.ElideRight
                text: mediaRoot.trackTitle
                font.family: Theme.fontMono
                font.pixelSize: 11
                font.bold: true
                color: Theme.textPrimary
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
                font.family: Theme.fontMono
                font.pixelSize: 8
                color: Theme.textSecondary
            }

            Rectangle {
                visible: mediaRoot.currentPlayerName !== ""
                height: 15
                width: plTxt.implicitWidth + 8
                radius: 4
                color: Theme.bgElevated
                border.width: 1
                border.color: mediaRoot.availablePlayers.length > 1 ? Theme.accentPrimary : Theme.borderDefault

                Text {
                    id: plTxt
                    anchors.centerIn: parent
                    text: mediaRoot.currentPlayerName.split(".")[0].toUpperCase()
                    font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true
                    color: Theme.accentPrimary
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
            radius: 5
            color: mediaRoot.activeDrawer === "lyrics" ? Theme.accentPrimary : Theme.bgElevated
            border.width: 1
            border.color: (mediaRoot.activeDrawer === "lyrics" || mediaRoot.lyricLines.length > 0) ? Theme.accentPrimary : Theme.borderDefault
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
                           ? Theme.bgBase
                           : (mediaRoot.lyricsProc.running ? "#F59E0B" : "#22C55E")
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "LYRICS"
                    font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true
                    color: mediaRoot.activeDrawer === "lyrics" ? Theme.bgBase : (mediaRoot.lyricLines.length > 0 ? Theme.accentPrimary : Theme.textSecondary)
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
            radius: 5
            color: mediaRoot.speedIdx > 0 ? Theme.accentPrimary : Theme.bgElevated
            border.width: 1
            border.color: mediaRoot.speedIdx > 0 ? Theme.accentPrimary : Theme.borderDefault
            scale: speedBtnMa.pressed ? 0.94 : 1.0

            Behavior on color { ColorAnimation { duration: mediaRoot.animFast } }
            Behavior on scale { NumberAnimation { duration: mediaRoot.animFast; easing.type: Easing.OutQuint } }

            Text {
                anchors.centerIn: parent
                text: mediaRoot.playbackRate + "x"
                font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true
                color: mediaRoot.speedIdx > 0 ? Theme.bgBase : Theme.textPrimary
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
