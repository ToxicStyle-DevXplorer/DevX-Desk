import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "charms.js" as CharmsData

ShellRoot {
    id: root

    property var allApps: []
    property string searchQuery: ""
    property int activeTab: 0
    property int appSel: 0
    property int charmSel: 0

    // Режим отображения приложений: "list" (бесконечный центр), "cards" (сетка карточек), "flow" (3D-карусель)
    property string appViewMode: "list"

    // 0: apps, 1: cli (слева от поиска) | 2: kaomoji, 3: emoji, 4: symbols (справа от поиска)
    readonly property var tabNames: ["apps", "cli", "kaomoji", "emoji", "symbols"]
    readonly property var leftTabs: [0, 1]
    readonly property var rightTabs: [2, 3, 4]
    readonly property var charmLists: [CharmsData.KAOMOJI, CharmsData.EMOJI, CharmsData.SYMBOLS]

    readonly property bool isCharmTab: activeTab >= 2
    readonly property int charmCols: activeTab === 2 ? 2 : 8

    property color cBgBase: "#11131A"
    property color cBgCard: "#181B24"
    property color cBgElevated: "#222634"
    property color cAccent: "#CBA6F7"
    property color cSecondary: "#89B4FA"
    property color cText: "#CDD6F4"
    property color cSubtext: "#9399B2"
    property color cBorder: "#2E3244"

    readonly property string normQuery: searchQuery.trim().toLowerCase().replace(/ё/g, "е")

    readonly property var filteredApps: {
        if (isCharmTab) return [];
        let q = searchQuery.trim().toLowerCase();
        let out = [];
        for (let i = 0; i < allApps.length; i++) {
            let app = allApps[i];
            if (activeTab === 0 && app.terminal) continue;
            if (activeTab === 1 && !app.terminal) continue;
            if (q !== "" &&
                app.name.toLowerCase().indexOf(q) === -1 &&
                app.exec.toLowerCase().indexOf(q) === -1 &&
                app.comment.toLowerCase().indexOf(q) === -1) {
                continue;
            }
            out.push(app);
        }
        return out;
    }

    readonly property var filteredCharms: {
        if (!isCharmTab) return [];
        let list = charmLists[activeTab - 2];
        if (normQuery === "") return list;
        return list.filter(function(item) {
            return item[1].indexOf(normQuery) !== -1 ||
                   item[0].toLowerCase().indexOf(normQuery) !== -1;
        });
    }

    readonly property var curApp: (!isCharmTab && filteredApps.length > 0 && appSel >= 0 && appSel < filteredApps.length)
                                  ? filteredApps[appSel]
                                  : null

    readonly property var curCharm: (isCharmTab && filteredCharms.length > 0 && charmSel >= 0 && charmSel < filteredCharms.length)
                                    ? filteredCharms[charmSel]
                                    : null

    onSearchQueryChanged: {
        appSel = 0;
        charmSel = 0;
        resetScrolls();
    }

    onActiveTabChanged: {
        appSel = 0;
        charmSel = 0;
        resetScrolls();
    }

    onAppSelChanged: {
        if (isCharmTab || filteredApps.length === 0) return;
        if (appViewMode === "list" && typeof centeredList !== "undefined" && centeredList) {
            if (centeredList.currentIndex !== appSel) centeredList.currentIndex = appSel;
        } else if (appViewMode === "cards" && typeof appGrid !== "undefined" && appGrid) {
            appGrid.positionViewAtIndex(appSel, GridView.Contain);
        } else if (appViewMode === "flow" && typeof coverFlow !== "undefined" && coverFlow) {
            if (coverFlow.currentIndex !== appSel) coverFlow.currentIndex = appSel;
        }
    }

    onCharmSelChanged: {
        if (isCharmTab && typeof charmGrids !== "undefined" && charmGrids) {
            let g = charmGrids.itemAt(activeTab - 2);
            if (g && filteredCharms.length > 0) {
                g.positionViewAtIndex(charmSel, GridView.Contain);
            }
        }
    }

    Component.onCompleted: {
        stateFile.reload();
        colorsFile.reload();
        scanAppsProc.running = true;
    }

    function setAppViewMode(mode) {
        if (mode !== "list" && mode !== "cards" && mode !== "flow") return;
        root.appViewMode = mode;
        let payload = JSON.stringify({ appViewMode: mode });
        try {
            stateFile.setText(payload);
        } catch (e) {}
        Quickshell.execDetached([
            "sh", "-c",
            "printf '%s' \"$1\" > \"$HOME/.config/quickshell/components/Launcher/launcher_state.json\"",
            "sh", payload
        ]);
    }

    function cycleAppViewMode() {
        if (appViewMode === "list") setAppViewMode("cards");
        else if (appViewMode === "cards") setAppViewMode("flow");
        else setAppViewMode("list");
    }

    function resetScrolls() {
        if (!isCharmTab) {
            if (typeof centeredList !== "undefined" && centeredList) centeredList.currentIndex = 0;
            if (typeof appGrid !== "undefined" && appGrid) appGrid.positionViewAtBeginning();
            if (typeof coverFlow !== "undefined" && coverFlow) coverFlow.currentIndex = 0;
        } else if (typeof charmGrids !== "undefined" && charmGrids) {
            let g = charmGrids.itemAt(activeTab - 2);
            if (g) g.positionViewAtBeginning();
        }
    }

    function moveAppSelection(delta) {
        if (filteredApps.length === 0) return;
        if (appViewMode === "list" && typeof centeredList !== "undefined" && centeredList) {
            if (delta < 0) centeredList.decrementCurrentIndex();
            else centeredList.incrementCurrentIndex();
            return;
        }
        if (appViewMode === "flow" && typeof coverFlow !== "undefined" && coverFlow) {
            if (delta < 0) coverFlow.decrementCurrentIndex();
            else coverFlow.incrementCurrentIndex();
            return;
        }
        appSel = Math.max(0, Math.min(filteredApps.length - 1, appSel + delta));
    }

    function moveCharmSelection(delta) {
        if (filteredCharms.length === 0) return;
        charmSel = Math.max(0, Math.min(filteredCharms.length - 1, charmSel + delta));
    }

    function launchApp(app) {
        if (!app || !app.exec) return;
        if (app.terminal) {
            Quickshell.execDetached(["kitty", "-e", "sh", "-c", app.exec]);
        } else {
            Quickshell.execDetached(["sh", "-c", app.exec]);
        }
        Qt.quit();
    }

    function copyCharm(item) {
        if (!item) return;
        Quickshell.execDetached(["wl-copy", "--", item[0]]);
        Qt.quit();
    }

    FileView {
        id: stateFile
        path: Quickshell.env("HOME") + "/.config/quickshell/components/Launcher/launcher_state.json"
        onLoaded: {
            try {
                let d = JSON.parse(text().trim() || "{}");
                if (d.appViewMode === "list" || d.appViewMode === "cards" || d.appViewMode === "flow") {
                    root.appViewMode = d.appViewMode;
                }
            } catch (e) {}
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

    Process {
        id: scanAppsProc
        command: [
            "python3", "-c",
            "import configparser, json, pathlib, re\n" +
            "dirs = [\n" +
            "    pathlib.Path.home() / '.local/share/applications',\n" +
            "    pathlib.Path('/usr/share/applications'),\n" +
            "    pathlib.Path('/usr/local/share/applications'),\n" +
            "    pathlib.Path.home() / '.local/share/flatpak/exports/share/applications',\n" +
            "    pathlib.Path('/var/lib/flatpak/exports/share/applications'),\n" +
            "]\n" +
            "seen = {}\n" +
            "for d in dirs:\n" +
            "    if not d.exists(): continue\n" +
            "    for f in d.rglob('*.desktop'):\n" +
            "        if f.name in seen: continue\n" +
            "        cp = configparser.ConfigParser(interpolation=None, strict=False)\n" +
            "        try: cp.read(f, encoding='utf-8')\n" +
            "        except Exception: continue\n" +
            "        if 'Desktop Entry' not in cp: continue\n" +
            "        de = cp['Desktop Entry']\n" +
            "        if de.get('Type', '') != 'Application': continue\n" +
            "        if de.get('NoDisplay', '').lower() == 'true' or de.get('Hidden', '').lower() == 'true': continue\n" +
            "        name = de.get('Name', '').strip()\n" +
            "        raw_exec = de.get('Exec', '').strip()\n" +
            "        if not name or not raw_exec: continue\n" +
            "        clean_exec = re.sub(r'\\s+%[a-zA-Z]', '', raw_exec).strip()\n" +
            "        seen[f.name] = {\n" +
            "            'name': name,\n" +
            "            'exec': clean_exec,\n" +
            "            'icon': de.get('Icon', '').strip(),\n" +
            "            'comment': de.get('GenericName', de.get('Comment', '')).strip(),\n" +
            "            'terminal': de.get('Terminal', '').lower() == 'true'\n" +
            "        }\n" +
            "apps = sorted(seen.values(), key=lambda x: x['name'].lower())\n" +
            "print(json.dumps(apps, ensure_ascii=False))"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.allApps = JSON.parse(text.trim() || "[]");
                } catch (e) {
                    root.allApps = [];
                }
            }
        }
    }

    PanelWindow {
        id: launcherWin
        visible: true
        WlrLayershell.namespace: "quickshell-launcher"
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

            // Верхний поиск в виде полоски как тетрадка в линейку
            Item {
                id: topBar
                anchors.top: parent.top
                anchors.topMargin: 32
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.min(parent.width - 48, 1140)
                height: 48
                z: 200

                MouseArea { anchors.fill: parent }

                RowLayout {
                    anchors.fill: parent
                    anchors.bottomMargin: 8
                    spacing: 12

                    // APPS и CLI слева от поиска
                    Row {
                        spacing: 4
                        Repeater {
                            model: root.leftTabs
                            Item {
                                required property int modelData
                                readonly property int tabIdx: modelData
                                readonly property bool active: root.activeTab === tabIdx
                                width: leftChipLbl.implicitWidth + 18
                                height: 30

                                Rectangle {
                                    anchors.fill: parent
                                    radius: 15
                                    color: parent.active ? root.cAccent : "transparent"
                                    border.width: parent.active ? 0 : 1
                                    border.color: parent.active ? "transparent" : Qt.alpha(root.cBorder, 0.5)
                                }

                                Text {
                                    id: leftChipLbl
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

                    // Вертикальная черта полей тетради
                    Rectangle {
                        width: 1
                        height: 22
                        color: root.cSecondary
                        opacity: 0.5
                    }

                    Text {
                        text: root.isCharmTab ? "󰞅" : "󰀻"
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
                            text: root.isCharmTab ? "Search charms (ru/en)..." : "Search applications..."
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
                                if (!root.isCharmTab) root.cycleAppViewMode();
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                if (root.isCharmTab) {
                                    if (root.curCharm) root.copyCharm(root.curCharm);
                                } else {
                                    if (root.curApp) root.launchApp(root.curApp);
                                }
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Tab) {
                                root.activeTab = (root.activeTab + 1) % root.tabNames.length;
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Backtab) {
                                root.activeTab = (root.activeTab + root.tabNames.length - 1) % root.tabNames.length;
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Up) {
                                if (root.isCharmTab) root.moveCharmSelection(-root.charmCols);
                                else if (root.appViewMode === "cards") root.moveAppSelection(-4);
                                else root.moveAppSelection(-1);
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Down) {
                                if (root.isCharmTab) root.moveCharmSelection(root.charmCols);
                                else if (root.appViewMode === "cards") root.moveAppSelection(4);
                                else root.moveAppSelection(1);
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Left) {
                                if (root.isCharmTab) {
                                    root.moveCharmSelection(-1);
                                    event.accepted = true;
                                } else if (root.appViewMode === "cards" || root.appViewMode === "flow") {
                                    root.moveAppSelection(-1);
                                    event.accepted = true;
                                }
                            } else if (event.key === Qt.Key_Right) {
                                if (root.isCharmTab) {
                                    root.moveCharmSelection(1);
                                    event.accepted = true;
                                } else if (root.appViewMode === "cards" || root.appViewMode === "flow") {
                                    root.moveAppSelection(1);
                                    event.accepted = true;
                                }
                            }
                        }
                    }

                    // KAOMOJI, EMOJI, SYMBOLS справа от поиска
                    Row {
                        spacing: 4
                        Repeater {
                            model: root.rightTabs
                            Item {
                                required property int modelData
                                readonly property int tabIdx: modelData
                                readonly property bool active: root.activeTab === tabIdx
                                width: rightChipLbl.implicitWidth + 18
                                height: 30

                                Rectangle {
                                    anchors.fill: parent
                                    radius: 15
                                    color: parent.active ? root.cAccent : "transparent"
                                    border.width: parent.active ? 0 : 1
                                    border.color: parent.active ? "transparent" : Qt.alpha(root.cBorder, 0.5)
                                }

                                Text {
                                    id: rightChipLbl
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

                // Нижняя линия разметки («тетрадка в линейку»)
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
            // КОНТЕЙНЕР ПРИЛОЖЕНИЙ (APPS и CLI) С 3 ПЕРЕКЛЮЧАЕМЫМИ РЕЖИМАМИ
            // =========================================================================
            ColumnLayout {
                anchors.top: topBar.bottom
                anchors.topMargin: 16
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 28
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.min(parent.width - 48, 1140)
                spacing: 14
                visible: !root.isCharmTab

                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    // -----------------------------------------------------------------
                    // ВАРИАНТ 1: Бесконечный центрированный поток на всю высоту рамки
                    // -----------------------------------------------------------------
                    Rectangle {
                        anchors.fill: parent
                        visible: root.appViewMode === "list"
                        radius: 26
                        color: Qt.alpha(root.cBgCard, 0.22)
                        border.width: 1
                        border.color: Qt.alpha(root.cBorder, 0.85)
                        clip: true

                        PathView {
                            id: centeredList
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            anchors.topMargin: 4
                            anchors.bottomMargin: 4
                            clip: true
                            visible: root.filteredApps.length > 0
                            model: root.filteredApps
                            currentIndex: root.appSel
                            onCurrentIndexChanged: {
                                if (root.appViewMode === "list" && currentIndex >= 0 && root.appSel !== currentIndex) {
                                    root.appSel = currentIndex;
                                }
                            }

                            readonly property real rowPitch: 64
                            readonly property int targetSlots: Math.max(5, Math.ceil((height + rowPitch) / rowPitch) + 1)
                            readonly property int visibleSlots: Math.min(Math.max(1, root.filteredApps.length), targetSlots)
                            readonly property real halfSpan: (visibleSlots * rowPitch) / 2.0

                            pathItemCount: visibleSlots
                            preferredHighlightBegin: 0.5
                            preferredHighlightEnd: 0.5
                            highlightRangeMode: PathView.StrictlyEnforceRange
                            highlightMoveDuration: 240
                            dragMargin: 120

                            WheelHandler {
                                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                                property real accum: 0
                                onWheel: function(event) {
                                    accum += event.angleDelta.y;
                                    while (accum >= 90) {
                                        centeredList.decrementCurrentIndex();
                                        accum -= 90;
                                    }
                                    while (accum <= -90) {
                                        centeredList.incrementCurrentIndex();
                                        accum += 90;
                                    }
                                    event.accepted = true;
                                }
                            }

                            path: Path {
                                startX: centeredList.width / 2
                                startY: centeredList.height / 2 - centeredList.halfSpan

                                PathAttribute { name: "rowScale"; value: 0.94 }
                                PathAttribute { name: "rowOpacity"; value: 0.34 }
                                PathAttribute { name: "rowZ"; value: 1 }

                                PathLine {
                                    x: centeredList.width / 2
                                    y: centeredList.height / 2
                                }

                                PathAttribute { name: "rowScale"; value: 1.0 }
                                PathAttribute { name: "rowOpacity"; value: 1.0 }
                                PathAttribute { name: "rowZ"; value: 100 }

                                PathLine {
                                    x: centeredList.width / 2
                                    y: centeredList.height / 2 + centeredList.halfSpan
                                }

                                PathAttribute { name: "rowScale"; value: 0.94 }
                                PathAttribute { name: "rowOpacity"; value: 0.34 }
                                PathAttribute { name: "rowZ"; value: 1 }
                            }

                            delegate: Item {
                                id: centerRow
                                required property var modelData
                                required property int index

                                readonly property bool isSel: PathView.isCurrentItem
                                readonly property real vScale: PathView.rowScale !== undefined ? PathView.rowScale : 1.0
                                readonly property real vOpacity: PathView.rowOpacity !== undefined ? PathView.rowOpacity : 1.0
                                readonly property real vZ: PathView.rowZ !== undefined ? PathView.rowZ : 1.0

                                width: centeredList.width
                                height: 60
                                scale: vScale
                                opacity: vOpacity
                                z: vZ

                                // Прозрачная закруглённая карточка-фокус по центру с акцентным бордером
                                Rectangle {
                                    anchors.fill: parent
                                    radius: 18
                                    color: centerRow.isSel ? Qt.alpha(root.cBgElevated, 0.38) : "transparent"
                                    border.width: centerRow.isSel ? 1.5 : 0
                                    border.color: centerRow.isSel ? root.cAccent : "transparent"
                                }

                                // Тонкая разделительная линейка у неактивных строк
                                Rectangle {
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.leftMargin: 18
                                    anchors.rightMargin: 18
                                    anchors.bottom: parent.bottom
                                    height: 1
                                    color: root.cBorder
                                    opacity: centerRow.isSel ? 0.0 : 0.35
                                }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 20
                                    anchors.rightMargin: 20
                                    spacing: 14

                                    Text {
                                        Layout.preferredWidth: 28
                                        text: (centerRow.index + 1 < 10 ? "0" : "") + (centerRow.index + 1)
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 11
                                        color: centerRow.isSel ? root.cAccent : root.cSubtext
                                    }

                                    Item {
                                        Layout.preferredWidth: 32
                                        Layout.preferredHeight: 32

                                        Image {
                                            id: cRowIcon
                                            anchors.fill: parent
                                            source: {
                                                let ic = centerRow.modelData.icon;
                                                if (!ic) return "";
                                                if (ic.startsWith("/")) return "file://" + ic;
                                                return "image://icon/" + ic;
                                            }
                                            sourceSize: Qt.size(36, 36)
                                            fillMode: Image.PreserveAspectFit
                                            asynchronous: true
                                        }

                                        Text {
                                            anchors.centerIn: parent
                                            visible: cRowIcon.status !== Image.Ready
                                            text: centerRow.modelData.terminal ? "" : "󰣆"
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 21
                                            color: centerRow.isSel ? root.cAccent : root.cSecondary
                                        }
                                    }

                                    Text {
                                        text: centerRow.modelData.name
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: centerRow.isSel ? 15 : 14
                                        font.bold: centerRow.isSel
                                        color: centerRow.isSel ? root.cText : root.cSubtext
                                        elide: Text.ElideRight
                                        Layout.maximumWidth: 360
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: centerRow.modelData.comment !== "" ? ("— " + centerRow.modelData.comment) : ""
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 12
                                        color: root.cSubtext
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        Layout.maximumWidth: 280
                                        text: "$ " + centerRow.modelData.exec
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 11
                                        color: centerRow.isSel ? root.cAccent : root.cSubtext
                                        elide: Text.ElideRight
                                    }

                                    Rectangle {
                                        width: rowBadge.implicitWidth + 14
                                        height: 22
                                        radius: 11
                                        color: centerRow.isSel ? Qt.alpha(root.cBgBase, 0.4) : "transparent"
                                        border.width: centerRow.isSel ? 1 : 0
                                        border.color: Qt.alpha(root.cAccent, 0.45)

                                        Text {
                                            id: rowBadge
                                            anchors.centerIn: parent
                                            text: centerRow.modelData.terminal ? "CLI" : "GUI"
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 10
                                            font.bold: true
                                            color: centerRow.isSel ? root.cAccent : root.cSubtext
                                        }
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (centerRow.isSel) {
                                            root.launchApp(centerRow.modelData);
                                        } else {
                                            centeredList.currentIndex = centerRow.index;
                                            searchInput.forceActiveFocus();
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // -----------------------------------------------------------------
                    // ВАРИАНТ 2: Возврат закруглённых карточек (прозрачный фон + бордер)
                    // -----------------------------------------------------------------
                    RowLayout {
                        anchors.fill: parent
                        visible: root.appViewMode === "cards"
                        spacing: 20

                        GridView {
                            id: appGrid
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            clip: true
                            cellWidth: Math.max(1, Math.floor(width / 4))
                            cellHeight: 108
                            model: root.filteredApps
                            boundsBehavior: Flickable.StopAtBounds

                            delegate: Item {
                                id: appCardCell
                                required property var modelData
                                required property int index
                                readonly property bool isSel: index === root.appSel

                                width: appGrid.cellWidth
                                height: appGrid.cellHeight

                                Rectangle {
                                    anchors.fill: parent
                                    anchors.margins: 5
                                    radius: 22
                                    color: appCardCell.isSel ? Qt.alpha(root.cBgElevated, 0.38) : Qt.alpha(root.cBgCard, 0.22)
                                    border.width: appCardCell.isSel ? 2 : 1
                                    border.color: appCardCell.isSel ? root.cAccent : Qt.alpha(root.cBorder, 0.85)
                                    scale: appCardCell.isSel ? 1.03 : 1.0

                                    Behavior on scale {
                                        NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
                                    }

                                    ColumnLayout {
                                        anchors.fill: parent
                                        anchors.margins: 10
                                        spacing: 6

                                        Item {
                                            Layout.alignment: Qt.AlignHCenter
                                            Layout.preferredWidth: 42
                                            Layout.preferredHeight: 42

                                            Image {
                                                id: gridIcon
                                                anchors.fill: parent
                                                source: {
                                                    let ic = appCardCell.modelData.icon;
                                                    if (!ic) return "";
                                                    if (ic.startsWith("/")) return "file://" + ic;
                                                    return "image://icon/" + ic;
                                                }
                                                sourceSize: Qt.size(48, 48)
                                                fillMode: Image.PreserveAspectFit
                                                asynchronous: true
                                            }

                                            Text {
                                                anchors.centerIn: parent
                                                visible: gridIcon.status !== Image.Ready
                                                text: appCardCell.modelData.terminal ? "" : "󰣆"
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: 26
                                                color: appCardCell.isSel ? root.cAccent : root.cSecondary
                                            }
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            horizontalAlignment: Text.AlignHCenter
                                            text: appCardCell.modelData.name
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 11
                                            font.bold: appCardCell.isSel
                                            color: appCardCell.isSel ? root.cAccent : root.cText
                                            elide: Text.ElideRight
                                        }
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onEntered: root.appSel = index
                                        onClicked: {
                                            if (appCardCell.isSel) root.launchApp(appCardCell.modelData);
                                            else root.appSel = index;
                                            searchInput.forceActiveFocus();
                                        }
                                    }
                                }
                            }
                        }

                        // Правая закруглённая карточка предпросмотра
                        Rectangle {
                            Layout.preferredWidth: 320
                            Layout.fillHeight: true
                            radius: 28
                            color: Qt.alpha(root.cBgCard, 0.22)
                            border.width: 1
                            border.color: Qt.alpha(root.cBorder, 0.85)

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 24
                                spacing: 14
                                visible: root.curApp !== null

                                RowLayout {
                                    Layout.fillWidth: true

                                    Text {
                                        text: (root.appSel + 1) + " / " + root.filteredApps.length
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 11
                                        color: root.cSubtext
                                    }

                                    Item { Layout.fillWidth: true }

                                    Rectangle {
                                        width: appTypeTxt.implicitWidth + 16
                                        height: 24
                                        radius: 12
                                        color: Qt.alpha(root.cBgElevated, 0.35)
                                        border.width: 1
                                        border.color: Qt.alpha(root.cBorder, 0.7)

                                        Text {
                                            id: appTypeTxt
                                            anchors.centerIn: parent
                                            text: (root.curApp && root.curApp.terminal) ? "TERMINAL" : "GUI APP"
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 10
                                            font.bold: true
                                            color: (root.curApp && root.curApp.terminal) ? root.cSecondary : root.cAccent
                                        }
                                    }
                                }

                                Item { Layout.fillHeight: true }

                                Item {
                                    Layout.alignment: Qt.AlignHCenter
                                    Layout.preferredWidth: 96
                                    Layout.preferredHeight: 96

                                    Image {
                                        id: heroAppIcon
                                        anchors.fill: parent
                                        source: {
                                            let ic = (root.curApp && root.curApp.icon) ? root.curApp.icon : "";
                                            if (!ic) return "";
                                            if (ic.startsWith("/")) return "file://" + ic;
                                            return "image://icon/" + ic;
                                        }
                                        sourceSize: Qt.size(96, 96)
                                        fillMode: Image.PreserveAspectFit
                                    }

                                    Text {
                                        anchors.centerIn: parent
                                        visible: heroAppIcon.status !== Image.Ready
                                        text: (root.curApp && root.curApp.terminal) ? "" : "󰣆"
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 64
                                        color: root.cAccent
                                    }
                                }

                                Text {
                                    Layout.fillWidth: true
                                    horizontalAlignment: Text.AlignHCenter
                                    text: root.curApp ? root.curApp.name : ""
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 18
                                    font.bold: true
                                    color: root.cText
                                    wrapMode: Text.WordWrap
                                    maximumLineCount: 2
                                    elide: Text.ElideRight
                                }

                                Text {
                                    Layout.fillWidth: true
                                    horizontalAlignment: Text.AlignHCenter
                                    text: (root.curApp && root.curApp.comment) ? root.curApp.comment : "No description provided"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 12
                                    color: root.cSubtext
                                    wrapMode: Text.WordWrap
                                    maximumLineCount: 3
                                    elide: Text.ElideRight
                                }

                                Item { Layout.fillHeight: true }

                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 38
                                    radius: 14
                                    color: Qt.alpha(root.cBgElevated, 0.35)
                                    border.width: 1
                                    border.color: Qt.alpha(root.cBorder, 0.7)

                                    Text {
                                        anchors.fill: parent
                                        anchors.leftMargin: 12
                                        anchors.rightMargin: 12
                                        verticalAlignment: Text.AlignVCenter
                                        text: "$ " + (root.curApp ? root.curApp.exec : "")
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 11
                                        color: root.cSubtext
                                        elide: Text.ElideRight
                                    }
                                }
                            }
                        }
                    }

                    // -----------------------------------------------------------------
                    // ВАРИАНТ 3: 3D Cover-Flow Carousel (прозрачный фон + бордер)
                    // -----------------------------------------------------------------
                    PathView {
                        id: coverFlow
                        anchors.fill: parent
                        visible: root.appViewMode === "flow"
                        model: root.filteredApps
                        currentIndex: root.appSel
                        onCurrentIndexChanged: {
                            if (root.appViewMode === "flow" && currentIndex >= 0 && root.appSel !== currentIndex) {
                                root.appSel = currentIndex;
                            }
                        }
                        pathItemCount: 9
                        preferredHighlightBegin: 0.5
                        preferredHighlightEnd: 0.5
                        highlightRangeMode: PathView.StrictlyEnforceRange
                        highlightMoveDuration: 240
                        dragMargin: 120

                        WheelHandler {
                            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                            property real accum: 0
                            onWheel: function(event) {
                                let delta = Math.abs(event.angleDelta.x) > Math.abs(event.angleDelta.y)
                                            ? event.angleDelta.x : event.angleDelta.y;
                                accum += delta;
                                while (accum >= 100) {
                                    coverFlow.decrementCurrentIndex();
                                    accum -= 100;
                                }
                                while (accum <= -100) {
                                    coverFlow.incrementCurrentIndex();
                                    accum += 100;
                                }
                                event.accepted = true;
                            }
                        }

                        path: Path {
                            startX: -40
                            startY: coverFlow.height / 2

                            PathAttribute { name: "itemScale"; value: 0.58 }
                            PathAttribute { name: "itemAngle"; value: 54 }
                            PathAttribute { name: "itemOpacity"; value: 0.35 }
                            PathAttribute { name: "itemZ"; value: 1 }

                            PathLine {
                                x: coverFlow.width / 2
                                y: coverFlow.height / 2
                            }

                            PathAttribute { name: "itemScale"; value: 1.06 }
                            PathAttribute { name: "itemAngle"; value: 0 }
                            PathAttribute { name: "itemOpacity"; value: 1.0 }
                            PathAttribute { name: "itemZ"; value: 100 }

                            PathLine {
                                x: coverFlow.width + 40
                                y: coverFlow.height / 2
                            }

                            PathAttribute { name: "itemScale"; value: 0.58 }
                            PathAttribute { name: "itemAngle"; value: -54 }
                            PathAttribute { name: "itemOpacity"; value: 0.35 }
                            PathAttribute { name: "itemZ"; value: 1 }
                        }

                        delegate: Item {
                            id: flowCardWrap
                            required property var modelData
                            required property int index

                            readonly property bool isCenter: PathView.isCurrentItem
                            readonly property real vScale: PathView.itemScale !== undefined ? PathView.itemScale : 1.0
                            readonly property real vAngle: PathView.itemAngle !== undefined ? PathView.itemAngle : 0.0
                            readonly property real vOpacity: PathView.itemOpacity !== undefined ? PathView.itemOpacity : 1.0
                            readonly property real vZ: PathView.itemZ !== undefined ? PathView.itemZ : 1.0

                            width: 240
                            height: 296
                            scale: vScale
                            opacity: vOpacity
                            z: vZ

                            transform: Rotation {
                                origin.x: flowCardWrap.width / 2
                                origin.y: flowCardWrap.height / 2
                                axis { x: 0; y: 1; z: 0 }
                                angle: flowCardWrap.vAngle
                            }

                            Rectangle {
                                anchors.fill: parent
                                radius: 30
                                color: flowCardWrap.isCenter ? Qt.alpha(root.cBgElevated, 0.42) : Qt.alpha(root.cBgCard, 0.24)
                                border.width: flowCardWrap.isCenter ? 2 : 1
                                border.color: flowCardWrap.isCenter ? root.cAccent : Qt.alpha(root.cBorder, 0.85)

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.margins: 20
                                    spacing: 12

                                    Rectangle {
                                        Layout.alignment: Qt.AlignHCenter
                                        width: flowBadge.implicitWidth + 16
                                        height: 22
                                        radius: 11
                                        color: Qt.alpha(root.cBgBase, 0.35)
                                        border.width: 1
                                        border.color: Qt.alpha(root.cBorder, 0.7)

                                        Text {
                                            id: flowBadge
                                            anchors.centerIn: parent
                                            text: flowCardWrap.modelData.terminal ? "TERMINAL" : "GUI APP"
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 9
                                            font.bold: true
                                            color: flowCardWrap.isCenter ? root.cAccent : root.cSubtext
                                        }
                                    }

                                    Item { Layout.fillHeight: true }

                                    Item {
                                        Layout.alignment: Qt.AlignHCenter
                                        Layout.preferredWidth: 96
                                        Layout.preferredHeight: 96

                                        Image {
                                            id: flowIcon
                                            anchors.fill: parent
                                            source: {
                                                let ic = flowCardWrap.modelData.icon;
                                                if (!ic) return "";
                                                if (ic.startsWith("/")) return "file://" + ic;
                                                return "image://icon/" + ic;
                                            }
                                            sourceSize: Qt.size(96, 96)
                                            fillMode: Image.PreserveAspectFit
                                            asynchronous: true
                                        }

                                        Text {
                                            anchors.centerIn: parent
                                            visible: flowIcon.status !== Image.Ready
                                            text: flowCardWrap.modelData.terminal ? "" : "󰣆"
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 64
                                            color: flowCardWrap.isCenter ? root.cAccent : root.cSecondary
                                        }
                                    }

                                    Item { Layout.fillHeight: true }

                                    Text {
                                        Layout.fillWidth: true
                                        horizontalAlignment: Text.AlignHCenter
                                        text: flowCardWrap.modelData.name
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 15
                                        font.bold: flowCardWrap.isCenter
                                        color: flowCardWrap.isCenter ? root.cText : root.cSubtext
                                        wrapMode: Text.WordWrap
                                        maximumLineCount: 2
                                        elide: Text.ElideRight
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (flowCardWrap.isCenter) {
                                            root.launchApp(flowCardWrap.modelData);
                                        } else {
                                            coverFlow.currentIndex = flowCardWrap.index;
                                            searchInput.forceActiveFocus();
                                        }
                                    }
                                }
                            }
                        }
                    }

                    Text {
                        anchors.centerIn: parent
                        visible: root.filteredApps.length === 0
                        text: root.allApps.length === 0 ? "Scanning .desktop entries..." : "No matches"
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 14
                        color: root.cSubtext
                    }
                }

                // Нижняя строка подсказок + переключатель видов (LIST / CARDS / FLOW) + счётчик
                RowLayout {
                    Layout.fillWidth: true

                    Row {
                        spacing: 20
                        Repeater {
                            model: ["↑↓ select", "↵ launch", "tab section", "alt+v view", "esc close"]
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

                    Row {
                        spacing: 4
                        Repeater {
                            model: ["list", "cards", "flow"]
                            Rectangle {
                                required property string modelData
                                readonly property bool active: root.appViewMode === modelData
                                width: modeLbl.implicitWidth + 16
                                height: 24
                                radius: 12
                                color: active ? root.cAccent : Qt.alpha(root.cBgCard, 0.25)
                                border.width: active ? 0 : 1
                                border.color: Qt.alpha(root.cBorder, 0.85)

                                Text {
                                    id: modeLbl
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
                                        root.setAppViewMode(parent.modelData);
                                        searchInput.forceActiveFocus();
                                    }
                                }
                            }
                        }
                    }

                    Text {
                        Layout.leftMargin: 16
                        visible: root.filteredApps.length > 0
                        text: (root.appSel + 1) + " / " + root.filteredApps.length
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 11
                        color: root.cSubtext
                    }
                }
            }

            // =========================================================================
            // РЕЖИМ ДЛЯ KAOMOJI / EMOJI / SYMBOLS (прозрачный фон + бордер)
            // =========================================================================
            ColumnLayout {
                anchors.top: topBar.bottom
                anchors.topMargin: 20
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 28
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.min(parent.width - 48, 1140)
                spacing: 18
                visible: root.isCharmTab

                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 20

                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        Repeater {
                            id: charmGrids
                            model: 3

                            GridView {
                                id: cGrid
                                required property int index
                                readonly property int cCols: index === 0 ? 2 : 8
                                anchors.fill: parent
                                visible: root.activeTab === (index + 2)
                                clip: true
                                cellWidth: Math.max(1, Math.floor(width / cCols))
                                cellHeight: index === 0 ? 64 : cellWidth
                                model: (root.normQuery !== "" && root.activeTab === (index + 2))
                                       ? root.filteredCharms
                                       : root.charmLists[index]
                                boundsBehavior: Flickable.StopAtBounds

                                delegate: Item {
                                    id: cCell
                                    required property var modelData
                                    required property int index
                                    readonly property bool isSel: index === root.charmSel

                                    width: cGrid.cellWidth
                                    height: cGrid.cellHeight

                                    Rectangle {
                                        anchors.fill: parent
                                        anchors.margins: 4
                                        radius: cGrid.index === 0 ? 20 : Math.min(width, height) / 2
                                        color: cCell.isSel ? Qt.alpha(root.cBgElevated, 0.38) : Qt.alpha(root.cBgCard, 0.22)
                                        border.width: cCell.isSel ? 2 : 1
                                        border.color: cCell.isSel ? root.cAccent : Qt.alpha(root.cBorder, 0.85)

                                        Text {
                                            anchors.fill: parent
                                            anchors.margins: 8
                                            text: cCell.modelData[0]
                                            textFormat: Text.PlainText
                                            horizontalAlignment: Text.AlignHCenter
                                            verticalAlignment: Text.AlignVCenter
                                            fontSizeMode: (cGrid.index === 0 || cCell.modelData[0].indexOf("\u200d") !== -1)
                                                          ? Text.Fit : Text.FixedSize
                                            minimumPixelSize: 8
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: cGrid.index === 0 ? 17 : 26
                                            color: cCell.isSel ? root.cAccent : root.cText
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onEntered: root.charmSel = index
                                            onClicked: {
                                                if (cCell.isSel) root.copyCharm(cCell.modelData);
                                                else root.charmSel = index;
                                                searchInput.forceActiveFocus();
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: root.filteredCharms.length === 0
                            text: "No matches"
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 14
                            color: root.cSubtext
                        }
                    }

                    Rectangle {
                        Layout.preferredWidth: 320
                        Layout.fillHeight: true
                        radius: 28
                        color: Qt.alpha(root.cBgCard, 0.22)
                        border.width: 1
                        border.color: Qt.alpha(root.cBorder, 0.85)

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 24
                            spacing: 14
                            visible: root.curCharm !== null

                            RowLayout {
                                Layout.fillWidth: true

                                Text {
                                    text: (root.charmSel + 1) + " / " + root.filteredCharms.length
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 11
                                    color: root.cSubtext
                                }

                                Item { Layout.fillWidth: true }

                                Rectangle {
                                    width: charmBadge.implicitWidth + 16
                                    height: 24
                                    radius: 12
                                    color: Qt.alpha(root.cBgElevated, 0.35)
                                    border.width: 1
                                    border.color: Qt.alpha(root.cBorder, 0.7)

                                    Text {
                                        id: charmBadge
                                        anchors.centerIn: parent
                                        text: root.tabNames[root.activeTab].toUpperCase()
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 10
                                        font.bold: true
                                        color: root.cAccent
                                    }
                                }
                            }

                            Item {
                                Layout.fillWidth: true
                                Layout.fillHeight: true

                                Text {
                                    anchors.fill: parent
                                    anchors.margins: 8
                                    text: root.curCharm ? root.curCharm[0] : ""
                                    textFormat: Text.PlainText
                                    horizontalAlignment: Text.AlignHCenter
                                    verticalAlignment: Text.AlignVCenter
                                    fontSizeMode: Text.Fit
                                    minimumPixelSize: 12
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 110
                                    color: root.cText
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignHCenter
                                text: (root.curCharm && root.curCharm[1] !== "") ? root.curCharm[1] : "Unicode symbol"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 11
                                color: root.cSubtext
                                wrapMode: Text.WordWrap
                                maximumLineCount: 3
                                elide: Text.ElideRight
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 38
                                radius: 14
                                color: Qt.alpha(root.cBgElevated, 0.35)
                                border.width: 1
                                border.color: Qt.alpha(root.cBorder, 0.7)

                                Text {
                                    anchors.fill: parent
                                    anchors.leftMargin: 12
                                    anchors.rightMargin: 12
                                    verticalAlignment: Text.AlignVCenter
                                    horizontalAlignment: Text.AlignHCenter
                                    text: "↵ wl-copy to clipboard"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 11
                                    color: root.cAccent
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: if (root.curCharm) root.copyCharm(root.curCharm)
                                }
                            }
                        }
                    }
                }

                Row {
                    Layout.alignment: Qt.AlignHCenter
                    spacing: 24
                    Repeater {
                        model: ["←↑↓→ select", "↵ copy", "tab section", "esc close"]
                        Text {
                            required property string modelData
                            text: modelData
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 11
                            color: root.cSubtext
                        }
                    }
                }
            }
        }
    }
}
