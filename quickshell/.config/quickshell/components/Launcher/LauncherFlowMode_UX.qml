// =========================================================================
// [UX] DEVX LAUNCHER — MODE 3: CURVED FAN ARC COVER FLOW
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

        PathView {
            id: coverFlow
    required property var host
    readonly property var root: host
            model: root.filteredApps
            currentIndex: root.appSel
            onCurrentIndexChanged: {
                if (root.appViewMode === "flow" && currentIndex >= 0 && root.appSel !== currentIndex) {
                    root.appSel = currentIndex;
                }
            }
            pathItemCount: 7
            preferredHighlightBegin: 0.5
            preferredHighlightEnd: 0.5
            highlightRangeMode: PathView.StrictlyEnforceRange
            highlightMoveDuration: root.dur(240)
            dragMargin: 120

            readonly property real arcPeakY: height * 0.44
            readonly property real arcEdgeY: arcPeakY + 48

            WheelHandler {
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                property real accum: 0
                onWheel: function(event) {
                    const delta = Math.abs(event.angleDelta.x) > Math.abs(event.angleDelta.y)
                                ? event.angleDelta.x : event.angleDelta.y;
                    root.triggerBeatPulse();
                    accum += delta;
                    while (accum >= 100) {
                        coverFlow.decrementCurrentIndex();
                        accum -= 100;
                    }
                    while (accum <= -100) {
                        coverFlow.incrementCurrentIndex();
                        accum += 100;
                    }
                    event.accepted = true;
                }
            }

            // Изогнутая дуга (веер): края опущены на +48px и наклонены, центр в верхней точке дуги
            path: Path {
                startX: -20
                startY: coverFlow.arcEdgeY

                PathAttribute { name: "itemScale"; value: 0.72 }
                PathAttribute { name: "itemTilt"; value: -16 }
                PathAttribute { name: "itemOpacity"; value: 0.44 }
                PathAttribute { name: "itemZ"; value: 1 }

                PathQuad {
                    x: coverFlow.width / 2
                    y: coverFlow.arcPeakY
                    controlX: coverFlow.width * 0.25
                    controlY: coverFlow.arcPeakY
                }

                PathAttribute { name: "itemScale"; value: 1.0 }
                PathAttribute { name: "itemTilt"; value: 0 }
                PathAttribute { name: "itemOpacity"; value: 1.0 }
                PathAttribute { name: "itemZ"; value: 100 }

                PathQuad {
                    x: coverFlow.width + 20
                    y: coverFlow.arcEdgeY
                    controlX: coverFlow.width * 0.75
                    controlY: coverFlow.arcPeakY
                }

                PathAttribute { name: "itemScale"; value: 0.72 }
                PathAttribute { name: "itemTilt"; value: 16 }
                PathAttribute { name: "itemOpacity"; value: 0.44 }
                PathAttribute { name: "itemZ"; value: 1 }
            }

            delegate: Item {
                id: flowCardWrap
                required property var modelData
                required property int index

                readonly property bool isCenter: PathView.isCurrentItem
                readonly property real vScale: PathView.itemScale !== undefined ? PathView.itemScale : 1.0
                readonly property real vTilt: PathView.itemTilt !== undefined ? PathView.itemTilt : 0.0
                readonly property real vOpacity: PathView.itemOpacity !== undefined ? PathView.itemOpacity : 1.0
                readonly property real vZ: PathView.itemZ !== undefined ? PathView.itemZ : 1.0

                property real centerThrust: isCenter ? 1.12 : 1.0

                width: 210
                height: 268
                scale: vScale * centerThrust * (0.94 + 0.06 * root.modeCascadeProgress)
                opacity: vOpacity
                z: vZ

                Behavior on centerThrust {
                    enabled: root.fxHeavy
                    NumberAnimation { duration: root.dur(240); easing.type: Easing.OutBack; easing.overshoot: 1.5 }
                }

                transform: Rotation {
                    origin.x: flowCardWrap.width / 2
                    origin.y: flowCardWrap.height * 0.88
                    axis { x: 0; y: 0; z: 1 }
                    angle: flowCardWrap.vTilt
                }

                Rectangle {
                    anchors.fill: parent
                    radius: root.r(26)
                    color: flowCardWrap.isCenter
                           ? Qt.alpha(root.cBgElevated, root.glassSelAlpha)
                           : Qt.alpha(root.cBgCard, root.glassCardAlpha)
                    border.width: flowCardWrap.isCenter ? 2.5 : 1
                    border.color: flowCardWrap.isCenter ? root.cAccent : Qt.alpha(root.cBorder, 0.85)

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 18
                        spacing: 10

                        Rectangle {
                            Layout.alignment: Qt.AlignHCenter
                            width: Math.round(flowBadge.implicitWidth + 14)
                            height: 22
                            radius: root.r(10)
                            color: Qt.alpha(root.cBgBase, 0.55)
                            border.width: 1
                            border.color: flowCardWrap.isCenter ? Qt.alpha(root.cAccent, 0.6) : Qt.alpha(root.cBorder, 0.7)

                            Text {
                                id: flowBadge
                                anchors.centerIn: parent
                                text: flowCardWrap.modelData.terminal ? "TERMINAL" : "GUI APP"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: root.fs(9)
                                font.bold: true
                                color: flowCardWrap.isCenter ? root.cAccent : root.cSubtext
                            }
                        }

                        Item { Layout.fillHeight: true }

                        Item {
                            Layout.alignment: Qt.AlignHCenter
                            Layout.preferredWidth: 84
                            Layout.preferredHeight: 84

                            Image {
                                id: flowIcon
                                anchors.fill: parent
                                source: {
                                    const ic = flowCardWrap.modelData.icon;
                                    if (!ic) return "";
                                    if (ic.startsWith("/")) return "file://" + ic;
                                    return "image://icon/" + ic;
                                }
                                sourceSize: Qt.size(84, 84)
                                fillMode: Image.PreserveAspectFit
                                asynchronous: true
                            }

                            Text {
                                anchors.centerIn: parent
                                visible: flowIcon.status !== Image.Ready
                                text: flowCardWrap.modelData.terminal ? "\uf120" : "\uf135"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: root.fs(56)
                                color: flowCardWrap.isCenter ? root.cAccent : root.cSecondary
                            }
                        }

                        Item { Layout.fillHeight: true }

                        Text {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            text: flowCardWrap.modelData.name
                            font.family: root.fontUi
                            font.pixelSize: root.fs(14)
                            font.bold: flowCardWrap.isCenter
                            color: flowCardWrap.isCenter ? root.cText : root.cSubtext
                            wrapMode: Text.WordWrap
                            maximumLineCount: 2
                            elide: Text.ElideRight
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (flowCardWrap.isCenter) {
                                root.launchApp(flowCardWrap.modelData);
                            } else {
                                coverFlow.currentIndex = flowCardWrap.index;
                                searchInput.forceActiveFocus();
                            }
                        }
                    }
                }
            }
        }

