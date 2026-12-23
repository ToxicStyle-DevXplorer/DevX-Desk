import QtQuick
import QtQuick.Layouts

ColumnLayout {
    id: timerView
    required property var power
    visible: power.centerTab === 2
    spacing: 0

    readonly property bool isTargetShutdown: power.timerTargetAction === "poweroff"

    // 1. Schedule mode row
    Item {
        Layout.fillWidth: true
        Layout.preferredHeight: 40

        RowLayout {
            anchors.fill: parent
            spacing: 10

            Text {
                text: "Schedule Mode"
                font.family: timerView.power.fontSans
                font.pixelSize: 12
                font.weight: Font.Medium
                color: timerView.power.kInk
            }

            Item { Layout.fillWidth: true }

            Row {
                spacing: 14
                Repeater {
                    model: [
                        { id: "in", label: "Countdown"  },
                        { id: "at", label: "Exact Time" }
                    ]
                    delegate: Text {
                        id: tmModeOpt
                        required property var modelData
                        readonly property bool isSel: timerView.power.timerMode === modelData.id
                        text: modelData.label
                        font.family: timerView.power.fontMono
                        font.pixelSize: 11
                        font.weight: Font.Medium
                        font.underline: isSel
                        color: isSel || tmModeMa.containsMouse ? timerView.power.kInk : timerView.power.kMuted
                        Behavior on color { ColorAnimation { duration: timerView.power.animMs; easing.type: Easing.OutCubic } }

                        MouseArea {
                            id: tmModeMa
                            anchors.fill: parent
                            anchors.margins: -4
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: timerView.power.timerMode = tmModeOpt.modelData.id
                        }
                    }
                }
            }
        }

        Rectangle {
            anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
            height: 1; color: timerView.power.kHairline
        }
    }

    // 2. Open typographic countdown stage
    Item {
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.minimumHeight: 118

        Column {
            anchors.centerIn: parent
            spacing: 4

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: timerView.power.timerRunning ? "COUNTING DOWN" : "READY"
                font.family: timerView.power.fontMono
                font.pixelSize: 11
                font.weight: Font.Medium
                font.letterSpacing: 1
                color: timerView.power.timerRunning
                       ? (timerView.isTargetShutdown ? timerView.power.kCrimson : timerView.power.kInk)
                       : timerView.power.kMuted
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: timerView.power.timerMode === "at" && !timerView.power.timerRunning
                      ? (timerView.power.pad2(timerView.power.timerAtH) + ":" + timerView.power.pad2(timerView.power.timerAtM))
                      : timerView.power.formatDuration(timerView.power.timerRemainingSec)
                font.family: timerView.power.fontMono
                font.pixelSize: 40
                font.weight: Font.Bold
                color: timerView.power.timerRunning && timerView.isTargetShutdown
                       ? timerView.power.kCrimson
                       : timerView.power.kInk
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: timerView.power.actionLabel(timerView.power.timerTargetAction)
                      + " · "
                      + (timerView.power.timerMode === "at" && !timerView.power.timerRunning
                         ? "Scheduled"
                         : ("at " + timerView.power.formatEta(timerView.power.timerRemainingSec)))
                font.family: timerView.power.fontMono
                font.pixelSize: 11
                color: timerView.power.kMuted
            }
        }

        Rectangle {
            anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
            height: 1; color: timerView.power.kHairline
        }

        Rectangle {
            visible: timerView.power.timerRunning
            anchors.left: parent.left
            anchors.bottom: parent.bottom
            height: 2
            width: parent.width * (1.0 - timerView.power.timerProgress)
            radius: 0
            color: timerView.isTargetShutdown ? timerView.power.kCrimson : timerView.power.kInk
            Behavior on width { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
        }
    }

    // 3a. Countdown presets row
    Item {
        visible: timerView.power.timerMode === "in"
        Layout.fillWidth: true
        Layout.preferredHeight: 40

        RowLayout {
            anchors.fill: parent
            spacing: 10

            Text {
                text: "Presets"
                font.family: timerView.power.fontSans
                font.pixelSize: 12
                font.weight: Font.Medium
                color: timerView.power.kInk
            }
            Item { Layout.fillWidth: true }

            Row {
                spacing: 12
                Repeater {
                    model: [
                        { value: 900,   label: "15m" },
                        { value: 1800,  label: "30m" },
                        { value: 2700,  label: "45m" },
                        { value: 3600,  label: "1h"  },
                        { value: 7200,  label: "2h"  },
                        { value: 10800, label: "3h"  }
                    ]
                    delegate: Text {
                        id: preOpt
                        required property var modelData
                        readonly property bool isSel: !timerView.power.timerRunning && timerView.power.timerDurationSec === modelData.value
                        text: modelData.label
                        font.family: timerView.power.fontMono
                        font.pixelSize: 11
                        font.weight: Font.Medium
                        font.underline: isSel
                        color: isSel || preMa.containsMouse ? timerView.power.kInk : timerView.power.kMuted
                        MouseArea {
                            id: preMa
                            anchors.fill: parent
                            anchors.margins: -4
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                timerView.power.timerRunning = false;
                                timerView.power.timerDurationSec = preOpt.modelData.value;
                                timerView.power.timerRemainingSec = preOpt.modelData.value;
                            }
                        }
                    }
                }
            }
        }

        Rectangle {
            anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
            height: 1; color: timerView.power.kHairline
        }
    }

    // 3b. Adjust deltas row
    Item {
        visible: timerView.power.timerMode === "in" || timerView.power.timerRunning
        Layout.fillWidth: true
        Layout.preferredHeight: 40

        RowLayout {
            anchors.fill: parent
            spacing: 10

            Text {
                text: "Adjust"
                font.family: timerView.power.fontSans
                font.pixelSize: 12
                font.weight: Font.Medium
                color: timerView.power.kInk
            }
            Item { Layout.fillWidth: true }

            Row {
                spacing: 12
                Repeater {
                    model: [
                        { label: "-15m", delta: -900 },
                        { label: "-5m",  delta: -300 },
                        { label: "-1m",  delta: -60  },
                        { label: "+1m",  delta: 60   },
                        { label: "+5m",  delta: 300  },
                        { label: "+15m", delta: 900  }
                    ]
                    delegate: Text {
                        id: adjOpt
                        required property var modelData
                        text: modelData.label
                        font.family: timerView.power.fontMono
                        font.pixelSize: 11
                        font.weight: Font.Medium
                        color: adjMa.containsMouse ? timerView.power.kInk : timerView.power.kMuted
                        MouseArea {
                            id: adjMa
                            anchors.fill: parent
                            anchors.margins: -4
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                let next = Math.max(60, timerView.power.timerRemainingSec + adjOpt.modelData.delta);
                                timerView.power.timerRemainingSec = next;
                                if (!timerView.power.timerRunning) timerView.power.timerDurationSec = next;
                            }
                        }
                    }
                }
            }
        }

        Rectangle {
            anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
            height: 1; color: timerView.power.kHairline
        }
    }

    // 3c. Exact Time centered hairline steppers
    Item {
        visible: timerView.power.timerMode === "at" && !timerView.power.timerRunning
        Layout.fillWidth: true
        Layout.preferredHeight: 52

        Row {
            anchors.centerIn: parent
            spacing: 18

            Row {
                spacing: 10
                Text {
                    text: "-"
                    font.family: timerView.power.fontMono; font.pixelSize: 14; color: timerView.power.kMuted
                    MouseArea { anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor; onClicked: timerView.power.timerAtH = (timerView.power.timerAtH + 23) % 24 }
                }
                Text {
                    text: timerView.power.pad2(timerView.power.timerAtH) + " h"
                    font.family: timerView.power.fontMono; font.pixelSize: 13; font.weight: Font.Medium; color: timerView.power.kInk
                }
                Text {
                    text: "+"
                    font.family: timerView.power.fontMono; font.pixelSize: 14; color: timerView.power.kMuted
                    MouseArea { anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor; onClicked: timerView.power.timerAtH = (timerView.power.timerAtH + 1) % 24 }
                }
            }

            Text { text: ":"; font.family: timerView.power.fontMono; font.pixelSize: 14; color: timerView.power.kMuted }

            Row {
                spacing: 10
                Text {
                    text: "-"
                    font.family: timerView.power.fontMono; font.pixelSize: 14; color: timerView.power.kMuted
                    MouseArea { anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor; onClicked: timerView.power.timerAtM = (timerView.power.timerAtM + 55) % 60 }
                }
                Text {
                    text: timerView.power.pad2(timerView.power.timerAtM) + " m"
                    font.family: timerView.power.fontMono; font.pixelSize: 13; font.weight: Font.Medium; color: timerView.power.kInk
                }
                Text {
                    text: "+"
                    font.family: timerView.power.fontMono; font.pixelSize: 14; color: timerView.power.kMuted
                    MouseArea { anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor; onClicked: timerView.power.timerAtM = (timerView.power.timerAtM + 5) % 60 }
                }
            }
        }

        Rectangle {
            anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
            height: 1; color: timerView.power.kHairline
        }
    }

    // 4. Bottom sharp action row (RESET + START/PAUSE primary strip)
    RowLayout {
        Layout.fillWidth: true
        Layout.topMargin: 16
        Layout.bottomMargin: 16
        spacing: 8

        Rectangle {
            Layout.preferredWidth: 86
            Layout.preferredHeight: 40
            radius: 0
            color: rstMa.containsMouse ? Qt.alpha(timerView.power.kInk, 0.06) : "transparent"
            border.width: 1
            border.color: rstMa.containsMouse ? timerView.power.kInk : timerView.power.kOutline
            Behavior on color { ColorAnimation { duration: timerView.power.animMs; easing.type: Easing.OutCubic } }
            Behavior on border.color { ColorAnimation { duration: timerView.power.animMs; easing.type: Easing.OutCubic } }

            Text {
                anchors.centerIn: parent
                text: "RESET"
                font.family: timerView.power.fontMono
                font.pixelSize: 11
                font.weight: Font.Medium
                font.letterSpacing: 1
                color: rstMa.containsMouse ? timerView.power.kInk : timerView.power.kMuted
            }

            MouseArea {
                id: rstMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    timerView.power.timerRunning = false;
                    timerView.power.timerRemainingSec = timerView.power.timerDurationSec;
                    timerView.power.flashStatus("Timer reset");
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 40
            radius: 0
            color: (timerView.isTargetShutdown || timerView.power.timerRunning)
                   ? (startMa.containsMouse ? timerView.power.kInk : timerView.power.kCrimson)
                   : (startMa.containsMouse ? timerView.power.kMuted : timerView.power.kInk)
            Behavior on color { ColorAnimation { duration: timerView.power.animMs; easing.type: Easing.OutCubic } }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 14
                anchors.rightMargin: 14

                Text {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    text: timerView.power.timerRunning
                          ? "PAUSE TIMER"
                          : (timerView.power.timerMode === "at"
                             ? ("SCHEDULE " + timerView.power.pad2(timerView.power.timerAtH) + ":" + timerView.power.pad2(timerView.power.timerAtM) + " → " + timerView.power.actionLabel(timerView.power.timerTargetAction).toUpperCase())
                             : ("START → " + timerView.power.actionLabel(timerView.power.timerTargetAction).toUpperCase()))
                    font.family: timerView.power.fontMono
                    font.pixelSize: 12
                    font.weight: Font.Medium
                    font.letterSpacing: 1
                    color: "#FFFFFF"
                }

                Text {
                    text: timerView.power.timerRunning ? "[ACTIVE]" : "[READY]"
                    font.family: timerView.power.fontMono
                    font.pixelSize: 11
                    font.weight: Font.Medium
                    color: Qt.rgba(1, 1, 1, 0.90)
                }
            }

            MouseArea {
                id: startMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (timerView.power.timerRunning) {
                        timerView.power.timerRunning = false;
                        timerView.power.flashStatus("Timer paused");
                    } else if (timerView.power.timerMode === "at") {
                        timerView.power.startTimerAtTarget();
                    } else {
                        if (timerView.power.timerRemainingSec <= 0) timerView.power.timerRemainingSec = timerView.power.timerDurationSec;
                        timerView.power.timerRunning = true;
                        timerView.power.flashStatus("Timer started");
                    }
                }
            }
        }
    }
}
