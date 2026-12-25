pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts

Item {
    id: displayRoot

    required property var power

    implicitHeight: displayCol.implicitHeight

    readonly property var screenOffPresets: [
        { "sec": 0,    "label": "Off" },
        { "sec": 60,   "label": "1m"  },
        { "sec": 180,  "label": "3m"  },
        { "sec": 300,  "label": "5m"  },
        { "sec": 600,  "label": "10m" },
        { "sec": 1800, "label": "30m" }
    ]

    readonly property var lockPresets: [
        { "sec": 0,    "label": "Off" },
        { "sec": 120,  "label": "2m"  },
        { "sec": 300,  "label": "5m"  },
        { "sec": 600,  "label": "10m" },
        { "sec": 900,  "label": "15m" },
        { "sec": 1800, "label": "30m" }
    ]

    readonly property var suspendPresets: [
        { "sec": 0,    "label": "Off" },
        { "sec": 600,  "label": "10m" },
        { "sec": 900,  "label": "15m" },
        { "sec": 1800, "label": "30m" },
        { "sec": 3600, "label": "1h"  },
        { "sec": 7200, "label": "2h"  }
    ]

    readonly property var nightOffPresets: [
        { "sec": 60,  "label": "1m" },
        { "sec": 120, "label": "2m" },
        { "sec": 180, "label": "3m" },
        { "sec": 300, "label": "5m" }
    ]

    ColumnLayout {
        id: displayCol
        anchors.left: parent.left
        anchors.right: parent.right
        spacing: 10

        // 1. Idle Policy Header + Master Toggle + Respect Inhibitors
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 42
            radius: displayRoot.power.rad8
            color: displayRoot.power.cTileBg
            border.width: 1
            border.color: displayRoot.power.cHairline

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 10
                spacing: 8

                Text {
                    text: "IDLE POLICY"
                    textFormat: Text.PlainText
                    font.family: displayRoot.power.fontMono
                    font.pixelSize: 10
                    font.weight: Font.Bold
                    font.letterSpacing: 1
                    color: displayRoot.power.cText
                }

                Item { Layout.fillWidth: true }

                // Respect App Inhibitors toggle
                Rectangle {
                    Layout.preferredHeight: 24
                    Layout.preferredWidth: inhTxt.implicitWidth + 14
                    radius: displayRoot.power.rad6
                    color: displayRoot.power.respectInhibit ? displayRoot.power.cAccent14 : "transparent"
                    border.width: 1
                    border.color: displayRoot.power.respectInhibit
                                  ? Qt.alpha(displayRoot.power.cAccent, 0.45)
                                  : displayRoot.power.cHairline

                    Text {
                        id: inhTxt
                        anchors.centerIn: parent
                        text: displayRoot.power.respectInhibit ? "INHIBIT ON" : "INHIBIT OFF"
                        textFormat: Text.PlainText
                        font.family: displayRoot.power.fontMono
                        font.pixelSize: 9
                        font.weight: Font.Bold
                        color: displayRoot.power.respectInhibit ? displayRoot.power.cAccent : displayRoot.power.cTextDim
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            displayRoot.power.respectInhibit = !displayRoot.power.respectInhibit;
                            displayRoot.power.savePowerCfg();
                        }
                    }
                }

                // Master Idle Enabled toggle
                Rectangle {
                    Layout.preferredHeight: 24
                    Layout.preferredWidth: idleEnTxt.implicitWidth + 16
                    radius: displayRoot.power.rad6
                    color: displayRoot.power.idleEnabled ? displayRoot.power.cSuccess16 : displayRoot.power.cDanger16
                    border.width: 1
                    border.color: displayRoot.power.idleEnabled
                                  ? Qt.alpha(displayRoot.power.cSuccess, 0.55)
                                  : Qt.alpha(displayRoot.power.cDanger, 0.55)

                    Text {
                        id: idleEnTxt
                        anchors.centerIn: parent
                        text: displayRoot.power.idleEnabled ? "ACTIVE" : "PAUSED"
                        textFormat: Text.PlainText
                        font.family: displayRoot.power.fontMono
                        font.pixelSize: 9
                        font.weight: Font.Bold
                        color: displayRoot.power.idleEnabled ? displayRoot.power.cSuccess : displayRoot.power.cDanger
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            displayRoot.power.idleEnabled = !displayRoot.power.idleEnabled;
                            displayRoot.power.savePowerCfg();
                            displayRoot.power.flashStatus(displayRoot.power.idleEnabled ? "Idle policy active" : "Idle policy paused");
                        }
                    }
                }
            }
        }

        // Coffee Mode override banner (when active)
        Rectangle {
            visible: displayRoot.power.keepAwake
            Layout.fillWidth: true
            Layout.preferredHeight: 30
            radius: displayRoot.power.rad8
            color: displayRoot.power.cWarning16
            border.width: 1
            border.color: Qt.alpha(displayRoot.power.cWarning, 0.5)

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 10

                Text {
                    text: "☕ Coffee Mode is inhibiting idle timers"
                    textFormat: Text.PlainText
                    font.family: displayRoot.power.fontSans
                    font.pixelSize: 11
                    font.weight: Font.Medium
                    color: displayRoot.power.cWarning
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                }

                Text {
                    text: "MANAGE →"
                    textFormat: Text.PlainText
                    font.family: displayRoot.power.fontMono
                    font.pixelSize: 10
                    font.weight: Font.Bold
                    color: displayRoot.power.cWarning
                }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: displayRoot.power.switchCenterTab(3)
            }
        }

        // 2. Screen Off Timeout
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 5
            opacity: displayRoot.power.idleEnabled ? 1.0 : 0.45

            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: "SCREEN OFF (DPMS)"
                    textFormat: Text.PlainText
                    font.family: displayRoot.power.fontMono
                    font.pixelSize: 10
                    font.weight: Font.Bold
                    font.letterSpacing: 0.8
                    color: displayRoot.power.cTextDim
                }
                Item { Layout.fillWidth: true }
                Text {
                    text: displayRoot.power.fmtDur(displayRoot.power.screenOffSec)
                    textFormat: Text.PlainText
                    font.family: displayRoot.power.fontMono
                    font.pixelSize: 10
                    font.weight: Font.Bold
                    color: displayRoot.power.cText
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 5

                Repeater {
                    model: displayRoot.screenOffPresets
                    delegate: Rectangle {
                        id: soBtn
                        required property var modelData
                        readonly property bool sel: displayRoot.power.screenOffSec === modelData.sec

                        Layout.fillWidth: true
                        Layout.preferredHeight: 28
                        radius: displayRoot.power.rad8
                        color: sel ? displayRoot.power.cAccent14
                             : (soMa.containsMouse ? displayRoot.power.cHoverTint : displayRoot.power.cTileBg)
                        border.width: 1
                        border.color: sel ? displayRoot.power.cAccent : displayRoot.power.cHairline

                        Text {
                            anchors.centerIn: parent
                            text: soBtn.modelData.label
                            textFormat: Text.PlainText
                            font.family: displayRoot.power.fontMono
                            font.pixelSize: 11
                            font.weight: soBtn.sel ? Font.Bold : Font.Medium
                            color: soBtn.sel ? displayRoot.power.cAccent : displayRoot.power.cText
                        }

                        MouseArea {
                            id: soMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                displayRoot.power.screenOffSec = soBtn.modelData.sec;
                                displayRoot.power.savePowerCfg();
                            }
                        }
                    }
                }
            }
        }

        // 3. Auto-Lock Timeout
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 5
            opacity: displayRoot.power.idleEnabled ? 1.0 : 0.45

            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: "AUTO-LOCK"
                    textFormat: Text.PlainText
                    font.family: displayRoot.power.fontMono
                    font.pixelSize: 10
                    font.weight: Font.Bold
                    font.letterSpacing: 0.8
                    color: displayRoot.power.cTextDim
                }
                Item { Layout.fillWidth: true }
                Text {
                    text: displayRoot.power.fmtDur(displayRoot.power.lockSec)
                    textFormat: Text.PlainText
                    font.family: displayRoot.power.fontMono
                    font.pixelSize: 10
                    font.weight: Font.Bold
                    color: displayRoot.power.cText
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 5

                Repeater {
                    model: displayRoot.lockPresets
                    delegate: Rectangle {
                        id: lkBtn
                        required property var modelData
                        readonly property bool sel: displayRoot.power.lockSec === modelData.sec

                        Layout.fillWidth: true
                        Layout.preferredHeight: 28
                        radius: displayRoot.power.rad8
                        color: sel ? displayRoot.power.cAccent14
                             : (lkMa.containsMouse ? displayRoot.power.cHoverTint : displayRoot.power.cTileBg)
                        border.width: 1
                        border.color: sel ? displayRoot.power.cAccent : displayRoot.power.cHairline

                        Text {
                            anchors.centerIn: parent
                            text: lkBtn.modelData.label
                            textFormat: Text.PlainText
                            font.family: displayRoot.power.fontMono
                            font.pixelSize: 11
                            font.weight: lkBtn.sel ? Font.Bold : Font.Medium
                            color: lkBtn.sel ? displayRoot.power.cAccent : displayRoot.power.cText
                        }

                        MouseArea {
                            id: lkMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                displayRoot.power.lockSec = lkBtn.modelData.sec;
                                displayRoot.power.savePowerCfg();
                            }
                        }
                    }
                }
            }
        }

        // 4. Auto-Suspend Timeout
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 5
            opacity: displayRoot.power.idleEnabled ? 1.0 : 0.45

            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: "AUTO-SUSPEND"
                    textFormat: Text.PlainText
                    font.family: displayRoot.power.fontMono
                    font.pixelSize: 10
                    font.weight: Font.Bold
                    font.letterSpacing: 0.8
                    color: displayRoot.power.cTextDim
                }
                Item { Layout.fillWidth: true }
                Text {
                    text: displayRoot.power.fmtDur(displayRoot.power.suspendSec)
                    textFormat: Text.PlainText
                    font.family: displayRoot.power.fontMono
                    font.pixelSize: 10
                    font.weight: Font.Bold
                    color: displayRoot.power.cText
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 5

                Repeater {
                    model: displayRoot.suspendPresets
                    delegate: Rectangle {
                        id: spBtn
                        required property var modelData
                        readonly property bool sel: displayRoot.power.suspendSec === modelData.sec

                        Layout.fillWidth: true
                        Layout.preferredHeight: 28
                        radius: displayRoot.power.rad8
                        color: sel ? displayRoot.power.cAccent14
                             : (spMa.containsMouse ? displayRoot.power.cHoverTint : displayRoot.power.cTileBg)
                        border.width: 1
                        border.color: sel ? displayRoot.power.cAccent : displayRoot.power.cHairline

                        Text {
                            anchors.centerIn: parent
                            text: spBtn.modelData.label
                            textFormat: Text.PlainText
                            font.family: displayRoot.power.fontMono
                            font.pixelSize: 11
                            font.weight: spBtn.sel ? Font.Bold : Font.Medium
                            color: spBtn.sel ? displayRoot.power.cAccent : displayRoot.power.cText
                        }

                        MouseArea {
                            id: spMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                displayRoot.power.suspendSec = spBtn.modelData.sec;
                                displayRoot.power.savePowerCfg();
                            }
                        }
                    }
                }
            }
        }

        // 5. Night Schedule Card (Adaptive Idle)
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: nightCol.implicitHeight + 20
            radius: displayRoot.power.rad10
            color: displayRoot.power.adaptiveIdle ? displayRoot.power.cAccent14 : displayRoot.power.cTileBg
            border.width: 1
            border.color: displayRoot.power.adaptiveIdle
                          ? Qt.alpha(displayRoot.power.cAccent, 0.45)
                          : displayRoot.power.cHairline

            ColumnLayout {
                id: nightCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.margins: 10
                spacing: 8

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Text {
                        text: "NIGHT SCHEDULE"
                        textFormat: Text.PlainText
                        font.family: displayRoot.power.fontMono
                        font.pixelSize: 10
                        font.weight: Font.Bold
                        font.letterSpacing: 0.8
                        color: displayRoot.power.adaptiveIdle ? displayRoot.power.cAccent : displayRoot.power.cText
                    }

                    Text {
                        visible: displayRoot.power.adaptiveIdle && displayRoot.power.isNight
                        text: "● ACTIVE NOW"
                        textFormat: Text.PlainText
                        font.family: displayRoot.power.fontMono
                        font.pixelSize: 9
                        font.weight: Font.Bold
                        color: displayRoot.power.cInfo
                    }

                    Item { Layout.fillWidth: true }

                    Rectangle {
                        Layout.preferredHeight: 22
                        Layout.preferredWidth: nightToggleTxt.implicitWidth + 14
                        radius: displayRoot.power.rad6
                        color: displayRoot.power.adaptiveIdle ? displayRoot.power.cAccent : displayRoot.power.cPanelBg
                        border.width: 1
                        border.color: displayRoot.power.adaptiveIdle ? displayRoot.power.cAccent : displayRoot.power.cHairline

                        Text {
                            id: nightToggleTxt
                            anchors.centerIn: parent
                            text: displayRoot.power.adaptiveIdle ? "ON" : "OFF"
                            textFormat: Text.PlainText
                            font.family: displayRoot.power.fontMono
                            font.pixelSize: 9
                            font.weight: Font.Bold
                            color: displayRoot.power.adaptiveIdle ? displayRoot.power.cOnAccent : displayRoot.power.cTextDim
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                displayRoot.power.adaptiveIdle = !displayRoot.power.adaptiveIdle;
                                displayRoot.power.savePowerCfg();
                            }
                        }
                    }
                }

                // Lazy-loaded 24h schedule bar & controls (0 items created when adaptiveIdle is off)
                Loader {
                    Layout.fillWidth: true
                    active: displayRoot.power.adaptiveIdle
                    visible: active
                    sourceComponent: ColumnLayout {
                        spacing: 8

                        // 24h visual strip
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 2

                            Repeater {
                                model: 24
                                delegate: Rectangle {
                                    required property int index
                                    readonly property bool inNight: displayRoot.power.inRange(index, displayRoot.power.nightFrom, displayRoot.power.nightTo)
                                    readonly property bool isNow: index === displayRoot.power.nowHour

                                    Layout.fillWidth: true
                                    Layout.preferredHeight: isNow ? 12 : 8
                                    radius: 2
                                    color: isNow ? displayRoot.power.cWarning
                                         : (inNight ? displayRoot.power.cAccent : displayRoot.power.cHairline)
                                }
                            }
                        }

                        // Window hours + night DPMS presets
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            // From hour stepper
                            Rectangle {
                                Layout.preferredHeight: 24
                                Layout.preferredWidth: fromTxt.implicitWidth + 14
                                radius: displayRoot.power.rad6
                                color: displayRoot.power.cPanelBg
                                border.width: 1
                                border.color: displayRoot.power.cHairline

                                Text {
                                    id: fromTxt
                                    anchors.centerIn: parent
                                    text: "FROM " + displayRoot.power.pad2(displayRoot.power.nightFrom) + ":00"
                                    textFormat: Text.PlainText
                                    font.family: displayRoot.power.fontMono
                                    font.pixelSize: 10
                                    font.weight: Font.Medium
                                    color: displayRoot.power.cText
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        displayRoot.power.nightFrom = (displayRoot.power.nightFrom + 1) % 24;
                                        displayRoot.power.savePowerCfg();
                                    }
                                }
                            }

                            // To hour stepper
                            Rectangle {
                                Layout.preferredHeight: 24
                                Layout.preferredWidth: toTxt.implicitWidth + 14
                                radius: displayRoot.power.rad6
                                color: displayRoot.power.cPanelBg
                                border.width: 1
                                border.color: displayRoot.power.cHairline

                                Text {
                                    id: toTxt
                                    anchors.centerIn: parent
                                    text: "TO " + displayRoot.power.pad2(displayRoot.power.nightTo) + ":00"
                                    textFormat: Text.PlainText
                                    font.family: displayRoot.power.fontMono
                                    font.pixelSize: 10
                                    font.weight: Font.Medium
                                    color: displayRoot.power.cText
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        displayRoot.power.nightTo = (displayRoot.power.nightTo + 1) % 24;
                                        displayRoot.power.savePowerCfg();
                                    }
                                }
                            }

                            Item { Layout.fillWidth: true }

                            Repeater {
                                model: displayRoot.nightOffPresets
                                delegate: Rectangle {
                                    id: noBtn
                                    required property var modelData
                                    readonly property bool sel: displayRoot.power.nightScreenOffSec === modelData.sec

                                    Layout.preferredHeight: 24
                                    Layout.preferredWidth: 34
                                    radius: displayRoot.power.rad6
                                    color: sel ? displayRoot.power.cAccent : displayRoot.power.cPanelBg
                                    border.width: 1
                                    border.color: sel ? displayRoot.power.cAccent : displayRoot.power.cHairline

                                    Text {
                                        anchors.centerIn: parent
                                        text: noBtn.modelData.label
                                        textFormat: Text.PlainText
                                        font.family: displayRoot.power.fontMono
                                        font.pixelSize: 10
                                        font.weight: Font.Bold
                                        color: noBtn.sel ? displayRoot.power.cOnAccent : displayRoot.power.cText
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            displayRoot.power.nightScreenOffSec = noBtn.modelData.sec;
                                            displayRoot.power.savePowerCfg();
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
