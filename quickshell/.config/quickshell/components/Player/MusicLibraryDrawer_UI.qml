// =========================================================================
// [UI] DEVX MUSIC PLAYER — LEFT SLIDE-OVER LIBRARY & QUEUE DRAWER
// Visual drawer: search bar, filter chips, playlists, track list/grid, UP NEXT
// =========================================================================
import QtQuick
import QtQuick.Layouts

Rectangle {
    id: libraryDrawer
    required property var mp
    property var keyFocusTarget: null

    readonly property bool searchFocused: searchInput.activeFocus || plInput.activeFocus
    function focusSearch() { searchInput.forceActiveFocus() }
    function clearFocus() { searchInput.focus = false; plInput.focus = false }

    radius: mp.r(22)
    color: Qt.alpha(mp.cBg, mp.isDark ? 0.96 : 0.98)
    border.width: 1.5; border.color: mp.cMangaBorder
    visible: mp.libraryOpen || opacity > 0.01
    opacity: mp.libraryOpen ? 1.0 : 0.0

    transform: Translate {
        x: mp.libraryOpen ? 0 : -40
        Behavior on x { enabled: mp.fxHeavy; NumberAnimation { duration: mp.dur(220); easing.type: mp.easeEmph; easing.overshoot: mp.overshoot * 0.5 } }
    }
    Behavior on opacity { NumberAnimation { duration: mp.dur(170) } }

    ColumnLayout {
        anchors.fill: parent; anchors.margins: 16; spacing: 10

        // Drawer Header + Search + Grid toggle
        RowLayout {
            Layout.fillWidth: true; spacing: 8
            Rectangle {
                Layout.fillWidth: true; height: 36; radius: mp.r(18)
                color: mp.glass(mp.cSurface, 0.9); border.width: 1; border.color: searchInput.activeFocus ? mp.accent : mp.cMangaBorder
                RowLayout {
                    anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 10; spacing: 6
                    Text { text: "/"; color: mp.accent; font.family: mp.fontMono; font.pixelSize: 12; font.bold: true }
                    TextInput {
                        id: searchInput; Layout.fillWidth: true
                        color: mp.cText; selectionColor: mp.accent; font.family: mp.fontUi; font.pixelSize: mp.fs(12)
                        text: mp.searchQuery
                        onTextChanged: { mp.searchQuery = text; mp.rebuildFilteredTracks() }
                        Text { visible: !searchInput.text; text: "Search tracks, artists..."; color: mp.cTextDim; opacity: 0.65; font: searchInput.font }
                    }
                }
            }
            Rectangle {
                width: 36; height: 36; radius: 18
                color: mp.glass(mp.cSurface, 0.85); border.width: 1; border.color: mp.cMangaBorder
                Text { anchors.centerIn: parent; text: mp.gridView ? "\uf03a" : "\uf009"; color: mp.cText; font.family: mp.fontMono; font.pixelSize: 11 }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { mp.gridView = !mp.gridView; mp.scheduleSaveState() } }
            }
        }

        // Filter chips (All, Favorites, Recent, MP4, New Playlist)
        Flow {
            Layout.fillWidth: true; spacing: 6
            Repeater {
                model: [
                    { id: "all", lbl: "All" },
                    { id: "fav", lbl: "♥ Fav" },
                    { id: "recent", lbl: "Recent" },
                    { id: "video", lbl: "MP4" }
                ]
                delegate: Rectangle {
                    required property var modelData
                    readonly property bool sel: mp.activeSection === modelData.id
                    height: 26; width: fT.implicitWidth + 16; radius: 13
                    color: sel ? mp.accent : mp.glass(mp.cSurface, 0.78)
                    border.width: 1; border.color: sel ? mp.accent : mp.cMangaBorder
                    Text { id: fT; anchors.centerIn: parent; text: modelData.lbl; color: sel ? mp.onAccent : mp.cText; font.family: mp.fontMono; font.pixelSize: mp.fs(9); font.bold: sel }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: mp.switchSection(modelData.id, "") }
                }
            }
            Rectangle {
                height: 26; width: 26; radius: 13; color: mp.glass(mp.accent, 0.18); border.width: 1; border.color: mp.accent
                Text { anchors.centerIn: parent; text: "+"; color: mp.accent; font.pixelSize: 13; font.bold: true }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { mp.newPlaylistMode = !mp.newPlaylistMode; if (mp.newPlaylistMode) plInput.forceActiveFocus() } }
            }
        }

        // Optional new playlist input
        Rectangle {
            visible: mp.newPlaylistMode
            Layout.fillWidth: true; height: 28; radius: mp.r(8)
            color: mp.glass(mp.cSurface, 0.9); border.width: 1; border.color: mp.accent
            TextInput {
                id: plInput; anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10; verticalAlignment: TextInput.AlignVCenter
                color: mp.cText; font.family: mp.fontUi; font.pixelSize: mp.fs(11)
                onAccepted: { mp.createPlaylist(text); text = ""; mp.newPlaylistMode = false; if (libraryDrawer.keyFocusTarget) libraryDrawer.keyFocusTarget.forceActiveFocus() }
                Text { visible: !plInput.text; anchors.verticalCenter: parent.verticalCenter; text: "New playlist name + Enter..."; color: mp.cTextDim; font.pixelSize: mp.fs(10) }
            }
        }

        // User playlists row (only visible if user created any)
        Flow {
            visible: Object.keys(mp.playlists).length > 0
            Layout.fillWidth: true; spacing: 6
            Repeater {
                model: Object.keys(mp.playlists)
                delegate: Rectangle {
                    required property string modelData
                    readonly property bool sel: mp.activeSection === "playlist" && mp.activePlaylist === modelData
                    height: 24; width: plRow.implicitWidth + 14; radius: 12
                    color: sel ? mp.glass(mp.accent, 0.24) : mp.glass(mp.cSurface, 0.72)
                    border.width: 1; border.color: sel ? mp.accent : mp.cMangaBorder
                    Row {
                        id: plRow; anchors.centerIn: parent; spacing: 6
                        Text { text: "♪ " + modelData; color: sel ? mp.accent : mp.cText; font.family: mp.fontUi; font.pixelSize: mp.fs(10) }
                        Text { text: "+"; color: mp.cCyan; font.pixelSize: 10; font.bold: true; MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: mp.addSelectedToPlaylist(modelData) } }
                        Text { text: "✕"; color: mp.cDanger; font.pixelSize: 9; MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: mp.deletePlaylist(modelData) } }
                    }
                    MouseArea { anchors.fill: parent; z: -1; cursorShape: Qt.PointingHandCursor; onClicked: mp.switchSection("playlist", modelData) }
                }
            }
        }

        // Track List / Grid
        MusicLibraryViews_UI {
            Layout.fillWidth: true
            Layout.fillHeight: true
            mp: libraryDrawer.mp
        }

        // Compact UP NEXT Queue Dock
        Rectangle {
            visible: mp.upNextQueue.length > 0
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(116, 30 + Math.min(3, mp.upNextQueue.length) * 24)
            radius: mp.r(12)
            color: mp.glass(mp.cSurface, 0.85)
            border.width: 1; border.color: mp.accent
            ColumnLayout {
                anchors.fill: parent; anchors.margins: 8; spacing: 3
                RowLayout {
                    Layout.fillWidth: true
                    Text { text: "UP NEXT (" + mp.upNextQueue.length + ")"; color: mp.accent; font.family: mp.fontMono; font.pixelSize: mp.fs(9); font.bold: true; Layout.fillWidth: true }
                    Text { text: "CLEAR"; color: mp.cDanger; font.family: mp.fontMono; font.pixelSize: mp.fs(9); font.bold: true; MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: mp.upNextQueue = [] } }
                }
                Repeater {
                    model: mp.upNextQueue.slice(0, 3)
                    delegate: RowLayout {
                        required property var modelData
                        required property int index
                        Layout.fillWidth: true; spacing: 6
                        Text { text: (index + 1) + ". " + modelData.title; color: mp.cText; font.family: mp.fontUi; font.pixelSize: mp.fs(10); elide: Text.ElideRight; Layout.fillWidth: true }
                        Text { text: "↑"; color: mp.cTextDim; font.pixelSize: 10; MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: mp.moveQueueItem(index, -1) } }
                        Text { text: "↓"; color: mp.cTextDim; font.pixelSize: 10; MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: mp.moveQueueItem(index, 1) } }
                    }
                }
            }
        }
    }
}
