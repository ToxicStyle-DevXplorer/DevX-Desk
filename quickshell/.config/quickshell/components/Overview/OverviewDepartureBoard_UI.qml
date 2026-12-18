// =========================================================================
// [UI] DEVX OVERVIEW — SHIBUYA DEPARTURE BOARD & METRO LINE FILTER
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

                    Rectangle {
    required property var host
    readonly property var ovWindow: host
    property var containerBoxRef: null
    property var containerRef: null
    readonly property var containerBox: containerBoxRef
    readonly property var container: containerRef
                        Layout.preferredWidth: Math.round(318 * ovWindow.densK)
                        Layout.fillHeight: true
                        radius: ovWindow.r(24)
                        color: ovWindow.glass(ovWindow.cSurface, 0.60)
                        border.width: 1
                        border.color: ovWindow.glass(ovWindow.cText, 0.10)

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 12
                            spacing: 8

                            RowLayout {
                                Layout.fillWidth: true
                                Layout.leftMargin: 4
                                Layout.rightMargin: 2

                                Text {
                                    Layout.fillWidth: true
                                    text: "DEPARTURES // SHIBUYA"
                                    color: ovWindow.cText
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: ovWindow.fs(12)
                                    font.bold: true
                                }

                                Rectangle {
                                    height: 20
                                    width: cntBadge.implicitWidth + 14
                                    radius: 10
                                    color: Qt.alpha(ovWindow.cYamanote, 0.2)
                                    border.width: 1
                                    border.color: ovWindow.cYamanote
                                    Text {
                                        id: cntBadge
                                        anchors.centerIn: parent
                                        text: ovWindow.filteredClients.length
                                        color: ovWindow.cYamanote
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: ovWindow.fs(10)
                                        font.bold: true
                                    }
                                }
                            }

                            // Интерактивный фильтр по веткам метро
                            Flow {
                                Layout.fillWidth: true
                                spacing: 5

                                Rectangle {
                                    height: 22
                                    width: allChipTxt.implicitWidth + 14
                                    radius: 11
                                    color: ovWindow.activeLineFilter === -1 ? ovWindow.cYamanote : ovWindow.glass(ovWindow.cBg, 0.72)
                                    border.width: 1
                                    border.color: ovWindow.activeLineFilter === -1 ? ovWindow.cYamanote : ovWindow.glass(ovWindow.cText, 0.14)
                                    Text {
                                        id: allChipTxt
                                        anchors.centerIn: parent
                                        text: "ALL"
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 9
                                        font.bold: true
                                        color: ovWindow.activeLineFilter === -1 ? "#101114" : ovWindow.cText
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: ovWindow.activeLineFilter = -1
                                    }
                                }

                                Repeater {
                                    model: ovWindow.activeLinePrios
                                    delegate: Rectangle {
                                        required property int modelData
                                        readonly property var lm: ovWindow.lineMeta(modelData)
                                        readonly property bool active: ovWindow.activeLineFilter === modelData
                                        height: 22
                                        width: chipRow.implicitWidth + 12
                                        radius: 11
                                        color: active ? lm.color : ovWindow.glass(ovWindow.cBg, 0.72)
                                        border.width: 1
                                        border.color: lm.color
                                        Row {
                                            id: chipRow
                                            anchors.centerIn: parent
                                            spacing: 4
                                            Rectangle {
                                                width: 6; height: 6; radius: 3
                                                anchors.verticalCenter: parent.verticalCenter
                                                color: active ? "#101114" : lm.color
                                            }
                                            Text {
                                                anchors.verticalCenter: parent.verticalCenter
                                                text: lm.code + " " + lm.shortLabel
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: 9
                                                font.bold: true
                                                color: active ? "#101114" : ovWindow.cText
                                            }
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: ovWindow.activeLineFilter = active ? -1 : modelData
                                        }
                                    }
                                }
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: ovWindow.r(20)
                                color: ovWindow.glass(ovWindow.cBg, 0.60)
                                clip: true

                                ListView {
                                    id: windowListView
                                    anchors.fill: parent
                                    anchors.margins: 6
                                    clip: true
                                    spacing: 3
                                    model: ovWindow.filteredClients
                                    currentIndex: ovWindow.selectedWindowIdx
                                    boundsBehavior: Flickable.StopAtBounds
                                    interactive: ovWindow.draggedAddress === ""
                                    ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                                    readonly property real rowH: Math.round(52 * ovWindow.densK)
                                    readonly property color selLineColor: ovWindow.currentSelectedClient ? ovWindow.currentSelectedClient._accent : ovWindow.accent

                                    onCurrentIndexChanged: {
                                        if (currentIndex >= 0) positionViewAtIndex(currentIndex, ListView.Contain)
                                    }

                                    // Плавная подложка активной строки
                                    Rectangle {
                                        id: trainPill
                                        visible: ovWindow.filteredClients.length > 0 && windowListView.currentIndex >= 0
                                        width: windowListView.width
                                        height: windowListView.rowH
                                        radius: ovWindow.r(16)
                                        y: windowListView.currentIndex * (windowListView.rowH + windowListView.spacing) - windowListView.contentY
                                        color: Qt.alpha(windowListView.selLineColor, 0.18)
                                        border.width: 1
                                        border.color: Qt.alpha(windowListView.selLineColor, 0.55)
                                        z: 0

                                        Behavior on y {
                                            enabled: ovWindow.visible && ovWindow.fxHeavy
                                            SpringAnimation { spring: 4.5; damping: 0.38 }
                                        }

                                        Rectangle {
                                            width: 4
                                            height: parent.height * 0.55
                                            radius: 2
                                            anchors.left: parent.left
                                            anchors.leftMargin: 3
                                            anchors.verticalCenter: parent.verticalCenter
                                            color: windowListView.selLineColor
                                        }
                                    }

                                    delegate: Rectangle {
                                        id: winRow
                                        required property var modelData
                                        required property int index
                                        readonly property bool isSel: index === ovWindow.selectedWindowIdx
                                        readonly property bool isSidebarDragged: ovWindow.dragOrigin === "sidebar" && ovWindow.draggedAddrClean === modelData._addrClean
                                        readonly property color itemAccent: modelData._accent !== "" ? modelData._accent : ovWindow.accent

                                        width: windowListView.width
                                        height: windowListView.rowH
                                        radius: ovWindow.r(16)
                                        color: (!isSel && rowMa.containsMouse) ? ovWindow.glass(ovWindow.cText, 0.06) : "transparent"
                                        opacity: isSidebarDragged ? 0.34 : 1.0
                                        scale: (rowMa.pressed && !isSidebarDragged && ovWindow.hoverFx) ? 0.98 : 1.0
                                        z: 1

                                        Behavior on scale { NumberAnimation { duration: ovWindow.dur(140); easing.type: ovWindow.easeEmph; easing.overshoot: ovWindow.overshoot } }

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 10
                                            anchors.rightMargin: 8
                                            spacing: 8

                                            Rectangle {
                                                Layout.preferredWidth: 32
                                                Layout.preferredHeight: 32
                                                radius: 16
                                                color: winRow.itemAccent
                                                Column {
                                                    anchors.centerIn: parent
                                                    spacing: -2
                                                    Text {
                                                        anchors.horizontalCenter: parent.horizontalCenter
                                                        text: modelData._glyph
                                                        font.family: "JetBrainsMono Nerd Font"
                                                        font.pixelSize: 11
                                                        color: "#101114"
                                                    }
                                                    Text {
                                                        anchors.horizontalCenter: parent.horizontalCenter
                                                        text: modelData._lineCode
                                                        font.family: "JetBrainsMono Nerd Font"
                                                        font.pixelSize: 7
                                                        font.bold: true
                                                        color: "#101114"
                                                    }
                                                }
                                            }

                                            ColumnLayout {
                                                Layout.fillWidth: true
                                                spacing: 1

                                                Item {
                                                    id: titleClip
                                                    Layout.fillWidth: true
                                                    height: 16
                                                    clip: true

                                                    Text {
                                                        id: rowTitleTxt
                                                        text: modelData.title || modelData.class || "Window"
                                                        font.family: ovWindow.fontUi
                                                        font.pixelSize: ovWindow.fs(12)
                                                        font.bold: winRow.isSel
                                                        color: winRow.isSel ? winRow.itemAccent : ovWindow.cText
                                                        x: 0

                                                        SequentialAnimation on x {
                                                            running: ovWindow.visible && ovWindow.fxHeavy && (winRow.isSel || rowMa.containsMouse) && rowTitleTxt.implicitWidth > titleClip.width
                                                            loops: Animation.Infinite
                                                            PauseAnimation { duration: 450 }
                                                            NumberAnimation {
                                                                to: -(rowTitleTxt.implicitWidth - titleClip.width + 8)
                                                                duration: Math.max(800, (rowTitleTxt.implicitWidth - titleClip.width) * 28)
                                                            }
                                                            PauseAnimation { duration: 600 }
                                                            NumberAnimation { to: 0; duration: 400 }
                                                        }
                                                    }
                                                }

                                                Text {
                                                    Layout.fillWidth: true
                                                    text: (modelData.class || "app") + " · " + modelData._lineName
                                                    font.family: "JetBrainsMono Nerd Font"
                                                    font.pixelSize: ovWindow.fs(9)
                                                    color: ovWindow.cTextDim
                                                    elide: Text.ElideRight
                                                }
                                            }

                                            Rectangle {
                                                height: 18
                                                width: wsTagTxt.implicitWidth + 10
                                                radius: 6
                                                color: ovWindow.glass(ovWindow.cSurface, 0.9)
                                                border.width: 1
                                                border.color: Qt.alpha(winRow.itemAccent, 0.5)
                                                Text {
                                                    id: wsTagTxt
                                                    anchors.centerIn: parent
                                                    text: "WS 0" + modelData._wsId
                                                    font.family: "JetBrainsMono Nerd Font"
                                                    font.pixelSize: 8
                                                    font.bold: true
                                                    color: ovWindow.cText
                                                }
                                            }

                                            Rectangle {
                                                width: 22
                                                height: 22
                                                radius: 11
                                                color: closeWinMa.containsMouse ? Qt.alpha(ovWindow.cDanger, 0.22) : "transparent"

                                                Text {
                                                    anchors.centerIn: parent
                                                    text: "\uf00d"
                                                    font.family: "JetBrainsMono Nerd Font"
                                                    font.pixelSize: 10
                                                    color: closeWinMa.containsMouse ? ovWindow.cDanger : ovWindow.cTextDim
                                                }

                                                MouseArea {
                                                    id: closeWinMa
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                                                    cursorShape: Qt.PointingHandCursor
                                                    z: 5
                                                    onClicked: (mouse) => {
                                                        if (mouse.button === Qt.RightButton || (mouse.modifiers & Qt.ShiftModifier)) {
                                                            ovWindow.forceKillWindow(modelData.pid, modelData.address)
                                                        } else {
                                                            ovWindow.closeWindow(modelData.address)
                                                        }
                                                    }
                                                }
                                            }
                                        }

                                        // Надёжный Drag-and-Drop + Click прямо со строки DEPARTURES
                                        MouseArea {
                                            id: rowMa
                                            anchors.fill: parent
                                            anchors.rightMargin: 30
                                            hoverEnabled: true
                                            preventStealing: true
                                            acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                                            cursorShape: draggingRow ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                                            property real pressX: 0
                                            property real pressY: 0
                                            property bool draggingRow: false

                                            onEntered: ovWindow.selectedWindowIdx = index
                                            onPressed: (mouse) => {
                                                if (mouse.button === Qt.MiddleButton) {
                                                    ovWindow.closeWindow(modelData.address)
                                                    return
                                                }
                                                if (mouse.button === Qt.RightButton) {
                                                    if (ovWindow.draggedAddress !== "") ovWindow.pinCurrentWaypoint()
                                                    return
                                                }
                                                pressX = mouse.x
                                                pressY = mouse.y
                                                draggingRow = false
                                                containerBox.forceActiveFocus()
                                            }
                                            onPositionChanged: (mouse) => {
                                                if (!(pressedButtons & Qt.LeftButton)) return
                                                const cPt = rowMa.mapToItem(container, mouse.x, mouse.y)
                                                if (!draggingRow) {
                                                    if (Math.hypot(mouse.x - pressX, mouse.y - pressY) > 6) {
                                                        draggingRow = true
                                                        ovWindow.beginDrag(modelData, modelData._wsId, "sidebar", cPt.x, cPt.y)
                                                    }
                                                } else {
                                                    ovWindow.updateDrag(cPt.x, cPt.y, mouse.modifiers)
                                                }
                                            }
                                            onReleased: (mouse) => {
                                                if (mouse.button === Qt.RightButton) return
                                                if (draggingRow) {
                                                    draggingRow = false
                                                    ovWindow.finishDrag(mouse.modifiers)
                                                } else if (mouse.button === Qt.LeftButton) {
                                                    ovWindow.focusClient(modelData)
                                                }
                                            }
                                            onCanceled: {
                                                if (draggingRow) {
                                                    draggingRow = false
                                                    ovWindow.resetDragState()
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

