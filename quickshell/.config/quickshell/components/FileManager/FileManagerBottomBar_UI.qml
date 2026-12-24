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
    property var keyFocusTarget: null
    property alias actionInput: actionInput
                    readonly property bool barActive: host.actionMode !== "" || host.statusError !== "" || host.statusToast !== ""
                    visible: barActive
                    Layout.fillWidth: true
                    Layout.preferredHeight: barActive ? 40 : 0
                    height: 40
                    radius: host.r(16)
                    color: host.glass(host.cSurface, 0.65)
                    border.width: 2
                    border.color: host.actionMode !== ""
                                  ? (host.actionMode === "trash" ? host.cDanger : host.accent)
                                  : (host.statusError !== "" ? host.cDanger : (host.statusToast !== "" ? host.cSuccess : host.cMangaBorder))
                    Behavior on border.color { ColorAnimation { duration: host.dur(150) } }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 14
                        anchors.rightMargin: 14
                        spacing: 10

                        Text {
                            visible: host.actionMode === ""
                            Layout.fillWidth: true
                            text: host.statusError !== "" ? ("Error: " + host.statusError)
                                  : (host.statusToast !== "" ? ("◆ " + host.statusToast)
                                  : (host.filteredItems.length + " items · Space: Mark · Ctrl+C/X/V: URI · Ctrl+Shift+C: Path · Ctrl+D: Clone · Ctrl+Shift+V: Paste Clip"))
                            color: host.statusError !== "" ? host.cDanger : (host.statusToast !== "" ? host.cSuccess : host.cTextDim)
                            font.family: host.fontUi
                            font.pixelSize: host.fs(11)
                            font.bold: host.statusError !== "" || host.statusToast !== ""
                            elide: Text.ElideRight
                        }

                        Text {
                            visible: host.actionMode === "mkdir" || host.actionMode === "mkfile" || host.actionMode === "rename"
                            text: host.actionMode === "mkdir" ? "New folder:" : (host.actionMode === "mkfile" ? "New file:" : "Rename to:")
                            color: host.accent
                            font.family: host.fontUi
                            font.pixelSize: host.fs(11)
                            font.bold: true
                        }
                        TextInput {
                            id: actionInput
                            visible: host.actionMode === "mkdir" || host.actionMode === "mkfile" || host.actionMode === "rename"
                            Layout.fillWidth: true
                            color: host.cText
                            font.family: host.fontUi
                            font.pixelSize: host.fs(12)
                            Keys.onReturnPressed: host.commitAction()
                            Keys.onEscapePressed: { host.actionMode = ""; bottomBarRoot.keyFocusTarget.forceActiveFocus() }
                        }

                        RowLayout {
                            visible: host.actionMode === "trash"
                            Layout.fillWidth: true
                            spacing: 8

                            Text {
                                Layout.fillWidth: true
                                text: host.selectedPaths.length > 1
                                      ? ("Move " + host.selectedPaths.length + " marked items to Trash?")
                                      : (host.selectedItem ? ("Move '" + host.selectedItem.name + "' to Trash?") : "")
                                color: host.cDanger
                                font.family: host.fontUi
                                font.pixelSize: host.fs(11)
                                font.bold: true
                                elide: Text.ElideRight
                            }

                            Rectangle {
                                width: 98; height: 26; radius: host.r(13)
                                color: confirmTrashMouse.containsMouse ? host.cDanger : host.glass(host.cDanger, 0.22)
                                scale: confirmTrashMouse.pressed ? 0.94 : ((host.hoverFx && confirmTrashMouse.containsMouse) ? 1.04 : 1.0)
                                Behavior on color { ColorAnimation { duration: host.dur(130) } }
                                Behavior on scale { NumberAnimation { duration: host.dur(130); easing.type: host.easeEmph; easing.overshoot: host.overshoot } }
                                Text {
                                    anchors.centerIn: parent
                                    text: "Confirm ↵"
                                    color: confirmTrashMouse.containsMouse ? "#ffffff" : host.cDanger
                                    font.family: host.fontUi
                                    font.pixelSize: host.fs(10)
                                    font.bold: true
                                }
                                MouseArea {
                                    id: confirmTrashMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: host.commitAction()
                                }
                            }

                            Rectangle {
                                width: 80; height: 26; radius: host.r(13)
                                color: cancelTrashMouse.containsMouse ? host.glass(host.cText, 0.12) : "transparent"
                                border.width: 1
                                border.color: host.glass(host.cText, 0.15)
                                scale: cancelTrashMouse.pressed ? 0.94 : ((host.hoverFx && cancelTrashMouse.containsMouse) ? 1.04 : 1.0)
                                Behavior on color { ColorAnimation { duration: host.dur(130) } }
                                Behavior on scale { NumberAnimation { duration: host.dur(130); easing.type: host.easeEmph; easing.overshoot: host.overshoot } }
                                Text {
                                    anchors.centerIn: parent
                                    text: "Cancel"
                                    color: host.cTextDim
                                    font.family: host.fontUi
                                    font.pixelSize: host.fs(10)
                                }
                                MouseArea {
                                    id: cancelTrashMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: { host.actionMode = ""; bottomBarRoot.keyFocusTarget.forceActiveFocus() }
                                }
                            }
                        }
                    }
                }

