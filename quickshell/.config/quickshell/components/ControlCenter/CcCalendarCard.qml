import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../../theme"
import "../../services"

Rectangle {
    id: calCard
    required property var cc
    readonly property real t: cc.shardT(0.16)

    Layout.fillWidth: true
    Layout.preferredHeight: 162
    radius: cc.uiRadInner
    color: cc.uiCard
    border.width: 1
    border.color: (calHover.hovered || fractureFlash > 0.1) ? cc.uiAccent : cc.uiBorderDefault
    clip: true
    antialiasing: true

    property real fractureFlash: 0.0
    property real gridShiftX: 0.0
    property real todayPulseScale: 1.0
    property string copiedIso: ""

    opacity: t
    scale: 0.96 + 0.04 * t
    transform: Translate { x: (1.0 - calCard.t) * -10 }
    Behavior on border.color { ColorAnimation { duration: cc.uiDur(140) } }

    function triggerGridShift(dir) {
        if (!cc.uiFxEnabled) return;
        gridShiftX = dir * 14;
        gridShiftAnim.restart();
    }

    Connections {
        target: cc
        function onClipboardResonance(sourceId) {
            if (sourceId === "calendar" && cc.uiFxEnabled) fractureAnim.restart();
        }
        function onCalendarTodayPulse() {
            if (!cc.uiFxEnabled) return;
            todayPulseAnim.restart();
            fractureAnim.restart();
        }
    }

    SequentialAnimation {
        id: fractureAnim
        NumberAnimation { target: calCard; property: "fractureFlash"; to: 1.0; duration: 55; easing.type: Easing.OutQuad }
        NumberAnimation { target: calCard; property: "fractureFlash"; to: 0.0; duration: 170; easing.type: Easing.InQuad }
    }

    NumberAnimation {
        id: gridShiftAnim
        target: calCard
        property: "gridShiftX"
        to: 0.0
        duration: cc.uiDur(190)
        easing.type: Easing.OutCubic
    }

    SequentialAnimation {
        id: todayPulseAnim
        NumberAnimation { target: calCard; property: "todayPulseScale"; to: 1.26; duration: 85; easing.type: Easing.OutQuad }
        NumberAnimation { target: calCard; property: "todayPulseScale"; to: 1.0; duration: cc.uiDur(160); easing.type: cc.uiEaseEmph; easing.overshoot: 1.25 }
    }

    Timer {
        id: copiedCellTimer
        interval: 420
        onTriggered: calCard.copiedIso = ""
    }

    HoverHandler { id: calHover }

    Rectangle {
        anchors.fill: parent
        anchors.margins: 1
        radius: Math.max(0, cc.uiRadInner - 1)
        color: "transparent"
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, (cc.uiIsDark ? 0.06 : 0.25) + calCard.fractureFlash * 0.25)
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
        readonly property real fOp: Math.min(1.0, (calHover.hovered ? 0.85 : 0.26) + calCard.fractureFlash * 0.74)
        Rectangle { x: 3; y: 7; width: 10; height: 1; rotation: -45; color: cc.uiAccent; opacity: parent.fOp }
        Rectangle { anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.rightMargin: 3; anchors.bottomMargin: 7; width: 10; height: 1; rotation: -45; color: cc.uiAccent; opacity: parent.fOp }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 10
        spacing: 5
        z: 4

        RowLayout {
            Layout.fillWidth: true
            spacing: 4

            Text {
                text: cc.monthNames[cc.viewMonth] + " " + cc.viewYear
                font.family: cc.uiFontMono
                font.pixelSize: cc.uiFs(10)
                font.bold: true
                color: monthTitleMouse.containsMouse ? cc.uiAccent : cc.uiText

                MouseArea {
                    id: monthTitleMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: cc.goToday()
                }
            }

            Item { Layout.fillWidth: true }

            Rectangle {
                width: 16
                height: 16
                radius: cc.uiRad(4)
                color: prevMonthMouse.containsMouse ? cc.uiElevated : "transparent"
                scale: prevMonthMouse.pressed ? 0.93 : 1.0
                Behavior on scale { NumberAnimation { duration: 90 } }

                Text {
                    anchors.centerIn: parent
                    text: "<"
                    font.family: cc.uiFontMono
                    font.pixelSize: cc.uiFs(11)
                    font.bold: true
                    color: prevMonthMouse.containsMouse ? cc.uiAccent : cc.uiTextDim
                }
                MouseArea {
                    id: prevMonthMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        cc.prevMonth();
                        calCard.triggerGridShift(-1);
                    }
                }
            }

            Rectangle {
                width: 16
                height: 16
                radius: cc.uiRad(4)
                color: nextMonthMouse.containsMouse ? cc.uiElevated : "transparent"
                scale: nextMonthMouse.pressed ? 0.93 : 1.0
                Behavior on scale { NumberAnimation { duration: 90 } }

                Text {
                    anchors.centerIn: parent
                    text: ">"
                    font.family: cc.uiFontMono
                    font.pixelSize: cc.uiFs(11)
                    font.bold: true
                    color: nextMonthMouse.containsMouse ? cc.uiAccent : cc.uiTextDim
                }
                MouseArea {
                    id: nextMonthMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        cc.nextMonth();
                        calCard.triggerGridShift(1);
                    }
                }
            }
        }

        Grid {
            Layout.fillWidth: true
            columns: 7
            Repeater {
                model: ["M", "T", "W", "T", "F", "S", "S"]
                delegate: Item {
                    width: parent.width / 7
                    height: 14
                    Text {
                        anchors.centerIn: parent
                        text: modelData
                        font.family: cc.uiFontMono
                        font.pixelSize: cc.uiFs(8)
                        font.bold: true
                        color: cc.uiTextDim
                    }
                }
            }
        }

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true

            Grid {
                anchors.fill: parent
                columns: 7
                transform: Translate { x: calCard.gridShiftX }

                Repeater {
                    model: cc.calDays
                    delegate: Item {
                        required property var modelData
                        width: parent.width / 7
                        height: 20

                        readonly property bool isCopiedCell: calCard.copiedIso === modelData.iso

                        Rectangle {
                            anchors.centerIn: parent
                            visible: modelData.today
                            width: 15
                            height: 15
                            rotation: 45
                            radius: 2
                            scale: calCard.todayPulseScale
                            color: cc.uiAccent
                            border.width: 1
                            border.color: "#ffffff"
                            antialiasing: true

                            Rectangle {
                                anchors.fill: parent
                                anchors.margins: -2.5
                                radius: 3
                                color: "transparent"
                                border.width: 1.2
                                border.color: cc.uiAccent
                                opacity: 0.60
                            }
                            Rectangle {
                                visible: !cc.perfMode
                                anchors.fill: parent
                                anchors.margins: -4.5
                                radius: 4
                                color: "transparent"
                                border.width: 1
                                border.color: "#05d9e8"
                                opacity: 0.28
                            }
                        }

                        Rectangle {
                            anchors.centerIn: parent
                            visible: !modelData.today && (dayMouse.containsMouse || isCopiedCell)
                            width: 16
                            height: 16
                            rotation: isCopiedCell ? 45 : 0
                            radius: isCopiedCell ? 2 : cc.uiRad(4)
                            color: isCopiedCell ? Qt.alpha(cc.uiAccent, 0.35) : cc.uiElevated
                            border.width: 1
                            border.color: isCopiedCell ? cc.uiAccent : cc.uiBorderDefault
                            antialiasing: true
                        }

                        Text {
                            anchors.centerIn: parent
                            text: modelData.day
                            font.family: cc.uiFontMono
                            font.pixelSize: cc.uiFs(9)
                            font.bold: modelData.today || isCopiedCell
                            color: modelData.today
                                   ? cc.uiOnAccent
                                   : (isCopiedCell
                                      ? cc.uiAccent
                                      : (modelData.current ? cc.uiText : cc.uiMatrixOff))
                        }

                        MouseArea {
                            id: dayMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                calCard.copiedIso = modelData.iso;
                                copiedCellTimer.restart();
                                cc.copyText(modelData.iso, "DATE", "calendar");
                            }
                        }
                    }
                }
            }
        }
    }
}