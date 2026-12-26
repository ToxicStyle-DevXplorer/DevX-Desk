pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts

Item {
    id: timerRoot

    required property var power

    implicitHeight: timerCol.implicitHeight

    readonly property var durationPresets: [
        { "sec": 900,   "label": "15m" },
        { "sec": 1800,  "label": "30m" },
        { "sec": 3600,  "label": "1h"  },
        { "sec": 7200,  "label": "2h"  },
        { "sec": 10800, "label": "3h"  }
    ]

    readonly property var modeItems: [
        { "id": "in", "label": "COUNTDOWN" },
        { "id": "at", "label": "AT CLOCK"  }
    ]

    function idxBy(list: var, key: string, val: var): int {
        for (let i = 0; i < list.length; i++) {
            if (list[i][key] === val) return i;
        }
        return -1;
    }

    ColumnLayout {
        id: timerCol
        anchors.left: parent.left
        anchors.right: parent.right
        spacing: 10

        // 1. Mode Selector (Countdown vs Exact Time) — GPU sliding capsule
        Rectangle {
            id: modeSegTrack
            Layout.fillWidth: true
            Layout.preferredHeight: 34
            radius: timerRoot.power.rad8
            color: timerRoot.power.cTileBg
            border.width: 1
            border.color: timerRoot.power.cHairline

            readonly property int selIdx: timerRoot.idxBy(timerRoot.modeItems, "id", timerRoot.power.timerMode)
            readonly property Item activeBtn: (selIdx >= 0 && modeRep.count > selIdx) ? modeRep.itemAt(selIdx) : null

            Rectangle {
                visible: modeSegTrack.activeBtn !== null
                x: 3
                y: 3
                width: modeSegTrack.activeBtn ? Math.round(modeSegTrack.activeBtn.width) : 0
                height: modeSegTrack.height - 6
                radius: timerRoot.power.rad6
                color: timerRoot.power.cAccent14
                border.width: 1
                border.color: Qt.alpha(timerRoot.power.cAccent, 0.45)

                transform: Translate {
                    x: modeSegTrack.activeBtn ? Math.round(modeSegTrack.activeBtn.x) : 0
                    Behavior on x {
                        enabled: timerRoot.power.iosAnimOn
                        NumberAnimation { duration: 240; easing.type: Easing.OutBack; easing.overshoot: 0.72 }
                    }
                }
                Behavior on width {
                    enabled: timerRoot.power.iosAnimOn
                    NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
                }
            }

            RowLayout {
                anchors.fill: parent
                anchors.margins: 3
                spacing: 4

                Repeater {
                    id: modeRep
                    model: timerRoot.modeItems
                    delegate: Rectangle {
                        id: mBtn
                        required property var modelData
                        readonly property bool sel: timerRoot.power.timerMode === modelData.id

                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        Layout.fillHeight: true
                        radius: timerRoot.power.rad6
                        color: (!sel && mBtnMa.containsMouse) ? timerRoot.power.cHoverTint : "transparent"
                        scale: mBtnMa.pressed ? 0.94 : ((timerRoot.power.iosAnimOn && mBtnMa.containsMouse && !sel) ? 1.02 : 1.0)
                        Behavior on scale {
                            enabled: timerRoot.power.iosAnimOn
                            NumberAnimation { duration: mBtnMa.pressed ? 90 : 220; easing.type: mBtnMa.pressed ? Easing.OutQuad : Easing.OutBack; easing.overshoot: 1.15 }
                        }
                        Behavior on color { enabled: timerRoot.power.iosAnimOn; ColorAnimation { duration: 150 } }

                        Text {
                            anchors.centerIn: parent
                            text: mBtn.modelData.label
                            textFormat: Text.PlainText
                            font.family: timerRoot.power.fontMono
                            font.pixelSize: 10
                            font.weight: mBtn.sel ? Font.Bold : Font.Medium
                            font.letterSpacing: 0.8
                            color: mBtn.sel ? timerRoot.power.cAccent : timerRoot.power.cTextDim
                            Behavior on color { enabled: timerRoot.power.iosAnimOn; ColorAnimation { duration: 150 } }
                        }

                        MouseArea {
                            id: mBtnMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: if (!timerRoot.power.timerRunning) timerRoot.power.timerMode = mBtn.modelData.id
                        }
                    }
                }
            }
        }

        // 2. Hero Countdown / Clock Display Card
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: heroTimerCol.implicitHeight + 24
            radius: timerRoot.power.rad10
            color: timerRoot.power.timerRunning ? timerRoot.power.cDanger16 : timerRoot.power.cTileBg
            border.width: 1
            border.color: timerRoot.power.timerRunning
                          ? Qt.alpha(timerRoot.power.cDanger, 0.55)
                          : timerRoot.power.cHairline

            ColumnLayout {
                id: heroTimerCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.margins: 12
                spacing: 8

                RowLayout {
                    Layout.fillWidth: true

                    Text {
                        text: timerRoot.power.timerRunning
                              ? ("RUNNING · " + timerRoot.power.actionLabel(timerRoot.power.timerTargetAction).toUpperCase())
                              : (timerRoot.power.timerMode === "in" ? "SCHEDULED COUNTDOWN" : "EXACT CLOCK TARGET")
                        textFormat: Text.PlainText
                        font.family: timerRoot.power.fontMono
                        font.pixelSize: 10
                        font.weight: Font.Bold
                        font.letterSpacing: 0.9
                        color: timerRoot.power.timerRunning ? timerRoot.power.cDanger : timerRoot.power.cTextDim
                    }

                    Item { Layout.fillWidth: true }

                    Text {
                        text: timerRoot.power.timerRunning
                              ? ("ETA " + timerRoot.power.formatEta(timerRoot.power.timerRemainingSec))
                              : (timerRoot.power.timerMode === "in"
                                 ? ("ETA " + timerRoot.power.formatEta(timerRoot.power.timerDurationSec))
                                 : (timerRoot.power.pad2(timerRoot.power.timerAtH) + ":" + timerRoot.power.pad2(timerRoot.power.timerAtM)))
                        textFormat: Text.PlainText
                        font.family: timerRoot.power.fontMono
                        font.pixelSize: 10
                        font.weight: Font.Medium
                        color: timerRoot.power.cTextDim
                    }
                }

                // Big readout (Countdown OR Clock steppers)
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Text {
                        visible: timerRoot.power.timerRunning || timerRoot.power.timerMode === "in"
                        text: timerRoot.power.formatDuration(timerRoot.power.timerRunning
                              ? timerRoot.power.timerRemainingSec
                              : timerRoot.power.timerDurationSec)
                        textFormat: Text.PlainText
                        font.family: timerRoot.power.fontMono
                        font.pixelSize: 32
                        font.weight: Font.Bold
                        color: timerRoot.power.timerRunning ? timerRoot.power.cDanger : timerRoot.power.cText
                    }

                    // Exact clock H:M steppers when mode === "at" and not running
                    RowLayout {
                        visible: !timerRoot.power.timerRunning && timerRoot.power.timerMode === "at"
                        spacing: 6

                        Rectangle {
                            Layout.preferredWidth: 28
                            Layout.preferredHeight: 32
                            radius: timerRoot.power.rad6
                            color: hDecMa.containsMouse ? timerRoot.power.cHoverTint : timerRoot.power.cPanelBg
                            border.width: 1
                            border.color: timerRoot.power.cHairline
                            scale: hDecMa.pressed ? 0.94 : ((timerRoot.power.iosAnimOn && hDecMa.containsMouse) ? 1.02 : 1.0)
                            Behavior on scale { enabled: timerRoot.power.iosAnimOn; NumberAnimation { duration: hDecMa.pressed ? 90 : 220; easing.type: hDecMa.pressed ? Easing.OutQuad : Easing.OutBack; easing.overshoot: 1.15 } }
                            Behavior on color { enabled: timerRoot.power.iosAnimOn; ColorAnimation { duration: 150 } }
                            Text { anchors.centerIn: parent; text: "−"; textFormat: Text.PlainText; font.family: timerRoot.power.fontMono; font.pixelSize: 14; color: timerRoot.power.cText }
                            MouseArea { id: hDecMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: timerRoot.power.timerAtH = (timerRoot.power.timerAtH + 23) % 24 }
                        }

                        Text {
                            text: timerRoot.power.pad2(timerRoot.power.timerAtH)
                            textFormat: Text.PlainText
                            font.family: timerRoot.power.fontMono
                            font.pixelSize: 30
                            font.weight: Font.Bold
                            color: timerRoot.power.cText
                        }

                        Rectangle {
                            Layout.preferredWidth: 28
                            Layout.preferredHeight: 32
                            radius: timerRoot.power.rad6
                            color: hIncMa.containsMouse ? timerRoot.power.cHoverTint : timerRoot.power.cPanelBg
                            border.width: 1
                            border.color: timerRoot.power.cHairline
                            scale: hIncMa.pressed ? 0.94 : ((timerRoot.power.iosAnimOn && hIncMa.containsMouse) ? 1.02 : 1.0)
                            Behavior on scale { enabled: timerRoot.power.iosAnimOn; NumberAnimation { duration: hIncMa.pressed ? 90 : 220; easing.type: hIncMa.pressed ? Easing.OutQuad : Easing.OutBack; easing.overshoot: 1.15 } }
                            Behavior on color { enabled: timerRoot.power.iosAnimOn; ColorAnimation { duration: 150 } }
                            Text { anchors.centerIn: parent; text: "+"; textFormat: Text.PlainText; font.family: timerRoot.power.fontMono; font.pixelSize: 14; color: timerRoot.power.cText }
                            MouseArea { id: hIncMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: timerRoot.power.timerAtH = (timerRoot.power.timerAtH + 1) % 24 }
                        }

                        Text {
                            text: ":"
                            textFormat: Text.PlainText
                            font.family: timerRoot.power.fontMono
                            font.pixelSize: 28
                            font.weight: Font.Bold
                            color: timerRoot.power.cTextDim
                        }

                        Rectangle {
                            Layout.preferredWidth: 28
                            Layout.preferredHeight: 32
                            radius: timerRoot.power.rad6
                            color: mDecMa.containsMouse ? timerRoot.power.cHoverTint : timerRoot.power.cPanelBg
                            border.width: 1
                            border.color: timerRoot.power.cHairline
                            scale: mDecMa.pressed ? 0.94 : ((timerRoot.power.iosAnimOn && mDecMa.containsMouse) ? 1.02 : 1.0)
                            Behavior on scale { enabled: timerRoot.power.iosAnimOn; NumberAnimation { duration: mDecMa.pressed ? 90 : 220; easing.type: mDecMa.pressed ? Easing.OutQuad : Easing.OutBack; easing.overshoot: 1.15 } }
                            Behavior on color { enabled: timerRoot.power.iosAnimOn; ColorAnimation { duration: 150 } }
                            Text { anchors.centerIn: parent; text: "−"; textFormat: Text.PlainText; font.family: timerRoot.power.fontMono; font.pixelSize: 14; color: timerRoot.power.cText }
                            MouseArea { id: mDecMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: timerRoot.power.timerAtM = (timerRoot.power.timerAtM + 55) % 60 }
                        }

                        Text {
                            text: timerRoot.power.pad2(timerRoot.power.timerAtM)
                            textFormat: Text.PlainText
                            font.family: timerRoot.power.fontMono
                            font.pixelSize: 30
                            font.weight: Font.Bold
                            color: timerRoot.power.cText
                        }

                        Rectangle {
                            Layout.preferredWidth: 28
                            Layout.preferredHeight: 32
                            radius: timerRoot.power.rad6
                            color: mIncMa.containsMouse ? timerRoot.power.cHoverTint : timerRoot.power.cPanelBg
                            border.width: 1
                            border.color: timerRoot.power.cHairline
                            scale: mIncMa.pressed ? 0.94 : ((timerRoot.power.iosAnimOn && mIncMa.containsMouse) ? 1.02 : 1.0)
                            Behavior on scale { enabled: timerRoot.power.iosAnimOn; NumberAnimation { duration: mIncMa.pressed ? 90 : 220; easing.type: mIncMa.pressed ? Easing.OutQuad : Easing.OutBack; easing.overshoot: 1.15 } }
                            Behavior on color { enabled: timerRoot.power.iosAnimOn; ColorAnimation { duration: 150 } }
                            Text { anchors.centerIn: parent; text: "+"; textFormat: Text.PlainText; font.family: timerRoot.power.fontMono; font.pixelSize: 14; color: timerRoot.power.cText }
                            MouseArea { id: mIncMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: timerRoot.power.timerAtM = (timerRoot.power.timerAtM + 5) % 60 }
                        }
                    }

                    Item { Layout.fillWidth: true }

                    // +5m / -5m quick nudges in countdown mode
                    Row {
                        visible: !timerRoot.power.timerRunning && timerRoot.power.timerMode === "in"
                        spacing: 5

                        Rectangle {
                            width: 40
                            height: 28
                            radius: timerRoot.power.rad6
                            color: sub5Ma.containsMouse ? timerRoot.power.cHoverTint : timerRoot.power.cPanelBg
                            border.width: 1
                            border.color: timerRoot.power.cHairline
                            scale: sub5Ma.pressed ? 0.94 : ((timerRoot.power.iosAnimOn && sub5Ma.containsMouse) ? 1.02 : 1.0)
                            Behavior on scale { enabled: timerRoot.power.iosAnimOn; NumberAnimation { duration: sub5Ma.pressed ? 90 : 220; easing.type: sub5Ma.pressed ? Easing.OutQuad : Easing.OutBack; easing.overshoot: 1.15 } }
                            Behavior on color { enabled: timerRoot.power.iosAnimOn; ColorAnimation { duration: 150 } }
                            Text { anchors.centerIn: parent; text: "-5m"; textFormat: Text.PlainText; font.family: timerRoot.power.fontMono; font.pixelSize: 10; font.weight: Font.Bold; color: timerRoot.power.cText }
                            MouseArea {
                                id: sub5Ma
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    timerRoot.power.timerDurationSec = Math.max(60, timerRoot.power.timerDurationSec - 300);
                                    timerRoot.power.timerRemainingSec = timerRoot.power.timerDurationSec;
                                }
                            }
                        }

                        Rectangle {
                            width: 40
                            height: 28
                            radius: timerRoot.power.rad6
                            color: add5Ma.containsMouse ? timerRoot.power.cHoverTint : timerRoot.power.cPanelBg
                            border.width: 1
                            border.color: timerRoot.power.cHairline
                            scale: add5Ma.pressed ? 0.94 : ((timerRoot.power.iosAnimOn && add5Ma.containsMouse) ? 1.02 : 1.0)
                            Behavior on scale { enabled: timerRoot.power.iosAnimOn; NumberAnimation { duration: add5Ma.pressed ? 90 : 220; easing.type: add5Ma.pressed ? Easing.OutQuad : Easing.OutBack; easing.overshoot: 1.15 } }
                            Behavior on color { enabled: timerRoot.power.iosAnimOn; ColorAnimation { duration: 150 } }
                            Text { anchors.centerIn: parent; text: "+5m"; textFormat: Text.PlainText; font.family: timerRoot.power.fontMono; font.pixelSize: 10; font.weight: Font.Bold; color: timerRoot.power.cText }
                            MouseArea {
                                id: add5Ma
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    timerRoot.power.timerDurationSec = Math.min(86400, timerRoot.power.timerDurationSec + 300);
                                    timerRoot.power.timerRemainingSec = timerRoot.power.timerDurationSec;
                                }
                            }
                        }
                    }
                }

                // Progress bar while running
                Rectangle {
                    visible: timerRoot.power.timerRunning
                    Layout.fillWidth: true
                    Layout.preferredHeight: 4
                    radius: 2
                    color: timerRoot.power.cHairline

                    Rectangle {
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: Math.round(parent.width * timerRoot.power.timerProgress)
                        radius: 2
                        color: timerRoot.power.cDanger
                    }
                }
            }
        }

        // 3. Duration Presets (Countdown mode) — GPU sliding capsule
        Rectangle {
            id: durSegTrack
            visible: timerRoot.power.timerMode === "in" && !timerRoot.power.timerRunning
            Layout.fillWidth: true
            Layout.preferredHeight: 34
            radius: timerRoot.power.rad8
            color: timerRoot.power.cTileBg
            border.width: 1
            border.color: timerRoot.power.cHairline

            readonly property int selIdx: timerRoot.idxBy(timerRoot.durationPresets, "sec", timerRoot.power.timerDurationSec)
            readonly property Item activeBtn: (selIdx >= 0 && tPresetRep.count > selIdx) ? tPresetRep.itemAt(selIdx) : null

            Rectangle {
                visible: durSegTrack.activeBtn !== null
                x: 3
                y: 3
                width: durSegTrack.activeBtn ? Math.round(durSegTrack.activeBtn.width) : 0
                height: durSegTrack.height - 6
                radius: timerRoot.power.rad6
                color: timerRoot.power.cAccent14
                border.width: 1
                border.color: timerRoot.power.cAccent

                transform: Translate {
                    x: durSegTrack.activeBtn ? Math.round(durSegTrack.activeBtn.x) : 0
                    Behavior on x {
                        enabled: timerRoot.power.iosAnimOn
                        NumberAnimation { duration: 240; easing.type: Easing.OutBack; easing.overshoot: 0.72 }
                    }
                }
                Behavior on width {
                    enabled: timerRoot.power.iosAnimOn
                    NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
                }
            }

            RowLayout {
                anchors.fill: parent
                anchors.margins: 3
                spacing: 4

                Repeater {
                    id: tPresetRep
                    model: timerRoot.durationPresets
                    delegate: Rectangle {
                        id: tPreset
                        required property var modelData
                        readonly property bool sel: timerRoot.power.timerDurationSec === modelData.sec

                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        Layout.fillHeight: true
                        radius: timerRoot.power.rad6
                        color: (!sel && tpMa.containsMouse) ? timerRoot.power.cHoverTint : "transparent"
                        scale: tpMa.pressed ? 0.94 : ((timerRoot.power.iosAnimOn && tpMa.containsMouse && !sel) ? 1.02 : 1.0)
                        Behavior on scale {
                            enabled: timerRoot.power.iosAnimOn
                            NumberAnimation { duration: tpMa.pressed ? 90 : 220; easing.type: tpMa.pressed ? Easing.OutQuad : Easing.OutBack; easing.overshoot: 1.15 }
                        }
                        Behavior on color { enabled: timerRoot.power.iosAnimOn; ColorAnimation { duration: 150 } }

                        Text {
                            anchors.centerIn: parent
                            text: tPreset.modelData.label
                            textFormat: Text.PlainText
                            font.family: timerRoot.power.fontMono
                            font.pixelSize: 11
                            font.weight: tPreset.sel ? Font.Bold : Font.Medium
                            color: tPreset.sel ? timerRoot.power.cAccent : timerRoot.power.cText
                            Behavior on color { enabled: timerRoot.power.iosAnimOn; ColorAnimation { duration: 150 } }
                        }

                        MouseArea {
                            id: tpMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                timerRoot.power.timerDurationSec = tPreset.modelData.sec;
                                timerRoot.power.timerRemainingSec = tPreset.modelData.sec;
                            }
                        }
                    }
                }
            }
        }

        // 4. Target Action Selector — 4 equal-width buttons with GPU sliding highlight
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 5

            Text {
                text: "ACTION ON COMPLETE"
                textFormat: Text.PlainText
                font.family: timerRoot.power.fontMono
                font.pixelSize: 10
                font.weight: Font.Bold
                font.letterSpacing: 0.8
                color: timerRoot.power.cTextDim
            }

            Rectangle {
                id: tActTrack
                Layout.fillWidth: true
                Layout.preferredHeight: 36
                radius: timerRoot.power.rad8
                color: timerRoot.power.cTileBg
                border.width: 1
                border.color: timerRoot.power.cHairline

                readonly property int selIdx: timerRoot.idxBy(timerRoot.power.automationActions, "id", timerRoot.power.timerTargetAction)
                readonly property Item activeBtn: (selIdx >= 0 && tActRep.count > selIdx) ? tActRep.itemAt(selIdx) : null

                Rectangle {
                    visible: tActTrack.activeBtn !== null
                    x: 3
                    y: 3
                    width: tActTrack.activeBtn ? Math.round(tActTrack.activeBtn.width) : 0
                    height: tActTrack.height - 6
                    radius: timerRoot.power.rad6
                    color: timerRoot.power.cAccent14
                    border.width: 1
                    border.color: timerRoot.power.cAccent

                    transform: Translate {
                        x: tActTrack.activeBtn ? Math.round(tActTrack.activeBtn.x) : 0
                        Behavior on x {
                            enabled: timerRoot.power.iosAnimOn
                            NumberAnimation { duration: 240; easing.type: Easing.OutBack; easing.overshoot: 0.72 }
                        }
                    }
                    Behavior on width {
                        enabled: timerRoot.power.iosAnimOn
                        NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
                    }
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 3
                    spacing: 4

                    Repeater {
                        id: tActRep
                        model: timerRoot.power.automationActions
                        delegate: Rectangle {
                            id: actBtn
                            required property var modelData
                            readonly property bool sel: timerRoot.power.timerTargetAction === modelData.id

                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            Layout.fillHeight: true
                            radius: timerRoot.power.rad6
                            color: (!sel && actMa.containsMouse) ? timerRoot.power.cHoverTint : "transparent"
                            scale: actMa.pressed ? 0.94 : ((timerRoot.power.iosAnimOn && actMa.containsMouse && !sel) ? 1.02 : 1.0)
                            Behavior on scale {
                                enabled: timerRoot.power.iosAnimOn
                                NumberAnimation { duration: actMa.pressed ? 90 : 220; easing.type: actMa.pressed ? Easing.OutQuad : Easing.OutBack; easing.overshoot: 1.15 }
                            }
                            Behavior on color { enabled: timerRoot.power.iosAnimOn; ColorAnimation { duration: 150 } }

                            Text {
                                anchors.centerIn: parent
                                text: actBtn.modelData.label
                                textFormat: Text.PlainText
                                font.family: timerRoot.power.fontSans
                                font.pixelSize: 11
                                font.weight: actBtn.sel ? Font.DemiBold : Font.Medium
                                color: actBtn.sel ? timerRoot.power.cAccent : timerRoot.power.cText
                                Behavior on color { enabled: timerRoot.power.iosAnimOn; ColorAnimation { duration: 150 } }
                            }

                            MouseArea {
                                id: actMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: if (!timerRoot.power.timerRunning) timerRoot.power.timerTargetAction = actBtn.modelData.id
                            }
                        }
                    }
                }
            }
        }

        // 5. Start / Cancel Primary Button (Level 4: 40px)
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 40
            radius: timerRoot.power.rad8
            color: timerRoot.power.timerRunning
                   ? (startMa.containsMouse ? Qt.darker(timerRoot.power.cDanger, 1.08) : timerRoot.power.cDanger)
                   : (startMa.containsMouse ? Qt.lighter(timerRoot.power.cAccent, 1.06) : timerRoot.power.cAccent)
            scale: startMa.pressed ? 0.94 : ((timerRoot.power.iosAnimOn && startMa.containsMouse) ? 1.02 : 1.0)
            Behavior on scale {
                enabled: timerRoot.power.iosAnimOn
                NumberAnimation { duration: startMa.pressed ? 90 : 220; easing.type: startMa.pressed ? Easing.OutQuad : Easing.OutBack; easing.overshoot: 1.15 }
            }
            Behavior on color { enabled: timerRoot.power.iosAnimOn; ColorAnimation { duration: 150 } }

            Text {
                anchors.centerIn: parent
                text: timerRoot.power.timerRunning
                      ? "CANCEL TIMER"
                      : ("START TIMER → " + timerRoot.power.actionLabel(timerRoot.power.timerTargetAction).toUpperCase())
                textFormat: Text.PlainText
                font.family: timerRoot.power.fontMono
                font.pixelSize: 11
                font.weight: Font.Bold
                font.letterSpacing: 1
                color: timerRoot.power.cOnAccent
            }

            MouseArea {
                id: startMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (timerRoot.power.timerRunning) {
                        timerRoot.power.timerRunning = false;
                        timerRoot.power.timerRemainingSec = timerRoot.power.timerDurationSec;
                        timerRoot.power.flashStatus("Timer cancelled");
                    } else if (timerRoot.power.timerMode === "at") {
                        timerRoot.power.startTimerAtTarget();
                    } else {
                        timerRoot.power.timerRemainingSec = timerRoot.power.timerDurationSec;
                        timerRoot.power.timerRunning = true;
                        timerRoot.power.flashStatus("Timer started · " + timerRoot.power.fmtDur(timerRoot.power.timerDurationSec));
                    }
                }
            }
        }
    }
}
