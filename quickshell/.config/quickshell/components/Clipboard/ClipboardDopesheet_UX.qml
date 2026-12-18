// =========================================================================
// [UX] DEVX CLIPBOARD — COMPACT DOPESHEET LIST VIEW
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
    required property var host
    readonly property var root: host
    property var searchInput: null
            property alias listRef: dopeList
            radius: root.r(20)
            color: Qt.alpha(root.cBgCard, 0.92)
            border.width: 1
            border.color: root.cBorder
            clip: true

            ListView {
                id: dopeList
                anchors.fill: parent
                anchors.margins: 10
                clip: true
                spacing: 5
                cacheBuffer: 240
                model: root.filteredItems
                boundsBehavior: Flickable.StopAtBounds

                delegate: Rectangle {
                    id: dRow
                    required property var modelData
                    required property int index
                    readonly property bool isSel: index === root.selectedIndex
                    readonly property bool isImg: modelData.type === "image"

                    width: dopeList.width
                    height: 44
                    radius: root.r(11)
                    color: isSel ? Qt.alpha(root.cBgElevated, 0.96) : (dRowM.containsMouse ? Qt.alpha(root.cText, 0.06) : Qt.alpha(root.cBgBase, 0.72))
                    border.width: isSel ? 1.5 : 1
                    border.color: isSel ? root.cAccent : root.cBorder

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 10

                        Text {
                            Layout.preferredWidth: 26
                            text: root.pad2(dRow.index + 1)
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: root.fs(10)
                            font.bold: dRow.isSel
                            color: dRow.isSel ? root.cAccent : root.cSubtext
                        }

                        Rectangle {
                            width: 34
                            height: 20
                            radius: root.r(6)
                            color: dRow.isImg ? Qt.alpha(root.cSecondary, 0.18) : Qt.alpha(root.cAccent, 0.18)
                            Text {
                                anchors.centerIn: parent
                                text: dRow.isImg ? "V1" : "T1"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: root.fs(9)
                                font.bold: true
                                color: dRow.isImg ? root.cSecondary : root.cAccent
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            text: dRow.isImg
                                  ? ("Screenshot PNG " + (dRow.modelData.width > 0 ? (dRow.modelData.width + "x" + dRow.modelData.height) : ""))
                                  : (dRow.modelData.content || "").replace(/\s+/g, " ")
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: root.fs(11)
                            font.bold: dRow.isSel
                            color: dRow.isSel ? root.cText : root.cSubtext
                            elide: Text.ElideRight
                        }

                        Text {
                            visible: Boolean(dRow.modelData.pinned)
                            text: "◆"
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: root.fs(11)
                            color: root.cGold
                        }

                        Text {
                            text: dRow.modelData.timestamp || ""
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: root.fs(10)
                            color: root.cSubtext
                        }
                    }

                    MouseArea {
                        id: dRowM
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: root.selectedIndex = dRow.index
                        onClicked: {
                            if (dRow.isSel) root.activateCurrentItem(false);
                            else root.selectedIndex = dRow.index;
                            searchInput.forceActiveFocus();
                        }
                    }
                }
            }
        }

