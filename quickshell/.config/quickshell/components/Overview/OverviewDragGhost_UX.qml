// =========================================================================
// [UX] DEVX OVERVIEW — FLOATING SOFT-BODY WOBBLE DRAG CARD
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

            Item {
    required property var host
    readonly property var ovWindow: host
                id: dragGhost
                visible: ovWindow.visible && ovWindow.draggedAddress !== "" && ovWindow.draggedClientData !== null
                readonly property var ghostToplevel: ovWindow.draggedClientData ? (ovWindow.waylandByAddr[ovWindow.draggedClientData._addrClean] || null) : null
                readonly property color ghostAccent: (ovWindow.draggedClientData && ovWindow.draggedClientData._accent !== "")
                    ? ovWindow.draggedClientData._accent : ovWindow.cYamanote
                readonly property bool hasPreview: !ovWindow.perfMode && ghostToplevel !== null

                width: 232
                height: hasPreview ? 128 : 66
                x: ovWindow.dragCursorX - width / 2
                y: ovWindow.dragCursorY - height / 2
                z: 500

                readonly property bool wobbleActive: visible && ovWindow.fxHeavy
                readonly property real targetSkewX: wobbleActive ? Math.max(-0.22, Math.min(0.22, -ovWindow.dragVelX * 0.010)) : 0.0
                readonly property real targetSkewY: wobbleActive ? Math.max(-0.22, Math.min(0.22, -ovWindow.dragVelY * 0.010)) : 0.0
                property real animSkewX: targetSkewX
                property real animSkewY: targetSkewY
                Behavior on animSkewX { enabled: ovWindow.fxHeavy; SpringAnimation { spring: 3.5; damping: 0.26 } }
                Behavior on animSkewY { enabled: ovWindow.fxHeavy; SpringAnimation { spring: 3.5; damping: 0.26 } }

                readonly property real velMag: wobbleActive ? Math.hypot(ovWindow.dragVelX, ovWindow.dragVelY) : 0.0
                readonly property real axisBias: (velMag > 0.4) ? ((Math.abs(ovWindow.dragVelX) - Math.abs(ovWindow.dragVelY)) / velMag) : 0.0
                readonly property real stretchAmt: wobbleActive ? Math.min(0.15, velMag * 0.006) : 0.0
                readonly property real targetScaleX: wobbleActive ? (1.0 + axisBias * stretchAmt) : 1.0
                readonly property real targetScaleY: wobbleActive ? (1.0 - axisBias * stretchAmt * 0.70) : 1.0
                property real animScaleX: targetScaleX
                property real animScaleY: targetScaleY
                Behavior on animScaleX { enabled: ovWindow.fxHeavy; SpringAnimation { spring: 3.5; damping: 0.26 } }
                Behavior on animScaleY { enabled: ovWindow.fxHeavy; SpringAnimation { spring: 3.5; damping: 0.26 } }

                transform: [
                    Matrix4x4 {
                        matrix: Qt.matrix4x4(
                            1, dragGhost.animSkewX, 0, -dragGhost.animSkewX * dragGhost.height * 0.5,
                            dragGhost.animSkewY, 1, 0, -dragGhost.animSkewY * dragGhost.width * 0.5,
                            0, 0, 1, 0,
                            0, 0, 0, 1
                        )
                    },
                    Scale {
                        origin.x: dragGhost.width / 2
                        origin.y: dragGhost.height / 2
                        xScale: dragGhost.animScaleX
                        yScale: dragGhost.animScaleY
                    }
                ]

                // Запаздывающий эластичный контур (Jelly Edge Frame)
                Rectangle {
                    visible: dragGhost.visible && ovWindow.fxHeavy
                    readonly property real lagX: dragGhost.visible ? Math.max(-18, Math.min(18, -ovWindow.dragVelX * 0.5)) : 0
                    readonly property real lagY: dragGhost.visible ? Math.max(-18, Math.min(18, -ovWindow.dragVelY * 0.5)) : 0
                    readonly property real morphR: ovWindow.r(16) + (dragGhost.visible ? Math.min(12, Math.hypot(ovWindow.dragVelX, ovWindow.dragVelY) * 0.32) : 0)

                    x: -4 + lagX
                    y: -4 + lagY
                    width: parent.width + 8
                    height: parent.height + 8
                    radius: morphR
                    color: Qt.alpha(dragGhost.ghostAccent, 0.16)
                    border.width: 2
                    border.color: Qt.alpha(dragGhost.ghostAccent, 0.85)
                    z: -1

                    Behavior on x { enabled: ovWindow.fxHeavy; SpringAnimation { spring: 3.5; damping: 0.26 } }
                    Behavior on y { enabled: ovWindow.fxHeavy; SpringAnimation { spring: 3.5; damping: 0.26 } }
                    Behavior on radius { enabled: ovWindow.fxHeavy; SpringAnimation { spring: 3.5; damping: 0.26 } }
                }

                Rectangle {
                    anchors.fill: parent
                    radius: ovWindow.r(14)
                    color: Qt.alpha(ovWindow.cBg, 0.95)
                    border.width: 2
                    border.color: ovWindow.hoveredTargetAddr !== "" ? "#00F5D4" : dragGhost.ghostAccent
                    clip: true

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 8
                        spacing: 6

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            Rectangle {
                                width: 28; height: 28; radius: 14
                                color: dragGhost.ghostAccent
                                Text {
                                    anchors.centerIn: parent
                                    text: ovWindow.draggedClientData ? ovWindow.draggedClientData._glyph : ""
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 12
                                    color: "#101114"
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 1
                                Text {
                                    Layout.fillWidth: true
                                    text: ovWindow.draggedClientData ? (ovWindow.draggedClientData.title || ovWindow.draggedClientData.class) : ""
                                    font.family: ovWindow.fontUi
                                    font.pixelSize: ovWindow.fs(11)
                                    font.bold: true
                                    color: ovWindow.cText
                                    elide: Text.ElideRight
                                }
                                Text {
                                    Layout.fillWidth: true
                                    text: ovWindow.hoveredTargetAddr !== ""
                                        ? (ovWindow.ctrlPressedDuringDrag ? "SPLIT WITH TARGET WINDOW" : "EXPAND OVER TARGET WINDOW")
                                        : (ovWindow.hoveredWsId > 0
                                            ? ("ROUTE -> JY-0" + ovWindow.hoveredWsId + " (" + ovWindow.transitWaypoints.length + " HOPS)")
                                            : "DROP ON STATION OR WINDOW")
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 8
                                    font.bold: true
                                    color: ovWindow.hoveredTargetAddr !== "" ? "#00F5D4" : ovWindow.cYamanote
                                    elide: Text.ElideRight
                                }
                            }
                        }

                        Rectangle {
                            visible: dragGhost.hasPreview
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: ovWindow.r(8)
                            color: "#0b0d11"
                            clip: true

                            ScreencopyView {
                                anchors.fill: parent
                                captureSource: dragGhost.visible ? dragGhost.ghostToplevel : null
                                live: false
                                paintCursor: false
                                constraintSize: Qt.size(216, 76)
                            }
                        }
                    }
                }
            }

