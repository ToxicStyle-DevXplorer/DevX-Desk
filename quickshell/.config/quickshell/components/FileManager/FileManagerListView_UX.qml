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
    readonly property var root: host
            spacing: 3
            cacheBuffer: 280
            model: root.filteredItems
            currentIndex: root.selectedIndex
            clip: true

            onCurrentIndexChanged: {
                if (currentIndex >= 0) {
                    positionViewAtIndex(currentIndex, ListView.Contain)
                    if (currentItem) root.speechPointerY = Math.max(24, currentItem.y - contentY + 12)
                }
            }
            onContentYChanged: {
                if (currentItem) root.speechPointerY = Math.max(24, currentItem.y - contentY + 12)
            }

            highlightFollowsCurrentItem: false
            highlight: Item {
                id: listHighlightHost
                x: 0
                y: 0
                width: fileList.width
                height: fileList.height
                visible: root.selectedIndex >= 0
                readonly property real targetY: fileList.currentItem ? fileList.currentItem.y : 0
                readonly property real rowH: Math.round(38 * root.densK)

                // Клон-шлейф #3 (дальний малиновый контур, высокий damping)
                Rectangle {
                    width: parent.width
                    height: listHighlightHost.rowH
                    y: listHighlightHost.targetY
                    radius: root.r(12)
                    color: "transparent"
                    border.width: 1.5
                    border.color: root.cCrimson
                    scale: 0.975
                    visible: root.fxHeavy && opacity > 0.02
                    opacity: Math.min(0.42, Math.abs(y - listHighlightHost.targetY) / 44.0)
                    Behavior on y {
                        enabled: root.fxHeavy
                        SpringAnimation { spring: 3.1; damping: 0.54; mass: 0.88 }
                    }
                }

                // Клон-шлейф #2 (средний циановый контур, средний damping)
                Rectangle {
                    width: parent.width
                    height: listHighlightHost.rowH
                    y: listHighlightHost.targetY
                    radius: root.r(12)
                    color: "transparent"
                    border.width: 1.5
                    border.color: root.cCyan
                    scale: 0.988
                    visible: root.fxHeavy && opacity > 0.02
                    opacity: Math.min(0.55, Math.abs(y - listHighlightHost.targetY) / 34.0)
                    Behavior on y {
                        enabled: root.fxHeavy
                        SpringAnimation { spring: 4.0; damping: 0.44; mass: 0.72 }
                    }
                }

                // Клон-шлейф #1 (ближний акцентный контур, быстрый damping)
                Rectangle {
                    width: parent.width
                    height: listHighlightHost.rowH
                    y: listHighlightHost.targetY
                    radius: root.r(12)
                    color: root.glass(root.accent, 0.10)
                    border.width: 2
                    border.color: root.accent
                    visible: root.fxHeavy && opacity > 0.02
                    opacity: Math.min(0.72, Math.abs(y - listHighlightHost.targetY) / 24.0)
                    Behavior on y {
                        enabled: root.fxHeavy
                        SpringAnimation { spring: 4.9; damping: 0.36; mass: 0.60 }
                    }
                }

                // Ведущая плашка выделения
                Rectangle {
                    width: parent.width
                    height: listHighlightHost.rowH
                    y: listHighlightHost.targetY
                    radius: root.r(12)
                    color: root.selKind === "fill" ? root.accent : root.glass(root.accent, 0.16)
                    border.width: root.selKind === "outline" ? 1 : 0
                    border.color: root.accent
                    Behavior on y {
                        enabled: !root.perfMode && root.durMul > 0
                        SpringAnimation { spring: 5.8; damping: 0.31; mass: 0.50 }
                    }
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
                id: rowDelegate
                required property var modelData
                required property int index
                width: fileList.width
                height: Math.round(38 * root.densK)
                readonly property bool isSel: index === root.selectedIndex
                readonly property bool isMarked: root.isPathMarked(modelData.path)
                readonly property bool isCut: root.isPathInCutBuffer(modelData.path)
                readonly property color selTxt: (isSel && root.selKind === "fill") ? root.onAccent : (isSel ? root.accent : root.cText)
                readonly property color selDim: (isSel && root.selKind === "fill") ? root.onAccent : root.cTextDim

                property real hiddenStrobeOp: 1.0
                readonly property int strobeToken: modelData.hidden ? root.hiddenStrobeSeq : 0
                onStrobeTokenChanged: {
                    if (strobeToken > 0 && root.fxHeavy) hiddenStrobeAnim.restart()
                }
                NumberAnimation { id: hiddenStrobeAnim; target: rowDelegate; property: "hiddenStrobeOp"; from: 0.45; to: 1.0; duration: 140; easing.type: Easing.OutQuad }

                opacity: (isCut ? 0.55 : 1.0) * hiddenStrobeOp

                Rectangle {
                    anchors.fill: parent
                    radius: root.r(12)
                    color: isMarked
                           ? root.glass(root.accent, 0.12)
                           : ((!isSel && rowMouse.containsMouse) ? root.glass(root.cText, 0.06) : "transparent")
                    border.width: isMarked && !isSel ? 1 : 0
                    border.color: root.glass(root.accent, 0.45)
                    Behavior on color { ColorAnimation { duration: root.dur(120) } }
                }

                Rectangle {
                    anchors.left: parent.left
                    anchors.leftMargin: 3
                    anchors.verticalCenter: parent.verticalCenter
                    width: 3
                    height: 18
                    radius: 1.5
                    color: (isSel && root.selKind === "fill") ? root.onAccent : root.categoryColor(modelData)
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
                        color: (isSel && root.selKind === "fill") ? root.onAccent : root.accent
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: root.fs(10)
                    }

                    Text {
                        text: root.iconFor(modelData)
                        color: isSel ? selTxt : root.categoryColor(modelData)
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: root.fs(15)
                    }

                    Text {
                        Layout.fillWidth: true
                        text: modelData.name + (modelData.isSymlink ? " →" : "")
                        elide: Text.ElideRight
                        color: selTxt
                        font.family: root.fontUi
                        font.pixelSize: root.fs(13)
                        font.weight: isSel ? Font.DemiBold : Font.Normal
                        opacity: modelData.hidden ? 0.72 : 1.0
                    }

                    Text {
                        text: modelData.sizeText
                        color: selDim
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: root.fs(11)
                        opacity: isSel ? 0.9 : 0.75
                    }
                }

                MouseArea {
                    id: rowMouse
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

