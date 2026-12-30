pragma ComponentBehavior: Bound
// =========================================================================
// [UI] FORGE EXPLORER — Crimson-Burgundy "RUNES & FORGE" Project Tree
// Real interactive folder/file tree, active-file glowing gold frame with
// crucible icon, live filter/branch input, and brass gear settings button.
// =========================================================================
import QtQuick
import QtQuick.Layouts
import "../../../../theme"
import "../../../../services"

Rectangle {
    id: expRoot

    required property var editor
    property var treeItems: []
    property string rootDir: ""
    property string gitBranch: ""
    property string filterText: ""
    property var expandedDirs: ({})

    readonly property string activeTabPath: EditorService.activeTab ? String(EditorService.activeTab.path || "") : ""
    readonly property string forgeFont: editor.forgeFont

    color: "#2B190E"
    border.width: 2
    border.color: "#9B6E36"
    clip: true

    // Shield sidebar from scrolled TextEdit IBeam bleed-through
    MouseArea {
        anchors.fill: parent
        z: -1
        hoverEnabled: true
        cursorShape: Qt.ArrowCursor
        acceptedButtons: Qt.NoButton
    }

    // Automatically expand ancestors of the active file whenever rootDir or activeTabPath changes
    function expandAncestorsFor(filePath: string): void {
        if (!filePath || !rootDir) return;
        const prefix = rootDir === "/" ? "/" : rootDir + "/";
        if (!filePath.startsWith(prefix)) return;
        const rel = filePath.slice(prefix.length);
        const parts = rel.split("/");
        if (parts.length <= 1) return;
        const next = Object.assign({}, expandedDirs);
        let cur = rootDir;
        let changed = false;
        for (let i = 0; i < parts.length - 1; i++) {
            cur = cur + "/" + parts[i];
            if (!next[cur]) {
                next[cur] = true;
                changed = true;
            }
        }
        if (changed) expandedDirs = next;
    }

    function toggleDir(dirPath: string): void {
        const next = Object.assign({}, expandedDirs);
        next[dirPath] = !Boolean(next[dirPath]);
        expandedDirs = next;
    }

    onActiveTabPathChanged: expandAncestorsFor(activeTabPath)
    onRootDirChanged: {
        const next = {};
        // Auto-expand depth-0 folders by default so tree feels alive like screenshot
        const items = treeItems || [];
        for (let i = 0; i < items.length; i++) {
            if (items[i].isDir && items[i].depth === 0) next[items[i].path] = true;
        }
        expandedDirs = next;
        expandAncestorsFor(activeTabPath);
    }
    onTreeItemsChanged: {
        if (Object.keys(expandedDirs).length === 0 && treeItems && treeItems.length > 0) {
            const next = {};
            for (let i = 0; i < treeItems.length; i++) {
                if (treeItems[i].isDir && treeItems[i].depth === 0) next[treeItems[i].path] = true;
            }
            expandedDirs = next;
        }
        expandAncestorsFor(activeTabPath);
    }

    readonly property var visibleRows: {
        const src = Array.isArray(treeItems) ? treeItems : [];
        const q = String(filterText || "").trim().toLowerCase();

        // Fallback to recentFiles if no project directory is scanned
        if (src.length === 0) {
            const rec = EditorService.recentFiles || [];
            const out = [];
            for (let i = 0; i < rec.length; i++) {
                const it = rec[i];
                if (!it || !it.path) continue;
                const nm = String(it.name || it.path.split("/").pop());
                if (q !== "" && nm.toLowerCase().indexOf(q) === -1) continue;
                out.push({ path: it.path, name: nm, isDir: false, depth: 0, parentPath: "" });
            }
            return out;
        }

        if (q !== "") {
            // Flat search results
            const matched = [];
            for (let i = 0; i < src.length; i++) {
                const it = src[i];
                if (it.isDir) continue;
                if (String(it.name || "").toLowerCase().indexOf(q) !== -1) {
                    matched.push({ path: it.path, name: it.name, isDir: false, depth: 0, parentPath: it.parentPath });
                    if (matched.length >= 120) break;
                }
            }
            return matched;
        }

        const out = [];
        const exp = expandedDirs || {};
        // Visibility check: every ancestor between rootDir and parentPath must be expanded
        function isVisibleItem(item) {
            if (!item || item.depth === 0) return true;
            let p = String(item.parentPath || "");
            let guard = 0;
            while (p !== "" && p !== rootDir && guard < 16) {
                if (!exp[p]) return false;
                const sl = p.lastIndexOf("/");
                if (sl <= 0) break;
                p = p.slice(0, sl);
                guard++;
            }
            return true;
        }

        for (let i = 0; i < src.length; i++) {
            const it = src[i];
            if (isVisibleItem(it)) out.push(it);
        }
        return out;
    }

    // Inner recessed crimson-burgundy frame
    Rectangle {
        anchors.fill: parent
        anchors.margins: 3
        border.width: 1
        border.color: "#1E120A"
        gradient: Gradient {
            GradientStop { position: 0.0; color: "#4D1E22" }
            GradientStop { position: 0.25; color: "#3A1619" }
            GradientStop { position: 0.85; color: "#2D1114" }
            GradientStop { position: 1.0; color: "#230B0E" }
        }

        // Corner brass rivets on outer wood rim
        Rectangle { x: 2; y: 2; width: 3; height: 3; color: "#F5C754"; z: 10 }
        Rectangle { x: parent.width - 5; y: 2; width: 3; height: 3; color: "#F5C754"; z: 10 }
        Rectangle { x: 2; y: parent.height - 5; width: 3; height: 3; color: "#9B6E36"; z: 10 }
        Rectangle { x: parent.width - 5; y: parent.height - 5; width: 3; height: 3; color: "#9B6E36"; z: 10 }

        ColumnLayout {
            anchors.fill: parent
            spacing: 0

            // 1. Header bar ("RUNES & FORGE" + Anvil refresh button)
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 34
                color: "#4B2B18"

                Rectangle {
                    anchors.bottom: parent.bottom
                    anchors.left: parent.left
                    anchors.right: parent.right
                    height: 2
                    color: "#C99955"
                }
                Rectangle {
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    height: 1
                    color: "#6E4920"
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 8
                    spacing: 6

                    // Tiny pixel crossed hammers
                    Canvas {
                        Layout.preferredWidth: 12
                        Layout.preferredHeight: 12
                        renderStrategy: Canvas.Cooperative
                        Component.onCompleted: requestPaint()
                        onPaint: {
                            const ctx = getContext("2d");
                            if (!ctx) return;
                            ctx.imageSmoothingEnabled = false;
                            ctx.clearRect(0, 0, width, height);
                            const m = [
                                ".HH...HH.",
                                "HHH...HHH",
                                "..hH.Hh..",
                                "...hHh...",
                                "...HHH...",
                                "..hH.Hh..",
                                ".hH...Hh.",
                                ".H.....H."
                            ];
                            for (let y = 0; y < m.length; y++) {
                                for (let x = 0; x < m[y].length; x++) {
                                    if (m[y][x] === ".") continue;
                                    ctx.fillStyle = (m[y][x] === "H") ? "#FFE08A" : "#B38240";
                                    ctx.fillRect(x + 1, y + 2, 1, 1);
                                }
                            }
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        text: expRoot.treeItems.length > 0 ? "RUNES & FORGE" : "RECENT SCROLLS"
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        color: "#F7D996"
                        font.family: expRoot.forgeFont
                        font.pixelSize: 11
                        font.bold: true
                        font.letterSpacing: 0.7
                        elide: Text.ElideRight
                    }

                    // Anvil refresh / parent-dir button
                    Rectangle {
                        Layout.preferredWidth: 22
                        Layout.preferredHeight: 20
                        color: anvilMa.containsMouse ? "#694624" : "#2B190E"
                        border.width: 1
                        border.color: anvilMa.containsMouse ? "#F5C754" : "#8D6438"

                        Canvas {
                            anchors.centerIn: parent
                            width: 14
                            height: 12
                            renderStrategy: Canvas.Cooperative
                            Component.onCompleted: requestPaint()
                            onPaint: {
                                const ctx = getContext("2d");
                                if (!ctx) return;
                                ctx.imageSmoothingEnabled = false;
                                ctx.clearRect(0, 0, width, height);
                                const rows = [
                                    ".GGGGGGGGGG.",
                                    "GGgggggggg..",
                                    "..gggggg....",
                                    "...dddd.....",
                                    "..GGddGG....",
                                    ".GGGGGGGG..."
                                ];
                                for (let y = 0; y < rows.length; y++) {
                                    for (let x = 0; x < rows[y].length; x++) {
                                        const c = rows[y][x];
                                        if (c === ".") continue;
                                        ctx.fillStyle = c === "G" ? "#B8A99A" : (c === "g" ? "#8A7C6D" : "#594D42");
                                        ctx.fillRect(x + 1, y + 3, 1, 1);
                                    }
                                }
                            }
                        }

                        MouseArea {
                            id: anvilMa
                            anchors.fill: parent
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            cursorShape: Qt.PointingHandCursor
                            onClicked: (m) => {
                                if (m.button === Qt.RightButton) expRoot.editor.navigateProjectUp();
                                else expRoot.editor.rescanProjectTree();
                            }
                        }
                    }
                }
            }

            // 2. Interactive Tree ListView
            ListView {
                id: treeList
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.topMargin: 6
                Layout.bottomMargin: 4
                Layout.leftMargin: 5
                Layout.rightMargin: 5
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                spacing: 2
                model: expRoot.visibleRows

                delegate: Item {
                    id: rowItem
                    required property var modelData
                    readonly property bool isDir: Boolean(modelData.isDir)
                    readonly property bool isExp: isDir && Boolean(expRoot.expandedDirs[modelData.path])
                    readonly property bool isAct: !isDir && modelData.path === expRoot.activeTabPath
                    readonly property int indentPx: Math.min(4, Number(modelData.depth) || 0) * 12

                    width: treeList.width
                    height: isAct ? 28 : 24

                    // Active glowing bronze-gold frame (matches forge_runes.rs in screenshot)
                    Rectangle {
                        anchors.fill: parent
                        anchors.leftMargin: rowItem.isAct ? 0 : 2
                        anchors.rightMargin: rowItem.isAct ? 0 : 2
                        color: rowItem.isAct
                               ? "#5E421B"
                               : (rowMa.containsMouse ? "#4F2224" : "transparent")
                        border.width: rowItem.isAct ? 2 : (rowMa.containsMouse ? 1 : 0)
                        border.color: rowItem.isAct ? "#E8B84B" : "#8D6438"

                        // Inner subtle highlight bevel when active
                        Rectangle {
                            visible: rowItem.isAct
                            anchors.fill: parent
                            anchors.margins: 2
                            color: "transparent"
                            border.width: 1
                            border.color: "#F7DC88"
                            opacity: 0.45
                        }
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 6 + rowItem.indentPx
                        anchors.rightMargin: 6
                        spacing: 5

                        // Disclosure triangle for folders OR glowing star for active file
                        Text {
                            visible: rowItem.isDir
                            text: rowItem.isExp ? "▾" : "▸"
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            color: "#F5C754"
                            font.family: Theme.uiFontMono
                            font.pixelSize: 10
                            Layout.preferredWidth: 10
                            horizontalAlignment: Text.AlignHCenter
                        }

                        // 4-point star for active file
                        Text {
                            visible: rowItem.isAct
                            text: "✦"
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            color: "#FFE08A"
                            font.family: Theme.uiFontMono
                            font.pixelSize: 11
                            Layout.preferredWidth: 12
                            horizontalAlignment: Text.AlignHCenter
                        }

                        // Pixel Folder or Parchment Document Icon
                        Canvas {
                            visible: !rowItem.isAct
                            Layout.preferredWidth: 14
                            Layout.preferredHeight: 14
                            readonly property bool drawDir: rowItem.isDir
                            renderStrategy: Canvas.Cooperative
                            Component.onCompleted: requestPaint()
                            onDrawDirChanged: requestPaint()
                            onPaint: {
                                const ctx = getContext("2d");
                                if (!ctx) return;
                                ctx.imageSmoothingEnabled = false;
                                ctx.clearRect(0, 0, width, height);
                                if (drawDir) {
                                    // Golden pixel folder
                                    ctx.fillStyle = "#1E120A";
                                    ctx.fillRect(1, 2, 6, 3);
                                    ctx.fillRect(1, 4, 12, 8);
                                    ctx.fillStyle = "#E3B866";
                                    ctx.fillRect(2, 3, 4, 2);
                                    ctx.fillStyle = "#C99955";
                                    ctx.fillRect(2, 5, 10, 6);
                                    ctx.fillStyle = "#FFE08A";
                                    ctx.fillRect(2, 5, 10, 1);
                                    ctx.fillStyle = "#8C6130";
                                    ctx.fillRect(2, 10, 10, 1);
                                } else {
                                    // Parchment pixel scroll/document
                                    ctx.fillStyle = "#1E120A";
                                    ctx.fillRect(2, 1, 10, 12);
                                    ctx.fillStyle = "#EFE0BE";
                                    ctx.fillRect(3, 2, 8, 10);
                                    ctx.fillStyle = "#C8AE7B";
                                    ctx.fillRect(9, 2, 2, 2);
                                    ctx.fillStyle = "#8D6438";
                                    ctx.fillRect(4, 5, 6, 1);
                                    ctx.fillRect(4, 7, 5, 1);
                                    ctx.fillRect(4, 9, 6, 1);
                                }
                            }
                        }

                        // Name label
                        Text {
                            Layout.fillWidth: true
                            text: rowItem.isDir ? (rowItem.modelData.name + "/") : rowItem.modelData.name
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            color: rowItem.isAct
                                   ? "#FFF2D0"
                                   : (rowItem.isDir ? "#F2D59B" : "#E5D3B3")
                            font.family: expRoot.forgeFont
                            font.pixelSize: 11
                            font.bold: rowItem.isAct || rowItem.isDir
                            elide: Text.ElideRight
                        }

                        // Tiny glowing forge crucible/cup icon on right of active file
                        Canvas {
                            visible: rowItem.isAct
                            Layout.preferredWidth: 12
                            Layout.preferredHeight: 12
                            renderStrategy: Canvas.Cooperative
                            Component.onCompleted: requestPaint()
                            onPaint: {
                                const ctx = getContext("2d");
                                if (!ctx) return;
                                ctx.imageSmoothingEnabled = false;
                                ctx.clearRect(0, 0, width, height);
                                const rows = [
                                    "..LLLLLL..",
                                    ".GGGGGGGG.",
                                    "..GGGGGG..",
                                    "...gggg...",
                                    "...gggg...",
                                    "..GGGGGG.."
                                ];
                                for (let y = 0; y < rows.length; y++) {
                                    for (let x = 0; x < rows[y].length; x++) {
                                        const c = rows[y][x];
                                        if (c === ".") continue;
                                        ctx.fillStyle = c === "L" ? "#FFF2B2" : (c === "G" ? "#F5C754" : "#B88428");
                                        ctx.fillRect(x + 1, y + 3, 1, 1);
                                    }
                                }
                            }
                        }
                    }

                    MouseArea {
                        id: rowMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (rowItem.isDir) {
                                expRoot.toggleDir(rowItem.modelData.path);
                            } else {
                                expRoot.editor.flushCanvasContent();
                                EditorService.openFile(rowItem.modelData.path, 0);
                            }
                        }
                    }
                }
            }

            // Empty hint if filter matches nothing
            Text {
                visible: expRoot.visibleRows.length === 0
                Layout.fillWidth: true
                Layout.margins: 10
                horizontalAlignment: Text.AlignHCenter
                text: expRoot.filterText !== "" ? "No matching scrolls" : "Open a file to inspect"
                textFormat: Text.PlainText
                renderType: Text.QtRendering
                color: "#B08D6E"
                font.family: expRoot.forgeFont
                font.pixelSize: 10
                wrapMode: Text.WordWrap
            }

            // 3. Bottom search / branch input + brass gear button
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 36
                color: "#2B1114"

                Rectangle {
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    height: 1
                    color: "#6E4920"
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    spacing: 6

                    // Search magnifier glyph
                    Text {
                        text: "\uf002"
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        color: "#C99955"
                        font.family: Theme.uiFontMono
                        font.pixelSize: 11
                    }

                    // Recessed filter input showing git branch when idle
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 22
                        color: "#1B0C0E"
                        border.width: 1
                        border.color: filterField.activeFocus ? "#F5C754" : "#8D6438"

                        TextInput {
                            id: filterField
                            anchors.fill: parent
                            anchors.leftMargin: 6
                            anchors.rightMargin: 6
                            verticalAlignment: TextInput.AlignVCenter
                            text: expRoot.filterText
                            color: "#FFF2D0"
                            selectionColor: "#694624"
                            selectedTextColor: "#FFE08A"
                            font.family: expRoot.forgeFont
                            font.pixelSize: 10
                            clip: true
                            renderType: Text.QtRendering
                            onTextEdited: expRoot.filterText = text
                            Keys.onEscapePressed: {
                                if (text !== "") {
                                    expRoot.filterText = "";
                                    text = "";
                                } else {
                                    expRoot.editor.focusCanvas();
                                }
                            }

                            Text {
                                visible: filterField.text === ""
                                anchors.verticalCenter: parent.verticalCenter
                                text: expRoot.gitBranch !== "" ? ("\uf126 " + expRoot.gitBranch) : "filter files..."
                                textFormat: Text.PlainText
                                renderType: Text.QtRendering
                                color: "#A88C6D"
                                font.family: expRoot.forgeFont
                                font.pixelSize: 10
                                elide: Text.ElideRight
                                width: parent.width
                            }
                        }
                    }

                    // Square brass gear button -> opens EditorStylePicker
                    Rectangle {
                        Layout.preferredWidth: 22
                        Layout.preferredHeight: 22
                        color: (gearMa.containsMouse || expRoot.editor.stylePickerOpen) ? "#694624" : "#382012"
                        border.width: 1
                        border.color: (gearMa.containsMouse || expRoot.editor.stylePickerOpen) ? "#F5C754" : "#9B6E36"

                        Text {
                            anchors.centerIn: parent
                            text: "\uf013"
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            color: (gearMa.containsMouse || expRoot.editor.stylePickerOpen) ? "#FFE08A" : "#D6B892"
                            font.family: Theme.uiFontMono
                            font.pixelSize: 11
                        }

                        MouseArea {
                            id: gearMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: expRoot.editor.stylePickerOpen = !expRoot.editor.stylePickerOpen
                        }
                    }
                }
            }
        }
    }
}
