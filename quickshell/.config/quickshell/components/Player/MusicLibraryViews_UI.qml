pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls

// =========================================================================
// DEVX MUSIC PLAYER — POOLED TRACK LIST & GRID VIEW (Single Active Loader)
// =========================================================================
Item {
    id: libRoot
    required property var mp

    readonly property bool hasTracks: (mp.filteredTracks || []).length > 0

    // Empty state
    Column {
        anchors.centerIn: parent
        spacing: 8
        visible: !libRoot.hasTracks
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "\uf001"; textFormat: Text.PlainText
            font.family: libRoot.mp.fontMono
            font.pixelSize: 36
            color: libRoot.mp.cTextDim
            opacity: 0.55
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: libRoot.mp.searchQuery !== "" ? "No tracks match query" : "No audio files found in configured folders"
            textFormat: Text.PlainText
            color: libRoot.mp.cTextDim
            font.family: libRoot.mp.fontUi
            font.pixelSize: libRoot.mp.fs12
        }
    }

    // Single Loader: only ListView OR GridView exists in memory at any time!
    Loader {
        anchors.fill: parent
        active: libRoot.hasTracks
        sourceComponent: libRoot.mp.gridView ? gridComp : listComp
    }

    // =================================================================
    // LIST VIEW (Pooled Delegates + O(1) Anchor + Lazy 3-Trail & Mini-EQ)
    // =================================================================
    Component {
        id: listComp
        ListView {
            id: trackList
            anchors.fill: parent
            model: libRoot.mp.filteredTracks
            currentIndex: libRoot.mp.selectedIndex
            reuseItems: true
            pixelAligned: true
            boundsBehavior: Flickable.StopAtBounds
            interactive: contentHeight > height
            clip: true
            spacing: 3
            cacheBuffer: 320

            function updateSpeechAnchor(): void {
                const playIdx = libRoot.mp.filteredIndexForPath(libRoot.mp.currentTrackPath)
                const refIdx = playIdx >= 0 ? playIdx : currentIndex
                if (refIdx < 0) return
                const rowH = Math.round(42 * libRoot.mp.densK) + spacing
                const yRel = refIdx * rowH - contentY + rowH * 0.5
                libRoot.mp.speechPointerY = Math.max(36, Math.min(height - 36, yRel))
            }

            onCurrentIndexChanged: {
                if (currentIndex >= 0) positionViewAtIndex(currentIndex, ListView.Contain)
                updateSpeechAnchor()
            }
            onContentYChanged: updateSpeechAnchor()

            Connections {
                target: libRoot.mp
                function onCurrentTrackPathChanged() { trackList.updateSpeechAnchor() }
            }

            highlightFollowsCurrentItem: false
            highlight: Item {
                id: listHl
                x: 0; y: 0
                width: trackList.width
                height: trackList.height
                visible: libRoot.mp.selectedIndex >= 0
                readonly property real targetY: trackList.currentItem ? trackList.currentItem.y : 0
                readonly property real rowH: Math.round(42 * libRoot.mp.densK)

                // Lazy 3-trail clone afterimages (0 nodes in perfMode / reduceMotion!)
                Loader {
                    anchors.fill: parent
                    active: libRoot.mp.fxHeavy
                    sourceComponent: Component {
                        Item {
                            Rectangle {
                                width: parent.width; height: listHl.rowH; y: listHl.targetY; radius: libRoot.mp.rad10
                                color: "transparent"; border.width: 1.5; border.color: libRoot.mp.cCrimson; scale: 0.975
                                visible: opacity > 0.02
                                opacity: Math.min(0.42, Math.abs(y - listHl.targetY) / 42.0)
                                Behavior on y { enabled: libRoot.mp.fxHeavy; SpringAnimation { spring: 3.1; damping: 0.54; mass: 0.88 } }
                            }
                            Rectangle {
                                width: parent.width; height: listHl.rowH; y: listHl.targetY; radius: libRoot.mp.rad10
                                color: "transparent"; border.width: 1.5; border.color: libRoot.mp.cCyan; scale: 0.988
                                visible: opacity > 0.02
                                opacity: Math.min(0.55, Math.abs(y - listHl.targetY) / 34.0)
                                Behavior on y { enabled: libRoot.mp.fxHeavy; SpringAnimation { spring: 4.0; damping: 0.44; mass: 0.72 } }
                            }
                            Rectangle {
                                width: parent.width; height: listHl.rowH; y: listHl.targetY; radius: libRoot.mp.rad10
                                color: libRoot.mp.cAccent10; border.width: 2; border.color: libRoot.mp.accent
                                visible: opacity > 0.02
                                opacity: Math.min(0.72, Math.abs(y - listHl.targetY) / 24.0)
                                Behavior on y { enabled: libRoot.mp.fxHeavy; SpringAnimation { spring: 4.9; damping: 0.36; mass: 0.60 } }
                            }
                        }
                    }
                }

                // Lead selection pill
                Rectangle {
                    width: parent.width; height: listHl.rowH; y: listHl.targetY; radius: libRoot.mp.rad10
                    color: libRoot.mp.selKind === "fill" ? libRoot.mp.accent : libRoot.mp.cAccent16
                    border.width: libRoot.mp.selKind === "outline" ? 1.5 : 0
                    border.color: libRoot.mp.accent
                    Behavior on y { enabled: libRoot.mp.fxHeavy; SpringAnimation { spring: 5.8; damping: 0.31; mass: 0.50 } }
                }
            }

            ScrollBar.vertical: ScrollBar {
                width: 4; policy: ScrollBar.AsNeeded
                contentItem: Rectangle { radius: 2; color: libRoot.mp.cAccent45 }
            }

            delegate: Item {
                id: rowItem
                required property var modelData
                required property int index
                width: ListView.view ? ListView.view.width : 0
                height: Math.round(42 * libRoot.mp.densK)

                readonly property bool isSel: index === libRoot.mp.selectedIndex
                readonly property bool isNowPlaying: modelData.path === libRoot.mp.currentTrackPath
                readonly property bool isFav: libRoot.mp.isFavorite(modelData.path)
                readonly property color fgMain: (isSel && libRoot.mp.selKind === "fill") ? libRoot.mp.onAccent : (isNowPlaying ? libRoot.mp.accent : libRoot.mp.cText)
                readonly property color fgDim: (isSel && libRoot.mp.selKind === "fill") ? libRoot.mp.cOnAccent82 : libRoot.mp.cTextDim

                Rectangle {
                    anchors.fill: parent
                    radius: libRoot.mp.rad10
                    color: rowItem.isNowPlaying && !rowItem.isSel
                           ? libRoot.mp.cAccent10
                           : ((!rowItem.isSel && rowMa.containsMouse) ? libRoot.mp.cText06 : "transparent")
                    border.width: rowItem.isNowPlaying && !rowItem.isSel ? 1 : 0
                    border.color: libRoot.mp.cAccent45

                    // 2px neon track progress bar embedded at bottom of playing row (no clip: true on delegate!)
                    Rectangle {
                        visible: rowItem.isNowPlaying
                        anchors.left: parent.left
                        anchors.leftMargin: 4
                        anchors.bottom: parent.bottom
                        height: 2
                        radius: 1
                        width: Math.max(0, (parent.width - 8) * libRoot.mp.trackProgress)
                        color: (rowItem.isSel && libRoot.mp.selKind === "fill") ? libRoot.mp.onAccent : (libRoot.mp.bassEnergy > 0.65 ? libRoot.mp.cCrimson : libRoot.mp.accent)
                    }
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    spacing: 8

                    // # or lazy 3-bar mini EQ (only instantiated on the single playing row!)
                    Item {
                        Layout.preferredWidth: 26
                        Layout.preferredHeight: 20

                        Text {
                            visible: !rowItem.isNowPlaying
                            anchors.fill: parent
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            text: String(rowItem.index + 1).padStart(2, "0")
                            textFormat: Text.PlainText
                            color: rowItem.fgDim
                            font.family: libRoot.mp.fontMono
                            font.pixelSize: libRoot.mp.fs10
                        }

                        Loader {
                            anchors.centerIn: parent
                            active: rowItem.isNowPlaying
                            sourceComponent: Component {
                                Row {
                                    id: miniEq
                                    spacing: 2
                                    property real b0: 5
                                    property real b1: 5
                                    property real b2: 5

                                    Connections {
                                        target: libRoot.mp
                                        function onCavaFrame() {
                                            if (!libRoot.mp.playing) {
                                                miniEq.b0 = 5; miniEq.b1 = 5; miniEq.b2 = 5
                                                return
                                            }
                                            const cb = libRoot.mp.cavaBars
                                            miniEq.b0 = Math.max(4, Math.min(16, 4 + ((cb[0] || 0.25) * 14)))
                                            miniEq.b1 = Math.max(4, Math.min(16, 4 + ((cb[4] || 0.25) * 14)))
                                            miniEq.b2 = Math.max(4, Math.min(16, 4 + ((cb[8] || 0.25) * 14)))
                                        }
                                    }

                                    readonly property color eqCol: (rowItem.isSel && libRoot.mp.selKind === "fill") ? libRoot.mp.onAccent : libRoot.mp.accent
                                    Rectangle { width: 3; height: miniEq.b0; radius: 1.5; anchors.bottom: parent.bottom; color: miniEq.eqCol }
                                    Rectangle { width: 3; height: miniEq.b1; radius: 1.5; anchors.bottom: parent.bottom; color: miniEq.eqCol }
                                    Rectangle { width: 3; height: miniEq.b2; radius: 1.5; anchors.bottom: parent.bottom; color: miniEq.eqCol }
                                }
                            }
                        }
                    }

                    // Title & Artist
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1
                        Text {
                            Layout.fillWidth: true
                            text: (rowItem.isFav ? "♥ " : "") + (rowItem.modelData.title || "Untitled")
                            textFormat: Text.PlainText
                            color: rowItem.fgMain
                            font.family: libRoot.mp.fontUi
                            font.pixelSize: libRoot.mp.fs12
                            font.weight: (rowItem.isNowPlaying || rowItem.isSel) ? Font.DemiBold : Font.Normal
                            elide: Text.ElideRight
                        }
                        Text {
                            Layout.fillWidth: true
                            text: (rowItem.modelData.artist || "") + (rowItem.modelData.album ? (" · " + rowItem.modelData.album) : "")
                            textFormat: Text.PlainText
                            color: rowItem.fgDim
                            font.family: libRoot.mp.fontUi
                            font.pixelSize: libRoot.mp.fs10
                            elide: Text.ElideRight
                        }
                    }

                    // Lyrics kind badge (W / L / T)
                    Rectangle {
                        visible: Boolean(rowItem.modelData.lyricsKind && rowItem.modelData.lyricsKind !== "—")
                        Layout.preferredWidth: 18; Layout.preferredHeight: 16; radius: 4
                        color: rowItem.modelData.lyricsKind === "W"
                               ? libRoot.mp.cCrimson22
                               : (rowItem.modelData.lyricsKind === "L" ? libRoot.mp.cCyan22 : libRoot.mp.cDim16)
                        border.width: 1
                        border.color: rowItem.modelData.lyricsKind === "W"
                                      ? libRoot.mp.cCrimson
                                      : (rowItem.modelData.lyricsKind === "L" ? libRoot.mp.cCyan : libRoot.mp.cDim35)
                        Text {
                            anchors.fill: parent; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                            text: rowItem.modelData.lyricsKind || ""; textFormat: Text.PlainText
                            color: rowItem.modelData.lyricsKind === "W" ? libRoot.mp.cCrimson : (rowItem.modelData.lyricsKind === "L" ? libRoot.mp.cCyan : rowItem.fgDim)
                            font.family: libRoot.mp.fontMono; font.pixelSize: libRoot.mp.fs8; font.bold: true
                        }
                    }

                    // Codec badge
                    Rectangle {
                        Layout.preferredHeight: 16; Layout.preferredWidth: codT.implicitWidth + 8; radius: 4
                        color: libRoot.mp.cText08
                        Text {
                            id: codT; anchors.centerIn: parent
                            text: rowItem.modelData.codec || "AUD"; textFormat: Text.PlainText
                            color: rowItem.fgDim
                            font.family: libRoot.mp.fontMono; font.pixelSize: libRoot.mp.fs8; font.bold: true
                        }
                    }

                    // BPM
                    Text {
                        Layout.preferredWidth: 32
                        horizontalAlignment: Text.AlignRight
                        text: rowItem.modelData.bpm > 0 ? String(rowItem.modelData.bpm) : "--"
                        textFormat: Text.PlainText
                        color: rowItem.fgDim
                        font.family: libRoot.mp.fontMono
                        font.pixelSize: libRoot.mp.fs10
                    }

                    // Duration
                    Text {
                        Layout.preferredWidth: 40
                        horizontalAlignment: Text.AlignRight
                        text: libRoot.mp.formatTime(rowItem.modelData.durationMs)
                        textFormat: Text.PlainText
                        color: rowItem.fgDim
                        font.family: libRoot.mp.fontMono
                        font.pixelSize: libRoot.mp.fs10
                    }
                }

                MouseArea {
                    id: rowMa
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: Qt.PointingHandCursor
                    onClicked: (m) => {
                        libRoot.mp.selectedIndex = rowItem.index
                        if (m.button === Qt.RightButton) {
                            libRoot.mp.enqueueTrack(rowItem.modelData)
                        }
                    }
                    onDoubleClicked: libRoot.mp.playFilteredIndex(rowItem.index, 1)
                }
            }
        }
    }

    // =================================================================
    // GRID VIEW (Pooled Cover Cards + Cached Images + Arrow Impulse)
    // =================================================================
    Component {
        id: gridComp
        GridView {
            id: trackGrid
            anchors.fill: parent
            readonly property int cols: Math.max(1, Math.floor(width / 138))
            cellWidth: Math.floor(width / cols)
            cellHeight: 156
            cacheBuffer: 320
            reuseItems: true
            pixelAligned: true
            boundsBehavior: Flickable.StopAtBounds
            interactive: contentHeight > height
            model: libRoot.mp.filteredTracks
            currentIndex: libRoot.mp.selectedIndex
            clip: true

            onColsChanged: libRoot.mp.gridCols = cols
            Component.onCompleted: libRoot.mp.gridCols = cols

            NumberAnimation {
                id: gridScrollAnim
                target: trackGrid
                property: "contentY"
                duration: libRoot.mp.dur(145)
                easing.type: Easing.OutCubic
            }

            onCurrentIndexChanged: {
                if (currentIndex < 0) return
                if (!libRoot.mp.fxHeavy) {
                    positionViewAtIndex(currentIndex, GridView.Contain)
                    return
                }
                const row = Math.floor(currentIndex / Math.max(1, cols))
                const topY = row * cellHeight
                const botY = topY + cellHeight
                const maxY = Math.max(0, contentHeight - height)
                let dest = -1
                if (topY < contentY) dest = Math.max(0, topY - 6)
                else if (botY > contentY + height) dest = Math.min(maxY, botY - height + 6)
                if (dest >= 0 && Math.abs(dest - contentY) > 1) {
                    gridScrollAnim.stop(); gridScrollAnim.to = dest; gridScrollAnim.start()
                }
            }

            highlightFollowsCurrentItem: false
            highlight: Item {
                id: gHl
                x: 0; y: 0; width: trackGrid.width; height: trackGrid.height
                visible: libRoot.mp.selectedIndex >= 0
                readonly property real tx: trackGrid.currentItem ? trackGrid.currentItem.x : 0
                readonly property real ty: trackGrid.currentItem ? trackGrid.currentItem.y : 0

                Rectangle {
                    width: Math.max(96, trackGrid.cellWidth - 8); height: 148
                    x: gHl.tx; y: gHl.ty; radius: libRoot.mp.rad14
                    color: libRoot.mp.selKind === "fill" ? libRoot.mp.accent : libRoot.mp.cAccent18
                    border.width: 2; border.color: libRoot.mp.accent
                    scale: libRoot.mp.gridPulseScale
                    transform: Translate { x: libRoot.mp.gridKickX; y: libRoot.mp.gridKickY }
                    Behavior on x { enabled: libRoot.mp.fxHeavy; SpringAnimation { spring: 7.4; damping: 0.40; mass: 0.42 } }
                    Behavior on y { enabled: libRoot.mp.fxHeavy; SpringAnimation { spring: 7.4; damping: 0.40; mass: 0.42 } }
                }
            }

            delegate: Item {
                id: gItem
                required property var modelData
                required property int index
                width: Math.max(96, (GridView.view ? GridView.view.cellWidth : 138) - 8)
                height: 148
                readonly property bool isSel: index === libRoot.mp.selectedIndex
                readonly property bool isNow: modelData.path === libRoot.mp.currentTrackPath
                readonly property bool hasCover: Boolean(modelData.coverPath && modelData.coverPath !== "")
                readonly property color fg: (isSel && libRoot.mp.selKind === "fill") ? libRoot.mp.onAccent : (isNow ? libRoot.mp.accent : libRoot.mp.cText)

                scale: (libRoot.mp.fxHeavy && isSel) ? 1.035 : 1.0
                Behavior on scale { enabled: libRoot.mp.fxHeavy; SpringAnimation { spring: 6.5; damping: 0.45; mass: 0.45 } }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 7
                    spacing: 5

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 96
                        radius: libRoot.mp.rad10
                        color: libRoot.mp.cBg72
                        border.width: gItem.isNow ? 2 : 1
                        border.color: gItem.isNow ? libRoot.mp.accent : libRoot.mp.cMangaBorder

                        Image {
                            anchors.fill: parent
                            anchors.margins: 1
                            source: gItem.hasCover ? ("file://" + gItem.modelData.coverPath) : ""
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            cache: true
                            sourceSize: Qt.size(180, 180)
                            visible: gItem.hasCover && status === Image.Ready
                        }

                        Text {
                            visible: !gItem.hasCover
                            anchors.centerIn: parent
                            text: "\uf001"; textFormat: Text.PlainText
                            font.family: libRoot.mp.fontMono
                            font.pixelSize: 26
                            color: libRoot.mp.cAccent65
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        text: gItem.modelData.title || "Untitled"
                        textFormat: Text.PlainText
                        color: gItem.fg
                        font.family: libRoot.mp.fontUi
                        font.pixelSize: libRoot.mp.fs11
                        font.bold: gItem.isNow || gItem.isSel
                        elide: Text.ElideRight
                    }
                    Text {
                        Layout.fillWidth: true
                        text: gItem.modelData.artist || ""
                        textFormat: Text.PlainText
                        color: (gItem.isSel && libRoot.mp.selKind === "fill") ? libRoot.mp.cOnAccent82 : libRoot.mp.cTextDim
                        font.family: libRoot.mp.fontUi
                        font.pixelSize: libRoot.mp.fs9
                        elide: Text.ElideRight
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: false
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: Qt.PointingHandCursor
                    onClicked: (m) => {
                        libRoot.mp.selectedIndex = gItem.index
                        if (m.button === Qt.RightButton) libRoot.mp.enqueueTrack(gItem.modelData)
                    }
                    onDoubleClicked: libRoot.mp.playFilteredIndex(gItem.index, 1)
                }
            }
        }
    }
}
