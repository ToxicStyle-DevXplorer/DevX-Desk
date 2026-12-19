// =========================================================================
// [Core] DEVX SHORTCUTS DOCK («Ярлыки приложений»)
// Modular TikTok Manga-Edit bottom dock (SHATTER // KINETIC FRACTURE + Katana Slash)
// - Live syncs settings with ~/.config/quickshell/devx-ui.json
// - Portable pinned apps config in ~/.config/quickshell/shortcuts.json
// - Tracks Hyprland running windows & special:minimized windows for 1-click restore
// - Mode 5 ("dock_off") completely unmounts PanelWindows, stops timers & frees exclusiveZone
// =========================================================================
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "../../theme"
import "../../services"

Scope {
    id: dockRoot

    readonly property string uiCfgPath: Quickshell.env("HOME") + "/.config/quickshell/devx-ui.json"
    readonly property string shortcutsCfgPath: Quickshell.env("HOME") + "/.config/quickshell/shortcuts.json"

    // --- Dock Settings (live synced from devx-ui.json) ---
    // Launch modes: kinetic_bounce | katana_slash | shatter_pulse | glitch_zoom | dock_off
    property string dockLaunchAnim: "katana_slash"
    property bool dockAnimStatic: false
    // Hover modes: jump | magnify | hybrid | static
    property string dockHoverMode: "hybrid"
    property int dockIconSize: 46
    property bool dockAutoHide: false

    readonly property bool dockOff: dockLaunchAnim === "dock_off"

    // --- Context Menu State ---
    property bool ctxMenuOpen: false
    property var ctxApp: null
    property real ctxAnchorX: 0
    property var activePanelItem: null

    // --- Panel Impact Flash (one-shot when launching an app) ---
    property real panelPulse: 0.0
    SequentialAnimation {
        id: panelPulseAnim
        NumberAnimation { target: dockRoot; property: "panelPulse"; from: 0.0; to: 1.0; duration: 48; easing.type: Easing.OutQuad }
        NumberAnimation { target: dockRoot; property: "panelPulse"; to: 0.0; duration: Math.max(120, Theme.uiDur(260)); easing.type: Easing.OutExpo }
    }
    function triggerPanelPulse() {
        if (dockAnimStatic || Theme.uiPerfMode || Theme.uiReduceMotion) return;
        panelPulseAnim.restart();
    }

    // --- Portable Default Pinned Shortcuts (no machine-specific paths) ---
    readonly property var defaultPinnedList: [
        { id: "kitty",                name: "Terminal",   exec: "kitty",              icon: "kitty",                 wmClass: "kitty",                 glyph: "\uf120" },
        { id: "firefox",              name: "Browser",    exec: "firefox",            icon: "firefox",               wmClass: "firefox",               glyph: "\uf269" },
        { id: "dolphin",              name: "Files",      exec: "dolphin",            icon: "system-file-manager",   wmClass: "dolphin",               glyph: "\uf07c" },
        { id: "code",                 name: "Code",       exec: "code",               icon: "visual-studio-code",    wmClass: "code",                  glyph: "\uf121" },
        { id: "org.telegram.desktop", name: "Telegram",   exec: "telegram-desktop",   icon: "telegram",              wmClass: "org.telegram.desktop",  glyph: "\uf2c6" },
        { id: "devx-settings",        name: "Настройки",  exec: "quickshell ipc call settings toggle", icon: "preferences-system", wmClass: "devx-settings", glyph: "\uf013" }
    ]

    property var pinnedList: []
    property var hyprClients: []
    property string activeWindowAddr: ""
    property int activeWorkspaceId: 1
    property var mergedItems: []

    // --- Lookup DesktopEntries safely ---
    function lookupDesktopEntry(idOrClass) {
        if (!idOrClass) return null;
        let q = String(idOrClass).toLowerCase();
        try {
            if (typeof DesktopEntries !== "undefined" && DesktopEntries) {
                if (typeof DesktopEntries.heuristicLookup === "function") {
                    let h = DesktopEntries.heuristicLookup(idOrClass);
                    if (h) return h;
                }
                let vals = DesktopEntries.applications ? DesktopEntries.applications.values : [];
                for (let i = 0; i < vals.length; i++) {
                    let e = vals[i];
                    if (!e) continue;
                    let eid = (e.id || "").toLowerCase();
                    let ename = (e.name || "").toLowerCase();
                    if (eid === q || eid === (q + ".desktop") || ename === q) return e;
                }
            }
        } catch (err) {}
        return null;
    }

    function normalizeClass(str) {
        if (!str) return "";
        return String(str).toLowerCase().replace(/\.desktop$/, "").trim();
    }

    function clientMatchesItem(client, item) {
        let cCls = normalizeClass(client["class"] || client.initialClass || "");
        if (!cCls) return false;
        let iCls = normalizeClass(item.wmClass || item.id || "");
        let iId = normalizeClass(item.id || "");
        let iExec = normalizeClass((item.exec || "").split(" ")[0]);
        if (cCls === iCls || cCls === iId || (iExec !== "" && cCls === iExec)) return true;
        if (iCls.length >= 4 && (cCls.indexOf(iCls) !== -1 || iCls.indexOf(cCls) !== -1)) return true;
        return false;
    }

    function rebuildMergedItems() {
        let base = (pinnedList && pinnedList.length > 0) ? pinnedList : defaultPinnedList;
        let clients = hyprClients || [];
        let matchedAddrs = {};
        let out = [];

        // 1. Pinned apps enriched with DesktopEntries + live Hyprland running/minimized state
        for (let i = 0; i < base.length; i++) {
            let raw = base[i];
            if (!raw || (!raw.id && !raw.exec)) continue;
            let de = lookupDesktopEntry(raw.id || raw.wmClass || raw.exec);
            let item = {
                id: raw.id || normalizeClass(raw.wmClass || raw.exec),
                name: raw.name || (de ? de.name : raw.id),
                exec: raw.exec || "",
                icon: (de && de.icon) ? de.icon : (raw.icon || ""),
                wmClass: raw.wmClass || raw.id || "",
                glyph: raw.glyph || "",
                pinned: true,
                separatorBefore: false,
                running: false,
                minimized: false,
                focused: false,
                windowAddress: "",
                minimizedAddress: ""
            };

            for (let j = 0; j < clients.length; j++) {
                let c = clients[j];
                if (!c || !c.address) continue;
                if (clientMatchesItem(c, item)) {
                    matchedAddrs[c.address] = true;
                    let wsName = (c.workspace && c.workspace.name) ? String(c.workspace.name) : "";
                    let isMin = wsName === "special:minimized";
                    if (isMin) {
                        item.minimized = true;
                        if (!item.minimizedAddress) item.minimizedAddress = c.address;
                    } else {
                        item.running = true;
                        if (!item.windowAddress || c.address === activeWindowAddr) item.windowAddress = c.address;
                    }
                    if (c.address === activeWindowAddr) item.focused = true;
                }
            }
            out.push(item);
        }

        // 2. Unpinned running or minimized windows (grouped by class, so ANY minimized app can be restored from the Dock!)
        let extraByClass = {};
        let extraOrder = [];
        for (let j = 0; j < clients.length; j++) {
            let c = clients[j];
            if (!c || !c.address || matchedAddrs[c.address]) continue;
            let cls = c["class"] || c.initialClass || "";
            if (!cls) continue;
            let key = normalizeClass(cls);
            let wsName = (c.workspace && c.workspace.name) ? String(c.workspace.name) : "";
            let isMin = wsName === "special:minimized";

            if (!extraByClass[key]) {
                let de = lookupDesktopEntry(cls);
                extraByClass[key] = {
                    id: de ? (de.id || key) : key,
                    name: de ? de.name : (cls.charAt(0).toUpperCase() + cls.slice(1)),
                    exec: cls,
                    icon: de ? (de.icon || cls) : cls,
                    wmClass: cls,
                    glyph: "",
                    pinned: false,
                    separatorBefore: extraOrder.length === 0,
                    running: !isMin,
                    minimized: isMin,
                    focused: c.address === activeWindowAddr,
                    windowAddress: isMin ? "" : c.address,
                    minimizedAddress: isMin ? c.address : ""
                };
                extraOrder.push(key);
            } else {
                let ex = extraByClass[key];
                if (isMin) {
                    ex.minimized = true;
                    if (!ex.minimizedAddress) ex.minimizedAddress = c.address;
                } else {
                    ex.running = true;
                    if (!ex.windowAddress || c.address === activeWindowAddr) ex.windowAddress = c.address;
                }
                if (c.address === activeWindowAddr) ex.focused = true;
            }
        }
        for (let k = 0; k < extraOrder.length; k++) {
            out.push(extraByClass[extraOrder[k]]);
        }

        mergedItems = out;
    }

    // --- Actions (LMB / RMB) ---
    function launchNewInstance(app) {
        if (!app) return;
        let cmd = (app.exec || "").trim();
        if (cmd.startsWith("quickshell ")) {
            Quickshell.execDetached(["sh", "-c", cmd]);
            return;
        }
        let de = lookupDesktopEntry(app.id || app.wmClass);
        if (de && typeof de.execute === "function") {
            try {
                de.execute();
                return;
            } catch (err) {}
        }
        if (cmd !== "") {
            Quickshell.execDetached(["sh", "-c", cmd + " >/dev/null 2>&1 &"]);
        }
    }

    function restoreMinimizedApp(app) {
        if (!app || !app.minimizedAddress) return;
        let ws = (Hyprland.focusedWorkspace && Hyprland.focusedWorkspace.id > 0)
                 ? Hyprland.focusedWorkspace.id
                 : Math.max(1, activeWorkspaceId);
        let addr = app.minimizedAddress;
        Quickshell.execDetached([
            "hyprctl", "--batch",
            "dispatch movetoworkspace " + ws + ",address:" + addr + " ; dispatch focuswindow address:" + addr
        ]);
        refreshClientsDebounce.restart();
    }

    function minimizeApp(app) {
        if (!app) return;
        let addr = app.windowAddress || app.minimizedAddress;
        if (!addr) return;
        Quickshell.execDetached([
            "hyprctl", "dispatch", "movetoworkspacesilent", "special:minimized,address:" + addr
        ]);
        refreshClientsDebounce.restart();
    }

    function closeApp(app) {
        if (!app) return;
        let addr = app.windowAddress || app.minimizedAddress;
        if (!addr) return;
        Quickshell.execDetached(["hyprctl", "dispatch", "closewindow", "address:" + addr]);
        refreshClientsDebounce.restart();
    }

    function activateApp(app) {
        if (!app) return;
        // 1. Restore from special:minimized if minimized
        if (app.minimized && app.minimizedAddress) {
            restoreMinimizedApp(app);
            return;
        }
        // 2. Focus existing window if already running
        if (app.running && app.windowAddress) {
            Quickshell.execDetached(["hyprctl", "dispatch", "focuswindow", "address:" + app.windowAddress]);
            return;
        }
        // 3. Otherwise launch application
        launchNewInstance(app);
    }

    function openContextMenu(app, xPos) {
        ctxApp = app;
        ctxAnchorX = xPos;
        ctxMenuOpen = true;
    }

    function closeContextMenu() {
        ctxMenuOpen = false;
    }

    // --- Pin / Unpin Persistence (~/.config/quickshell/shortcuts.json) ---
    function savePinnedList(list) {
        pinnedList = list;
        rebuildMergedItems();
        let payload = JSON.stringify({ pinned: list }, null, 2);
        Quickshell.execDetached([
            "sh", "-c",
            "mkdir -p \"$HOME/.config/quickshell\" && TMP=\"$1.tmp.$$\" && printf '%s\n' \"$2\" > \"$TMP\" && mv -f \"$TMP\" \"$1\"",
            "sh", shortcutsCfgPath, payload
        ]);
    }

    function pinApp(app) {
        if (!app) return;
        let base = (pinnedList && pinnedList.length > 0) ? pinnedList.slice() : defaultPinnedList.slice();
        let idNorm = normalizeClass(app.id || app.wmClass);
        for (let i = 0; i < base.length; i++) {
            if (normalizeClass(base[i].id || base[i].wmClass) === idNorm) return;
        }
        base.push({
            id: app.id || idNorm,
            name: app.name || app.id,
            exec: app.exec || app.wmClass || app.id,
            icon: app.icon || "",
            wmClass: app.wmClass || app.id,
            glyph: app.glyph || ""
        });
        savePinnedList(base);
    }

    function unpinApp(appId) {
        let base = (pinnedList && pinnedList.length > 0) ? pinnedList.slice() : defaultPinnedList.slice();
        let target = normalizeClass(appId);
        let next = [];
        for (let i = 0; i < base.length; i++) {
            if (normalizeClass(base[i].id || base[i].wmClass) !== target) next.push(base[i]);
        }
        savePinnedList(next);
    }

    // --- IPC Handler for Settings & External Calls ---
    IpcHandler {
        target: "shortcuts"
        function reload(): void {
            uiCfgFile.reload();
            shortcutsCfgFile.reload();
            if (!dockRoot.dockOff) dockRoot.refreshClients();
        }
        function toggleAutoHide(): void {
            dockRoot.dockAutoHide = !dockRoot.dockAutoHide;
        }
        function setLaunchAnim(mode: string): void {
            dockRoot.dockLaunchAnim = mode;
        }
    }

    // --- Config FileView 1: ~/.config/quickshell/devx-ui.json ---
    Timer {
        id: uiCfgReloadTimer
        interval: 45
        onTriggered: uiCfgFile.reload()
    }

    FileView {
        id: uiCfgFile
        path: dockRoot.uiCfgPath
        blockLoading: false
        watchChanges: true
        onFileChanged: uiCfgReloadTimer.restart()
        onLoaded: {
            try {
                let d = JSON.parse(text() || "{}");
                if (typeof d.dockLaunchAnim === "string" && d.dockLaunchAnim !== "") dockRoot.dockLaunchAnim = d.dockLaunchAnim;
                if (typeof d.dockAnimStatic === "boolean") dockRoot.dockAnimStatic = d.dockAnimStatic;
                if (typeof d.dockHoverMode === "string" && d.dockHoverMode !== "") dockRoot.dockHoverMode = d.dockHoverMode;
                if (typeof d.dockIconSize === "number") dockRoot.dockIconSize = Math.max(34, Math.min(64, Math.round(d.dockIconSize)));
                if (typeof d.dockAutoHide === "boolean") dockRoot.dockAutoHide = d.dockAutoHide;
            } catch (e) {}
        }
    }

    // --- Config FileView 2: ~/.config/quickshell/shortcuts.json ---
    Timer {
        id: shortcutsReloadTimer
        interval: 60
        onTriggered: shortcutsCfgFile.reload()
    }

    FileView {
        id: shortcutsCfgFile
        path: dockRoot.shortcutsCfgPath
        blockLoading: false
        watchChanges: true
        onFileChanged: shortcutsReloadTimer.restart()
        onLoaded: {
            let raw = (text() || "").trim();
            if (!raw) {
                dockRoot.savePinnedList(dockRoot.defaultPinnedList.slice());
                return;
            }
            try {
                let parsed = JSON.parse(raw);
                let arr = Array.isArray(parsed) ? parsed : (Array.isArray(parsed.pinned) ? parsed.pinned : null);
                if (arr) {
                    dockRoot.pinnedList = arr;
                    dockRoot.rebuildMergedItems();
                } else {
                    dockRoot.savePinnedList(dockRoot.defaultPinnedList.slice());
                }
            } catch (e) {
                dockRoot.pinnedList = dockRoot.defaultPinnedList.slice();
                dockRoot.rebuildMergedItems();
            }
        }
        onLoadFailed: {
            dockRoot.savePinnedList(dockRoot.defaultPinnedList.slice());
        }
    }

    // --- Live Hyprland Clients & special:minimized Tracker (stopped completely when dockOff) ---
    function refreshClients() {
        if (dockOff) return;
        if (!clientsProc.running) clientsProc.running = true;
    }

    Timer {
        id: refreshClientsDebounce
        interval: 85
        repeat: false
        onTriggered: dockRoot.refreshClients()
    }

    Process {
        id: clientsProc
        command: ["sh", "-c", "hyprctl clients -j 2>/dev/null || echo '[]'"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let arr = JSON.parse(text.trim() || "[]");
                    if (Array.isArray(arr)) {
                        dockRoot.hyprClients = arr;
                        dockRoot.rebuildMergedItems();
                    }
                } catch (e) {}
            }
        }
    }

    Connections {
        target: Hyprland
        enabled: !dockRoot.dockOff
        function onRawEvent(event) {
            let n = event.name;
            if (n === "openwindow" || n === "closewindow" || n === "movewindow" || n === "movewindowv2" ||
                n === "workspace" || n === "workspacev2" || n === "activewindow" || n === "activewindowv2" ||
                n === "focusedmon" || n === "activespecial") {
                if (n === "activewindowv2" && event.data) {
                    dockRoot.activeWindowAddr = "0x" + String(event.data).trim().replace(/^0x/, "");
                }
                if (Hyprland.focusedWorkspace && Hyprland.focusedWorkspace.id > 0) {
                    dockRoot.activeWorkspaceId = Hyprland.focusedWorkspace.id;
                }
                refreshClientsDebounce.restart();
            }
        }
        function onFocusedWorkspaceChanged() {
            if (Hyprland.focusedWorkspace && Hyprland.focusedWorkspace.id > 0) {
                dockRoot.activeWorkspaceId = Hyprland.focusedWorkspace.id;
            }
            refreshClientsDebounce.restart();
        }
    }

    onDockOffChanged: {
        if (dockOff) {
            ctxMenuOpen = false;
            refreshClientsDebounce.stop();
        } else {
            refreshClients();
        }
    }

    Component.onCompleted: {
        rebuildMergedItems();
        if (!dockOff) refreshClients();
    }

    // =========================================================================
    // LAYER-SHELL PANEL PER MONITOR (completely unmounted when dockOff === true)
    // =========================================================================
    Variants {
        model: dockRoot.dockOff ? [] : Quickshell.screens

        delegate: PanelWindow {
            id: dockWin
            required property var modelData
            screen: modelData

            WlrLayershell.namespace: "devx-shortcuts-dock"
            WlrLayershell.layer: WlrLayer.Top
            WlrLayershell.keyboardFocus: dockRoot.ctxMenuOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

            anchors {
                bottom: true
                left: true
                right: true
            }

            // Headroom for hover magnification, tooltips & RMB context menu without clipping
            readonly property int dockBodyH: dockRoot.dockIconSize + 24
            readonly property int dockBottomMargin: 10
            readonly property bool dockRevealed: !dockRoot.dockAutoHide || edgeSensorHover.hovered || capsuleHover.hovered || dockRoot.ctxMenuOpen || hideGraceTimer.running

            // Exclusion zone management: NEVER steals space when auto-hide or hidden!
            WlrLayershell.exclusionMode: dockRoot.dockAutoHide ? ExclusionMode.Ignore : ExclusionMode.Normal
            exclusiveZone: dockRoot.dockAutoHide ? 0 : (dockBodyH + dockBottomMargin + 4)

            implicitHeight: dockBodyH + 220
            color: "transparent"

            // Precision Wayland input mask: desktop clicks pass right through everywhere outside the dock!
            mask: Region {
                Region { item: dockHitBox }
                Region { item: edgeTrigger }
                Region {
                    x: 0
                    y: 0
                    width: dockRoot.ctxMenuOpen ? dockWin.width : 0
                    height: dockRoot.ctxMenuOpen ? dockWin.height : 0
                }
            }

            Timer {
                id: hideGraceTimer
                interval: 420
                repeat: false
            }

            onDockRevealedChanged: {
                if (!dockRevealed) dockRoot.closeContextMenu();
            }

            // Click-away backdrop ONLY active when RMB context menu is open
            MouseArea {
                visible: dockRoot.ctxMenuOpen
                anchors.fill: parent
                z: 10
                onClicked: dockRoot.closeContextMenu()
            }

            // Bottom-edge 6px auto-hide reveal sensor (centered where the dock sits)
            Item {
                id: edgeTrigger
                anchors.bottom: parent.bottom
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.max(260, dockShell.width + 40)
                height: dockRoot.dockAutoHide ? 7 : 0
                z: 2

                HoverHandler {
                    id: edgeSensorHover
                    enabled: dockRoot.dockAutoHide
                    onHoveredChanged: {
                        if (!hovered && dockRoot.dockAutoHide) hideGraceTimer.restart();
                    }
                }
            }

            // Interactive hit container that moves with the dock capsule
            Item {
                id: dockHitBox
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: dockWin.dockRevealed ? dockWin.dockBottomMargin : -(dockWin.dockBodyH + 26)
                width: dockShell.width
                height: dockWin.dockBodyH + 34
                z: 20

                Behavior on anchors.bottomMargin {
                    enabled: !Theme.uiPerfMode && !Theme.uiReduceMotion
                    NumberAnimation { duration: Theme.uiDur(220); easing.type: Theme.uiEaseStd }
                }

                HoverHandler {
                    id: capsuleHover
                    onHoveredChanged: {
                        if (hovered) {
                            dockRoot.activePanelItem = dockWin.contentItem;
                            hideGraceTimer.stop();
                        } else {
                            rowTracker.cursorX = -1;
                            if (dockRoot.dockAutoHide) hideGraceTimer.restart();
                        }
                    }
                }

                // --- Manga-Edit Dock Capsule (SHATTER // KINETIC FRACTURE + Katana Slash) ---
                Item {
                    id: dockShell
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    width: Math.max(96, iconsRow.implicitWidth + 28)
                    height: dockWin.dockBodyH

                    Behavior on width {
                        enabled: !Theme.uiPerfMode && !Theme.uiReduceMotion
                        NumberAnimation { duration: Theme.uiDur(140); easing.type: Easing.OutCubic }
                    }

                    // Crisp manga offset hard shadow (no blurry glass)
                    Rectangle {
                        x: 3
                        y: 3
                        width: parent.width
                        height: parent.height
                        radius: Math.max(6, Theme.uiRad(13))
                        color: Theme.uiIsDark ? Qt.rgba(0, 0, 0, 0.72) : Qt.alpha(Theme.uiText, 0.16)
                    }

                    // High-contrast kinetic panel surface
                    Rectangle {
                        id: dockPanelBg
                        anchors.fill: parent
                        radius: Math.max(6, Theme.uiRad(13))
                        color: Theme.uiIsDark
                               ? Qt.alpha("#090A0E", Math.max(0.88, Theme.uiAlpha))
                               : Qt.alpha(Theme.uiBg, Math.max(0.92, Theme.uiAlpha))
                        border.width: 1.5
                        border.color: dockRoot.panelPulse > 0.05
                                      ? Theme.uiAccent
                                      : (Theme.uiIsDark ? Qt.alpha(Theme.uiAccent, 0.42) : Qt.alpha(Theme.uiText, 0.24))
                        clip: true

                        // Top RGB / Matugen kinetic katana light edge
                        Rectangle {
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.right: parent.right
                            height: 2
                            opacity: 0.78 + dockRoot.panelPulse * 0.22
                            gradient: Gradient {
                                orientation: Gradient.Horizontal
                                GradientStop { position: 0.0; color: "transparent" }
                                GradientStop { position: 0.16; color: "#FF2A6D" }
                                GradientStop { position: 0.50; color: Theme.uiAccent }
                                GradientStop { position: 0.84; color: "#05D9E8" }
                                GradientStop { position: 1.0; color: "transparent" }
                            }
                        }

                        // Subtle 45° diagonal bevel cuts at top-left & bottom-right
                        Rectangle {
                            x: -9
                            y: -9
                            width: 18
                            height: 18
                            rotation: 45
                            color: Theme.uiAccent
                            opacity: 0.38 + dockRoot.panelPulse * 0.45
                        }
                        Rectangle {
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            anchors.rightMargin: -9
                            anchors.bottomMargin: -9
                            width: 18
                            height: 18
                            rotation: 45
                            color: "#05D9E8"
                            opacity: 0.34 + dockRoot.panelPulse * 0.45
                        }

                        // SHATTER // KINETIC FRACTURE corner fracture brackets
                        Item {
                            anchors.fill: parent
                            anchors.margins: 4
                            readonly property real fracOp: 0.52 + dockRoot.panelPulse * 0.48

                            // Top-left fracture
                            Rectangle { x: 0; y: 0; width: 10; height: 1.5; color: Theme.uiAccent; opacity: parent.fracOp }
                            Rectangle { x: 0; y: 0; width: 1.5; height: 9; color: Theme.uiIsDark ? "#FFFFFF" : Theme.uiText; opacity: parent.fracOp }
                            Rectangle { x: 10; y: 1; width: 5; height: 1; rotation: 45; color: "#FF2A6D"; opacity: parent.fracOp * 0.8 }

                            // Top-right fracture
                            Rectangle { anchors.right: parent.right; y: 0; width: 10; height: 1.5; color: "#05D9E8"; opacity: parent.fracOp }
                            Rectangle { anchors.right: parent.right; y: 0; width: 1.5; height: 9; color: Theme.uiIsDark ? "#FFFFFF" : Theme.uiText; opacity: parent.fracOp }

                            // Bottom-left fracture
                            Rectangle { x: 0; anchors.bottom: parent.bottom; width: 10; height: 1.5; color: "#FF2A6D"; opacity: parent.fracOp }
                            Rectangle { x: 0; anchors.bottom: parent.bottom; width: 1.5; height: 9; color: Theme.uiAccent; opacity: parent.fracOp }

                            // Bottom-right fracture
                            Rectangle { anchors.right: parent.right; anchors.bottom: parent.bottom; width: 10; height: 1.5; color: Theme.uiAccent; opacity: parent.fracOp }
                            Rectangle { anchors.right: parent.right; anchors.bottom: parent.bottom; width: 1.5; height: 9; color: "#05D9E8"; opacity: parent.fracOp }
                        }

                        // Subtle micro manga stamp on right flank
                        Text {
                            visible: !Theme.uiPerfMode && dockShell.width > 240
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            anchors.rightMargin: 10
                            anchors.bottomMargin: 2
                            text: "DOCK // FX"
                            font.family: Theme.uiFontMono
                            font.pixelSize: 7
                            font.bold: true
                            font.letterSpacing: 1.2
                            color: Theme.uiTextDim
                            opacity: 0.36
                        }
                    }

                    // Pointer X tracker across the entire icon row (powers smooth Magnification Wave)
                    HoverHandler {
                        id: rowTracker
                        property real cursorX: -1
                        onPointChanged: {
                            if (hovered) {
                                let pt = iconsRow.mapFromItem(dockShell, point.position.x, point.position.y);
                                cursorX = pt.x;
                            }
                        }
                        onHoveredChanged: {
                            if (!hovered) cursorX = -1;
                        }
                    }

                    // Shortcut Items Row
                    Row {
                        id: iconsRow
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 3
                        spacing: 4

                        Repeater {
                            model: dockRoot.mergedItems
                            delegate: Row {
                                id: itemWrap
                                required property var modelData
                                required property int index
                                spacing: 4
                                anchors.bottom: parent.bottom

                                // Diagonal manga divider between Pinned apps and Running/Minimized unpinned apps
                                Item {
                                    visible: !!itemWrap.modelData.separatorBefore
                                    width: 10
                                    height: dockRoot.dockIconSize + 10
                                    anchors.bottom: parent.bottom

                                    Rectangle {
                                        anchors.centerIn: parent
                                        width: 2
                                        height: Math.round(dockRoot.dockIconSize * 0.56)
                                        rotation: 18
                                        color: Theme.uiAccent
                                        opacity: 0.55
                                    }
                                }

                                ShortcutsItem_UI {
                                    dock: dockRoot
                                    appData: itemWrap.modelData
                                    itemIndex: itemWrap.index
                                    hoverCursorX: rowTracker.cursorX
                                    slotCenterX: itemWrap.index * (dockRoot.dockIconSize + 12) + (dockRoot.dockIconSize + 8) * 0.5
                                    anchors.bottom: parent.bottom
                                }
                            }
                        }
                    }
                }
            }

            // RMB Context Menu anchored right above the clicked icon
            ShortcutsContextMenu_UI {
                dock: dockRoot
                anchorX: dockRoot.ctxAnchorX
                parentWidth: dockWin.width
                anchors.bottom: dockHitBox.top
                anchors.bottomMargin: 6
                z: 40
            }
        }
    }
}
