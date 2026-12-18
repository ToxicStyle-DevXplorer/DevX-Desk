import QtQuick
import QtQuick.Layouts
import QtQuick.Controls

// =========================================================================
// DEVX MUSIC PLAYER — TRACK LIST (Clone Afterimage + Inline Progress) & GRID
// =========================================================================
Item {
    id: libRoot
    required property var mp

    // Empty state
    Column {
        anchors.centerIn: parent
        spacing: 8
        visible: (mp.filteredTracks || []).length === 0
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "\uf001"
            font.family: mp.fontMono
            font.pixelSize: 36
            color: mp.cTextDim
            opacity: 0.55
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: mp.searchQuery !== "" ? "No tracks match query" : "No audio files found in configured folders"
            color: mp.cTextDim
            font.family: mp.fontUi
            font.pixelSize: mp.fs(12)
        }
    }

    // =================================================================
    // LIST VIEW (Tactical Columns + Inline Progress + 3-Trail Afterimage)
    // =================================================================
    ListView {
        id: trackList
        anchors.fill: parent
        visible: !mp.gridView && (mp.filteredTracks || []).length > 0
        model: mp.filteredTracks
        currentIndex: mp.selectedIndex
        clip: true
        spacing: 3
        cacheBuffer: 320

        function updateSpeechAnchor() {
            let playIdx = -1
            const arr = mp.filteredTracks || []
            for (let i = 0; i < arr.length; i++) {
                if (arr[i] && arr[i].path === mp.currentTrackPath) { playIdx = i; break }
            }
            const refIdx = playIdx >= 0 ? playIdx : currentIndex
            if (refIdx < 0) return
            const rowH = Math.round(42 * mp.densK) + spacing
            const yRel = refIdx * rowH - contentY + rowH * 0.5
            mp.speechPointerY = Math.max(36, Math.min(height - 36, yRel))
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
            visible: mp.selectedIndex >= 0
            readonly property real targetY: trackList.currentItem ? trackList.currentItem.y : 0
            readonly property real rowH: Math.round(42 * mp.densK)

            // Trail #3 (Crimson)
            Rectangle {
                width: parent.width; height: listHl.rowH; y: listHl.targetY; radius: mp.r(10)
                color: "transparent"; border.width: 1.5; border.color: mp.cCrimson; scale: 0.975
                visible: mp.fxHeavy && opacity > 0.02
                opacity: Math.min(0.42, Math.abs(y - listHl.targetY) / 42.0)
                Behavior on y { enabled: mp.fxHeavy; SpringAnimation { spring: 3.1; damping: 0.54; mass: 0.88 } }
            }
            // Trail #2 (Cyan)
            Rectangle {
                width: parent.width; height: listHl.rowH; y: listHl.targetY; radius: mp.r(10)
                color: "transparent"; border.width: 1.5; border.color: mp.cCyan; scale: 0.988
                visible: mp.fxHeavy && opacity > 0.02
                opacity: Math.min(0.55, Math.abs(y - listHl.targetY) / 34.0)
                Behavior on y { enabled: mp.fxHeavy; SpringAnimation { spring: 4.0; damping: 0.44; mass: 0.72 } }
            }
            // Trail #1 (Accent)
            Rectangle {
                width: parent.width; height: listHl.rowH; y: listHl.targetY; radius: mp.r(10)
                color: mp.glass(mp.accent, 0.10); border.width: 2; border.color: mp.accent
                visible: mp.fxHeavy && opacity > 0.02
                opacity: Math.min(0.72, Math.abs(y - listHl.targetY) / 24.0)
                Behavior on y { enabled: mp.fxHeavy; SpringAnimation { spring: 4.9; damping: 0.36; mass: 0.60 } }
            }
            // Lead selection pill
            Rectangle {
                width: parent.width; height: listHl.rowH; y: listHl.targetY; radius: mp.r(10)
                color: mp.selKind === "fill" ? mp.accent : mp.glass(mp.accent, 0.16)
                border.width: mp.selKind === "outline" ? 1.5 : 0
                border.color: mp.accent
                Behavior on y { enabled: !mp.perfMode && !mp.reduceMotion && mp.durMul > 0; SpringAnimation { spring: 5.8; damping: 0.31; mass: 0.50 } }
            }
        }

        ScrollBar.vertical: ScrollBar {
            width: 4; policy: ScrollBar.AsNeeded
            contentItem: Rectangle { radius: 2; color: mp.glass(mp.accent, 0.45) }
        }

        delegate: Item {
            id: rowItem
            required property var modelData
            required property int index
            width: trackList.width
            height: Math.round(42 * mp.densK)

            readonly property bool isSel: index === mp.selectedIndex
            readonly property bool isNowPlaying: modelData.path === mp.currentTrackPath
            readonly property bool isFav: mp.isFavorite(modelData.path)
            readonly property color fgMain: (isSel && mp.selKind === "fill") ? mp.onAccent : (isNowPlaying ? mp.accent : mp.cText)
            readonly property color fgDim: (isSel && mp.selKind === "fill") ? Qt.alpha(mp.onAccent, 0.82) : mp.cTextDim

            Rectangle {
                anchors.fill: parent
                radius: mp.r(10)
                color: isNowPlaying && !isSel
                       ? mp.glass(mp.accent, 0.10)
                       : ((!isSel && rowMa.containsMouse) ? mp.glass(mp.cText, 0.06) : "transparent")
                border.width: isNowPlaying && !isSel ? 1 : 0
                border.color: Qt.alpha(mp.accent, 0.45)
                clip: true

                // Tactical Audio HUD: 2px neon track progress bar embedded at bottom of playing row!
                Rectangle {
                    visible: rowItem.isNowPlaying
                    anchors.left: parent.left
                    anchors.bottom: parent.bottom
                    height: 2
                    width: parent.width * mp.trackProgress
                    color: (rowItem.isSel && mp.selKind === "fill") ? mp.onAccent : (mp.bassEnergy > 0.65 ? mp.cCrimson : mp.accent)
                }
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                spacing: 8

                // # or live 3-bar mini EQ
                Item {
                    Layout.preferredWidth: 26
                    Layout.preferredHeight: 20

                    Text {
                        visible: !rowItem.isNowPlaying
                        anchors.centerIn: parent
                        text: String(rowItem.index + 1).padStart(2, "0")
                        color: rowItem.fgDim
                        font.family: mp.fontMono
                        font.pixelSize: mp.fs(10)
                    }

                    Row {
                        visible: rowItem.isNowPlaying
                        anchors.centerIn: parent
                        spacing: 2
                        Repeater {
                            model: 3
                            Rectangle {
                                required property int index
                                width: 3
                                height: mp.playing
                                        ? Math.max(4, Math.min(16, 4 + ((mp.cavaBars[index * 4] || 0.25) * 14)))
                                        : 5
                                radius: 1.5
                                anchors.bottom: parent.bottom
                                color: (rowItem.isSel && mp.selKind === "fill") ? mp.onAccent : mp.accent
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
                        text: (rowItem.isFav ? "♥ " : "") + (modelData.title || "Untitled")
                        color: rowItem.fgMain
                        font.family: mp.fontUi
                        font.pixelSize: mp.fs(12)
                        font.weight: (rowItem.isNowPlaying || rowItem.isSel) ? Font.DemiBold : Font.Normal
                        elide: Text.ElideRight
                    }
                    Text {
                        Layout.fillWidth: true
                        text: modelData.artist + (modelData.album ? (" · " + modelData.album) : "")
                        color: rowItem.fgDim
                        font.family: mp.fontUi
                        font.pixelSize: mp.fs(10)
                        elide: Text.ElideRight
                    }
                }

                // Lyrics kind badge (W / L / T)
                Rectangle {
                    visible: modelData.lyricsKind && modelData.lyricsKind !== "—"
                    width: 18; height: 16; radius: 4
                    color: modelData.lyricsKind === "W"
                           ? Qt.alpha(mp.cCrimson, 0.22)
                           : (modelData.lyricsKind === "L" ? Qt.alpha(mp.cCyan, 0.22) : Qt.alpha(mp.cTextDim, 0.16))
                    border.width: 1
                    border.color: modelData.lyricsKind === "W"
                                  ? mp.cCrimson
                                  : (modelData.lyricsKind === "L" ? mp.cCyan : Qt.alpha(mp.cTextDim, 0.35))
                    Text {
                        anchors.centerIn: parent
                        text: modelData.lyricsKind
                        color: modelData.lyricsKind === "W" ? mp.cCrimson : (modelData.lyricsKind === "L" ? mp.cCyan : rowItem.fgDim)
                        font.family: mp.fontMono; font.pixelSize: mp.fs(8); font.bold: true
                    }
                }

                // Codec badge
                Rectangle {
                    height: 16; width: codT.implicitWidth + 8; radius: 4
                    color: mp.glass(mp.cText, 0.08)
                    Text {
                        id: codT; anchors.centerIn: parent
                        text: modelData.codec || "AUD"
                        color: rowItem.fgDim
                        font.family: mp.fontMono; font.pixelSize: mp.fs(8); font.bold: true
                    }
                }

                // BPM
                Text {
                    Layout.preferredWidth: 32
                    horizontalAlignment: Text.AlignRight
                    text: modelData.bpm > 0 ? String(modelData.bpm) : "--"
                    color: rowItem.fgDim
                    font.family: mp.fontMono
                    font.pixelSize: mp.fs(10)
                }

                // Duration
                Text {
                    Layout.preferredWidth: 40
                    horizontalAlignment: Text.AlignRight
                    text: mp.formatTime(modelData.durationMs)
                    color: rowItem.fgDim
                    font.family: mp.fontMono
                    font.pixelSize: mp.fs(10)
                }
            }

            MouseArea {
                id: rowMa
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: Qt.PointingHandCursor
                onClicked: (m) => {
                    mp.selectedIndex = rowItem.index
                    if (m.button === Qt.RightButton) {
                        mp.enqueueTrack(rowItem.modelData)
                    }
                }
                onDoubleClicked: mp.playFilteredIndex(rowItem.index, 1)
            }
        }
    }

    // =================================================================
    // GRID VIEW (Cover Cards + Dynamic Arrow Impulse + Smooth Scroll)
    // =================================================================
    GridView {
        id: trackGrid
        anchors.fill: parent
        visible: mp.gridView && (mp.filteredTracks || []).length > 0
        readonly property int cols: Math.max(1, Math.floor(width / 138))
        cellWidth: Math.floor(width / cols)
        cellHeight: 156
        cacheBuffer: 320
        model: mp.filteredTracks
        currentIndex: mp.selectedIndex
        clip: true

        onColsChanged: mp.gridCols = cols
        Component.onCompleted: mp.gridCols = cols

        NumberAnimation {
            id: gridScrollAnim
            target: trackGrid
            property: "contentY"
            duration: mp.dur(145)
            easing.type: Easing.OutCubic
        }

        onCurrentIndexChanged: {
            if (currentIndex < 0) return
            if (mp.perfMode || mp.reduceMotion || mp.durMul <= 0) {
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
            visible: mp.selectedIndex >= 0
            readonly property real tx: trackGrid.currentItem ? trackGrid.currentItem.x : 0
            readonly property real ty: trackGrid.currentItem ? trackGrid.currentItem.y : 0

            Rectangle {
                width: Math.max(96, trackGrid.cellWidth - 8); height: 148
                x: gHl.tx; y: gHl.ty; radius: mp.r(14)
                color: mp.selKind === "fill" ? mp.accent : mp.glass(mp.accent, 0.18)
                border.width: 2; border.color: mp.accent
                scale: mp.gridPulseScale
                transform: Translate { x: mp.gridKickX; y: mp.gridKickY }
                Behavior on x { enabled: !mp.perfMode && !mp.reduceMotion && mp.durMul > 0; SpringAnimation { spring: 7.4; damping: 0.40; mass: 0.42 } }
                Behavior on y { enabled: !mp.perfMode && !mp.reduceMotion && mp.durMul > 0; SpringAnimation { spring: 7.4; damping: 0.40; mass: 0.42 } }
            }
        }

        delegate: Item {
            id: gItem
            required property var modelData
            required property int index
            width: Math.max(96, trackGrid.cellWidth - 8)
            height: 148
            readonly property bool isSel: index === mp.selectedIndex
            readonly property bool isNow: modelData.path === mp.currentTrackPath
            readonly property color fg: (isSel && mp.selKind === "fill") ? mp.onAccent : (isNow ? mp.accent : mp.cText)

            scale: (!mp.perfMode && !mp.reduceMotion && mp.durMul > 0 && isSel) ? 1.035 : 1.0
            Behavior on scale { enabled: !mp.perfMode && !mp.reduceMotion && mp.durMul > 0; SpringAnimation { spring: 6.5; damping: 0.45; mass: 0.45 } }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 7
                spacing: 5

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 96
                    radius: mp.r(10)
                    color: mp.glass(mp.cBg, 0.72)
                    border.width: gItem.isNow ? 2 : 1
                    border.color: gItem.isNow ? mp.accent : mp.cMangaBorder
                    clip: true

                    Image {
                        anchors.fill: parent
                        source: (modelData.coverPath && modelData.coverPath !== "") ? ("file://" + modelData.coverPath) : ""
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        sourceSize.width: 200
                        sourceSize.height: 200
                        visible: modelData.coverPath && modelData.coverPath !== "" && status === Image.Ready
                    }

                    Text {
                        visible: !modelData.coverPath || modelData.coverPath === ""
                        anchors.centerIn: parent
                        text: "\uf001"
                        font.family: mp.fontMono
                        font.pixelSize: 26
                        color: Qt.alpha(mp.accent, 0.65)
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: modelData.title || "Untitled"
                    color: gItem.fg
                    font.family: mp.fontUi
                    font.pixelSize: mp.fs(11)
                    font.bold: gItem.isNow || gItem.isSel
                    elide: Text.ElideRight
                }
                Text {
                    Layout.fillWidth: true
                    text: modelData.artist || ""
                    color: (gItem.isSel && mp.selKind === "fill") ? Qt.alpha(mp.onAccent, 0.8) : mp.cTextDim
                    font.family: mp.fontUi
                    font.pixelSize: mp.fs(9)
                    elide: Text.ElideRight
                }
            }

            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: Qt.PointingHandCursor
                onClicked: (m) => {
                    mp.selectedIndex = gItem.index
                    if (m.button === Qt.RightButton) mp.enqueueTrack(gItem.modelData)
                }
                onDoubleClicked: mp.playFilteredIndex(gItem.index, 1)
            }
        }
    }
}
