import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import "../../theme"
import "../../services"

Rectangle {
    id: topIsland
    required property var barWindow
    readonly property var ui: barWindow.ui

    readonly property int slotStep: 18
    readonly property int activeIndex: Math.max(0, Math.min(barWindow.maxVisibleWs - 1, barWindow.activeWsId - 1))
    readonly property bool containsPointer: islandHoverHandler.hovered || wsTrackHover.hovered || popupHovered

    property int hoveredWsId: -1
    property bool popupHovered: false

    // --- Состояния Katana Slash FX ---
    property real shakeX: 0
    property real slashProgress: -1.0
    property real slashY: 0
    property bool impactActive: false
    property real chromaOffset: 0.0
    property real sheathProgress: -1.0
    property real scanProgress: -1.0
    property string clipMiniStatus: ""

    function triggerKatanaSlash(atY, withImpact) {
        if (!ui.uiKatanaFx) return;
        slashY = atY;
        katanaSlashAnim.restart();
        chromaPulseAnim.restart();
        if (withImpact) impactAnim.restart();
    }

    function triggerChromaBurst() {
        if (!ui.uiKatanaFx) return;
        chromaPulseAnim.restart();
    }

    function triggerMicroShake() {
        if (!ui.uiKatanaFx) return;
        microShakeAnim.restart();
    }

    function triggerSheathGlint() {
        if (!ui.uiKatanaFx) return;
        sheathGlintAnim.restart();
    }

    function triggerClipScan(label, heavyImpact) {
        clipMiniStatus = label || "COPY";
        clipStatusTimer.restart();
        if (!ui.uiKatanaFx) return;
        clipScanAnim.restart();
        chromaPulseAnim.restart();
        if (heavyImpact) {
            impactAnim.restart();
            microShakeAnim.restart();
        }
    }

    // Реакция на urgent workspace (Impact Micro-Shake)
    Connections {
        target: SystemState
        function onUrgentWsIdChanged() {
            if (SystemState.urgentWsId > 0) {
                topIsland.triggerMicroShake();
                topIsland.triggerChromaBurst();
            }
        }
    }

    // --- Анимации Katana Slash ---
    SequentialAnimation {
        id: impactAnim
        ScriptAction { script: topIsland.impactActive = true }
        PauseAnimation { duration: 75 }
        ScriptAction { script: topIsland.impactActive = false }
    }

    SequentialAnimation {
        id: chromaPulseAnim
        NumberAnimation { target: topIsland; property: "chromaOffset"; to: 2.6; duration: 32; easing.type: Easing.OutQuad }
        PauseAnimation { duration: 35 }
        NumberAnimation { target: topIsland; property: "chromaOffset"; to: 0.0; duration: 85; easing.type: Easing.OutExpo }
    }

    SequentialAnimation {
        id: microShakeAnim
        NumberAnimation { target: topIsland; property: "shakeX"; to: -2.0; duration: 24 }
        NumberAnimation { target: topIsland; property: "shakeX"; to: 2.0; duration: 24 }
        NumberAnimation { target: topIsland; property: "shakeX"; to: -1.5; duration: 24 }
        NumberAnimation { target: topIsland; property: "shakeX"; to: 1.5; duration: 24 }
        NumberAnimation { target: topIsland; property: "shakeX"; to: 0.0; duration: 24 }
    }

    NumberAnimation {
        id: katanaSlashAnim
        target: topIsland
        property: "slashProgress"
        from: 0.0
        to: 1.0
        duration: Math.max(80, Math.round(140 * Math.max(0.5, ui.uiDurMul)))
        easing.type: Easing.OutExpo
        onStopped: topIsland.slashProgress = -1.0
    }

    NumberAnimation {
        id: sheathGlintAnim
        target: topIsland
        property: "sheathProgress"
        from: 0.0
        to: 1.0
        duration: ui.uiDur(240)
        easing.type: Easing.OutCubic
        onStopped: topIsland.sheathProgress = -1.0
    }

    NumberAnimation {
        id: clipScanAnim
        target: topIsland
        property: "scanProgress"
        from: 0.0
        to: 1.0
        duration: ui.uiDur(260)
        easing.type: Easing.OutQuad
        onStopped: topIsland.scanProgress = -1.0
    }

    Timer {
        id: clipStatusTimer
        interval: 950
        onTriggered: topIsland.clipMiniStatus = ""
    }

    // --- Hyprland dispatchers ---
    function luaStr(val) {
        return "'" + String(val).replace(/\\/g, "\\\\").replace(/'/g, "\\'") + "'";
    }

    function hyprWorkspace(wsArg) {
        const arg = luaStr(wsArg);
        Hyprland.dispatch(
            "function() " +
            "local d = hl.dsp; local w = d.workspace; " +
            "if type(w) == 'function' or (getmetatable(w) and getmetatable(w).__call) then hl.dispatch(w(" + arg + ")) " +
            "elseif type(w) == 'table' then local fn = w.focus or w['goto'] or w.switch or w.open or w.set; if fn then hl.dispatch(fn(" + arg + ")) end " +
            "elseif d.workspace_focus then hl.dispatch(d.workspace_focus(" + arg + ")) end " +
            "end"
        );
    }

    function hyprFocusWindow(addr, fallbackWs) {
        const arg = luaStr(addr);
        const ws = (fallbackWs && fallbackWs > 0) ? luaStr(fallbackWs) : "";
        Hyprland.dispatch(
            "function() " +
            "local d = hl.dsp; local win = d.window; " +
            "if type(win) == 'table' and win.focus then hl.dispatch(win.focus(" + arg + ")) " +
            "elseif d.focuswindow then hl.dispatch(d.focuswindow(" + arg + ")) " +
            (ws !== "" ? "elseif type(d.workspace) == 'function' or (getmetatable(d.workspace) and getmetatable(d.workspace).__call) then hl.dispatch(d.workspace(" + ws + ")) " : "") +
            "end end"
        );
    }

    function hyprCloseWindow(addr) {
        const arg = luaStr(addr);
        Hyprland.dispatch(
            "function() " +
            "local d = hl.dsp; local win = d.window; " +
            "if type(win) == 'table' and win.close then hl.dispatch(win.close(" + arg + ")) " +
            "elseif d.closewindow then hl.dispatch(d.closewindow(" + arg + ")) end " +
            "end"
        );
    }

    function hyprCycleWindow(dir) {
        const arg = (dir && dir !== "") ? luaStr(dir) : "";
        Hyprland.dispatch(
            "function() " +
            "local d = hl.dsp; local win = d.window; " +
            "if type(win) == 'table' and win.cyclenext then hl.dispatch(win.cyclenext(" + arg + ")) " +
            "elseif d.cyclenext then hl.dispatch(d.cyclenext(" + arg + ")) end " +
            "end"
        );
    }

    function handleClipboardModifiers(mouse) {
        if (mouse.modifiers & Qt.ControlModifier) {
            if (mouse.button === Qt.LeftButton) {
                barWindow.copyActiveWindowMeta();
                return true;
            }
            if (mouse.button === Qt.RightButton) {
                barWindow.smartPaste("up");
                return true;
            }
            if (mouse.button === Qt.MiddleButton) {
                barWindow.captureRegion();
                return true;
            }
        }
        return false;
    }

    Timer {
        id: closePopupTimer
        interval: 220
        onTriggered: {
            if (!topIsland.popupHovered && !wsTrackHover.hovered) {
                topIsland.hoveredWsId = -1;
            }
        }
    }

    property var _appIconCache: ({})

    readonly property var appIconRules: [
        { re: /(vscodium|codium)/, prio: 10, glyph: "\uf121" },
        { re: /(\bcode\b|code-oss|visual-studio-code|cursor)/, prio: 10, glyph: "\uf121" },
        { re: /(\bzed\b|dev\.zed\.zed)/, prio: 10, glyph: "\uf121" },
        { re: /(neovim|nvim|neovide)/, prio: 10, glyph: "\ue62b" },
        { re: /(\bvim\b|gvim)/, prio: 10, glyph: "\ue62b" },
        { re: /(emacs)/, prio: 10, glyph: "\ue632" },
        { re: /(sublime_text|sublime)/, prio: 10, glyph: "\uf121" },
        { re: /(pycharm)/, prio: 10, glyph: "\ue73c" },
        { re: /(goland)/, prio: 10, glyph: "\ue627" },
        { re: /(rustrover)/, prio: 10, glyph: "\ue7a8" },
        { re: /(webstorm)/, prio: 10, glyph: "\ue74e" },
        { re: /(clion)/, prio: 10, glyph: "\ue61d" },
        { re: /(android-studio)/, prio: 10, glyph: "\uf17b" },
        { re: /(jetbrains|intellij|idea|datagrip|rider|phpstorm|rubymine)/, prio: 10, glyph: "\uf121" },
        { re: /(qtcreator)/, prio: 10, glyph: "\uf121" },
        { re: /(kate|kwrite|lapce|helix|geany|mousepad|gedit|gnome-text-editor|leafpad|featherpad)/, prio: 10, glyph: "\uf15c" },
        { re: /(postman|insomnia|bruno|hoppscotch)/, prio: 10, glyph: "\uf1d8" },
        { re: /(dbeaver|beekeeper|pgadmin)/, prio: 10, glyph: "\uf1c0" },
        { re: /(gitkraken|sublime_merge|gitahead|gitg|meld|kompare)/, prio: 10, glyph: "\uf1d3" },

        { re: /(firefox|librewolf|floorp|waterfox)/, prio: 9, glyph: "\uf269" },
        { re: /(\bzen\b|zen-browser|zen_browser)/, prio: 9, glyph: "\uf0ac" },
        { re: /(google-chrome|chromium|thorium|ungoogled-chromium)/, prio: 9, glyph: "\uf268" },
        { re: /(brave|vivaldi|opera|microsoft-edge|\bedge\b|tor-browser|torbrowser|qutebrowser|epiphany|falkon|midori|nyxt)/, prio: 9, glyph: "\uf0ac" },

        { re: /(telegram|ayugram|kotatogram|64gram)/, prio: 8, glyph: "\uf2c6" },
        { re: /(discord|vesktop|armcord|webcord|dorion)/, prio: 8, glyph: "\uf1ff" },
        { re: /(whatsapp|wasistlos|zapzap)/, prio: 8, glyph: "\uf232" },
        { re: /(slack)/, prio: 8, glyph: "\uf198" },
        { re: /(signal|element|nheko|fractal|cinny|skype|viber|\bteams\b|teams-for-linux|\bzoom\b|mattermost|rocketchat|zulip|hexchat|weechat)/, prio: 8, glyph: "\uf086" },
        { re: /(thunderbird|betterbird|geary|evolution|mailspring|kmail|claws-mail)/, prio: 8, glyph: "\uf0e0" },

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

    function matchAppRule(text) {
        if (!text) return null;
        for (let i = 0; i < appIconRules.length; i++) {
            if (appIconRules[i].re.test(text)) {
                return { prio: appIconRules[i].prio, glyph: appIconRules[i].glyph };
            }
        }
        return null;
    }

    function clientInfoForWindow(w) {
        if (!w) return { prio: 0, glyph: "" };
        const ipc = w.lastIpcObject || {};
        const cls = ((ipc["class"] || ipc.initialClass || w.appId || "") + "").toLowerCase().trim();
        const title = ((w.title || ipc.title || "") + "").toLowerCase().trim();
        const cacheKey = cls !== "" ? ("c:" + cls) : ("t:" + title);

        if (_appIconCache[cacheKey]) return _appIconCache[cacheKey];

        let res = matchAppRule(cls);
        if (!res && title !== "") res = matchAppRule(title);
        if (!res) res = { prio: 0, glyph: "" };

        _appIconCache[cacheKey] = res;
        return res;
    }

    function wsBestGlyph(wsId) {
        if (!Hyprland.toplevels || !Hyprland.toplevels.values) return "";
        const wins = Hyprland.toplevels.values;
        let bestPrio = 0;
        let bestGlyph = "";
        for (let i = 0; i < wins.length; i++) {
            const w = wins[i];
            if (!w || !w.workspace || w.workspace.id !== wsId) continue;
            const info = clientInfoForWindow(w);
            if (info.prio > bestPrio) {
                bestPrio = info.prio;
                bestGlyph = info.glyph;
            }
        }
        return bestGlyph;
    }

    function focusClient(item) {
        if (!item) return;
        const rawAddr = item.address || "";
        const waylandWin = item.wayland || null;
        const targetWs = topIsland.hoveredWsId;

        topIsland.popupHovered = false;
        topIsland.hoveredWsId = -1;

        Qt.callLater(() => {
            if (rawAddr !== "") {
                const addr = rawAddr.startsWith("0x") ? rawAddr : ("0x" + rawAddr);
                topIsland.hyprFocusWindow("address:" + addr, targetWs);
            } else if (targetWs > 0) {
                topIsland.hyprWorkspace(targetWs);
            }
            if (waylandWin && typeof waylandWin.activate === "function") {
                waylandWin.activate();
            }
        });
    }

    function closeClient(item) {
        if (!item || !item.address) return;
        const addr = item.address.startsWith("0x") ? item.address : ("0x" + item.address);
        topIsland.hyprCloseWindow("address:" + addr);
    }

    readonly property var hoveredWindows: {
        const targetWs = topIsland.hoveredWsId;
        let result = [];
        if (targetWs <= 0 || !Hyprland.toplevels || !Hyprland.toplevels.values) return result;

        const wins = Hyprland.toplevels.values;
        const focusedAddr = (Hyprland.focusedToplevel && Hyprland.focusedToplevel.address)
                            ? Hyprland.focusedToplevel.address
                            : "";

        for (let i = 0; i < wins.length; i++) {
            const w = wins[i];
            if (!w || !w.workspace || w.workspace.id !== targetWs) continue;
            const ipc = w.lastIpcObject || {};
            const appClass = ipc["class"] || ipc.initialClass || w.appId || "window";
            const title = w.title || ipc.title || appClass;
            const addr = w.address || ipc.address || "";
            const info = topIsland.clientInfoForWindow(w);

            result.push({
                "wayland": w.wayland || null,
                "address": addr,
                "appClass": appClass,
                "title": title,
                "glyph": info.glyph !== "" ? info.glyph : "\uf2d0",
                "isFocused": (focusedAddr !== "" && addr === focusedAddr),
                "isFloating": Boolean(ipc.floating),
                "isFullscreen": Boolean(w.fullscreen && w.fullscreen !== 0)
            });
        }
        return result;
    }

    // === ИДЕНТИЧНАЯ ГЕОМЕТРИЯ С BarDown_UI ===
    x: barWindow.shown ? barWindow.islandMargin : barWindow.islandHiddenX
    y: 10
    width: barWindow.islandWidth
    height: (barWindow.maxVisibleWs * slotStep) + 66
    radius: barWindow.islandRadius
    antialiasing: true

    transform: Translate { x: topIsland.shakeX }

    // 1. Матовый чернильный ободок (Ink-Matte Dual-Rim) + инверсия Impact Frame
    gradient: Gradient {
        GradientStop { position: 0.0; color: topIsland.impactActive ? "#08080a" : ui.uiAccent }
        GradientStop { position: 1.0; color: topIsland.impactActive ? "#08080a" : ui.uiBorderActive }
    }

    // 5. Хроматическая аберрация клинка (Единый TikTok-Edit RGB Split: #05d9e8 / #ff2a6d)
    Rectangle {
        visible: topIsland.chromaOffset > 0.05
        x: -topIsland.chromaOffset
        y: 0
        width: parent.width
        height: parent.height
        radius: parent.radius
        color: "transparent"
        border.width: 1.5
        border.color: Qt.alpha("#05d9e8", 0.88)
        antialiasing: true
        z: 1
    }

    Rectangle {
        visible: topIsland.chromaOffset > 0.05
        x: topIsland.chromaOffset
        y: 0
        width: parent.width
        height: parent.height
        radius: parent.radius
        color: "transparent"
        border.width: 1.5
        border.color: Qt.alpha("#ff2a6d", 0.88)
        antialiasing: true
        z: 1
    }

    // Внутренний чернильный корпус капсулы + тонкий контрастный контур
    Rectangle {
        id: innerShell
        anchors.fill: parent
        anchors.margins: 1.25
        radius: Math.max(2, parent.radius - 1.25)
        color: topIsland.impactActive ? "#f5f5f7" : Qt.alpha(ui.uiBg, ui.uiPanelAlpha)
        border.width: 0.75
        border.color: topIsland.impactActive ? "#08080a" : Qt.alpha(ui.uiText, ui.isDark ? 0.10 : 0.14)
        clip: true
        antialiasing: true
        z: 1

        // Единый TikTok-Edit RGB луч сверху и снизу капсулы
        Rectangle {
            visible: !ui.perfMode
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: 2
            z: 15
            opacity: 0.78
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: "#ff2a6d" }
                GradientStop { position: 0.5; color: ui.uiAccent }
                GradientStop { position: 1.0; color: "#05d9e8" }
            }
        }
        Rectangle {
            visible: !ui.perfMode
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            height: 1.5
            z: 15
            opacity: 0.55
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: "#05d9e8" }
                GradientStop { position: 0.5; color: "#ffffff" }
                GradientStop { position: 1.0; color: "#ff2a6d" }
            }
        }

        // 3. Halftone Screentone на подложке трека воркспейсов (кэшированный Canvas)
        Canvas {
            id: halftoneCanvas
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: wsTrack.height + 16
            opacity: (topIsland.containsPointer || liquidPill.isMoving) ? (ui.isManga ? 0.24 : 0.14) : 0.0
            visible: opacity > 0.01 && !ui.perfMode

            property color dotColor: ui.uiAccent
            onDotColorChanged: requestPaint()
            onHeightChanged: requestPaint()
            onWidthChanged: requestPaint()

            Behavior on opacity {
                NumberAnimation { duration: ui.uiDur(160); easing.type: Easing.OutQuad }
            }

            onPaint: {
                const ctx = getContext("2d");
                ctx.reset();
                if (width <= 0 || height <= 0) return;
                ctx.fillStyle = dotColor;
                const step = 5;
                for (let py = 3; py < height; py += step) {
                    const row = Math.round(py / step);
                    const xOff = (row % 2 === 1) ? 2.5 : 0;
                    for (let px = 2; px < width - 2; px += step) {
                        const r = 0.75 + 0.35 * (py / Math.max(1, height));
                        ctx.beginPath();
                        ctx.arc(px + xOff, py, r, 0, Math.PI * 2);
                        ctx.fill();
                    }
                }
            }
        }

        // 4. Световой след рассечения (Katana Slash Line 45°)
        Item {
            visible: topIsland.slashProgress >= 0.0
            x: -24 + topIsland.slashProgress * (parent.width + 48)
            y: topIsland.slashY - 12
            width: 34
            height: 24
            rotation: -45
            z: 18

            Rectangle {
                anchors.centerIn: parent
                width: parent.width
                height: 6
                radius: 3
                color: Qt.alpha(ui.uiAccent, 0.72)
            }
            Rectangle {
                anchors.centerIn: parent
                width: parent.width + 6
                height: 2
                radius: 1
                color: "#ffffff"
            }
        }

        // 9. Диагональный блик при выезде из ножен (Sheath Slide Auto-Hide)
        Rectangle {
            visible: topIsland.sheathProgress >= 0.0
            x: -10
            y: -26 + topIsland.sheathProgress * (parent.height + 52)
            width: parent.width + 20
            height: 10
            rotation: -45
            color: Qt.alpha("#ffffff", 0.42)
            z: 17
        }

        // 10. Световой скан при работе с буфером обмена (Clipboard Blade Scan)
        Rectangle {
            visible: topIsland.scanProgress >= 0.0
            anchors.left: parent.left
            anchors.right: parent.right
            y: -12 + topIsland.scanProgress * (parent.height + 24)
            height: 14
            z: 19
            gradient: Gradient {
                GradientStop { position: 0.0; color: "transparent" }
                GradientStop { position: 0.5; color: Qt.alpha(ui.uiAccent, 0.75) }
                GradientStop { position: 0.55; color: "#ffffff" }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }
    }

    HoverHandler {
        id: islandHoverHandler
    }

    scale: topIslandMouse.pressed ? 0.94 : 1.0
    Behavior on scale {
        NumberAnimation { duration: ui.uiDur(110); easing.type: Easing.OutQuad }
    }
    Behavior on x {
        NumberAnimation { duration: ui.uiDur(200); easing.type: ui.uiEaseStd }
    }

    WheelHandler {
        target: topIsland
        onWheel: (event) => {
            if (event.angleDelta.y > 0) {
                topIsland.hyprWorkspace("e-1");
            } else if (event.angleDelta.y < 0) {
                topIsland.hyprWorkspace("e+1");
            }
        }
    }

    // Фоновый MouseArea (z: 2 — строго ниже интерактивных элементов z: 10)
    MouseArea {
        id: topIslandMouse
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        z: 2

        onDoubleClicked: (mouse) => {
            if (mouse.button === Qt.LeftButton && mouse.modifiers === Qt.NoModifier) {
                topIsland.triggerChromaBurst();
                barWindow.toggleEmptyWorkspace();
            }
        }

        onClicked: (mouse) => {
            if (topIsland.handleClipboardModifiers(mouse)) return;
            topIsland.triggerChromaBurst();
            if (mouse.button === Qt.MiddleButton) {
                SystemState.runDevxWall();
            } else if (mouse.button === Qt.RightButton) {
                SystemState.togglePowerMenu();
            }
        }
    }

    // --- ТРЕК ВОРКСПЕЙСОВ (z: 10) ---
    Item {
        id: wsTrack
        anchors.top: parent.top
        anchors.topMargin: 8
        anchors.horizontalCenter: parent.horizontalCenter
        width: 20
        height: barWindow.maxVisibleWs * topIsland.slotStep
        z: 10

        HoverHandler {
            id: wsTrackHover
            onHoveredChanged: {
                if (hovered) closePopupTimer.stop();
                else closePopupTimer.restart();
            }
        }

        // 4. Magnetic Hover Ghost (120мс, OutCubic)
        Rectangle {
            id: hoverGhostPill
            anchors.horizontalCenter: parent.horizontalCenter
            width: 16
            height: 16
            radius: Math.min(8, Math.max(3, barWindow.islandRadius - 5))
            color: ui.uiAccent
            opacity: (topIsland.hoveredWsId > 0 && topIsland.hoveredWsId !== barWindow.activeWsId) ? 0.24 : 0.0
            y: Math.max(0, topIsland.hoveredWsId - 1) * topIsland.slotStep + 1

            Behavior on y {
                NumberAnimation { duration: ui.uiDur(120); easing.type: Easing.OutCubic }
            }
            Behavior on opacity {
                NumberAnimation { duration: ui.uiDur(110) }
            }
        }

        // Активная пилюля: Iaijutsu Slash + Split-Shift Reassembly + Liquid Blade Stretch
        Item {
            id: liquidPill
            anchors.horizontalCenter: parent.horizontalCenter
            readonly property int targetY: topIsland.activeIndex * topIsland.slotStep + 1
            readonly property bool isMoving: stretchTimer.running || splitShiftAnim.running
            y: targetY
            property int prevTargetY: targetY
            property int moveDist: 0
            property real splitOffset: 0.0

            onTargetYChanged: {
                const dist = Math.abs(targetY - prevTargetY);
                moveDist = dist;
                const midY = 8 + (targetY + prevTargetY) * 0.5 + 8;
                prevTargetY = targetY;
                if (dist > 0) {
                    stretchTimer.restart();
                    topIsland.triggerKatanaSlash(midY, dist >= topIsland.slotStep);
                    if (ui.uiKatanaFx) splitShiftAnim.restart();
                }
            }

            Timer {
                id: stretchTimer
                interval: 185
            }

            // 2. Split-Shift Reassembly (-3px / +3px -> 0 за 160мс OutBack)
            SequentialAnimation {
                id: splitShiftAnim
                NumberAnimation { target: liquidPill; property: "splitOffset"; to: 3.0; duration: 35; easing.type: Easing.OutQuad }
                NumberAnimation { target: liquidPill; property: "splitOffset"; to: 0.0; duration: ui.uiDur(160); easing.type: Easing.OutBack; easing.overshoot: Math.max(1.2, ui.uiOvershoot) }
            }

            Behavior on y {
                NumberAnimation {
                    id: pillYAnim
                    duration: ui.uiDur(195)
                    easing.type: ui.uiEaseEmph
                    easing.overshoot: Math.max(1.15, ui.uiOvershoot)
                }
            }

            width: 16
            // 3. Liquid Blade Stretch (16px -> до 28px пропорционально дистанции)
            height: (stretchTimer.running && moveDist > 0)
                    ? Math.min(28, 16 + moveDist * 0.48)
                    : 16

            Behavior on height {
                NumberAnimation { duration: ui.uiDur(150); easing.type: Easing.OutBack; easing.overshoot: 1.1 }
            }

            // Верхняя половина пилюли (сдвиг -splitOffset)
            Item {
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                height: Math.ceil(parent.height / 2)
                clip: true
                x: -liquidPill.splitOffset

                Rectangle {
                    width: liquidPill.width
                    height: liquidPill.height
                    radius: Math.min(width / 2, Math.max(3, barWindow.islandRadius - 5))
                    color: topIsland.impactActive ? "#08080a" : ui.uiAccent
                    antialiasing: true
                }
            }

            // Нижняя половина пилюли (сдвиг +splitOffset)
            Item {
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                height: Math.floor(parent.height / 2)
                clip: true
                x: liquidPill.splitOffset

                Rectangle {
                    y: -(liquidPill.height - parent.height)
                    width: liquidPill.width
                    height: liquidPill.height
                    radius: Math.min(width / 2, Math.max(3, barWindow.islandRadius - 5))
                    color: topIsland.impactActive ? "#08080a" : ui.uiAccent
                    antialiasing: true
                }
            }

            Text {
                anchors.centerIn: parent
                text: String(barWindow.activeWsId)
                font.family: ui.uiFontMono
                font.pixelSize: ui.uiFs(8)
                font.bold: true
                color: topIsland.impactActive ? "#f5f5f7" : ui.uiOnAccent
            }
        }

        Repeater {
            model: barWindow.maxVisibleWs

            delegate: Item {
                required property int index
                readonly property int wsId: index + 1
                readonly property bool isCurrent: barWindow.activeWsId === wsId
                readonly property int winCount: barWindow.wsWindowCount(wsId)
                readonly property bool occupied: winCount > 0
                readonly property bool isUrgent: SystemState.urgentWsId === wsId
                readonly property string appGlyph: topIsland.wsBestGlyph(wsId)

                y: index * topIsland.slotStep
                width: 20
                height: topIsland.slotStep

                Text {
                    id: appGlyphIndicator
                    anchors.centerIn: parent
                    visible: !isCurrent && appGlyph !== ""
                    text: appGlyph
                    font.family: ui.uiFontMono
                    font.pixelSize: ui.uiFs(10)
                    color: topIsland.impactActive ? "#08080a" : (isUrgent ? ui.uiAccent : ui.uiText)
                    opacity: isUrgent ? 1.0 : 0.92

                    SequentialAnimation on opacity {
                        running: isUrgent && !isCurrent && appGlyph !== "" && !ui.perfMode
                        loops: Animation.Infinite
                        NumberAnimation { to: 0.2; duration: 280 }
                        NumberAnimation { to: 1.0; duration: 280 }
                    }
                }

                Rectangle {
                    id: dotIndicator
                    anchors.centerIn: parent
                    visible: appGlyph === ""
                    width: (winCount > 1) ? 3.5 : (occupied ? 4.5 : 3)
                    height: (winCount > 1) ? Math.min(9, 4 + (winCount - 1) * 1.5) : (occupied ? 4.5 : 3)
                    radius: 1.75
                    color: topIsland.impactActive ? "#08080a" : (isUrgent ? ui.uiAccent : (occupied ? ui.uiText : ui.uiTextDim))
                    opacity: isCurrent ? 0.0 : (isUrgent ? 1.0 : (occupied ? 0.85 : 0.45))
                    antialiasing: true

                    Behavior on opacity { NumberAnimation { duration: ui.uiDur(140); easing.type: Easing.OutCubic } }
                    Behavior on height { NumberAnimation { duration: ui.uiDur(140); easing.type: Easing.OutQuad } }

                    SequentialAnimation on opacity {
                        running: isUrgent && !isCurrent && appGlyph === "" && !ui.perfMode
                        loops: Animation.Infinite
                        NumberAnimation { to: 0.2; duration: 280 }
                        NumberAnimation { to: 1.0; duration: 280 }
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                    z: 10

                    onEntered: {
                        closePopupTimer.stop();
                        topIsland.hoveredWsId = wsId;
                    }
                    onExited: {
                        closePopupTimer.restart();
                    }
                    onClicked: (mouse) => {
                        if (topIsland.handleClipboardModifiers(mouse)) return;
                        if (mouse.button === Qt.LeftButton) {
                            topIsland.hoveredWsId = -1;
                            topIsland.hyprWorkspace(wsId);
                        } else if (mouse.button === Qt.MiddleButton) {
                            topIsland.triggerChromaBurst();
                            SystemState.runDevxWall();
                        } else if (mouse.button === Qt.RightButton) {
                            topIsland.triggerChromaBurst();
                            SystemState.togglePowerMenu();
                        }
                    }
                }
            }
        }
    }

    // --- ИНДИКАТОР SPECIAL WORKSPACE (z: 10) ---
    Rectangle {
        id: specialDot
        anchors.top: wsTrack.bottom
        anchors.topMargin: 5
        anchors.horizontalCenter: parent.horizontalCenter
        width: 6
        height: 6
        rotation: 45
        radius: 1.2
        color: topIsland.impactActive ? "#08080a" : (SystemState.hasSpecialWorkspace ? ui.uiAccent : ui.uiSurface)
        opacity: SystemState.hasSpecialWorkspace ? 1.0 : 0.48
        antialiasing: true
        z: 10

        Behavior on color { ColorAnimation { duration: ui.uiDur(160) } }
        Behavior on opacity { NumberAnimation { duration: ui.uiDur(160) } }

        MouseArea {
            anchors.fill: parent
            anchors.margins: -4
            cursorShape: Qt.PointingHandCursor
            onClicked: (mouse) => {
                if (topIsland.handleClipboardModifiers(mouse)) return;
                topIsland.triggerChromaBurst();
                SystemState.toggleSpecialWorkspace();
            }
        }
    }

    // 2. Диагональная фаска-насечка клинка (45° Blade Notch)
    Item {
        id: midBladeNotch
        anchors.top: specialDot.bottom
        anchors.topMargin: 4
        anchors.horizontalCenter: parent.horizontalCenter
        width: 14
        height: 7
        z: 10

        Rectangle {
            anchors.centerIn: parent
            width: 12
            height: 1.5
            rotation: -45
            radius: 0.75
            antialiasing: true
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: "transparent" }
                GradientStop { position: 0.5; color: topIsland.impactActive ? "#08080a" : ui.uiAccent }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }
    }

    // --- ИНДИКАТОР РЕЖИМА ОКНА И SUBMAP (z: 10) ---
    Item {
        id: winModeBtn
        anchors.top: midBladeNotch.bottom
        anchors.topMargin: 2
        anchors.horizontalCenter: parent.horizontalCenter
        width: 20
        height: 15
        z: 10

        scale: winModeMouse.pressed ? 0.90 : 1.0
        Behavior on scale { NumberAnimation { duration: ui.uiDur(90) } }

        Text {
            anchors.centerIn: parent
            text: {
                if (SystemState.submap !== "") return "\uf11c";
                switch (SystemState.activeWindowMode) {
                    case "pin": return "\uf08d";
                    case "full": return "\uf065";
                    case "float": return "\uf2d2";
                    default: return "\uf009";
                }
            }
            font.family: ui.uiFontMono
            font.pixelSize: ui.uiFs(9)
            color: topIsland.impactActive
                   ? "#08080a"
                   : ((SystemState.submap !== "" || SystemState.activeWindowMode !== "tile") ? ui.uiAccent : ui.uiTextDim)
            opacity: (SystemState.submap !== "" || SystemState.activeWindowMode !== "tile") ? 1.0 : 0.72
        }

        MouseArea {
            id: winModeMouse
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: (mouse) => {
                if (topIsland.handleClipboardModifiers(mouse)) return;
                topIsland.triggerChromaBurst();
                SystemState.toggleFloating();
            }
        }
    }

    // --- КНОПКА ПЕРЕКЛЮЧЕНИЯ ОКОН (WIN CYCLE) / МИНИ-СТАТУС БУФЕРА (z: 10) ---
    Item {
        id: winCycleBtn
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 5
        anchors.horizontalCenter: parent.horizontalCenter
        width: 22
        height: 16
        z: 10

        scale: winCycleMouse.pressed ? 0.92 : 1.0
        Behavior on scale { NumberAnimation { duration: ui.uiDur(90); easing.type: Easing.OutQuad } }

        Text {
            anchors.centerIn: parent
            text: topIsland.clipMiniStatus !== "" ? topIsland.clipMiniStatus : "\uf0ec"
            font.family: ui.uiFontMono
            font.pixelSize: topIsland.clipMiniStatus !== "" ? ui.uiFs(6) : ui.uiFs(9)
            font.bold: topIsland.clipMiniStatus !== ""
            color: topIsland.impactActive
                   ? "#08080a"
                   : (topIsland.clipMiniStatus !== "" ? ui.uiAccent : ui.uiText)
            opacity: topIsland.clipMiniStatus !== "" ? 1.0 : 0.80
        }

        WheelHandler {
            target: winCycleBtn
            onWheel: (event) => {
                if (event.angleDelta.y > 0) topIsland.hyprCycleWindow("prev");
                else topIsland.hyprCycleWindow("");
            }
        }

        MouseArea {
            id: winCycleMouse
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            onClicked: (mouse) => {
                if (topIsland.handleClipboardModifiers(mouse)) return;
                topIsland.triggerChromaBurst();
                if (mouse.button === Qt.RightButton) topIsland.hyprCycleWindow("prev");
                else topIsland.hyprCycleWindow("");
            }
        }
    }

    // =========================================================================
    // 10. МАНГА-ПАНЕЛЬ ЖИВОГО ПРЕВЬЮ ОКОН (SCREENCOPYVIEW + COPY LIST)
    // =========================================================================
    PopupWindow {
        id: wsPreviewPopup
        anchor.window: topIsland.barWindow
        // Бесшовный мост с перекрытием 1px к правому краю topIsland
        anchor.rect.x: topIsland.barWindow.islandMargin + topIsland.barWindow.islandWidth - 1
        anchor.rect.y: Math.max(8, 18 + (Math.max(1, topIsland.hoveredWsId) - 1) * topIsland.slotStep - 6)

        implicitWidth: popupCard.implicitWidth + 4
        implicitHeight: popupCard.implicitHeight + 4
        visible: topIsland.hoveredWsId > 0 && topIsland.barWindow.shown
        color: "transparent"

        // Жёсткая манга-подложка (+2, +2)
        Rectangle {
            visible: ui.isManga
            x: 2
            y: 2
            width: popupCard.width
            height: popupCard.height
            radius: popupCard.radius
            color: Qt.alpha(ui.uiAccent, 0.25)
        }

        Rectangle {
            id: popupCard
            readonly property int cols: Math.max(1, Math.min(2, topIsland.hoveredWindows.length))
            implicitWidth: topIsland.hoveredWindows.length > 0
                           ? (cols * 172 + (cols - 1) * 6 + 18)
                           : 218
            implicitHeight: popupCol.implicitHeight + 18
            radius: ui.isManga ? ui.uiRad(12) : ui.uiRad(16)
            color: Qt.alpha(ui.uiBg, Math.min(1.0, ui.uiPanelAlpha + 0.03))
            border.width: ui.isManga ? 1.5 : 1
            border.color: (topIsland.hoveredWsId === topIsland.barWindow.activeWsId)
                          ? ui.uiAccent
                          : ui.uiBorderActive
            clip: true
            antialiasing: true

            // Угловой манга-скринтон в попапе
            Canvas {
                anchors.top: parent.top
                anchors.right: parent.right
                width: 84
                height: 44
                visible: ui.isManga && !ui.perfMode
                property color dotCol: ui.uiAccent
                onDotColChanged: if (visible) requestPaint()
                onVisibleChanged: if (visible) requestPaint()
                onPaint: {
                    const ctx = getContext("2d");
                    ctx.reset();
                    if (!visible || width <= 0 || height <= 0) return;
                    ctx.fillStyle = dotCol;
                    const step = 6;
                    const maxD = Math.sqrt(width * width + height * height);
                    for (let py = 4; py < height; py += step) {
                        const xOff = (Math.round(py / step) % 2 === 1) ? 3 : 0;
                        for (let px = 0; px < width - 3; px += step) {
                            const dx = width - (px + xOff);
                            const k = Math.max(0, 1.0 - Math.sqrt(dx * dx + py * py) / maxD);
                            if (k > 0.15) {
                                ctx.globalAlpha = 0.14 * k;
                                ctx.beginPath();
                                ctx.arc(px + xOff, py, 1.0, 0, Math.PI * 2);
                                ctx.fill();
                            }
                        }
                    }
                }
            }

            HoverHandler {
                id: popupHoverHandler
                onHoveredChanged: {
                    topIsland.popupHovered = hovered;
                    if (hovered) closePopupTimer.stop();
                    else closePopupTimer.restart();
                }
            }

            ColumnLayout {
                id: popupCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 9
                spacing: 7

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 5

                    // Контрастный бейдж WS 0X
                    Rectangle {
                        Layout.preferredHeight: 19
                        Layout.preferredWidth: wsBadgeTxt.implicitWidth + 10
                        radius: ui.isManga ? 4 : 6
                        color: (topIsland.hoveredWsId === topIsland.barWindow.activeWsId)
                               ? ui.uiAccent
                               : ui.uiSurface
                        border.width: ui.isManga ? 1 : 0
                        border.color: ui.uiAccent

                        Text {
                            id: wsBadgeTxt
                            anchors.centerIn: parent
                            text: "WS 0" + Math.max(1, topIsland.hoveredWsId)
                            font.family: ui.uiFontMono
                            font.pixelSize: ui.uiFs(9)
                            font.bold: true
                            color: (topIsland.hoveredWsId === topIsland.barWindow.activeWsId)
                                   ? ui.uiOnAccent
                                   : ui.uiText
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        text: topIsland.hoveredWindows.length > 0
                              ? (topIsland.hoveredWindows.length + (topIsland.hoveredWindows.length === 1 ? " WIN" : " WINS"))
                              : "EMPTY"
                        font.family: ui.uiFontMono
                        font.pixelSize: ui.uiFs(8)
                        font.bold: true
                        color: ui.uiTextDim
                    }

                    // 4.4 Кнопка COPY LIST в попапе BarUp_UI
                    Rectangle {
                        Layout.preferredHeight: 19
                        Layout.preferredWidth: copyListTxt.implicitWidth + 10
                        radius: ui.isManga ? 4 : 6
                        color: copyListMouse.containsMouse ? Qt.alpha(ui.uiAccent, 0.2) : ui.uiCard
                        border.width: 1
                        border.color: copyListMouse.containsMouse ? ui.uiAccent : ui.uiBorderDefault

                        Text {
                            id: copyListTxt
                            anchors.centerIn: parent
                            text: "COPY LIST"
                            font.family: ui.uiFontMono
                            font.pixelSize: ui.uiFs(7)
                            font.bold: true
                            color: copyListMouse.containsMouse ? ui.uiAccent : ui.uiTextDim
                        }

                        MouseArea {
                            id: copyListMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                topIsland.barWindow.copyWorkspaceList(topIsland.hoveredWsId, topIsland.hoveredWindows);
                            }
                        }
                    }

                    Rectangle {
                        Layout.preferredHeight: 19
                        Layout.preferredWidth: goWsTxt.implicitWidth + 10
                        radius: ui.isManga ? 4 : 6
                        color: goWsMouse.containsMouse ? ui.uiSurface : ui.uiCard
                        border.width: 1
                        border.color: goWsMouse.containsMouse ? ui.uiAccent : ui.uiBorderDefault

                        Text {
                            id: goWsTxt
                            anchors.centerIn: parent
                            text: "OPEN ↗"
                            font.family: ui.uiFontMono
                            font.pixelSize: ui.uiFs(7)
                            font.bold: true
                            color: goWsMouse.containsMouse ? ui.uiAccent : ui.uiTextDim
                        }

                        MouseArea {
                            id: goWsMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                const target = topIsland.hoveredWsId;
                                topIsland.popupHovered = false;
                                topIsland.hoveredWsId = -1;
                                if (target > 0) {
                                    Qt.callLater(() => topIsland.hyprWorkspace(target));
                                }
                            }
                        }
                    }
                }

                // Диагональная манга-линия под шапкой попапа
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 1
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: ui.uiAccent }
                        GradientStop { position: 0.7; color: ui.uiBorderDefault }
                        GradientStop { position: 1.0; color: "transparent" }
                    }
                }

                Grid {
                    Layout.fillWidth: true
                    columns: 2
                    spacing: 6
                    visible: topIsland.hoveredWindows.length > 0

                    Repeater {
                        model: topIsland.hoveredWindows

                        delegate: Rectangle {
                            id: winThumbCard
                            required property var modelData

                            width: 172
                            height: 118
                            radius: ui.isManga ? 6 : 10
                            color: ui.uiCard
                            border.width: (modelData.isFocused || thumbMouse.containsMouse) ? 1.5 : 1
                            border.color: thumbMouse.containsMouse
                                          ? ui.uiAccent
                                          : (modelData.isFocused ? ui.uiAccent : ui.uiBorderDefault)
                            clip: true

                            scale: thumbMouse.pressed ? 0.97 : 1.0
                            Behavior on scale { NumberAnimation { duration: ui.uiDur(90) } }

                            Item {
                                id: previewBox
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: parent.top
                                height: 92
                                clip: true

                                Text {
                                    anchors.centerIn: parent
                                    visible: !liveView.hasContent
                                    text: modelData.glyph
                                    font.family: ui.uiFontMono
                                    font.pixelSize: 24
                                    color: ui.uiTextDim
                                    opacity: 0.65
                                }

                                ScreencopyView {
                                    id: liveView
                                    anchors.fill: parent
                                    captureSource: modelData.wayland
                                    live: wsPreviewPopup.visible
                                    constraintSize: Qt.size(172, 92)
                                    visible: hasContent
                                }

                                Rectangle {
                                    visible: modelData.isFocused || modelData.isFloating || modelData.isFullscreen
                                    anchors.left: parent.left
                                    anchors.top: parent.top
                                    anchors.margins: 5
                                    height: 14
                                    width: badgeTxt.implicitWidth + 8
                                    radius: 3
                                    color: modelData.isFocused ? ui.uiAccent : ui.uiBg
                                    border.width: 1
                                    border.color: modelData.isFocused ? ui.uiAccent : ui.uiBorderDefault
                                    z: 4

                                    Text {
                                        id: badgeTxt
                                        anchors.centerIn: parent
                                        text: modelData.isFullscreen
                                              ? "FULL"
                                              : (modelData.isFloating ? "FLOAT" : "FOCUS")
                                        font.family: ui.uiFontMono
                                        font.pixelSize: 7
                                        font.bold: true
                                        color: modelData.isFocused ? ui.uiOnAccent : ui.uiText
                                    }
                                }
                            }

                            Rectangle {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                height: 26
                                color: thumbMouse.containsMouse ? ui.uiSurface : ui.uiBg

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 7
                                    anchors.rightMargin: 6
                                    spacing: 5

                                    Text {
                                        text: modelData.glyph
                                        font.family: ui.uiFontMono
                                        font.pixelSize: 10
                                        color: (modelData.isFocused || thumbMouse.containsMouse)
                                               ? ui.uiAccent
                                               : ui.uiTextDim
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: modelData.title
                                        font.family: ui.uiFontDisplay
                                        font.pixelSize: ui.uiFs(9)
                                        font.bold: modelData.isFocused || thumbMouse.containsMouse
                                        color: ui.uiText
                                        elide: Text.ElideRight
                                    }
                                }
                            }

                            MouseArea {
                                id: thumbMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                                z: 6

                                onClicked: (mouse) => {
                                    if (mouse.button === Qt.MiddleButton) {
                                        topIsland.closeClient(modelData);
                                    } else {
                                        topIsland.focusClient(modelData);
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}