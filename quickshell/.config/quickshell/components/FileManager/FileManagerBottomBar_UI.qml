// =========================================================================
// [UI] DEVX FILE MANAGER — BOTTOM ACTION, RENAME/NEW & STATUS BAR
// =========================================================================
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import "../../theme"
import "../../services"
import "../Shared"

                Rectangle {
    id: bottomBarRoot
    required property var host
    readonly property var root: host
    property var keyFocusTarget: null
    property alias actionInput: actionInput
                    visible: root.actionMode !== ""
                    Layout.fillWidth: true
                    Layout.preferredHeight: root.actionMode !== "" ? 40 : 0
                    height: 40
                    radius: root.r(16)
                    color: root.glass(root.cSurface, 0.65)
                    border.width: 2
                    border.color: root.actionMode !== ""
                                  ? (root.actionMode === "trash" ? root.cDanger : root.accent)
                                  : (root.statusError !== "" ? root.cDanger : (root.statusToast !== "" ? root.cSuccess : root.cMangaBorder))
                    Behavior on border.color { ColorAnimation { duration: root.dur(150) } }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 14
                        anchors.rightMargin: 14
                        spacing: 10

                        Text {
                            visible: root.actionMode === ""
                            Layout.fillWidth: true
                            text: root.statusError !== "" ? ("Error: " + root.statusError)
                                  : (root.statusToast !== "" ? ("◆ " + root.statusToast)
                                  : (root.filteredItems.length + " items · Space: Mark · Ctrl+C/X/V: URI · Ctrl+Shift+C: Path · Ctrl+D: Clone · Ctrl+Shift+V: Paste Clip"))
                            color: root.statusError !== "" ? root.cDanger : (root.statusToast !== "" ? root.cSuccess : root.cTextDim)
                            font.family: root.fontUi
                            font.pixelSize: root.fs(11)
                            font.bold: root.statusError !== "" || root.statusToast !== ""
                            elide: Text.ElideRight
                        }

                        Text {
                            visible: root.actionMode === "mkdir" || root.actionMode === "mkfile" || root.actionMode === "rename"
                            text: root.actionMode === "mkdir" ? "New folder:" : (root.actionMode === "mkfile" ? "New file:" : "Rename to:")
                            color: root.accent
                            font.family: root.fontUi
                            font.pixelSize: root.fs(11)
                            font.bold: true
                        }
                        TextInput {
                            id: actionInput
                            visible: root.actionMode === "mkdir" || root.actionMode === "mkfile" || root.actionMode === "rename"
                            Layout.fillWidth: true
                            color: root.cText
                            font.family: root.fontUi
                            font.pixelSize: root.fs(12)
                            Keys.onReturnPressed: root.commitAction()
                            Keys.onEscapePressed: { root.actionMode = ""; bottomBarRoot.keyFocusTarget.forceActiveFocus() }
                        }

                        RowLayout {
                            visible: root.actionMode === "trash"
                            Layout.fillWidth: true
                            spacing: 8

                            Text {
                                Layout.fillWidth: true
                                text: root.selectedPaths.length > 1
                                      ? ("Move " + root.selectedPaths.length + " marked items to Trash?")
                                      : (root.selectedItem ? ("Move '" + root.selectedItem.name + "' to Trash?") : "")
                                color: root.cDanger
                                font.family: root.fontUi
                                font.pixelSize: root.fs(11)
                                font.bold: true
                                elide: Text.ElideRight
                            }

                            Rectangle {
                                width: 98; height: 26; radius: root.r(13)
                                color: confirmTrashMouse.containsMouse ? root.cDanger : root.glass(root.cDanger, 0.22)
                                scale: confirmTrashMouse.pressed ? 0.94 : ((root.hoverFx && confirmTrashMouse.containsMouse) ? 1.04 : 1.0)
                                Behavior on color { ColorAnimation { duration: root.dur(130) } }
                                Behavior on scale { NumberAnimation { duration: root.dur(130); easing.type: root.easeEmph; easing.overshoot: root.overshoot } }
                                Text {
                                    anchors.centerIn: parent
                                    text: "Confirm ↵"
                                    color: confirmTrashMouse.containsMouse ? "#ffffff" : root.cDanger
                                    font.family: root.fontUi
                                    font.pixelSize: root.fs(10)
                                    font.bold: true
                                }
                                MouseArea {
                                    id: confirmTrashMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.commitAction()
                                }
                            }

                            Rectangle {
                                width: 80; height: 26; radius: root.r(13)
                                color: cancelTrashMouse.containsMouse ? root.glass(root.cText, 0.12) : "transparent"
                                border.width: 1
                                border.color: root.glass(root.cText, 0.15)
                                scale: cancelTrashMouse.pressed ? 0.94 : ((root.hoverFx && cancelTrashMouse.containsMouse) ? 1.04 : 1.0)
                                Behavior on color { ColorAnimation { duration: root.dur(130) } }
                                Behavior on scale { NumberAnimation { duration: root.dur(130); easing.type: root.easeEmph; easing.overshoot: root.overshoot } }
                                Text {
                                    anchors.centerIn: parent
                                    text: "Cancel"
                                    color: root.cTextDim
                                    font.family: root.fontUi
                                    font.pixelSize: root.fs(10)
                                }
                                MouseArea {
                                    id: cancelTrashMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: { root.actionMode = ""; bottomBarRoot.keyFocusTarget.forceActiveFocus() }
                                }
                            }
                        }
                    }
                }

