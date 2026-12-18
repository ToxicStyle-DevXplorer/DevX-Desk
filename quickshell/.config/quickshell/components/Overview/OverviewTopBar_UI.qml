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
                                color: host.cYamanote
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
                                color: host.cText
                                font.family: host.fontUi
                                font.pixelSize: host.fs(Math.min(20, host.sty.title))
                                font.bold: true
                            }
                        }
                        Text {
                            text: host.filteredClients.length + (host.filteredClients.length === 1 ? " train" : " trains") + " · JY-0" + host.activeWsId + " · " + host.sty.name
                            color: host.cTextDim
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: host.fs(10)
                        }
                    }

                    // Поиск
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: Math.round(38 * host.densK)
                        radius: host.r(19)
                        color: host.glass(host.cSurface, 0.78)
                        border.width: searchInput.activeFocus ? 1.5 : 1
                        border.color: searchInput.activeFocus ? host.cYamanote : host.glass(host.cText, 0.12)

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 10
                            spacing: 8

                            Text {
                                text: "\uf002"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: host.fs(12)
                                color: searchInput.activeFocus ? host.cYamanote : host.cTextDim
                            }

                            TextInput {
                                id: searchInput
                                Layout.fillWidth: true
                                focus: true
                                text: host.searchQuery
                                font.family: host.fontUi
                                font.pixelSize: host.fs(12)
                                color: host.cText
                                clip: true
                                selectByMouse: true
                                onTextChanged: host.searchQuery = text

                                Text {
                                    anchors.fill: parent
                                    verticalAlignment: Text.AlignVCenter
                                    text: "Search windows, @ws, #line (#dev, #web), :float..."
                                    font.family: host.fontUi
                                    font.pixelSize: host.fs(11)
                                    color: host.cTextDim
                                    visible: searchInput.text === ""
                                }

                                Keys.onEscapePressed: {
                                    if (host.draggedAddress !== "") host.resetDragState()
                                    else if (host.searchQuery !== "") host.searchQuery = ""
                                    else host.closeOverview()
                                }
                                Keys.onReturnPressed: (event) => {
                                    if (host.currentSelectedClient) host.focusClient(host.currentSelectedClient)
                                    event.accepted = true
                                }
                                Keys.onEnterPressed: (event) => {
                                    if (host.currentSelectedClient) host.focusClient(host.currentSelectedClient)
                                    event.accepted = true
                                }
                                Keys.onDownPressed: {
                                    if (host.filteredClients.length > 0) host.selectedWindowIdx = (host.selectedWindowIdx + 1) % host.filteredClients.length
                                }
                                Keys.onUpPressed: {
                                    if (host.filteredClients.length > 0) host.selectedWindowIdx = (host.selectedWindowIdx - 1 + host.filteredClients.length) % host.filteredClients.length
                                }
                                Keys.onRightPressed: (event) => {
                                    if (searchInput.text === "" && host.filteredClients.length > 0) {
                                        host.selectedWindowIdx = (host.selectedWindowIdx + 1) % host.filteredClients.length
                                        event.accepted = true
                                    }
                                }
                                Keys.onLeftPressed: (event) => {
                                    if (searchInput.text === "" && host.filteredClients.length > 0) {
                                        host.selectedWindowIdx = (host.selectedWindowIdx - 1 + host.filteredClients.length) % host.filteredClients.length
                                        event.accepted = true
                                    }
                                }
                                Keys.onTabPressed: {
                                    if (host.filteredClients.length > 0) host.selectedWindowIdx = (host.selectedWindowIdx + 1) % host.filteredClients.length
                                }
                                Keys.onPressed: (event) => {
                                    host.ctrlPressedDuringDrag = !!(event.modifiers & Qt.ControlModifier)
                                    host.shiftPressedDuringDrag = !!(event.modifiers & Qt.ShiftModifier)

                                    if (host.draggedAddress !== "" && (event.key === Qt.Key_Space || event.key === Qt.Key_T) && !event.isAutoRepeat) {
                                        host.pinCurrentWaypoint()
                                        event.accepted = true
                                        return
                                    }
                                    if (event.key >= Qt.Key_1 && event.key <= Qt.Key_9 && ((event.modifiers & Qt.AltModifier) || searchInput.text === "")) {
                                        host.switchWorkspace(event.key - Qt.Key_0)
                                        event.accepted = true
                                    } else if (event.key >= Qt.Key_F1 && event.key <= Qt.Key_F9) {
                                        host.switchWorkspace(event.key - Qt.Key_F1 + 1)
                                        event.accepted = true
                                    } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_J && host.filteredClients.length > 0) {
                                        host.selectedWindowIdx = (host.selectedWindowIdx + 1) % host.filteredClients.length
                                        event.accepted = true
                                    } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_K && host.filteredClients.length > 0) {
                                        host.selectedWindowIdx = (host.selectedWindowIdx - 1 + host.filteredClients.length) % host.filteredClients.length
                                        event.accepted = true
                                    } else if ((event.modifiers & Qt.ControlModifier) && (event.modifiers & Qt.ShiftModifier) && event.key === Qt.Key_W && host.currentSelectedClient) {
                                        host.forceKillWindow(host.currentSelectedClient.pid, host.currentSelectedClient.address)
                                        event.accepted = true
                                    } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_W && host.currentSelectedClient) {
                                        host.closeWindow(host.currentSelectedClient.address)
                                        event.accepted = true
                                    }
                                }
                                Keys.onReleased: (event) => {
                                    host.ctrlPressedDuringDrag = !!(event.modifiers & Qt.ControlModifier)
                                    host.shiftPressedDuringDrag = !!(event.modifiers & Qt.ShiftModifier)
                                }
                            }

                            Rectangle {
                                visible: host.searchQuery !== ""
                                width: 20; height: 20; radius: 10
                                color: clrM.containsMouse ? host.glass(host.cText, 0.14) : host.glass(host.cText, 0.06)
                                Text {
                                    anchors.centerIn: parent
                                    text: "\uf00d"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 10
                                    color: host.cTextDim
                                }
                                MouseArea {
                                    id: clrM
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: host.searchQuery = ""
                                }
                            }
                        }
                    }

                    // Блок быстрого запуска (+ Term, + Zen, + Dolphin)
                    Rectangle {
                        Layout.preferredHeight: 36
                        Layout.preferredWidth: quickLaunchRow.implicitWidth + 12
                        radius: host.r(18)
                        color: host.glass(host.cSurface, 0.78)
                        border.width: 1
                        border.color: host.glass(host.cText, 0.1)

                        Row {
                            id: quickLaunchRow
                            anchors.centerIn: parent
                            spacing: 4

                            Repeater {
                                model: [
                                    { label: "+ Term",    bins: host.termBins,    col: "#6CBB5A" },
                                    { label: "+ Zen",     bins: host.browserBins, col: "#FF9500" },
                                    { label: "+ Dolphin", bins: host.filesBins,   col: "#C1A470" }
                                ]
                                delegate: Rectangle {
                                    required property var modelData
                                    width: qlTxt.implicitWidth + 14
                                    height: 26
                                    radius: 13
                                    color: qlMa.containsMouse ? Qt.alpha(modelData.col, 0.24) : host.glass(host.cBg, 0.65)
                                    border.width: 1
                                    border.color: qlMa.containsMouse ? modelData.col : host.glass(host.cText, 0.12)
                                    scale: qlMa.pressed ? 0.94 : 1.0
                                    Behavior on scale { NumberAnimation { duration: host.dur(120) } }

                                    Text {
                                        id: qlTxt
                                        anchors.centerIn: parent
                                        text: modelData.label
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 10
                                        font.bold: true
                                        color: qlMa.containsMouse ? modelData.col : host.cText
                                    }

                                    MouseArea {
                                        id: qlMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: host.dispatchAppOnWorkspace(host.activeWsId, modelData.bins)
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
                        radius: host.r(18)
                        color: host.transitHoldMode ? Qt.alpha(host.cYamanote, 0.26) : (trHoldMa.containsMouse ? host.glass(host.cText, 0.1) : host.glass(host.cSurface, 0.78))
                        border.width: host.transitHoldMode ? 1.5 : 1
                        border.color: host.transitHoldMode ? host.cYamanote : host.glass(host.cText, 0.12)
                        scale: trHoldMa.pressed ? 0.95 : 1.0
                        Behavior on scale { NumberAnimation { duration: host.dur(140) } }

                        Row {
                            id: trHoldRow
                            anchors.centerIn: parent
                            spacing: 6
                            Rectangle {
                                width: 7; height: 7; radius: 3.5
                                anchors.verticalCenter: parent.verticalCenter
                                color: host.transitHoldMode ? host.cYamanote : host.cTextDim
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "TRANSIT"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 10
                                font.bold: true
                                color: host.transitHoldMode ? host.cYamanote : host.cText
                            }
                        }

                        MouseArea {
                            id: trHoldMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: host.transitHoldMode = !host.transitHoldMode
                        }
                    }

                    // Слайдер прозрачности (15%..100%)
                    Rectangle {
                        id: opacityPill
                        Layout.preferredHeight: 36
                        Layout.preferredWidth: 146
                        radius: host.r(18)
                        color: host.glass(host.cSurface, 0.78)
                        border.width: 1
                        border.color: host.userOpacityOverride >= 0 ? host.cYamanote : host.glass(host.cText, 0.1)

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 9
                            anchors.rightMargin: 9
                            spacing: 5

                            Rectangle {
                                width: 20; height: 20; radius: 10
                                color: opIconMa.containsMouse ? Qt.alpha(host.cYamanote, 0.25) : Qt.alpha(host.cText, 0.08)
                                Text {
                                    anchors.centerIn: parent
                                    text: "\uf06e"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 9
                                    color: host.userOpacityOverride >= 0 ? host.cYamanote : host.cText
                                }
                                MouseArea {
                                    id: opIconMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: host.cycleOpacityPreset()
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
                                    color: Qt.alpha(host.cText, 0.16)

                                    Rectangle {
                                        height: 4
                                        radius: 2
                                        width: Math.max(4, parent.width * ((host.effectivePanelAlpha - 0.15) / 0.85))
                                        color: host.cYamanote
                                    }
                                }

                                Rectangle {
                                    width: 10; height: 10; radius: 5
                                    anchors.verticalCenter: parent.verticalCenter
                                    x: Math.max(0, Math.min(parent.width - width, (parent.width - width) * ((host.effectivePanelAlpha - 0.15) / 0.85)))
                                    color: "#ffffff"
                                    border.width: 2
                                    border.color: host.cYamanote
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    function updateFromX(mx) {
                                        const ratio = Math.max(0, Math.min(1, mx / width))
                                        host.userOpacityOverride = Math.round((0.15 + ratio * 0.85) * 100) / 100
                                    }
                                    onPressed: (mouse) => updateFromX(mouse.x)
                                    onPositionChanged: (mouse) => { if (pressed) updateFromX(mouse.x) }
                                }
                            }

                            Text {
                                text: Math.round(host.effectivePanelAlpha * 100) + "%"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 10
                                font.bold: true
                                color: host.userOpacityOverride >= 0 ? host.cYamanote : host.cTextDim
                                Layout.preferredWidth: 30
                                horizontalAlignment: Text.AlignRight
                            }
                        }

                        WheelHandler {
                            onWheel: (event) => {
                                const base = host.userOpacityOverride >= 0 ? host.userOpacityOverride : host.panelAlpha
                                const delta = event.angleDelta.y > 0 ? 0.05 : -0.05
                                host.userOpacityOverride = Math.max(0.15, Math.min(1.0, Math.round((base + delta) * 100) / 100))
                            }
                        }
                    }

                    // Кнопка Style
                    Rectangle {
                        Layout.preferredHeight: 36
                        Layout.preferredWidth: stBtnRow.implicitWidth + 18
                        radius: host.r(18)
                        color: stBtnM.containsMouse ? host.glass(host.accent, 0.24) : host.glass(host.cSurface, 0.78)
                        border.width: 1
                        border.color: stBtnM.containsMouse ? host.accent : host.glass(host.cText, 0.1)
                        scale: stBtnM.pressed ? 0.95 : ((stBtnM.containsMouse && host.hoverFx) ? 1.03 : 1.0)
                        Behavior on scale { NumberAnimation { duration: host.dur(180); easing.type: host.easeEmph; easing.overshoot: host.overshoot } }

                        Row {
                            id: stBtnRow
                            anchors.centerIn: parent
                            spacing: 5
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "\uf1fc"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 11
                                color: host.accent
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Style"
                                font.family: host.fontUi
                                font.pixelSize: host.fs(11)
                                font.bold: true
                                color: host.cText
                            }
                        }

                        MouseArea {
                            id: stBtnM
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: host.openAppearanceSettings()
                        }
                    }

                    // Кнопка закрытия
                    Rectangle {
                        Layout.preferredWidth: 36
                        Layout.preferredHeight: 36
                        radius: host.r(18)
                        color: closeMa.containsMouse ? Qt.rgba(0.95, 0.35, 0.45, 0.24) : host.glass(host.cSurface, 0.78)
                        border.width: 1
                        border.color: closeMa.containsMouse ? host.cDanger : host.glass(host.cText, 0.1)
                        scale: closeMa.pressed ? 0.94 : 1.0
                        Behavior on scale { NumberAnimation { duration: host.dur(160); easing.type: host.easeEmph } }

                        Text {
                            anchors.centerIn: parent
                            text: "\uf00d"
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: host.fs(13)
                            color: closeMa.containsMouse ? host.cDanger : host.cText
                        }

                        MouseArea {
                            id: closeMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: host.closeOverview()
                        }
                    }
                }

