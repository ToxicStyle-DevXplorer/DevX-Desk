pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls

Rectangle {
    id: boardRoot
    required property var host
    property var containerBoxRef: null
    property var containerRef: null

    Layout.preferredWidth: Math.round(318 * host.densK)
    Layout.fillHeight: true
    radius: host.rad24
    color: host.cBoardBg
    border.width: 1
    border.color: host.cText10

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
                textFormat: Text.PlainText
                color: boardRoot.host.cText
                font.family: boardRoot.host.fontMono
                font.pixelSize: boardRoot.host.fs12
                font.bold: true
            }

            Rectangle {
                Layout.preferredHeight: 20
                Layout.preferredWidth: cntBadge.implicitWidth + 14
                radius: 10
                color: boardRoot.host.cYamanote20
                border.width: 1
                border.color: boardRoot.host.cYamanote
                Text {
                    id: cntBadge
                    anchors.fill: parent
                    horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                    text: String(boardRoot.host.filteredClients.length)
                    textFormat: Text.PlainText
                    color: boardRoot.host.cYamanote
                    font.family: boardRoot.host.fontMono
                    font.pixelSize: boardRoot.host.fs10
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
                color: boardRoot.host.activeLineFilter === -1 ? boardRoot.host.cYamanote : boardRoot.host.cBg72
                border.width: 1
                border.color: boardRoot.host.activeLineFilter === -1 ? boardRoot.host.cYamanote : boardRoot.host.cText14
                Text {
                    id: allChipTxt
                    anchors.fill: parent
                    horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                    text: "ALL"; textFormat: Text.PlainText
                    font.family: boardRoot.host.fontMono; font.pixelSize: 9; font.bold: true
                    color: boardRoot.host.activeLineFilter === -1 ? "#101114" : boardRoot.host.cText
                }
                MouseArea {
                    anchors.fill: parent; hoverEnabled: false; cursorShape: Qt.PointingHandCursor
                    onClicked: boardRoot.host.activeLineFilter = -1
                }
            }

            Repeater {
                model: boardRoot.host.activeLinePrios
                delegate: Rectangle {
                    id: lineChip
                    required property int modelData
                    readonly property var lm: boardRoot.host.lineMeta(modelData)
                    readonly property bool active: boardRoot.host.activeLineFilter === modelData
                    height: 22
                    width: chipRow.implicitWidth + 12
                    radius: 11
                    color: active ? lm.color : boardRoot.host.cBg72
                    border.width: 1
                    border.color: lm.color
                    Row {
                        id: chipRow
                        anchors.centerIn: parent
                        spacing: 4
                        Rectangle {
                            width: 6; height: 6; radius: 3
                            anchors.verticalCenter: parent.verticalCenter
                            color: lineChip.active ? "#101114" : lineChip.lm.color
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: lineChip.lm.code + " " + lineChip.lm.shortLabel
                            textFormat: Text.PlainText
                            font.family: boardRoot.host.fontMono; font.pixelSize: 9; font.bold: true
                            color: lineChip.active ? "#101114" : boardRoot.host.cText
                        }
                    }
                    MouseArea {
                        anchors.fill: parent; hoverEnabled: false; cursorShape: Qt.PointingHandCursor
                        onClicked: boardRoot.host.activeLineFilter = lineChip.active ? -1 : lineChip.modelData
                    }
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: boardRoot.host.rad20
            color: boardRoot.host.cListBg

            ListView {
                id: windowListView
                anchors.fill: parent
                anchors.margins: 6
                clip: true
                reuseItems: true
                pixelAligned: true
                cacheBuffer: 280
                spacing: 3
                model: boardRoot.host.filteredClients
                currentIndex: boardRoot.host.selectedWindowIdx
                boundsBehavior: Flickable.StopAtBounds
                interactive: boardRoot.host.draggedAddress === "" && contentHeight > height
                ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                readonly property real rowH: Math.round(52 * boardRoot.host.densK)
                readonly property color selLineColor: boardRoot.host.currentSelectedClient ? boardRoot.host.currentSelectedClient._accent : boardRoot.host.accent

                onCurrentIndexChanged: {
                    if (currentIndex >= 0) positionViewAtIndex(currentIndex, ListView.Contain)
                }

                // Плавная подложка активной строки (GPU Translate + отключение пружины при ручном скролле)
                Rectangle {
                    id: trainPill
                    visible: boardRoot.host.filteredClients.length > 0 && windowListView.currentIndex >= 0
                    width: windowListView.width
                    height: windowListView.rowH
                    radius: boardRoot.host.rad16
                    color: Qt.alpha(windowListView.selLineColor, 0.18)
                    border.width: 1
                    border.color: Qt.alpha(windowListView.selLineColor, 0.55)
                    z: 0

                    transform: Translate {
                        y: windowListView.currentIndex * (windowListView.rowH + windowListView.spacing) - windowListView.contentY
                        Behavior on y {
                            enabled: boardRoot.host.visible && boardRoot.host.fxHeavy && !windowListView.moving
                            SpringAnimation { spring: 4.5; damping: 0.38 }
                        }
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
                    readonly property bool isSel: index === boardRoot.host.selectedWindowIdx
                    readonly property bool isSidebarDragged: boardRoot.host.dragOrigin === "sidebar" && modelData && boardRoot.host.draggedAddrClean === modelData._addrClean
                    readonly property color itemAccent: (modelData && modelData._accent !== "") ? modelData._accent : boardRoot.host.accent

                    property real titleScrollX: 0

                    ListView.onReused: {
                        rowMa.draggingRow = false
                        titleScrollX = 0
                    }
                    onModelDataChanged: {
                        rowMa.draggingRow = false
                        titleScrollX = 0
                    }

                    width: ListView.view ? ListView.view.width : 0
                    height: windowListView.rowH
                    radius: boardRoot.host.rad16
                    color: (!isSel && rowMa.containsMouse) ? boardRoot.host.cText06 : "transparent"
                    opacity: isSidebarDragged ? 0.34 : 1.0
                    scale: (rowMa.pressed && !isSidebarDragged && boardRoot.host.hoverFx) ? 0.98 : 1.0
                    z: 1

                    Behavior on scale { enabled: boardRoot.host.hoverFx; NumberAnimation { duration: boardRoot.host.dur(140); easing.type: boardRoot.host.easeEmph; easing.overshoot: boardRoot.host.overshoot } }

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
                                    text: winRow.modelData ? winRow.modelData._glyph : ""
                                    textFormat: Text.PlainText
                                    font.family: boardRoot.host.fontMono; font.pixelSize: 11; color: "#101114"
                                }
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: winRow.modelData ? winRow.modelData._lineCode : ""
                                    textFormat: Text.PlainText
                                    font.family: boardRoot.host.fontMono; font.pixelSize: 7; font.bold: true; color: "#101114"
                                }
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1

                            Item {
                                id: titleClip
                                Layout.fillWidth: true
                                Layout.preferredHeight: 16
                                clip: rowTitleTxt.implicitWidth > width

                                Text {
                                    id: rowTitleTxt
                                    text: winRow.modelData ? (winRow.modelData.title || winRow.modelData.class || "Window") : ""
                                    textFormat: Text.PlainText
                                    font.family: boardRoot.host.fontUi
                                    font.pixelSize: boardRoot.host.fs12
                                    font.bold: winRow.isSel
                                    color: winRow.isSel ? winRow.itemAccent : boardRoot.host.cText
                                    transform: Translate { x: Math.round(winRow.titleScrollX) }

                                    SequentialAnimation {
                                        running: boardRoot.host.visible && boardRoot.host.fxHeavy && (winRow.isSel || rowMa.containsMouse) && rowTitleTxt.implicitWidth > titleClip.width
                                        loops: Animation.Infinite
                                        onRunningChanged: if (!running) winRow.titleScrollX = 0
                                        PauseAnimation { duration: 450 }
                                        NumberAnimation {
                                            target: winRow; property: "titleScrollX"
                                            to: -(rowTitleTxt.implicitWidth - titleClip.width + 8)
                                            duration: Math.max(800, Math.round((rowTitleTxt.implicitWidth - titleClip.width) * 28))
                                        }
                                        PauseAnimation { duration: 600 }
                                        NumberAnimation { target: winRow; property: "titleScrollX"; to: 0; duration: 400 }
                                    }
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                text: winRow.modelData ? ((winRow.modelData.class || "app") + " · " + winRow.modelData._lineName) : ""
                                textFormat: Text.PlainText
                                font.family: boardRoot.host.fontMono
                                font.pixelSize: boardRoot.host.fs9
                                color: boardRoot.host.cTextDim
                                elide: Text.ElideRight
                            }
                        }

                        Rectangle {
                            Layout.preferredHeight: 18
                            Layout.preferredWidth: wsTagTxt.implicitWidth + 10
                            radius: 6
                            color: boardRoot.host.cSurf90
                            border.width: 1
                            border.color: Qt.alpha(winRow.itemAccent, 0.5)
                            Text {
                                id: wsTagTxt
                                anchors.fill: parent
                                horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                                text: winRow.modelData ? ("WS 0" + winRow.modelData._wsId) : ""
                                textFormat: Text.PlainText
                                font.family: boardRoot.host.fontMono; font.pixelSize: 8; font.bold: true
                                color: boardRoot.host.cText
                            }
                        }

                        Rectangle {
                            Layout.preferredWidth: 22
                            Layout.preferredHeight: 22
                            radius: 11
                            color: closeWinMa.containsMouse ? boardRoot.host.cDanger22 : "transparent"

                            Text {
                                anchors.fill: parent
                                horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                                text: "\uf00d"; textFormat: Text.PlainText
                                font.family: boardRoot.host.fontMono; font.pixelSize: 10
                                color: closeWinMa.containsMouse ? boardRoot.host.cDanger : boardRoot.host.cTextDim
                            }

                            MouseArea {
                                id: closeWinMa
                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                cursorShape: Qt.PointingHandCursor
                                z: 5
                                onClicked: (mouse) => {
                                    if (!winRow.modelData) return
                                    if (mouse.button === Qt.RightButton || (mouse.modifiers & Qt.ShiftModifier)) {
                                        boardRoot.host.forceKillWindow(winRow.modelData.pid, winRow.modelData.address)
                                    } else {
                                        boardRoot.host.closeWindow(winRow.modelData.address)
                                    }
                                }
                            }
                        }
                    }

                    // Drag-and-Drop + Click со строки DEPARTURES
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

                        onEntered: boardRoot.host.selectedWindowIdx = winRow.index
                        onPressed: (mouse) => {
                            if (!winRow.modelData) return
                            if (mouse.button === Qt.MiddleButton) {
                                boardRoot.host.closeWindow(winRow.modelData.address)
                                return
                            }
                            if (mouse.button === Qt.RightButton) {
                                if (boardRoot.host.draggedAddress !== "") boardRoot.host.pinCurrentWaypoint()
                                return
                            }
                            pressX = mouse.x
                            pressY = mouse.y
                            draggingRow = false
                            if (boardRoot.containerBoxRef) boardRoot.containerBoxRef.forceActiveFocus()
                        }
                        onPositionChanged: (mouse) => {
                            if (!(pressedButtons & Qt.LeftButton) || !winRow.modelData || !boardRoot.containerRef) return
                            const cPt = rowMa.mapToItem(boardRoot.containerRef, mouse.x, mouse.y)
                            if (!draggingRow) {
                                if (Math.hypot(mouse.x - pressX, mouse.y - pressY) > 6) {
                                    draggingRow = true
                                    boardRoot.host.beginDrag(winRow.modelData, winRow.modelData._wsId, "sidebar", cPt.x, cPt.y)
                                }
                            } else {
                                boardRoot.host.updateDrag(cPt.x, cPt.y, mouse.modifiers)
                            }
                        }
                        onReleased: (mouse) => {
                            if (mouse.button === Qt.RightButton) return
                            if (draggingRow) {
                                draggingRow = false
                                boardRoot.host.finishDrag(mouse.modifiers)
                            } else if (mouse.button === Qt.LeftButton && winRow.modelData) {
                                boardRoot.host.focusClient(winRow.modelData)
                            }
                        }
                        onCanceled: {
                            if (draggingRow) {
                                draggingRow = false
                                boardRoot.host.resetDragState()
                            }
                        }
                    }
                }
            }
        }
    }
}
