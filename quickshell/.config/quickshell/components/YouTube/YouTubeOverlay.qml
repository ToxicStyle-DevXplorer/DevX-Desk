import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtMultimedia
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import "../../theme"

PanelWindow {
    id: root

    property bool overlayVisible: false
    property string helperPath: Qt.resolvedUrl("../../scripts/yt_helper.py").toString().replace("file://", "")

    property string activeTab: "recs"
    property string layoutMode: "grid"      // "row" | "grid" | "dual" | "split" | "magazine"
    property bool showSidebar: true
    property bool showPreview: true
    property bool isPinned: false
    property bool keybindsOpen: false
    property string capturingAction: ""

    property string selectedChannelId: ""
    property string qualityPreset: "1080p"
    property string cookieBrowser: "zen"
    property int currentIndex: -1
    property bool isLoading: false
    property bool isResolvingStream: false
    property bool isDownloading: false
    property string errorText: ""

    property real inlineVolume: 1.0
    property string inlineTitle: ""
    property bool inlineHasMedia: inlinePlayer.playbackState !== MediaPlayer.StoppedState

    property var mpvState: ({
        "running": false, "paused": false, "pos": 0, "dur": 0,
        "posStr": "0:00", "durStr": "0:00", "volume": 100, "speed": 1.0,
        "hasVideo": true, "title": ""
    })

    property var videosList: []
    property var subsList: []
    property var keybinds: ({
        "play": "Return",
        "pip": "P",
        "audio": "A",
        "download": "D",
        "browser": "B",
        "search": "/",
        "pin": "T",
        "toggleSidebar": "[",
        "togglePreview": "]"
    })

    readonly property var defaultKeybinds: ({
        "play": "Return",
        "pip": "P",
        "audio": "A",
        "download": "D",
        "browser": "B",
        "search": "/",
        "pin": "T",
        "toggleSidebar": "[",
        "togglePreview": "]"
    })

    readonly property var browsers: ["zen", "firefox", "brave", "chromium", "vivaldi"]
    readonly property var selectedVideo: (currentIndex >= 0 && currentIndex < videosList.length)
                                         ? videosList[currentIndex] : null

    visible: overlayVisible || mainPanel.opacity > 0.01
    color: "transparent"

    WlrLayershell.namespace: "devx-youtube"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: overlayVisible
                                 ? (isPinned ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.Exclusive)
                                 : WlrKeyboardFocus.None

    anchors { top: true; bottom: true; left: true; right: true }

    IpcHandler {
        target: "youtube"
        function toggle(): void { root.toggle() }
        function open(): void { root.open() }
        function close(): void { root.close() }
    }

    MediaPlayer {
        id: inlinePlayer
        audioOutput: AudioOutput {
            id: inlineAudio
            volume: root.inlineVolume
        }
        videoOutput: inlineVideoOut
        onErrorOccurred: (err, errStr) => {
            root.errorText = "Player: " + errStr
        }
    }

    function fmtMs(ms) {
        if (!ms || ms <= 0) return "0:00"
        var total = Math.floor(ms / 1000)
        var h = Math.floor(total / 3600)
        var m = Math.floor((total % 3600) / 60)
        var s = total % 60
        var pad = (n) => n < 10 ? "0" + n : "" + n
        return h > 0 ? (h + ":" + pad(m) + ":" + pad(s)) : (m + ":" + pad(s))
    }

    function open() {
        overlayVisible = true
        errorText = ""
        loadKeybinds()
        pollMpvStatus()
        if (videosList.length === 0) {
            loadRecs(false)
            loadSubsSilent()
        }
        keyScope.forceActiveFocus()
    }

    function close() {
        keybindsOpen = false
        capturingAction = ""
        overlayVisible = false
    }

    function toggle() {
        if (overlayVisible) close()
        else open()
    }

    function triggerFeedReveal() {
        feedRevealAnim.restart()
    }

    function runHelper(args, callback) {
        isLoading = true
        errorText = ""
        helperProc.pendingCallback = callback
        helperProc.command = ["python3", helperPath].concat(args)
        helperProc.running = true
    }

    function loadKeybinds() {
        kbProc.command = ["python3", helperPath, "get-keybinds"]
        kbProc.running = true
    }

    function saveKeybinds(newKb) {
        keybinds = newKb
        kbSaveProc.command = ["python3", helperPath, "save-keybinds", JSON.stringify(newKb)]
        kbSaveProc.running = true
    }

    function loadSubsSilent() {
        subsProc.command = ["python3", helperPath, "subs"]
        subsProc.running = true
    }

    function loadRecs(forceRefresh) {
        activeTab = "recs"
        selectedChannelId = ""
        var args = forceRefresh ? ["recs", "--refresh"] : ["recs"]
        runHelper(args, function(data) {
            if (data.browser) cookieBrowser = data.browser
            videosList = data.items || []
            currentIndex = videosList.length > 0 ? 0 : -1
            triggerFeedReveal()
        })
    }

    function loadLocal() {
        activeTab = "local"
        selectedChannelId = ""
        runHelper(["local"], function(data) {
            videosList = data.items || []
            currentIndex = videosList.length > 0 ? 0 : -1
            triggerFeedReveal()
        })
    }

    function cycleBrowser() {
        var idx = browsers.indexOf(cookieBrowser)
        var next = browsers[(idx + 1) % browsers.length]
        cookieBrowser = next
        browserProc.command = ["python3", helperPath, "set-browser", next]
        browserProc.running = true
    }

    function loadFeed() {
        activeTab = "feed"
        selectedChannelId = ""
        runHelper(["feed"], function(data) {
            subsList = data.subs || []
            if (data.browser) cookieBrowser = data.browser
            videosList = data.items || []
            currentIndex = videosList.length > 0 ? 0 : -1
            triggerFeedReveal()
        })
    }

    function loadChannel(sub) {
        activeTab = "feed"
        selectedChannelId = sub.id
        runHelper(["channel", sub.url, "25"], function(data) {
            videosList = data.items || []
            currentIndex = videosList.length > 0 ? 0 : -1
            triggerFeedReveal()
        })
    }

    function runSearch(query) {
        var q = query.trim()
        if (!q) return
        activeTab = "search"
        selectedChannelId = ""
        runHelper(["search", q, "30"], function(data) {
            videosList = data.items || []
            currentIndex = videosList.length > 0 ? 0 : -1
            triggerFeedReveal()
        })
    }

    function loadHistory() {
        activeTab = "history"
        selectedChannelId = ""
        runHelper(["history"], function(data) {
            videosList = data.items || []
            currentIndex = videosList.length > 0 ? 0 : -1
            triggerFeedReveal()
        })
    }

    function clearHistory() {
        runHelper(["clear-history"], function(data) {
            videosList = []
            currentIndex = -1
        })
    }

    function addSubscription(input) {
        var val = input.trim()
        if (!val) return
        runHelper(["add-sub", val], function(data) {
            subsList = data.subs || []
            addChannelInput.text = ""
            loadFeed()
        })
    }

    function removeSubscription(chId) {
        runHelper(["remove-sub", chId], function(data) {
            subsList = data.subs || []
            if (selectedChannelId === chId) loadFeed()
        })
    }

    function downloadVideo(video) {
        if (!video || video.isLocal || isDownloading) return
        isDownloading = true
        errorText = ""
        dlProc.command = ["python3", helperPath, "download", video.url, qualityPreset]
        dlProc.running = true
    }

    // ОСНОВНОЙ ПРОИГРЫВАТЕЛЬ ВНУТРИ QUICKSHELL (в правом сайдбаре)
    function playInline(video) {
        if (!video) return
        showPreview = true
        errorText = ""
        inlineTitle = video.title
        if (!video.isLocal) {
            Quickshell.execDetached(["python3", helperPath, "add-history", JSON.stringify(video)])
        }
        // Останавливаем внешний mpv, если он играл
        if (mpvState.running) sendMpv("quit", "")

        if (video.isLocal) {
            isResolvingStream = false
            inlinePlayer.source = "file://" + video.url
            inlinePlayer.play()
        } else {
            isResolvingStream = true
            streamProc.command = ["python3", helperPath, "stream-url", video.url]
            streamProc.running = true
        }
    }

    // ВНЕШНИЙ MPV (отдельный плеер: normal / pip / audio)
    function playExternalMpv(video, mode) {
        if (!video) return
        inlinePlayer.stop()
        if (!video.isLocal) {
            Quickshell.execDetached(["python3", helperPath, "add-history", JSON.stringify(video)])
        }
        Quickshell.execDetached(["python3", helperPath, "play", video.url, mode, qualityPreset, video.title])
        mpvPollDelay.restart()
        if (mode !== "audio" && !root.isPinned) {
            close()
        }
    }

    function sendMpv(action, arg) {
        mpvCmdProc.command = arg !== undefined && arg !== ""
                             ? ["python3", helperPath, "mpv-cmd", action, String(arg)]
                             : ["python3", helperPath, "mpv-cmd", action]
        mpvCmdProc.running = true
    }

    function pollMpvStatus() {
        if (!mpvStatusProc.running) {
            mpvStatusProc.command = ["python3", helperPath, "mpv-status"]
            mpvStatusProc.running = true
        }
    }

    function openInBrowser(video) {
        if (!video || video.isLocal) return
        Quickshell.execDetached(["xdg-open", video.url])
        if (!root.isPinned) close()
    }

    function eventToKeyName(event) {
        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) return "Return"
        if (event.key === Qt.Key_Space) return "Space"
        if (event.text && event.text.length === 1 && event.text.charCodeAt(0) >= 33) {
            return event.text.toUpperCase()
        }
        return ""
    }

    function matchesKey(event, actionName) {
        var target = (keybinds[actionName] || "").toUpperCase()
        if (!target) return false
        return eventToKeyName(event).toUpperCase() === target
    }

    Timer {
        interval: 1000
        repeat: true
        running: root.overlayVisible
        onTriggered: root.pollMpvStatus()
    }

    Timer {
        id: mpvPollDelay
        interval: 600
        repeat: false
        onTriggered: root.pollMpvStatus()
    }

    Process {
        id: helperProc
        property var pendingCallback: null
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                root.isLoading = false
                try {
                    var parsed = JSON.parse(this.text)
                    if (parsed.error) { root.errorText = parsed.error; return }
                    if (helperProc.pendingCallback) helperProc.pendingCallback(parsed)
                } catch (e) { root.errorText = "JSON parse error" }
            }
        }
    }

    Process {
        id: streamProc
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                root.isResolvingStream = false
                try {
                    var parsed = JSON.parse(this.text)
                    if (parsed.error) { root.errorText = parsed.error; return }
                    if (parsed.streamUrl) {
                        inlinePlayer.source = parsed.streamUrl
                        inlinePlayer.play()
                    }
                } catch (e) { root.errorText = "Stream error" }
            }
        }
    }

    Process {
        id: mpvStatusProc; running: false
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var parsed = JSON.parse(this.text)
                    if (parsed && parsed.running !== undefined) root.mpvState = parsed
                } catch (e) {}
            }
        }
    }

    Process {
        id: mpvCmdProc; running: false
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var parsed = JSON.parse(this.text)
                    if (parsed.status) root.mpvState = parsed.status
                    else if (parsed.running === false) root.mpvState = ({ "running": false, "paused": false, "pos": 0, "dur": 0, "posStr": "0:00", "durStr": "0:00", "volume": 100, "speed": 1.0, "hasVideo": true, "title": "" })
                } catch (e) {}
            }
        }
    }

    Process {
        id: kbProc; running: false
        stdout: StdioCollector {
            onStreamFinished: {
                try { var p = JSON.parse(this.text); if (p.keybinds) root.keybinds = p.keybinds } catch (e) {}
            }
        }
    }
    Process { id: kbSaveProc; running: false }
    Process {
        id: subsProc; running: false
        stdout: StdioCollector {
            onStreamFinished: {
                try { var p = JSON.parse(this.text); if (p.subs) root.subsList = p.subs } catch (e) {}
            }
        }
    }
    Process {
        id: browserProc; running: false
        stdout: StdioCollector {
            onStreamFinished: { if (root.activeTab === "recs") root.loadRecs(true) }
        }
    }
    Process {
        id: dlProc; running: false
        stdout: StdioCollector {
            onStreamFinished: {
                root.isDownloading = false
                try {
                    var p = JSON.parse(this.text)
                    if (p.error) root.errorText = p.error
                    else if (p.filename && root.activeTab === "local") root.loadLocal()
                } catch (e) { root.errorText = "Download error" }
            }
        }
    }

    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, overlayVisible ? (root.isPinned ? 0.0 : 0.18) : 0.0)
        Behavior on color { ColorAnimation { duration: 220; easing.type: Easing.OutCubic } }
        MouseArea { anchors.fill: parent; enabled: !root.isPinned; onClicked: root.close() }
    }

    FocusScope {
        id: keyScope
        anchors.fill: parent
        focus: true

        Keys.onPressed: (event) => {
            if (root.capturingAction !== "") {
                if (event.key === Qt.Key_Escape) { root.capturingAction = ""; event.accepted = true; return }
                var kname = root.eventToKeyName(event)
                if (kname !== "") {
                    var updated = Object.assign({}, root.keybinds)
                    updated[root.capturingAction] = kname
                    root.saveKeybinds(updated)
                    root.capturingAction = ""
                }
                event.accepted = true
                return
            }

            if (event.key === Qt.Key_Escape) {
                if (root.keybindsOpen) root.keybindsOpen = false
                else root.close()
                event.accepted = true
                return
            }

            if (searchInput.activeFocus || addChannelInput.activeFocus || root.keybindsOpen) return

            if (root.matchesKey(event, "search")) { searchInput.forceActiveFocus(); event.accepted = true }
            else if (event.key === Qt.Key_Down) {
                var cols = (root.layoutMode === "grid") ? 3 : ((root.layoutMode === "dual" || root.layoutMode === "split") ? 2 : 1)
                if (root.currentIndex + cols < root.videosList.length) root.currentIndex += cols
                event.accepted = true
            } else if (event.key === Qt.Key_Up) {
                var colsU = (root.layoutMode === "grid") ? 3 : ((root.layoutMode === "dual" || root.layoutMode === "split") ? 2 : 1)
                if (root.currentIndex - colsU >= 0) root.currentIndex -= colsU
                event.accepted = true
            } else if (event.key === Qt.Key_Right && (root.layoutMode === "grid" || root.layoutMode === "dual" || root.layoutMode === "split")) {
                if (root.currentIndex + 1 < root.videosList.length) root.currentIndex++
                event.accepted = true
            } else if (event.key === Qt.Key_Left && (root.layoutMode === "grid" || root.layoutMode === "dual" || root.layoutMode === "split")) {
                if (root.currentIndex > 0) root.currentIndex--
                event.accepted = true
            } else if (root.matchesKey(event, "play")) { root.playInline(root.selectedVideo); event.accepted = true }
            else if (root.matchesKey(event, "pip")) { root.playExternalMpv(root.selectedVideo, "pip"); event.accepted = true }
            else if (root.matchesKey(event, "audio")) { root.playExternalMpv(root.selectedVideo, "audio"); event.accepted = true }
            else if (root.matchesKey(event, "download")) { root.downloadVideo(root.selectedVideo); event.accepted = true }
            else if (root.matchesKey(event, "browser")) { root.openInBrowser(root.selectedVideo); event.accepted = true }
            else if (root.matchesKey(event, "pin")) { root.isPinned = !root.isPinned; event.accepted = true }
            else if (root.matchesKey(event, "toggleSidebar")) { root.showSidebar = !root.showSidebar; event.accepted = true }
            else if (root.matchesKey(event, "togglePreview")) { root.showPreview = !root.showPreview; event.accepted = true }
        }

        Rectangle {
            id: mainPanel
            anchors.centerIn: parent
            width: Math.min(parent.width - 44, 1280)
            height: Math.min(parent.height - 44, 770)
            radius: 22
            color: Qt.alpha(Theme.bgBase, 0.50)
            border.width: 1
            border.color: Qt.alpha(Theme.accentPrimary, root.isPinned ? 0.55 : 0.28)
            clip: true

            opacity: root.overlayVisible ? 1.0 : 0.0
            scale: root.overlayVisible ? 1.0 : 0.94
            transform: Translate {
                y: root.overlayVisible ? 0 : 18
                Behavior on y { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }
            }
            Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: 340; easing.type: Easing.OutBack; easing.overshoot: 1.1 } }

            MouseArea { anchors.fill: parent }

            Rectangle {
                anchors.fill: parent; radius: 22
                gradient: Gradient {
                    GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.08) }
                    GradientStop { position: 0.45; color: "transparent" }
                }
            }

            Rectangle {
                anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
                anchors.leftMargin: 32; anchors.rightMargin: 32; height: 1
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: "transparent" }
                    GradientStop { position: 0.5; color: Qt.rgba(1, 1, 1, 0.30) }
                    GradientStop { position: 1.0; color: "transparent" }
                }
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 14
                spacing: 10

                // 1. ВЕРХНЯЯ ШАПКА
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Rectangle {
                        width: 36; height: 36; radius: 18
                        color: hamMouse.containsMouse ? Qt.alpha(Theme.bgElevated, 0.5) : "transparent"
                        Text { anchors.centerIn: parent; text: "󰍜"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 16; color: Theme.textPrimary }
                        MouseArea { id: hamMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.showSidebar = !root.showSidebar }
                    }

                    RowLayout {
                        spacing: 6
                        Rectangle {
                            width: 26; height: 18; radius: 5; color: Theme.accentPrimary
                            Text { anchors.centerIn: parent; text: "󰐊"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11; color: Theme.bgBase }
                        }
                        Text { text: "YouTube"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 14; font.bold: true; color: Theme.textPrimary }
                    }

                    Item { Layout.fillWidth: true }

                    Rectangle {
                        height: 38
                        Layout.preferredWidth: searchInput.activeFocus ? 440 : 350
                        radius: 19
                        color: Qt.alpha(Theme.bgBase, 0.42)
                        border.width: 1
                        border.color: searchInput.activeFocus ? Theme.accentPrimary : Qt.alpha(Theme.borderDefault, 0.42)
                        Behavior on Layout.preferredWidth { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

                        RowLayout {
                            anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 6; spacing: 8
                            TextInput {
                                id: searchInput; Layout.fillWidth: true
                                font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 12; color: Theme.textPrimary; clip: true; selectByMouse: true
                                Text { anchors.fill: parent; text: "Search (" + root.keybinds.search + ")"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 12; color: Theme.textSecondary; visible: !searchInput.text && !searchInput.activeFocus; verticalAlignment: Text.AlignVCenter }
                                Keys.onReturnPressed: { root.runSearch(searchInput.text); keyScope.forceActiveFocus() }
                                Keys.onEscapePressed: keyScope.forceActiveFocus()
                            }
                            Rectangle {
                                width: 42; height: 28; radius: 14; color: Qt.alpha(Theme.bgElevated, 0.55)
                                Text { anchors.centerIn: parent; text: "󰍉"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 14; color: Theme.textPrimary }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { root.runSearch(searchInput.text); keyScope.forceActiveFocus() } }
                            }
                        }
                    }

                    Item { Layout.fillWidth: true }

                    Rectangle {
                        width: 34; height: 34; radius: 10
                        color: root.showPreview ? Qt.alpha(Theme.accentPrimary, 0.16) : Qt.alpha(Theme.bgElevated, 0.32)
                        border.width: 1; border.color: root.showPreview ? Qt.alpha(Theme.accentPrimary, 0.45) : Qt.alpha(Theme.borderDefault, 0.38)
                        Text { anchors.centerIn: parent; text: "󰞘"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 14; color: root.showPreview ? Theme.accentPrimary : Theme.textSecondary }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.showPreview = !root.showPreview }
                    }

                    Rectangle {
                        width: 34; height: 34; radius: 10
                        color: root.isPinned ? Theme.accentPrimary : Qt.alpha(Theme.bgElevated, 0.32)
                        border.width: 1; border.color: root.isPinned ? Theme.accentPrimary : Qt.alpha(Theme.borderDefault, 0.38)
                        Text { anchors.centerIn: parent; text: "󰐃"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 14; color: root.isPinned ? Theme.bgBase : Theme.textSecondary }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.isPinned = !root.isPinned }
                    }

                    Rectangle {
                        width: 34; height: 34; radius: 10
                        color: root.keybindsOpen ? Theme.accentPrimary : Qt.alpha(Theme.bgElevated, 0.32)
                        border.width: 1; border.color: root.keybindsOpen ? Theme.accentPrimary : Qt.alpha(Theme.borderDefault, 0.38)
                        Text { anchors.centerIn: parent; text: "󰌌"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 14; color: root.keybindsOpen ? Theme.bgBase : Theme.textSecondary }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.keybindsOpen = !root.keybindsOpen }
                    }

                    Rectangle {
                        height: 34; width: brCookieTxt.implicitWidth + 16; radius: 10
                        color: brCookieMouse.containsMouse ? Qt.alpha(Theme.accentPrimary, 0.16) : Qt.alpha(Theme.bgElevated, 0.32)
                        border.width: 1; border.color: Qt.alpha(Theme.borderDefault, 0.38)
                        Text { id: brCookieTxt; anchors.centerIn: parent; text: "󰖟 " + root.cookieBrowser.toUpperCase(); font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 10; font.bold: true; color: Theme.textSecondary }
                        MouseArea { id: brCookieMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.cycleBrowser() }
                    }

                    Rectangle {
                        height: 34; width: qualityText.implicitWidth + 16; radius: 10
                        color: qualMouse.containsMouse ? Qt.alpha(Theme.accentPrimary, 0.16) : Qt.alpha(Theme.bgElevated, 0.32)
                        border.width: 1; border.color: Qt.alpha(Theme.borderDefault, 0.38)
                        Text { id: qualityText; anchors.centerIn: parent; text: "󰿎 " + root.qualityPreset.toUpperCase(); font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 10; font.bold: true; color: Theme.accentPrimary }
                        MouseArea {
                            id: qualMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (root.qualityPreset === "1080p") root.qualityPreset = "720p"
                                else if (root.qualityPreset === "720p") root.qualityPreset = "best"
                                else root.qualityPreset = "1080p"
                            }
                        }
                    }

                    Rectangle {
                        width: 34; height: 34; radius: 10
                        color: closeMouse.containsMouse ? Qt.alpha("#f38ba8", 0.22) : Qt.alpha(Theme.bgElevated, 0.32)
                        border.width: 1; border.color: closeMouse.containsMouse ? "#f38ba8" : Qt.alpha(Theme.borderDefault, 0.38)
                        Text { anchors.centerIn: parent; text: "󰅖"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 15; color: closeMouse.containsMouse ? "#f38ba8" : Theme.textSecondary }
                        MouseArea { id: closeMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.close() }
                    }
                }

                // 2. ПАНЕЛЬ 5 ВИЗУАЛЬНЫХ ФИДОВ
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Repeater {
                        model: [
                            { id: "row",      label: "ROW" },
                            { id: "grid",     label: "GRID" },
                            { id: "dual",     label: "DUAL 2-COL" },
                            { id: "split",    label: "SPLIT 2-IMG" },
                            { id: "magazine", label: "MAGAZINE 2-IMG" }
                        ]
                        delegate: Rectangle {
                            Layout.fillWidth: true; height: 30; radius: 9
                            property bool isActive: root.layoutMode === modelData.id
                            color: isActive ? Theme.accentPrimary : (modeMouse.containsMouse ? Qt.alpha(Theme.accentPrimary, 0.14) : Qt.alpha(Theme.bgBase, 0.38))
                            border.width: 1; border.color: isActive ? Theme.accentPrimary : Qt.alpha(Theme.borderDefault, 0.38)
                            scale: modeMouse.pressed ? 0.96 : 1.0
                            Behavior on color { ColorAnimation { duration: 140 } }
                            Behavior on scale { NumberAnimation { duration: 100 } }
                            Text { anchors.centerIn: parent; text: modelData.label; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 10; font.bold: true; color: parent.isActive ? Theme.bgBase : Theme.textPrimary }
                            MouseArea {
                                id: modeMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: { if (root.layoutMode !== modelData.id) { root.layoutMode = modelData.id; root.triggerFeedReveal() } }
                            }
                        }
                    }

                    Rectangle {
                        visible: root.activeTab === "recs" || root.activeTab === "local"
                        width: 34; height: 30; radius: 9
                        color: refMouse.containsMouse ? Qt.alpha(Theme.accentPrimary, 0.18) : Qt.alpha(Theme.bgBase, 0.38)
                        border.width: 1; border.color: Qt.alpha(Theme.borderDefault, 0.38)
                        Text { anchors.centerIn: parent; text: "󰑐"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 13; color: Theme.accentPrimary }
                        MouseArea { id: refMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.activeTab === "local" ? root.loadLocal() : root.loadRecs(true) }
                    }

                    Rectangle {
                        visible: root.activeTab === "history" && root.videosList.length > 0
                        height: 30; width: clrTxt.implicitWidth + 18; radius: 9
                        color: clrMouse.containsMouse ? Qt.alpha("#f38ba8", 0.24) : Qt.alpha(Theme.bgBase, 0.38)
                        border.width: 1; border.color: clrMouse.containsMouse ? "#f38ba8" : Qt.alpha(Theme.borderDefault, 0.38)
                        Text { id: clrTxt; anchors.centerIn: parent; text: "󰃢 Clear"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 10; font.bold: true; color: "#f38ba8" }
                        MouseArea { id: clrMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.clearHistory() }
                    }
                }

                // 3. ЦЕНТРАЛЬНАЯ ЗОНА
                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: root.showSidebar || root.showPreview ? 10 : 0

                    // ЛЕВАЯ НАВИГАЦИЯ
                    Rectangle {
                        Layout.preferredWidth: root.showSidebar ? 200 : 0
                        Layout.fillHeight: true
                        visible: Layout.preferredWidth > 1
                        radius: 15
                        color: Qt.alpha(Theme.bgElevated, 0.32)
                        border.width: 1; border.color: Qt.alpha(Theme.borderDefault, 0.38)
                        clip: true
                        Behavior on Layout.preferredWidth { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

                        ColumnLayout {
                            anchors.fill: parent; anchors.margins: 10; spacing: 4

                            Repeater {
                                model: [
                                    { tab: "recs",    label: "Home",          icon: "󰋜" },
                                    { tab: "feed",    label: "Subscriptions", icon: "󰑫" },
                                    { tab: "history", label: "History",       icon: "󰋚" },
                                    { tab: "local",   label: "Downloads MP4", icon: "󰈔" }
                                ]
                                delegate: Rectangle {
                                    Layout.fillWidth: true; height: 36; radius: 10
                                    property bool isActive: root.activeTab === modelData.tab && root.selectedChannelId === ""
                                    color: isActive ? Theme.accentPrimary : (srcMouse.containsMouse ? Qt.alpha(Theme.accentPrimary, 0.14) : "transparent")
                                    Behavior on color { ColorAnimation { duration: 130 } }
                                    RowLayout {
                                        anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10; spacing: 10
                                        Text { text: modelData.icon; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 15; color: parent.parent.isActive ? Theme.bgBase : Theme.accentPrimary }
                                        Text { Layout.fillWidth: true; text: modelData.label; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 12; font.bold: parent.parent.isActive; color: parent.parent.isActive ? Theme.bgBase : Theme.textPrimary; elide: Text.ElideRight }
                                    }
                                    MouseArea {
                                        id: srcMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (modelData.tab === "recs") root.loadRecs(false)
                                            else if (modelData.tab === "feed") root.loadFeed()
                                            else if (modelData.tab === "history") root.loadHistory()
                                            else root.loadLocal()
                                        }
                                    }
                                }
                            }

                            Rectangle { Layout.fillWidth: true; height: 1; Layout.topMargin: 4; Layout.bottomMargin: 4; color: Qt.alpha(Theme.borderDefault, 0.35) }
                            Text { text: "CHANNELS"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 9; font.bold: true; color: Theme.textSecondary }

                            ListView {
                                id: subsView; Layout.fillWidth: true; Layout.fillHeight: true; clip: true; spacing: 4; model: root.subsList
                                ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded; width: 4; contentItem: Rectangle { radius: 2; color: Qt.alpha(Theme.textSecondary, 0.45) } }
                                delegate: Rectangle {
                                    width: subsView.width; height: 32; radius: 10
                                    property bool isActive: root.selectedChannelId === modelData.id
                                    color: isActive ? Theme.accentPrimary : (subMouse.containsMouse ? Qt.alpha(Theme.accentPrimary, 0.14) : "transparent")
                                    RowLayout {
                                        anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 8; spacing: 8
                                        Text { text: "󰀄"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 13; color: parent.parent.isActive ? Theme.bgBase : Theme.textSecondary }
                                        Text { Layout.fillWidth: true; text: modelData.name; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11; font.bold: parent.parent.isActive; color: parent.parent.isActive ? Theme.bgBase : Theme.textPrimary; elide: Text.ElideRight }
                                        Text {
                                            visible: subMouse.containsMouse; text: "󰅖"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 12; color: parent.parent.isActive ? Theme.bgBase : "#f38ba8"
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: (e) => { e.accepted = true; root.removeSubscription(modelData.id) } }
                                        }
                                    }
                                    MouseArea { id: subMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.loadChannel(modelData) }
                                }
                            }

                            Rectangle {
                                Layout.fillWidth: true; height: 34; radius: 10
                                color: Qt.alpha(Theme.bgBase, 0.38); border.width: 1
                                border.color: addChannelInput.activeFocus ? Theme.accentPrimary : Qt.alpha(Theme.borderDefault, 0.38)
                                RowLayout {
                                    anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8; spacing: 6
                                    Text { text: "󰐕"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 13; color: Theme.accentPrimary }
                                    TextInput {
                                        id: addChannelInput; Layout.fillWidth: true; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11; color: Theme.textPrimary; clip: true
                                        Text { anchors.fill: parent; text: "@handle or URL"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 10; color: Theme.textSecondary; visible: !addChannelInput.text && !addChannelInput.activeFocus; verticalAlignment: Text.AlignVCenter }
                                        Keys.onReturnPressed: { root.addSubscription(addChannelInput.text); keyScope.forceActiveFocus() }
                                    }
                                }
                            }
                        }
                    }

                    // ЦЕНТРАЛЬНАЯ ЛЕНТА
                    Rectangle {
                        Layout.fillWidth: true; Layout.fillHeight: true; radius: 15
                        color: Qt.alpha(Theme.bgElevated, 0.32); border.width: 1; border.color: Qt.alpha(Theme.borderDefault, 0.38); clip: true

                        ColumnLayout {
                            anchors.centerIn: parent; visible: root.isLoading || root.videosList.length === 0; spacing: 8
                            Text { Layout.alignment: Qt.AlignHCenter; text: root.isLoading ? "󰦖" : "󰗃"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 30; color: Theme.accentPrimary }
                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: root.isLoading ? "Fetching videos..." : (root.activeTab === "local" ? "No local MP4 files in ~/Videos/YouTube" : "No videos found")
                                font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 12; color: Theme.textSecondary
                            }
                        }

                        Item {
                            id: feedContainer
                            anchors.fill: parent; anchors.margins: 8
                            visible: !root.isLoading && root.videosList.length > 0
                            property real revealY: 0
                            transform: Translate { y: feedContainer.revealY }

                            ParallelAnimation {
                                id: feedRevealAnim
                                NumberAnimation { target: feedContainer; property: "opacity"; from: 0.0; to: 1.0; duration: 220; easing.type: Easing.OutCubic }
                                NumberAnimation { target: feedContainer; property: "revealY"; from: 12; to: 0; duration: 260; easing.type: Easing.OutCubic }
                                NumberAnimation { target: feedContainer; property: "scale"; from: 0.97; to: 1.0; duration: 290; easing.type: Easing.OutBack; easing.overshoot: 1.08 }
                            }

                            GridView {
                                id: videoGridView
                                anchors.fill: parent
                                model: root.videosList
                                currentIndex: root.currentIndex
                                clip: true

                                readonly property int cols: root.layoutMode === "grid" ? 3 : ((root.layoutMode === "dual" || root.layoutMode === "split") ? 2 : 1)
                                cellWidth: Math.floor(width / cols)
                                cellHeight: {
                                    if (root.layoutMode === "row") return 76
                                    if (root.layoutMode === "grid") return 190
                                    if (root.layoutMode === "dual") return 245
                                    if (root.layoutMode === "split") return 210
                                    return 152
                                }

                                ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded; width: 4; contentItem: Rectangle { radius: 2; color: Qt.alpha(Theme.textSecondary, 0.45) } }

                                delegate: Item {
                                    width: videoGridView.cellWidth
                                    height: videoGridView.cellHeight
                                    property bool isSelected: index === root.currentIndex

                                    Rectangle {
                                        anchors.fill: parent; anchors.margins: 4; radius: 12
                                        color: parent.isSelected ? Theme.accentPrimary : (itemMouse.containsMouse ? Qt.alpha(Theme.accentPrimary, 0.14) : Qt.alpha(Theme.bgBase, 0.24))
                                        border.width: 1; border.color: parent.isSelected ? Theme.accentPrimary : Qt.alpha(Theme.borderDefault, 0.25)
                                        scale: itemMouse.pressed ? 0.98 : (itemMouse.containsMouse && !parent.isSelected ? 1.012 : 1.0)
                                        Behavior on color { ColorAnimation { duration: 140 } }
                                        Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutBack } }

                                        // ROW
                                        RowLayout {
                                            visible: root.layoutMode === "row"
                                            anchors.fill: parent; anchors.margins: 8; spacing: 10
                                            Rectangle {
                                                width: 102; height: 58; radius: 8; color: Qt.alpha(Theme.bgBase, 0.45); clip: true
                                                Image { anchors.fill: parent; source: modelData.thumbnail; fillMode: Image.PreserveAspectCrop; asynchronous: true; opacity: status === Image.Ready ? 1.0 : 0.0; Behavior on opacity { NumberAnimation { duration: 180 } } }
                                                Rectangle { anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: 4; width: d1.implicitWidth + 8; height: 16; radius: 6; color: Qt.alpha(Theme.bgBase, 0.85); Text { id: d1; anchors.centerIn: parent; text: modelData.duration; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 9; font.bold: true; color: Theme.textPrimary } }
                                            }
                                            ColumnLayout {
                                                Layout.fillWidth: true; spacing: 4
                                                Text { Layout.fillWidth: true; text: modelData.title; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 12; font.bold: isSelected; color: isSelected ? Theme.bgBase : Theme.textPrimary; elide: Text.ElideRight; maximumLineCount: 2; wrapMode: Text.WordWrap }
                                                Text { Layout.fillWidth: true; text: modelData.channel + (modelData.published ? " • " + modelData.published : ""); font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 10; color: isSelected ? Qt.alpha(Theme.bgBase, 0.82) : Theme.textSecondary; elide: Text.ElideRight }
                                            }
                                        }

                                        // GRID & DUAL 2-COL
                                        ColumnLayout {
                                            visible: root.layoutMode === "grid" || root.layoutMode === "dual"
                                            anchors.fill: parent; anchors.margins: 8; spacing: 7
                                            Rectangle {
                                                Layout.fillWidth: true; Layout.fillHeight: true; radius: 9; color: Qt.alpha(Theme.bgBase, 0.45); clip: true
                                                Image { anchors.fill: parent; source: modelData.thumbnail; fillMode: Image.PreserveAspectCrop; asynchronous: true; opacity: status === Image.Ready ? 1.0 : 0.0; Behavior on opacity { NumberAnimation { duration: 180 } } }
                                                Rectangle { anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: 5; width: d2.implicitWidth + 8; height: 16; radius: 6; color: Qt.alpha(Theme.bgBase, 0.85); Text { id: d2; anchors.centerIn: parent; text: modelData.duration; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 9; font.bold: true; color: Theme.textPrimary } }
                                            }
                                            RowLayout {
                                                Layout.fillWidth: true; spacing: 8
                                                Rectangle {
                                                    width: 26; height: 26; radius: 13; Layout.alignment: Qt.AlignTop
                                                    color: isSelected ? Qt.alpha(Theme.bgBase, 0.22) : Qt.alpha(Theme.accentPrimary, 0.22)
                                                    Text { anchors.centerIn: parent; text: (modelData.channel && modelData.channel.length > 0) ? modelData.channel[0].toUpperCase() : "Y"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11; font.bold: true; color: isSelected ? Theme.bgBase : Theme.accentPrimary }
                                                }
                                                ColumnLayout {
                                                    Layout.fillWidth: true; spacing: 2
                                                    Text { Layout.fillWidth: true; text: modelData.title; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11; font.bold: true; color: isSelected ? Theme.bgBase : Theme.textPrimary; elide: Text.ElideRight; maximumLineCount: 2; wrapMode: Text.WordWrap }
                                                    Text { Layout.fillWidth: true; text: modelData.channel + (modelData.published ? " • " + modelData.published : ""); font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 9; color: isSelected ? Qt.alpha(Theme.bgBase, 0.82) : Theme.textSecondary; elide: Text.ElideRight }
                                                }
                                            }
                                        }

                                        // SPLIT 2-IMG
                                        ColumnLayout {
                                            visible: root.layoutMode === "split"
                                            anchors.fill: parent; anchors.margins: 8; spacing: 7
                                            RowLayout {
                                                Layout.fillWidth: true; Layout.fillHeight: true; spacing: 6
                                                Rectangle {
                                                    Layout.fillWidth: true; Layout.fillHeight: true; radius: 8; color: Qt.alpha(Theme.bgBase, 0.45); clip: true
                                                    Image { anchors.fill: parent; source: modelData.thumbnail; fillMode: Image.PreserveAspectCrop; asynchronous: true; opacity: status === Image.Ready ? 1.0 : 0.0; Behavior on opacity { NumberAnimation { duration: 180 } } }
                                                }
                                                Rectangle {
                                                    Layout.fillWidth: true; Layout.fillHeight: true; radius: 8; color: Qt.alpha(Theme.bgBase, 0.45); clip: true
                                                    Image { anchors.fill: parent; source: modelData.thumbAlt || modelData.thumbnail; fillMode: Image.PreserveAspectCrop; asynchronous: true; opacity: status === Image.Ready ? 1.0 : 0.0; Behavior on opacity { NumberAnimation { duration: 180 } } }
                                                    Rectangle { anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: 4; width: d3.implicitWidth + 8; height: 16; radius: 6; color: Qt.alpha(Theme.bgBase, 0.85); Text { id: d3; anchors.centerIn: parent; text: modelData.duration; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 9; font.bold: true; color: Theme.textPrimary } }
                                                }
                                            }
                                            Text { Layout.fillWidth: true; text: modelData.title; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11; font.bold: true; color: isSelected ? Theme.bgBase : Theme.textPrimary; elide: Text.ElideRight; maximumLineCount: 2; wrapMode: Text.WordWrap }
                                            Text { Layout.fillWidth: true; text: modelData.channel; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 9; color: isSelected ? Qt.alpha(Theme.bgBase, 0.82) : Theme.textSecondary; elide: Text.ElideRight }
                                        }

                                        // MAGAZINE 2-IMG
                                        RowLayout {
                                            visible: root.layoutMode === "magazine"
                                            anchors.fill: parent; anchors.margins: 10; spacing: 10
                                            Rectangle {
                                                width: 195; Layout.fillHeight: true; radius: 9; color: Qt.alpha(Theme.bgBase, 0.45); clip: true
                                                Image { anchors.fill: parent; source: modelData.thumbnail; fillMode: Image.PreserveAspectCrop; asynchronous: true; opacity: status === Image.Ready ? 1.0 : 0.0; Behavior on opacity { NumberAnimation { duration: 180 } } }
                                                Rectangle { anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: 5; width: d4.implicitWidth + 8; height: 16; radius: 6; color: Qt.alpha(Theme.bgBase, 0.85); Text { id: d4; anchors.centerIn: parent; text: modelData.duration; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 9; font.bold: true; color: Theme.textPrimary } }
                                            }
                                            Rectangle {
                                                width: 120; Layout.fillHeight: true; radius: 9; color: Qt.alpha(Theme.bgBase, 0.45); clip: true
                                                Image { anchors.fill: parent; source: modelData.thumbAlt || modelData.thumbnail; fillMode: Image.PreserveAspectCrop; asynchronous: true; opacity: status === Image.Ready ? 1.0 : 0.0; Behavior on opacity { NumberAnimation { duration: 180 } } }
                                            }
                                            ColumnLayout {
                                                Layout.fillWidth: true; Layout.fillHeight: true; spacing: 6
                                                Text { Layout.fillWidth: true; text: modelData.title; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 13; font.bold: true; color: isSelected ? Theme.bgBase : Theme.textPrimary; elide: Text.ElideRight; maximumLineCount: 3; wrapMode: Text.WordWrap }
                                                Text { Layout.fillWidth: true; text: modelData.channel + (modelData.published ? " • " + modelData.published : ""); font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 10; color: isSelected ? Qt.alpha(Theme.bgBase, 0.85) : Theme.accentPrimary; elide: Text.ElideRight }
                                                Item { Layout.fillHeight: true }
                                            }
                                        }

                                        MouseArea {
                                            id: itemMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                            onClicked: root.currentIndex = index
                                            onDoubleClicked: root.playInline(modelData)
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // ПРАВЫЙ МИКРО-САЙДБАР: ВИДЕО ВМЕСТО ФОТО + КОНТРОЛЛЕРЫ ПОД ВИДЕО
                    Rectangle {
                        Layout.preferredWidth: root.showPreview ? 320 : 0
                        Layout.fillHeight: true
                        visible: Layout.preferredWidth > 1
                        radius: 15
                        color: Qt.alpha(Theme.bgElevated, 0.32)
                        border.width: 1; border.color: Qt.alpha(Theme.borderDefault, 0.38)
                        clip: true
                        Behavior on Layout.preferredWidth { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }

                        ColumnLayout {
                            anchors.fill: parent; anchors.margins: 12; spacing: 8

                            // 1. 16:9 ЭКРАН: ФОТО ИЛИ ВСТРОЕННОЕ ВИДЕО QML
                            Rectangle {
                                Layout.fillWidth: true
                                height: 168
                                radius: 11
                                color: Qt.alpha(Theme.bgBase, 0.55)
                                border.width: 1
                                border.color: root.inlineHasMedia ? Theme.accentPrimary : Qt.alpha(Theme.borderDefault, 0.35)
                                clip: true

                                // Обложка, пока встроенное видео не играет
                                Image {
                                    anchors.fill: parent
                                    visible: !root.inlineHasMedia
                                    source: root.selectedVideo ? root.selectedVideo.thumbnail : ""
                                    fillMode: Image.PreserveAspectCrop
                                    asynchronous: true
                                    opacity: status === Image.Ready ? 1.0 : 0.0
                                    Behavior on opacity { NumberAnimation { duration: 200 } }
                                }

                                // Встроенный видеоплеер Quickshell
                                VideoOutput {
                                    id: inlineVideoOut
                                    anchors.fill: parent
                                    fillMode: VideoOutput.PreserveAspectCrop
                                    visible: root.inlineHasMedia
                                }

                                // Индикатор загрузки потока
                                Rectangle {
                                    anchors.fill: parent
                                    visible: root.isResolvingStream
                                    color: Qt.alpha(Theme.bgBase, 0.65)
                                    Text {
                                        anchors.centerIn: parent
                                        text: "󰦖 Loading stream..."
                                        font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11; font.bold: true; color: Theme.accentPrimary
                                    }
                                }

                                // Клик по видео ставит на паузу / играет
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (root.inlineHasMedia) {
                                            if (inlinePlayer.playbackState === MediaPlayer.PlayingState) inlinePlayer.pause()
                                            else inlinePlayer.play()
                                        } else if (root.selectedVideo) {
                                            root.playInline(root.selectedVideo)
                                        }
                                    }
                                }
                            }

                            // 2. МИКРО-КОНТРОЛЛЕРЫ ПОД ВИДЕО (работают и для QML-плеера, и для внешнего mpv)
                            Rectangle {
                                visible: root.inlineHasMedia || root.mpvState.running
                                Layout.fillWidth: true
                                height: ctrlCol.implicitHeight + 14
                                radius: 11
                                color: Qt.alpha(Theme.bgBase, 0.48)
                                border.width: 1
                                border.color: Qt.alpha(Theme.accentPrimary, 0.40)

                                property bool useMpv: !root.inlineHasMedia && root.mpvState.running

                                ColumnLayout {
                                    id: ctrlCol
                                    anchors.fill: parent; anchors.margins: 7; spacing: 6

                                    RowLayout {
                                        Layout.fillWidth: true
                                        Text {
                                            text: parent.parent.parent.useMpv ? (root.mpvState.hasVideo ? "󰐊 MPV" : "󰋋 MPV BG") : "󰐊 QML PLAYER"
                                            font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 9; font.bold: true; color: Theme.accentPrimary
                                        }
                                        Item { Layout.fillWidth: true }
                                        Text {
                                            text: parent.parent.parent.useMpv
                                                  ? ((root.mpvState.posStr || "0:00") + " / " + (root.mpvState.durStr || "0:00"))
                                                  : (root.fmtMs(inlinePlayer.position) + " / " + root.fmtMs(inlinePlayer.duration))
                                            font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 9; color: Theme.textSecondary
                                        }
                                    }

                                    // Кликабельный прогресс-бар
                                    Rectangle {
                                        Layout.fillWidth: true; height: 5; radius: 2.5; color: Qt.alpha(Theme.borderDefault, 0.4)
                                        Rectangle {
                                            height: 5; radius: 2.5; color: Theme.accentPrimary
                                            width: {
                                                if (parent.parent.parent.useMpv) {
                                                    return (root.mpvState.dur > 0) ? parent.width * Math.min(1.0, root.mpvState.pos / root.mpvState.dur) : 0
                                                }
                                                return (inlinePlayer.duration > 0) ? parent.width * Math.min(1.0, inlinePlayer.position / inlinePlayer.duration) : 0
                                            }
                                        }
                                        MouseArea {
                                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                            onClicked: (mouse) => {
                                                var ratio = Math.max(0, Math.min(1, mouse.x / width))
                                                if (parent.parent.parent.useMpv && root.mpvState.dur > 0) {
                                                    root.sendMpv("seek-abs", ratio * root.mpvState.dur)
                                                } else if (inlinePlayer.duration > 0) {
                                                    inlinePlayer.position = Math.floor(ratio * inlinePlayer.duration)
                                                }
                                            }
                                        }
                                    }

                                    RowLayout {
                                        Layout.fillWidth: true; spacing: 4
                                        // -10s
                                        Rectangle {
                                            Layout.fillWidth: true; height: 24; radius: 6; color: Qt.alpha(Theme.bgElevated, 0.55)
                                            Text { anchors.centerIn: parent; text: "󰒮"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11; color: Theme.textPrimary }
                                            MouseArea {
                                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                onClicked: parent.parent.parent.parent.useMpv ? root.sendMpv("seek", "-10") : (inlinePlayer.position = Math.max(0, inlinePlayer.position - 10000))
                                            }
                                        }
                                        // Play/Pause
                                        Rectangle {
                                            Layout.fillWidth: true; height: 24; radius: 6; color: Theme.accentPrimary
                                            Text {
                                                anchors.centerIn: parent
                                                text: parent.parent.parent.parent.useMpv
                                                      ? (root.mpvState.paused ? "󰐊" : "󰏤")
                                                      : (inlinePlayer.playbackState === MediaPlayer.PlayingState ? "󰏤" : "󰐊")
                                                font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11; color: Theme.bgBase
                                            }
                                            MouseArea {
                                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    if (parent.parent.parent.parent.useMpv) root.sendMpv("toggle-pause", "")
                                                    else if (inlinePlayer.playbackState === MediaPlayer.PlayingState) inlinePlayer.pause()
                                                    else inlinePlayer.play()
                                                }
                                            }
                                        }
                                        // +10s
                                        Rectangle {
                                            Layout.fillWidth: true; height: 24; radius: 6; color: Qt.alpha(Theme.bgElevated, 0.55)
                                            Text { anchors.centerIn: parent; text: "󰒭"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11; color: Theme.textPrimary }
                                            MouseArea {
                                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                onClicked: parent.parent.parent.parent.useMpv ? root.sendMpv("seek", "10") : (inlinePlayer.position = Math.min(inlinePlayer.duration, inlinePlayer.position + 10000))
                                            }
                                        }
                                        // Speed cycle 1x / 1.5x / 2x
                                        Rectangle {
                                            Layout.fillWidth: true; height: 24; radius: 6; color: Qt.alpha(Theme.bgElevated, 0.55)
                                            Text {
                                                anchors.centerIn: parent
                                                text: (parent.parent.parent.parent.useMpv ? root.mpvState.speed : inlinePlayer.playbackRate).toFixed(1) + "x"
                                                font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 9; font.bold: true; color: Theme.accentPrimary
                                            }
                                            MouseArea {
                                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    if (parent.parent.parent.parent.useMpv) {
                                                        var nextS = root.mpvState.speed < 1.4 ? "1.5" : (root.mpvState.speed < 1.9 ? "2.0" : "1.0")
                                                        root.sendMpv("speed", nextS)
                                                    } else {
                                                        inlinePlayer.playbackRate = inlinePlayer.playbackRate < 1.4 ? 1.5 : (inlinePlayer.playbackRate < 1.9 ? 2.0 : 1.0)
                                                    }
                                                }
                                            }
                                        }
                                        // Stop
                                        Rectangle {
                                            Layout.fillWidth: true; height: 24; radius: 6; color: Qt.alpha("#f38ba8", 0.22); border.width: 1; border.color: "#f38ba8"
                                            Text { anchors.centerIn: parent; text: "󰓛"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11; color: "#f38ba8" }
                                            MouseArea {
                                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    inlinePlayer.stop()
                                                    if (root.mpvState.running) root.sendMpv("quit", "")
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            Text {
                                visible: root.selectedVideo !== null || root.inlineHasMedia
                                Layout.fillWidth: true
                                text: root.inlineHasMedia ? root.inlineTitle : (root.selectedVideo ? root.selectedVideo.title : "")
                                font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 12; font.bold: true; color: Theme.textPrimary; wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight
                            }
                            Text {
                                visible: root.selectedVideo !== null
                                Layout.fillWidth: true; text: root.selectedVideo ? root.selectedVideo.channel : ""
                                font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11; color: Theme.accentPrimary; elide: Text.ElideRight
                            }

                            Text {
                                visible: root.errorText !== ""
                                Layout.fillWidth: true; text: "󰅙 " + root.errorText
                                font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 10; color: "#f38ba8"; wrapMode: Text.WordWrap
                            }

                            Item { Layout.fillHeight: true }

                            // ГЛАВНАЯ КНОПКА: СМОТРЕТЬ ВНУТРИ QUICKSHELL
                            Rectangle {
                                visible: root.selectedVideo !== null
                                Layout.fillWidth: true; height: 36; radius: 11; color: Theme.accentPrimary
                                Text { anchors.centerIn: parent; text: "󰐊  WATCH HERE"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 12; font.bold: true; color: Theme.bgBase }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.playInline(root.selectedVideo) }
                            }

                            // ОТДЕЛЬНЫЕ КНОПКИ ВНЕШНЕГО MPV
                            RowLayout {
                                visible: root.selectedVideo !== null
                                Layout.fillWidth: true; spacing: 8
                                Rectangle {
                                    Layout.fillWidth: true; height: 32; radius: 10
                                    color: mpvMouse.containsMouse ? Qt.alpha(Theme.accentPrimary, 0.18) : Qt.alpha(Theme.bgBase, 0.38)
                                    border.width: 1; border.color: Qt.alpha(Theme.borderDefault, 0.38)
                                    Text { anchors.centerIn: parent; text: "󰐊 MPV"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11; color: Theme.textPrimary }
                                    MouseArea { id: mpvMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.playExternalMpv(root.selectedVideo, "normal") }
                                }
                                Rectangle {
                                    Layout.fillWidth: true; height: 32; radius: 10
                                    color: pipMouse.containsMouse ? Qt.alpha(Theme.accentPrimary, 0.18) : Qt.alpha(Theme.bgBase, 0.38)
                                    border.width: 1; border.color: Qt.alpha(Theme.borderDefault, 0.38)
                                    Text { anchors.centerIn: parent; text: "󰖲 PiP"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11; color: Theme.textPrimary }
                                    MouseArea { id: pipMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.playExternalMpv(root.selectedVideo, "pip") }
                                }
                            }

                            RowLayout {
                                visible: root.selectedVideo !== null
                                Layout.fillWidth: true; spacing: 8
                                Rectangle {
                                    Layout.fillWidth: true; height: 32; radius: 10
                                    color: audMouse.containsMouse ? Qt.alpha(Theme.accentPrimary, 0.18) : Qt.alpha(Theme.bgBase, 0.38)
                                    border.width: 1; border.color: Qt.alpha(Theme.borderDefault, 0.38)
                                    Text { anchors.centerIn: parent; text: "󰋋 Audio"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11; color: Theme.textPrimary }
                                    MouseArea { id: audMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.playExternalMpv(root.selectedVideo, "audio") }
                                }
                                Rectangle {
                                    visible: root.selectedVideo && !root.selectedVideo.isLocal
                                    Layout.fillWidth: true; height: 32; radius: 10
                                    color: dlMouse.containsMouse ? Qt.alpha(Theme.accentPrimary, 0.18) : Qt.alpha(Theme.bgBase, 0.38)
                                    border.width: 1; border.color: Qt.alpha(Theme.accentPrimary, 0.35)
                                    Text { anchors.centerIn: parent; text: root.isDownloading ? "󰦖 ..." : "󰇚 MP4"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11; font.bold: true; color: Theme.accentPrimary }
                                    MouseArea { id: dlMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.downloadVideo(root.selectedVideo) }
                                }
                            }
                        }
                    }
                }
            }

            // МОДАЛЬНОЕ МЕНЮ КЕЙБИНДОВ
            Rectangle {
                anchors.fill: parent; visible: root.keybindsOpen; radius: 22; color: Qt.alpha(Theme.bgBase, 0.72)
                MouseArea { anchors.fill: parent; onClicked: { root.capturingAction = ""; root.keybindsOpen = false } }

                Rectangle {
                    anchors.centerIn: parent; width: 420; height: 440; radius: 18
                    color: Qt.alpha(Theme.bgElevated, 0.85); border.width: 1; border.color: Qt.alpha(Theme.accentPrimary, 0.38)
                    MouseArea { anchors.fill: parent }

                    ColumnLayout {
                        anchors.fill: parent; anchors.margins: 16; spacing: 10
                        RowLayout {
                            Layout.fillWidth: true
                            Text { text: "󰌌  KEYBINDS"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 13; font.bold: true; color: Theme.textPrimary }
                            Item { Layout.fillWidth: true }
                            Rectangle {
                                height: 26; width: rstTxt.implicitWidth + 14; radius: 8; color: Qt.alpha(Theme.bgBase, 0.55); border.width: 1; border.color: Qt.alpha(Theme.borderDefault, 0.38)
                                Text { id: rstTxt; anchors.centerIn: parent; text: "Reset"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 10; color: Theme.textSecondary }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.saveKeybinds(Object.assign({}, root.defaultKeybinds)) }
                            }
                            Rectangle {
                                width: 26; height: 26; radius: 8; color: Qt.alpha("#f38ba8", 0.2)
                                Text { anchors.centerIn: parent; text: "󰅖"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 12; color: "#f38ba8" }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { root.capturingAction = ""; root.keybindsOpen = false } }
                            }
                        }

                        ListView {
                            Layout.fillWidth: true; Layout.fillHeight: true; spacing: 6; clip: true
                            model: [
                                { key: "play",          label: "Watch Inline (Sidebar)" },
                                { key: "pip",           label: "External MPV (PiP)" },
                                { key: "audio",         label: "External MPV (Audio)" },
                                { key: "download",      label: "Download MP4" },
                                { key: "browser",       label: "Open in Browser" },
                                { key: "search",        label: "Focus Search" },
                                { key: "pin",           label: "Pin Overlay" },
                                { key: "toggleSidebar", label: "Toggle Left Panel" },
                                { key: "togglePreview", label: "Toggle Preview Panel" }
                            ]
                            delegate: Rectangle {
                                width: ListView.view.width; height: 34; radius: 10
                                property bool isCap: root.capturingAction === modelData.key
                                color: isCap ? Qt.alpha(Theme.accentPrimary, 0.22) : Qt.alpha(Theme.bgBase, 0.45)
                                border.width: 1; border.color: isCap ? Theme.accentPrimary : Qt.alpha(Theme.borderDefault, 0.35)
                                RowLayout {
                                    anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12
                                    Text { Layout.fillWidth: true; text: modelData.label; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11; color: Theme.textPrimary }
                                    Rectangle {
                                        height: 22; width: kbVal.implicitWidth + 14; radius: 6; color: isCap ? Theme.accentPrimary : Qt.alpha(Theme.bgElevated, 0.7)
                                        Text { id: kbVal; anchors.centerIn: parent; text: isCap ? "Press key..." : (root.keybinds[modelData.key] || ""); font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 10; font.bold: true; color: isCap ? Theme.bgBase : Theme.accentPrimary }
                                    }
                                }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.capturingAction = modelData.key }
                            }
                        }
                    }
                }
            }
        }
    }
}
