pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts

Item {
    id: coffeeRoot

    required property var power

    implicitHeight: coffeeCol.implicitHeight

    readonly property var durationPresets: [
        { "mins": 15,  "label": "15m" },
        { "mins": 30,  "label": "30m" },
        { "mins": 60,  "label": "1h"  },
        { "mins": 120, "label": "2h"  },
        { "mins": 240, "label": "4h"  },
        { "mins": 480, "label": "8h"  },
        { "mins": 0,   "label": "∞"   }
    ]

    readonly property var policyRows: [
        {
            "key": "screen",
            "title": "No Screen Dim / Off",
            "sub": "Blocks DPMS sleep & idle screen-off",
            "badge": "IDLE"
        },
        {
            "key": "lock",
            "title": "No Auto-Lock",
            "sub": "Prevents automatic session lock while idle",
            "badge": "LOCK"
        },
        {
            "key": "lid",
            "title": "Ignore Lid Close & Sleep",
            "sub": "systemd-inhibit blocks suspend & lid switch",
            "badge": "LID · SLEEP"
        }
    ]

    function policyEnabled(key: string): bool {
        if (key === "screen") return power.coffeeBlockScreen;
        if (key === "lock") return power.coffeeBlockLock;
        return power.coffeeBlockLid;
    }

    function togglePolicy(key: string): void {
        power._coffeeUserDirty = true;
        if (key === "screen") power.coffeeBlockScreen = !power.coffeeBlockScreen;
        else if (key === "lock") power.coffeeBlockLock = !power.coffeeBlockLock;
        else power.coffeeBlockLid = !power.coffeeBlockLid;
        power.savePowerCfgNow();
    }

    function durationPresetIdx(mins: int): int {
        for (let i = 0; i < durationPresets.length; i++) {
            if (durationPresets[i].mins === mins) return i;
        }
        return -1;
    }

    ColumnLayout {
        id: coffeeCol
        anchors.left: parent.left
        anchors.right: parent.right
        spacing: 10

        // 1. Hero Coffee Status Card
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: heroCol.implicitHeight + 24
            radius: coffeeRoot.power.rad10
            color: coffeeRoot.power.keepAwake ? coffeeRoot.power.cWarning16 : coffeeRoot.power.cTileBg
            border.width: 1
            border.color: coffeeRoot.power.keepAwake
                          ? Qt.alpha(coffeeRoot.power.cWarning, 0.55)
                          : coffeeRoot.power.cHairline
            Behavior on color { enabled: coffeeRoot.power.iosAnimOn; ColorAnimation { duration: 150 } }
            Behavior on border.color { enabled: coffeeRoot.power.iosAnimOn; ColorAnimation { duration: 150 } }

            ColumnLayout {
                id: heroCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.margins: 14
                spacing: 8

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Text {
                        text: coffeeRoot.power.keepAwake ? "☕ AWAKE · INHIBITING" : "☕ COFFEE STANDBY"
                        textFormat: Text.PlainText
                        font.family: coffeeRoot.power.fontMono
                        font.pixelSize: 11
                        font.weight: Font.Bold
                        font.letterSpacing: 1
                        color: coffeeRoot.power.keepAwake ? coffeeRoot.power.cWarning : coffeeRoot.power.cTextDim
                    }

                    Item { Layout.fillWidth: true }

                    // Live systemd-inhibit lock indicator
                    Rectangle {
                        Layout.preferredHeight: 20
                        Layout.preferredWidth: inhBadgeTxt.implicitWidth + 14
                        radius: coffeeRoot.power.rad6
                        color: coffeeRoot.power.coffeeInhibitRunning
                               ? coffeeRoot.power.cSuccess16
                               : coffeeRoot.power.cPanelBg
                        border.width: 1
                        border.color: coffeeRoot.power.coffeeInhibitRunning
                                      ? Qt.alpha(coffeeRoot.power.cSuccess, 0.55)
                                      : coffeeRoot.power.cHairline

                        Text {
                            id: inhBadgeTxt
                            anchors.centerIn: parent
                            text: coffeeRoot.power.coffeeInhibitRunning ? "● INHIBITOR LOCKED" : "○ IDLE"
                            textFormat: Text.PlainText
                            font.family: coffeeRoot.power.fontMono
                            font.pixelSize: 9
                            font.weight: Font.Bold
                            color: coffeeRoot.power.coffeeInhibitRunning
                                   ? coffeeRoot.power.cSuccess
                                   : coffeeRoot.power.cTextDim
                        }
                    }
                }

                // Big remaining time / infinity readout
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Text {
                        text: !coffeeRoot.power.keepAwake
                              ? "OFF"
                              : (coffeeRoot.power.keepAwakeUntil > 0
                                 ? coffeeRoot.power.fmtLeft(coffeeRoot.power.keepAwakeUntil - coffeeRoot.power.nowMs)
                                 : "∞ INFINITE")
                        textFormat: Text.PlainText
                        font.family: coffeeRoot.power.fontMono
                        font.pixelSize: 28
                        font.weight: Font.Bold
                        color: coffeeRoot.power.keepAwake ? coffeeRoot.power.cText : coffeeRoot.power.cTextDim
                    }

                    Item { Layout.fillWidth: true }

                    // Active inhibit scope badges
                    Row {
                        spacing: 5
                        visible: coffeeRoot.power.keepAwake

                        Repeater {
                            model: [
                                { "label": "SCREEN", "on": coffeeRoot.power.coffeeBlockScreen },
                                { "label": "LOCK",   "on": coffeeRoot.power.coffeeBlockLock   },
                                { "label": "LID",    "on": coffeeRoot.power.coffeeBlockLid    }
                            ]

                            delegate: Rectangle {
                                required property var modelData
                                visible: modelData.on
                                height: 20
                                width: scopeTxt.implicitWidth + 10
                                radius: coffeeRoot.power.rad6
                                color: coffeeRoot.power.cPanelBg
                                border.width: 1
                                border.color: Qt.alpha(coffeeRoot.power.cWarning, 0.45)

                                Text {
                                    id: scopeTxt
                                    anchors.centerIn: parent
                                    text: parent.modelData.label
                                    textFormat: Text.PlainText
                                    font.family: coffeeRoot.power.fontMono
                                    font.pixelSize: 9
                                    font.weight: Font.Bold
                                    color: coffeeRoot.power.cWarning
                                }
                            }
                        }
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: coffeeRoot.power.keepAwake
                          ? (coffeeRoot.power.keepAwakeUntil > 0
                             ? ("Awake until " + coffeeRoot.power.fmtClock(coffeeRoot.power.keepAwakeUntil) + " · hotkey [C] toggles")
                             : "Staying awake indefinitely · closes safely to background · [C] toggles")
                          : "Keep display, lockscreen and laptop lid sleep inhibited even when overlay closes"
                    textFormat: Text.PlainText
                    font.family: coffeeRoot.power.fontSans
                    font.pixelSize: 11
                    color: coffeeRoot.power.cTextDim
                    elide: Text.ElideRight
                }
            }
        }

        // 2. Main Brew / Stop Action Button (Level 4: 40px primary CTA)
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 40
            radius: coffeeRoot.power.rad8
            color: coffeeRoot.power.keepAwake
                   ? (brewMa.containsMouse ? Qt.darker(coffeeRoot.power.cDanger, 1.08) : coffeeRoot.power.cDanger)
                   : (brewMa.containsMouse ? Qt.lighter(coffeeRoot.power.cAccent, 1.06) : coffeeRoot.power.cAccent)
            scale: brewMa.pressed ? 0.94 : ((coffeeRoot.power.iosAnimOn && brewMa.containsMouse) ? 1.02 : 1.0)
            Behavior on scale {
                enabled: coffeeRoot.power.iosAnimOn
                NumberAnimation { duration: brewMa.pressed ? 90 : 220; easing.type: brewMa.pressed ? Easing.OutQuad : Easing.OutBack; easing.overshoot: 1.15 }
            }
            Behavior on color { enabled: coffeeRoot.power.iosAnimOn; ColorAnimation { duration: 150 } }

            Text {
                anchors.centerIn: parent
                text: coffeeRoot.power.keepAwake ? "STOP COFFEE MODE  [C]" : "☕ BREW COFFEE (KEEP AWAKE)  [C]"
                textFormat: Text.PlainText
                font.family: coffeeRoot.power.fontMono
                font.pixelSize: 11
                font.weight: Font.Bold
                font.letterSpacing: 1
                color: coffeeRoot.power.cOnAccent
            }

            MouseArea {
                id: brewMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: coffeeRoot.power.toggleCoffeeQuick()
            }
        }

        // 3. Duration Preset Pills
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 6

            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: "DURATION PRESETS"
                    textFormat: Text.PlainText
                    font.family: coffeeRoot.power.fontMono
                    font.pixelSize: 10
                    font.weight: Font.Bold
                    font.letterSpacing: 1
                    color: coffeeRoot.power.cTextDim
                }
                Item { Layout.fillWidth: true }
                Text {
                    text: coffeeRoot.power.keepAwake
                          ? (coffeeRoot.power.keepAwakeUntil > 0 ? "Timed" : "Infinite")
                          : "Click to brew"
                    textFormat: Text.PlainText
                    font.family: coffeeRoot.power.fontMono
                    font.pixelSize: 10
                    color: coffeeRoot.power.cTextDim
                }
            }

            Rectangle {
                id: coffeeDurTrack
                Layout.fillWidth: true
                Layout.preferredHeight: 36
                radius: coffeeRoot.power.rad8
                color: coffeeRoot.power.cTileBg
                border.width: 1
                border.color: coffeeRoot.power.cHairline

                readonly property int selIdx: coffeeRoot.power.keepAwake ? coffeeRoot.durationPresetIdx(coffeeRoot.power.keepAwakeMins) : -1
                readonly property Item activeBtn: (selIdx >= 0 && coffeeDurRep.count > selIdx) ? coffeeDurRep.itemAt(selIdx) : null

                Rectangle {
                    visible: coffeeDurTrack.activeBtn !== null
                    x: 3
                    y: 3
                    width: coffeeDurTrack.activeBtn ? Math.round(coffeeDurTrack.activeBtn.width) : 0
                    height: coffeeDurTrack.height - 6
                    radius: coffeeRoot.power.rad6
                    color: coffeeRoot.power.cWarning16
                    border.width: 1
                    border.color: coffeeRoot.power.cWarning

                    transform: Translate {
                        x: coffeeDurTrack.activeBtn ? Math.round(coffeeDurTrack.activeBtn.x) : 0
                        Behavior on x {
                            enabled: coffeeRoot.power.iosAnimOn
                            NumberAnimation { duration: 240; easing.type: Easing.OutBack; easing.overshoot: 0.72 }
                        }
                    }
                    Behavior on width {
                        enabled: coffeeRoot.power.iosAnimOn
                        NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
                    }
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 3
                    spacing: 4

                    Repeater {
                        id: coffeeDurRep
                        model: coffeeRoot.durationPresets

                        delegate: Rectangle {
                            id: durBtn
                            required property var modelData
                            readonly property bool sel: coffeeRoot.power.keepAwake && coffeeRoot.power.keepAwakeMins === modelData.mins

                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            Layout.fillHeight: true
                            radius: coffeeRoot.power.rad6
                            color: (!sel && durMa.containsMouse) ? coffeeRoot.power.cHoverTint : "transparent"
                            scale: durMa.pressed ? 0.94 : ((coffeeRoot.power.iosAnimOn && durMa.containsMouse && !sel) ? 1.02 : 1.0)
                            Behavior on scale {
                                enabled: coffeeRoot.power.iosAnimOn
                                NumberAnimation { duration: durMa.pressed ? 90 : 220; easing.type: durMa.pressed ? Easing.OutQuad : Easing.OutBack; easing.overshoot: 1.15 }
                            }
                            Behavior on color { enabled: coffeeRoot.power.iosAnimOn; ColorAnimation { duration: 150 } }

                            Text {
                                anchors.centerIn: parent
                                text: durBtn.modelData.label
                                textFormat: Text.PlainText
                                font.family: coffeeRoot.power.fontMono
                                font.pixelSize: 11
                                font.weight: durBtn.sel ? Font.Bold : Font.Medium
                                color: durBtn.sel ? coffeeRoot.power.cWarning : coffeeRoot.power.cText
                                Behavior on color { enabled: coffeeRoot.power.iosAnimOn; ColorAnimation { duration: 150 } }
                            }

                            MouseArea {
                                id: durMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: coffeeRoot.power.setKeepAwake(durBtn.modelData.mins)
                            }
                        }
                    }
                }
            }
        }

        // 4. Three Independent Inhibit Policy Toggles
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 6

            Text {
                text: "INHIBIT POLICIES"
                textFormat: Text.PlainText
                font.family: coffeeRoot.power.fontMono
                font.pixelSize: 10
                font.weight: Font.Bold
                font.letterSpacing: 1
                color: coffeeRoot.power.cTextDim
            }

            Repeater {
                model: coffeeRoot.policyRows

                delegate: Rectangle {
                    id: polRow
                    required property var modelData
                    readonly property bool isOn: coffeeRoot.policyEnabled(modelData.key)

                    Layout.fillWidth: true
                    Layout.preferredHeight: 46
                    radius: coffeeRoot.power.rad8
                    color: isOn ? coffeeRoot.power.cAccent14
                         : (polMa.containsMouse ? coffeeRoot.power.cHoverTint : coffeeRoot.power.cTileBg)
                    border.width: 1
                    border.color: isOn ? Qt.alpha(coffeeRoot.power.cAccent, 0.45) : coffeeRoot.power.cHairline
                    scale: polMa.pressed ? 0.97 : ((coffeeRoot.power.iosAnimOn && polMa.containsMouse) ? 1.01 : 1.0)
                    Behavior on scale {
                        enabled: coffeeRoot.power.iosAnimOn
                        NumberAnimation { duration: polMa.pressed ? 90 : 220; easing.type: polMa.pressed ? Easing.OutQuad : Easing.OutBack; easing.overshoot: 1.15 }
                    }
                    Behavior on color { enabled: coffeeRoot.power.iosAnimOn; ColorAnimation { duration: 150 } }
                    Behavior on border.color { enabled: coffeeRoot.power.iosAnimOn; ColorAnimation { duration: 150 } }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 10

                        // Checkbox indicator
                        Rectangle {
                            Layout.preferredWidth: 16
                            Layout.preferredHeight: 16
                            radius: 4
                            color: polRow.isOn ? coffeeRoot.power.cAccent : "transparent"
                            border.width: 1.5
                            border.color: polRow.isOn ? coffeeRoot.power.cAccent : coffeeRoot.power.cTextDim
                            scale: polMa.pressed ? 0.88 : 1.0
                            Behavior on scale {
                                enabled: coffeeRoot.power.iosAnimOn
                                NumberAnimation { duration: polMa.pressed ? 90 : 220; easing.type: polMa.pressed ? Easing.OutQuad : Easing.OutBack; easing.overshoot: 1.15 }
                            }
                            Behavior on color { enabled: coffeeRoot.power.iosAnimOn; ColorAnimation { duration: 150 } }
                            Behavior on border.color { enabled: coffeeRoot.power.iosAnimOn; ColorAnimation { duration: 150 } }

                            Text {
                                anchors.centerIn: parent
                                visible: polRow.isOn
                                text: "✓"
                                textFormat: Text.PlainText
                                font.family: coffeeRoot.power.fontMono
                                font.pixelSize: 10
                                font.weight: Font.Bold
                                color: coffeeRoot.power.cOnAccent
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1

                            Text {
                                text: polRow.modelData.title
                                textFormat: Text.PlainText
                                font.family: coffeeRoot.power.fontSans
                                font.pixelSize: 12
                                font.weight: Font.DemiBold
                                color: coffeeRoot.power.cText
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }

                            Text {
                                text: polRow.modelData.sub
                                textFormat: Text.PlainText
                                font.family: coffeeRoot.power.fontSans
                                font.pixelSize: 10
                                color: coffeeRoot.power.cTextDim
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                        }

                        Rectangle {
                            Layout.preferredHeight: 20
                            Layout.preferredWidth: polBadgeTxt.implicitWidth + 10
                            radius: coffeeRoot.power.rad6
                            color: coffeeRoot.power.cPanelBg
                            border.width: 1
                            border.color: polRow.isOn ? Qt.alpha(coffeeRoot.power.cAccent, 0.45) : coffeeRoot.power.cHairline

                            Text {
                                id: polBadgeTxt
                                anchors.centerIn: parent
                                text: polRow.modelData.badge
                                textFormat: Text.PlainText
                                font.family: coffeeRoot.power.fontMono
                                font.pixelSize: 9
                                font.weight: Font.Bold
                                color: polRow.isOn ? coffeeRoot.power.cAccent : coffeeRoot.power.cTextDim
                            }
                        }
                    }

                    MouseArea {
                        id: polMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: coffeeRoot.togglePolicy(polRow.modelData.key)
                    }
                }
            }
        }
    }
}
