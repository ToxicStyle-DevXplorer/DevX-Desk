import QtQuick
import QtQuick.Layouts
import "../../theme"
import "../../services"

Rectangle {
    id: wing
    required property var power

    radius: power.r(20)
    color: power.cCard
    border.width: 1
    border.color: power.cBorder

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 14
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            Text {
                text: "Power & Session"
                font.family: power.fontUi
                font.pixelSize: power.fs(13)
                font.bold: true
                color: power.cText
            }
            Item { Layout.fillWidth: true }
            Rectangle {
                height: 20
                width: guardPillT.implicitWidth + 12
                radius: power.r(7)
                color: Qt.alpha(power.requireConfirm ? power.cAccent : power.cWarning, 0.14)
                Text {
                    id: guardPillT
                    anchors.centerIn: parent
                    text: power.requireConfirm ? ("Guard " + power.confirmSec + "s") : "Instant"
                    font.family: power.fontUi
                    font.pixelSize: 10
                    font.bold: true
                    color: power.requireConfirm ? power.cAccent : power.cWarning
                }
            }
        }

        // Компактная 2×3 сетка действий (без растягивания в гигантские блоки!)
        GridLayout {
            Layout.fillWidth: true
            columns: 2
            rowSpacing: 8
            columnSpacing: 8

            Repeater {
                model: power.actions

                delegate: Rectangle {
                    id: actCard
                    required property var modelData
                    required property int index

                    readonly property bool isSelected: power.currentIndex === index
                    readonly property bool isCardConfirming: power.confirmActionId === modelData.id
                    readonly property color cardTint: modelData.tint

                    Layout.fillWidth: true
                    Layout.preferredHeight: 92
                    radius: power.r(14)
                    color: isCardConfirming
                           ? Qt.alpha(power.cDanger, 0.18)
                           : (isSelected ? Qt.alpha(cardTint, power.isDark ? 0.16 : 0.12) : (cardMouse.containsMouse ? Qt.alpha(power.cText, 0.05) : power.cElevated))
                    border.width: (isCardConfirming || isSelected) ? 1.5 : 1
                    border.color: isCardConfirming
                                  ? power.cDanger
                                  : (isSelected ? cardTint : (cardMouse.containsMouse ? power.cBorderActive : power.cBorder))

                    scale: cardMouse.pressed ? 0.96 : ((power.hoverFx && cardMouse.containsMouse && !isSelected) ? 1.02 : 1.0)
                    Behavior on scale { NumberAnimation { duration: power.dur(170); easing.type: power.easeEmph; easing.overshoot: power.overshoot } }
                    Behavior on border.color { ColorAnimation { duration: power.dur(140) } }
                    Behavior on color { ColorAnimation { duration: power.dur(140) } }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 4

                        RowLayout {
                            Layout.fillWidth: true
                            Rectangle {
                                width: 32; height: 32
                                radius: power.iconKind === "circle" ? 16 : (power.iconKind === "square" ? 6 : power.r(9))
                                color: isCardConfirming ? power.cDanger : Qt.alpha(cardTint, isSelected ? 0.22 : 0.14)
                                Text {
                                    anchors.centerIn: parent
                                    text: actCard.modelData.icon
                                    font.family: power.fontMono
                                    font.pixelSize: 16
                                    color: isCardConfirming ? "#ffffff" : cardTint
                                }
                            }
                            Item { Layout.fillWidth: true }
                            Rectangle {
                                width: 20; height: 20; radius: power.r(6)
                                color: isSelected ? cardTint : power.cCard
                                border.width: 1; border.color: isSelected ? cardTint : power.cBorder
                                Text {
                                    anchors.centerIn: parent
                                    text: actCard.modelData.hotkey
                                    font.family: power.fontMono
                                    font.pixelSize: 9
                                    font.bold: true
                                    color: isSelected ? "#ffffff" : power.cTextDim
                                }
                            }
                        }

                        Item { Layout.fillHeight: true }

                        Text {
                            Layout.fillWidth: true
                            text: isCardConfirming ? "Confirm?" : actCard.modelData.title
                            font.family: power.fontUi
                            font.pixelSize: power.fs(12)
                            font.bold: true
                            color: isCardConfirming ? power.cDanger : power.cText
                            elide: Text.ElideRight
                        }

                        Text {
                            Layout.fillWidth: true
                            text: actCard.modelData.desc
                            font.family: power.fontUi
                            font.pixelSize: power.fs(10)
                            color: isCardConfirming ? power.cDanger : power.cTextDim
                            elide: Text.ElideRight
                        }
                    }

                    MouseArea {
                        id: cardMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: power.selectIndex(actCard.index)
                        onClicked: power.triggerAction(actCard.modelData)
                    }
                }
            }
        }

        // Главная кнопка выполнения
        Rectangle {
            readonly property bool confirmingCurrent: power.isConfirming && power.confirmActionId === power.selectedAction.id
            Layout.fillWidth: true
            Layout.preferredHeight: 40
            radius: power.r(12)
            color: confirmingCurrent ? power.cDanger : power.selectedAction.tint
            scale: execMouse.pressed ? 0.96 : ((power.hoverFx && execMouse.containsMouse) ? 1.02 : 1.0)
            Behavior on scale { NumberAnimation { duration: power.dur(160); easing.type: power.easeEmph; easing.overshoot: power.overshoot } }
            Behavior on color { ColorAnimation { duration: power.dur(160) } }

            Text {
                anchors.centerIn: parent
                text: parent.confirmingCurrent
                      ? ("Confirm: " + power.selectedAction.title + " [↵]")
                      : (power.selectedAction.title + "  [↵]")
                font.family: power.fontUi
                font.pixelSize: power.fs(12)
                font.bold: true
                color: "#ffffff"
            }

            MouseArea {
                id: execMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: power.triggerAction(power.selectedAction)
            }
        }

        Item { Layout.fillHeight: true }

        // Компактный блок Caffeine (Не усыплять)
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: cafCol.implicitHeight + 20
            radius: power.r(14)
            color: power.keepAwake ? Qt.alpha(power.cAccent, 0.14) : power.cElevated
            border.width: 1
            border.color: power.keepAwake ? power.cAccent : power.cBorder

            ColumnLayout {
                id: cafCol
                anchors.fill: parent
                anchors.margins: 10
                spacing: 8

                RowLayout {
                    Layout.fillWidth: true
                    ColumnLayout {
                        Layout.fillWidth: true; spacing: 0
                        Text {
                            text: "Keep Awake (Caffeine)"
                            font.family: power.fontUi
                            font.pixelSize: power.fs(12)
                            font.bold: true
                            color: power.keepAwake ? power.cAccent : power.cText
                        }
                        Text {
                            text: power.keepAwake
                                  ? (power.keepAwakeUntil > 0 ? ("Remaining " + power.fmtLeft(Math.max(0, power.keepAwakeUntil - power.nowMs))) : "Active until disabled")
                                  : "Temporarily prevent auto-sleep"
                            font.family: power.fontUi
                            font.pixelSize: 10
                            color: power.cTextDim
                        }
                    }
                    PowerToggle_UX {
                        power: wing.power
                        checked: power.keepAwake
                        onToggled: (v) => power.setKeepAwake(v ? 0 : -1)
                    }
                }

                PowerSegmentedTrack_UX {
                    power: wing.power
                    trackHeight: 28
                    active: power.keepAwake
                    currentValue: power.keepAwakeMins
                    items: [
                        { value: 30,  label: "30m" },
                        { value: 60,  label: "1h" },
                        { value: 120, label: "2h" },
                        { value: 240, label: "4h" },
                        { value: 0,   label: "∞" }
                    ]
                    onSelected: (v) => power.setKeepAwake(v)
                }
            }
        }
    }
}
