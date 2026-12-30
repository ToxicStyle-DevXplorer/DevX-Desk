pragma ComponentBehavior: Bound
// =========================================================================
// [UX] FILE MANAGER LIST VIEW — Runeforge Guild Parchment Ledger Rows
// Displays crisp 26x26 Runeforge PNG icons, dark sepia filenames, sizes,
// and double-click LMB launch straight into Runeforge CodeEditor.
// =========================================================================
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls

ListView {
    id: listView
    required property var host

    anchors.fill: parent
    anchors.margins: 8
    clip: true
    spacing: 2
    model: host.filteredItems
    currentIndex: host.selectedIndex
    reuseItems: true
    pixelAligned: true
    boundsBehavior: Flickable.StopAtBounds
    interactive: contentHeight > height
    cacheBuffer: 240

    ScrollBar.vertical: ScrollBar {
        id: lvScroll
        policy: ScrollBar.AsNeeded
        contentItem: Rectangle {
            implicitWidth: 8
            radius: 1
            color: lvScroll.pressed ? "#C99955" : "#9E723C"
            border.width: 1
            border.color: "#4B3019"
        }
        background: Rectangle {
            implicitWidth: 10
            color: "#DEC89A"
            border.width: 1
            border.color: "#B39464"
        }
    }

    function restoreSavedScroll() {
        const saved = host.scrollYFor("list");
        const maxY = Math.max(0, contentHeight - height);
        contentY = Math.max(0, Math.min(saved, maxY));
    }

    Component.onCompleted: {
        if (host.scrollYFor("list") > 0) Qt.callLater(restoreSavedScroll);
    }
    onContentYChanged: host.updateActiveTabScroll("list", contentY)

    Connections {
        target: listView.host
        function onScrollRestoreSeqChanged() { Qt.callLater(listView.restoreSavedScroll); }
    }

    delegate: Rectangle {
        id: rowItem
        required property int index
        required property var modelData

        readonly property bool isSel: index === listView.host.selectedIndex
        readonly property bool isMarked: modelData ? listView.host.isPathMarked(modelData.path) : false
        readonly property bool isCut: modelData ? listView.host.isPathInCutBuffer(modelData.path) : false
        readonly property bool isDir: Boolean(modelData && modelData.isDir)

        width: listView.width
        height: 36
        color: rowItem.isSel
               ? "#D9C398"
               : (rowItem.isMarked ? "#E5CCA0" : (rowMouse.containsMouse ? "#EADAB8" : "transparent"))
        border.width: rowItem.isSel ? 2 : (rowItem.isMarked ? 1 : 0)
        border.color: rowItem.isSel ? "#6E4920" : "#B88428"
        opacity: isCut ? 0.45 : (modelData && modelData.hidden ? 0.68 : 1.0)

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 12
            spacing: 10

            Text {
                visible: rowItem.isMarked
                text: "✓"
                textFormat: Text.PlainText
                renderType: Text.QtRendering
                color: "#6E4920"
                font.family: listView.host.fontMono
                font.pixelSize: 11
                font.bold: true
            }

            Image {
                Layout.preferredWidth: 26
                Layout.preferredHeight: 26
                source: listView.host.guildIconFor(rowItem.modelData)
                fillMode: Image.PreserveAspectFit
                asynchronous: true
                cache: true
                smooth: true
                mipmap: true
                sourceSize: Qt.size(48, 48)
            }

            Text {
                Layout.fillWidth: true
                text: rowItem.modelData
                      ? (rowItem.isDir ? (rowItem.modelData.name + "/") : rowItem.modelData.name)
                      : ""
                textFormat: Text.PlainText
                renderType: Text.QtRendering
                color: "#26160B"
                font.family: listView.host.fontUi
                font.pixelSize: 12
                font.bold: rowItem.isSel || rowItem.isDir
                elide: Text.ElideRight
            }

            Text {
                visible: Boolean(rowItem.modelData && rowItem.modelData.isSymlink)
                text: "\uf0c1"
                textFormat: Text.PlainText
                renderType: Text.QtRendering
                color: "#7D582E"
                font.family: listView.host.fontMono
                font.pixelSize: 10
            }

            Text {
                text: rowItem.modelData ? (rowItem.isDir ? "DIR" : rowItem.modelData.sizeText) : ""
                textFormat: Text.PlainText
                renderType: Text.QtRendering
                color: "#5E4229"
                font.family: listView.host.fontMono
                font.pixelSize: 10
            }
        }

        MouseArea {
            id: rowMouse
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.PointingHandCursor
            onClicked: (mouse) => {
                listView.host.selectedIndex = rowItem.index;
                listView.host.schedulePreview();
                if (mouse.button === Qt.RightButton) {
                    const pt = rowMouse.mapToItem(listView.host.containerItem, mouse.x, mouse.y);
                    listView.host.openContextMenu(rowItem.modelData, pt.x, pt.y);
                } else if (mouse.modifiers & Qt.ControlModifier) {
                    listView.host.closeContextMenu();
                    listView.host.toggleMarkItem(rowItem.modelData);
                } else {
                    listView.host.closeContextMenu();
                }
            }
            // 2 clicks LMB -> enter folder OR open file directly in Runeforge CodeEditor!
            onDoubleClicked: (mouse) => {
                if (mouse.button === Qt.LeftButton) {
                    listView.host.activateItem(rowItem.modelData);
                }
            }
        }
    }
}
