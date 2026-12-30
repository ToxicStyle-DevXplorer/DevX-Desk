pragma ComponentBehavior: Bound
// =========================================================================
// [UI] FILE MANAGER TOP BAR — Runeforge Guild Two-Row Wooden Toolbar
// Row 1: ← → ↑ nav, Places toggle, tabs, curled parchment scroll path, search
// Row 2: New Folder, New Document, Loot/Paste, Incinerate, Sort, View, Tools
// Preserves `readonly property alias searchInput: searchInput` contract.
// =========================================================================
import QtQuick
import QtQuick.Layouts

ColumnLayout {
    id: topBarRoot
    required property var host
    required property var keyFocusTarget
    readonly property alias searchInput: searchInput

    Layout.fillWidth: true
    Layout.preferredHeight: 88
    Layout.leftMargin: 36
    Layout.rightMargin: 36
    spacing: 8

    // Debounce timer for large directories
    Timer {
        id: searchDebounceTimer
        interval: 55
        repeat: false
        onTriggered: topBarRoot.host.applyFilter()
    }

    // --- ROW 1: Nav Arrows, Places/Tabs, Unrolled Breadcrumb Scroll, Search ---
    RowLayout {
        Layout.fillWidth: true
        Layout.preferredHeight: 36
        spacing: 7

        // Navigation arrows (← → ↑)
        GuildNavSquareBtn {
            glyph: "←"
            enabledState: topBarRoot.host.canGoBack
            onTriggered: topBarRoot.host.goBack()
        }
        GuildNavSquareBtn {
            glyph: "→"
            enabledState: topBarRoot.host.canGoForward
            onTriggered: topBarRoot.host.goForward()
        }
        GuildNavSquareBtn {
            glyph: "↑"
            enabledState: topBarRoot.host.parentPath !== ""
            onTriggered: topBarRoot.host.loadDirectory(topBarRoot.host.parentPath, true, -1, "push")
        }

        // Toggle Places/Cloud Sidebar drawer
        GuildParchmentBtn {
            label: "Places"
            iconGlyph: "\uf015"
            active: topBarRoot.host.showSidebar
            onTriggered: topBarRoot.host.showSidebar = !topBarRoot.host.showSidebar
        }

        // Unrolled Parchment Scroll Breadcrumb Bar
        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: 34

            // Left curled scroll roll cap
            Rectangle {
                x: -4; y: 2; width: 10; height: 30; radius: 2
                color: "#DFC89A"; border.width: 2; border.color: "#5E3B22"
                Rectangle { x: 2; y: 2; width: 2; height: 22; color: "#F6ECD5" }
            }
            // Right curled scroll roll cap
            Rectangle {
                x: parent.width - 6; y: 2; width: 10; height: 30; radius: 2
                color: "#DFC89A"; border.width: 2; border.color: "#5E3B22"
                Rectangle { x: 2; y: 2; width: 2; height: 22; color: "#F6ECD5" }
            }

            Rectangle {
                anchors.fill: parent
                color: "#EFE0BE"
                border.width: 2
                border.color: "#6E4920"

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 1
                    color: "transparent"
                    border.width: 1
                    border.color: "#F8F0DC"
                    opacity: 0.55
                }

                Flickable {
                    id: crumbsFlick
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    contentWidth: crumbsRow.implicitWidth
                    contentHeight: height
                    clip: true
                    flickableDirection: Flickable.HorizontalFlick
                    boundsBehavior: Flickable.StopAtBounds
                    pixelAligned: true
                    interactive: contentWidth > width
                    onContentWidthChanged: {
                        if (contentWidth > width) contentX = contentWidth - width;
                    }

                    Row {
                        id: crumbsRow
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 4

                        Repeater {
                            model: topBarRoot.host.pathSegs
                            delegate: Row {
                                id: crumbItem
                                required property int index
                                required property var modelData
                                spacing: 4
                                readonly property bool isLast: index === topBarRoot.host.pathSegs.length - 1

                                Text {
                                    visible: crumbItem.index > 0
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: ">"
                                    textFormat: Text.PlainText
                                    renderType: Text.QtRendering
                                    color: "#8C6130"
                                    font.family: topBarRoot.host.fontMono
                                    font.pixelSize: 11
                                    font.bold: true
                                }
                                Rectangle {
                                    height: 24
                                    width: Math.round(crumbLbl.implicitWidth + 10)
                                    radius: 2
                                    color: crumbM.containsMouse ? "#DEC89A" : "transparent"

                                    Text {
                                        id: crumbLbl
                                        anchors.centerIn: parent
                                        text: crumbItem.modelData.label
                                        textFormat: Text.PlainText
                                        renderType: Text.QtRendering
                                        color: crumbItem.isLast ? "#26160B" : "#4E341C"
                                        font.family: topBarRoot.host.fontUi
                                        font.pixelSize: 12
                                        font.bold: crumbItem.isLast
                                    }
                                    MouseArea {
                                        id: crumbM
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (!crumbItem.isLast) {
                                                topBarRoot.host.searchQuery = "";
                                                topBarRoot.host.loadDirectory(crumbItem.modelData.path, true, -1, "push");
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // Framed Parchment Search Box
        Rectangle {
            Layout.preferredWidth: 224
            Layout.preferredHeight: 34
            color: "#F3E7CC"
            border.width: 2
            border.color: searchInput.activeFocus ? "#E3B866" : "#7D582E"

            Rectangle {
                anchors.fill: parent
                anchors.margins: 1
                color: "transparent"
                border.width: 1
                border.color: "#C99955"
                opacity: 0.65
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 8
                spacing: 6

                Connections {
                    target: topBarRoot.host
                    function onSearchQueryChanged() {
                        if (searchInput.text !== topBarRoot.host.searchQuery) {
                            searchInput.text = topBarRoot.host.searchQuery;
                        }
                    }
                }

                TextInput {
                    id: searchInput
                    Layout.fillWidth: true
                    color: "#26160B"
                    font.family: topBarRoot.host.fontUi
                    font.pixelSize: 12
                    selectionColor: "#C99955"
                    selectedTextColor: "#26160B"
                    selectByMouse: true
                    clip: true
                    renderType: Text.QtRendering

                    onTextChanged: {
                        if (topBarRoot.host._restoringTab) return;
                        if (topBarRoot.host.searchQuery !== text) {
                            topBarRoot.host.searchQuery = text;
                            if (topBarRoot.host.allItems.length > 80) searchDebounceTimer.restart();
                            else { searchDebounceTimer.stop(); topBarRoot.host.applyFilter(); }
                        }
                    }
                    Keys.onPressed: (event) => {
                        if (topBarRoot.host.handleNavAndTabShortcut(event)) return;

                        if (event.key === Qt.Key_F2) {
                            topBarRoot.host.startAction("rename"); event.accepted = true;
                        } else if (event.key === Qt.Key_Down) {
                            if (topBarRoot.host.selectedIndex < topBarRoot.host.filteredItems.length - 1) {
                                topBarRoot.host.selectedIndex++;
                                topBarRoot.host.schedulePreview();
                            }
                            event.accepted = true;
                        } else if (event.key === Qt.Key_Up) {
                            if (topBarRoot.host.selectedIndex > 0) {
                                topBarRoot.host.selectedIndex--;
                                topBarRoot.host.schedulePreview();
                            }
                            event.accepted = true;
                        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                            if (topBarRoot.host.actionMode === "trash") topBarRoot.host.commitAction();
                            else topBarRoot.host.activateItem(topBarRoot.host.selectedItem);
                            event.accepted = true;
                        } else if (event.key === Qt.Key_Escape) {
                            if (topBarRoot.host.actionMode !== "") {
                                topBarRoot.host.actionMode = "";
                            } else if (topBarRoot.host.searchQuery !== "") {
                                topBarRoot.host.searchQuery = "";
                                searchDebounceTimer.stop();
                                topBarRoot.host.applyFilter();
                            }
                            if (topBarRoot.keyFocusTarget) topBarRoot.keyFocusTarget.forceActiveFocus();
                            event.accepted = true;
                        }
                    }

                    Text {
                        visible: searchInput.text === "" && !searchInput.activeFocus
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Search Guild Archives..."
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        color: "#7D6247"
                        font.family: topBarRoot.host.fontUi
                        font.pixelSize: 11
                    }
                }

                // Clear ×
                Text {
                    visible: topBarRoot.host.searchQuery !== ""
                    text: "×"
                    textFormat: Text.PlainText
                    renderType: Text.QtRendering
                    color: clrM.containsMouse ? "#9B2C24" : "#6E4920"
                    font.family: topBarRoot.host.fontMono
                    font.pixelSize: 14
                    font.bold: true
                    MouseArea {
                        id: clrM
                        anchors.fill: parent
                        anchors.margins: -3
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            topBarRoot.host.searchQuery = "";
                            searchDebounceTimer.stop();
                            topBarRoot.host.applyFilter();
                            if (topBarRoot.keyFocusTarget) topBarRoot.keyFocusTarget.forceActiveFocus();
                        }
                    }
                }

                // Magnifier glyph
                Text {
                    text: "\uf002"
                    textFormat: Text.PlainText
                    renderType: Text.QtRendering
                    color: searchInput.activeFocus ? "#9E723C" : "#5E4229"
                    font.family: topBarRoot.host.fontMono
                    font.pixelSize: 12
                }
            }
        }
    }

    // --- ROW 2: Guild Action Buttons, Compact Tabs, Sort & View Controls ---
    RowLayout {
        Layout.fillWidth: true
        Layout.preferredHeight: 32
        spacing: 7

        GuildParchmentBtn {
            label: "New Folder"
            iconGlyph: "\uf07b"
            onTriggered: topBarRoot.host.startAction("mkdir")
        }
        GuildParchmentBtn {
            label: "New Document"
            iconGlyph: "\uf15c"
            onTriggered: topBarRoot.host.startAction("mkfile")
        }
        GuildParchmentBtn {
            label: topBarRoot.host.clipboardPaths.length > 0
                   ? ("Paste (" + topBarRoot.host.clipboardPaths.length + ")")
                   : "Loot / Paste"
            iconGlyph: "\uf0ea"
            active: topBarRoot.host.clipboardPaths.length > 0
            onTriggered: {
                if (topBarRoot.host.clipboardPaths.length > 0) topBarRoot.host.pasteClipboard();
                else topBarRoot.host.pasteFromSystemClipboard();
            }
        }
        GuildParchmentBtn {
            label: "Delete / Incinerate"
            iconGlyph: "\uf06d"
            iconColor: "#C84336"
            dangerHover: true
            onTriggered: topBarRoot.host.startAction("trash")
        }

        // Compact Tabs switcher inline
        Flickable {
            visible: topBarRoot.host.tabs.length > 1
            Layout.fillWidth: true
            Layout.maximumWidth: 240
            Layout.preferredHeight: 28
            contentWidth: miniTabsRow.implicitWidth
            contentHeight: height
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            interactive: contentWidth > width

            Row {
                id: miniTabsRow
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4

                Repeater {
                    model: topBarRoot.host.tabs
                    delegate: Rectangle {
                        id: mtPill
                        required property int index
                        required property var modelData
                        readonly property bool isCur: index === topBarRoot.host.activeTabIndex
                        height: 24
                        width: Math.round(mtTxt.implicitWidth + 14)
                        color: isCur ? "#C99955" : "#DFC89A"
                        border.width: 1
                        border.color: isCur ? "#4B3019" : "#7D582E"

                        Text {
                            id: mtTxt
                            anchors.centerIn: parent
                            text: "V" + topBarRoot.host.pad2(mtPill.index + 1)
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            color: "#26160B"
                            font.family: topBarRoot.host.fontMono
                            font.pixelSize: 10
                            font.bold: mtPill.isCur
                        }
                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                            cursorShape: Qt.PointingHandCursor
                            onClicked: (m) => {
                                if (m.button === Qt.MiddleButton) topBarRoot.host.closeTab(mtPill.index);
                                else topBarRoot.host.switchToTab(mtPill.index);
                            }
                        }
                    }
                }
            }
        }

        // '+' tab button
        GuildParchmentBtn {
            label: "+"
            onTriggered: topBarRoot.host.newTab()
        }

        Item { Layout.fillWidth: true }

        // Sort toggle
        GuildParchmentBtn {
            readonly property string sortLabel: topBarRoot.host.sortBy === "mtime"
                                                ? "Date Modified"
                                                : (topBarRoot.host.sortBy === "size" ? "Size" : "Name")
            label: "Sort by: " + sortLabel + " ▾"
            onTriggered: {
                topBarRoot.host.sortBy = topBarRoot.host.sortBy === "name"
                                         ? "mtime"
                                         : (topBarRoot.host.sortBy === "mtime" ? "size" : "name");
                topBarRoot.host.loadDirectory(topBarRoot.host.currentPath, false, 1, "none");
            }
        }

        // View Grid / List toggle
        GuildParchmentBtn {
            label: topBarRoot.host.gridView ? "View: Grid" : "View: List"
            iconGlyph: topBarRoot.host.gridView ? "\uf009" : "\uf03a"
            onTriggered: {
                topBarRoot.host.gridView = !topBarRoot.host.gridView;
                topBarRoot.host.triggerReveal(1);
            }
        }

        // Show hidden toggle
        GuildParchmentBtn {
            label: ""
            iconGlyph: topBarRoot.host.showHidden ? "\uf06e" : "\uf070"
            active: topBarRoot.host.showHidden
            onTriggered: {
                topBarRoot.host.showHidden = !topBarRoot.host.showHidden;
                topBarRoot.host.loadDirectory(topBarRoot.host.currentPath, false, 1, "none");
            }
        }
    }

    component GuildNavSquareBtn: Rectangle {
        id: nb
        property string glyph: ""
        property bool enabledState: true
        signal triggered()

        Layout.preferredWidth: 34
        Layout.preferredHeight: 34
        color: !enabledState ? "#B8A07A" : (nbMa.containsMouse ? "#F8EED8" : "#EFE0BE")
        border.width: 2
        border.color: nbMa.containsMouse && enabledState ? "#9E723C" : "#6E4920"
        opacity: enabledState ? 1.0 : 0.65

        Rectangle {
            anchors.fill: parent
            anchors.margins: 1
            color: "transparent"
            border.width: 1
            border.color: "#FFF7E2"
            opacity: 0.45
        }

        Text {
            anchors.centerIn: parent
            text: nb.glyph
            textFormat: Text.PlainText
            renderType: Text.QtRendering
            color: "#342010"
            font.family: topBarRoot.host.fontMono
            font.pixelSize: 13
            font.bold: true
        }

        MouseArea {
            id: nbMa
            anchors.fill: parent
            hoverEnabled: true
            enabled: nb.enabledState
            cursorShape: nb.enabledState ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: nb.triggered()
        }
    }

    component GuildParchmentBtn: Rectangle {
        id: pb
        property string label: ""
        property string iconGlyph: ""
        property color iconColor: "#5E4229"
        property bool active: false
        property bool dangerHover: false
        signal triggered()

        Layout.preferredHeight: 28
        Layout.preferredWidth: Math.round(pbRow.implicitWidth + (pb.label !== "" ? 18 : 14))
        color: pb.active
               ? "#DEC18A"
               : (pbMa.containsMouse ? (pb.dangerHover ? "#F0CFC5" : "#F8EED8") : "#EFE0BE")
        border.width: 2
        border.color: pb.active
                      ? "#9E723C"
                      : (pbMa.containsMouse && pb.dangerHover ? "#9B2C24" : "#6E4920")

        Rectangle {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: 1
            height: 1
            color: "#FFF8E6"
            opacity: 0.7
        }

        Row {
            id: pbRow
            anchors.centerIn: parent
            spacing: 5

            Text {
                visible: pb.iconGlyph !== ""
                anchors.verticalCenter: parent.verticalCenter
                text: pb.iconGlyph
                textFormat: Text.PlainText
                renderType: Text.QtRendering
                color: pbMa.containsMouse && pb.dangerHover ? "#9B2C24" : pb.iconColor
                font.family: topBarRoot.host.fontMono
                font.pixelSize: 11
            }

            Text {
                visible: pb.label !== ""
                anchors.verticalCenter: parent.verticalCenter
                text: pb.label
                textFormat: Text.PlainText
                renderType: Text.QtRendering
                color: "#26160B"
                font.family: topBarRoot.host.fontUi
                font.pixelSize: 11
                font.bold: pb.active
            }
        }

        MouseArea {
            id: pbMa
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: pb.triggered()
        }
    }
}
