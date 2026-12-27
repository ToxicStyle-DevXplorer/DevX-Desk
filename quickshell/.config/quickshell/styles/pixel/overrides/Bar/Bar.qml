pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "../../../../theme"
import "../../../../services"

Scope {
    id: barRoot

    // =========================================================================
    // СИНХРОНИЗАЦИЯ С ЖИВЫМ СИНГЛТОНОМ THEME (поддерживает Style Packs + overrides)
    // =========================================================================
    readonly property string clipHelperPath: (Quickshell.env("HOME") || "") + "/.config/quickshell/scripts/bar_clip_helper"
    property var barSt: Theme.resolveStyle("bar")

    Connections {
        target: Theme
        function onComponentOverrideChanged(id: string): void {
            if (id === "" || id === "bar") {
                barRoot.barSt = Theme.resolveStyle("bar");
            }
        }
    }

    function reloadStyleConfig(): void {
        Theme.reloadStylePacks();
        barRoot.barSt = Theme.resolveStyle("bar");
    }

    readonly property bool isDark: barSt.isDark
    readonly property bool isManga: barSt.isManga
    readonly property bool perfMode: Theme.uiPerfMode
    readonly property real fontScale: barSt.fontScale

    readonly property color uiBg: barSt.bg
    readonly property color uiSurface: barSt.elevated
    readonly property color uiCard: barSt.card
    readonly property color uiText: barSt.text
    readonly property color uiTextDim: barSt.textDim
    readonly property color uiAccent: barSt.accent
    readonly property color uiOnAccent: barSt.onAccent
    readonly property color uiBorderActive: barSt.borderActive
    readonly property color uiBorderDefault: barSt.border

    // Cached alpha colors shared by BarUp_UI & BarDown_UI
    readonly property color cChromaCyan: Qt.alpha("#05d9e8", 0.88)
    readonly property color cChromaPink: Qt.alpha("#ff2a6d", 0.88)
    readonly property color cInnerBg: Qt.alpha(uiBg, uiPanelAlpha)
    readonly property color cPopupBg: Qt.alpha(uiBg, Math.min(1.0, uiPanelAlpha + 0.03))
    readonly property color cInnerBorder: Qt.alpha(uiText, isDark ? 0.10 : 0.14)
    readonly property color cSlashGlow: Qt.alpha(uiAccent, 0.72)
    readonly property color cSheathWhite: Qt.alpha("#ffffff", 0.42)
    readonly property color cScanAccent: Qt.alpha(uiAccent, 0.75)
    readonly property color cPopupMangaShadow: Qt.alpha(uiAccent, 0.25)
    readonly property color cAccentHoverTint: Qt.alpha(uiAccent, 0.20)

    readonly property real uiRMul: barSt.rMul
    readonly property bool uiSolid: barSt.solid
    readonly property real uiPanelAlpha: barSt.alpha
    readonly property string uiFontDisplay: barSt.fontDisplay
    readonly property string uiFontMono: barSt.fontMono
    readonly property real uiDurMul: barSt.durMul
    readonly property int uiEaseStd: barSt.easeStd
    readonly property int uiEaseEmph: barSt.easeEmph
    readonly property real uiOvershoot: barSt.overshoot
    readonly property bool uiKatanaFx: barSt.fxEnabled

    // Директивы layout из активного Style Pack (O(1) чтение из barSt.layout)
    readonly property string barEdge: String(barSt.styleProp("bar.edge", "left")).toLowerCase() === "right" ? "right" : "left"
    readonly property bool isRightEdge: barEdge === "right"
    readonly property int cfgIslandWidth: Math.max(20, Math.min(64, Math.round(Number(barSt.styleProp("bar.width", 28)) || 28)))
    readonly property int cfgIslandMargin: Math.max(0, Math.min(48, Math.round(Number(barSt.styleProp("bar.margin", 10)) || 10)))
    readonly property bool cfgAutoHide: Boolean(barSt.styleProp("bar.autoHide", false))

    // Cached font sizes (avoid repeated uiFs() calls in BarUp_UI & BarDown_UI)
    readonly property int fs6: Math.max(6, Math.round(6 * Math.max(0.85, Math.min(1.25, fontScale))))
    readonly property int fs7: uiFs(7)
    readonly property int fs8: uiFs(8)
    readonly property int fs9: uiFs(9)
    readonly property int fs10: uiFs(10)
    readonly property int fs11: uiFs(11)
    readonly property int fs12: uiFs(12)

    function uiDur(ms: int): int {
        if (perfMode || uiDurMul <= 0) return 1;
        return Math.max(16, Math.round(ms * uiDurMul));
    }

    function uiFs(px: real): int {
        return Math.max(7, Math.round(px * Math.max(0.85, Math.min(1.25, fontScale))));
    }

    function uiRad(px: real): int {
        return Math.max(2, Math.round(px * Math.max(0.25, Math.min(1.4, uiRMul))));
    }

    // =========================================================================
    // БЫСТРЫЙ ОПРЕДЕЛИТЕЛЬ ИКОНОК ПРИЛОЖЕНИЙ (O(1) exact map + 10 grouped RegExp + bounded cache)
    // =========================================================================
    // Plain JS container inside readonly property: mutations never emit QML notify signals (zero binding loops)
    readonly property var _appIconCache: ({ map: ({}), size: 0 })

    readonly property var appExactMap: ({
        "code": { prio: 10, glyph: "\uf121" }, "code-oss": { prio: 10, glyph: "\uf121" },
        "codium": { prio: 10, glyph: "\uf121" }, "vscodium": { prio: 10, glyph: "\uf121" },
        "cursor": { prio: 10, glyph: "\uf121" }, "zed": { prio: 10, glyph: "\uf121" },
        "dev.zed.zed": { prio: 10, glyph: "\uf121" }, "nvim": { prio: 10, glyph: "\ue62b" },
        "neovim": { prio: 10, glyph: "\ue62b" }, "neovide": { prio: 10, glyph: "\ue62b" },
        "vim": { prio: 10, glyph: "\ue62b" }, "emacs": { prio: 10, glyph: "\ue632" },
        "firefox": { prio: 9, glyph: "\uf269" }, "librewolf": { prio: 9, glyph: "\uf269" },
        "zen": { prio: 9, glyph: "\uf0ac" }, "zen-browser": { prio: 9, glyph: "\uf0ac" },
        "google-chrome": { prio: 9, glyph: "\uf268" }, "chromium": { prio: 9, glyph: "\uf268" },
        "brave-browser": { prio: 9, glyph: "\uf0ac" }, "vivaldi-stable": { prio: 9, glyph: "\uf0ac" },
        "org.telegram.desktop": { prio: 8, glyph: "\uf2c6" }, "telegramdesktop": { prio: 8, glyph: "\uf2c6" },
        "ayugramdesktop": { prio: 8, glyph: "\uf2c6" }, "discord": { prio: 8, glyph: "\uf1ff" },
        "vesktop": { prio: 8, glyph: "\uf1ff" }, "slack": { prio: 8, glyph: "\uf198" },
        "spotify": { prio: 7, glyph: "\uf1bc" }, "mpv": { prio: 7, glyph: "\uf008" },
        "vlc": { prio: 7, glyph: "\uf008" }, "steam": { prio: 6, glyph: "\uf1b6" },
        "blender": { prio: 5, glyph: "\uf1b2" }, "gimp": { prio: 5, glyph: "\uf1fc" },
        "obs": { prio: 5, glyph: "\uf03d" }, "com.obsproject.studio": { prio: 5, glyph: "\uf03d" },
        "obsidian": { prio: 4, glyph: "\uf249" }, "zathura": { prio: 4, glyph: "\uf02d" },
        "thunar": { prio: 3, glyph: "\uf07b" }, "dolphin": { prio: 3, glyph: "\uf07b" },
        "org.kde.dolphin": { prio: 3, glyph: "\uf07b" }, "nautilus": { prio: 3, glyph: "\uf07b" },
        "yazi": { prio: 3, glyph: "\uf07b" }, "pavucontrol": { prio: 2, glyph: "\uf028" },
        "kitty": { prio: 1, glyph: "\uf120" }, "ghostty": { prio: 1, glyph: "\uf120" },
        "com.mitchellh.ghostty": { prio: 1, glyph: "\uf120" }, "alacritty": { prio: 1, glyph: "\uf120" },
        "foot": { prio: 1, glyph: "\uf120" }, "wezterm": { prio: 1, glyph: "\uf120" }
    })

    // Compact fallback rules grouped by priority
    readonly property var appRegexRules: [
        { re: /(neovim|nvim|neovide|\bvim\b|gvim)/, prio: 10, glyph: "\ue62b" },
        { re: /(pycharm)/, prio: 10, glyph: "\ue73c" },
        { re: /(goland)/, prio: 10, glyph: "\ue627" },
        { re: /(rustrover)/, prio: 10, glyph: "\ue7a8" },
        { re: /(webstorm)/, prio: 10, glyph: "\ue74e" },
        { re: /(clion)/, prio: 10, glyph: "\ue61d" },
        { re: /(android-studio)/, prio: 10, glyph: "\uf17b" },
        { re: /(emacs)/, prio: 10, glyph: "\ue632" },
        { re: /(vscodium|codium|\bcode\b|code-oss|visual-studio-code|cursor|\bzed\b|dev\.zed\.zed|sublime|jetbrains|intellij|idea|datagrip|rider|phpstorm|rubymine|qtcreator)/, prio: 10, glyph: "\uf121" },
        { re: /(kate|kwrite|lapce|helix|geany|mousepad|gedit|gnome-text-editor|leafpad|featherpad)/, prio: 10, glyph: "\uf15c" },
        { re: /(postman|insomnia|bruno|hoppscotch)/, prio: 10, glyph: "\uf1d8" },
        { re: /(dbeaver|beekeeper|pgadmin)/, prio: 10, glyph: "\uf1c0" },
        { re: /(gitkraken|sublime_merge|gitahead|gitg|meld|kompare)/, prio: 10, glyph: "\uf1d3" },
        { re: /(firefox|librewolf|floorp|waterfox)/, prio: 9, glyph: "\uf269" },
        { re: /(google-chrome|chromium|thorium|ungoogled-chromium)/, prio: 9, glyph: "\uf268" },
        { re: /(\bzen\b|zen-browser|zen_browser|brave|vivaldi|opera|microsoft-edge|\bedge\b|tor-browser|torbrowser|qutebrowser|epiphany|falkon|midori|nyxt)/, prio: 9, glyph: "\uf0ac" },
        { re: /(telegram|ayugram|kotatogram|64gram)/, prio: 8, glyph: "\uf2c6" },
        { re: /(discord|vesktop|armcord|webcord|dorion)/, prio: 8, glyph: "\uf1ff" },
        { re: /(whatsapp|wasistlos|zapzap)/, prio: 8, glyph: "\uf232" },
        { re: /(slack)/, prio: 8, glyph: "\uf198" },
        { re: /(thunderbird|betterbird|geary|evolution|mailspring|kmail|claws-mail)/, prio: 8, glyph: "\uf0e0" },
        { re: /(signal|element|nheko|fractal|cinny|skype|viber|\bteams\b|teams-for-linux|\bzoom\b|mattermost|rocketchat|zulip|hexchat|weechat)/, prio: 8, glyph: "\uf086" },
        { re: /(spotify)/, prio: 7, glyph: "\uf1bc" },
        { re: /(youtube-music|freetube|pear-desktop)/, prio: 7, glyph: "\uf16a" },
        { re: /(vlc|mpv|celluloid|haruna|smplayer|totem|dragon|clapper|stremio|kodi|plex)/, prio: 7, glyph: "\uf008" },
        { re: /(cider|amberol|rhythmbox|elisa|lollypop|strawberry|clementine|audacious|deadbeef|feishin|tauon|audacity|tenacity|ardour|lmms|reaper|bitwig|calf|carla)/, prio: 7, glyph: "\uf001" },
        { re: /(steam)/, prio: 6, glyph: "\uf1b6" },
        { re: /(prismlauncher|minecraft|modrinth|atlauncher|multimc|lutris|heroic|gamescope|osu|bottles|wine|protontricks|retroarch|duckstation|pcsx2|rpcs3|dolphin-emu|yuzu|ryujinx|ppsspp|citra)/, prio: 6, glyph: "\uf11b" },
        { re: /(blender|freecad|openscad|prusaslicer|orcaslicer|cura)/, prio: 5, glyph: "\uf1b2" },
        { re: /(gimp|inkscape|krita|figma|darktable|rawtherapee|digikam|aseprite|libresprite|pinta|mypaint)/, prio: 5, glyph: "\uf1fc" },
        { re: /(\bobs\b|obsproject|kdenlive|resolve|shotcut|openshot|pitivi|handbrake)/, prio: 5, glyph: "\uf03d" },
        { re: /(loupe|gwenview|\beog\b|swayimg|\bfeh\b|\bimv\b|nomacs|ristretto|viewnior)/, prio: 5, glyph: "\uf03e" },
        { re: /(obsidian|logseq|notion|joplin|anytype|appflowy|trilium|standard-notes|xournalpp|rnote|anki)/, prio: 4, glyph: "\uf249" },
        { re: /(zathura|okular|evince|papers|sioyek|mupdf|qpdfview|calibre|foliate|koreader)/, prio: 4, glyph: "\uf02d" },
        { re: /(libreoffice|soffice|swriter|scalc|simpress|onlyoffice|desktopeditors|wps)/, prio: 4, glyph: "\uf15c" },
        { re: /(thunar|dolphin|nautilus|nemo|pcmanfm|caja|spacefm|doublecmd|krusader|yazi|ranger|\blf\b|\bmc\b|vifm|nnn)/, prio: 3, glyph: "\uf07b" },
        { re: /(file-roller|\bark\b|engrampa|xarchiver|peazip)/, prio: 3, glyph: "\uf1c6" },
        { re: /(keepassxc|1password|gnome-keyring|seahorse|bitwarden)/, prio: 2, glyph: "\uf023" },
        { re: /(qbittorrent|transmission|deluge|fragments|motrix|aria2|nicotine)/, prio: 2, glyph: "\uf019" },
        { re: /(docker|podman)/, prio: 2, glyph: "\uf308" },
        { re: /(virt-manager|virtualbox|vmware|qemu|gnome-boxes)/, prio: 2, glyph: "\uf108" },
        { re: /(btop|htop|missioncenter|gnome-system-monitor|ksysguard|plasma-systemmonitor|resources)/, prio: 2, glyph: "\uf080" },
        { re: /(pavucontrol|easyeffects|helvum|qpwgraph|jamesdsp)/, prio: 2, glyph: "\uf028" },
        { re: /(blueman|overskride)/, prio: 2, glyph: "\uf293" },
        { re: /(nm-connection|nm-applet|iwgtk|wireguard|protonvpn|mullvad|openvpn|wireshark)/, prio: 2, glyph: "\uf1eb" },
        { re: /(gparted|gnome-disks|partitionmanager|baobab|qdirstat|filelight|pamac|bauh|octopi|nwg-look|qt5ct|qt6ct|lxappearance|kvantummanager|timeshift|bleachbit|stacer|grub-customizer)/, prio: 2, glyph: "\uf013" },
        { re: /(ghostty|kitty|alacritty|wezterm|foot|konsole|gnome-terminal|ptyxis|tilix|terminator|xterm|urxvt|\bst\b|st-256color|rio|warp)/, prio: 1, glyph: "\uf120" }
    ]

    function matchAppRule(text: string): var {
        if (!text) return null;
        const exact = appExactMap[text];
        if (exact) return exact;
        for (let i = 0; i < appRegexRules.length; i++) {
            if (appRegexRules[i].re.test(text)) {
                return { prio: appRegexRules[i].prio, glyph: appRegexRules[i].glyph };
            }
        }
        return null;
    }

    function clientInfoForWindow(w: var): var {
        if (!w) return { prio: 0, glyph: "" };
        const ipc = w.lastIpcObject;
        const rawCls = ipc ? (ipc["class"] || ipc.initialClass || w.appId || "") : (w.appId || "");
        const cls = String(rawCls).toLowerCase().trim();
        const rawTitle = w.title || (ipc ? ipc.title : "") || "";
        const title = String(rawTitle).toLowerCase().trim();
        const cacheKey = cls !== "" ? ("c:" + cls) : ("t:" + title);

        const cacheMap = _appIconCache.map;
        const cached = cacheMap[cacheKey];
        if (cached) return cached;

        let res = matchAppRule(cls);
        if (!res && title !== "") res = matchAppRule(title);
        if (!res) res = { prio: 0, glyph: "" };

        if (_appIconCache.size >= 256) {
            _appIconCache.map = ({});
            _appIconCache.size = 0;
        }
        _appIconCache.map[cacheKey] = res;
        _appIconCache.size++;
        return res;
    }

    // =========================================================================
    // ЕДИНЫЙ НАТИВНЫЙ C++20 ДВИЖОК БУФЕРА ОБМЕНА (bar_clip_helper)
    // =========================================================================
    property string clipType: "empty"
    property string lastClipLabel: ""
    property string lastClipTarget: ""
    property int clipSeq: 0
    property string _pendingCopyPayload: ""

    signal clipboardFx(string target, string label, bool heavyImpact)

    Component.onDestruction: {
        clipRefreshDelay.stop();
        clipPollTimer.stop();
        if (clipProbeProc.running) clipProbeProc.running = false;
        if (clipCopyProc.running) clipCopyProc.running = false;
        if (clipSmartOpenProc.running) clipSmartOpenProc.running = false;
        if (clipShotProc.running) clipShotProc.running = false;
        if (clipInboxProc.running) clipInboxProc.running = false;
        if (clipWipeProc.running) clipWipeProc.running = false;
    }

    function emitClipFx(target: string, label: string, heavyImpact: bool): void {
        lastClipTarget = target;
        lastClipLabel = label;
        clipSeq++;
        clipboardFx(target, label, !!heavyImpact);
    }

    function refreshClipType(): void {
        if (!clipProbeProc.running) {
            clipProbeProc.running = true;
        }
    }

    Timer {
        id: clipRefreshDelay
        interval: 260
        onTriggered: barRoot.refreshClipType()
    }

    FileView {
        id: clipHistoryWatch
        path: (Quickshell.env("HOME") || "") + "/.local/share/quickshell/clipboard/history.json"
        blockLoading: false
        watchChanges: true
        onFileChanged: barRoot.refreshClipType()
    }

    Timer {
        id: clipPollTimer
        interval: 60000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: barRoot.refreshClipType()
    }

    Process {
        id: clipProbeProc
        command: [barRoot.clipHelperPath, "probe"]
        stdout: StdioCollector {
            onStreamFinished: {
                const res = (text || "").trim();
                if (res === "image" || res === "link" || res === "text" || res === "empty") {
                    barRoot.clipType = res;
                }
            }
        }
    }

    Process {
        id: clipCopyProc
        command: [barRoot.clipHelperPath, "copy"]
        stdinEnabled: true
        onStarted: {
            write(barRoot._pendingCopyPayload);
            stdinEnabled = false;
        }
        onExited: {
            stdinEnabled = true;
            clipRefreshDelay.restart();
        }
    }

    Process {
        id: clipSmartOpenProc
    }

    Process {
        id: clipShotProc
        command: [barRoot.clipHelperPath, "shot"]
        onExited: function(exitCode) {
            if (exitCode === 0) {
                barRoot.emitClipFx("up", "SHOT", true);
                clipRefreshDelay.restart();
            }
        }
    }

    Process {
        id: clipInboxProc
        command: [barRoot.clipHelperPath, "inbox"]
        onExited: function(exitCode) {
            if (exitCode === 0) {
                barRoot.emitClipFx("down", "SAVED", false);
            }
        }
    }

    Process {
        id: clipWipeProc
        command: [barRoot.clipHelperPath, "wipe"]
        onExited: {
            barRoot.clipType = "empty";
            barRoot.emitClipFx("down", "WIPE", true);
        }
    }

    function copyTextToClipboard(text: string, target: string, label: string, heavyImpact: bool): void {
        if (!text || text === "") return;
        _pendingCopyPayload = String(text);
        if (clipCopyProc.running) clipCopyProc.running = false;
        clipCopyProc.stdinEnabled = true;
        clipCopyProc.running = true;
        emitClipFx(target, label || "COPY", !!heavyImpact);
    }

    function smartPasteAction(target: string): void {
        if (clipSmartOpenProc.running) clipSmartOpenProc.running = false;
        clipSmartOpenProc.command = [clipHelperPath, "smart-open"];
        clipSmartOpenProc.running = true;
        emitClipFx(target || "up", "OPEN", false);
    }

    function captureRegionToClipboard(): void {
        if (clipShotProc.running) clipShotProc.running = false;
        clipShotProc.running = true;
    }

    function searchPrimarySelection(): void {
        if (clipSmartOpenProc.running) clipSmartOpenProc.running = false;
        clipSmartOpenProc.command = [clipHelperPath, "search-primary"];
        clipSmartOpenProc.running = true;
        emitClipFx("down", "FIND", false);
    }

    function appendClipToInbox(): void {
        if (clipInboxProc.running) clipInboxProc.running = false;
        clipInboxProc.running = true;
    }

    function wipeClipboard(): void {
        if (clipWipeProc.running) clipWipeProc.running = false;
        clipWipeProc.running = true;
    }

    // =========================================================================
    // ИНСТАНСЫ ПАНЕЛИ НА КАЖДЫЙ МОНИТОР
    // =========================================================================
    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: barWindow
            required property var modelData
            screen: modelData

            // === ЕДИНЫЙ ИСТОЧНИК ИСТИНЫ ГЕОМЕТРИИ (Style Pack layout.bar.*) ===
            readonly property bool isRightEdge: barRoot.isRightEdge
            readonly property int islandWidth: barRoot.cfgIslandWidth
            readonly property int islandMargin: barRoot.cfgIslandMargin
            readonly property bool forceAutoHide: barRoot.cfgAutoHide
            readonly property int islandVisibleX: isRightEdge ? Math.max(0, width - islandMargin - islandWidth) : islandMargin
            readonly property int islandHiddenX: isRightEdge ? (width + 16) : -(islandWidth + 16)
            readonly property real islandRadius: barRoot.uiRMul < 0.40
                                                 ? Math.max(2, Math.round((islandWidth / 2) * (barRoot.uiRMul / 0.45)))
                                                 : (islandWidth / 2)

            // Прокси стиля и буфера для BarUp_UI / BarDown_UI
            readonly property var ui: barRoot
            readonly property string clipType: barRoot.clipType

            anchors {
                left: !barWindow.isRightEdge
                right: barWindow.isRightEdge
                top: true
                bottom: true
            }

            implicitWidth: islandMargin + islandWidth + 8
            exclusiveZone: (SystemState.barVisible && !barWindow.effectiveAutoHide)
                           ? (islandMargin + islandWidth)
                           : 0
            color: "transparent"

            // Ноль фантомных зон: Wayland пропускает клики везде, кроме 2 капсул (+4px край в fullscreen/autoHide)
            mask: Region {
                Region { item: topIsland }
                Region { item: bottomIsland }
                Region {
                    x: barWindow.isRightEdge ? Math.max(0, barWindow.width - 4) : 0
                    y: 0
                    width: (barWindow.hasFullscreen || barWindow.forceAutoHide) ? 4 : 0
                    height: barWindow.height
                }
            }

            property bool appeared: false
            property int lastWsBeforeEmpty: -1

            Component.onCompleted: appearTimer.start()

            Timer {
                id: appearTimer
                interval: 60
                repeat: false
                onTriggered: barWindow.appeared = true
            }

            // --- Мультимониторность и фокус монитора ---
            readonly property bool isFocusedMonitor: (!Hyprland.focusedMonitor || !barWindow.screen || Hyprland.focusedMonitor.name === barWindow.screen.name)

            property int _cachedWsId: 1
            readonly property int rawWsId: (Hyprland.focusedWorkspace && Hyprland.focusedWorkspace.id > 0)
                                           ? Hyprland.focusedWorkspace.id
                                           : -1
            onRawWsIdChanged: {
                if (rawWsId > 0) _cachedWsId = rawWsId;
            }
            readonly property int activeWsId: rawWsId > 0 ? rawWsId : _cachedWsId

            // --- Единый однопроходный агрегатор wsSnapshot (O(1) чтение для всего бара) ---
            readonly property var wsSnapshot: {
                const counts = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0];
                const bestPrios = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0];
                const bestGlyphs = ["", "", "", "", "", "", "", "", "", ""];
                let hasFs = false;
                let maxOcc = 4;

                if (Hyprland.toplevels && Hyprland.toplevels.values) {
                    const wins = Hyprland.toplevels.values;
                    const actWs = barWindow.activeWsId;
                    for (let i = 0; i < wins.length; i++) {
                        const w = wins[i];
                        if (!w || !w.workspace) continue;
                        const wid = w.workspace.id;
                        if (wid === actWs && w.fullscreen && w.fullscreen !== 0) {
                            hasFs = true;
                        }
                        if (wid >= 1 && wid <= 9) {
                            counts[wid]++;
                            if (wid > maxOcc) maxOcc = wid;
                            const info = barRoot.clientInfoForWindow(w);
                            if (info.prio > bestPrios[wid]) {
                                bestPrios[wid] = info.prio;
                                bestGlyphs[wid] = info.glyph;
                            }
                        }
                    }
                }
                if (Hyprland.workspaces && Hyprland.workspaces.values) {
                    const list = Hyprland.workspaces.values;
                    for (let i = 0; i < list.length; i++) {
                        const ws = list[i];
                        if (ws && ws.id > maxOcc && ws.id <= 9) {
                            maxOcc = ws.id;
                        }
                    }
                }
                return {
                    counts: counts,
                    hasFullscreen: hasFs,
                    bestGlyphs: bestGlyphs,
                    maxOccupiedWs: maxOcc
                };
            }

            readonly property bool hasFullscreen: wsSnapshot.hasFullscreen
            readonly property int maxVisibleWs: Math.min(9, Math.max(wsSnapshot.maxOccupiedWs, activeWsId))

            readonly property bool edgeRevealed: edgeHoverHandler.hovered || topIsland.containsPointer || bottomIsland.containsPointer
            readonly property bool effectiveAutoHide: (hasFullscreen || forceAutoHide) && !edgeRevealed && !SystemState.osdVisible
            readonly property bool shown: barWindow.appeared && SystemState.barVisible && !effectiveAutoHide

            onShownChanged: {
                if (shown && hasFullscreen) {
                    topIsland.triggerSheathGlint();
                    bottomIsland.triggerSheathGlint();
                }
            }

            function wsHasWindows(wsId: int): bool {
                return (wsId >= 1 && wsId <= 9) ? (wsSnapshot.counts[wsId] > 0) : false;
            }

            function wsWindowCount(wsId: int): int {
                return (wsId >= 1 && wsId <= 9) ? wsSnapshot.counts[wsId] : 0;
            }

            function wsBestGlyph(wsId: int): string {
                return (wsId >= 1 && wsId <= 9) ? wsSnapshot.bestGlyphs[wsId] : "";
            }

            function activeWindowMetadata(): string {
                const ws = barWindow.activeWsId;
                const w = Hyprland.focusedToplevel;
                if (!w) return "[WS " + ws + "] Desktop — Empty";
                const ipc = w.lastIpcObject;
                const cls = ipc ? (ipc["class"] || ipc.initialClass || w.appId || "window") : (w.appId || "window");
                const title = w.title || (ipc ? ipc.title : "") || cls;
                return "[WS " + ws + "] " + cls + " — " + title;
            }

            function toggleEmptyWorkspace(): void {
                if (lastWsBeforeEmpty > 0 && lastWsBeforeEmpty !== activeWsId) {
                    const backWs = lastWsBeforeEmpty;
                    lastWsBeforeEmpty = -1;
                    topIsland.hyprWorkspace(backWs);
                    return;
                }
                let emptyWs = -1;
                for (let i = 1; i <= 9; i++) {
                    if (!wsHasWindows(i) && i !== activeWsId) {
                        emptyWs = i;
                        break;
                    }
                }
                if (emptyWs > 0) {
                    lastWsBeforeEmpty = activeWsId;
                    topIsland.hyprWorkspace(emptyWs);
                }
            }

            // Прокси-методы буфера обмена
            function copyActiveWindowMeta(): void {
                barRoot.copyTextToClipboard(activeWindowMetadata(), "up", "WIN", true);
            }
            function copyWorkspaceList(wsId: int, windowsArr: var): void {
                const pad = wsId < 10 ? ("0" + wsId) : String(wsId);
                if (!windowsArr || windowsArr.length === 0) {
                    barRoot.copyTextToClipboard("WS " + pad + ": empty", "up", "LIST", false);
                    return;
                }
                const names = windowsArr.map(function(w) {
                    return w.appClass + (w.title ? (" (" + w.title + ")") : "");
                });
                barRoot.copyTextToClipboard("WS " + pad + ": " + names.join(", "), "up", "LIST", true);
            }
            function smartPaste(target: string): void { barRoot.smartPasteAction(target); }
            function captureRegion(): void { barRoot.captureRegionToClipboard(); }
            function copySystemSnapshot(): void {
                const vol = SystemState.muted ? "MUTE" : (SystemState.volume + "%");
                const bat = SystemState.hasBattery ? (SystemState.batteryPercent + "% (" + SystemState.batteryStatus + ")") : "AC";
                const net = (SystemState.wifiEnabled ? "WiFi:ON" : "WiFi:OFF") + (SystemState.vpnActive ? "+VPN" : "");
                const snap = "WM: Hyprland | Layout: " + SystemState.layout +
                             " | Vol: " + vol +
                             " | Brt: " + SystemState.brightness + "%" +
                             " | Power: " + SystemState.powerProfile +
                             " | Bat: " + bat +
                             " | Net: " + net;
                barRoot.copyTextToClipboard(snap, "down", "SNAP", true);
            }
            function searchPrimary(): void { barRoot.searchPrimarySelection(); }
            function copyAccentHex(): void {
                barRoot.copyTextToClipboard(barRoot.uiAccent.toString().toUpperCase(), "down", "HEX", false);
            }
            function appendClipInbox(): void { barRoot.appendClipToInbox(); }
            function wipeClipboard(): void { barRoot.wipeClipboard(); }

            Connections {
                target: barRoot
                function onClipboardFx(target, label, heavyImpact) {
                    if (target === "up" || target === "both") {
                        topIsland.triggerClipScan(label, heavyImpact);
                    }
                    if (target === "down" || target === "both") {
                        bottomIsland.triggerClipScan(label, heavyImpact);
                    }
                }
            }

            // 4px полоска-триггер у активного края (активна строго при hasFullscreen или autoHide)
            Item {
                anchors.left: barWindow.isRightEdge ? undefined : parent.left
                anchors.right: barWindow.isRightEdge ? parent.right : undefined
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: 4
                visible: barWindow.hasFullscreen || barWindow.forceAutoHide

                HoverHandler {
                    id: edgeHoverHandler
                    enabled: barWindow.hasFullscreen || barWindow.forceAutoHide
                }
            }

            Item {
                id: barContent
                anchors.fill: parent
                readonly property var winRef: barWindow
                readonly property real barFitScale: (height - 28 >= topIsland.height + bottomIsland.height)
                                                    ? 1.0
                                                    : Math.max(0.52, (height - 28) / Math.max(1, topIsland.height + bottomIsland.height))
                opacity: barWindow.isFocusedMonitor ? 1.0 : 0.65
                Behavior on opacity {
                    enabled: !barRoot.perfMode
                    NumberAnimation { duration: barRoot.uiDur(220); easing.type: barRoot.uiEaseStd }
                }

                BarUp_UI {
                    id: topIsland
                    barWindow: barContent.winRef
                    scale: barContent.barFitScale
                    transformOrigin: barWindow.isRightEdge ? Item.TopRight : Item.TopLeft
                }

                BarDown_UI {
                    id: bottomIsland
                    barWindow: barContent.winRef
                    scale: barContent.barFitScale
                    transformOrigin: barWindow.isRightEdge ? Item.BottomRight : Item.BottomLeft
                }
            }
        }
    }
}
