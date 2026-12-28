pragma ComponentBehavior: Bound
import QtQuick
import "../../../../services"

GridView {
    id: gridView
    required property var host

    anchors.fill: parent
    clip: true
    readonly property int cols: Math.max(2, Math.floor(width / 118))
    cellWidth: Math.floor(width / cols)
    cellHeight: 112
    model: host.filteredItems
    currentIndex: host.selectedIndex
    reuseItems: true
    pixelAligned: true
    boundsBehavior: Flickable.StopAtBounds
    interactive: contentHeight > height
    cacheBuffer: 240
    highlightFollowsCurrentItem: true
    highlightMoveDuration: host.dur(170)

    function restoreSavedScroll() {
        const saved = host.scrollYFor("grid")
        const maxY = Math.max(0, contentHeight - height)
        contentY = Math.max(0, Math.min(saved, maxY))
    }

    function syncSpeechPointer() {
        if (currentItem) {
            const pos = currentItem.y - contentY + currentItem.height * 0.5
            host.speechPointerY = Math.max(32, Math.min(height - 32, pos))
        }
    }

    onColsChanged: host.gridCols = cols
    Component.onCompleted: {
        host.gridCols = cols
        if (host.scrollYFor("grid") > 0) Qt.callLater(restoreSavedScroll)
        Qt.callLater(syncSpeechPointer)
    }
    onCurrentItemChanged: syncSpeechPointer()
    onContentYChanged: {
        host.updateActiveTabScroll("grid", contentY)
        syncSpeechPointer()
    }

    Connections {
        target: gridView.host
        function onScrollRestoreSeqChanged() { Qt.callLater(gridView.restoreSavedScroll) }
    }

    // Ленивые 3 шлейфа Manga Clone Afterimage (0 элементов в perfMode)
    Loader {
        anchors.fill: parent
        active: gridView.host.fxHeavy
        z: 0
        sourceComponent: Component {
            Item {
                id: gridCloneLayer
                readonly property real targetX: gridView.currentItem ? gridView.currentItem.x + 4 : 4
                readonly property real targetY: gridView.currentItem ? gridView.currentItem.y - gridView.contentY + 4 : 4
                readonly property real targetW: Math.max(0, gridView.cellWidth - 8)
                readonly property real targetH: Math.max(0, gridView.cellHeight - 8)
                readonly property bool hasTarget: gridView.currentItem !== null && gridView.host.selectedIndex >= 0

                Rectangle {
                    visible: gridCloneLayer.hasTarget
                    width: gridCloneLayer.targetW; height: gridCloneLayer.targetH
                    radius: gridView.host.r14
                    color: gridView.host.cCrimson
                    opacity: 0.14
                    x: gridCloneLayer.targetX; y: gridCloneLayer.targetY
                    Behavior on x { SpringAnimation { spring: 2.2; damping: 0.42; mass: 1.0 } }
                    Behavior on y { SpringAnimation { spring: 2.2; damping: 0.42; mass: 1.0 } }
                }
                Rectangle {
                    visible: gridCloneLayer.hasTarget
                    width: gridCloneLayer.targetW; height: gridCloneLayer.targetH
                    radius: gridView.host.r14
                    color: gridView.host.cCyan
                    opacity: 0.22
                    x: gridCloneLayer.targetX; y: gridCloneLayer.targetY
                    Behavior on x { SpringAnimation { spring: 3.4; damping: 0.40; mass: 1.0 } }
                    Behavior on y { SpringAnimation { spring: 3.4; damping: 0.40; mass: 1.0 } }
                }
                Rectangle {
                    visible: gridCloneLayer.hasTarget
                    width: gridCloneLayer.targetW; height: gridCloneLayer.targetH
                    radius: gridView.host.r14
                    color: gridView.host.accent
                    opacity: 0.30
                    x: gridCloneLayer.targetX; y: gridCloneLayer.targetY
                    Behavior on x { SpringAnimation { spring: 5.0; damping: 0.38; mass: 1.0 } }
                    Behavior on y { SpringAnimation { spring: 5.0; damping: 0.38; mass: 1.0 } }
                }
            }
        }
    }

    highlight: Item {
        z: 1
        Rectangle {
            anchors.fill: parent
            anchors.margins: 4
            radius: gridView.host.r14
            color: gridView.host.cAccent18
            border.width: 1
            border.color: gridView.host.accent
            scale: gridView.host.gridPulseScale
            transform: Translate {
                x: gridView.host.gridKickX
                y: gridView.host.gridKickY
            }
        }
    }

    delegate: Item {
        id: gridTile
        required property int index
        required property var modelData

        width: gridView.cellWidth
        height: gridView.cellHeight

        readonly property bool isSel: index === gridView.host.selectedIndex
        readonly property bool isMarked: modelData ? gridView.host.isPathMarked(modelData.path) : false
        readonly property bool isCut: modelData ? gridView.host.isPathInCutBuffer(modelData.path) : false
        readonly property color catCol: gridView.host.categoryColor(modelData)

        property real hiddenStrobeOp: 1.0
        property bool hoverPillVisible: false
        property var hoverOptions: gridView.host.emptyList

        function resetHover() {
            gridHoverTimer.stop()
            hoverPillVisible = false
            hoverOptions = gridView.host.emptyList
        }

        function computeHoverOptions() {
            if (!modelData || modelData.isDir) {
                hoverOptions = gridView.host.emptyList
                return
            }
            const r = StudioRouter.routeOptionsForFile(modelData.path, modelData.category, modelData.size || 0)
            hoverOptions = (r && r.options && r.options.length > 0) ? r.options : gridView.host.emptyList
        }

        GridView.onPooled: {
            gridHiddenStrobe.stop()
            hiddenStrobeOp = 1.0
            resetHover()
        }
        GridView.onReused: {
            gridHiddenStrobe.stop()
            hiddenStrobeOp = 1.0
            resetHover()
        }
        onModelDataChanged: {
            gridHiddenStrobe.stop()
            hiddenStrobeOp = 1.0
            resetHover()
        }

        Timer {
            id: gridHoverTimer
            interval: 220
            repeat: false
            onTriggered: {
                if (!gridMouse.containsMouse) return
                gridTile.computeHoverOptions()
                if (gridTile.hoverOptions.length > 0) gridTile.hoverPillVisible = true
            }
        }

        SequentialAnimation {
            id: gridHiddenStrobe
            NumberAnimation { target: gridTile; property: "hiddenStrobeOp"; from: 0.15; to: 1.0; duration: 70 }
            NumberAnimation { target: gridTile; property: "hiddenStrobeOp"; to: 0.35; duration: 55 }
            NumberAnimation { target: gridTile; property: "hiddenStrobeOp"; to: 1.0; duration: 95 }
        }

        Connections {
            target: gridView.host
            function onHiddenStrobeSeqChanged() {
                if (gridView.host.fxHeavy && gridTile.modelData && gridTile.modelData.hidden) {
                    gridHiddenStrobe.restart()
                }
            }
        }

        z: hoverPillVisible ? 20 : 2

        Rectangle {
            anchors.fill: parent
            anchors.margins: 4
            radius: gridView.host.r14
            color: gridTile.isMarked ? gridView.host.cGold16
                 : (gridMouse.containsMouse && !gridTile.isSel ? gridView.host.cText06 : "transparent")
            border.width: gridTile.isMarked ? 1 : 0
            border.color: gridTile.isMarked ? gridView.host.cGold70 : "transparent"
            opacity: (gridTile.isCut ? 0.45 : (gridTile.modelData && gridTile.modelData.hidden ? 0.68 : 1.0)) * gridTile.hiddenStrobeOp

            Column {
                anchors.centerIn: parent
                width: parent.width - 12
                spacing: 6

                Item {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 48; height: 48

                    Image {
                        visible: Boolean(gridTile.modelData && gridTile.modelData.category === "image")
                        anchors.fill: parent
                        source: (gridTile.modelData && gridTile.modelData.category === "image")
                                ? ("file://" + encodeURI(gridTile.modelData.path).replace(/#/g, "%23").replace(/\?/g, "%3F"))
                                : ""
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        cache: true
                        mipmap: false
                        sourceSize.width: 112
                        sourceSize.height: 112
                    }

                    Text {
                        visible: !(gridTile.modelData && gridTile.modelData.category === "image")
                        anchors.centerIn: parent
                        text: gridView.host.iconFor(gridTile.modelData)
                        textFormat: Text.PlainText
                        color: gridTile.catCol
                        font.family: gridView.host.fontMono
                        font.pixelSize: 28
                    }
                }

                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: gridTile.modelData ? gridTile.modelData.name : ""
                    textFormat: Text.PlainText
                    color: gridTile.isSel ? gridView.host.cText : gridView.host.cTextDim
                    font.family: gridView.host.fontUi
                    font.pixelSize: gridView.host.fs11
                    font.weight: gridTile.isSel ? Font.Medium : Font.Normal
                    elide: Text.ElideRight
                    maximumLineCount: 2
                    wrapMode: Text.Wrap
                }
            }

            MouseArea {
                id: gridMouse
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: Qt.PointingHandCursor
                onContainsMouseChanged: {
                    if (containsMouse) {
                        if (gridTile.modelData && !gridTile.modelData.isDir) gridHoverTimer.restart()
                    } else {
                        gridTile.resetHover()
                    }
                }
                onClicked: (mouse) => {
                    gridView.host.selectedIndex = gridTile.index
                    gridView.host.schedulePreview()
                    if (mouse.button === Qt.RightButton) {
                        const pt = gridMouse.mapToItem(gridView.host.containerItem, mouse.x, mouse.y)
                        gridView.host.openContextMenu(gridTile.modelData, pt.x, pt.y)
                    } else if (mouse.modifiers & Qt.ControlModifier) {
                        gridView.host.closeContextMenu()
                        gridView.host.toggleMarkItem(gridTile.modelData)
                    } else {
                        gridView.host.closeContextMenu()
                    }
                }
                onDoubleClicked: gridView.host.activateItem(gridTile.modelData)
            }

            // Ленивый контекстный pill студий
            Loader {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: parent.top
                anchors.topMargin: 4
                z: 10
                active: gridTile.hoverPillVisible && gridTile.hoverOptions.length > 0
                sourceComponent: Component {
                    Rectangle {
                        width: Math.min(gridTile.width - 14, gridPillRow.implicitWidth + 8)
                        height: 22
                        radius: gridView.host.r8
                        color: gridView.host.cBg92
                        border.width: 1
                        border.color: gridView.host.cAccent55
                        clip: true

                        Row {
                            id: gridPillRow
                            anchors.centerIn: parent
                            spacing: 3
                            Repeater {
                                model: gridTile.hoverOptions
                                delegate: Rectangle {
                                    id: gOptChip
                                    required property var modelData
                                    height: 16
                                    width: gOptTxt.implicitWidth + 8
                                    radius: gridView.host.r6
                                    color: gOptM.containsMouse ? gridView.host.accent : gridView.host.cAccent16

                                    Text {
                                        id: gOptTxt
                                        anchors.centerIn: parent
                                        text: (gOptChip.modelData.icon || "") + " " + (gOptChip.modelData.shortLabel || "")
                                        textFormat: Text.PlainText
                                        font.family: gridView.host.fontMono
                                        font.pixelSize: gridView.host.fs8
                                        font.bold: true
                                        color: gOptM.containsMouse ? gridView.host.cOnAccent : gridView.host.cText
                                    }
                                    MouseArea {
                                        id: gOptM
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: (mouse) => {
                                            mouse.accepted = true
                                            gridView.host.runHoverOption(gOptChip.modelData, gridTile.modelData)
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
