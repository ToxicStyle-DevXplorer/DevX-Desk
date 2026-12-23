import QtQuick
import QtQuick.Layouts
import "../../services"

Rectangle {
    id: panelRoot
    required property var power

    radius: 0
    border.width: 0
    color: power.kPanelBg
    implicitHeight: contentCol.implicitHeight + 32

    // Absorb background clicks inside the open panel
    MouseArea { anchors.fill: parent }

    readonly property string activeTargetAction: power.centerTab === 2 ? power.timerTargetAction : power.watcherTargetAction

    function setTargetAction(id) {
        power.watcherTargetAction = id;
        power.timerTargetAction = id;
        power.selectActionById(id);
    }

    function cpuProfileLabel() {
        if (SystemState.powerProfile === "power-saver") return "Eco";
        if (SystemState.powerProfile === "performance") return "Turbo";
        return "Balanced";
    }

    ColumnLayout {
        id: contentCol
        anchors.fill: parent
        anchors.leftMargin: 20
        anchors.rightMargin: 20
        anchors.topMargin: 16
        anchors.bottomMargin: 16
        spacing: 0

        // 1. TOP BAR: Tabs (left) || Target Action selector (right)
        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: 36

            RowLayout {
                anchors.fill: parent
                anchors.bottomMargin: 8
                spacing: 12

                // Left: 3 sharp underline tabs
                Row {
                    spacing: 18
                    Layout.alignment: Qt.AlignBottom

                    Repeater {
                        model: [
                            { idx: 0, label: "Triggers", activeDot: panelRoot.power.watcherArmed },
                            { idx: 1, label: "Display",  activeDot: panelRoot.power.idleActive },
                            { idx: 2, label: "Timer",    activeDot: panelRoot.power.timerRunning }
                        ]
                        delegate: Item {
                            id: tabSlot
                            required property var modelData
                            readonly property bool isSel: panelRoot.power.centerTab === modelData.idx
                            width: tabRowInner.implicitWidth
                            height: 24

                            Row {
                                id: tabRowInner
                                anchors.top: parent.top
                                spacing: 5

                                Text {
                                    text: tabSlot.modelData.label
                                    font.family: panelRoot.power.fontSans
                                    font.pixelSize: 12
                                    font.weight: Font.Medium
                                    color: tabSlot.isSel || tabMa.containsMouse ? panelRoot.power.kInk : panelRoot.power.kMuted
                                    Behavior on color { ColorAnimation { duration: panelRoot.power.animMs; easing.type: Easing.OutCubic } }
                                }

                                Rectangle {
                                    visible: tabSlot.modelData.activeDot
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 4
                                    height: 4
                                    radius: 0
                                    color: tabSlot.isSel ? panelRoot.power.kInk : panelRoot.power.kMuted
                                }
                            }

                            Rectangle {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                height: 2
                                radius: 0
                                color: tabSlot.isSel ? panelRoot.power.kInk : "transparent"
                                Behavior on color { ColorAnimation { duration: panelRoot.power.animMs; easing.type: Easing.OutCubic } }
                            }

                            MouseArea {
                                id: tabMa
                                anchors.fill: parent
                                anchors.margins: -4
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: panelRoot.power.switchCenterTab(tabSlot.modelData.idx)
                            }
                        }
                    }
                }

                Item { Layout.fillWidth: true }

                // Right: target action underline selector
                Row {
                    spacing: 14
                    Layout.alignment: Qt.AlignBottom

                    Repeater {
                        model: panelRoot.power.automationActions
                        delegate: Item {
                            id: actSlot
                            required property var modelData
                            readonly property bool isSel: panelRoot.activeTargetAction === modelData.id
                            readonly property bool isShut: modelData.id === "poweroff"
                            width: actTxt.implicitWidth
                            height: 24

                            Text {
                                id: actTxt
                                anchors.top: parent.top
                                text: actSlot.modelData.label
                                font.family: panelRoot.power.fontSans
                                font.pixelSize: 12
                                font.weight: Font.Medium
                                color: actSlot.isSel
                                       ? (actSlot.isShut ? panelRoot.power.kCrimson : panelRoot.power.kInk)
                                       : (actMa.containsMouse ? panelRoot.power.kInk : panelRoot.power.kMuted)
                                Behavior on color { ColorAnimation { duration: panelRoot.power.animMs; easing.type: Easing.OutCubic } }
                            }

                            Rectangle {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                height: 1
                                radius: 0
                                color: actSlot.isSel
                                       ? (actSlot.isShut ? panelRoot.power.kCrimson : panelRoot.power.kInk)
                                       : "transparent"
                                Behavior on color { ColorAnimation { duration: panelRoot.power.animMs; easing.type: Easing.OutCubic } }
                            }

                            MouseArea {
                                id: actMa
                                anchors.fill: parent
                                anchors.margins: -4
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: panelRoot.setTargetAction(actSlot.modelData.id)
                            }
                        }
                    }
                }
            }

            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: 1
                color: panelRoot.power.kHairline
            }
        }

        // 2. TAB CONTENT HOST (real views for Triggers / Display / Timer)
        Item {
            id: tabHost
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumHeight: 286
            clip: true

            PowerWatcherView_UX {
                power: panelRoot.power
                anchors.fill: parent
                opacity: panelRoot.power.tabReveal
            }

            PowerDisplayView_UX {
                power: panelRoot.power
                anchors.fill: parent
                opacity: panelRoot.power.tabReveal
            }

            PowerTimerView_UX {
                power: panelRoot.power
                anchors.fill: parent
                opacity: panelRoot.power.tabReveal
            }
        }

        // 3. INTERACTIVE HAIRLINE UTILITY FOOTER (replaces dead text — keeps 100% of old controls)
        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: footerCol.implicitHeight + 14

            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                height: 1
                color: panelRoot.power.kHairline
            }

            Column {
                id: footerCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                spacing: 6

                // Line 1: Caffeine toggle + 30m/1h/2h/4h/∞
                Flow {
                    width: parent.width
                    spacing: 8

                    Text {
                        text: "Caffeine: " + (panelRoot.power.keepAwake
                              ? (panelRoot.power.keepAwakeUntil > 0
                                 ? ("On (" + panelRoot.power.fmtLeft(Math.max(0, panelRoot.power.keepAwakeUntil - panelRoot.power.nowMs)) + ")")
                                 : "On (∞)")
                              : "Off")
                        font.family: panelRoot.power.fontMono
                        font.pixelSize: 11
                        font.weight: Font.Medium
                        color: panelRoot.power.keepAwake || cafToggleMa.containsMouse ? panelRoot.power.kInk : panelRoot.power.kMuted
                        font.underline: panelRoot.power.keepAwake
                        Behavior on color { ColorAnimation { duration: panelRoot.power.animMs; easing.type: Easing.OutCubic } }

                        MouseArea {
                            id: cafToggleMa
                            anchors.fill: parent
                            anchors.margins: -3
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: panelRoot.power.setKeepAwake(panelRoot.power.keepAwake ? -1 : 0)
                        }
                    }

                    Text {
                        text: "("
                        font.family: panelRoot.power.fontMono
                        font.pixelSize: 11
                        color: panelRoot.power.kMuted
                    }

                    Repeater {
                        model: [
                            { value: 30,  label: "30m" },
                            { value: 60,  label: "1h"  },
                            { value: 120, label: "2h"  },
                            { value: 240, label: "4h"  },
                            { value: 0,   label: "∞"   }
                        ]
                        delegate: Text {
                            id: cafOpt
                            required property var modelData
                            readonly property bool isSel: panelRoot.power.keepAwake && panelRoot.power.keepAwakeMins === modelData.value
                            text: modelData.label
                            font.family: panelRoot.power.fontMono
                            font.pixelSize: 11
                            font.weight: Font.Medium
                            font.underline: isSel
                            color: isSel || cafOptMa.containsMouse ? panelRoot.power.kInk : panelRoot.power.kMuted
                            Behavior on color { ColorAnimation { duration: panelRoot.power.animMs; easing.type: Easing.OutCubic } }

                            MouseArea {
                                id: cafOptMa
                                anchors.fill: parent
                                anchors.margins: -3
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: panelRoot.power.setKeepAwake(cafOpt.modelData.value)
                            }
                        }
                    }

                    Text {
                        text: ")"
                        font.family: panelRoot.power.fontMono
                        font.pixelSize: 11
                        color: panelRoot.power.kMuted
                    }
                }

                // Line 2: CPU Profile cycler · Hypr Eco toggle · Click Guard toggle
                Flow {
                    width: parent.width
                    spacing: 8

                    Text {
                        text: "CPU: " + panelRoot.cpuProfileLabel()
                        font.family: panelRoot.power.fontMono
                        font.pixelSize: 11
                        font.weight: Font.Medium
                        color: cpuMa.containsMouse || SystemState.powerProfile === "performance" ? panelRoot.power.kInk : panelRoot.power.kMuted
                        font.underline: SystemState.powerProfile !== "balanced"
                        Behavior on color { ColorAnimation { duration: panelRoot.power.animMs; easing.type: Easing.OutCubic } }

                        MouseArea {
                            id: cpuMa
                            anchors.fill: parent
                            anchors.margins: -3
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: panelRoot.power.cyclePowerProfile()
                        }
                    }

                    Text { text: "·"; font.family: panelRoot.power.fontMono; font.pixelSize: 11; color: panelRoot.power.kMuted }

                    Text {
                        text: "Eco: " + (panelRoot.power.hyprEcoMode ? "On" : "Off")
                        font.family: panelRoot.power.fontMono
                        font.pixelSize: 11
                        font.weight: Font.Medium
                        color: panelRoot.power.hyprEcoMode || ecoMa.containsMouse ? panelRoot.power.kInk : panelRoot.power.kMuted
                        font.underline: panelRoot.power.hyprEcoMode
                        Behavior on color { ColorAnimation { duration: panelRoot.power.animMs; easing.type: Easing.OutCubic } }

                        MouseArea {
                            id: ecoMa
                            anchors.fill: parent
                            anchors.margins: -3
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: panelRoot.power.toggleHyprEcoMode()
                        }
                    }

                    Text { text: "·"; font.family: panelRoot.power.fontMono; font.pixelSize: 11; color: panelRoot.power.kMuted }

                    Text {
                        text: "Guard: " + (panelRoot.power.requireConfirm ? ("On (" + panelRoot.power.confirmSec + "s)") : "Off")
                        font.family: panelRoot.power.fontMono
                        font.pixelSize: 11
                        font.weight: Font.Medium
                        color: guardMa.containsMouse ? panelRoot.power.kInk : panelRoot.power.kMuted
                        font.underline: panelRoot.power.requireConfirm
                        Behavior on color { ColorAnimation { duration: panelRoot.power.animMs; easing.type: Easing.OutCubic } }

                        MouseArea {
                            id: guardMa
                            anchors.fill: parent
                            anchors.margins: -3
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                let next = !panelRoot.power.requireConfirm;
                                panelRoot.power.requireConfirm = next;
                                panelRoot.power.confirmSec = next ? 4 : 0;
                                panelRoot.power.cancelConfirmation();
                                panelRoot.power.savePowerCfg();
                                panelRoot.power.flashStatus(next ? "Click Guard 4s" : "Click Guard off");
                            }
                        }
                    }
                }

                // Line 3: Active Policies summary (clickable quick-jumps) + Kernel · Uptime
                Flow {
                    width: parent.width
                    spacing: 8

                    Text {
                        text: "Scr " + (panelRoot.power.idleActive ? panelRoot.power.fmtDur(panelRoot.power.effScreenOff) : "Paused")
                              + " / Lock " + (panelRoot.power.idleActive ? panelRoot.power.fmtDur(panelRoot.power.lockSec) : "Paused")
                              + " / Slp " + (panelRoot.power.idleActive ? panelRoot.power.fmtDur(panelRoot.power.suspendSec) : "Paused")
                        font.family: panelRoot.power.fontMono
                        font.pixelSize: 11
                        color: polDispMa.containsMouse ? panelRoot.power.kInk : panelRoot.power.kMuted
                        MouseArea {
                            id: polDispMa
                            anchors.fill: parent
                            anchors.margins: -3
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: panelRoot.power.switchCenterTab(1)
                        }
                    }

                    Text { text: "·"; font.family: panelRoot.power.fontMono; font.pixelSize: 11; color: panelRoot.power.kMuted }

                    Text {
                        text: "Trig: " + (panelRoot.power.watcherArmed ? panelRoot.power.activeTriggerSummary() : "Off")
                        font.family: panelRoot.power.fontMono
                        font.pixelSize: 11
                        color: panelRoot.power.watcherArmed ? panelRoot.power.kInk : (polTrigMa.containsMouse ? panelRoot.power.kInk : panelRoot.power.kMuted)
                        MouseArea {
                            id: polTrigMa
                            anchors.fill: parent
                            anchors.margins: -3
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: panelRoot.power.switchCenterTab(0)
                        }
                    }

                    Text { text: "·"; font.family: panelRoot.power.fontMono; font.pixelSize: 11; color: panelRoot.power.kMuted }

                    Text {
                        text: "Tmr: " + (panelRoot.power.timerRunning ? panelRoot.power.formatDuration(panelRoot.power.timerRemainingSec) : "Off")
                        font.family: panelRoot.power.fontMono
                        font.pixelSize: 11
                        color: panelRoot.power.timerRunning ? panelRoot.power.kInk : (polTmrMa.containsMouse ? panelRoot.power.kInk : panelRoot.power.kMuted)
                        MouseArea {
                            id: polTmrMa
                            anchors.fill: parent
                            anchors.margins: -3
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: panelRoot.power.switchCenterTab(2)
                        }
                    }

                    Text { text: "·"; font.family: panelRoot.power.fontMono; font.pixelSize: 11; color: panelRoot.power.kMuted }

                    Text {
                        text: panelRoot.power.kernelLabel + " · " + panelRoot.power.uptimeLabel
                        font.family: panelRoot.power.fontMono
                        font.pixelSize: 11
                        color: panelRoot.power.kMuted
                    }
                }
            }
        }
    }
}
