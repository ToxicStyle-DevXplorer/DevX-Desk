pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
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
    antialiasing: true

    property real fractureFlash: 0.0
    property real flipScale: 1.0
    property real flipY: 0.0

    opacity: t
    scale: 0.96 + 0.04 * t
    transform: Translate { x: (1.0 - clockCard.t) * -10 }
    Behavior on border.color { enabled: !clockCard.cc.perfMode; ColorAnimation { duration: clockCard.cc.uiDur(140) } }

    function triggerFractureFlip(): void {
        if (!cc.uiFxEnabled) return;
        fractureAnim.restart();
        flipAnim.restart();
    }

    Connections {
        target: clockCard.cc
        function onClipboardResonance(sourceId) {
            if (sourceId === "clock" && clockCard.cc.uiFxEnabled) fractureAnim.restart();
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
            NumberAnimation { target: clockCard; property: "flipScale"; to: 1.0; duration: clockCard.cc.uiDur(140); easing.type: clockCard.cc.uiEaseEmph; easing.overshoot: 1.2 }
            NumberAnimation { target: clockCard; property: "flipY"; to: 0.0; duration: clockCard.cc.uiDur(140); easing.type: Easing.OutCubic }
        }
    }

    HoverHandler { id: clockHover }

    Rectangle {
        anchors.fill: parent
        anchors.margins: 1
        radius: Math.max(0, clockCard.cc.uiRadInner - 1)
        color: "transparent"
        border.width: 1
        border.color: clockCard.fractureFlash > 0.01
                      ? Qt.rgba(1, 1, 1, (clockCard.cc.uiIsDark ? 0.06 : 0.25) + clockCard.fractureFlash * 0.25)
                      : (clockCard.cc.uiIsDark ? clockCard.cc.cWhite06 : clockCard.cc.cWhite25)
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
            GradientStop { position: 0.0; color: clockCard.cc.cWhite35 }
            GradientStop { position: 1.0; color: "transparent" }
        }
    }

    Item {
        id: clockFractures
        anchors.fill: parent
        visible: !clockCard.cc.perfMode
        z: 2
        readonly property real fOp: Math.min(1.0, (clockHover.hovered ? 0.85 : 0.26) + clockCard.fractureFlash * 0.74)
        Rectangle { x: 3; y: 7; width: 10; height: 1; rotation: -45; color: clockCard.cc.uiAccent; opacity: clockFractures.fOp }
        Rectangle { anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.rightMargin: 3; anchors.bottomMargin: 7; width: 10; height: 1; rotation: -45; color: clockCard.cc.uiAccent; opacity: clockFractures.fOp }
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
            radius: clockCard.cc.rad5
            color: prevStyleMouse.containsMouse ? clockCard.cc.uiBg : clockCard.cc.uiElevated
            border.width: 1
            border.color: prevStyleMouse.containsMouse ? clockCard.cc.uiAccent : clockCard.cc.uiBorderDefault
            scale: prevStyleMouse.pressed ? 0.93 : 1.0
            Behavior on scale { enabled: !clockCard.cc.perfMode; NumberAnimation { duration: 90 } }

            Text {
                anchors.fill: parent
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                text: "<"
                textFormat: Text.PlainText
                font.family: clockCard.cc.uiFontMono
                font.pixelSize: clockCard.cc.fs9
                font.bold: true
                color: prevStyleMouse.containsMouse ? clockCard.cc.uiAccent : clockCard.cc.uiTextDim
            }
            MouseArea {
                id: prevStyleMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    clockCard.cc.clockStyleIndex = (clockCard.cc.clockStyleIndex - 1 + clockCard.cc.clockStyles.length) % clockCard.cc.clockStyles.length;
                    clockCard.triggerFractureFlip();
                }
            }
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: clockCard.cc.clockStyles[clockCard.cc.clockStyleIndex]
            textFormat: Text.PlainText
            font.family: clockCard.cc.uiFontMono
            font.pixelSize: clockCard.cc.fs7
            font.bold: true
            color: clockCard.fractureFlash > 0.2 ? clockCard.cc.uiAccent : clockCard.cc.uiTextDim
        }

        Rectangle {
            width: 16
            height: 16
            radius: clockCard.cc.rad5
            color: nextStyleMouse.containsMouse ? clockCard.cc.uiBg : clockCard.cc.uiElevated
            border.width: 1
            border.color: nextStyleMouse.containsMouse ? clockCard.cc.uiAccent : clockCard.cc.uiBorderDefault
            scale: nextStyleMouse.pressed ? 0.93 : 1.0
            Behavior on scale { enabled: !clockCard.cc.perfMode; NumberAnimation { duration: 90 } }

            Text {
                anchors.fill: parent
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                text: ">"
                textFormat: Text.PlainText
                font.family: clockCard.cc.uiFontMono
                font.pixelSize: clockCard.cc.fs9
                font.bold: true
                color: nextStyleMouse.containsMouse ? clockCard.cc.uiAccent : clockCard.cc.uiTextDim
            }
            MouseArea {
                id: nextStyleMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    clockCard.cc.clockStyleIndex = (clockCard.cc.clockStyleIndex + 1) % clockCard.cc.clockStyles.length;
                    clockCard.triggerFractureFlip();
                }
            }
        }
    }

    // 4 lazy clock style components (only 1 instantiated at a time!)
    Component {
        id: modernClockComp
        Item {
            id: modernClockItem
            readonly property real rgbOff: (clockCard.cc.chromaSplit * 2.8) + (clockCard.fractureFlash * 2.2) + 0.6

            // Chromatic RGB echo
            Row {
                visible: !clockCard.cc.perfMode
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4
                opacity: 0.24 + clockCard.cc.chromaSplit * 0.45 + clockCard.fractureFlash * 0.35
                transform: Translate { x: -modernClockItem.rgbOff }
                Text { text: clockCard.cc.timeHH; textFormat: Text.PlainText; font.family: clockCard.cc.uiFontDisplay; font.pixelSize: clockCard.cc.fs27; font.bold: true; color: "#ff2a6d" }
                Text { anchors.verticalCenter: parent.verticalCenter; text: ":"; textFormat: Text.PlainText; font.family: clockCard.cc.uiFontDisplay; font.pixelSize: clockCard.cc.fs23; font.bold: true; color: "#ff2a6d"; opacity: clockCard.cc.timeSecEven ? 1.0 : 0.45 }
                Text { text: clockCard.cc.timeMM; textFormat: Text.PlainText; font.family: clockCard.cc.uiFontDisplay; font.pixelSize: clockCard.cc.fs27; font.weight: Font.Medium; color: "#ff2a6d" }
            }
            Row {
                visible: !clockCard.cc.perfMode
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4
                opacity: 0.24 + clockCard.cc.chromaSplit * 0.45 + clockCard.fractureFlash * 0.35
                transform: Translate { x: modernClockItem.rgbOff }
                Text { text: clockCard.cc.timeHH; textFormat: Text.PlainText; font.family: clockCard.cc.uiFontDisplay; font.pixelSize: clockCard.cc.fs27; font.bold: true; color: "#05d9e8" }
                Text { anchors.verticalCenter: parent.verticalCenter; text: ":"; textFormat: Text.PlainText; font.family: clockCard.cc.uiFontDisplay; font.pixelSize: clockCard.cc.fs23; font.bold: true; color: "#05d9e8"; opacity: clockCard.cc.timeSecEven ? 1.0 : 0.45 }
                Text { text: clockCard.cc.timeMM; textFormat: Text.PlainText; font.family: clockCard.cc.uiFontDisplay; font.pixelSize: clockCard.cc.fs27; font.weight: Font.Medium; color: "#05d9e8" }
            }

            Row {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4

                Text {
                    text: clockCard.cc.timeHH
                    textFormat: Text.PlainText
                    font.family: clockCard.cc.uiFontDisplay
                    font.pixelSize: clockCard.cc.fs27
                    font.bold: true
                    color: clockCard.cc.uiText
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: ":"
                    textFormat: Text.PlainText
                    font.family: clockCard.cc.uiFontDisplay
                    font.pixelSize: clockCard.cc.fs23
                    font.bold: true
                    color: clockCard.cc.uiAccent
                    opacity: clockCard.cc.timeSecEven ? 1.0 : 0.35
                    Behavior on opacity { enabled: !clockCard.cc.perfMode; NumberAnimation { duration: 160 } }
                }

                Text {
                    text: clockCard.cc.timeMM
                    textFormat: Text.PlainText
                    font.family: clockCard.cc.uiFontDisplay
                    font.pixelSize: clockCard.cc.fs27
                    font.weight: Font.Medium
                    color: clockCard.cc.uiText
                }

                Rectangle {
                    anchors.top: parent.top
                    anchors.topMargin: 4
                    width: 24
                    height: 15
                    radius: clockCard.cc.rad5
                    color: clockCard.cc.cAccent20
                    border.width: 1
                    border.color: clockCard.cc.uiAccent

                    Text {
                        anchors.fill: parent
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        text: clockCard.cc.timeSS
                        textFormat: Text.PlainText
                        font.family: clockCard.cc.uiFontMono
                        font.pixelSize: clockCard.cc.fs9
                        font.bold: true
                        color: clockCard.cc.uiAccent
                    }
                }
            }

            Rectangle {
                anchors.left: parent.left
                anchors.bottom: parent.bottom
                width: 128
                height: 2.5
                radius: 1.5
                color: clockCard.cc.uiElevated

                Rectangle {
                    width: parent.width * clockCard.cc.timeSecRatio
                    height: parent.height
                    radius: 1.5
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: "#ff2a6d" }
                        GradientStop { position: 0.55; color: clockCard.cc.uiAccent }
                        GradientStop { position: 1.0; color: "#05d9e8" }
                    }
                    Behavior on width { enabled: !clockCard.cc.perfMode; NumberAnimation { duration: clockCard.cc.uiDur(260); easing.type: Easing.OutCubic } }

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
    }

    Component {
        id: digitalClockComp
        Item {
            Rectangle {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                width: 138
                height: 32
                radius: clockCard.cc.rad6
                color: clockCard.cc.uiBg
                border.width: 1
                border.color: clockCard.cc.cAccent45

                Text {
                    anchors.left: parent.left
                    anchors.leftMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    text: "88:88"
                    textFormat: Text.PlainText
                    font.family: clockCard.cc.uiFontMono
                    font.pixelSize: 22
                    font.bold: true
                    color: clockCard.cc.uiMatrixOff
                    opacity: 0.45
                }

                Text {
                    anchors.left: parent.left
                    anchors.leftMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    text: clockCard.cc.timeHH + ":" + clockCard.cc.timeMM
                    textFormat: Text.PlainText
                    font.family: clockCard.cc.uiFontMono
                    font.pixelSize: 22
                    font.bold: true
                    color: clockCard.cc.uiText
                }

                Text {
                    anchors.right: parent.right
                    anchors.rightMargin: 7
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 5
                    text: clockCard.cc.timeSS
                    textFormat: Text.PlainText
                    font.family: clockCard.cc.uiFontMono
                    font.pixelSize: 11
                    font.bold: true
                    color: clockCard.cc.uiAccent
                }
            }
        }
    }

    Component {
        id: pixelClockComp
        Item {
            Row {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                spacing: 5

                Rectangle {
                    width: 44
                    height: 30
                    radius: 3
                    color: clockCard.cc.uiElevated
                    border.width: 1
                    border.color: clockCard.cc.uiBorderActive
                    Text {
                        anchors.fill: parent
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        text: clockCard.cc.timeHH
                        textFormat: Text.PlainText
                        font.family: clockCard.cc.uiFontMono
                        font.pixelSize: 21
                        font.bold: true
                        font.letterSpacing: 1.5
                        color: clockCard.cc.uiText
                    }
                }

                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 5
                    Rectangle { width: 4; height: 4; rotation: 45; color: clockCard.cc.uiAccent }
                    Rectangle { width: 4; height: 4; rotation: 45; color: clockCard.cc.uiAccent }
                }

                Rectangle {
                    width: 44
                    height: 30
                    radius: 3
                    color: clockCard.cc.uiElevated
                    border.width: 1
                    border.color: clockCard.cc.uiBorderActive
                    Text {
                        anchors.fill: parent
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        text: clockCard.cc.timeMM
                        textFormat: Text.PlainText
                        font.family: clockCard.cc.uiFontMono
                        font.pixelSize: 21
                        font.bold: true
                        font.letterSpacing: 1.5
                        color: clockCard.cc.uiText
                    }
                }

                Rectangle {
                    width: 28
                    height: 30
                    radius: 3
                    color: clockCard.cc.cAccent18
                    border.width: 1
                    border.color: clockCard.cc.uiAccent
                    Text {
                        anchors.fill: parent
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        text: clockCard.cc.timeSS
                        textFormat: Text.PlainText
                        font.family: clockCard.cc.uiFontMono
                        font.pixelSize: 13
                        font.bold: true
                        color: clockCard.cc.uiAccent
                    }
                }
            }
        }
    }

    Component {
        id: defaultClockComp
        Row {
            spacing: 4

            Text {
                text: SystemState.cfgTime24h ? clockCard.cc.timeFull24 : clockCard.cc.timeFull12
                textFormat: Text.PlainText
                font.family: clockCard.cc.uiFontMono
                font.pixelSize: SystemState.cfgTime24h ? 26 : 20
                font.bold: true
                color: clockCard.cc.uiText
            }

            Item {
                width: 22
                height: 20
                Rectangle {
                    anchors.centerIn: parent
                    width: 20
                    height: 15
                    radius: 4
                    color: clockCard.cc.cAccent20
                }
                Text {
                    anchors.fill: parent
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    text: clockCard.cc.timeSS
                    textFormat: Text.PlainText
                    font.family: clockCard.cc.uiFontMono
                    font.pixelSize: 12
                    font.bold: true
                    color: clockCard.cc.uiAccent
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

            Loader {
                anchors.fill: parent
                sourceComponent: clockCard.cc.clockStyleIndex === 0 ? modernClockComp
                               : (clockCard.cc.clockStyleIndex === 1 ? digitalClockComp
                               : (clockCard.cc.clockStyleIndex === 2 ? pixelClockComp : defaultClockComp))
            }

            MouseArea {
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: 142
                hoverEnabled: false
                cursorShape: Qt.PointingHandCursor
                onClicked: clockCard.cc.copyText(Qt.formatDateTime(clockCard.cc.now, "yyyy-MM-dd HH:mm:ss"), "TIME", "clock")
            }
        }

        Text {
            text: clockCard.cc.dateFormatted
            textFormat: Text.PlainText
            font.family: clockCard.cc.uiFontDisplay
            font.pixelSize: clockCard.cc.fs11
            color: clockCard.cc.uiTextDim
        }

        Row {
            spacing: 8
            Text {
                text: "󰃭 Week " + clockCard.cc.weekNum
                textFormat: Text.PlainText
                font.family: clockCard.cc.uiFontMono
                font.pixelSize: clockCard.cc.fs9
                color: clockCard.cc.uiTextDim
            }
            Text {
                text: "󰥔 Day " + clockCard.cc.dayOfYearNum + "/365"
                textFormat: Text.PlainText
                font.family: clockCard.cc.uiFontMono
                font.pixelSize: clockCard.cc.fs9
                color: clockCard.cc.uiTextDim
            }
        }
    }
}
