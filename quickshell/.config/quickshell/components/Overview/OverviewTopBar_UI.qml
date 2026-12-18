// =========================================================================
// [UI] DEVX OVERVIEW — TOP STAMP, SEARCH, QUICK LAUNCH & TRANSIT BAR
// =========================================================================
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import "../../theme"
import "../../services"
import "../Shared"

                RowLayout {
    required property var host
    readonly property var ovWindow: host
    property alias searchInput: searchInput
                    Layout.fillWidth: true
                    Layout.leftMargin: 4
                    Layout.rightMargin: 2
                    spacing: 10

                    ColumnLayout {
                        spacing: 1
                        RowLayout {
                            spacing: 8
                            Rectangle {
                                width: 24; height: 24; radius: 12
                                color: ovWindow.cYamanote
                                border.width: 2
                                border.color: Qt.alpha("#ffffff", 0.35)
                                Text {
                                    anchors.centerIn: parent
                                    text: "JY"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 9
                                    font.bold: true
                                    color: "#101114"
                                }
                            }
                            Text {
                                text: "YAMANOTE // OVERVIEW"
                                color: ovWindow.cText
                                font.family: ovWindow.fontUi
                                font.pixelSize: ovWindow.fs(Math.min(20, ovWindow.sty.title))
                                font.bold: true
                            }
                        }
                        Text {
                            text: ovWindow.filteredClients.length + (ovWindow.filteredClients.length === 1 ? " train" : " trains") + " · JY-0" + ovWindow.activeWsId + " · " + ovWindow.sty.name
                            color: ovWindow.cTextDim
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: ovWindow.fs(10)
                        }
                    }

                    // Поиск
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: Math.round(38 * ovWindow.densK)
                        radius: ovWindow.r(19)
                        color: ovWindow.glass(ovWindow.cSurface, 0.78)
                        border.width: searchInput.activeFocus ? 1.5 : 1
                        border.color: searchInput.activeFocus ? ovWindow.cYamanote : ovWindow.glass(ovWindow.cText, 0.12)

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 10
                            spacing: 8

                            Text {
                                text: "\uf002"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: ovWindow.fs(12)
                                color: searchInput.activeFocus ? ovWindow.cYamanote : ovWindow.cTextDim
                            }

                            TextInput {
                                id: searchInput
                                Layout.fillWidth: true
                                focus: true
                                text: ovWindow.searchQuery
                                font.family: ovWindow.fontUi
                                font.pixelSize: ovWindow.fs(12)
                                color: ovWindow.cText
                                clip: true
                                selectByMouse: true
                                onTextChanged: ovWindow.searchQuery = text

                                Text {
                                    anchors.fill: parent
                                    verticalAlignment: Text.AlignVCenter
                                    text: "Search windows, @ws, #line (#dev, #web), :float..."
                                    font.family: ovWindow.fontUi
                                    font.pixelSize: ovWindow.fs(11)
                                    color: ovWindow.cTextDim
                                    visible: searchInput.text === ""
                                }

                                Keys.onEscapePressed: {
                                    if (ovWindow.draggedAddress !== "") ovWindow.resetDragState()
                                    else if (ovWindow.searchQuery !== "") ovWindow.searchQuery = ""
                                    else ovWindow.closeOverview()
                                }
                                Keys.onReturnPressed: (event) => {
                                    if (ovWindow.currentSelectedClient) ovWindow.focusClient(ovWindow.currentSelectedClient)
                                    event.accepted = true
                                }
                                Keys.onEnterPressed: (event) => {
                                    if (ovWindow.currentSelectedClient) ovWindow.focusClient(ovWindow.currentSelectedClient)
                                    event.accepted = true
                                }
                                Keys.onDownPressed: {
                                    if (ovWindow.filteredClients.length > 0) ovWindow.selectedWindowIdx = (ovWindow.selectedWindowIdx + 1) % ovWindow.filteredClients.length
                                }
                                Keys.onUpPressed: {
                                    if (ovWindow.filteredClients.length > 0) ovWindow.selectedWindowIdx = (ovWindow.selectedWindowIdx - 1 + ovWindow.filteredClients.length) % ovWindow.filteredClients.length
                                }
                                Keys.onRightPressed: (event) => {
                                    if (searchInput.text === "" && ovWindow.filteredClients.length > 0) {
                                        ovWindow.selectedWindowIdx = (ovWindow.selectedWindowIdx + 1) % ovWindow.filteredClients.length
                                        event.accepted = true
                                    }
                                }
                                Keys.onLeftPressed: (event) => {
                                    if (searchInput.text === "" && ovWindow.filteredClients.length > 0) {
                                        ovWindow.selectedWindowIdx = (ovWindow.selectedWindowIdx - 1 + ovWindow.filteredClients.length) % ovWindow.filteredClients.length
                                        event.accepted = true
                                    }
                                }
                                Keys.onTabPressed: {
                                    if (ovWindow.filteredClients.length > 0) ovWindow.selectedWindowIdx = (ovWindow.selectedWindowIdx + 1) % ovWindow.filteredClients.length
                                }
                                Keys.onPressed: (event) => {
                                    ovWindow.ctrlPressedDuringDrag = !!(event.modifiers & Qt.ControlModifier)
                                    ovWindow.shiftPressedDuringDrag = !!(event.modifiers & Qt.ShiftModifier)

                                    if (ovWindow.draggedAddress !== "" && (event.key === Qt.Key_Space || event.key === Qt.Key_T) && !event.isAutoRepeat) {
                                        ovWindow.pinCurrentWaypoint()
                                        event.accepted = true
                                        return
                                    }
                                    if (event.key >= Qt.Key_1 && event.key <= Qt.Key_9 && ((event.modifiers & Qt.AltModifier) || searchInput.text === "")) {
                                        ovWindow.switchWorkspace(event.key - Qt.Key_0)
                                        event.accepted = true
                                    } else if (event.key >= Qt.Key_F1 && event.key <= Qt.Key_F9) {
                                        ovWindow.switchWorkspace(event.key - Qt.Key_F1 + 1)
                                        event.accepted = true
                                    } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_J && ovWindow.filteredClients.length > 0) {
                                        ovWindow.selectedWindowIdx = (ovWindow.selectedWindowIdx + 1) % ovWindow.filteredClients.length
                                        event.accepted = true
                                    } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_K && ovWindow.filteredClients.length > 0) {
                                        ovWindow.selectedWindowIdx = (ovWindow.selectedWindowIdx - 1 + ovWindow.filteredClients.length) % ovWindow.filteredClients.length
                                        event.accepted = true
                                    } else if ((event.modifiers & Qt.ControlModifier) && (event.modifiers & Qt.ShiftModifier) && event.key === Qt.Key_W && ovWindow.currentSelectedClient) {
                                        ovWindow.forceKillWindow(ovWindow.currentSelectedClient.pid, ovWindow.currentSelectedClient.address)
                                        event.accepted = true
                                    } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_W && ovWindow.currentSelectedClient) {
                                        ovWindow.closeWindow(ovWindow.currentSelectedClient.address)
                                        event.accepted = true
                                    }
                                }
                                Keys.onReleased: (event) => {
                                    ovWindow.ctrlPressedDuringDrag = !!(event.modifiers & Qt.ControlModifier)
                                    ovWindow.shiftPressedDuringDrag = !!(event.modifiers & Qt.ShiftModifier)
                                }
                            }

                            Rectangle {
                                visible: ovWindow.searchQuery !== ""
                                width: 20; height: 20; radius: 10
                                color: clrM.containsMouse ? ovWindow.glass(ovWindow.cText, 0.14) : ovWindow.glass(ovWindow.cText, 0.06)
                                Text {
                                    anchors.centerIn: parent
                                    text: "\uf00d"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 10
                                    color: ovWindow.cTextDim
                                }
                                MouseArea {
                                    id: clrM
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: ovWindow.searchQuery = ""
                                }
                            }
                        }
                    }

                    // Блок быстрого запуска (+ Term, + Zen, + Dolphin)
                    Rectangle {
                        Layout.preferredHeight: 36
                        Layout.preferredWidth: quickLaunchRow.implicitWidth + 12
                        radius: ovWindow.r(18)
                        color: ovWindow.glass(ovWindow.cSurface, 0.78)
                        border.width: 1
                        border.color: ovWindow.glass(ovWindow.cText, 0.1)

                        Row {
                            id: quickLaunchRow
                            anchors.centerIn: parent
                            spacing: 4

                            Repeater {
                                model: [
                                    { label: "+ Term",    bins: ovWindow.termBins,    col: "#6CBB5A" },
                                    { label: "+ Zen",     bins: ovWindow.browserBins, col: "#FF9500" },
                                    { label: "+ Dolphin", bins: ovWindow.filesBins,   col: "#C1A470" }
                                ]
                                delegate: Rectangle {
                                    required property var modelData
                                    width: qlTxt.implicitWidth + 14
                                    height: 26
                                    radius: 13
                                    color: qlMa.containsMouse ? Qt.alpha(modelData.col, 0.24) : ovWindow.glass(ovWindow.cBg, 0.65)
                                    border.width: 1
                                    border.color: qlMa.containsMouse ? modelData.col : ovWindow.glass(ovWindow.cText, 0.12)
                                    scale: qlMa.pressed ? 0.94 : 1.0
                                    Behavior on scale { NumberAnimation { duration: ovWindow.dur(120) } }

                                    Text {
                                        id: qlTxt
                                        anchors.centerIn: parent
                                        text: modelData.label
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 10
                                        font.bold: true
                                        color: qlMa.containsMouse ? modelData.col : ovWindow.cText
                                    }

                                    MouseArea {
                                        id: qlMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: ovWindow.dispatchAppOnWorkspace(ovWindow.activeWsId, modelData.bins)
                                    }
                                }
                            }
                        }
                    }

                    // Переключатель TRANSIT HOLD
                    Rectangle {
                        id: transitHoldBtn
                        Layout.preferredHeight: 36
                        Layout.preferredWidth: trHoldRow.implicitWidth + 18
                        radius: ovWindow.r(18)
                        color: ovWindow.transitHoldMode ? Qt.alpha(ovWindow.cYamanote, 0.26) : (trHoldMa.containsMouse ? ovWindow.glass(ovWindow.cText, 0.1) : ovWindow.glass(ovWindow.cSurface, 0.78))
                        border.width: ovWindow.transitHoldMode ? 1.5 : 1
                        border.color: ovWindow.transitHoldMode ? ovWindow.cYamanote : ovWindow.glass(ovWindow.cText, 0.12)
                        scale: trHoldMa.pressed ? 0.95 : 1.0
                        Behavior on scale { NumberAnimation { duration: ovWindow.dur(140) } }

                        Row {
                            id: trHoldRow
                            anchors.centerIn: parent
                            spacing: 6
                            Rectangle {
                                width: 7; height: 7; radius: 3.5
                                anchors.verticalCenter: parent.verticalCenter
                                color: ovWindow.transitHoldMode ? ovWindow.cYamanote : ovWindow.cTextDim
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "TRANSIT"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 10
                                font.bold: true
                                color: ovWindow.transitHoldMode ? ovWindow.cYamanote : ovWindow.cText
                            }
                        }

                        MouseArea {
                            id: trHoldMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: ovWindow.transitHoldMode = !ovWindow.transitHoldMode
                        }
                    }

                    // Слайдер прозрачности (15%..100%)
                    Rectangle {
                        id: opacityPill
                        Layout.preferredHeight: 36
                        Layout.preferredWidth: 146
                        radius: ovWindow.r(18)
                        color: ovWindow.glass(ovWindow.cSurface, 0.78)
                        border.width: 1
                        border.color: ovWindow.userOpacityOverride >= 0 ? ovWindow.cYamanote : ovWindow.glass(ovWindow.cText, 0.1)

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 9
                            anchors.rightMargin: 9
                            spacing: 5

                            Rectangle {
                                width: 20; height: 20; radius: 10
                                color: opIconMa.containsMouse ? Qt.alpha(ovWindow.cYamanote, 0.25) : Qt.alpha(ovWindow.cText, 0.08)
                                Text {
                                    anchors.centerIn: parent
                                    text: "\uf06e"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 9
                                    color: ovWindow.userOpacityOverride >= 0 ? ovWindow.cYamanote : ovWindow.cText
                                }
                                MouseArea {
                                    id: opIconMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: ovWindow.cycleOpacityPreset()
                                }
                            }

                            Item {
                                id: opTrack
                                Layout.fillWidth: true
                                height: 20

                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width
                                    height: 4
                                    radius: 2
                                    color: Qt.alpha(ovWindow.cText, 0.16)

                                    Rectangle {
                                        height: 4
                                        radius: 2
                                        width: Math.max(4, parent.width * ((ovWindow.effectivePanelAlpha - 0.15) / 0.85))
                                        color: ovWindow.cYamanote
                                    }
                                }

                                Rectangle {
                                    width: 10; height: 10; radius: 5
                                    anchors.verticalCenter: parent.verticalCenter
                                    x: Math.max(0, Math.min(parent.width - width, (parent.width - width) * ((ovWindow.effectivePanelAlpha - 0.15) / 0.85)))
                                    color: "#ffffff"
                                    border.width: 2
                                    border.color: ovWindow.cYamanote
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    function updateFromX(mx) {
                                        const ratio = Math.max(0, Math.min(1, mx / width))
                                        ovWindow.userOpacityOverride = Math.round((0.15 + ratio * 0.85) * 100) / 100
                                    }
                                    onPressed: (mouse) => updateFromX(mouse.x)
                                    onPositionChanged: (mouse) => { if (pressed) updateFromX(mouse.x) }
                                }
                            }

                            Text {
                                text: Math.round(ovWindow.effectivePanelAlpha * 100) + "%"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 10
                                font.bold: true
                                color: ovWindow.userOpacityOverride >= 0 ? ovWindow.cYamanote : ovWindow.cTextDim
                                Layout.preferredWidth: 30
                                horizontalAlignment: Text.AlignRight
                            }
                        }

                        WheelHandler {
                            onWheel: (event) => {
                                const base = ovWindow.userOpacityOverride >= 0 ? ovWindow.userOpacityOverride : ovWindow.panelAlpha
                                const delta = event.angleDelta.y > 0 ? 0.05 : -0.05
                                ovWindow.userOpacityOverride = Math.max(0.15, Math.min(1.0, Math.round((base + delta) * 100) / 100))
                            }
                        }
                    }

                    // Кнопка Style
                    Rectangle {
                        Layout.preferredHeight: 36
                        Layout.preferredWidth: stBtnRow.implicitWidth + 18
                        radius: ovWindow.r(18)
                        color: stBtnM.containsMouse ? ovWindow.glass(ovWindow.accent, 0.24) : ovWindow.glass(ovWindow.cSurface, 0.78)
                        border.width: 1
                        border.color: stBtnM.containsMouse ? ovWindow.accent : ovWindow.glass(ovWindow.cText, 0.1)
                        scale: stBtnM.pressed ? 0.95 : ((stBtnM.containsMouse && ovWindow.hoverFx) ? 1.03 : 1.0)
                        Behavior on scale { NumberAnimation { duration: ovWindow.dur(180); easing.type: ovWindow.easeEmph; easing.overshoot: ovWindow.overshoot } }

                        Row {
                            id: stBtnRow
                            anchors.centerIn: parent
                            spacing: 5
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "\uf1fc"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 11
                                color: ovWindow.accent
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Style"
                                font.family: ovWindow.fontUi
                                font.pixelSize: ovWindow.fs(11)
                                font.bold: true
                                color: ovWindow.cText
                            }
                        }

                        MouseArea {
                            id: stBtnM
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: ovWindow.openAppearanceSettings()
                        }
                    }

                    // Кнопка закрытия
                    Rectangle {
                        Layout.preferredWidth: 36
                        Layout.preferredHeight: 36
                        radius: ovWindow.r(18)
                        color: closeMa.containsMouse ? Qt.rgba(0.95, 0.35, 0.45, 0.24) : ovWindow.glass(ovWindow.cSurface, 0.78)
                        border.width: 1
                        border.color: closeMa.containsMouse ? ovWindow.cDanger : ovWindow.glass(ovWindow.cText, 0.1)
                        scale: closeMa.pressed ? 0.94 : 1.0
                        Behavior on scale { NumberAnimation { duration: ovWindow.dur(160); easing.type: ovWindow.easeEmph } }

                        Text {
                            anchors.centerIn: parent
                            text: "\uf00d"
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: ovWindow.fs(13)
                            color: closeMa.containsMouse ? ovWindow.cDanger : ovWindow.cText
                        }

                        MouseArea {
                            id: closeMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: ovWindow.closeOverview()
                        }
                    }
                }

