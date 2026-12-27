pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

QtObject {
    id: root

    // =========================================================================
    // 1. БАЗОВАЯ ПАЛИТРА MATUGEN (colors.json) — ЧИСТАЯ, ДЛЯ ВСЕХ ОКНОВ ПРОЕКТА
    // =========================================================================
    property bool _colorsLoaded: false
    property color _rawBgBase: "#060608"
    property color _rawBgCard: "#0E0E12"
    property color _rawBgElevated: "#17171E"
    property color _rawBorderDefault: "#25252E"
    property color _rawTextPrimary: "#F3F3F6"
    property color _rawTextSecondary: "#8B8B98"
    property color _rawAccentPrimary: "#E11D48"
    property color _rawMatrixOff: "#1E1E26"

    property color bgBase: "#060608"
    property color bgCard: "#0E0E12"
    property color bgElevated: "#17171E"
    property color borderDefault: "#25252E"
    property color borderActive: "#424250"
    property color textPrimary: "#F3F3F6"
    property color textSecondary: "#8B8B98"
    property color accentPrimary: "#E11D48"
    property color matrixOff: "#1E1E26"

    Behavior on bgBase { enabled: root._colorsLoaded && !root.uiPerfMode; ColorAnimation { duration: root.animNormal } }
    Behavior on bgCard { enabled: root._colorsLoaded && !root.uiPerfMode; ColorAnimation { duration: root.animNormal } }
    Behavior on bgElevated { enabled: root._colorsLoaded && !root.uiPerfMode; ColorAnimation { duration: root.animNormal } }
    Behavior on borderDefault { enabled: root._colorsLoaded && !root.uiPerfMode; ColorAnimation { duration: root.animNormal } }
    Behavior on borderActive { enabled: root._colorsLoaded && !root.uiPerfMode; ColorAnimation { duration: root.animNormal } }
    Behavior on textPrimary { enabled: root._colorsLoaded && !root.uiPerfMode; ColorAnimation { duration: root.animNormal } }
    Behavior on textSecondary { enabled: root._colorsLoaded && !root.uiPerfMode; ColorAnimation { duration: root.animNormal } }
    Behavior on accentPrimary { enabled: root._colorsLoaded && !root.uiPerfMode; ColorAnimation { duration: root.animNormal } }
    Behavior on matrixOff { enabled: root._colorsLoaded && !root.uiPerfMode; ColorAnimation { duration: root.animNormal } }

    readonly property string fontDisplay: "JetBrainsMono Nerd Font"
    readonly property string fontMono: "JetBrainsMono Nerd Font"
    readonly property int radiusOuter: 18
    readonly property int radiusInner: 12
    readonly property int animFast: 160
    readonly property int animNormal: 260

    // =========================================================================
    // 2. ЕДИНЫЙ ЖИВОЙ ДВИЖОК СТИЛЕЙ ИЗ SETTINGS (~/.config/quickshell/devx-ui.json)
    //    100% синхронизирован с 12 стилями ОС, Light/Dark/Auto, акцентом,
    //    радиусами, шрифтами, профилями анимаций и perfMode.
    // =========================================================================
    property string uiStylePreset: "system"
    property string uiColorMode: "dark"
    property int uiAutoDarkFrom: 19
    property int uiAutoDarkTo: 7
    property string uiAccentMode: "preset"
    property color uiCustomAccent: "#3e91ff"
    property bool uiDynamicColor: false
    property real uiRadiusOverride: -1
    property real uiOpacityOverride: -1
    property real uiFontScale: 1.0
    property string uiIconStyleCfg: "preset"
    property string uiSelStyleCfg: "preset"
    property string uiSwitchStyleCfg: "preset"
    property string uiFontOverride: ""
    property bool uiSolidSurfaces: false
    property string uiAnimProfile: "auto"
    property real uiAnimSpeed: 1.0
    property real uiOvershootMul: 1.0
    property bool uiReduceMotion: false
    property bool uiAnimWindow: true
    property bool uiAnimTabs: true
    property bool uiAnimHover: true
    property string uiTabAnimOverride: "auto"
    property bool uiPerfMode: false

    property int _nowHour: new Date().getHours()

    // Минимальный аварийный fallback на случай пустой/недоступной папки ~/.config/quickshell/styles/
    // Единый источник правды для всех 13 стилей (12 базовых + pixel + кастомные) — папка styles/<id>/style.json
    readonly property var _stylePresets: [
        { id: "system", order: 1, name: "DevX System", sub: "Soft Editorial Manga", accent: "", r: 0.48, op: 0.95, card: 1.0, title: 24, font: "sans-serif", icon: "manga", sel: "manga", sw: "manga", anim: "manga", border: 1, dyn: false, isPack: false, isolation: "inherit", enabledSlots: [], disabledSlots: [], disabled: [], layout: ({}), overrides: ({}), addons: [], assetsUrl: "", lockscreen: ({}),
          dark:  { bg: "#0f1014", surface: "#17181e", text: "#f2f2f5", dim: "#8e8e9a" },
          light: { bg: "#f6f4ef", surface: "#fcfbf9", text: "#18181b", dim: "#686873" } }
    ]

    readonly property var _builtinLockStyles: [
        { id: "aether",    name: "Aether Lotus (3D)",      sub: "360° HiDPI Glass Flower · Faceted Petals · 10 FX",      file: "LockAetherLotus_UI.qml",      badge: "09", tag3d: true,  isPack: false, onlyForStyle: false, ownerStyle: "" },
        { id: "chrono",    name: "Chronos Astrolabe (3D)", sub: "360° 3-Axis Crystal Armillary · 3D Clock · Satellites", file: "LockChronosAstrolabe_UI.qml", badge: "10", tag3d: true,  isPack: false, onlyForStyle: false, ownerStyle: "" },
        { id: "phonk",     name: "Phonk Tunnel",           sub: "3D Beat Tilt · Tunnel · Cava + Lyrics",                 file: "LockPhonkTunnel_UI.qml",      badge: "01", tag3d: false, isPack: false, onlyForStyle: false, ownerStyle: "" },
        { id: "vinyl",     name: "Vinyl Lyric Deck",       sub: "Spinning Platter · Radial Cava · Studio Lyrics",        file: "LockVinylDeck_UI.qml",        badge: "02", tag3d: false, isPack: false, onlyForStyle: false, ownerStyle: "" },
        { id: "editorial", name: "Editorial Poster",       sub: "Manga Cover · Mirrored Cava · Dialogue Lyrics",         file: "LockEditorialPoster_UI.qml",  badge: "03", tag3d: false, isPack: false, onlyForStyle: false, ownerStyle: "" },
        { id: "prism",     name: "Prism HUD",              sub: "Dual-Ring Radar · Telemetry Wings · Console",           file: "LockPrismHud_UI.qml",         badge: "04", tag3d: false, isPack: false, onlyForStyle: false, ownerStyle: "" },
        { id: "bios",      name: "Minimal BIOS Matrix",    sub: "Clean btop TUI · POST Cascade · Block Cava",            file: "LockBiosMatrix_UI.qml",       badge: "05", tag3d: false, isPack: false, onlyForStyle: false, ownerStyle: "" },
        { id: "fighter",   name: "Ace Combat HUD",         sub: "Collimator Pitch Ladder · Target Lock · Comms",         file: "LockFighterHud_UI.qml",       badge: "06", tag3d: false, isPack: false, onlyForStyle: false, ownerStyle: "" },
        { id: "synth",     name: "Synthwave Horizon",      sub: "55/45 Sun & 3D Grid · Hyperjump · VHS OSD",             file: "LockSynthHorizon_UI.qml",     badge: "07", tag3d: false, isPack: false, onlyForStyle: false, ownerStyle: "" },
        { id: "vault",     name: "Biometric Vault",        sub: "3-Ring Bolt Lock · +15° Dial · Blast Doors",            file: "LockCyberVault_UI.qml",       badge: "08", tag3d: false, isPack: false, onlyForStyle: false, ownerStyle: "" }
    ]

    // =========================================================================
    // 2.1. DEVX STYLE / CONCEPT PACKS (styles/<id>/style.json + overrides + disabled + addons + lockscreen + assets)
    // =========================================================================
    property var _rawStylePacks: []
    property bool _stylePacksLoaded: false
    readonly property bool stylePacksLoaded: _stylePacksLoaded
    property int stylePacksRev: 0
    property var styleSlotErrors: ({})
    property int styleSlotErrorsRev: 0
    property var activeAddonStates: ({})
    property int activeAddonStatesRev: 0

    signal stylePacksUpdated()
    signal stylePackChanged()
    signal addonCommandRequested(string action, string addonId, string method, string arg)

    onUiStylePresetChanged: {
        root.clearAllStyleErrors();
        root.stylePackChanged();
    }

    function _mergePalette(basePal, packPal) {
        const b = basePal || { bg: "#0f1014", surface: "#17181e", text: "#f2f2f5", dim: "#8e8e9a" };
        if (!packPal || typeof packPal !== "object") return b;
        return {
            bg: (typeof packPal.bg === "string" && packPal.bg !== "") ? packPal.bg : b.bg,
            surface: (typeof packPal.surface === "string" && packPal.surface !== "") ? packPal.surface : b.surface,
            text: (typeof packPal.text === "string" && packPal.text !== "") ? packPal.text : b.text,
            dim: (typeof packPal.dim === "string" && packPal.dim !== "") ? packPal.dim : b.dim
        };
    }

    function _mergeLayout(baseLayout, packLayout) {
        const out = {};
        if (baseLayout && typeof baseLayout === "object") {
            const bk = Object.keys(baseLayout);
            for (let i = 0; i < bk.length; i++) {
                const k = bk[i];
                const v = baseLayout[k];
                if (v && typeof v === "object" && !Array.isArray(v)) out[k] = root._cloneObj(v);
                else out[k] = v;
            }
        }
        if (packLayout && typeof packLayout === "object") {
            const pk = Object.keys(packLayout);
            for (let j = 0; j < pk.length; j++) {
                const k = pk[j];
                const v = packLayout[k];
                if (v && typeof v === "object" && !Array.isArray(v)) {
                    const prev = (out[k] && typeof out[k] === "object" && !Array.isArray(out[k])) ? root._cloneObj(out[k]) : {};
                    const sk = Object.keys(v);
                    for (let m = 0; m < sk.length; m++) prev[sk[m]] = v[sk[m]];
                    out[k] = prev;
                } else {
                    out[k] = v;
                }
            }
        }
        return out;
    }

    function _mergePackOverBase(pack, base) {
        const b = base || _stylePresets[0];
        const iso = (pack.isolation === "strict" || pack.isolation === "inherit")
                    ? pack.isolation
                    : (b.isolation === "strict" ? "strict" : "inherit");
        const dis = Array.isArray(pack.disabledSlots)
                    ? pack.disabledSlots
                    : (Array.isArray(pack.disabled) ? pack.disabled : []);
        const en = Array.isArray(pack.enabledSlots) ? pack.enabledSlots : [];
        return {
            id: String(pack.id),
            order: (typeof pack.order === "number") ? pack.order : 999999,
            name: (typeof pack.name === "string" && pack.name !== "") ? pack.name : b.name,
            sub: (typeof pack.sub === "string") ? pack.sub : b.sub,
            extendsId: (typeof pack.extends === "string") ? pack.extends : "",
            accent: (typeof pack.accent === "string") ? pack.accent : b.accent,
            r: (typeof pack.r === "number") ? pack.r : b.r,
            op: (typeof pack.op === "number") ? pack.op : b.op,
            card: (typeof pack.card === "number") ? pack.card : b.card,
            title: (typeof pack.title === "number") ? pack.title : b.title,
            font: (typeof pack.font === "string" && pack.font !== "") ? pack.font : b.font,
            icon: (typeof pack.icon === "string" && pack.icon !== "") ? pack.icon : b.icon,
            sel: (typeof pack.sel === "string" && pack.sel !== "") ? pack.sel : b.sel,
            sw: (typeof pack.sw === "string" && pack.sw !== "") ? pack.sw : b.sw,
            anim: (typeof pack.anim === "string" && pack.anim !== "") ? pack.anim : b.anim,
            border: (typeof pack.border === "number") ? pack.border : b.border,
            dyn: (typeof pack.dyn === "boolean") ? pack.dyn : b.dyn,
            dark: _mergePalette(b.dark, pack.dark),
            light: _mergePalette(b.light, pack.light),
            layout: _mergeLayout(b.layout, pack.layout),
            isolation: iso,
            enabledSlots: en,
            disabledSlots: dis,
            disabled: dis,
            overrides: (pack.overrides && typeof pack.overrides === "object") ? pack.overrides : ({}),
            addons: Array.isArray(pack.addons) ? pack.addons : [],
            assetsUrl: (typeof pack.assetsUrl === "string") ? pack.assetsUrl : "",
            lockscreen: (pack.lockscreen && typeof pack.lockscreen === "object") ? pack.lockscreen : ({}),
            packDir: (typeof pack.packDir === "string") ? pack.packDir : "",
            isPack: true
        };
    }

    function _resolvePackChain(id, rawMap, resolvedMap, visiting, depth) {
        if (resolvedMap[id]) return resolvedMap[id];
        const rawP = rawMap[id];
        if (!rawP) return _stylePresets[0];
        if (depth > 8 || visiting[id]) {
            console.warn("[Theme] Circular or too-deep extends chain detected for style pack:", id);
            return _mergePackOverBase(rawP, _stylePresets[0]);
        }
        visiting[id] = true;
        let base = _stylePresets[0];
        if (typeof rawP.extends === "string" && rawP.extends !== "" && rawP.extends !== id) {
            if (rawMap[rawP.extends]) {
                base = _resolvePackChain(rawP.extends, rawMap, resolvedMap, visiting, depth + 1);
            }
        }
        const merged = _mergePackOverBase(rawP, base);
        delete visiting[id];
        resolvedMap[id] = merged;
        return merged;
    }

    readonly property var allStylePresets: {
        const _rev = root.stylePacksRev;
        const rawMap = Object.create(null);
        const packs = root._rawStylePacks;
        if (Array.isArray(packs)) {
            for (let i = 0; i < packs.length; i++) {
                const rawP = packs[i];
                if (rawP && typeof rawP === "object" && typeof rawP.id === "string" && rawP.id !== "") {
                    rawMap[rawP.id] = rawP;
                }
            }
        }

        const byId = Object.create(null);
        for (let b = 0; b < _stylePresets.length; b++) {
            byId[_stylePresets[b].id] = _stylePresets[b];
        }

        const resolvedMap = Object.create(null);
        const visiting = Object.create(null);
        const packIds = Object.keys(rawMap);
        for (let j = 0; j < packIds.length; j++) {
            const pid = packIds[j];
            byId[pid] = _resolvePackChain(pid, rawMap, resolvedMap, visiting, 0);
        }

        const out = [];
        const allIds = Object.keys(byId);
        for (let k = 0; k < allIds.length; k++) out.push(byId[allIds[k]]);
        out.sort(function(a, b) {
            const oa = (typeof a.order === "number") ? a.order : 999999;
            const ob = (typeof b.order === "number") ? b.order : 999999;
            if (oa !== ob) return oa - ob;
            return String(a.id || a.name).toLowerCase().localeCompare(String(b.id || b.name).toLowerCase());
        });
        return out;
    }

    readonly property var activeStyleOverrides: {
        const _g = root._globalStyleRev;
        const _r = root.stylePacksRev;
        return (root._uiSty && root._uiSty.overrides && typeof root._uiSty.overrides === "object") ? root._uiSty.overrides : ({});
    }

    readonly property string activeStyleIsolation: {
        const _g = root._globalStyleRev;
        const _r = root.stylePacksRev;
        return (root._uiSty && root._uiSty.isolation === "strict") ? "strict" : "inherit";
    }

    readonly property var activeStyleEnabledSlots: {
        const _g = root._globalStyleRev;
        const _r = root.stylePacksRev;
        return (root._uiSty && Array.isArray(root._uiSty.enabledSlots)) ? root._uiSty.enabledSlots : [];
    }

    readonly property var activeStyleDisabledSlots: {
        const _g = root._globalStyleRev;
        const _r = root.stylePacksRev;
        return (root._uiSty && Array.isArray(root._uiSty.disabledSlots)) ? root._uiSty.disabledSlots : [];
    }

    readonly property var activeStyleDisabled: activeStyleDisabledSlots

    readonly property var activeStyleAddons: {
        const _g = root._globalStyleRev;
        const _r = root.stylePacksRev;
        return (root._uiSty && Array.isArray(root._uiSty.addons)) ? root._uiSty.addons : [];
    }

    readonly property string activeStyleAssetsUrl: {
        const _g = root._globalStyleRev;
        const _r = root.stylePacksRev;
        return (root._uiSty && typeof root._uiSty.assetsUrl === "string") ? root._uiSty.assetsUrl : "";
    }

    // Безопасный реактивный доступ к пресету (никогда не возвращает undefined, избегает Object.create(null) QVariant-бага в Qt 6.12)
    function presetFor(presetId: string): var {
        const _r = root.stylePacksRev;
        const _g = root._globalStyleRev;
        const list = root.allStylePresets;
        if (presetId && Array.isArray(list)) {
            for (let i = 0; i < list.length; i++) {
                if (list[i] && list[i].id === presetId) return list[i];
            }
        }
        return (Array.isArray(list) && list.length > 0) ? list[0] : root._stylePresets[0];
    }

    function isProtectedSlot(slotName: string): bool {
        if (!slotName) return false;
        const low = String(slotName).toLowerCase();
        return low === "settings" || low === "lockscreen" || low === "power";
    }

    function isSlotEnabled(slotName: string): bool {
        const _g = root._globalStyleRev;
        const _r = root.stylePacksRev;
        if (!slotName || slotName === "") return true;
        // Anti-Lockout Guardrail: Settings, LockScreen и Power всегда доступны
        if (root.isProtectedSlot(slotName)) return true;
        if (root.activeStyleIsolation === "strict") {
            if (root.styleOverrideUrl(slotName) !== "") return true;
            const en = root.activeStyleEnabledSlots;
            for (let i = 0; i < en.length; i++) {
                if (en[i] === slotName) return true;
            }
            return false;
        }
        const dis = root.activeStyleDisabledSlots;
        for (let j = 0; j < dis.length; j++) {
            if (dis[j] === slotName) return false;
        }
        return true;
    }

    function isSlotDisabled(slotName: string): bool {
        return !root.isSlotEnabled(slotName);
    }

    function reportStyleError(key: string, msg: string): void {
        if (!key) return;
        const next = root._cloneObj(root.styleSlotErrors);
        const txt = String(msg || "Failed to load QML component");
        if (next[key] === txt) return;
        next[key] = txt;
        root.styleSlotErrors = next;
        root.styleSlotErrorsRev = root.styleSlotErrorsRev + 1;
    }

    function clearStyleError(key: string): void {
        if (!key || !root.styleSlotErrors || root.styleSlotErrors[key] === undefined) return;
        const next = root._cloneObj(root.styleSlotErrors);
        delete next[key];
        root.styleSlotErrors = next;
        root.styleSlotErrorsRev = root.styleSlotErrorsRev + 1;
    }

    function clearAllStyleErrors(): void {
        if (!root.styleSlotErrors || Object.keys(root.styleSlotErrors).length === 0) return;
        root.styleSlotErrors = ({});
        root.styleSlotErrorsRev = root.styleSlotErrorsRev + 1;
    }

    function setAddonRuntimeState(addonId: string, stateObj: var): void {
        if (!addonId) return;
        const next = root._cloneObj(root.activeAddonStates);
        if (stateObj === null || stateObj === undefined) delete next[addonId];
        else next[addonId] = stateObj;
        root.activeAddonStates = next;
        root.activeAddonStatesRev = root.activeAddonStatesRev + 1;
    }

    function requestAddonAction(action: string, addonId: string, method: string, arg: string): void {
        root.addonCommandRequested(action || "toggle", addonId || "", method || "", arg || "");
    }

    function isBuiltinLockStyle(lockId: string): bool {
        for (let i = 0; i < _builtinLockStyles.length; i++) {
            if (_builtinLockStyles[i].id === lockId) return true;
        }
        return false;
    }

    function applyStylePresetDirect(styleId: string): bool {
        const target = root._presetMap[styleId];
        if (!target) return false;
        const wasLite = root.uiStylePreset === "lite";
        const merged = root._cloneObj(root._rawUiCfg);
        merged.stylePreset = target.id;
        merged.radiusOverride = -1;
        merged.opacityOverride = -1;
        merged.iconStyle = "preset";
        merged.selStyle = "preset";
        merged.switchStyle = "preset";
        merged.fontOverride = "";
        merged.dynamicColor = Boolean(target.dyn);
        if (merged.accentMode === "system" && target.id !== "system") merged.accentMode = "preset";
        merged.animProfile = "auto";
        merged.tabAnimOverride = "auto";
        if (target.id === "lite") { merged.solidSurfaces = true; merged.perfMode = true; }
        else if (wasLite) { merged.solidSurfaces = false; merged.perfMode = false; }

        const defLock = root.defaultLockStyleFor(target.id);
        if (defLock !== "" && root.isLockStyleAvailable(defLock, target.id)) {
            merged.lockStyle = defLock;
            root.uiLockStyle = defLock;
        } else if (!root.isLockStyleAvailable(root.uiLockStyle, target.id)) {
            merged.lockStyle = "editorial";
            root.uiLockStyle = "editorial";
        }

        root._rawUiCfg = merged;
        root.uiStylePreset = target.id;
        root.uiRadiusOverride = -1;
        root.uiOpacityOverride = -1;
        root.uiIconStyleCfg = "preset";
        root.uiSelStyleCfg = "preset";
        root.uiSwitchStyleCfg = "preset";
        root.uiFontOverride = "";
        root.uiDynamicColor = Boolean(target.dyn);
        root.uiAnimProfile = "auto";
        root.uiTabAnimOverride = "auto";
        if (target.id === "lite") { root.uiSolidSurfaces = true; root.uiPerfMode = true; }
        else if (wasLite) { root.uiSolidSurfaces = false; root.uiPerfMode = false; }

        root._invalidateAllStyles();
        root._hasPendingOverrideSave = true;
        root._writeOverridesToDiskNow();
        return true;
    }

    function _getNestedProp(obj, path, fallback) {
        if (!obj || typeof obj !== "object" || !path || path === "") return fallback;
        const parts = String(path).split(".");
        let cur = obj;
        for (let i = 0; i < parts.length; i++) {
            if (cur === null || cur === undefined || typeof cur !== "object") return fallback;
            cur = cur[parts[i]];
        }
        return (cur !== undefined && cur !== null) ? cur : fallback;
    }

    function styleProp(path: string, fallback: var): var {
        const _g = root._globalStyleRev;
        const _r = root.stylePacksRev;
        return root._getNestedProp(root._uiSty ? root._uiSty.layout : null, path, fallback);
    }

    function stylePropFor(moduleId: string, path: string, fallback: var): var {
        const st = root.resolveStyle(moduleId);
        return root._getNestedProp(st ? st.layout : null, path, fallback);
    }

    function styleOverrideUrl(slotName: string): string {
        const _g = root._globalStyleRev;
        const _r = root.stylePacksRev;
        if (!slotName || !root._uiSty || !root._uiSty.overrides) return "";
        const u = root._uiSty.overrides[slotName];
        return (typeof u === "string" && u.startsWith("file://")) ? u : "";
    }

    function defaultLockStyleFor(styleId: string): string {
        const _r = root.stylePacksRev;
        const sty = root._presetMap[styleId];
        if (sty && sty.lockscreen && typeof sty.lockscreen.defaultLockStyle === "string") {
            return sty.lockscreen.defaultLockStyle;
        }
        return "";
    }

    readonly property var _allPackLockStyles: {
        const _r = root.stylePacksRev;
        const list = [];
        const presets = root.allStylePresets;
        for (let i = 0; i < presets.length; i++) {
            const ls = presets[i].lockscreen;
            if (!ls || !Array.isArray(ls.exclusive)) continue;
            for (let j = 0; j < ls.exclusive.length; j++) {
                const entry = ls.exclusive[j];
                if (entry && typeof entry.id === "string" && typeof entry.url === "string" && entry.url.startsWith("file://")) {
                    list.push(entry);
                }
            }
        }
        return list;
    }

    readonly property var availableLockStyles: {
        const _g = root._globalStyleRev;
        const _r = root.stylePacksRev;
        const activeId = root.uiStyleId;
        const out = [];
        const packLocks = root._allPackLockStyles;
        for (let i = 0; i < packLocks.length; i++) {
            const e = packLocks[i];
            if (!e.onlyForStyle || e.ownerStyle === activeId) out.push(e);
        }
        for (let j = 0; j < _builtinLockStyles.length; j++) {
            out.push(_builtinLockStyles[j]);
        }
        return out;
    }

    function isLockStyleAvailable(lockId: string, styleId: string): bool {
        const _r = root.stylePacksRev;
        const sid = (styleId && styleId !== "") ? styleId : root.uiStyleId;
        for (let i = 0; i < _builtinLockStyles.length; i++) {
            if (_builtinLockStyles[i].id === lockId) return true;
        }
        const packLocks = root._allPackLockStyles;
        for (let j = 0; j < packLocks.length; j++) {
            const e = packLocks[j];
            if (e.id === lockId) return (!e.onlyForStyle || e.ownerStyle === sid);
        }
        return false;
    }

    function resolveLockScreenUrl(lockId: string, styleId: string): string {
        const _r = root.stylePacksRev;
        const sid = (styleId && styleId !== "") ? styleId : root.uiStyleId;
        const packLocks = root._allPackLockStyles;
        for (let i = 0; i < packLocks.length; i++) {
            const e = packLocks[i];
            if (e.id === lockId && (!e.onlyForStyle || e.ownerStyle === sid)) {
                return e.url;
            }
        }
        for (let j = 0; j < _builtinLockStyles.length; j++) {
            if (_builtinLockStyles[j].id === lockId) {
                return String(Qt.resolvedUrl("../components/LockScreen/" + _builtinLockStyles[j].file));
            }
        }
        return String(Qt.resolvedUrl("../components/LockScreen/LockPhonkTunnel_UI.qml"));
    }

    function reloadStylePacks(): void {
        if (root.styleScanProc.running) return;
        root.styleScanProc.command = [root.settingsHelperPath, "--scan-styles"];
        root.styleScanProc.running = true;
    }

    property Process styleScanProc: Process {
        stdout: StdioCollector {
            onStreamFinished: {
                const raw = (text || "").trim();
                try {
                    const parsed = raw !== "" ? JSON.parse(raw) : [];
                    root._rawStylePacks = Array.isArray(parsed) ? parsed : [];
                } catch (e) {
                    console.warn("[Theme] Failed to parse --scan-styles JSON:", e);
                    root._rawStylePacks = [];
                }
                root._stylePacksLoaded = true;
                root.stylePacksRev = root.stylePacksRev + 1;
                root.clearAllStyleErrors();
                root._invalidateAllStyles();
                root.stylePacksUpdated();
                root.stylePackChanged();
            }
        }
    }

    Component.onCompleted: root.reloadStylePacks()

    readonly property var _animProfiles: [
        { id: "manga",   name: "Soft Velocity", sub: "Airy editorial snap",  mul: 0.95, std: Easing.OutCubic, emph: Easing.OutBack,  ov: 1.08, tab: "slideX",  openScale: 0.96, openY: 0 },
        { id: "oneui",   name: "One UI",        sub: "Smooth, soft bounce",  mul: 1.0,  std: Easing.OutCubic, emph: Easing.OutBack,  ov: 1.15, tab: "slideUp", openScale: 0.92, openY: 0 },
        { id: "m3",      name: "M3 Expressive", sub: "Spring physics",       mul: 1.15, std: Easing.OutExpo,  emph: Easing.OutBack,  ov: 1.70, tab: "slideX",  openScale: 0.86, openY: 0 },
        { id: "coloros", name: "ColorOS Fluid", sub: "Soft zoom & inertia",  mul: 1.20, std: Easing.OutQuint, emph: Easing.OutBack,  ov: 0.90, tab: "zoom",    openScale: 0.88, openY: 0 },
        { id: "hyperos", name: "HyperOS",       sub: "Fast start, long tail", mul: 0.95, std: Easing.OutExpo,  emph: Easing.OutBack,  ov: 1.00, tab: "slideUp", openScale: 0.90, openY: 0 },
        { id: "ios",     name: "iOS Spring",    sub: "Fluid like iPhone",    mul: 1.10, std: Easing.OutQuart, emph: Easing.OutBack,  ov: 1.30, tab: "slideX",  openScale: 0.96, openY: 40 },
        { id: "fluent",  name: "Fluent",        sub: "Crisp & responsive",   mul: 0.80, std: Easing.OutQuart, emph: Easing.OutCubic, ov: 0.00, tab: "slideUp", openScale: 0.98, openY: 24 },
        { id: "macos",   name: "macOS",         sub: "Calm fades",           mul: 1.0,  std: Easing.OutCubic, emph: Easing.OutBack,  ov: 0.60, tab: "fade",    openScale: 0.97, openY: 0 },
        { id: "gnome",   name: "GNOME",         sub: "Ease-out cubic",       mul: 0.90, std: Easing.OutCubic, emph: Easing.OutCubic, ov: 0.00, tab: "slideX",  openScale: 0.95, openY: 0 },
        { id: "kde",     name: "KDE",           sub: "Quick & simple",       mul: 0.85, std: Easing.OutQuad,  emph: Easing.OutQuad,  ov: 0.00, tab: "fade",    openScale: 0.96, openY: 0 },
        { id: "playful", name: "Playful",       sub: "Big jelly bounce",     mul: 1.30, std: Easing.OutBack,  emph: Easing.OutBack,  ov: 2.40, tab: "zoom",    openScale: 0.70, openY: 0 },
        { id: "minimal", name: "Minimal",       sub: "Short fades only",     mul: 0.60, std: Easing.OutQuad,  emph: Easing.OutQuad,  ov: 0.00, tab: "fade",    openScale: 1.00, openY: 0 },
        { id: "off",     name: "Off",           sub: "Instant, zero cost",   mul: 0.0,  std: Easing.Linear,   emph: Easing.Linear,   ov: 0.00, tab: "none",    openScale: 1.00, openY: 0 }
    ]

    readonly property var uiAccentSwatches: [
        "#3e91ff", "#0a84ff", "#6750a4", "#8b5cf6", "#ec4899", "#ef4444", "#f97316",
        "#f59e0b", "#eab308", "#84cc16", "#1cb36b", "#14b8a6", "#06b6d4", "#64748b"
    ]

    // Plain JS objects ({}) instead of Object.create(null) so Qt 6 QVariant marshals them cleanly across QML boundaries
    readonly property var _presetMap: {
        const _r = root.stylePacksRev;
        const m = {};
        const list = root.allStylePresets;
        for (let i = 0; i < list.length; i++) m[list[i].id] = list[i];
        return m;
    }

    readonly property var _animMap: {
        const m = {};
        for (let i = 0; i < _animProfiles.length; i++) m[_animProfiles[i].id] = _animProfiles[i];
        return m;
    }

    function _findById(list, id, fallbackIdx) {
        if (list === _stylePresets || list === allStylePresets) return _presetMap[id] || allStylePresets[fallbackIdx];
        if (list === _animProfiles) return _animMap[id] || _animProfiles[fallbackIdx];
        for (let i = 0; i < list.length; i++) if (list[i].id === id) return list[i];
        return list[fallbackIdx];
    }

    function _inRange(h, from, to) {
        if (from === to) return false;
        return from < to ? (h >= from && h < to) : (h >= from || h < to);
    }

    function _onColor(c) {
        const col = (typeof c === "string") ? Qt.color(c) : c;
        return (0.299 * col.r + 0.587 * col.g + 0.114 * col.b) > 0.56 ? "#111216" : "#FAFAFC";
    }

    readonly property var _uiSty: _presetMap[uiStylePreset] || allStylePresets[0]
    readonly property var _uiMot: _findById(_animProfiles, uiReduceMotion ? "minimal" : (uiAnimProfile === "auto" ? _uiSty.anim : uiAnimProfile), 0)

    readonly property string uiStyleId: _uiSty.id
    readonly property bool uiIsDark: uiColorMode === "dark" || (uiColorMode === "auto" && _inRange(_nowHour, uiAutoDarkFrom, uiAutoDarkTo))
    readonly property bool uiIsManga: uiStyleId === "system" || uiIconStyleCfg === "manga" || uiSelStyleCfg === "manga"
    readonly property bool uiIsGlass: uiStyleId === "ios" || uiStyleId === "macos" || uiStyleId === "fluent"
    readonly property bool uiIsNothing: uiStyleId === "nothing"
    readonly property bool uiIsLite: uiStyleId === "lite"
    readonly property bool _uiUseMatugenDark: uiStyleId === "system" && uiIsDark && !uiDynamicColor

    readonly property string uiIconStyle: uiIconStyleCfg === "preset" ? _uiSty.icon : uiIconStyleCfg
    readonly property string uiSelStyle: uiSelStyleCfg === "preset" ? _uiSty.sel : uiSelStyleCfg
    readonly property string uiSwitchStyle: uiSwitchStyleCfg === "preset" ? _uiSty.sw : uiSwitchStyleCfg

    readonly property color _uiBaseAccent: (uiAccentMode === "system" || (uiAccentMode === "preset" && _uiSty.id === "system"))
                                           ? root.accentPrimary
                                           : (uiAccentMode === "custom" ? uiCustomAccent : _uiSty.accent)

    readonly property color uiAccent: {
        const c = _uiBaseAccent;
        const h = Math.max(0, c.hslHue), s = c.hslSaturation, l = c.hslLightness;
        if (uiDynamicColor) return Qt.hsla(h, Math.min(s, 0.72), uiIsDark ? 0.76 : 0.42, 1);
        if (!uiIsDark && l > 0.48) return Qt.hsla(h, Math.min(0.85, Math.max(s, 0.50)), 0.40, 1.0);
        if (_uiSty.id === "system" && uiAccentMode !== "custom") return c;
        if (uiIsDark && l < 0.35) return Qt.hsla(h, s, 0.58, 1);
        return c;
    }

    readonly property var _uiPal: {
        if (uiDynamicColor) {
            const h = Math.max(0, _uiBaseAccent.hslHue);
            return uiIsDark
                ? { bg: Qt.hsla(h, 0.20, 0.075, 1), surface: Qt.hsla(h, 0.22, 0.145, 1), text: Qt.hsla(h, 0.22, 0.93, 1), dim: Qt.hsla(h, 0.12, 0.70, 1) }
                : { bg: Qt.hsla(h, 0.38, 0.965, 1), surface: Qt.hsla(h, 0.34, 0.915, 1), text: Qt.hsla(h, 0.28, 0.12, 1), dim: Qt.hsla(h, 0.14, 0.40, 1) };
        }
        return uiIsDark ? _uiSty.dark : _uiSty.light;
    }

    // --- Вычисляемые поверхности (плавная смена при переключении стиля в Settings) ---
    readonly property color uiBg: _uiUseMatugenDark ? root.bgBase : _uiPal.bg
    readonly property color uiCard: _uiUseMatugenDark ? root.bgCard : _uiPal.surface
    readonly property color uiElevated: _uiUseMatugenDark
                                        ? root.bgElevated
                                        : (uiIsDark ? Qt.lighter(_uiPal.surface, 1.16) : Qt.darker(_uiPal.surface, 1.045))
    readonly property color uiTrackBg: uiIsDark
                                       ? Qt.rgba(1, 1, 1, 0.055)
                                       : Qt.rgba(0, 0, 0, 0.052)
    readonly property color uiText: _uiUseMatugenDark ? root.textPrimary : _uiPal.text
    readonly property color uiTextDim: _uiUseMatugenDark ? root.textSecondary : _uiPal.dim
    readonly property color uiOnAccent: _onColor(uiAccent)
    readonly property color uiMatrixOff: _uiUseMatugenDark
                                         ? root.matrixOff
                                         : Qt.alpha(uiText, uiIsDark ? 0.15 : 0.12)

    readonly property color uiBorder: _uiUseMatugenDark
                                      ? root.borderDefault
                                      : Qt.alpha(uiText, uiIsDark ? 0.13 : 0.11)
    readonly property color uiBorderSubtle: Qt.alpha(uiText, uiIsDark ? 0.07 : 0.07)
    readonly property color uiBorderActive: Qt.alpha(uiAccent, uiIsDark ? 0.62 : 0.68)
    readonly property color uiSpecTop: uiIsDark
                                       ? Qt.rgba(1, 1, 1, uiIsGlass ? 0.16 : 0.09)
                                       : Qt.rgba(1, 1, 1, 0.88)
    readonly property color uiSpecBottom: uiIsDark
                                          ? Qt.rgba(0, 0, 0, 0.42)
                                          : Qt.rgba(0, 0, 0, 0.07)

    // --- Семантические цвета с идеальным контрастом в Light и Dark ---
    readonly property color uiDanger: uiIsDark ? "#FB7185" : "#DC2626"
    readonly property color uiDangerSolid: uiIsDark ? "#F43F5E" : "#E11D48"
    readonly property color uiSuccess: uiIsDark ? "#34D399" : "#15803D"
    readonly property color uiSuccessSolid: uiIsDark ? "#22C55E" : "#16A34A"
    readonly property color uiWarning: uiIsDark ? "#FBBF24" : "#B45309"
    readonly property color uiWarningSolid: uiIsDark ? "#F59E0B" : "#D97706"
    readonly property color uiInfo: uiIsDark ? "#38BDF8" : "#0284C7"

    // --- Стили LockScreen (синхронизируется с Settings devx-ui.json) ---
    property string uiLockStyle: "editorial"

    // --- Список классов окон, где скрываются 3 кнопки управления окном слева ---
    property var uiHiddenWindowControlsClasses: ["TARGET_WINDOW_CLASS"]

    function isWindowControlsHidden(winClass, winTitle) {
        let list = root.uiHiddenWindowControlsClasses;
        if (!Array.isArray(list) || list.length === 0) return false;
        let cls = String(winClass || "").toLowerCase().trim();
        let ttl = String(winTitle || "").toLowerCase().trim();
        for (let i = 0; i < list.length; i++) {
            let entry = String(list[i] || "").toLowerCase().trim();
            if (!entry || entry === "target_window_class") continue;
            if (entry.startsWith("title:")) {
                let pat = entry.slice(6).trim();
                if (pat !== "" && ttl.indexOf(pat) !== -1) return true;
            } else if (cls !== "" && (cls === entry || cls.indexOf(entry) !== -1)) {
                return true;
            }
        }
        return false;
    }

    // --- Геометрия, шрифты, анимации и производительность ---
    readonly property real uiRMul: uiRadiusOverride >= 0 ? uiRadiusOverride : _uiSty.r
    readonly property bool uiSolid: uiSolidSurfaces || uiPerfMode
    readonly property real uiAlpha: uiSolid ? 1.0 : Math.max(0.12, Math.min(1.0, uiOpacityOverride >= 0 ? uiOpacityOverride : _uiSty.op))
    readonly property string uiFontDisplay: uiFontOverride !== "" ? uiFontOverride : (uiStyleId === "system" ? root.fontDisplay : _uiSty.font)
    readonly property string uiFontMono: root.fontMono

    readonly property real uiDurMul: _uiMot.mul * uiAnimSpeed * (uiPerfMode ? 0.55 : 1.0)
    readonly property int uiEaseStd: _uiMot.std
    readonly property int uiEaseEmph: uiPerfMode ? _uiMot.std : _uiMot.emph
    readonly property real uiOvershoot: Math.max(0.0, _uiMot.ov * uiOvershootMul)
    readonly property string uiTabAnim: (!uiAnimTabs || uiPerfMode || uiDurMul <= 0.01) ? "none" : (uiTabAnimOverride !== "auto" ? uiTabAnimOverride : _uiMot.tab)
    readonly property real uiOpenScale: _uiMot.openScale
    readonly property real uiOpenY: _uiMot.openY
    readonly property bool uiFxEnabled: !uiPerfMode && !uiReduceMotion && uiDurMul > 0.01
    readonly property bool uiAllowAnims: !uiPerfMode && !uiReduceMotion && uiDurMul > 0.01

    readonly property int uiRadOuter: Math.max(10, Math.min(24, Math.round(20 * Math.max(0.45, Math.min(1.22, uiRMul)))))
    readonly property int uiRadInner: uiRad(8)

    function uiRad(base) {
        let factor = Math.max(0.38, Math.min(1.25, uiRMul * 1.15));
        return Math.max(2, Math.round(base * factor));
    }

    function uiDur(ms) {
        if (uiReduceMotion || uiDurMul <= 0.01) return 0;
        return Math.max(16, Math.round(ms * uiDurMul));
    }

    // =========================================================================
    // 2.5. PER-COMPONENT VISUAL STYLE OVERRIDES (O(1) CACHE + TARGETED SIGNAL)
    // =========================================================================
    signal componentOverrideChanged(string moduleId)

    property var componentOverrides: ({})
    property var _rawUiCfg: ({})
    property int overridesRev: 0
    property int _globalStyleRev: 0
    readonly property var _resolvedStyleCache: Object.create(null)
    property bool _hasPendingOverrideSave: false
    property bool _uiCfgLoaded: false
    property string _pendingOverridePayload: ""
    property string _lastWrittenUiJson: ""
    property string _lastLoadedUiJson: ""
    property string _lastLoadedColorsJson: ""
    property double _selfWriteUntilMs: 0

    property string styleEditorModuleId: ""
    property string styleEditorTitle: ""
    property bool styleEditorOpen: false

    readonly property string settingsHelperPath: Quickshell.env("HOME") + "/.config/quickshell/scripts/settings_helper"

    function _clearStyleCache(moduleId) {
        if (!moduleId || moduleId === "") {
            const ks = Object.keys(root._resolvedStyleCache);
            for (let i = 0; i < ks.length; i++) delete root._resolvedStyleCache[ks[i]];
        } else {
            delete root._resolvedStyleCache[moduleId];
        }
    }

    function _invalidateAllStyles() {
        root._clearStyleCache("");
        root._globalStyleRev = root._globalStyleRev + 1;
        root.componentOverrideChanged("");
    }

    function overrideFor(moduleId: string): var {
        if (!moduleId || !root.componentOverrides || typeof root.componentOverrides !== "object") return null;
        const ov = root.componentOverrides[moduleId];
        return (ov && typeof ov === "object" && ov.enabled === true) ? ov : null;
    }

    function rawOverrideFor(moduleId: string): var {
        if (!moduleId || !root.componentOverrides || typeof root.componentOverrides !== "object") return null;
        const ov = root.componentOverrides[moduleId];
        return (ov && typeof ov === "object") ? ov : null;
    }

    function resolveStyle(moduleId: string): var {
        // Reactive dependency ONLY on global theme changes (NOT single-module edits)
        const _g = root._globalStyleRev;
        const key = moduleId || "";
        const cached = root._resolvedStyleCache[key];
        if (cached !== undefined) return cached;

        const ov = root.overrideFor(key);

        const sPreset = (ov && typeof ov.stylePreset === "string") ? ov.stylePreset : root.uiStylePreset;
        const cMode = (ov && typeof ov.colorMode === "string") ? ov.colorMode : root.uiColorMode;
        const aFrom = (ov && typeof ov.autoDarkFrom === "number") ? ov.autoDarkFrom : root.uiAutoDarkFrom;
        const aTo = (ov && typeof ov.autoDarkTo === "number") ? ov.autoDarkTo : root.uiAutoDarkTo;
        const accMode = (ov && typeof ov.accentMode === "string") ? ov.accentMode : root.uiAccentMode;
        const custAcc = (ov && typeof ov.customAccent === "string" && ov.customAccent.length > 0) ? Qt.color(ov.customAccent) : root.uiCustomAccent;
        const dynCol = (ov && typeof ov.dynamicColor === "boolean") ? ov.dynamicColor : root.uiDynamicColor;
        const radOvr = (ov && typeof ov.radiusOverride === "number") ? ov.radiusOverride : root.uiRadiusOverride;
        const opOvr = (ov && typeof ov.opacityOverride === "number") ? ov.opacityOverride : root.uiOpacityOverride;
        const fScale = (ov && typeof ov.fontScale === "number") ? ov.fontScale : root.uiFontScale;
        const aProf = (ov && typeof ov.animProfile === "string") ? ov.animProfile : root.uiAnimProfile;
        const aSpd = (ov && typeof ov.animSpeed === "number") ? ov.animSpeed : root.uiAnimSpeed;
        const ovMul = (ov && typeof ov.overshootMul === "number") ? ov.overshootMul : root.uiOvershootMul;

        const sty = root._presetMap[sPreset] || root._stylePresets[0];
        const motId = root.uiReduceMotion ? "minimal" : (aProf === "auto" ? sty.anim : aProf);
        const mot = root._animMap[motId] || root._animProfiles[0];
        const isDark = cMode === "dark" || (cMode === "auto" && root._inRange(root._nowHour, aFrom, aTo));
        const isManga = sty.id === "system" || (!ov && root.uiIsManga);
        const isGlass = sty.id === "ios" || sty.id === "macos" || sty.id === "fluent";
        const useMatugenDark = sty.id === "system" && isDark && !dynCol;

        const baseAcc = (accMode === "system" || (accMode === "preset" && sty.id === "system"))
            ? root._rawAccentPrimary
            : (accMode === "custom" ? custAcc : Qt.color(sty.accent));

        let acc = baseAcc;
        const h = Math.max(0, baseAcc.hslHue);
        const s = baseAcc.hslSaturation;
        const l = baseAcc.hslLightness;
        if (dynCol) acc = Qt.hsla(h, Math.min(s, 0.72), isDark ? 0.76 : 0.42, 1.0);
        else if (!isDark && l > 0.48) acc = Qt.hsla(h, Math.min(0.85, Math.max(s, 0.50)), 0.40, 1.0);
        else if (sty.id === "system" && accMode !== "custom") acc = baseAcc;
        else if (isDark && l < 0.35) acc = Qt.hsla(h, s, 0.58, 1.0);

        let bg, card, text, textDim;
        if (useMatugenDark) {
            bg = root._rawBgBase;
            card = root._rawBgCard;
            text = root._rawTextPrimary;
            textDim = root._rawTextSecondary;
        } else if (dynCol) {
            bg = isDark ? Qt.hsla(h, 0.20, 0.075, 1) : Qt.hsla(h, 0.38, 0.965, 1);
            card = isDark ? Qt.hsla(h, 0.22, 0.145, 1) : Qt.hsla(h, 0.34, 0.915, 1);
            text = isDark ? Qt.hsla(h, 0.22, 0.93, 1) : Qt.hsla(h, 0.28, 0.12, 1);
            textDim = isDark ? Qt.hsla(h, 0.12, 0.70, 1) : Qt.hsla(h, 0.14, 0.40, 1);
        } else {
            const pal = isDark ? sty.dark : sty.light;
            bg = Qt.color(pal.bg);
            card = Qt.color(pal.surface);
            text = Qt.color(pal.text);
            textDim = Qt.color(pal.dim);
        }

        const elevated = useMatugenDark
            ? root._rawBgElevated
            : (isDark ? Qt.lighter(card, 1.16) : Qt.darker(card, 1.045));
        const onAccent = root._onColor(acc);
        const trackBg = isDark ? Qt.rgba(1, 1, 1, 0.055) : Qt.rgba(0, 0, 0, 0.052);
        const matrixOff = useMatugenDark ? root._rawMatrixOff : Qt.alpha(text, isDark ? 0.15 : 0.12);
        const border = useMatugenDark ? root._rawBorderDefault : Qt.alpha(text, isDark ? 0.13 : 0.11);
        const borderSubtle = Qt.alpha(text, 0.07);
        const borderActive = Qt.alpha(acc, isDark ? 0.62 : 0.68);
        const specTop = isDark ? Qt.rgba(1, 1, 1, isGlass ? 0.16 : 0.09) : Qt.rgba(1, 1, 1, 0.88);
        const specBottom = isDark ? Qt.rgba(0, 0, 0, 0.42) : Qt.rgba(0, 0, 0, 0.07);

        const rMul = radOvr >= 0 ? radOvr : sty.r;
        const solid = root.uiSolidSurfaces || root.uiPerfMode;
        const alpha = solid ? 1.0 : Math.max(0.12, Math.min(1.0, opOvr >= 0 ? opOvr : sty.op));
        const fontDisplay = root.uiFontOverride !== "" ? root.uiFontOverride : (sty.id === "system" ? root.fontDisplay : sty.font);
        const durMul = mot.mul * aSpd * (root.uiPerfMode ? 0.55 : 1.0);
        const allowAnims = !root.uiPerfMode && !root.uiReduceMotion && durMul > 0.01;
        const radFactor = Math.max(0.38, Math.min(1.25, rMul * 1.15));

        const resolved = {
            hasOverride: ov !== null,
            styleId: sty.id,
            isPack: Boolean(sty.isPack),
            layout: sty.layout || ({}),
            isDark: isDark,
            isManga: isManga,
            isGlass: isGlass,
            selStyle: (!ov && root.uiSelStyle !== "preset") ? root.uiSelStyle : sty.sel,
            iconStyle: (!ov && root.uiIconStyle !== "preset") ? root.uiIconStyle : sty.icon,
            switchStyle: (!ov && root.uiSwitchStyle !== "preset") ? root.uiSwitchStyle : sty.sw,
            bg: bg,
            card: card,
            elevated: elevated,
            trackBg: trackBg,
            text: text,
            textDim: textDim,
            accent: acc,
            onAccent: onAccent,
            matrixOff: matrixOff,
            border: border,
            borderSubtle: borderSubtle,
            borderActive: borderActive,
            specTop: specTop,
            specBottom: specBottom,
            danger: isDark ? "#FB7185" : "#DC2626",
            dangerSolid: isDark ? "#F43F5E" : "#E11D48",
            success: isDark ? "#34D399" : "#15803D",
            successSolid: isDark ? "#22C55E" : "#16A34A",
            warning: isDark ? "#FBBF24" : "#B45309",
            warningSolid: isDark ? "#F59E0B" : "#D97706",
            info: isDark ? "#38BDF8" : "#0284C7",
            rMul: rMul,
            solid: solid,
            alpha: alpha,
            panelAlpha: alpha,
            fontScale: fScale,
            fontDisplay: fontDisplay,
            fontMono: root.fontMono,
            durMul: durMul,
            easeStd: mot.std,
            easeEmph: root.uiPerfMode ? mot.std : mot.emph,
            overshoot: Math.max(0.0, mot.ov * ovMul),
            openScale: mot.openScale,
            openY: mot.openY,
            allowAnims: allowAnims,
            fxEnabled: allowAnims,
            radOuter: Math.max(10, Math.min(24, Math.round(20 * Math.max(0.45, Math.min(1.22, rMul))))),
            radInner: Math.max(2, Math.round(8 * radFactor)),
            rad: function(base) { return Math.max(2, Math.round(base * radFactor)); },
            dur: function(ms) { return (root.uiReduceMotion || durMul <= 0.01) ? 0 : Math.max(16, Math.round(ms * durMul)); },
            fs: function(px) { return Math.max(8, Math.round(px * fScale)); },
            styleProp: function(path, fb) { return root._getNestedProp(sty.layout, path, fb); }
        };
        root._resolvedStyleCache[key] = resolved;
        return resolved;
    }

    function openComponentStyle(moduleId: string, title: string): void {
        if (!moduleId || moduleId === "") return;
        root.styleEditorModuleId = moduleId;
        root.styleEditorTitle = (title && title !== "") ? title : moduleId;
        root.styleEditorOpen = true;
    }

    function closeComponentStyle(): void {
        root.flushComponentOverrideSave();
        root.styleEditorOpen = false;
    }

    function _cloneObj(src) {
        const out = {};
        if (src && typeof src === "object") {
            const ks = Object.keys(src);
            for (let i = 0; i < ks.length; i++) out[ks[i]] = src[ks[i]];
        }
        return out;
    }

    function _writeOverridesToDiskNow(): void {
        if (!root._uiCfgLoaded || root.overrideSaveProc.running) {
            root.overrideSaveTimer.restart();
            return;
        }
        if (!root._rawUiCfg || Object.keys(root._rawUiCfg).length === 0) {
            root.overrideSaveTimer.restart();
            return;
        }
        root._hasPendingOverrideSave = false;
        const payload = JSON.stringify(root._rawUiCfg);
        root._lastWrittenUiJson = payload;
        root._lastLoadedUiJson = payload;
        root._selfWriteUntilMs = Date.now() + 650;
        root._pendingOverridePayload = payload;
        root.overrideSaveProc.stdinEnabled = true;
        root.overrideSaveProc.command = [root.settingsHelperPath, "--save-file-stdin", root.uiCfgPath];
        root.overrideSaveProc.running = true;
    }

    function flushComponentOverrideSave(): void {
        if (root._hasPendingOverrideSave || root.overrideSaveTimer.running) {
            root.overrideSaveTimer.stop();
            root._writeOverridesToDiskNow();
        }
    }

    function saveComponentOverride(moduleId: string, patchObj: var): void {
        if (!moduleId || !patchObj || typeof patchObj !== "object") return;
        const nextMap = root._cloneObj(root.componentOverrides);
        const cur = root._cloneObj(nextMap[moduleId]);
        const ks = Object.keys(patchObj);
        for (let i = 0; i < ks.length; i++) {
            const k = ks[i];
            const v = patchObj[k];
            cur[k] = (k === "customAccent" && v !== undefined && v !== null) ? String(v) : v;
        }
        nextMap[moduleId] = cur;
        root.componentOverrides = nextMap;
        const merged = root._cloneObj(root._rawUiCfg);
        merged.componentOverrides = nextMap;
        root._rawUiCfg = merged;
        // Targeted invalidation: ONLY this moduleId recomputes (0 cascade across other modules)
        root._clearStyleCache(moduleId);
        root.componentOverrideChanged(moduleId);
        root._hasPendingOverrideSave = true;
        root.overrideSaveTimer.restart();
    }

    function resetComponentOverride(moduleId: string): void {
        if (!moduleId) return;
        const nextMap = root._cloneObj(root.componentOverrides);
        if (nextMap[moduleId] !== undefined) {
            delete nextMap[moduleId];
            root.componentOverrides = nextMap;
            const merged = root._cloneObj(root._rawUiCfg);
            merged.componentOverrides = nextMap;
            root._rawUiCfg = merged;
            root._clearStyleCache(moduleId);
            root.componentOverrideChanged(moduleId);
            root._hasPendingOverrideSave = true;
            root.overrideSaveTimer.restart();
        }
    }

    property Process overrideSaveProc: Process {
        onStarted: {
            if (root._pendingOverridePayload !== "") {
                write(root._pendingOverridePayload);
                root._pendingOverridePayload = "";
            }
            stdinEnabled = false;
        }
        onExited: {
            root._pendingOverridePayload = "";
            if (root._hasPendingOverrideSave) root.overrideSaveTimer.restart();
        }
    }

    property Timer overrideSaveTimer: Timer {
        interval: 200
        onTriggered: root._writeOverridesToDiskNow()
    }

    // =========================================================================
    // 3. ЧТЕНИЕ ФАЙЛОВ КОНФИГУРАЦИИ (FileView с watchChanges + self-write guard)
    // =========================================================================
    readonly property string colorsPath: Quickshell.env("HOME") + "/.config/quickshell/config/colors.json"
    readonly property string uiCfgPath: Quickshell.env("HOME") + "/.config/quickshell/devx-ui.json"

    property Timer reloadDebounce: Timer {
        interval: 60
        onTriggered: root.colorsFile.reload()
    }

    property Timer uiCfgDebounce: Timer {
        interval: 45
        onTriggered: root.uiCfgFile.reload()
    }

    property Timer hourSyncTimer: Timer {
        interval: 60000
        repeat: true
        running: {
            const _g = root._globalStyleRev;
            if (root.uiColorMode === "auto") return true;
            const ovs = root.componentOverrides;
            if (ovs && typeof ovs === "object") {
                const ks = Object.keys(ovs);
                for (let i = 0; i < ks.length; i++) {
                    const o = ovs[ks[i]];
                    if (o && o.enabled === true && o.colorMode === "auto") return true;
                }
            }
            return false;
        }
        onTriggered: {
            const h = new Date().getHours();
            if (root._nowHour !== h) {
                root._nowHour = h;
                root._invalidateAllStyles();
            }
        }
    }

    property FileView colorsFile: FileView {
        path: root.colorsPath
        blockLoading: false
        watchChanges: true
        onFileChanged: root.reloadDebounce.restart()
        onLoadFailed: {
            root._colorsLoaded = true;
        }
        onLoaded: {
            let raw = (text() || "").trim();
            if (!raw || raw === root._lastLoadedColorsJson) return;
            root._lastLoadedColorsJson = raw;
            try {
                let c = JSON.parse(raw);
                let changed = false;
                if (c.bgBase && !Qt.colorEqual(root._rawBgBase, c.bgBase)) { root._rawBgBase = c.bgBase; root.bgBase = c.bgBase; changed = true; }
                if (c.bgCard && !Qt.colorEqual(root._rawBgCard, c.bgCard)) { root._rawBgCard = c.bgCard; root.bgCard = c.bgCard; changed = true; }
                if (c.bgElevated && !Qt.colorEqual(root._rawBgElevated, c.bgElevated)) { root._rawBgElevated = c.bgElevated; root.bgElevated = c.bgElevated; changed = true; }
                if (c.borderDefault && !Qt.colorEqual(root._rawBorderDefault, c.borderDefault)) { root._rawBorderDefault = c.borderDefault; root.borderDefault = c.borderDefault; changed = true; }
                if (c.borderActive && !Qt.colorEqual(root.borderActive, c.borderActive)) { root.borderActive = c.borderActive; changed = true; }
                if (c.textPrimary && !Qt.colorEqual(root._rawTextPrimary, c.textPrimary)) { root._rawTextPrimary = c.textPrimary; root.textPrimary = c.textPrimary; changed = true; }
                if (c.textSecondary && !Qt.colorEqual(root._rawTextSecondary, c.textSecondary)) { root._rawTextSecondary = c.textSecondary; root.textSecondary = c.textSecondary; changed = true; }
                if (c.accentPrimary && !Qt.colorEqual(root._rawAccentPrimary, c.accentPrimary)) { root._rawAccentPrimary = c.accentPrimary; root.accentPrimary = c.accentPrimary; changed = true; }
                if (c.matrixOff && !Qt.colorEqual(root._rawMatrixOff, c.matrixOff)) { root._rawMatrixOff = c.matrixOff; root.matrixOff = c.matrixOff; changed = true; }
                root._colorsLoaded = true;
                if (changed) root._invalidateAllStyles();
            } catch (e) {
                console.error("[Theme] Failed to read colors.json:", e);
            }
        }
    }

    property FileView uiCfgFile: FileView {
        path: root.uiCfgPath
        blockLoading: false
        watchChanges: true
        onFileChanged: {
            if (Date.now() < root._selfWriteUntilMs) return;
            root.uiCfgDebounce.restart();
        }
        onLoadFailed: {
            root._uiCfgLoaded = true;
        }
        onLoaded: {
            root._uiCfgLoaded = true;
            let raw = (text() || "").trim();
            if (!raw) return;
            if (raw === root._lastLoadedUiJson || raw === root._lastWrittenUiJson) {
                root._lastLoadedUiJson = raw;
                return;
            }
            root._lastLoadedUiJson = raw;
            try {
                let cfg = JSON.parse(raw);
                root._rawUiCfg = cfg;
                let globalChanged = false;
                function setStr(prop, val) { if (typeof val === "string" && root[prop] !== val) { root[prop] = val; globalChanged = true; } }
                function setNum(prop, val) { if (typeof val === "number" && root[prop] !== val) { root[prop] = val; globalChanged = true; } }
                function setBool(prop, val) { if (typeof val === "boolean" && root[prop] !== val) { root[prop] = val; globalChanged = true; } }

                setStr("uiStylePreset", cfg.stylePreset);
                setStr("uiColorMode", cfg.colorMode);
                setNum("uiAutoDarkFrom", cfg.autoDarkFrom);
                setNum("uiAutoDarkTo", cfg.autoDarkTo);
                setStr("uiAccentMode", cfg.accentMode);
                if (typeof cfg.customAccent === "string" && cfg.customAccent.length > 0 && !Qt.colorEqual(root.uiCustomAccent, cfg.customAccent)) {
                    root.uiCustomAccent = cfg.customAccent;
                    globalChanged = true;
                }
                setBool("uiDynamicColor", cfg.dynamicColor);
                setNum("uiRadiusOverride", cfg.radiusOverride);
                setNum("uiOpacityOverride", cfg.opacityOverride);
                setNum("uiFontScale", cfg.fontScale);
                setStr("uiIconStyleCfg", cfg.iconStyle);
                setStr("uiSelStyleCfg", cfg.selStyle);
                setStr("uiSwitchStyleCfg", cfg.switchStyle);
                setStr("uiFontOverride", cfg.fontOverride);
                setBool("uiSolidSurfaces", cfg.solidSurfaces);
                setStr("uiAnimProfile", cfg.animProfile);
                setNum("uiAnimSpeed", cfg.animSpeed);
                setNum("uiOvershootMul", cfg.overshootMul);
                setBool("uiReduceMotion", cfg.reduceMotion);
                setBool("uiAnimWindow", cfg.animWindow);
                setBool("uiAnimTabs", cfg.animTabs);
                setBool("uiAnimHover", cfg.animHover);
                setStr("uiTabAnimOverride", cfg.tabAnimOverride);
                setBool("uiPerfMode", cfg.perfMode);
                if (typeof cfg.lockStyle === "string" && cfg.lockStyle.length > 0 && root.uiLockStyle !== cfg.lockStyle) {
                    root.uiLockStyle = cfg.lockStyle;
                }
                if (Array.isArray(cfg.hiddenWindowControlsClasses)) root.uiHiddenWindowControlsClasses = cfg.hiddenWindowControlsClasses;

                const prevOvs = (root.componentOverrides && typeof root.componentOverrides === "object") ? root.componentOverrides : ({});
                const nextOvs = (cfg.componentOverrides && typeof cfg.componentOverrides === "object" && !Array.isArray(cfg.componentOverrides))
                    ? cfg.componentOverrides : ({});
                root.componentOverrides = nextOvs;

                if (globalChanged) {
                    root.overridesRev = root.overridesRev + 1;
                    root._invalidateAllStyles();
                } else {
                    const seen = Object.create(null);
                    const pk = Object.keys(prevOvs);
                    for (let i = 0; i < pk.length; i++) seen[pk[i]] = true;
                    const nk = Object.keys(nextOvs);
                    for (let i = 0; i < nk.length; i++) seen[nk[i]] = true;
                    const allIds = Object.keys(seen);
                    for (let i = 0; i < allIds.length; i++) {
                        const mid = allIds[i];
                        if (JSON.stringify(prevOvs[mid] || null) !== JSON.stringify(nextOvs[mid] || null)) {
                            root._clearStyleCache(mid);
                            root.componentOverrideChanged(mid);
                        }
                    }
                }
            } catch (e) {
                console.error("[Theme] Failed to read devx-ui.json:", e);
            }
        }
    }
}
