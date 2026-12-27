pragma ComponentBehavior: Bound

// =========================================================================
// [Core] DEVX SHORTCUTS DOCK («Ярлыки приложений»)
// Modular TikTok Manga-Edit bottom dock (SHATTER // KINETIC FRACTURE + Katana Slash)
// - Native C++20 shortcuts_helper (Hyprland UNIX socket + mtime-cached .desktop index)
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

Scope {
    id: dockRoot

    readonly property string homeDir: Quickshell.env("HOME") || ""
    readonly property string uiCfgPath: homeDir + "/.config/quickshell/devx-ui.json"
    readonly property string shortcutsCfgPath: homeDir + "/.config/quickshell/shortcuts.json"
    readonly property string helperBin: homeDir + "/.config/quickshell/scripts/shortcuts_helper"

    // --- Dock Settings (live synced from Theme._rawUiCfg & devx-ui.json — zero flash on style switch) ---
    property bool _uiCfgReady: Boolean(Theme._rawUiCfg && Object.keys(Theme._rawUiCfg).length > 0)
    property string dockLaunchAnim: (Theme._rawUiCfg && typeof Theme._rawUiCfg.dockLaunchAnim === "string" && Theme._rawUiCfg.dockLaunchAnim !== "") ? Theme._rawUiCfg.dockLaunchAnim : "katana_slash"
    property bool dockAnimStatic: (Theme._rawUiCfg && typeof Theme._rawUiCfg.dockAnimStatic === "boolean") ? Theme._rawUiCfg.dockAnimStatic : false
    property string dockHoverMode: (Theme._rawUiCfg && typeof Theme._rawUiCfg.dockHoverMode === "string" && Theme._rawUiCfg.dockHoverMode !== "") ? Theme._rawUiCfg.dockHoverMode : "hybrid"
    property int dockIconSize: (Theme._rawUiCfg && typeof Theme._rawUiCfg.dockIconSize === "number") ? Math.max(34, Math.min(64, Math.round(Theme._rawUiCfg.dockIconSize))) : 46
    property bool dockAutoHide: (Theme._rawUiCfg && typeof Theme._rawUiCfg.dockAutoHide === "boolean") ? Theme._rawUiCfg.dockAutoHide : false
    property real dockTransparency: (Theme._rawUiCfg && typeof Theme._rawUiCfg.dockTransparency === "number") ? Theme._rawUiCfg.dockTransparency : -1

    function applyUiCfg(d: var): void {
        if (!d || typeof d !== "object") return;
        if (typeof d.dockLaunchAnim === "string" && d.dockLaunchAnim !== "") dockRoot.dockLaunchAnim = d.dockLaunchAnim;
        if (typeof d.dockAnimStatic === "boolean") dockRoot.dockAnimStatic = d.dockAnimStatic;
        if (typeof d.dockHoverMode === "string" && d.dockHoverMode !== "") dockRoot.dockHoverMode = d.dockHoverMode;
        if (typeof d.dockIconSize === "number") dockRoot.dockIconSize = Math.max(34, Math.min(64, Math.round(d.dockIconSize)));
        if (typeof d.dockAutoHide === "boolean") dockRoot.dockAutoHide = d.dockAutoHide;
        if (typeof d.dockTransparency === "number") dockRoot.dockTransparency = d.dockTransparency;
        dockRoot._uiCfgReady = true;
    }

    property var sty: Theme.resolveStyle("shortcuts")
    Connections {
        target: Theme
        function onComponentOverrideChanged(id: string): void {
            if (id === "" || id === "shortcuts") {
                dockRoot.sty = Theme.resolveStyle("shortcuts");
                dockRoot.applyUiCfg(Theme._rawUiCfg);
            }
        }
    }
    readonly property bool dockOff: dockLaunchAnim === "dock_off"
    readonly property bool animOk: !Theme.uiPerfMode && !Theme.uiReduceMotion && sty.allowAnims
    readonly property real effectiveDockTransparency: dockTransparency >= 0 ? Math.max(0.0, Math.min(1.0, dockTransparency)) : (1.0 - sty.alpha)
    readonly property real dockBgAlpha: Math.max(0.0, Math.min(1.0, 1.0 - effectiveDockTransparency))

    // --- Cached Visual Tokens (per-component override via Theme.resolveStyle("shortcuts")) ---
    readonly property int dockRadius: Math.max(6, sty.rad(13))
    readonly property int tileRadius: Math.max(4, Math.min(14, sty.rad(10)))
    readonly property int tipRadius: Math.max(3, sty.rad(5))

    readonly property color dockShadowColor: sty.isDark
        ? Qt.rgba(0, 0, 0, 0.72 * dockBgAlpha)
        : Qt.alpha(sty.text, 0.16 * dockBgAlpha)
    readonly property color dockBgColor: dockBgAlpha <= 0.01
        ? "transparent"
        : Qt.alpha(sty.bg, dockBgAlpha)
    readonly property color dockBorderColor: sty.isDark
        ? Qt.alpha(sty.accent, 0.42 * dockBgAlpha)
        : Qt.alpha(sty.text, 0.24 * dockBgAlpha)
    readonly property color dockBorderPulseColor: Qt.alpha(sty.accent, Math.max(0.45, dockBgAlpha))
    readonly property color tipBgColor: sty.isDark ? sty.bg : sty.card

    readonly property color tileShadowColor: sty.isDark
        ? Qt.rgba(0, 0, 0, 0.58 * Math.max(0.35, dockBgAlpha))
        : Qt.alpha(sty.text, 0.14)
    readonly property color tileCardBaseColor: Qt.alpha(sty.card, dockBgAlpha <= 0.05 ? 0.72 : 0.95)
    readonly property color tileCardHoverColor: sty.isDark
        ? Qt.lighter(sty.card, 1.26)
        : Qt.alpha(sty.accent, 0.14)
    readonly property color tileCardFocusColor: Qt.alpha(sty.accent, sty.isDark ? 0.22 : 0.16)
    readonly property color tileBorderNormalColor: sty.isDark ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(0, 0, 0, 0.16)
    readonly property color tileBorderFocusColor: Qt.alpha(sty.accent, 0.80)
    readonly property color tileBorderMinColor: Qt.alpha(sty.warning, 0.65)
    readonly property color tileStaticGlowFill: Qt.alpha(sty.accent, 0.14)
    readonly property color tileStaticGlowBorder: Qt.alpha(sty.accent, 0.75)
    readonly property color tileFallbackFill: Qt.alpha(sty.accent, 0.18)
    readonly property color tileFallbackBorder: Qt.alpha(sty.accent, 0.52)

    readonly property color indicatorTextDim78: Qt.alpha(sty.text, 0.78)
    readonly property color indicatorTextDim72: Qt.alpha(sty.text, 0.72)
    readonly property color indicatorFocusGlow: Qt.alpha(sty.accent, 0.45)

    readonly property color emptyCardNormalColor: Qt.alpha(sty.card, dockBgAlpha <= 0.05 ? 0.72 : 0.90)
    readonly property color emptyCardHoverColor: Qt.alpha(sty.accent, sty.isDark ? 0.22 : 0.16)
    readonly property color emptyBorderNormalColor: Qt.alpha(sty.text, 0.22)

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
    function triggerPanelPulse(): void {
        if (dockAnimStatic || !animOk) return;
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

    // O(1) lookup caches (reset on desktopIndex update)
    property var _desktopMetaCache: Object.create(null)
    property var _iconPathCache: Object.create(null)
    property string _pendingSavePayload: ""

    // --- Normalize strings for accurate matching ---
    function normalizeKey(str: string): string {
        if (!str) return "";
        return String(str).toLowerCase().replace(/\.desktop$/, "").trim();
    }

    function resolveIconSource(ic: string): string {
        if (!ic) return "";
        let cached = _iconPathCache[ic];
        if (cached !== undefined) return cached;

        let res = "";
        if (ic.startsWith("file://")) {
            res = ic;
        } else if (ic.startsWith("/")) {
            res = "file://" + ic;
        } else {
            try {
                let resolved = Quickshell.iconPath(ic, true);
                if (resolved && resolved !== "") res = resolved;
            } catch (e) {}
        }
        _iconPathCache[ic] = res;
        return res;
    }

    function lookupDesktopMeta(idOrClass: string): var {
        let q = normalizeKey(idOrClass);
        if (!q) return null;

        let cached = _desktopMetaCache[q];
        if (cached !== undefined) return cached;

        let found = null;

        // 1. Native DesktopEntries API
        try {
            if (typeof DesktopEntries !== "undefined" && DesktopEntries) {
                let direct = (typeof DesktopEntries.byId === "function") ? DesktopEntries.byId(idOrClass) : null;
                if (!direct && typeof DesktopEntries.heuristicLookup === "function") {
                    direct = DesktopEntries.heuristicLookup(idOrClass);
                }
                if (direct) {
                    found = {
                        id: normalizeKey(direct.id),
                        name: direct.name || idOrClass,
                        icon: direct.icon || "",
                        exec: direct.execString || "",
                        startupClass: direct.startupClass || ""
                    };
                } else {
                    let vals = DesktopEntries.applications ? DesktopEntries.applications.values : [];
                    for (let i = 0; i < vals.length; i++) {
                        let e = vals[i];
                        if (!e) continue;
                        if (normalizeKey(e.id) === q || normalizeKey(e.startupClass) === q || normalizeKey(e.name) === q) {
                            found = {
                                id: normalizeKey(e.id),
                                name: e.name || idOrClass,
                                icon: e.icon || "",
                                exec: e.execString || "",
                                startupClass: e.startupClass || ""
                            };
                            break;
                        }
                    }
                }
            }
        } catch (err) {}

        // 2. Fallback scanned .desktop index (C++20 shortcuts_helper)
        if (!found) {
            if (desktopIndex[q]) {
                found = desktopIndex[q];
            } else {
                let qCompact = q.replace(/[-_\s]+/g, "");
                if (desktopIndex[qCompact]) found = desktopIndex[qCompact];
            }
        }

        _desktopMetaCache[q] = found;
        return found;
    }

    function clientMatchesPinned(client: var, pinItem: var): bool {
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
    function updateWorkspaceTracking(clients: var): void {
        let liveSet = Object.create(null);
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

    // Single-pass combine: live Hyprland.toplevels (instant) + shortcuts_helper clients (complete with special:minimized)
    function effectiveClientsList(): var {
        let map = Object.create(null);
        let list = hyprClients || [];
        for (let i = 0; i < list.length; i++) {
            let c = list[i];
            if (!c || !c.address) continue;
            map[String(c.address)] = c;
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
                    let addrStr = String(rawAddr);
                    let addr = addrStr.startsWith("0x") ? addrStr : ("0x" + addrStr);
                    let wsObj = t.workspace
                                ? { id: t.workspace.id, name: t.workspace.name || String(t.workspace.id) }
                                : (ipc.workspace || { id: 0, name: "" });
                    let existing = map[addr];
                    if (existing) {
                        if (wsObj && (wsObj.id > 0 || (wsObj.name && wsObj.name !== ""))) {
                            map[addr] = Object.assign({}, existing, { workspace: wsObj });
                        }
                    } else {
                        map[addr] = {
                            address: addr,
                            "class": ipc["class"] || ipc.initialClass || "",
                            initialClass: ipc.initialClass || ipc["class"] || "",
                            title: t.title || ipc.title || "",
                            workspace: wsObj
                        };
                    }
                }
            }
        } catch (err) {}

        let out = [];
        for (let k in map) out.push(map[k]);
        return out;
    }

    // Build items STRICTLY for a given active workspace id (targetWsId)
    function buildItemsForWorkspace(targetWsId: int, _rev: int): var {
        let wsTarget = (targetWsId && targetWsId > 0) ? targetWsId : 1;
        let clients = effectiveClientsList();
        updateWorkspaceTracking(clients);

        let pinned = Array.isArray(pinnedList) ? pinnedList : [];
        let matchedAddrs = Object.create(null);
        let out = [];

        // 1. LEFT ZONE — Pinned apps (ONLY user-added apps; activity lights up ONLY on wsTarget!)
        for (let i = 0; i < pinned.length; i++) {
            let raw = pinned[i];
            if (!raw || (!raw.id && !raw.desktopId && !raw.exec)) continue;
            let meta = lookupDesktopMeta(raw.desktopId || raw.id || raw.startupClass || raw.wmClass || "");
            let item = {
                id: raw.desktopId || raw.id || normalizeKey(raw.wmClass || raw.exec || ""),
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
                    let origWs = minimizedOriginMap[c.address] || wsTarget;
                    if (origWs === wsTarget || item.pinned) {
                        matchedAddrs[c.address] = true;
                        item.minimized = true;
                        if (!item.minimizedAddress) item.minimizedAddress = c.address;
                    }
                } else if (wsId === wsTarget) {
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
        let extraByClass = Object.create(null);
        let extraOrder = [];
        for (let j = 0; j < clients.length; j++) {
            let c = clients[j];
            if (!c || !c.address || matchedAddrs[c.address]) continue;

            let wsId = (c.workspace && typeof c.workspace.id === "number") ? c.workspace.id : 0;
            let wsName = (c.workspace && c.workspace.name) ? String(c.workspace.name) : "";
            let isMin = wsName === "special:minimized";

            if (isMin) {
                let origWs = minimizedOriginMap[c.address] || 0;
                if (origWs !== wsTarget) continue;
            } else if (wsId !== wsTarget) {
                continue;
            }

            let cls = c["class"] || c.initialClass || "";
            if (!cls) continue;
            let key = normalizeKey(cls);

            let ex = extraByClass[key];
            if (!ex) {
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
    function launchNewInstance(app: var): void {
        if (!app) return;
        let cmdStr = (app.exec || "").trim();
        if (cmdStr.startsWith("quickshell ")) {
            Quickshell.execDetached(["sh", "-c", cmdStr]);
            return;
        }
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

    function restoreMinimizedApp(app: var): void {
        if (!app || !app.minimizedAddress) return;
        let ws = (Hyprland.focusedWorkspace && Hyprland.focusedWorkspace.id > 0)
                 ? Hyprland.focusedWorkspace.id
                 : Math.max(1, activeWorkspaceId);
        let addr = app.minimizedAddress;
        delete minimizedOriginMap[addr];
        Quickshell.execDetached([
            helperBin, "batch",
            "dispatch movetoworkspace " + ws + ",address:" + addr + " ; dispatch focuswindow address:" + addr
        ]);
        refreshClientsDebounce.restart();
    }

    function minimizeApp(app: var): void {
        if (!app) return;
        let addr = app.windowAddress || app.minimizedAddress;
        if (!addr) return;
        let origWs = windowLastWsMap[addr] || activeWorkspaceId || 1;
        minimizedOriginMap[addr] = origWs;
        Quickshell.execDetached(["hyprctl", "dispatch", "movetoworkspacesilent", "special:minimized,address:" + addr]);
        refreshClientsDebounce.restart();
    }

    function closeApp(app: var): void {
        if (!app) return;
        let addr = app.windowAddress || app.minimizedAddress;
        if (!addr) return;
        Quickshell.execDetached(["hyprctl", "dispatch", "closewindow", "address:" + addr]);
        refreshClientsDebounce.restart();
    }

    function activateApp(app: var): void {
        if (!app) return;
        if (app.minimized && app.minimizedAddress && !app.running) {
            restoreMinimizedApp(app);
            return;
        }
        if (app.running && app.windowAddresses && app.windowAddresses.length > 0) {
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

    function openContextMenu(app: var, xPos: real): void {
        ctxApp = app;
        ctxAnchorX = xPos;
        ctxMenuOpen = true;
    }

    function closeContextMenu(): void {
        ctxMenuOpen = false;
    }

    // --- Pin / Unpin Persistence (atomic C++20 write via stdin) ---
    function _flushSavePinned(): void {
        if (savePinnedProc.running || _pendingSavePayload === "") return;
        let payload = _pendingSavePayload;
        _pendingSavePayload = "";
        savePinnedProc.stdinEnabled = true;
        savePinnedProc.running = true;
        savePinnedProc.write(payload);
        savePinnedProc.stdinEnabled = false;
    }

    Process {
        id: savePinnedProc
        command: [dockRoot.helperBin, "save-pinned-stdin", dockRoot.shortcutsCfgPath]
        onExited: dockRoot._flushSavePinned()
    }

    function savePinnedList(list: var): void {
        pinnedList = list;
        stateRevision++;
        _pendingSavePayload = JSON.stringify({ pinned: list }, null, 2) + "\n";
        _flushSavePinned();
    }

    function pinApp(app: var): void {
        if (!app) return;
        let base = Array.isArray(pinnedList) ? pinnedList.slice() : [];
        let idNorm = normalizeKey(app.desktopId || app.id || app.wmClass || "");
        for (let i = 0; i < base.length; i++) {
            if (normalizeKey(base[i].desktopId || base[i].id || base[i].wmClass || "") === idNorm) return;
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

    function unpinApp(appId: string): void {
        let base = Array.isArray(pinnedList) ? pinnedList.slice() : [];
        let target = normalizeKey(appId);
        let next = [];
        for (let i = 0; i < base.length; i++) {
            if (normalizeKey(base[i].desktopId || base[i].id || base[i].wmClass || "") !== target) next.push(base[i]);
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
                dockRoot.applyUiCfg(JSON.parse(text() || "{}"));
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

    // --- One-shot native C++20 .desktop metadata index (mtime-cached < 1 ms warm) ---
    Process {
        id: desktopIndexProc
        command: [dockRoot.helperBin, "desktop-index"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let parsed = JSON.parse(text.trim() || "{}");
                    if (parsed && typeof parsed === "object") {
                        dockRoot.desktopIndex = parsed;
                        dockRoot._desktopMetaCache = Object.create(null);
                        dockRoot.stateRevision++;
                    }
                } catch (e) {}
            }
        }
    }

    // --- Live Hyprland Clients & Workspace Tracker (stopped completely when dockOff) ---
    function refreshClients(): void {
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
        command: [dockRoot.helperBin, "clients"]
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
            if (n === "activewindowv2") {
                if (event.data) {
                    let raw = String(event.data).trim().replace(/^0x/, "");
                    dockRoot.activeWindowAddr = raw ? ("0x" + raw) : "";
                }
                dockRoot.stateRevision++;
                return;
            }
            if (n === "activewindow") {
                dockRoot.stateRevision++;
                return;
            }
            if (n === "workspace" || n === "workspacev2" || n === "openwindow" || n === "closewindow" ||
                n === "movewindow" || n === "movewindowv2" || n === "changefloatingmode" ||
                n === "focusedmon" || n === "activespecial") {
                if (n === "workspace" && event.data) {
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
            panelPulseAnim.stop();
            panelPulse = 0.0;
        } else {
            refreshClients();
        }
    }

    Component.onCompleted: {
        if (!desktopIndexProc.running) desktopIndexProc.running = true;
        if (!dockOff) refreshClients();
    }

    Component.onDestruction: {
        refreshClientsDebounce.stop();
        uiCfgReloadTimer.stop();
        shortcutsReloadTimer.stop();
        panelPulseAnim.stop();
        if (clientsProc.running) clientsProc.running = false;
        if (desktopIndexProc.running) desktopIndexProc.running = false;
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
            readonly property bool dockRevealed: dockRoot._uiCfgReady && (!dockRoot.dockAutoHide || edgeSensorHover.hovered || capsuleHover.hovered || dockRoot.ctxMenuOpen || hideGraceTimer.running)

            // Exclusion zone management: always keep ExclusionMode.Normal and set explicit 0 when auto-hide
            // so Hyprland reliably clears reserved bottom space (ExclusionMode.Ignore sends -1 and can leave stale reserved zone).
            WlrLayershell.exclusionMode: ExclusionMode.Normal
            exclusiveZone: (!dockRoot._uiCfgReady || dockRoot.dockAutoHide) ? 0 : (dockBodyH + dockBottomMargin + 4)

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

            Component.onDestruction: {
                hideGraceTimer.stop();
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
                anchors.bottomMargin: dockWin.dockRevealed ? dockWin.dockBottomMargin : -(height + 16)
                width: dockShell.width
                height: dockWin.dockBodyH + 34
                visible: dockWin.dockRevealed || dockSlideAnim.running
                z: 20

                Behavior on anchors.bottomMargin {
                    enabled: dockRoot.animOk
                    NumberAnimation { id: dockSlideAnim; duration: dockRoot.sty.dur(220); easing.type: dockRoot.sty.easeStd }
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
                        enabled: dockRoot.animOk
                        NumberAnimation { duration: dockRoot.sty.dur(140); easing.type: Easing.OutCubic }
                    }

                    // Crisp manga offset hard shadow (fades cleanly to 0 at 100% transparency)
                    Rectangle {
                        visible: dockRoot.dockBgAlpha > 0.04
                        x: 3
                        y: 3
                        width: parent.width
                        height: parent.height
                        radius: dockRoot.dockRadius
                        color: dockRoot.dockShadowColor
                    }

                    // High-contrast kinetic panel surface — transparency applies ONLY here, never to icons/tooltips
                    Rectangle {
                        id: dockPanelBg
                        anchors.fill: parent
                        radius: dockRoot.dockRadius
                        color: dockRoot.dockBgColor
                        border.width: dockRoot.dockBgAlpha <= 0.02 ? 0 : 1.5
                        border.color: dockRoot.panelPulse > 0.05 ? dockRoot.dockBorderPulseColor : dockRoot.dockBorderColor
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
                                GradientStop { position: 0.50; color: dockRoot.sty.accent }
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

                        // SHATTER // KINETIC FRACTURE corner fracture brackets (lazy Loader + single parent opacity)
                        Loader {
                            active: dockRoot.dockBgAlpha > 0.06 && !Theme.uiPerfMode
                            anchors.fill: parent
                            anchors.margins: 4
                            sourceComponent: Item {
                                opacity: (0.52 + dockRoot.panelPulse * 0.48) * dockRoot.dockBgAlpha
                                readonly property color inkCol: Theme.uiIsDark ? "#FFFFFF" : Theme.uiText

                                Rectangle { x: 0; y: 0; width: 10; height: 1.5; color: Theme.uiAccent }
                                Rectangle { x: 0; y: 0; width: 1.5; height: 9; color: parent.inkCol }
                                Rectangle { x: 10; y: 1; width: 5; height: 1; rotation: 45; color: "#FF2A6D"; opacity: 0.8 }

                                Rectangle { anchors.right: parent.right; y: 0; width: 10; height: 1.5; color: "#05D9E8" }
                                Rectangle { anchors.right: parent.right; y: 0; width: 1.5; height: 9; color: parent.inkCol }

                                Rectangle { x: 0; anchors.bottom: parent.bottom; width: 10; height: 1.5; color: "#FF2A6D" }
                                Rectangle { x: 0; anchors.bottom: parent.bottom; width: 1.5; height: 9; color: Theme.uiAccent }

                                Rectangle { anchors.right: parent.right; anchors.bottom: parent.bottom; width: 10; height: 1.5; color: Theme.uiAccent }
                                Rectangle { anchors.right: parent.right; anchors.bottom: parent.bottom; width: 1.5; height: 9; color: "#05D9E8" }
                            }
                        }

                        // Decorative stamp placed at TOP-RIGHT above icons so it NEVER overlaps bottom indicators
                        Text {
                            visible: !Theme.uiPerfMode && !dockWin.isEmptyDock && dockRoot.dockBgAlpha > 0.20 && dockShell.width > 240
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.rightMargin: 12
                            anchors.topMargin: 3
                            text: "DOCK // WS" + dockWin.currentWsId
                            textFormat: Text.PlainText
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

                    // Compact '+' button when BOTH pinned list AND current workspace have 0 windows (lazy Loader)
                    Loader {
                        active: dockWin.isEmptyDock
                        anchors.centerIn: parent
                        width: dockRoot.dockIconSize
                        height: dockRoot.dockIconSize
                        sourceComponent: Item {
                            anchors.fill: parent

                            Rectangle {
                                anchors.fill: parent
                                radius: dockRoot.tileRadius
                                color: emptyAddM.containsMouse ? dockRoot.emptyCardHoverColor : dockRoot.emptyCardNormalColor
                                border.width: emptyAddM.containsMouse ? 1.5 : 1
                                border.color: emptyAddM.containsMouse ? Theme.uiAccent : dockRoot.emptyBorderNormalColor

                                scale: emptyAddM.pressed ? 0.92 : (emptyAddM.containsMouse ? 1.08 : 1.0)
                                Behavior on scale {
                                    enabled: dockRoot.animOk
                                    NumberAnimation { duration: Theme.uiDur(140); easing.type: Easing.OutBack; easing.overshoot: 1.5 }
                                }

                                Text {
                                    anchors.centerIn: parent
                                    text: "+"
                                    textFormat: Text.PlainText
                                    color: emptyAddM.containsMouse ? Theme.uiAccent : Theme.uiText
                                    font.family: Theme.uiFontMono
                                    font.pixelSize: Math.max(16, Math.round(dockRoot.dockIconSize * 0.44))
                                    font.bold: true
                                }
                            }

                            Rectangle {
                                visible: emptyAddM.containsMouse
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.bottom: parent.top
                                anchors.bottomMargin: 10
                                height: 24
                                width: addTipTxt.implicitWidth + 16
                                radius: dockRoot.tipRadius
                                color: dockRoot.tipBgColor
                                border.width: 1
                                border.color: Theme.uiAccent
                                Text {
                                    id: addTipTxt
                                    anchors.centerIn: parent
                                    text: "Добавить приложения"
                                    textFormat: Text.PlainText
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

            // RMB Context Menu anchored right above the clicked icon (lazy Loader: 0 nodes when closed)
            Loader {
                active: dockRoot.ctxMenuOpen && dockRoot.ctxApp !== null
                x: 0
                anchors.bottom: dockHitBox.top
                anchors.bottomMargin: 6
                z: 40
                sourceComponent: ShortcutsContextMenu_UI {
                    dock: dockRoot
                    anchorX: dockRoot.ctxAnchorX
                    parentWidth: dockWin.width
                }
            }
        }
    }
}
