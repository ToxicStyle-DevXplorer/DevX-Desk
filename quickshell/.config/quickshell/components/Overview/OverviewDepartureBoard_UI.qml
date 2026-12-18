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
    property var containerBoxRef: null
    property var containerRef: null
                        Layout.preferredWidth: Math.round(318 * host.densK)
                        Layout.fillHeight: true
                        radius: host.r(24)
                        color: host.glass(host.cSurface, 0.60)
                        border.width: 1
                        border.color: host.glass(host.cText, 0.10)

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
                                    color: host.cText
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: host.fs(12)
                                    font.bold: true
                                }

                                Rectangle {
                                    height: 20
                                    width: cntBadge.implicitWidth + 14
                                    radius: 10
                                    color: Qt.alpha(host.cYamanote, 0.2)
                                    border.width: 1
                                    border.color: host.cYamanote
                                    Text {
                                        id: cntBadge
                                        anchors.centerIn: parent
                                        text: host.filteredClients.length
                                        color: host.cYamanote
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: host.fs(10)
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
                                    color: host.activeLineFilter === -1 ? host.cYamanote : host.glass(host.cBg, 0.72)
                                    border.width: 1
                                    border.color: host.activeLineFilter === -1 ? host.cYamanote : host.glass(host.cText, 0.14)
                                    Text {
                                        id: allChipTxt
                                        anchors.centerIn: parent
                                        text: "ALL"
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 9
                                        font.bold: true
                                        color: host.activeLineFilter === -1 ? "#101114" : host.cText
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: host.activeLineFilter = -1
                                    }
                                }

                                Repeater {
                                    model: host.activeLinePrios
                                    delegate: Rectangle {
                                        required property int modelData
                                        readonly property var lm: host.lineMeta(modelData)
                                        readonly property bool active: host.activeLineFilter === modelData
                                        height: 22
                                        width: chipRow.implicitWidth + 12
                                        radius: 11
                                        color: active ? lm.color : host.glass(host.cBg, 0.72)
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
                                                color: active ? "#101114" : host.cText
                                            }
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: host.activeLineFilter = active ? -1 : modelData
                                        }
                                    }
                                }
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: host.r(20)
                                color: host.glass(host.cBg, 0.60)
                                clip: true

                                ListView {
                                    id: windowListView
                                    anchors.fill: parent
                                    anchors.margins: 6
                                    clip: true
                                    spacing: 3
                                    model: host.filteredClients
                                    currentIndex: host.selectedWindowIdx
                                    boundsBehavior: Flickable.StopAtBounds
                                    interactive: host.draggedAddress === ""
                                    ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                                    readonly property real rowH: Math.round(52 * host.densK)
                                    readonly property color selLineColor: host.currentSelectedClient ? host.currentSelectedClient._accent : host.accent

                                    onCurrentIndexChanged: {
                                        if (currentIndex >= 0) positionViewAtIndex(currentIndex, ListView.Contain)
                                    }

                                    // Плавная подложка активной строки
                                    Rectangle {
                                        id: trainPill
                                        visible: host.filteredClients.length > 0 && windowListView.currentIndex >= 0
                                        width: windowListView.width
                                        height: windowListView.rowH
                                        radius: host.r(16)
                                        y: windowListView.currentIndex * (windowListView.rowH + windowListView.spacing) - windowListView.contentY
                                        color: Qt.alpha(windowListView.selLineColor, 0.18)
                                        border.width: 1
                                        border.color: Qt.alpha(windowListView.selLineColor, 0.55)
                                        z: 0

                                        Behavior on y {
                                            enabled: host.visible && host.fxHeavy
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
                                        readonly property bool isSel: index === host.selectedWindowIdx
                                        readonly property bool isSidebarDragged: host.dragOrigin === "sidebar" && host.draggedAddrClean === modelData._addrClean
                                        readonly property color itemAccent: modelData._accent !== "" ? modelData._accent : host.accent

                                        width: windowListView.width
                                        height: windowListView.rowH
                                        radius: host.r(16)
                                        color: (!isSel && rowMa.containsMouse) ? host.glass(host.cText, 0.06) : "transparent"
                                        opacity: isSidebarDragged ? 0.34 : 1.0
                                        scale: (rowMa.pressed && !isSidebarDragged && host.hoverFx) ? 0.98 : 1.0
                                        z: 1

                                        Behavior on scale { NumberAnimation { duration: host.dur(140); easing.type: host.easeEmph; easing.overshoot: host.overshoot } }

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
                                                        font.family: host.fontUi
                                                        font.pixelSize: host.fs(12)
                                                        font.bold: winRow.isSel
                                                        color: winRow.isSel ? winRow.itemAccent : host.cText
                                                        x: 0

                                                        SequentialAnimation on x {
                                                            running: host.visible && host.fxHeavy && (winRow.isSel || rowMa.containsMouse) && rowTitleTxt.implicitWidth > titleClip.width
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
                                                    font.pixelSize: host.fs(9)
                                                    color: host.cTextDim
                                                    elide: Text.ElideRight
                                                }
                                            }

                                            Rectangle {
                                                height: 18
                                                width: wsTagTxt.implicitWidth + 10
                                                radius: 6
                                                color: host.glass(host.cSurface, 0.9)
                                                border.width: 1
                                                border.color: Qt.alpha(winRow.itemAccent, 0.5)
                                                Text {
                                                    id: wsTagTxt
                                                    anchors.centerIn: parent
                                                    text: "WS 0" + modelData._wsId
                                                    font.family: "JetBrainsMono Nerd Font"
                                                    font.pixelSize: 8
                                                    font.bold: true
                                                    color: host.cText
                                                }
                                            }

                                            Rectangle {
                                                width: 22
                                                height: 22
                                                radius: 11
                                                color: closeWinMa.containsMouse ? Qt.alpha(host.cDanger, 0.22) : "transparent"

                                                Text {
                                                    anchors.centerIn: parent
                                                    text: "\uf00d"
                                                    font.family: "JetBrainsMono Nerd Font"
                                                    font.pixelSize: 10
                                                    color: closeWinMa.containsMouse ? host.cDanger : host.cTextDim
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
                                                            host.forceKillWindow(modelData.pid, modelData.address)
                                                        } else {
                                                            host.closeWindow(modelData.address)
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

                                            onEntered: host.selectedWindowIdx = index
                                            onPressed: (mouse) => {
                                                if (mouse.button === Qt.MiddleButton) {
                                                    host.closeWindow(modelData.address)
                                                    return
                                                }
                                                if (mouse.button === Qt.RightButton) {
                                                    if (host.draggedAddress !== "") host.pinCurrentWaypoint()
                                                    return
                                                }
                                                pressX = mouse.x
                                                pressY = mouse.y
                                                draggingRow = false
                                                containerBoxRef.forceActiveFocus()
                                            }
                                            onPositionChanged: (mouse) => {
                                                if (!(pressedButtons & Qt.LeftButton)) return
                                                const cPt = rowMa.mapToItem(containerRef, mouse.x, mouse.y)
                                                if (!draggingRow) {
                                                    if (Math.hypot(mouse.x - pressX, mouse.y - pressY) > 6) {
                                                        draggingRow = true
                                                        host.beginDrag(modelData, modelData._wsId, "sidebar", cPt.x, cPt.y)
                                                    }
                                                } else {
                                                    host.updateDrag(cPt.x, cPt.y, mouse.modifiers)
                                                }
                                            }
                                            onReleased: (mouse) => {
                                                if (mouse.button === Qt.RightButton) return
                                                if (draggingRow) {
                                                    draggingRow = false
                                                    host.finishDrag(mouse.modifiers)
                                                } else if (mouse.button === Qt.LeftButton) {
                                                    host.focusClient(modelData)
                                                }
                                            }
                                            onCanceled: {
                                                if (draggingRow) {
                                                    draggingRow = false
                                                    host.resetDragState()
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

