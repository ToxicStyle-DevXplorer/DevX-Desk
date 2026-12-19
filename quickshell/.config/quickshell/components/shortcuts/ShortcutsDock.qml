// =========================================================================
// [Core] DEVX SHORTCUTS DOCK («Ярлыки приложений»)
// Modular TikTok Manga-Edit bottom dock (SHATTER // KINETIC FRACTURE + Katana Slash)
// - Live syncs settings with ~/.config/quickshell/devx-ui.json (incl. independent dockTransparency)
// - Zero hardcoded default apps: pinned zone is strictly user-managed
// - Strict per-workspace filtering (only windows on the monitor's active workspace!)
// - Multi-window grouping per app & originWorkspaceId tracking for special:minimized
// - Smart divider hiding & compact '+' quick-add button when dock is empty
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
    property string dockLaunchAnim: "katana_slash"  // kinetic_bounce | katana_slash | shatter_pulse | glitch_zoom | dock_off
    property bool dockAnimStatic: false
    property string dockHoverMode: "hybrid"         // jump | magnify | hybrid | static
    property int dockIconSize: 46
    property bool dockAutoHide: false
    property real dockTransparency: -1              // -1 = default (~10%), 0.0 (opaque) .. 1.0 (fully transparent backing)

    readonly property bool dockOff: dockLaunchAnim === "dock_off"
    readonly property real effectiveDockTransparency: dockTransparency >= 0 ? Math.max(0.0, Math.min(1.0, dockTransparency)) : 0.10
    readonly property real dockBgAlpha: Math.max(0.0, Math.min(1.0, 1.0 - effectiveDockTransparency))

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

    // --- State (NO hardcoded default apps!) ---
    property var pinnedList: []
    property var hyprClients: []
    property string activeWindowAddr: ""
    property int activeWorkspaceId: (Hyprland.focusedWorkspace && Hyprland.focusedWorkspace.id > 0) ? Hyprland.focusedWorkspace.id : 1
    property var windowLastWsMap: ({})      // addr -> last positive workspace id
    property var minimizedOriginMap: ({})   // addr -> origin workspace id before special:minimized
    property var desktopIndex: ({})         // normalized class/id -> { id, name, icon, exec, startupClass }
    property int stateRevision: 0           // bumped whenever clients/workspaces/pinned change

    // --- Normalize strings for accurate matching ---
    function normalizeKey(str) {
        if (!str) return "";
        return String(str).toLowerCase().replace(/\.desktop$/, "").trim();
    }

    function lookupDesktopMeta(idOrClass) {
        let q = normalizeKey(idOrClass);
        if (!q) return null;

        // 1. Native DesktopEntries API
        try {
            if (typeof DesktopEntries !== "undefined" && DesktopEntries) {
                let direct = (typeof DesktopEntries.byId === "function") ? DesktopEntries.byId(idOrClass) : null;
                if (!direct && typeof DesktopEntries.heuristicLookup === "function") {
                    direct = DesktopEntries.heuristicLookup(idOrClass);
                }
                if (direct) {
                    return {
                        id: normalizeKey(direct.id),
                        name: direct.name || idOrClass,
                        icon: direct.icon || "",
                        exec: direct.execString || "",
                        startupClass: direct.startupClass || ""
                    };
                }
                let vals = DesktopEntries.applications ? DesktopEntries.applications.values : [];
                for (let i = 0; i < vals.length; i++) {
                    let e = vals[i];
                    if (!e) continue;
                    if (normalizeKey(e.id) === q || normalizeKey(e.startupClass) === q || normalizeKey(e.name) === q) {
                        return {
                            id: normalizeKey(e.id),
                            name: e.name || idOrClass,
                            icon: e.icon || "",
                            exec: e.execString || "",
                            startupClass: e.startupClass || ""
                        };
                    }
                }
            }
        } catch (err) {}

        // 2. Fallback scanned .desktop index
        if (desktopIndex[q]) return desktopIndex[q];
        let qCompact = q.replace(/[-_\s]+/g, "");
        if (desktopIndex[qCompact]) return desktopIndex[qCompact];
        return null;
    }

    function clientMatchesPinned(client, pinItem) {
        let cCls = normalizeKey(client["class"] || "");
        let cInit = normalizeKey(client.initialClass || "");
        if (!cCls && !cInit) return false;

        let pStartup = normalizeKey(pinItem.startupClass || pinItem.wmClass || "");
        let pId = normalizeKey(pinItem.desktopId || pinItem.id || "");
        let pExecBin = normalizeKey((pinItem.exec || "").split(/\s+/)[0].split("/").pop());
        let candidates = [pStartup, pId, pExecBin];

        for (let i = 0; i < candidates.length; i++) {
            let cand = candidates[i];
            if (!cand) continue;
            if (cCls === cand || cInit === cand) return true;
            // Handle reverse-DNS desktop IDs (e.g. org.telegram.desktop vs telegram-desktop)
            let lastSeg = cand.split(".").pop();
            if (lastSeg && lastSeg.length >= 3 && (cCls === lastSeg || cInit === lastSeg)) return true;
            if (cand.length >= 4 && ((cCls && cCls.indexOf(cand) !== -1) || (cInit && cInit.indexOf(cand) !== -1))) return true;
        }
        return false;
    }

    // Track originWorkspaceId for windows before/during special:minimized
    function updateWorkspaceTracking(clients) {
        let liveSet = {};
        for (let i = 0; i < clients.length; i++) {
            let c = clients[i];
            if (!c || !c.address) continue;
            let addr = String(c.address);
            liveSet[addr] = true;
            let wsId = (c.workspace && typeof c.workspace.id === "number") ? c.workspace.id : 0;
            let wsName = (c.workspace && c.workspace.name) ? String(c.workspace.name) : "";
            if (wsName === "special:minimized") {
                if (!minimizedOriginMap[addr]) {
                    minimizedOriginMap[addr] = windowLastWsMap[addr] || activeWorkspaceId || 1;
                }
            } else if (wsId > 0) {
                windowLastWsMap[addr] = wsId;
                if (minimizedOriginMap[addr] !== undefined) delete minimizedOriginMap[addr];
            }
        }
        for (let a in windowLastWsMap) {
            if (!liveSet[a]) delete windowLastWsMap[a];
        }
        for (let a in minimizedOriginMap) {
            if (!liveSet[a]) delete minimizedOriginMap[a];
        }
    }

    // Combine live Hyprland.toplevels (instant) + hyprctl clients -j (complete with special:minimized)
    function effectiveClientsList() {
        let map = {};
        let arr = [];

        let list = hyprClients || [];
        for (let i = 0; i < list.length; i++) {
            let c = list[i];
            if (!c || !c.address) continue;
            let addr = String(c.address);
            map[addr] = c;
            arr.push(c);
        }

        // Overlay instant Hyprland.toplevels updates so workspace switches never wait for subprocess
        try {
            if (Hyprland.toplevels && Hyprland.toplevels.values) {
                let tops = Hyprland.toplevels.values;
                for (let j = 0; j < tops.length; j++) {
                    let t = tops[j];
                    if (!t) continue;
                    let ipc = t.lastIpcObject || {};
                    let rawAddr = t.address || ipc.address || "";
                    if (!rawAddr) continue;
                    let addr = String(rawAddr).startsWith("0x") ? String(rawAddr) : ("0x" + String(rawAddr));
                    let wsObj = t.workspace
                                ? { id: t.workspace.id, name: t.workspace.name || String(t.workspace.id) }
                                : (ipc.workspace || { id: 0, name: "" });
                    if (map[addr]) {
                        // Update workspace immediately from live IPC object if valid
                        if (wsObj && (wsObj.id > 0 || (wsObj.name && wsObj.name !== ""))) {
                            map[addr] = Object.assign({}, map[addr], { workspace: wsObj });
                        }
                    } else {
                        let synthesized = {
                            address: addr,
                            "class": ipc["class"] || ipc.initialClass || "",
                            initialClass: ipc.initialClass || ipc["class"] || "",
                            title: t.title || ipc.title || "",
                            workspace: wsObj
                        };
                        map[addr] = synthesized;
                        arr.push(synthesized);
                    }
                }
            }
        } catch (err) {}

        // Rebuild deduplicated array from map
        let out = [];
        for (let k in map) out.push(map[k]);
        return out;
    }

    // Build items STRICTLY for a given active workspace id (targetWsId)
    function buildItemsForWorkspace(targetWsId, _rev) {
        let wsTarget = (targetWsId && targetWsId > 0) ? targetWsId : 1;
        let clients = effectiveClientsList();
        updateWorkspaceTracking(clients);

        let pinned = Array.isArray(pinnedList) ? pinnedList : [];
        let matchedAddrs = {};
        let out = [];

        // 1. LEFT ZONE — Pinned apps (ONLY user-added apps; activity lights up ONLY on wsTarget!)
        for (let i = 0; i < pinned.length; i++) {
            let raw = pinned[i];
            if (!raw || (!raw.id && !raw.desktopId && !raw.exec)) continue;
            let meta = lookupDesktopMeta(raw.desktopId || raw.id || raw.startupClass || raw.wmClass);
            let item = {
                id: raw.desktopId || raw.id || normalizeKey(raw.wmClass || raw.exec),
                desktopId: raw.desktopId || raw.id || "",
                name: raw.name || (meta ? meta.name : raw.id),
                exec: raw.exec || (meta ? meta.exec : ""),
                command: Array.isArray(raw.command) ? raw.command : [],
                workingDirectory: raw.workingDirectory || "",
                icon: raw.icon || (meta ? meta.icon : ""),
                wmClass: raw.wmClass || raw.startupClass || (meta ? meta.startupClass : "") || raw.id || "",
                startupClass: raw.startupClass || raw.wmClass || (meta ? meta.startupClass : ""),
                runInTerminal: !!raw.runInTerminal,
                glyph: raw.glyph || "",
                pinned: true,
                separatorBefore: false,
                running: false,
                minimized: false,
                focused: false,
                windowCount: 0,
                windowAddresses: [],
                windowAddress: "",
                minimizedAddress: ""
            };

            for (let j = 0; j < clients.length; j++) {
                let c = clients[j];
                if (!c || !c.address) continue;
                let wsId = (c.workspace && typeof c.workspace.id === "number") ? c.workspace.id : 0;
                let wsName = (c.workspace && c.workspace.name) ? String(c.workspace.name) : "";
                let isMin = wsName === "special:minimized";

                if (!clientMatchesPinned(c, item)) continue;

                if (isMin) {
                    // Show minimized badge on pinned icon if minimized from this workspace (or any pinned minimized window)
                    let origWs = minimizedOriginMap[c.address] || wsTarget;
                    if (origWs === wsTarget || item.pinned) {
                        matchedAddrs[c.address] = true;
                        item.minimized = true;
                        if (!item.minimizedAddress) item.minimizedAddress = c.address;
                    }
                } else if (wsId === wsTarget) {
                    // STRICTLY current workspace only!
                    matchedAddrs[c.address] = true;
                    item.running = true;
                    item.windowCount += 1;
                    item.windowAddresses.push(c.address);
                    if (!item.windowAddress || c.address === activeWindowAddr) item.windowAddress = c.address;
                    if (c.address === activeWindowAddr) item.focused = true;
                }
            }
            out.push(item);
        }

        // 2. RIGHT ZONE — Unpinned open windows STRICTLY on wsTarget (+ windows minimized FROM wsTarget)
        let extraByClass = {};
        let extraOrder = [];
        for (let j = 0; j < clients.length; j++) {
            let c = clients[j];
            if (!c || !c.address || matchedAddrs[c.address]) continue;

            let wsId = (c.workspace && typeof c.workspace.id === "number") ? c.workspace.id : 0;
            let wsName = (c.workspace && c.workspace.name) ? String(c.workspace.name) : "";
            let isMin = wsName === "special:minimized";

            // Filter strictly by current workspace!
            if (isMin) {
                let origWs = minimizedOriginMap[c.address] || 0;
                if (origWs !== wsTarget) continue;
            } else if (wsId !== wsTarget) {
                continue;
            }

            let cls = c["class"] || c.initialClass || "";
            if (!cls) continue;
            let key = normalizeKey(cls);

            if (!extraByClass[key]) {
                let meta = lookupDesktopMeta(cls);
                extraByClass[key] = {
                    id: meta ? meta.id : key,
                    desktopId: meta ? meta.id : "",
                    name: meta ? meta.name : (cls.charAt(0).toUpperCase() + cls.slice(1)),
                    exec: (meta && meta.exec) ? meta.exec : cls,
                    command: [],
                    workingDirectory: "",
                    icon: (meta && meta.icon) ? meta.icon : cls,
                    wmClass: cls,
                    startupClass: (meta && meta.startupClass) ? meta.startupClass : cls,
                    runInTerminal: false,
                    glyph: "",
                    pinned: false,
                    // Show '/' divider ONLY when BOTH left (pinned) AND right (unpinned) are non-empty!
                    separatorBefore: (pinned.length > 0 && extraOrder.length === 0),
                    running: !isMin,
                    minimized: isMin,
                    focused: !isMin && (c.address === activeWindowAddr),
                    windowCount: isMin ? 0 : 1,
                    windowAddresses: isMin ? [] : [c.address],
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
                    ex.windowCount += 1;
                    ex.windowAddresses.push(c.address);
                    if (!ex.windowAddress || c.address === activeWindowAddr) ex.windowAddress = c.address;
                    if (c.address === activeWindowAddr) ex.focused = true;
                }
            }
        }

        for (let k = 0; k < extraOrder.length; k++) {
            out.push(extraByClass[extraOrder[k]]);
        }
        return out;
    }

    // --- Actions (LMB / RMB) ---
    function launchNewInstance(app) {
        if (!app) return;
        let cmdStr = (app.exec || "").trim();
        if (cmdStr.startsWith("quickshell ")) {
            Quickshell.execDetached(["sh", "-c", cmdStr]);
            return;
        }
        // Prefer native DesktopEntry.execute() if available
        try {
            if (typeof DesktopEntries !== "undefined" && DesktopEntries) {
                let did = app.desktopId || app.id;
                let de = (typeof DesktopEntries.byId === "function" && did) ? DesktopEntries.byId(did) : null;
                if (!de && typeof DesktopEntries.heuristicLookup === "function") {
                    de = DesktopEntries.heuristicLookup(did || app.wmClass);
                }
                if (de && typeof de.execute === "function") {
                    de.execute();
                    return;
                }
            }
        } catch (err) {}

        if (Array.isArray(app.command) && app.command.length > 0) {
            Quickshell.execDetached(app.command);
            return;
        }
        if (cmdStr !== "") {
            let wd = (app.workingDirectory || "").trim();
            let fullCmd = app.runInTerminal ? ("kitty -e " + cmdStr) : cmdStr;
            if (wd !== "") {
                Quickshell.execDetached(["sh", "-c", "cd \"$1\" 2>/dev/null || true; " + fullCmd + " >/dev/null 2>&1 &", "sh", wd]);
            } else {
                Quickshell.execDetached(["sh", "-c", fullCmd + " >/dev/null 2>&1 &"]);
            }
        }
    }

    function restoreMinimizedApp(app) {
        if (!app || !app.minimizedAddress) return;
        let ws = (Hyprland.focusedWorkspace && Hyprland.focusedWorkspace.id > 0)
                 ? Hyprland.focusedWorkspace.id
                 : Math.max(1, activeWorkspaceId);
        let addr = app.minimizedAddress;
        delete minimizedOriginMap[addr];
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
        let origWs = windowLastWsMap[addr] || activeWorkspaceId || 1;
        minimizedOriginMap[addr] = origWs;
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
        if (app.minimized && app.minimizedAddress && !app.running) {
            restoreMinimizedApp(app);
            return;
        }
        if (app.running && app.windowAddresses && app.windowAddresses.length > 0) {
            // If multiple windows of this app exist on the workspace and one is focused, cycle to the next
            let targetAddr = app.windowAddress;
            if (app.focused && app.windowAddresses.length > 1) {
                let idx = app.windowAddresses.indexOf(activeWindowAddr);
                targetAddr = app.windowAddresses[(idx + 1) % app.windowAddresses.length];
            }
            Quickshell.execDetached(["hyprctl", "dispatch", "focuswindow", "address:" + targetAddr]);
            return;
        }
        if (app.minimized && app.minimizedAddress) {
            restoreMinimizedApp(app);
            return;
        }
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

    // --- Pin / Unpin Persistence (under the hood in ~/.config/quickshell/shortcuts.json) ---
    function savePinnedList(list) {
        pinnedList = list;
        stateRevision++;
        let payload = JSON.stringify({ pinned: list }, null, 2);
        Quickshell.execDetached([
            "sh", "-c",
            "mkdir -p \"$HOME/.config/quickshell\" && TMP=\"$1.tmp.$$\" && printf '%s\n' \"$2\" > \"$TMP\" && mv -f \"$TMP\" \"$1\"",
            "sh", shortcutsCfgPath, payload
        ]);
    }

    function pinApp(app) {
        if (!app) return;
        let base = Array.isArray(pinnedList) ? pinnedList.slice() : [];
        let idNorm = normalizeKey(app.desktopId || app.id || app.wmClass);
        for (let i = 0; i < base.length; i++) {
            if (normalizeKey(base[i].desktopId || base[i].id || base[i].wmClass) === idNorm) return;
        }
        base.push({
            id: app.desktopId || app.id || idNorm,
            desktopId: app.desktopId || app.id || idNorm,
            name: app.name || app.id,
            exec: app.exec || app.wmClass || app.id,
            command: Array.isArray(app.command) ? app.command : [],
            workingDirectory: app.workingDirectory || "",
            icon: app.icon || "",
            wmClass: app.wmClass || app.startupClass || app.id,
            startupClass: app.startupClass || app.wmClass || app.id,
            runInTerminal: !!app.runInTerminal
        });
        savePinnedList(base);
    }

    function unpinApp(appId) {
        let base = Array.isArray(pinnedList) ? pinnedList.slice() : [];
        let target = normalizeKey(appId);
        let next = [];
        for (let i = 0; i < base.length; i++) {
            if (normalizeKey(base[i].desktopId || base[i].id || base[i].wmClass) !== target) next.push(base[i]);
        }
        savePinnedList(next);
    }

    // --- IPC Handler ---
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
        interval: 40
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
                if (typeof d.dockTransparency === "number") dockRoot.dockTransparency = d.dockTransparency;
            } catch (e) {}
        }
    }

    // --- Config FileView 2: ~/.config/quickshell/shortcuts.json (empty by default, zero phantom apps) ---
    Timer {
        id: shortcutsReloadTimer
        interval: 50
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
                dockRoot.pinnedList = [];
                dockRoot.stateRevision++;
                return;
            }
            try {
                let parsed = JSON.parse(raw);
                let arr = Array.isArray(parsed) ? parsed : (Array.isArray(parsed.pinned) ? parsed.pinned : []);
                dockRoot.pinnedList = arr;
                dockRoot.stateRevision++;
            } catch (e) {
                dockRoot.pinnedList = [];
                dockRoot.stateRevision++;
            }
        }
        onLoadFailed: {
            dockRoot.pinnedList = [];
            dockRoot.stateRevision++;
        }
    }

    // --- One-shot fallback .desktop metadata index (so unpinned windows always resolve icons & names) ---
    Process {
        id: desktopIndexProc
        command: [
            "python3", "-c",
            "import json, os, pathlib, re\n" +
            "xdg_home = pathlib.Path(os.environ.get('XDG_DATA_HOME', pathlib.Path.home() / '.local/share'))\n" +
            "xdg_dirs = [pathlib.Path(p) for p in os.environ.get('XDG_DATA_DIRS', '/usr/local/share:/usr/share').split(':') if p]\n" +
            "raw_dirs = [xdg_home / 'applications'] + [d / 'applications' for d in xdg_dirs] + [\n" +
            "    pathlib.Path.home() / '.local/share/flatpak/exports/share/applications',\n" +
            "    pathlib.Path('/var/lib/flatpak/exports/share/applications'),\n" +
            "]\n" +
            "idx, field_re = {}, re.compile(r'\\s+%[a-zA-Z]')\n" +
            "for d in raw_dirs:\n" +
            "    if not d.exists(): continue\n" +
            "    for f in d.rglob('*.desktop'):\n" +
            "        try:\n" +
            "            in_de, de = False, {}\n" +
            "            with f.open('r', encoding='utf-8', errors='ignore') as fh:\n" +
            "                for line in fh:\n" +
            "                    s = line.strip()\n" +
            "                    if not s or s.startswith('#'): continue\n" +
            "                    if s.startswith('['):\n" +
            "                        if in_de: break\n" +
            "                        in_de = (s == '[Desktop Entry]'); continue\n" +
            "                    if in_de and '=' in s:\n" +
            "                        k, v = s.split('=', 1)\n" +
            "                        if k.strip() not in de: de[k.strip()] = v.strip()\n" +
            "        except Exception: continue\n" +
            "        if de.get('Type') != 'Application': continue\n" +
            "        name = de.get('Name', '')\n" +
            "        if not name: continue\n" +
            "        did = f.stem.lower()\n" +
            "        cls = de.get('StartupWMClass', '').lower()\n" +
            "        ex = field_re.sub('', de.get('Exec', '')).strip()\n" +
            "        bin_name = os.path.basename(ex.split()[0]).lower() if ex else ''\n" +
            "        rec = {'id': f.stem, 'name': name, 'icon': de.get('Icon', ''), 'exec': ex, 'startupClass': de.get('StartupWMClass', '')}\n" +
            "        for key in filter(None, [did, cls, bin_name, did.split('.')[-1]]):\n" +
            "            idx.setdefault(key, rec)\n" +
            "            idx.setdefault(re.sub(r'[-_\\s]+', '', key), rec)\n" +
            "print(json.dumps(idx, ensure_ascii=False))"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let parsed = JSON.parse(text.trim() || "{}");
                    if (parsed && typeof parsed === "object") {
                        dockRoot.desktopIndex = parsed;
                        dockRoot.stateRevision++;
                    }
                } catch (e) {}
            }
        }
    }

    // --- Live Hyprland Clients & Workspace Tracker (stopped completely when dockOff) ---
    function refreshClients() {
        if (dockOff) return;
        try {
            if (typeof Hyprland.refreshToplevels === "function") Hyprland.refreshToplevels();
        } catch (e) {}
        if (!clientsProc.running) clientsProc.running = true;
    }

    Timer {
        id: refreshClientsDebounce
        interval: 35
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
                        dockRoot.updateWorkspaceTracking(arr);
                        dockRoot.stateRevision++;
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
            if (n === "workspace" || n === "workspacev2" || n === "openwindow" || n === "closewindow" ||
                n === "movewindow" || n === "movewindowv2" || n === "changefloatingmode" ||
                n === "activewindow" || n === "activewindowv2" || n === "focusedmon" || n === "activespecial") {
                if (n === "activewindowv2" && event.data) {
                    dockRoot.activeWindowAddr = "0x" + String(event.data).trim().replace(/^0x/, "");
                } else if (n === "workspace" && event.data) {
                    let parsedWs = parseInt(event.data);
                    if (parsedWs > 0) dockRoot.activeWorkspaceId = parsedWs;
                } else if (n === "workspacev2" && event.data) {
                    let parsedWs = parseInt(String(event.data).split(",")[0]);
                    if (parsedWs > 0) dockRoot.activeWorkspaceId = parsedWs;
                }
                if (Hyprland.focusedWorkspace && Hyprland.focusedWorkspace.id > 0) {
                    dockRoot.activeWorkspaceId = Hyprland.focusedWorkspace.id;
                }
                dockRoot.stateRevision++;
                refreshClientsDebounce.restart();
            }
        }
        function onFocusedWorkspaceChanged() {
            if (Hyprland.focusedWorkspace && Hyprland.focusedWorkspace.id > 0) {
                dockRoot.activeWorkspaceId = Hyprland.focusedWorkspace.id;
            }
            dockRoot.stateRevision++;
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
        if (!desktopIndexProc.running) desktopIndexProc.running = true;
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

            // Per-monitor active workspace (supports multi-monitor cleanly!)
            readonly property var hyprMonitor: (typeof Hyprland.monitorFor === "function") ? Hyprland.monitorFor(dockWin.screen) : null
            readonly property int currentWsId: (hyprMonitor && hyprMonitor.activeWorkspace && hyprMonitor.activeWorkspace.id > 0)
                                               ? hyprMonitor.activeWorkspace.id
                                               : ((Hyprland.focusedWorkspace && Hyprland.focusedWorkspace.id > 0)
                                                  ? Hyprland.focusedWorkspace.id
                                                  : dockRoot.activeWorkspaceId)
            readonly property var dockItems: dockRoot.buildItemsForWorkspace(currentWsId, dockRoot.stateRevision)
            readonly property bool isEmptyDock: dockItems.length === 0

            // Extra bottom clearance so indicators and decorative label never collide
            readonly property int dockBodyH: dockRoot.dockIconSize + 30
            readonly property int dockBottomMargin: 10
            readonly property bool dockRevealed: !dockRoot.dockAutoHide || edgeSensorHover.hovered || capsuleHover.hovered || dockRoot.ctxMenuOpen || hideGraceTimer.running

            // Exclusion zone management: NEVER steals space when auto-hide or hidden!
            WlrLayershell.exclusionMode: dockRoot.dockAutoHide ? ExclusionMode.Ignore : ExclusionMode.Normal
            exclusiveZone: dockRoot.dockAutoHide ? 0 : (dockBodyH + dockBottomMargin + 4)

            implicitHeight: dockBodyH + 220
            color: "transparent"

            // Precision Wayland input mask: desktop clicks pass right through outside the dock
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

            // Bottom-edge 7px auto-hide reveal sensor
            Item {
                id: edgeTrigger
                anchors.bottom: parent.bottom
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.max(240, dockShell.width + 40)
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

            // Interactive hit container moving with the dock capsule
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

                // --- Manga-Edit Dock Capsule (with independent dockBgAlpha transparency) ---
                Item {
                    id: dockShell
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    width: dockWin.isEmptyDock
                           ? (dockRoot.dockIconSize + 24)
                           : Math.max(88, iconsRow.implicitWidth + 32)
                    height: dockWin.dockBodyH

                    Behavior on width {
                        enabled: !Theme.uiPerfMode && !Theme.uiReduceMotion
                        NumberAnimation { duration: Theme.uiDur(140); easing.type: Easing.OutCubic }
                    }

                    // Crisp manga offset hard shadow (fades cleanly to 0 at 100% transparency)
                    Rectangle {
                        visible: dockRoot.dockBgAlpha > 0.04
                        x: 3
                        y: 3
                        width: parent.width
                        height: parent.height
                        radius: Math.max(6, Theme.uiRad(13))
                        color: Theme.uiIsDark
                               ? Qt.rgba(0, 0, 0, 0.72 * dockRoot.dockBgAlpha)
                               : Qt.alpha(Theme.uiText, 0.16 * dockRoot.dockBgAlpha)
                    }

                    // High-contrast kinetic panel surface — transparency applies ONLY here, never to icons/tooltips
                    Rectangle {
                        id: dockPanelBg
                        anchors.fill: parent
                        radius: Math.max(6, Theme.uiRad(13))
                        color: dockRoot.dockBgAlpha <= 0.01
                               ? "transparent"
                               : (Theme.uiIsDark
                                  ? Qt.alpha("#090A0E", dockRoot.dockBgAlpha)
                                  : Qt.alpha(Theme.uiBg, dockRoot.dockBgAlpha))
                        border.width: dockRoot.dockBgAlpha <= 0.02 ? 0 : 1.5
                        border.color: dockRoot.panelPulse > 0.05
                                      ? Qt.alpha(Theme.uiAccent, Math.max(0.45, dockRoot.dockBgAlpha))
                                      : (Theme.uiIsDark
                                         ? Qt.alpha(Theme.uiAccent, 0.42 * dockRoot.dockBgAlpha)
                                         : Qt.alpha(Theme.uiText, 0.24 * dockRoot.dockBgAlpha))
                        clip: true

                        // Top RGB / Matugen kinetic katana light edge
                        Rectangle {
                            visible: dockRoot.dockBgAlpha > 0.03
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.right: parent.right
                            height: 2
                            opacity: (0.78 + dockRoot.panelPulse * 0.22) * dockRoot.dockBgAlpha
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
                            visible: dockRoot.dockBgAlpha > 0.08
                            x: -9
                            y: -9
                            width: 18
                            height: 18
                            rotation: 45
                            color: Theme.uiAccent
                            opacity: (0.38 + dockRoot.panelPulse * 0.45) * dockRoot.dockBgAlpha
                        }
                        Rectangle {
                            visible: dockRoot.dockBgAlpha > 0.08
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            anchors.rightMargin: -9
                            anchors.bottomMargin: -9
                            width: 18
                            height: 18
                            rotation: 45
                            color: "#05D9E8"
                            opacity: (0.34 + dockRoot.panelPulse * 0.45) * dockRoot.dockBgAlpha
                        }

                        // SHATTER // KINETIC FRACTURE corner fracture brackets
                        Item {
                            visible: dockRoot.dockBgAlpha > 0.06
                            anchors.fill: parent
                            anchors.margins: 4
                            readonly property real fracOp: (0.52 + dockRoot.panelPulse * 0.48) * dockRoot.dockBgAlpha

                            Rectangle { x: 0; y: 0; width: 10; height: 1.5; color: Theme.uiAccent; opacity: parent.fracOp }
                            Rectangle { x: 0; y: 0; width: 1.5; height: 9; color: Theme.uiIsDark ? "#FFFFFF" : Theme.uiText; opacity: parent.fracOp }
                            Rectangle { x: 10; y: 1; width: 5; height: 1; rotation: 45; color: "#FF2A6D"; opacity: parent.fracOp * 0.8 }

                            Rectangle { anchors.right: parent.right; y: 0; width: 10; height: 1.5; color: "#05D9E8"; opacity: parent.fracOp }
                            Rectangle { anchors.right: parent.right; y: 0; width: 1.5; height: 9; color: Theme.uiIsDark ? "#FFFFFF" : Theme.uiText; opacity: parent.fracOp }

                            Rectangle { x: 0; anchors.bottom: parent.bottom; width: 10; height: 1.5; color: "#FF2A6D"; opacity: parent.fracOp }
                            Rectangle { x: 0; anchors.bottom: parent.bottom; width: 1.5; height: 9; color: Theme.uiAccent; opacity: parent.fracOp }

                            Rectangle { anchors.right: parent.right; anchors.bottom: parent.bottom; width: 10; height: 1.5; color: Theme.uiAccent; opacity: parent.fracOp }
                            Rectangle { anchors.right: parent.right; anchors.bottom: parent.bottom; width: 1.5; height: 9; color: "#05D9E8"; opacity: parent.fracOp }
                        }

                        // Decorative stamp placed at TOP-RIGHT above icons so it NEVER overlaps bottom indicators
                        Text {
                            visible: !Theme.uiPerfMode && !dockWin.isEmptyDock && dockRoot.dockBgAlpha > 0.20 && dockShell.width > 240
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.rightMargin: 12
                            anchors.topMargin: 3
                            text: "DOCK // WS" + dockWin.currentWsId
                            font.family: Theme.uiFontMono
                            font.pixelSize: 7
                            font.bold: true
                            font.letterSpacing: 1.1
                            color: Theme.uiTextDim
                            opacity: 0.42 * dockRoot.dockBgAlpha
                        }
                    }

                    // Pointer X tracker across the icon row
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

                    // Compact '+' button when BOTH pinned list AND current workspace have 0 windows
                    Item {
                        visible: dockWin.isEmptyDock
                        anchors.centerIn: parent
                        width: dockRoot.dockIconSize
                        height: dockRoot.dockIconSize

                        Rectangle {
                            anchors.fill: parent
                            radius: Math.max(4, Math.min(14, Theme.uiRad(10)))
                            color: emptyAddM.containsMouse
                                   ? Qt.alpha(Theme.uiAccent, Theme.uiIsDark ? 0.22 : 0.16)
                                   : Qt.alpha(Theme.uiCard, dockRoot.dockBgAlpha <= 0.05 ? 0.72 : 0.90)
                            border.width: emptyAddM.containsMouse ? 1.5 : 1
                            border.color: emptyAddM.containsMouse ? Theme.uiAccent : Qt.alpha(Theme.uiText, 0.22)

                            scale: emptyAddM.pressed ? 0.92 : (emptyAddM.containsMouse ? 1.08 : 1.0)
                            Behavior on scale { NumberAnimation { duration: Theme.uiDur(140); easing.type: Easing.OutBack; easing.overshoot: 1.5 } }

                            Text {
                                anchors.centerIn: parent
                                text: "+"
                                color: emptyAddM.containsMouse ? Theme.uiAccent : Theme.uiText
                                font.family: Theme.uiFontMono
                                font.pixelSize: Math.max(16, Math.round(dockRoot.dockIconSize * 0.44))
                                font.bold: true
                            }
                        }

                        // Tooltip for '+' button
                        Rectangle {
                            visible: emptyAddM.containsMouse
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottom: parent.top
                            anchors.bottomMargin: 10
                            height: 24
                            width: addTipTxt.implicitWidth + 16
                            radius: Math.max(3, Theme.uiRad(5))
                            color: Theme.uiIsDark ? "#0A0B0F" : Theme.uiCard
                            border.width: 1
                            border.color: Theme.uiAccent
                            Text {
                                id: addTipTxt
                                anchors.centerIn: parent
                                text: "Добавить приложения"
                                color: Theme.uiText
                                font.family: Theme.uiFontDisplay
                                font.pixelSize: 11
                                font.bold: true
                            }
                        }

                        MouseArea {
                            id: emptyAddM
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Quickshell.execDetached(["quickshell", "ipc", "call", "settings", "tab", "appearance"])
                        }
                    }

                    // Shortcut Items Row (centered, clean vertical margin below top stamp & above bottom edge)
                    Row {
                        id: iconsRow
                        visible: !dockWin.isEmptyDock
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 4
                        spacing: 4

                        Repeater {
                            model: dockWin.dockItems
                            delegate: Row {
                                id: itemWrap
                                required property var modelData
                                required property int index
                                spacing: 4
                                anchors.bottom: parent.bottom

                                // Smart diagonal '/' divider (ONLY shown when both pinned AND unpinned on current WS exist!)
                                Item {
                                    visible: !!itemWrap.modelData.separatorBefore
                                    width: 10
                                    height: dockRoot.dockIconSize + 12
                                    anchors.bottom: parent.bottom

                                    Rectangle {
                                        anchors.centerIn: parent
                                        width: 2
                                        height: Math.round(dockRoot.dockIconSize * 0.56)
                                        rotation: 18
                                        color: Theme.uiAccent
                                        opacity: 0.62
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
