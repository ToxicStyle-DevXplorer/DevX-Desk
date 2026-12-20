// =========================================================================
// [UX] DEVX FILE MANAGER — INTERACTIVE LIST VIEW & CLONE AFTERIMAGE
// =========================================================================
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import "../../theme"
import "../../services"
import "../Shared"

        ListView {
            id: fileList
    required property var host
            spacing: 3
            cacheBuffer: 280
            model: host.filteredItems
            currentIndex: host.selectedIndex
            clip: true

            onCurrentIndexChanged: {
                if (currentIndex >= 0) {
                    positionViewAtIndex(currentIndex, ListView.Contain)
                    if (currentItem) host.speechPointerY = Math.max(24, currentItem.y - contentY + 12)
                }
            }
            onContentYChanged: {
                if (currentItem) host.speechPointerY = Math.max(24, currentItem.y - contentY + 12)
            }

            highlightFollowsCurrentItem: false
            highlight: Item {
                id: listHighlightHost
                x: 0
                y: 0
                width: fileList.width
                height: fileList.height
                visible: host.selectedIndex >= 0
                readonly property real targetY: fileList.currentItem ? fileList.currentItem.y : 0
                readonly property real rowH: Math.round(38 * host.densK)

                // Клон-шлейф #3 (дальний малиновый контур, высокий damping)
                Rectangle {
                    width: parent.width
                    height: listHighlightHost.rowH
                    y: listHighlightHost.targetY
                    radius: host.r(12)
                    color: "transparent"
                    border.width: 1.5
                    border.color: host.cCrimson
                    scale: 0.975
                    visible: host.fxHeavy && opacity > 0.02
                    opacity: Math.min(0.42, Math.abs(y - listHighlightHost.targetY) / 44.0)
                    Behavior on y {
                        enabled: host.fxHeavy
                        SpringAnimation { spring: 3.1; damping: 0.54; mass: 0.88 }
                    }
                }

                // Клон-шлейф #2 (средний циановый контур, средний damping)
                Rectangle {
                    width: parent.width
                    height: listHighlightHost.rowH
                    y: listHighlightHost.targetY
                    radius: host.r(12)
                    color: "transparent"
                    border.width: 1.5
                    border.color: host.cCyan
                    scale: 0.988
                    visible: host.fxHeavy && opacity > 0.02
                    opacity: Math.min(0.55, Math.abs(y - listHighlightHost.targetY) / 34.0)
                    Behavior on y {
                        enabled: host.fxHeavy
                        SpringAnimation { spring: 4.0; damping: 0.44; mass: 0.72 }
                    }
                }

                // Клон-шлейф #1 (ближний акцентный контур, быстрый damping)
                Rectangle {
                    width: parent.width
                    height: listHighlightHost.rowH
                    y: listHighlightHost.targetY
                    radius: host.r(12)
                    color: host.glass(host.accent, 0.10)
                    border.width: 2
                    border.color: host.accent
                    visible: host.fxHeavy && opacity > 0.02
                    opacity: Math.min(0.72, Math.abs(y - listHighlightHost.targetY) / 24.0)
                    Behavior on y {
                        enabled: host.fxHeavy
                        SpringAnimation { spring: 4.9; damping: 0.36; mass: 0.60 }
                    }
                }

                // Ведущая плашка выделения
                Rectangle {
                    width: parent.width
                    height: listHighlightHost.rowH
                    y: listHighlightHost.targetY
                    radius: host.r(12)
                    color: host.selKind === "fill" ? host.accent : host.glass(host.accent, 0.16)
                    border.width: host.selKind === "outline" ? 1 : 0
                    border.color: host.accent
                    Behavior on y {
                        enabled: !host.perfMode && host.durMul > 0
                        SpringAnimation { spring: 5.8; damping: 0.31; mass: 0.50 }
                    }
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
                id: rowDelegate
                required property var modelData
                required property int index
                width: fileList.width
                height: Math.round(38 * host.densK)
                readonly property bool isSel: index === host.selectedIndex
                readonly property bool isMarked: host.isPathMarked(modelData.path)
                readonly property bool isCut: host.isPathInCutBuffer(modelData.path)
                readonly property color selTxt: (isSel && host.selKind === "fill") ? host.onAccent : (isSel ? host.accent : host.cText)
                readonly property color selDim: (isSel && host.selKind === "fill") ? host.onAccent : host.cTextDim

                property real hiddenStrobeOp: 1.0
                readonly property int strobeToken: modelData.hidden ? host.hiddenStrobeSeq : 0
                onStrobeTokenChanged: {
                    if (strobeToken > 0 && host.fxHeavy) hiddenStrobeAnim.restart()
                }
                NumberAnimation { id: hiddenStrobeAnim; target: rowDelegate; property: "hiddenStrobeOp"; from: 0.45; to: 1.0; duration: 140; easing.type: Easing.OutQuad }

                opacity: (isCut ? 0.55 : 1.0) * hiddenStrobeOp

                Rectangle {
                    anchors.fill: parent
                    radius: host.r(12)
                    color: isMarked
                           ? host.glass(host.accent, 0.12)
                           : ((!isSel && rowMouse.containsMouse) ? host.glass(host.cText, 0.06) : "transparent")
                    border.width: isMarked && !isSel ? 1 : 0
                    border.color: host.glass(host.accent, 0.45)
                    Behavior on color { ColorAnimation { duration: host.dur(120) } }
                }

                Rectangle {
                    anchors.left: parent.left
                    anchors.leftMargin: 3
                    anchors.verticalCenter: parent.verticalCenter
                    width: 3
                    height: 18
                    radius: 1.5
                    color: (isSel && host.selKind === "fill") ? host.onAccent : host.categoryColor(modelData)
                    opacity: isSel ? 1.0 : 0.75
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 13
                    anchors.rightMargin: 12
                    spacing: 10

                    Text {
                        visible: isMarked
                        text: "◆"
                        color: (isSel && host.selKind === "fill") ? host.onAccent : host.accent
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: host.fs(10)
                    }

                    Text {
                        text: host.iconFor(modelData)
                        color: isSel ? selTxt : host.categoryColor(modelData)
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: host.fs(15)
                    }

                    Text {
                        Layout.fillWidth: true
                        text: modelData.name + (modelData.isSymlink ? " →" : "")
                        elide: Text.ElideRight
                        color: selTxt
                        font.family: host.fontUi
                        font.pixelSize: host.fs(13)
                        font.weight: isSel ? Font.DemiBold : Font.Normal
                        opacity: modelData.hidden ? 0.72 : 1.0
                    }

                    Text {
                        text: modelData.sizeText
                        color: selDim
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: host.fs(11)
                        opacity: isSel ? 0.9 : 0.75
                    }
                }

                readonly property var hoverRoute: modelData.isDir ? ({ defaultId: "", options: [] }) : StudioRouter.routeOptionsForFile(modelData.path, modelData.category, modelData.size || 0)
                readonly property var hoverOpts: hoverRoute.options || []
                property bool hoverPillVisible: false

                HoverHandler {
                    id: rowHover
                    onHoveredChanged: {
                        if (hovered && rowDelegate.hoverOpts.length > 0) {
                            rowPillTimer.restart()
                        } else {
                            rowPillTimer.stop()
                            rowDelegate.hoverPillVisible = false
                        }
                    }
                }

                Timer {
                    id: rowPillTimer
                    interval: 280
                    repeat: false
                    onTriggered: if (rowHover.hovered && rowDelegate.hoverOpts.length > 0) rowDelegate.hoverPillVisible = true
                }

                onModelDataChanged: {
                    rowPillTimer.stop()
                    hoverPillVisible = false
                }

                MouseArea {
                    id: rowMouse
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

                // Hover Action Pill («Открыть в…») — появляется через ~280 мс без сдвига вёрстки
                Rectangle {
                    id: rowActionPill
                    anchors.right: parent.right
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    z: 20
                    visible: opacity > 0.01
                    opacity: rowDelegate.hoverPillVisible ? 1.0 : 0.0
                    height: 26
                    width: rowPillRow.implicitWidth + 10
                    radius: host.r(9)
                    color: host.isDark ? Qt.alpha(host.cBg, 0.94) : Qt.alpha(host.cSurface, 0.96)
                    border.width: 1
                    border.color: host.glass(host.accent, 0.55)

                    Behavior on opacity { NumberAnimation { duration: host.dur(140); easing.type: Easing.OutCubic } }

                    Row {
                        id: rowPillRow
                        anchors.centerIn: parent
                        spacing: 4

                        Repeater {
                            model: rowDelegate.hoverOpts.slice(0, 3)
                            delegate: Rectangle {
                                required property var modelData
                                height: 20
                                width: optChipRow.implicitWidth + 10
                                radius: host.r(6)
                                color: optM.containsMouse ? host.accent : host.glass(host.accent, 0.14)
                                border.width: 1
                                border.color: optM.containsMouse ? host.accent : host.glass(host.accent, 0.35)
                                Behavior on color { ColorAnimation { duration: 100 } }

                                Row {
                                    id: optChipRow
                                    anchors.centerIn: parent
                                    spacing: 4
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: modelData.icon || "\uf08e"
                                        color: optM.containsMouse ? host.onAccent : host.accent
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: host.fs(10)
                                    }
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: modelData.label || ""
                                        color: optM.containsMouse ? host.onAccent : host.cText
                                        font.family: host.fontUi
                                        font.pixelSize: host.fs(10)
                                        font.weight: Font.DemiBold
                                    }
                                }

                                MouseArea {
                                    id: optM
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        host.selectedIndex = rowDelegate.index
                                        host.runHoverOption(modelData, rowDelegate.modelData)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

