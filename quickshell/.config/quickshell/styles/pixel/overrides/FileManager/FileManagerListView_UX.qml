pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../../../services"

ListView {
    id: listView
    required property var host

    anchors.fill: parent
    clip: true
    spacing: 2
    model: host.filteredItems
    currentIndex: host.selectedIndex
    reuseItems: true
    pixelAligned: true
    boundsBehavior: Flickable.StopAtBounds
    interactive: contentHeight > height
    cacheBuffer: 240
    highlightFollowsCurrentItem: true
    highlightMoveDuration: host.dur(180)

    function restoreSavedScroll() {
        const saved = host.scrollYFor("list")
        const maxY = Math.max(0, contentHeight - height)
        contentY = Math.max(0, Math.min(saved, maxY))
    }

    function syncSpeechPointer() {
        if (currentItem) {
            const pos = currentItem.y - contentY + currentItem.height * 0.5
            host.speechPointerY = Math.max(32, Math.min(height - 32, pos))
        }
    }

    Component.onCompleted: {
        if (host.scrollYFor("list") > 0) Qt.callLater(restoreSavedScroll)
        Qt.callLater(syncSpeechPointer)
    }
    onCurrentItemChanged: syncSpeechPointer()
    onContentYChanged: {
        host.updateActiveTabScroll("list", contentY)
        syncSpeechPointer()
    }

    Connections {
        target: listView.host
        function onScrollRestoreSeqChanged() { Qt.callLater(listView.restoreSavedScroll) }
    }

    // Ленивые 3 шлейфа Manga Clone Afterimage (0 элементов в perfMode)
    Loader {
        anchors.fill: parent
        active: listView.host.fxHeavy
        z: 0
        sourceComponent: Component {
            Item {
                id: cloneLayer
                readonly property real targetY: listView.currentItem ? listView.currentItem.y - listView.contentY : 0
                readonly property real targetH: listView.currentItem ? listView.currentItem.height : 36
                readonly property bool hasTarget: listView.currentItem !== null && listView.host.selectedIndex >= 0

                Rectangle {
                    visible: cloneLayer.hasTarget
                    x: 0; width: listView.width; height: cloneLayer.targetH
                    radius: listView.host.r10
                    color: listView.host.cCrimson
                    opacity: 0.14
                    y: cloneLayer.targetY
                    Behavior on y { SpringAnimation { spring: 2.2; damping: 0.42; mass: 1.0 } }
                }
                Rectangle {
                    visible: cloneLayer.hasTarget
                    x: 0; width: listView.width; height: cloneLayer.targetH
                    radius: listView.host.r10
                    color: listView.host.cCyan
                    opacity: 0.22
                    y: cloneLayer.targetY
                    Behavior on y { SpringAnimation { spring: 3.4; damping: 0.40; mass: 1.0 } }
                }
                Rectangle {
                    visible: cloneLayer.hasTarget
                    x: 0; width: listView.width; height: cloneLayer.targetH
                    radius: listView.host.r10
                    color: listView.host.accent
                    opacity: 0.30
                    y: cloneLayer.targetY
                    Behavior on y { SpringAnimation { spring: 5.0; damping: 0.38; mass: 1.0 } }
                }
            }
        }
    }

    highlight: Rectangle {
        radius: listView.host.r10
        color: listView.host.cAccent18
        border.width: 1
        border.color: listView.host.accent
        z: 1
    }

    delegate: Rectangle {
        id: rowItem
        required property int index
        required property var modelData

        readonly property bool isSel: index === listView.host.selectedIndex
        readonly property bool isMarked: modelData ? listView.host.isPathMarked(modelData.path) : false
        readonly property bool isCut: modelData ? listView.host.isPathInCutBuffer(modelData.path) : false
        readonly property color catCol: listView.host.categoryColor(modelData)

        property real hiddenStrobeOp: 1.0
        property bool hoverPillVisible: false
        property var hoverOptions: listView.host.emptyList

        function resetHover() {
            hoverPillTimer.stop()
            hoverPillVisible = false
            hoverOptions = listView.host.emptyList
        }

        function computeHoverOptions() {
            if (!modelData || modelData.isDir) {
                hoverOptions = listView.host.emptyList
                return
            }
            const r = StudioRouter.routeOptionsForFile(modelData.path, modelData.category, modelData.size || 0)
            hoverOptions = (r && r.options && r.options.length > 0) ? r.options : listView.host.emptyList
        }

        ListView.onPooled: {
            hiddenStrobeAnim.stop()
            hiddenStrobeOp = 1.0
            resetHover()
        }
        ListView.onReused: {
            hiddenStrobeAnim.stop()
            hiddenStrobeOp = 1.0
            resetHover()
        }
        onModelDataChanged: {
            hiddenStrobeAnim.stop()
            hiddenStrobeOp = 1.0
            resetHover()
        }

        Timer {
            id: hoverPillTimer
            interval: 220
            repeat: false
            onTriggered: {
                if (!rowMouse.containsMouse) return
                rowItem.computeHoverOptions()
                if (rowItem.hoverOptions.length > 0) rowItem.hoverPillVisible = true
            }
        }

        SequentialAnimation {
            id: hiddenStrobeAnim
            NumberAnimation { target: rowItem; property: "hiddenStrobeOp"; from: 0.15; to: 1.0; duration: 70 }
            NumberAnimation { target: rowItem; property: "hiddenStrobeOp"; to: 0.35; duration: 55 }
            NumberAnimation { target: rowItem; property: "hiddenStrobeOp"; to: 1.0; duration: 95 }
        }

        Connections {
            target: listView.host
            function onHiddenStrobeSeqChanged() {
                if (listView.host.fxHeavy && rowItem.modelData && rowItem.modelData.hidden) {
                    hiddenStrobeAnim.restart()
                }
            }
        }

        width: listView.width
        height: Math.round(36 * listView.host.densK)
        radius: listView.host.r10
        color: isMarked ? listView.host.cGold16
             : (rowMouse.containsMouse && !isSel ? listView.host.cText06 : "transparent")
        border.width: isMarked ? 1 : 0
        border.color: isMarked ? listView.host.cGold70 : "transparent"
        opacity: (isCut ? 0.45 : (modelData && modelData.hidden ? 0.68 : 1.0)) * hiddenStrobeOp
        z: hoverPillVisible ? 20 : 2

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 12
            spacing: 10

            Text {
                visible: rowItem.isMarked
                text: "\uf00c"
                textFormat: Text.PlainText
                color: listView.host.cGold
                font.family: listView.host.fontMono
                font.pixelSize: listView.host.fs11
            }

            Text {
                text: listView.host.iconFor(rowItem.modelData)
                textFormat: Text.PlainText
                color: rowItem.catCol
                font.family: listView.host.fontMono
                font.pixelSize: listView.host.fs14
                Layout.preferredWidth: 18
                horizontalAlignment: Text.AlignHCenter
            }

            Text {
                Layout.fillWidth: true
                text: rowItem.modelData ? rowItem.modelData.name : ""
                textFormat: Text.PlainText
                color: rowItem.isSel ? listView.host.cText : (rowItem.modelData && rowItem.modelData.isDir ? listView.host.cText : listView.host.cTextDim)
                font.family: listView.host.fontUi
                font.pixelSize: listView.host.fs12
                font.weight: (rowItem.isSel || (rowItem.modelData && rowItem.modelData.isDir)) ? Font.Medium : Font.Normal
                elide: Text.ElideRight
            }

            Text {
                visible: Boolean(rowItem.modelData && rowItem.modelData.isSymlink)
                text: "\uf0c1"
                textFormat: Text.PlainText
                color: listView.host.cCyan
                font.family: listView.host.fontMono
                font.pixelSize: listView.host.fs10
            }

            Text {
                visible: !rowItem.hoverPillVisible
                text: rowItem.modelData ? (rowItem.modelData.isDir ? "DIR" : rowItem.modelData.sizeText) : ""
                textFormat: Text.PlainText
                color: listView.host.cTextDim
                font.family: listView.host.fontMono
                font.pixelSize: listView.host.fs10
            }
        }

        MouseArea {
            id: rowMouse
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.PointingHandCursor
            onContainsMouseChanged: {
                if (containsMouse) {
                    if (rowItem.modelData && !rowItem.modelData.isDir) hoverPillTimer.restart()
                } else {
                    rowItem.resetHover()
                }
            }
            onClicked: (mouse) => {
                listView.host.selectedIndex = rowItem.index
                listView.host.schedulePreview()
                if (mouse.button === Qt.RightButton) {
                    const pt = rowMouse.mapToItem(listView.host.containerItem, mouse.x, mouse.y)
                    listView.host.openContextMenu(rowItem.modelData, pt.x, pt.y)
                } else if (mouse.modifiers & Qt.ControlModifier) {
                    listView.host.closeContextMenu()
                    listView.host.toggleMarkItem(rowItem.modelData)
                } else {
                    listView.host.closeContextMenu()
                }
            }
            onDoubleClicked: listView.host.activateItem(rowItem.modelData)
        }

        // Ленивый контекстный pill студий (создаётся только при активном hover)
        Loader {
            anchors.right: parent.right
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            z: 10
            active: rowItem.hoverPillVisible && rowItem.hoverOptions.length > 0
            sourceComponent: Component {
                Rectangle {
                    width: pillRow.implicitWidth + 10
                    height: 24
                    radius: listView.host.r8
                    color: listView.host.cBg92
                    border.width: 1
                    border.color: listView.host.cAccent55

                    Row {
                        id: pillRow
                        anchors.centerIn: parent
                        spacing: 4
                        Repeater {
                            model: rowItem.hoverOptions
                            delegate: Rectangle {
                                id: optChip
                                required property var modelData
                                height: 18
                                width: optChipRow.implicitWidth + 10
                                radius: listView.host.r6
                                color: optChipM.containsMouse ? listView.host.accent : listView.host.cAccent16

                                Row {
                                    id: optChipRow
                                    anchors.centerIn: parent
                                    spacing: 4
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: optChip.modelData.icon || "\uf121"
                                        textFormat: Text.PlainText
                                        font.family: listView.host.fontMono
                                        font.pixelSize: listView.host.fs9
                                        color: optChipM.containsMouse ? listView.host.cOnAccent : listView.host.accent
                                    }
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: optChip.modelData.shortLabel || optChip.modelData.label || ""
                                        textFormat: Text.PlainText
                                        font.family: listView.host.fontUi
                                        font.pixelSize: listView.host.fs9
                                        font.bold: true
                                        color: optChipM.containsMouse ? listView.host.cOnAccent : listView.host.cText
                                    }
                                }
                                MouseArea {
                                    id: optChipM
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: (mouse) => {
                                        mouse.accepted = true
                                        listView.host.runHoverOption(optChip.modelData, rowItem.modelData)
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
