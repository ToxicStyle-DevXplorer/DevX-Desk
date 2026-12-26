pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import "../../../theme"

RowLayout {
    id: topRow
    required property var mediaRoot
    readonly property var sty: mediaRoot.sty
    Layout.fillWidth: true
    spacing: 8

    // Орбитальный аудио-реактор с двумя встречными орбитами и 5-полосным спектром
    Item {
        Layout.preferredWidth: 44
        Layout.preferredHeight: 44
        scale: coreMouse.pressed ? 0.90 : (coreHover.hovered ? 1.05 : 1.0)
        Behavior on scale { enabled: topRow.sty.allowAnims; NumberAnimation { duration: topRow.mediaRoot.animFast; easing.type: Easing.OutBack } }

        // Пульсирующая басовая волна (статичный цвет + GPU opacity/scale)
        Rectangle {
            anchors.centerIn: parent
            width: 44
            height: 44
            radius: 22
            color: Qt.alpha(topRow.sty.accent, 0.14)
            border.width: 1
            border.color: topRow.sty.accent
            visible: opacity > 0.01
            opacity: topRow.mediaRoot.isPlaying ? (0.18 + topRow.mediaRoot.bassEnergy * 0.52) : 0.0
            scale: topRow.mediaRoot.isPlaying ? (0.86 + topRow.mediaRoot.bassEnergy * 0.22) : 0.80
            Behavior on scale { enabled: topRow.sty.allowAnims; NumberAnimation { duration: 85; easing.type: Easing.OutQuad } }
            Behavior on opacity { enabled: topRow.sty.allowAnims; NumberAnimation { duration: 120 } }
        }

        // Внешняя орбита с маркерами (вращается по часовой)
        Item {
            anchors.fill: parent
            RotationAnimator on rotation {
                running: topRow.mediaRoot.isPlaying && topRow.mediaRoot.isCurrentTab && topRow.sty.allowAnims
                from: 0; to: 360; duration: 7500; loops: Animation.Infinite
            }

            Repeater {
                model: 6
                delegate: Item {
                    required property int index
                    anchors.fill: parent
                    rotation: index * 60
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.top: parent.top
                        anchors.topMargin: 1.5
                        width: 2.8
                        height: 1.5
                        radius: 0.75
                        scale: topRow.mediaRoot.isPlaying ? 1.25 : 0.72
                        color: topRow.mediaRoot.isPlaying ? topRow.sty.accent : topRow.sty.matrixOff
                        Behavior on scale { enabled: topRow.sty.allowAnims; NumberAnimation { duration: 220; easing.type: Easing.OutQuint } }
                    }
                }
            }
        }

        // Внутренняя встречная орбита (вращается против часовой)
        Item {
            anchors.fill: parent
            anchors.margins: 4
            RotationAnimator on rotation {
                running: topRow.mediaRoot.isPlaying && topRow.mediaRoot.isCurrentTab && topRow.sty.allowAnims
                from: 360; to: 0; duration: 5200; loops: Animation.Infinite
            }

            Repeater {
                model: 4
                delegate: Item {
                    required property int index
                    anchors.fill: parent
                    rotation: index * 90 + 45
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.top: parent.top
                        width: 1.6
                        height: 1.6
                        radius: 0.8
                        color: topRow.sty.textDim
                        opacity: topRow.mediaRoot.isPlaying ? 0.75 : 0.25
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
                strokeColor: topRow.sty.matrixOff
                fillColor: "transparent"
                PathAngleArc { centerX: 22; centerY: 22; radiusX: 17; radiusY: 17; startAngle: -90; sweepAngle: 360 }
            }

            ShapePath {
                strokeWidth: 2.0
                strokeColor: topRow.sty.accent
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                PathAngleArc {
                    centerX: 22; centerY: 22; radiusX: 17; radiusY: 17
                    startAngle: -90; sweepAngle: topRow.mediaRoot.playbackProgress * 360
                }
            }
        }

        // Центральная капсула с живым 5-полосным спектром (статичная model: 5 + GPU Scale)
        Rectangle {
            width: 28
            height: 28
            radius: 14
            anchors.centerIn: parent
            color: topRow.sty.card
            border.width: 1
            border.color: topRow.mediaRoot.isPlaying ? topRow.sty.accent : topRow.sty.border
            Behavior on border.color { enabled: topRow.sty.allowAnims; ColorAnimation { duration: topRow.mediaRoot.animSmooth } }

            Row {
                anchors.centerIn: parent
                spacing: 2
                height: 14

                Repeater {
                    model: 5
                    delegate: Rectangle {
                        id: specBar
                        required property int index
                        readonly property real bandVal: index === 0 ? topRow.mediaRoot.highEnergy * 0.85
                                                      : (index === 1 ? topRow.mediaRoot.midEnergy
                                                      : (index === 2 ? topRow.mediaRoot.bassEnergy
                                                      : (index === 3 ? topRow.mediaRoot.midEnergy * 0.95
                                                      : topRow.mediaRoot.highEnergy * 0.80)))
                        anchors.verticalCenter: parent.verticalCenter
                        width: 2.0
                        height: 14
                        radius: 1.0
                        color: index === 2 ? topRow.sty.text : topRow.sty.accent
                        transform: Scale {
                            origin.y: 7
                            yScale: topRow.mediaRoot.isPlaying
                                    ? Math.max(0.25, Math.min(1.0, specBar.bandVal))
                                    : (specBar.index === 2 ? 0.5 : 0.25)
                            Behavior on yScale { enabled: topRow.sty.allowAnims; NumberAnimation { duration: 75; easing.type: Easing.OutQuad } }
                        }
                    }
                }
            }
        }

        HoverHandler { id: coreHover; enabled: topRow.mediaRoot.isCurrentTab }
        MouseArea {
            id: coreMouse
            anchors.fill: parent
            hoverEnabled: false
            cursorShape: Qt.PointingHandCursor
            onClicked: topRow.mediaRoot.togglePlaySmooth()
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
            target: topRow.mediaRoot
            function onTrackTitleChanged(): void {
                if (topRow.sty.allowAnims) {
                    trackSwitchAnim.restart();
                } else {
                    metaBox.slideOffset = 0;
                    metaBox.slideAlpha = 1.0;
                }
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
                visible: topRow.mediaRoot.isPlaying && !Theme.uiPerfMode
                anchors.fill: parent
                anchors.leftMargin: 0.7
                anchors.topMargin: -0.5
                elide: Text.ElideRight
                text: topRow.mediaRoot.trackTitle
                textFormat: Text.PlainText
                font.family: topRow.sty.fontMono
                font.pixelSize: 11
                font.bold: true
                color: Qt.alpha(topRow.sty.accent, 0.34)
            }
            Text {
                id: titleCore
                anchors.fill: parent
                elide: Text.ElideRight
                text: topRow.mediaRoot.trackTitle
                textFormat: Text.PlainText
                font.family: topRow.sty.fontMono
                font.pixelSize: 11
                font.bold: true
                color: topRow.sty.text
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: topRow.mediaRoot.gridGap
            opacity: metaBox.slideAlpha
            transform: Translate { x: metaBox.slideOffset * 0.6 }

            Text {
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: topRow.mediaRoot.trackArtist
                textFormat: Text.PlainText
                font.family: topRow.sty.fontMono
                font.pixelSize: 8
                color: topRow.sty.textDim
            }

            Rectangle {
                visible: topRow.mediaRoot.currentPlayerName !== ""
                Layout.preferredHeight: 15
                Layout.preferredWidth: plTxt.implicitWidth + 8
                radius: topRow.sty.rad(4)
                color: topRow.sty.card
                border.width: 1
                border.color: topRow.mediaRoot.availablePlayers.length > 1 ? topRow.sty.accent : topRow.sty.border

                Text {
                    id: plTxt
                    anchors.centerIn: parent
                    text: topRow.mediaRoot.currentPlayerName.split(".")[0].toUpperCase()
                    textFormat: Text.PlainText
                    font.family: topRow.sty.fontMono; font.pixelSize: 7; font.bold: true
                    color: topRow.sty.accent
                }

                WheelHandler {
                    enabled: topRow.mediaRoot.isCurrentTab
                    onWheel: topRow.mediaRoot.cyclePlayer()
                }
                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: false
                    cursorShape: Qt.PointingHandCursor
                    onClicked: topRow.mediaRoot.cyclePlayer()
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
            radius: topRow.sty.rad(5)
            color: topRow.mediaRoot.activeDrawer === "lyrics" ? topRow.sty.accent : topRow.sty.card
            border.width: 1
            border.color: (topRow.mediaRoot.activeDrawer === "lyrics" || topRow.mediaRoot.lyricLines.length > 0) ? topRow.sty.accent : topRow.sty.border
            scale: lyricsBtnMa.pressed ? 0.94 : 1.0

            Behavior on color { enabled: topRow.sty.allowAnims; ColorAnimation { duration: topRow.mediaRoot.animFast } }
            Behavior on scale { enabled: topRow.sty.allowAnims; NumberAnimation { duration: topRow.mediaRoot.animFast; easing.type: Easing.OutQuint } }

            Row {
                anchors.centerIn: parent
                spacing: 3
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: topRow.mediaRoot.lyricLines.length > 0 || topRow.mediaRoot.lyricsProc.running
                    width: 4; height: 4; radius: 2
                    color: topRow.mediaRoot.activeDrawer === "lyrics"
                           ? topRow.sty.onAccent
                           : (topRow.mediaRoot.lyricsProc.running ? topRow.sty.warningSolid : topRow.sty.successSolid)
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "LYRICS"
                    textFormat: Text.PlainText
                    font.family: topRow.sty.fontMono; font.pixelSize: 7; font.bold: true
                    color: topRow.mediaRoot.activeDrawer === "lyrics" ? topRow.sty.onAccent : (topRow.mediaRoot.lyricLines.length > 0 ? topRow.sty.accent : topRow.sty.textDim)
                }
            }
            MouseArea {
                id: lyricsBtnMa
                anchors.fill: parent
                hoverEnabled: false
                cursorShape: Qt.PointingHandCursor
                onClicked: topRow.mediaRoot.activeDrawer = (topRow.mediaRoot.activeDrawer === "lyrics" ? "" : "lyrics")
            }
        }

        Rectangle {
            Layout.preferredHeight: 16
            Layout.preferredWidth: 50
            radius: topRow.sty.rad(5)
            color: topRow.mediaRoot.speedIdx > 0 ? topRow.sty.accent : topRow.sty.card
            border.width: 1
            border.color: topRow.mediaRoot.speedIdx > 0 ? topRow.sty.accent : topRow.sty.border
            scale: speedBtnMa.pressed ? 0.94 : 1.0

            Behavior on color { enabled: topRow.sty.allowAnims; ColorAnimation { duration: topRow.mediaRoot.animFast } }
            Behavior on scale { enabled: topRow.sty.allowAnims; NumberAnimation { duration: topRow.mediaRoot.animFast; easing.type: Easing.OutQuint } }

            Text {
                anchors.fill: parent
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                text: topRow.mediaRoot.playbackRate + "x"
                textFormat: Text.PlainText
                font.family: topRow.sty.fontMono; font.pixelSize: 7; font.bold: true
                color: topRow.mediaRoot.speedIdx > 0 ? topRow.sty.onAccent : topRow.sty.text
            }
            MouseArea {
                id: speedBtnMa
                anchors.fill: parent
                hoverEnabled: false
                cursorShape: Qt.PointingHandCursor
                onClicked: topRow.mediaRoot.cycleSpeed()
            }
        }
    }
}
