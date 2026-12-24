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

import "../Shared"



PanelWindow {

    id: root



    // IPC:  quickshell ipc call settings toggle

    //       quickshell ipc call settings power            -> открыть меню выключения

    //       quickshell ipc call settings powerAction lock -> lock | screenoff | suspend | hibernate | logout | reboot | poweroff | uefi

    //       quickshell ipc call settings setStyle oneui   -> system | oneui | material | coloros | hyperos | ios | nothing | fluent | macos | gnome | kde | lite

    //       quickshell ipc call settings tab power        -> display | cursor | keys | widgets | appearance | motion | screenshot | power

    // IPC регистрируется в shell.qml для ленивой загрузки (экономия RAM)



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

    readonly property string uiCfgPath: Quickshell.env("HOME") + "/.config/quickshell/devx-ui.json"

    property bool cfgLoaded: false



    property string stylePreset: "oneui"

    property string lockStyle: "phonk"         // aether | chrono | phonk | vinyl | editorial | prism | bios | fighter | synth | vault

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

    property string iconStyle: "preset"        // preset | circle | squircle | square | plain | manga

    property string selStyle: "preset"         // preset | tint | fill | indicator | outline | manga

    property string switchStyle: "preset"      // preset | m3 | ios | oneui | fluent | manga

    property string fontOverride: ""

    property real winScale: 1.0

    property bool solidSurfaces: false         // без прозрачности окна

    // --- Ярлыки приложений (Dock) и исключения кнопок окна ---
    property string dockLaunchAnim: "katana_slash"  // kinetic_bounce | katana_slash | shatter_pulse | glitch_zoom | dock_off
    property bool dockAnimStatic: false             // Фильтр анимаций (Без анимации / Static)
    property string dockHoverMode: "hybrid"         // jump | magnify | hybrid | static
    property int dockIconSize: 46                   // 34..64 px
    property bool dockAutoHide: false
    property real dockTransparency: -1              // -1 = по умолчанию (~10%), 0.0 (непрозрачный) .. 1.0 (полностью прозрачный фон)
    readonly property real effectiveDockTransparency: dockTransparency >= 0 ? Math.max(0.0, Math.min(1.0, dockTransparency)) : 0.10
    // Единый список исключений для скрытия красной/жёлтой/зелёной кнопок слева (поддерживает class и "title:...")
    property var hiddenWindowControlsClasses: ["TARGET_WINDOW_CLASS"]
    property bool showWindowControls: true
    property bool winMaximized: false
    property real _savedWinScale: 1.0
    readonly property string shortcutsCfgPath: Quickshell.env("HOME") + "/.config/quickshell/shortcuts.json"
    property var dockPinnedApps: []
    property var installedApps: []
    property bool installedAppsLoaded: false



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
    property bool tab4Visited: false
    property bool tab5Visited: false
    property bool tab6Visited: false
    property bool tab7Visited: false
    property bool windowAnimating: false
    property string _lastStateJson: ""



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

    property real slashProg: -1.0



    readonly property var cfgKeys: [

        "stylePreset", "lockStyle", "colorMode", "autoDarkFrom", "autoDarkTo", "accentMode", "customAccent", "dynamicColor",

        "radiusOverride", "opacityOverride", "fontScale", "density", "iconStyle", "selStyle", "switchStyle",

        "fontOverride", "winScale", "solidSurfaces",

        "animProfile", "animSpeed", "overshootMul", "reduceMotion", "animWindow", "animTabs", "animHover", "tabAnimOverride",

        "perfMode", "lazyPages", "showFps",

        "idleEnabled", "screenOffSec", "lockSec", "suspendSec", "respectInhibit", "adaptiveIdle", "nightFrom", "nightTo",

        "nightScreenOffSec", "keepAwake", "keepAwakeUntil", "confirmSec", "schedAction", "schedMode", "schedMinutes",

        "schedAtH", "schedAtM", "schedTarget", "schedStart", "cmdScreenOff", "cmdScreenOn", "cmdLock",

        "dockLaunchAnim", "dockAnimStatic", "dockHoverMode", "dockIconSize", "dockAutoHide", "dockTransparency", "hiddenWindowControlsClasses"

    ]



    // ---------------------------------------------------------------------

    // Пресеты систем.

    // ---------------------------------------------------------------------

    readonly property var stylePresets: [

        { id: "system",   name: "DevX System",     sub: "Soft Editorial Manga",   accent: "",        r: 0.48, op: 0.96, card: 1.0,  font: "sans-serif",

          icon: "manga",    sel: "manga",     sw: "manga",  anim: "manga",   border: 1, title: 24, dyn: false,

          dark:  { bg: "#0f1014", surface: "#17181e", text: "#f2f2f5", dim: "#8e8e9a" },

          light: { bg: "#f6f4ef", surface: "#fcfbf9", text: "#18181b", dim: "#686873" } },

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



    readonly property var animProfiles: [

        { id: "manga",   name: "Soft Velocity",   sub: "Airy editorial snap",        mul: 0.95, std: Easing.OutCubic, emph: Easing.OutBack,  ov: 1.08, tab: "slideX",  openScale: 0.96, openY: 0 },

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

    readonly property bool isManga: stylePreset === "system"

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

        if (!sty.dark) return { bg: Theme.bgBase, surface: Theme.bgElevated, text: Theme.textPrimary, dim: Theme.textSecondary }

        return isDark ? sty.dark : sty.light

    }

    readonly property color cBg: pal.bg

    readonly property color cSurface: pal.surface

    readonly property color cText: pal.text

    readonly property color cTextDim: pal.dim

    readonly property color onAccent: onColor(accent)

    readonly property color cDanger: "#ef4444"

    readonly property color inkBorder: isManga ? Qt.alpha(cText, 0.16) : glass(cText, 0.07)

    readonly property color inkBorderActive: isManga ? Qt.alpha(accent, 0.55) : accent

    readonly property color hardShadow: isManga ? Qt.alpha(cText, 0.07) : "transparent"

    readonly property color hardShadowActive: isManga ? Qt.alpha(accent, 0.16) : "transparent"



    readonly property real rMul: radiusOverride >= 0 ? radiusOverride : sty.r

    readonly property string fontUi: fontOverride !== "" ? fontOverride : sty.font

    readonly property bool solid: solidSurfaces || perfMode

    readonly property real panelAlpha: solid ? 1.0 : (opacityOverride >= 0 ? opacityOverride : sty.op)

    readonly property real densK: density === "compact" ? 0.86 : (density === "comfy" ? 1.14 : 1.0)

    readonly property string iconKind: iconStyle !== "preset" ? iconStyle : sty.icon

    readonly property string selKind: selStyle !== "preset" ? selStyle : sty.sel

    readonly property string switchKind: switchStyle !== "preset" ? switchStyle : sty.sw

    readonly property color cardColor: solid ? cSurface : Qt.alpha(cSurface, isManga ? Math.max(0.12, Math.min(0.96, panelAlpha * 0.88)) : Math.max(0.10, Math.min(0.90, 0.55 * sty.card * panelAlpha)))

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

        { id: "lock",      name: "Lock",        icon: "", color: "#3b82f6", danger: false },

        { id: "screenoff", name: "Screen off",  icon: "", color: "#64748b", danger: false },

        { id: "suspend",   name: "Sleep",       icon: "", color: "#8b5cf6", danger: true },

        { id: "hibernate", name: "Hibernate",   icon: "", color: "#06b6d4", danger: true },

        { id: "logout",    name: "Log out",     icon: "", color: "#f59e0b", danger: true },

        { id: "reboot",    name: "Restart",     icon: "", color: "#10b981", danger: true },

        { id: "poweroff",  name: "Shut down",   icon: "", color: "#ef4444", danger: true },

        { id: "uefi",      name: "UEFI / BIOS", icon: "", color: "#475569", danger: true }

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



    function triggerSlash() {

        if (isManga && !reduceMotion && !perfMode) {

            slashAnim.restart()

        }

    }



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
        if (cfgLoaded) { cfgSaveTimer.stop(); cfgSaveTimer.triggered(); }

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

        if (schedTarget > 0 && schedTarget <= t + 5000) { schedTarget = 0; schedStart = 0 }

        if (keepAwake && keepAwakeUntil > 0 && keepAwakeUntil <= t) { keepAwake = false; keepAwakeUntil = 0 }

    }

    readonly property string cfgSnapshot: serializeCfg()

    onCfgSnapshotChanged: if (cfgLoaded) cfgSaveTimer.restart()



    // --- Питание: команды ---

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

        

    }

    function cancelPending() { pendingAction = "" }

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
        id: warmupStateTimer
        interval: 1500
        running: true
        repeat: false
        onTriggered: if (!root.open && root._lastStateJson === "") root.reloadState()
    }

    Timer {
        id: windowAnimTimer
        interval: Math.max(180, root.dur(310))
        repeat: false
        onTriggered: root.windowAnimating = false
    }

    Timer {
        id: deferredStateTimer
        interval: Math.max(240, root.dur(315))
        repeat: false
        onTriggered: {
            if (!root.open) return
            root.reloadState()
            if (root.currentTab === 3) root.reloadWidgetsState()
        }
    }

    function markTabVisited(idx) {
        if (idx === 3) widgetsVisited = true
        else if (idx === 4) tab4Visited = true
        else if (idx === 5) tab5Visited = true
        else if (idx === 6) tab6Visited = true
        else if (idx === 7) tab7Visited = true
    }

    function openTab(name) {
        const map = { display: 0, cursor: 1, keys: 2, widgets: 3, appearance: 4, motion: 5, screenshot: 6, lock: 7, lockscreen: 7 }
        if (map[name] === undefined) return
        const idx = map[name]
        cancelCapture()
        markTabVisited(idx)
        if (currentTab !== idx) {
            tabDir = idx > currentTab ? 1 : -1
            currentTab = idx
            triggerSlash()
        }
        tabReveal = 1.0
        tabRevealAnim.stop()
        if (!root.open) {
            root.open = true
            nowMs = Date.now()
            keyScope.forceActiveFocus()
            if (idx === 5 && hwInfo === "") { hwProc.running = false; hwProc.running = true }
            deferredStateTimer.restart()
        } else {
            if (idx === 3) reloadWidgetsState()
            if (idx === 5 && hwInfo === "") { hwProc.running = false; hwProc.running = true }
        }
    }

    onOpenChanged: {
        root.windowAnimating = root.animWindow && !root.perfMode && root.durMul > 0
        if (root.windowAnimating) windowAnimTimer.restart()
        else windowAnimTimer.stop()
        if (open) {
            markTabVisited(currentTab)
            root.animShown = true
        } else {
            root.animShown = false
            deferredStateTimer.stop()
            powerMenuOpen = false
            pendingAction = ""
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

        { title: "Screenshot",  sub: "Capture & tools",    icon: "\uf030", badge: "#06b6d4" },

        { title: "Lock Screen", sub: "10 styles · 3D Lab", icon: "\uf023", badge: "#a855f7" }


    ]



    readonly property var widgetPacks: [

        {

            id: "galaxy",

            name: "Galaxy OneStyle",

            subtitle: "One UI 7 · Battery & System",

            accent: "#1ed760",

            icon: "\uf005"

        },

        {

            id: "material3",

            name: "Material You 3",

            subtitle: "Pixel · Dynamic Color",

            accent: root.accent,

            icon: "\uf009"

        }

    ]



    readonly property var upscalePresets: [1.0, 1.25, 1.5, 1.75, 2.0]

    readonly property var cursorSizes: [16, 20, 24, 28, 32, 40, 48]



    function glass(c, alpha) { return Qt.alpha(c, Math.max(0, Math.min(1, alpha * sty.card))) }

    function notify(msg) { statusMsg = msg; statusClearTimer.restart(); triggerSlash() }



    function toggle() {
        open = !open
        if (open) {
            nowMs = Date.now()
            markTabVisited(currentTab)
            keyScope.forceActiveFocus()
            deferredStateTimer.restart()
        } else {
            cancelCapture()
            powerMenuOpen = false
            if (pendingAction !== "") cancelPending()
        }
    }

    function switchTab(idx) {
        if (currentTab === idx) return
        cancelCapture(); tabDir = idx > currentTab ? 1 : -1
        markTabVisited(idx)
        currentTab = idx; tabReveal = 0.0; tabRevealAnim.restart()
        triggerSlash()
        if (idx === 3) reloadWidgetsState()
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



    function toggleWinMaximize() {
        if (winMaximized) {
            winMaximized = false
            winScale = _savedWinScale > 0.5 ? _savedWinScale : 1.0
        } else {
            _savedWinScale = winScale
            winMaximized = true
        }
    }

    function saveDockPinnedApps(list) {
        dockPinnedApps = list
        const payload = JSON.stringify({ pinned: list }, null, 2)
        Quickshell.execDetached([
            "sh", "-c",
            "mkdir -p \"$HOME/.config/quickshell\" && TMP=\"$1.tmp.$$\" && printf '%s\n' \"$2\" > \"$TMP\" && mv -f \"$TMP\" \"$1\"",
            "sh", root.shortcutsCfgPath, payload
        ])
    }

    function isDockAppPinned(desktopId, wmClass) {
        const idN = String(desktopId || "").toLowerCase().replace(/\.desktop$/, "").trim()
        const clsN = String(wmClass || "").toLowerCase().trim()
        const list = dockPinnedApps || []
        for (let i = 0; i < list.length; i++) {
            const p = list[i]
            const pid = String(p.desktopId || p.id || "").toLowerCase().replace(/\.desktop$/, "").trim()
            const pcls = String(p.wmClass || p.startupClass || "").toLowerCase().trim()
            if ((idN !== "" && pid === idN) || (clsN !== "" && pcls !== "" && pcls === clsN)) return true
        }
        return false
    }

    function pinInstalledApp(appObj) {
        if (!appObj || (!appObj.id && !appObj.name)) return false
        const desktopId = String(appObj.id || "").replace(/\.desktop$/, "").trim()
        const wmCls = String(appObj.startupClass || appObj.wmClass || desktopId).trim()
        if (isDockAppPinned(desktopId, wmCls)) {
            notify("Уже добавлено: " + (appObj.name || desktopId))
            return false
        }
        const list = (dockPinnedApps || []).slice()
        list.push({
            id: desktopId,
            desktopId: desktopId,
            name: appObj.name || desktopId,
            genericName: appObj.genericName || "",
            icon: appObj.icon || "",
            exec: appObj.execString || appObj.exec || "",
            command: Array.isArray(appObj.command) ? appObj.command : [],
            workingDirectory: appObj.workingDirectory || "",
            wmClass: wmCls,
            startupClass: wmCls,
            runInTerminal: !!appObj.runInTerminal
        })
        saveDockPinnedApps(list)
        notify("Добавлено: " + (appObj.name || desktopId))
        return true
    }

    function removeDockPinnedApp(appId) {
        const target = String(appId || "").toLowerCase().replace(/\.desktop$/, "").trim()
        const next = []
        const list = dockPinnedApps || []
        for (let i = 0; i < list.length; i++) {
            const pid = String(list[i].desktopId || list[i].id || "").toLowerCase().replace(/\.desktop$/, "").trim()
            if (pid !== target) next.push(list[i])
        }
        saveDockPinnedApps(next)
        notify("Удалено с панели")
    }

    function moveDockPinnedApp(index, delta) {
        const list = (dockPinnedApps || []).slice()
        const target = index + delta
        if (index < 0 || index >= list.length || target < 0 || target >= list.length) return
        const tmp = list[index]
        list[index] = list[target]
        list[target] = tmp
        saveDockPinnedApps(list)
    }

    function resolveSystemIcon(iconName) {
        const ic = String(iconName || "").trim()
        if (!ic) return ""
        if (ic.startsWith("file://")) return ic
        if (ic.startsWith("/")) return "file://" + ic
        try {
            const resolved = Quickshell.iconPath(ic, true)
            if (resolved && resolved !== "") return resolved
        } catch (e) {}
        return ""
    }

    function loadInstalledApps() {
        let out = []
        let seen = {}
        try {
            const vals = (typeof DesktopEntries !== "undefined" && DesktopEntries && DesktopEntries.applications)
                         ? DesktopEntries.applications.values : []
            for (let i = 0; i < vals.length; i++) {
                const e = vals[i]
                if (!e || e.noDisplay || e.hidden) continue
                const eid = String(e.id || "").replace(/\.desktop$/, "").trim()
                const nm = String(e.name || "").trim()
                if (!nm || seen[eid.toLowerCase()]) continue
                seen[eid.toLowerCase()] = true
                out.push({
                    id: eid,
                    name: nm,
                    nameRu: "",
                    genericName: String(e.genericName || ""),
                    genericNameRu: "",
                    comment: String(e.comment || ""),
                    commentRu: "",
                    keywords: Array.isArray(e.keywords) ? e.keywords.join(" ") : String(e.keywords || ""),
                    icon: String(e.icon || ""),
                    execString: String(e.execString || ""),
                    command: Array.isArray(e.command) ? e.command : [],
                    workingDirectory: String(e.workingDirectory || ""),
                    startupClass: String(e.startupClass || ""),
                    runInTerminal: !!e.runInTerminal
                })
            }
        } catch (err) {}

        if (out.length > 0) {
            out.sort((a, b) => a.name.toLowerCase().localeCompare(b.name.toLowerCase()))
            installedApps = out
            installedAppsLoaded = true
            return
        }
        // Фолбэк-сканер XDG/Flatpak .desktop (если DesktopEntries ещё пуст в этой сборке)
        if (!installedAppsProc.running) installedAppsProc.running = true
    }

    function searchInstalledApps(rawQuery) {
        const q0 = String(rawQuery || "").trim().toLowerCase()
        if (q0 === "") return []
        const qSpaced = q0.replace(/[-_]+/g, " ").trim()
        const qCompact = q0.replace(/[-_\s]+/g, "")

        // Короткие и русские алиасы для мгновенного поиска (tg, term, браузер, и т.д.)
        const aliasMap = {
            "tg": "telegram", "тг": "telegram", "телеграм": "telegram", "телега": "telegram",
            "term": "terminal", "терм": "terminal", "терминал": "terminal", "консоль": "terminal",
            "браузер": "browser", "инет": "browser", "веб": "browser",
            "файлы": "file", "проводник": "file", "редактор": "editor",
            "музыка": "music", "аудио": "audio", "видео": "video",
            "настройки": "settings", "почта": "mail", "игры": "game"
        }
        let extraTerms = []
        for (const k in aliasMap) {
            if (q0 === k || qSpaced === k || (k.length >= 3 && q0.indexOf(k) !== -1)) {
                extraTerms.push(aliasMap[k])
            }
        }

        const list = installedApps || []
        let scored = []
        for (let i = 0; i < list.length; i++) {
            const a = list[i]
            const nameL = (a.name || "").toLowerCase()
            const nameRuL = (a.nameRu || "").toLowerCase()
            const idL = (a.id || "").toLowerCase()
            const clsL = (a.startupClass || "").toLowerCase()
            const execL = (a.execString || "").toLowerCase()
            const genL = (a.genericName || "").toLowerCase()
            const genRuL = (a.genericNameRu || "").toLowerCase()
            const comL = (a.comment || "").toLowerCase()
            const comRuL = (a.commentRu || "").toLowerCase()
            const kwL = (a.keywords || "").toLowerCase()

            const hay = nameL + " " + nameRuL + " " + idL + " " + clsL + " " + execL + " " + genL + " " + genRuL + " " + comL + " " + comRuL + " " + kwL
            const haySpaced = hay.replace(/[-_]+/g, " ")
            const hayCompact = hay.replace(/[-_\s]+/g, "")

            let score = 0
            if (nameL.startsWith(q0) || (qSpaced !== "" && nameL.startsWith(qSpaced))) score = 100
            else if (idL.startsWith(q0) || clsL.startsWith(q0) || (qCompact !== "" && nameL.replace(/[-_\s]+/g, "").startsWith(qCompact))) score = 90
            else if (nameL.indexOf(q0) !== -1 || (qSpaced !== "" && nameL.indexOf(qSpaced) !== -1)) score = 75
            else if (execL.indexOf(q0) !== -1 || idL.indexOf(q0) !== -1 || clsL.indexOf(q0) !== -1) score = 65
            else if (hay.indexOf(q0) !== -1 || (qSpaced !== "" && haySpaced.indexOf(qSpaced) !== -1) || (qCompact.length >= 2 && hayCompact.indexOf(qCompact) !== -1)) score = 50
            else {
                for (let t = 0; t < extraTerms.length; t++) {
                    if (hay.indexOf(extraTerms[t]) !== -1) { score = 45; break }
                }
            }

            if (score > 0) scored.push({ score: score, app: a })
        }

        scored.sort((x, y) => (y.score !== x.score) ? (y.score - x.score) : x.app.name.toLowerCase().localeCompare(y.app.name.toLowerCase()))
        let res = []
        for (let i = 0; i < Math.min(24, scored.length); i++) res.push(scored[i].app)
        return res
    }

    Process {
        id: installedAppsProc
        command: [
            "python3", "-c",
            "import json, os, pathlib, re\n" +
            "xdg_home = pathlib.Path(os.environ.get('XDG_DATA_HOME', pathlib.Path.home() / '.local/share'))\n" +
            "xdg_dirs = [pathlib.Path(p) for p in os.environ.get('XDG_DATA_DIRS', '/usr/local/share:/usr/share').split(':') if p]\n" +
            "raw_dirs = [xdg_home / 'applications'] + [d / 'applications' for d in xdg_dirs] + [\n" +
            "    pathlib.Path.home() / '.local/share/flatpak/exports/share/applications',\n" +
            "    pathlib.Path('/var/lib/flatpak/exports/share/applications'),\n" +
            "]\n" +
            "dirs, seen_dirs = [], set()\n" +
            "for d in raw_dirs:\n" +
            "    try:\n" +
            "        rp = str(d.resolve())\n" +
            "        if rp not in seen_dirs and d.exists():\n" +
            "            seen_dirs.add(rp); dirs.append(d)\n" +
            "    except Exception: continue\n" +
            "seen, field_re = {}, re.compile(r'\\s+%[a-zA-Z]')\n" +
            "for d in dirs:\n" +
            "    for f in d.rglob('*.desktop'):\n" +
            "        did = f.stem\n" +
            "        if did.lower() in seen: continue\n" +
            "        try:\n" +
            "            in_de, de = False, {}\n" +
            "            with f.open('r', encoding='utf-8', errors='ignore') as fh:\n" +
            "                for line in fh:\n" +
            "                    s = line.strip()\n" +
            "                    if not s or s.startswith('#'): continue\n" +
            "                    if s.startswith('['):\n" +
            "                        if in_de: break\n" +
            "                        in_de = (s == '[Desktop Entry]')\n" +
            "                        continue\n" +
            "                    if in_de and '=' in s:\n" +
            "                        k, v = s.split('=', 1)\n" +
            "                        k = k.strip()\n" +
            "                        if k not in de: de[k] = v.strip()\n" +
            "        except Exception: continue\n" +
            "        if de.get('Type') != 'Application': continue\n" +
            "        if de.get('NoDisplay', '').lower() == 'true' or de.get('Hidden', '').lower() == 'true': continue\n" +
            "        name, raw_exec = de.get('Name', ''), de.get('Exec', '')\n" +
            "        if not name or not raw_exec: continue\n" +
            "        kw = ' '.join(filter(None, [de.get('Keywords', ''), de.get('Keywords[ru]', ''), de.get('Categories', '')])).replace(';', ' ')\n" +
            "        seen[did.lower()] = {\n" +
            "            'id': did,\n" +
            "            'name': name,\n" +
            "            'nameRu': de.get('Name[ru]', ''),\n" +
            "            'genericName': de.get('GenericName', ''),\n" +
            "            'genericNameRu': de.get('GenericName[ru]', ''),\n" +
            "            'comment': de.get('Comment', ''),\n" +
            "            'commentRu': de.get('Comment[ru]', ''),\n" +
            "            'keywords': kw,\n" +
            "            'icon': de.get('Icon', ''),\n" +
            "            'execString': field_re.sub('', raw_exec).strip(),\n" +
            "            'command': [],\n" +
            "            'workingDirectory': de.get('Path', ''),\n" +
            "            'startupClass': de.get('StartupWMClass', ''),\n" +
            "            'runInTerminal': de.get('Terminal', '').lower() == 'true'\n" +
            "        }\n" +
            "apps = sorted(seen.values(), key=lambda x: x['name'].lower())\n" +
            "print(json.dumps(apps, ensure_ascii=False))"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const arr = JSON.parse(text.trim() || "[]")
                    if (Array.isArray(arr)) {
                        root.installedApps = arr
                        root.installedAppsLoaded = true
                    }
                } catch (e) {}
            }
        }
    }

    FileView {
        id: shortcutsListView
        path: root.shortcutsCfgPath
        blockLoading: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                const parsed = JSON.parse((text() || "").trim() || "{}")
                const arr = Array.isArray(parsed) ? parsed : (Array.isArray(parsed.pinned) ? parsed.pinned : [])
                root.dockPinnedApps = arr
            } catch (e) {
                root.dockPinnedApps = []
            }
        }
        onLoadFailed: root.dockPinnedApps = []
    }

    readonly property int designW: 1180

    readonly property int designH: 780

    readonly property real fitScale: {
        const sw = root.screen ? root.screen.width : 1920
        const sh = root.screen ? root.screen.height : 1200
        if (root.winMaximized) {
            return Math.max(0.42, Math.min((sw * 0.96) / designW, (sh * 0.95) / designH))
        }
        return Math.max(0.42, Math.min((sw * 0.90) / designW, (sh * 0.90) / designH, root.winScale))
    }

    visible: open || container.opacity > 0.01

    color: "transparent"

    implicitWidth: Math.round(designW * fitScale)

    implicitHeight: Math.round(designH * fitScale)

    WlrLayershell.namespace: "devx-settings"

    WlrLayershell.layer: WlrLayer.Top

    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None



    Timer { id: statusClearTimer; interval: 2800; onTriggered: root.statusMsg = "" }

    NumberAnimation { id: tabRevealAnim; target: root; property: "tabReveal"; from: 0.0; to: 1.0; duration: root.dur(260); easing.type: root.easeStd }

    NumberAnimation {

        id: slashAnim

        target: root

        property: "slashProg"

        from: 0.0

        to: 1.0

        duration: 210

        easing.type: Easing.OutExpo

        onStopped: root.slashProg = -1.0

    }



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

        id: cfgSaveTimer; interval: 120

        onTriggered: {

            if (cfgSaveProc.running) { restart(); return }
            // Atomic: temp file in the same dir + rename (FileView watchers never see a truncated file)
            cfgSaveProc.command = ["sh", "-c", "d=\"$(dirname \"$1\")\"; mkdir -p \"$d\" && t=\"$(mktemp \"$d/.devx-ui.XXXXXX\")\" && printf '%s' \"$2\" > \"$t\" && mv -f \"$t\" \"$1\" || { rm -f \"$t\"; exit 1; }", "sh", root.uiCfgPath, root.cfgSnapshot]

            cfgSaveProc.running = true

        }

    }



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



    Timer {

        id: clockTimer

        running: true; repeat: true; triggeredOnStart: true

        interval: (root.schedTarget > 0 || root.open || root.keepAwakeUntil > 0) ? 1000 : 30000

        onTriggered: {

            root.nowMs = Date.now()
        }

    }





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




    // --- Helper bridges for modular Settings*_UI tabs ---
    function saveGithubUser(u) {
        const clean = String(u || "").trim()
        if (clean !== "" && !/^[A-Za-z0-9](?:[A-Za-z0-9-]{0,37}[A-Za-z0-9])?$/.test(clean)) {
            root.notify("Invalid GitHub username")
            return
        }
        ghSaveProc.running = false
        ghSaveProc.command = [
            "python3", "-c",
            "import glob, os, re, sys, tempfile\n" +
            "u = sys.argv[1].strip()\n" +
            "if u and not re.fullmatch(r'[A-Za-z0-9](?:[A-Za-z0-9-]{0,37}[A-Za-z0-9])?', u):\n" +
            "    sys.exit(2)\n" +
            "cfg_dir = os.path.expanduser('~/.config/quickshell')\n" +
            "os.makedirs(cfg_dir, exist_ok=True)\n" +
            "target = os.path.join(cfg_dir, 'github_user.txt')\n" +
            "fd, tmp = tempfile.mkstemp(dir=cfg_dir, prefix='.github_user_')\n" +
            "try:\n" +
            "    with os.fdopen(fd, 'w', encoding='utf-8') as f:\n" +
            "        f.write(u)\n" +
            "    os.replace(tmp, target)\n" +
            "except Exception:\n" +
            "    try: os.unlink(tmp)\n" +
            "    except OSError: pass\n" +
            "    raise\n" +
            "for p in glob.glob('/tmp/devx_gh_*.json'):\n" +
            "    try: os.unlink(p)\n" +
            "    except OSError: pass\n",
            clean
        ]
        ghSaveProc.running = true
    }
    function replayTabReveal() { tabReveal = 0.0; tabRevealAnim.restart() }
    function redetectHardware() { hwProc.running = false; hwProc.running = true }
    Process {
        id: stateProc; command: ["python3", root.scriptPath, "--state"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const raw = (this.text || "").trim()
                    if (!raw || raw === root._lastStateJson) return
                    root._lastStateJson = raw
                    const data = JSON.parse(raw)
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

        id: keyScope; anchors.centerIn: parent; width: root.designW; height: root.designH; scale: root.fitScale; transformOrigin: Item.Center; focus: true

        Keys.onPressed: (event) => {

            if (root.capturingKeys) return

            if (event.key === Qt.Key_Escape) {

                if (root.pendingAction !== "") root.cancelPending()

                else if (root.powerMenuOpen) root.powerMenuOpen = false

                else root.open = false

                event.accepted = true

            }

            else if ((event.modifiers & Qt.ControlModifier) && event.key >= Qt.Key_1 && event.key <= Qt.Key_8) {

                root.switchTab(event.key - Qt.Key_1); event.accepted = true

            }

            else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_P) { root.powerMenuOpen = !root.powerMenuOpen; event.accepted = true }

            else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_Tab) {

                root.switchTab((root.currentTab + ((event.modifiers & Qt.ShiftModifier) ? root.navItems.length - 1 : 1)) % root.navItems.length); event.accepted = true

            }

        }



        // Главный экран настроек

        Rectangle {

            id: container

            anchors.fill: parent

            radius: root.isManga ? root.r(24) : root.r(32)

            color: Qt.alpha(root.cBg, root.panelAlpha)

            border.width: 1

            border.color: root.isManga ? root.inkBorder : root.glass(root.cText, 0.07)

            clip: true
            // Кэшируем контейнер в GPU-текстуру строго на время 285-мс полёта (60/120 FPS без перерастеризации 200+ элементов),
            // сразу после окончания анимации layer.enabled выключается — текст остаётся нативным и чётким
            layer.enabled: root.windowAnimating
            layer.smooth: true
            readonly property bool shown: root.animShown && !root.replayHide
            opacity: shown ? 1.0 : 0.0
            scale: (shown || !root.animWindow) ? 1.0 : root.mot.openScale
            transform: Translate {
                y: (container.shown || !root.animWindow) ? 0 : root.mot.openY
                Behavior on y { enabled: root.durMul > 0; NumberAnimation { duration: root.animWindow ? root.dur(270) : 0; easing.type: root.open ? root.easeEmph : root.easeStd; easing.overshoot: root.open ? root.overshoot : 0 } }
            }
            Behavior on opacity { NumberAnimation { duration: root.animWindow ? root.dur(root.open ? 200 : 150) : 0; easing.type: root.easeStd } }
            Behavior on scale { enabled: root.durMul > 0; NumberAnimation { duration: root.animWindow ? root.dur(root.open ? 285 : 165) : 0; easing.type: root.open ? root.easeEmph : root.easeStd; easing.overshoot: root.open ? root.overshoot : 0 } }
            Behavior on color { ColorAnimation { duration: root.dur(300) } }



            RowLayout {

                anchors.fill: parent

                anchors.margins: 16

                spacing: 16



                // === ЛЕВАЯ ПАНЕЛЬ ===

                Item {

                    Layout.preferredWidth: Math.round(256 * root.densK)

                    Layout.fillHeight: true



                    Rectangle {

                        visible: root.isManga

                        x: 2; y: 2

                        width: parent.width; height: parent.height

                        radius: root.r(20)

                        color: root.hardShadow

                    }



                    Rectangle {

                        anchors.fill: parent

                        radius: root.isManga ? root.r(20) : root.r(26)

                        color: root.cardColor

                        border.width: root.isManga ? 1 : root.cardBorderW

                        border.color: root.isManga ? root.inkBorder : root.glass(root.cText, 0.06)



                        ColumnLayout {

                            anchors.fill: parent

                            anchors.margins: 14

                            spacing: 12



                            // Левые кнопки управления окном (красная / жёлтая / зелёная) + заголовок

                            ColumnLayout {

                                Layout.leftMargin: 8

                                Layout.topMargin: 6

                                Layout.bottomMargin: 6

                                spacing: 4

                                WindowControls_UI {
                                    showWindowControls: root.showWindowControls
                                    windowClass: "devx-settings"
                                    windowTitle: "DevX Settings"
                                    isMaximized: root.winMaximized
                                    onCloseRequested: root.open = false
                                    onMinimizeRequested: root.open = false
                                    onMaximizeToggled: root.toggleWinMaximize()
                                }

                                Text {

                                    visible: root.isManga

                                    text: "VOL. 01 // DEVX SYSTEM"

                                    color: root.cTextDim

                                    opacity: 0.55

                                    font.family: "JetBrainsMono Nerd Font"

                                    font.pixelSize: 9

                                    font.bold: true

                                    font.letterSpacing: 1.8

                                }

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



                            // Меню категорий

                            Rectangle {

                                Layout.fillWidth: true

                                Layout.preferredHeight: navCol.implicitHeight + 12

                                Layout.minimumHeight: 120

                                Layout.fillHeight: root.isManga

                                radius: root.r(20)

                                color: root.isManga ? "transparent" : root.glass(root.cBg, 0.55)

                                clip: true



                                Flickable {

                                    id: navFlick

                                    anchors.fill: parent

                                    anchors.margins: root.isManga ? 2 : 6

                                    contentHeight: navCol.implicitHeight

                                    boundsBehavior: Flickable.StopAtBounds

                                    interactive: contentHeight > height



                                    Column {

                                        id: navCol

                                        width: navFlick.width

                                        spacing: root.isManga ? 5 : 2



                                        Repeater {

                                            model: root.navItems

                                            delegate: Item {

                                                id: navDel

                                                required property var modelData

                                                required property int index

                                                width: navCol.width

                                                height: Math.round(56 * root.densK)

                                                readonly property bool isSel: index === root.currentTab

                                                readonly property bool isPower: modelData.title === "Power"

                                                readonly property bool mangaPanel: root.isManga

                                                readonly property bool mangaSel: root.selKind === "manga"

                                                scale: (!mangaPanel && navM.pressed && root.hoverFx) ? 0.97 : 1.0

                                                Behavior on scale { NumberAnimation { duration: root.dur(200); easing.type: root.easeEmph; easing.overshoot: root.overshoot } }



                                                // Деликатная бумажная тень 2x2 px

                                                Rectangle {

                                                    visible: navDel.mangaPanel

                                                    x: 2; y: 2

                                                    width: parent.width - 2; height: parent.height - 2

                                                    radius: root.r(18)

                                                    color: navDel.isSel ? root.hardShadowActive : root.hardShadow

                                                }



                                                Rectangle {

                                                    id: navFace

                                                    x: (navDel.mangaPanel && navM.pressed) ? 1 : 0

                                                    y: (navDel.mangaPanel && navM.pressed) ? 1 : 0

                                                    width: navDel.mangaPanel ? parent.width - 2 : parent.width

                                                    height: navDel.mangaPanel ? parent.height - 2 : parent.height

                                                    radius: root.r(18)

                                                    clip: true

                                                    color: navDel.isSel

                                                        ? (navDel.mangaSel ? Qt.alpha(root.accent, 0.13)

                                                           : (root.selKind === "fill" ? root.glass(root.accent, 0.3)

                                                              : ((root.selKind === "indicator" || root.selKind === "outline") ? root.glass(root.cText, 0.07) : root.glass(root.accent, 0.16))))

                                                        : (navM.containsMouse ? (navDel.mangaPanel ? root.glass(root.cText, 0.05) : root.glass(root.cText, 0.05)) : (navDel.mangaPanel ? Qt.alpha(root.cBg, root.solid ? 1.0 : Math.max(0.12, root.panelAlpha * 0.72)) : "transparent"))

                                                    border.width: navDel.mangaPanel ? 1 : ((navDel.isSel && root.selKind === "outline") ? 1.5 : 0)

                                                    border.color: navDel.mangaPanel ? (navDel.isSel ? Qt.alpha(root.accent, 0.45) : root.inkBorder) : root.accent

                                                    Behavior on color { ColorAnimation { duration: root.dur(150) } }



                                                    // Вертикальный акцентный маркер слева (для indicator и manga)

                                                    Rectangle {

                                                        visible: root.selKind === "indicator" || navDel.mangaSel

                                                        width: 3; radius: 1.5

                                                        height: navDel.isSel ? parent.height * 0.46 : 0

                                                        anchors.left: parent.left; anchors.leftMargin: 3

                                                        anchors.verticalCenter: parent.verticalCenter

                                                        color: root.accent

                                                        Behavior on height { NumberAnimation { duration: root.dur(280); easing.type: root.easeEmph; easing.overshoot: root.overshoot } }

                                                    }



                                                    RowLayout {

                                                        anchors.fill: parent

                                                        anchors.leftMargin: (navDel.mangaSel || root.selKind === "indicator") ? 12 : 10

                                                        anchors.rightMargin: 10

                                                        spacing: 8



                                                        // Номер главы (деликатный, opacity: 0.55 у неактивных)

                                                        Text {

                                                            visible: navDel.mangaPanel

                                                            text: "CH.0" + (navDel.index + 1)

                                                            color: navDel.isSel ? root.accent : root.cTextDim

                                                            opacity: navDel.isSel ? 0.9 : 0.55

                                                            font.family: "JetBrainsMono Nerd Font"

                                                            font.pixelSize: 10

                                                            font.bold: true

                                                        }



                                                        // Иконка

                                                        Rectangle {

                                                            readonly property string k: root.iconKind

                                                            Layout.preferredWidth: 32; Layout.preferredHeight: 32

                                                            radius: k === "circle" ? 16 : (k === "squircle" ? 10 : (k === "square" ? 4 : (k === "manga" ? 7 : 0)))

                                                            color: k === "plain" ? "transparent" : (k === "manga" ? Qt.alpha(navDel.isSel ? root.accent : navDel.modelData.badge, navDel.isSel ? 0.18 : 0.14) : navDel.modelData.badge)

                                                            border.width: k === "manga" ? 1 : 0

                                                            border.color: navDel.isSel ? Qt.alpha(root.accent, 0.45) : root.inkBorder

                                                            rotation: (navDel.mangaSel || k === "manga") && navDel.isSel ? -4 : 0

                                                            Behavior on rotation { NumberAnimation { duration: root.dur(260); easing.type: Easing.OutBack; easing.overshoot: 1.08 } }

                                                            Text {

                                                                anchors.centerIn: parent

                                                                text: navDel.modelData.icon

                                                                color: parent.k === "plain" ? (navDel.isSel ? root.accent : root.cTextDim)

                                                                       : (parent.k === "manga" ? (navDel.isSel ? root.accent : navDel.modelData.badge) : "#ffffff")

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

                                                                color: navDel.isSel ? ((navDel.mangaSel || root.selKind === "fill") ? root.cText : root.accent) : root.cText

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



                                                        Rectangle {

                                                            visible: navDel.isPower && root.schedTarget > 0

                                                            Layout.preferredHeight: 22

                                                            Layout.preferredWidth: sbLeft.implicitWidth + 14

                                                            radius: navDel.mangaPanel ? 6 : 11

                                                            color: Qt.alpha(root.cDanger, 0.15)

                                                            Text { id: sbLeft; anchors.centerIn: parent; text: root.fmtLeft(root.schedLeftMs); color: root.cDanger; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 10; font.bold: true }

                                                        }

                                                        Text {

                                                            visible: navDel.isPower && root.keepAwake && root.schedTarget <= 0

                                                            text: ""

                                                            color: root.accent

                                                            font.family: "JetBrainsMono Nerd Font"

                                                            font.pixelSize: 13

                                                        }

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



                            Item { visible: !root.isManga; Layout.fillHeight: true }



                            // Нижняя группа системных действий + меню выключения

                            Rectangle {

                                Layout.fillWidth: true

                                Layout.preferredHeight: sysCol.implicitHeight + 12

                                radius: root.r(20)

                                color: Qt.alpha(root.cBg, root.solid ? 1.0 : Math.max(0.12, root.panelAlpha * 0.72))

                                border.width: root.isManga ? 1 : 0

                                border.color: root.inkBorder



                                Column {

                                    id: sysCol

                                    anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top

                                    anchors.margins: 6

                                    spacing: 2



                                    Rectangle {

                                        visible: root.compositor === "hyprland"

                                        width: parent.width; height: 36; radius: root.r(16)

                                        color: rhM.containsMouse ? root.glass(root.cText, 0.06) : "transparent"

                                        Text { anchors.centerIn: parent; text: "Reload Hyprland"; color: root.cText; font.family: root.fontUi; font.pixelSize: root.fs(12); font.weight: Font.Medium }

                                        MouseArea { id: rhM; anchors.fill: parent; hoverEnabled: true; onClicked: { Quickshell.execDetached(["hyprctl", "reload"]); root.notify("Hyprland reloaded") } }

                                    }

                                    Rectangle { visible: root.compositor === "hyprland"; width: parent.width - 24; height: 1; anchors.horizontalCenter: parent.horizontalCenter; color: root.glass(root.cText, 0.06) }

                                    Rectangle {

                                        width: parent.width; height: 36; radius: root.r(16)

                                        color: rqM.containsMouse ? root.glass(root.cText, 0.06) : "transparent"

                                        Text { anchors.centerIn: parent; text: "Restart Quickshell"; color: root.cText; font.family: root.fontUi; font.pixelSize: root.fs(12); font.weight: Font.Medium }

                                        MouseArea { id: rqM; anchors.fill: parent; hoverEnabled: true; onClicked: Quickshell.execDetached(["sh", "-c", "sleep 0.15 && pkill -x quickshell; quickshell &"]) }

                                    }


                                }

                            }

                        }

                    }

                }



                // === ПРАВАЯ ОБЛАСТЬ ===

                ColumnLayout {

                    Layout.fillWidth: true

                    Layout.fillHeight: true

                    spacing: 12



                    // Верхний заголовок текущей вкладки + деликатный блик-переход

                    Item {

                        id: headerBar

                        Layout.fillWidth: true

                        Layout.preferredHeight: 40

                        Layout.leftMargin: 6

                        Layout.rightMargin: 4

                        Layout.topMargin: 4

                        clip: true



                        Item {

                            visible: root.isManga && root.slashProg >= 0.0

                            y: -14

                            x: -50 + root.slashProg * (headerBar.width + 100)

                            width: 28

                            height: headerBar.height + 28

                            rotation: -18

                            z: 20

                            Rectangle {

                                anchors.fill: parent

                                color: Qt.alpha(root.accent, 0.28)

                            }

                        }



                        RowLayout {

                            anchors.fill: parent

                            spacing: 10



                            Text {

                                visible: root.isManga

                                text: "CH.0" + (root.currentTab + 1) + " //"

                                color: root.accent

                                opacity: 0.72

                                font.family: "JetBrainsMono Nerd Font"

                                font.pixelSize: root.fs(13)

                                font.bold: true

                            }



                            Text {

                                text: root.navItems[root.currentTab].title

                                color: root.cText

                                font.family: root.fontUi

                                font.pixelSize: root.fs(22)

                                font.bold: true

                            }



                            Item { Layout.fillWidth: true }



                            Rectangle {

                                visible: root.showFps

                                height: 30; width: fpsText.implicitWidth + 22; radius: root.r(15)

                                color: root.glass(root.fps >= 55 ? "#22c55e" : (root.fps >= 30 ? "#f59e0b" : "#ef4444"), 0.18)

                                border.width: root.isManga ? 1 : 0

                                border.color: root.inkBorder

                                Text { id: fpsText; anchors.centerIn: parent; text: root.fps + " FPS"; color: root.fps >= 55 ? "#22c55e" : (root.fps >= 30 ? "#f59e0b" : "#ef4444"); font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11; font.bold: true }

                            }



                            Rectangle {

                                visible: root.schedTarget > 0

                                height: 30; width: tmrRow.implicitWidth + 22; radius: root.r(15)

                                color: Qt.alpha(root.cDanger, 0.14)

                                border.width: root.isManga ? 1 : 0

                                border.color: Qt.alpha(root.cDanger, 0.35)

                                Row {

                                    id: tmrRow; anchors.centerIn: parent; spacing: 6

                                    Text { text: root.actionInfo(root.schedAction).icon; color: root.cDanger; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11 }

                                    Text { text: root.fmtLeft(root.schedLeftMs); color: root.cDanger; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11; font.bold: true }

                                }

                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.switchTab(7) }

                            }



                            Rectangle {

                                visible: root.statusMsg !== ""

                                height: 30; width: stText.implicitWidth + 24; radius: root.r(15)

                                color: root.isManga ? root.accent : root.glass(root.accent, 0.16)

                                border.width: root.isManga ? 1 : 0

                                border.color: Qt.alpha(root.accent, 0.6)

                                Text { id: stText; anchors.centerIn: parent; text: root.statusMsg; color: root.isManga ? root.onAccent : root.accent; font.family: root.fontUi; font.pixelSize: root.fs(12); font.bold: true }

                            }

                        }

                    }



                    // Контент вкладок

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

                                        Layout.fillWidth: true; height: 68; radius: root.r(20)

                                        readonly property bool isSel: index === root.selectedMonitorIndex

                                        color: isSel ? root.glass(root.accent, 0.13) : (root.cardColor)

                                        border.width: isSel ? (root.isManga ? 1 : 1.5) : (root.isManga ? 1 : 0)

                                        border.color: isSel ? root.inkBorderActive : root.inkBorder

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

                                Layout.fillWidth: true; height: 92; radius: root.r(20)

                                color: root.cardColor

                                border.width: root.isManga ? 1 : 0; border.color: root.inkBorder

                                ColumnLayout {

                                    anchors.fill: parent; anchors.margins: 16; spacing: 10

                                    Text { text: "Scale Factor (" + root.draftScale + "x)"; color: root.cText; font.family: root.fontUi; font.pixelSize: root.fs(13); font.bold: true }

                                    RowLayout {

                                        Layout.fillWidth: true; spacing: 8

                                        Repeater {

                                            model: root.upscalePresets

                                            delegate: Rectangle {

                                                required property real modelData; Layout.fillWidth: true; height: 36; radius: root.r(16)

                                                readonly property bool isSel: Math.abs(root.draftScale - modelData) < 0.01

                                                color: isSel ? root.accent : root.glass(root.cBg, 0.6)

                                                border.width: root.isManga ? 1 : 0; border.color: isSel ? root.inkBorderActive : root.inkBorder

                                                Text { anchors.centerIn: parent; text: modelData + "x"; color: isSel ? root.onAccent : root.cText; font.family: root.fontUi; font.pixelSize: root.fs(12); font.bold: true }

                                                MouseArea { anchors.fill: parent; onClicked: root.draftScale = modelData }

                                            }

                                        }

                                    }

                                }

                            }

                            Rectangle {

                                Layout.fillWidth: true; Layout.fillHeight: true; radius: root.r(20)

                                color: root.cardColor

                                border.width: root.isManga ? 1 : 0; border.color: root.inkBorder; clip: true

                                ListView {

                                    id: modeList; anchors.fill: parent; anchors.margins: 12; spacing: 4; model: root.filteredModes(); clip: true

                                    delegate: Rectangle {

                                        required property var modelData; width: modeList.width; height: 42; radius: root.r(16)

                                        readonly property bool isDraft: root.draftMode === modelData.raw

                                        color: isDraft ? root.accent : "transparent"

                                        Text { anchors.verticalCenter: parent.verticalCenter; anchors.left: parent.left; anchors.leftMargin: 16; text: modelData.label; color: isDraft ? root.onAccent : root.cText; font.family: root.fontUi; font.pixelSize: root.fs(13); font.bold: isDraft }

                                        MouseArea { anchors.fill: parent; onClicked: root.draftMode = modelData.raw }

                                    }

                                }

                            }

                            RowLayout {

                                Layout.fillWidth: true; Item { Layout.fillWidth: true }

                                SettingsKit_UI.SButton { ui: root; text: "Apply Display"; onClicked: root.applyDisplaySettings() }

                            }

                        }



                        // ВКЛАДКА 1: CURSOR

                        ColumnLayout {

                            visible: root.currentTab === 1; anchors.fill: parent; spacing: 12; opacity: root.tabReveal

                            Rectangle {

                                Layout.fillWidth: true; height: 92; radius: root.r(20)

                                color: root.cardColor

                                border.width: root.isManga ? 1 : 0; border.color: root.inkBorder

                                ColumnLayout {

                                    anchors.fill: parent; anchors.margins: 16; spacing: 10

                                    Text { text: "Cursor Size (" + root.draftCursorSize + " px)"; color: root.cText; font.family: root.fontUi; font.pixelSize: root.fs(13); font.bold: true }

                                    RowLayout {

                                        Layout.fillWidth: true; spacing: 8

                                        Repeater {

                                            model: root.cursorSizes

                                            delegate: Rectangle {

                                                required property int modelData; Layout.fillWidth: true; height: 36; radius: root.r(16)

                                                readonly property bool isSel: root.draftCursorSize === modelData

                                                color: isSel ? root.accent : root.glass(root.cBg, 0.6)

                                                border.width: root.isManga ? 1 : 0; border.color: isSel ? root.inkBorderActive : root.inkBorder

                                                Text { anchors.centerIn: parent; text: modelData + "px"; color: isSel ? root.onAccent : root.cText; font.family: root.fontUi; font.pixelSize: root.fs(12); font.bold: isSel }

                                                MouseArea { anchors.fill: parent; onClicked: root.draftCursorSize = modelData }

                                            }

                                        }

                                    }

                                }

                            }

                            Rectangle {

                                Layout.fillWidth: true; Layout.fillHeight: true; radius: root.r(20)

                                color: root.cardColor

                                border.width: root.isManga ? 1 : 0; border.color: root.inkBorder; clip: true

                                ListView {

                                    id: cursorList; anchors.fill: parent; anchors.margins: 12; spacing: 4; model: root.filteredCursors(); clip: true

                                    delegate: Rectangle {

                                        required property var modelData; width: cursorList.width; height: 46; radius: root.r(16)

                                        readonly property bool isDraft: root.draftCursorTheme === modelData.id

                                        color: isDraft ? root.accent : "transparent"

                                        Text { anchors.verticalCenter: parent.verticalCenter; anchors.left: parent.left; anchors.leftMargin: 16; text: modelData.name; color: isDraft ? root.onAccent : root.cText; font.family: root.fontUi; font.pixelSize: root.fs(13); font.bold: isDraft }

                                        MouseArea { anchors.fill: parent; onClicked: root.draftCursorTheme = modelData.id }

                                    }

                                }

                            }

                            RowLayout {

                                Layout.fillWidth: true; Item { Layout.fillWidth: true }

                                SettingsKit_UI.SButton { ui: root; text: "Apply Cursor"; onClicked: root.applyCursorSettings() }

                            }

                        }



                        // ВКЛАДКА 2: KEYBINDINGS

                        ColumnLayout {

                            visible: root.currentTab === 2; anchors.fill: parent; spacing: 12; opacity: root.tabReveal

                            Rectangle {

                                id: captureBox; visible: root.capturingKeys; Layout.fillWidth: true; height: 76; radius: root.r(20); color: root.glass(root.accent, 0.13); focus: root.capturingKeys

                                border.width: root.isManga ? 1 : 0; border.color: root.inkBorderActive

                                Keys.onPressed: (event) => {

                                    if (event.key === Qt.Key_Escape && event.modifiers === Qt.NoModifier) { root.cancelCapture(); event.accepted = true; return }

                                    const mapped = root.mapKeyEventToHypr(event); if (mapped !== "") root.capturedCombo = mapped; event.accepted = true

                                }

                                RowLayout {

                                    anchors.fill: parent; anchors.margins: 16; spacing: 10

                                    Text { Layout.fillWidth: true; text: root.capturedCombo !== "" ? root.capturedCombo : ("Press keys: " + root.editingBindTitle); color: root.cText; font.family: root.fontUi; font.pixelSize: root.fs(13); font.bold: true }

                                    SettingsKit_UI.SButton { ui: root; implicitHeight: 34; text: "Save"; onClicked: root.saveCapturedKeybind() }

                                    SettingsKit_UI.SButton { ui: root; implicitHeight: 34; primary: false; text: "Cancel"; onClicked: root.cancelCapture() }

                                }

                            }

                            Rectangle {

                                Layout.fillWidth: true; Layout.fillHeight: true; radius: root.r(20)

                                color: root.cardColor

                                border.width: root.isManga ? 1 : 0; border.color: root.inkBorder; clip: true

                                ListView {

                                    id: bindsList; anchors.fill: parent; anchors.margins: 12; spacing: 4; model: root.filteredKeybinds(); clip: true

                                    delegate: Rectangle {

                                        required property var modelData; width: bindsList.width; height: 48; radius: root.r(16); color: "transparent"

                                        RowLayout {

                                            anchors.fill: parent; anchors.leftMargin: 16; anchors.rightMargin: 16

                                            Text { Layout.fillWidth: true; text: modelData.title; color: root.cText; font.family: root.fontUi; font.pixelSize: root.fs(13); font.weight: Font.Medium }

                                            Rectangle {

                                                height: 28; width: kbT.implicitWidth + 20; radius: root.r(12); color: root.glass(root.cBg, 0.7)

                                                border.width: root.isManga ? 1 : 0; border.color: root.inkBorder

                                                Text { id: kbT; anchors.centerIn: parent; text: modelData.combo; color: root.accent; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: root.fs(11); font.bold: true }

                                            }

                                        }

                                        MouseArea { anchors.fill: parent; enabled: modelData.editable; onClicked: root.startCapture(modelData) }

                                    }

                                }

                            }

                        }



                        // ==========================================

                        // ==========================================
                        // ВКЛАДКА 3: WIDGETS (модуль SettingsWidgets_UI.qml)
                        // ==========================================
                        Loader {
                            anchors.fill: parent
                            visible: root.currentTab === 3
                            opacity: root.tabReveal
                            active: root.currentTab === 3 || (root.widgetsVisited && !root.perfMode)
                            sourceComponent: Component {
                                SettingsWidgets_UI { host: root }
                            }
                        }

                        // ==========================================
                        // ВКЛАДКА 4: APPEARANCE (модуль SettingsAppearance_UI.qml)
                        // ==========================================
                        Loader {
                            anchors.fill: parent
                            visible: root.currentTab === 4
                            opacity: root.tabReveal
                            active: root.currentTab === 4 || (root.tab4Visited && !root.perfMode)
                            sourceComponent: Component {
                                SettingsAppearance_UI { host: root }
                            }
                        }

                        // ==========================================
                        // ВКЛАДКА 5: MOTION (модуль SettingsMotion_UI.qml)
                        // ==========================================
                        Loader {
                            anchors.fill: parent
                            visible: root.currentTab === 5
                            opacity: root.tabReveal
                            active: root.currentTab === 5 || (root.tab5Visited && !root.perfMode)
                            sourceComponent: Component {
                                SettingsMotion_UI { host: root }
                            }
                        }

                        // ==========================================
                        // ВКЛАДКА 6: SCREENSHOT (модуль SettingsScreenshot_UI.qml)
                        // ==========================================
                        Loader {
                            anchors.fill: parent
                            visible: root.currentTab === 6
                            opacity: root.tabReveal
                            active: root.currentTab === 6 || (root.tab6Visited && !root.perfMode)
                            sourceComponent: Component {
                                Flickable {
                                    id: shotFlick
                                    anchors.fill: parent
                                    anchors.rightMargin: -12
                                    contentHeight: shotPage.implicitHeight + 16
                                    clip: true
                                    boundsBehavior: Flickable.StopAtBounds
                                    ScrollBar.vertical: SScrollBar { ui: root }

                                    SettingsScreenshot_UI {
                                        id: shotPage
                                        ui: root
                                        width: shotFlick.width - 28
                                    }
                                }
                            }
                        }

                        // ==========================================
                        // TAB 7: LOCK SCREEN STUDIO (SettingsLockScreen_UI.qml)
                        // ==========================================
                        Loader {
                            anchors.fill: parent
                            visible: root.currentTab === 7
                            opacity: root.tabReveal
                            active: root.currentTab === 7 || (root.tab7Visited && !root.perfMode)
                            sourceComponent: Component {
                                SettingsLockScreen_UI { host: root }
                            }
                        }
                    }
                }
            }
        }
    }
}
