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

    // =========================================================================
    // РАСШИРЕННАЯ ПАЛИТРА: 16/32-bit Autumn Parchment / Night Tavern
    // =========================================================================
    // Контуры и чернила
    readonly property color pxOutline:        isDark ? "#120a08" : "#2e170e"
    readonly property color pxOutlineSoft:    isDark ? "#241510" : "#4f2a17"
    readonly property color pxInk:            isDark ? "#f2e5cb" : "#2c1910"
    readonly property color pxInkDim:         isDark ? "#9e8971" : "#80664d"

    // Деревянная/бронзовая резная рама
    readonly property color pxFrameDeep:      isDark ? "#2b180e" : "#542a14"
    readonly property color pxBorderOuter:    isDark ? "#663e22" : "#8f4e22"
    readonly property color pxFrameWoodLit:   isDark ? "#87532d" : "#b56c35"
    readonly property color pxFrameBronze:    isDark ? "#966530" : "#bd7d36"

    // Античное золото и филигрань
    readonly property color pxBorderGold:     isDark ? "#bd873c" : "#dda248"
    readonly property color pxGoldRim:        isDark ? "#f2cf7e" : "#fce092"
    readonly property color pxGoldMid:        isDark ? "#c4842b" : "#cf8e2d"
    readonly property color pxGoldShadow:     isDark ? "#6e4210" : "#8c5613"
    readonly property color pxGoldBg:         isDark ? "#d99526" : "#efb036"
    readonly property color pxGoldLight:      isDark ? "#f7cb68" : "#fde086"
    readonly property color pxGoldDark:       isDark ? "#8a540f" : "#a86614"

    // Состаренный пергамент и зерно
    readonly property color pxParchment:      isDark ? "#251d18" : "#f6ebd4"
    readonly property color pxParchmentLight: isDark ? "#382b23" : "#fffaf0"
    readonly property color pxParchmentShade: isDark ? "#1c1511" : "#e6d2ab"
    readonly property color pxParchmentEdge:  isDark ? "#140e0c" : "#d4b885"
    readonly property color pxParchmentSpeck: isDark ? "#30241c" : "#c9ad7c"

    // Акценты и иконки
    readonly property color pxOrangeBadge:    isDark ? "#cc5f24" : "#d16828"
    readonly property color pxRedBadge:       isDark ? "#b32f2b" : "#a62825"
    readonly property color pxRedLight:       isDark ? "#e35c54" : "#db564d"
    readonly property color pxRedDark:        isDark ? "#691816" : "#6b1715"
    readonly property color pxBlueBt:         isDark ? "#63a6e0" : "#326896"
    readonly property color pxBlueSky:        isDark ? "#3c6991" : "#7cb4d9"
    readonly property color pxLeafGreen:      isDark ? "#7aa843" : "#567a2f"
    readonly property color pxLeafLight:      isDark ? "#a7d164" : "#8db547"
    readonly property color pxLeafDark:       isDark ? "#3f5e1e" : "#334d1b"
    readonly property color pxEmerald:        isDark ? "#64ab3a" : "#5c9c38"
    readonly property color pxEmeraldLight:   isDark ? "#a2de68" : "#9bd45d"
    readonly property color pxEmeraldDark:    isDark ? "#2e541a" : "#35631e"
    readonly property color pxAmber:          isDark ? "#e39440" : "#c97a26"

    // Каменная арка, мох, листва, ветки, ягоды, роса, фонари
    readonly property color pxStone:          isDark ? "#544b43" : "#c7b79e"
    readonly property color pxStoneLight:     isDark ? "#756a5f" : "#e8dcc6"
    readonly property color pxStoneMid:       isDark ? "#453d37" : "#ad9d83"
    readonly property color pxStoneDark:      isDark ? "#332c27" : "#85745d"
    readonly property color pxStoneDeep:      isDark ? "#1f1b18" : "#544535"
    readonly property color pxMoss:           isDark ? "#587833" : "#6a8a36"
    readonly property color pxMossLight:      isDark ? "#83a84a" : "#96ba4e"
    readonly property color pxMossDark:       isDark ? "#32471b" : "#3c541f"
    readonly property color pxBranch:         isDark ? "#382115" : "#59331f"
    readonly property color pxBranchLight:    isDark ? "#593622" : "#804d30"
    readonly property color pxBranchDark:     isDark ? "#1f110b" : "#30190e"
    readonly property color pxAutumnDeep:     isDark ? "#6b1f12" : "#822312"
    readonly property color pxAutumn2:        isDark ? "#9e2f19" : "#b33519"
    readonly property color pxAutumn1:        isDark ? "#d1561d" : "#de6222"
    readonly property color pxAutumn3:        isDark ? "#e8982c" : "#f5ac33"
    readonly property color pxBerryRed:       isDark ? "#bd3524" : "#c43825"
    readonly property color pxBerryLit:       isDark ? "#f07a46" : "#f58953"
    readonly property color pxDew:            isDark ? "#78cae8" : "#99dff5"
    readonly property color pxDewLight:       isDark ? "#d8f4ff" : "#ebfaff"
    readonly property color pxIron:           isDark ? "#2e2723" : "#3d322c"
    readonly property color pxIronLight:      isDark ? "#5c4f47" : "#6e5f54"
    readonly property color pxLanternGlow:    "#ffce54"
    readonly property color pxLanternCore:    "#fff8d1"
    readonly property color pxLanternAmber:   "#f08d24"

    readonly property string uiFontDisplay: barSt.fontDisplay
    readonly property string uiFontMono: barSt.fontMono
    readonly property real uiDurMul: barSt.durMul
    readonly property int uiEaseStd: barSt.easeStd
    readonly property int uiEaseEmph: barSt.easeEmph

    // Директивы layout.bar.*
    readonly property int cfgBarMargin: Math.max(4, Math.min(32, Math.round(Number(barSt.styleProp("bar.margin", 10)) || 10)))
    readonly property int cfgExclusiveH: Math.max(36, Math.min(72, Math.round(Number(barSt.styleProp("bar.height", 46)) || 46)))
    readonly property bool cfgAutoHide: Boolean(barSt.styleProp("bar.autoHide", false))
    readonly property bool cfgShowVines: Boolean(barSt.styleProp("bar.vines", true))
    readonly property bool cfgVineBreeze: Boolean(barSt.styleProp("bar.vineBreeze", false))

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
    // СПРАЙТОВЫЙ 1px ПИКСЕЛЬ-АРТ ДВИЖОК (общий для BarUp, BarCenter, BarDown, BarVines)
    // =========================================================================
    readonly property var _bayer4: [
        0,  8,  2, 10,
       12,  4, 14,  6,
        3, 11,  1,  9,
       15,  7, 13,  5
    ]

    // Барочный латунный завиток для угла таблички (18×10, top-left ориентация)
    readonly property var _sprScrollCorner: [
        ".........OO.......",
        ".....OOOOGRGOOO...",
        "...OOGRRGDOGRGGOO.",
        "..OGRDO.OOOO.OORGO",
        ".OGRGO...O......OO",
        ".ODRO.............",
        "..OGO.............",
        "..ORGO............",
        "...ODO............",
        "...OO............."
    ]

    // Осенний кленовый лист (11×9)
    readonly property var _sprMapleLeaf: [
        "..O.....O..",
        ".OGO...OGO.",
        ".OMGO.OGMO.",
        "OOMMDODMMOO",
        "OMLLDMDLLMO",
        ".ODMMVMMDO.",
        "..OODVDOO..",
        "...OOVOO...",
        ".....O....."
    ]

    // Заострённый лист плюща / росток (8×6)
    readonly property var _sprSmallLeaf: [
        "....OOOO",
        "..OOMLMO",
        ".OMLLVDO",
        "OOMDVDO.",
        ".OODDO..",
        "OO......"
    ]

    // Свисающая веточка с парой ягод (9×10)
    readonly property var _sprBerryDrop: [
        "...OO....",
        "...VO....",
        "..OVVO...",
        ".OO..OO..",
        ".OBLBO...",
        ".OBMBOOO.",
        ".ODDOBLBO",
        "..OOOBMBO",
        "....OODDO",
        ".....OOO."
    ]

    // Кочка мха (10×5)
    readonly property var _sprMossTuft: [
        "OOOOOOOOOO",
        "OLMMLMMMLO",
        "ODMLDMDMLO",
        ".ODDO.ODO.",
        "..OO...O.."
    ]

    function drawSprite(ctx: var, rows: var, ox: int, oy: int, palette: var, flipX: bool, flipY: bool, scale: int): void {
        const s = Math.max(1, scale || 1);
        const h = rows.length;
        if (h === 0) return;
        const w = rows[0].length;
        for (let r = 0; r < h; r++) {
            const line = rows[r];
            for (let c = 0; c < line.length; c++) {
                const ch = line.charAt(c);
                if (ch === "." || ch === " ") continue;
                const col = palette[ch];
                if (!col) continue;
                const px = ox + (flipX ? (w - 1 - c) : c) * s;
                const py = oy + (flipY ? (h - 1 - r) : r) * s;
                ctx.fillStyle = col;
                ctx.fillRect(px, py, s, s);
            }
        }
    }

    function drawCornerFiligree(ctx: var, ox: int, oy: int, flipX: bool, flipY: bool): void {
        drawSprite(ctx, _sprScrollCorner, ox, oy, {
            "O": pxOutline,
            "G": pxBorderGold,
            "R": pxGoldRim,
            "D": pxGoldShadow
        }, flipX, flipY, 1);
    }

    function drawAutumnLeaf(ctx: var, ox: int, oy: int, tone: string, flipX: bool, flipY: bool): void {
        let mid = pxAutumn1;
        let lit = pxAutumn3;
        let deep = pxAutumnDeep;
        let g = pxAutumn2;
        if (tone === "red") {
            mid = pxAutumn2; lit = pxAutumn1; deep = pxRedDark; g = pxAutumnDeep;
        } else if (tone === "gold") {
            mid = pxAutumn3; lit = pxGoldRim; deep = pxGoldDark; g = pxAutumn1;
        } else if (tone === "green") {
            mid = pxLeafGreen; lit = pxLeafLight; deep = pxLeafDark; g = pxMoss;
        }
        drawSprite(ctx, _sprMapleLeaf, ox, oy, {
            "O": pxOutline,
            "M": mid,
            "L": lit,
            "D": deep,
            "G": g,
            "V": pxBranch
        }, flipX, flipY, 1);
    }

    function drawSmallLeaf(ctx: var, ox: int, oy: int, tone: string, flipX: bool, flipY: bool): void {
        let mid = pxLeafGreen;
        let lit = pxLeafLight;
        let deep = pxLeafDark;
        if (tone === "orange") { mid = pxAutumn1; lit = pxAutumn3; deep = pxAutumnDeep; }
        else if (tone === "gold") { mid = pxAutumn3; lit = pxGoldRim; deep = pxGoldDark; }
        else if (tone === "red") { mid = pxAutumn2; lit = pxAutumn1; deep = pxRedDark; }
        drawSprite(ctx, _sprSmallLeaf, ox, oy, {
            "O": pxOutline,
            "M": mid,
            "L": lit,
            "D": deep,
            "V": pxOutlineSoft
        }, flipX, flipY, 1);
    }

    function drawBerryDrop(ctx: var, ox: int, oy: int, flipX: bool): void {
        drawSprite(ctx, _sprBerryDrop, ox, oy, {
            "O": pxOutline,
            "V": pxBranch,
            "B": pxBerryRed,
            "M": pxAutumn2,
            "L": pxBerryLit,
            "D": pxRedDark
        }, flipX, false, 1);
    }

    function drawMossTuft(ctx: var, ox: int, oy: int, flipX: bool): void {
        drawSprite(ctx, _sprMossTuft, ox, oy, {
            "O": pxOutline,
            "L": pxMossLight,
            "M": pxMoss,
            "D": pxMossDark
        }, flipX, false, 1);
    }

    // Совместимость со старыми BarUp_UI / BarDown_UI (3 аргумента)
    function paintParchmentPlaque(ctx: var, w: real, h: real): void {
        paintOrnatePlaque(ctx, w, h, "left");
    }

    // Основной 1px рендер орнаментальной пергаментной таблички
    function paintOrnatePlaque(ctx: var, w: real, h: real, variant: string): void {
        ctx.reset();
        ctx.imageSmoothingEnabled = false;
        const W = Math.floor(w);
        const H = Math.floor(h);
        if (W < 36 || H < 28) return;

        const fullMode = H >= 58;
        const x0 = fullMode ? 14 : 3;
        const y0 = fullMode ? 10 : 3;
        const bw = W - x0 * 2;
        const bh = fullMode ? 44 : (H - y0 * 2);
        const x1 = x0 + bw - 1;
        const y1 = y0 + bh - 1;

        function f(x, y, rw, rh, col) {
            if (rw <= 0 || rh <= 0) return;
            ctx.fillStyle = col;
            ctx.fillRect(x, y, rw, rh);
        }

        // 1. Пиксельная мягкая тень под табличкой
        ctx.fillStyle = "rgba(18, 8, 4, 0.34)";
        ctx.fillRect(x0 + 4, y1 + 1, bw - 8, 2);
        ctx.fillStyle = "rgba(18, 8, 4, 0.16)";
        ctx.fillRect(x0 + 6, y1 + 3, bw - 12, 1);

        // 2. Тёмная внешняя обводка со ступенчатой фаской (4px срез по углам)
        f(x0 + 4, y0,     bw - 8, 1,      pxOutline);
        f(x0 + 4, y1,     bw - 8, 1,      pxOutline);
        f(x0,     y0 + 4, 1,      bh - 8, pxOutline);
        f(x1,     y0 + 4, 1,      bh - 8, pxOutline);
        f(x0 + 2, y0 + 1, 2, 1, pxOutline); f(x0 + 1, y0 + 2, 1, 2, pxOutline);
        f(x1 - 3, y0 + 1, 2, 1, pxOutline); f(x1 - 1, y0 + 2, 1, 2, pxOutline);
        f(x0 + 2, y1 - 1, 2, 1, pxOutline); f(x0 + 1, y1 - 3, 1, 2, pxOutline);
        f(x1 - 3, y1 - 1, 2, 1, pxOutline); f(x1 - 1, y1 - 3, 1, 2, pxOutline);

        // 3. Резная золотая/бронзовая внешняя рама (3 слоя: блик, дерево, тень)
        f(x0 + 4, y0 + 1, bw - 8, 1, pxGoldRim);
        f(x0 + 3, y0 + 2, bw - 6, 1, pxBorderGold);
        f(x0 + 3, y0 + 3, bw - 6, 1, pxFrameWoodLit);
        f(x0 + 4, y0 + 4, bw - 8, 1, pxFrameDeep);

        f(x0 + 4, y1 - 1, bw - 8, 1, pxFrameDeep);
        f(x0 + 3, y1 - 2, bw - 6, 1, pxBorderOuter);
        f(x0 + 3, y1 - 3, bw - 6, 1, pxFrameBronze);
        f(x0 + 4, y1 - 4, bw - 8, 1, pxBorderGold);

        f(x0 + 1, y0 + 4, 1, bh - 8, pxBorderGold);
        f(x0 + 2, y0 + 3, 1, bh - 6, pxFrameWoodLit);
        f(x0 + 3, y0 + 3, 1, bh - 6, pxBorderOuter);
        f(x0 + 4, y0 + 4, 1, bh - 8, pxFrameDeep);

        f(x1 - 1, y0 + 4, 1, bh - 8, pxFrameDeep);
        f(x1 - 2, y0 + 3, 1, bh - 6, pxBorderOuter);
        f(x1 - 3, y0 + 3, 1, bh - 6, pxFrameBronze);
        f(x1 - 4, y0 + 4, 1, bh - 8, pxBorderGold);

        f(x0 + 2, y0 + 2, 2, 2, pxGoldRim);      f(x0 + 3, y0 + 3, 2, 2, pxFrameWoodLit);
        f(x1 - 3, y0 + 2, 2, 2, pxBorderGold);   f(x1 - 4, y0 + 3, 2, 2, pxBorderOuter);
        f(x0 + 2, y1 - 3, 2, 2, pxBorderOuter);  f(x0 + 3, y1 - 4, 2, 2, pxFrameBronze);
        f(x1 - 3, y1 - 3, 2, 2, pxFrameDeep);    f(x1 - 4, y1 - 4, 2, 2, pxBorderOuter);

        // 4. Состаренный пергаментный центр + внутренние мягкие края
        const px0 = x0 + 5;
        const py0 = y0 + 5;
        const pw = bw - 10;
        const ph = bh - 10;
        f(px0, py0, pw, ph, pxParchment);

        f(px0, py0,          pw, 1, pxParchmentLight);
        f(px0, py0 + 1,      pw, 1, pxParchmentLight);
        f(px0, py0 + ph - 1, pw, 1, pxParchmentEdge);
        f(px0, py0 + ph - 2, pw, 1, pxParchmentShade);
        f(px0,          py0 + 2, 1, ph - 4, pxParchmentShade);
        f(px0 + pw - 1, py0 + 2, 1, ph - 4, pxParchmentShade);

        // Bayer 4×4 дизеринг текстуры бумаги вдоль краёв
        ctx.fillStyle = pxParchmentSpeck;
        ctx.globalAlpha = isDark ? 0.22 : 0.28;
        for (let py = 0; py < ph; py++) {
            const distEdge = Math.min(py, ph - 1 - py);
            if (distEdge > 6) continue;
            const thresh = 6 - distEdge;
            for (let px = 0; px < pw; px += 2) {
                const bx = (px + (py & 1)) & 3;
                const by = py & 3;
                if (_bayer4[by * 4 + bx] < thresh * 2) {
                    ctx.fillRect(px0 + px, py0 + py, 1, 1);
                }
            }
        }
        ctx.globalAlpha = isDark ? 0.12 : 0.14;
        for (let py = 5; py < ph - 5; py += 6) {
            for (let px = 7; px < pw - 7; px += 19) {
                const sx = px + ((py * 7) % 11);
                if (sx < pw - 3) ctx.fillRect(px0 + sx, py0 + py, 1, 1);
            }
        }
        ctx.globalAlpha = 1.0;

        // 5. Внутренняя золотая тонкая рамка с вогнутыми уголками и заклёпками
        const ix0 = x0 + 8;
        const iy0 = y0 + 8;
        const ix1 = x1 - 8;
        const iy1 = y1 - 8;
        if (ix1 - ix0 > 12 && iy1 - iy0 > 10) {
            f(ix0 + 3, iy0,     ix1 - ix0 - 5, 1, pxGoldMid);
            f(ix0 + 3, iy1,     ix1 - ix0 - 5, 1, pxBorderGold);
            f(ix0,     iy0 + 3, 1, iy1 - iy0 - 5, pxGoldMid);
            f(ix1,     iy0 + 3, 1, iy1 - iy0 - 5, pxBorderGold);

            f(ix0 + 2, iy0 + 1, 1, 2, pxBorderGold); f(ix0 + 1, iy0 + 2, 2, 1, pxBorderGold);
            f(ix1 - 2, iy0 + 1, 1, 2, pxBorderGold); f(ix1 - 2, iy0 + 2, 2, 1, pxBorderGold);
            f(ix0 + 2, iy1 - 2, 1, 2, pxBorderGold); f(ix0 + 1, iy1 - 2, 2, 1, pxBorderGold);
            f(ix1 - 2, iy1 - 2, 1, 2, pxBorderGold); f(ix1 - 2, iy1 - 2, 2, 1, pxBorderGold);

            f(ix0, iy0, 2, 2, pxGoldShadow); f(ix0, iy0, 1, 1, pxGoldRim);
            f(ix1 - 1, iy0, 2, 2, pxGoldShadow); f(ix1 - 1, iy0, 1, 1, pxGoldRim);
            f(ix0, iy1 - 1, 2, 2, pxGoldShadow); f(ix0, iy1 - 1, 1, 1, pxGoldRim);
            f(ix1 - 1, iy1 - 1, 2, 2, pxGoldShadow); f(ix1 - 1, iy1 - 1, 1, 1, pxGoldRim);
        }

        if (!fullMode) return;

        // 6. Барочная филигрань, мох, осенние листья и ягоды
        drawCornerFiligree(ctx, x0 - 4, y0 - 3, false, false);
        drawCornerFiligree(ctx, x1 - 13, y0 - 3, true, false);
        drawCornerFiligree(ctx, x0 - 4, y1 - 6, false, true);
        drawCornerFiligree(ctx, x1 - 13, y1 - 6, true, true);

        const midX = Math.floor(W / 2);
        f(midX - 1, y0 + 2, 2, 2, pxGoldShadow);
        f(midX - 1, y0 + 2, 1, 1, pxGoldRim);
        f(midX - 1, y1 - 3, 2, 2, pxGoldShadow);
        f(midX - 1, y1 - 3, 1, 1, pxGoldRim);

        if (variant === "right") {
            // Верхняя кромка: мох, осенний гребень и золотые листья
            drawMossTuft(ctx, x0 + 6, y0 - 2, false);
            drawAutumnLeaf(ctx, x0 + 16, y0 - 7, "orange", false, false);
            drawSmallLeaf(ctx, x0 + 28, y0 - 4, "gold", false, false);
            drawAutumnLeaf(ctx, x1 - 24, y0 - 7, "orange", false, false);
            drawAutumnLeaf(ctx, x1 - 35, y0 - 6, "red", true, false);
            drawSmallLeaf(ctx, x1 - 11, y0 - 4, "gold", false, false);
            if (bw >= 170) {
                drawMossTuft(ctx, midX - 18, y0 - 2, true);
                drawSmallLeaf(ctx, midX + 6, y0 - 4, "green", false, false);
            }
            // Бока (особенно внешний левый стык с лозой)
            drawSmallLeaf(ctx, x0 - 9, y0 + 10, "green", true, false);
            drawAutumnLeaf(ctx, x0 - 11, y0 + 20, "red", true, true);
            drawSmallLeaf(ctx, x1 + 1, y0 + 16, "orange", false, false);
            // Нижняя кромка: ягоды, листья и побег плюща
            drawBerryDrop(ctx, x0 - 2, y1 - 1, false);
            drawSmallLeaf(ctx, x0 + 9, y1 + 1, "red", false, true);
            drawSmallLeaf(ctx, x0 + 20, y1 + 1, "gold", false, true);
            drawBerryDrop(ctx, x1 - 10, y1 - 1, true);
            drawSmallLeaf(ctx, x1 - 22, y1 + 1, "orange", true, true);
            drawSmallLeaf(ctx, x1 - 32, y1 + 1, "green", true, true);
            f(x0 + 15, y1 + 1, 6, 1, pxBranch);
            f(x0 + 20, y1 + 2, 4, 1, pxMoss);
        } else {
            // Верхняя кромка: ростки, мох и осенние листья у стыка с лозой
            drawSmallLeaf(ctx, x0 + 5, y0 - 4, "green", false, false);
            drawAutumnLeaf(ctx, x0 + 14, y0 - 7, "gold", false, false);
            drawSmallLeaf(ctx, x0 + 26, y0 - 4, "orange", false, false);
            drawAutumnLeaf(ctx, x1 - 20, y0 - 7, "orange", true, false);
            drawAutumnLeaf(ctx, x1 - 31, y0 - 6, "red", false, false);
            drawSmallLeaf(ctx, x1 - 40, y0 - 3, "gold", true, false);
            drawMossTuft(ctx, x1 - 54, y0 - 2, false);
            if (bw >= 180) {
                drawMossTuft(ctx, midX - 24, y0 - 2, false);
                drawSmallLeaf(ctx, midX + 8, y0 - 4, "red", true, false);
            }
            // Бока
            drawMossTuft(ctx, x0 - 3, y0 + 13, false);
            drawSmallLeaf(ctx, x0 - 9, y0 + 22, "green", true, true);
            drawAutumnLeaf(ctx, x1 + 1, y0 + 14, "orange", false, false);
            drawSmallLeaf(ctx, x1 + 2, y0 + 25, "gold", false, true);
            // Нижняя кромка: ягоды и осенние листья
            drawBerryDrop(ctx, x0 + 1, y1 - 1, false);
            drawSmallLeaf(ctx, x0 + 12, y1 + 1, "orange", false, true);
            drawSmallLeaf(ctx, x0 + 23, y1 + 1, "green", false, true);
            drawSmallLeaf(ctx, x1 - 15, y1 + 1, "red", true, true);
            drawSmallLeaf(ctx, x1 - 26, y1 + 1, "gold", true, true);
            drawBerryDrop(ctx, x1 - 6, y1 - 1, true);
            f(x1 - 34, y0 - 1, 7, 1, pxBranch);
            f(x1 - 30, y0 - 2, 3, 1, pxMossLight);
        }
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

            // Единый источник координат для всех модулей (BarUp, BarCenter, BarDown, BarVines)
            readonly property int barMargin: barRoot.cfgBarMargin
            readonly property int plaqueHeight: 44
            readonly property int plaquePadX: 14
            readonly property int plaqueBodyY: 10
            readonly property int plaqueBodyH: 44
            readonly property int plaqueCanvasH: 72
            readonly property int archHeight: 72
            readonly property int visibleY: 4
            readonly property int hiddenY: -100
            readonly property bool forceAutoHide: barRoot.cfgAutoHide

            readonly property var ui: barRoot
            readonly property string clipType: barRoot.clipType

            anchors {
                top: true
                left: true
                right: true
            }

            // Запас высоты под оттягивание лоз вниз; exclusiveZone остаётся компактным
            implicitHeight: 150
            exclusiveZone: (SystemState.barVisible && !barWindow.effectiveAutoHide)
                           ? barRoot.cfgExclusiveH
                           : 0
            color: "transparent"

            // Клики проходят сквозь прозрачные промежутки, кроме 3 островов и узких зон лоз
            mask: Region {
                Region { item: topIsland }
                Region { item: centerArch }
                Region { item: bottomIsland }
                Region { item: topVines.leftHitZone }
                Region { item: topVines.rightHitZone }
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

                BarVines_UI {
                    id: topVines
                    barWindow: barContent.winRef
                    leftItem: topIsland
                    centerItem: centerArch
                    rightItem: bottomIsland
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