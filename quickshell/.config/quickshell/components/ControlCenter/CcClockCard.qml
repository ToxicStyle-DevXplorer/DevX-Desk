import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../../theme"
import "../../services"

Rectangle {
    id: clockCard
    required property var cc
    readonly property real t: cc.shardT(0.06)

    Layout.fillWidth: true
    Layout.preferredHeight: 88
    radius: cc.uiRadInner
    color: cc.uiCard
    border.width: 1
    border.color: (clockHover.hovered || fractureFlash > 0.1) ? cc.uiAccent : cc.uiBorderDefault
    clip: true
    antialiasing: true

    property real fractureFlash: 0.0
    property real flipScale: 1.0
    property real flipY: 0.0

    opacity: t
    scale: 0.96 + 0.04 * t
    transform: Translate { x: (1.0 - clockCard.t) * -10 }
    Behavior on border.color { ColorAnimation { duration: cc.uiDur(140) } }

    function triggerFractureFlip() {
        if (!cc.uiFxEnabled) return;
        fractureAnim.restart();
        flipAnim.restart();
    }

    Connections {
        target: cc
        function onClipboardResonance(sourceId) {
            if (sourceId === "clock" && cc.uiFxEnabled) fractureAnim.restart();
        }
    }

    SequentialAnimation {
        id: fractureAnim
        NumberAnimation { target: clockCard; property: "fractureFlash"; to: 1.0; duration: 55; easing.type: Easing.OutQuad }
        NumberAnimation { target: clockCard; property: "fractureFlash"; to: 0.0; duration: 170; easing.type: Easing.InQuad }
    }

    SequentialAnimation {
        id: flipAnim
        ParallelAnimation {
            NumberAnimation { target: clockCard; property: "flipScale"; to: 0.93; duration: 50; easing.type: Easing.OutQuad }
            NumberAnimation { target: clockCard; property: "flipY"; to: 4.0; duration: 50; easing.type: Easing.OutQuad }
        }
        ParallelAnimation {
            NumberAnimation { target: clockCard; property: "flipScale"; to: 1.0; duration: cc.uiDur(140); easing.type: cc.uiEaseEmph; easing.overshoot: 1.2 }
            NumberAnimation { target: clockCard; property: "flipY"; to: 0.0; duration: cc.uiDur(140); easing.type: Easing.OutCubic }
        }
    }

    HoverHandler { id: clockHover }

    Rectangle {
        anchors.fill: parent
        anchors.margins: 1
        radius: Math.max(0, cc.uiRadInner - 1)
        color: "transparent"
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, (cc.uiIsDark ? 0.06 : 0.25) + clockCard.fractureFlash * 0.25)
        z: 1
    }
    Rectangle {
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.leftMargin: 8
        width: 56
        height: 1
        z: 2
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.35) }
            GradientStop { position: 1.0; color: "transparent" }
        }
    }

    Item {
        anchors.fill: parent
        visible: !cc.perfMode
        z: 2
        readonly property real fOp: Math.min(1.0, (clockHover.hovered ? 0.85 : 0.26) + clockCard.fractureFlash * 0.74)
        Rectangle { x: 3; y: 7; width: 10; height: 1; rotation: -45; color: cc.uiAccent; opacity: parent.fOp }
        Rectangle { anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.rightMargin: 3; anchors.bottomMargin: 7; width: 10; height: 1; rotation: -45; color: cc.uiAccent; opacity: parent.fOp }
    }

    // Переключатель стилей часов
    Row {
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.topMargin: 8
        anchors.rightMargin: 9
        spacing: 4
        z: 10

        Rectangle {
            width: 16
            height: 16
            radius: cc.uiRad(5)
            color: prevStyleMouse.containsMouse ? cc.uiBg : cc.uiElevated
            border.width: 1
            border.color: prevStyleMouse.containsMouse ? cc.uiAccent : cc.uiBorderDefault
            scale: prevStyleMouse.pressed ? 0.93 : 1.0
            Behavior on scale { NumberAnimation { duration: 90 } }

            Text {
                anchors.centerIn: parent
                text: "<"
                font.family: cc.uiFontMono
                font.pixelSize: cc.uiFs(9)
                font.bold: true
                color: prevStyleMouse.containsMouse ? cc.uiAccent : cc.uiTextDim
            }
            MouseArea {
                id: prevStyleMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    cc.clockStyleIndex = (cc.clockStyleIndex - 1 + cc.clockStyles.length) % cc.clockStyles.length;
                    clockCard.triggerFractureFlip();
                }
            }
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: cc.clockStyles[cc.clockStyleIndex]
            font.family: cc.uiFontMono
            font.pixelSize: cc.uiFs(7)
            font.bold: true
            color: clockCard.fractureFlash > 0.2 ? cc.uiAccent : cc.uiTextDim
        }

        Rectangle {
            width: 16
            height: 16
            radius: cc.uiRad(5)
            color: nextStyleMouse.containsMouse ? cc.uiBg : cc.uiElevated
            border.width: 1
            border.color: nextStyleMouse.containsMouse ? cc.uiAccent : cc.uiBorderDefault
            scale: nextStyleMouse.pressed ? 0.93 : 1.0
            Behavior on scale { NumberAnimation { duration: 90 } }

            Text {
                anchors.centerIn: parent
                text: ">"
                font.family: cc.uiFontMono
                font.pixelSize: cc.uiFs(9)
                font.bold: true
                color: nextStyleMouse.containsMouse ? cc.uiAccent : cc.uiTextDim
            }
            MouseArea {
                id: nextStyleMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    cc.clockStyleIndex = (cc.clockStyleIndex + 1) % cc.clockStyles.length;
                    clockCard.triggerFractureFlip();
                }
            }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 10
        spacing: 3
        z: 5

        Item {
            id: timeBlockHost
            Layout.fillWidth: true
            Layout.preferredHeight: 38
            scale: clockCard.flipScale
            transform: Translate { y: clockCard.flipY }

            // СТИЛЬ 0: MODERN
            Item {
                id: modernClockItem
                visible: cc.clockStyleIndex === 0
                anchors.fill: parent

                readonly property real rgbOff: (cc.chromaSplit * 2.8) + (clockCard.fractureFlash * 2.2) + 0.6

                // Chromatic RGB echo (TikTok-edit split на часах)
                Row {
                    visible: !cc.perfMode
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4
                    opacity: 0.24 + cc.chromaSplit * 0.45 + clockCard.fractureFlash * 0.35
                    transform: Translate { x: -modernClockItem.rgbOff }
                    Text { text: Qt.formatTime(cc.now, SystemState.cfgTime24h ? "HH" : "hh"); font.family: cc.uiFontDisplay; font.pixelSize: cc.uiFs(27); font.bold: true; color: "#ff2a6d" }
                    Text { anchors.verticalCenter: parent.verticalCenter; text: ":"; font.family: cc.uiFontDisplay; font.pixelSize: cc.uiFs(23); font.bold: true; color: "#ff2a6d"; opacity: (cc.now.getSeconds() % 2 === 0) ? 1.0 : 0.45 }
                    Text { text: Qt.formatTime(cc.now, "mm"); font.family: cc.uiFontDisplay; font.pixelSize: cc.uiFs(27); font.weight: Font.Medium; color: "#ff2a6d" }
                }
                Row {
                    visible: !cc.perfMode
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4
                    opacity: 0.24 + cc.chromaSplit * 0.45 + clockCard.fractureFlash * 0.35
                    transform: Translate { x: modernClockItem.rgbOff }
                    Text { text: Qt.formatTime(cc.now, SystemState.cfgTime24h ? "HH" : "hh"); font.family: cc.uiFontDisplay; font.pixelSize: cc.uiFs(27); font.bold: true; color: "#05d9e8" }
                    Text { anchors.verticalCenter: parent.verticalCenter; text: ":"; font.family: cc.uiFontDisplay; font.pixelSize: cc.uiFs(23); font.bold: true; color: "#05d9e8"; opacity: (cc.now.getSeconds() % 2 === 0) ? 1.0 : 0.45 }
                    Text { text: Qt.formatTime(cc.now, "mm"); font.family: cc.uiFontDisplay; font.pixelSize: cc.uiFs(27); font.weight: Font.Medium; color: "#05d9e8" }
                }

                Row {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4

                    Text {
                        text: Qt.formatTime(cc.now, SystemState.cfgTime24h ? "HH" : "hh")
                        font.family: cc.uiFontDisplay
                        font.pixelSize: cc.uiFs(27)
                        font.bold: true
                        color: cc.uiText
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: ":"
                        font.family: cc.uiFontDisplay
                        font.pixelSize: cc.uiFs(23)
                        font.bold: true
                        color: cc.uiAccent
                        opacity: (cc.now.getSeconds() % 2 === 0) ? 1.0 : 0.35
                        Behavior on opacity { NumberAnimation { duration: 160 } }
                    }

                    Text {
                        text: Qt.formatTime(cc.now, "mm")
                        font.family: cc.uiFontDisplay
                        font.pixelSize: cc.uiFs(27)
                        font.weight: Font.Medium
                        color: cc.uiText
                    }

                    Rectangle {
                        anchors.top: parent.top
                        anchors.topMargin: 4
                        width: 24
                        height: 15
                        radius: cc.uiRad(5)
                        color: Qt.alpha(cc.uiAccent, 0.20)
                        border.width: 1
                        border.color: cc.uiAccent

                        Text {
                            anchors.centerIn: parent
                            text: Qt.formatTime(cc.now, "ss")
                            font.family: cc.uiFontMono
                            font.pixelSize: cc.uiFs(9)
                            font.bold: true
                            color: cc.uiAccent
                        }
                    }
                }

                Rectangle {
                    anchors.left: parent.left
                    anchors.bottom: parent.bottom
                    width: 128
                    height: 2.5
                    radius: 1.5
                    color: cc.uiElevated

                    Rectangle {
                        id: secProgFill
                        width: parent.width * (cc.now.getSeconds() / 59.0)
                        height: parent.height
                        radius: 1.5
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0.0; color: "#ff2a6d" }
                            GradientStop { position: 0.55; color: cc.uiAccent }
                            GradientStop { position: 1.0; color: "#05d9e8" }
                        }
                        Behavior on width { NumberAnimation { duration: cc.uiDur(260); easing.type: Easing.OutCubic } }

                        Rectangle {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            width: 4
                            height: 4
                            radius: 2
                            color: "#ffffff"
                        }
                    }
                }
            }

            // СТИЛЬ 1: DIGITAL
            Item {
                visible: cc.clockStyleIndex === 1
                anchors.fill: parent

                Rectangle {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    width: 138
                    height: 32
                    radius: cc.uiRad(6)
                    color: cc.uiBg
                    border.width: 1
                    border.color: Qt.alpha(cc.uiAccent, 0.45)

                    Text {
                        anchors.left: parent.left
                        anchors.leftMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        text: "88:88"
                        font.family: cc.uiFontMono
                        font.pixelSize: 22
                        font.bold: true
                        color: cc.uiMatrixOff
                        opacity: 0.45
                    }

                    Text {
                        anchors.left: parent.left
                        anchors.leftMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        text: Qt.formatTime(cc.now, SystemState.cfgTime24h ? "HH:mm" : "hh:mm")
                        font.family: cc.uiFontMono
                        font.pixelSize: 22
                        font.bold: true
                        color: cc.uiText
                    }

                    Text {
                        anchors.right: parent.right
                        anchors.rightMargin: 7
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 5
                        text: Qt.formatTime(cc.now, "ss")
                        font.family: cc.uiFontMono
                        font.pixelSize: 11
                        font.bold: true
                        color: cc.uiAccent
                    }
                }
            }

            // СТИЛЬ 2: PIXEL
            Item {
                visible: cc.clockStyleIndex === 2
                anchors.fill: parent

                Row {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 5

                    Rectangle {
                        width: 44
                        height: 30
                        radius: 3
                        color: cc.uiElevated
                        border.width: 1
                        border.color: cc.uiBorderActive
                        Text {
                            anchors.centerIn: parent
                            text: Qt.formatTime(cc.now, SystemState.cfgTime24h ? "HH" : "hh")
                            font.family: cc.uiFontMono
                            font.pixelSize: 21
                            font.bold: true
                            font.letterSpacing: 1.5
                            color: cc.uiText
                        }
                    }

                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 5
                        Rectangle { width: 4; height: 4; rotation: 45; color: cc.uiAccent }
                        Rectangle { width: 4; height: 4; rotation: 45; color: cc.uiAccent }
                    }

                    Rectangle {
                        width: 44
                        height: 30
                        radius: 3
                        color: cc.uiElevated
                        border.width: 1
                        border.color: cc.uiBorderActive
                        Text {
                            anchors.centerIn: parent
                            text: Qt.formatTime(cc.now, "mm")
                            font.family: cc.uiFontMono
                            font.pixelSize: 21
                            font.bold: true
                            font.letterSpacing: 1.5
                            color: cc.uiText
                        }
                    }

                    Rectangle {
                        width: 28
                        height: 30
                        radius: 3
                        color: Qt.alpha(cc.uiAccent, 0.18)
                        border.width: 1
                        border.color: cc.uiAccent
                        Text {
                            anchors.centerIn: parent
                            text: Qt.formatTime(cc.now, "ss")
                            font.family: cc.uiFontMono
                            font.pixelSize: 13
                            font.bold: true
                            color: cc.uiAccent
                        }
                    }
                }
            }

            // СТИЛЬ 3: DEFAULT
            Row {
                visible: cc.clockStyleIndex === 3
                anchors.fill: parent
                spacing: 4

                Text {
                    text: Qt.formatTime(cc.now, SystemState.cfgTime24h ? "HH:mm" : "hh:mm AP")
                    font.family: cc.uiFontMono
                    font.pixelSize: SystemState.cfgTime24h ? 26 : 20
                    font.bold: true
                    color: cc.uiText
                }

                Item {
                    width: 22
                    height: 20
                    Rectangle {
                        anchors.centerIn: parent
                        width: 20
                        height: 15
                        radius: 4
                        color: cc.uiAccent
                        opacity: 0.2
                    }
                    Text {
                        anchors.centerIn: parent
                        text: Qt.formatTime(cc.now, "ss")
                        font.family: cc.uiFontMono
                        font.pixelSize: 12
                        font.bold: true
                        color: cc.uiAccent
                    }
                }
            }

            MouseArea {
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: 142
                cursorShape: Qt.PointingHandCursor
                onClicked: cc.copyText(Qt.formatDateTime(cc.now, "yyyy-MM-dd HH:mm:ss"), "TIME", "clock")
            }
        }

        Text {
            text: cc.dayNames[cc.now.getDay()] + ", " +
                  cc.now.getDate() + " " + cc.monthNames[cc.now.getMonth()]
            font.family: cc.uiFontDisplay
            font.pixelSize: cc.uiFs(11)
            color: cc.uiTextDim
        }

        Row {
            spacing: 8
            Text {
                text: "󰃭 Week " + cc.weekNumber(cc.now)
                font.family: cc.uiFontMono
                font.pixelSize: cc.uiFs(9)
                color: cc.uiTextDim
            }
            Text {
                text: "󰥔 Day " + cc.dayOfYear(cc.now) + "/365"
                font.family: cc.uiFontMono
                font.pixelSize: cc.uiFs(9)
                color: cc.uiTextDim
            }
        }
    }
}