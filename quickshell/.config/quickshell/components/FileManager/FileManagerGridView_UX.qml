// =========================================================================
// [UX] DEVX FILE MANAGER — INTERACTIVE GRID VIEW & ARROW-KEY KICK PHYSICS
// =========================================================================
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import "../../theme"
import "../../services"
import "../Shared"

        GridView {
            id: fileGrid
    required property var host
    readonly property var root: host
            readonly property int cols: Math.max(1, Math.floor(width / 116))
            cellWidth: Math.floor(width / cols)
            cellHeight: 100
            cacheBuffer: 280
            model: root.filteredItems
            currentIndex: root.selectedIndex
            clip: true

            onColsChanged: root.gridCols = cols
            Component.onCompleted: {
                root.gridCols = cols
                if (currentIndex >= 0) positionViewAtIndex(currentIndex, GridView.Contain)
            }

            NumberAnimation {
                id: gridScrollAnim
                target: fileGrid
                property: "contentY"
                duration: root.dur(145)
                easing.type: Easing.OutCubic
            }

            onCurrentIndexChanged: {
                if (currentIndex < 0) return
                if (root.perfMode || root.durMul <= 0) {
                    positionViewAtIndex(currentIndex, GridView.Contain)
                    return
                }
                const row = Math.floor(currentIndex / Math.max(1, cols))
                const rowTop = row * cellHeight
                const rowBottom = rowTop + cellHeight
                const maxY = Math.max(0, contentHeight - height)
                let targetY = -1
                if (rowTop < contentY) {
                    targetY = Math.max(0, rowTop - 6)
                } else if (rowBottom > contentY + height) {
                    targetY = Math.min(maxY, rowBottom - height + 6)
                }
                if (targetY >= 0 && Math.abs(targetY - contentY) > 1) {
                    gridScrollAnim.stop()
                    gridScrollAnim.to = targetY
                    gridScrollAnim.start()
                } else {
                    positionViewAtIndex(currentIndex, GridView.Contain)
                }
            }

            highlightFollowsCurrentItem: false
            highlight: Item {
                id: gridHighlightHost
                x: 0
                y: 0
                width: fileGrid.width
                height: fileGrid.height
                visible: root.selectedIndex >= 0
                readonly property real targetX: fileGrid.currentItem ? fileGrid.currentItem.x : 0
                readonly property real targetY: fileGrid.currentItem ? fileGrid.currentItem.y : 0

                // Клон-шлейф #3 (малиновый контур)
                Rectangle {
                    width: Math.max(60, fileGrid.cellWidth - 8); height: 92
                    x: gridHighlightHost.targetX
                    y: gridHighlightHost.targetY
                    radius: root.r(16)
                    color: "transparent"
                    border.width: 1.5
                    border.color: root.cCrimson
                    scale: 0.96
                    visible: root.fxHeavy && opacity > 0.02
                    opacity: Math.min(0.42, Math.hypot(x - gridHighlightHost.targetX, y - gridHighlightHost.targetY) / 60.0)
                    Behavior on x { enabled: root.fxHeavy; SpringAnimation { spring: 3.1; damping: 0.54; mass: 0.88 } }
                    Behavior on y { enabled: root.fxHeavy; SpringAnimation { spring: 3.1; damping: 0.54; mass: 0.88 } }
                }

                // Клон-шлейф #2 (циановый контур)
                Rectangle {
                    width: Math.max(60, fileGrid.cellWidth - 8); height: 92
                    x: gridHighlightHost.targetX
                    y: gridHighlightHost.targetY
                    radius: root.r(16)
                    color: "transparent"
                    border.width: 1.5
                    border.color: root.cCyan
                    scale: 0.98
                    visible: root.fxHeavy && opacity > 0.02
                    opacity: Math.min(0.55, Math.hypot(x - gridHighlightHost.targetX, y - gridHighlightHost.targetY) / 48.0)
                    Behavior on x { enabled: root.fxHeavy; SpringAnimation { spring: 4.0; damping: 0.44; mass: 0.72 } }
                    Behavior on y { enabled: root.fxHeavy; SpringAnimation { spring: 4.0; damping: 0.44; mass: 0.72 } }
                }

                // Клон-шлейф #1 (акцентный контур)
                Rectangle {
                    width: Math.max(60, fileGrid.cellWidth - 8); height: 92
                    x: gridHighlightHost.targetX
                    y: gridHighlightHost.targetY
                    radius: root.r(16)
                    color: root.glass(root.accent, 0.10)
                    border.width: 2
                    border.color: root.accent
                    visible: root.fxHeavy && opacity > 0.02
                    opacity: Math.min(0.72, Math.hypot(x - gridHighlightHost.targetX, y - gridHighlightHost.targetY) / 36.0)
                    Behavior on x { enabled: root.fxHeavy; SpringAnimation { spring: 4.9; damping: 0.36; mass: 0.60 } }
                    Behavior on y { enabled: root.fxHeavy; SpringAnimation { spring: 4.9; damping: 0.36; mass: 0.60 } }
                }

                // Ведущая карточка выделения
                Rectangle {
                    width: Math.max(60, fileGrid.cellWidth - 8); height: 92
                    x: gridHighlightHost.targetX
                    y: gridHighlightHost.targetY
                    radius: root.r(16)
                    color: root.selKind === "fill" ? root.accent : root.glass(root.accent, 0.16)
                    border.width: root.selKind === "outline" ? 1 : 0
                    border.color: root.accent
                    scale: root.gridPulseScale
                    transformOrigin: Item.Center
                    transform: Translate { x: root.gridKickX; y: root.gridKickY }
                    Behavior on x { enabled: !root.perfMode && root.durMul > 0; SpringAnimation { spring: 7.4; damping: 0.40; mass: 0.42 } }
                    Behavior on y { enabled: !root.perfMode && root.durMul > 0; SpringAnimation { spring: 7.4; damping: 0.40; mass: 0.42 } }
                }
            }

            ScrollBar.vertical: ScrollBar {
                width: 4
                policy: ScrollBar.AsNeeded
                contentItem: Rectangle {
                    radius: 2
                    color: root.glass(root.accent, 0.45)
                }
            }

            delegate: Item {
                id: gridDelegate
                required property var modelData
                required property int index
                width: Math.max(60, fileGrid.cellWidth - 8); height: 92
                readonly property bool isSel: index === root.selectedIndex
                readonly property bool isMarked: root.isPathMarked(modelData.path)
                readonly property bool isCut: root.isPathInCutBuffer(modelData.path)
                readonly property color selTxt: (isSel && root.selKind === "fill") ? root.onAccent : (isSel ? root.accent : root.cText)

                property real hiddenStrobeOp: 1.0
                readonly property int strobeToken: modelData.hidden ? root.hiddenStrobeSeq : 0
                onStrobeTokenChanged: {
                    if (strobeToken > 0 && root.fxHeavy) gridStrobeAnim.restart()
                }
                NumberAnimation { id: gridStrobeAnim; target: gridDelegate; property: "hiddenStrobeOp"; from: 0.45; to: 1.0; duration: 140; easing.type: Easing.OutQuad }

                opacity: (isCut ? 0.55 : 1.0) * hiddenStrobeOp
                scale: (!root.perfMode && root.durMul > 0 && isSel) ? 1.035 : ((root.hoverFx && gridMouse.containsMouse) ? 1.02 : 1.0)
                transformOrigin: Item.Center
                Behavior on scale { enabled: !root.perfMode && root.durMul > 0; SpringAnimation { spring: 6.5; damping: 0.45; mass: 0.45 } }

                Rectangle {
                    anchors.fill: parent
                    radius: root.r(16)
                    color: isMarked
                           ? root.glass(root.accent, 0.12)
                           : ((!isSel && gridMouse.containsMouse) ? root.glass(root.cText, 0.06) : "transparent")
                    border.width: isMarked && !isSel ? 1 : 0
                    border.color: root.glass(root.accent, 0.45)
                    Behavior on color { ColorAnimation { duration: root.dur(120) } }
                }

                Text {
                    visible: isMarked
                    anchors.top: parent.top
                    anchors.right: parent.right
                    anchors.margins: 7
                    text: "◆"
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: root.fs(10)
                    color: (isSel && root.selKind === "fill") ? root.onAccent : root.accent
                }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 8
                    spacing: 6
                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: root.iconFor(modelData)
                        color: isSel ? selTxt : root.categoryColor(modelData)
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 28
                        scale: (root.hoverFx && gridMouse.containsMouse) ? 1.08 : 1.0
                        Behavior on scale { NumberAnimation { duration: root.dur(140); easing.type: root.easeEmph; easing.overshoot: root.overshoot } }
                    }
                    Text {
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        text: modelData.name
                        elide: Text.ElideRight
                        maximumLineCount: 2
                        wrapMode: Text.WrapAnywhere
                        color: selTxt
                        font.family: root.fontUi
                        font.pixelSize: root.fs(11)
                        font.weight: isSel ? Font.DemiBold : Font.Normal
                        opacity: modelData.hidden ? 0.72 : 1.0
                    }
                }

                MouseArea {
                    id: gridMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: (mouse) => {
                        if (mouse.modifiers & Qt.ControlModifier) {
                            root.toggleMarkItem(modelData)
                        }
                        root.selectedIndex = index
                        root.schedulePreview()
                    }
                    onDoubleClicked: root.activateItem(modelData)
                }
            }
        }

