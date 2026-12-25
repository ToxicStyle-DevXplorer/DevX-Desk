pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Dialogs

Item {
    id: ext
    required property var host

    property string activeSubTab: "installed" // "installed" | "available" | "stores"
    property var extensions: []
    property var stores: []
    property bool loading: false
    property bool syncing: false
    property string extError: ""
    property string statusMsg: ""

    property string searchQuery: ""
    property string langFilter: "ALL"
    property bool showNsfw: false
    property bool apkInputOpen: false
    property var _pendingMap: ({})
    property int pendingRev: 0

    readonly property var subTabIds: ["installed", "available", "stores"]
    readonly property bool hasInputFocus: extSearchInput.activeFocus || storeUrlInput.activeFocus || Boolean(apkLoader.item && apkLoader.item.inputFocused)

    readonly property var installedList: extensions.filter(e => e && e.isInstalled)
    readonly property int updatesCount: installedList.filter(e => e.hasUpdate).length
    readonly property var languages: {
        let set = ["ALL"];
        const priority = ["ru", "en", "ja", "ko", "zh"];
        let found = {};
        for (let i = 0; i < extensions.length; i++) {
            const l = String(extensions[i]?.lang || "").toLowerCase();
            if (l !== "")
                found[l] = true;
        }
        for (let i = 0; i < priority.length; i++) {
            if (found[priority[i]]) {
                set.push(priority[i].toUpperCase());
                delete found[priority[i]];
            }
        }
        const rest = Object.keys(found).sort();
        for (let i = 0; i < rest.length; i++)
            set.push(rest[i].toUpperCase());
        return set;
    }
    readonly property var availableList: {
        const q = searchQuery.trim().toLowerCase();
        const lf = langFilter.toLowerCase();
        return extensions.filter(e => {
            if (!e || e.isInstalled)
                return false;
            if (!showNsfw && e.isNsfw)
                return false;
            if (lf !== "all" && String(e.lang || "").toLowerCase() !== lf)
                return false;
            if (q !== "") {
                const hay = (String(e.name || "") + " " + String(e.pkgName || "") + " " + String(e.lang || "")).toLowerCase();
                if (!hay.includes(q))
                    return false;
            }
            return true;
        });
    }

    onUpdatesCountChanged: host.extensionUpdatesCount = updatesCount
    onVisibleChanged: if (visible) loadExtensions()
    Component.onDestruction: extSearchDebounce.stop()

    Timer {
        id: extSearchDebounce
        interval: 60
        repeat: false
        onTriggered: ext.searchQuery = extSearchInput.text
    }

    function pendingLabel(pkgName) {
        return (pendingRev >= 0 && _pendingMap[pkgName]) ? _pendingMap[pkgName] : "";
    }

    function setPending(pkgName, label) {
        if (label)
            _pendingMap[pkgName] = label;
        else
            delete _pendingMap[pkgName];
        pendingRev++;
    }

    function extractError(data) {
        if (!data)
            return "Empty response";
        if (data.error)
            return String(data.error);
        if (Array.isArray(data.errors) && data.errors.length > 0) {
            return data.errors.map(e => (typeof e === "string" ? e : (e.message || JSON.stringify(e)))).join(" • ");
        }
        return "";
    }

    function loadExtensions() {
        loading = true;
        extError = "";
        host.request(["suwayomi-extensions"], data => {
            loading = false;
            const err = extractError(data);
            if (err !== "") {
                extError = err;
                return;
            }
            extensions = Array.isArray(data.items) ? data.items : (Array.isArray(data.extensions) ? data.extensions : []);
            stores = Array.isArray(data.stores) ? data.stores : (Array.isArray(data.repos) ? data.repos : []);
            host.extensionUpdatesCount = updatesCount;
        });
    }

    function syncExtensions() {
        if (syncing)
            return;
        syncing = true;
        extError = "";
        statusMsg = "Syncing extension catalog...";
        host.request(["suwayomi-extensions-fetch"], data => {
            syncing = false;
            const err = extractError(data);
            if (err !== "") {
                extError = err;
                statusMsg = "";
                return;
            }
            statusMsg = "Catalog synced";
            loadExtensions();
        });
    }

    function runExtensionAction(pkgName, action) {
        if (!pkgName || pendingLabel(pkgName) !== "")
            return;
        const label = action === "install" ? "Installing..." : (action === "update" ? "Updating..." : "Removing...");
        setPending(pkgName, label);
        extError = "";
        host.request(["suwayomi-extension-action", String(pkgName), action], data => {
            setPending(pkgName, "");
            const err = extractError(data);
            if (err !== "") {
                extError = err;
                return;
            }
            statusMsg = action.toUpperCase() + ": " + pkgName;
            host.onExtensionsMutated();
            loadExtensions();
        });
    }

    function updateAllExtensions() {
        if (syncing || updatesCount <= 0)
            return;
        syncing = true;
        extError = "";
        statusMsg = "Updating all extensions...";
        host.request(["suwayomi-extensions-update-all"], data => {
            syncing = false;
            const err = extractError(data);
            if (err !== "") {
                extError = err;
                statusMsg = "";
                return;
            }
            statusMsg = "All extensions updated";
            host.onExtensionsMutated();
            loadExtensions();
        });
    }

    function addStore(url) {
        const trimmed = (url || "").trim();
        if (!trimmed)
            return;
        syncing = true;
        extError = "";
        host.request(["suwayomi-store-add", trimmed], data => {
            syncing = false;
            const err = extractError(data);
            if (err !== "") {
                extError = err;
                return;
            }
            storeUrlInput.text = "";
            statusMsg = "Store added";
            loadExtensions();
        });
    }

    function removeStore(url) {
        if (!url)
            return;
        syncing = true;
        extError = "";
        host.request(["suwayomi-store-remove", String(url)], data => {
            syncing = false;
            const err = extractError(data);
            if (err !== "") {
                extError = err;
                return;
            }
            statusMsg = "Store removed";
            loadExtensions();
        });
    }

    function installApk(rawPath) {
        let p = String(rawPath || "").trim();
        if (p.startsWith("file://"))
            p = decodeURIComponent(p.replace(/^file:\/\//, ""));
        if (!p)
            return;
        syncing = true;
        extError = "";
        statusMsg = "Installing APK...";
        host.request(["suwayomi-extension-install-apk", p], data => {
            syncing = false;
            const err = extractError(data);
            if (err !== "") {
                extError = err;
                statusMsg = "";
                return;
            }
            if (apkLoader.item && apkLoader.item.clearInput)
                apkLoader.item.clearInput();
            apkInputOpen = false;
            statusMsg = "APK installed";
            host.onExtensionsMutated();
            loadExtensions();
        });
    }

    FileDialog {
        id: apkDialog
        title: "Install Suwayomi Extension (.apk)"
        nameFilters: ["Android Packages (*.apk)", "All files (*)"]
        onAccepted: ext.installApk(selectedFile)
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 10

        // Верхняя панель заголовка и действий
        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            DenpaTxt {
                rootRef: ext.host
                Layout.fillWidth: true
                text: "EXTENSIONS  //  SUWAYOMI"
                font.pixelSize: ext.host.fs(16)
                font.bold: true
                font.letterSpacing: 1.1
            }
            DenpaChip {
                rootRef: ext.host
                visible: ext.updatesCount > 0
                label: ext.syncing ? "Updating..." : ("Update All (" + ext.updatesCount + ")")
                paint: ext.host.pop
                strong: true
                enabled: !ext.syncing
                onClicked: ext.updateAllExtensions()
            }
            DenpaChip {
                rootRef: ext.host
                label: "Install .apk"
                enabled: !ext.syncing
                onClicked: {
                    try {
                        apkDialog.open();
                    } catch (e) {
                        ext.apkInputOpen = !ext.apkInputOpen;
                    }
                }
            }
            DenpaKey {
                fgColor: ext.host.fg
                text: "Path"
                onClicked: ext.apkInputOpen = !ext.apkInputOpen
            }
            DenpaKey {
                fgColor: ext.host.fg
                text: ext.syncing ? "…" : "↻ Sync"
                enabled: !ext.syncing
                onClicked: ext.syncExtensions()
            }
            DenpaKey {
                fgColor: ext.host.fg
                text: "×"
                onClicked: ext.host.extensionsOpen = false
            }
        }

        // Текстовый ввод пути .apk (ленивая загрузка)
        Loader {
            id: apkLoader
            active: ext.apkInputOpen
            visible: active
            Layout.fillWidth: true
            sourceComponent: RowLayout {
                readonly property bool inputFocused: apkPathInput.activeFocus
                function clearInput() { apkPathInput.text = ""; }
                spacing: 6
                TextField {
                    id: apkPathInput
                    Layout.fillWidth: true
                    selectByMouse: true
                    placeholderText: "/path/to/extension.apk"
                    color: ext.host.fg
                    placeholderTextColor: ext.host.cFg48
                    background: Rectangle {
                        radius: 6
                        color: ext.host.cFg08
                        border.width: 1
                        border.color: apkPathInput.activeFocus ? ext.host.pop : ext.host.cFg16
                    }
                    onAccepted: ext.installApk(text)
                }
                DenpaChip {
                    rootRef: ext.host
                    label: "Install"
                    paint: ext.host.pop
                    strong: true
                    enabled: !ext.syncing && apkPathInput.text.trim() !== ""
                    onClicked: ext.installApk(apkPathInput.text)
                }
            }
        }

        // Подвкладки: Installed / Available / Stores (статический массив — без пересоздания при поиске)
        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            Repeater {
                model: ext.subTabIds
                DenpaChip {
                    id: subTabChip
                    required property string modelData
                    rootRef: ext.host
                    label: subTabChip.modelData === "installed"
                           ? ("Installed (" + ext.installedList.length + ")")
                           : subTabChip.modelData === "available"
                             ? ("Available (" + ext.availableList.length + ")")
                             : ("Stores (" + ext.stores.length + ")")
                    strong: ext.activeSubTab === subTabChip.modelData
                    paint: ext.activeSubTab === subTabChip.modelData ? ext.host.pop : ext.host.cFg075
                    onClicked: ext.activeSubTab = subTabChip.modelData
                }
            }
            Item { Layout.fillWidth: true }
            DenpaTxt {
                rootRef: ext.host
                visible: ext.statusMsg !== "" && ext.extError === ""
                text: ext.statusMsg
                font.pixelSize: 11
                opacity: 0.72
            }
        }

        // Баннер ошибок GraphQL / сети
        Rectangle {
            visible: ext.extError !== ""
            Layout.fillWidth: true
            Layout.preferredHeight: errBannerTxt.implicitHeight + 12
            radius: 6
            color: Qt.alpha("#ef4444", 0.18)
            border.width: 1
            border.color: Qt.alpha("#ef4444", 0.55)
            DenpaTxt {
                id: errBannerTxt
                rootRef: ext.host
                anchors.fill: parent
                anchors.margins: 6
                wrapMode: Text.Wrap
                font.pixelSize: 11
                color: ext.host.night ? "#ff97a1" : "#ae1025"
                text: ext.extError
            }
        }

        // Фильтры каталога (Available)
        ColumnLayout {
            visible: ext.activeSubTab === "available"
            Layout.fillWidth: true
            spacing: 6
            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                TextField {
                    id: extSearchInput
                    Layout.fillWidth: true
                    selectByMouse: true
                    placeholderText: "Filter available extensions..."
                    color: ext.host.fg
                    placeholderTextColor: ext.host.cFg48
                    onTextEdited: extSearchDebounce.restart()
                    Connections {
                        target: ext
                        function onSearchQueryChanged() {
                            if (extSearchInput.text !== ext.searchQuery)
                                extSearchInput.text = ext.searchQuery;
                        }
                    }
                    background: Rectangle {
                        radius: 6
                        color: ext.host.cFg08
                        border.width: 1
                        border.color: extSearchInput.activeFocus ? ext.host.pop : ext.host.cFg16
                    }
                }
                DenpaChip {
                    rootRef: ext.host
                    label: ext.showNsfw ? "NSFW: ON" : "NSFW: OFF"
                    paint: ext.showNsfw ? Qt.alpha("#ef4444", 0.35) : Qt.alpha(ext.host.fg, 0.07)
                    onClicked: ext.showNsfw = !ext.showNsfw
                }
            }
            Flickable {
                Layout.fillWidth: true
                Layout.preferredHeight: 32
                contentWidth: langRow.implicitWidth
                contentHeight: height
                clip: true
                Row {
                    id: langRow
                    spacing: 4
                    Repeater {
                        model: ext.languages
                        DenpaChip {
                            required property string modelData
                            rootRef: ext.host
                            implicitHeight: 26
                            label: modelData
                            paint: ext.langFilter === modelData ? Qt.alpha(ext.host.pop, 0.42) : Qt.alpha(ext.host.fg, 0.065)
                            onClicked: ext.langFilter = modelData
                        }
                    }
                }
            }
        }

        // Список установленных или доступных расширений
        ListView {
            id: extListView
            visible: ext.activeSubTab === "installed" || ext.activeSubTab === "available"
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: 6
            reuseItems: true
            pixelAligned: true
            cacheBuffer: 260
            boundsBehavior: Flickable.StopAtBounds
            model: ext.activeSubTab === "installed" ? ext.installedList : ext.availableList
            ScrollBar.vertical: ScrollBar {}
            delegate: Rectangle {
                id: extRow
                required property var modelData
                readonly property string pkg: String(modelData?.pkgName || "")
                readonly property string pLabel: ext.pendingLabel(pkg)
                width: extListView.width
                height: 52
                radius: 8
                color: ext.host.cFg06
                border.width: 1
                border.color: modelData?.hasUpdate ? Qt.alpha(ext.host.pop, 0.55) : ext.host.cFg12

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    spacing: 10
                    Rectangle {
                        Layout.preferredWidth: 34
                        Layout.preferredHeight: 34
                        radius: 7
                        color: ext.host.cFg08
                        clip: true
                        Image {
                            anchors.fill: parent
                            source: extRow.modelData?.iconUrl || ""
                            asynchronous: true
                            cache: true
                            sourceSize: Qt.size(64, 64)
                            fillMode: Image.PreserveAspectFit
                        }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2
                        RowLayout {
                            spacing: 6
                            DenpaTxt {
                                rootRef: ext.host
                                text: extRow.modelData?.name || extRow.pkg
                                font.bold: true
                                font.pixelSize: ext.host.fs(13)
                            }
                            DenpaTxt {
                                rootRef: ext.host
                                text: String(extRow.modelData?.lang || "").toUpperCase()
                                font.pixelSize: 10
                                font.bold: true
                                color: ext.host.pop
                            }
                            DenpaTxt {
                                rootRef: ext.host
                                visible: Boolean(extRow.modelData?.isNsfw)
                                text: "18+"
                                font.pixelSize: 10
                                font.bold: true
                                color: "#ef4444"
                            }
                        }
                        DenpaTxt {
                            rootRef: ext.host
                            Layout.fillWidth: true
                            font.pixelSize: 11
                            opacity: 0.65
                            text: "v" + (extRow.modelData?.versionName || "?") + (extRow.modelData?.repo ? ("  •  " + extRow.modelData.repo) : "")
                        }
                    }
                    DenpaChip {
                        rootRef: ext.host
                        visible: ext.activeSubTab === "installed" && Boolean(extRow.modelData?.hasUpdate)
                        label: extRow.pLabel !== "" ? extRow.pLabel : "Update"
                        paint: ext.host.pop
                        strong: true
                        enabled: extRow.pLabel === ""
                        onClicked: ext.runExtensionAction(extRow.pkg, "update")
                    }
                    DenpaChip {
                        rootRef: ext.host
                        visible: ext.activeSubTab === "installed"
                        label: extRow.pLabel !== "" ? extRow.pLabel : "Uninstall"
                        enabled: extRow.pLabel === ""
                        onClicked: ext.runExtensionAction(extRow.pkg, "uninstall")
                    }
                    DenpaChip {
                        rootRef: ext.host
                        visible: ext.activeSubTab === "available"
                        label: extRow.pLabel !== "" ? extRow.pLabel : "Install"
                        paint: Qt.alpha(ext.host.pop, 0.35)
                        enabled: extRow.pLabel === ""
                        onClicked: ext.runExtensionAction(extRow.pkg, "install")
                    }
                }
            }
            DenpaTxt {
                rootRef: ext.host
                anchors.centerIn: parent
                visible: parent.count === 0
                opacity: 0.65
                text: ext.loading ? "Loading extensions..." : (ext.activeSubTab === "installed" ? "No extensions installed" : "No matching extensions")
            }
        }

        // Подвкладка Stores (Mihon / Tachiyomi index.min.json)
        ColumnLayout {
            visible: ext.activeSubTab === "stores"
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 8
            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                TextField {
                    id: storeUrlInput
                    Layout.fillWidth: true
                    selectByMouse: true
                    placeholderText: "https://.../index.min.json"
                    color: ext.host.fg
                    placeholderTextColor: ext.host.cFg48
                    background: Rectangle {
                        radius: 6
                        color: ext.host.cFg08
                        border.width: 1
                        border.color: storeUrlInput.activeFocus ? ext.host.pop : ext.host.cFg16
                    }
                    onAccepted: ext.addStore(text)
                }
                DenpaChip {
                    rootRef: ext.host
                    label: "Add Store"
                    paint: ext.host.pop
                    strong: true
                    enabled: !ext.syncing && storeUrlInput.text.trim() !== ""
                    onClicked: ext.addStore(storeUrlInput.text)
                }
            }
            ListView {
                id: storesListView
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 6
                reuseItems: true
                pixelAligned: true
                cacheBuffer: 260
                boundsBehavior: Flickable.StopAtBounds
                model: ext.stores
                ScrollBar.vertical: ScrollBar {}
                delegate: Rectangle {
                    id: storeRow
                    required property var modelData
                    readonly property string storeUrl: typeof modelData === "string" ? modelData : String(modelData?.url || modelData?.repo || "")
                    width: storesListView.width
                    height: 44
                    radius: 7
                    color: ext.host.cFg06
                    border.width: 1
                    border.color: ext.host.cFg12
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        spacing: 8
                        DenpaTxt {
                            rootRef: ext.host
                            Layout.fillWidth: true
                            text: storeRow.storeUrl
                            font.pixelSize: 12
                        }
                        DenpaChip {
                            rootRef: ext.host
                            label: "Remove"
                            enabled: !ext.syncing
                            onClicked: ext.removeStore(storeRow.storeUrl)
                        }
                    }
                }
                DenpaTxt {
                    rootRef: ext.host
                    anchors.centerIn: parent
                    visible: parent.count === 0
                    opacity: 0.65
                    text: "No extension stores configured"
                }
            }
        }
    }
}
