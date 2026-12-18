// =========================================================================
// [UX] DEVX LAUNCHER — MODE 1: VELOCITY CUT-IN RAIL LIST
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

        Rectangle {
    required property var host
            property alias listRef: centeredList
            radius: host.r(24)
            color: Qt.alpha(host.cBgCard, 0.78)
            border.width: 1
            border.color: Qt.alpha(host.cBorder, 0.75)
            clip: true

            PathView {
                id: centeredList
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 16
                anchors.topMargin: 6
                anchors.bottomMargin: 6
                clip: true
                visible: host.filteredApps.length > 0
                model: host.filteredApps
                currentIndex: host.appSel
                onCurrentIndexChanged: {
                    if (host.appViewMode === "list" && currentIndex >= 0 && host.appSel !== currentIndex) {
                        host.appSel = currentIndex;
                    }
                }

                readonly property real rowPitch: Math.round(64 * host.densK)
                readonly property int targetSlots: Math.max(5, Math.ceil((height + rowPitch) / rowPitch) + 1)
                readonly property int visibleSlots: Math.min(Math.max(1, host.filteredApps.length), targetSlots)
                readonly property real halfSpan: (visibleSlots * rowPitch) / 2.0

                pathItemCount: visibleSlots
                preferredHighlightBegin: 0.5
                preferredHighlightEnd: 0.5
                highlightRangeMode: PathView.StrictlyEnforceRange
                highlightMoveDuration: host.dur(220)
                dragMargin: 120

                WheelHandler {
                    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                    property real accum: 0
                    onWheel: function(event) {
                        host.triggerBeatPulse();
                        accum += event.angleDelta.y;
                        while (accum >= 90) {
                            centeredList.decrementCurrentIndex();
                            accum -= 90;
                        }
                        while (accum <= -90) {
                            centeredList.incrementCurrentIndex();
                            accum += 90;
                        }
                        event.accepted = true;
                    }
                }

                path: Path {
                    startX: centeredList.width / 2
                    startY: centeredList.height / 2 - centeredList.halfSpan

                    PathAttribute { name: "edgeFade"; value: 0.72 }
                    PathAttribute { name: "rowZ"; value: 1 }

                    PathLine {
                        x: centeredList.width / 2
                        y: centeredList.height / 2
                    }

                    PathAttribute { name: "edgeFade"; value: 1.0 }
                    PathAttribute { name: "rowZ"; value: 100 }

                    PathLine {
                        x: centeredList.width / 2
                        y: centeredList.height / 2 + centeredList.halfSpan
                    }

                    PathAttribute { name: "edgeFade"; value: 0.72 }
                    PathAttribute { name: "rowZ"; value: 1 }
                }

                delegate: Item {
                    id: centerRow
                    required property var modelData
                    required property int index

                    readonly property bool isSel: PathView.isCurrentItem
                    readonly property real edgeFade: PathView.edgeFade !== undefined ? PathView.edgeFade : 1.0
                    readonly property real vZ: PathView.rowZ !== undefined ? PathView.rowZ : 1.0

                    width: centeredList.width - 16
                    height: Math.round(64 * host.densK)
                    z: vZ

                    // Главная фишка: выбранная строка выдвигается вправо на +16px (SpringAnimation)
                    property real cutInShift: isSel ? 16 : 0
                    Behavior on cutInShift {
                        enabled: host.fxHeavy
                        SpringAnimation { spring: 4.5; damping: 0.38; epsilon: 0.2 }
                    }

                    transform: Translate {
                        x: Math.round(centerRow.cutInShift)
                    }

                    Rectangle {
                        id: rowCard
                        anchors.fill: parent
                        anchors.topMargin: 3
                        anchors.bottomMargin: 3
                        radius: host.r(16)
                        color: centerRow.isSel
                               ? Qt.alpha(host.cBgElevated, host.glassSelAlpha)
                               : (cRowMouse.containsMouse ? host.glass(host.cText, 0.06) : "transparent")
                        border.width: centerRow.isSel ? 1.5 : 0
                        border.color: centerRow.isSel ? Qt.alpha(host.cAccent, 0.7) : "transparent"

                        // Неактивные строки приглушены (opacity: 0.55, scale: 0.96)
                        opacity: centerRow.isSel ? 1.0 : (0.55 * centerRow.edgeFade)
                        scale: centerRow.isSel ? 1.0 : 0.96

                        Behavior on color { ColorAnimation { duration: host.dur(120) } }
                        Behavior on opacity { NumberAnimation { duration: host.dur(140) } }
                        Behavior on scale {
                            enabled: host.fxHeavy
                            NumberAnimation { duration: host.dur(160); easing.type: Easing.OutExpo }
                        }

                        // Левая акцентная полоса-лезвие (width: 5px)
                        Rectangle {
                            anchors.left: parent.left
                            anchors.leftMargin: 6
                            anchors.verticalCenter: parent.verticalCenter
                            width: 5
                            height: parent.height - 14
                            radius: 2.5
                            color: host.cAccent
                            visible: centerRow.isSel
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 20
                            anchors.rightMargin: 16
                            spacing: 12

                            Text {
                                Layout.preferredWidth: 24
                                text: host.pad2(centerRow.index + 1)
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: host.fs(11)
                                font.bold: centerRow.isSel
                                color: centerRow.isSel ? host.cAccent : host.cSubtext
                            }

                            // Увеличенная иконка 38x38 на активной строке
                            Item {
                                Layout.preferredWidth: centerRow.isSel ? 38 : 30
                                Layout.preferredHeight: centerRow.isSel ? 38 : 30

                                Behavior on Layout.preferredWidth {
                                    enabled: host.fxHeavy
                                    NumberAnimation { duration: 150; easing.type: Easing.OutBack }
                                }
                                Behavior on Layout.preferredHeight {
                                    enabled: host.fxHeavy
                                    NumberAnimation { duration: 150; easing.type: Easing.OutBack }
                                }

                                Image {
                                    id: cRowIcon
                                    anchors.fill: parent
                                    source: {
                                        const ic = centerRow.modelData.icon;
                                        if (!ic) return "";
                                        if (ic.startsWith("/")) return "file://" + ic;
                                        return "image://icon/" + ic;
                                    }
                                    sourceSize: Qt.size(40, 40)
                                    fillMode: Image.PreserveAspectFit
                                    asynchronous: true
                                }

                                Text {
                                    anchors.centerIn: parent
                                    visible: cRowIcon.status !== Image.Ready
                                    text: centerRow.modelData.terminal ? "\uf120" : "\uf135"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: host.fs(centerRow.isSel ? 22 : 18)
                                    color: centerRow.isSel ? host.cAccent : host.cSecondary
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2

                                Text {
                                    Layout.fillWidth: true
                                    text: centerRow.modelData.name
                                    font.family: host.fontUi
                                    font.pixelSize: host.fs(centerRow.isSel ? 15 : 13)
                                    font.bold: centerRow.isSel
                                    color: centerRow.isSel ? host.cText : host.cSubtext
                                    elide: Text.ElideRight
                                }

                                Text {
                                    Layout.fillWidth: true
                                    visible: centerRow.modelData.comment !== ""
                                    text: centerRow.modelData.comment
                                    font.family: host.fontUi
                                    font.pixelSize: host.fs(11)
                                    color: host.cSubtext
                                    elide: Text.ElideRight
                                }
                            }

                            Rectangle {
                                width: Math.round(rowBadge.implicitWidth + 14)
                                height: 22
                                radius: host.r(10)
                                color: centerRow.isSel ? Qt.alpha(host.cAccent, 0.16) : "transparent"
                                border.width: centerRow.isSel ? 1 : 0
                                border.color: Qt.alpha(host.cAccent, 0.5)

                                Text {
                                    id: rowBadge
                                    anchors.centerIn: parent
                                    text: centerRow.modelData.terminal ? "CLI" : "GUI"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: host.fs(10)
                                    font.bold: true
                                    color: centerRow.isSel ? host.cAccent : host.cSubtext
                                }
                            }
                        }
                    }

                    MouseArea {
                        id: cRowMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (centerRow.isSel) {
                                host.launchApp(centerRow.modelData);
                            } else {
                                centeredList.currentIndex = centerRow.index;
                                searchInput.forceActiveFocus();
                            }
                        }
                    }
                }
            }
        }

