// =========================================================================
// [UX] DEVX LAUNCHER — MODE 2: 3-COLUMN TACTICAL CARDS DECK
// =========================================================================
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import "../../theme"
import "../../services"
import "../Shared"
import "charms.js" as Charms

        GridView {
            id: appGrid
    required property var host
    readonly property var root: host
            clip: true
            cacheBuffer: 240
            cellWidth: Math.max(1, Math.floor(width / 3))
            cellHeight: Math.round(118 * root.densK)
            model: root.filteredApps
            boundsBehavior: Flickable.StopAtBounds

            WheelHandler {
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                onWheel: function(event) {
                    root.triggerBeatPulse();
                    event.accepted = false;
                }
            }

            delegate: Item {
                id: appCardCell
                required property var modelData
                required property int index
                readonly property bool isSel: index === root.appSel
                readonly property real cascadeVal: root.fxHeavy
                                                 ? Math.max(0.0, Math.min(1.0, (root.modeCascadeProgress * 1.35) - Math.min(index, 12) * 0.03))
                                                 : 1.0

                width: appGrid.cellWidth
                height: appGrid.cellHeight
                opacity: cascadeVal
                z: isSel ? 50 : 1

                Rectangle {
                    id: tacticalTile
                    anchors.fill: parent
                    anchors.margins: 5
                    radius: root.r(20)
                    color: appCardCell.isSel
                           ? Qt.alpha(root.cBgElevated, root.glassSelAlpha)
                           : Qt.alpha(root.cBgCard, root.glassCardAlpha)
                    border.width: appCardCell.isSel ? 2 : 1
                    border.color: appCardCell.isSel ? root.cAccent : Qt.alpha(root.cBorder, 0.85)
                    clip: true

                    scale: (cardCellM.pressed ? 0.95 : (appCardCell.isSel ? 1.025 : ((root.hoverFx && cardCellM.containsMouse) ? 1.015 : 1.0))) * (0.93 + 0.07 * appCardCell.cascadeVal)

                    Behavior on color { ColorAnimation { duration: root.dur(140) } }
                    Behavior on border.color { ColorAnimation { duration: root.dur(140) } }
                    Behavior on scale {
                        NumberAnimation {
                            duration: cardCellM.pressed ? 60 : root.dur(160)
                            easing.type: cardCellM.pressed ? Easing.OutQuad : root.easeEmph
                            easing.overshoot: root.overshoot
                        }
                    }

                    // Диагональный акцентный уголок в правом верхнем углу у активной плитки
                    Item {
                        anchors.top: parent.top
                        anchors.right: parent.right
                        width: 32
                        height: 32
                        clip: true
                        visible: appCardCell.isSel

                        Rectangle {
                            width: 44
                            height: 44
                            x: 10
                            y: -22
                            rotation: 45
                            color: root.cAccent
                        }
                    }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 6

                        Item {
                            Layout.alignment: Qt.AlignHCenter
                            Layout.preferredWidth: 46
                            Layout.preferredHeight: 46
                            scale: (root.fxHeavy && appCardCell.isSel) ? 1.06 : 1.0
                            Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }

                            Image {
                                id: gridIcon
                                anchors.fill: parent
                                source: {
                                    const ic = appCardCell.modelData.icon;
                                    if (!ic) return "";
                                    if (ic.startsWith("/")) return "file://" + ic;
                                    return "image://icon/" + ic;
                                }
                                sourceSize: Qt.size(48, 48)
                                fillMode: Image.PreserveAspectFit
                                asynchronous: true
                            }

                            Text {
                                anchors.centerIn: parent
                                visible: gridIcon.status !== Image.Ready
                                text: appCardCell.modelData.terminal ? "\uf120" : "\uf135"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: root.fs(28)
                                color: appCardCell.isSel ? root.cAccent : root.cSecondary
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            text: appCardCell.modelData.name
                            font.family: root.fontUi
                            font.pixelSize: root.fs(11)
                            font.bold: appCardCell.isSel
                            color: appCardCell.isSel ? root.cText : root.cSubtext
                            wrapMode: Text.WordWrap
                            maximumLineCount: 2
                            elide: Text.ElideRight
                        }
                    }

                    MouseArea {
                        id: cardCellM
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: root.appSel = index
                        onClicked: {
                            if (appCardCell.isSel) root.launchApp(appCardCell.modelData);
                            else root.appSel = index;
                            searchInput.forceActiveFocus();
                        }
                    }
                }
            }
        }

