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
            readonly property int cols: Math.max(1, Math.floor(width / 116))
            cellWidth: Math.floor(width / cols)
            cellHeight: 100
            cacheBuffer: 280
            model: host.filteredItems
            currentIndex: host.selectedIndex
            clip: true

            onColsChanged: host.gridCols = cols
            Component.onCompleted: {
                host.gridCols = cols
                if (currentIndex >= 0) positionViewAtIndex(currentIndex, GridView.Contain)
            }

            NumberAnimation {
                id: gridScrollAnim
                target: fileGrid
                property: "contentY"
                duration: host.dur(145)
                easing.type: Easing.OutCubic
            }

            onCurrentIndexChanged: {
                if (currentIndex < 0) return
                if (host.perfMode || host.durMul <= 0) {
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
                visible: host.selectedIndex >= 0
                readonly property real targetX: fileGrid.currentItem ? fileGrid.currentItem.x : 0
                readonly property real targetY: fileGrid.currentItem ? fileGrid.currentItem.y : 0

                // Клон-шлейф #3 (малиновый контур)
                Rectangle {
                    width: Math.max(60, fileGrid.cellWidth - 8); height: 92
                    x: gridHighlightHost.targetX
                    y: gridHighlightHost.targetY
                    radius: host.r(16)
                    color: "transparent"
                    border.width: 1.5
                    border.color: host.cCrimson
                    scale: 0.96
                    visible: host.fxHeavy && opacity > 0.02
                    opacity: Math.min(0.42, Math.hypot(x - gridHighlightHost.targetX, y - gridHighlightHost.targetY) / 60.0)
                    Behavior on x { enabled: host.fxHeavy; SpringAnimation { spring: 3.1; damping: 0.54; mass: 0.88 } }
                    Behavior on y { enabled: host.fxHeavy; SpringAnimation { spring: 3.1; damping: 0.54; mass: 0.88 } }
                }

                // Клон-шлейф #2 (циановый контур)
                Rectangle {
                    width: Math.max(60, fileGrid.cellWidth - 8); height: 92
                    x: gridHighlightHost.targetX
                    y: gridHighlightHost.targetY
                    radius: host.r(16)
                    color: "transparent"
                    border.width: 1.5
                    border.color: host.cCyan
                    scale: 0.98
                    visible: host.fxHeavy && opacity > 0.02
                    opacity: Math.min(0.55, Math.hypot(x - gridHighlightHost.targetX, y - gridHighlightHost.targetY) / 48.0)
                    Behavior on x { enabled: host.fxHeavy; SpringAnimation { spring: 4.0; damping: 0.44; mass: 0.72 } }
                    Behavior on y { enabled: host.fxHeavy; SpringAnimation { spring: 4.0; damping: 0.44; mass: 0.72 } }
                }

                // Клон-шлейф #1 (акцентный контур)
                Rectangle {
                    width: Math.max(60, fileGrid.cellWidth - 8); height: 92
                    x: gridHighlightHost.targetX
                    y: gridHighlightHost.targetY
                    radius: host.r(16)
                    color: host.glass(host.accent, 0.10)
                    border.width: 2
                    border.color: host.accent
                    visible: host.fxHeavy && opacity > 0.02
                    opacity: Math.min(0.72, Math.hypot(x - gridHighlightHost.targetX, y - gridHighlightHost.targetY) / 36.0)
                    Behavior on x { enabled: host.fxHeavy; SpringAnimation { spring: 4.9; damping: 0.36; mass: 0.60 } }
                    Behavior on y { enabled: host.fxHeavy; SpringAnimation { spring: 4.9; damping: 0.36; mass: 0.60 } }
                }

                // Ведущая карточка выделения
                Rectangle {
                    width: Math.max(60, fileGrid.cellWidth - 8); height: 92
                    x: gridHighlightHost.targetX
                    y: gridHighlightHost.targetY
                    radius: host.r(16)
                    color: host.selKind === "fill" ? host.accent : host.glass(host.accent, 0.16)
                    border.width: host.selKind === "outline" ? 1 : 0
                    border.color: host.accent
                    scale: host.gridPulseScale
                    transformOrigin: Item.Center
                    transform: Translate { x: host.gridKickX; y: host.gridKickY }
                    Behavior on x { enabled: !host.perfMode && host.durMul > 0; SpringAnimation { spring: 7.4; damping: 0.40; mass: 0.42 } }
                    Behavior on y { enabled: !host.perfMode && host.durMul > 0; SpringAnimation { spring: 7.4; damping: 0.40; mass: 0.42 } }
                }
            }

            ScrollBar.vertical: ScrollBar {
                width: 4
                policy: ScrollBar.AsNeeded
                contentItem: Rectangle {
                    radius: 2
                    color: host.glass(host.accent, 0.45)
                }
            }

            delegate: Item {
                id: gridDelegate
                required property var modelData
                required property int index
                width: Math.max(60, fileGrid.cellWidth - 8); height: 92
                readonly property bool isSel: index === host.selectedIndex
                readonly property bool isMarked: host.isPathMarked(modelData.path)
                readonly property bool isCut: host.isPathInCutBuffer(modelData.path)
                readonly property color selTxt: (isSel && host.selKind === "fill") ? host.onAccent : (isSel ? host.accent : host.cText)

                property real hiddenStrobeOp: 1.0
                readonly property int strobeToken: modelData.hidden ? host.hiddenStrobeSeq : 0
                onStrobeTokenChanged: {
                    if (strobeToken > 0 && host.fxHeavy) gridStrobeAnim.restart()
                }
                NumberAnimation { id: gridStrobeAnim; target: gridDelegate; property: "hiddenStrobeOp"; from: 0.45; to: 1.0; duration: 140; easing.type: Easing.OutQuad }

                opacity: (isCut ? 0.55 : 1.0) * hiddenStrobeOp
                scale: (!host.perfMode && host.durMul > 0 && isSel) ? 1.035 : ((host.hoverFx && gridMouse.containsMouse) ? 1.02 : 1.0)
                transformOrigin: Item.Center
                Behavior on scale { enabled: !host.perfMode && host.durMul > 0; SpringAnimation { spring: 6.5; damping: 0.45; mass: 0.45 } }

                Rectangle {
                    anchors.fill: parent
                    radius: host.r(16)
                    color: isMarked
                           ? host.glass(host.accent, 0.12)
                           : ((!isSel && gridMouse.containsMouse) ? host.glass(host.cText, 0.06) : "transparent")
                    border.width: isMarked && !isSel ? 1 : 0
                    border.color: host.glass(host.accent, 0.45)
                    Behavior on color { ColorAnimation { duration: host.dur(120) } }
                }

                Text {
                    visible: isMarked
                    anchors.top: parent.top
                    anchors.right: parent.right
                    anchors.margins: 7
                    text: "◆"
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: host.fs(10)
                    color: (isSel && host.selKind === "fill") ? host.onAccent : host.accent
                }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 8
                    spacing: 6
                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: host.iconFor(modelData)
                        color: isSel ? selTxt : host.categoryColor(modelData)
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 28
                        scale: (host.hoverFx && gridMouse.containsMouse) ? 1.08 : 1.0
                        Behavior on scale { NumberAnimation { duration: host.dur(140); easing.type: host.easeEmph; easing.overshoot: host.overshoot } }
                    }
                    Text {
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        text: modelData.name
                        elide: Text.ElideRight
                        maximumLineCount: 2
                        wrapMode: Text.WrapAnywhere
                        color: selTxt
                        font.family: host.fontUi
                        font.pixelSize: host.fs(11)
                        font.weight: isSel ? Font.DemiBold : Font.Normal
                        opacity: modelData.hidden ? 0.72 : 1.0
                    }
                }

                readonly property var hoverRoute: modelData.isDir ? ({ defaultId: "", options: [] }) : StudioRouter.routeOptionsForFile(modelData.path, modelData.category, modelData.size || 0)
                readonly property var hoverOpts: hoverRoute.options || []
                property bool hoverPillVisible: false

                HoverHandler {
                    id: gridHover
                    onHoveredChanged: {
                        if (hovered && gridDelegate.hoverOpts.length > 0) {
                            gridPillTimer.restart()
                        } else {
                            gridPillTimer.stop()
                            gridDelegate.hoverPillVisible = false
                        }
                    }
                }

                Timer {
                    id: gridPillTimer
                    interval: 280
                    repeat: false
                    onTriggered: if (gridHover.hovered && gridDelegate.hoverOpts.length > 0) gridDelegate.hoverPillVisible = true
                }

                onModelDataChanged: {
                    gridPillTimer.stop()
                    hoverPillVisible = false
                }

                MouseArea {
                    id: gridMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: (mouse) => {
                        if (mouse.modifiers & Qt.ControlModifier) {
                            host.toggleMarkItem(modelData)
                        }
                        host.selectedIndex = index
                        host.schedulePreview()
                        host.focusMainKeys()
                    }
                    onDoubleClicked: host.activateItem(modelData)
                }

                // Компактный Hover Action Pill поверх карточки сетки (не ломает double-click и не двигает контент)
                Rectangle {
                    id: gridActionPill
                    anchors.top: parent.top
                    anchors.right: parent.right
                    anchors.topMargin: 5
                    anchors.rightMargin: 5
                    z: 20
                    visible: opacity > 0.01
                    opacity: gridDelegate.hoverPillVisible ? 1.0 : 0.0
                    height: 22
                    width: gridPillRow.implicitWidth + 6
                    radius: host.r(7)
                    color: host.isDark ? Qt.alpha(host.cBg, 0.94) : Qt.alpha(host.cSurface, 0.96)
                    border.width: 1
                    border.color: host.glass(host.accent, 0.55)

                    Behavior on opacity { NumberAnimation { duration: host.dur(140); easing.type: Easing.OutCubic } }

                    Row {
                        id: gridPillRow
                        anchors.centerIn: parent
                        spacing: 3

                        Repeater {
                            model: gridDelegate.hoverOpts.slice(0, 2)
                            delegate: Rectangle {
                                required property var modelData
                                height: 18
                                width: gridDelegate.hoverOpts.length === 1 ? Math.min(gridDelegate.width - 18, gridOptLbl.implicitWidth + 14) : 22
                                radius: host.r(5)
                                color: gOptM.containsMouse ? host.accent : host.glass(host.accent, 0.16)
                                Behavior on color { ColorAnimation { duration: 100 } }

                                Text {
                                    id: gridOptLbl
                                    anchors.centerIn: parent
                                    text: gridDelegate.hoverOpts.length === 1
                                          ? ((modelData.icon || "") + " " + (modelData.label || "").replace("Editor", "").replace("Studio", ""))
                                          : (modelData.icon || "\uf08e")
                                    color: gOptM.containsMouse ? host.onAccent : host.accent
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: host.fs(10)
                                    font.bold: true
                                    elide: Text.ElideRight
                                }

                                MouseArea {
                                    id: gOptM
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        host.selectedIndex = gridDelegate.index
                                        host.runHoverOption(modelData, gridDelegate.modelData)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

