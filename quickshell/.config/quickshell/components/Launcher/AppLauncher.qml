import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

ShellRoot {
    id: root

    property var allApps: []
    property string searchQuery: ""
    property int selectedIdx: 0

    // Палитра с автоподхватом из matugen colors.json
    property color cBgBase: "#11131A"
    property color cBgCard: "#181B24"
    property color cBgElevated: "#222634"
    property color cAccent: "#CBA6F7"
    property color cSecondary: "#89B4FA"
    property color cText: "#CDD6F4"
    property color cSubtext: "#9399B2"
    property color cBorder: "#2E3244"

    readonly property var filteredApps: {
        let q = searchQuery.trim().toLowerCase();
        if (q === "") return allApps;
        return allApps.filter(app =>
            app.name.toLowerCase().indexOf(q) !== -1 ||
            app.exec.toLowerCase().indexOf(q) !== -1 ||
            app.comment.toLowerCase().indexOf(q) !== -1
        );
    }

    onFilteredAppsChanged: {
        selectedIdx = 0;
        if (appList) appList.positionViewAtBeginning();
    }

    Component.onCompleted: {
        colorsFile.reload();
        scanAppsProc.running = true;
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

    // Сканируем .desktop файлы системы, пользователя и Flatpak
    Process {
        id: scanAppsProc
        command: [
            "python3", "-c",
            "import configparser, json, os, pathlib, re\n" +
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
            "        try:\n" +
            "            cp.read(f, encoding='utf-8')\n" +
            "        except Exception:\n" +
            "            continue\n" +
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
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
        WlrLayershell.exclusionMode: ExclusionMode.Ignore

        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }

        color: "#A604060A"

        MouseArea {
            anchors.fill: parent
            onClicked: Qt.quit()
        }

        FocusScope {
            anchors.centerIn: parent
            width: Math.min(parent.width - 80, 560)
            height: Math.min(parent.height - 120, 540)
            focus: true

            Component.onCompleted: searchInput.forceActiveFocus()

            Rectangle {
                anchors.fill: parent
                radius: 22
                color: root.cBgBase
                border.width: 1
                border.color: root.cAccent

                MouseArea { anchors.fill: parent }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 18
                    spacing: 12

                    // --- ПОИСКОВАЯ СТРОКА ---
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 42
                        radius: 14
                        color: root.cBgCard
                        border.width: 1
                        border.color: root.cAccent

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 14
                            anchors.rightMargin: 14
                            spacing: 10

                            Text {
                                text: "󰀻"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 15
                                color: root.cAccent
                            }

                            TextInput {
                                id: searchInput
                                Layout.fillWidth: true
                                focus: true
                                text: root.searchQuery
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 13
                                color: root.cText
                                clip: true
                                onTextChanged: root.searchQuery = text

                                Text {
                                    anchors.fill: parent
                                    verticalAlignment: Text.AlignVCenter
                                    text: "Search applications..."
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 13
                                    color: root.cSubtext
                                    visible: searchInput.text === ""
                                }

                                Keys.onEscapePressed: {
                                    if (root.searchQuery !== "") root.searchQuery = "";
                                    else Qt.quit();
                                }
                                Keys.onReturnPressed: {
                                    if (root.filteredApps.length > 0) root.launchApp(root.filteredApps[root.selectedIdx]);
                                }
                                Keys.onEnterPressed: {
                                    if (root.filteredApps.length > 0) root.launchApp(root.filteredApps[root.selectedIdx]);
                                }
                                Keys.onDownPressed: {
                                    if (root.filteredApps.length > 0) {
                                        root.selectedIdx = Math.min(root.filteredApps.length - 1, root.selectedIdx + 1);
                                        appList.positionViewAtIndex(root.selectedIdx, ListView.Contain);
                                    }
                                }
                                Keys.onUpPressed: {
                                    if (root.filteredApps.length > 0) {
                                        root.selectedIdx = Math.max(0, root.selectedIdx - 1);
                                        appList.positionViewAtIndex(root.selectedIdx, ListView.Contain);
                                    }
                                }
                                Keys.onTabPressed: {
                                    if (root.filteredApps.length > 0) {
                                        root.selectedIdx = (root.selectedIdx + 1) % root.filteredApps.length;
                                        appList.positionViewAtIndex(root.selectedIdx, ListView.Contain);
                                    }
                                }
                            }

                            Rectangle {
                                Layout.preferredWidth: countTxt.implicitWidth + 12
                                Layout.preferredHeight: 22
                                radius: 11
                                color: root.cBgElevated

                                Text {
                                    id: countTxt
                                    anchors.centerIn: parent
                                    text: root.filteredApps.length
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 10
                                    font.bold: true
                                    color: root.cSubtext
                                }
                            }
                        }
                    }

                    // --- СПИСОК ПРИЛОЖЕНИЙ ---
                    ListView {
                        id: appList
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        spacing: 6
                        model: root.filteredApps
                        currentIndex: root.selectedIdx

                        Text {
                            anchors.centerIn: parent
                            visible: root.filteredApps.length === 0
                            text: root.allApps.length === 0 ? "Loading apps..." : "No applications found"
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 12
                            color: root.cSubtext
                        }

                        delegate: Rectangle {
                            id: appRow
                            required property var modelData
                            required property int index
                            readonly property bool isSel: index === root.selectedIdx

                            width: appList.width
                            height: 48
                            radius: 12
                            color: isSel ? root.cBgElevated : root.cBgCard
                            border.width: 1
                            border.color: isSel ? root.cAccent : root.cBorder

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 12
                                anchors.rightMargin: 14
                                spacing: 12

                                // Иконка приложения (из темы системы или fallback-глиф)
                                Item {
                                    Layout.preferredWidth: 28
                                    Layout.preferredHeight: 28

                                    Image {
                                        id: sysIcon
                                        anchors.fill: parent
                                        source: {
                                            let ic = appRow.modelData.icon;
                                            if (!ic) return "";
                                            if (ic.startsWith("/")) return "file://" + ic;
                                            return "image://icon/" + ic;
                                        }
                                        sourceSize: Qt.size(32, 32)
                                        fillMode: Image.PreserveAspectFit
                                        asynchronous: true
                                    }

                                    Text {
                                        anchors.centerIn: parent
                                        visible: sysIcon.status !== Image.Ready
                                        text: appRow.modelData.terminal ? "" : "󰣆"
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 16
                                        color: appRow.isSel ? root.cAccent : root.cSecondary
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 1

                                    Text {
                                        Layout.fillWidth: true
                                        text: appRow.modelData.name
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 12
                                        font.bold: appRow.isSel
                                        color: appRow.isSel ? root.cAccent : root.cText
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        visible: text !== ""
                                        text: appRow.modelData.comment || appRow.modelData.exec
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 9
                                        color: root.cSubtext
                                        elide: Text.ElideRight
                                    }
                                }

                                Text {
                                    visible: appRow.isSel
                                    text: "↵"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 12
                                    font.bold: true
                                    color: root.cAccent
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onEntered: root.selectedIdx = index
                                onClicked: root.launchApp(appRow.modelData)
                            }
                        }
                    }
                }
            }
        }
    }
}
