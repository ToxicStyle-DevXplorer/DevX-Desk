pragma ComponentBehavior: Bound
// =========================================================================
// [UI] DEVX MUSIC PLAYER — LEFT SLIDE-OVER LIBRARY & QUEUE DRAWER
// Visual drawer: debounced search bar, static filter chips, lazy playlists/queue
// =========================================================================
import QtQuick
import QtQuick.Layouts

Rectangle {
    id: libraryDrawer
    required property var mp
    property var keyFocusTarget: null

    readonly property var filterChips: [
        { id: "all",    lbl: "All"    },
        { id: "fav",    lbl: "♥ Fav"  },
        { id: "recent", lbl: "Recent" },
        { id: "video",  lbl: "MP4"    }
    ]
    readonly property var playlistNames: Object.keys(mp.playlists || ({}))
    property bool _plInputFocused: false
    property var _plInputRef: null
    readonly property bool searchFocused: searchInput.activeFocus || _plInputFocused

    function focusSearch(): void { searchInput.forceActiveFocus() }
    function clearFocus(): void {
        searchInput.focus = false
        _plInputFocused = false
        if (_plInputRef) _plInputRef.focus = false
    }

    Timer {
        id: searchDebounce
        interval: 50
        repeat: false
        onTriggered: {
            if (libraryDrawer.mp.searchQuery !== searchInput.text) {
                libraryDrawer.mp.searchQuery = searchInput.text
            }
            libraryDrawer.mp.rebuildFilteredTracks()
        }
    }

    Connections {
        target: libraryDrawer.mp
        function onSearchQueryChanged() {
            if (searchInput.text !== libraryDrawer.mp.searchQuery) {
                searchInput.text = libraryDrawer.mp.searchQuery
            }
        }
    }

    Component.onCompleted: {
        searchInput.text = mp.searchQuery
    }

    radius: mp.rad14
    color: mp.cDrawerBg
    border.width: 1; border.color: mp.cMangaBorder
    visible: mp.libraryOpen || opacity > 0.01
    opacity: mp.libraryOpen ? 1.0 : 0.0

    transform: Translate {
        x: libraryDrawer.mp.libraryOpen ? 0 : -40
        Behavior on x { enabled: libraryDrawer.mp.fxHeavy; NumberAnimation { duration: libraryDrawer.mp.dur(220); easing.type: libraryDrawer.mp.easeEmph; easing.overshoot: libraryDrawer.mp.overshoot * 0.5 } }
    }
    Behavior on opacity { enabled: libraryDrawer.mp.allowAnims; NumberAnimation { duration: libraryDrawer.mp.dur(170) } }

    ColumnLayout {
        anchors.fill: parent; anchors.margins: 16; spacing: 10

        // Drawer Header + Search + Grid toggle
        RowLayout {
            Layout.fillWidth: true; spacing: 8
            Rectangle {
                Layout.fillWidth: true; Layout.preferredHeight: 34; radius: libraryDrawer.mp.rad10
                color: libraryDrawer.mp.cSurf90; border.width: 1; border.color: searchInput.activeFocus ? libraryDrawer.mp.accent : libraryDrawer.mp.cMangaBorder
                RowLayout {
                    anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 10; spacing: 6
                    Text { text: "/"; textFormat: Text.PlainText; color: libraryDrawer.mp.accent; font.family: libraryDrawer.mp.fontMono; font.pixelSize: 12; font.bold: true }
                    TextInput {
                        id: searchInput; Layout.fillWidth: true
                        selectByMouse: true
                        clip: true
                        color: libraryDrawer.mp.cText; selectionColor: libraryDrawer.mp.accent
                        font.family: libraryDrawer.mp.fontUi; font.pixelSize: libraryDrawer.mp.fs12
                        onTextEdited: searchDebounce.restart()
                        Text {
                            visible: !searchInput.text
                            text: "Search tracks, artists..."; textFormat: Text.PlainText
                            color: libraryDrawer.mp.cTextDim; opacity: 0.65; font: searchInput.font
                        }
                    }
                }
            }
            Rectangle {
                Layout.preferredWidth: 34; Layout.preferredHeight: 34; radius: libraryDrawer.mp.rad10
                color: libraryDrawer.mp.cSurf85; border.width: 1; border.color: libraryDrawer.mp.cMangaBorder
                Text {
                    anchors.fill: parent; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                    text: libraryDrawer.mp.gridView ? "\uf03a" : "\uf009"; textFormat: Text.PlainText
                    color: libraryDrawer.mp.cText; font.family: libraryDrawer.mp.fontMono; font.pixelSize: 11
                }
                MouseArea { anchors.fill: parent; hoverEnabled: false; cursorShape: Qt.PointingHandCursor; onClicked: { libraryDrawer.mp.gridView = !libraryDrawer.mp.gridView; libraryDrawer.mp.scheduleSaveState() } }
            }
        }

        // Static Filter chips (All, Favorites, Recent, MP4, New Playlist)
        Flow {
            Layout.fillWidth: true; spacing: 6
            Repeater {
                model: libraryDrawer.filterChips
                delegate: Rectangle {
                    id: chipRect
                    required property var modelData
                    readonly property bool sel: libraryDrawer.mp.activeSection === modelData.id
                    height: 26; width: fT.implicitWidth + 16; radius: libraryDrawer.mp.rad8
                    color: sel ? libraryDrawer.mp.accent : libraryDrawer.mp.cSurf78
                    border.width: 1; border.color: sel ? libraryDrawer.mp.accent : libraryDrawer.mp.cMangaBorder
                    Text {
                        id: fT; anchors.centerIn: parent
                        text: chipRect.modelData.lbl; textFormat: Text.PlainText
                        color: chipRect.sel ? libraryDrawer.mp.onAccent : libraryDrawer.mp.cText
                        font.family: libraryDrawer.mp.fontMono; font.pixelSize: libraryDrawer.mp.fs9; font.bold: chipRect.sel
                    }
                    MouseArea { anchors.fill: parent; hoverEnabled: false; cursorShape: Qt.PointingHandCursor; onClicked: libraryDrawer.mp.switchSection(chipRect.modelData.id, "") }
                }
            }
            Rectangle {
                height: 26; width: 26; radius: libraryDrawer.mp.rad8; color: libraryDrawer.mp.cAccent18; border.width: 1; border.color: libraryDrawer.mp.accent
                Text {
                    anchors.fill: parent; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                    text: "+"; textFormat: Text.PlainText; color: libraryDrawer.mp.accent; font.pixelSize: 13; font.bold: true
                }
                MouseArea {
                    anchors.fill: parent; hoverEnabled: false; cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        libraryDrawer.mp.newPlaylistMode = !libraryDrawer.mp.newPlaylistMode
                    }
                }
            }
        }

        // Lazy new playlist input (0 nodes while closed)
        Loader {
            id: newPlLoader
            Layout.fillWidth: true
            Layout.preferredHeight: active ? 28 : 0
            visible: active
            active: libraryDrawer.mp.newPlaylistMode
            sourceComponent: Component {
                Rectangle {
                    id: plBox
                    radius: libraryDrawer.mp.rad8
                    color: libraryDrawer.mp.cSurf90; border.width: 1; border.color: libraryDrawer.mp.accent
                    Component.onCompleted: {
                        libraryDrawer._plInputRef = plInput
                        Qt.callLater(() => plInput.forceActiveFocus())
                    }
                    Component.onDestruction: {
                        libraryDrawer._plInputRef = null
                        libraryDrawer._plInputFocused = false
                    }

                    TextInput {
                        id: plInput
                        anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10
                        verticalAlignment: TextInput.AlignVCenter
                        selectByMouse: true
                        clip: true
                        color: libraryDrawer.mp.cText; selectionColor: libraryDrawer.mp.accent
                        font.family: libraryDrawer.mp.fontUi; font.pixelSize: libraryDrawer.mp.fs11
                        onActiveFocusChanged: libraryDrawer._plInputFocused = activeFocus
                        onAccepted: {
                            libraryDrawer.mp.createPlaylist(text)
                            text = ""
                            libraryDrawer.mp.newPlaylistMode = false
                            if (libraryDrawer.keyFocusTarget) libraryDrawer.keyFocusTarget.forceActiveFocus()
                        }
                        Text {
                            visible: !plInput.text; anchors.verticalCenter: parent.verticalCenter
                            text: "New playlist name + Enter..."; textFormat: Text.PlainText
                            color: libraryDrawer.mp.cTextDim; font.pixelSize: libraryDrawer.mp.fs10
                        }
                    }
                }
            }
        }

        // User playlists row (cached playlistNames)
        Flow {
            visible: libraryDrawer.playlistNames.length > 0
            Layout.fillWidth: true; spacing: 6
            Repeater {
                model: libraryDrawer.playlistNames
                delegate: Rectangle {
                    id: plPill
                    required property string modelData
                    readonly property bool sel: libraryDrawer.mp.activeSection === "playlist" && libraryDrawer.mp.activePlaylist === modelData
                    height: 24; width: plRow.implicitWidth + 14; radius: 12
                    color: sel ? libraryDrawer.mp.cAccent24 : libraryDrawer.mp.cSurf72
                    border.width: 1; border.color: sel ? libraryDrawer.mp.accent : libraryDrawer.mp.cMangaBorder
                    Row {
                        id: plRow; anchors.centerIn: parent; spacing: 6
                        Text { text: "♪ " + plPill.modelData; textFormat: Text.PlainText; color: plPill.sel ? libraryDrawer.mp.accent : libraryDrawer.mp.cText; font.family: libraryDrawer.mp.fontUi; font.pixelSize: libraryDrawer.mp.fs10 }
                        Text { text: "+"; textFormat: Text.PlainText; color: libraryDrawer.mp.cCyan; font.pixelSize: 10; font.bold: true; MouseArea { anchors.fill: parent; hoverEnabled: false; cursorShape: Qt.PointingHandCursor; onClicked: libraryDrawer.mp.addSelectedToPlaylist(plPill.modelData) } }
                        Text { text: "✕"; textFormat: Text.PlainText; color: libraryDrawer.mp.cDanger; font.pixelSize: 9; MouseArea { anchors.fill: parent; hoverEnabled: false; cursorShape: Qt.PointingHandCursor; onClicked: libraryDrawer.mp.deletePlaylist(plPill.modelData) } }
                    }
                    MouseArea { anchors.fill: parent; z: -1; hoverEnabled: false; cursorShape: Qt.PointingHandCursor; onClicked: libraryDrawer.mp.switchSection("playlist", plPill.modelData) }
                }
            }
        }

        // Track List / Grid
        MusicLibraryViews_UI {
            Layout.fillWidth: true
            Layout.fillHeight: true
            mp: libraryDrawer.mp
        }

        // Lazy Compact UP NEXT Queue Dock (0 nodes when queue is empty)
        Loader {
            Layout.fillWidth: true
            Layout.preferredHeight: active ? Math.min(116, 30 + Math.min(3, libraryDrawer.mp.upNextQueue.length) * 24) : 0
            visible: active
            active: libraryDrawer.mp.upNextQueue.length > 0
            sourceComponent: Component {
                Rectangle {
                    radius: libraryDrawer.mp.rad12
                    color: libraryDrawer.mp.cSurf85
                    border.width: 1; border.color: libraryDrawer.mp.accent
                    ColumnLayout {
                        anchors.fill: parent; anchors.margins: 8; spacing: 3
                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                text: "UP NEXT (" + libraryDrawer.mp.upNextQueue.length + ")"; textFormat: Text.PlainText
                                color: libraryDrawer.mp.accent; font.family: libraryDrawer.mp.fontMono; font.pixelSize: libraryDrawer.mp.fs9; font.bold: true; Layout.fillWidth: true
                            }
                            Text {
                                text: "CLEAR"; textFormat: Text.PlainText
                                color: libraryDrawer.mp.cDanger; font.family: libraryDrawer.mp.fontMono; font.pixelSize: libraryDrawer.mp.fs9; font.bold: true
                                MouseArea { anchors.fill: parent; hoverEnabled: false; cursorShape: Qt.PointingHandCursor; onClicked: libraryDrawer.mp.upNextQueue = [] }
                            }
                        }
                        Repeater {
                            model: libraryDrawer.mp.upNextQueue.slice(0, 3)
                            delegate: RowLayout {
                                id: qRow
                                required property var modelData
                                required property int index
                                Layout.fillWidth: true; spacing: 6
                                Text {
                                    text: (qRow.index + 1) + ". " + qRow.modelData.title; textFormat: Text.PlainText
                                    color: libraryDrawer.mp.cText; font.family: libraryDrawer.mp.fontUi; font.pixelSize: libraryDrawer.mp.fs10; elide: Text.ElideRight; Layout.fillWidth: true
                                }
                                Text { text: "↑"; textFormat: Text.PlainText; color: libraryDrawer.mp.cTextDim; font.pixelSize: 10; MouseArea { anchors.fill: parent; hoverEnabled: false; cursorShape: Qt.PointingHandCursor; onClicked: libraryDrawer.mp.moveQueueItem(qRow.index, -1) } }
                                Text { text: "↓"; textFormat: Text.PlainText; color: libraryDrawer.mp.cTextDim; font.pixelSize: 10; MouseArea { anchors.fill: parent; hoverEnabled: false; cursorShape: Qt.PointingHandCursor; onClicked: libraryDrawer.mp.moveQueueItem(qRow.index, 1) } }
                            }
                        }
                    }
                }
            }
        }
    }
}
