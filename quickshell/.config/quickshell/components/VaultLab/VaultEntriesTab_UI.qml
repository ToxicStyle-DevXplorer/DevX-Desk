// =========================================================================
// [UI] DEVX VAULTLAB — TAB 2: KEEPASSXC VAULT, TOTP 2FA & SAVE FORM
// =========================================================================
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell.Io

ColumnLayout {
    id: vaultTab
    required property var host
    spacing: 10

    property string searchQuery: ""
    property var entries: []
    property string sourceUsed: "secret-service"
    property bool loading: false

    // Save-to-KeePassXC inline form
    property bool saveOpen: host.saveFormRequested
    property string fTitle: ""
    property string fGroup: "VaultLab"
    property string fUser: ""
    property string fUrl: ""
    property string fNotes: ""

    // Quick standalone TOTP calculator (Base32 or otpauth://)
    property string totpSeed: ""
    property string totpCode: ""
    property int totpRem: 30
    property int totpPeriod: 30
    property string _pendingSearchStdin: ""
    property string _pendingSaveStdin: ""
    property string _pendingTotpStdin: ""

    Component.onCompleted: {
        if (host.saveFormRequested) {
            saveOpen = true;
            host.saveFormRequested = false;
        }
        runSearch();
    }

    Component.onDestruction: {
        totpTick.stop();
        if (searchProc.running) searchProc.running = false;
        if (saveProc.running) saveProc.running = false;
        if (totpProc.running) totpProc.running = false;
        totpSeed = "";
        entries = [];
    }

    Connections {
        target: vaultTab.host
        function onSaveFormRequestedChanged(): void {
            if (vaultTab.host.saveFormRequested) {
                vaultTab.saveOpen = true;
                vaultTab.host.saveFormRequested = false;
            }
        }
    }

    // Match helper for active Hyprland window ("For Current Window" section)
    function isContextMatch(entry: var): bool {
        const cls = (host.activeWindowClass || "").toLowerCase();
        const ttl = (host.activeWindowTitle || "").toLowerCase();
        if (cls === "" && ttl === "") return false;
        const hay = ((entry.title || "") + " " + (entry.url || "") + " " + (entry.group || "")).toLowerCase();
        if (cls.length >= 3 && hay.indexOf(cls) !== -1) return true;
        // Extract domain-like tokens from window title
        const words = ttl.split(/[^a-z0-9]+/);
        for (let i = 0; i < words.length; i++) {
            const w = words[i];
            if (w.length >= 4 && w !== "firefox" && w !== "chromium" && w !== "mozilla" && hay.indexOf(w) !== -1) {
                return true;
            }
        }
        return false;
    }

    readonly property var sortedEntries: {
        const ctx = [];
        const rest = [];
        for (let i = 0; i < entries.length; i++) {
            const e = entries[i];
            if (isContextMatch(e)) ctx.push(Object.assign({ _ctxMatch: true }, e));
            else rest.push(Object.assign({ _ctxMatch: false }, e));
        }
        return ctx.concat(rest);
    }

    function runSearch(): void {
        if (searchProc.running) searchProc.running = false;
        loading = true;
        _pendingSearchStdin = JSON.stringify({
            query: searchQuery,
            dbPath: host.kdbxPath,
            keyFile: host.keyxPath,
            masterPassword: host.masterPassword
        });
        searchProc.stdinEnabled = true;
        searchProc.command = [host.helperPath, "--kpxc-search-stdin"];
        searchProc.running = true;
    }

    function saveEntry(): void {
        if (fTitle.trim() === "" || host.currentKey === "") {
            host.setStatus("Provide a title and generate a key first", true);
            return;
        }
        if (saveProc.running) saveProc.running = false;
        _pendingSaveStdin = JSON.stringify({
            title: fTitle.trim(),
            group: fGroup.trim() || "VaultLab",
            username: fUser.trim(),
            url: fUrl.trim(),
            notes: fNotes,
            password: host.currentKey,
            dbPath: host.kdbxPath,
            keyFile: host.keyxPath,
            masterPassword: host.masterPassword
        });
        saveProc.stdinEnabled = true;
        saveProc.command = [host.helperPath, "--kpxc-save-stdin"];
        saveProc.running = true;
    }

    function computeStandaloneTotp(): void {
        if (totpSeed.trim() === "") {
            totpCode = "";
            return;
        }
        if (totpProc.running) totpProc.running = false;
        _pendingTotpStdin = JSON.stringify({ secret: totpSeed.trim() });
        totpProc.stdinEnabled = true;
        totpProc.command = [host.helperPath, "--totp-stdin"];
        totpProc.running = true;
    }

    Timer {
        id: totpTick
        interval: 1000
        repeat: true
        running: vaultTab.host.overlayVisible && vaultTab.visible && (vaultTab.totpCode !== "" || vaultTab.entries.length > 0)
        onTriggered: {
            const nowSec = Math.floor(Date.now() / 1000);
            const rem = vaultTab.totpPeriod - (nowSec % vaultTab.totpPeriod);
            vaultTab.totpRem = rem;
            if (rem === vaultTab.totpPeriod) {
                if (vaultTab.totpSeed.trim() !== "") vaultTab.computeStandaloneTotp();
                let anyTotp = false;
                for (let i = 0; i < vaultTab.entries.length; i++) {
                    if (vaultTab.entries[i] && vaultTab.entries[i].hasTotp) { anyTotp = true; break; }
                }
                if (anyTotp && !vaultTab.loading) vaultTab.runSearch();
            }
        }
    }

    Process {
        id: searchProc
        onStarted: {
            if (vaultTab._pendingSearchStdin !== "") {
                write(vaultTab._pendingSearchStdin);
                vaultTab._pendingSearchStdin = "";
            }
            stdinEnabled = false;
        }
        onRunningChanged: if (!running) vaultTab.loading = false
        onExited: (exitCode) => {
            vaultTab.loading = false;
            vaultTab._pendingSearchStdin = "";
            if (exitCode !== 0 && vaultTab.host.errorText === "") {
                vaultTab.host.setStatus("KeePassXC search failed (" + exitCode + ")", true);
            }
        }
        stdout: StdioCollector {
            onStreamFinished: {
                vaultTab.loading = false;
                const raw = (text || "").trim();
                if (!raw) return;
                try {
                    const d = JSON.parse(raw);
                    if (d.source) vaultTab.sourceUsed = String(d.source);
                    if (Array.isArray(d.entries)) vaultTab.entries = d.entries;
                    if (d.ok === false && d.error) vaultTab.host.setStatus(String(d.error), true);
                } catch (e) {
                    vaultTab.host.setStatus("Failed to parse KeePassXC entries", true);
                }
            }
        }
    }

    Process {
        id: saveProc
        onStarted: {
            if (vaultTab._pendingSaveStdin !== "") {
                write(vaultTab._pendingSaveStdin);
                vaultTab._pendingSaveStdin = "";
            }
            stdinEnabled = false;
        }
        onExited: vaultTab._pendingSaveStdin = ""
        stdout: StdioCollector {
            onStreamFinished: {
                const raw = (text || "").trim();
                if (!raw) return;
                try {
                    const d = JSON.parse(raw);
                    if (d.ok) {
                        vaultTab.host.setStatus("Saved to " + String(d.source || "KeePassXC") + ": " + String(d.entry || vaultTab.fTitle), false);
                        vaultTab.saveOpen = false;
                        vaultTab.fTitle = "";
                        vaultTab.fUser = "";
                        vaultTab.fUrl = "";
                        vaultTab.fNotes = "";
                        vaultTab.runSearch();
                    } else {
                        vaultTab.host.setStatus(String(d.error || "Save failed"), true);
                    }
                } catch (e) {}
            }
        }
    }

    Process {
        id: totpProc
        onStarted: {
            if (vaultTab._pendingTotpStdin !== "") {
                write(vaultTab._pendingTotpStdin);
                vaultTab._pendingTotpStdin = "";
            }
            stdinEnabled = false;
        }
        onExited: vaultTab._pendingTotpStdin = ""
        stdout: StdioCollector {
            onStreamFinished: {
                const raw = (text || "").trim();
                if (!raw) return;
                try {
                    const d = JSON.parse(raw);
                    if (d.ok) {
                        vaultTab.totpCode = String(d.code || "");
                        vaultTab.totpRem = Number(d.remainingSec) || 30;
                        vaultTab.totpPeriod = Number(d.period) || 30;
                    } else {
                        vaultTab.totpCode = "";
                        if (d.error) vaultTab.host.setStatus(String(d.error), true);
                    }
                } catch (e) {}
            }
        }
    }

    // 1. SEARCH & ACTION BAR
    RowLayout {
        Layout.fillWidth: true
        spacing: 8

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 34
            radius: vaultTab.host.rad10
            color: vaultTab.host.cCard
            border.width: 1
            border.color: searchInp.activeFocus ? vaultTab.host.cAccent : vaultTab.host.cBorder

            RowLayout {
                anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                spacing: 6
                Text {
                    text: "󰍉"
                    textFormat: Text.PlainText
                    renderType: Text.QtRendering
                    font.family: vaultTab.host.fMono
                    font.pixelSize: 13
                    color: vaultTab.host.cTextDim
                }
                TextInput {
                    id: searchInp
                    Layout.fillWidth: true
                    verticalAlignment: TextInput.AlignVCenter
                    text: vaultTab.searchQuery
                    color: vaultTab.host.cText
                    font.family: vaultTab.host.fDisplay
                    font.pixelSize: vaultTab.host.fs12
                    clip: true
                    onTextEdited: vaultTab.searchQuery = text
                    onAccepted: vaultTab.runSearch()
                    onActiveFocusChanged: vaultTab.host.setInputFocus(this, activeFocus)
                    Text {
                        anchors.fill: parent
                        verticalAlignment: Text.AlignVCenter
                        visible: searchInp.text === ""
                        text: "Search KeePassXC entries (title, user, URL, group)…"
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        font.family: vaultTab.host.fDisplay
                        font.pixelSize: vaultTab.host.fs11
                        color: vaultTab.host.cTextDim
                    }
                }
            }
        }

        Rectangle {
            Layout.preferredHeight: 34
            Layout.preferredWidth: 82
            radius: vaultTab.host.rad10
            color: vaultTab.host.cCard
            border.width: 1
            border.color: vaultTab.host.cBorder
            opacity: vaultTab.loading ? 0.55 : 1.0
            Text {
                anchors.centerIn: parent
                text: "󰑐 Search"
                textFormat: Text.PlainText
                renderType: Text.QtRendering
                font.family: vaultTab.host.fMono
                font.pixelSize: 10
                font.bold: true
                color: vaultTab.host.cText
            }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: vaultTab.runSearch() }
        }

        Rectangle {
            Layout.preferredHeight: 34
            Layout.preferredWidth: 114
            radius: vaultTab.host.rad10
            color: vaultTab.saveOpen ? vaultTab.host.cAccent : vaultTab.host.cAccentTint
            border.width: 1
            border.color: vaultTab.host.cAccent
            Text {
                anchors.centerIn: parent
                text: vaultTab.saveOpen ? "× Close Form" : "+ Save Key"
                textFormat: Text.PlainText
                renderType: Text.QtRendering
                font.family: vaultTab.host.fMono
                font.pixelSize: 10
                font.bold: true
                color: vaultTab.saveOpen ? vaultTab.host.cOnAccent : vaultTab.host.cAccentFg
            }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: vaultTab.saveOpen = !vaultTab.saveOpen }
        }
    }

    // 2. INLINE SAVE TO KEEPASSXC FORM
    Rectangle {
        visible: vaultTab.saveOpen
        Layout.fillWidth: true
        implicitHeight: saveCol.implicitHeight + 20
        radius: vaultTab.host.rad12
        color: vaultTab.host.cCard
        border.width: 1
        border.color: vaultTab.host.cAccent

        ColumnLayout {
            id: saveCol
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 10 }
            spacing: 6

            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: "SAVE FORGE KEY TO KEEPASSXC (" + (vaultTab.host.kdbxPath !== "" && vaultTab.host.masterPassword !== "" ? ".KDBX" : "SECRET SERVICE") + ")"
                    textFormat: Text.PlainText
                    renderType: Text.QtRendering
                    font.family: vaultTab.host.fMono
                    font.pixelSize: 10
                    font.bold: true
                    color: vaultTab.host.cAccentFg
                }
                Item { Layout.fillWidth: true }
                Text {
                    text: "Key: " + (vaultTab.host.currentKey !== "" ? ("•••••••• (" + vaultTab.host.currentKey.length + ")") : "empty")
                    textFormat: Text.PlainText
                    renderType: Text.QtRendering
                    font.family: vaultTab.host.fMono
                    font.pixelSize: 9
                    color: vaultTab.host.cTextDim
                }
            }

            GridLayout {
                Layout.fillWidth: true
                columns: 2
                columnSpacing: 8
                rowSpacing: 6

                Rectangle {
                    Layout.fillWidth: true; Layout.preferredHeight: 30
                    radius: vaultTab.host.rad8; color: vaultTab.host.cElevated; border.width: 1; border.color: vaultTab.host.cBorder
                    TextInput {
                        anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
                        verticalAlignment: TextInput.AlignVCenter
                        text: vaultTab.fTitle; color: vaultTab.host.cText; font.family: vaultTab.host.fMono; font.pixelSize: 10; clip: true
                        onTextEdited: vaultTab.fTitle = text
                        onActiveFocusChanged: vaultTab.host.setInputFocus(this, activeFocus)
                        Text { anchors.fill: parent; verticalAlignment: Text.AlignVCenter; visible: vaultTab.fTitle === ""; text: "Title (e.g. GitHub Prod)"; textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: vaultTab.host.fMono; font.pixelSize: 10; color: vaultTab.host.cTextDim }
                    }
                }
                Rectangle {
                    Layout.fillWidth: true; Layout.preferredHeight: 30
                    radius: vaultTab.host.rad8; color: vaultTab.host.cElevated; border.width: 1; border.color: vaultTab.host.cBorder
                    TextInput {
                        anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
                        verticalAlignment: TextInput.AlignVCenter
                        text: vaultTab.fGroup; color: vaultTab.host.cText; font.family: vaultTab.host.fMono; font.pixelSize: 10; clip: true
                        onTextEdited: vaultTab.fGroup = text
                        onActiveFocusChanged: vaultTab.host.setInputFocus(this, activeFocus)
                        Text { anchors.fill: parent; verticalAlignment: Text.AlignVCenter; visible: vaultTab.fGroup === ""; text: "Group (VaultLab)"; textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: vaultTab.host.fMono; font.pixelSize: 10; color: vaultTab.host.cTextDim }
                    }
                }
                Rectangle {
                    Layout.fillWidth: true; Layout.preferredHeight: 30
                    radius: vaultTab.host.rad8; color: vaultTab.host.cElevated; border.width: 1; border.color: vaultTab.host.cBorder
                    TextInput {
                        anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
                        verticalAlignment: TextInput.AlignVCenter
                        text: vaultTab.fUser; color: vaultTab.host.cText; font.family: vaultTab.host.fMono; font.pixelSize: 10; clip: true
                        onTextEdited: vaultTab.fUser = text
                        onActiveFocusChanged: vaultTab.host.setInputFocus(this, activeFocus)
                        Text { anchors.fill: parent; verticalAlignment: Text.AlignVCenter; visible: vaultTab.fUser === ""; text: "Username / Email"; textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: vaultTab.host.fMono; font.pixelSize: 10; color: vaultTab.host.cTextDim }
                    }
                }
                Rectangle {
                    Layout.fillWidth: true; Layout.preferredHeight: 30
                    radius: vaultTab.host.rad8; color: vaultTab.host.cElevated; border.width: 1; border.color: vaultTab.host.cBorder
                    TextInput {
                        anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
                        verticalAlignment: TextInput.AlignVCenter
                        text: vaultTab.fUrl; color: vaultTab.host.cText; font.family: vaultTab.host.fMono; font.pixelSize: 10; clip: true
                        onTextEdited: vaultTab.fUrl = text
                        onActiveFocusChanged: vaultTab.host.setInputFocus(this, activeFocus)
                        Text { anchors.fill: parent; verticalAlignment: Text.AlignVCenter; visible: vaultTab.fUrl === ""; text: "URL (https://…)"; textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: vaultTab.host.fMono; font.pixelSize: 10; color: vaultTab.host.cTextDim }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                Rectangle {
                    Layout.fillWidth: true; Layout.preferredHeight: 30
                    radius: vaultTab.host.rad8; color: vaultTab.host.cElevated; border.width: 1; border.color: vaultTab.host.cBorder
                    TextInput {
                        anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
                        verticalAlignment: TextInput.AlignVCenter
                        text: vaultTab.fNotes; color: vaultTab.host.cText; font.family: vaultTab.host.fMono; font.pixelSize: 10; clip: true
                        onTextEdited: vaultTab.fNotes = text
                        onActiveFocusChanged: vaultTab.host.setInputFocus(this, activeFocus)
                        Text { anchors.fill: parent; verticalAlignment: Text.AlignVCenter; visible: vaultTab.fNotes === ""; text: "Notes or otpauth://totp/… URI (optional)"; textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: vaultTab.host.fMono; font.pixelSize: 10; color: vaultTab.host.cTextDim }
                    }
                }
                Rectangle {
                    Layout.preferredHeight: 30
                    Layout.preferredWidth: 112
                    radius: vaultTab.host.rad8
                    color: vaultTab.host.cAccent
                    Text {
                        anchors.centerIn: parent
                        text: "✓ Save Entry"
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        font.family: vaultTab.host.fMono
                        font.pixelSize: 10
                        font.bold: true
                        color: vaultTab.host.cOnAccent
                    }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: vaultTab.saveEntry() }
                }
            }
        }
    }

    // 3. LIVE TOTP 2FA BAR (Standalone RFC 6238 calculator + 30s countdown bar)
    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 44
        radius: vaultTab.host.rad10
        color: vaultTab.host.cCard
        border.width: 1
        border.color: vaultTab.host.cBorder

        RowLayout {
            anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
            spacing: 8

            Text {
                text: "2FA TOTP"
                textFormat: Text.PlainText
                renderType: Text.QtRendering
                font.family: vaultTab.host.fMono
                font.pixelSize: 10
                font.bold: true
                color: vaultTab.host.cAccentFg
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 28
                radius: vaultTab.host.rad6
                color: vaultTab.host.cElevated
                border.width: 1
                border.color: vaultTab.host.cBorder
                TextInput {
                    anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
                    verticalAlignment: TextInput.AlignVCenter
                    echoMode: TextInput.Password
                    text: vaultTab.totpSeed
                    color: vaultTab.host.cText
                    font.family: vaultTab.host.fMono
                    font.pixelSize: 10
                    clip: true
                    onTextEdited: vaultTab.totpSeed = text
                    onAccepted: vaultTab.computeStandaloneTotp()
                    onActiveFocusChanged: vaultTab.host.setInputFocus(this, activeFocus)
                    Text {
                        anchors.fill: parent
                        verticalAlignment: Text.AlignVCenter
                        visible: vaultTab.totpSeed === ""
                        text: "Paste Base32 seed or otpauth:// URI & press Enter…"
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        font.family: vaultTab.host.fMono
                        font.pixelSize: 10
                        color: vaultTab.host.cTextDim
                    }
                }
            }

            Rectangle {
                visible: vaultTab.totpCode !== ""
                Layout.preferredHeight: 28
                Layout.preferredWidth: totpValRow.implicitWidth + 16
                radius: vaultTab.host.rad6
                color: vaultTab.host.cSuccessTint
                border.width: 1
                border.color: vaultTab.host.cSuccess

                Row {
                    id: totpValRow
                    anchors.centerIn: parent
                    spacing: 6
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: vaultTab.totpCode.length === 6
                              ? (vaultTab.totpCode.slice(0, 3) + " " + vaultTab.totpCode.slice(3))
                              : vaultTab.totpCode
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        font.family: vaultTab.host.fMono
                        font.pixelSize: 12
                        font.bold: true
                        color: vaultTab.host.isDark ? vaultTab.host.cSuccess : "#15803D"
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: vaultTab.totpRem + "s"
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        font.family: vaultTab.host.fMono
                        font.pixelSize: 9
                        color: vaultTab.totpRem <= 6 ? vaultTab.host.cDanger : vaultTab.host.cTextDim
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: vaultTab.host.copySecretSafe(vaultTab.totpCode, "TOTP")
                }
            }

            Rectangle {
                Layout.preferredHeight: 28
                Layout.preferredWidth: 56
                radius: vaultTab.host.rad6
                color: vaultTab.host.cElevated
                border.width: 1
                border.color: vaultTab.host.cBorder
                Text {
                    anchors.centerIn: parent
                    text: "Calc"
                    textFormat: Text.PlainText
                    renderType: Text.QtRendering
                    font.family: vaultTab.host.fMono
                    font.pixelSize: 10
                    color: vaultTab.host.cText
                }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: vaultTab.computeStandaloneTotp() }
            }
        }
    }

    // 4. ENTRIES LIST (Smart "For Current Window" promoted to top)
    ListView {
        id: entryList
        Layout.fillWidth: true
        Layout.fillHeight: true
        model: vaultTab.sortedEntries
        spacing: 8
        clip: true
        reuseItems: true
        pixelAligned: true
        boundsBehavior: Flickable.StopAtBounds

        delegate: Rectangle {
            id: eCard
            required property var modelData
            width: entryList.width
            implicitHeight: eCol.implicitHeight + 18
            radius: vaultTab.host.rad12
            color: modelData._ctxMatch ? vaultTab.host.cAccentTint : vaultTab.host.cCard
            border.width: 1
            border.color: modelData._ctxMatch ? vaultTab.host.cAccent : vaultTab.host.cBorder

            ColumnLayout {
                id: eCol
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 9 }
                spacing: 6

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Rectangle {
                        visible: Boolean(eCard.modelData._ctxMatch)
                        Layout.preferredHeight: 18
                        Layout.preferredWidth: ctxT.implicitWidth + 10
                        radius: 6
                        color: vaultTab.host.cAccent
                        Text {
                            id: ctxT
                            anchors.centerIn: parent
                            text: "CURRENT WINDOW"
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: vaultTab.host.fMono
                            font.pixelSize: 8
                            font.bold: true
                            color: vaultTab.host.cOnAccent
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        text: String(eCard.modelData.title || "Untitled")
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        font.family: vaultTab.host.fDisplay
                        font.pixelSize: vaultTab.host.fs12
                        font.bold: true
                        color: vaultTab.host.cText
                        elide: Text.ElideRight
                    }

                    Text {
                        text: String(eCard.modelData.group || "VaultLab")
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        font.family: vaultTab.host.fMono
                        font.pixelSize: 9
                        color: vaultTab.host.cTextDim
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Text {
                        Layout.fillWidth: true
                        text: (eCard.modelData.username ? ("@" + eCard.modelData.username) : "")
                              + (eCard.modelData.url ? ("  ·  " + eCard.modelData.url) : "")
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        font.family: vaultTab.host.fMono
                        font.pixelSize: 10
                        color: vaultTab.host.cTextDim
                        elide: Text.ElideRight
                    }

                    // Action buttons per entry
                    Rectangle {
                        visible: Boolean(eCard.modelData.username)
                        Layout.preferredHeight: 24
                        Layout.preferredWidth: 72
                        radius: vaultTab.host.rad6
                        color: vaultTab.host.cElevated
                        border.width: 1; border.color: vaultTab.host.cBorder
                        Text { anchors.centerIn: parent; text: "Copy User"; textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: vaultTab.host.fMono; font.pixelSize: 9; color: vaultTab.host.cText }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: vaultTab.host.copySecretSafe(String(eCard.modelData.username || ""), "Username") }
                    }

                    Rectangle {
                        Layout.preferredHeight: 24
                        Layout.preferredWidth: 76
                        radius: vaultTab.host.rad6
                        color: vaultTab.host.cAccent
                        Text { anchors.centerIn: parent; text: "Copy Pass"; textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: vaultTab.host.fMono; font.pixelSize: 9; font.bold: true; color: vaultTab.host.cOnAccent }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: vaultTab.host.copySecretSafe(String(eCard.modelData.password || ""), "Password") }
                    }

                    Rectangle {
                        visible: Boolean(eCard.modelData.hasTotp && eCard.modelData.totp)
                        Layout.preferredHeight: 24
                        Layout.preferredWidth: eTotpT.implicitWidth + 14
                        radius: vaultTab.host.rad6
                        color: vaultTab.host.cSuccessTint
                        border.width: 1; border.color: vaultTab.host.cSuccess
                        Text {
                            id: eTotpT
                            anchors.centerIn: parent
                            text: "2FA " + String(eCard.modelData.totp || "") + " (" + vaultTab.totpRem + "s)"
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: vaultTab.host.fMono
                            font.pixelSize: 9
                            font.bold: true
                            color: vaultTab.host.isDark ? vaultTab.host.cSuccess : "#15803D"
                        }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: vaultTab.host.copySecretSafe(String(eCard.modelData.totp || ""), "TOTP") }
                    }

                    Rectangle {
                        Layout.preferredHeight: 24
                        Layout.preferredWidth: 74
                        radius: vaultTab.host.rad6
                        color: vaultTab.host.cElevated
                        border.width: 1; border.color: vaultTab.host.cBorder
                        Text { anchors.centerIn: parent; text: "Auto-Type"; textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: vaultTab.host.fMono; font.pixelSize: 9; color: vaultTab.host.cText }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: vaultTab.host.runAutoType(String(eCard.modelData.username || ""), String(eCard.modelData.password || ""), "user_pass", false)
                        }
                    }
                }
            }
        }

        // Empty state
        Rectangle {
            visible: vaultTab.sortedEntries.length === 0 && !vaultTab.loading
            anchors.centerIn: parent
            width: Math.min(parent.width - 20, 480)
            height: emptyCol.implicitHeight + 28
            radius: vaultTab.host.rad12
            color: vaultTab.host.cCard
            border.width: 1
            border.color: vaultTab.host.cBorder

            ColumnLayout {
                id: emptyCol
                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: 14 }
                spacing: 6
                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: "No KeePassXC entries found"
                    textFormat: Text.PlainText
                    renderType: Text.QtRendering
                    font.family: vaultTab.host.fDisplay
                    font.pixelSize: vaultTab.host.fs12
                    font.bold: true
                    color: vaultTab.host.cText
                }
                Text {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                    text: "Unlock KeePassXC with Secret Service enabled, click '+ Save Key' to store generated keys, or open the 'DB' drawer above to unlock a .kdbx file directly."
                    textFormat: Text.PlainText
                    renderType: Text.QtRendering
                    font.family: vaultTab.host.fMono
                    font.pixelSize: 10
                    color: vaultTab.host.cTextDim
                }
            }
        }
    }
}
