pragma ComponentBehavior: Bound
// =========================================================================
// [UX] DEVX CLIPBOARD — COMPACT DOPESHEET LIST VIEW
// =========================================================================
import QtQuick
import QtQuick.Layouts

Rectangle {
    id: dopeRoot
    required property var host
    property var searchInput: null
    property alias listRef: dopeList

    radius: host.rad20
    color: host.cPanelBg92
    border.width: 1
    border.color: host.cBorder

    ListView {
        id: dopeList
        anchors.fill: parent
        anchors.margins: 10
        clip: true
        spacing: 5
        reuseItems: true
        pixelAligned: true
        cacheBuffer: 240
        model: dopeRoot.host.filteredItems
        boundsBehavior: Flickable.StopAtBounds
        interactive: contentHeight > height

        delegate: Rectangle {
            id: dRow
            required property var modelData
            required property int index
            readonly property bool isSel: index === dopeRoot.host.selectedIndex
            readonly property bool isImg: modelData.type === "image"

            width: dopeList.width
            height: 44
            radius: dopeRoot.host.rad11
            color: isSel ? dopeRoot.host.cElev96 : (dRowM.containsMouse ? dopeRoot.host.cHover06 : dopeRoot.host.cBase72)
            border.width: isSel ? 1.5 : 1
            border.color: isSel ? dopeRoot.host.cAccent : dopeRoot.host.cBorder

            RowLayout {
                anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
                spacing: 10

                Text {
                    Layout.preferredWidth: 26
                    text: dopeRoot.host.pad2(dRow.index + 1)
                    textFormat: Text.PlainText
                    font.family: dopeRoot.host.fontMono
                    font.pixelSize: dopeRoot.host.fs10
                    font.bold: dRow.isSel
                    color: dRow.isSel ? dopeRoot.host.cAccent : dopeRoot.host.cSubtext
                }

                Rectangle {
                    Layout.preferredWidth: 34
                    Layout.preferredHeight: 20
                    radius: dopeRoot.host.rad6
                    color: dRow.isImg ? dopeRoot.host.cSec18 : dopeRoot.host.cAccent18
                    Text {
                        anchors.fill: parent
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        text: dRow.isImg ? "V1" : "T1"
                        textFormat: Text.PlainText
                        font.family: dopeRoot.host.fontMono
                        font.pixelSize: dopeRoot.host.fs9
                        font.bold: true
                        color: dRow.isImg ? dopeRoot.host.cSecondary : dopeRoot.host.cAccent
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: dRow.isImg
                          ? ("Screenshot PNG " + (dRow.modelData.width > 0 ? (dRow.modelData.width + "x" + dRow.modelData.height) : ""))
                          : (dRow.modelData._preview || "")
                    textFormat: Text.PlainText
                    font.family: dopeRoot.host.fontMono
                    font.pixelSize: dopeRoot.host.fs11
                    font.bold: dRow.isSel
                    color: dRow.isSel ? dopeRoot.host.cText : dopeRoot.host.cSubtext
                    elide: Text.ElideRight
                }

                Text {
                    visible: Boolean(dRow.modelData.pinned)
                    text: "◆"
                    textFormat: Text.PlainText
                    font.family: dopeRoot.host.fontMono
                    font.pixelSize: dopeRoot.host.fs11
                    color: dopeRoot.host.cGold
                }

                Text {
                    text: dRow.modelData.timestamp || ""
                    textFormat: Text.PlainText
                    font.family: dopeRoot.host.fontMono
                    font.pixelSize: dopeRoot.host.fs10
                    color: dopeRoot.host.cSubtext
                }
            }

            MouseArea {
                id: dRowM
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onEntered: dopeRoot.host.selectedIndex = dRow.index
                onClicked: {
                    if (dRow.isSel) dopeRoot.host.activateCurrentItem(false);
                    else dopeRoot.host.selectedIndex = dRow.index;
                    if (dopeRoot.searchInput) dopeRoot.searchInput.forceActiveFocus();
                }
            }
        }
    }
}
