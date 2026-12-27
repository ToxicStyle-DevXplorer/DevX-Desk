// =========================================================================
// [UX] DEVX STYLE ADDONS HOST — Isolated Concept Pack Addon Runtime
// Mounts `addons[]` declared in the active Style Pack:
//   - mode: "persistent" -> loaded while the style is active (if enabled)
//   - mode: "onDemand"   -> lazy-loaded via open/toggle, unloaded on close
// Switching to another style immediately destroys all previous addons (0% CPU/RAM).
// Loader.Error is caught and reported to Theme.styleSlotErrors without crashing shell.
// =========================================================================
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import "../../theme"

Scope {
    id: host

    property var openMap: ({})
    property var _pendingCalls: ({})
    property var _loadersById: ({})

    signal addonsChanged()

    function _cloneObj(src) {
        const out = {};
        if (src && typeof src === "object") {
            const ks = Object.keys(src);
            for (let i = 0; i < ks.length; i++) out[ks[i]] = src[ks[i]];
        }
        return out;
    }

    function _findAddonMeta(id: string): var {
        const list = Theme.activeStyleAddons;
        if (!Array.isArray(list)) return null;
        for (let i = 0; i < list.length; i++) {
            if (list[i] && list[i].id === id) return list[i];
        }
        return null;
    }

    function _resetForActiveStyle(): void {
        const nextOpen = {};
        const list = Theme.activeStyleAddons;
        if (Array.isArray(list)) {
            for (let i = 0; i < list.length; i++) {
                const a = list[i];
                if (a && a.mode === "onDemand" && a.defaultOpen === true && a.enabled !== false) {
                    nextOpen[a.id] = true;
                }
            }
        }
        host.openMap = nextOpen;
        host._pendingCalls = ({});
        Theme.activeAddonStates = ({});
        Theme.activeAddonStatesRev = Theme.activeAddonStatesRev + 1;
        host.addonsChanged();
    }

    function _setOpenFlag(id: string, isOpen: bool): void {
        const next = _cloneObj(host.openMap);
        if (isOpen) next[id] = true;
        else delete next[id];
        host.openMap = next;
    }

    function _invokeOnItem(it: var, method: string, arg: string): bool {
        if (!it || !method) return false;
        if (method === "toggle" && typeof it.toggle === "function") { it.toggle(); return true; }
        if (method === "open" && typeof it.open === "function") { it.open(); return true; }
        if (method === "close" && typeof it.close === "function") { it.close(); return true; }
        if (typeof it.handleAction === "function") { it.handleAction(method, arg || ""); return true; }
        if (typeof it[method] === "function") {
            if (arg !== undefined && arg !== "") it[method](arg);
            else it[method]();
            return true;
        }
        return false;
    }

    function openAddon(id: string): void {
        const meta = _findAddonMeta(id);
        if (!meta || meta.enabled === false) return;
        const ldr = host._loadersById[id];
        if (meta.mode === "onDemand") {
            if (ldr && ldr.active && ldr.item) {
                if (typeof ldr.item.open === "function") ldr.item.open();
                else if (ldr.item.open !== undefined) ldr.item.open = true;
            } else {
                const pend = _cloneObj(host._pendingCalls);
                pend[id] = { method: "open", arg: "" };
                host._pendingCalls = pend;
                _setOpenFlag(id, true);
            }
        } else if (ldr && ldr.item) {
            if (typeof ldr.item.open === "function") ldr.item.open();
            else if (ldr.item.open !== undefined) ldr.item.open = true;
        }
        host.addonsChanged();
    }

    function closeAddon(id: string): void {
        const meta = _findAddonMeta(id);
        if (!meta) return;
        const ldr = host._loadersById[id];
        if (ldr && ldr.item) {
            if (typeof ldr.item.close === "function") ldr.item.close();
            else if (ldr.item.open !== undefined) ldr.item.open = false;
        }
        if (meta.mode === "onDemand") {
            if (ldr && ldr.scheduleUnload) ldr.scheduleUnload();
            else _setOpenFlag(id, false);
        }
        host.addonsChanged();
    }

    function toggleAddon(id: string): void {
        const meta = _findAddonMeta(id);
        if (!meta || meta.enabled === false) return;
        const ldr = host._loadersById[id];
        if (meta.mode === "onDemand") {
            if (host.openMap[id] && ldr && ldr.active && ldr.item) {
                if (typeof ldr.item.toggle === "function") {
                    ldr.item.toggle();
                    if (ldr.item.open === false && ldr.scheduleUnload) ldr.scheduleUnload();
                } else {
                    closeAddon(id);
                }
            } else {
                const pend = _cloneObj(host._pendingCalls);
                pend[id] = { method: "open", arg: "" };
                host._pendingCalls = pend;
                _setOpenFlag(id, true);
            }
        } else if (ldr && ldr.item) {
            if (typeof ldr.item.toggle === "function") ldr.item.toggle();
            else if (ldr.item.open !== undefined) ldr.item.open = !ldr.item.open;
        }
        host.addonsChanged();
    }

    function callAddon(id: string, method: string, arg: string): void {
        const meta = _findAddonMeta(id);
        if (!meta || meta.enabled === false || !method) return;
        const ldr = host._loadersById[id];
        if (ldr && ldr.active && ldr.item) {
            _invokeOnItem(ldr.item, method, arg || "");
            return;
        }
        if (meta.mode === "onDemand") {
            const pend = _cloneObj(host._pendingCalls);
            pend[id] = { method: method, arg: arg || "" };
            host._pendingCalls = pend;
            _setOpenFlag(id, true);
        }
    }

    function addonList(): var {
        const list = Theme.activeStyleAddons;
        const out = [];
        if (!Array.isArray(list)) return out;
        for (let i = 0; i < list.length; i++) {
            const a = list[i];
            const ldr = host._loadersById[a.id];
            const errKey = "addon:" + a.id;
            const errMsg = (Theme.styleSlotErrors && Theme.styleSlotErrors[errKey]) ? Theme.styleSlotErrors[errKey] : "";
            out.push({
                id: a.id,
                name: a.name,
                sub: a.sub || "",
                file: a.file,
                mode: a.mode,
                enabled: a.enabled !== false,
                active: Boolean(ldr && ldr.active && ldr.status === Loader.Ready),
                open: Boolean(ldr && ldr.item && (ldr.item.open === undefined ? true : ldr.item.open)),
                error: errMsg
            });
        }
        return out;
    }

    Connections {
        target: Theme
        function onStylePackChanged(): void {
            host._resetForActiveStyle();
        }
        function onAddonCommandRequested(action: string, addonId: string, method: string, arg: string): void {
            if (action === "toggle") host.toggleAddon(addonId);
            else if (action === "open") host.openAddon(addonId);
            else if (action === "close") host.closeAddon(addonId);
            else if (action === "call") host.callAddon(addonId, method, arg);
        }
    }

    Component.onCompleted: _resetForActiveStyle()

    Variants {
        model: Theme.activeStyleAddons

        Loader {
            id: addonLoader
            required property var modelData
            readonly property string aid: String(modelData.id || "")
            readonly property string amode: String(modelData.mode || "persistent")
            readonly property bool aenabled: modelData.enabled !== false
            readonly property bool wantActive: aenabled && (amode === "persistent" ? true : Boolean(host.openMap[aid]))

            active: wantActive
            source: active ? String(modelData.url || "") : ""

            function publishState(): void {
                const errKey = "addon:" + aid;
                const hasErr = Boolean(Theme.styleSlotErrors && Theme.styleSlotErrors[errKey]);
                const isReady = active && status === Loader.Ready;
                const isOpen = isReady && item ? (item.open === undefined ? true : Boolean(item.open)) : false;
                Theme.setAddonRuntimeState(aid, {
                    active: isReady,
                    open: isOpen,
                    error: hasErr
                });
            }

            function scheduleUnload(): void {
                if (amode === "onDemand") unloadTimer.restart();
            }

            Timer {
                id: unloadTimer
                interval: 450
                repeat: false
                onTriggered: {
                    if (addonLoader.amode !== "onDemand") return;
                    if (!addonLoader.item || addonLoader.item.open === false || addonLoader.item.open === undefined) {
                        host._setOpenFlag(addonLoader.aid, false);
                    }
                }
            }

            Connections {
                target: addonLoader.item
                ignoreUnknownSignals: true
                function onOpenChanged(): void {
                    addonLoader.publishState();
                    if (addonLoader.amode === "onDemand" && addonLoader.item && addonLoader.item.open === false) {
                        unloadTimer.restart();
                    } else {
                        unloadTimer.stop();
                    }
                    host.addonsChanged();
                }
            }

            onStatusChanged: {
                const errKey = "addon:" + aid;
                if (status === Loader.Error) {
                    const errMsg = "Failed to load addon " + String(modelData.file || aid);
                    console.warn("[StyleAddonsHost_UX] " + errMsg);
                    Theme.reportStyleError(errKey, errMsg);
                    if (amode === "onDemand") host._setOpenFlag(aid, false);
                    publishState();
                    host.addonsChanged();
                } else if (status === Loader.Ready && item) {
                    Theme.clearStyleError(errKey);
                    if (item.addonId !== undefined) item.addonId = aid;
                    const pend = host._pendingCalls[aid];
                    if (pend) {
                        const nextPend = host._cloneObj(host._pendingCalls);
                        delete nextPend[aid];
                        host._pendingCalls = nextPend;
                        host._invokeOnItem(item, pend.method, pend.arg);
                    }
                    publishState();
                    host.addonsChanged();
                } else {
                    publishState();
                }
            }

            Component.onCompleted: {
                const next = host._cloneObj(host._loadersById);
                next[aid] = addonLoader;
                host._loadersById = next;
                publishState();
            }

            Component.onDestruction: {
                unloadTimer.stop();
                if (host._loadersById[aid] === addonLoader) {
                    const next = host._cloneObj(host._loadersById);
                    delete next[aid];
                    host._loadersById = next;
                }
                Theme.setAddonRuntimeState(aid, null);
                Theme.clearStyleError("addon:" + aid);
            }
        }
    }
}
