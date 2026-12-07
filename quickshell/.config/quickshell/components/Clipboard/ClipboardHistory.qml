import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

ShellRoot {
    id: root

    property var allItems: []
    property string searchQuery: ""
    property int activeTab: 0 // 0: main, 1: pin | 2: text, 3: img, 4: ocr
    property int selectedIndex: 0
    property string viewMode: "split" // "split" | "accordion" | "masonry"

    // Состояние OCR для текущего выбранного изображения
    property string activeOcrMode: "text" // "text" | "latex"
    property string ocrDraftText: ""
    property string ocrEngineLabel: ""
    property bool ocrRunning: false
    property string ocrForItemId: ""

    readonly property var tabNames: ["main", "pin", "text", "img", "ocr"]
    readonly property var leftTabs: [0, 1]
    readonly property var rightTabs: [2, 3, 4]

    readonly property string clipDir: Quickshell.env("HOME") + "/.local/share/quickshell/clipboard"
    readonly property string compDir: Quickshell.env("HOME") + "/.config/quickshell/components/Clipboard"

    property color cBgBase: "#11131A"
    property color cBgCard: "#181B24"
    property color cBgElevated: "#222634"
    property color cAccent: "#CBA6F7"
    property color cSecondary: "#89B4FA"
    property color cText: "#CDD6F4"
    property color cSubtext: "#9399B2"
    property color cBorder: "#2E3244"

    readonly property string normQuery: searchQuery.trim().toLowerCase().replace(/ё/g, "е")

    readonly property var filteredItems: {
        let out = [];
        for (let i = 0; i < allItems.length; i++) {
            let it = allItems[i];
            if (activeTab === 1 && !it.pinned) continue;
            if (activeTab === 2 && it.type !== "text") continue;
            if (activeTab === 3 && it.type !== "image") continue;
            if (activeTab === 4) {
                let hasImageOcr = (it.type === "image") && ((it.ocrText || "") !== "" || (it.ocrLatex || "") !== "");
                if (it.type !== "ocr" && !hasImageOcr) continue;
            }
            if (normQuery !== "") {
                let hay = ((it.content || "") + " " + (it.ocrText || "") + " " + (it.ocrLatex || "") + " " + (it.subtype || "")).toLowerCase().replace(/ё/g, "е");
                if (hay.indexOf(normQuery) === -1) continue;
            }
            out.push(it);
        }
        return out;
    }

    readonly property var curItem: (filteredItems.length > 0 && selectedIndex >= 0 && selectedIndex < filteredItems.length)
                                   ? filteredItems[selectedIndex]
                                   : null

    // Распределение карточек на 2 колонки для Masonry Cards
    readonly property var masonryColumns: {
        let leftCol = [];
        let rightCol = [];
        let hLeft = 0;
        let hRight = 0;
        for (let i = 0; i < filteredItems.length; i++) {
            let it = filteredItems[i];
            let h = cardHeightForItem(it);
            let entry = { item: it, flatIndex: i, cardHeight: h };
            if (hLeft <= hRight) {
                leftCol.push(entry);
                hLeft += h + 14;
            } else {
                rightCol.push(entry);
                hRight += h + 14;
            }
        }
        return { left: leftCol, right: rightCol };
    }

    function cardHeightForItem(it) {
        if (!it) return 110;
        if (it.type === "image") return 238;
        let len = (it.content || "").length;
        let lines = (it.content || "").split("\n").length;
        if (len < 75 && lines <= 2) return 96;
        if (len < 240 && lines <= 5) return 152;
        return 214;
    }

    onSearchQueryChanged: {
        selectedIndex = 0;
        syncOcrStateForCurrent();
    }

    onActiveTabChanged: {
        selectedIndex = 0;
        syncOcrStateForCurrent();
    }

    onSelectedIndexChanged: {
        if (viewMode === "split" && typeof splitList !== "undefined" && splitList && filteredItems.length > 0) {
            splitList.positionViewAtIndex(selectedIndex, ListView.Contain);
        } else if (viewMode === "accordion" && typeof accordionList !== "undefined" && accordionList && filteredItems.length > 0) {
            accordionList.positionViewAtIndex(selectedIndex, ListView.Contain);
        }
        syncOcrStateForCurrent();
    }

    onCurItemChanged: {
        syncOcrStateForCurrent();
    }

    function syncOcrStateForCurrent() {
        if (!curItem || curItem.type !== "image") {
            ocrForItemId = "";
            ocrDraftText = "";
            ocrEngineLabel = "";
            return;
        }
        if (ocrForItemId !== curItem.id) {
            ocrForItemId = curItem.id;
            if ((curItem.ocrLatex || "") !== "" && (curItem.ocrText || "") === "") {
                activeOcrMode = "latex";
                ocrDraftText = curItem.ocrLatex;
                ocrEngineLabel = "CACHED LATEX";
            } else if ((curItem.ocrText || "") !== "") {
                activeOcrMode = "text";
                ocrDraftText = curItem.ocrText;
                ocrEngineLabel = "CACHED TEXT";
            } else {
                ocrDraftText = "";
                ocrEngineLabel = "";
            }
        }
    }

    Component.onCompleted: {
        stateFile.reload();
        colorsFile.reload();
        captureNowProc.running = true;
    }

    function setViewMode(mode) {
        if (mode !== "split" && mode !== "accordion" && mode !== "masonry") return;
        root.viewMode = mode;
        let payload = JSON.stringify({ viewMode: mode });
        Quickshell.execDetached([
            "sh", "-c",
            "printf '%s' \"$1\" > \"$HOME/.config/quickshell/components/Clipboard/clipboard_state.json\"",
            "sh", payload
        ]);
    }

    function cycleViewMode() {
        if (viewMode === "split") setViewMode("accordion");
        else if (viewMode === "accordion") setViewMode("masonry");
        else setViewMode("split");
    }

    function moveSelection(delta) {
        if (filteredItems.length === 0) return;
        selectedIndex = Math.max(0, Math.min(filteredItems.length - 1, selectedIndex + delta));
    }

    function runOcr(mode) {
        if (!curItem || curItem.type !== "image" || !curItem.imagePath) return;
        activeOcrMode = mode;
        ocrForItemId = curItem.id;
        ocrRunning = true;
        ocrEngineLabel = mode === "latex" ? "RECOGNIZING LATEX..." : "RECOGNIZING TEXT...";
        ocrProc.command = [
            "python3", compDir + "/ocr_helper.py",
            "--image", curItem.imagePath,
            "--mode", mode,
            "--id", curItem.id
        ];
        ocrProc.running = true;
    }

    function copyAndSaveOcr() {
        if (!curItem || curItem.type !== "image") return;
        let txt = ocrDraftText.trim();
        if (txt === "") return;
        Quickshell.execDetached(["wl-copy", "--", txt]);
        Quickshell.execDetached([
            "python3", compDir + "/clip_daemon.py",
            "--save-ocr", activeOcrMode, txt, curItem.id
        ]);
        Qt.quit();
    }

    function activateCurrentItem(forceRawImage) {
        if (!curItem) return;
        if (curItem.type === "image") {
            if (!forceRawImage && ocrDraftText.trim() !== "") {
                copyAndSaveOcr();
                return;
            }
            if (curItem.imagePath) {
                Quickshell.execDetached([
                    "sh", "-c",
                    "wl-copy --type image/png < \"$1\"",
                    "sh", curItem.imagePath
                ]);
            }
            Qt.quit();
            return;
        }
        Quickshell.execDetached(["wl-copy", "--", curItem.content || ""]);
        Qt.quit();
    }

    function togglePinItem(item) {
        if (!item) return;
        Quickshell.execDetached(["python3", compDir + "/clip_daemon.py", "--pin", item.id]);
        reloadTimer.restart();
    }

    function deleteHistoryItem(item) {
        if (!item) return;
        Quickshell.execDetached(["python3", compDir + "/clip_daemon.py", "--delete", item.id]);
        reloadTimer.restart();
    }

    function clearUnpinnedHistory() {
        Quickshell.execDetached(["python3", compDir + "/clip_daemon.py", "--clear"]);
        reloadTimer.restart();
    }

    Timer {
        id: reloadTimer
        interval: 120
        onTriggered: historyFile.reload()
    }

    Process {
        id: captureNowProc
        command: ["python3", root.compDir + "/clip_daemon.py", "--capture-now"]
        onExited: historyFile.reload()
    }

    Process {
        id: ocrProc
        stdout: StdioCollector {
            onStreamFinished: {
                root.ocrRunning = false;
                try {
                    let res = JSON.parse(text.trim() || "{}");
                    root.ocrDraftText = res.result || "";
                    root.ocrEngineLabel = (res.engine || "OCR").toUpperCase();
                    historyFile.reload();
                } catch (e) {
                    root.ocrEngineLabel = "OCR ERROR";
                }
            }
        }
    }

    FileView {
        id: stateFile
        path: root.compDir + "/clipboard_state.json"
        onLoaded: {
            try {
                let d = JSON.parse(text().trim() || "{}");
                if (d.viewMode === "split" || d.viewMode === "accordion" || d.viewMode === "masonry") {
                    root.viewMode = d.viewMode;
                }
            } catch (e) {}
        }
    }

    FileView {
        id: historyFile
        path: root.clipDir + "/history.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                let d = JSON.parse(text().trim() || "[]");
                root.allItems = Array.isArray(d) ? d : [];
                if (root.selectedIndex >= root.filteredItems.length) {
                    root.selectedIndex = Math.max(0, root.filteredItems.length - 1);
                }
            } catch (e) {
                root.allItems = [];
            }
        }
    }

    FileView {
        id: colorsFile
        path: Quickshell.env("HOME") + "/.config/quickshell/config/colors.json"
        onLoaded: {
            try {
                let d = JSON.parse(text().trim() || "{}");
                let c = d.colors || d;
                if (c.surface || c.bgBase || c.background) root.cBgBase = c.surface || c.bgBase || c.background;
                if (c.surface_container || c.bgCard) root.cBgCard = c.surface_container || c.bgCard;
                if (c.surface_container_high || c.bgElevated) root.cBgElevated = c.surface_container_high || c.bgElevated;
                if (c.primary || c.accentPrimary) root.cAccent = c.primary || c.accentPrimary;
                if (c.tertiary || c.secondary) root.cSecondary = c.tertiary || c.secondary;
                if (c.on_surface || c.textPrimary) root.cText = c.on_surface || c.textPrimary;
                if (c.on_surface_variant || c.textSecondary) root.cSubtext = c.on_surface_variant || c.textSecondary;
                if (c.outline_variant || c.borderDefault) root.cBorder = c.outline_variant || c.borderDefault;
            } catch (e) {}
        }
    }

    PanelWindow {
        id: clipWin
        visible: true
        WlrLayershell.namespace: "quickshell-clipboard"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
        WlrLayershell.exclusionMode: ExclusionMode.Ignore
        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }
        color: Qt.alpha(root.cBgBase, 0.35)

        MouseArea {
            anchors.fill: parent
            onClicked: Qt.quit()
        }

        FocusScope {
            anchors.fill: parent
            focus: true
            Component.onCompleted: searchInput.forceActiveFocus()

            // =========================================================================
            // 1. ВЕРХНЯЯ ЛИНЕЙКА ПОИСКА И ФИЛЬТРОВ (MAIN | PIN  ---  TEXT | IMG | OCR)
            // =========================================================================
            Item {
                id: topBar
                anchors.top: parent.top
                anchors.topMargin: 32
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.min(parent.width - 48, 1180)
                height: 48
                z: 200

                MouseArea { anchors.fill: parent }

                RowLayout {
                    anchors.fill: parent
                    anchors.bottomMargin: 8
                    spacing: 12

                    // Слева: MAIN и PIN
                    Row {
                        spacing: 4
                        Repeater {
                            model: root.leftTabs
                            Item {
                                required property int modelData
                                readonly property int tabIdx: modelData
                                readonly property bool active: root.activeTab === tabIdx
                                width: leftPillTxt.implicitWidth + 18
                                height: 30

                                Rectangle {
                                    anchors.fill: parent
                                    radius: 15
                                    color: parent.active ? root.cAccent : "transparent"
                                    border.width: parent.active ? 0 : 1
                                    border.color: parent.active ? "transparent" : Qt.alpha(root.cBorder, 0.65)
                                }

                                Text {
                                    id: leftPillTxt
                                    anchors.centerIn: parent
                                    text: root.tabNames[parent.tabIdx].toUpperCase()
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 10
                                    font.bold: true
                                    color: parent.active ? root.cBgBase : root.cSubtext
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.activeTab = parent.tabIdx;
                                        searchInput.forceActiveFocus();
                                    }
                                }
                            }
                        }
                    }

                    // Вертикальная черта тетради
                    Rectangle {
                        width: 1
                        height: 22
                        color: root.cSecondary
                        opacity: 0.55
                    }

                    Text {
                        text: "󰅌"
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 17
                        color: root.cAccent
                    }

                    TextInput {
                        id: searchInput
                        Layout.fillWidth: true
                        focus: true
                        text: root.searchQuery
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 15
                        color: root.cText
                        clip: true
                        onTextChanged: root.searchQuery = text

                        Text {
                            anchors.fill: parent
                            verticalAlignment: Text.AlignVCenter
                            text: "Search clipboard, OCR text & LaTeX..."
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 15
                            color: root.cSubtext
                            visible: searchInput.text === ""
                        }

                        Keys.onPressed: {
                            if (event.key === Qt.Key_Escape) {
                                if (root.searchQuery !== "") root.searchQuery = "";
                                else Qt.quit();
                                event.accepted = true;
                            } else if ((event.modifiers & Qt.AltModifier) && event.key === Qt.Key_V) {
                                root.cycleViewMode();
                                event.accepted = true;
                            } else if ((event.modifiers & Qt.AltModifier) && event.key === Qt.Key_T) {
                                root.runOcr("text");
                                event.accepted = true;
                            } else if ((event.modifiers & Qt.AltModifier) && event.key === Qt.Key_M) {
                                root.runOcr("latex");
                                event.accepted = true;
                            } else if ((event.modifiers & Qt.AltModifier) && event.key === Qt.Key_P) {
                                if (root.curItem) root.togglePinItem(root.curItem);
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Delete) {
                                if (root.curItem) root.deleteHistoryItem(root.curItem);
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                let forceImg = Boolean(event.modifiers & Qt.ControlModifier);
                                root.activateCurrentItem(forceImg);
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Tab) {
                                root.activeTab = (root.activeTab + 1) % root.tabNames.length;
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Backtab) {
                                root.activeTab = (root.activeTab + root.tabNames.length - 1) % root.tabNames.length;
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Up) {
                                root.moveSelection(root.viewMode === "masonry" ? -2 : -1);
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Down) {
                                root.moveSelection(root.viewMode === "masonry" ? 2 : 1);
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Left && root.viewMode === "masonry" && searchInput.text === "") {
                                root.moveSelection(-1);
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Right && root.viewMode === "masonry" && searchInput.text === "") {
                                root.moveSelection(1);
                                event.accepted = true;
                            }
                        }
                    }

                    // Справа: TEXT, IMG, OCR
                    Row {
                        spacing: 4
                        Repeater {
                            model: root.rightTabs
                            Item {
                                required property int modelData
                                readonly property int tabIdx: modelData
                                readonly property bool active: root.activeTab === tabIdx
                                width: rightPillTxt.implicitWidth + 18
                                height: 30

                                Rectangle {
                                    anchors.fill: parent
                                    radius: 15
                                    color: parent.active ? root.cAccent : "transparent"
                                    border.width: parent.active ? 0 : 1
                                    border.color: parent.active ? "transparent" : Qt.alpha(root.cBorder, 0.65)
                                }

                                Text {
                                    id: rightPillTxt
                                    anchors.centerIn: parent
                                    text: root.tabNames[parent.tabIdx].toUpperCase()
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 10
                                    font.bold: true
                                    color: parent.active ? root.cBgBase : root.cSubtext
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.activeTab = parent.tabIdx;
                                        searchInput.forceActiveFocus();
                                    }
                                }
                            }
                        }
                    }
                }

                // Нижняя разметка тетради
                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    height: 2
                    color: searchInput.activeFocus ? root.cAccent : root.cBorder
                }
                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 4
                    height: 1
                    color: root.cBorder
                    opacity: 0.45
                }
            }

            // =========================================================================
            // 2. РАБОЧАЯ ОБЛАСТЬ С ТРЕМЯ ПЕРЕКЛЮЧАЕМЫМИ РЕЖИМАМИ ЛЕНТЫ MAIN
            // =========================================================================
            ColumnLayout {
                anchors.top: topBar.bottom
                anchors.topMargin: 18
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 28
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.min(parent.width - 48, 1180)
                spacing: 14

                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    // -----------------------------------------------------------------
                    // ВАРИАНТ 1: SPLIT-STREAM (Поток 55% слева + Инспектор/OCR 45% справа)
                    // -----------------------------------------------------------------
                    RowLayout {
                        anchors.fill: parent
                        visible: root.viewMode === "split"
                        spacing: 18

                        // Левая колонка 55%: поток стеклянных плашек
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: 26
                            color: Qt.alpha(root.cBgCard, 0.22)
                            border.width: 1
                            border.color: Qt.alpha(root.cBorder, 0.85)
                            clip: true

                            ListView {
                                id: splitList
                                anchors.fill: parent
                                anchors.margins: 12
                                clip: true
                                spacing: 8
                                model: root.filteredItems
                                boundsBehavior: Flickable.StopAtBounds

                                delegate: Rectangle {
                                    id: sRow
                                    required property var modelData
                                    required property int index
                                    readonly property bool isSel: index === root.selectedIndex
                                    readonly property bool isImg: modelData.type === "image"

                                    width: splitList.width
                                    height: 68
                                    radius: 18
                                    color: isSel ? Qt.alpha(root.cBgElevated, 0.42) : Qt.alpha(root.cBgBase, 0.18)
                                    border.width: isSel ? 1.5 : 1
                                    border.color: isSel ? root.cAccent : Qt.alpha(root.cBorder, 0.55)

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 14
                                        anchors.rightMargin: 14
                                        spacing: 12

                                        // Иконка типа для текста ИЛИ миниатюра для фото
                                        Rectangle {
                                            Layout.preferredWidth: sRow.isImg ? 64 : 44
                                            Layout.preferredHeight: 44
                                            radius: 12
                                            color: Qt.alpha(root.cBgElevated, 0.35)
                                            border.width: 1
                                            border.color: sRow.isSel ? Qt.alpha(root.cAccent, 0.6) : Qt.alpha(root.cBorder, 0.65)
                                            clip: true

                                            Image {
                                                anchors.fill: parent
                                                visible: sRow.isImg
                                                source: sRow.isImg && sRow.modelData.imagePath ? ("file://" + sRow.modelData.imagePath) : ""
                                                fillMode: Image.PreserveAspectCrop
                                                asynchronous: true
                                            }

                                            Text {
                                                anchors.centerIn: parent
                                                visible: !sRow.isImg
                                                text: (sRow.modelData.subtype || "TXT").toUpperCase().replace("OCR_", "")
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: 9
                                                font.bold: true
                                                color: sRow.isSel ? root.cAccent : root.cSecondary
                                            }
                                        }

                                        // Текст (первые 2 строки) или подпись Screenshot
                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 3

                                            Text {
                                                Layout.fillWidth: true
                                                text: sRow.isImg
                                                      ? ("Screenshot · " + (sRow.modelData.width > 0 ? (sRow.modelData.width + "×" + sRow.modelData.height) : "PNG"))
                                                      : (sRow.modelData.content || "").replace(/\s+/g, " ")
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: 12
                                                font.bold: sRow.isSel
                                                color: sRow.isSel ? root.cText : root.cSubtext
                                                maximumLineCount: 2
                                                wrapMode: Text.WrapAnywhere
                                                elide: Text.ElideRight
                                            }

                                            Row {
                                                spacing: 8
                                                visible: sRow.isImg && (((sRow.modelData.ocrText || "") !== "") || ((sRow.modelData.ocrLatex || "") !== ""))
                                                Text {
                                                    text: (sRow.modelData.ocrLatex || "") !== "" ? "󰿉 LATEX READY" : "󰈈 OCR READY"
                                                    font.family: "JetBrainsMono Nerd Font"
                                                    font.pixelSize: 9
                                                    color: root.cAccent
                                                }
                                            }
                                        }

                                        // Маркер закрепления и время
                                        ColumnLayout {
                                            spacing: 4
                                            Text {
                                                Layout.alignment: Qt.AlignRight
                                                visible: Boolean(sRow.modelData.pinned)
                                                text: "󰐃"
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: 12
                                                color: root.cAccent
                                            }
                                            Text {
                                                Layout.alignment: Qt.AlignRight
                                                text: sRow.modelData.timestamp || ""
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: 10
                                                color: root.cSubtext
                                            }
                                        }
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onEntered: root.selectedIndex = index
                                        onClicked: {
                                            if (sRow.isSel) root.activateCurrentItem(false);
                                            else root.selectedIndex = index;
                                            searchInput.forceActiveFocus();
                                        }
                                    }
                                }
                            }
                        }

                        // Правая колонка 45%: Инспектор / Интерактивный OCR (Текст + LaTeX)
                        Rectangle {
                            Layout.preferredWidth: Math.round(parent.width * 0.45)
                            Layout.fillHeight: true
                            radius: 28
                            color: Qt.alpha(root.cBgCard, 0.22)
                            border.width: 1
                            border.color: Qt.alpha(root.cBorder, 0.85)

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 20
                                spacing: 12
                                visible: root.curItem !== null

                                // Заголовок инспектора: счётчик, разрешение/тип, Pin, Delete
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 8

                                    Text {
                                        text: (root.selectedIndex + 1) + " / " + root.filteredItems.length
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 11
                                        color: root.cSubtext
                                    }

                                    Rectangle {
                                        width: inspBadge.implicitWidth + 14
                                        height: 22
                                        radius: 11
                                        color: Qt.alpha(root.cBgElevated, 0.35)
                                        border.width: 1
                                        border.color: Qt.alpha(root.cBorder, 0.7)

                                        Text {
                                            id: inspBadge
                                            anchors.centerIn: parent
                                            text: {
                                                if (!root.curItem) return "";
                                                if (root.curItem.type === "image") {
                                                    return (root.curItem.width > 0 ? (root.curItem.width + "×" + root.curItem.height + " ") : "") + "PNG · " + (root.curItem.timestamp || "");
                                                }
                                                return (root.curItem.subtype || "TXT").toUpperCase() + " · " + (root.curItem.timestamp || "");
                                            }
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 9
                                            font.bold: true
                                            color: root.cAccent
                                        }
                                    }

                                    Item { Layout.fillWidth: true }

                                    // Кнопка Pin
                                    Rectangle {
                                        width: 28
                                        height: 26
                                        radius: 13
                                        color: (root.curItem && root.curItem.pinned) ? root.cAccent : Qt.alpha(root.cBgElevated, 0.3)
                                        border.width: 1
                                        border.color: Qt.alpha(root.cBorder, 0.75)

                                        Text {
                                            anchors.centerIn: parent
                                            text: "󰐃"
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 12
                                            color: (root.curItem && root.curItem.pinned) ? root.cBgBase : root.cSubtext
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.togglePinItem(root.curItem)
                                        }
                                    }

                                    // Кнопка Delete
                                    Rectangle {
                                        width: 28
                                        height: 26
                                        radius: 13
                                        color: Qt.alpha(root.cBgElevated, 0.3)
                                        border.width: 1
                                        border.color: Qt.alpha(root.cBorder, 0.75)

                                        Text {
                                            anchors.centerIn: parent
                                            text: "󰆴"
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 12
                                            color: root.cSubtext
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.deleteHistoryItem(root.curItem)
                                        }
                                    }
                                }

                                // -----------------------------------------------------
                                // КОНТЕНТ ИНСПЕКТОРА ДЛЯ ТЕКСТА / КОДА / OCR-АРХИВА
                                // -----------------------------------------------------
                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    visible: root.curItem && root.curItem.type !== "image"
                                    radius: 18
                                    color: Qt.alpha(root.cBgBase, 0.25)
                                    border.width: 1
                                    border.color: Qt.alpha(root.cBorder, 0.75)
                                    clip: true

                                    Flickable {
                                        id: textPreviewFlick
                                        anchors.fill: parent
                                        anchors.margins: 14
                                        contentWidth: width
                                        contentHeight: fullTextDisplay.paintedHeight
                                        clip: true
                                        boundsBehavior: Flickable.StopAtBounds

                                        TextEdit {
                                            id: fullTextDisplay
                                            width: textPreviewFlick.width
                                            readOnly: true
                                            selectByMouse: true
                                            text: (root.curItem && root.curItem.type !== "image") ? (root.curItem.content || "") : ""
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 13
                                            color: root.cText
                                            wrapMode: TextEdit.Wrap
                                        }
                                    }
                                }

                                // -----------------------------------------------------
                                // ИНТЕРАКТИВНЫЙ OCR-БЛОК ДЛЯ ИЗОБРАЖЕНИЯ (ФОТО + TEXT/LATEX)
                                // -----------------------------------------------------
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    visible: root.curItem && root.curItem.type === "image"
                                    spacing: 10

                                    // Превью изображения
                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 165
                                        radius: 18
                                        color: Qt.alpha(root.cBgBase, 0.28)
                                        border.width: 1
                                        border.color: Qt.alpha(root.cBorder, 0.8)
                                        clip: true

                                        Image {
                                            anchors.fill: parent
                                            anchors.margins: 8
                                            source: (root.curItem && root.curItem.type === "image" && root.curItem.imagePath)
                                                    ? ("file://" + root.curItem.imagePath) : ""
                                            fillMode: Image.PreserveAspectFit
                                            asynchronous: true
                                        }
                                    }

                                    // Две стеклянные пилюли: TEXT (Alt+T) и LATEX (Alt+M)
                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 8

                                        Rectangle {
                                            Layout.fillWidth: true
                                            height: 32
                                            radius: 16
                                            color: (root.activeOcrMode === "text" && root.ocrDraftText !== "")
                                                   ? root.cAccent : Qt.alpha(root.cBgElevated, 0.35)
                                            border.width: 1
                                            border.color: root.activeOcrMode === "text" ? root.cAccent : Qt.alpha(root.cBorder, 0.8)

                                            Text {
                                                anchors.centerIn: parent
                                                text: "TEXT (Alt+T)"
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: 10
                                                font.bold: true
                                                color: (root.activeOcrMode === "text" && root.ocrDraftText !== "")
                                                       ? root.cBgBase : root.cText
                                            }

                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: root.runOcr("text")
                                            }
                                        }

                                        Rectangle {
                                            Layout.fillWidth: true
                                            height: 32
                                            radius: 16
                                            color: (root.activeOcrMode === "latex" && root.ocrDraftText !== "")
                                                   ? root.cAccent : Qt.alpha(root.cBgElevated, 0.35)
                                            border.width: 1
                                            border.color: root.activeOcrMode === "latex" ? root.cAccent : Qt.alpha(root.cBorder, 0.8)

                                            Text {
                                                anchors.centerIn: parent
                                                text: "LATEX (Alt+M)"
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: 10
                                                font.bold: true
                                                color: (root.activeOcrMode === "latex" && root.ocrDraftText !== "")
                                                       ? root.cBgBase : root.cText
                                            }

                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: root.runOcr("latex")
                                            }
                                        }
                                    }

                                    // Прозрачный блок с бордером для вывода и ручной правки текста/LaTeX
                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        radius: 16
                                        color: Qt.alpha(root.cBgBase, 0.25)
                                        border.width: splitOcrEdit.activeFocus ? 1.5 : 1
                                        border.color: splitOcrEdit.activeFocus ? root.cAccent : Qt.alpha(root.cBorder, 0.8)
                                        clip: true

                                        Text {
                                            anchors.top: parent.top
                                            anchors.right: parent.right
                                            anchors.margins: 8
                                            visible: root.ocrEngineLabel !== ""
                                            text: root.ocrEngineLabel
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 8
                                            color: root.cAccent
                                        }

                                        Flickable {
                                            id: splitOcrFlick
                                            anchors.fill: parent
                                            anchors.margins: 12
                                            anchors.topMargin: root.ocrEngineLabel !== "" ? 22 : 12
                                            contentWidth: width
                                            contentHeight: Math.max(height, splitOcrEdit.paintedHeight)
                                            clip: true

                                            TextEdit {
                                                id: splitOcrEdit
                                                width: splitOcrFlick.width
                                                height: Math.max(splitOcrFlick.height, paintedHeight)
                                                text: root.ocrDraftText
                                                onTextChanged: {
                                                    if (root.ocrDraftText !== text) root.ocrDraftText = text;
                                                }
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: 12
                                                color: root.cText
                                                wrapMode: TextEdit.Wrap

                                                Keys.onPressed: {
                                                    if (event.key === Qt.Key_Escape) {
                                                        searchInput.forceActiveFocus();
                                                        event.accepted = true;
                                                    } else if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && !(event.modifiers & Qt.ShiftModifier)) {
                                                        root.copyAndSaveOcr();
                                                        event.accepted = true;
                                                    }
                                                }
                                            }
                                        }

                                        Text {
                                            anchors.centerIn: parent
                                            visible: root.ocrDraftText === "" && !root.ocrRunning
                                            text: "Press Alt+T for Text or Alt+M for LaTeX"
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 11
                                            color: root.cSubtext
                                        }
                                    }
                                }

                                // Нижняя кнопка копирования в инспекторе
                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 36
                                    radius: 14
                                    color: Qt.alpha(root.cBgElevated, 0.38)
                                    border.width: 1
                                    border.color: Qt.alpha(root.cAccent, 0.65)

                                    Text {
                                        anchors.centerIn: parent
                                        text: {
                                            if (!root.curItem) return "";
                                            if (root.curItem.type === "image" && root.ocrDraftText.trim() !== "") {
                                                return "↵ wl-copy OCR & save to MAIN / OCR";
                                            }
                                            if (root.curItem.type === "image") {
                                                return "↵ wl-copy image (PNG)";
                                            }
                                            return "↵ wl-copy to clipboard";
                                        }
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 11
                                        color: root.cAccent
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.activateCurrentItem(false)
                                    }
                                }
                            }
                        }
                    }

                    // -----------------------------------------------------------------
                    // ВАРИАНТ 2: ACCORDION EXPAND STREAM (Центрированный поток, фото раскрывается)
                    // -----------------------------------------------------------------
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: Math.min(parent.width, 960)
                        visible: root.viewMode === "accordion"
                        radius: 26
                        color: Qt.alpha(root.cBgCard, 0.22)
                        border.width: 1
                        border.color: Qt.alpha(root.cBorder, 0.85)
                        clip: true

                        ListView {
                            id: accordionList
                            anchors.fill: parent
                            anchors.margins: 14
                            clip: true
                            spacing: 8
                            model: root.filteredItems
                            boundsBehavior: Flickable.StopAtBounds

                            delegate: Rectangle {
                                id: accCard
                                required property var modelData
                                required property int index
                                readonly property bool isSel: index === root.selectedIndex
                                readonly property bool isImg: modelData.type === "image"
                                readonly property bool expanded: isSel && isImg

                                width: accordionList.width
                                height: expanded ? 344 : 66
                                radius: 20
                                color: isSel ? Qt.alpha(root.cBgElevated, 0.42) : Qt.alpha(root.cBgBase, 0.18)
                                border.width: isSel ? 1.5 : 1
                                border.color: isSel ? root.cAccent : Qt.alpha(root.cBorder, 0.55)
                                clip: true

                                Behavior on height {
                                    NumberAnimation { duration: 240; easing.type: Easing.OutCubic }
                                }

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.margins: 14
                                    spacing: 12

                                    // Компактная верхняя строка (видна всегда)
                                    RowLayout {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 38
                                        spacing: 12

                                        Rectangle {
                                            Layout.preferredWidth: accCard.isImg ? 54 : 44
                                            Layout.preferredHeight: 36
                                            radius: 10
                                            color: Qt.alpha(root.cBgElevated, 0.35)
                                            border.width: 1
                                            border.color: accCard.isSel ? Qt.alpha(root.cAccent, 0.6) : Qt.alpha(root.cBorder, 0.6)
                                            clip: true

                                            Image {
                                                anchors.fill: parent
                                                visible: accCard.isImg
                                                source: accCard.isImg && accCard.modelData.imagePath ? ("file://" + accCard.modelData.imagePath) : ""
                                                fillMode: Image.PreserveAspectCrop
                                                asynchronous: true
                                            }

                                            Text {
                                                anchors.centerIn: parent
                                                visible: !accCard.isImg
                                                text: (accCard.modelData.subtype || "TXT").toUpperCase().replace("OCR_", "")
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: 9
                                                font.bold: true
                                                color: accCard.isSel ? root.cAccent : root.cSecondary
                                            }
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: accCard.isImg
                                                  ? ("Screenshot · " + (accCard.modelData.width > 0 ? (accCard.modelData.width + "×" + accCard.modelData.height + " PNG") : "PNG"))
                                                  : (accCard.modelData.content || "").replace(/\s+/g, " ")
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 13
                                            font.bold: accCard.isSel
                                            color: accCard.isSel ? root.cText : root.cSubtext
                                            maximumLineCount: 2
                                            wrapMode: Text.WrapAnywhere
                                            elide: Text.ElideRight
                                        }

                                        Text {
                                            visible: Boolean(accCard.modelData.pinned)
                                            text: "󰐃"
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 12
                                            color: root.cAccent
                                        }

                                        Text {
                                            text: accCard.modelData.timestamp || ""
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 10
                                            color: root.cSubtext
                                        }
                                    }

                                    // Раскрывающаяся область фото + OCR (когда выделено изображение)
                                    RowLayout {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        visible: accCard.expanded
                                        opacity: accCard.expanded ? 1.0 : 0.0
                                        spacing: 14

                                        Behavior on opacity {
                                            NumberAnimation { duration: 200 }
                                        }

                                        // Левая половина: крупное фото
                                        Rectangle {
                                            Layout.preferredWidth: Math.round(parent.width * 0.44)
                                            Layout.fillHeight: true
                                            radius: 16
                                            color: Qt.alpha(root.cBgBase, 0.28)
                                            border.width: 1
                                            border.color: Qt.alpha(root.cBorder, 0.75)
                                            clip: true

                                            Image {
                                                anchors.fill: parent
                                                anchors.margins: 8
                                                source: accCard.isImg && accCard.modelData.imagePath ? ("file://" + accCard.modelData.imagePath) : ""
                                                fillMode: Image.PreserveAspectFit
                                                asynchronous: true
                                            }
                                        }

                                        // Правая половина: кнопки TEXT / LATEX + редактируемый вывод
                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            Layout.fillHeight: true
                                            spacing: 8

                                            RowLayout {
                                                Layout.fillWidth: true
                                                spacing: 8

                                                Rectangle {
                                                    Layout.fillWidth: true
                                                    height: 30
                                                    radius: 15
                                                    color: (root.activeOcrMode === "text" && root.ocrDraftText !== "")
                                                           ? root.cAccent : Qt.alpha(root.cBgElevated, 0.35)
                                                    border.width: 1
                                                    border.color: root.activeOcrMode === "text" ? root.cAccent : Qt.alpha(root.cBorder, 0.8)

                                                    Text {
                                                        anchors.centerIn: parent
                                                        text: "TEXT (Alt+T)"
                                                        font.family: "JetBrainsMono Nerd Font"
                                                        font.pixelSize: 10
                                                        font.bold: true
                                                        color: (root.activeOcrMode === "text" && root.ocrDraftText !== "")
                                                               ? root.cBgBase : root.cText
                                                    }

                                                    MouseArea {
                                                        anchors.fill: parent
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: root.runOcr("text")
                                                    }
                                                }

                                                Rectangle {
                                                    Layout.fillWidth: true
                                                    height: 30
                                                    radius: 15
                                                    color: (root.activeOcrMode === "latex" && root.ocrDraftText !== "")
                                                           ? root.cAccent : Qt.alpha(root.cBgElevated, 0.35)
                                                    border.width: 1
                                                    border.color: root.activeOcrMode === "latex" ? root.cAccent : Qt.alpha(root.cBorder, 0.8)

                                                    Text {
                                                        anchors.centerIn: parent
                                                        text: "LATEX (Alt+M)"
                                                        font.family: "JetBrainsMono Nerd Font"
                                                        font.pixelSize: 10
                                                        font.bold: true
                                                        color: (root.activeOcrMode === "latex" && root.ocrDraftText !== "")
                                                               ? root.cBgBase : root.cText
                                                    }

                                                    MouseArea {
                                                        anchors.fill: parent
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: root.runOcr("latex")
                                                    }
                                                }
                                            }

                                            Rectangle {
                                                Layout.fillWidth: true
                                                Layout.fillHeight: true
                                                radius: 14
                                                color: Qt.alpha(root.cBgBase, 0.25)
                                                border.width: 1
                                                border.color: Qt.alpha(root.cBorder, 0.8)
                                                clip: true

                                                Flickable {
                                                    id: accOcrFlick
                                                    anchors.fill: parent
                                                    anchors.margins: 10
                                                    contentWidth: width
                                                    contentHeight: Math.max(height, accOcrEdit.paintedHeight)
                                                    clip: true

                                                    TextEdit {
                                                        id: accOcrEdit
                                                        width: accOcrFlick.width
                                                        height: Math.max(accOcrFlick.height, paintedHeight)
                                                        text: accCard.expanded ? root.ocrDraftText : ""
                                                        onTextChanged: {
                                                            if (accCard.expanded && root.ocrDraftText !== text) {
                                                                root.ocrDraftText = text;
                                                            }
                                                        }
                                                        font.family: "JetBrainsMono Nerd Font"
                                                        font.pixelSize: 12
                                                        color: root.cText
                                                        wrapMode: TextEdit.Wrap

                                                        Keys.onPressed: {
                                                            if (event.key === Qt.Key_Escape) {
                                                                searchInput.forceActiveFocus();
                                                                event.accepted = true;
                                                            } else if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && !(event.modifiers & Qt.ShiftModifier)) {
                                                                root.copyAndSaveOcr();
                                                                event.accepted = true;
                                                            }
                                                        }
                                                    }
                                                }

                                                Text {
                                                    anchors.centerIn: parent
                                                    visible: root.ocrDraftText === "" && !root.ocrRunning
                                                    text: "Click TEXT / LATEX to extract"
                                                    font.family: "JetBrainsMono Nerd Font"
                                                    font.pixelSize: 11
                                                    color: root.cSubtext
                                                }
                                            }

                                            Rectangle {
                                                Layout.fillWidth: true
                                                height: 30
                                                radius: 12
                                                color: Qt.alpha(root.cBgElevated, 0.35)
                                                border.width: 1
                                                border.color: Qt.alpha(root.cAccent, 0.6)

                                                Text {
                                                    anchors.centerIn: parent
                                                    text: root.ocrDraftText.trim() !== ""
                                                          ? "↵ wl-copy OCR & save"
                                                          : "↵ wl-copy image"
                                                    font.family: "JetBrainsMono Nerd Font"
                                                    font.pixelSize: 10
                                                    color: root.cAccent
                                                }

                                                MouseArea {
                                                    anchors.fill: parent
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: root.activateCurrentItem(false)
                                                }
                                            }
                                        }
                                    }
                                }

                                MouseArea {
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.top: parent.top
                                    height: 66
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (accCard.isSel && !accCard.isImg) root.activateCurrentItem(false);
                                        else root.selectedIndex = accCard.index;
                                        searchInput.forceActiveFocus();
                                    }
                                }
                            }
                        }
                    }

                    // -----------------------------------------------------------------
                    // ВАРИАНТ 3: MASONRY CARDS (Двухколоночная сетка карточек разной высоты)
                    // -----------------------------------------------------------------
                    ColumnLayout {
                        anchors.fill: parent
                        visible: root.viewMode === "masonry"
                        spacing: 14

                        Flickable {
                            id: masonryFlick
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            contentWidth: width
                            contentHeight: masonryRow.implicitHeight
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds

                            Row {
                                id: masonryRow
                                width: masonryFlick.width
                                spacing: 16

                                // Левая колонка Masonry
                                Column {
                                    width: Math.floor((masonryRow.width - 16) / 2)
                                    spacing: 14

                                    Repeater {
                                        model: root.masonryColumns.left
                                        Rectangle {
                                            id: mLeftCard
                                            required property var modelData
                                            readonly property var itemObj: modelData.item
                                            readonly property int flatIdx: modelData.flatIndex
                                            readonly property bool isSel: flatIdx === root.selectedIndex
                                            readonly property bool isImg: itemObj.type === "image"

                                            width: parent.width
                                            height: modelData.cardHeight
                                            radius: 22
                                            color: isSel ? Qt.alpha(root.cBgElevated, 0.42) : Qt.alpha(root.cBgCard, 0.24)
                                            border.width: isSel ? 1.5 : 1
                                            border.color: isSel ? root.cAccent : Qt.alpha(root.cBorder, 0.85)
                                            clip: true

                                            ColumnLayout {
                                                anchors.fill: parent
                                                anchors.margins: 14
                                                spacing: 8

                                                RowLayout {
                                                    Layout.fillWidth: true

                                                    Rectangle {
                                                        width: mlType.implicitWidth + 12
                                                        height: 20
                                                        radius: 10
                                                        color: Qt.alpha(root.cBgBase, 0.35)
                                                        border.width: 1
                                                        border.color: Qt.alpha(root.cBorder, 0.7)

                                                        Text {
                                                            id: mlType
                                                            anchors.centerIn: parent
                                                            text: mLeftCard.isImg
                                                                  ? ("IMG · " + (mLeftCard.itemObj.width > 0 ? (mLeftCard.itemObj.width + "×" + mLeftCard.itemObj.height) : "PNG"))
                                                                  : (mLeftCard.itemObj.subtype || "TXT").toUpperCase().replace("OCR_", "")
                                                            font.family: "JetBrainsMono Nerd Font"
                                                            font.pixelSize: 9
                                                            font.bold: true
                                                            color: mLeftCard.isSel ? root.cAccent : root.cSecondary
                                                        }
                                                    }

                                                    Item { Layout.fillWidth: true }

                                                    // Аккуратная кнопка OCR / TeX в правом верхнем углу картинки
                                                    Rectangle {
                                                        visible: mLeftCard.isImg
                                                        width: mlOcrBtn.implicitWidth + 14
                                                        height: 22
                                                        radius: 11
                                                        color: mLeftCard.isSel ? root.cAccent : Qt.alpha(root.cBgElevated, 0.45)
                                                        border.width: 1
                                                        border.color: root.cAccent

                                                        Text {
                                                            id: mlOcrBtn
                                                            anchors.centerIn: parent
                                                            text: "OCR / TeX"
                                                            font.family: "JetBrainsMono Nerd Font"
                                                            font.pixelSize: 9
                                                            font.bold: true
                                                            color: mLeftCard.isSel ? root.cBgBase : root.cAccent
                                                        }

                                                        MouseArea {
                                                            anchors.fill: parent
                                                            cursorShape: Qt.PointingHandCursor
                                                            onClicked: {
                                                                root.selectedIndex = mLeftCard.flatIdx;
                                                                root.runOcr("text");
                                                            }
                                                        }
                                                    }

                                                    Text {
                                                        visible: Boolean(mLeftCard.itemObj.pinned)
                                                        text: "󰐃"
                                                        font.family: "JetBrainsMono Nerd Font"
                                                        font.pixelSize: 11
                                                        color: root.cAccent
                                                    }

                                                    Text {
                                                        text: mLeftCard.itemObj.timestamp || ""
                                                        font.family: "JetBrainsMono Nerd Font"
                                                        font.pixelSize: 9
                                                        color: root.cSubtext
                                                    }
                                                }

                                                Image {
                                                    Layout.fillWidth: true
                                                    Layout.fillHeight: true
                                                    visible: mLeftCard.isImg
                                                    source: mLeftCard.isImg && mLeftCard.itemObj.imagePath ? ("file://" + mLeftCard.itemObj.imagePath) : ""
                                                    fillMode: Image.PreserveAspectFit
                                                    asynchronous: true
                                                }

                                                Text {
                                                    Layout.fillWidth: true
                                                    Layout.fillHeight: true
                                                    visible: !mLeftCard.isImg
                                                    text: mLeftCard.itemObj.content || ""
                                                    font.family: "JetBrainsMono Nerd Font"
                                                    font.pixelSize: 12
                                                    color: mLeftCard.isSel ? root.cText : root.cSubtext
                                                    wrapMode: Text.WrapAnywhere
                                                    elide: Text.ElideRight
                                                }
                                            }

                                            MouseArea {
                                                anchors.fill: parent
                                                z: -1
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    if (mLeftCard.isSel && !mLeftCard.isImg) root.activateCurrentItem(false);
                                                    else root.selectedIndex = mLeftCard.flatIdx;
                                                    searchInput.forceActiveFocus();
                                                }
                                            }
                                        }
                                    }
                                }

                                // Правая колонка Masonry
                                Column {
                                    width: Math.floor((masonryRow.width - 16) / 2)
                                    spacing: 14

                                    Repeater {
                                        model: root.masonryColumns.right
                                        Rectangle {
                                            id: mRightCard
                                            required property var modelData
                                            readonly property var itemObj: modelData.item
                                            readonly property int flatIdx: modelData.flatIndex
                                            readonly property bool isSel: flatIdx === root.selectedIndex
                                            readonly property bool isImg: itemObj.type === "image"

                                            width: parent.width
                                            height: modelData.cardHeight
                                            radius: 22
                                            color: isSel ? Qt.alpha(root.cBgElevated, 0.42) : Qt.alpha(root.cBgCard, 0.24)
                                            border.width: isSel ? 1.5 : 1
                                            border.color: isSel ? root.cAccent : Qt.alpha(root.cBorder, 0.85)
                                            clip: true

                                            ColumnLayout {
                                                anchors.fill: parent
                                                anchors.margins: 14
                                                spacing: 8

                                                RowLayout {
                                                    Layout.fillWidth: true

                                                    Rectangle {
                                                        width: mrType.implicitWidth + 12
                                                        height: 20
                                                        radius: 10
                                                        color: Qt.alpha(root.cBgBase, 0.35)
                                                        border.width: 1
                                                        border.color: Qt.alpha(root.cBorder, 0.7)

                                                        Text {
                                                            id: mrType
                                                            anchors.centerIn: parent
                                                            text: mRightCard.isImg
                                                                  ? ("IMG · " + (mRightCard.itemObj.width > 0 ? (mRightCard.itemObj.width + "×" + mRightCard.itemObj.height) : "PNG"))
                                                                  : (mRightCard.itemObj.subtype || "TXT").toUpperCase().replace("OCR_", "")
                                                            font.family: "JetBrainsMono Nerd Font"
                                                            font.pixelSize: 9
                                                            font.bold: true
                                                            color: mRightCard.isSel ? root.cAccent : root.cSecondary
                                                        }
                                                    }

                                                    Item { Layout.fillWidth: true }

                                                    Rectangle {
                                                        visible: mRightCard.isImg
                                                        width: mrOcrBtn.implicitWidth + 14
                                                        height: 22
                                                        radius: 11
                                                        color: mRightCard.isSel ? root.cAccent : Qt.alpha(root.cBgElevated, 0.45)
                                                        border.width: 1
                                                        border.color: root.cAccent

                                                        Text {
                                                            id: mrOcrBtn
                                                            anchors.centerIn: parent
                                                            text: "OCR / TeX"
                                                            font.family: "JetBrainsMono Nerd Font"
                                                            font.pixelSize: 9
                                                            font.bold: true
                                                            color: mRightCard.isSel ? root.cBgBase : root.cAccent
                                                        }

                                                        MouseArea {
                                                            anchors.fill: parent
                                                            cursorShape: Qt.PointingHandCursor
                                                            onClicked: {
                                                                root.selectedIndex = mRightCard.flatIdx;
                                                                root.runOcr("text");
                                                            }
                                                        }
                                                    }

                                                    Text {
                                                        visible: Boolean(mRightCard.itemObj.pinned)
                                                        text: "󰐃"
                                                        font.family: "JetBrainsMono Nerd Font"
                                                        font.pixelSize: 11
                                                        color: root.cAccent
                                                    }

                                                    Text {
                                                        text: mRightCard.itemObj.timestamp || ""
                                                        font.family: "JetBrainsMono Nerd Font"
                                                        font.pixelSize: 9
                                                        color: root.cSubtext
                                                    }
                                                }

                                                Image {
                                                    Layout.fillWidth: true
                                                    Layout.fillHeight: true
                                                    visible: mRightCard.isImg
                                                    source: mRightCard.isImg && mRightCard.itemObj.imagePath ? ("file://" + mRightCard.itemObj.imagePath) : ""
                                                    fillMode: Image.PreserveAspectFit
                                                    asynchronous: true
                                                }

                                                Text {
                                                    Layout.fillWidth: true
                                                    Layout.fillHeight: true
                                                    visible: !mRightCard.isImg
                                                    text: mRightCard.itemObj.content || ""
                                                    font.family: "JetBrainsMono Nerd Font"
                                                    font.pixelSize: 12
                                                    color: mRightCard.isSel ? root.cText : root.cSubtext
                                                    wrapMode: Text.WrapAnywhere
                                                    elide: Text.ElideRight
                                                }
                                            }

                                            MouseArea {
                                                anchors.fill: parent
                                                z: -1
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    if (mRightCard.isSel && !mRightCard.isImg) root.activateCurrentItem(false);
                                                    else root.selectedIndex = mRightCard.flatIdx;
                                                    searchInput.forceActiveFocus();
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // Нижняя интерактивная панель OCR для Masonry при выборе картинки
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 132
                            visible: root.curItem && root.curItem.type === "image"
                            radius: 22
                            color: Qt.alpha(root.cBgCard, 0.35)
                            border.width: 1.5
                            border.color: root.cAccent

                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: 14
                                spacing: 14

                                ColumnLayout {
                                    Layout.preferredWidth: 160
                                    spacing: 8

                                    Rectangle {
                                        Layout.fillWidth: true
                                        height: 30
                                        radius: 15
                                        color: (root.activeOcrMode === "text" && root.ocrDraftText !== "")
                                               ? root.cAccent : Qt.alpha(root.cBgElevated, 0.35)
                                        border.width: 1
                                        border.color: root.cAccent

                                        Text {
                                            anchors.centerIn: parent
                                            text: "TEXT (Alt+T)"
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 10
                                            font.bold: true
                                            color: (root.activeOcrMode === "text" && root.ocrDraftText !== "")
                                                   ? root.cBgBase : root.cText
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.runOcr("text")
                                        }
                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        height: 30
                                        radius: 15
                                        color: (root.activeOcrMode === "latex" && root.ocrDraftText !== "")
                                               ? root.cAccent : Qt.alpha(root.cBgElevated, 0.35)
                                        border.width: 1
                                        border.color: root.cAccent

                                        Text {
                                            anchors.centerIn: parent
                                            text: "LATEX (Alt+M)"
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 10
                                            font.bold: true
                                            color: (root.activeOcrMode === "latex" && root.ocrDraftText !== "")
                                                   ? root.cBgBase : root.cText
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.runOcr("latex")
                                        }
                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        height: 28
                                        radius: 14
                                        color: Qt.alpha(root.cBgElevated, 0.4)
                                        border.width: 1
                                        border.color: Qt.alpha(root.cBorder, 0.8)

                                        Text {
                                            anchors.centerIn: parent
                                            text: "↵ Copy & Save"
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 10
                                            color: root.cAccent
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.activateCurrentItem(false)
                                        }
                                    }
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    radius: 16
                                    color: Qt.alpha(root.cBgBase, 0.25)
                                    border.width: 1
                                    border.color: Qt.alpha(root.cBorder, 0.8)
                                    clip: true

                                    Flickable {
                                        id: masOcrFlick
                                        anchors.fill: parent
                                        anchors.margins: 10
                                        contentWidth: width
                                        contentHeight: Math.max(height, masOcrEdit.paintedHeight)
                                        clip: true

                                        TextEdit {
                                            id: masOcrEdit
                                            width: masOcrFlick.width
                                            height: Math.max(masOcrFlick.height, paintedHeight)
                                            text: root.ocrDraftText
                                            onTextChanged: {
                                                if (root.ocrDraftText !== text) root.ocrDraftText = text;
                                            }
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 12
                                            color: root.cText
                                            wrapMode: TextEdit.Wrap

                                            Keys.onPressed: {
                                                if (event.key === Qt.Key_Escape) {
                                                    searchInput.forceActiveFocus();
                                                    event.accepted = true;
                                                } else if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && !(event.modifiers & Qt.ShiftModifier)) {
                                                    root.copyAndSaveOcr();
                                                    event.accepted = true;
                                                }
                                            }
                                        }
                                    }

                                    Text {
                                        anchors.centerIn: parent
                                        visible: root.ocrDraftText === "" && !root.ocrRunning
                                        text: "Select TEXT (Alt+T) or LATEX (Alt+M) to extract from image"
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 11
                                        color: root.cSubtext
                                    }
                                }
                            }
                        }
                    }

                    // Пустое состояние
                    Text {
                        anchors.centerIn: parent
                        visible: root.filteredItems.length === 0
                        text: root.allItems.length === 0 ? "Clipboard history is empty — copy text or take a screenshot" : "No matches"
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 14
                        color: root.cSubtext
                    }
                }

                // =========================================================================
                // 3. НИЖНЯЯ ПАНЕЛЬ УПРАВЛЕНИЯ И ПЕРЕКЛЮЧЕНИЯ ВИДОВ (SPLIT / ACCORDION / MASONRY)
                // =========================================================================
                RowLayout {
                    Layout.fillWidth: true

                    Row {
                        spacing: 18
                        Repeater {
                            model: ["↑↓ select", "↵ copy", "alt+t/m ocr", "alt+p pin", "alt+v view", "esc close"]
                            Text {
                                required property string modelData
                                text: modelData
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 11
                                color: root.cSubtext
                            }
                        }
                    }

                    Item { Layout.fillWidth: true }

                    // Переключатель трёх визуалов ленты MAIN
                    Row {
                        spacing: 4
                        Repeater {
                            model: ["split", "accordion", "masonry"]
                            Rectangle {
                                required property string modelData
                                readonly property bool active: root.viewMode === modelData
                                width: vModeLbl.implicitWidth + 16
                                height: 24
                                radius: 12
                                color: active ? root.cAccent : Qt.alpha(root.cBgCard, 0.25)
                                border.width: active ? 0 : 1
                                border.color: Qt.alpha(root.cBorder, 0.85)

                                Text {
                                    id: vModeLbl
                                    anchors.centerIn: parent
                                    text: parent.modelData.toUpperCase()
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 9
                                    font.bold: true
                                    color: parent.active ? root.cBgBase : root.cSubtext
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.setViewMode(parent.modelData);
                                        searchInput.forceActiveFocus();
                                    }
                                }
                            }
                        }
                    }

                    // Кнопка очистки незакреплённой истории
                    Rectangle {
                        Layout.leftMargin: 12
                        width: clearLbl.implicitWidth + 16
                        height: 24
                        radius: 12
                        color: Qt.alpha(root.cBgCard, 0.25)
                        border.width: 1
                        border.color: Qt.alpha(root.cBorder, 0.85)

                        Text {
                            id: clearLbl
                            anchors.centerIn: parent
                            text: "CLEAR"
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 9
                            font.bold: true
                            color: root.cSubtext
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.clearUnpinnedHistory()
                        }
                    }

                    Text {
                        Layout.leftMargin: 14
                        visible: root.filteredItems.length > 0
                        text: (root.selectedIndex + 1) + " / " + root.filteredItems.length
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 11
                        color: root.cSubtext
                    }
                }
            }
        }
    }
}
