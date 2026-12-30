pragma ComponentBehavior: Bound
// =========================================================================
// [UX] FILE MANAGER GRID VIEW — Runeforge Guild Parchment Icon Grid
// Renders 4-column spacious tiles using the 4 transparent Runeforge PNG icons
// (plus real thumbnails in parchment mats for images). Double-click LMB
// activates folders or opens editable files in Runeforge CodeEditor!
// =========================================================================
import QtQuick
import QtQuick.Controls

GridView {
    id: gridView
    required property var host

    anchors.fill: parent
    anchors.margins: 8
    clip: true
    readonly property int cols: Math.max(2, Math.floor(width / 154))
    cellWidth: Math.floor(width / cols)
    cellHeight: 138
    model: host.filteredItems
    currentIndex: host.selectedIndex
    reuseItems: true
    pixelAligned: true
    boundsBehavior: Flickable.StopAtBounds
    interactive: contentHeight > height
    cacheBuffer: 260

    ScrollBar.vertical: ScrollBar {
        id: gvScroll
        policy: ScrollBar.AsNeeded
        contentItem: Rectangle {
            implicitWidth: 8
            radius: 1
            color: gvScroll.pressed ? "#C99955" : "#9E723C"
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
        const saved = host.scrollYFor("grid");
        const maxY = Math.max(0, contentHeight - height);
        contentY = Math.max(0, Math.min(saved, maxY));
    }

    onColsChanged: host.gridCols = cols
    Component.onCompleted: {
        host.gridCols = cols;
        if (host.scrollYFor("grid") > 0) Qt.callLater(restoreSavedScroll);
    }
    onContentYChanged: host.updateActiveTabScroll("grid", contentY)

    Connections {
        target: gridView.host
        function onScrollRestoreSeqChanged() { Qt.callLater(gridView.restoreSavedScroll); }
    }

    delegate: Item {
        id: gridTile
        required property int index
        required property var modelData

        width: gridView.cellWidth
        height: gridView.cellHeight

        readonly property bool isSel: index === gridView.host.selectedIndex
        readonly property bool isMarked: modelData ? gridView.host.isPathMarked(modelData.path) : false
        readonly property bool isCut: modelData ? gridView.host.isPathInCutBuffer(modelData.path) : false
        readonly property bool isDir: Boolean(modelData && modelData.isDir)
        readonly property bool isImg: Boolean(modelData && modelData.category === "image")
        readonly property string thumbUrl: isImg
            ? ("file://" + encodeURI(modelData.path).replace(/#/g, "%23").replace(/\?/g, "%3F"))
            : ""

        // Selected tile: Notched double dark-brown & antique-gold frame (matches screenshot!)
        Rectangle {
            id: tileCard
            anchors.fill: parent
            anchors.margins: 5
            color: gridTile.isSel
                   ? "#D9C398"
                   : (gridTile.isMarked ? "#E5CCA0" : (gridMouse.containsMouse ? "#EADAB8" : "transparent"))
            border.width: gridTile.isSel ? 2 : (gridTile.isMarked || gridMouse.containsMouse ? 1 : 0)
            border.color: gridTile.isSel ? "#4B3019" : (gridTile.isMarked ? "#B88428" : "#9E723C")
            opacity: gridTile.isCut ? 0.45 : (gridTile.modelData && gridTile.modelData.hidden ? 0.68 : 1.0)

            // Inner antique-gold frame when selected
            Rectangle {
                visible: gridTile.isSel
                anchors.fill: parent
                anchors.margins: 3
                color: "transparent"
                border.width: 1
                border.color: "#B88428"
            }

            // Notched decorative corner squares when selected
            Rectangle { visible: gridTile.isSel; x: -2; y: -2; width: 6; height: 6; color: "#EFE0BE"; border.width: 1; border.color: "#4B3019" }
            Rectangle { visible: gridTile.isSel; x: parent.width - 4; y: -2; width: 6; height: 6; color: "#EFE0BE"; border.width: 1; border.color: "#4B3019" }
            Rectangle { visible: gridTile.isSel; x: -2; y: parent.height - 4; width: 6; height: 6; color: "#EFE0BE"; border.width: 1; border.color: "#4B3019" }
            Rectangle { visible: gridTile.isSel; x: parent.width - 4; y: parent.height - 4; width: 6; height: 6; color: "#EFE0BE"; border.width: 1; border.color: "#4B3019" }

            // Mark check badge
            Rectangle {
                visible: gridTile.isMarked
                anchors.top: parent.top
                anchors.right: parent.right
                anchors.topMargin: 5
                anchors.rightMargin: 5
                width: 16
                height: 16
                color: "#C99955"
                border.width: 1
                border.color: "#3B2314"
                z: 4
                Text {
                    anchors.centerIn: parent
                    text: "✓"
                    textFormat: Text.PlainText
                    renderType: Text.QtRendering
                    color: "#26160B"
                    font.family: gridView.host.fontMono
                    font.pixelSize: 10
                    font.bold: true
                }
            }

            Column {
                anchors.centerIn: parent
                width: parent.width - 14
                spacing: 6

                // Icon / Thumbnail Mat
                Item {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 82
                    height: 82

                    // Real image thumbnail framed inside a parchment scroll mat
                    Rectangle {
                        visible: gridTile.isImg
                        anchors.centerIn: parent
                        width: 76
                        height: 76
                        color: "#F8EFE0"
                        border.width: 2
                        border.color: "#7A5530"

                        Image {
                            id: realThumb
                            anchors.fill: parent
                            anchors.margins: 4
                            source: gridTile.thumbUrl
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            cache: true
                            smooth: true
                            mipmap: true
                            sourceSize: Qt.size(112, 112)
                        }

                        // Fallback map scroll icon while loading or on error
                        Image {
                            visible: realThumb.status !== Image.Ready
                            anchors.centerIn: parent
                            width: 60
                            height: 60
                            source: gridView.host.guildIconFor(gridTile.modelData)
                            fillMode: Image.PreserveAspectFit
                            smooth: true
                            mipmap: true
                            sourceSize: Qt.size(96, 96)
                        }
                    }

                    // Transparent Runeforge PNG icon (Folder / Scroll / Map / Bounty)
                    Image {
                        visible: !gridTile.isImg
                        anchors.fill: parent
                        source: gridView.host.guildIconFor(gridTile.modelData)
                        fillMode: Image.PreserveAspectFit
                        asynchronous: true
                        cache: true
                        smooth: true
                        mipmap: true
                        sourceSize: Qt.size(128, 128)
                    }
                }

                // Filename in dark sepia ink
                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: gridTile.modelData
                          ? (gridTile.isDir ? (gridTile.modelData.name + "/") : gridTile.modelData.name)
                          : ""
                    textFormat: Text.PlainText
                    renderType: Text.QtRendering
                    color: "#26160B"
                    font.family: gridView.host.fontUi
                    font.pixelSize: 11
                    font.bold: gridTile.isSel || gridTile.isDir
                    elide: Text.ElideRight
                    maximumLineCount: 2
                    wrapMode: Text.Wrap
                }
            }

            MouseArea {
                id: gridMouse
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: Qt.PointingHandCursor
                onClicked: (mouse) => {
                    gridView.host.selectedIndex = gridTile.index;
                    gridView.host.schedulePreview();
                    if (mouse.button === Qt.RightButton) {
                        const pt = gridMouse.mapToItem(gridView.host.containerItem, mouse.x, mouse.y);
                        gridView.host.openContextMenu(gridTile.modelData, pt.x, pt.y);
                    } else if (mouse.modifiers & Qt.ControlModifier) {
                        gridView.host.closeContextMenu();
                        gridView.host.toggleMarkItem(gridTile.modelData);
                    } else {
                        gridView.host.closeContextMenu();
                    }
                }
                // 2 clicks LMB -> enter folder OR open file directly in Runeforge CodeEditor!
                onDoubleClicked: (mouse) => {
                    if (mouse.button === Qt.LeftButton) {
                        gridView.host.activateItem(gridTile.modelData);
                    }
                }
            }
        }
    }
}
