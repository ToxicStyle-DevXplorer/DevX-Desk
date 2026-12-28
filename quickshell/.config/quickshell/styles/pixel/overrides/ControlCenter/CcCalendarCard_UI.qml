pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts

Rectangle {
    id: calCard
    required property var cc
    readonly property real t: cc.shardT(0.16)
    readonly property var weekDayLetters: ["M", "T", "W", "T", "F", "S", "S"]
    readonly property string monthLabel: cc.monthNames[cc.viewMonth] + " " + cc.viewYear

    Layout.fillWidth: true
    Layout.preferredHeight: 162
    radius: cc.uiRadInner
    color: cc.uiCard
    border.width: 1
    border.color: (calHover.hovered || fractureFlash > 0.1) ? cc.uiAccent : cc.uiBorderDefault
    antialiasing: true

    property real fractureFlash: 0.0
    property real gridShiftX: 0.0
    property real todayPulseScale: 1.0
    property string copiedIso: ""

    opacity: t
    scale: 0.96 + 0.04 * t
    transform: Translate { x: (1.0 - calCard.t) * -10 }
    Behavior on border.color { enabled: !calCard.cc.perfMode; ColorAnimation { duration: calCard.cc.uiDur(140) } }

    function triggerGridShift(dir: int): void {
        if (!cc.uiFxEnabled) return;
        gridShiftX = dir * 14;
        gridShiftAnim.restart();
    }

    Connections {
        target: calCard.cc
        function onClipboardResonance(sourceId) {
            if (sourceId === "calendar" && calCard.cc.uiFxEnabled) fractureAnim.restart();
        }
        function onCalendarTodayPulse() {
            if (!calCard.cc.uiFxEnabled) return;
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
        duration: calCard.cc.uiDur(190)
        easing.type: Easing.OutCubic
    }

    SequentialAnimation {
        id: todayPulseAnim
        NumberAnimation { target: calCard; property: "todayPulseScale"; to: 1.26; duration: 85; easing.type: Easing.OutQuad }
        NumberAnimation { target: calCard; property: "todayPulseScale"; to: 1.0; duration: calCard.cc.uiDur(160); easing.type: calCard.cc.uiEaseEmph; easing.overshoot: 1.25 }
    }

    Timer {
        id: copiedCellTimer
        interval: 420
        onTriggered: calCard.copiedIso = ""
    }

    HoverHandler { id: calHover }

    // Instantiated ONLY once (for today's cell) instead of 35 times!
    Component {
        id: todayDiamondComp
        Rectangle {
            width: 15
            height: 15
            rotation: 45
            radius: 2
            scale: calCard.todayPulseScale
            color: calCard.cc.uiAccent
            border.width: 1
            border.color: "#ffffff"
            antialiasing: true

            Rectangle {
                anchors.fill: parent
                anchors.margins: -2.5
                radius: 3
                color: "transparent"
                border.width: 1.2
                border.color: calCard.cc.uiAccent
                opacity: 0.60
            }
            Rectangle {
                visible: !calCard.cc.perfMode
                anchors.fill: parent
                anchors.margins: -4.5
                radius: 4
                color: "transparent"
                border.width: 1
                border.color: "#05d9e8"
                opacity: 0.28
            }
        }
    }

    Rectangle {
        anchors.fill: parent
        anchors.margins: 1
        radius: Math.max(0, calCard.cc.uiRadInner - 1)
        color: "transparent"
        border.width: 1
        border.color: calCard.fractureFlash > 0.01
                      ? Qt.rgba(1, 1, 1, (calCard.cc.uiIsDark ? 0.06 : 0.25) + calCard.fractureFlash * 0.25)
                      : (calCard.cc.uiIsDark ? calCard.cc.cWhite06 : calCard.cc.cWhite25)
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
            GradientStop { position: 0.0; color: calCard.cc.cWhite35 }
            GradientStop { position: 1.0; color: "transparent" }
        }
    }

    Item {
        id: calFractures
        anchors.fill: parent
        visible: !calCard.cc.perfMode
        z: 2
        readonly property real fOp: Math.min(1.0, (calHover.hovered ? 0.85 : 0.26) + calCard.fractureFlash * 0.74)
        Rectangle { x: 3; y: 7; width: 10; height: 1; rotation: -45; color: calCard.cc.uiAccent; opacity: calFractures.fOp }
        Rectangle { anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.rightMargin: 3; anchors.bottomMargin: 7; width: 10; height: 1; rotation: -45; color: calCard.cc.uiAccent; opacity: calFractures.fOp }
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
                text: calCard.monthLabel
                textFormat: Text.PlainText
                font.family: calCard.cc.uiFontMono
                font.pixelSize: calCard.cc.fs10
                font.bold: true
                color: monthTitleMouse.containsMouse ? calCard.cc.uiAccent : calCard.cc.uiText

                MouseArea {
                    id: monthTitleMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: calCard.cc.goToday()
                }
            }

            Item { Layout.fillWidth: true }

            Rectangle {
                Layout.preferredWidth: 16
                Layout.preferredHeight: 16
                radius: calCard.cc.rad4
                color: prevMonthMouse.containsMouse ? calCard.cc.uiElevated : "transparent"
                scale: prevMonthMouse.pressed ? 0.93 : 1.0
                Behavior on scale { enabled: !calCard.cc.perfMode; NumberAnimation { duration: 90 } }

                Text {
                    anchors.fill: parent
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    text: "<"
                    textFormat: Text.PlainText
                    font.family: calCard.cc.uiFontMono
                    font.pixelSize: calCard.cc.fs11
                    font.bold: true
                    color: prevMonthMouse.containsMouse ? calCard.cc.uiAccent : calCard.cc.uiTextDim
                }
                MouseArea {
                    id: prevMonthMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        calCard.cc.prevMonth();
                        calCard.triggerGridShift(-1);
                    }
                }
            }

            Rectangle {
                Layout.preferredWidth: 16
                Layout.preferredHeight: 16
                radius: calCard.cc.rad4
                color: nextMonthMouse.containsMouse ? calCard.cc.uiElevated : "transparent"
                scale: nextMonthMouse.pressed ? 0.93 : 1.0
                Behavior on scale { enabled: !calCard.cc.perfMode; NumberAnimation { duration: 90 } }

                Text {
                    anchors.fill: parent
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    text: ">"
                    textFormat: Text.PlainText
                    font.family: calCard.cc.uiFontMono
                    font.pixelSize: calCard.cc.fs11
                    font.bold: true
                    color: nextMonthMouse.containsMouse ? calCard.cc.uiAccent : calCard.cc.uiTextDim
                }
                MouseArea {
                    id: nextMonthMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        calCard.cc.nextMonth();
                        calCard.triggerGridShift(1);
                    }
                }
            }
        }

        Grid {
            id: wkGrid
            Layout.fillWidth: true
            columns: 7
            Repeater {
                model: calCard.weekDayLetters
                delegate: Text {
                    required property string modelData
                    width: wkGrid.width / 7
                    height: 14
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    text: modelData
                    textFormat: Text.PlainText
                    font.family: calCard.cc.uiFontMono
                    font.pixelSize: calCard.cc.fs8
                    font.bold: true
                    color: calCard.cc.uiTextDim
                }
            }
        }

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: gridShiftAnim.running

            Item {
                anchors.fill: parent
                transform: Translate { x: calCard.gridShiftX }

                Grid {
                    id: daysGrid
                    anchors.fill: parent
                    columns: 7

                Repeater {
                    model: calCard.cc.calDays
                    delegate: Item {
                        id: dayCell
                        required property var modelData
                        width: daysGrid.width / 7
                        height: 20

                        readonly property bool isCopiedCell: calCard.copiedIso === modelData.iso
                        readonly property bool isToday: Boolean(modelData.today)

                        Loader {
                            anchors.centerIn: parent
                            active: dayCell.isToday
                            sourceComponent: todayDiamondComp
                        }

                        Rectangle {
                            anchors.centerIn: parent
                            visible: !dayCell.isToday && (dayMouse.containsMouse || dayCell.isCopiedCell)
                            width: 16
                            height: 16
                            rotation: dayCell.isCopiedCell ? 45 : 0
                            radius: dayCell.isCopiedCell ? 2 : calCard.cc.rad4
                            color: dayCell.isCopiedCell ? calCard.cc.cAccent35 : calCard.cc.uiElevated
                            border.width: 1
                            border.color: dayCell.isCopiedCell ? calCard.cc.uiAccent : calCard.cc.uiBorderDefault
                            antialiasing: dayCell.isCopiedCell
                        }

                        Text {
                            anchors.fill: parent
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            text: String(dayCell.modelData.day)
                            textFormat: Text.PlainText
                            font.family: calCard.cc.uiFontMono
                            font.pixelSize: calCard.cc.fs9
                            font.bold: dayCell.isToday || dayCell.isCopiedCell
                            color: dayCell.isToday
                                   ? calCard.cc.uiOnAccent
                                   : (dayCell.isCopiedCell
                                      ? calCard.cc.uiAccent
                                      : (dayCell.modelData.current ? calCard.cc.uiText : calCard.cc.uiMatrixOff))
                        }

                        MouseArea {
                            id: dayMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                calCard.copiedIso = dayCell.modelData.iso;
                                copiedCellTimer.restart();
                                calCard.cc.copyText(dayCell.modelData.iso, "DATE", "calendar");
                            }
                        }
                    }
                }
                }
            }
        }
    }
}
