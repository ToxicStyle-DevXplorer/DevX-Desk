import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../../theme"
import "../../services"
import "../Widgets"
import "../Widgets/OneUI"
import "../Widgets/MaterialYou"

PanelWindow {
    id: root

    // IPC:  quickshell ipc call settings toggle
    //       quickshell ipc call settings power            -> открыть меню выключения
    //       quickshell ipc call settings powerAction lock -> lock | screenoff | suspend | hibernate | logout | reboot | poweroff | uefi
    //       quickshell ipc call settings setStyle oneui   -> system | oneui | material | coloros | hyperos | ios | nothing | fluent | macos | gnome | kde | lite
    //       quickshell ipc call settings tab power        -> display | cursor | keys | widgets | appearance | motion | power
    IpcHandler {
        target: "settings"
        function toggle(): void { root.toggle() }
        function power(): void { root.openPowerMenu() }
        function powerAction(action: string): void { root.requestPower(action) }
        function setStyle(id: string): void { root.applyPreset(id) }
        function tab(name: string): void { root.openTab(name) }
        function perf(on: bool): void { root.perfMode = on }
    }

    property bool open: false
    property bool animShown: false
    property int currentTab: 0
    property real tabReveal: 1.0
    property string statusMsg: ""

    // --- Экран ---
    property var monitors: []
    property int selectedMonitorIndex: 0
    readonly property var activeMonitor: (selectedMonitorIndex >= 0 && selectedMonitorIndex < monitors.length) ? monitors[selectedMonitorIndex] : null
    property string draftMode: ""
    property real draftScale: 1.0
    property string hzFilter: "ALL"

    // --- Курсор ---
    property var cursorThemes: []
    property string activeCursorTheme: ""
    property int activeCursorSize: 24
    property string draftCursorTheme: ""
    property int draftCursorSize: 24
    property string cursorSearch: ""

    // --- Хоткеи ---
    property string mainModName: "SUPER"
    property var keybinds: []
    property string bindSearch: ""
    property int editingBindLine: -1
    property string editingBindTitle: ""
    property bool capturingKeys: false
    property string capturedCombo: ""

    // --- Виджеты (Файловый менеджер паков: "" -> корень, "galaxy" -> Galaxy OneStyle) ---
    property string widgetFolder: ""
    property string ghUserInput: ""
    Process { id: ghSaveProc }
    property string widgetSubType: "battery"
    property string m3SubType: "all"
    property string wBgMode: "solid"
    property var activeWidgets: []
    property var widgetDevices: []
    property bool wEnabled: true
    property string wSize: "2x2"
    property bool wEditMode: false
    property string wStyle: "auto"
    property real wOpacity: 0.92
    property real wScale: 1.0
    property int wPosX: 48
    property int wPosY: 48

    // =====================================================================
    // ===  СТИЛЬ-ДВИЖОК: пресеты систем + микро-фильтр  ====================
    // =====================================================================
    // Все настройки внешнего вида / анимаций / питания сохраняются в JSON:
    readonly property string uiCfgPath: Quickshell.env("HOME") + "/.config/quickshell/devx-ui.json"
    property bool cfgLoaded: false

    property string stylePreset: "oneui"
    property string colorMode: "dark"          // dark | light | auto (по времени суток)
    property int autoDarkFrom: 19
    property int autoDarkTo: 7
    property string accentMode: "preset"       // preset | system | custom
    property color customAccent: "#3e91ff"
    property bool dynamicColor: false          // Material You: фон тонируется в цвет акцента
    property real radiusOverride: -1           // -1 = как в пресете
    property real opacityOverride: -1          // -1 = как в пресете
    property real fontScale: 1.0
    property string density: "normal"          // compact | normal | comfy
    property string iconStyle: "preset"        // preset | circle | squircle | square | plain
    property string selStyle: "preset"         // preset | tint | fill | indicator | outline
    property string switchStyle: "preset"      // preset | m3 | ios | oneui | fluent
    property string fontOverride: ""
    property real winScale: 1.0
    property bool solidSurfaces: false         // без прозрачности окна

    // --- Анимации ---
    property string animProfile: "auto"        // auto = как у выбранного стиля
    property real animSpeed: 1.0               // как "Animator duration scale" в Android
    property real overshootMul: 1.0
    property bool reduceMotion: false
    property bool animWindow: true
    property bool animTabs: true
    property bool animHover: true
    property string tabAnimOverride: "auto"    // auto | fade | slideUp | slideX | zoom | none
    property int tabDir: 1

    // --- Производительность ---
    property bool perfMode: false
    property bool lazyPages: true
    property bool showFps: false
    property int fps: 0
    property string hwInfo: ""
    property string hwTier: ""
    property bool widgetsVisited: false

    // --- Питание / экран ---
    property bool idleEnabled: true
    property int screenOffSec: 300
    property int lockSec: 600
    property int suspendSec: 0
    property bool respectInhibit: true
    property bool adaptiveIdle: false
    property int nightFrom: 22
    property int nightTo: 7
    property int nightScreenOffSec: 60
    property bool keepAwake: false
    property real keepAwakeUntil: 0
    property int confirmSec: 10
    property string schedAction: "poweroff"
    property string schedMode: "in"            // in | at
    property int schedMinutes: 30
    property int schedAtH: 23
    property int schedAtM: 0
    property real schedTarget: 0               // epoch ms, 0 = таймер выключен
    property real schedStart: 0
    property bool schedWarned: false
    property string cmdScreenOff: ""
    property string cmdScreenOn: ""
    property string cmdLock: ""
    property bool showAdvancedPower: false

    // --- runtime ---
    property real nowMs: Date.now()
    property bool screenIsOff: false
    property bool powerMenuOpen: false
    property string pendingAction: ""
    property int pendingLeft: 0
    property int pendingTotal: 0

    readonly property var cfgKeys: [
        "stylePreset", "colorMode", "autoDarkFrom", "autoDarkTo", "accentMode", "customAccent", "dynamicColor",
        "radiusOverride", "opacityOverride", "fontScale", "density", "iconStyle", "selStyle", "switchStyle",
        "fontOverride", "winScale", "solidSurfaces",
        "animProfile", "animSpeed", "overshootMul", "reduceMotion", "animWindow", "animTabs", "animHover", "tabAnimOverride",
        "perfMode", "lazyPages", "showFps",
        "idleEnabled", "screenOffSec", "lockSec", "suspendSec", "respectInhibit", "adaptiveIdle", "nightFrom", "nightTo",
        "nightScreenOffSec", "keepAwake", "keepAwakeUntil", "confirmSec", "schedAction", "schedMode", "schedMinutes",
        "schedAtH", "schedAtM", "schedTarget", "schedStart", "cmdScreenOff", "cmdScreenOn", "cmdLock"
    ]

    // ---------------------------------------------------------------------
    // Пресеты систем. r = множитель скругления, op = непрозрачность окна,
    // card = множитель плотности карточек, icon/sel/sw = форма иконок,
    // выделения и переключателей, anim = профиль анимаций по умолчанию.
    // ---------------------------------------------------------------------
    readonly property var stylePresets: [
        { id: "system",   name: "DevX System",     sub: "Colors from Theme",      accent: "",        r: 1.0,  op: 0.92, card: 1.0,  font: "sans-serif",
          icon: "circle",   sel: "tint",      sw: "m3",     anim: "oneui",   border: 1, title: 24, dyn: false, dark: null, light: null },
        { id: "oneui",    name: "One UI 8",        sub: "Samsung Galaxy",         accent: "#3e91ff", r: 1.0,  op: 0.96, card: 1.3,  font: "SamsungOne",
          icon: "circle",   sel: "tint",      sw: "oneui",  anim: "oneui",   border: 0, title: 26, dyn: false,
          dark:  { bg: "#0a0a0c", surface: "#1c1c1f", text: "#f5f5f7", dim: "#9b9ba1" },
          light: { bg: "#f2f2f4", surface: "#ffffff", text: "#111113", dim: "#6c6c72" } },
        { id: "material", name: "Material You",    sub: "Android 16 · M3 Expressive", accent: "#6750a4", r: 1.2, op: 0.97, card: 1.25, font: "Google Sans",
          icon: "plain",    sel: "fill",      sw: "m3",     anim: "m3",      border: 0, title: 26, dyn: true,
          dark:  { bg: "#141218", surface: "#211f26", text: "#e6e0e9", dim: "#cac4d0" },
          light: { bg: "#fef7ff", surface: "#f3edf7", text: "#1d1b20", dim: "#49454f" } },
        { id: "coloros",  name: "ColorOS 17",      sub: "OPPO · Aqua Dynamics",   accent: "#1cb36b", r: 1.1,  op: 0.95, card: 1.25, font: "OPPO Sans",
          icon: "squircle", sel: "tint",      sw: "oneui",  anim: "coloros", border: 0, title: 26, dyn: false,
          dark:  { bg: "#0d0f10", surface: "#1d2022", text: "#f2f4f5", dim: "#949a9e" },
          light: { bg: "#f3f5f6", surface: "#ffffff", text: "#121416", dim: "#6b7176" } },
        { id: "hyperos",  name: "HyperOS 3",       sub: "Xiaomi",                 accent: "#3482ff", r: 1.05, op: 0.95, card: 1.25, font: "MiSans",
          icon: "squircle", sel: "fill",      sw: "ios",    anim: "hyperos", border: 0, title: 26, dyn: false,
          dark:  { bg: "#000000", surface: "#1a1a1a", text: "#ffffff", dim: "#8c8c8c" },
          light: { bg: "#f7f7f7", surface: "#ffffff", text: "#000000", dim: "#7a7a7a" } },
        { id: "ios",      name: "iOS 26",          sub: "Liquid Glass",           accent: "#0a84ff", r: 1.1,  op: 0.78, card: 0.85, font: "SF Pro Display",
          icon: "squircle", sel: "fill",      sw: "ios",    anim: "ios",     border: 1, title: 28, dyn: false,
          dark:  { bg: "#0b0b0f", surface: "#2c2c2e", text: "#ffffff", dim: "#98989f" },
          light: { bg: "#f2f2f7", surface: "#ffffff", text: "#000000", dim: "#6e6e73" } },
        { id: "nothing",  name: "Nothing OS 3",    sub: "Monochrome · Dot",       accent: "#d71921", r: 0.7,  op: 1.0,  card: 1.4,  font: "Space Grotesk",
          icon: "plain",    sel: "outline",   sw: "m3",     anim: "minimal", border: 1, title: 26, dyn: false,
          dark:  { bg: "#000000", surface: "#141414", text: "#ffffff", dim: "#8a8a8a" },
          light: { bg: "#f4f4f4", surface: "#ffffff", text: "#000000", dim: "#666666" } },
        { id: "fluent",   name: "Windows 11",      sub: "Fluent · Mica",          accent: "#4cc2ff", r: 0.32, op: 0.93, card: 1.1,  font: "Segoe UI Variable Text",
          icon: "plain",    sel: "indicator", sw: "fluent", anim: "fluent",  border: 1, title: 22, dyn: false,
          dark:  { bg: "#202020", surface: "#2d2d2d", text: "#ffffff", dim: "#c5c5c5" },
          light: { bg: "#f3f3f3", surface: "#fbfbfb", text: "#1b1b1b", dim: "#5d5d5d" } },
        { id: "macos",    name: "macOS Tahoe",     sub: "Apple · Glass",          accent: "#0a84ff", r: 0.55, op: 0.85, card: 0.95, font: "SF Pro Text",
          icon: "squircle", sel: "fill",      sw: "ios",    anim: "macos",   border: 1, title: 22, dyn: false,
          dark:  { bg: "#1e1e20", surface: "#2c2c2f", text: "#f5f5f7", dim: "#a1a1a6" },
          light: { bg: "#ececee", surface: "#ffffff", text: "#1d1d1f", dim: "#6e6e73" } },
        { id: "gnome",    name: "GNOME 49",        sub: "libadwaita",             accent: "#3584e4", r: 0.55, op: 1.0,  card: 1.15, font: "Adwaita Sans",
          icon: "plain",    sel: "tint",      sw: "ios",    anim: "gnome",   border: 0, title: 22, dyn: false,
          dark:  { bg: "#222226", surface: "#2e2e32", text: "#ffffff", dim: "#b4b4b8" },
          light: { bg: "#fafafb", surface: "#ebebed", text: "#1e1e22", dim: "#5e5c64" } },
        { id: "kde",      name: "KDE Plasma 6",    sub: "Breeze",                 accent: "#3daee9", r: 0.25, op: 0.96, card: 1.1,  font: "Noto Sans",
          icon: "plain",    sel: "fill",      sw: "fluent", anim: "kde",     border: 1, title: 21, dyn: false,
          dark:  { bg: "#1b1e20", surface: "#292c30", text: "#fcfcfc", dim: "#a1a9b1" },
          light: { bg: "#eff0f1", surface: "#fcfcfc", text: "#232629", dim: "#707d8a" } },
        { id: "lite",     name: "Lite",            sub: "Max FPS · any PC",       accent: "#22c55e", r: 0.35, op: 1.0,  card: 1.2,  font: "sans-serif",
          icon: "square",   sel: "tint",      sw: "fluent", anim: "off",     border: 1, title: 22, dyn: false,
          dark:  { bg: "#121212", surface: "#1e1e1e", text: "#eeeeee", dim: "#9e9e9e" },
          light: { bg: "#f5f5f5", surface: "#ffffff", text: "#111111", dim: "#666666" } }
    ]

    // ---------------------------------------------------------------------
    // Профили анимаций. mul = множитель длительности, std/emph = кривые,
    // ov = сила отскока, tab = переход вкладок, openScale/openY = появление окна
    // ---------------------------------------------------------------------
    readonly property var animProfiles: [
        { id: "oneui",   name: "One UI",          sub: "Smooth, soft bounce",        mul: 1.0,  std: Easing.OutCubic, emph: Easing.OutBack,  ov: 1.15, tab: "slideUp", openScale: 0.92, openY: 0 },
        { id: "m3",      name: "M3 Expressive",   sub: "Spring physics",             mul: 1.15, std: Easing.OutExpo,  emph: Easing.OutBack,  ov: 1.7,  tab: "slideX",  openScale: 0.86, openY: 0 },
        { id: "coloros", name: "ColorOS Fluid",   sub: "Soft zoom & inertia",        mul: 1.2,  std: Easing.OutQuint, emph: Easing.OutBack,  ov: 0.9,  tab: "zoom",    openScale: 0.88, openY: 0 },
        { id: "hyperos", name: "HyperOS",         sub: "Fast start, long tail",      mul: 0.95, std: Easing.OutExpo,  emph: Easing.OutBack,  ov: 1.0,  tab: "slideUp", openScale: 0.9,  openY: 0 },
        { id: "ios",     name: "iOS Spring",      sub: "Fluid like iPhone",          mul: 1.1,  std: Easing.OutQuart, emph: Easing.OutBack,  ov: 1.3,  tab: "slideX",  openScale: 0.96, openY: 40 },
        { id: "fluent",  name: "Fluent",          sub: "Crisp & responsive",         mul: 0.8,  std: Easing.OutQuart, emph: Easing.OutCubic, ov: 0.0,  tab: "slideUp", openScale: 0.98, openY: 24 },
        { id: "macos",   name: "macOS",           sub: "Calm fades",                 mul: 1.0,  std: Easing.OutCubic, emph: Easing.OutBack,  ov: 0.6,  tab: "fade",    openScale: 0.97, openY: 0 },
        { id: "gnome",   name: "GNOME",           sub: "Ease-out cubic",             mul: 0.9,  std: Easing.OutCubic, emph: Easing.OutCubic, ov: 0.0,  tab: "slideX",  openScale: 0.95, openY: 0 },
        { id: "kde",     name: "KDE",             sub: "Quick & simple",             mul: 0.85, std: Easing.OutQuad,  emph: Easing.OutQuad,  ov: 0.0,  tab: "fade",    openScale: 0.96, openY: 0 },
        { id: "playful", name: "Playful",         sub: "Big jelly bounce",           mul: 1.3,  std: Easing.OutBack,  emph: Easing.OutBack,  ov: 2.4,  tab: "zoom",    openScale: 0.7,  openY: 0 },
        { id: "minimal", name: "Minimal",         sub: "Short fades only",           mul: 0.6,  std: Easing.OutQuad,  emph: Easing.OutQuad,  ov: 0.0,  tab: "fade",    openScale: 1.0,  openY: 0 },
        { id: "off",     name: "Off",             sub: "Instant, zero cost",         mul: 0.0,  std: Easing.Linear,   emph: Easing.Linear,   ov: 0.0,  tab: "none",    openScale: 1.0,  openY: 0 }
    ]

    readonly property var accentSwatches: ["#3e91ff", "#0a84ff", "#6750a4", "#8b5cf6", "#ec4899", "#ef4444", "#f97316",
                                           "#f59e0b", "#eab308", "#84cc16", "#1cb36b", "#14b8a6", "#06b6d4", "#64748b"]

    // --- Вычисляемое оформление ---
    readonly property var sty: findById(stylePresets, stylePreset, 1)
    readonly property var mot: findById(animProfiles, reduceMotion ? "minimal" : (animProfile === "auto" ? sty.anim : animProfile), 0)
    readonly property int nowHour: new Date(nowMs).getHours()
    readonly property bool isDark: colorMode === "dark" || (colorMode === "auto" && inRange(nowHour, autoDarkFrom, autoDarkTo))
    readonly property color baseAccent: (accentMode === "system" || (accentMode === "preset" && sty.id === "system")) ? Theme.accentPrimary
                                       : (accentMode === "custom" ? customAccent : sty.accent)
    readonly property color accent: {
        const c = baseAccent
        const h = Math.max(0, c.hslHue), s = c.hslSaturation, l = c.hslLightness
        if (dynamicColor) return Qt.hsla(h, Math.min(s, 0.75), isDark ? 0.78 : 0.40, 1)
        if (sty.id === "system" && accentMode !== "custom") return c
        if (!isDark && l > 0.62) return Qt.hsla(h, s, 0.46, 1)
        if (isDark && l < 0.35) return Qt.hsla(h, s, 0.58, 1)
        return c
    }
    readonly property var pal: {
        if (dynamicColor) {
            const h = Math.max(0, baseAccent.hslHue)
            return isDark
                ? { bg: Qt.hsla(h, 0.20, 0.075, 1), surface: Qt.hsla(h, 0.22, 0.15, 1), text: Qt.hsla(h, 0.25, 0.93, 1), dim: Qt.hsla(h, 0.12, 0.72, 1) }
                : { bg: Qt.hsla(h, 0.45, 0.965, 1), surface: Qt.hsla(h, 0.40, 0.905, 1), text: Qt.hsla(h, 0.30, 0.11, 1), dim: Qt.hsla(h, 0.12, 0.38, 1) }
        }
        if (sty.id === "system" || !sty.dark) return { bg: Theme.bgBase, surface: Theme.bgElevated, text: Theme.textPrimary, dim: Theme.textSecondary }
        return isDark ? sty.dark : sty.light
    }
    readonly property color cBg: pal.bg
    readonly property color cSurface: pal.surface
    readonly property color cText: pal.text
    readonly property color cTextDim: pal.dim
    readonly property color onAccent: onColor(accent)
    readonly property color cDanger: "#ef4444"

    readonly property real rMul: radiusOverride >= 0 ? radiusOverride : sty.r
    readonly property string fontUi: fontOverride !== "" ? fontOverride : sty.font
    readonly property bool solid: solidSurfaces || perfMode
    readonly property real panelAlpha: solid ? 1.0 : (opacityOverride >= 0 ? opacityOverride : sty.op)
    readonly property real densK: density === "compact" ? 0.86 : (density === "comfy" ? 1.14 : 1.0)
    readonly property string iconKind: iconStyle !== "preset" ? iconStyle : sty.icon
    readonly property string selKind: selStyle !== "preset" ? selStyle : sty.sel
    readonly property string switchKind: switchStyle !== "preset" ? switchStyle : sty.sw
    readonly property color cardColor: glass(cSurface, 0.55)
    readonly property int cardBorderW: sty.border

    readonly property real durMul: mot.mul * animSpeed * (perfMode ? 0.6 : 1.0)
    readonly property int easeStd: mot.std
    readonly property int easeEmph: perfMode ? mot.std : mot.emph
    readonly property real overshoot: mot.ov * overshootMul
    readonly property string tabAnim: (!animTabs || durMul === 0) ? "none" : (tabAnimOverride !== "auto" ? tabAnimOverride : mot.tab)
    readonly property bool hoverFx: animHover && !perfMode && durMul > 0

    // --- Питание: вычисляемое ---
    readonly property string compositor: Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") ? "hyprland"
                                       : (Quickshell.env("NIRI_SOCKET") ? "niri" : (Quickshell.env("SWAYSOCK") ? "sway" : "generic"))
    readonly property bool isNight: inRange(nowHour, nightFrom, nightTo)
    readonly property int effScreenOff: (adaptiveIdle && isNight) ? nightScreenOffSec : screenOffSec
    readonly property bool idleActive: idleEnabled && !keepAwake
    readonly property real schedLeftMs: schedTarget > 0 ? Math.max(0, schedTarget - nowMs) : 0
    readonly property real schedProgress: (schedTarget > 0 && schedTarget > schedStart) ? Math.min(1, Math.max(0, (nowMs - schedStart) / (schedTarget - schedStart))) : 0

    readonly property var screenPresets: [0, 30, 60, 120, 300, 600, 900, 1800, 3600]
    readonly property var lockPresets: [0, 60, 300, 600, 900, 1800, 3600]
    readonly property var sleepPresets: [0, 900, 1800, 3600, 7200, 10800]
    readonly property var schedPresets: [5, 15, 30, 45, 60, 90, 120, 180, 240]

    readonly property var powerActions: [
        { id: "lock",      name: "Lock",        icon: "", color: "#3b82f6", danger: false },
        { id: "screenoff", name: "Screen off",  icon: "", color: "#64748b", danger: false },
        { id: "suspend",   name: "Sleep",       icon: "", color: "#8b5cf6", danger: true },
        { id: "hibernate", name: "Hibernate",   icon: "", color: "#06b6d4", danger: true },
        { id: "logout",    name: "Log out",     icon: "", color: "#f59e0b", danger: true },
        { id: "reboot",    name: "Restart",     icon: "", color: "#10b981", danger: true },
        { id: "poweroff",  name: "Shut down",   icon: "", color: "#ef4444", danger: true },
        { id: "uefi",      name: "UEFI / BIOS", icon: "", color: "#475569", danger: true }
    ]

    // --- Хелперы стиля ---
    function findById(list, id, fallbackIdx) {
        for (let i = 0; i < list.length; i++) if (list[i].id === id) return list[i]
        return list[fallbackIdx]
    }
    function inRange(h, from, to) {
        if (from === to) return false
        return from < to ? (h >= from && h < to) : (h >= from || h < to)
    }
    function onColor(c) {
        const col = Qt.lighter(c, 1.0)
        return (0.299 * col.r + 0.587 * col.g + 0.114 * col.b) > 0.62 ? "#101114" : "#ffffff"
    }
    function r(n) { return Math.max(0, Math.round(n * rMul)) }
    function fs(n) { return Math.max(8, Math.round(n * fontScale)) }
    function dur(ms) { return Math.round(ms * durMul) }
    function pad2(n) { return (n < 10 ? "0" : "") + n }
    function fmtDur(sec) {
        if (sec <= 0) return "Never"
        if (sec < 60) return sec + " s"
        if (sec < 3600) return Math.round(sec / 60) + " min"
        const h = sec / 3600
        return (h % 1 === 0 ? h : h.toFixed(1)) + " h"
    }
    function fmtLeft(ms) {
        const s = Math.ceil(ms / 1000)
        const h = Math.floor(s / 3600), m = Math.floor((s % 3600) / 60), sec = s % 60
        return h > 0 ? (h + ":" + pad2(m) + ":" + pad2(sec)) : (m + ":" + pad2(sec))
    }
    function fmtClock(ms) { const d = new Date(ms); return pad2(d.getHours()) + ":" + pad2(d.getMinutes()) }

    function applyPreset(id) {
        const p = findById(stylePresets, id, -1)
        if (!p) return
        const wasLite = stylePreset === "lite"
        stylePreset = p.id
        radiusOverride = -1; opacityOverride = -1
        iconStyle = "preset"; selStyle = "preset"; switchStyle = "preset"; fontOverride = ""
        dynamicColor = !!p.dyn
        if (accentMode === "system" && p.id !== "system") accentMode = "preset"
        animProfile = "auto"; tabAnimOverride = "auto"
        if (p.id === "lite") { solidSurfaces = true; perfMode = true } else if (wasLite) { perfMode = false; solidSurfaces = false }
        notify(p.name + " applied")
    }
    function resetMicro() {
        radiusOverride = -1; opacityOverride = -1; fontScale = 1.0; density = "normal"; winScale = 1.0
        iconStyle = "preset"; selStyle = "preset"; switchStyle = "preset"; fontOverride = ""; solidSurfaces = false
        notify("Fine-tuning reset")
    }
    function resetMotion() {
        animProfile = "auto"; animSpeed = 1.0; overshootMul = 1.0; reduceMotion = false
        animWindow = true; animTabs = true; animHover = true; tabAnimOverride = "auto"
        notify("Motion reset")
    }
    function applyTier(tier) {
        if (tier === "lite") {
            perfMode = true; solidSurfaces = true; lazyPages = true; animProfile = "minimal"; animSpeed = 0.8; animHover = false
        } else if (tier === "balanced") {
            perfMode = false; solidSurfaces = false; lazyPages = true; animProfile = "auto"; animSpeed = 0.9; animHover = true
        } else {
            perfMode = false; solidSurfaces = false; lazyPages = false; animProfile = "auto"; animSpeed = 1.0; animHover = true
        }
        notify("Tuned: " + tier)
    }

    // --- Конфиг ---
    function serializeCfg() {
        const o = {}
        for (let i = 0; i < cfgKeys.length; i++) {
            const k = cfgKeys[i]
            o[k] = (k === "customAccent") ? customAccent.toString() : root[k]
        }
        return JSON.stringify(o)
    }
    function applyCfg(d) {
        if (!d) return
        for (let i = 0; i < cfgKeys.length; i++) {
            const k = cfgKeys[i]
            if (d[k] !== undefined && d[k] !== null) root[k] = d[k]
        }
        const t = Date.now()
        // Таймер, истёкший пока компьютер был выключен, НЕ выполняется после входа
        if (schedTarget > 0 && schedTarget <= t + 5000) { schedTarget = 0; schedStart = 0 }
        if (keepAwake && keepAwakeUntil > 0 && keepAwakeUntil <= t) { keepAwake = false; keepAwakeUntil = 0 }
    }
    readonly property string cfgSnapshot: serializeCfg()
    onCfgSnapshotChanged: if (cfgLoaded) cfgSaveTimer.restart()

    // --- Питание: команды (автоопределение Hyprland / niri / sway / любой wlroots) ---
    function powerCmd(id) {
        const c = compositor
        switch (id) {
        case "screenoff":
            if (cmdScreenOff !== "") return cmdScreenOff
            return ({ hyprland: "hyprctl dispatch dpms off", niri: "niri msg action power-off-monitors", sway: "swaymsg 'output * power off'" })[c] || "wlopm --off '*'"
        case "screenon":
            if (cmdScreenOn !== "") return cmdScreenOn
            return ({ hyprland: "hyprctl dispatch dpms on", niri: "niri msg action power-on-monitors || true", sway: "swaymsg 'output * power on'" })[c] || "wlopm --on '*'"
        case "lock":
            if (cmdLock !== "") return cmdLock
            return "if command -v hyprlock >/dev/null; then pidof hyprlock >/dev/null || hyprlock; "
                 + "elif command -v swaylock >/dev/null; then swaylock -f; "
                 + "elif command -v gtklock >/dev/null; then gtklock -d; else loginctl lock-session; fi"
        case "suspend":   return "systemctl suspend"
        case "hibernate": return "systemctl hibernate"
        case "reboot":    return "systemctl reboot"
        case "poweroff":  return "systemctl poweroff"
        case "uefi":      return "systemctl reboot --firmware-setup"
        case "logout":
            return ({ hyprland: "hyprctl dispatch exit", niri: "niri msg action quit --skip-confirmation", sway: "swaymsg exit" })[c]
                   || "loginctl terminate-session \"$XDG_SESSION_ID\""
        }
        return ""
    }
    function actionInfo(id) { return findById(powerActions, id, 0) }
    function runPower(id) {
        const cmd = powerCmd(id)
        if (!cmd) return
        pendingAction = ""; powerMenuOpen = false
        if (id === "screenoff") {
            root.open = false; screenIsOff = true
            Quickshell.execDetached(["sh", "-c", "sleep 0.6; " + cmd])
            return
        }
        if (id === "lock") { root.open = false; Quickshell.execDetached(["sh", "-c", cmd]); return }
        if (id === "suspend" && lockSec > 0) {
            Quickshell.execDetached(["sh", "-c", "(" + powerCmd("lock") + ") & sleep 0.8; " + cmd])
            root.open = false
            return
        }
        root.open = false
        Quickshell.execDetached(["sh", "-c", cmd])
    }
    function requestPower(id, forcedSec) {
        const a = findById(powerActions, id, -1)
        if (!a) return
        const sec = forcedSec !== undefined ? forcedSec : confirmSec
        if (!a.danger || sec <= 0) { runPower(id); return }
        pendingAction = id; pendingTotal = sec; pendingLeft = sec
        powerMenuOpen = false
        if (!root.open) root.toggle()
        pendingTimer.restart()
    }
    function cancelPending() { pendingAction = ""; pendingTimer.stop(); notify("Cancelled") }
    function openPowerMenu() {
        if (!root.open) root.toggle()
        powerMenuOpen = true
        keyScope.forceActiveFocus()
    }
    function screenOn() {
        if (!screenIsOff) return
        screenIsOff = false
        Quickshell.execDetached(["sh", "-c", powerCmd("screenon")])
    }
    function startSchedule() {
        let t
        if (schedMode === "in") t = Date.now() + schedMinutes * 60000
        else {
            const d = new Date(); d.setHours(schedAtH, schedAtM, 0, 0)
            if (d.getTime() <= Date.now()) d.setDate(d.getDate() + 1)
            t = d.getTime()
        }
        schedStart = Date.now(); schedTarget = t; schedWarned = false; nowMs = Date.now()
        notify(actionInfo(schedAction).name + " at " + fmtClock(t))
    }
    function extendSchedule(min) {
        if (schedTarget <= 0) return
        schedTarget += min * 60000; schedWarned = false
        notify("+" + min + " min")
    }
    function cancelSchedule() { schedTarget = 0; schedStart = 0; notify("Timer cancelled") }
    function setKeepAwake(minutes) {
        if (minutes < 0) { keepAwake = false; keepAwakeUntil = 0; return }
        keepAwake = true
        keepAwakeUntil = minutes > 0 ? Date.now() + minutes * 60000 : 0
        notify(minutes > 0 ? ("Awake for " + fmtDur(minutes * 60)) : "Awake until turned off")
    }

    // Повтор анимации окна (кнопка во вкладке Motion)
    property bool replayHide: false
    function replayWindowAnim() {
        replayHide = true
        replayTimer.interval = Math.max(140, dur(320))
        replayTimer.restart()
    }
    Timer { id: replayTimer; onTriggered: root.replayHide = false }

    Connections {
        target: SystemState
        function onSettingsTabRequested(tabName) { root.openTab(tabName) }
    }

    Timer {
        id: deferredStateTimer
        interval: 240
        onTriggered: if (root.open) root.reloadState()
    }

    function openTab(name) {
        const map = { display: 0, cursor: 1, keys: 2, widgets: 3, appearance: 4, motion: 5, power: 6 }
        if (map[name] === undefined) return
        const idx = map[name]
        cancelCapture()
        if (currentTab !== idx) {
            tabDir = idx > currentTab ? 1 : -1
            currentTab = idx
        }
        tabReveal = 1.0
        tabRevealAnim.stop()
        if (!root.open) {
            root.open = true
            nowMs = Date.now()
            keyScope.forceActiveFocus()
            if (idx === 3 || !lazyPages) {
                if (idx === 3) widgetsVisited = true
                reloadWidgetsState()
            }
            if (idx === 5 && hwInfo === "") { hwProc.running = false; hwProc.running = true }
            if (idx <= 2) reloadState()
            else deferredStateTimer.restart()
        } else {
            if (idx === 3) { widgetsVisited = true; reloadWidgetsState() }
            if (idx === 5 && hwInfo === "") { hwProc.running = false; hwProc.running = true }
        }
    }

    // Закрытие/открытие окна — чистый старт анимации и сброс оверлеев
    onOpenChanged: {
        if (open) {
            Qt.callLater(() => { if (root.open) root.animShown = true })
        } else {
            root.animShown = false
            deferredStateTimer.stop()
            powerMenuOpen = false
            if (pendingAction !== "") { pendingAction = ""; pendingTimer.stop() }
        }
    }

    readonly property string scriptPath: Quickshell.env("HOME") + "/.config/quickshell/scripts/settings_manager.py"
    readonly property string widgetsScriptPath: Quickshell.env("HOME") + "/.config/quickshell/scripts/widgets_devices.py"

    readonly property var navItems: [
        { title: "Display",     sub: "Resolution & scale", icon: "\uf108", badge: "#3b82f6" },
        { title: "Cursor",      sub: "Themes & size",      icon: "\uf245", badge: "#8b5cf6" },
        { title: "Keybindings", sub: "Shortcuts",          icon: "\uf11c", badge: "#f59e0b" },
        { title: "Widgets",     sub: "Widget packs",       icon: "\uf07b", badge: "#10b981" },
        { title: "Appearance",  sub: "Styles & colors",    icon: "\uf1fc", badge: "#ec4899" },
        { title: "Motion",      sub: "Animations & FPS",   icon: "\uf0d0", badge: "#06b6d4" },
        { title: "Power",       sub: "Screen off & timer", icon: "\uf011", badge: "#ef4444" }
    ]

    readonly property var widgetPacks: [
        {
            id: "galaxy",
            name: "Galaxy OneStyle",
            subtitle: "One UI 7 · Battery & System",
            count: "9 widgets · One UI 7",
            accent: "#1ed760",
            icon: "\uf07b"
        },
        {
            id: "material3",
            name: "Material You 3",
            subtitle: "Pixel · Dynamic Color",
            count: "M3 Expressive · Ready",
            accent: root.accent,
            icon: "\uf53f"
        }
    ]

    readonly property var upscalePresets: [1.0, 1.25, 1.5, 1.75, 2.0]
    readonly property var cursorSizes: [16, 20, 24, 28, 32, 40, 48]

    function glass(c, alpha) { return Qt.alpha(c, Math.max(0, Math.min(1, alpha * sty.card))) }
    function notify(msg) { statusMsg = msg; statusClearTimer.restart() }

    function toggle() {
        open = !open
        if (open) { reloadState(); if (currentTab === 3 || !lazyPages) reloadWidgetsState(); nowMs = Date.now(); keyScope.forceActiveFocus() }
        else { cancelCapture(); powerMenuOpen = false; if (pendingAction !== "") cancelPending() }
    }

    function switchTab(idx) {
        if (currentTab === idx) return
        cancelCapture(); tabDir = idx > currentTab ? 1 : -1
        currentTab = idx; tabReveal = 0.0; tabRevealAnim.restart()
        if (idx === 3) { widgetsVisited = true; reloadWidgetsState() }
        if (idx === 5 && hwInfo === "") { hwProc.running = false; hwProc.running = true }
    }

    function reloadState() { stateProc.running = false; stateProc.running = true }
    function reloadWidgetsState() {
        wCfgProc.running = false; wCfgProc.running = true
        wDevProc.running = false; wDevProc.running = true
    }

    function saveWidgetSettings(extra) {
        const payload = Object.assign({
            editMode: root.wEditMode,
            widgets: root.activeWidgets
        }, extra || {})
        wSaveProc.command = ["python3", root.widgetsScriptPath, "--save-config", JSON.stringify(payload)]
        wSaveProc.running = false; wSaveProc.running = true
    }

    function addWidgetToDesktop(wType, wSize, wStyle) {
        const obj = {
            type: wType,
            size: wSize,
            styleMode: root.wStyle,
            opacity: root.wOpacity,
            scale: root.wScale
        }
        if (wStyle) obj.style = wStyle
        const payload = JSON.stringify(obj)
        wAddProc.command = ["python3", root.widgetsScriptPath, "--add-widget", payload]
        wAddProc.running = false; wAddProc.running = true
    }

    function selectMonitor(idx) {
        if (idx < 0 || idx >= monitors.length) return
        selectedMonitorIndex = idx
        draftMode = monitors[idx].currentMode; draftScale = monitors[idx].scale; hzFilter = "ALL"
    }

    function filteredModes() {
        if (!activeMonitor || !activeMonitor.modes) return []
        return hzFilter === "ALL" ? activeMonitor.modes : activeMonitor.modes.filter(m => m.hz === hzFilter)
    }

    function filteredCursors() {
        const q = cursorSearch.trim().toLowerCase()
        return q === "" ? cursorThemes : cursorThemes.filter(t => t.name.toLowerCase().includes(q) || t.id.toLowerCase().includes(q))
    }

    function filteredKeybinds() {
        const q = bindSearch.trim().toLowerCase()
        return q === "" ? keybinds : keybinds.filter(b => b.title.toLowerCase().includes(q) || b.combo.toLowerCase().includes(q))
    }

    function startCapture(bindItem) {
        editingBindLine = bindItem.line; editingBindTitle = bindItem.title
        capturedCombo = ""; capturingKeys = true; captureBox.forceActiveFocus()
    }

    function cancelCapture() {
        capturingKeys = false; editingBindLine = -1; capturedCombo = ""; keyScope.forceActiveFocus()
    }

    function mapKeyEventToHypr(event) {
        const k = event.key
        if (k === Qt.Key_Super_L || k === Qt.Key_Super_R || k === Qt.Key_Meta ||
            k === Qt.Key_Shift || k === Qt.Key_Control || k === Qt.Key_Alt || k === Qt.Key_AltGr) return ""
        let mods = []
        if (event.modifiers & Qt.MetaModifier) mods.push(root.mainModName)
        if (event.modifiers & Qt.ControlModifier) mods.push("CTRL")
        if (event.modifiers & Qt.AltModifier) mods.push("ALT")
        if (event.modifiers & Qt.ShiftModifier) mods.push("SHIFT")
        const specialMap = {}
        specialMap[Qt.Key_Return] = "Return"; specialMap[Qt.Key_Enter] = "Return"; specialMap[Qt.Key_Space] = "Space"
        specialMap[Qt.Key_Tab] = "Tab"; specialMap[Qt.Key_Backspace] = "BackSpace"; specialMap[Qt.Key_Delete] = "Delete"
        specialMap[Qt.Key_Left] = "left"; specialMap[Qt.Key_Right] = "right"; specialMap[Qt.Key_Up] = "up"; specialMap[Qt.Key_Down] = "down"
        let keyName = ""
        if (specialMap[k] !== undefined) keyName = specialMap[k]
        else if (k >= Qt.Key_F1 && k <= Qt.Key_F12) keyName = "F" + (k - Qt.Key_F1 + 1)
        else if ((k >= Qt.Key_A && k <= Qt.Key_Z) || (k >= Qt.Key_0 && k <= Qt.Key_9)) keyName = String.fromCharCode(k)
        if (!keyName) return ""
        mods.push(keyName); return mods.join(" + ")
    }

    function applyDisplaySettings() {
        if (!activeMonitor) return
        applyProc.actionLabel = "Display saved"
        applyProc.command = ["python3", root.scriptPath, "--set-display", "--monitor", activeMonitor.name, "--mode", draftMode, "--scale", draftScale.toFixed(2)]
        applyProc.running = false; applyProc.running = true
    }

    function applyCursorSettings() {
        if (!draftCursorTheme) return
        applyProc.actionLabel = "Cursor updated"
        applyProc.command = ["python3", root.scriptPath, "--set-cursor", "--theme", draftCursorTheme, "--size", String(draftCursorSize)]
        applyProc.running = false; applyProc.running = true
    }

    function saveCapturedKeybind() {
        if (editingBindLine < 1 || !capturedCombo) return
        applyProc.actionLabel = "Shortcut updated"
        applyProc.command = ["python3", root.scriptPath, "--set-keybind", "--line", String(editingBindLine), "--combo", capturedCombo]
        applyProc.running = false; applyProc.running = true; cancelCapture()
    }

    visible: open || container.opacity > 0.01
    color: "transparent"
    implicitWidth: Math.min((root.screen ? root.screen.width : 1920) * 0.92, Math.round(1180 * root.winScale))
    implicitHeight: Math.min((root.screen ? root.screen.height : 1200) * 0.9, Math.round(800 * root.winScale))
    WlrLayershell.namespace: "devx-settings"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    Timer { id: statusClearTimer; interval: 2800; onTriggered: root.statusMsg = "" }
    NumberAnimation { id: tabRevealAnim; target: root; property: "tabReveal"; from: 0.0; to: 1.0; duration: root.dur(260); easing.type: root.easeStd }

    // =====================================================================
    // ===  ДВИЖКИ: конфиг, часы, idle, таймер выключения, FPS  =============
    // =====================================================================
    Process {
        id: cfgLoadProc
        running: true
        command: ["sh", "-c", "cat \"$1\" 2>/dev/null || echo '{}'", "sh", root.uiCfgPath]
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.applyCfg(JSON.parse(this.text || "{}")) } catch (e) {}
                root.cfgLoaded = true
            }
        }
    }
    Process { id: cfgSaveProc }
    Timer {
        id: cfgSaveTimer; interval: 450
        onTriggered: {
            cfgSaveProc.command = ["sh", "-c", "mkdir -p \"$(dirname \"$1\")\" && printf '%s' \"$2\" > \"$1\"", "sh", root.uiCfgPath, root.cfgSnapshot]
            cfgSaveProc.running = false; cfgSaveProc.running = true
        }
    }

    // Определение железа для авто-настройки ("чтобы летало на любом ПК")
    Process {
        id: hwProc
        command: ["sh", "-c", "echo \"$(nproc 2>/dev/null || echo 4) $(awk '/MemTotal/{print int($2/1024)}' /proc/meminfo 2>/dev/null || echo 4096)\""]
        stdout: StdioCollector {
            onStreamFinished: {
                const parts = this.text.trim().split(/\s+/)
                const cores = parseInt(parts[0]) || 4, mem = parseInt(parts[1]) || 4096
                root.hwInfo = cores + " CPU threads · " + (mem / 1024).toFixed(1) + " GB RAM"
                root.hwTier = (cores <= 4 || mem < 6000) ? "lite" : ((cores <= 8 || mem < 12000) ? "balanced" : "ultra")
            }
        }
    }

    // Часы: тикают раз в секунду, когда нужно (таймер / открыто окно), иначе раз в 30 c
    Timer {
        id: clockTimer
        running: true; repeat: true; triggeredOnStart: true
        interval: (root.schedTarget > 0 || root.open || root.keepAwakeUntil > 0) ? 1000 : 30000
        onTriggered: {
            root.nowMs = Date.now()
            if (root.keepAwake && root.keepAwakeUntil > 0 && root.nowMs >= root.keepAwakeUntil) {
                root.keepAwake = false; root.keepAwakeUntil = 0; root.notify("Keep awake ended")
            }
            if (root.schedTarget > 0) {
                const left = root.schedTarget - root.nowMs
                if (!root.schedWarned && left <= 60000 && left > 0) {
                    root.schedWarned = true
                    Quickshell.execDetached(["notify-send", "-u", "critical", "-a", "DevX Settings",
                        root.actionInfo(root.schedAction).name + " in 1 minute", "Open Settings → Power to cancel or extend"])
                }
                if (left <= 0) {
                    const a = root.schedAction
                    root.schedTarget = 0; root.schedStart = 0
                    root.requestPower(a, Math.max(15, root.confirmSec))   // последний шанс отменить
                }
            }
        }
    }

    // Обратный отсчёт подтверждения (как в GNOME / Windows)
    Timer {
        id: pendingTimer; interval: 1000; repeat: true
        running: root.pendingAction !== ""
        onTriggered: {
            root.pendingLeft -= 1
            if (root.pendingLeft <= 0) { stop(); root.runPower(root.pendingAction) }
        }
    }

    // Idle: выключение экрана / блокировка / сон (ext-idle-notify, работает в любом wlroots-композиторе)
    IdleMonitor {
        id: screenIdle
        enabled: root.idleActive && root.effScreenOff > 0
        timeout: Math.max(1, root.effScreenOff)
        respectInhibitors: root.respectInhibit
        onIsIdleChanged: {
            if (isIdle) { root.screenIsOff = true; Quickshell.execDetached(["sh", "-c", root.powerCmd("screenoff")]) }
            else root.screenOn()
        }
    }
    IdleMonitor {
        id: lockIdle
        enabled: root.idleActive && root.lockSec > 0
        timeout: Math.max(1, root.lockSec)
        respectInhibitors: root.respectInhibit
        onIsIdleChanged: if (isIdle) Quickshell.execDetached(["sh", "-c", root.powerCmd("lock")])
    }
    IdleMonitor {
        id: sleepIdle
        enabled: root.idleActive && root.suspendSec > 0
        timeout: Math.max(1, root.suspendSec)
        respectInhibitors: root.respectInhibit
        onIsIdleChanged: if (isIdle) root.runPower("suspend")
    }
    // Будильник экрана после ручного "Screen off": любое движение мыши/клавиша включает экран
    IdleMonitor {
        id: wakeWatch
        enabled: root.screenIsOff
        timeout: 1
        respectInhibitors: false
        onIsIdleChanged: if (!isIdle) root.screenOn()
    }

    // FPS-счётчик (крутится только когда включён и окно видно)
    FrameAnimation {
        id: fpsFrames
        property int frames: 0
        running: root.showFps && root.open
        onTriggered: frames++
    }
    Timer {
        interval: 1000; repeat: true; running: fpsFrames.running
        onTriggered: { root.fps = fpsFrames.frames; fpsFrames.frames = 0 }
    }

    // =====================================================================
    // ===  UI-КИТ: компоненты, которые сами подстраиваются под стиль  =======
    // =====================================================================
    // (inline-компоненты не видят id файла, поэтому стиль передаётся через ui: root)

    component SText: Text {
        property var ui
        property int size: 13
        property bool dim: false
        color: dim ? ui.cTextDim : ui.cText
        font.family: ui.fontUi
        font.pixelSize: ui.fs(size)
        elide: Text.ElideRight
    }

    component SCard: Rectangle {
        id: cardRoot
        property var ui
        property string title: ""
        property string subtitle: ""
        property string icon: ""
        default property alias content: cardBody.data
        Layout.fillWidth: true
        implicitHeight: cardCol.implicitHeight + 32
        radius: ui.r(26)
        color: ui.cardColor
        border.width: ui.cardBorderW
        border.color: ui.glass(ui.cText, 0.07)
        ColumnLayout {
            id: cardCol
            anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 16
            spacing: 12
            RowLayout {
                visible: cardRoot.title !== ""
                Layout.fillWidth: true; spacing: 10
                Rectangle {
                    visible: cardRoot.icon !== ""
                    Layout.preferredWidth: 30; Layout.preferredHeight: 30
                    radius: cardRoot.ui.iconKind === "circle" ? 15 : (cardRoot.ui.iconKind === "square" ? 4 : 9)
                    color: cardRoot.ui.glass(cardRoot.ui.accent, 0.18)
                    Text { anchors.centerIn: parent; text: cardRoot.icon; color: cardRoot.ui.accent; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 13 }
                }
                ColumnLayout {
                    Layout.fillWidth: true; spacing: 1
                    Text { Layout.fillWidth: true; text: cardRoot.title; color: cardRoot.ui.cText; font.family: cardRoot.ui.fontUi; font.pixelSize: cardRoot.ui.fs(15); font.bold: true; elide: Text.ElideRight }
                    Text { Layout.fillWidth: true; visible: cardRoot.subtitle !== ""; text: cardRoot.subtitle; color: cardRoot.ui.cTextDim; font.family: cardRoot.ui.fontUi; font.pixelSize: cardRoot.ui.fs(11); wrapMode: Text.WordWrap }
                }
            }
            ColumnLayout { id: cardBody; Layout.fillWidth: true; spacing: 10 }
        }
    }

    component SRow: Item {
        id: rowRoot
        property var ui
        property string title: ""
        property string subtitle: ""
        default property alias trailing: rowTrail.data
        Layout.fillWidth: true
        implicitHeight: Math.max(Math.round(42 * ui.densK), rowTexts.implicitHeight + 8)
        RowLayout {
            anchors.fill: parent; spacing: 12
            ColumnLayout {
                id: rowTexts
                Layout.fillWidth: true; spacing: 1
                Text { Layout.fillWidth: true; text: rowRoot.title; color: rowRoot.ui.cText; font.family: rowRoot.ui.fontUi; font.pixelSize: rowRoot.ui.fs(13); font.weight: Font.Medium; elide: Text.ElideRight }
                Text { Layout.fillWidth: true; visible: rowRoot.subtitle !== ""; text: rowRoot.subtitle; color: rowRoot.ui.cTextDim; font.family: rowRoot.ui.fontUi; font.pixelSize: rowRoot.ui.fs(11); wrapMode: Text.WordWrap }
            }
            RowLayout { id: rowTrail; spacing: 8 }
        }
    }

    // Переключатель: m3 (Material 3) / ios / oneui / fluent
    component SToggle: Item {
        id: tg
        property var ui
        property bool checked: false
        signal toggled(bool value)
        readonly property string kind: ui.switchKind
        implicitWidth: kind === "fluent" ? 40 : (kind === "ios" ? 50 : 52)
        implicitHeight: kind === "fluent" ? 20 : (kind === "ios" ? 30 : 30)
        Rectangle {
            anchors.fill: parent; radius: height / 2
            color: tg.checked ? tg.ui.accent
                 : (tg.kind === "ios" ? tg.ui.glass(tg.ui.cText, 0.2) : (tg.kind === "m3" ? tg.ui.glass(tg.ui.cText, 0.08) : "transparent"))
            border.width: (!tg.checked && tg.kind !== "ios") ? (tg.kind === "fluent" ? 1 : 2) : 0
            border.color: tg.ui.glass(tg.ui.cText, 0.6)
            Behavior on color { ColorAnimation { duration: tg.ui.dur(180) } }
        }
        Rectangle {
            id: thumb
            readonly property real d: tg.kind === "m3" ? (tg.checked ? 22 : (tgM.pressed ? 26 : 14))
                                    : (tg.kind === "fluent" ? (tgM.containsMouse ? 14 : 12) : tg.height - 6)
            width: tg.kind === "ios" && tgM.pressed ? d + 6 : d
            height: d; radius: d / 2
            anchors.verticalCenter: parent.verticalCenter
            x: tg.checked ? tg.width - width - (tg.height - d) / 2 : (tg.height - d) / 2
            color: tg.kind === "ios" ? "#ffffff"
                 : (tg.checked ? tg.ui.onAccent : tg.ui.glass(tg.ui.cText, tg.kind === "oneui" ? 0.0 : 0.7))
            border.width: tg.kind === "oneui" && !tg.checked ? 2 : 0
            border.color: tg.ui.glass(tg.ui.cText, 0.6)
            Behavior on x { NumberAnimation { duration: tg.ui.dur(260); easing.type: tg.ui.easeEmph; easing.overshoot: tg.ui.overshoot } }
            Behavior on width { NumberAnimation { duration: tg.ui.dur(160) } }
            Behavior on height { NumberAnimation { duration: tg.ui.dur(160) } }
        }
        MouseArea { id: tgM; anchors.fill: parent; anchors.margins: -4; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: tg.toggled(!tg.checked) }
    }

    // Слайдер (Material 3 — толстый трек и палочка, остальные — классический кружок)
    component SSlider: Item {
        id: sl
        property var ui
        property real from: 0
        property real to: 1
        property real value: 0
        property real stepSize: 0
        signal moved(real value)
        readonly property bool m3: ui.switchKind === "m3"
        readonly property real pos: to > from ? Math.max(0, Math.min(1, (value - from) / (to - from))) : 0
        Layout.fillWidth: true
        implicitHeight: 30
        implicitWidth: 160
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width; height: sl.m3 ? 14 : 4; radius: height / 2
            color: sl.ui.glass(sl.ui.cText, 0.14)
        }
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.max(height, sl.pos * sl.width); height: sl.m3 ? 14 : 4; radius: height / 2
            color: sl.ui.accent
        }
        Rectangle {
            readonly property real d: sl.m3 ? 4 : (slM.pressed ? 22 : 18)
            width: d; height: sl.m3 ? 28 : d; radius: sl.m3 ? 2 : d / 2
            anchors.verticalCenter: parent.verticalCenter
            x: Math.max(0, Math.min(sl.width - width, sl.pos * sl.width - width / 2))
            color: sl.m3 ? sl.ui.accent : "#ffffff"
            border.width: sl.m3 ? 0 : 4; border.color: sl.ui.accent
            Behavior on width { NumberAnimation { duration: sl.ui.dur(120) } }
        }
        MouseArea {
            id: slM
            anchors.fill: parent; preventStealing: true; cursorShape: Qt.PointingHandCursor
            function upd(mx) {
                const p = Math.max(0, Math.min(1, mx / width))
                let v = sl.from + p * (sl.to - sl.from)
                if (sl.stepSize > 0) v = sl.from + Math.round((v - sl.from) / sl.stepSize) * sl.stepSize
                sl.moved(Math.max(sl.from, Math.min(sl.to, v)))
            }
            onPressed: (m) => upd(m.x)
            onPositionChanged: (m) => { if (pressed) upd(m.x) }
            onWheel: (w) => {
                const st = sl.stepSize > 0 ? sl.stepSize : (sl.to - sl.from) / 50
                sl.moved(Math.max(sl.from, Math.min(sl.to, sl.value + (w.angleDelta.y > 0 ? st : -st))))
            }
        }
    }

    // Чип / сегмент
    component SChip: Rectangle {
        id: ch
        property var ui
        property string text: ""
        property string icon: ""
        property bool selected: false
        property color dotColor: "transparent"
        signal clicked()
        implicitHeight: Math.round(34 * ui.densK)
        implicitWidth: chRow.implicitWidth + 26
        radius: ui.r(17)
        color: selected ? ui.accent : (chM.containsMouse ? ui.glass(ui.cText, 0.1) : ui.glass(ui.cBg, 0.6))
        border.width: (!selected && ui.selKind === "outline") ? 1 : 0
        border.color: ui.glass(ui.cText, 0.25)
        scale: chM.pressed && ui.hoverFx ? 0.94 : 1.0
        Behavior on color { ColorAnimation { duration: ch.ui.dur(150) } }
        Behavior on scale { NumberAnimation { duration: ch.ui.dur(200); easing.type: ch.ui.easeEmph; easing.overshoot: ch.ui.overshoot } }
        Row {
            id: chRow; anchors.centerIn: parent; spacing: 6
            Rectangle { visible: ch.dotColor.a > 0; width: 10; height: 10; radius: 5; color: ch.dotColor; anchors.verticalCenter: parent.verticalCenter }
            Text { visible: ch.icon !== ""; text: ch.icon; anchors.verticalCenter: parent.verticalCenter; color: ch.selected ? ch.ui.onAccent : ch.ui.cText; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 12 }
            Text { visible: ch.text !== ""; text: ch.text; anchors.verticalCenter: parent.verticalCenter; color: ch.selected ? ch.ui.onAccent : ch.ui.cText; font.family: ch.ui.fontUi; font.pixelSize: ch.ui.fs(12); font.bold: ch.selected }
        }
        MouseArea { id: chM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ch.clicked() }
    }

    // Кнопка: primary (заливка) / tonal (полупрозрачная)
    component SButton: Rectangle {
        id: bt
        property var ui
        property string text: ""
        property string icon: ""
        property bool primary: true
        property color tint: "transparent"
        signal clicked()
        readonly property color base: tint.a > 0 ? tint : ui.accent
        implicitHeight: Math.round(40 * ui.densK)
        implicitWidth: btRow.implicitWidth + 34
        radius: ui.r(20)
        color: primary ? base : ui.glass(base, btM.containsMouse ? 0.26 : 0.16)
        opacity: enabled ? 1.0 : 0.45
        scale: btM.pressed ? 0.95 : ((btM.containsMouse && ui.hoverFx) ? 1.03 : 1.0)
        Behavior on scale { NumberAnimation { duration: bt.ui.dur(200); easing.type: bt.ui.easeEmph; easing.overshoot: bt.ui.overshoot } }
        Behavior on color { ColorAnimation { duration: bt.ui.dur(150) } }
        Row {
            id: btRow; anchors.centerIn: parent; spacing: 8
            Text { visible: bt.icon !== ""; text: bt.icon; anchors.verticalCenter: parent.verticalCenter; color: bt.primary ? bt.ui.onColor(bt.base) : bt.base; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 13 }
            Text { visible: bt.text !== ""; text: bt.text; anchors.verticalCenter: parent.verticalCenter; color: bt.primary ? bt.ui.onColor(bt.base) : bt.base; font.family: bt.ui.fontUi; font.pixelSize: bt.ui.fs(13); font.bold: true }
        }
        MouseArea { id: btM; anchors.fill: parent; hoverEnabled: true; enabled: bt.enabled; cursorShape: Qt.PointingHandCursor; onClicked: bt.clicked() }
    }

    // Степпер (часы / минуты)
    component SStepper: Rectangle {
        id: stp
        property var ui
        property int value: 0
        property int from: 0
        property int to: 23
        property int step: 1
        property bool wrap: true
        property string suffix: ""
        signal edited(int value)
        function bump(dir) {
            let v = value + dir * step
            if (v > to) v = wrap ? from : to
            if (v < from) v = wrap ? to - ((to - from) % step) : from
            stp.edited(v)
        }
        implicitHeight: 36; implicitWidth: 124
        radius: ui.r(18)
        color: ui.glass(ui.cBg, 0.6)
        RowLayout {
            anchors.fill: parent; anchors.margins: 3; spacing: 0
            Rectangle {
                Layout.preferredWidth: 30; Layout.preferredHeight: 30; radius: stp.ui.r(15)
                color: mnM.containsMouse ? stp.ui.glass(stp.ui.accent, 0.2) : "transparent"
                Text { anchors.centerIn: parent; text: ""; color: stp.ui.cText; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11 }
                MouseArea { id: mnM; anchors.fill: parent; hoverEnabled: true; onClicked: stp.bump(-1) }
            }
            Text {
                Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter
                text: stp.ui.pad2(stp.value) + stp.suffix; color: stp.ui.cText
                font.family: stp.ui.fontUi; font.pixelSize: stp.ui.fs(14); font.bold: true
                MouseArea { anchors.fill: parent; onWheel: (w) => stp.bump(w.angleDelta.y > 0 ? 1 : -1) }
            }
            Rectangle {
                Layout.preferredWidth: 30; Layout.preferredHeight: 30; radius: stp.ui.r(15)
                color: plM.containsMouse ? stp.ui.glass(stp.ui.accent, 0.2) : "transparent"
                Text { anchors.centerIn: parent; text: ""; color: stp.ui.cText; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11 }
                MouseArea { id: plM; anchors.fill: parent; hoverEnabled: true; onClicked: stp.bump(1) }
            }
        }
    }

    // Текстовое поле
    component SField: Rectangle {
        id: fld
        property var ui
        property alias text: fldIn.text
        property string placeholder: ""
        signal accepted(string value)
        Layout.fillWidth: true
        implicitHeight: 38
        radius: ui.r(14)
        color: ui.glass(ui.cBg, 0.7)
        border.width: fldIn.activeFocus ? 1.5 : 1
        border.color: fldIn.activeFocus ? ui.accent : ui.glass(ui.cText, 0.12)
        TextInput {
            id: fldIn
            anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12
            verticalAlignment: TextInput.AlignVCenter; clip: true
            color: fld.ui.cText; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 12
            selectByMouse: true
            onAccepted: fld.accepted(text)
            onEditingFinished: fld.accepted(text)
        }
        Text {
            visible: fldIn.text === "" && !fldIn.activeFocus
            anchors.verticalCenter: parent.verticalCenter; anchors.left: parent.left; anchors.leftMargin: 12
            text: fld.placeholder; color: fld.ui.cTextDim; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11
        }
    }

    Process {
        id: stateProc; command: ["python3", root.scriptPath, "--state"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(this.text)
                    root.monitors = data.monitors || []
                    if (root.monitors.length > 0) root.selectMonitor(Math.min(root.selectedMonitorIndex, root.monitors.length - 1))
                    if (data.cursors) {
                        root.cursorThemes = data.cursors.themes || []; root.activeCursorTheme = data.cursors.currentTheme || ""
                        root.activeCursorSize = data.cursors.currentSize || 24; root.draftCursorTheme = root.activeCursorTheme; root.draftCursorSize = root.activeCursorSize
                    }
                    if (data.keybinds) { root.mainModName = data.keybinds.mainMod || "SUPER"; root.keybinds = data.keybinds.binds || [] }
                } catch (e) {}
            }
        }
    }

    Process {
        id: applyProc; property string actionLabel: "Saved"
        stdout: StdioCollector { onStreamFinished: { try { if (JSON.parse(this.text).ok) { root.notify(applyProc.actionLabel); root.reloadState() } } catch (e) {} } }
    }

    Process {
        id: wCfgProc; command: ["python3", root.widgetsScriptPath, "--get-config"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(this.text)
                    root.wEditMode = !!data.editMode
                    root.activeWidgets = data.widgets || []
                } catch (e) {}
            }
        }
    }
    Process {
        id: wAddProc
        stdout: StdioCollector {
            onStreamFinished: {
                Quickshell.execDetached(["quickshell", "ipc", "call", "widgets", "reload"])
                root.reloadWidgetsState()
                root.notify("Widget added to desktop")
            }
        }
    }

    Process {
        id: wDevProc; command: ["python3", root.widgetsScriptPath]
        stdout: StdioCollector { onStreamFinished: { try { root.widgetDevices = JSON.parse(this.text).devices || [] } catch (e) {} } }
    }

    Process {
        id: wSaveProc
        stdout: StdioCollector {
            onStreamFinished: {
                Quickshell.execDetached(["quickshell", "ipc", "call", "widgets", "reload"])
                root.notify("Saved")
            }
        }
    }

    FocusScope {
        id: keyScope; anchors.fill: parent; focus: true
        Keys.onPressed: (event) => {
            if (root.capturingKeys) return
            if (event.key === Qt.Key_Escape) {
                if (root.pendingAction !== "") root.cancelPending()
                else if (root.powerMenuOpen) root.powerMenuOpen = false
                else root.open = false
                event.accepted = true
            }
            else if ((event.modifiers & Qt.ControlModifier) && event.key >= Qt.Key_1 && event.key <= Qt.Key_7) {
                root.switchTab(event.key - Qt.Key_1); event.accepted = true
            }
            else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_P) { root.powerMenuOpen = !root.powerMenuOpen; event.accepted = true }
            else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_Tab) {
                root.switchTab((root.currentTab + ((event.modifiers & Qt.ShiftModifier) ? root.navItems.length - 1 : 1)) % root.navItems.length); event.accepted = true
            }
        }

        // Главный One UI экран настроек
        Rectangle {
            id: container
            anchors.fill: parent
            radius: root.r(32)
            color: Qt.alpha(root.cBg, root.panelAlpha)
            border.width: 1
            border.color: root.glass(root.cText, 0.07)
            clip: true
            readonly property bool shown: root.animShown && !root.replayHide
            opacity: shown ? 1.0 : 0.0
            scale: (shown || !root.animWindow) ? 1.0 : root.mot.openScale
            transform: Translate {
                y: (container.shown || !root.animWindow) ? 0 : root.mot.openY
                Behavior on y { NumberAnimation { duration: root.dur(380); easing.type: root.easeEmph; easing.overshoot: root.overshoot } }
            }
            Behavior on opacity { NumberAnimation { duration: root.animWindow ? root.dur(220) : 0; easing.type: root.easeStd } }
            Behavior on scale { NumberAnimation { duration: root.animWindow ? root.dur(340) : 0; easing.type: root.easeEmph; easing.overshoot: root.overshoot } }
            Behavior on color { ColorAnimation { duration: root.dur(300) } }

            RowLayout {
                anchors.fill: parent
                anchors.margins: 16
                spacing: 16

                // === ЛЕВАЯ ПАНЕЛЬ (форма зависит от выбранного стиля) ===
                Rectangle {
                    Layout.preferredWidth: Math.round(256 * root.densK)
                    Layout.fillHeight: true
                    radius: root.r(26)
                    color: root.glass(root.cSurface, 0.55)
                    border.width: root.cardBorderW
                    border.color: root.glass(root.cText, 0.06)

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 14
                        spacing: 12

                        // Крупный заголовок
                        ColumnLayout {
                            Layout.leftMargin: 8
                            Layout.topMargin: 8
                            Layout.bottomMargin: 6
                            spacing: 2
                            Text {
                                text: "Settings"
                                color: root.cText
                                font.family: root.fontUi
                                font.pixelSize: root.fs(root.sty.title)
                                font.bold: true
                            }
                            Text {
                                text: "DevX · " + root.sty.name
                                color: root.cTextDim
                                font.family: root.fontUi
                                font.pixelSize: root.fs(12)
                            }
                        }

                        // Меню категорий (прокручивается, если не помещается)
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: navCol.implicitHeight + 12
                            Layout.minimumHeight: 120
                            radius: root.r(24)
                            color: root.glass(root.cBg, 0.55)
                            clip: true

                            Flickable {
                                id: navFlick
                                anchors.fill: parent
                                anchors.margins: 6
                                contentHeight: navCol.implicitHeight
                                boundsBehavior: Flickable.StopAtBounds
                                interactive: contentHeight > height

                                Column {
                                    id: navCol
                                    width: navFlick.width
                                    spacing: 2

                                    Repeater {
                                        model: root.navItems
                                        delegate: Rectangle {
                                            id: navDel
                                            required property var modelData
                                            required property int index
                                            width: navCol.width
                                            height: Math.round(58 * root.densK)
                                            radius: root.r(20)
                                            readonly property bool isSel: index === root.currentTab
                                            readonly property bool isPower: modelData.title === "Power"
                                            color: isSel
                                                ? (root.selKind === "fill" ? root.glass(root.accent, 0.3)
                                                   : ((root.selKind === "indicator" || root.selKind === "outline") ? root.glass(root.cText, 0.07) : root.glass(root.accent, 0.16)))
                                                : (navM.containsMouse ? root.glass(root.cText, 0.05) : "transparent")
                                            border.width: (isSel && root.selKind === "outline") ? 1.5 : 0
                                            border.color: root.accent
                                            scale: (navM.pressed && root.hoverFx) ? 0.97 : 1.0
                                            Behavior on color { ColorAnimation { duration: root.dur(150) } }
                                            Behavior on scale { NumberAnimation { duration: root.dur(200); easing.type: root.easeEmph; easing.overshoot: root.overshoot } }

                                            // Индикатор слева (Fluent / KDE)
                                            Rectangle {
                                                visible: root.selKind === "indicator"
                                                width: 3; radius: 1.5
                                                height: navDel.isSel ? parent.height * 0.42 : 0
                                                anchors.left: parent.left; anchors.leftMargin: 3
                                                anchors.verticalCenter: parent.verticalCenter
                                                color: root.accent
                                                Behavior on height { NumberAnimation { duration: root.dur(280); easing.type: root.easeEmph; easing.overshoot: root.overshoot } }
                                            }

                                            RowLayout {
                                                anchors.fill: parent
                                                anchors.leftMargin: 12
                                                anchors.rightMargin: 12
                                                spacing: 12

                                                // Иконка: circle (One UI) / squircle (iOS, ColorOS) / square / plain (M3, Fluent)
                                                Rectangle {
                                                    readonly property string k: root.iconKind
                                                    Layout.preferredWidth: 34; Layout.preferredHeight: 34
                                                    radius: k === "circle" ? 17 : (k === "squircle" ? 10 : (k === "square" ? 5 : 0))
                                                    color: k === "plain" ? "transparent" : navDel.modelData.badge
                                                    Text {
                                                        anchors.centerIn: parent
                                                        text: navDel.modelData.icon
                                                        color: parent.k === "plain" ? (navDel.isSel ? root.accent : root.cTextDim) : "#ffffff"
                                                        font.family: "JetBrainsMono Nerd Font"
                                                        font.pixelSize: parent.k === "plain" ? 17 : 14
                                                    }
                                                }

                                                ColumnLayout {
                                                    Layout.fillWidth: true
                                                    spacing: 1
                                                    Text {
                                                        Layout.fillWidth: true
                                                        text: navDel.modelData.title
                                                        color: navDel.isSel ? (root.selKind === "fill" ? root.cText : root.accent) : root.cText
                                                        font.family: root.fontUi
                                                        font.pixelSize: root.fs(14)
                                                        font.bold: navDel.isSel
                                                        elide: Text.ElideRight
                                                    }
                                                    Text {
                                                        Layout.fillWidth: true
                                                        visible: root.density !== "compact"
                                                        text: navDel.modelData.sub
                                                        color: root.cTextDim
                                                        font.family: root.fontUi
                                                        font.pixelSize: root.fs(11)
                                                        elide: Text.ElideRight
                                                    }
                                                }

                                                // Обратный отсчёт таймера прямо в меню
                                                Rectangle {
                                                    visible: navDel.isPower && root.schedTarget > 0
                                                    Layout.preferredHeight: 22
                                                    Layout.preferredWidth: sbLeft.implicitWidth + 14
                                                    radius: 11
                                                    color: Qt.alpha(root.cDanger, 0.18)
                                                    Text { id: sbLeft; anchors.centerIn: parent; text: root.fmtLeft(root.schedLeftMs); color: root.cDanger; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 10; font.bold: true }
                                                }
                                                Text {
                                                    visible: navDel.isPower && root.keepAwake && root.schedTarget <= 0
                                                    text: ""
                                                    color: root.accent
                                                    font.family: "JetBrainsMono Nerd Font"
                                                    font.pixelSize: 13
                                                }
                                            }

                                            MouseArea {
                                                id: navM
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: root.switchTab(navDel.index)
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        Item { Layout.fillHeight: true }

                        // Нижняя группа системных действий + меню выключения
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: sysCol.implicitHeight + 12
                            radius: root.r(22)
                            color: root.glass(root.cBg, 0.55)

                            Column {
                                id: sysCol
                                anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                                anchors.margins: 6
                                spacing: 2

                                Rectangle {
                                    visible: root.compositor === "hyprland"
                                    width: parent.width; height: 36; radius: root.r(18)
                                    color: rhM.containsMouse ? root.glass(root.cText, 0.06) : "transparent"
                                    Text { anchors.centerIn: parent; text: "Reload Hyprland"; color: root.cText; font.family: root.fontUi; font.pixelSize: root.fs(12); font.weight: Font.Medium }
                                    MouseArea { id: rhM; anchors.fill: parent; hoverEnabled: true; onClicked: { Quickshell.execDetached(["hyprctl", "reload"]); root.notify("Hyprland reloaded") } }
                                }
                                Rectangle { visible: root.compositor === "hyprland"; width: parent.width - 24; height: 1; anchors.horizontalCenter: parent.horizontalCenter; color: root.glass(root.cText, 0.06) }
                                Rectangle {
                                    width: parent.width; height: 36; radius: root.r(18)
                                    color: rqM.containsMouse ? root.glass(root.cText, 0.06) : "transparent"
                                    Text { anchors.centerIn: parent; text: "Restart Quickshell"; color: root.cText; font.family: root.fontUi; font.pixelSize: root.fs(12); font.weight: Font.Medium }
                                    MouseArea { id: rqM; anchors.fill: parent; hoverEnabled: true; onClicked: Quickshell.execDetached(["sh", "-c", "sleep 0.15 && pkill -x quickshell; quickshell &"]) }
                                }
                                Rectangle { width: parent.width - 24; height: 1; anchors.horizontalCenter: parent.horizontalCenter; color: root.glass(root.cText, 0.06) }
                                // Кнопка "Shut down menu"
                                Rectangle {
                                    width: parent.width; height: 40; radius: root.r(20)
                                    color: sidePwrM.containsMouse ? Qt.alpha(root.cDanger, 0.22) : Qt.alpha(root.cDanger, 0.12)
                                    Behavior on color { ColorAnimation { duration: root.dur(150) } }
                                    Row {
                                        anchors.centerIn: parent; spacing: 8
                                        Text { anchors.verticalCenter: parent.verticalCenter; text: ""; color: root.cDanger; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 13 }
                                        Text { anchors.verticalCenter: parent.verticalCenter; text: "Shut down…"; color: root.cDanger; font.family: root.fontUi; font.pixelSize: root.fs(12); font.bold: true }
                                    }
                                    MouseArea { id: sidePwrM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.openPowerMenu() }
                                }
                            }
                        }
                    }
                }

                // === ПРАВАЯ ОБЛАСТЬ ONE UI ===
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 12

                    // Верхний заголовок текущей вкладки + кнопка закрытия
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.leftMargin: 6
                        Layout.rightMargin: 4
                        Layout.topMargin: 4

                        Text {
                            text: root.navItems[root.currentTab].title
                            color: root.cText
                            font.family: root.fontUi
                            font.pixelSize: root.fs(22)
                            font.bold: true
                        }

                        Item { Layout.fillWidth: true }

                        // FPS-счётчик
                        Rectangle {
                            visible: root.showFps
                            height: 30; width: fpsText.implicitWidth + 22; radius: root.r(15)
                            color: root.glass(root.fps >= 55 ? "#22c55e" : (root.fps >= 30 ? "#f59e0b" : "#ef4444"), 0.18)
                            Text { id: fpsText; anchors.centerIn: parent; text: root.fps + " FPS"; color: root.fps >= 55 ? "#22c55e" : (root.fps >= 30 ? "#f59e0b" : "#ef4444"); font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11; font.bold: true }
                        }

                        // Активный таймер выключения
                        Rectangle {
                            visible: root.schedTarget > 0
                            height: 30; width: tmrRow.implicitWidth + 22; radius: root.r(15)
                            color: Qt.alpha(root.cDanger, 0.16)
                            Row {
                                id: tmrRow; anchors.centerIn: parent; spacing: 6
                                Text { text: root.actionInfo(root.schedAction).icon; color: root.cDanger; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11 }
                                Text { text: root.fmtLeft(root.schedLeftMs); color: root.cDanger; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11; font.bold: true }
                            }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.switchTab(6) }
                        }

                        Rectangle {
                            visible: root.statusMsg !== ""
                            height: 30; width: stText.implicitWidth + 24; radius: root.r(15)
                            color: root.glass(root.accent, 0.16)
                            Text { id: stText; anchors.centerIn: parent; text: root.statusMsg; color: root.accent; font.family: root.fontUi; font.pixelSize: root.fs(12); font.bold: true }
                        }

                        Rectangle {
                            width: 36; height: 36; radius: root.r(18)
                            color: clsM.containsMouse ? Qt.rgba(0.95, 0.35, 0.45, 0.2) : root.glass(root.cSurface, 0.7)
                            Text { anchors.centerIn: parent; text: "\uf00d"; color: root.cText; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: root.fs(13) }
                            MouseArea { id: clsM; anchors.fill: parent; hoverEnabled: true; onClicked: root.open = false }
                        }
                    }

                    // Контент вкладок (переход: fade / slideUp / slideX / zoom / none — из профиля анимаций)
                    Item {
                        id: tabHost
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        readonly property real k: 1.0 - root.tabReveal
                        scale: root.tabAnim === "zoom" ? 1.0 - 0.05 * k : 1.0
                        transform: Translate {
                            x: root.tabAnim === "slideX" ? tabHost.k * 42 * root.tabDir : 0
                            y: root.tabAnim === "slideUp" ? tabHost.k * 26 : 0
                        }

                        // ВКЛАДКА 0: DISPLAY
                        ColumnLayout {
                            visible: root.currentTab === 0; anchors.fill: parent; spacing: 12; opacity: root.tabReveal
                            RowLayout {
                                Layout.fillWidth: true; spacing: 10
                                Repeater {
                                    model: root.monitors
                                    delegate: Rectangle {
                                        required property var modelData; required property int index
                                        Layout.fillWidth: true; height: 68; radius: root.r(24)
                                        readonly property bool isSel: index === root.selectedMonitorIndex
                                        color: isSel ? root.glass(root.accent, 0.16) : root.glass(root.cSurface, 0.55)
                                        border.width: isSel ? 1.5 : 0; border.color: root.accent
                                        ColumnLayout {
                                            anchors.verticalCenter: parent.verticalCenter; anchors.left: parent.left; anchors.leftMargin: 18; spacing: 2
                                            Text { text: modelData.name + " · " + modelData.currentMode; color: root.cText; font.family: root.fontUi; font.pixelSize: root.fs(14); font.bold: true }
                                            Text { text: modelData.description; color: root.cTextDim; font.family: root.fontUi; font.pixelSize: root.fs(11) }
                                        }
                                        MouseArea { anchors.fill: parent; onClicked: root.selectMonitor(index) }
                                    }
                                }
                            }
                            Rectangle {
                                Layout.fillWidth: true; height: 92; radius: root.r(26); color: root.glass(root.cSurface, 0.55)
                                ColumnLayout {
                                    anchors.fill: parent; anchors.margins: 16; spacing: 10
                                    Text { text: "Scale Factor (" + root.draftScale + "x)"; color: root.cText; font.family: root.fontUi; font.pixelSize: root.fs(13); font.bold: true }
                                    RowLayout {
                                        Layout.fillWidth: true; spacing: 8
                                        Repeater {
                                            model: root.upscalePresets
                                            delegate: Rectangle {
                                                required property real modelData; Layout.fillWidth: true; height: 36; radius: root.r(18)
                                                readonly property bool isSel: Math.abs(root.draftScale - modelData) < 0.01
                                                color: isSel ? root.accent : root.glass(root.cBg, 0.6)
                                                Text { anchors.centerIn: parent; text: modelData + "x"; color: isSel ? root.onAccent : root.cText; font.family: root.fontUi; font.pixelSize: root.fs(12); font.bold: true }
                                                MouseArea { anchors.fill: parent; onClicked: root.draftScale = modelData }
                                            }
                                        }
                                    }
                                }
                            }
                            Rectangle {
                                Layout.fillWidth: true; Layout.fillHeight: true; radius: root.r(26); color: root.glass(root.cSurface, 0.55); clip: true
                                ListView {
                                    id: modeList; anchors.fill: parent; anchors.margins: 12; spacing: 4; model: root.filteredModes(); clip: true
                                    delegate: Rectangle {
                                        required property var modelData; width: modeList.width; height: 42; radius: root.r(21)
                                        readonly property bool isDraft: root.draftMode === modelData.raw
                                        color: isDraft ? root.accent : "transparent"
                                        Text { anchors.verticalCenter: parent.verticalCenter; anchors.left: parent.left; anchors.leftMargin: 16; text: modelData.label; color: isDraft ? root.onAccent : root.cText; font.family: root.fontUi; font.pixelSize: root.fs(13); font.bold: isDraft }
                                        MouseArea { anchors.fill: parent; onClicked: root.draftMode = modelData.raw }
                                    }
                                }
                            }
                            RowLayout {
                                Layout.fillWidth: true; Item { Layout.fillWidth: true }
                                Rectangle {
                                    width: 190; height: 42; radius: root.r(21); color: root.accent
                                    Text { anchors.centerIn: parent; text: "Apply Display"; color: root.onAccent; font.family: root.fontUi; font.pixelSize: root.fs(13); font.bold: true }
                                    MouseArea { anchors.fill: parent; onClicked: root.applyDisplaySettings() }
                                }
                            }
                        }

                        // ВКЛАДКА 1: CURSOR
                        ColumnLayout {
                            visible: root.currentTab === 1; anchors.fill: parent; spacing: 12; opacity: root.tabReveal
                            Rectangle {
                                Layout.fillWidth: true; height: 92; radius: root.r(26); color: root.glass(root.cSurface, 0.55)
                                ColumnLayout {
                                    anchors.fill: parent; anchors.margins: 16; spacing: 10
                                    Text { text: "Cursor Size (" + root.draftCursorSize + " px)"; color: root.cText; font.family: root.fontUi; font.pixelSize: root.fs(13); font.bold: true }
                                    RowLayout {
                                        Layout.fillWidth: true; spacing: 8
                                        Repeater {
                                            model: root.cursorSizes
                                            delegate: Rectangle {
                                                required property int modelData; Layout.fillWidth: true; height: 36; radius: root.r(18)
                                                readonly property bool isSel: root.draftCursorSize === modelData
                                                color: isSel ? root.accent : root.glass(root.cBg, 0.6)
                                                Text { anchors.centerIn: parent; text: modelData + "px"; color: isSel ? root.onAccent : root.cText; font.family: root.fontUi; font.pixelSize: root.fs(12); font.bold: isSel }
                                                MouseArea { anchors.fill: parent; onClicked: root.draftCursorSize = modelData }
                                            }
                                        }
                                    }
                                }
                            }
                            Rectangle {
                                Layout.fillWidth: true; Layout.fillHeight: true; radius: root.r(26); color: root.glass(root.cSurface, 0.55); clip: true
                                ListView {
                                    id: cursorList; anchors.fill: parent; anchors.margins: 12; spacing: 4; model: root.filteredCursors(); clip: true
                                    delegate: Rectangle {
                                        required property var modelData; width: cursorList.width; height: 46; radius: root.r(22)
                                        readonly property bool isDraft: root.draftCursorTheme === modelData.id
                                        color: isDraft ? root.accent : "transparent"
                                        Text { anchors.verticalCenter: parent.verticalCenter; anchors.left: parent.left; anchors.leftMargin: 16; text: modelData.name; color: isDraft ? root.onAccent : root.cText; font.family: root.fontUi; font.pixelSize: root.fs(13); font.bold: isDraft }
                                        MouseArea { anchors.fill: parent; onClicked: root.draftCursorTheme = modelData.id }
                                    }
                                }
                            }
                            RowLayout {
                                Layout.fillWidth: true; Item { Layout.fillWidth: true }
                                Rectangle {
                                    width: 180; height: 42; radius: root.r(21); color: root.accent
                                    Text { anchors.centerIn: parent; text: "Apply Cursor"; color: root.onAccent; font.family: root.fontUi; font.pixelSize: root.fs(13); font.bold: true }
                                    MouseArea { anchors.fill: parent; onClicked: root.applyCursorSettings() }
                                }
                            }
                        }

                        // ВКЛАДКА 2: KEYBINDINGS
                        ColumnLayout {
                            visible: root.currentTab === 2; anchors.fill: parent; spacing: 12; opacity: root.tabReveal
                            Rectangle {
                                id: captureBox; visible: root.capturingKeys; Layout.fillWidth: true; height: 76; radius: root.r(24); color: root.glass(root.accent, 0.15); focus: root.capturingKeys
                                Keys.onPressed: (event) => {
                                    if (event.key === Qt.Key_Escape && event.modifiers === Qt.NoModifier) { root.cancelCapture(); event.accepted = true; return }
                                    const mapped = root.mapKeyEventToHypr(event); if (mapped !== "") root.capturedCombo = mapped; event.accepted = true
                                }
                                RowLayout {
                                    anchors.fill: parent; anchors.margins: 16; spacing: 10
                                    Text { Layout.fillWidth: true; text: root.capturedCombo !== "" ? root.capturedCombo : ("Press keys: " + root.editingBindTitle); color: root.cText; font.family: root.fontUi; font.pixelSize: root.fs(13); font.bold: true }
                                    Rectangle {
                                        width: 100; height: 34; radius: root.r(17); color: root.accent
                                        Text { anchors.centerIn: parent; text: "Save"; color: root.onAccent; font.family: root.fontUi; font.pixelSize: root.fs(12); font.bold: true }
                                        MouseArea { anchors.fill: parent; onClicked: root.saveCapturedKeybind() }
                                    }
                                    Rectangle {
                                        width: 80; height: 34; radius: root.r(17); color: root.glass(root.cBg, 0.6)
                                        Text { anchors.centerIn: parent; text: "Cancel"; color: root.cTextDim; font.family: root.fontUi; font.pixelSize: root.fs(12) }
                                        MouseArea { anchors.fill: parent; onClicked: root.cancelCapture() }
                                    }
                                }
                            }
                            Rectangle {
                                Layout.fillWidth: true; Layout.fillHeight: true; radius: root.r(26); color: root.glass(root.cSurface, 0.55); clip: true
                                ListView {
                                    id: bindsList; anchors.fill: parent; anchors.margins: 12; spacing: 4; model: root.filteredKeybinds(); clip: true
                                    delegate: Rectangle {
                                        required property var modelData; width: bindsList.width; height: 48; radius: root.r(20); color: "transparent"
                                        RowLayout {
                                            anchors.fill: parent; anchors.leftMargin: 16; anchors.rightMargin: 16
                                            Text { Layout.fillWidth: true; text: modelData.title; color: root.cText; font.family: root.fontUi; font.pixelSize: root.fs(13); font.weight: Font.Medium }
                                            Rectangle { height: 28; width: kbT.implicitWidth + 20; radius: root.r(14); color: root.glass(root.cBg, 0.7); Text { id: kbT; anchors.centerIn: parent; text: modelData.combo; color: root.accent; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: root.fs(11); font.bold: true } }
                                        }
                                        MouseArea { anchors.fill: parent; enabled: modelData.editable; onClicked: root.startCapture(modelData) }
                                    }
                                }
                            }
                        }

                        // ==========================================
                        // ВКЛАДКА 3: WIDGETS (ФАЙЛОВЫЙ МЕНЕДЖЕР ПАПОК)
                        // ==========================================
                        // Ленивая загрузка: тяжёлые превью виджетов создаются только когда вкладка открыта
                        Loader {
                            anchors.fill: parent
                            visible: root.currentTab === 3
                            opacity: root.tabReveal
                            active: root.currentTab === 3 || !root.lazyPages || (root.widgetsVisited && !root.perfMode)
                            sourceComponent: Component {
                        Item {
                            anchors.fill: parent

                            // УРОВЕНЬ 1: Список папок стилей (как в файловом менеджере)
                            ColumnLayout {
                                visible: root.widgetFolder === ""
                                anchors.fill: parent
                                spacing: 14

                                Rectangle {
                                    Layout.fillWidth: true
                                    height: 54
                                    radius: root.r(22)
                                    color: root.glass(root.cSurface, 0.55)
                                    RowLayout {
                                        anchors.fill: parent; anchors.leftMargin: 18; anchors.rightMargin: 18
                                        Text { text: "Widget Packs"; color: root.cText; font.family: root.fontUi; font.pixelSize: root.fs(14); font.bold: true }
                                        Item { Layout.fillWidth: true }
                                        Text { text: "~/.config/quickshell/components/Widgets"; color: root.cTextDim; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: root.fs(11) }
                                    }
                                }

                                GridLayout {
                                    Layout.fillWidth: true
                                    columns: 2
                                    columnSpacing: 14
                                    rowSpacing: 14

                                    Repeater {
                                        model: root.widgetPacks
                                        delegate: Rectangle {
                                            required property var modelData
                                            Layout.fillWidth: true
                                            height: 120
                                            radius: root.r(26)
                                            color: packM.containsMouse ? root.glass(root.accent, 0.14) : root.glass(root.cSurface, 0.58)
                                            Behavior on color { ColorAnimation { duration: root.dur(150) } }

                                            RowLayout {
                                                anchors.fill: parent
                                                anchors.margins: 20
                                                spacing: 16

                                                Rectangle {
                                                    width: 58; height: 58; radius: root.r(20)
                                                    color: Qt.alpha(modelData.accent, 0.18)
                                                    Text {
                                                        anchors.centerIn: parent
                                                        text: modelData.icon
                                                        color: modelData.accent
                                                        font.family: "JetBrainsMono Nerd Font"
                                                        font.pixelSize: root.fs(24)
                                                    }
                                                }

                                                ColumnLayout {
                                                    Layout.fillWidth: true
                                                    spacing: 3
                                                    Text { text: modelData.name; color: root.cText; font.family: root.fontUi; font.pixelSize: root.fs(16); font.bold: true }
                                                    Text { text: modelData.subtitle; color: root.cTextDim; font.family: root.fontUi; font.pixelSize: root.fs(12) }
                                                    Text { text: modelData.count; color: root.accent; font.family: root.fontUi; font.pixelSize: root.fs(11); font.bold: true }
                                                }

                                                Text {
                                                    text: "\uf054"
                                                    color: root.cTextDim
                                                    font.family: "JetBrainsMono Nerd Font"
                                                    font.pixelSize: root.fs(14)
                                                }
                                            }

                                            MouseArea {
                                                id: packM
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                onClicked: root.widgetFolder = modelData.id
                                            }
                                        }
                                    }
                                }

                                Item { Layout.fillHeight: true }
                            }

                            // УРОВЕНЬ 2: Внутри папки "Galaxy OneStyle"
                            ColumnLayout {
                                visible: root.widgetFolder === "galaxy"
                                anchors.fill: parent
                                spacing: 12

                                                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: navFlow.implicitHeight + 20
                                    radius: root.r(24)
                                    color: root.glass(root.cSurface, 0.58)

                                    Flow {
                                        id: navFlow
                                        anchors.left: parent.left; anchors.right: parent.right
                                        anchors.verticalCenter: parent.verticalCenter
                                        anchors.leftMargin: 12; anchors.rightMargin: 12; spacing: 6

                                        Rectangle {
                                            height: 32; width: backR.implicitWidth + 18; radius: root.r(16); color: root.glass(root.cBg, 0.7)
                                            RowLayout {
                                                id: backR; anchors.centerIn: parent; spacing: 6
                                                Text { text: "\uf053"; color: root.cText; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: root.fs(10) }
                                                Text { text: "Packs"; color: root.cText; font.family: root.fontUi; font.pixelSize: root.fs(12); font.bold: true }
                                            }
                                            MouseArea { anchors.fill: parent; onClicked: root.widgetFolder = "" }
                                        }

                                        Repeater {
                                            model: [
                                                { id: "battery", label: "Battery" },
                                                { id: "photo", label: "Images" },
                                                { id: "screentime", label: "Screen Time" },
                                                { id: "calendar", label: "Calendar" },
                                                { id: "today", label: "Today" },
                                                { id: "reminders", label: "Reminders" },
                                                { id: "activity", label: "Activity" },
                                                { id: "analog", label: "Clock" },
                                                { id: "dualclock", label: "Dual Clock" },
                                                { id: "games", label: "Games" },
                                                { id: "music", label: "Music" },
                                                { id: "Weather", label: "Weather" },
                                                { id: "Calculator", label: "Calculator" },
                                                { id: "Telemetry", label: "Telemetry" },
                                                { id: "GitHub", label: "GitHub" },
                                                { id: "Skills", label: "Skills" }
                                            ]
                                            delegate: Rectangle {
                                                required property var modelData
                                                height: 32; width: tLbl.implicitWidth + 20; radius: root.r(16)
                                                readonly property bool act: root.widgetSubType === modelData.id
                                                color: act ? root.accent : root.glass(root.cBg, 0.5)
                                                Text { id: tLbl; anchors.centerIn: parent; text: modelData.label; color: act ? root.onAccent : root.cText; font.family: root.fontUi; font.pixelSize: root.fs(11); font.bold: act }
                                                MouseArea { anchors.fill: parent; onClicked: root.widgetSubType = modelData.id }
                                            }
                                        }

                                        Rectangle {
                                            height: 32; width: cntLbl.implicitWidth + 20; radius: root.r(16)
                                            color: root.glass(root.accent, 0.14)
                                            Text { id: cntLbl; anchors.centerIn: parent; text: "On desktop: " + root.activeWidgets.length; color: root.accent; font.family: root.fontUi; font.pixelSize: root.fs(11); font.bold: true }
                                        }
                                    }
                                }

                                Flickable {
                                    Layout.fillWidth: true; Layout.fillHeight: true
                                    contentHeight: galCol.implicitHeight; clip: true

                                    ColumnLayout {
                                        id: galCol; width: parent.width; spacing: 12

                                        ColumnLayout {
                                            visible: root.widgetSubType === "battery"
                                            Layout.fillWidth: true; spacing: 12
                                            RowLayout {
                                                Layout.fillWidth: true; spacing: 12
                                                Rectangle {
                                                    Layout.fillWidth: true; Layout.preferredHeight: 136; radius: root.r(26); color: root.glass(root.cSurface, 0.55)
                                                    ColumnLayout {
                                                        anchors.centerIn: parent; spacing: 8
                                                        BatteryCirclesWidget { Layout.alignment: Qt.AlignHCenter; devices: root.widgetDevices; sizeMode: "2x1"; styleMode: root.wStyle; surfaceOpacity: root.wOpacity; cellSize: 52; cellGap: 10 }
                                                        Text { Layout.alignment: Qt.AlignHCenter; text: "+ Add 2X1"; color: root.accent; font.family: root.fontUi; font.pixelSize: root.fs(12); font.bold: true }
                                                    }
                                                    MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("battery", "2x1") }
                                                }
                                                Rectangle {
                                                    Layout.fillWidth: true; Layout.preferredHeight: 190; radius: root.r(26); color: root.glass(root.cSurface, 0.55)
                                                    ColumnLayout {
                                                        anchors.centerIn: parent; spacing: 8
                                                        BatteryCirclesWidget { Layout.alignment: Qt.AlignHCenter; devices: root.widgetDevices; sizeMode: "2x2"; styleMode: root.wStyle; surfaceOpacity: root.wOpacity; cellSize: 52; cellGap: 10 }
                                                        Text { Layout.alignment: Qt.AlignHCenter; text: "+ Add 2X2"; color: root.accent; font.family: root.fontUi; font.pixelSize: root.fs(12); font.bold: true }
                                                    }
                                                    MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("battery", "2x2") }
                                                }
                                            }
                                            Rectangle {
                                                Layout.fillWidth: true; Layout.preferredHeight: 128; radius: root.r(26); color: root.glass(root.cSurface, 0.55)
                                                ColumnLayout {
                                                    anchors.centerIn: parent; spacing: 8
                                                    BatteryCirclesWidget { Layout.alignment: Qt.AlignHCenter; devices: root.widgetDevices; sizeMode: "4x1"; styleMode: root.wStyle; surfaceOpacity: root.wOpacity; cellSize: 52; cellGap: 12 }
                                                    Text { Layout.alignment: Qt.AlignHCenter; text: "+ Add 4X1"; color: root.accent; font.family: root.fontUi; font.pixelSize: root.fs(12); font.bold: true }
                                                }
                                                MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("battery", "4x1") }
                                            }
                                            Rectangle {
                                                Layout.fillWidth: true; Layout.preferredHeight: 190; radius: root.r(26); color: root.glass(root.cSurface, 0.55)
                                                ColumnLayout {
                                                    anchors.centerIn: parent; spacing: 8
                                                    BatteryCirclesWidget { Layout.alignment: Qt.AlignHCenter; devices: root.widgetDevices; sizeMode: "4x2"; styleMode: root.wStyle; surfaceOpacity: root.wOpacity; cellSize: 52; cellGap: 12 }
                                                    Text { Layout.alignment: Qt.AlignHCenter; text: "+ Add 4X2"; color: root.accent; font.family: root.fontUi; font.pixelSize: root.fs(12); font.bold: true }
                                                }
                                                MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("battery", "4x2") }
                                            }
                                            GridLayout {
                                                Layout.fillWidth: true; columns: 2; columnSpacing: 12; rowSpacing: 12
                                                Repeater {
                                                    model: [
                                                        { v: "dev_info", name: "Device Info 2x2", sc: 0.78 },
                                                        { v: "bat_prog", name: "Battery Progress 2x2", sc: 0.78 },
                                                        { v: "bat_cells", name: "Battery Cells 2x2", sc: 0.78 },
                                                        { v: "bat_matrix", name: "Battery Matrix 2x2", sc: 0.78 },
                                                        { v: "bat_bar", name: "Battery Bar 2x1", sc: 0.85 },
                                                        { v: "bat_oval", name: "Battery Oval 2x1", sc: 0.85 },
                                                        { v: "bat_oval2", name: "Battery Oval 2 (2x1)", sc: 0.85 },
                                                        { v: "bat_oval3", name: "Battery Oval 3 (2x1)", sc: 0.85 },
                                                        { v: "bat_oval4", name: "Battery Oval 4 (2x1)", sc: 0.85 },
                                                        { v: "bat_horiz", name: "Battery Horizontal", sc: 0.85 },
                                                        { v: "bat_vert", name: "Battery Vertical", sc: 0.78 }
                                                    ]
                                                    delegate: Rectangle {
                                                        required property var modelData
                                                        Layout.fillWidth: true; Layout.preferredHeight: 190; radius: root.r(26); color: root.glass(root.cSurface, 0.55)
                                                        ColumnLayout {
                                                            anchors.centerIn: parent; spacing: 6
                                                            BatteryPackWidget { Layout.alignment: Qt.AlignHCenter; variant: modelData.v; styleMode: root.wStyle; devices: root.widgetDevices; scale: modelData.sc }
                                                            Text { Layout.alignment: Qt.AlignHCenter; text: "+ " + modelData.name; color: root.accent; font.family: root.fontUi; font.pixelSize: root.fs(11); font.bold: true }
                                                        }
                                                        MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("batpack", modelData.v) }
                                                    }
                                                }
                                            }
                                            Repeater {
                                                model: [
                                                    { v: "dev_info_wide_c", name: "Device Info Wide (Circles) 4x2" },
                                                    { v: "dev_info_wide_b", name: "Device Info Wide (Bars) 4x2" },
                                                    { v: "bat_info_bar", name: "Battery Info Bar 4x1" },
                                                    { v: "bat_dev_name", name: "Battery With Device Name 4x2" }
                                                ]
                                                delegate: Rectangle {
                                                    required property var modelData
                                                    Layout.fillWidth: true; Layout.preferredHeight: 190; radius: root.r(26); color: root.glass(root.cSurface, 0.55)
                                                    ColumnLayout {
                                                        anchors.centerIn: parent; spacing: 6
                                                        BatteryPackWidget { Layout.alignment: Qt.AlignHCenter; variant: modelData.v; styleMode: root.wStyle; devices: root.widgetDevices; scale: 0.82 }
                                                        Text { Layout.alignment: Qt.AlignHCenter; text: "+ " + modelData.name; color: root.accent; font.family: root.fontUi; font.pixelSize: root.fs(12); font.bold: true }
                                                    }
                                                    MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("batpack", modelData.v) }
                                                }
                                            }
                                        }

                                        ColumnLayout {
                                            visible: root.widgetSubType === "photo"
                                            Layout.fillWidth: true; spacing: 12
                                            RowLayout {
                                                Layout.fillWidth: true; spacing: 12
                                                Rectangle {
                                                    Layout.fillWidth: true; Layout.preferredHeight: 140; radius: root.r(26); color: root.glass(root.cSurface, 0.55)
                                                    ColumnLayout {
                                                        anchors.centerIn: parent; spacing: 8
                                                        PhotoWidget { Layout.alignment: Qt.AlignHCenter; sizeMode: "2x1"; styleMode: root.wStyle; surfaceOpacity: root.wOpacity; previewMode: true; scale: 0.85 }
                                                        Text { Layout.alignment: Qt.AlignHCenter; text: "+ Add 2X1"; color: root.accent; font.family: root.fontUi; font.pixelSize: root.fs(12); font.bold: true }
                                                    }
                                                    MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("photo", "2x1") }
                                                }
                                                Rectangle {
                                                    Layout.fillWidth: true; Layout.preferredHeight: 200; radius: root.r(26); color: root.glass(root.cSurface, 0.55)
                                                    ColumnLayout {
                                                        anchors.centerIn: parent; spacing: 8
                                                        PhotoWidget { Layout.alignment: Qt.AlignHCenter; sizeMode: "2x2"; styleMode: root.wStyle; surfaceOpacity: root.wOpacity; previewMode: true; scale: 0.78 }
                                                        Text { Layout.alignment: Qt.AlignHCenter; text: "+ Add 2X2 (Square)"; color: root.accent; font.family: root.fontUi; font.pixelSize: root.fs(12); font.bold: true }
                                                    }
                                                    MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("photo", "2x2") }
                                                }
                                            }
                                            Rectangle {
                                                Layout.fillWidth: true; Layout.preferredHeight: 205; radius: root.r(26); color: root.glass(root.cSurface, 0.55)
                                                ColumnLayout {
                                                    anchors.centerIn: parent; spacing: 8
                                                    PhotoWidget { Layout.alignment: Qt.AlignHCenter; sizeMode: "4x2"; styleMode: root.wStyle; surfaceOpacity: root.wOpacity; previewMode: true; scale: 0.82 }
                                                    Text { Layout.alignment: Qt.AlignHCenter; text: "+ Add 4X2"; color: root.accent; font.family: root.fontUi; font.pixelSize: root.fs(12); font.bold: true }
                                                }
                                                MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("photo", "4x2") }
                                            }
                                        }

                                        ColumnLayout {
                                            visible: root.widgetSubType === "screentime"
                                            Layout.fillWidth: true; spacing: 12
                                            RowLayout {
                                                Layout.fillWidth: true; spacing: 12
                                                Rectangle {
                                                    Layout.fillWidth: true; Layout.preferredHeight: 136; radius: root.r(26); color: root.glass(root.cSurface, 0.55)
                                                    ColumnLayout {
                                                        anchors.centerIn: parent; spacing: 6
                                                        ScreenTimeWidget { Layout.alignment: Qt.AlignHCenter; sizeMode: "2x1"; styleMode: root.wStyle; surfaceOpacity: root.wOpacity; scale: 0.85 }
                                                        Text { Layout.alignment: Qt.AlignHCenter; text: "+ Add 2X1"; color: root.accent; font.family: root.fontUi; font.pixelSize: root.fs(12); font.bold: true }
                                                    }
                                                    MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("screentime", "2x1") }
                                                }
                                                Rectangle {
                                                    Layout.fillWidth: true; Layout.preferredHeight: 200; radius: root.r(26); color: root.glass(root.cSurface, 0.55)
                                                    ColumnLayout {
                                                        anchors.centerIn: parent; spacing: 6
                                                        ScreenTimeWidget { Layout.alignment: Qt.AlignHCenter; sizeMode: "2x2"; styleMode: root.wStyle; surfaceOpacity: root.wOpacity; scale: 0.78 }
                                                        Text { Layout.alignment: Qt.AlignHCenter; text: "+ Add 2X2"; color: root.accent; font.family: root.fontUi; font.pixelSize: root.fs(12); font.bold: true }
                                                    }
                                                    MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("screentime", "2x2") }
                                                }
                                            }
                                            Rectangle {
                                                Layout.fillWidth: true; Layout.preferredHeight: 136; radius: root.r(26); color: root.glass(root.cSurface, 0.55)
                                                ColumnLayout {
                                                    anchors.centerIn: parent; spacing: 6
                                                    ScreenTimeWidget { Layout.alignment: Qt.AlignHCenter; sizeMode: "4x1"; styleMode: root.wStyle; surfaceOpacity: root.wOpacity; scale: 0.85 }
                                                    Text { Layout.alignment: Qt.AlignHCenter; text: "+ Add 4X1"; color: root.accent; font.family: root.fontUi; font.pixelSize: root.fs(12); font.bold: true }
                                                }
                                                MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("screentime", "4x1") }
                                            }
                                            Rectangle {
                                                Layout.fillWidth: true; Layout.preferredHeight: 205; radius: root.r(26); color: root.glass(root.cSurface, 0.55)
                                                ColumnLayout {
                                                    anchors.centerIn: parent; spacing: 6
                                                    ScreenTimeWidget { Layout.alignment: Qt.AlignHCenter; sizeMode: "4x2"; styleMode: root.wStyle; surfaceOpacity: root.wOpacity; scale: 0.82 }
                                                    Text { Layout.alignment: Qt.AlignHCenter; text: "+ Add 4X2"; color: root.accent; font.family: root.fontUi; font.pixelSize: root.fs(12); font.bold: true }
                                                }
                                                MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("screentime", "4x2") }
                                            }
                                            GridLayout {
                                                Layout.fillWidth: true; columns: 2; columnSpacing: 12; rowSpacing: 12
                                                Repeater {
                                                    model: [
                                                        { v: "st_bar", lbl: "Screen Time Bar 2x2", sc: 0.78 },
                                                        { v: "st_ring", lbl: "Screen Time Ring 2x2", sc: 0.78 },
                                                        { v: "st_oval", lbl: "Screen Time Oval 2x1", sc: 0.85 },
                                                        { v: "st_oval_2", lbl: "Screen Time Oval 2 (2x1)", sc: 0.85 }
                                                    ]
                                                    delegate: Rectangle {
                                                        required property var modelData
                                                        Layout.fillWidth: true; Layout.preferredHeight: 195; radius: root.r(26); color: root.glass(root.cSurface, 0.55)
                                                        ColumnLayout {
                                                            anchors.centerIn: parent; spacing: 6
                                                            ScreenTimePackWidget { Layout.alignment: Qt.AlignHCenter; variant: modelData.v; styleMode: root.wStyle; scale: modelData.sc }
                                                            Text { Layout.alignment: Qt.AlignHCenter; text: "+ " + modelData.lbl; color: root.accent; font.family: root.fontUi; font.pixelSize: root.fs(11); font.bold: true }
                                                        }
                                                        MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("stpack", modelData.v) }
                                                    }
                                                }
                                            }
                                        }

                                                                                
                                        ColumnLayout {
                                            visible: root.widgetSubType === "games"; Layout.fillWidth: true; spacing: 12
                                            GridLayout {
                                                Layout.fillWidth: true; columns: 2; columnSpacing: 12; rowSpacing: 12
                                                Repeater {
                                                    model: [
                                                        { v: "ttt_ai", lbl: "Tic Tac Toe (AI) 2x2", sc: 0.78 },
                                                        { v: "ttt_2p", lbl: "Tic Tac Toe (2P) 2x2", sc: 0.78 },
                                                        { v: "dino", lbl: "Dino Game 2x2", sc: 0.78 },
                                                        { v: "truth_dare", lbl: "Truth & Dare 2x2", sc: 0.78 },
                                                        { v: "dice_2x2", lbl: "Dice 2x2", sc: 0.78 },
                                                        { v: "dice_1x1", lbl: "Dice Small 1x1", sc: 1.0 }
                                                    ]
                                                    delegate: Rectangle {
                                                        required property var modelData
                                                        Layout.fillWidth: true; Layout.preferredHeight: 195; radius: root.r(26); color: root.glass(root.cSurface, 0.55)
                                                        ColumnLayout {
                                                            anchors.centerIn: parent; spacing: 6
                                                            GamesPackWidget { Layout.alignment: Qt.AlignHCenter; variant: modelData.v; styleMode: root.wStyle; scale: modelData.sc }
                                                            Text { Layout.alignment: Qt.AlignHCenter; text: "+ " + modelData.lbl; color: root.accent; font.family: root.fontUi; font.pixelSize: root.fs(11); font.bold: true }
                                                        }
                                                        MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("gamespack", modelData.v) }
                                                    }
                                                }
                                            }
                                        }

                                        ColumnLayout {
                                            visible: root.widgetSubType === "music"; Layout.fillWidth: true; spacing: 12
                                            GridLayout {
                                                Layout.fillWidth: true; columns: 2; columnSpacing: 12; rowSpacing: 12
                                                Repeater {
                                                    model: [
                                                        { v: "music_player", lbl: "Music Player 2x2" },
                                                        { v: "music_compact", lbl: "Music Compact 2x2" },
                                                        { v: "music_simple", lbl: "Music Simple 2x2" },
                                                        { v: "music_disk", lbl: "Music Disk 2x2" }
                                                    ]
                                                    delegate: Rectangle {
                                                        required property var modelData
                                                        Layout.fillWidth: true; Layout.preferredHeight: 195; radius: root.r(26); color: root.glass(root.cSurface, 0.55)
                                                        ColumnLayout {
                                                            anchors.centerIn: parent; spacing: 6
                                                            MusicPackWidget { Layout.alignment: Qt.AlignHCenter; variant: modelData.v; styleMode: root.wStyle; previewMode: true; scale: 0.78 }
                                                            Text { Layout.alignment: Qt.AlignHCenter; text: "+ " + modelData.lbl; color: root.accent; font.family: root.fontUi; font.pixelSize: root.fs(11); font.bold: true }
                                                        }
                                                        MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("musicpack", modelData.v) }
                                                    }
                                                }
                                            }
                                            Repeater {
                                                model: [
                                                    { v: "music_large_2", lbl: "Music Large 2 (4x2)" },
                                                    { v: "music_bar_2", lbl: "Music Bar 2 (4x2)" },
                                                    { v: "music_large", lbl: "Music Large 4x2" },
                                                    { v: "music_bar", lbl: "Music Bar 4x2" }
                                                ]
                                                delegate: Rectangle {
                                                    required property var modelData
                                                    Layout.fillWidth: true; Layout.preferredHeight: 195; radius: root.r(26); color: root.glass(root.cSurface, 0.55)
                                                    ColumnLayout {
                                                        anchors.centerIn: parent; spacing: 6
                                                        MusicPackWidget { Layout.alignment: Qt.AlignHCenter; variant: modelData.v; styleMode: root.wStyle; previewMode: true; scale: 0.82 }
                                                        Text { Layout.alignment: Qt.AlignHCenter; text: "+ " + modelData.lbl; color: root.accent; font.family: root.fontUi; font.pixelSize: root.fs(12); font.bold: true }
                                                    }
                                                    MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("musicpack", modelData.v) }
                                                }
                                            }
                                        }

                                        
                                        // WEATHER PACK
                                        ColumnLayout {
                                            visible: root.widgetSubType === "Weather"; Layout.fillWidth: true; spacing: 14
                                            GridLayout {
                                                Layout.fillWidth: true; columns: 2; columnSpacing: 14; rowSpacing: 14
                                                Repeater {
                                                    model: [
                                                        { v: "w_location", lbl: "Weather Location 2x2", sc: 0.78 },
                                                        { v: "w_forecast", lbl: "Weather Forecast 2x2", sc: 0.78 },
                                                        { v: "w_aqi", lbl: "Air Quality 2x2", sc: 0.78 },
                                                        { v: "w_uv", lbl: "UV Index 2x2", sc: 0.78 },
                                                        { v: "w_humidity", lbl: "Humidity 2x2", sc: 0.78 },
                                                        { v: "w_visibility", lbl: "Visibility 2x2", sc: 0.78 },
                                                        { v: "w_wind", lbl: "Wind Speed 2x2", sc: 0.78 },
                                                        { v: "w_sun_dual", lbl: "Sunset/SunRise 2x2", sc: 0.78 },
                                                        { v: "w_moon_2x2", lbl: "Moonphase 2x2", sc: 0.78 },
                                                        { v: "w_moon_1x1", lbl: "Moonphase 1x1", sc: 0.95 },
                                                        { v: "w_oval", lbl: "Weather Oval 2x1", sc: 0.9 },
                                                        { v: "w_sunrise", lbl: "SunRise 2x1", sc: 0.9 },
                                                        { v: "w_sunset", lbl: "Sunset 2x1", sc: 0.9 },
                                                        { v: "w_moonrise", lbl: "Moonrise 2x1", sc: 0.9 },
                                                        { v: "w_moonset", lbl: "Moonset 2x1", sc: 0.9 }
                                                    ]
                                                    delegate: Rectangle {
                                                        required property var modelData
                                                        Layout.fillWidth: true; Layout.preferredHeight: 195; radius: root.r(26); color: root.glass(root.cSurface, 0.55)
                                                        ColumnLayout {
                                                            anchors.centerIn: parent; spacing: 6
                                                            WeatherPackWidget { Layout.alignment: Qt.AlignHCenter; variant: modelData.v; styleMode: root.wStyle; previewMode: true; scale: modelData.sc }
                                                            Text { Layout.alignment: Qt.AlignHCenter; text: "+ " + modelData.lbl; color: root.accent; font.family: root.fontUi; font.pixelSize: root.fs(11); font.bold: true }
                                                        }
                                                        MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("weatherpack", modelData.v) }
                                                    }
                                                }
                                            }
                                            Repeater {
                                                model: [
                                                    { v: "w_long", lbl: "Weather Long 4x2" },
                                                    { v: "w_large", lbl: "Weather Large 4x2" },
                                                    { v: "w_large_detail", lbl: "Weather Large Detail 4x2" },
                                                    { v: "w_moon_dual", lbl: "Moonset/MoonRise 4x2" }
                                                ]
                                                delegate: Rectangle {
                                                    required property var modelData
                                                    Layout.fillWidth: true; Layout.preferredHeight: 195; radius: root.r(26); color: root.glass(root.cSurface, 0.55)
                                                    ColumnLayout {
                                                        anchors.centerIn: parent; spacing: 6
                                                        WeatherPackWidget { Layout.alignment: Qt.AlignHCenter; variant: modelData.v; styleMode: root.wStyle; previewMode: true; scale: 0.82 }
                                                        Text { Layout.alignment: Qt.AlignHCenter; text: "+ " + modelData.lbl; color: root.accent; font.family: root.fontUi; font.pixelSize: root.fs(12); font.bold: true }
                                                    }
                                                    MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("weatherpack", modelData.v) }
                                                }
                                            }
                                        }

                                        // CALCULATOR PACK
                                        ColumnLayout {
                                            visible: root.widgetSubType === "Calculator"; Layout.fillWidth: true; spacing: 14
                                            Rectangle {
                                                Layout.fillWidth: true; Layout.preferredHeight: 280; radius: root.r(26); color: root.glass(root.cSurface, 0.55)
                                                ColumnLayout {
                                                    anchors.centerIn: parent; spacing: 8
                                                    CalculatorPackWidget { Layout.alignment: Qt.AlignHCenter; variant: "calc_1"; styleMode: root.wStyle; previewMode: true; scale: 0.68 }
                                                    Text { Layout.alignment: Qt.AlignHCenter; text: "+ Calculator 1 (3x2)"; color: root.accent; font.family: root.fontUi; font.pixelSize: root.fs(12); font.bold: true }
                                                }
                                                MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("calcpack", "calc_1") }
                                            }
                                            Rectangle {
                                                Layout.fillWidth: true; Layout.preferredHeight: 195; radius: root.r(26); color: root.glass(root.cSurface, 0.55)
                                                ColumnLayout {
                                                    anchors.centerIn: parent; spacing: 6
                                                    CalculatorPackWidget { Layout.alignment: Qt.AlignHCenter; variant: "calc_2"; styleMode: root.wStyle; previewMode: true; scale: 0.82 }
                                                    Text { Layout.alignment: Qt.AlignHCenter; text: "+ Calculator 2 (4x2)"; color: root.accent; font.family: root.fontUi; font.pixelSize: root.fs(12); font.bold: true }
                                                }
                                                MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("calcpack", "calc_2") }
                                            }
                                        }

                                        // TELEMETRY & COUNTERS PACK
                                        ColumnLayout {
                                            visible: root.widgetSubType === "Telemetry"; Layout.fillWidth: true; spacing: 14
                                            GridLayout {
                                                Layout.fillWidth: true; columns: 2; columnSpacing: 14; rowSpacing: 14
                                                Repeater {
                                                    model: [
                                                        { v: "tel_mem_1x1", lbl: "Memory Small 1x1", sc: 0.95 },
                                                        { v: "tel_disk_1x1", lbl: "Storage Small 1x1", sc: 0.95 },
                                                        { v: "tel_mem_2x1", lbl: "Memory 1 (2x1)", sc: 0.9 },
                                                        { v: "tel_disk_2x1", lbl: "Storage 1 (2x1)", sc: 0.9 },
                                                        { v: "tel_dual_2x1", lbl: "Memory/Storage 2x1", sc: 0.9 },
                                                        { v: "tel_cpu_1x1", lbl: "CPU Small 1x1", sc: 0.95 },
                                                        { v: "tel_gpu_1x1", lbl: "GPU Small 1x1", sc: 0.95 },
                                                        { v: "tel_cpu_2x1", lbl: "CPU 1 (2x1)", sc: 0.9 },
                                                        { v: "tel_gpu_2x1", lbl: "GPU 1 (2x1)", sc: 0.9 },
                                                        { v: "cnt_square", lbl: "Tap Counter Square 2x2", sc: 0.78 },
                                                        { v: "cnt_oval_2", lbl: "Tap Counter Oval 2 (2x1)", sc: 0.9 },
                                                        { v: "cnt_vert", lbl: "Tap Counter Vertical 1x2", sc: 0.78 },
                                                        { v: "cnt_oval", lbl: "Tap Counter Oval 2x1", sc: 0.9 },
                                                        { v: "cnt_dark", lbl: "Tap Counter 2x2", sc: 0.78 },
                                                        { v: "age_tracker", lbl: "Age Tracker 2x2", sc: 0.78 }
                                                    ]
                                                    delegate: Rectangle {
                                                        required property var modelData
                                                        Layout.fillWidth: true; Layout.preferredHeight: 195; radius: root.r(26); color: root.glass(root.cSurface, 0.55)
                                                        ColumnLayout {
                                                            anchors.centerIn: parent; spacing: 6
                                                            TelemetryPackWidget { Layout.alignment: Qt.AlignHCenter; variant: modelData.v; styleMode: root.wStyle; previewMode: true; scale: modelData.sc }
                                                            Text { Layout.alignment: Qt.AlignHCenter; text: "+ " + modelData.lbl; color: root.accent; font.family: root.fontUi; font.pixelSize: root.fs(11); font.bold: true }
                                                        }
                                                        MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("telpack", modelData.v) }
                                                    }
                                                }
                                            }
                                        }

                                        
                                        // GITHUB PACK
                                        ColumnLayout {
                                            visible: root.widgetSubType === "GitHub"; Layout.fillWidth: true; spacing: 14
                                            Rectangle {
                                                Layout.fillWidth: true; Layout.preferredHeight: 54; radius: root.r(18); color: root.glass(root.cSurface, 0.7)
                                                RowLayout {
                                                    anchors.fill: parent; anchors.margins: 10; spacing: 10
                                                    Text { text: "GitHub:"; color: root.cText; font.family: root.fontUi; font.pixelSize: root.fs(12); font.bold: true }
                                                    Rectangle {
                                                        Layout.fillWidth: true; Layout.fillHeight: true; radius: root.r(12); color: root.glass(root.cBg, 0.7)
                                                        TextInput {
                                                            id: ghIn; anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12
                                                            verticalAlignment: TextInput.AlignVCenter; color: root.cText; font.family: root.fontUi; font.pixelSize: root.fs(12); clip: true
                                                            onTextChanged: root.ghUserInput = text
                                                            Text { visible: ghIn.text === ""; anchors.verticalCenter: parent.verticalCenter; text: "Enter GitHub username..."; color: root.cTextDim; opacity: 0.6; font.pixelSize: root.fs(12) }
                                                        }
                                                    }
                                                    Rectangle {
                                                        width: 88; Layout.fillHeight: true; radius: root.r(12); color: root.accent
                                                        Text { anchors.centerIn: parent; text: "Connect"; color: root.onAccent; font.family: root.fontUi; font.pixelSize: root.fs(12); font.bold: true }
                                                        MouseArea {
                                                            anchors.fill: parent
                                                            onClicked: {
                                                                var u = ghIn.text.trim()
                                                                if (u !== "") {
                                                                    ghSaveProc.command = ["sh", "-c", "mkdir -p ~/.config/quickshell && printf '%s' '" + u + "' > ~/.config/quickshell/github_user.txt && rm -f /tmp/devx_gh_*.json"]
                                                                    ghSaveProc.running = true
                                                                    root.ghUserInput = u
                                                                }
                                                            }
                                                        }
                                                    }
                                                }
                                            }
                                            Repeater {
                                                model: [
                                                    { v: "gh_overview", lbl: "GitHub Overview 4x2" },
                                                    { v: "gh_heatmap", lbl: "GitHub Contributions 4x2" },
                                                    { v: "gh_streak", lbl: "GitHub Streak 4x2" },
                                                    { v: "gh_pinned", lbl: "GitHub Pinned Repos 4x2" }
                                                ]
                                                delegate: Rectangle {
                                                    required property var modelData
                                                    Layout.fillWidth: true; Layout.preferredHeight: 195; radius: root.r(26); color: root.glass(root.cSurface, 0.55)
                                                    ColumnLayout {
                                                        anchors.centerIn: parent; spacing: 6
                                                        GitHubPackWidget { Layout.alignment: Qt.AlignHCenter; variant: modelData.v; styleMode: root.wStyle; previewMode: root.ghUserInput === ""; usernameOverride: root.ghUserInput; scale: 0.82 }
                                                        Text { Layout.alignment: Qt.AlignHCenter; text: "+ " + modelData.lbl; color: root.accent; font.family: root.fontUi; font.pixelSize: root.fs(12); font.bold: true }
                                                    }
                                                    MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("githubpack", modelData.v) }
                                                }
                                            }
                                        }

                                        // SKILLS PACK (43 x 1x1)
                                        ColumnLayout {
                                            visible: root.widgetSubType === "Skills"; Layout.fillWidth: true; spacing: 14
                                            GridLayout {
                                                Layout.fillWidth: true; columns: 4; columnSpacing: 12; rowSpacing: 12
                                                Repeater {
                                                    model: [
                                                        { v: "sk_cpp", lbl: "C++" }, { v: "sk_python", lbl: "Python" }, { v: "sk_js", lbl: "JS" }, { v: "sk_html", lbl: "HTML5" },
                                                        { v: "sk_css", lbl: "CSS3" }, { v: "sk_tailwind", lbl: "Tailwind" }, { v: "sk_sqlite", lbl: "SQLite" }, { v: "sk_godot", lbl: "Godot" },
                                                        { v: "sk_arch", lbl: "Arch" }, { v: "sk_linux", lbl: "Linux" }, { v: "sk_nvim", lbl: "Neovim" }, { v: "sk_git", lbl: "Git" },
                                                        { v: "sk_obsidian", lbl: "Obsidian" }, { v: "sk_ts", lbl: "TypeScript" }, { v: "sk_rust", lbl: "Rust" }, { v: "sk_go", lbl: "Go" },
                                                        { v: "sk_c", lbl: "C" }, { v: "sk_qt", lbl: "Qt/QML" }, { v: "sk_bash", lbl: "Bash" }, { v: "sk_react", lbl: "React" },
                                                        { v: "sk_next", lbl: "Next.js" }, { v: "sk_vue", lbl: "Vue" }, { v: "sk_node", lbl: "Node.js" }, { v: "sk_docker", lbl: "Docker" },
                                                        { v: "sk_k8s", lbl: "K8s" }, { v: "sk_pg", lbl: "Postgres" }, { v: "sk_redis", lbl: "Redis" }, { v: "sk_hypr", lbl: "Hyprland" },
                                                        { v: "sk_wayland", lbl: "Wayland" }, { v: "sk_cmake", lbl: "CMake" }, { v: "sk_llvm", lbl: "LLVM" }, { v: "sk_verilog", lbl: "Verilog" },
                                                        { v: "sk_matlab", lbl: "MATLAB" }, { v: "sk_pytorch", lbl: "PyTorch" }, { v: "sk_tf", lbl: "TF" }, { v: "sk_vite", lbl: "Vite" },
                                                        { v: "sk_svelte", lbl: "Svelte" }, { v: "sk_graphql", lbl: "GraphQL" }, { v: "sk_nginx", lbl: "Nginx" }, { v: "sk_figma", lbl: "Figma" },
                                                        { v: "sk_blender", lbl: "Blender" }, { v: "sk_vscode", lbl: "VSCode" }, { v: "sk_gh", lbl: "GitHub" }
                                                    ]
                                                    delegate: Rectangle {
                                                        required property var modelData
                                                        Layout.fillWidth: true; Layout.preferredHeight: 132; radius: root.r(22); color: root.glass(root.cSurface, 0.55)
                                                        ColumnLayout {
                                                            anchors.centerIn: parent; spacing: 6
                                                            SkillsPackWidget { Layout.alignment: Qt.AlignHCenter; variant: modelData.v; styleMode: root.wStyle; previewMode: true; scale: 0.9 }
                                                            Text { Layout.alignment: Qt.AlignHCenter; text: "+ " + modelData.lbl; color: root.accent; font.family: root.fontUi; font.pixelSize: root.fs(10); font.bold: true }
                                                        }
                                                        MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("skillspack", modelData.v) }
                                                    }
                                                }
                                            }
                                        }

                                        // 4) CALENDAR (все 20+ виджетов календаря)
                                        ColumnLayout {
                                            visible: root.widgetSubType === "calendar"
                                            Layout.fillWidth: true; spacing: 12

                                            GridLayout {
                                                Layout.fillWidth: true; columns: 2; columnSpacing: 12; rowSpacing: 12
                                                Repeater {
                                                    model: [
                                                        { id: "month_2x2", name: "Month 2x2", wtype: "month", wsize: "2x2", sc: 0.78 },
                                                        { id: "date_big", name: "Date Big 2x2", wtype: "calpack", wsize: "date_big", sc: 0.78 },
                                                        { id: "date_time_box", name: "Date Time Box 2x2", wtype: "calpack", wsize: "date_time_box", sc: 0.78 },
                                                        { id: "date_time_block", name: "Date Time Block 2x2", wtype: "calpack", wsize: "date_time_block", sc: 0.78 },
                                                        { id: "date_dot_2", name: "Date Dot Matrix 2x2", wtype: "calpack", wsize: "date_dot_2", sc: 0.78 },
                                                        { id: "day_stack", name: "Day Stack 2x2", wtype: "calpack", wsize: "day_stack", sc: 0.78 },
                                                        { id: "cal_day", name: "Calendar Day 2x2", wtype: "calpack", wsize: "cal_day", sc: 0.78 },
                                                        { id: "date_slash", name: "Date Slash 2x2", wtype: "calpack", wsize: "date_slash", sc: 0.78 },
                                                        { id: "flip_date", name: "Flip Date 2x2", wtype: "calpack", wsize: "flip_date", sc: 0.78 },
                                                        { id: "day_prog", name: "Day Progress 2x2", wtype: "calpack", wsize: "day_prog", sc: 0.78 },
                                                        { id: "month_prog", name: "Month Progress 2x2", wtype: "calpack", wsize: "month_prog", sc: 0.78 },
                                                        { id: "year_prog", name: "Year Progress 2x2", wtype: "calpack", wsize: "year_prog", sc: 0.78 },
                                                        { id: "cal_mini", name: "Calendar Mini 1x1", wtype: "calpack", wsize: "cal_mini", sc: 1.0 },
                                                        { id: "day_oval", name: "Day Oval 2x1", wtype: "calpack", wsize: "day_oval", sc: 0.85 },
                                                        { id: "date_oval", name: "Date Oval 2x1", wtype: "calpack", wsize: "date_oval", sc: 0.85 },
                                                        { id: "date_oval_2", name: "Date Oval 2 (2x1)", wtype: "calpack", wsize: "date_oval_2", sc: 0.85 }
                                                    ]
                                                    delegate: Rectangle {
                                                        required property var modelData
                                                        Layout.fillWidth: true; Layout.preferredHeight: 195; radius: root.r(26); color: root.glass(root.cSurface, 0.55)
                                                        ColumnLayout {
                                                            anchors.centerIn: parent; spacing: 6
                                                            MonthCalendarWidget { visible: modelData.wtype === "month"; Layout.alignment: Qt.AlignHCenter; sizeMode: "2x2"; styleMode: root.wStyle; surfaceOpacity: root.wOpacity; scale: modelData.sc }
                                                            CalendarPackWidget { visible: modelData.wtype === "calpack"; Layout.alignment: Qt.AlignHCenter; variant: modelData.wsize; styleMode: root.wStyle; surfaceOpacity: root.wOpacity; scale: modelData.sc }
                                                            Text { Layout.alignment: Qt.AlignHCenter; text: "+ " + modelData.name; color: root.accent; font.family: root.fontUi; font.pixelSize: root.fs(11); font.bold: true }
                                                        }
                                                        MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop(modelData.wtype, modelData.wsize) }
                                                    }
                                                }
                                            }

                                            // Широкие 4x2 календарные виджеты
                                            Repeater {
                                                model: [
                                                    { id: "two_cal", name: "Two Calendars 4x2", wtype: "month", wsize: "4x2" },
                                                    { id: "five_days", name: "5 Days Calendar 4x2", wtype: "calpack", wsize: "five_days" },
                                                    { id: "cal_month", name: "Calendar Month 4x2", wtype: "calpack", wsize: "cal_month" },
                                                    { id: "event_cal", name: "Event Calendar 4x2", wtype: "calpack", wsize: "event_cal" },
                                                    { id: "cal_large", name: "Calendar Large 4x2", wtype: "calpack", wsize: "cal_large" },
                                                    { id: "cal_bar", name: "Calendar Bar 4x2", wtype: "calpack", wsize: "cal_bar" },
                                                    { id: "cal_bar_2", name: "Calendar Bar 2 (4x2)", wtype: "calpack", wsize: "cal_bar_2" }
                                                ]
                                                delegate: Rectangle {
                                                    required property var modelData
                                                    Layout.fillWidth: true; Layout.preferredHeight: 195; radius: root.r(26); color: root.glass(root.cSurface, 0.55)
                                                    ColumnLayout {
                                                        anchors.centerIn: parent; spacing: 6
                                                        MonthCalendarWidget { visible: modelData.wtype === "month"; Layout.alignment: Qt.AlignHCenter; sizeMode: "4x2"; styleMode: root.wStyle; surfaceOpacity: root.wOpacity; scale: 0.82 }
                                                        CalendarPackWidget { visible: modelData.wtype === "calpack"; Layout.alignment: Qt.AlignHCenter; variant: modelData.wsize; styleMode: root.wStyle; surfaceOpacity: root.wOpacity; scale: 0.82 }
                                                        Text { Layout.alignment: Qt.AlignHCenter; text: "+ " + modelData.name; color: root.accent; font.family: root.fontUi; font.pixelSize: root.fs(12); font.bold: true }
                                                    }
                                                    MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop(modelData.wtype, modelData.wsize) }
                                                }
                                            }
                                        }


                                        // 5) TODAY (2x1, 2x2, 4x2)
                                        ColumnLayout {
                                            visible: root.widgetSubType === "today"
                                            Layout.fillWidth: true; spacing: 12
                                            RowLayout {
                                                Layout.fillWidth: true; spacing: 12
                                                Rectangle {
                                                    Layout.fillWidth: true; Layout.preferredHeight: 136; radius: root.r(26); color: root.glass(root.cSurface, 0.55)
                                                    ColumnLayout {
                                                        anchors.centerIn: parent; spacing: 6
                                                        TodayCalendarWidget { Layout.alignment: Qt.AlignHCenter; sizeMode: "2x1"; styleMode: root.wStyle; surfaceOpacity: root.wOpacity; scale: 0.85 }
                                                        Text { Layout.alignment: Qt.AlignHCenter; text: "+ Add 2X1"; color: root.accent; font.family: root.fontUi; font.pixelSize: root.fs(12); font.bold: true }
                                                    }
                                                    MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("today", "2x1") }
                                                }
                                                Rectangle {
                                                    Layout.fillWidth: true; Layout.preferredHeight: 200; radius: root.r(26); color: root.glass(root.cSurface, 0.55)
                                                    ColumnLayout {
                                                        anchors.centerIn: parent; spacing: 6
                                                        TodayCalendarWidget { Layout.alignment: Qt.AlignHCenter; sizeMode: "2x2"; styleMode: root.wStyle; surfaceOpacity: root.wOpacity; scale: 0.78 }
                                                        Text { Layout.alignment: Qt.AlignHCenter; text: "+ Add 2X2"; color: root.accent; font.family: root.fontUi; font.pixelSize: root.fs(12); font.bold: true }
                                                    }
                                                    MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("today", "2x2") }
                                                }
                                            }
                                            Rectangle {
                                                Layout.fillWidth: true; Layout.preferredHeight: 205; radius: root.r(26); color: root.glass(root.cSurface, 0.55)
                                                ColumnLayout {
                                                    anchors.centerIn: parent; spacing: 6
                                                    TodayCalendarWidget { Layout.alignment: Qt.AlignHCenter; sizeMode: "4x2"; styleMode: root.wStyle; surfaceOpacity: root.wOpacity; scale: 0.82 }
                                                    Text { Layout.alignment: Qt.AlignHCenter; text: "+ Add 4X2"; color: root.accent; font.family: root.fontUi; font.pixelSize: root.fs(12); font.bold: true }
                                                }
                                                MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("today", "4x2") }
                                            }
                                        }

                                        // 6) REMINDERS (2x1, 2x2, 4x2)
                                        ColumnLayout {
                                            visible: root.widgetSubType === "reminders"
                                            Layout.fillWidth: true; spacing: 12
                                            RowLayout {
                                                Layout.fillWidth: true; spacing: 12
                                                Rectangle {
                                                    Layout.fillWidth: true; Layout.preferredHeight: 136; radius: root.r(26); color: root.glass(root.cSurface, 0.55)
                                                    ColumnLayout {
                                                        anchors.centerIn: parent; spacing: 6
                                                        RemindersWidget { Layout.alignment: Qt.AlignHCenter; sizeMode: "2x1"; styleMode: root.wStyle; surfaceOpacity: root.wOpacity; scale: 0.85 }
                                                        Text { Layout.alignment: Qt.AlignHCenter; text: "+ Add 2X1"; color: root.accent; font.family: root.fontUi; font.pixelSize: root.fs(12); font.bold: true }
                                                    }
                                                    MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("reminders", "2x1") }
                                                }
                                                Rectangle {
                                                    Layout.fillWidth: true; Layout.preferredHeight: 200; radius: root.r(26); color: root.glass(root.cSurface, 0.55)
                                                    ColumnLayout {
                                                        anchors.centerIn: parent; spacing: 6
                                                        RemindersWidget { Layout.alignment: Qt.AlignHCenter; sizeMode: "2x2"; styleMode: root.wStyle; surfaceOpacity: root.wOpacity; scale: 0.78 }
                                                        Text { Layout.alignment: Qt.AlignHCenter; text: "+ Add 2X2"; color: root.accent; font.family: root.fontUi; font.pixelSize: root.fs(12); font.bold: true }
                                                    }
                                                    MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("reminders", "2x2") }
                                                }
                                            }
                                            Rectangle {
                                                Layout.fillWidth: true; Layout.preferredHeight: 205; radius: root.r(26); color: root.glass(root.cSurface, 0.55)
                                                ColumnLayout {
                                                    anchors.centerIn: parent; spacing: 6
                                                    RemindersWidget { Layout.alignment: Qt.AlignHCenter; sizeMode: "4x2"; styleMode: root.wStyle; surfaceOpacity: root.wOpacity; scale: 0.82 }
                                                    Text { Layout.alignment: Qt.AlignHCenter; text: "+ Add 4X2"; color: root.accent; font.family: root.fontUi; font.pixelSize: root.fs(12); font.bold: true }
                                                }
                                                MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("reminders", "4x2") }
                                            }
                                        }

                                        // 7) ACTIVITY (2x1, 2x2, 4x2)
                                        ColumnLayout {
                                            visible: root.widgetSubType === "activity"
                                            Layout.fillWidth: true; spacing: 12
                                            RowLayout {
                                                Layout.fillWidth: true; spacing: 12
                                                Rectangle {
                                                    Layout.fillWidth: true; Layout.preferredHeight: 136; radius: root.r(26); color: root.glass(root.cSurface, 0.55)
                                                    ColumnLayout {
                                                        anchors.centerIn: parent; spacing: 6
                                                        ActivityWidget { Layout.alignment: Qt.AlignHCenter; sizeMode: "2x1"; styleMode: root.wStyle; surfaceOpacity: root.wOpacity; scale: 0.85 }
                                                        Text { Layout.alignment: Qt.AlignHCenter; text: "+ Add 2X1"; color: root.accent; font.family: root.fontUi; font.pixelSize: root.fs(12); font.bold: true }
                                                    }
                                                    MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("activity", "2x1") }
                                                }
                                                Rectangle {
                                                    Layout.fillWidth: true; Layout.preferredHeight: 200; radius: root.r(26); color: root.glass(root.cSurface, 0.55)
                                                    ColumnLayout {
                                                        anchors.centerIn: parent; spacing: 6
                                                        ActivityWidget { Layout.alignment: Qt.AlignHCenter; sizeMode: "2x2"; styleMode: root.wStyle; surfaceOpacity: root.wOpacity; scale: 0.78 }
                                                        Text { Layout.alignment: Qt.AlignHCenter; text: "+ Add 2X2"; color: root.accent; font.family: root.fontUi; font.pixelSize: root.fs(12); font.bold: true }
                                                    }
                                                    MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("activity", "2x2") }
                                                }
                                            }
                                            Rectangle {
                                                Layout.fillWidth: true; Layout.preferredHeight: 205; radius: root.r(26); color: root.glass(root.cSurface, 0.55)
                                                ColumnLayout {
                                                    anchors.centerIn: parent; spacing: 6
                                                    ActivityWidget { Layout.alignment: Qt.AlignHCenter; sizeMode: "4x2"; styleMode: root.wStyle; surfaceOpacity: root.wOpacity; scale: 0.82 }
                                                    Text { Layout.alignment: Qt.AlignHCenter; text: "+ Add 4X2"; color: root.accent; font.family: root.fontUi; font.pixelSize: root.fs(12); font.bold: true }
                                                }
                                                MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("activity", "4x2") }
                                            }
                                        }

                                        // 8) ANALOG CLOCK (2x1, 2x2)
                                        ColumnLayout {
                                            visible: root.widgetSubType === "analog"
                                            Layout.fillWidth: true; spacing: 12
                                            RowLayout {
                                                Layout.fillWidth: true; spacing: 12
                                                Rectangle {
                                                    Layout.fillWidth: true; Layout.preferredHeight: 140; radius: root.r(26); color: root.glass(root.cSurface, 0.55)
                                                    ColumnLayout {
                                                        anchors.centerIn: parent; spacing: 6
                                                        AnalogClockWidget { Layout.alignment: Qt.AlignHCenter; sizeMode: "2x1"; styleMode: root.wStyle; surfaceOpacity: root.wOpacity; scale: 0.85 }
                                                        Text { Layout.alignment: Qt.AlignHCenter; text: "+ Add 2X1"; color: root.accent; font.family: root.fontUi; font.pixelSize: root.fs(12); font.bold: true }
                                                    }
                                                    MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("analog", "2x1") }
                                                }
                                                Rectangle {
                                                    Layout.fillWidth: true; Layout.preferredHeight: 200; radius: root.r(26); color: root.glass(root.cSurface, 0.55)
                                                    ColumnLayout {
                                                        anchors.centerIn: parent; spacing: 6
                                                        AnalogClockWidget { Layout.alignment: Qt.AlignHCenter; sizeMode: "2x2"; styleMode: root.wStyle; surfaceOpacity: root.wOpacity; scale: 0.78 }
                                                        Text { Layout.alignment: Qt.AlignHCenter; text: "+ Add 2X2"; color: root.accent; font.family: root.fontUi; font.pixelSize: root.fs(12); font.bold: true }
                                                    }
                                                    MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("analog", "2x2") }
                                                }
                                            }
                                            GridLayout {
                                                Layout.fillWidth: true; columns: 2; columnSpacing: 12; rowSpacing: 12
                                                Repeater {
                                                    model: [
                                                        { v: "analog_day", name: "Analog Day 2x2", sc: 0.78 },
                                                        { v: "analog_clean", name: "Analog Clean 2x2", sc: 0.78 },
                                                        { v: "analog_dots", name: "Analog Dots 2x2", sc: 0.78 },
                                                        { v: "week_days", name: "Week Days 2x2", sc: 0.78 },
                                                        { v: "analog_rays", name: "Analog Rays 2x2", sc: 0.78 },
                                                        { v: "analog_big_nums", name: "Analog Big Nums 2x2", sc: 0.78 },
                                                        { v: "analog_conc", name: "Matrix BCD 2x2", sc: 0.78 },
                                                        { v: "hybrid_oval", name: "Hybrid Clock Oval 2x1", sc: 0.85 }
                                                    ]
                                                    delegate: Rectangle {
                                                        required property var modelData
                                                        Layout.fillWidth: true; Layout.preferredHeight: 195; radius: root.r(26); color: root.glass(root.cSurface, 0.55)
                                                        ColumnLayout {
                                                            anchors.centerIn: parent; spacing: 6
                                                            ClockPackWidget { Layout.alignment: Qt.AlignHCenter; variant: modelData.v; styleMode: root.wStyle; devices: root.widgetDevices; scale: modelData.sc }
                                                            Text { Layout.alignment: Qt.AlignHCenter; text: "+ " + modelData.name; color: root.accent; font.family: root.fontUi; font.pixelSize: root.fs(11); font.bold: true }
                                                        }
                                                        MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("clockpack", modelData.v) }
                                                    }
                                                }
                                            }
                                            Repeater {
                                                model: [
                                                    { v: "analog_with_day", name: "Analog Clock With Day 4x2" },
                                                    { v: "hybrid_large", name: "Hybrid Clock Large 4x2" }
                                                ]
                                                delegate: Rectangle {
                                                    required property var modelData
                                                    Layout.fillWidth: true; Layout.preferredHeight: 195; radius: root.r(26); color: root.glass(root.cSurface, 0.55)
                                                    ColumnLayout {
                                                        anchors.centerIn: parent; spacing: 6
                                                        ClockPackWidget { Layout.alignment: Qt.AlignHCenter; variant: modelData.v; styleMode: root.wStyle; devices: root.widgetDevices; scale: 0.82 }
                                                        Text { Layout.alignment: Qt.AlignHCenter; text: "+ " + modelData.name; color: root.accent; font.family: root.fontUi; font.pixelSize: root.fs(12); font.bold: true }
                                                    }
                                                    MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("clockpack", modelData.v) }
                                                }
                                            }
                                        }

                                        // 9) DUAL CLOCK (2x1, 2x2, 4x1, 4x2)
                                    ColumnLayout {
                                        visible: root.widgetSubType === "dualclock"; Layout.fillWidth: true; spacing: 12

                                        GridLayout {
                                            Layout.fillWidth: true; columns: 2; columnSpacing: 12; rowSpacing: 12
                                            Repeater {
                                                model: [
                                                    { st: "digital_red", sz: "2x2", lbl: "Digital Red 2x2" },
                                                    { st: "digital_boxed", sz: "2x2", lbl: "Digital Boxed 2x2" },
                                                    { st: "digital_3d", sz: "2x2", lbl: "Digital 3D 2x2" },
                                                    { st: "clock_calendar", sz: "2x2", lbl: "Clock Calendar 2x2" },
                                                    { st: "time_stack", sz: "2x2", lbl: "Time Stack 2x2" },
                                                    { st: "digital_geo", sz: "2x2", lbl: "Digital Geo 2x2" },
                                                    { st: "digital_tall", sz: "2x2", lbl: "Digital Tall 2x2" },
                                                    { st: "digital_block", sz: "2x2", lbl: "Digital Block 2x2" },
                                                    { st: "clock_mini", sz: "1x1", lbl: "Clock Mini 1x1" },
                                                    { st: "clock_vert", sz: "1x2", lbl: "Clock Vertical 1x2" },
                                                    { st: "time_ampm", sz: "2x1", lbl: "Time AM/PM 2x1" },
                                                    { st: "time_horiz", sz: "2x1", lbl: "Time Horizontal 2x1" },
                                                    { st: "its_time", sz: "2x1", lbl: "It's Time 2x1" },
                                                    { st: "time_pill", sz: "2x1", lbl: "Time Pill 2x1" },
                                                    { st: "digital_sketch", sz: "2x2", lbl: "Digital Sketch 2x2" },
                                                    { st: "digital_solid", sz: "2x2", lbl: "Digital Solid 2x2" },
                                                    { st: "digital_nested", sz: "2x2", lbl: "Digital Nested 2x2" },
                                                    { st: "digital_outline", sz: "2x2", lbl: "Digital Outline 2x2" },
                                                    { st: "digital_serif", sz: "2x2", lbl: "Digital Serif 2x2" }
                                                ]
                                                delegate: Rectangle {
                                                    required property var modelData
                                                    Layout.fillWidth: true; Layout.preferredHeight: 200; radius: root.r(22); color: root.glass(root.cBg, 0.45)
                                                    ColumnLayout {
                                                        anchors.fill: parent; anchors.margins: 10; spacing: 6
                                                        Item {
                                                            Layout.fillWidth: true; Layout.fillHeight: true
                                                            DigitalClockPackWidget { anchors.centerIn: parent; sizeMode: modelData.sz; variant: modelData.st; styleMode: root.wStyle; surfaceOpacity: 1.0; scale: 0.82 }
                                                        }
                                                        Text { Layout.alignment: Qt.AlignHCenter; text: "+ " + modelData.lbl; color: root.accent; font.family: root.fontUi; font.pixelSize: root.fs(11); font.bold: true }
                                                    }
                                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.addWidgetToDesktop("digitalpack", modelData.sz, modelData.st) }
                                                }
                                            }
                                        }
                                        Repeater {
                                            model: [
                                                { st: "digital_large", sz: "4x2", lbl: "Digital Large 4x2" },
                                                { st: "digital_stencil", sz: "4x2", lbl: "Digital Stencil 4x2" },
                                                { st: "digital_thin", sz: "4x2", lbl: "Digital Thin 4x2" },
                                                { st: "clock_mixed", sz: "4x2", lbl: "Clock Mixed 4x2" },
                                                { st: "clock_bold", sz: "4x2", lbl: "Clock Bold 4x2" }
                                            ]
                                            delegate: Rectangle {
                                                required property var modelData
                                                Layout.fillWidth: true; Layout.preferredHeight: 190; radius: root.r(22); color: root.glass(root.cBg, 0.45)
                                                ColumnLayout {
                                                    anchors.fill: parent; anchors.margins: 10; spacing: 6
                                                    Item {
                                                        Layout.fillWidth: true; Layout.fillHeight: true
                                                        DigitalClockPackWidget { anchors.centerIn: parent; sizeMode: modelData.sz; variant: modelData.st; styleMode: root.wStyle; surfaceOpacity: 1.0; scale: 0.80 }
                                                    }
                                                    Text { Layout.alignment: Qt.AlignHCenter; text: "+ " + modelData.lbl; color: root.accent; font.family: root.fontUi; font.pixelSize: root.fs(11); font.bold: true }
                                                }
                                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.addWidgetToDesktop("digitalpack", modelData.sz, modelData.st) }
                                            }
                                        }
                                            Rectangle {
                                                Layout.fillWidth: true; Layout.preferredHeight: 205; radius: root.r(26); color: root.glass(root.cSurface, 0.55)
                                                ColumnLayout {
                                                    anchors.centerIn: parent; spacing: 6
                                                    DualAnalogWidget { Layout.alignment: Qt.AlignHCenter; styleMode: root.wStyle; surfaceOpacity: root.wOpacity; scale: 0.82 }
                                                    Text { Layout.alignment: Qt.AlignHCenter; text: "+ Add 4X2 (Analog)"; color: root.accent; font.family: root.fontUi; font.pixelSize: root.fs(12); font.bold: true }
                                                }
                                                MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("dualanalog", "4x2") }
                                            }
                                            RowLayout {
                                                Layout.fillWidth: true; spacing: 12
                                                Rectangle {
                                                    Layout.fillWidth: true; Layout.preferredHeight: 136; radius: root.r(26); color: root.glass(root.cSurface, 0.55)
                                                    ColumnLayout {
                                                        anchors.centerIn: parent; spacing: 6
                                                        DualClockWidget { Layout.alignment: Qt.AlignHCenter; sizeMode: "2x1"; styleMode: root.wStyle; surfaceOpacity: root.wOpacity; scale: 0.85 }
                                                        Text { Layout.alignment: Qt.AlignHCenter; text: "+ Add 2X1"; color: root.accent; font.family: root.fontUi; font.pixelSize: root.fs(12); font.bold: true }
                                                    }
                                                    MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("dualclock", "2x1") }
                                                }
                                                Rectangle {
                                                    Layout.fillWidth: true; Layout.preferredHeight: 200; radius: root.r(26); color: root.glass(root.cSurface, 0.55)
                                                    ColumnLayout {
                                                        anchors.centerIn: parent; spacing: 6
                                                        DualClockWidget { Layout.alignment: Qt.AlignHCenter; sizeMode: "2x2"; styleMode: root.wStyle; surfaceOpacity: root.wOpacity; scale: 0.78 }
                                                        Text { Layout.alignment: Qt.AlignHCenter; text: "+ Add 2X2"; color: root.accent; font.family: root.fontUi; font.pixelSize: root.fs(12); font.bold: true }
                                                    }
                                                    MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("dualclock", "2x2") }
                                                }
                                            }
                                            Rectangle {
                                                Layout.fillWidth: true; Layout.preferredHeight: 136; radius: root.r(26); color: root.glass(root.cSurface, 0.55)
                                                ColumnLayout {
                                                    anchors.centerIn: parent; spacing: 6
                                                    DualClockWidget { Layout.alignment: Qt.AlignHCenter; sizeMode: "4x1"; styleMode: root.wStyle; surfaceOpacity: root.wOpacity; scale: 0.85 }
                                                    Text { Layout.alignment: Qt.AlignHCenter; text: "+ Add 4X1"; color: root.accent; font.family: root.fontUi; font.pixelSize: root.fs(12); font.bold: true }
                                                }
                                                MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("dualclock", "4x1") }
                                            }
                                            Rectangle {
                                                Layout.fillWidth: true; Layout.preferredHeight: 205; radius: root.r(26); color: root.glass(root.cSurface, 0.55)
                                                ColumnLayout {
                                                    anchors.centerIn: parent; spacing: 6
                                                    DualClockWidget { Layout.alignment: Qt.AlignHCenter; sizeMode: "4x2"; styleMode: root.wStyle; surfaceOpacity: root.wOpacity; scale: 0.82 }
                                                    Text { Layout.alignment: Qt.AlignHCenter; text: "+ Add 4X2"; color: root.accent; font.family: root.fontUi; font.pixelSize: root.fs(12); font.bold: true }
                                                }
                                                MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("dualclock", "4x2") }
                                            }
                                        }
                                    }
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 48
                                    radius: root.r(20)
                                    color: root.glass(root.cSurface, 0.58)
                                    RowLayout {
                                        anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 14; spacing: 10
                                        Text { text: "Background"; color: root.cText; font.family: root.fontUi; font.pixelSize: root.fs(12); font.bold: true }
                                        Repeater {
                                            model: [
                                                { id: "solid", label: "Solid", op: 1.0 },
                                                { id: "blur", label: "Blur", op: 0.55 },
                                                { id: "none", label: "Transparent", op: 0.0 }
                                            ]
                                            delegate: Rectangle {
                                                required property var modelData
                                                height: 30; width: bgChipTxt.implicitWidth + 18; radius: root.r(15)
                                                readonly property bool act: (modelData.id === "none" && root.wOpacity <= 0.01) || (modelData.id === "solid" && root.wOpacity >= 0.99) || (modelData.id === "blur" && root.wOpacity > 0.01 && root.wOpacity < 0.99)
                                                color: act ? root.accent : root.glass(root.cBg, 0.55)
                                                Text { id: bgChipTxt; anchors.centerIn: parent; text: modelData.label; color: act ? root.onAccent : root.cText; font.family: root.fontUi; font.pixelSize: root.fs(11); font.bold: act }
                                                MouseArea {
                                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                    onClicked: {
                                                        root.wBgMode = modelData.id
                                                        root.wOpacity = modelData.op
                                                        root.activeWidgets = root.activeWidgets.map(w => Object.assign({}, w, { opacity: modelData.op }))
                                                        root.saveWidgetSettings({ widgets: root.activeWidgets })
                                                    }
                                                }
                                            }
                                        }
                                        SSlider {
                                            ui: root
                                            Layout.fillWidth: true
                                            from: 0.0; to: 1.0; stepSize: 0.02
                                            value: root.wOpacity
                                            onMoved: (v) => {
                                                root.wOpacity = v
                                                root.wBgMode = v <= 0.01 ? "none" : (v >= 0.99 ? "solid" : "blur")
                                                root.activeWidgets = root.activeWidgets.map(w => Object.assign({}, w, { opacity: v }))
                                                root.saveWidgetSettings({ widgets: root.activeWidgets })
                                            }
                                        }
                                        Text {
                                            text: root.wOpacity <= 0.01 ? "Off" : Math.round(root.wOpacity * 100) + "%"
                                            color: root.cTextDim; font.family: root.fontUi; font.pixelSize: root.fs(11); font.bold: true
                                            Layout.preferredWidth: 36; horizontalAlignment: Text.AlignRight
                                        }
                                    }
                                }
                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 44
                                    radius: root.r(20)
                                    color: root.glass(root.cSurface, 0.58)
                                    RowLayout {
                                        anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 14; spacing: 10
                                        Text { text: "Size"; color: root.cText; font.family: root.fontUi; font.pixelSize: root.fs(12); font.bold: true }
                                        SSlider {
                                            ui: root
                                            Layout.fillWidth: true
                                            from: 0.5; to: 2.0; stepSize: 0.05
                                            value: root.wScale
                                            onMoved: (v) => {
                                                let r = Math.round(v * 20) / 20
                                                root.wScale = r
                                                root.activeWidgets = root.activeWidgets.map(w => Object.assign({}, w, { scale: r }))
                                                root.saveWidgetSettings({ widgets: root.activeWidgets })
                                            }
                                        }
                                        Text {
                                            text: Math.round(root.wScale * 100) + "%"
                                            color: root.cTextDim; font.family: root.fontUi; font.pixelSize: root.fs(11); font.bold: true
                                            Layout.preferredWidth: 40; horizontalAlignment: Text.AlignRight
                                        }
                                    }
                                }
                                RowLayout {
                                    Layout.fillWidth: true; spacing: 10
                                    RowLayout {
                                        spacing: 6
                                        Repeater {
                                            model: ["auto", "light", "dark"]
                                            delegate: Rectangle {
                                                required property string modelData
                                                height: 36; width: 68; radius: root.r(18)
                                                readonly property bool isSel: root.wStyle === modelData
                                                color: isSel ? root.accent : root.glass(root.cSurface, 0.65)
                                                Text { anchors.centerIn: parent; text: modelData.toUpperCase(); color: isSel ? root.onAccent : root.cText; font.family: root.fontUi; font.pixelSize: root.fs(11); font.bold: true }
                                                MouseArea { anchors.fill: parent; onClicked: {
                                                    root.wStyle = modelData
                                                    root.activeWidgets = root.activeWidgets.map(w => Object.assign({}, w, { styleMode: modelData }))
                                                    root.saveWidgetSettings({ widgets: root.activeWidgets })
                                                } }
                                            }
                                        }
                                    }
                                    Item { Layout.fillWidth: true }
                                    Rectangle {
                                        height: 40; width: 210; radius: root.r(20); color: root.accent
                                        Text { anchors.centerIn: parent; text: "Move on Desktop"; color: root.onAccent; font.family: root.fontUi; font.pixelSize: root.fs(13); font.bold: true }
                                        MouseArea {
                                            anchors.fill: parent
                                            onClicked: {
                                                root.wEditMode = true
                                                root.saveWidgetSettings({ editMode: true })
                                                root.open = false
                                            }
                                        }
                                    }
                                }
                            }

                            // УРОВЕНЬ 2: Внутри папки "Material You 3"
                            ColumnLayout {
                                visible: root.widgetFolder === "material3"
                                anchors.fill: parent
                                spacing: 12

                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: m3NavFlow.implicitHeight + 20
                                    radius: root.r(24)
                                    color: root.glass(root.cSurface, 0.58)

                                    Flow {
                                        id: m3NavFlow
                                        anchors.left: parent.left; anchors.right: parent.right
                                        anchors.verticalCenter: parent.verticalCenter
                                        anchors.leftMargin: 12; anchors.rightMargin: 12; spacing: 6

                                        Rectangle {
                                            height: 32; width: m3BackR.implicitWidth + 18; radius: root.r(16); color: root.glass(root.cBg, 0.7)
                                            RowLayout {
                                                id: m3BackR; anchors.centerIn: parent; spacing: 6
                                                Text { text: "\uf053"; color: root.cText; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: root.fs(10) }
                                                Text { text: "Packs"; color: root.cText; font.family: root.fontUi; font.pixelSize: root.fs(12); font.bold: true }
                                            }
                                            MouseArea { anchors.fill: parent; onClicked: root.widgetFolder = "" }
                                        }

                                        Repeater {
                                            model: [
                                                { id: "all", label: "All" },
                                                { id: "battery", label: "Battery" },
                                                { id: "clock", label: "Clock & Calendar" },
                                                { id: "music", label: "Music" },
                                                { id: "screentime", label: "Screen Time" },
                                                { id: "weather", label: "Weather & Moon" },
                                                { id: "shapes", label: "Shapes (Photo)" }
                                            ]
                                            delegate: Rectangle {
                                                required property var modelData
                                                height: 32; width: m3TabLbl.implicitWidth + 22; radius: root.r(16)
                                                readonly property bool act: root.m3SubType === modelData.id
                                                color: act ? root.accent : root.glass(root.cBg, 0.5)
                                                Text { id: m3TabLbl; anchors.centerIn: parent; text: modelData.label; color: act ? root.onAccent : root.cText; font.family: root.fontUi; font.pixelSize: root.fs(11); font.bold: act }
                                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.m3SubType = modelData.id }
                                            }
                                        }

                                        Rectangle {
                                            height: 32; width: m3CntLbl.implicitWidth + 20; radius: root.r(16); color: root.glass(root.accent, 0.14)
                                            Text { id: m3CntLbl; anchors.centerIn: parent; text: "On desktop: " + root.activeWidgets.length; color: root.accent; font.family: root.fontUi; font.pixelSize: root.fs(11); font.bold: true }
                                        }
                                    }
                                }

                                Flickable {
                                    Layout.fillWidth: true; Layout.fillHeight: true
                                    contentHeight: m3Col.implicitHeight; clip: true
                                    ColumnLayout {
                                        id: m3Col; width: parent.width; spacing: 14
                                        // Material You 3: Battery Pack (20 widgets)
                                        ColumnLayout {
                                            visible: root.m3SubType === "all" || root.m3SubType === "battery"
                                            Layout.fillWidth: true; spacing: 14
                                            Text { text: "Battery"; color: root.cText; font.family: root.fontUi; font.pixelSize: root.fs(15); font.bold: true }
                                        GridLayout {
                                            Layout.fillWidth: true; columns: 2; columnSpacing: 14; rowSpacing: 14
                                            Repeater {
                                                model: [
                                                    { v: "m3_bat_progress", lbl: "Battery Progress 2x2", sc: 0.78 },
                                                    { v: "m3_bat_ring", lbl: "Battery Ring 2x2", sc: 0.78 },
                                                    { v: "m3_bat_bar", lbl: "Battery Bar 2x2", sc: 0.78 },
                                                    { v: "m3_bat_info", lbl: "Battery Info 2x2", sc: 0.78 },
                                                    { v: "m3_dev_info", lbl: "Device Info 2x2", sc: 0.78 },
                                                    { v: "m3_bat_icons", lbl: "Battery Icons 2x2", sc: 0.78 },
                                                    { v: "m3_bat_bolt_mini", lbl: "Battery Bolt Mini 1x1", sc: 0.95 },
                                                    { v: "m3_bat_phone_mini", lbl: "Battery Phone Mini 1x1", sc: 0.95 },
                                                    { v: "m3_bat_matrix", lbl: "Battery Matrix 2x2", sc: 0.78 },
                                                    { v: "m3_bat_dots", lbl: "Battery Dots 2x2", sc: 0.78 },
                                                    { v: "m3_bat_data_2x2", lbl: "Battery Data 2x2", sc: 0.78 },
                                                    { v: "m3_bat_clock_2x2", lbl: "Battery Clock 2x2", sc: 0.78 },
                                                    { v: "m3_bat_data_2x1", lbl: "Battery Data 2x1", sc: 0.9 },
                                                    { v: "m3_bat_clock_1x2", lbl: "Battery Clock 1x2", sc: 0.78 },
                                                    { v: "m3_bat_prog_bar_2x1", lbl: "Battery Progress Bar 2x1", sc: 0.9 },
                                                    { v: "m3_bat_level_bar", lbl: "Battery Level Bar 2x1", sc: 0.9 },
                                                    { v: "m3_bat_earbuds", lbl: "Battery Audio 2x1", sc: 0.9 },
                                                    { v: "m3_bat_oval", lbl: "Battery Oval 2x1", sc: 0.9 },
                                                    { v: "m3_bat_oval_2", lbl: "Battery Oval Dual 2x1", sc: 0.9 }
                                                ]
                                                delegate: Rectangle {
                                                    Layout.fillWidth: true; Layout.preferredHeight: 175; radius: root.r(26); color: root.glass(root.cSurface, 0.55)
                                                    ColumnLayout {
                                                        anchors.centerIn: parent; spacing: 6
                                                        M3BatteryPackWidget { Layout.alignment: Qt.AlignHCenter; variant: modelData.v; styleMode: root.wStyle; surfaceOpacity: root.wOpacity; previewMode: true; scale: modelData.sc }
                                                        Text { Layout.alignment: Qt.AlignHCenter; text: "+ " + modelData.lbl; color: root.accent; font.family: root.fontUi; font.pixelSize: root.fs(11); font.bold: true }
                                                    }
                                                    MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("m3batpack", modelData.v) }
                                                }
                                            }
                                        }
                                        Rectangle {
                                            Layout.fillWidth: true; Layout.preferredHeight: 195; radius: root.r(26); color: root.glass(root.cSurface, 0.55)
                                            ColumnLayout {
                                                anchors.centerIn: parent; spacing: 6
                                                M3BatteryPackWidget { Layout.alignment: Qt.AlignHCenter; variant: "m3_dev_info_large"; styleMode: root.wStyle; surfaceOpacity: root.wOpacity; previewMode: true; scale: 0.82 }
                                                Text { Layout.alignment: Qt.AlignHCenter; text: "+ Device Info Large 4x2"; color: root.accent; font.family: root.fontUi; font.pixelSize: root.fs(12); font.bold: true }
                                            }
                                            MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("m3batpack", "m3_dev_info_large") }
                                        }
                                        }
                                        // Material You 3: Calendars & Clock (14 widgets)
                                        ColumnLayout {
                                            visible: root.m3SubType === "all" || root.m3SubType === "clock"
                                            Layout.fillWidth: true; spacing: 14
                                            Text { text: "Calendars & Clock"; color: root.cText; font.family: root.fontUi; font.pixelSize: root.fs(15); font.bold: true }
                                        GridLayout {
                                            Layout.fillWidth: true; columns: 2; columnSpacing: 14; rowSpacing: 14
                                            Repeater {
                                                model: [
                                                    { v: "m3_three_date", lbl: "Three Date 2x2", sc: 0.78 },
                                                    { v: "m3_date_script", lbl: "Date Script 2x2", sc: 0.78 },
                                                    { v: "m3_time_date_block", lbl: "Time Date Block 2x2", sc: 0.78 },
                                                    { v: "m3_month_grid", lbl: "Month Grid 2x2", sc: 0.78 },
                                                    { v: "m3_time_date_pills", lbl: "Time Date Pills 2x2", sc: 0.78 },
                                                    { v: "m3_time_and_date", lbl: "Time & Date 2x2", sc: 0.78 },
                                                    { v: "m3_date_greeting", lbl: "Date Greeting 2x2", sc: 0.78 },
                                                    { v: "m3_time_date_card", lbl: "Time Date Card 2x2", sc: 0.78 },
                                                    { v: "m3_time_date_badge", lbl: "Time Date Badge 2x2", sc: 0.78 },
                                                    { v: "m3_week_row", lbl: "Week Row 2x2", sc: 0.78 },
                                                    { v: "m3_day_face", lbl: "Day Face 2x2", sc: 0.78 },
                                                    { v: "m3_month_day", lbl: "Month Day 2x2", sc: 0.78 },
                                                    { v: "m3_big_day", lbl: "Big Day 2x2", sc: 0.78 },
                                                    { v: "m3_date_time_big", lbl: "Date Time Big 2x2", sc: 0.78 }
                                                ]
                                                delegate: Rectangle {
                                                    Layout.fillWidth: true; Layout.preferredHeight: 175; radius: root.r(26); color: root.glass(root.cSurface, 0.55)
                                                    ColumnLayout {
                                                        anchors.centerIn: parent; spacing: 6
                                                        M3CalendarPackWidget { Layout.alignment: Qt.AlignHCenter; variant: modelData.v; styleMode: root.wStyle; surfaceOpacity: root.wOpacity; previewMode: true; scale: modelData.sc }
                                                        Text { Layout.alignment: Qt.AlignHCenter; text: "+ " + modelData.lbl; color: root.accent; font.family: root.fontUi; font.pixelSize: root.fs(11); font.bold: true }
                                                    }
                                                    MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("m3calpack", modelData.v) }
                                                }
                                            }
                                        }
                                        }
                                        // Material You 3: Music (10 widgets)
                                        ColumnLayout {
                                            visible: root.m3SubType === "all" || root.m3SubType === "music"
                                            Layout.fillWidth: true; spacing: 14
                                            Text { text: "Music"; color: root.cText; font.family: root.fontUi; font.pixelSize: root.fs(15); font.bold: true }
                                            GridLayout {
                                                Layout.fillWidth: true; columns: 2; columnSpacing: 14; rowSpacing: 14
                                                Repeater {
                                                    model: [
                                                        { v: "m3_music_compact", lbl: "Music Compact 2x2", sc: 0.78 },
                                                        { v: "m3_music_mascot", lbl: "Music Mascot 2x2", sc: 0.78 },
                                                        { v: "m3_music_simple", lbl: "Music Simple 2x2", sc: 0.78 },
                                                        { v: "m3_music_art", lbl: "Music Art 2x2", sc: 0.78 },
                                                        { v: "m3_music_player", lbl: "Music Player 2x2", sc: 0.78 },
                                                        { v: "m3_music_lyrics", lbl: "Lyrics 2x2", sc: 0.78 },
                                                        { v: "m3_music_oval", lbl: "Music Oval 2x1", sc: 0.9 }
                                                    ]
                                                    delegate: Rectangle {
                                                        Layout.fillWidth: true; Layout.preferredHeight: 175; radius: root.r(26); color: root.glass(root.cSurface, 0.55)
                                                        ColumnLayout {
                                                            anchors.centerIn: parent; spacing: 6
                                                            M3MusicPackWidget { Layout.alignment: Qt.AlignHCenter; variant: modelData.v; styleMode: root.wStyle; surfaceOpacity: root.wOpacity; previewMode: true; scale: modelData.sc }
                                                            Text { Layout.alignment: Qt.AlignHCenter; text: "+ " + modelData.lbl; color: root.accent; font.family: root.fontUi; font.pixelSize: root.fs(11); font.bold: true }
                                                        }
                                                        MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("m3musicpack", modelData.v) }
                                                    }
                                                }
                                            }
                                            Repeater {
                                                model: [
                                                    { v: "m3_music_large", lbl: "Music Large 4x2" },
                                                    { v: "m3_music_bar", lbl: "Music Bar 4x2" },
                                                    { v: "m3_music_lyrics_2", lbl: "Lyrics 2 (4x2)" }
                                                ]
                                                delegate: Rectangle {
                                                    Layout.fillWidth: true; Layout.preferredHeight: 195; radius: root.r(26); color: root.glass(root.cSurface, 0.55)
                                                    ColumnLayout {
                                                        anchors.centerIn: parent; spacing: 6
                                                        M3MusicPackWidget { Layout.alignment: Qt.AlignHCenter; variant: modelData.v; styleMode: root.wStyle; surfaceOpacity: root.wOpacity; previewMode: true; scale: 0.82 }
                                                        Text { Layout.alignment: Qt.AlignHCenter; text: "+ " + modelData.lbl; color: root.accent; font.family: root.fontUi; font.pixelSize: root.fs(12); font.bold: true }
                                                    }
                                                    MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("m3musicpack", modelData.v) }
                                                }
                                            }
                                        }

                                        // Material You 3: Screen Time (4 widgets)
                                        ColumnLayout {
                                            visible: root.m3SubType === "all" || root.m3SubType === "screentime"
                                            Layout.fillWidth: true; spacing: 14
                                            Text { text: "Screen Time"; color: root.cText; font.family: root.fontUi; font.pixelSize: root.fs(15); font.bold: true }
                                            GridLayout {
                                                Layout.fillWidth: true; columns: 2; columnSpacing: 14; rowSpacing: 14
                                                Repeater {
                                                    model: [
                                                        { v: "m3_st_bar", lbl: "Screen Time Bar 2x2", sc: 0.78 },
                                                        { v: "m3_st_ring", lbl: "Screen Time Ring 2x2", sc: 0.78 },
                                                        { v: "m3_st_mini", lbl: "Screen Time Mini 1x1", sc: 0.95 },
                                                        { v: "m3_st_face", lbl: "Screen Time Face 2x2", sc: 0.78 }
                                                    ]
                                                    delegate: Rectangle {
                                                        Layout.fillWidth: true; Layout.preferredHeight: 175; radius: root.r(26); color: root.glass(root.cSurface, 0.55)
                                                        ColumnLayout {
                                                            anchors.centerIn: parent; spacing: 6
                                                            M3ScreenTimePackWidget { Layout.alignment: Qt.AlignHCenter; variant: modelData.v; styleMode: root.wStyle; surfaceOpacity: root.wOpacity; previewMode: true; scale: modelData.sc }
                                                            Text { Layout.alignment: Qt.AlignHCenter; text: "+ " + modelData.lbl; color: root.accent; font.family: root.fontUi; font.pixelSize: root.fs(11); font.bold: true }
                                                        }
                                                        MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("m3stpack", modelData.v) }
                                                    }
                                                }
                                            }
                                        }

                                        // Material You 3: Weather & NASA Moon (20 widgets)
                                        ColumnLayout {
                                            visible: root.m3SubType === "all" || root.m3SubType === "weather"
                                            Layout.fillWidth: true; spacing: 14
                                            Text { text: "Weather & NASA Moon"; color: root.cText; font.family: root.fontUi; font.pixelSize: root.fs(15); font.bold: true }
                                            GridLayout {
                                                Layout.fillWidth: true; columns: 2; columnSpacing: 14; rowSpacing: 14
                                                Repeater {
                                                    model: [
                                                        { v: "m3_w_detailed", lbl: "Weather Detailed 2x2", sc: 0.78 },
                                                        { v: "m3_w_simple", lbl: "Weather Simple 2x2", sc: 0.78 },
                                                        { v: "m3_w_flower", lbl: "Weather Flower 2x2", sc: 0.78 },
                                                        { v: "m3_w_today", lbl: "Weather Today 2x2", sc: 0.78 },
                                                        { v: "m3_w_visibility", lbl: "Visibility 2x2", sc: 0.78 },
                                                        { v: "m3_w_pressure", lbl: "Pressure 2x2", sc: 0.78 },
                                                        { v: "m3_w_wind", lbl: "Wind Speed 2x2", sc: 0.78 },
                                                        { v: "m3_w_sun", lbl: "Sunset/SunRise 2x2", sc: 0.78 },
                                                        { v: "m3_w_humidity", lbl: "Humidity 2x2", sc: 0.78 },
                                                        { v: "m3_w_shape", lbl: "Weather Shape 2x2", sc: 0.78 },
                                                        { v: "m3_w_3day", lbl: "Weather 3-Day 2x2", sc: 0.78 },
                                                        { v: "m3_w_condition", lbl: "Weather Condition 2x2", sc: 0.78 },
                                                        { v: "m3_w_circle", lbl: "Weather Circle 2x2", sc: 0.78 },
                                                        { v: "m3_w_aqi", lbl: "Air Quality 2x2", sc: 0.78 },
                                                        { v: "m3_w_uv", lbl: "UV Index 2x2", sc: 0.78 },
                                                        { v: "m3_w_moonphase", lbl: "Moonphase (NASA) 2x2", sc: 0.78 },
                                                        { v: "m3_w_moon_icon", lbl: "Moon Phase (NASA) 2x2", sc: 0.78 },
                                                        { v: "m3_w_oval", lbl: "Weather Oval 2x1", sc: 0.9 },
                                                        { v: "m3_w_moonrise", lbl: "Moonrise 2x1", sc: 0.9 },
                                                        { v: "m3_w_moonset", lbl: "Moonset 2x1", sc: 0.9 }
                                                    ]
                                                    delegate: Rectangle {
                                                        Layout.fillWidth: true; Layout.preferredHeight: 175; radius: root.r(26); color: root.glass(root.cSurface, 0.55)
                                                        ColumnLayout {
                                                            anchors.centerIn: parent; spacing: 6
                                                            M3WeatherPackWidget { Layout.alignment: Qt.AlignHCenter; variant: modelData.v; styleMode: root.wStyle; surfaceOpacity: root.wOpacity; previewMode: true; scale: modelData.sc }
                                                            Text { Layout.alignment: Qt.AlignHCenter; text: "+ " + modelData.lbl; color: root.accent; font.family: root.fontUi; font.pixelSize: root.fs(11); font.bold: true }
                                                        }
                                                        MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("m3weatherpack", modelData.v) }
                                                    }
                                                }
                                            }
                                            Repeater {
                                                model: [
                                                    { v: "m3_w_details_4x2", lbl: "Weather Details 4x2" },
                                                    { v: "m3_w_pill_4x2", lbl: "Weather Pill 4x2" }
                                                ]
                                                delegate: Rectangle {
                                                    Layout.fillWidth: true; Layout.preferredHeight: 195; radius: root.r(26); color: root.glass(root.cSurface, 0.55)
                                                    ColumnLayout {
                                                        anchors.centerIn: parent; spacing: 6
                                                        M3WeatherPackWidget { Layout.alignment: Qt.AlignHCenter; variant: modelData.v; styleMode: root.wStyle; surfaceOpacity: root.wOpacity; previewMode: true; scale: 0.82 }
                                                        Text { Layout.alignment: Qt.AlignHCenter; text: "+ " + modelData.lbl; color: root.accent; font.family: root.fontUi; font.pixelSize: root.fs(12); font.bold: true }
                                                    }
                                                    MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("m3weatherpack", modelData.v) }
                                                }
                                            }
                                        }
                                        // Material You 3: Shapes (28 widgets)
                                        ColumnLayout {
                                            visible: root.m3SubType === "all" || root.m3SubType === "shapes"
                                            Layout.fillWidth: true; spacing: 14
                                            Text { text: "Shapes"; color: root.cText; font.family: root.fontUi; font.pixelSize: root.fs(15); font.bold: true }
                                            GridLayout {
                                                Layout.fillWidth: true; columns: 2; columnSpacing: 14; rowSpacing: 14
                                                Repeater {
                                                    model: [
                                                        { v: "m3_shape_hexagon", lbl: "Hexagon 2x2" },
                                                        { v: "m3_shape_puff", lbl: "Puff 2x2" },
                                                        { v: "m3_shape_flower", lbl: "Flower 2x2" },
                                                        { v: "m3_shape_wavy_circle", lbl: "Wavy Circle 2x2" },
                                                        { v: "m3_shape_quatrefoil", lbl: "Quatrefoil 2x2" },
                                                        { v: "m3_shape_leaf", lbl: "Leaf 2x2" },
                                                        { v: "m3_shape_polygon", lbl: "Polygon 2x2" },
                                                        { v: "m3_shape_heart", lbl: "Heart 2x2" },
                                                        { v: "m3_shape_hourglass", lbl: "Hourglass 2x2" },
                                                        { v: "m3_shape_wave", lbl: "Wave 2x2" },
                                                        { v: "m3_shape_daisy", lbl: "Daisy 2x2" },
                                                        { v: "m3_shape_clover", lbl: "Clover 2x2" },
                                                        { v: "m3_shape_squircle", lbl: "Squircle 2x2" },
                                                        { v: "m3_shape_blossom", lbl: "Blossom 2x2" },
                                                        { v: "m3_shape_cloud", lbl: "Cloud 2x2" },
                                                        { v: "m3_shape_four_petal", lbl: "Four Petal 2x2" },
                                                        { v: "m3_shape_star", lbl: "Star 2x2" },
                                                        { v: "m3_shape_pentagon", lbl: "Pentagon 2x2" },
                                                        { v: "m3_shape_pinched_square", lbl: "Pinched Square 2x2" },
                                                        { v: "m3_shape_gear", lbl: "Gear 2x2" },
                                                        { v: "m3_shape_four_star", lbl: "Four Star 2x2" },
                                                        { v: "m3_shape_soft_square", lbl: "Soft Square 2x2" },
                                                        { v: "m3_shape_circle", lbl: "Circle 2x2" },
                                                        { v: "m3_shape_rounded_square", lbl: "Rounded Square 2x2" },
                                                        { v: "m3_shape_cushion", lbl: "Cushion 2x2" },
                                                        { v: "m3_shape_blob", lbl: "Blob 2x2" },
                                                        { v: "m3_shape_diamond", lbl: "Diamond 2x2" },
                                                        { v: "m3_shape_slanted_rect", lbl: "Slanted Rectangle 2x2" }
                                                    ]
                                                    delegate: Rectangle {
                                                        Layout.fillWidth: true; Layout.preferredHeight: 175; radius: root.r(26); color: root.glass(root.cSurface, 0.55)
                                                        ColumnLayout {
                                                            anchors.centerIn: parent; spacing: 6
                                                            M3ShapesPackWidget { Layout.alignment: Qt.AlignHCenter; variant: modelData.v; styleMode: root.wStyle; surfaceOpacity: root.wOpacity; previewMode: true; scale: 0.78 }
                                                            Text { Layout.alignment: Qt.AlignHCenter; text: "+ " + modelData.lbl; color: root.accent; font.family: root.fontUi; font.pixelSize: root.fs(11); font.bold: true }
                                                        }
                                                        MouseArea { anchors.fill: parent; onClicked: root.addWidgetToDesktop("m3shapespack", modelData.v) }
                                                    }
                                                }
                                            }
                                        }
                                        Rectangle {
                                            visible: root.m3SubType === "all"
                                            Layout.fillWidth: true; Layout.preferredHeight: 160; radius: root.r(26); color: root.glass(root.cSurface, 0.55)
                                            ColumnLayout {
                                                anchors.centerIn: parent; spacing: 6
                                                Text { Layout.alignment: Qt.AlignHCenter; text: "\uf53f"; color: root.accent; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: root.fs(28) }
                                                Text { Layout.alignment: Qt.AlignHCenter; text: "Material You 3"; color: root.cText; font.family: root.fontUi; font.pixelSize: root.fs(16); font.bold: true }
                                                Text { Layout.alignment: Qt.AlignHCenter; text: "Папка готова — скидывай виджеты, добавим сюда"; color: root.cTextDim; font.family: root.fontUi; font.pixelSize: root.fs(12) }
                                            }
                                        }
                                    }
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 48
                                    radius: root.r(20)
                                    color: root.glass(root.cSurface, 0.58)
                                    RowLayout {
                                        anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 14; spacing: 10
                                        Text { text: "Background"; color: root.cText; font.family: root.fontUi; font.pixelSize: root.fs(12); font.bold: true }
                                        Repeater {
                                            model: [
                                                { id: "solid", label: "Solid", op: 1.0 },
                                                { id: "blur", label: "Blur", op: 0.55 },
                                                { id: "none", label: "Transparent", op: 0.0 }
                                            ]
                                            delegate: Rectangle {
                                                required property var modelData
                                                height: 30; width: bgChipTxt.implicitWidth + 18; radius: root.r(15)
                                                readonly property bool act: (modelData.id === "none" && root.wOpacity <= 0.01) || (modelData.id === "solid" && root.wOpacity >= 0.99) || (modelData.id === "blur" && root.wOpacity > 0.01 && root.wOpacity < 0.99)
                                                color: act ? root.accent : root.glass(root.cBg, 0.55)
                                                Text { id: bgChipTxt; anchors.centerIn: parent; text: modelData.label; color: act ? root.onAccent : root.cText; font.family: root.fontUi; font.pixelSize: root.fs(11); font.bold: act }
                                                MouseArea {
                                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                    onClicked: {
                                                        root.wBgMode = modelData.id
                                                        root.wOpacity = modelData.op
                                                        root.activeWidgets = root.activeWidgets.map(w => Object.assign({}, w, { opacity: modelData.op }))
                                                        root.saveWidgetSettings({ widgets: root.activeWidgets })
                                                    }
                                                }
                                            }
                                        }
                                        SSlider {
                                            ui: root
                                            Layout.fillWidth: true
                                            from: 0.0; to: 1.0; stepSize: 0.02
                                            value: root.wOpacity
                                            onMoved: (v) => {
                                                root.wOpacity = v
                                                root.wBgMode = v <= 0.01 ? "none" : (v >= 0.99 ? "solid" : "blur")
                                                root.activeWidgets = root.activeWidgets.map(w => Object.assign({}, w, { opacity: v }))
                                                root.saveWidgetSettings({ widgets: root.activeWidgets })
                                            }
                                        }
                                        Text {
                                            text: root.wOpacity <= 0.01 ? "Off" : Math.round(root.wOpacity * 100) + "%"
                                            color: root.cTextDim; font.family: root.fontUi; font.pixelSize: root.fs(11); font.bold: true
                                            Layout.preferredWidth: 36; horizontalAlignment: Text.AlignRight
                                        }
                                    }
                                }
                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 44
                                    radius: root.r(20)
                                    color: root.glass(root.cSurface, 0.58)
                                    RowLayout {
                                        anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 14; spacing: 10
                                        Text { text: "Size"; color: root.cText; font.family: root.fontUi; font.pixelSize: root.fs(12); font.bold: true }
                                        SSlider {
                                            ui: root
                                            Layout.fillWidth: true
                                            from: 0.5; to: 2.0; stepSize: 0.05
                                            value: root.wScale
                                            onMoved: (v) => {
                                                let r = Math.round(v * 20) / 20
                                                root.wScale = r
                                                root.activeWidgets = root.activeWidgets.map(w => Object.assign({}, w, { scale: r }))
                                                root.saveWidgetSettings({ widgets: root.activeWidgets })
                                            }
                                        }
                                        Text {
                                            text: Math.round(root.wScale * 100) + "%"
                                            color: root.cTextDim; font.family: root.fontUi; font.pixelSize: root.fs(11); font.bold: true
                                            Layout.preferredWidth: 40; horizontalAlignment: Text.AlignRight
                                        }
                                    }
                                }
                                RowLayout {
                                    Layout.fillWidth: true; spacing: 10
                                    RowLayout {
                                        spacing: 6
                                        Repeater {
                                            model: ["auto", "light", "dark"]
                                            delegate: Rectangle {
                                                required property string modelData
                                                height: 36; width: 68; radius: root.r(18)
                                                readonly property bool isSel: root.wStyle === modelData
                                                color: isSel ? root.accent : root.glass(root.cSurface, 0.65)
                                                Text { anchors.centerIn: parent; text: modelData.toUpperCase(); color: isSel ? root.onAccent : root.cText; font.family: root.fontUi; font.pixelSize: root.fs(11); font.bold: true }
                                                MouseArea { anchors.fill: parent; onClicked: {
                                                    root.wStyle = modelData
                                                    root.activeWidgets = root.activeWidgets.map(w => Object.assign({}, w, { styleMode: modelData }))
                                                    root.saveWidgetSettings({ widgets: root.activeWidgets })
                                                } }
                                            }
                                        }
                                    }
                                    Item { Layout.fillWidth: true }
                                    Rectangle {
                                        height: 40; width: 210; radius: root.r(20); color: root.accent
                                        Text { anchors.centerIn: parent; text: "Move on Desktop"; color: root.onAccent; font.family: root.fontUi; font.pixelSize: root.fs(13); font.bold: true }
                                        MouseArea {
                                            anchors.fill: parent
                                            onClicked: {
                                                root.wEditMode = true
                                                root.saveWidgetSettings({ editMode: true })
                                                root.open = false
                                            }
                                        }
                                    }
                                }
                            }
                        }
                            }
                        }

                        // ==========================================
                        // ВКЛАДКА 4: APPEARANCE — стили систем + микро-фильтр
                        // ==========================================
                        Flickable {
                            id: appFlick
                            visible: root.currentTab === 4
                            anchors.fill: parent
                            opacity: root.tabReveal
                            contentHeight: appCol.implicitHeight + 8
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds
                            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                            ColumnLayout {
                                id: appCol
                                width: appFlick.width - 10
                                spacing: 12

                                // --- Живое превью текущего стиля ---
                                SCard {
                                    ui: root
                                    title: "Preview"
                                    subtitle: root.sty.name + " · " + root.mot.name + " motion · " + (root.isDark ? "Dark" : "Light")
                                    icon: ""

                                    Item {
                                        id: prevBox
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 148

                                        property int prevSel: 0
                                        property bool prevWifi: true
                                        property bool prevBt: true
                                        property int prevBat: 84

                                        function runPrimary() {
                                            if (prevSel === 0) prevWifi = !prevWifi
                                            else if (prevSel === 1) prevBt = !prevBt
                                            else prevBat = prevBat >= 100 ? 20 : Math.min(100, prevBat + 15)
                                        }

                                        function resetPreview() {
                                            prevWifi = true
                                            prevBt = true
                                            prevBat = 84
                                            prevSel = 0
                                        }

                                        Rectangle {
                                            id: prevList
                                            anchors.left: parent.left
                                            anchors.right: prevControls.left
                                            anchors.rightMargin: 16
                                            anchors.verticalCenter: parent.verticalCenter
                                            height: prevCol.implicitHeight + 12
                                            radius: ui.radius
                                            color: ui.cardAlt
                                            border.width: 1
                                            border.color: ui.border

                                            ColumnLayout {
                                                id: prevCol
                                                anchors.fill: parent
                                                anchors.margins: 6
                                                spacing: 2

                                                Repeater {
                                                    model: [
                                                        {
                                                            title: "Wi-Fi",
                                                            sub: prevBox.prevWifi ? "Home_5G · Connected" : "Off",
                                                            ico: "󰖩",
                                                            bg: prevBox.prevWifi ? ui.accent : ui.chipBg,
                                                            fg: prevBox.prevWifi ? "#ffffff" : ui.subtext
                                                        },
                                                        {
                                                            title: "Bluetooth",
                                                            sub: prevBox.prevBt ? "2 devices" : "Off",
                                                            ico: "󰂯",
                                                            bg: prevBox.prevBt ? "#8b5cf6" : ui.chipBg,
                                                            fg: prevBox.prevBt ? "#ffffff" : ui.subtext
                                                        },
                                                        {
                                                            title: "Battery",
                                                            sub: prevBox.prevBat + "% · " + Math.max(1, Math.round(prevBox.prevBat * 7 / 100)) + " h left",
                                                            ico: "󰁹",
                                                            bg: prevBox.prevBat <= 20 ? "#ef4444" : (prevBox.prevBat <= 45 ? "#f59e0b" : "#10b981"),
                                                            fg: "#ffffff"
                                                        }
                                                    ]

                                                    delegate: Rectangle {
                                                        Layout.fillWidth: true
                                                        Layout.preferredHeight: 42
                                                        radius: Math.max(8, ui.radius - 4)
                                                        color: prevBox.prevSel === index ? Qt.rgba(ui.accent.r, ui.accent.g, ui.accent.b, 0.16) : "transparent"
                                                        border.width: prevBox.prevSel === index ? 1 : 0
                                                        border.color: Qt.rgba(ui.accent.r, ui.accent.g, ui.accent.b, 0.35)

                                                        RowLayout {
                                                            anchors.fill: parent
                                                            anchors.leftMargin: 8
                                                            anchors.rightMargin: 8
                                                            spacing: 10

                                                            Rectangle {
                                                                Layout.preferredWidth: 28
                                                                Layout.preferredHeight: 28
                                                                radius: 14
                                                                color: modelData.bg
                                                                Text {
                                                                    anchors.centerIn: parent
                                                                    text: modelData.ico
                                                                    color: modelData.fg
                                                                    font.pixelSize: 14
                                                                }
                                                            }

                                                            Column {
                                                                Layout.fillWidth: true
                                                                spacing: 1
                                                                Text {
                                                                    text: modelData.title
                                                                    color: ui.text
                                                                    font.pixelSize: 13
                                                                    font.weight: Font.DemiBold
                                                                }
                                                                Text {
                                                                    text: modelData.sub
                                                                    color: ui.subtext
                                                                    font.pixelSize: 11
                                                                }
                                                            }
                                                        }

                                                        MouseArea {
                                                            anchors.fill: parent
                                                            cursorShape: Qt.PointingHandCursor
                                                            onClicked: prevBox.prevSel = index
                                                        }
                                                    }
                                                }
                                            }
                                        }

                                        ColumnLayout {
                                            id: prevControls
                                            anchors.right: parent.right
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: 250
                                            spacing: 12

                                            Row {
                                                spacing: 14
                                                Row {
                                                    spacing: 6
                                                    SText {
                                                        anchors.verticalCenter: parent.verticalCenter
                                                        text: "Wi-Fi"
                                                        color: ui.subtext
                                                        font.pixelSize: 12
                                                    }
                                                    SToggle {
                                                        ui: root.ui
                                                        checked: prevBox.prevWifi
                                                        onToggled: (v) => { prevBox.prevWifi = v; prevBox.prevSel = 0 }
                                                    }
                                                }
                                                Row {
                                                    spacing: 6
                                                    SText {
                                                        anchors.verticalCenter: parent.verticalCenter
                                                        text: "BT"
                                                        color: ui.subtext
                                                        font.pixelSize: 12
                                                    }
                                                    SToggle {
                                                        ui: root.ui
                                                        checked: prevBox.prevBt
                                                        onToggled: (v) => { prevBox.prevBt = v; prevBox.prevSel = 1 }
                                                    }
                                                }
                                            }

                                            RowLayout {
                                                Layout.fillWidth: true
                                                spacing: 8
                                                SSlider {
                                                    ui: root.ui
                                                    Layout.fillWidth: true
                                                    from: 5
                                                    to: 100
                                                    stepSize: 1
                                                    value: prevBox.prevBat
                                                    onMoved: (v) => { prevBox.prevBat = Math.round(v); prevBox.prevSel = 2 }
                                                }
                                                SText {
                                                    text: prevBox.prevBat + "%"
                                                    color: ui.subtext
                                                    font.pixelSize: 12
                                                    Layout.preferredWidth: 34
                                                    horizontalAlignment: Text.AlignRight
                                                }
                                            }

                                            Row {
                                                spacing: 8
                                                SButton {
                                                    ui: root.ui
                                                    text: "Primary"
                                                    primary: true
                                                    onClicked: prevBox.runPrimary()
                                                }
                                                SButton {
                                                    ui: root.ui
                                                    text: "Tonal"
                                                    primary: false
                                                    onClicked: prevBox.resetPreview()
                                                }
                                            }
                                        }
                                    }
                                }

                                // --- Галерея системных стилей ---
                                SCard {
                                    ui: root
                                    title: "System style"
                                    subtitle: "One tap switches shapes, colors, fonts, switches and motion of the whole panel"
                                    icon: ""

                                    GridLayout {
                                        id: styleGrid
                                        Layout.fillWidth: true
                                        columns: Math.max(2, Math.floor((appCol.width - 32) / 190))
                                        columnSpacing: 10
                                        rowSpacing: 10

                                        Repeater {
                                            model: root.stylePresets
                                            delegate: Rectangle {
                                                id: stTile
                                                required property var modelData
                                                readonly property bool isSel: root.stylePreset === modelData.id
                                                readonly property var tp: modelData.dark ? (root.isDark ? modelData.dark : modelData.light)
                                                                          : { bg: Theme.bgBase, surface: Theme.bgElevated, text: Theme.textPrimary, dim: Theme.textSecondary }
                                                readonly property color tAccent: modelData.accent !== "" ? modelData.accent : Theme.accentPrimary
                                                Layout.fillWidth: true
                                                Layout.preferredHeight: 128
                                                radius: Math.round(20 * modelData.r)
                                                color: tp.bg
                                                border.width: isSel ? 2.5 : 1
                                                border.color: isSel ? root.accent : root.glass(root.cText, 0.12)
                                                scale: stM.pressed ? 0.96 : ((stM.containsMouse && root.hoverFx) ? 1.02 : 1.0)
                                                Behavior on scale { NumberAnimation { duration: root.dur(220); easing.type: root.easeEmph; easing.overshoot: root.overshoot } }

                                                // Мини-макет в стиле пресета
                                                Rectangle {
                                                    x: 10; y: 10; width: parent.width - 20; height: 52
                                                    radius: Math.round(14 * stTile.modelData.r)
                                                    color: stTile.tp.surface
                                                    Row {
                                                        anchors.verticalCenter: parent.verticalCenter; anchors.left: parent.left; anchors.leftMargin: 10; spacing: 8
                                                        Rectangle {
                                                            width: 22; height: 22; anchors.verticalCenter: parent.verticalCenter
                                                            radius: stTile.modelData.icon === "circle" ? 11 : (stTile.modelData.icon === "squircle" ? 7 : (stTile.modelData.icon === "square" ? 3 : 0))
                                                            color: stTile.modelData.icon === "plain" ? "transparent" : stTile.tAccent
                                                            Text { anchors.centerIn: parent; text: ""; color: stTile.modelData.icon === "plain" ? stTile.tAccent : "#ffffff"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 10 }
                                                        }
                                                        Column {
                                                            anchors.verticalCenter: parent.verticalCenter; spacing: 4
                                                            Rectangle { width: 54; height: 6; radius: 3; color: stTile.tp.text; opacity: 0.85 }
                                                            Rectangle { width: 36; height: 5; radius: 2.5; color: stTile.tp.dim; opacity: 0.7 }
                                                        }
                                                    }
                                                    Rectangle {
                                                        anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter
                                                        width: stTile.modelData.sw === "fluent" ? 26 : 30
                                                        height: stTile.modelData.sw === "fluent" ? 13 : 17
                                                        radius: height / 2
                                                        color: stTile.tAccent
                                                        Rectangle {
                                                            width: parent.height - 5; height: width; radius: width / 2
                                                            anchors.verticalCenter: parent.verticalCenter; anchors.right: parent.right; anchors.rightMargin: 2.5
                                                            color: "#ffffff"
                                                        }
                                                    }
                                                }
                                                Column {
                                                    anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: 12
                                                    anchors.rightMargin: 38
                                                    spacing: 1
                                                    Text { width: parent.width; text: stTile.modelData.name; color: stTile.tp.text; font.family: stTile.modelData.font; font.pixelSize: 13; font.bold: true; elide: Text.ElideRight }
                                                    Text { width: parent.width; text: stTile.modelData.sub; color: stTile.tp.dim; font.family: stTile.modelData.font; font.pixelSize: 10; elide: Text.ElideRight }
                                                }
                                                Rectangle {
                                                    visible: stTile.isSel
                                                    anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: 10
                                                    width: 22; height: 22; radius: 11; color: root.accent
                                                    Text { anchors.centerIn: parent; text: ""; color: root.onAccent; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 10 }
                                                }
                                                MouseArea { id: stM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.applyPreset(stTile.modelData.id) }
                                            }
                                        }
                                    }
                                }

                                // --- Цвет ---
                                SCard {
                                    ui: root
                                    title: "Color"
                                    subtitle: "Theme mode, accent color and Material You dynamic color"
                                    icon: ""

                                    SRow {
                                        ui: root
                                        title: "Theme mode"
                                        subtitle: (root.sty.id === "system" && !root.dynamicColor) ? "DevX System uses colors from your Theme"
                                                  : (root.colorMode === "auto" ? ("Dark from " + root.pad2(root.autoDarkFrom) + ":00 to " + root.pad2(root.autoDarkTo) + ":00") : "")
                                        Repeater {
                                            model: [ { id: "light", t: "Light", i: "" }, { id: "dark", t: "Dark", i: "" }, { id: "auto", t: "Auto", i: "" } ]
                                            delegate: SChip { required property var modelData; ui: root; text: modelData.t; icon: modelData.i; selected: root.colorMode === modelData.id; onClicked: root.colorMode = modelData.id }
                                        }
                                    }
                                    SRow {
                                        visible: root.colorMode === "auto"
                                        ui: root
                                        title: "Dark hours"
                                        subtitle: "Switches by itself with the time of day"
                                        SStepper { ui: root; value: root.autoDarkFrom; from: 0; to: 23; suffix: ":00"; onEdited: (v) => root.autoDarkFrom = v }
                                        SText { ui: root; text: "→"; dim: true }
                                        SStepper { ui: root; value: root.autoDarkTo; from: 0; to: 23; suffix: ":00"; onEdited: (v) => root.autoDarkTo = v }
                                    }
                                    SRow {
                                        ui: root
                                        title: "Accent source"
                                        Repeater {
                                            model: [ { id: "preset", t: "Style" }, { id: "system", t: "Theme" }, { id: "custom", t: "Custom" } ]
                                            delegate: SChip { required property var modelData; ui: root; text: modelData.t; selected: root.accentMode === modelData.id; onClicked: root.accentMode = modelData.id }
                                        }
                                    }
                                    Flow {
                                        Layout.fillWidth: true
                                        spacing: 8
                                        Repeater {
                                            model: root.accentSwatches
                                            delegate: Rectangle {
                                                id: swTile
                                                required property string modelData
                                                readonly property bool isSel: root.accentMode === "custom" && Qt.colorEqual(root.customAccent, modelData)
                                                width: 34; height: 34
                                                radius: root.iconKind === "square" ? 6 : 17
                                                color: modelData
                                                border.width: isSel ? 3 : 0
                                                border.color: root.cText
                                                scale: (swM.containsMouse && root.hoverFx) ? 1.12 : 1.0
                                                Behavior on scale { NumberAnimation { duration: root.dur(180); easing.type: root.easeEmph; easing.overshoot: root.overshoot } }
                                                Text { visible: swTile.isSel; anchors.centerIn: parent; text: ""; color: root.onColor(swTile.modelData); font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 12 }
                                                MouseArea { id: swM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { root.customAccent = swTile.modelData; root.accentMode = "custom" } }
                                            }
                                        }
                                    }
                                    SRow {
                                        ui: root
                                        title: "Custom hue"
                                        subtitle: "Drag across the rainbow · " + root.customAccent.toString()
                                        Rectangle { width: 24; height: 24; radius: 12; color: root.customAccent; border.width: 2; border.color: root.glass(root.cText, 0.3) }
                                    }
                                    Rectangle {
                                        id: hueBar
                                        Layout.fillWidth: true
                                        height: 22
                                        radius: root.r(11)
                                        gradient: Gradient {
                                            orientation: Gradient.Horizontal
                                            GradientStop { position: 0.00; color: "#ff0000" }
                                            GradientStop { position: 0.17; color: "#ffff00" }
                                            GradientStop { position: 0.33; color: "#00ff00" }
                                            GradientStop { position: 0.50; color: "#00ffff" }
                                            GradientStop { position: 0.67; color: "#0000ff" }
                                            GradientStop { position: 0.83; color: "#ff00ff" }
                                            GradientStop { position: 1.00; color: "#ff0000" }
                                        }
                                        Rectangle {
                                            width: 8; height: 30; radius: 4
                                            anchors.verticalCenter: parent.verticalCenter
                                            x: Math.max(0, root.customAccent.hslHue) * (hueBar.width - width)
                                            color: "#ffffff"; border.width: 2; border.color: "#000000"
                                        }
                                        MouseArea {
                                            anchors.fill: parent; preventStealing: true; cursorShape: Qt.PointingHandCursor
                                            function pick(mx) {
                                                const h = Math.max(0, Math.min(0.999, mx / width))
                                                root.customAccent = Qt.hsla(h, 0.78, 0.58, 1)
                                                root.accentMode = "custom"
                                            }
                                            onPressed: (m) => pick(m.x)
                                            onPositionChanged: (m) => { if (pressed) pick(m.x) }
                                        }
                                    }
                                    SRow {
                                        ui: root
                                        title: "Dynamic color (Material You)"
                                        subtitle: "Tint backgrounds and cards with the accent hue"
                                        SToggle { ui: root; checked: root.dynamicColor; onToggled: (v) => root.dynamicColor = v }
                                    }
                                }

                                // --- Микро-фильтр ---
                                SCard {
                                    ui: root
                                    title: "Fine-tuning"
                                    subtitle: "Micro-filter on top of any style: mix One UI shapes with Fluent switches, iOS motion — anything"
                                    icon: ""

                                    SRow {
                                        ui: root
                                        title: "Corner roundness"
                                        subtitle: root.radiusOverride < 0 ? ("From style · " + root.sty.r.toFixed(2) + "x") : (root.radiusOverride.toFixed(2) + "x")
                                        SButton { ui: root; visible: root.radiusOverride >= 0; primary: false; text: "Reset"; onClicked: root.radiusOverride = -1 }
                                    }
                                    SSlider { ui: root; from: 0; to: 2; stepSize: 0.05; value: root.rMul; onMoved: (v) => root.radiusOverride = v }

                                    SRow {
                                        ui: root
                                        title: "Window transparency"
                                        subtitle: root.solid ? "Off — solid surfaces / performance mode" : (Math.round((1 - root.panelAlpha) * 100) + "% see-through")
                                        SButton { ui: root; visible: root.opacityOverride >= 0; primary: false; text: "Reset"; onClicked: root.opacityOverride = -1 }
                                    }
                                    SSlider { ui: root; enabled: !root.solid; opacity: enabled ? 1.0 : 0.4; from: 0.5; to: 1.0; stepSize: 0.01; value: root.panelAlpha; onMoved: (v) => root.opacityOverride = v }

                                    SRow { ui: root; title: "Text size"; subtitle: Math.round(root.fontScale * 100) + "%" }
                                    SSlider { ui: root; from: 0.8; to: 1.35; stepSize: 0.05; value: root.fontScale; onMoved: (v) => root.fontScale = v }

                                    SRow {
                                        ui: root
                                        title: "Density"
                                        Repeater {
                                            model: [ { id: "compact", t: "Compact" }, { id: "normal", t: "Normal" }, { id: "comfy", t: "Comfy" } ]
                                            delegate: SChip { required property var modelData; ui: root; text: modelData.t; selected: root.density === modelData.id; onClicked: root.density = modelData.id }
                                        }
                                    }
                                    SRow {
                                        ui: root
                                        title: "Window size"
                                        Repeater {
                                            model: [ { v: 0.85, t: "S" }, { v: 1.0, t: "M" }, { v: 1.15, t: "L" }, { v: 1.3, t: "XL" } ]
                                            delegate: SChip { required property var modelData; ui: root; text: modelData.t; selected: Math.abs(root.winScale - modelData.v) < 0.01; onClicked: root.winScale = modelData.v }
                                        }
                                    }

                                    SText { ui: root; text: "Icon shape"; size: 13; font.weight: Font.Medium }
                                    Flow {
                                        Layout.fillWidth: true; spacing: 8
                                        Repeater {
                                            model: [ { id: "preset", t: "Auto" }, { id: "circle", t: "Circle" }, { id: "squircle", t: "Squircle" }, { id: "square", t: "Square" }, { id: "plain", t: "Plain" } ]
                                            delegate: SChip { required property var modelData; ui: root; text: modelData.t; selected: root.iconStyle === modelData.id; onClicked: root.iconStyle = modelData.id }
                                        }
                                    }
                                    SText { ui: root; text: "Selection style"; size: 13; font.weight: Font.Medium }
                                    Flow {
                                        Layout.fillWidth: true; spacing: 8
                                        Repeater {
                                            model: [ { id: "preset", t: "Auto" }, { id: "tint", t: "Tint (One UI)" }, { id: "fill", t: "Pill (M3 / iOS)" }, { id: "indicator", t: "Bar (Fluent)" }, { id: "outline", t: "Outline (Nothing)" } ]
                                            delegate: SChip { required property var modelData; ui: root; text: modelData.t; selected: root.selStyle === modelData.id; onClicked: root.selStyle = modelData.id }
                                        }
                                    }
                                    SText { ui: root; text: "Switches & sliders"; size: 13; font.weight: Font.Medium }
                                    Flow {
                                        Layout.fillWidth: true; spacing: 8
                                        Repeater {
                                            model: [ { id: "preset", t: "Auto" }, { id: "m3", t: "Material 3" }, { id: "oneui", t: "One UI" }, { id: "ios", t: "iOS" }, { id: "fluent", t: "Fluent" } ]
                                            delegate: SChip { required property var modelData; ui: root; text: modelData.t; selected: root.switchStyle === modelData.id; onClicked: root.switchStyle = modelData.id }
                                        }
                                    }
                                    SText { ui: root; text: "Font · now: " + root.fontUi; size: 13; font.weight: Font.Medium }
                                    Flow {
                                        Layout.fillWidth: true; spacing: 8
                                        Repeater {
                                            model: ["", "Inter", "Roboto", "Google Sans", "SF Pro Display", "Noto Sans", "Ubuntu", "Cantarell", "JetBrains Mono"]
                                            delegate: SChip { required property string modelData; ui: root; text: modelData === "" ? "From style" : modelData; selected: root.fontOverride === modelData; onClicked: root.fontOverride = modelData }
                                        }
                                    }
                                    SField { ui: root; placeholder: "Any installed font family, then Enter"; onAccepted: (v) => { if (v.trim() !== "") root.fontOverride = v.trim() } }

                                    SRow {
                                        ui: root
                                        title: "Solid surfaces"
                                        subtitle: "No transparency — less work for the compositor"
                                        SToggle { ui: root; checked: root.solidSurfaces; onToggled: (v) => root.solidSurfaces = v }
                                    }
                                    RowLayout {
                                        Layout.fillWidth: true
                                        Item { Layout.fillWidth: true }
                                        SButton { ui: root; primary: false; icon: ""; text: "Reset fine-tuning"; onClicked: root.resetMicro() }
                                    }
                                }
                            }
                        }

                        // ==========================================
                        // ВКЛАДКА 5: MOTION — анимации и производительность
                        // ==========================================
                        Flickable {
                            id: motFlick
                            visible: root.currentTab === 5
                            anchors.fill: parent
                            opacity: root.tabReveal
                            contentHeight: motCol.implicitHeight + 8
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds
                            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                            ColumnLayout {
                                id: motCol
                                width: motFlick.width - 10
                                spacing: 12

                                SCard {
                                    ui: root
                                    title: "Animation style"
                                    subtitle: root.reduceMotion ? "Reduce motion is on — using Minimal"
                                              : (root.animProfile === "auto" ? ("Auto — follows " + root.sty.name + ": " + root.mot.name) : (root.mot.name + " · " + root.mot.sub))
                                    icon: ""

                                    GridLayout {
                                        id: animGrid
                                        Layout.fillWidth: true
                                        columns: Math.max(2, Math.floor((motCol.width - 32) / 200))
                                        columnSpacing: 10
                                        rowSpacing: 10

                                        Repeater {
                                            model: [{ id: "auto", name: "Auto", sub: "Follow the system style", mul: 1, std: Easing.OutCubic, emph: Easing.OutBack, ov: 1 }].concat(root.animProfiles)
                                            delegate: Rectangle {
                                                id: apTile
                                                required property var modelData
                                                readonly property bool isSel: root.animProfile === modelData.id
                                                readonly property var prof: modelData.id === "auto" ? root.findById(root.animProfiles, root.sty.anim, 0) : modelData
                                                Layout.fillWidth: true
                                                Layout.preferredHeight: 86
                                                radius: root.r(20)
                                                color: isSel ? root.glass(root.accent, 0.18) : (apM.containsMouse ? root.glass(root.cText, 0.06) : root.glass(root.cBg, 0.55))
                                                border.width: isSel ? 1.5 : 0
                                                border.color: root.accent
                                                Behavior on color { ColorAnimation { duration: root.dur(150) } }

                                                Column {
                                                    anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 12
                                                    spacing: 1
                                                    Text { width: parent.width; text: apTile.modelData.name; color: apTile.isSel ? root.accent : root.cText; font.family: root.fontUi; font.pixelSize: root.fs(13); font.bold: true; elide: Text.ElideRight }
                                                    Text { width: parent.width; text: apTile.modelData.sub; color: root.cTextDim; font.family: root.fontUi; font.pixelSize: root.fs(10); elide: Text.ElideRight }
                                                }

                                                // Живое демо кривой: шарик едет с easing этого профиля (только при наведении / выборе)
                                                Item {
                                                    id: lane
                                                    anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: 12
                                                    height: 14
                                                    Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 2; radius: 1; color: root.glass(root.cText, 0.14) }
                                                    Rectangle { id: ball; width: 14; height: 14; radius: 7; color: root.accent; anchors.verticalCenter: parent.verticalCenter; x: 0 }
                                                    SequentialAnimation {
                                                        running: (apM.containsMouse || apTile.isSel) && root.open && root.currentTab === 5 && apTile.prof.mul > 0
                                                        loops: Animation.Infinite
                                                        onRunningChanged: if (!running) ball.x = 0
                                                        NumberAnimation { target: ball; property: "x"; from: 0; to: Math.max(0, lane.width - ball.width); duration: Math.max(1, Math.round(560 * apTile.prof.mul * Math.max(0.25, root.animSpeed))); easing.type: apTile.prof.emph; easing.overshoot: apTile.prof.ov * root.overshootMul }
                                                        PauseAnimation { duration: 450 }
                                                        NumberAnimation { target: ball; property: "x"; to: 0; duration: Math.max(1, Math.round(420 * apTile.prof.mul * Math.max(0.25, root.animSpeed))); easing.type: apTile.prof.std }
                                                        PauseAnimation { duration: 350 }
                                                    }
                                                }
                                                MouseArea { id: apM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.animProfile = apTile.modelData.id }
                                            }
                                        }
                                    }
                                }

                                SCard {
                                    ui: root
                                    title: "Speed"
                                    subtitle: root.durMul === 0 ? "Animations are off" : ("Duration scale " + root.animSpeed.toFixed(2) + "x · effective " + root.durMul.toFixed(2) + "x")
                                    icon: ""
                                    Flow {
                                        Layout.fillWidth: true; spacing: 8
                                        Repeater {
                                            model: [0, 0.5, 0.75, 1.0, 1.25, 1.5, 2.0, 3.0]
                                            delegate: SChip { required property real modelData; ui: root; text: modelData === 0 ? "Off" : (modelData + "x"); selected: Math.abs(root.animSpeed - modelData) < 0.01; onClicked: root.animSpeed = modelData }
                                        }
                                    }
                                    SSlider { ui: root; from: 0; to: 3; stepSize: 0.05; value: root.animSpeed; onMoved: (v) => root.animSpeed = v }
                                    SRow { ui: root; title: "Bounce strength"; subtitle: "Spring overshoot " + root.overshoot.toFixed(2) }
                                    SSlider { ui: root; from: 0; to: 2.5; stepSize: 0.05; value: root.overshootMul; onMoved: (v) => root.overshootMul = v }
                                }

                                SCard {
                                    ui: root
                                    title: "Effects"
                                    subtitle: "Choose exactly what animates"
                                    icon: ""
                                    SRow {
                                        ui: root
                                        title: "Window open / close"
                                        subtitle: "Scale " + root.mot.openScale + (root.mot.openY > 0 ? " + slide up" : "") + " + fade"
                                        SToggle { ui: root; checked: root.animWindow; onToggled: (v) => root.animWindow = v }
                                    }
                                    SRow {
                                        ui: root
                                        title: "Page transitions"
                                        subtitle: "Now: " + root.tabAnim
                                        SToggle { ui: root; checked: root.animTabs; onToggled: (v) => root.animTabs = v }
                                    }
                                    Flow {
                                        visible: root.animTabs
                                        Layout.fillWidth: true; spacing: 8
                                        Repeater {
                                            model: [ { id: "auto", t: "Auto" }, { id: "fade", t: "Fade" }, { id: "slideUp", t: "Slide up" }, { id: "slideX", t: "Shared axis" }, { id: "zoom", t: "Zoom" }, { id: "none", t: "None" } ]
                                            delegate: SChip {
                                                required property var modelData
                                                ui: root; text: modelData.t; selected: root.tabAnimOverride === modelData.id
                                                onClicked: { root.tabAnimOverride = modelData.id; root.tabReveal = 0.0; tabRevealAnim.restart() }
                                            }
                                        }
                                    }
                                    SRow {
                                        ui: root
                                        title: "Hover & press effects"
                                        subtitle: "Buttons grow under the cursor and squish when pressed"
                                        SToggle { ui: root; checked: root.animHover; onToggled: (v) => root.animHover = v }
                                    }
                                    SRow {
                                        ui: root
                                        title: "Reduce motion"
                                        subtitle: "Accessibility: short fades only, no bounce"
                                        SToggle { ui: root; checked: root.reduceMotion; onToggled: (v) => root.reduceMotion = v }
                                    }
                                    RowLayout {
                                        Layout.fillWidth: true; spacing: 8
                                        SButton { ui: root; primary: false; icon: ""; text: "Replay window animation"; onClicked: root.replayWindowAnim() }
                                        Item { Layout.fillWidth: true }
                                        SButton { ui: root; primary: false; icon: ""; text: "Reset motion"; onClicked: root.resetMotion() }
                                    }
                                }

                                SCard {
                                    ui: root
                                    title: "Performance"
                                    subtitle: "Make it fly on any PC — from an old laptop to a gaming rig"
                                    icon: ""
                                    SRow {
                                        ui: root
                                        title: "Performance mode"
                                        subtitle: "Solid surfaces, shorter animations, no hover effects, hidden pages unloaded"
                                        SToggle { ui: root; checked: root.perfMode; onToggled: (v) => root.perfMode = v }
                                    }
                                    SRow {
                                        ui: root
                                        title: "Lazy pages"
                                        subtitle: "Heavy widget previews are created only when you open that tab"
                                        SToggle { ui: root; checked: root.lazyPages; onToggled: (v) => root.lazyPages = v }
                                    }
                                    SRow {
                                        ui: root
                                        title: "FPS counter"
                                        subtitle: "Real frame rate in the header"
                                        SToggle { ui: root; checked: root.showFps; onToggled: (v) => root.showFps = v }
                                    }
                                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: root.glass(root.cText, 0.08) }
                                    SRow {
                                        ui: root
                                        title: "Auto-tune for this PC"
                                        subtitle: root.hwInfo !== "" ? (root.hwInfo + "  →  recommended: " + root.hwTier) : "Detect CPU / RAM and pick the best profile"
                                        SButton { ui: root; primary: false; icon: ""; text: root.hwInfo === "" ? "Detect" : "Re-detect"; onClicked: { hwProc.running = false; hwProc.running = true } }
                                    }
                                    RowLayout {
                                        Layout.fillWidth: true; spacing: 8
                                        Repeater {
                                            model: [ { id: "lite", t: "Lite", s: "Old / weak PC", i: "" }, { id: "balanced", t: "Balanced", s: "Most laptops", i: "" }, { id: "ultra", t: "Ultra", s: "Strong GPU", i: "" } ]
                                            delegate: Rectangle {
                                                id: tierTile
                                                required property var modelData
                                                readonly property bool rec: root.hwTier === modelData.id
                                                Layout.fillWidth: true
                                                Layout.preferredHeight: 64
                                                radius: root.r(20)
                                                color: tierM.containsMouse ? root.glass(root.accent, 0.16) : root.glass(root.cBg, 0.55)
                                                border.width: rec ? 1.5 : 0
                                                border.color: root.accent
                                                Behavior on color { ColorAnimation { duration: root.dur(150) } }
                                                Row {
                                                    anchors.centerIn: parent; spacing: 10
                                                    Text { anchors.verticalCenter: parent.verticalCenter; text: tierTile.modelData.i; color: root.accent; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 18 }
                                                    Column {
                                                        anchors.verticalCenter: parent.verticalCenter
                                                        Text { text: tierTile.modelData.t + (tierTile.rec ? "  ★" : ""); color: root.cText; font.family: root.fontUi; font.pixelSize: root.fs(13); font.bold: true }
                                                        Text { text: tierTile.modelData.s; color: root.cTextDim; font.family: root.fontUi; font.pixelSize: root.fs(10) }
                                                    }
                                                }
                                                MouseArea { id: tierM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.applyTier(tierTile.modelData.id) }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // ==========================================
                        // ВКЛАДКА 6: POWER — выключение экрана по времени + таймер выключения
                        // ==========================================
                        Flickable {
                            id: pwrFlick
                            visible: root.currentTab === 6
                            anchors.fill: parent
                            opacity: root.tabReveal
                            contentHeight: pwrCol.implicitHeight + 8
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds
                            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                            ColumnLayout {
                                id: pwrCol
                                width: pwrFlick.width - 10
                                spacing: 12

                                // --- Статус ---
                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 104
                                    radius: root.r(26)
                                    gradient: Gradient {
                                        orientation: Gradient.Horizontal
                                        GradientStop { position: 0.0; color: root.glass(root.accent, 0.3) }
                                        GradientStop { position: 1.0; color: root.glass(root.accent, 0.07) }
                                    }
                                    RowLayout {
                                        anchors.fill: parent; anchors.margins: 18; spacing: 16
                                        Rectangle {
                                            Layout.preferredWidth: 60; Layout.preferredHeight: 60
                                            radius: root.iconKind === "circle" ? 30 : root.r(18)
                                            color: root.accent
                                            Text { anchors.centerIn: parent; text: root.keepAwake ? "" : ""; color: root.onAccent; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 24 }
                                        }
                                        ColumnLayout {
                                            Layout.fillWidth: true; spacing: 2
                                            Text {
                                                Layout.fillWidth: true; elide: Text.ElideRight
                                                text: !root.idleEnabled ? "Idle management is off"
                                                      : (root.keepAwake ? ("Keeping awake" + (root.keepAwakeUntil > 0 ? " until " + root.fmtClock(root.keepAwakeUntil) : ""))
                                                      : (root.effScreenOff > 0 ? ("Screen turns off after " + root.fmtDur(root.effScreenOff)) : "Screen never turns off"))
                                                color: root.cText; font.family: root.fontUi; font.pixelSize: root.fs(17); font.bold: true
                                            }
                                            Text {
                                                Layout.fillWidth: true; elide: Text.ElideRight
                                                text: (root.adaptiveIdle ? (root.isNight ? "Night schedule · " : "Day schedule · ") : "")
                                                      + "Lock " + root.fmtDur(root.lockSec) + " · Sleep " + root.fmtDur(root.suspendSec) + " · " + root.compositor
                                                color: root.cTextDim; font.family: root.fontUi; font.pixelSize: root.fs(12)
                                            }
                                        }
                                        SButton { ui: root; icon: ""; text: "Power menu"; tint: root.cDanger; onClicked: root.openPowerMenu() }
                                    }
                                }

                                // --- Тайм-аут экрана ---
                                SCard {
                                    ui: root
                                    title: "Screen timeout"
                                    subtitle: "Turn off the display, lock and sleep when you're away"
                                    icon: ""
                                    SRow {
                                        ui: root
                                        title: "Manage idle from this panel"
                                        subtitle: "Uses ext-idle-notify (any wlroots compositor). Disable hypridle / swayidle to avoid doubles"
                                        SToggle { ui: root; checked: root.idleEnabled; onToggled: (v) => root.idleEnabled = v }
                                    }
                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 10
                                        enabled: root.idleEnabled
                                        opacity: enabled ? 1.0 : 0.45
                                        Behavior on opacity { NumberAnimation { duration: root.dur(200) } }

                                        SRow { ui: root; title: "Turn off screen after"; subtitle: root.fmtDur(root.screenOffSec) + (root.adaptiveIdle ? " (day)" : "") }
                                        Flow {
                                            Layout.fillWidth: true; spacing: 8
                                            Repeater {
                                                model: root.screenPresets
                                                delegate: SChip { required property int modelData; ui: root; text: root.fmtDur(modelData); selected: root.screenOffSec === modelData; onClicked: root.screenOffSec = modelData }
                                            }
                                        }
                                        SSlider { ui: root; from: 0; to: 120; stepSize: 1; value: root.screenOffSec / 60; onMoved: (v) => root.screenOffSec = Math.round(v) * 60 }

                                        SRow { ui: root; title: "Lock after"; subtitle: root.fmtDur(root.lockSec) }
                                        Flow {
                                            Layout.fillWidth: true; spacing: 8
                                            Repeater {
                                                model: root.lockPresets
                                                delegate: SChip { required property int modelData; ui: root; text: root.fmtDur(modelData); selected: root.lockSec === modelData; onClicked: root.lockSec = modelData }
                                            }
                                        }
                                        SRow { ui: root; title: "Sleep after"; subtitle: root.fmtDur(root.suspendSec) }
                                        Flow {
                                            Layout.fillWidth: true; spacing: 8
                                            Repeater {
                                                model: root.sleepPresets
                                                delegate: SChip { required property int modelData; ui: root; text: root.fmtDur(modelData); selected: root.suspendSec === modelData; onClicked: root.suspendSec = modelData }
                                            }
                                        }
                                        SRow {
                                            ui: root
                                            title: "Respect apps that block idle"
                                            subtitle: "Videos, games and calls keep the screen on"
                                            SToggle { ui: root; checked: root.respectInhibit; onToggled: (v) => root.respectInhibit = v }
                                        }
                                    }
                                }

                                // --- По времени суток ---
                                SCard {
                                    ui: root
                                    title: "Adaptive by time of day"
                                    subtitle: "Different screen timeout at night. Now: " + (root.isNight && root.adaptiveIdle ? "night" : "day") + " → " + root.fmtDur(root.effScreenOff)
                                    icon: ""
                                    SRow {
                                        ui: root
                                        title: "Use night schedule"
                                        SToggle { ui: root; checked: root.adaptiveIdle; onToggled: (v) => root.adaptiveIdle = v }
                                    }
                                    ColumnLayout {
                                        visible: root.adaptiveIdle
                                        Layout.fillWidth: true
                                        spacing: 10
                                        SRow {
                                            ui: root
                                            title: "Night hours"
                                            subtitle: root.pad2(root.nightFrom) + ":00 – " + root.pad2(root.nightTo) + ":00"
                                            SStepper { ui: root; value: root.nightFrom; from: 0; to: 23; suffix: ":00"; onEdited: (v) => root.nightFrom = v }
                                            SText { ui: root; text: "→"; dim: true }
                                            SStepper { ui: root; value: root.nightTo; from: 0; to: 23; suffix: ":00"; onEdited: (v) => root.nightTo = v }
                                        }
                                        SRow { ui: root; title: "Night screen timeout"; subtitle: root.fmtDur(root.nightScreenOffSec) }
                                        Flow {
                                            Layout.fillWidth: true; spacing: 8
                                            Repeater {
                                                model: [15, 30, 60, 120, 300, 600]
                                                delegate: SChip { required property int modelData; ui: root; text: root.fmtDur(modelData); selected: root.nightScreenOffSec === modelData; onClicked: root.nightScreenOffSec = modelData }
                                            }
                                        }
                                        // Шкала суток: подсвечены ночные часы, рамка — текущий час
                                        Item {
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: 34
                                            Row {
                                                id: dayRow
                                                anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                                                height: 16; spacing: 2
                                                Repeater {
                                                    model: 24
                                                    delegate: Rectangle {
                                                        required property int index
                                                        width: (dayRow.width - 46) / 24; height: 16; radius: 3
                                                        color: root.inRange(index, root.nightFrom, root.nightTo) ? root.glass(root.accent, 0.75) : root.glass(root.cText, 0.12)
                                                        border.width: index === root.nowHour ? 2 : 0
                                                        border.color: root.cText
                                                    }
                                                }
                                            }
                                            Text { anchors.left: parent.left; anchors.bottom: parent.bottom; text: "00:00"; color: root.cTextDim; font.family: root.fontUi; font.pixelSize: 10 }
                                            Text { anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom; text: "12:00"; color: root.cTextDim; font.family: root.fontUi; font.pixelSize: 10 }
                                            Text { anchors.right: parent.right; anchors.bottom: parent.bottom; text: "24:00"; color: root.cTextDim; font.family: root.fontUi; font.pixelSize: 10 }
                                        }
                                    }
                                }

                                // --- Не выключать ---
                                SCard {
                                    ui: root
                                    title: "Keep awake"
                                    subtitle: root.keepAwake
                                              ? (root.keepAwakeUntil > 0 ? ("On until " + root.fmtClock(root.keepAwakeUntil) + " · " + root.fmtLeft(Math.max(0, root.keepAwakeUntil - root.nowMs)) + " left") : "On until you turn it off")
                                              : "Like Caffeine — pauses screen-off, lock and sleep"
                                    icon: ""
                                    SRow {
                                        ui: root
                                        title: "Keep the screen on"
                                        SToggle { ui: root; checked: root.keepAwake; onToggled: (v) => root.setKeepAwake(v ? 0 : -1) }
                                    }
                                    Flow {
                                        Layout.fillWidth: true; spacing: 8
                                        Repeater {
                                            model: [ { m: 30, t: "30 min" }, { m: 60, t: "1 h" }, { m: 120, t: "2 h" }, { m: 240, t: "4 h" }, { m: 0, t: "∞ Until off" } ]
                                            delegate: SChip { required property var modelData; ui: root; icon: ""; text: modelData.t; onClicked: root.setKeepAwake(modelData.m) }
                                        }
                                    }
                                }

                                // --- Таймер выключения ---
                                SCard {
                                    ui: root
                                    title: "Shutdown timer"
                                    subtitle: root.schedTarget > 0 ? (root.actionInfo(root.schedAction).name + " at " + root.fmtClock(root.schedTarget))
                                                                   : "Schedule shut down, restart, sleep or screen off"
                                    icon: ""

                                    // Активный таймер — кольцо обратного отсчёта
                                    RowLayout {
                                        visible: root.schedTarget > 0
                                        Layout.fillWidth: true
                                        spacing: 18
                                        Item {
                                            Layout.preferredWidth: 132; Layout.preferredHeight: 132
                                            Canvas {
                                                id: schedRing
                                                anchors.fill: parent
                                                property real p: root.schedProgress
                                                property color c1: root.accent
                                                property color c2: root.glass(root.cText, 0.12)
                                                Behavior on p { NumberAnimation { duration: 900 } }
                                                onPChanged: requestPaint()
                                                onC1Changed: requestPaint()
                                                onC2Changed: requestPaint()
                                                onPaint: {
                                                    const ctx = getContext("2d"); ctx.reset()
                                                    const cx = width / 2, cy = height / 2, rr = Math.min(width, height) / 2 - 8
                                                    ctx.lineWidth = 10; ctx.lineCap = "round"
                                                    ctx.strokeStyle = c2; ctx.beginPath(); ctx.arc(cx, cy, rr, 0, Math.PI * 2); ctx.stroke()
                                                    if (p < 1) { ctx.strokeStyle = c1; ctx.beginPath(); ctx.arc(cx, cy, rr, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * (1 - p)); ctx.stroke() }
                                                }
                                            }
                                            Column {
                                                anchors.centerIn: parent
                                                Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.fmtLeft(root.schedLeftMs); color: root.cText; font.family: root.fontUi; font.pixelSize: root.fs(22); font.bold: true }
                                                Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.actionInfo(root.schedAction).name; color: root.cTextDim; font.family: root.fontUi; font.pixelSize: root.fs(11) }
                                            }
                                        }
                                        ColumnLayout {
                                            Layout.fillWidth: true; spacing: 10
                                            Text {
                                                Layout.fillWidth: true; wrapMode: Text.WordWrap
                                                text: root.actionInfo(root.schedAction).name + " at " + root.fmtClock(root.schedTarget)
                                                color: root.cText; font.family: root.fontUi; font.pixelSize: root.fs(16); font.bold: true
                                            }
                                            Text {
                                                Layout.fillWidth: true; wrapMode: Text.WordWrap
                                                text: "A notification comes 1 minute before, then a " + Math.max(15, root.confirmSec) + " s countdown you can cancel."
                                                color: root.cTextDim; font.family: root.fontUi; font.pixelSize: root.fs(12)
                                            }
                                            Flow {
                                                Layout.fillWidth: true; spacing: 8
                                                SButton { ui: root; primary: false; text: "+5 min"; onClicked: root.extendSchedule(5) }
                                                SButton { ui: root; primary: false; text: "+15 min"; onClicked: root.extendSchedule(15) }
                                                SButton { ui: root; primary: false; text: "+1 h"; onClicked: root.extendSchedule(60) }
                                                SButton { ui: root; tint: root.cDanger; icon: ""; text: "Cancel timer"; onClicked: root.cancelSchedule() }
                                            }
                                        }
                                    }

                                    // Настройка таймера
                                    ColumnLayout {
                                        visible: root.schedTarget <= 0
                                        Layout.fillWidth: true
                                        spacing: 10
                                        SText { ui: root; text: "Action"; dim: true; size: 12 }
                                        Flow {
                                            Layout.fillWidth: true; spacing: 8
                                            Repeater {
                                                model: root.powerActions.filter(a => a.id !== "uefi")
                                                delegate: SChip { required property var modelData; ui: root; icon: modelData.icon; text: modelData.name; selected: root.schedAction === modelData.id; onClicked: root.schedAction = modelData.id }
                                            }
                                        }
                                        SRow {
                                            ui: root
                                            title: "When"
                                            SChip { ui: root; icon: ""; text: "In…"; selected: root.schedMode === "in"; onClicked: root.schedMode = "in" }
                                            SChip { ui: root; icon: ""; text: "At time"; selected: root.schedMode === "at"; onClicked: root.schedMode = "at" }
                                        }
                                        ColumnLayout {
                                            visible: root.schedMode === "in"
                                            Layout.fillWidth: true
                                            spacing: 10
                                            Flow {
                                                Layout.fillWidth: true; spacing: 8
                                                Repeater {
                                                    model: root.schedPresets
                                                    delegate: SChip { required property int modelData; ui: root; text: root.fmtDur(modelData * 60); selected: root.schedMinutes === modelData; onClicked: root.schedMinutes = modelData }
                                                }
                                            }
                                            SRow { ui: root; title: "Custom: " + root.fmtDur(root.schedMinutes * 60); subtitle: "Will fire at " + root.fmtClock(root.nowMs + root.schedMinutes * 60000) }
                                            SSlider { ui: root; from: 1; to: 480; stepSize: 1; value: root.schedMinutes; onMoved: (v) => root.schedMinutes = Math.round(v) }
                                        }
                                        SRow {
                                            visible: root.schedMode === "at"
                                            ui: root
                                            title: "Time"
                                            subtitle: "If that time already passed today — tomorrow"
                                            SStepper { ui: root; value: root.schedAtH; from: 0; to: 23; onEdited: (v) => root.schedAtH = v }
                                            SText { ui: root; text: ":"; size: 16 }
                                            SStepper { ui: root; value: root.schedAtM; from: 0; to: 59; step: 5; onEdited: (v) => root.schedAtM = v }
                                        }
                                        RowLayout {
                                            Layout.fillWidth: true
                                            Item { Layout.fillWidth: true }
                                            SButton { ui: root; icon: ""; text: "Start timer"; onClicked: root.startSchedule() }
                                        }
                                    }
                                }

                                // --- Действия питания ---
                                SCard {
                                    ui: root
                                    title: "Power actions"
                                    subtitle: "Dangerous actions ask for confirmation with a countdown"
                                    icon: ""
                                    GridLayout {
                                        id: paGrid
                                        Layout.fillWidth: true
                                        columns: Math.max(2, Math.min(4, Math.floor((pwrCol.width - 32) / 140)))
                                        columnSpacing: 10
                                        rowSpacing: 10
                                        Repeater {
                                            model: root.powerActions
                                            delegate: Rectangle {
                                                id: paTile
                                                required property var modelData
                                                Layout.fillWidth: true
                                                Layout.preferredHeight: 84
                                                radius: root.r(22)
                                                color: paM.containsMouse ? Qt.alpha(modelData.color, 0.22) : root.glass(root.cBg, 0.55)
                                                scale: paM.pressed ? 0.95 : 1.0
                                                Behavior on color { ColorAnimation { duration: root.dur(150) } }
                                                Behavior on scale { NumberAnimation { duration: root.dur(200); easing.type: root.easeEmph; easing.overshoot: root.overshoot } }
                                                Column {
                                                    anchors.centerIn: parent; spacing: 6
                                                    Rectangle {
                                                        anchors.horizontalCenter: parent.horizontalCenter
                                                        width: 36; height: 36
                                                        radius: root.iconKind === "circle" ? 18 : (root.iconKind === "square" ? 6 : 11)
                                                        color: paTile.modelData.color
                                                        Text { anchors.centerIn: parent; text: paTile.modelData.icon; color: "#ffffff"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 15 }
                                                    }
                                                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: paTile.modelData.name; color: root.cText; font.family: root.fontUi; font.pixelSize: root.fs(12); font.bold: true }
                                                }
                                                MouseArea { id: paM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.requestPower(paTile.modelData.id) }
                                            }
                                        }
                                    }
                                    SRow {
                                        ui: root
                                        title: "Confirmation countdown"
                                        subtitle: root.confirmSec > 0 ? (root.confirmSec + " s to cancel") : "Run immediately"
                                        Repeater {
                                            model: [0, 5, 10, 30, 60]
                                            delegate: SChip { required property int modelData; ui: root; text: modelData === 0 ? "Off" : (modelData + "s"); selected: root.confirmSec === modelData; onClicked: root.confirmSec = modelData }
                                        }
                                    }
                                }

                                // --- Продвинутое ---
                                SCard {
                                    ui: root
                                    title: "Advanced"
                                    subtitle: "Detected compositor: " + root.compositor + ". Override commands if your setup is unusual"
                                    icon: ""
                                    SRow {
                                        ui: root
                                        title: "Custom commands"
                                        SToggle { ui: root; checked: root.showAdvancedPower; onToggled: (v) => root.showAdvancedPower = v }
                                    }
                                    ColumnLayout {
                                        visible: root.showAdvancedPower
                                        Layout.fillWidth: true
                                        spacing: 8
                                        SText { ui: root; text: "Screen off"; dim: true; size: 11 }
                                        SField { ui: root; text: root.cmdScreenOff; placeholder: "default: " + root.powerCmd("screenoff"); onAccepted: (v) => root.cmdScreenOff = v.trim() }
                                        SText { ui: root; text: "Screen on"; dim: true; size: 11 }
                                        SField { ui: root; text: root.cmdScreenOn; placeholder: "default: " + root.powerCmd("screenon"); onAccepted: (v) => root.cmdScreenOn = v.trim() }
                                        SText { ui: root; text: "Lock"; dim: true; size: 11 }
                                        SField { ui: root; text: root.cmdLock; placeholder: "default: hyprlock → swaylock → gtklock → loginctl lock-session"; onAccepted: (v) => root.cmdLock = v.trim() }
                                        RowLayout {
                                            Layout.fillWidth: true; spacing: 8
                                            SText { ui: root; Layout.fillWidth: true; dim: true; size: 11; text: "Keybind: quickshell ipc call settings power" }
                                            SButton { ui: root; primary: false; icon: ""; text: "Test screen off"; onClicked: root.runPower("screenoff") }
                                            SButton { ui: root; primary: false; icon: ""; text: "Test lock"; onClicked: root.runPower("lock") }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // =====================================================================
            // ===  SHUT DOWN MENU (вызывается из сайдбара, Ctrl+P или по IPC)  =====
            // =====================================================================
            Rectangle {
                id: powerOverlay
                anchors.fill: parent
                radius: container.radius
                z: 50
                color: Qt.alpha(root.cBg, 0.82)
                opacity: root.powerMenuOpen ? 1.0 : 0.0
                visible: opacity > 0.01
                Behavior on opacity { NumberAnimation { duration: root.dur(220); easing.type: root.easeStd } }

                MouseArea { anchors.fill: parent; onClicked: root.powerMenuOpen = false }

                Rectangle {
                    id: pmCard
                    anchors.centerIn: parent
                    width: Math.min(parent.width - 60, 660)
                    height: pmCol.implicitHeight + 44
                    radius: root.r(34)
                    color: root.cSurface
                    border.width: 1
                    border.color: root.glass(root.cText, 0.08)
                    scale: root.powerMenuOpen ? 1.0 : root.mot.openScale
                    Behavior on scale { NumberAnimation { duration: root.dur(380); easing.type: root.easeEmph; easing.overshoot: root.overshoot } }

                    MouseArea { anchors.fill: parent }   // клик по карточке не закрывает меню

                    ColumnLayout {
                        id: pmCol
                        anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                        anchors.margins: 22
                        spacing: 16

                        RowLayout {
                            Layout.fillWidth: true
                            ColumnLayout {
                                Layout.fillWidth: true; spacing: 2
                                Text { text: "Power"; color: root.cText; font.family: root.fontUi; font.pixelSize: root.fs(24); font.bold: true }
                                Text {
                                    text: Qt.formatDateTime(new Date(root.nowMs), "dddd, d MMMM · HH:mm") + (root.schedTarget > 0 ? ("  ·  timer " + root.fmtLeft(root.schedLeftMs)) : "")
                                    color: root.cTextDim; font.family: root.fontUi; font.pixelSize: root.fs(12)
                                }
                            }
                            Rectangle {
                                width: 36; height: 36; radius: 18
                                color: pmClose.containsMouse ? root.glass(root.cText, 0.14) : root.glass(root.cText, 0.06)
                                Text { anchors.centerIn: parent; text: ""; color: root.cText; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 13 }
                                MouseArea { id: pmClose; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.powerMenuOpen = false }
                            }
                        }

                        GridLayout {
                            Layout.fillWidth: true
                            columns: 4
                            columnSpacing: 12
                            rowSpacing: 12
                            Repeater {
                                model: root.powerActions
                                delegate: Item {
                                    id: pmItem
                                    required property var modelData
                                    required property int index
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 108
                                    // Каскадное появление кнопок
                                    opacity: root.powerMenuOpen ? 1.0 : 0.0
                                    Behavior on opacity {
                                        SequentialAnimation {
                                            PauseAnimation { duration: root.powerMenuOpen ? root.dur(pmItem.index * 35) : 0 }
                                            NumberAnimation { duration: root.dur(220) }
                                        }
                                    }
                                    transform: Translate {
                                        y: root.powerMenuOpen ? 0 : 22
                                        Behavior on y {
                                            SequentialAnimation {
                                                PauseAnimation { duration: root.powerMenuOpen ? root.dur(pmItem.index * 35) : 0 }
                                                NumberAnimation { duration: root.dur(380); easing.type: root.easeEmph; easing.overshoot: root.overshoot }
                                            }
                                        }
                                    }

                                    Column {
                                        anchors.centerIn: parent
                                        spacing: 8
                                        Rectangle {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            width: 64; height: 64
                                            radius: (root.iconKind === "circle" || root.iconKind === "plain") ? 32 : (root.iconKind === "square" ? 12 : 20)
                                            color: pmM.containsMouse ? pmItem.modelData.color : Qt.alpha(pmItem.modelData.color, 0.16)
                                            scale: pmM.pressed ? 0.9 : ((pmM.containsMouse && root.hoverFx) ? 1.08 : 1.0)
                                            Behavior on color { ColorAnimation { duration: root.dur(160) } }
                                            Behavior on scale { NumberAnimation { duration: root.dur(220); easing.type: root.easeEmph; easing.overshoot: root.overshoot } }
                                            Text { anchors.centerIn: parent; text: pmItem.modelData.icon; color: pmM.containsMouse ? "#ffffff" : pmItem.modelData.color; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 22 }
                                        }
                                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: pmItem.modelData.name; color: root.cText; font.family: root.fontUi; font.pixelSize: root.fs(12); font.weight: Font.Medium }
                                    }
                                    MouseArea { id: pmM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.requestPower(pmItem.modelData.id) }
                                }
                            }
                        }

                        Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: root.glass(root.cText, 0.08) }

                        // Быстрый таймер выключения
                        RowLayout {
                            Layout.fillWidth: true; spacing: 8
                            Text { text: ""; color: root.accent; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 14 }
                            Text { text: root.schedTarget > 0 ? ("Timer: " + root.fmtLeft(root.schedLeftMs)) : "Shut down in"; color: root.cText; font.family: root.fontUi; font.pixelSize: root.fs(13); font.bold: true }
                            Item { Layout.fillWidth: true }
                            Repeater {
                                model: [15, 30, 60, 120]
                                delegate: SChip {
                                    required property int modelData
                                    ui: root; text: root.fmtDur(modelData * 60)
                                    onClicked: { root.schedAction = "poweroff"; root.schedMode = "in"; root.schedMinutes = modelData; root.startSchedule(); root.powerMenuOpen = false }
                                }
                            }
                            SChip { visible: root.schedTarget > 0; ui: root; icon: ""; text: "Cancel"; onClicked: root.cancelSchedule() }
                        }

                        // Быстрая настройка выключения экрана
                        RowLayout {
                            Layout.fillWidth: true; spacing: 8
                            Text { text: ""; color: root.accent; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 14 }
                            Text { text: "Screen off after"; color: root.cText; font.family: root.fontUi; font.pixelSize: root.fs(13); font.bold: true }
                            Item { Layout.fillWidth: true }
                            Repeater {
                                model: [60, 300, 900, 0]
                                delegate: SChip { required property int modelData; ui: root; text: root.fmtDur(modelData); selected: root.screenOffSec === modelData; onClicked: root.screenOffSec = modelData }
                            }
                            SChip { ui: root; icon: ""; text: "More"; onClicked: { root.powerMenuOpen = false; root.switchTab(6) } }
                        }
                    }
                }
            }

            // =====================================================================
            // ===  ПОДТВЕРЖДЕНИЕ С ОБРАТНЫМ ОТСЧЁТОМ  ==============================
            // =====================================================================
            Rectangle {
                id: confirmOverlay
                anchors.fill: parent
                radius: container.radius
                z: 60
                color: Qt.alpha(root.cBg, 0.9)
                opacity: root.pendingAction !== "" ? 1.0 : 0.0
                visible: opacity > 0.01
                Behavior on opacity { NumberAnimation { duration: root.dur(200) } }
                readonly property var info: root.actionInfo(root.pendingAction !== "" ? root.pendingAction : "poweroff")

                MouseArea { anchors.fill: parent }

                ColumnLayout {
                    anchors.centerIn: parent
                    spacing: 18
                    scale: root.pendingAction !== "" ? 1.0 : 0.88
                    Behavior on scale { NumberAnimation { duration: root.dur(360); easing.type: root.easeEmph; easing.overshoot: root.overshoot } }

                    Item {
                        Layout.alignment: Qt.AlignHCenter
                        Layout.preferredWidth: 168; Layout.preferredHeight: 168
                        Canvas {
                            id: confirmRing
                            anchors.fill: parent
                            property real p: root.pendingTotal > 0 ? root.pendingLeft / root.pendingTotal : 0
                            property color c1: confirmOverlay.info.color
                            property color c2: root.glass(root.cText, 0.1)
                            Behavior on p { NumberAnimation { duration: 950 } }
                            onPChanged: requestPaint()
                            onC1Changed: requestPaint()
                            onPaint: {
                                const ctx = getContext("2d"); ctx.reset()
                                const cx = width / 2, cy = height / 2, rr = Math.min(width, height) / 2 - 8
                                ctx.lineWidth = 10; ctx.lineCap = "round"
                                ctx.strokeStyle = c2; ctx.beginPath(); ctx.arc(cx, cy, rr, 0, Math.PI * 2); ctx.stroke()
                                if (p > 0) { ctx.strokeStyle = c1; ctx.beginPath(); ctx.arc(cx, cy, rr, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * p); ctx.stroke() }
                            }
                        }
                        Rectangle {
                            anchors.centerIn: parent
                            width: 100; height: 100; radius: 50
                            color: Qt.alpha(confirmOverlay.info.color, 0.16)
                            Text { anchors.centerIn: parent; text: confirmOverlay.info.icon; color: confirmOverlay.info.color; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 38 }
                        }
                    }
                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: confirmOverlay.info.name + " in " + root.pendingLeft + " s"
                        color: root.cText; font.family: root.fontUi; font.pixelSize: root.fs(26); font.bold: true
                    }
                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: "Save your work. Esc — cancel."
                        color: root.cTextDim; font.family: root.fontUi; font.pixelSize: root.fs(13)
                    }
                    RowLayout {
                        Layout.alignment: Qt.AlignHCenter
                        spacing: 12
                        SButton { ui: root; primary: false; icon: ""; text: "Cancel"; onClicked: root.cancelPending() }
                        SButton { ui: root; tint: confirmOverlay.info.color; icon: confirmOverlay.info.icon; text: confirmOverlay.info.name + " now"; onClicked: root.runPower(root.pendingAction) }
                    }
                }
            }
        }
    }
}
