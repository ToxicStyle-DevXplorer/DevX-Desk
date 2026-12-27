pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "../../../../theme"
import "../../../../services"

Scope {
    id: barRoot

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

    readonly property bool parchmentAlways: Boolean(barSt.styleProp("bar.parchmentAlways", true))
    readonly property bool isDark: !parchmentAlways && barSt.isDark
    readonly property bool perfMode: Theme.uiPerfMode
    readonly property real fontScale: barSt.fontScale

    // --- Палитра 16-bit Autumn Parchment / Night Tavern ---
    readonly property color pxOutline:        isDark ? "#120b09" : "#3b2012"
    readonly property color pxBorderOuter:    isDark ? "#6b4226" : "#96582a"
    readonly property color pxBorderGold:     isDark ? "#b8823c" : "#dca048"
    readonly property color pxParchment:      isDark ? "#241c18" : "#f5ead2"
    readonly property color pxParchmentShade: isDark ? "#1a1310" : "#e5d1aa"
    readonly property color pxParchmentLight: isDark ? "#352923" : "#fff9ec"
    readonly property color pxInk:            isDark ? "#f2e6cf" : "#2e1b10"
    readonly property color pxInkDim:         isDark ? "#9e8a73" : "#876e54"

    readonly property color pxGoldBg:         isDark ? "#d99526" : "#efb036"
    readonly property color pxGoldLight:      isDark ? "#f5c45e" : "#fcd878"
    readonly property color pxGoldDark:       isDark ? "#8f5911" : "#b8741c"
    readonly property color pxOrangeBadge:    isDark ? "#cc5f24" : "#d06a29"
    readonly property color pxRedBadge:       isDark ? "#b8322e" : "#a92b28"
    readonly property color pxRedLight:       isDark ? "#e05850" : "#d9574e"
    readonly property color pxBlueBt:         isDark ? "#5ea0db" : "#356996"
    readonly property color pxLeafGreen:      isDark ? "#7ca845" : "#5e7f34"
    readonly property color pxLeafLight:      isDark ? "#a6cf65" : "#8eb448"
    readonly property color pxAmber:          isDark ? "#e0913d" : "#c97b2c"

    readonly property color pxStone:          isDark ? "#504841" : "#c6b79f"
    readonly property color pxStoneLight:     isDark ? "#70665c" : "#e3d8c3"
    readonly property color pxStoneDark:      isDark ? "#332d28" : "#8f7e67"
    readonly property color pxStoneDeep:      isDark ? "#1e1a17" : "#5a4b3a"
    readonly property color pxMoss:           isDark ? "#597a36" : "#6a873b"
    readonly property color pxAutumn1:        isDark ? "#cf541d" : "#dc5f20"
    readonly property color pxAutumn2:        isDark ? "#9e2d18" : "#b2361a"
    readonly property color pxAutumn3:        isDark ? "#e09428" : "#f2a42e"
    readonly property color pxLanternGlow:    "#ffcf5c"

    readonly property string uiFontDisplay: barSt.fontDisplay
    readonly property string uiFontMono: barSt.fontMono
    readonly property real uiDurMul: barSt.durMul
    readonly property int uiEaseStd: barSt.easeStd
    readonly property int uiEaseEmph: barSt.easeEmph

    // Директивы layout.bar.*
    readonly property int cfgBarMargin: Math.max(4, Math.min(32, Math.round(Number(barSt.styleProp("bar.margin", 10)) || 10)))
    readonly property int cfgExclusiveH: Math.max(36, Math.min(72, Math.round(Number(barSt.styleProp("bar.height", 46)) || 46)))
    readonly property bool cfgAutoHide: Boolean(barSt.styleProp("bar.autoHide", false))

    readonly property int fs8: uiFs(8)
    readonly property int fs9: uiFs(9)
    readonly property int fs10: uiFs(10)
    readonly property int fs11: uiFs(11)
    readonly property int fs12: uiFs(12)
    readonly property int fs13: uiFs(13)
    readonly property int fs14: uiFs(14)

    function uiDur(ms: int): int {
        if (perfMode || uiDurMul <= 0) return 1;
        return Math.max(16, Math.round(ms * uiDurMul));
    }

    function uiFs(px: real): int {
        return Math.max(8, Math.round(px * Math.max(0.85, Math.min(1.25, fontScale))));
    }

    // =========================================================================
    // ОПРЕДЕЛИТЕЛЬ ИКОНОК ПРИЛОЖЕНИЙ (O(1) exact map + RegExp + bounded cache)
    // =========================================================================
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

    readonly property var appRegexRules: [
        { re: /(neovim|nvim|neovide|\bvim\b|gvim)/, prio: 10, glyph: "\ue62b" },
        { re: /(vscodium|codium|\bcode\b|code-oss|visual-studio-code|cursor|\bzed\b|sublime|jetbrains|intellij|idea|pycharm|goland|rustrover|webstorm|clion)/, prio: 10, glyph: "\uf121" },
        { re: /(firefox|librewolf|floorp|waterfox)/, prio: 9, glyph: "\uf269" },
        { re: /(google-chrome|chromium|thorium)/, prio: 9, glyph: "\uf268" },
        { re: /(\bzen\b|zen-browser|brave|vivaldi|opera|edge|qutebrowser)/, prio: 9, glyph: "\uf0ac" },
        { re: /(telegram|ayugram|kotatogram|64gram)/, prio: 8, glyph: "\uf2c6" },
        { re: /(discord|vesktop|armcord|webcord)/, prio: 8, glyph: "\uf1ff" },
        { re: /(spotify)/, prio: 7, glyph: "\uf1bc" },
        { re: /(vlc|mpv|celluloid|haruna)/, prio: 7, glyph: "\uf008" },
        { re: /(steam)/, prio: 6, glyph: "\uf1b6" },
        { re: /(obsidian|logseq|notion|anki)/, prio: 4, glyph: "\uf249" },
        { re: /(thunar|dolphin|nautilus|nemo|yazi|ranger)/, prio: 3, glyph: "\uf07b" },
        { re: /(ghostty|kitty|alacritty|wezterm|foot|konsole|gnome-terminal|xterm)/, prio: 1, glyph: "\uf120" }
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

        const cached = _appIconCache.map[cacheKey];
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
    // ОБЩИЙ ПИКСЕЛЬ-АРТ ОТРИСОВЩИК ПЕРГАМЕНТНОЙ ТАБЛИЧКИ (2px grid)
    // =========================================================================
    function paintParchmentPlaque(ctx: var, w: real, h: real): void {
        ctx.reset();
        ctx.imageSmoothingEnabled = false;
        const p = 2;
        const W = Math.floor(w / p);
        const H = Math.floor(h / p);
        if (W < 14 || H < 12) return;

        function px(x, y, rw, rh, col) {
            ctx.fillStyle = col;
            ctx.fillRect(x * p, y * p, rw * p, rh * p);
        }

        // Поле таблички с отступом 2 клетки (4px) под декоративные уголки/листья
        const bx = 2;
        const by = 2;
        const bw = W - 4;
        const bh = H - 4;

        // 1. Тёмная внешняя обводка со скошенными углами
        px(bx + 2, by,          bw - 4, 1,      pxOutline);
        px(bx + 2, by + bh - 1, bw - 4, 1,      pxOutline);
        px(bx,     by + 2,      1,      bh - 4, pxOutline);
        px(bx + bw - 1, by + 2, 1,      bh - 4, pxOutline);
        // Скосы
        px(bx + 1, by + 1, 1, 1, pxOutline);
        px(bx + bw - 2, by + 1, 1, 1, pxOutline);
        px(bx + 1, by + bh - 2, 1, 1, pxOutline);
        px(bx + bw - 2, by + bh - 2, 1, 1, pxOutline);

        // 2. Бронзовая/деревянная рамка (2px толщина)
        px(bx + 2, by + 1,      bw - 4, 1,      pxBorderGold);
        px(bx + 1, by + 2,      1,      bh - 4, pxBorderGold);
        px(bx + 2, by + bh - 2, bw - 4, 1,      pxBorderOuter);
        px(bx + bw - 2, by + 2, 1,      bh - 4, pxBorderOuter);

        // 3. Внутренняя тонкая линия окантовки
        px(bx + 3, by + 2,      bw - 6, 1,      pxBorderOuter);
        px(bx + 3, by + bh - 3, bw - 6, 1,      pxBorderGold);
        px(bx + 2, by + 3,      1,      bh - 6, pxBorderOuter);
        px(bx + bw - 3, by + 3, 1,      bh - 6, pxBorderOuter);

        // 4. Основной пергаментный фон
        px(bx + 3, by + 3, bw - 6, bh - 6, pxParchment);
        // Внутренний блик сверху и мягкая тень снизу
        px(bx + 4, by + 3, bw - 8, 1, pxParchmentLight);
        px(bx + 4, by + bh - 4, bw - 8, 1, pxParchmentShade);

        // Внутренние золотые пиксельные уголки-насечки
        px(bx + 3, by + 3, 1, 1, pxBorderGold);
        px(bx + bw - 4, by + 3, 1, 1, pxBorderGold);
        px(bx + 3, by + bh - 4, 1, 1, pxBorderGold);
        px(bx + bw - 4, by + bh - 4, 1, 1, pxBorderGold);

        // 5. Золотые завитки и осенние пиксельные листики по 4 углам
        // Верхний левый завиток + лист
        px(bx - 1, by,     2, 2, pxOutline);
        px(bx,     by,     1, 1, pxBorderGold);
        px(bx + 3, by - 1, 3, 1, pxOutline);
        px(bx + 4, by - 1, 2, 1, pxAutumn3);
        px(bx - 1, by + 2, 1, 2, pxMoss);

        // Верхний правый завиток + осенние листья
        px(bx + bw - 1, by,     2, 2, pxOutline);
        px(bx + bw - 1, by,     1, 1, pxBorderGold);
        px(bx + bw - 7, by - 1, 4, 2, pxOutline);
        px(bx + bw - 6, by - 1, 2, 1, pxAutumn1);
        px(bx + bw - 4, by,     1, 1, pxAutumn3);

        // Нижний левый завиток
        px(bx - 1, by + bh - 2, 2, 2, pxOutline);
        px(bx,     by + bh - 1, 1, 1, pxBorderGold);
        px(bx + 2, by + bh,     3, 1, pxAutumn1);

        // Нижний правый завиток + листик
        px(bx + bw - 1, by + bh - 2, 2, 2, pxOutline);
        px(bx + bw - 1, by + bh - 1, 1, 1, pxBorderGold);
        px(bx + bw - 5, by + bh,     3, 1, pxBorderGold);
        px(bx + bw - 2, by + bh,     2, 1, pxAutumn2);
    }

    // =========================================================================
    // НАТИВНЫЙ C++20 ДВИЖОК БУФЕРА ОБМЕНА (bar_clip_helper)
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
        if (!clipProbeProc.running) clipProbeProc.running = true;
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

    Process { id: clipSmartOpenProc }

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
            if (exitCode === 0) barRoot.emitClipFx("down", "SAVED", false);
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
    // ГОРИЗОНТАЛЬНЫЙ ВЕРХНИЙ БАР НА КАЖДЫЙ МОНИТОР
    // =========================================================================
    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: barWindow
            required property var modelData
            screen: modelData

            readonly property int barMargin: barRoot.cfgBarMargin
            readonly property int plaqueHeight: 44
            readonly property int visibleY: 4
            readonly property int hiddenY: -84
            readonly property bool forceAutoHide: barRoot.cfgAutoHide

            readonly property var ui: barRoot
            readonly property string clipType: barRoot.clipType

            anchors {
                top: true
                left: true
                right: true
            }

            // Высота с запасом под каменную арку и свисающие фонарики
            implicitHeight: 78
            exclusiveZone: (SystemState.barVisible && !barWindow.effectiveAutoHide)
                           ? barRoot.cfgExclusiveH
                           : 0
            color: "transparent"

            // Клики проходят сквозь пустые области между 3 островами
            mask: Region {
                Region { item: topIsland }
                Region { item: centerArch }
                Region { item: bottomIsland }
                Region {
                    x: 0
                    y: 0
                    width: barWindow.width
                    height: (barWindow.hasFullscreen || barWindow.forceAutoHide) ? 4 : 0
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

            readonly property bool isFocusedMonitor: (!Hyprland.focusedMonitor || !barWindow.screen || Hyprland.focusedMonitor.name === barWindow.screen.name)

            property int _cachedWsId: 1
            readonly property int rawWsId: (Hyprland.focusedWorkspace && Hyprland.focusedWorkspace.id > 0)
                                           ? Hyprland.focusedWorkspace.id
                                           : -1
            onRawWsIdChanged: {
                if (rawWsId > 0) _cachedWsId = rawWsId;
            }
            readonly property int activeWsId: rawWsId > 0 ? rawWsId : _cachedWsId

            readonly property var wsSnapshot: {
                const counts = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0];
                const bestPrios = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0];
                const bestGlyphs = ["", "", "", "", "", "", "", "", "", ""];
                let hasFs = false;
                let maxOcc = 5;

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
                        if (ws && ws.id > maxOcc && ws.id <= 9) maxOcc = ws.id;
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

            readonly property bool edgeRevealed: edgeHoverHandler.hovered || topIsland.containsPointer || centerArch.containsPointer || bottomIsland.containsPointer
            readonly property bool effectiveAutoHide: (hasFullscreen || forceAutoHide) && !edgeRevealed && !SystemState.osdVisible
            readonly property bool shown: barWindow.appeared && SystemState.barVisible && !effectiveAutoHide

            function wsHasWindows(wsId: int): bool {
                return (wsId >= 1 && wsId <= 9) ? (wsSnapshot.counts[wsId] > 0) : false;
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

            function copyActiveWindowMeta(): void { barRoot.copyTextToClipboard(activeWindowMetadata(), "up", "WIN", true); }
            function copyWorkspaceList(wsId: int, windowsArr: var): void {
                const pad = wsId < 10 ? ("0" + wsId) : String(wsId);
                if (!windowsArr || windowsArr.length === 0) {
                    barRoot.copyTextToClipboard("WS " + pad + ": empty", "up", "LIST", false);
                    return;
                }
                const names = windowsArr.map(function(w) { return w.appClass + (w.title ? (" (" + w.title + ")") : ""); });
                barRoot.copyTextToClipboard("WS " + pad + ": " + names.join(", "), "up", "LIST", true);
            }
            function smartPaste(target: string): void { barRoot.smartPasteAction(target); }
            function captureRegion(): void { barRoot.captureRegionToClipboard(); }
            function copySystemSnapshot(): void {
                const vol = SystemState.muted ? "MUTE" : (SystemState.volume + "%");
                const bat = SystemState.hasBattery ? (SystemState.batteryPercent + "% (" + SystemState.batteryStatus + ")") : "AC";
                const net = (SystemState.wifiEnabled ? "WiFi:ON" : "WiFi:OFF") + (SystemState.vpnActive ? "+VPN" : "");
                barRoot.copyTextToClipboard("WM: Hyprland | Vol: " + vol + " | Brt: " + SystemState.brightness + "% | Power: " + SystemState.powerProfile + " | Bat: " + bat + " | Net: " + net, "down", "SNAP", true);
            }
            function searchPrimary(): void { barRoot.searchPrimarySelection(); }
            function copyAccentHex(): void { barRoot.copyTextToClipboard(barRoot.pxGoldBg.toString().toUpperCase(), "down", "HEX", false); }
            function appendClipInbox(): void { barRoot.appendClipToInbox(); }
            function wipeClipboard(): void { barRoot.wipeClipboard(); }

            Connections {
                target: barRoot
                function onClipboardFx(target, label, heavyImpact) {
                    if (target === "up" || target === "both") topIsland.triggerClipNotice(label);
                    if (target === "down" || target === "both") bottomIsland.triggerClipNotice(label);
                }
            }

            // 4px верхний край для auto-hide / fullscreen
            Item {
                anchors { top: parent.top; left: parent.left; right: parent.right }
                height: 4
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
                opacity: barWindow.isFocusedMonitor ? 1.0 : 0.72
                Behavior on opacity {
                    enabled: !barRoot.perfMode
                    NumberAnimation { duration: barRoot.uiDur(200); easing.type: barRoot.uiEaseStd }
                }

                BarUp_UI {
                    id: topIsland
                    barWindow: barContent.winRef
                }

                BarCenter_UI {
                    id: centerArch
                    barWindow: barContent.winRef
                }

                BarDown_UI {
                    id: bottomIsland
                    barWindow: barContent.winRef
                }
            }
        }
    }
}