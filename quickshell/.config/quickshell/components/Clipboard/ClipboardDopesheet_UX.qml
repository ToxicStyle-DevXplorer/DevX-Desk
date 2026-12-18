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
    property var searchInput: null
            property alias listRef: dopeList
            radius: host.r(20)
            color: Qt.alpha(host.cBgCard, 0.92)
            border.width: 1
            border.color: host.cBorder
            clip: true

            ListView {
                id: dopeList
                anchors.fill: parent
                anchors.margins: 10
                clip: true
                spacing: 5
                cacheBuffer: 240
                model: host.filteredItems
                boundsBehavior: Flickable.StopAtBounds

                delegate: Rectangle {
                    id: dRow
                    required property var modelData
                    required property int index
                    readonly property bool isSel: index === host.selectedIndex
                    readonly property bool isImg: modelData.type === "image"

                    width: dopeList.width
                    height: 44
                    radius: host.r(11)
                    color: isSel ? Qt.alpha(host.cBgElevated, 0.96) : (dRowM.containsMouse ? Qt.alpha(host.cText, 0.06) : Qt.alpha(host.cBgBase, 0.72))
                    border.width: isSel ? 1.5 : 1
                    border.color: isSel ? host.cAccent : host.cBorder

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 10

                        Text {
                            Layout.preferredWidth: 26
                            text: host.pad2(dRow.index + 1)
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: host.fs(10)
                            font.bold: dRow.isSel
                            color: dRow.isSel ? host.cAccent : host.cSubtext
                        }

                        Rectangle {
                            width: 34
                            height: 20
                            radius: host.r(6)
                            color: dRow.isImg ? Qt.alpha(host.cSecondary, 0.18) : Qt.alpha(host.cAccent, 0.18)
                            Text {
                                anchors.centerIn: parent
                                text: dRow.isImg ? "V1" : "T1"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: host.fs(9)
                                font.bold: true
                                color: dRow.isImg ? host.cSecondary : host.cAccent
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            text: dRow.isImg
                                  ? ("Screenshot PNG " + (dRow.modelData.width > 0 ? (dRow.modelData.width + "x" + dRow.modelData.height) : ""))
                                  : (dRow.modelData.content || "").replace(/\s+/g, " ")
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: host.fs(11)
                            font.bold: dRow.isSel
                            color: dRow.isSel ? host.cText : host.cSubtext
                            elide: Text.ElideRight
                        }

                        Text {
                            visible: Boolean(dRow.modelData.pinned)
                            text: "◆"
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: host.fs(11)
                            color: host.cGold
                        }

                        Text {
                            text: dRow.modelData.timestamp || ""
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: host.fs(10)
                            color: host.cSubtext
                        }
                    }

                    MouseArea {
                        id: dRowM
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: host.selectedIndex = dRow.index
                        onClicked: {
                            if (dRow.isSel) host.activateCurrentItem(false);
                            else host.selectedIndex = dRow.index;
                            searchInput.forceActiveFocus();
                        }
                    }
                }
            }
        }

