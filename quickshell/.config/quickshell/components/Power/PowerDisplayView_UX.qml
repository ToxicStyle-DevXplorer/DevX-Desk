import QtQuick
import QtQuick.Layouts

Flickable {
    id: dispFlick
    required property var power
    visible: power.centerTab === 1
    contentHeight: dispCol.implicitHeight
    boundsBehavior: Flickable.StopAtBounds
    clip: true

    ColumnLayout {
        id: dispCol
        width: dispFlick.width
        spacing: 0

        // 1. Screen Blanking master toggle
        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: 44

            RowLayout {
                anchors.fill: parent
                spacing: 10

                Text {
                    text: "Screen Blanking"
                    font.family: dispFlick.power.fontSans
                    font.pixelSize: 12
                    font.weight: Font.Medium
                    color: dispFlick.power.kInk
                }
                Text {
                    text: "ext-idle-notify · " + dispFlick.power.compositor
                    font.family: dispFlick.power.fontMono
                    font.pixelSize: 11
                    color: dispFlick.power.kMuted
                }

                Item { Layout.fillWidth: true }

                Text {
                    text: dispFlick.power.idleEnabled ? "[ON]" : "[OFF]"
                    font.family: dispFlick.power.fontMono
                    font.pixelSize: 11
                    font.weight: Font.Medium
                    color: dispFlick.power.idleEnabled || idleTogMa.containsMouse ? dispFlick.power.kInk : dispFlick.power.kMuted
                    MouseArea {
                        id: idleTogMa
                        anchors.fill: parent
                        anchors.margins: -4
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            dispFlick.power.idleEnabled = !dispFlick.power.idleEnabled;
                            dispFlick.power.savePowerCfg();
                        }
                    }
                }
            }

            Rectangle {
                anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                height: 1; color: dispFlick.power.kHairline
            }
        }

        // 2. Screen Off presets
        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: 42
            opacity: dispFlick.power.idleEnabled ? 1.0 : 0.42
            enabled: dispFlick.power.idleEnabled
            Behavior on opacity { NumberAnimation { duration: dispFlick.power.animMs; easing.type: Easing.OutCubic } }

            RowLayout {
                anchors.fill: parent
                spacing: 8

                Text {
                    text: "Screen Off"
                    font.family: dispFlick.power.fontSans
                    font.pixelSize: 12
                    font.weight: Font.Medium
                    color: dispFlick.power.kInk
                }
                Item { Layout.fillWidth: true }

                Row {
                    spacing: 9
                    Repeater {
                        model: [
                            { value: 0,    label: "Off" },
                            { value: 30,   label: "30s" },
                            { value: 60,   label: "1m"  },
                            { value: 120,  label: "2m"  },
                            { value: 300,  label: "5m"  },
                            { value: 600,  label: "10m" },
                            { value: 900,  label: "15m" },
                            { value: 1800, label: "30m" },
                            { value: 3600, label: "1h"  }
                        ]
                        delegate: Text {
                            id: soOpt
                            required property var modelData
                            readonly property bool isSel: dispFlick.power.screenOffSec === modelData.value
                            text: modelData.label
                            font.family: dispFlick.power.fontMono
                            font.pixelSize: 11
                            font.weight: Font.Medium
                            font.underline: isSel
                            color: isSel || soMa.containsMouse ? dispFlick.power.kInk : dispFlick.power.kMuted
                            MouseArea {
                                id: soMa
                                anchors.fill: parent
                                anchors.margins: -3
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    dispFlick.power.screenOffSec = soOpt.modelData.value;
                                    dispFlick.power.savePowerCfg();
                                }
                            }
                        }
                    }
                }
            }

            Rectangle {
                anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                height: 1; color: dispFlick.power.kHairline
            }
        }

        // 3. Auto-Lock presets
        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: 42
            opacity: dispFlick.power.idleEnabled ? 1.0 : 0.42
            enabled: dispFlick.power.idleEnabled
            Behavior on opacity { NumberAnimation { duration: dispFlick.power.animMs; easing.type: Easing.OutCubic } }

            RowLayout {
                anchors.fill: parent
                spacing: 8

                Text {
                    text: "Auto-Lock"
                    font.family: dispFlick.power.fontSans
                    font.pixelSize: 12
                    font.weight: Font.Medium
                    color: dispFlick.power.kInk
                }
                Item { Layout.fillWidth: true }

                Row {
                    spacing: 10
                    Repeater {
                        model: [
                            { value: 0,    label: "Off" },
                            { value: 60,   label: "1m"  },
                            { value: 300,  label: "5m"  },
                            { value: 600,  label: "10m" },
                            { value: 900,  label: "15m" },
                            { value: 1800, label: "30m" },
                            { value: 3600, label: "1h"  }
                        ]
                        delegate: Text {
                            id: lkOpt
                            required property var modelData
                            readonly property bool isSel: dispFlick.power.lockSec === modelData.value
                            text: modelData.label
                            font.family: dispFlick.power.fontMono
                            font.pixelSize: 11
                            font.weight: Font.Medium
                            font.underline: isSel
                            color: isSel || lkMa.containsMouse ? dispFlick.power.kInk : dispFlick.power.kMuted
                            MouseArea {
                                id: lkMa
                                anchors.fill: parent
                                anchors.margins: -3
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    dispFlick.power.lockSec = lkOpt.modelData.value;
                                    dispFlick.power.savePowerCfg();
                                }
                            }
                        }
                    }
                }
            }

            Rectangle {
                anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                height: 1; color: dispFlick.power.kHairline
            }
        }

        // 4. Auto-Sleep presets
        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: 42
            opacity: dispFlick.power.idleEnabled ? 1.0 : 0.42
            enabled: dispFlick.power.idleEnabled
            Behavior on opacity { NumberAnimation { duration: dispFlick.power.animMs; easing.type: Easing.OutCubic } }

            RowLayout {
                anchors.fill: parent
                spacing: 8

                Text {
                    text: "Auto-Sleep"
                    font.family: dispFlick.power.fontSans
                    font.pixelSize: 12
                    font.weight: Font.Medium
                    color: dispFlick.power.kInk
                }
                Item { Layout.fillWidth: true }

                Row {
                    spacing: 11
                    Repeater {
                        model: [
                            { value: 0,     label: "Off" },
                            { value: 900,   label: "15m" },
                            { value: 1800,  label: "30m" },
                            { value: 3600,  label: "1h"  },
                            { value: 7200,  label: "2h"  },
                            { value: 10800, label: "3h"  }
                        ]
                        delegate: Text {
                            id: slpOpt
                            required property var modelData
                            readonly property bool isSel: dispFlick.power.suspendSec === modelData.value
                            text: modelData.label
                            font.family: dispFlick.power.fontMono
                            font.pixelSize: 11
                            font.weight: Font.Medium
                            font.underline: isSel
                            color: isSel || slpMa.containsMouse ? dispFlick.power.kInk : dispFlick.power.kMuted
                            MouseArea {
                                id: slpMa
                                anchors.fill: parent
                                anchors.margins: -3
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    dispFlick.power.suspendSec = slpOpt.modelData.value;
                                    dispFlick.power.savePowerCfg();
                                }
                            }
                        }
                    }
                }
            }

            Rectangle {
                anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                height: 1; color: dispFlick.power.kHairline
            }
        }

        // 5. Respect inhibitors toggle
        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: 42
            opacity: dispFlick.power.idleEnabled ? 1.0 : 0.42
            enabled: dispFlick.power.idleEnabled

            RowLayout {
                anchors.fill: parent
                spacing: 10

                Text {
                    text: "Inhibitors"
                    font.family: dispFlick.power.fontSans
                    font.pixelSize: 12
                    font.weight: Font.Medium
                    color: dispFlick.power.kInk
                }
                Text {
                    text: "Respect media & games"
                    font.family: dispFlick.power.fontMono
                    font.pixelSize: 11
                    color: dispFlick.power.kMuted
                }
                Item { Layout.fillWidth: true }

                Text {
                    text: dispFlick.power.respectInhibit ? "[ON]" : "[OFF]"
                    font.family: dispFlick.power.fontMono
                    font.pixelSize: 11
                    font.weight: Font.Medium
                    color: dispFlick.power.respectInhibit || inhMa.containsMouse ? dispFlick.power.kInk : dispFlick.power.kMuted
                    MouseArea {
                        id: inhMa
                        anchors.fill: parent
                        anchors.margins: -4
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            dispFlick.power.respectInhibit = !dispFlick.power.respectInhibit;
                            dispFlick.power.savePowerCfg();
                        }
                    }
                }
            }

            Rectangle {
                anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                height: 1; color: dispFlick.power.kHairline
            }
        }

        // 6. Adaptive Night Schedule toggle
        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: 42

            RowLayout {
                anchors.fill: parent
                spacing: 10

                Text {
                    text: "Night Schedule"
                    font.family: dispFlick.power.fontSans
                    font.pixelSize: 12
                    font.weight: Font.Medium
                    color: dispFlick.power.kInk
                }
                Text {
                    text: (dispFlick.power.isNight && dispFlick.power.adaptiveIdle ? "Night" : "Day") + " → " + dispFlick.power.fmtDur(dispFlick.power.effScreenOff)
                    font.family: dispFlick.power.fontMono
                    font.pixelSize: 11
                    color: dispFlick.power.kMuted
                }
                Item { Layout.fillWidth: true }

                Text {
                    text: dispFlick.power.adaptiveIdle ? "[ON]" : "[OFF]"
                    font.family: dispFlick.power.fontMono
                    font.pixelSize: 11
                    font.weight: Font.Medium
                    color: dispFlick.power.adaptiveIdle || adpMa.containsMouse ? dispFlick.power.kInk : dispFlick.power.kMuted
                    MouseArea {
                        id: adpMa
                        anchors.fill: parent
                        anchors.margins: -4
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            dispFlick.power.adaptiveIdle = !dispFlick.power.adaptiveIdle;
                            dispFlick.power.savePowerCfg();
                        }
                    }
                }
            }

            Rectangle {
                anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                height: dispFlick.power.adaptiveIdle ? 0 : 1
                color: dispFlick.power.kHairline
            }
        }

        // Inline expanded Night Schedule controls
        ColumnLayout {
            visible: dispFlick.power.adaptiveIdle
            Layout.fillWidth: true
            Layout.bottomMargin: 12
            spacing: 8

            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                Text {
                    text: "Night Hours"
                    font.family: dispFlick.power.fontSans
                    font.pixelSize: 12
                    font.weight: Font.Medium
                    color: dispFlick.power.kMuted
                }
                Item { Layout.fillWidth: true }

                Row {
                    spacing: 6
                    Text {
                        text: "-"
                        font.family: dispFlick.power.fontMono; font.pixelSize: 12; color: dispFlick.power.kMuted
                        MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; onClicked: { dispFlick.power.nightFrom = (dispFlick.power.nightFrom + 23) % 24; dispFlick.power.savePowerCfg(); } }
                    }
                    Text {
                        text: dispFlick.power.pad2(dispFlick.power.nightFrom) + ":00"
                        font.family: dispFlick.power.fontMono; font.pixelSize: 11; font.weight: Font.Medium; color: dispFlick.power.kInk
                    }
                    Text {
                        text: "+"
                        font.family: dispFlick.power.fontMono; font.pixelSize: 12; color: dispFlick.power.kMuted
                        MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; onClicked: { dispFlick.power.nightFrom = (dispFlick.power.nightFrom + 1) % 24; dispFlick.power.savePowerCfg(); } }
                    }
                }

                Text { text: "→"; font.family: dispFlick.power.fontMono; font.pixelSize: 11; color: dispFlick.power.kMuted }

                Row {
                    spacing: 6
                    Text {
                        text: "-"
                        font.family: dispFlick.power.fontMono; font.pixelSize: 12; color: dispFlick.power.kMuted
                        MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; onClicked: { dispFlick.power.nightTo = (dispFlick.power.nightTo + 23) % 24; dispFlick.power.savePowerCfg(); } }
                    }
                    Text {
                        text: dispFlick.power.pad2(dispFlick.power.nightTo) + ":00"
                        font.family: dispFlick.power.fontMono; font.pixelSize: 11; font.weight: Font.Medium; color: dispFlick.power.kInk
                    }
                    Text {
                        text: "+"
                        font.family: dispFlick.power.fontMono; font.pixelSize: 12; color: dispFlick.power.kMuted
                        MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; onClicked: { dispFlick.power.nightTo = (dispFlick.power.nightTo + 1) % 24; dispFlick.power.savePowerCfg(); } }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Text {
                    text: "Night Screen"
                    font.family: dispFlick.power.fontSans
                    font.pixelSize: 12
                    font.weight: Font.Medium
                    color: dispFlick.power.kMuted
                }
                Item { Layout.fillWidth: true }

                Row {
                    spacing: 11
                    Repeater {
                        model: [
                            { value: 15,  label: "15s" },
                            { value: 30,  label: "30s" },
                            { value: 60,  label: "1m"  },
                            { value: 120, label: "2m"  },
                            { value: 300, label: "5m"  },
                            { value: 600, label: "10m" }
                        ]
                        delegate: Text {
                            id: nsOpt
                            required property var modelData
                            readonly property bool isSel: dispFlick.power.nightScreenOffSec === modelData.value
                            text: modelData.label
                            font.family: dispFlick.power.fontMono
                            font.pixelSize: 11
                            font.weight: Font.Medium
                            font.underline: isSel
                            color: isSel || nsMa.containsMouse ? dispFlick.power.kInk : dispFlick.power.kMuted
                            MouseArea {
                                id: nsMa
                                anchors.fill: parent
                                anchors.margins: -3
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    dispFlick.power.nightScreenOffSec = nsOpt.modelData.value;
                                    dispFlick.power.savePowerCfg();
                                }
                            }
                        }
                    }
                }
            }

            // Minimalist 24-hour sharp hairline timeline
            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: 28

                Row {
                    id: timelineRow
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.topMargin: 4
                    height: 8
                    spacing: 2

                    Repeater {
                        model: 24
                        delegate: Item {
                            required property int index
                            width: Math.max(4, (timelineRow.width - 46) / 24)
                            height: 8

                            Rectangle {
                                anchors.fill: parent
                                radius: 0
                                color: dispFlick.power.inRange(index, dispFlick.power.nightFrom, dispFlick.power.nightTo)
                                       ? dispFlick.power.kInk
                                       : dispFlick.power.kHairline
                            }

                            Rectangle {
                                visible: index === dispFlick.power.nowHour
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.topMargin: -4
                                height: 2
                                color: dispFlick.power.kCrimson
                            }
                        }
                    }
                }

                Text { anchors.left: parent.left; anchors.bottom: parent.bottom; text: "00:00"; color: dispFlick.power.kMuted; font.family: dispFlick.power.fontMono; font.pixelSize: 10 }
                Text { anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom; text: "12:00"; color: dispFlick.power.kMuted; font.family: dispFlick.power.fontMono; font.pixelSize: 10 }
                Text { anchors.right: parent.right; anchors.bottom: parent.bottom; text: "24:00"; color: dispFlick.power.kMuted; font.family: dispFlick.power.fontMono; font.pixelSize: 10 }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 1
                color: dispFlick.power.kHairline
            }
        }
    }
}
