pragma ComponentBehavior: Bound



import QtQuick

import QtQuick.Layouts



Item {

    id: pxRoot

    required property var lock

    anchors.fill: parent



    property string knightSource: ""



    property bool cursorOn: true

    property int spinIdx: 0

    property int fireFrame: 0

    property real firePhase: 0.0

    property double _lastSkyPaintMs: 0

    property var _hexRgbCache: ({})

    property bool showPassword: false

    property int gemSalt: 1337

    property int lastPassLen: 0

    property bool liveDotOn: true

    property bool gemAnimActive: false

    property real gemCaretX: 2.0



    readonly property var spinChars: ["|", "/", "-", "\\"]



    property var gemBirthTimes: []

    readonly property int gemAnimDurMs: 240



    property real previewHour: -1

    readonly property var previewStops: [-1, 6.0, 12.0, 16.5, 18.5, 21.5, 0.0]

    property int _previewIdx: 0



    readonly property bool animOk: Boolean(lock) && !lock.perfMode && !lock.reduceMotion && (Number(lock.durMul) || 0) > 0

    readonly property bool isError: Boolean(lock && (lock.flash || (lock.auth && lock.auth.fail)))

    readonly property bool isBusy: Boolean(lock && lock.auth && lock.auth.busy)

    readonly property bool isSuccess: Boolean(lock && lock.auth && lock.auth.leaving)

    readonly property string rawBuffer: (lock && lock.auth && lock.auth.buffer) ? String(lock.auth.buffer) : ""

    readonly property int passLen: rawBuffer.length

    readonly property int batPct: lock ? (Number(lock.batteryPercent) || 0) : 0

    readonly property bool batPresent: Boolean(lock && lock.hasBattery)

    readonly property string monoFont: (lock && lock.fontMono) ? String(lock.fontMono) : "monospace"



    readonly property real effHour: previewHour >= 0

        ? previewHour

        : (lock && lock.now

            ? (lock.now.getHours() + lock.now.getMinutes() / 60.0)

            : 12.0)

    readonly property int effHourInt: previewHour >= 0

        ? Math.floor(previewHour)

        : (lock && lock.now ? lock.now.getHours() : 12)

    readonly property int effMinInt: previewHour >= 0

        ? (Math.round((previewHour - Math.floor(previewHour)) * 60) % 60)

        : (lock && lock.now ? lock.now.getMinutes() : 0)

    readonly property int effSecInt: (lock && lock.now) ? lock.now.getSeconds() : 0



    // Clock-hand divider angle:

    // 12:00 -> 0 rad (horizontal, Day & Sun on top)

    // 18:00 -> +PI/2 (vertical, Day right, Night left)

    // 00:00 -> -PI/+PI (horizontal, Night & Moon on top)

    // 06:00 -> -PI/2 (vertical, Day left, Night right)

    readonly property real targetDivAngle: ((effHour - 12.0) / 24.0) * Math.PI * 2.0

    property real displayDivAngle: ((effHour - 12.0) / 24.0) * Math.PI * 2.0



    // Pivot strictly at the exact center of the clock plaque

    readonly property real pivotX: Math.round(width * 0.5)

    readonly property real pivotY: Math.round(centerClock.y + plaqueWrap.height * 0.5)



    // Exact world-space campfire position & Day/Night half-plane test

    readonly property real fireWorldX: campScene.x + 74

    readonly property real fireWorldY: campScene.y + 148

    readonly property real nightNx: -Math.sin(displayDivAngle)

    readonly property real nightNy: Math.cos(displayDivAngle)

    // Positive => campfire is in the Night (dark) half-plane; <= 0 => Daylight has swept over the knight

    readonly property real campNightDist: (fireWorldX - pivotX) * nightNx + (fireWorldY - pivotY) * nightNy



    readonly property real dayCos: Math.cos((effHour - 12.0) / 12.0 * Math.PI)

    readonly property real nightFactor: Math.max(0.0, Math.min(1.0, (1.0 - dayCos) * 0.5))

    readonly property real fireIntensity: Math.max(0.0, Math.min(1.0, (campNightDist + 16.0) / 76.0))

    readonly property int fireBucket: Math.round(fireIntensity * 4.0)

    readonly property bool fireLit: campNightDist > 8.0



    readonly property string hhStr: pad2(effHourInt)

    readonly property string mmStr: pad2(effMinInt)

    readonly property string ssStr: pad2(effSecInt)

    readonly property string curHmKey: hhStr + ":" + mmStr

    readonly property int curMinKey: effHourInt * 60 + effMinInt

    readonly property string curDayKey: (lock && lock.now)

        ? (lock.now.getFullYear() + "-" + lock.now.getMonth() + "-" + lock.now.getDate())

        : ""

    readonly property bool colonOn: Boolean((lock && lock.colonBlink) || !animOk)



    readonly property string phaseLabel: {

        const h = effHour;

        if (h >= 5.0 && h < 8.5) return "Dawn";

        if (h >= 8.5 && h < 16.0) return "Daylight";

        if (h >= 16.0 && h < 19.5) return "Golden Hour";

        if (h >= 23.0 || h < 1.5) return "Full Moon";

        return "Nightfall";

    }

    readonly property color phaseAccent: {

        if (phaseLabel === "Dawn") return "#f6b064";

        if (phaseLabel === "Daylight") return "#ffe484";

        if (phaseLabel === "Golden Hour") return "#ff9442";

        if (phaseLabel === "Full Moon") return "#dceaff";

        return "#8cb4eb";

    }

    readonly property string dateRibbonText: buildDateRibbon(curDayKey, phaseLabel)



    readonly property int beamH: 28

    readonly property int ledgeH: 52



    readonly property color pxOutline: "#1e1009"

    readonly property color pxWoodDark: "#361d11"

    readonly property color pxWoodMid: "#5a341e"

    readonly property color pxWoodLight: "#825230"

    readonly property color pxBorderOuter: "#6a4324"

    readonly property color pxBorderGold: "#b8873d"

    readonly property color pxGoldShadow: "#87571c"

    readonly property color pxGoldMid: "#cc983c"

    readonly property color pxGoldBg: "#e8b64d"

    readonly property color pxGoldLight: "#f6d887"

    readonly property color pxGoldRim: "#fff0ba"

    readonly property color pxParchment: "#f2e0ba"

    readonly property color pxParchmentLight: "#fbf0d7"

    readonly property color pxCrimson: "#c82d3f"

    readonly property color pxCrimsonLight: "#ff5c72"

    readonly property color pxEmerald: "#1cc472"

    readonly property color pxLanternGlow: "#ffd878"

    readonly property color pxLanternAmber: "#e8922c"



    // Cached translucent tokens (Rule 167 — avoid per-frame Qt.alpha allocations)

    readonly property color cGoldLine78: Qt.alpha(pxBorderGold, 0.78)

    readonly property color cGoldLine68: Qt.alpha(pxBorderGold, 0.68)

    readonly property color cGoldLine52: Qt.alpha(pxBorderGold, 0.52)

    readonly property color cGoldLine45: Qt.alpha(pxBorderGold, 0.45)

    readonly property color cGoldLine28: Qt.alpha(pxBorderGold, 0.28)

    readonly property color cGoldLine24: Qt.alpha(pxBorderGold, 0.24)

    readonly property color cParch90: Qt.alpha(pxParchmentLight, 0.90)

    readonly property color cParch84: Qt.alpha(pxParchmentLight, 0.84)

    readonly property color cParch62: Qt.alpha(pxParchmentLight, 0.62)

    readonly property color cParch44: Qt.alpha(pxParchmentLight, 0.44)

    readonly property color cGoldBg92: Qt.alpha(pxGoldBg, 0.92)

    readonly property color cGoldBg36: Qt.alpha(pxGoldBg, 0.36)

    readonly property color cGoldLight58: Qt.alpha(pxGoldLight, 0.58)

    readonly property color cGoldLight34: Qt.alpha(pxGoldLight, 0.34)

    readonly property color cGoldLight72: Qt.alpha(pxGoldLight, 0.72)

    readonly property color cGoldLight56: Qt.alpha(pxGoldLight, 0.56)

    readonly property color cGoldLight52: Qt.alpha(pxGoldLight, 0.52)

    readonly property color cGoldLine36: Qt.alpha(pxBorderGold, 0.36)

    readonly property color cCrimson90: Qt.alpha(pxCrimson, 0.90)



    readonly property var bayer4: [

        0,  8,  2, 10,

       12,  4, 14,  6,

        3, 11,  1,  9,

       15,  7, 13,  5

    ]

    readonly property var bayer4Norm: [

        0.0,    0.5,    0.125,  0.625,

        0.75,   0.25,   0.875,  0.375,

        0.1875, 0.6875, 0.0625, 0.5625,

        0.9375, 0.4375, 0.8125, 0.3125

    ]

    readonly property var emberSeeds: [

        { x0: 66, drift: -7, spd: 0.62, phase: 0.00, sz: 2, col: "#ffe484" },

        { x0: 76, drift:  8, spd: 0.74, phase: 0.18, sz: 2, col: "#ffaa3b" },

        { x0: 71, drift: -4, spd: 0.54, phase: 0.37, sz: 3, col: "#ffd26a" },

        { x0: 81, drift:  6, spd: 0.80, phase: 0.55, sz: 2, col: "#ff7e2e" },

        { x0: 68, drift:  5, spd: 0.66, phase: 0.73, sz: 2, col: "#fff0a8" },

        { x0: 74, drift: -8, spd: 0.58, phase: 0.88, sz: 2, col: "#ff9a32" }

    ]



    readonly property var sprMapleLeaf: [

        "......O......",

        ".....OLO.....",

        ".O..OLMLO..O.",

        "OLO.OMLMO.OLO",

        "OMLOOMMMOOLMO",

        ".OMLMMMMMLMO.",

        "OOMMMLLMMMOOO",

        "OMMMLMMLLMMMO",

        ".ODMMMLMMMDO.",

        "..OODMDMDOO..",

        ".....OVO.....",

        ".....O.O....."

    ]



    readonly property var sprOakLeaf: [

        "....OOO....",

        "...OMLMO...",

        "..OMLLMMO..",

        ".OMMMLMMMO.",

        ".ODMMMMMDO.",

        "..OMMMMDDO.",

        "...ODMMDO..",

        "....OVDO...",

        "....O......"

    ]



    readonly property var sprAutumnLeaf: [

        "....O.O....",

        "..OOMLMO...",

        ".OMLLMMOO..",

        "OMLLMLLMMO.",

        "OMMMLLMMDO.",

        ".ODMMMDDDO.",

        "..OODDDVO..",

        ".....OVO...",

        ".....O....."

    ]



    readonly property var sprSmallLeaf: [

        "...OOO.",

        "..OMLO.",

        ".OMLMO.",

        "OMMDOO.",

        "ODVO...",

        "O......"

    ]



    readonly property var sprMoss: [

        ".OO..OOO..",

        "OMLOOMMLO.",

        "OMMMMMMMDO",

        "OODDDDDDOO"

    ]



    readonly property var sprMossDrape: [

        ".OO..OOO.OO.",

        "OMLOOMMLOMLO",

        "OMMMMMMMMMDO",

        "OODMMOODMDDO",

        "...DO...OD..",

        "...O.....O.."

    ]



    readonly property var sprGrassTuft: [

        ".O...O...",

        "OLO.OLO.O",

        ".OMOOMOOL",

        "OOMDMMOMO",

        "ODDDDDDDO",

        ".OOOOOOO."

    ]



    readonly property var sprBerries: [

        "..O..",

        ".OVO.",

        "OORO.",

        "ORDO.",

        "OODOO",

        ".O.O."

    ]



    readonly property var sprBerryCluster: [

        "...O...",

        "..OVO..",

        ".OOVOO.",

        "ORLOORO",

        "ORDORDO",

        ".OOORO.",

        "..ORDO.",

        "...OO.."

    ]



    readonly property var sprPixelLock: [

        "..OOOOO..",

        ".OO...OO.",

        ".O.....O.",

        "OOOOOOOOO",

        "OLLGGGLDO",

        "OGGGOOGDO",

        "OGGGOGGDO",

        "OGGGOOGDO",

        "OGGGGGGDO",

        "ODDDDDDDO",

        "OOOOOOOOO"

    ]



    readonly property var sprPixelLockOpen: [

        "..OOOOO..",

        ".OO...OO.",

        ".O.......",

        "OOOOOOOOO",

        "OLLGGGLDO",

        "OGGGOOGDO",

        "OGGGOGGDO",

        "OGGGOOGDO",

        "OGGGGGGDO",

        "ODDDDDDDO",

        "OOOOOOOOO"

    ]



    // Pre-baked normal / success / error palettes — zero Object.assign during typing!

    readonly property var gemDefs: [

        {

            spr: [

                ".........",

                "..OOOOO..",

                ".OWLLLWO.",

                "OWLBWBBDO",

                "OLBWWBBDO",

                ".OBBBBDO.",

                "..OBBDO..",

                "...ODO...",

                "....O...."

            ],

            pal:    { "O": "#0e1d2b", "W": "#ffffff", "L": "#ccf8ff", "B": "#52cff7", "D": "#1b82bd" },

            palOk:  { "O": "#0e1d2b", "W": "#ffffff", "L": "#a8ffd4", "B": "#22c55e", "D": "#1b82bd" },

            palErr: { "O": "#5c0814", "W": "#ffffff", "L": "#ccf8ff", "B": "#52cff7", "D": "#1b82bd" }

        },

        {

            spr: [

                ".........",

                "..OOOOO..",

                ".OWLLMMO.",

                "OWLMLLDMO",

                "OLMMMMDDO",

                "OMMMMMDDO",

                ".OMMDDDO.",

                "..OOOOO..",

                "........."

            ],

            pal:    { "O": "#300610", "W": "#ffd6df", "L": "#ff5978", "M": "#dc143c", "D": "#7d0a20" },

            palOk:  { "O": "#300610", "W": "#ffd6df", "L": "#a8ffd4", "M": "#22c55e", "D": "#7d0a20" },

            palErr: { "O": "#5c0814", "W": "#ffd6df", "L": "#ff5978", "M": "#dc143c", "D": "#7d0a20" }

        },

        {

            spr: [

                "..OOOOO..",

                ".OWLLLDO.",

                ".OLWMMDO.",

                ".OLMMDDO.",

                ".OLMMDDO.",

                ".OMMMDDO.",

                ".OMDDDDO.",

                ".ODDDDDO.",

                "..OOOOO.."

            ],

            pal:    { "O": "#062618", "W": "#d8ffec", "L": "#5cf2a4", "M": "#10b961", "D": "#066b36" },

            palOk:  { "O": "#062618", "W": "#d8ffec", "L": "#a8ffd4", "M": "#22c55e", "D": "#066b36" },

            palErr: { "O": "#5c0814", "W": "#d8ffec", "L": "#5cf2a4", "M": "#10b961", "D": "#066b36" }

        },

        {

            spr: [

                "....O....",

                "...OWO...",

                "..OWLLO..",

                ".OWLLMMO.",

                ".OLWMMDO.",

                ".OLMMDDO.",

                "OLMMMDDDO",

                ".OMDDDDO.",

                "..OOOOO.."

            ],

            pal:    { "O": "#22083a", "W": "#f6deff", "L": "#cd80ff", "M": "#9333ea", "D": "#561a8a" },

            palOk:  { "O": "#22083a", "W": "#f6deff", "L": "#a8ffd4", "M": "#22c55e", "D": "#561a8a" },

            palErr: { "O": "#5c0814", "W": "#f6deff", "L": "#cd80ff", "M": "#9333ea", "D": "#561a8a" }

        },

        {

            spr: [

                "....O....",

                "...OWO...",

                "..OWWMO..",

                ".OWLBMMO.",

                "OLLBBMDDO",

                "OLBBBDDDO",

                ".OBBBDDO.",

                "..ODDDO..",

                "...OOO..."

            ],

            pal:    { "O": "#061538", "W": "#e0efff", "L": "#70b5ff", "B": "#2563eb", "M": "#3b82f6", "D": "#11368f" },

            palOk:  { "O": "#061538", "W": "#e0efff", "L": "#a8ffd4", "B": "#2563eb", "M": "#22c55e", "D": "#11368f" },

            palErr: { "O": "#5c0814", "W": "#e0efff", "L": "#70b5ff", "B": "#2563eb", "M": "#3b82f6", "D": "#11368f" }

        },

        {

            spr: [

                "....O....",

                "...OWO...",

                "..OWWMO..",

                ".OLWMMDO.",

                "OLLWMMDDO",

                ".OLMMDDO.",

                "..OMMDO..",

                "...ODO...",

                "....O...."

            ],

            pal:    { "O": "#3a1b04", "W": "#fffcd6", "L": "#ffe169", "M": "#f59e0b", "D": "#b45309" },

            palOk:  { "O": "#3a1b04", "W": "#fffcd6", "L": "#a8ffd4", "M": "#22c55e", "D": "#b45309" },

            palErr: { "O": "#5c0814", "W": "#fffcd6", "L": "#ffe169", "M": "#f59e0b", "D": "#b45309" }

        },

        {

            spr: [

                "....O....",

                "...OWO...",

                ".O.OLO.O.",

                "..OWWMO..",

                "OWLLMMDDO",

                "..OMMDO..",

                ".O.ODO.O.",

                "...ODO...",

                "....O...."

            ],

            pal:    { "O": "#380d2c", "W": "#fff0fc", "L": "#ff9ce4", "M": "#e84bb8", "D": "#9c1674" },

            palOk:  { "O": "#380d2c", "W": "#fff0fc", "L": "#a8ffd4", "M": "#22c55e", "D": "#9c1674" },

            palErr: { "O": "#5c0814", "W": "#fff0fc", "L": "#ff9ce4", "M": "#e84bb8", "D": "#9c1674" }

        }

    ]



    readonly property var digitFont5x7: ({

        "0": ["01110", "10001", "10011", "10101", "11001", "10001", "01110"],

        "1": ["00100", "01100", "00100", "00100", "00100", "00100", "01110"],

        "2": ["01110", "10001", "00001", "00110", "01000", "10000", "11111"],

        "3": ["11110", "00001", "00001", "01110", "00001", "00001", "11110"],

        "4": ["00010", "00110", "01010", "10010", "11111", "00010", "00010"],

        "5": ["11111", "10000", "11110", "00001", "00001", "10001", "01110"],

        "6": ["01110", "10000", "11110", "10001", "10001", "10001", "01110"],

        "7": ["11111", "00001", "00010", "00100", "01000", "01000", "01000"],

        "8": ["01110", "10001", "10001", "01110", "10001", "10001", "01110"],

        "9": ["01110", "10001", "10001", "01111", "00001", "00010", "01100"],

        ":": ["00000", "00100", "00100", "00000", "00100", "00100", "00000"]

    })



    readonly property var sprKnightSeated: [

        "..............OOOOO.............",

        "............OORRRRROO...........",

        "...........ORRRrrRRRRO..........",

        "..........ORRr..OORRRrO.........",

        "..........ORr.OOHHWOOrrO........",

        "..........OO.OOHHSSMMOrrO.......",

        "............OOHHSSSMMMOrrO......",

        "...........OOHWSSMMMMMMOOrO.....",

        "...........OOHWVVVMMMMMMOO......",

        "...........OOHSVVVVMMMMMO.......",

        "...........OOHHSSMMMMMMOO.......",

        "............OOHHSSSMMMOO........",

        "...........OOOHHSSSMMOOO........",

        ".........OOOHHSSSMMMMSSOO.......",

        "........OOWHHSSSMMMMMMCCOO......",

        ".......OOWHHSSSMMMMMMMcCCCO.....",

        ".......OOHHSSGMMMMMMMMcCCCO.....",

        ".......OOHSMMGGMMMMMMMcCCCO.....",

        "......OOWHSMMMGGMMMMMMcCCCO.....",

        "......OOWHSSMMMMMMMLMMcCCCO.....",

        "......OOHHSSMMOOOMMLMMcCCCO.....",

        "......OOWHHGGGOOOMMMMMcCCCO.....",

        ".......OOHHSSSSMMOOMMMcCCCO.....",

        ".....OOOHHSSSMMMOOOMMMcCCCO.....",

        "....OOWHHSSSOOOHHSOOMMcCCCO.....",

        "...OOWHSSMMO..OOWHSSOOcCCO......",

        "...OOHHSMDO...OOHHSSMO.OOO......",

        "...OOHHSMDO...OOHHSMDO..........",

        "...OOHHSMDO...OOHHSMDO..........",

        "...OOHHSMDO...OOHHSMDO..........",

        "...OODDDMDO...OODDDMDO..........",

        "..OOODDDDDO..OOODDDDDO..........",

        "..OOOOOOOOO..OOOOOOOOO..........",

        "................................"

    ]



    function safeFs(px: int): int {

        if (lock && typeof lock.fs === "function") return Math.max(8, Math.round(lock.fs(px)));

        return Math.max(8, px);

    }



    function pad2(n: int): string {

        return n < 10 ? ("0" + n) : String(n);

    }



    function gemIndexAt(pos: int): int {

        let h = Math.imul((pos + 1) ^ gemSalt, 2654435761);

        h = (h ^ (h >>> 13)) >>> 0;

        return h % gemDefs.length;

    }



    function statusText(): string {

        if (isSuccess) return "Access granted";

        if (isBusy) return "Verifying PAM [" + spinChars[spinIdx] + "]";

        if (isError) return (lock && lock.auth && lock.auth.errorMsg && lock.auth.errorMsg !== "") ? String(lock.auth.errorMsg) : "Access denied";

        if (passLen > 0) return passLen + " crystal" + (passLen === 1 ? "" : "s") + " \u2022 Enter to unlock";

        return "Enter to unlock \u2022 Esc to clear";

    }



    function trySubmitFromClick(): void {

        if (isBusy) return;

        if (lock && lock.auth && typeof lock.auth.submit === "function") lock.auth.submit();

    }



    function cyclePreviewHour(): void {

        _previewIdx = (_previewIdx + 1) % previewStops.length;

        previewHour = previewStops[_previewIdx];

        repaintSceneFull();

    }



    function repaintSceneFull(): void {

        _lastSkyPaintMs = Date.now();

        skyCanvas.requestPaint();

        mountainsCanvas.requestPaint();

        groundCanvas.requestPaint();

        campStaticCanvas.requestPaint();

        campFireCanvas.requestPaint();

        pixelClockCanvas.requestPaint();

        phaseIconCanvas.requestPaint();

        dateRibbonCanvas.requestPaint();

    }



    function hash01(x: int, y: int): real {

        let n = Math.imul((x | 0), 374761393) + Math.imul((y | 0), 668265263);

        n = Math.imul(n ^ (n >>> 13), 1274126177);

        return ((n ^ (n >>> 16)) >>> 0) / 4294967296.0;

    }



    function hexToRgb(hex: string): var {

        const cached = _hexRgbCache[hex];

        if (cached !== undefined) return cached;

        const clean = hex.charAt(0) === "#" ? hex.substring(1) : hex;

        const v = parseInt(clean, 16);

        const rgb = [(v >> 16) & 255, (v >> 8) & 255, v & 255];

        _hexRgbCache[hex] = rgb;

        return rgb;

    }



    function mixHex(a: string, b: string, t: real): string {

        const k = Math.max(0.0, Math.min(1.0, t));

        const ra = hexToRgb(a);

        const rb = hexToRgb(b);

        const r = Math.round(ra[0] + (rb[0] - ra[0]) * k);

        const g = Math.round(ra[1] + (rb[1] - ra[1]) * k);

        const bl = Math.round(ra[2] + (rb[2] - ra[2]) * k);

        return "#" + ((1 << 24) + (r << 16) + (g << 8) + bl).toString(16).slice(1);

    }



    function buildDateRibbon(dayKey: string, phase: string): string {

        const d = (lock && lock.now) ? lock.now : new Date();

        const wd = ["SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT"][d.getDay()];

        const mn = ["JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"][d.getMonth()];

        return wd + ", " + d.getDate() + " " + mn + " " + d.getFullYear() + " \u2022 " + phase;

    }



    function leafPalette(tone: string, dimRight: bool): var {

        if (dimRight) {

            if (tone === "red")   return { "O": "#1b0d09", "L": "#cf6c4c", "M": "#9e3322", "D": "#621a14", "V": "#3d1e14" };

            if (tone === "gold")  return { "O": "#1b0d09", "L": "#e8cf86", "M": "#bf8c2c", "D": "#7c5014", "V": "#3d1e14" };

            if (tone === "green") return { "O": "#1b0d09", "L": "#8aa84e", "M": "#476e30", "D": "#263e1c", "V": "#322214" };

            return                       { "O": "#1b0d09", "L": "#de964c", "M": "#b85c22", "D": "#752e12", "V": "#3d1e14" };

        }

        if (tone === "red")   return { "O": pxOutline, "L": "#f08a64", "M": "#c8442a", "D": "#7e2218", "V": "#4b2618" };

        if (tone === "gold")  return { "O": pxOutline, "L": "#fff0b0", "M": "#e4ad3c", "D": "#9a661c", "V": "#4b2618" };

        if (tone === "green") return { "O": pxOutline, "L": "#b0d068", "M": "#5d8e3e", "D": "#325224", "V": "#3d2b18" };

        return                       { "O": pxOutline, "L": "#ffbe68", "M": "#e0762a", "D": "#943a16", "V": "#4b2618" };

    }



    function drawSprite(ctx: var, spr: var, ox: int, oy: int, pal: var, flipX: bool, flipY: bool, sc: int): void {

        const s = sc || 1;

        const h = spr.length;

        const w = spr[0].length;

        for (let r = 0; r < h; r++) {

            const row = spr[r];

            const dy = oy + (flipY ? (h - 1 - r) : r) * s;

            let runCol = "";

            let runStart = -1;

            for (let c = 0; c < w; c++) {

                const srcC = flipX ? (w - 1 - c) : c;

                const ch = row.charAt(srcC);

                const col = (ch === "." || ch === " ") ? "" : (pal[ch] || "");

                if (col !== runCol) {

                    if (runCol !== "") {

                        ctx.fillStyle = runCol;

                        ctx.fillRect(ox + runStart * s, dy, (c - runStart) * s, s);

                    }

                    runCol = col;

                    runStart = col !== "" ? c : -1;

                }

            }

            if (runCol !== "") {

                ctx.fillStyle = runCol;

                ctx.fillRect(ox + runStart * s, dy, (w - runStart) * s, s);

            }

        }

    }



    function drawLeaf(ctx: var, ox: int, oy: int, tone: string, small: bool, flipX: bool, flipY: bool, sc: int): void {

        drawSprite(ctx, small ? sprSmallLeaf : sprAutumnLeaf, ox, oy, leafPalette(tone, false), flipX, flipY, sc);

    }



    function drawStyledLeaf(ctx: var, ox: int, oy: int, kind: int, tone: string, dimRight: bool, flipX: bool, flipY: bool, sc: int): void {

        let spr = sprAutumnLeaf;

        if (kind === 0) spr = sprMapleLeaf;

        else if (kind === 1) spr = sprOakLeaf;

        else if (kind === 3) spr = sprSmallLeaf;

        drawSprite(ctx, spr, ox, oy, leafPalette(tone, dimRight), flipX, flipY, sc);

    }



    function drawMoss(ctx: var, ox: int, oy: int, sc: int): void {

        drawSprite(ctx, sprMoss, ox, oy, {

            "O": pxOutline, "L": "#8ab858", "M": "#558238", "D": "#2f4e22"

        }, false, false, sc);

    }



    function drawMossTone(ctx: var, ox: int, oy: int, drape: bool, flipX: bool, litCol: string, midCol: string, darkCol: string, sc: int): void {

        drawSprite(ctx, drape ? sprMossDrape : sprMoss, ox, oy, {

            "O": "#1a140e", "L": litCol, "M": midCol, "D": darkCol

        }, flipX, false, sc);

    }



    function drawGrassTuft(ctx: var, ox: int, oy: int, flipX: bool, litCol: string, midCol: string, darkCol: string, sc: int): void {

        drawSprite(ctx, sprGrassTuft, ox, oy, {

            "O": "#1a140e", "L": litCol, "M": midCol, "D": darkCol

        }, flipX, false, sc);

    }



    function drawBerries(ctx: var, ox: int, oy: int, sc: int): void {

        drawSprite(ctx, sprBerries, ox, oy, {

            "O": pxOutline, "V": "#4d351e", "R": "#e05644", "D": "#9c2420"

        }, false, false, sc);

    }



    function drawBerryCluster(ctx: var, ox: int, oy: int, dimRight: bool, sc: int): void {

        drawSprite(ctx, sprBerryCluster, ox, oy, {

            "O": pxOutline,

            "V": dimRight ? "#3a2616" : "#4d351e",

            "L": dimRight ? "#e27a68" : "#ffa894",

            "R": dimRight ? "#b83a30" : "#e04c3c",

            "D": dimRight ? "#6e1816" : "#961e1a"

        }, false, false, sc);

    }



    // Cohesive, clean pixel-art chiseled stone / boulder renderer (no noisy speckles, clean planes)

    function drawOrganicRock(ctx: var, bx: real, by: real, bw: real, bh: real, seed: int, palette: var, lightDirX: real, lightDirY: real, pxStep: int): void {

        const px = pxStep || 2;

        const w = Math.max(px * 4, Math.round(bw));

        const h = Math.max(px * 3, Math.round(bh));

        const cols = Math.ceil(w / px);

        const rows = Math.ceil(h / px);

        const ox = Math.round(bx);

        const oy = Math.round(by);



        const p1 = hash01(seed, 11) * Math.PI * 2.0;

        const p2 = hash01(seed, 23) * Math.PI * 2.0;

        const skew = (hash01(seed, 53) - 0.5) * 0.24;

        const topFlat = 0.80 + hash01(seed, 67) * 0.14;

        const ridgeOff = (hash01(seed, 83) - 0.5) * 0.34;

        const mask = new Uint8Array(rows * cols);



        for (let gy = 0; gy < rows; gy++) {

            const ny = ((gy + 0.5) / rows) * 2.0 - 1.0;

            const yMod = ny > 0.15 ? (ny * 0.86) : (ny / topFlat);

            const ay = Math.abs(yMod);

            const ayP = ay * ay * Math.sqrt(ay);

            for (let gx = 0; gx < cols; gx++) {

                const nx = (((gx + 0.5) / cols) * 2.0 - 1.0) + ny * skew;

                const ang = Math.atan2(ny, nx);

                const crag = 0.90

                    + Math.sin(ang * 3.0 + p1) * 0.065

                    + Math.cos(ang * 5.0 + p2) * 0.038;

                const ax = Math.abs(nx);

                const dist = Math.pow(ax * ax * Math.sqrt(ax) + ayP, 0.4);

                mask[gy * cols + gx] = dist <= crag ? 1 : 0;

            }

        }



        for (let gy = 0; gy < rows; gy++) {

            const ny = ((gy + 0.5) / rows) * 2.0 - 1.0;

            const rowOff = gy * cols;

            const bRow = (gy & 3) << 2;

            let runCol = "";

            let runStart = -1;



            for (let gx = 0; gx < cols; gx++) {

                const idx = rowOff + gx;

                let col = "";

                if (mask[idx]) {

                    const isEdge = (gx === 0 || gx === cols - 1 || gy === 0 || gy === rows - 1

                        || !mask[idx - 1] || !mask[idx + 1]

                        || !mask[idx - cols] || !mask[idx + cols]);



                    if (isEdge) {

                        col = palette.outline;

                    } else {

                        const nx = ((gx + 0.5) / cols) * 2.0 - 1.0;

                        const bay = bayer4Norm[bRow | (gx & 3)];



                        const shelfLine = -0.34 + Math.sin(nx * 2.8 + p1) * 0.09 + nx * 0.08;

                        const onTopShelf = ny < shelfLine;

                        const ridgeLine = ridgeOff + Math.sin(ny * 2.6 + p2) * 0.10;

                        const facetSide = nx < ridgeLine ? -0.38 : 0.38;



                        const planeNx = onTopShelf ? (nx * 0.25) : (facetSide + nx * 0.28);

                        const planeNy = onTopShelf ? -0.88 : (0.22 + ny * 0.50);

                        const ndl = planeNx * lightDirX + planeNy * lightDirY;



                        const topRim = (gy >= 2 && !mask[idx - cols * 2]) || !mask[idx - cols];

                        const botEdge = (gy < rows - 2 && !mask[idx + cols * 2]);



                        if (topRim && onTopShelf && ndl > 0.08) {

                            col = palette.rim;

                        } else if (botEdge && ny > 0.30) {

                            col = palette.deep;

                        } else if (onTopShelf) {

                            col = (ndl > 0.42 && bay < 0.55) ? palette.rim : (ndl > 0.0 ? palette.hi : palette.mid);

                        } else {

                            if (ndl > 0.44) col = bay < 0.55 ? palette.hi : palette.mid;

                            else if (ndl > 0.06) col = palette.mid;

                            else if (ndl > -0.32) col = bay < 0.36 ? palette.shd : palette.mid;

                            else if (ndl > -0.62) col = bay < 0.30 ? palette.deep : palette.shd;

                            else col = palette.deep;

                        }

                    }

                }



                if (col !== runCol) {

                    if (runCol !== "") {

                        ctx.fillStyle = runCol;

                        ctx.fillRect(ox + runStart * px, oy + gy * px, (gx - runStart) * px, px);

                    }

                    runCol = col;

                    runStart = col !== "" ? gx : -1;

                }

            }

            if (runCol !== "") {

                ctx.fillStyle = runCol;

                ctx.fillRect(ox + runStart * px, oy + gy * px, (cols - runStart) * px, px);

            }

        }

    }



    function drawWoodPlaqueAt(ctx: var, x: int, y: int, w: int, h: int): void {

        ctx.fillStyle = "rgba(12, 6, 3, 0.24)";

        ctx.fillRect(x + 3, y + h, w - 6, 6);

        ctx.fillStyle = "rgba(16, 7, 3, 0.48)";

        ctx.fillRect(x + 5, y + 4, w - 4, h - 2);



        const cx = Math.floor(x + w * 0.5);

        const crestRows = [

            { hw: 44, dy: -2, hh: 3 },

            { hw: 38, dy: -5, hh: 4 },

            { hw: 30, dy: -8, hh: 4 },

            { hw: 21, dy: -11, hh: 4 },

            { hw: 12, dy: -14, hh: 4 },

            { hw: 5,  dy: -17, hh: 4 }

        ];

        for (let i = 0; i < crestRows.length; i++) {

            const cr = crestRows[i];

            ctx.fillStyle = pxOutline;

            ctx.fillRect(cx - cr.hw, y + cr.dy, cr.hw * 2, cr.hh);

            if (cr.hw > 4) {

                ctx.fillStyle = (i === 0 || i === 5) ? pxBorderGold : pxWoodMid;

                ctx.fillRect(cx - cr.hw + 2, y + cr.dy + 1, cr.hw * 2 - 4, Math.max(1, cr.hh - 1));

                ctx.fillStyle = pxGoldRim;

                ctx.fillRect(cx - cr.hw + 2, y + cr.dy + 1, cr.hw - 2, 1);

            }

        }

        ctx.fillStyle = pxOutline;

        ctx.fillRect(cx - 5, y - 10, 10, 10);

        ctx.fillStyle = pxBorderGold;

        ctx.fillRect(cx - 4, y - 9, 8, 8);

        ctx.fillStyle = pxGoldBg;

        ctx.fillRect(cx - 3, y - 8, 6, 6);

        ctx.fillStyle = pxGoldRim;

        ctx.fillRect(cx - 2, y - 7, 3, 2);

        ctx.fillStyle = "#ffffff";

        ctx.fillRect(cx - 2, y - 7, 1, 1);



        const earY = y + Math.floor(h * 0.5) - 12;

        const ears = [x - 7, x + w - 1];

        for (let i = 0; i < ears.length; i++) {

            const ex = ears[i];

            const isL = (i === 0);

            ctx.fillStyle = pxOutline;

            ctx.fillRect(ex, earY, 8, 24);

            ctx.fillRect(isL ? ex - 2 : ex + 2, earY + 6, 8, 12);

            ctx.fillStyle = pxBorderGold;

            ctx.fillRect(ex + 1, earY + 2, 6, 20);

            ctx.fillStyle = pxWoodMid;

            ctx.fillRect(ex + 2, earY + 4, 4, 16);

            ctx.fillStyle = pxGoldRim;

            ctx.fillRect(ex + (isL ? 1 : 4), earY + 2, 2, 1);

            ctx.fillStyle = pxGoldShadow;

            ctx.fillRect(ex + 2, earY + 10, 4, 4);

            ctx.fillStyle = pxGoldLight;

            ctx.fillRect(ex + 3, earY + 11, 2, 2);

        }



        const finY = y + h - 3;

        ctx.fillStyle = pxOutline;

        ctx.fillRect(cx - 10, finY, 20, 6);

        ctx.fillRect(cx - 6, finY + 5, 12, 4);

        ctx.fillRect(cx - 3, finY + 8, 6, 3);

        ctx.fillStyle = pxBorderGold;

        ctx.fillRect(cx - 8, finY + 1, 16, 4);

        ctx.fillRect(cx - 4, finY + 4, 8, 3);

        ctx.fillStyle = pxGoldRim;

        ctx.fillRect(cx - 6, finY + 1, 8, 1);

        ctx.fillStyle = pxGoldBg;

        ctx.fillRect(cx - 2, finY + 6, 4, 3);



        ctx.fillStyle = pxOutline;

        ctx.fillRect(x + 4, y, w - 8, h);

        ctx.fillRect(x + 2, y + 2, w - 4, h - 4);

        ctx.fillRect(x, y + 4, w, h - 8);



        ctx.fillStyle = "#56321b";

        ctx.fillRect(x + 3, y + 3, w - 6, h - 6);



        ctx.fillStyle = "#693e22";

        ctx.fillRect(x + 4, y + 4, w - 8, 4);

        ctx.fillStyle = "#3e2212";

        ctx.fillRect(x + 4, y + 8, w - 8, 1);

        ctx.fillStyle = "#482816";

        ctx.fillRect(x + 4, y + h - 10, w - 8, 6);

        ctx.fillStyle = "#321a0d";

        ctx.fillRect(x + 4, y + h - 11, w - 8, 1);



        const grains = [

            [18, 5, 28, "#7b4b2a"], [76, 6, 22, "#402313"], [132, 5, 36, "#7b4b2a"],

            [248, 6, 26, "#422414"], [310, 5, 34, "#744525"], [356, 6, 18, "#402313"],

            [28, h - 7, 26, "#321a0d"], [94, h - 8, 32, "#6a3e22"], [168, h - 7, 24, "#2c160a"],

            [264, h - 8, 30, "#663a1f"], [334, h - 7, 22, "#321a0d"]

        ];

        for (let i = 0; i < grains.length; i++) {

            const gr = grains[i];

            ctx.fillStyle = gr[3];

            ctx.fillRect(x + gr[0], y + gr[1], gr[2], 1);

        }



        ctx.fillStyle = pxBorderGold;

        ctx.fillRect(x + 4, y + 2, w - 8, 2);

        ctx.fillRect(x + 2, y + 4, 2, h - 8);

        ctx.fillStyle = pxGoldRim;

        ctx.fillRect(x + 6, y + 2, w - 12, 1);

        ctx.fillRect(x + 2, y + 6, 1, Math.floor(h * 0.55));

        ctx.fillStyle = "#946428";

        ctx.fillRect(x + 4, y + h - 4, w - 8, 2);

        ctx.fillRect(x + w - 4, y + 4, 2, h - 8);

        ctx.fillStyle = pxGoldShadow;

        ctx.fillRect(x + 6, y + h - 3, w - 12, 1);



        const rX = x + 12;

        const rY = y + 12;

        const rW = w - 24;

        const rH = h - 24;



        ctx.fillStyle = pxGoldMid;

        ctx.fillRect(rX - 2, rY - 2, rW + 4, 1);

        ctx.fillRect(rX - 2, rY - 2, 1, rH + 4);

        ctx.fillStyle = pxBorderOuter;

        ctx.fillRect(rX - 2, rY + rH + 1, rW + 4, 1);

        ctx.fillRect(rX + rW + 1, rY - 2, 1, rH + 4);



        ctx.fillStyle = "#120804";

        ctx.fillRect(rX, rY, rW, rH);

        ctx.fillStyle = "#241309";

        ctx.fillRect(rX + 2, rY + 2, rW - 4, rH - 4);



        ctx.fillStyle = "rgba(220, 152, 68, 0.06)";

        ctx.fillRect(rX + 2, rY + 2, Math.floor((rW - 4) * 0.5), rH - 4);

        ctx.fillStyle = "rgba(48, 86, 138, 0.08)";

        ctx.fillRect(rX + 2 + Math.floor((rW - 4) * 0.5), rY + 2, Math.ceil((rW - 4) * 0.5), rH - 4);



        ctx.fillStyle = "rgba(0, 0, 0, 0.34)";

        ctx.fillRect(rX + 2, rY + 2, rW - 4, 3);

        ctx.fillRect(rX + 2, rY + 2, 2, rH - 4);

        ctx.fillStyle = "#6c4124";

        ctx.fillRect(rX + 2, rY + rH - 3, rW - 4, 1);

        ctx.fillRect(rX + rW - 3, rY + 2, 1, rH - 4);



        for (let py = rY + 14; py < rY + rH - 6; py += 14) {

            ctx.fillStyle = "rgba(255, 224, 160, 0.025)";

            ctx.fillRect(rX + 4, py, rW - 8, 1);

        }



        const midRy = rY + Math.floor(rH * 0.5);

        const filigrees = [rX + 12, rX + rW - 40];

        for (let i = 0; i < filigrees.length; i++) {

            const fx = filigrees[i];

            ctx.fillStyle = pxGoldShadow;

            ctx.fillRect(fx, midRy, 28, 1);

            ctx.fillRect(fx + 6, midRy - 6, 16, 1);

            ctx.fillRect(fx + 6, midRy + 6, 16, 1);

            ctx.fillStyle = pxBorderGold;

            ctx.fillRect(fx + 12, midRy - 2, 4, 5);

            ctx.fillStyle = pxGoldRim;

            ctx.fillRect(fx + 13, midRy - 1, 2, 2);

        }



        const cornerList = [

            { bx: x + 2, by: y + 2, flipX: false, flipY: false },

            { bx: x + w - 18, by: y + 2, flipX: true, flipY: false },

            { bx: x + 2, by: y + h - 18, flipX: false, flipY: true },

            { bx: x + w - 18, by: y + h - 18, flipX: true, flipY: true }

        ];

        for (let i = 0; i < cornerList.length; i++) {

            const cp = cornerList[i];

            const ox = cp.bx;

            const oy = cp.by;

            const horizY = cp.flipY ? (oy + 11) : oy;

            const vertX = cp.flipX ? (ox + 11) : ox;

            ctx.fillStyle = pxOutline;

            ctx.fillRect(ox, horizY, 16, 5);

            ctx.fillRect(vertX, oy, 5, 16);

            ctx.fillStyle = pxBorderGold;

            ctx.fillRect(ox + 1, horizY + 1, 14, 3);

            ctx.fillRect(vertX + 1, oy + 1, 3, 14);

            ctx.fillStyle = pxGoldRim;

            ctx.fillRect(ox + 1, horizY + 1, 12, 1);

            const rvx = cp.flipX ? (ox + 9) : (ox + 3);

            const rvy = cp.flipY ? (oy + 9) : (oy + 3);

            ctx.fillStyle = pxOutline;

            ctx.fillRect(rvx, rvy, 4, 4);

            ctx.fillStyle = pxGoldBg;

            ctx.fillRect(rvx + 1, rvy + 1, 2, 2);

            ctx.fillStyle = "#fff8dc";

            ctx.fillRect(rvx + 1, rvy + 1, 1, 1);

        }



        const studs = [

            [x + 92, y + 5], [x + w - 96, y + 5],

            [x + 92, y + h - 9], [x + w - 96, y + h - 9]

        ];

        for (let i = 0; i < studs.length; i++) {

            ctx.fillStyle = pxOutline;

            ctx.fillRect(studs[i][0], studs[i][1], 4, 4);

            ctx.fillStyle = pxGoldMid;

            ctx.fillRect(studs[i][0] + 1, studs[i][1] + 1, 2, 2);

            ctx.fillStyle = pxGoldRim;

            ctx.fillRect(studs[i][0] + 1, studs[i][1] + 1, 1, 1);

        }

    }



    function updateGemBirthTimes(newLen: int, oldLen: int): void {

        const prev = gemBirthTimes ? gemBirthTimes : [];

        const arr = prev.slice(0, Math.min(newLen, prev.length));

        const now = Date.now();

        for (let i = arr.length; i < newLen; i++) {

            arr.push(now);

        }

        gemBirthTimes = arr;

        if (animOk && newLen > oldLen) {

            gemAnimActive = true;

        }

    }



    NumberAnimation {

        id: divAngleAnim

        target: pxRoot

        property: "displayDivAngle"

        duration: 480

        easing.type: Easing.InOutCubic

        onStopped: {

            pxRoot._lastSkyPaintMs = Date.now();

            skyCanvas.requestPaint();

            mountainsCanvas.requestPaint();

            groundCanvas.requestPaint();

            campStaticCanvas.requestPaint();

            campFireCanvas.requestPaint();

        }

    }



    onTargetDivAngleChanged: {

        if (!animOk || !visible) {

            displayDivAngle = targetDivAngle;

            if (visible) repaintSceneFull();

            return;

        }

        const cur = displayDivAngle;

        const twoPi = Math.PI * 2.0;

        let delta = ((targetDivAngle - cur) % twoPi + twoPi) % twoPi;

        if (delta > Math.PI * 1.15) delta -= twoPi;

        if (Math.abs(delta) < 0.0001) return;

        // Live 1-minute tick (~0.0044 rad): snap without starting a 480ms sweep

        if (Math.abs(delta) < 0.02) {

            divAngleAnim.stop();

            displayDivAngle = targetDivAngle;

            return;

        }

        divAngleAnim.stop();

        divAngleAnim.from = cur;

        divAngleAnim.to = cur + delta;

        divAngleAnim.start();

    }



    // Divider beam is pure GPU-rotated (zero CPU repaints!); sky throttles during sweeps

    onDisplayDivAngleChanged: {

        if (divAngleAnim.running) {

            const nowMs = Date.now();

            if (nowMs - _lastSkyPaintMs >= 32) {

                _lastSkyPaintMs = nowMs;

                skyCanvas.requestPaint();

            }

            return;

        }

        _lastSkyPaintMs = Date.now();

        skyCanvas.requestPaint();

        mountainsCanvas.requestPaint();

        groundCanvas.requestPaint();

    }



    onPivotYChanged: {

        skyCanvas.requestPaint();

        mountainsCanvas.requestPaint();

    }



    onCurMinKeyChanged: {

        _lastSkyPaintMs = Date.now();

        skyCanvas.requestPaint();

        mountainsCanvas.requestPaint();

        groundCanvas.requestPaint();

        campStaticCanvas.requestPaint();

        campFireCanvas.requestPaint();

        phaseIconCanvas.requestPaint();

        dateRibbonCanvas.requestPaint();

    }



    onPhaseLabelChanged: {

        phaseIconCanvas.requestPaint();

        dateRibbonCanvas.requestPaint();

    }



    onFireLitChanged: {

        campStaticCanvas.requestPaint();

        campFireCanvas.requestPaint();

        groundCanvas.requestPaint();

    }



    onFireBucketChanged: {

        campStaticCanvas.requestPaint();

        campFireCanvas.requestPaint();

    }



    onBatPctChanged: batteryIconCanvas.requestPaint()

    onBatPresentChanged: batteryIconCanvas.requestPaint()

    onCurHmKeyChanged: pixelClockCanvas.requestPaint()

    onColonOnChanged: pixelClockCanvas.requestPaint()



    onPassLenChanged: {

        if (passLen === 0 && lastPassLen > 0) {

            gemSalt = ((Math.imul(gemSalt, 1664525) + 1013904223) >>> 0);

        }

        updateGemBirthTimes(passLen, lastPassLen);

        lastPassLen = passLen;

        gemCanvas.requestPaint();

    }



    onShowPasswordChanged: gemCanvas.requestPaint()



    onIsSuccessChanged: {

        gemCanvas.requestPaint();

        pxLockCanvas.requestPaint();

    }



    onIsBusyChanged: gemCanvas.requestPaint()



    onIsErrorChanged: {

        gemCanvas.requestPaint();

        pxLockCanvas.requestPaint();

        if (isError && animOk) shakeAnim.restart();

    }



    Component.onDestruction: {

        divAngleAnim.stop();

        cardPopAnim.stop();

        shakeAnim.stop();

        gemAnimActive = false;

        campVSyncAnim.running = false;

        campSmokeTimer.stop();

    }



    // Cursor & live dot blink — pure GPU opacity, ZERO Canvas repaint!

    Timer {

        interval: 520

        repeat: true

        running: pxRoot.visible && pxRoot.animOk && !pxRoot.isSuccess && !pxRoot.isBusy

        onTriggered: {

            pxRoot.cursorOn = !pxRoot.cursorOn;

            pxRoot.liveDotOn = !pxRoot.liveDotOn;

        }

    }



    // VSync FrameAnimation for crystal pop-in (Rule 89) — stops automatically after 240ms

    FrameAnimation {

        id: gemPopAnim

        running: pxRoot.visible && pxRoot.animOk && pxRoot.gemAnimActive && !pxRoot.showPassword

        onTriggered: {

            const now = Date.now();

            let active = false;

            const arr = pxRoot.gemBirthTimes;

            for (let i = 0; i < arr.length; i++) {

                if (now - arr[i] < pxRoot.gemAnimDurMs) {

                    active = true;

                    break;

                }

            }

            gemCanvas.requestPaint();

            if (!active) pxRoot.gemAnimActive = false;

        }

    }



    Timer {

        interval: 100

        repeat: true

        running: pxRoot.visible && pxRoot.isBusy && !pxRoot.isSuccess

        onTriggered: {

            pxRoot.spinIdx = (pxRoot.spinIdx + 1) % pxRoot.spinChars.length;

            gemCanvas.requestPaint();

        }

    }



    // VSync 144 FPS campfire phase (glow + GPU embers) with stepped pixel flame/smoke frames;
    // pauses firePhase updates during daytime when glow & embers are hidden (0 redundant bindings)

    FrameAnimation {

        id: campVSyncAnim

        property real _stepAcc: 0.0

        running: pxRoot.visible && pxRoot.animOk && !pxRoot.isSuccess && pxRoot.fireLit

        onTriggered: {

            const dt = Math.min(0.05, frameTime);

            pxRoot.firePhase += dt;

            _stepAcc += dt;

            if (_stepAcc >= 0.095) {

                _stepAcc -= 0.095;

                if (_stepAcc > 0.095) _stepAcc = 0.0;

                pxRoot.fireFrame = (pxRoot.fireFrame + 1) % 6;

                campFireCanvas.requestPaint();

            }

        }

    }

    // Low-CPU stepped smoke timer during daytime (~7 FPS, zero VSync overhead)

    Timer {

        id: campSmokeTimer

        interval: 140

        repeat: true

        running: pxRoot.visible && pxRoot.animOk && !pxRoot.isSuccess && !pxRoot.fireLit

        onTriggered: {

            pxRoot.fireFrame = (pxRoot.fireFrame + 1) % 6;

            campFireCanvas.requestPaint();

        }

    }



    // =========================================================================

    // LAYER 0: SKY (DAY / NIGHT HALF-PLANES PIVOTED ON CLOCK CENTER)

    // =========================================================================

    Canvas {

        id: skyCanvas

        anchors.fill: parent

        z: 0

        layer.enabled: true

        renderStrategy: Canvas.Cooperative

        onWidthChanged: requestPaint()

        onHeightChanged: requestPaint()

        Component.onCompleted: requestPaint()



        onPaint: {

            if (!visible || width < 64 || height < 64) return;

            const ctx = getContext("2d");

            if (!ctx) return;

            const W = Math.floor(width);

            const H = Math.floor(height);

            ctx.reset();

            ctx.imageSmoothingEnabled = false;



            const cx = pxRoot.pivotX;

            const cy = pxRoot.pivotY;

            const angle = pxRoot.displayDivAngle;

            const diag = Math.ceil(Math.hypot(W, H)) + 64;

            const horizonY = Math.round(H * 0.80);



            const dayPal = pxRoot.dayCos > 0.35

                ? ["#d99e56", "#e6b46e", "#f0c988", "#f7dc9e", "#fceab8", "#fff5d2"]

                : (pxRoot.dayCos < -0.45

                    ? ["#a46c59", "#bf8368", "#d69d76", "#e6b688", "#f1cc9e", "#f9deb5"]

                    : ["#dba16c", "#e5b37c", "#efc68f", "#f6d8a2", "#fce7b8", "#fff2cf"]);

            const nightPal = ["#071326", "#0b1c37", "#10284c", "#173661", "#1f4473", "#2a5485"];



            function fillDitheredSky(pal) {

                const bandPx = 4;

                const rows = Math.ceil(horizonY / bandPx);

                const segs = pal.length - 1;

                const segH = Math.ceil(horizonY / segs);

                for (let s = 0; s < segs; s++) {

                    ctx.fillStyle = pal[s];

                    ctx.fillRect(0, s * segH, W, segH + bandPx);

                }

                for (let ry = 0; ry < rows; ry++) {

                    const y = ry * bandPx;

                    const t = Math.min(1.0, ry / Math.max(1, rows - 1));

                    const f = t * segs;

                    const idx = Math.min(segs - 1, Math.floor(f));

                    const frac = f - idx;

                    if (frac > 0.22 && frac < 0.88) {

                        ctx.fillStyle = pal[idx + 1];

                        const thresh = (frac - 0.22) / 0.66;

                        const bRow = (ry & 3) << 2;

                        let runStart = -1;

                        for (let lx = 0; lx < W; lx += bandPx) {

                            const bay = pxRoot.bayer4Norm[bRow | ((lx >> 2) & 3)];

                            if (bay < thresh) {

                                if (runStart < 0) runStart = lx;

                            } else if (runStart >= 0) {

                                ctx.fillRect(runStart, y, lx - runStart, bandPx);

                                runStart = -1;

                            }

                        }

                        if (runStart >= 0) {

                            ctx.fillRect(runStart, y, W - runStart, bandPx);

                        }

                    }

                }

                ctx.fillStyle = pal[pal.length - 1];

                ctx.fillRect(0, horizonY, W, H - horizonY);

            }



            function clipHalfPlane(isNightSide) {

                ctx.save();

                ctx.translate(cx, cy);

                ctx.rotate(angle);

                ctx.beginPath();

                if (isNightSide) ctx.rect(-diag, 0, diag * 2, diag);

                else ctx.rect(-diag, -diag, diag * 2, diag);

                ctx.restore();

                ctx.clip();

            }



            function drawMiniMoon(mx, my, r, idx) {

                const px = 2;

                const radPx = Math.ceil(r / px);

                const ox = Math.round(mx);

                const oy = Math.round(my);



                ctx.fillStyle = "rgba(8, 20, 42, 0.52)";

                ctx.beginPath();

                ctx.arc(ox, oy, r + 2, 0, Math.PI * 2);

                ctx.fill();



                const rSq = r * r;

                const invR = 1.0 / r;

                for (let gy = -radPx; gy <= radPx; gy++) {

                    const dy = gy * px;

                    const dy2 = dy * dy;

                    let runCol = "";

                    let runStart = 0;

                    for (let gx = -radPx; gx <= radPx; gx++) {

                        const dx = gx * px;

                        const d2 = dx * dx + dy2;

                        let col = "";

                        if (d2 <= rSq) {

                            const d = Math.sqrt(d2);

                            const nx = dx * invR;

                            const ny = dy * invR;

                            const light = (-nx * 0.72 + ny * 0.32) + (1.0 - d * invR) * 0.18;

                            const c1 = Math.hypot(nx - 0.22, ny + 0.14) < 0.24;

                            const c2 = Math.hypot(nx + 0.18, ny - 0.34) < 0.16;

                            const c3 = Math.hypot(nx - 0.06, ny - 0.42) < 0.18;

                            const c1Rim = !c1 && Math.hypot(nx - 0.19, ny + 0.12) < 0.29;

                            const grain = pxRoot.hash01(gx + idx * 31, gy + idx * 17);



                            if (d > r - 1.6) col = light > 0.05 ? "#bcc6d6" : "#15233b";

                            else if (c1 || c2 || (idx !== 1 && c3)) col = light > 0.25 ? "#6a7990" : "#1b283f";

                            else if (c1Rim && light > -0.15) col = "#8d9bb0";

                            else if (light > 0.48) col = grain < 0.2 ? "#b4bfd0" : "#c7cfdd";

                            else if (light > 0.14) col = grain < 0.25 ? "#7a889e" : "#93a0b5";

                            else if (light > -0.18) col = grain < 0.25 ? "#435570" : "#566882";

                            else col = grain < 0.18 ? "#21314a" : "#2b3d59";

                        }

                        if (col !== runCol) {

                            if (runCol !== "") {

                                ctx.fillStyle = runCol;

                                ctx.fillRect(ox + runStart * px, oy + dy, (gx - runStart) * px, px);

                            }

                            runCol = col;

                            runStart = gx;

                        }

                    }

                    if (runCol !== "") {

                        ctx.fillStyle = runCol;

                        ctx.fillRect(ox + runStart * px, oy + dy, (radPx + 1 - runStart) * px, px);

                    }

                }

            }



            function drawMainMoon(mx, my, r) {

                const px = 2;

                const radPx = Math.ceil(r / px);

                const ox = Math.round(mx);

                const oy = Math.round(my);



                const lx = -0.88;

                const ly = 0.47;

                const shift = 0.34 + Math.pow(pxRoot.nightFactor, 2.2) * 1.95;

                const scx = -lx * shift;

                const scy = -ly * shift;

                const shadowR = 1.08;



                const maria = [

                    { x: 0.20, y: -0.22, r: 0.28 },

                    { x: -0.06, y: -0.34, r: 0.20 },

                    { x: 0.42, y: 0.08, r: 0.23 },

                    { x: 0.16, y: 0.22, r: 0.18 },

                    { x: -0.32, y: 0.12, r: 0.15 },

                    { x: -0.14, y: 0.48, r: 0.13 },

                    { x: -0.52, y: -0.18, r: 0.11 }

                ];



                const halos = [

                    { rad: r * 2.15, col: "rgba(58, 96, 148, 0.08)" },

                    { rad: r * 1.65, col: "rgba(92, 134, 186, 0.13)" },

                    { rad: r * 1.28, col: "rgba(156, 184, 218, 0.18)" },

                    { rad: r * 1.10, col: "rgba(220, 224, 212, 0.22)" }

                ];

                for (let h = 0; h < halos.length; h++) {

                    ctx.fillStyle = halos[h].col;

                    ctx.beginPath();

                    ctx.arc(ox, oy, halos[h].rad, 0, Math.PI * 2);

                    ctx.fill();

                }



                const rSq = r * r;

                const invR = 1.0 / r;

                for (let gy = -radPx; gy <= radPx; gy++) {

                    const dy = gy * px;

                    const dy2 = dy * dy;

                    let runCol = "";

                    let runStart = 0;

                    for (let gx = -radPx; gx <= radPx; gx++) {

                        const dx = gx * px;

                        const d2 = dx * dx + dy2;

                        let col = "";

                        if (d2 <= rSq) {

                            const d = Math.sqrt(d2);

                            const nx = dx * invR;

                            const ny = dy * invR;

                            const sd = Math.hypot(nx - scx, ny - scy);

                            const grain = pxRoot.hash01(gx * 3 + 11, gy * 3 + 29);



                            let inCrater = false;

                            let onCraterRim = false;

                            for (let m = 0; m < maria.length; m++) {

                                const cm = maria[m];

                                const cdx = nx - cm.x;

                                const cdy = ny - cm.y;

                                const cd2 = cdx * cdx + cdy * cdy;

                                const cr = cm.r;

                                if (cd2 < cr * cr) { inCrater = true; break; }

                                const crRim = cr + 0.045;

                                if (cd2 < crRim * crRim) onCraterRim = true;

                            }



                            if (sd > shadowR) {

                                const edgeLit = (d > r - 2.2);

                                const softTerm = (sd < shadowR + 0.12);

                                if (edgeLit) col = "#fffbe6";

                                else if (softTerm) col = inCrater ? "#9aa0ab" : "#c7c5b4";

                                else if (inCrater) col = grain < 0.30 ? "#b8b49d" : "#cbc6ae";

                                else if (onCraterRim) col = "#e6e0c2";

                                else if (nx * lx + ny * ly > 0.58) col = grain < 0.25 ? "#f4eed4" : "#fff9e0";

                                else col = grain < 0.22 ? "#dfd9bc" : "#eee7ca";

                            } else if (sd > shadowR - 0.12) {

                                col = inCrater ? "#3b5272" : "#5e7696";

                            } else {

                                if (d > r - 1.8) col = "#4a678e";

                                else if (inCrater) col = grain < 0.32 ? "#1e3250" : "#263c5e";

                                else if (onCraterRim) col = "#455e80";

                                else col = grain < 0.25 ? "#2e466a" : "#385278";

                            }

                        }

                        if (col !== runCol) {

                            if (runCol !== "") {

                                ctx.fillStyle = runCol;

                                ctx.fillRect(ox + runStart * px, oy + dy, (gx - runStart) * px, px);

                            }

                            runCol = col;

                            runStart = gx;

                        }

                    }

                    if (runCol !== "") {

                        ctx.fillStyle = runCol;

                        ctx.fillRect(ox + runStart * px, oy + dy, (radPx + 1 - runStart) * px, px);

                    }

                }

            }



            function drawStarburst(sxRaw, syRaw, armLen, coreTone) {

                const sx = Math.round(sxRaw);

                const sy = Math.round(syRaw);



                if (armLen >= 10) {

                    ctx.fillStyle = "rgba(255, 240, 186, 0.14)";

                    ctx.fillRect(sx - 6, sy - 6, 12, 12);

                    ctx.fillStyle = "rgba(255, 240, 186, 0.26)";

                    ctx.fillRect(sx - 3, sy - 3, 6, 6);

                }



                const steps = Math.max(2, Math.floor(armLen / 2));

                for (let i = 1; i <= steps; i++) {

                    const k = i / steps;

                    ctx.fillStyle = k < 0.42 ? "#f5e3aa" : (k < 0.78 ? "#c7af6e" : "rgba(180, 158, 102, 0.50)");

                    const d = i * 2;

                    ctx.fillRect(sx - d, sy - 1, 2, 2);

                    ctx.fillRect(sx + d, sy - 1, 2, 2);

                    ctx.fillRect(sx - 1, sy - d, 2, 2);

                    ctx.fillRect(sx - 1, sy + d, 2, 2);

                }



                if (armLen >= 12) {

                    ctx.fillStyle = "#e8d294";

                    ctx.fillRect(sx - 3, sy - 3, 2, 2);

                    ctx.fillRect(sx + 1, sy - 3, 2, 2);

                    ctx.fillRect(sx - 3, sy + 1, 2, 2);

                    ctx.fillRect(sx + 1, sy + 1, 2, 2);

                }



                ctx.fillStyle = coreTone;

                ctx.fillRect(sx - 2, sy - 2, 4, 4);

                ctx.fillStyle = "#ffffff";

                ctx.fillRect(sx - 1, sy - 1, 2, 2);

            }



            const orbitRx = W * 0.30;

            const orbitRy = H * 0.24;



            // --- DAY HALF-PLANE ---

            ctx.save();

            clipHalfPlane(false);

            fillDitheredSky(dayPal);



            const sunAng = angle - Math.PI * 0.5;

            const sunX = cx + Math.cos(sunAng - 0.18) * orbitRx;

            const sunY = Math.max(88, Math.min(H * 0.62, cy + Math.sin(sunAng - 0.18) * orbitRy + H * 0.10));

            const sunR = Math.max(36, Math.round(H * 0.064));



            const haloSteps = [

                { r: sunR * 3.10, col: "rgba(255, 240, 190, 0.10)" },

                { r: sunR * 2.30, col: "rgba(255, 236, 172, 0.16)" },

                { r: sunR * 1.70, col: "rgba(255, 242, 196, 0.28)" },

                { r: sunR * 1.32, col: "rgba(255, 248, 218, 0.44)" }

            ];

            for (let h = 0; h < haloSteps.length; h++) {

                ctx.fillStyle = haloSteps[h].col;

                ctx.beginPath();

                ctx.arc(sunX, sunY, haloSteps[h].r, 0, Math.PI * 2);

                ctx.fill();

            }



            const rayCount = 28;

            const rayScale = 0.88 + Math.max(0.0, pxRoot.dayCos + 0.35) * 0.20;

            for (let i = 0; i < rayCount; i++) {

                const ang = (i / rayCount) * Math.PI * 2.0 + angle * 0.25;

                const isLong = (i & 1) === 0;

                const len = sunR * (isLong ? 2.85 : 1.98) * rayScale;

                const startR = sunR * 1.04;

                const halfAng = isLong ? 0.036 : 0.025;



                const bx1 = sunX + Math.cos(ang - halfAng) * startR;

                const by1 = sunY + Math.sin(ang - halfAng) * startR;

                const bx2 = sunX + Math.cos(ang + halfAng) * startR;

                const by2 = sunY + Math.sin(ang + halfAng) * startR;

                const tx = sunX + Math.cos(ang) * len;

                const ty = sunY + Math.sin(ang) * len;



                const grad = ctx.createLinearGradient(

                    sunX + Math.cos(ang) * startR,

                    sunY + Math.sin(ang) * startR,

                    tx,

                    ty

                );

                grad.addColorStop(0.0, isLong ? "rgba(255, 246, 206, 0.88)" : "rgba(252, 232, 168, 0.65)");

                grad.addColorStop(0.55, isLong ? "rgba(255, 238, 178, 0.48)" : "rgba(248, 220, 146, 0.32)");

                grad.addColorStop(1.0, "rgba(255, 232, 160, 0.0)");



                ctx.fillStyle = grad;

                ctx.beginPath();

                ctx.moveTo(bx1, by1);

                ctx.lineTo(tx, ty);

                ctx.lineTo(bx2, by2);

                ctx.closePath();

                ctx.fill();

            }



            ctx.fillStyle = "#c88d38";

            ctx.beginPath(); ctx.arc(sunX, sunY, sunR + 2, 0, Math.PI * 2); ctx.fill();

            ctx.fillStyle = "#e8b454";

            ctx.beginPath(); ctx.arc(sunX, sunY, sunR, 0, Math.PI * 2); ctx.fill();

            ctx.fillStyle = "#f9dc8c";

            ctx.beginPath(); ctx.arc(sunX, sunY, Math.max(4, sunR - 3), 0, Math.PI * 2); ctx.fill();

            ctx.fillStyle = "#fff0b6";

            ctx.beginPath(); ctx.arc(sunX, sunY, Math.max(4, sunR - 7), 0, Math.PI * 2); ctx.fill();

            ctx.fillStyle = "#fff8dc";

            ctx.beginPath(); ctx.arc(sunX - sunR * 0.06, sunY - sunR * 0.05, Math.max(8, sunR * 0.72), 0, Math.PI * 2); ctx.fill();

            ctx.restore();



            // --- NIGHT HALF-PLANE ---

            ctx.save();

            clipHalfPlane(true);

            fillDitheredSky(nightPal);



            for (let s = 0; s < 260; s++) {

                const u = 0.02 + pxRoot.hash01(s, 401) * 0.96;

                const v = 0.04 + pxRoot.hash01(s, 509) * 0.72;

                const sx = Math.round(u * W);

                const sy = Math.round(v * H);

                const br = pxRoot.hash01(s, 719);

                const sz = br > 0.90 ? 3 : (br > 0.55 ? 2 : 1);

                ctx.fillStyle = br > 0.85 ? "#fff4d0" : (br > 0.45 ? "#b4cae8" : "#56749e");

                ctx.fillRect(sx, sy, sz, sz);

            }



            const moonAng = angle + Math.PI * 0.5;

            const moonX = Math.round(cx + Math.cos(moonAng + 0.16) * orbitRx);

            const moonY = Math.round(Math.max(92, Math.min(H * 0.58, cy + Math.sin(moonAng + 0.16) * orbitRy + H * 0.10)));

            const moonR = Math.max(36, Math.round(H * 0.066));

            drawMainMoon(moonX, moonY, moonR);



            const m1Ang = moonAng - 0.52;

            const m2Ang = moonAng + 0.62;

            const m3Ang = moonAng + 0.98;

            drawMiniMoon(cx + Math.cos(m1Ang) * orbitRx * 0.96, cy + Math.sin(m1Ang) * orbitRy * 1.05 + H * 0.10, Math.max(10, Math.round(H * 0.017)), 0);

            drawMiniMoon(cx + Math.cos(m2Ang) * orbitRx * 1.24, cy + Math.sin(m2Ang) * orbitRy * 0.95 + H * 0.10, Math.max(12, Math.round(H * 0.019)), 1);

            drawMiniMoon(cx + Math.cos(m3Ang) * orbitRx * 1.18, cy + Math.sin(m3Ang) * orbitRy * 0.62 + H * 0.10, Math.max(10, Math.round(H * 0.0155)), 2);



            const starDefs = [

                { da: -0.95, rx: 1.15, ry: 0.95, arm: 12 },

                { da: -0.68, rx: 0.78, ry: 0.82, arm: 14 },

                { da: -0.30, rx: 1.08, ry: 1.12, arm: 12 },

                { da: -0.12, rx: 0.68, ry: 0.62, arm: 10 },

                { da:  0.42, rx: 1.12, ry: 1.08, arm: 8  },

                { da:  0.74, rx: 0.95, ry: 0.72, arm: 12 },

                { da:  1.05, rx: 1.25, ry: 0.85, arm: 12 },

                { da: -1.12, rx: 0.85, ry: 0.60, arm: 8  },

                { da:  0.18, rx: 0.52, ry: 0.45, arm: 8  },

                { da: -0.45, rx: 1.28, ry: 0.76, arm: 6  }

            ];

            for (let i = 0; i < starDefs.length; i++) {

                const st = starDefs[i];

                const sa = moonAng + st.da;

                const sx = cx + Math.cos(sa) * orbitRx * st.rx;

                const sy = cy + Math.sin(sa) * orbitRy * st.ry + H * 0.08;

                drawStarburst(sx, sy, st.arm, "#fff3c8");

            }

            ctx.restore();

        }

    }



    // =========================================================================

    // LAYER 1: CONTINUOUS MOUNTAINS & HILLS (ZERO CENTER SEAM!)

    // =========================================================================

    Canvas {

        id: mountainsCanvas

        anchors.fill: parent

        z: 1

        layer.enabled: true

        renderStrategy: Canvas.Cooperative

        property int _cachedGW: -1

        property var _farArr: []

        property var _midYArr: []

        property var _midSlopeArr: []

        property var _foreBackArr: []

        property var _foreBackSlopeArr: []

        property var _foreFrontArr: []

        property var _foreFrontSlopeArr: []

        onWidthChanged: requestPaint()

        onHeightChanged: requestPaint()

        Component.onCompleted: requestPaint()



        onPaint: {

            if (!visible || width < 64 || height < 64) return;

            const ctx = getContext("2d");

            if (!ctx) return;

            const W = Math.floor(width);

            const H = Math.floor(height);

            ctx.reset();

            ctx.clearRect(0, 0, W, H);

            ctx.imageSmoothingEnabled = false;



            const px = 3;

            const GW = Math.ceil(W / px);

            const GH = Math.ceil(H / px);

            const cx = pxRoot.pivotX;

            const cy = pxRoot.pivotY;

            const angle = pxRoot.displayDivAngle;

            const nightNx = -Math.sin(angle);

            const nightNy = Math.cos(angle);

            const diag = Math.ceil(Math.hypot(W, H)) + 64;



            function isNightPixel(wx, wy) {

                return ((wx - cx) * nightNx + (wy - cy) * nightNy) >= 0.0;

            }



            const dayWarm = Math.max(0.0, Math.min(1.0, (pxRoot.dayCos + 0.65) / 1.45));

            const moonRimBoost = Math.max(0.0, Math.min(1.0, (pxRoot.nightFactor - 0.25) / 0.75));



            const lFarRim  = pxRoot.mixHex("#efc092", "#fbe0ab", dayWarm);

            const lFarBody = pxRoot.mixHex("#cf9874", "#e6b984", dayWarm);

            const lLitRim  = pxRoot.mixHex("#f2c89b", "#ffebba", dayWarm);

            const lLitHi   = pxRoot.mixHex("#e0aa7e", "#f7cc8c", dayWarm);

            const lLitMid  = pxRoot.mixHex("#c68b66", "#e4a767", dayWarm);

            const lLitLow  = pxRoot.mixHex("#a87052", "#c88652", dayWarm);

            const lShdRim  = pxRoot.mixHex("#a0685a", "#c8885e", dayWarm);

            const lShdHi   = pxRoot.mixHex("#88524c", "#ad6c4c", dayWarm);

            const lShdMid  = pxRoot.mixHex("#6d4140", "#8e5540", dayWarm);

            const lShdDeep = pxRoot.mixHex("#4e2e32", "#6c3f34", dayWarm);



            const rFarRim  = pxRoot.mixHex("#446088", "#5f82ad", moonRimBoost);

            const rFarBody = pxRoot.mixHex("#223859", "#2a446a", moonRimBoost);

            const rLitRim  = pxRoot.mixHex("#88a8cc", "#b2d0f0", moonRimBoost);

            const rLitHi   = pxRoot.mixHex("#5e82ad", "#7ba1ca", moonRimBoost);

            const rLitMid  = pxRoot.mixHex("#42648d", "#567ba6", moonRimBoost);

            const rLitLow  = pxRoot.mixHex("#2e4b70", "#3a5c84", moonRimBoost);

            const rShdRim  = pxRoot.mixHex("#3a567a", "#5276a0", moonRimBoost);

            const rShdHi   = pxRoot.mixHex("#283e5e", "#345075", moonRimBoost);

            const rShdMid  = pxRoot.mixHex("#1b2d47", "#213654", moonRimBoost);

            const rShdDeep = pxRoot.mixHex("#111d30", "#14233b", moonRimBoost);



            function evalSpline(pts, u) {

                if (u <= pts[0][0]) return pts[0][1];

                const last = pts.length - 1;

                if (u >= pts[last][0]) return pts[last][1];

                let i = 0;

                while (i < last - 1 && u > pts[i + 1][0]) i++;

                const a = pts[i];

                const b = pts[i + 1];

                const t = (u - a[0]) / Math.max(0.0001, b[0] - a[0]);

                const p0 = pts[Math.max(0, i - 1)][1];

                const p1 = a[1];

                const p2 = b[1];

                const p3 = pts[Math.min(last, i + 2)][1];

                const t2 = t * t;

                const t3 = t2 * t;

                return 0.5 * (

                    (2.0 * p1)

                    + (-p0 + p2) * t

                    + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2

                    + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3

                );

            }



            function smin(a, b, k) {

                const h = Math.max(k - Math.abs(a - b), 0.0) / k;

                return Math.min(a, b) - h * h * k * 0.25;

            }



            // Single continuous Catmull-Rom ridges across the entire screen (0.0 -> 1.0)

            const farPts = [

                [0.00, 0.668], [0.11, 0.634], [0.215, 0.606], [0.30, 0.640],

                [0.40, 0.620], [0.49, 0.602], [0.58, 0.624], [0.68, 0.604],

                [0.79, 0.634], [0.895, 0.588], [0.96, 0.616], [1.00, 0.606]

            ];

            const foreBackPts = [

                [0.00, 0.720], [0.13, 0.692], [0.23, 0.716], [0.33, 0.750],

                [0.43, 0.734], [0.53, 0.718], [0.64, 0.756], [0.75, 0.750],

                [0.865, 0.722], [0.945, 0.698], [1.00, 0.690]

            ];

            const foreFrontPts = [

                [0.00, 0.840], [0.15, 0.820], [0.26, 0.836], [0.36, 0.802],

                [0.445, 0.768], [0.535, 0.778], [0.64, 0.830], [0.74, 0.842],

                [0.84, 0.808], [0.92, 0.762], [1.00, 0.722]

            ];



            const allPeaks = [

                { c: 0.025, wL: 0.140, wR: 0.125, peakY: 0.635, baseY: 0.76, seed: 0.1 },

                { c: 0.145, wL: 0.112, wR: 0.108, peakY: 0.616, baseY: 0.76, seed: 0.3 },

                { c: 0.232, wL: 0.108, wR: 0.100, peakY: 0.598, baseY: 0.77, seed: 1.5 },

                { c: 0.326, wL: 0.142, wR: 0.138, peakY: 0.542, baseY: 0.77, seed: 2.2 },

                { c: 0.456, wL: 0.120, wR: 0.118, peakY: 0.602, baseY: 0.76, seed: 3.4 },

                { c: 0.556, wL: 0.110, wR: 0.110, peakY: 0.614, baseY: 0.76, seed: 0.8 },

                { c: 0.642, wL: 0.118, wR: 0.112, peakY: 0.586, baseY: 0.77, seed: 1.9 },

                { c: 0.730, wL: 0.145, wR: 0.148, peakY: 0.526, baseY: 0.78, seed: 2.7 },

                { c: 0.858, wL: 0.132, wR: 0.128, peakY: 0.584, baseY: 0.77, seed: 4.1 },

                { c: 0.968, wL: 0.122, wR: 0.115, peakY: 0.600, baseY: 0.77, seed: 5.2 },

                { c: 1.045, wL: 0.120, wR: 0.120, peakY: 0.618, baseY: 0.77, seed: 6.1 }

            ];



            function peakFlankY(p, u) {

                const dx = u - p.c;

                const w = dx < 0 ? p.wL : p.wR;

                const d = Math.abs(dx) / w;

                if (d >= 1.2) return 1.0;

                const s = Math.pow(Math.min(1.2, d), 0.90);

                const h = p.baseY - p.peakY;

                const jag = (Math.sin(u * 58.0 + p.seed) * 0.0052

                           + Math.cos(u * 124.0 + p.seed * 1.9) * 0.0028

                           + Math.sin(u * 212.0 + p.seed * 0.6) * 0.0014) * Math.min(1.0, d * 2.0);

                return p.peakY + s * h + jag;

            }



            let farArr = mountainsCanvas._farArr;

            let midYArr = mountainsCanvas._midYArr;

            let midSlopeArr = mountainsCanvas._midSlopeArr;

            let foreBackArr = mountainsCanvas._foreBackArr;

            let foreBackSlopeArr = mountainsCanvas._foreBackSlopeArr;

            let foreFrontArr = mountainsCanvas._foreFrontArr;

            let foreFrontSlopeArr = mountainsCanvas._foreFrontSlopeArr;

            if (mountainsCanvas._cachedGW !== GW) {

                farArr = new Float32Array(GW);

                midYArr = new Float32Array(GW);

                midSlopeArr = new Float32Array(GW);

                foreBackArr = new Float32Array(GW);

                foreBackSlopeArr = new Float32Array(GW);

                foreFrontArr = new Float32Array(GW);

                foreFrontSlopeArr = new Float32Array(GW);

                for (let gx = 0; gx < GW; gx++) {

                    const u = gx / GW;

                    const farCrag = Math.sin(u * 66.0) * 0.0032 + Math.cos(u * 128.0) * 0.0016;

                    farArr[gx] = evalSpline(farPts, u) + farCrag;



                    let bestY = 0.692 + Math.sin(u * 14.0) * 0.010;

                    for (let i = 0; i < allPeaks.length; i++) {

                        const py = peakFlankY(allPeaks[i], u);

                        bestY = smin(bestY, py, 0.048);

                    }

                    midYArr[gx] = bestY;



                    const fWave = Math.sin(u * 40.0) * 0.0020 + Math.cos(u * 82.0) * 0.0010;

                    foreBackArr[gx] = evalSpline(foreBackPts, u) + fWave;

                    foreFrontArr[gx] = evalSpline(foreFrontPts, u) + fWave * 0.70;

                }

                for (let gx = 0; gx < GW; gx++) {

                    const mL = Math.max(0, gx - 3);

                    const mR = Math.min(GW - 1, gx + 3);

                    midSlopeArr[gx] = (midYArr[mR] - midYArr[mL]) * (GW / Math.max(1, mR - mL));



                    const hL = Math.max(0, gx - 2);

                    const hR = Math.min(GW - 1, gx + 2);

                    const hScale = GW / Math.max(1, hR - hL);

                    foreBackSlopeArr[gx] = (foreBackArr[hR] - foreBackArr[hL]) * hScale;

                    foreFrontSlopeArr[gx] = (foreFrontArr[hR] - foreFrontArr[hL]) * hScale;

                }

                mountainsCanvas._farArr = farArr;

                mountainsCanvas._midYArr = midYArr;

                mountainsCanvas._midSlopeArr = midSlopeArr;

                mountainsCanvas._foreBackArr = foreBackArr;

                mountainsCanvas._foreBackSlopeArr = foreBackSlopeArr;

                mountainsCanvas._foreFrontArr = foreFrontArr;

                mountainsCanvas._foreFrontSlopeArr = foreFrontSlopeArr;

                mountainsCanvas._cachedGW = GW;

            }



            function drawMidMountains() {

                const startGy = Math.max(0, Math.floor(GH * 0.49));

                const endGy = Math.min(GH, Math.ceil(GH * 0.90));

                for (let gy = startGy; gy < endGy; gy++) {

                    const v = gy / GH;

                    const wy = gy * px;

                    const bRow = (gy & 3) << 2;

                    let runStart = -1;

                    let runCol = "";



                    for (let gx = 0; gx < GW; gx++) {

                        const u = gx / GW;

                        const isNight = isNightPixel(gx * px, wy);

                        const bay = pxRoot.bayer4Norm[bRow | (gx & 3)];

                        let col = "";



                        if (v >= midYArr[gx]) {

                            const dvTop = v - midYArr[gx];

                            const depth = Math.min(1.0, dvTop / 0.22);

                            const driftCols = Math.round((-0.028 * depth + Math.sin(depth * 18.0 + u * 12.0) * 0.008 * depth) * GW);

                            const sIdx = Math.max(0, Math.min(GW - 1, gx + driftCols));

                            const slope = midSlopeArr[sIdx];



                            const strata = Math.sin(v * 112.0 + u * 34.0 + Math.sin(u * 18.0) * 0.9) * 0.5 + 0.5;

                            const rockNoise = Math.sin(u * 136.0 + v * 62.0 + Math.cos(v * 44.0) * 1.3) * 0.5 + 0.5;

                            const ribWave = Math.sin(u * 58.0 - depth * 11.0 + Math.sin(v * 28.0) * 0.8);

                            const onCrest = dvTop < 0.0085;

                            const onRidgeLine = Math.abs(slope) < 0.35 && dvTop < 0.095;

                            const isLitFace = slope < (ribWave * 0.22);



                            if (isLitFace) {

                                const subShd = (ribWave < -0.58 && rockNoise < 0.44);

                                if (onCrest || onRidgeLine) col = isNight ? rLitRim : lLitRim;

                                else if (subShd) col = isNight ? rLitLow : lLitLow;

                                else if (depth < 0.42 || (strata > 0.52 && bay < 0.72)) col = isNight ? rLitHi : lLitHi;

                                else if (bay < 0.45 && rockNoise < 0.35) col = isNight ? rLitLow : lLitLow;

                                else col = isNight ? rLitMid : lLitMid;

                            } else {

                                const spurCatch = (ribWave > 0.62 && rockNoise > 0.56 && depth < 0.85);

                                const gully = (ribWave < -0.48 && strata < 0.46);

                                if (onCrest) col = isNight ? rShdRim : lShdRim;

                                else if (spurCatch) col = isNight ? rShdRim : lShdRim;

                                else if (gully || (bay < 0.36 && strata < 0.34)) col = isNight ? rShdDeep : lShdDeep;

                                else if (depth < 0.35 || rockNoise > 0.58) col = isNight ? rShdHi : lShdHi;

                                else col = isNight ? rShdMid : lShdMid;

                            }



                            if (depth > 0.62 && (gy & 1) === 0 && bay < 0.22 && !onCrest) {

                                col = isNight ? rShdDeep : lShdDeep;

                            }

                        } else if (v >= farArr[gx]) {

                            const df = v - farArr[gx];

                            if (!isNight) col = df < 0.007 ? lFarRim : lFarBody;

                            else col = df < 0.007 ? rFarRim : rFarBody;

                        }



                        if (col !== runCol) {

                            if (runCol !== "") {

                                ctx.fillStyle = runCol;

                                ctx.fillRect(runStart * px, gy * px, (gx - runStart) * px, px);

                            }

                            runStart = col !== "" ? gx : -1;

                            runCol = col;

                        }

                    }

                    if (runCol !== "") {

                        ctx.fillStyle = runCol;

                        ctx.fillRect(runStart * px, gy * px, (GW - runStart) * px, px);

                    }

                }

            }



            drawMidMountains();



            function fillRotatedHaze(isNightSide, yTop, yBot, stops) {

                ctx.save();

                ctx.translate(cx, cy);

                ctx.rotate(angle);

                ctx.beginPath();

                if (isNightSide) ctx.rect(-diag, 0, diag * 2, diag);

                else ctx.rect(-diag, -diag, diag * 2, diag);

                ctx.restore();

                ctx.save();

                ctx.clip();

                const grad = ctx.createLinearGradient(0, yTop, 0, yBot);

                for (let i = 0; i < stops.length; i++) {

                    grad.addColorStop(stops[i][0], stops[i][1]);

                }

                ctx.fillStyle = grad;

                ctx.fillRect(0, yTop, W, yBot - yTop);

                ctx.restore();

            }



            const hazeTop = Math.round(H * 0.61);

            const hazeBot = Math.round(H * 0.83);

            fillRotatedHaze(false, hazeTop, hazeBot, [

                [0.0, "rgba(255, 232, 184, 0.0)"],

                [0.55, "rgba(252, 218, 152, 0.22)"],

                [1.0, "rgba(232, 178, 112, 0.34)"]

            ]);

            fillRotatedHaze(true, hazeTop, hazeBot, [

                [0.0, "rgba(64, 102, 148, 0.0)"],

                [0.55, "rgba(68, 110, 158, 0.16)"],

                [1.0, "rgba(38, 68, 110, 0.26)"]

            ]);



            function drawTieredPine(cxPx, basePy, ph, bodyCol, darkCol, rimCol, rimOnLeft) {

                const bx = Math.round(cxPx);

                const by = Math.round(basePy);

                const tiers = Math.max(4, Math.min(7, Math.round(ph / 7)));

                ctx.fillStyle = rimCol;

                ctx.fillRect(bx - 1, by - ph - 3, 2, 4);



                for (let t = 0; t < tiers; t++) {

                    const k0 = t / tiers;

                    const k1 = (t + 1) / tiers;

                    const tyTop = by - ph + Math.round(k0 * ph * 0.90);

                    const tierH = Math.max(4, Math.round((k1 - k0) * ph * 1.15));

                    const jitter = Math.round((pxRoot.hash01(bx + t * 13, by) - 0.5) * 3);

                    const maxHW = Math.max(2, Math.round(ph * 0.27 * (0.28 + 0.72 * k1)) + jitter);



                    for (let dy = 0; dy < tierH; dy += 2) {

                        const f = dy / tierH;

                        const hw = Math.max(1, Math.round(maxHW * (0.25 + 0.75 * f)));

                        const rowY = tyTop + dy;

                        ctx.fillStyle = (dy >= tierH - 2) ? darkCol : bodyCol;

                        ctx.fillRect(bx - hw, rowY, hw * 2, 2);

                        if (rimCol && hw >= 2 && dy < tierH - 2) {

                            ctx.fillStyle = rimCol;

                            ctx.fillRect(rimOnLeft ? (bx - hw) : (bx + hw - 2), rowY, 2, 2);

                        }

                    }

                    ctx.fillStyle = darkCol;

                    ctx.fillRect(bx - maxHW, tyTop + tierH - 1, 2, 2);

                    ctx.fillRect(bx + maxHW - 2, tyTop + tierH - 1, 2, 2);

                }

            }



            const hillDayRimBack = pxRoot.mixHex("#c68e5e", "#e6ab62", dayWarm);

            const hillDayRimFront = pxRoot.mixHex("#b67a48", "#dca052", dayWarm);

            const hillNightRimBack = pxRoot.mixHex("#365278", "#4e709e", moonRimBoost);

            const hillNightRimFront = pxRoot.mixHex("#2b4668", "#3f608a", moonRimBoost);



            function drawHillLayer(yArr, slopeArr, isFront) {

                const startGy = Math.max(0, Math.floor(GH * 0.65));

                for (let gy = startGy; gy < GH; gy++) {

                    const v = gy / GH;

                    const wy = gy * px;

                    const bRow = (gy & 3) << 2;

                    let runStart = -1;

                    let runCol = "";



                    for (let gx = 0; gx < GW; gx++) {

                        const u = gx / GW;

                        const isNight = isNightPixel(gx * px, wy);

                        const bay = pxRoot.bayer4Norm[bRow | (gx & 3)];

                        let col = "";



                        if (v >= yArr[gx]) {

                            const dv = v - yArr[gx];

                            const slope = slopeArr[gx];

                            const ripple = Math.sin(u * 42.0 + v * 90.0) * 0.003;

                            const slopeMod = slope * 0.0125;

                            if (!isNight) {

                                const rimBand = (isFront ? 0.011 : 0.010) + Math.max(0.0, -slope * 0.028);

                                const dvMod = dv + slopeMod + ripple;

                                if (!isFront) {

                                    if (dv < rimBand) col = hillDayRimBack;

                                    else if (dvMod < 0.044) col = bay < 0.35 ? "#a66c3e" : "#b87a44";

                                    else col = bay < 0.42 ? "#84502f" : "#945b36";

                                } else {

                                    if (dv < rimBand) col = hillDayRimFront;

                                    else if (dvMod < 0.040) col = bay < 0.35 ? "#8b4f2b" : "#a15f32";

                                    else if (dvMod < 0.090) col = bay < 0.40 ? "#683822" : "#784226";

                                    else col = bay < 0.45 ? "#4a2719" : "#59301e";

                                }

                            } else {

                                const rimBand = (isFront ? 0.010 : 0.009) + Math.max(0.0, slope * 0.022);

                                const dvMod = dv - slopeMod * 0.75 + ripple;

                                if (!isFront) {

                                    if (dv < rimBand) col = hillNightRimBack;

                                    else if (dvMod < 0.044) col = bay < 0.35 ? "#1c3150" : "#223b5e";

                                    else col = bay < 0.42 ? "#13223b" : "#182a47";

                                } else {

                                    if (dv < rimBand) col = hillNightRimFront;

                                    else if (dvMod < 0.042) col = bay < 0.35 ? "#14243c" : "#192d4a";

                                    else if (dvMod < 0.092) col = bay < 0.40 ? "#0d192c" : "#112038";

                                    else col = bay < 0.45 ? "#08101e" : "#0b1628";

                                }

                            }

                        }



                        if (col !== runCol) {

                            if (runCol !== "") {

                                ctx.fillStyle = runCol;

                                ctx.fillRect(runStart * px, gy * px, (gx - runStart) * px, px);

                            }

                            runStart = col !== "" ? gx : -1;

                            runCol = col;

                        }

                    }

                    if (runCol !== "") {

                        ctx.fillStyle = runCol;

                        ctx.fillRect(runStart * px, gy * px, (GW - runStart) * px, px);

                    }

                }

            }



            drawHillLayer(foreBackArr, foreBackSlopeArr, false);



            for (let gx = 48; gx < GW - 8; gx += 7) {

                const r = pxRoot.hash01(gx, 419);

                if (r < 0.32) continue;

                const ph = Math.round(12 + r * 16);

                const baseY = Math.round(foreBackArr[gx] * H) + 5;

                const isNight = isNightPixel(gx * px, baseY - ph * 0.5);

                if (isNight) drawTieredPine(gx * px, baseY, ph, "#142640", "#0e1b30", "#38567e", false);

                else drawTieredPine(gx * px, baseY, ph, "#844e2e", "#6a3a22", "#c48448", true);

            }



            const mist2Top = Math.round(H * 0.69);

            const mist2Bot = Math.round(H * 0.87);

            fillRotatedHaze(false, mist2Top, mist2Bot, [

                [0.0, "rgba(255, 224, 160, 0.0)"],

                [0.7, "rgba(235, 178, 108, 0.16)"],

                [1.0, "rgba(180, 118, 66, 0.0)"]

            ]);

            fillRotatedHaze(true, mist2Top, mist2Bot, [

                [0.0, "rgba(54, 88, 130, 0.0)"],

                [0.7, "rgba(38, 68, 108, 0.15)"],

                [1.0, "rgba(16, 30, 52, 0.0)"]

            ]);



            drawHillLayer(foreFrontArr, foreFrontSlopeArr, true);



            for (let gx = 40; gx < GW - 4; gx += 6) {

                const u = gx / GW;

                const r = pxRoot.hash01(gx, 773);

                const nearCamp = (u > 0.66 && u < 0.80);

                if (nearCamp && r < 0.72) continue;

                if (u > 0.31 && u < 0.40 && r < 0.52) continue;

                if (r < 0.24) continue;



                const edgeBoost = (u > 0.83 || (u > 0.41 && u < 0.58)) ? 1.28 : 0.90;

                const ph = Math.round((16 + r * 22) * edgeBoost);

                const baseY = Math.round(foreFrontArr[gx] * H) + 8;

                const isNight = isNightPixel(gx * px, baseY - ph * 0.5);



                if (isNight) drawTieredPine(gx * px, baseY, ph, "#0c182a", "#070f1c", "#264062", false);

                else drawTieredPine(gx * px, baseY, ph, "#5c321d", "#3d2013", "#a86936", true);

            }

        }

    }



    // =========================================================================

    // LAYER 5: ROTATING CLOCK-HAND DIVIDER (PURE 144 FPS GPU ROTATION!)

    // =========================================================================

    Item {

        id: dividerClip

        anchors.fill: parent

        anchors.topMargin: pxRoot.beamH - 2

        anchors.bottomMargin: pxRoot.ledgeH

        clip: true

        z: 5



        Canvas {

            id: dividerBeamCanvas

            readonly property int armLen: Math.ceil(Math.hypot(Math.max(pxRoot.pivotX, pxRoot.width - pxRoot.pivotX), Math.max(pxRoot.pivotY, pxRoot.height - pxRoot.pivotY))) + 32

            width: armLen * 2

            height: 28

            x: Math.round(pxRoot.pivotX - width * 0.5)

            y: Math.round(pxRoot.pivotY - (pxRoot.beamH - 2) - height * 0.5)

            rotation: pxRoot.displayDivAngle * 57.2957795

            layer.enabled: true

            renderStrategy: Canvas.Cooperative

            onWidthChanged: requestPaint()

            Component.onCompleted: requestPaint()



            onPaint: {

                if (!visible || width < 64 || height <= 0) return;

                const ctx = getContext("2d");

                if (!ctx) return;

                const W = Math.floor(width);

                const cxBar = Math.floor(W * 0.5);

                const armLen = cxBar;

                const cyBar = 14;

                const barH = 20;

                const halfH = 10;

                ctx.reset();

                ctx.imageSmoothingEnabled = false;

                ctx.save();

                ctx.translate(cxBar, cyBar);



                ctx.fillStyle = "rgba(14, 8, 4, 0.22)";

                ctx.fillRect(-armLen, -halfH - 4, armLen * 2, 2);

                ctx.fillRect(-armLen, halfH + 2, armLen * 2, 2);

                ctx.fillStyle = "rgba(14, 8, 4, 0.44)";

                ctx.fillRect(-armLen, -halfH - 2, armLen * 2, 2);

                ctx.fillRect(-armLen, halfH, armLen * 2, 2);



                ctx.fillStyle = pxRoot.pxOutline;

                ctx.fillRect(-armLen, -halfH, armLen * 2, barH);



                ctx.fillStyle = pxRoot.pxBorderGold;

                ctx.fillRect(-armLen, -halfH + 1, armLen * 2, 3);

                ctx.fillRect(-armLen, halfH - 4, armLen * 2, 3);



                ctx.fillStyle = pxRoot.pxGoldRim;

                ctx.fillRect(-armLen, -halfH + 1, armLen * 2, 1);

                ctx.fillStyle = pxRoot.pxGoldShadow;

                ctx.fillRect(-armLen, -halfH + 3, armLen * 2, 1);

                ctx.fillStyle = "#e0b868";

                ctx.fillRect(-armLen, halfH - 4, armLen * 2, 1);

                ctx.fillStyle = pxRoot.pxGoldShadow;

                ctx.fillRect(-armLen, halfH - 2, armLen * 2, 1);



                const inY = -halfH + 4;

                const inH = barH - 8;

                ctx.fillStyle = pxRoot.pxWoodDark;

                ctx.fillRect(-armLen, inY, armLen * 2, inH);

                ctx.fillStyle = "#221109";

                ctx.fillRect(-armLen, inY, armLen * 2, 1);

                ctx.fillRect(-armLen, inY + inH - 1, armLen * 2, 1);



                const cellW = 16;

                for (let x = -armLen; x < armLen; x += cellW) {

                    for (let s = 0; s < 14; s += 2) {

                        const dx = x + s;

                        const halfOff = Math.round(Math.abs(s - 6));

                        const ty = -5 + halfOff;

                        const by = 3 - halfOff;



                        ctx.fillStyle = "#201008";

                        ctx.fillRect(dx + 1, ty, 2, 2);

                        ctx.fillRect(dx + 1, by, 2, 2);



                        ctx.fillStyle = "#8a5a32";

                        ctx.fillRect(dx, ty, 2, 2);

                        ctx.fillRect(dx, by, 2, 2);



                        ctx.fillStyle = "#b58246";

                        ctx.fillRect(dx, ty, 1, 1);

                    }



                    ctx.fillStyle = pxRoot.pxOutline;

                    ctx.fillRect(x + 5, -2, 4, 4);

                    ctx.fillStyle = pxRoot.pxGoldMid;

                    ctx.fillRect(x + 6, -1, 2, 2);

                    ctx.fillStyle = pxRoot.pxGoldRim;

                    ctx.fillRect(x + 6, -1, 1, 1);

                }



                for (let dist = 84; dist < armLen; dist += 76) {

                    for (let side = -1; side <= 1; side += 2) {

                        const bx = side * dist - 2;

                        ctx.fillStyle = pxRoot.pxOutline;

                        ctx.fillRect(bx, -halfH - 1, 5, barH + 2);

                        ctx.fillStyle = pxRoot.pxBorderGold;

                        ctx.fillRect(bx + 1, -halfH, 3, barH);

                        ctx.fillStyle = pxRoot.pxGoldRim;

                        ctx.fillRect(bx + 1, -halfH, 1, barH - 2);

                    }

                }



                ctx.restore();

            }

        }

    }



    // =========================================================================

    // LAYER 6: EARTHY AUTUMN CLIFF & CALM FLAGSTONE GROUND LEDGE

    // =========================================================================

    Canvas {

        id: groundCanvas

        anchors.fill: parent

        z: 6

        layer.enabled: true

        renderStrategy: Canvas.Cooperative

        onWidthChanged: requestPaint()

        onHeightChanged: requestPaint()

        Component.onCompleted: requestPaint()



        onPaint: {

            if (!visible || width < 100 || height < 100) return;

            const ctx = getContext("2d");

            if (!ctx) return;

            const W = Math.floor(width);

            const H = Math.floor(height);

            ctx.reset();

            ctx.imageSmoothingEnabled = false;



            const ledgeTop = H - pxRoot.ledgeH;

            const cx = pxRoot.pivotX;

            const cy = pxRoot.pivotY;

            const angle = pxRoot.displayDivAngle;

            const dayNx = Math.sin(angle);

            const dayNy = -Math.cos(angle);

            const fireX = campScene.x + 74;

            const dayWarm = Math.max(0.0, Math.min(1.0, (pxRoot.dayCos + 0.65) / 1.45));



            // Warm earthy autumn-umber & slate stone palette (replaces harsh gray-white blobs)

            function cliffRockPalette(tintShift, warmBoost) {

                const bases = ["#5e4a3b", "#524034", "#493930", "#665140"];

                const base = bases[tintShift & 3];

                const w = Math.max(0.0, Math.min(1.0, dayWarm * 0.85 + warmBoost * 0.25));

                return {

                    outline: "#1f140e",

                    rim:  pxRoot.mixHex("#a88c6c", "#d8b482", 0.55 * w),

                    hi:   pxRoot.mixHex("#806852", "#b08b60", 0.48 * w),

                    mid:  pxRoot.mixHex(base, "#7a5e46", 0.30 * w),

                    shd:  pxRoot.mixHex("#362a24", "#453328", 0.30 * w),

                    deep: "#221915"

                };

            }



            // Single continuous monolithic pixel-art stone cliff on the left (flush to x=0, zero gaps!)

            const cliffH = Math.round(H * 0.38);

            const cliffStartY = ledgeTop - cliffH;

            const maxCliffW = Math.round(Math.min(320, W * 0.20));

            const shoulderW = maxCliffW + 96;

            const px = 2;

            const cliffRows = Math.ceil(cliffH / px);

            const edgeCol = new Int32Array(cliffRows);

            const fireWarm = pxRoot.fireLit ? Math.min(0.28, pxRoot.fireIntensity * 0.28) : 0.0;

            const cliffPal = cliffRockPalette(0, 0.24 + fireWarm);

            const cliffPalWarm = cliffRockPalette(1, 0.42 + fireWarm);

            const shelfDecor = [];



            // Precompute smooth continuous rock-slope silhouette tapering naturally into the hills & ledge

            function smoothStep01(edge0, edge1, x) {

                const k = Math.max(0.0, Math.min(1.0, (x - edge0) / Math.max(0.0001, edge1 - edge0)));

                return k * k * (3.0 - 2.0 * k);

            }

            const footProf = shoulderW / Math.max(1, maxCliffW);

            for (let gy = 0; gy < cliffRows; gy++) {

                const t = gy / Math.max(1, cliffRows - 1);

                const baseCurve = 0.22 + 0.72 * Math.pow(t, 0.88);

                const terrace1 = 0.065 * smoothStep01(0.20, 0.34, t);

                const terrace2 = 0.085 * smoothStep01(0.48, 0.62, t);

                const footSpread = Math.max(0.0, footProf - 1.09) * smoothStep01(0.74, 1.00, t);

                const prof = baseCurve + terrace1 + terrace2 + footSpread;



                const crag = (Math.sin(t * 21.0 + 0.7) * 4.5

                            + Math.cos(t * 43.0 + 1.9) * 2.8

                            + Math.sin(t * 85.0) * 1.5) * smoothStep01(0.0, 0.08, t) * (1.0 - smoothStep01(0.88, 1.0, t));

                const wPx = Math.max(24, Math.round(maxCliffW * prof + crag));

                edgeCol[gy] = Math.ceil(wPx / px);

            }



            // Guarantee smooth outward foot merge into the flagstone ledge

            const cliffFootX = edgeCol[cliffRows - 1] * px;



            // Soft contact shadow directly underneath the cliff base

            ctx.fillStyle = "rgba(12, 8, 5, 0.42)";

            ctx.fillRect(0, ledgeTop - 3, cliffFootX + 8, 5);



            // Single scanline pass with horizontal run-length batching

            for (let gy = 0; gy < cliffRows; gy++) {

                const cols = edgeCol[gy];

                const prevCols = gy > 0 ? edgeCol[gy - 1] : 0;

                const nextCols = gy + 1 < cliffRows ? edgeCol[gy + 1] : cols;

                const py = cliffStartY + gy * px;

                const t = gy / Math.max(1, cliffRows - 1);

                const bRow = (gy & 3) << 2;

                let runCol = "";

                let runStart = -1;



                for (let gx = 0; gx < cols; gx++) {

                    const bay = pxRoot.bayer4Norm[bRow | (gx & 3)];

                    const isTopOuter = (gy === 0) || (gx >= prevCols);

                    const isRightOuter = (gx === cols - 1) || (gy + 1 < cliffRows && gx >= nextCols);

                    const onTerraceStep = (gy > 0 && gx >= prevCols);

                    const onTopRim = (gy <= 2) || (gx >= edgeCol[gy - 2] - 1);



                    let col = "";

                    if (isTopOuter || isRightOuter) {

                        col = cliffPal.outline;

                    } else if (onTerraceStep) {

                        col = (gx - prevCols <= 2 || bay < 0.45) ? cliffPalWarm.rim : cliffPalWarm.hi;

                    } else if (onTopRim) {

                        col = bay < 0.58 ? cliffPalWarm.rim : cliffPalWarm.hi;

                    } else {

                        // Continuous monolithic stone planes: sedimentary strata + gentle angular facets + rare cracks

                        const strataWave = Math.sin(gy * 0.24 + Math.sin(gx * 0.055) * 1.4);

                        const facetWave = Math.sin(gx * 0.048 - gy * 0.032 + 0.6) * 0.65

                                        + Math.cos(gx * 0.095 + gy * 0.065) * 0.35;

                        const edgeProx = (cols - 1 - gx) / Math.max(1, cols);

                        const shade = (0.48 - t * 0.30) + (edgeProx < 0.14 ? 0.22 : 0.0) + facetWave * 0.22 + strataWave * 0.09;



                        // Subtle carved vertical/diagonal rock fissures (never closed boulder loops)

                        const crackA = Math.abs((gx + Math.floor(Math.sin(gy * 0.14) * 3)) - Math.round(cols * 0.42)) <= 0

                                    && gy > 18 && gy < cliffRows - 14 && strataWave > -0.35;

                        const crackB = Math.abs((gx - Math.floor(Math.cos(gy * 0.11) * 3)) - Math.round(cols * 0.72)) <= 0

                                    && gy > Math.floor(cliffRows * 0.38) && gy < cliffRows - 22 && strataWave < 0.42;



                        if (crackA || crackB) {

                            col = bay < 0.55 ? cliffPal.deep : cliffPal.shd;

                        } else if (strataWave > 0.86 && shade > 0.18) {

                            col = bay < 0.50 ? cliffPal.hi : cliffPal.mid;

                        } else if (shade > 0.52) {

                            col = bay < 0.38 ? cliffPalWarm.rim : cliffPalWarm.hi;

                        } else if (shade > 0.30) {

                            col = bay < 0.36 ? cliffPal.hi : cliffPal.mid;

                        } else if (shade > 0.12) {

                            col = bay < 0.32 ? cliffPal.shd : cliffPal.mid;

                        } else if (shade > -0.06) {

                            col = bay < 0.34 ? cliffPal.deep : cliffPal.shd;

                        } else {

                            col = cliffPal.deep;

                        }

                    }



                    if (col !== runCol) {

                        if (runCol !== "") {

                            ctx.fillStyle = runCol;

                            ctx.fillRect(runStart * px, py, (gx - runStart) * px, px);

                        }

                        runCol = col;

                        runStart = gx;

                    }

                }

                if (runCol !== "") {

                    ctx.fillStyle = runCol;

                    ctx.fillRect(runStart * px, py, (cols - runStart) * px, px);

                }

            }



            // Natural moss drapes, grass tufts & autumn berries anchored strictly to cliff crest & shelves

            const rCrest = 0;

            const rShelf1 = Math.min(cliffRows - 1, Math.round(cliffRows * 0.28));

            const rShelf2 = Math.min(cliffRows - 1, Math.round(cliffRows * 0.56));

            const rShelf3 = Math.min(cliffRows - 1, Math.round(cliffRows * 0.81));

            shelfDecor.push({ x: 8, y: cliffStartY - 4, kind: "grass" });

            shelfDecor.push({ x: Math.max(12, Math.round(edgeCol[rCrest] * px * 0.45)), y: cliffStartY + 1, kind: "drape" });

            shelfDecor.push({ x: Math.max(16, edgeCol[rShelf1] * px - 30), y: cliffStartY + rShelf1 * px - 2, kind: "drape" });

            shelfDecor.push({ x: Math.max(18, edgeCol[rShelf1] * px - 18), y: cliffStartY + rShelf1 * px - 5, kind: "berry" });

            shelfDecor.push({ x: Math.max(20, edgeCol[rShelf2] * px - 34), y: cliffStartY + rShelf2 * px - 4, kind: "grass" });

            shelfDecor.push({ x: Math.max(24, edgeCol[rShelf2] * px - 56), y: cliffStartY + rShelf2 * px + 1, kind: "drape" });

            shelfDecor.push({ x: Math.max(28, edgeCol[rShelf3] * px - 42), y: cliffStartY + rShelf3 * px, kind: "moss" });

            shelfDecor.push({ x: Math.max(32, edgeCol[rShelf3] * px - 22), y: cliffStartY + rShelf3 * px - 4, kind: "grass" });



            for (let i = 0; i < shelfDecor.length; i++) {

                const d = shelfDecor[i];

                if (d.kind === "drape") pxRoot.drawMossTone(ctx, d.x, d.y, true, i % 2 === 0, "#94be58", "#558036", "#2a461e", 2);

                else if (d.kind === "moss") pxRoot.drawMossTone(ctx, d.x, d.y, false, i % 2 === 1, "#94be58", "#558036", "#2a461e", 2);

                else if (d.kind === "grass") pxRoot.drawGrassTuft(ctx, d.x, d.y, i % 2 === 0, "#9ec65e", "#568236", "#2b461e", 2);

                else if (d.kind === "berry") pxRoot.drawBerries(ctx, d.x, d.y, 2);

            }



            // Clean, calm flagstone masonry ledge (low visual noise behind bottom UI bars)

            ctx.fillStyle = "rgba(10, 6, 4, 0.52)";

            ctx.fillRect(0, ledgeTop - 3, W, 3);

            ctx.fillStyle = "#16100d";

            ctx.fillRect(0, ledgeTop, W, pxRoot.ledgeH);



            function stoneToneAt(centerX, centerY) {

                const signedDay = (centerX - cx) * dayNx + (centerY - cy) * dayNy;

                const warmT = Math.max(0.0, Math.min(1.0, (signedDay + 180.0) / 360.0));

                const fDist = Math.abs(centerX - fireX);

                const fGlow = pxRoot.fireLit ? Math.max(0.0, 1.0 - fDist / 190.0) * pxRoot.fireIntensity : 0.0;

                const fCore = fGlow * fGlow;

                return {

                    warmT: warmT,

                    fireGlow: fGlow,

                    rim:  pxRoot.mixHex(pxRoot.mixHex("#4a586d", "#8d785e", warmT), "#e6a452", fCore * 0.78),

                    hi:   pxRoot.mixHex(pxRoot.mixHex("#364254", "#6b5a47", warmT), "#b87638", fCore * 0.65),

                    mid:  pxRoot.mixHex(pxRoot.mixHex("#263040", "#524538", warmT), "#7d4d2a", fCore * 0.45),

                    shd:  pxRoot.mixHex(pxRoot.mixHex("#19202c", "#382f27", warmT), "#472919", fCore * 0.30),

                    deep: pxRoot.mixHex("#10141d", "#221b17", warmT)

                };

            }



            function drawFlagstoneCourse(y, h, seedBase, darkShift, collectMoss) {

                let x = -((seedBase * 17) % 36);

                let idx = 0;

                while (x < W + 16) {

                    const sw = Math.round(58 + pxRoot.hash01(idx, seedBase) * 44);

                    const sh = h - 2;

                    const col = stoneToneAt(x + sw * 0.5, y + sh * 0.5);

                    const bx = x + 1;

                    const bw = sw - 2;



                    // Mortar & stone body

                    ctx.fillStyle = col.deep;

                    ctx.fillRect(bx, y, bw, sh);

                    ctx.fillStyle = darkShift ? col.shd : col.mid;

                    ctx.fillRect(bx + 2, y + 2, bw - 4, sh - 4);



                    // Top bevel highlight

                    ctx.fillStyle = darkShift ? col.mid : col.rim;

                    ctx.fillRect(bx + 2, y + 1, bw - 4, 2);

                    ctx.fillStyle = darkShift ? col.mid : col.hi;

                    ctx.fillRect(bx + 2, y + 3, bw - 4, Math.max(2, Math.floor(sh * 0.30)));



                    // Bottom bevel shadow

                    ctx.fillStyle = col.shd;

                    ctx.fillRect(bx + 2, y + sh - 3, bw - 4, 2);



                    // Subtle chipped corner & weathered crack

                    ctx.fillStyle = "#16100d";

                    ctx.fillRect(bx, y, 2, 2);

                    ctx.fillRect(bx + bw - 2, y, 2, 2);

                    if (pxRoot.hash01(idx, seedBase + 19) > 0.62 && bw > 54) {

                        const crX = bx + Math.round(bw * (0.30 + pxRoot.hash01(idx, seedBase + 31) * 0.40));

                        ctx.fillStyle = col.deep;

                        ctx.fillRect(crX, y + 3, 2, Math.floor(sh * 0.45));

                    }



                    if (collectMoss) {

                        const cxS = x + sw * 0.5;

                        if (cxS > cliffFootX && Math.abs(cxS - fireX) > 48) {

                            const hr = pxRoot.hash01(idx, 59);

                            if (hr > 0.62) {

                                collectMoss.push({ x: x + 10, y: y + sh - 4, drape: hr > 0.78, col: col });

                            }

                            if (hr < 0.22 && col.warmT > 0.45) {

                                collectMoss.push({ x: x + sw - 22, y: y - 5, grass: true, col: col });

                            }

                        }

                    }



                    x += sw;

                    idx++;

                }

            }



            const ledgeMossSpots = [];

            drawFlagstoneCourse(ledgeTop + 1, 16, 41, false, ledgeMossSpots);

            drawFlagstoneCourse(ledgeTop + 17, 18, 181, false, null);

            drawFlagstoneCourse(ledgeTop + 35, Math.max(14, pxRoot.ledgeH - 35), 311, true, null);



            ctx.fillStyle = "rgba(10, 6, 4, 0.36)";

            ctx.fillRect(Math.round(campScene.x + 26), ledgeTop + 2, 210, 5);



            for (let i = 0; i < ledgeMossSpots.length; i++) {

                const ms = ledgeMossSpots[i];

                const tW = ms.col.warmT;

                const fG = ms.col.fireGlow;

                const mLit  = pxRoot.mixHex(pxRoot.mixHex("#5c8a58", "#9ec458", tW), "#d9b850", fG * 0.55);

                const mMid  = pxRoot.mixHex(pxRoot.mixHex("#365a3c", "#598636", tW), "#8f7d2f", fG * 0.40);

                const mDark = pxRoot.mixHex("#1d3426", "#2c4a1e", tW);

                if (ms.grass) pxRoot.drawGrassTuft(ctx, ms.x, ms.y, i % 2 === 0, mLit, mMid, mDark, 2);

                else pxRoot.drawMossTone(ctx, ms.x, ms.y, ms.drape, i % 2 === 1, mLit, mMid, mDark, 2);

            }

        }

    }



    // =========================================================================

    // LAYER 7: STATIC TOP BEAM & AUTUMN VINES (GPU-CACHED!)

    // =========================================================================

    Canvas {

        id: topFoliageCanvas

        anchors.left: parent.left

        anchors.right: parent.right

        anchors.top: parent.top

        height: Math.max(300, Math.round(pxRoot.height * 0.44))

        z: 7

        layer.enabled: true

        renderStrategy: Canvas.Cooperative

        onWidthChanged: requestPaint()

        onHeightChanged: requestPaint()

        Component.onCompleted: requestPaint()



        onPaint: {

            if (!visible || width < 100 || height < 80) return;

            const ctx = getContext("2d");

            if (!ctx) return;

            const W = Math.floor(width);

            const H = Math.floor(height);

            ctx.reset();

            ctx.imageSmoothingEnabled = false;



            const bh = pxRoot.beamH;

            const cx = Math.floor(W * 0.5);



            ctx.fillStyle = pxRoot.pxOutline;

            ctx.fillRect(0, 0, W, bh);

            ctx.fillStyle = pxRoot.pxWoodMid;

            ctx.fillRect(0, 2, W, 3);

            ctx.fillStyle = pxRoot.pxWoodLight;

            ctx.fillRect(0, 2, W, 1);

            ctx.fillStyle = "#2d160c";

            ctx.fillRect(0, 5, W, bh - 12);



            const pitch = 18;

            for (let gx = -bh; gx < W + bh; gx += pitch) {

                for (let py = 5; py < bh - 7; py += 2) {

                    const off = py - 5;

                    const lx = gx + off;

                    const rx = gx + (bh - 12 - off);

                    ctx.fillStyle = "#1d0d06";

                    if (lx >= 0 && lx < W) ctx.fillRect(lx, py + 1, 2, 2);

                    if (rx >= 0 && rx < W) ctx.fillRect(rx, py + 1, 2, 2);

                    ctx.fillStyle = "#6c4223";

                    if (lx >= 0 && lx < W) ctx.fillRect(lx, py, 2, 2);

                    if (rx >= 0 && rx < W) ctx.fillRect(rx, py, 2, 2);

                    ctx.fillStyle = "#8d5b34";

                    if (lx >= 0 && lx < W) ctx.fillRect(lx, py, 1, 1);

                }

                const studX = gx + Math.floor(pitch * 0.5) - 1;

                if (studX > 24 && studX < W - 24 && Math.abs(studX - cx) > 20) {

                    ctx.fillStyle = pxRoot.pxGoldShadow;

                    ctx.fillRect(studX, 12, 2, 2);

                    ctx.fillStyle = pxRoot.pxGoldLight;

                    ctx.fillRect(studX, 12, 1, 1);

                }

            }



            ctx.fillStyle = pxRoot.pxOutline;

            ctx.fillRect(0, bh - 7, W, 7);

            ctx.fillStyle = pxRoot.pxGoldShadow;

            ctx.fillRect(0, bh - 6, W, 4);

            ctx.fillStyle = pxRoot.pxBorderGold;

            ctx.fillRect(0, bh - 6, W, 3);

            ctx.fillStyle = pxRoot.pxGoldRim;

            ctx.fillRect(0, bh - 6, W, 1);

            ctx.fillStyle = "rgba(255, 240, 186, 0.35)";

            ctx.fillRect(0, bh - 5, Math.floor(W * 0.5), 1);



            ctx.fillStyle = "#fff6cf";

            for (let sx = 16; sx < W - 16; sx += 36) ctx.fillRect(sx, bh - 6, 2, 1);



            const bigStuds = [12, cx - 28, cx + 24, W - 16];

            for (let i = 0; i < bigStuds.length; i++) {

                const bx = bigStuds[i];

                ctx.fillStyle = pxRoot.pxOutline;

                ctx.fillRect(bx - 1, 10, 6, 6);

                ctx.fillStyle = pxRoot.pxBorderGold;

                ctx.fillRect(bx, 11, 4, 4);

                ctx.fillStyle = pxRoot.pxGoldRim;

                ctx.fillRect(bx, 11, 2, 2);

            }



            const tones = ["orange", "red", "gold", "green"];



            function paintLeafSprig(ax, ay, isRight, seed) {

                const dimR = isRight;

                pxRoot.drawStyledLeaf(ctx, ax - 14, ay - 6, 1, tones[(seed + 3) % 4], dimR, isRight, false, 2);

                pxRoot.drawStyledLeaf(ctx, ax + 4,  ay - 4, 2, tones[(seed + 1) % 4], dimR, !isRight, true, 2);

                pxRoot.drawStyledLeaf(ctx, ax - 10, ay - 8, 0, tones[seed % 4], dimR, isRight, false, 2);

                pxRoot.drawStyledLeaf(ctx, ax - 4,  ay + 2, 3, tones[(seed + 2) % 4], dimR, !isRight, false, 2);

            }



            function drawCornerVine(isRight) {

                const dimR = isRight;

                const span = Math.round(Math.min(390, W * 0.27));

                const edgeMaxOff = Math.min(58, Math.round(W * 0.042));



                for (let m = 0; m < 4; m++) {

                    const mx = isRight ? (W - 26 - m * 28) : (6 + m * 28);

                    pxRoot.drawMoss(ctx, mx, bh - 3, 2);

                }



                for (let d = 0; d <= span; d += 2) {

                    const t = d / span;

                    const x = isRight ? (W - 1 - d) : d;

                    const sag = Math.sin(t * Math.PI) * 34 + Math.sin(t * Math.PI * 2.5) * 10 - t * 14;

                    const y = Math.round(bh + 14 + Math.max(-12, sag));

                    const thick = t < 0.55 ? 6 : (t < 0.80 ? 4 : 3);



                    ctx.fillStyle = pxRoot.pxOutline;

                    ctx.fillRect(x - 1, y - Math.floor(thick * 0.5) - 1, 4, thick + 2);

                    ctx.fillStyle = dimR ? "#422818" : "#5e3a20";

                    ctx.fillRect(x, y - Math.floor(thick * 0.5), 3, thick);

                    if (t < 0.72) {

                        ctx.fillStyle = dimR ? "#6e4628" : "#96643a";

                        ctx.fillRect(x, y - Math.floor(thick * 0.5), 2, 1);

                    }

                    if (d === span) {

                        const curlX = isRight ? (x - 8) : (x + 2);

                        ctx.fillStyle = pxRoot.pxOutline;

                        ctx.fillRect(curlX, y - 4, 6, 4);

                        ctx.fillStyle = dimR ? "#476e30" : "#5d8e3e";

                        ctx.fillRect(curlX + 1, y - 3, 4, 2);

                        pxRoot.drawStyledLeaf(ctx, isRight ? (x - 14) : (x + 2), y - 10, 3, "green", dimR, isRight, false, 2);

                    }



                    if (d > 26 && d < span - 16 && (d % 44) === 0) {

                        const tn = Math.floor(d / 44) + (isRight ? 2 : 0);

                        pxRoot.drawStyledLeaf(ctx, x - 12, y - 14, (tn % 2) === 0 ? 0 : 1, tones[tn % 4], dimR, isRight, false, 2);

                        pxRoot.drawStyledLeaf(ctx, x - 4,  y + 2,  (tn % 2) === 0 ? 2 : 3, tones[(tn + 1) % 4], dimR, !isRight, true, 2);

                    }

                    if (d > 38 && d < span * 0.72 && (d % 78) === 38) {

                        pxRoot.drawBerryCluster(ctx, x - 6, y + 3, dimR, 2);

                    }

                }



                const subSpan = Math.round(span * 0.68);

                for (let d = 0; d <= subSpan; d += 2) {

                    const t = d / subSpan;

                    const x = isRight ? (W - 1 - d) : d;

                    const y = Math.round(bh + 6 + Math.sin(t * Math.PI) * 14 + Math.cos(t * Math.PI * 4) * 3);

                    ctx.fillStyle = pxRoot.pxOutline;

                    ctx.fillRect(x, y - 1, 3, 4);

                    ctx.fillStyle = dimR ? "#3e5a28" : "#567d38";

                    ctx.fillRect(x, y, 2, 2);

                }



                const drops = [

                    { off: Math.min(10, Math.round(edgeMaxOff * 0.2)), len: Math.round(H * 0.66) },

                    { off: Math.min(30, Math.round(edgeMaxOff * 0.56)), len: Math.round(H * 0.44) },

                    { off: edgeMaxOff, len: Math.round(H * 0.27) }

                ];

                for (let j = 0; j < drops.length; j++) {

                    const bx = isRight ? (W - drops[j].off) : drops[j].off;

                    const len = drops[j].len;

                    let cxP = bx;

                    for (let py = bh + 2; py < bh + len; py += 4) {

                        cxP = bx + Math.round(Math.sin(py * 0.065 + j * 1.9 + (isRight ? 1.0 : 0.0)) * 5);

                        ctx.fillStyle = pxRoot.pxOutline;

                        ctx.fillRect(cxP - 2, py, 5, 5);

                        ctx.fillStyle = (py % 12 === 0) ? (dimR ? "#3d5e28" : "#547c36") : (dimR ? "#3c2516" : "#5a3a22");

                        ctx.fillRect(cxP - 1, py, 3, 4);

                        if (!dimR) {

                            ctx.fillStyle = "#8a5a32";

                            ctx.fillRect(cxP - 1, py, 1, 2);

                        }



                        if ((py - bh) > 12 && ((py + j * 15) % 24) < 4) {

                            const idx = j + Math.floor(py / 24);

                            const side = (idx % 2) === 0;

                            const lKind = (py > bh + len * 0.68) ? 3 : ((idx % 3 === 0) ? 0 : 1);

                            const lx = side ? (cxP - (lKind === 0 ? 18 : 14)) : (cxP + 2);

                            pxRoot.drawStyledLeaf(ctx, lx, py - 6, lKind, tones[idx % 4], dimR, side, true, 2);

                        }

                    }

                    if (j === 1) pxRoot.drawBerryCluster(ctx, cxP - 6, bh + len - 2, dimR, 2);

                    else pxRoot.drawStyledLeaf(ctx, cxP - 10, bh + len - 4, 2, tones[j % 4], dimR, isRight, true, 2);

                }



                const clusters = [

                    { dx: 18,  dy: 12, s: 0 },

                    { dx: 52,  dy: 10, s: 1 },

                    { dx: 88,  dy: 16, s: 2 },

                    { dx: 22,  dy: 46, s: 3 },

                    { dx: 54,  dy: 40, s: 0 },

                    { dx: 124, dy: 14, s: 1 }

                ];

                for (let k = 0; k < clusters.length; k++) {

                    const cl = clusters[k];

                    const ax = isRight ? (W - cl.dx) : cl.dx;

                    paintLeafSprig(ax, bh + cl.dy, isRight, cl.s + (isRight ? 1 : 0));

                }

                pxRoot.drawBerryCluster(ctx, isRight ? (W - 42) : 30, bh + 32, dimR, 2);

                pxRoot.drawBerryCluster(ctx, isRight ? (W - 96) : 82, bh + 34, dimR, 2);

            }



            drawCornerVine(false);

            drawCornerVine(true);

        }

    }



    // =========================================================================

    // LAYER 8: KNIGHT CAMP (SPLIT STATIC GPU-CACHED + TINY 84x96 FLAME/SMOKE!)

    // =========================================================================

    Item {

        id: campScene

        width: 286

        height: 174

        x: Math.round(Math.max(Math.round(pxRoot.width * 0.53), authCard.x - width - 16))

        anchors.bottom: parent.bottom

        anchors.bottomMargin: pxRoot.ledgeH - 12

        z: 8

        onXChanged: groundCanvas.requestPaint()



        Rectangle {

            id: campGlow

            visible: pxRoot.fireLit && pxRoot.animOk

            x: -10; y: 40

            width: 168; height: 168; radius: 84

            color: pxRoot.pxLanternAmber

            opacity: (0.23 + 0.065 * Math.sin(pxRoot.firePhase * 4.7) + 0.028 * Math.sin(pxRoot.firePhase * 11.3)) * pxRoot.fireIntensity

            scale: 1.0 + 0.035 * Math.sin(pxRoot.firePhase * 6.1)

        }

        Rectangle {

            visible: pxRoot.fireLit

            x: 34; y: 84

            width: 80; height: 80; radius: 40

            color: pxRoot.pxLanternGlow

            opacity: 0.36 * pxRoot.fireIntensity

        }



        Rectangle {

            x: 18; y: 156

            width: 248; height: 10; radius: 5

            color: Qt.rgba(0.05, 0.03, 0.02, 0.54)

        }



        Image {

            x: 120; y: 18

            width: 128; height: 138

            source: pxRoot.knightSource

            visible: pxRoot.knightSource !== ""

            asynchronous: true

            cache: true

            sourceSize: Qt.size(128, 138)

            smooth: false

            mipmap: false

            fillMode: Image.PreserveAspectFit

        }



        // Static part (boulder seat, sword, knight, campfire stones, logs) — GPU-cached!

        // Never repaints on fireFrame ticks (eliminates 98% of typing lag!).

        Canvas {

            id: campStaticCanvas

            anchors.fill: parent

            layer.enabled: true

            renderStrategy: Canvas.Cooperative

            Component.onCompleted: requestPaint()



            onPaint: {

                if (!visible || width <= 0 || height <= 0) return;

                const ctx = getContext("2d");

                if (!ctx) return;

                ctx.reset();

                ctx.imageSmoothingEnabled = false;



                const fi = pxRoot.fireIntensity;

                const lit = pxRoot.fireLit;



                const seatPal = {

                    outline: pxRoot.pxOutline,

                    rim:  lit ? pxRoot.mixHex("#7d736c", "#e6aa62", fi * 0.72) : "#8a7a68",

                    hi:   lit ? pxRoot.mixHex("#635b56", "#bf8248", fi * 0.62) : "#6e6154",

                    mid:  lit ? pxRoot.mixHex("#47403e", "#70513c", fi * 0.40) : "#50453c",

                    shd:  "#322b2b",

                    deep: "#201a1b"

                };

                pxRoot.drawOrganicRock(ctx, 152, 118, 82, 48, 881, seatPal, -0.78, -0.58, 2);

                pxRoot.drawOrganicRock(ctx, 218, 146, 22, 18, 887, seatPal, -0.60, -0.75, 2);

                pxRoot.drawMossTone(ctx, 200, 118, false, true, "#8ab858", "#507c36", "#28441c", 2);



                ctx.save();

                ctx.translate(248, 156);

                ctx.rotate(0.085);

                ctx.fillStyle = pxRoot.pxOutline;

                ctx.fillRect(-6, -86, 12, 86);

                ctx.fillStyle = lit ? "#dce2ec" : "#c8d0dc";

                ctx.fillRect(-4, -84, 4, 82);

                ctx.fillStyle = lit ? "#909cb0" : "#8490a4";

                ctx.fillRect(0, -84, 4, 82);

                ctx.fillStyle = lit ? "#5c687c" : "#566276";

                ctx.fillRect(-1, -78, 2, 66);

                ctx.fillStyle = pxRoot.pxOutline;

                ctx.fillRect(-18, -94, 36, 9);

                ctx.fillStyle = pxRoot.pxBorderGold;

                ctx.fillRect(-16, -92, 32, 5);

                ctx.fillStyle = pxRoot.pxGoldRim;

                ctx.fillRect(-14, -92, 14, 2);

                ctx.fillStyle = pxRoot.pxGoldShadow;

                ctx.fillRect(-16, -88, 32, 1);

                ctx.fillStyle = pxRoot.pxOutline;

                ctx.fillRect(-4, -108, 8, 15);

                ctx.fillStyle = "#5b351e";

                ctx.fillRect(-2, -106, 4, 11);

                ctx.fillStyle = "#8a5632";

                ctx.fillRect(-2, -104, 4, 2);

                ctx.fillRect(-2, -100, 4, 2);

                ctx.fillStyle = pxRoot.pxOutline;

                ctx.fillRect(-6, -115, 12, 8);

                ctx.fillStyle = pxRoot.pxGoldBg;

                ctx.fillRect(-4, -113, 8, 4);

                ctx.fillStyle = pxRoot.pxGoldRim;

                ctx.fillRect(-3, -113, 3, 2);

                ctx.restore();



                if (pxRoot.knightSource === "") {

                    const fireRim = lit ? "#ffd890" : "#f4e2bc";

                    const steelHi = lit ? pxRoot.mixHex("#9aa8bc", "#e8c488", 0.35 + fi * 0.40) : "#c8d0dc";

                    const steelMid = lit ? pxRoot.mixHex("#6d798d", "#9a826c", fi * 0.30) : "#8a94a6";

                    pxRoot.drawSprite(ctx, pxRoot.sprKnightSeated, 118, 28, {

                        "O": pxRoot.pxOutline,

                        "W": fireRim,

                        "H": steelHi,

                        "S": steelMid,

                        "M": "#4a5364",

                        "D": "#262c3a",

                        "V": "#0f0e14",

                        "G": "#e2ad44",

                        "R": "#d64830",

                        "r": "#8e241c",

                        "C": "#6e2822",

                        "c": "#441714",

                        "L": "#5b3a22"

                    }, false, false, 4);

                }



                const fx = 74;

                const fy = 156;

                const ringPal = {

                    outline: pxRoot.pxOutline,

                    rim:  lit ? pxRoot.mixHex("#7c726b", "#eba95e", fi * 0.70) : "#8b7c6b",

                    hi:   lit ? pxRoot.mixHex("#645b56", "#cc8342", fi * 0.58) : "#6d6053",

                    mid:  "#504642",

                    shd:  "#342c2a",

                    deep: "#201918"

                };

                const stones = [

                    { dx: -38, dy: -4, w: 18, h: 12, lx:  0.70, ly: -0.60, s: 701 },

                    { dx: -24, dy:  1, w: 18, h: 12, lx:  0.45, ly: -0.78, s: 709 },

                    { dx:  -9, dy:  3, w: 20, h: 13, lx:  0.00, ly: -0.92, s: 719 },

                    { dx:   8, dy:  1, w: 18, h: 12, lx: -0.45, ly: -0.78, s: 727 },

                    { dx:  22, dy: -3, w: 18, h: 12, lx: -0.70, ly: -0.60, s: 733 },

                    { dx: -18, dy: -10, w: 14, h: 10, lx: 0.35, ly: -0.82, s: 743 }

                ];

                for (let i = 0; i < stones.length; i++) {

                    const st = stones[i];

                    pxRoot.drawOrganicRock(ctx, fx + st.dx, fy + st.dy, st.w, st.h, st.s, ringPal, st.lx, st.ly, 2);

                }



                // Logs (charred gray-brown when extinguished by daylight)

                ctx.fillStyle = pxRoot.pxOutline;

                ctx.fillRect(fx - 26, fy - 10, 52, 10);

                ctx.fillStyle = lit ? "#5b351e" : "#3b2c26";

                ctx.fillRect(fx - 24, fy - 8, 48, 6);

                ctx.fillStyle = lit ? "#8c522c" : "#564842";

                ctx.fillRect(fx - 18, fy - 8, 16, 2);

            }

        }



        // Dynamic tiny 84x96px layer: ONLY flame/sparks (night) or animated rising smoke (day)!

        Canvas {

            id: campFireCanvas

            x: 32

            y: 66

            width: 84

            height: 96

            renderStrategy: Canvas.Cooperative

            Component.onCompleted: requestPaint()



            onPaint: {

                if (!visible || width <= 0 || height <= 0) return;

                const ctx = getContext("2d");

                if (!ctx) return;

                ctx.reset();

                ctx.imageSmoothingEnabled = false;



                const fx = 42;

                const fy = 90;

                const f = pxRoot.fireFrame;

                const fi = pxRoot.fireIntensity;



                if (pxRoot.fireLit) {

                    const f4 = f % 4;

                    const lean = (f4 === 1 ? 3 : (f4 === 3 ? -3 : 0));



                    ctx.fillStyle = "#a82418";

                    ctx.fillRect(fx - 16, fy - 10, 32, 4);

                    ctx.fillStyle = "#f27824";

                    ctx.fillRect(fx - 10, fy - 10, 20, 3);



                    if (fi > 0.36) {

                        const tipH = 42 + (f4 % 2) * 8;

                        ctx.fillStyle = "#d93e1e";

                        ctx.fillRect(fx - 20, fy - 24, 40, 16);

                        ctx.fillRect(fx - 15 + lean, fy - 36, 30, 14);

                        ctx.fillRect(fx - 9 + lean, fy - 46, 18, 12);

                        ctx.fillRect(fx - 4 + lean, fy - tipH - 8, 8, 12);

                        ctx.fillRect(fx - 22 + (f4 % 2) * 2, fy - 30, 6, 8);

                        ctx.fillRect(fx + 16 - (f4 % 2) * 2, fy - 28, 6, 8);



                        ctx.fillStyle = "#f79428";

                        ctx.fillRect(fx - 14, fy - 21, 28, 13);

                        ctx.fillRect(fx - 9 + lean, fy - 32, 18, 13);

                        ctx.fillRect(fx - 4 + lean, fy - 40, 8, 10);



                        ctx.fillStyle = "#fff1a0";

                        ctx.fillRect(fx - 8, fy - 17, 16, 9);

                        ctx.fillRect(fx - 5, fy - 23, 10, 7);

                        ctx.fillStyle = "#ffffff";

                        ctx.fillRect(fx - 3, fy - 16, 6, 5);



                        ctx.fillStyle = "#ffe07a";

                        ctx.fillRect(fx - 11 + (f4 * 3) % 9, fy - 52 - f4 * 4, 2, 2);

                        ctx.fillRect(fx + 8 - (f4 * 2) % 7, fy - 62 + f4 * 3, 2, 2);

                        ctx.fillRect(fx + lean, fy - 68 - (f4 % 2) * 5, 2, 2);

                    } else {

                        ctx.fillStyle = "#c94222";

                        ctx.fillRect(fx - 12, fy - 16, 24, 8);

                        ctx.fillStyle = "#f2942c";

                        ctx.fillRect(fx - 7 + lean, fy - 22, 14, 9);

                        ctx.fillStyle = "#fff09c";

                        ctx.fillRect(fx - 4, fy - 16, 8, 5);

                    }

                } else {

                    // Extinguished campfire: ash bed + gently rising animated smoke wisps

                    ctx.fillStyle = "#5c575c";

                    ctx.fillRect(fx - 16, fy - 11, 32, 4);

                    ctx.fillStyle = "#8a858a";

                    ctx.fillRect(fx - 10, fy - 11, 18, 2);

                    // Faint cooling ember dot

                    if ((f % 3) !== 0) {

                        ctx.fillStyle = "#b84a28";

                        ctx.fillRect(fx - 4, fy - 10, 4, 2);

                    }



                    // 5 rising pixel smoke puffs cycling smoothly

                    for (let p = 0; p < 5; p++) {

                        const phase = ((p * 1.2 + f) % 6) / 6.0; // 0..1 bottom->top

                        const py = Math.round(fy - 16 - phase * 62);

                        const drift = Math.round(Math.sin(phase * Math.PI * 2.0 + p * 1.4) * (4 + phase * 6) + phase * 4);

                        const pxX = fx + drift;

                        const sz = phase < 0.35 ? 6 : (phase < 0.72 ? 8 : 6);

                        const alpha = Math.max(0.06, (1.0 - phase) * 0.42);



                        ctx.fillStyle = "rgba(218, 222, 232, " + alpha.toFixed(2) + ")";

                        ctx.fillRect(pxX - Math.floor(sz * 0.5), py, sz, sz - 2);

                        ctx.fillRect(pxX - Math.floor(sz * 0.5) + 2, py - 2, Math.max(2, sz - 4), sz + 2);

                        if (phase < 0.55) {

                            ctx.fillStyle = "rgba(244, 246, 252, " + (alpha * 0.65).toFixed(2) + ")";

                            ctx.fillRect(pxX - 1, py, 2, 2);

                        }

                    }

                }

            }

        }

        // 144 FPS pure-GPU rising campfire embers (zero Canvas repaints, zero allocations)

        Repeater {

            model: pxRoot.emberSeeds

            delegate: Rectangle {

                id: emberSpark

                required property var modelData

                visible: pxRoot.fireLit && pxRoot.animOk && !pxRoot.isSuccess

                width: modelData.sz

                height: modelData.sz

                color: modelData.col

                readonly property real t: (pxRoot.firePhase * modelData.spd + modelData.phase) % 1.0

                opacity: t < 0.15 ? (t / 0.15) * 0.92 : Math.max(0.0, (1.0 - t) * 0.92)

                transform: Translate {

                    x: emberSpark.modelData.x0 + Math.sin(emberSpark.t * 6.283185 + emberSpark.modelData.phase * 9.0) * 6.0 + emberSpark.t * emberSpark.modelData.drift

                    y: 126.0 - emberSpark.t * 62.0

                }

            }

        }



    }



    // =========================================================================

    // LAYER 10: CENTER CLOCK PLAQUE & DATE RIBBON

    // =========================================================================

    Column {

        id: centerClock

        anchors.horizontalCenter: parent.horizontalCenter

        y: Math.max(92, Math.round(pxRoot.height * 0.21))

        spacing: 8

        z: 10

        opacity: pxRoot.isSuccess ? 0.0 : (pxRoot.animOk && pxRoot.lock ? (Number(pxRoot.lock.uiAlpha) || 1.0) : 1.0)



        transform: Translate { x: pxRoot.lock ? (Number(pxRoot.lock.glitchSplitX) || 0) : 0 }



        Item {

            id: plaqueWrap

            anchors.horizontalCenter: parent.horizontalCenter

            width: 396

            height: 102



            Canvas {

                id: plaqueCanvas

                anchors.centerIn: parent

                width: 448

                height: 146

                layer.enabled: true

                renderStrategy: Canvas.Cooperative

                Component.onCompleted: requestPaint()

                onPaint: {

                    if (!visible || width <= 0 || height <= 0) return;

                    const ctx = getContext("2d");

                    if (!ctx) return;

                    ctx.reset();

                    ctx.imageSmoothingEnabled = false;



                    const fx = 26;

                    const fy = 22;

                    const fw = 396;

                    const fh = 102;



                    pxRoot.drawWoodPlaqueAt(ctx, fx, fy, fw, fh);



                    pxRoot.drawMossTone(ctx, fx + 26, fy - 4, false, false, "#9cc85e", "#5b8a3a", "#2e4e20", 2);

                    pxRoot.drawStyledLeaf(ctx, fx - 12, fy - 4, 1, "gold", false, false, false, 2);

                    pxRoot.drawStyledLeaf(ctx, fx - 8, fy - 14, 0, "orange", false, false, false, 2);

                    pxRoot.drawStyledLeaf(ctx, fx + 14, fy - 8, 3, "green", false, true, false, 2);

                    pxRoot.drawBerryCluster(ctx, fx - 4, fy + 10, false, 2);



                    pxRoot.drawMossTone(ctx, fx + fw - 48, fy - 4, false, true, "#6b9952", "#3f6a34", "#223c1e", 2);

                    pxRoot.drawStyledLeaf(ctx, fx + fw - 12, fy - 4, 1, "red", true, true, false, 2);

                    pxRoot.drawStyledLeaf(ctx, fx + fw - 22, fy - 14, 0, "gold", true, true, false, 2);

                    pxRoot.drawStyledLeaf(ctx, fx + fw - 34, fy - 6, 3, "orange", true, false, true, 2);

                    pxRoot.drawBerryCluster(ctx, fx + fw - 12, fy + 12, true, 2);



                    pxRoot.drawStyledLeaf(ctx, fx - 10, fy + fh - 16, 2, "gold", false, false, true, 2);

                    pxRoot.drawStyledLeaf(ctx, fx + 8, fy + fh - 7, 3, "green", false, true, true, 2);

                    pxRoot.drawMossTone(ctx, fx + 26, fy + fh - 6, false, false, "#8eb854", "#507c34", "#28441e", 2);



                    pxRoot.drawStyledLeaf(ctx, fx + fw - 14, fy + fh - 16, 2, "red", true, true, true, 2);

                    pxRoot.drawStyledLeaf(ctx, fx + fw - 26, fy + fh - 7, 3, "gold", true, false, true, 2);

                    pxRoot.drawBerries(ctx, fx + fw - 2, fy + fh - 22, 2);

                }

            }



            Row {

                anchors.centerIn: parent

                spacing: 14



                Canvas {

                    id: pixelClockCanvas

                    anchors.verticalCenter: parent.verticalCenter

                    width: 206

                    height: 62

                    layer.enabled: true

                    renderStrategy: Canvas.Cooperative

                    Component.onCompleted: requestPaint()

                    onPaint: {

                        if (!visible || width <= 0 || height <= 0) return;

                        const ctx = getContext("2d");

                        if (!ctx) return;

                        ctx.reset();

                        ctx.imageSmoothingEnabled = false;

                        const text = pxRoot.hhStr + ":" + pxRoot.mmStr;

                        const xs = [0, 48, 81, 114, 162];

                        const sc = 8;

                        for (let i = 0; i < text.length; i++) {

                            const ch = text.charAt(i);

                            const glyph = pxRoot.digitFont5x7[ch];

                            if (!glyph) continue;

                            if (ch === ":" && !pxRoot.colonOn) continue;

                            const gx = xs[i];

                            ctx.fillStyle = "rgba(255, 198, 92, 0.14)";

                            for (let r = 0; r < 7; r++)

                                for (let c = 0; c < 5; c++)

                                    if (glyph[r].charAt(c) === "1")

                                        ctx.fillRect(gx + c * sc - 1, 1 + r * sc, sc + 2, sc + 2);

                            ctx.fillStyle = "#120804";

                            for (let r = 0; r < 7; r++)

                                for (let c = 0; c < 5; c++)

                                    if (glyph[r].charAt(c) === "1")

                                        ctx.fillRect(gx + c * sc + 3, 2 + r * sc + 3, sc, sc);

                            for (let r = 0; r < 7; r++) {

                                ctx.fillStyle = r <= 1 ? "#fff9e4" : (r <= 3 ? "#f8e09e" : (r <= 5 ? "#e2aa4a" : "#b87a24"));

                                for (let c = 0; c < 5; c++) {

                                    if (glyph[r].charAt(c) === "1") {

                                        const pxX = gx + c * sc;

                                        const pxY = 2 + r * sc;

                                        ctx.fillRect(pxX, pxY, sc - 1, sc - 1);

                                        if (r === 0) {

                                            ctx.fillStyle = "#ffffff";

                                            ctx.fillRect(pxX, pxY, sc - 2, 1);

                                            ctx.fillStyle = "#fff9e4";

                                        }

                                    }

                                }

                            }

                        }

                    }

                }



                Column {

                    anchors.bottom: pixelClockCanvas.bottom

                    anchors.bottomMargin: 2

                    spacing: 5



                    Canvas {

                        id: phaseIconCanvas

                        anchors.horizontalCenter: parent.horizontalCenter

                        width: 22

                        height: 22

                        layer.enabled: true

                        renderStrategy: Canvas.Cooperative

                        Component.onCompleted: requestPaint()

                        onPaint: {

                            if (!visible || width <= 0 || height <= 0) return;

                            const ctx = getContext("2d");

                            if (!ctx) return;

                            ctx.reset();

                            ctx.imageSmoothingEnabled = false;

                            const lbl = pxRoot.phaseLabel;

                            if (lbl === "Daylight") {

                                ctx.fillStyle = "#e0982c";

                                ctx.fillRect(10, 1, 2, 3); ctx.fillRect(10, 18, 2, 3);

                                ctx.fillRect(1, 10, 3, 2); ctx.fillRect(18, 10, 3, 2);

                                ctx.fillRect(4, 4, 2, 2); ctx.fillRect(16, 4, 2, 2);

                                ctx.fillRect(4, 16, 2, 2); ctx.fillRect(16, 16, 2, 2);

                                ctx.fillStyle = "#1e1009";

                                ctx.fillRect(6, 5, 10, 12); ctx.fillRect(5, 6, 12, 10);

                                ctx.fillStyle = "#ffd85a";

                                ctx.fillRect(7, 6, 8, 10); ctx.fillRect(6, 7, 10, 8);

                                ctx.fillStyle = "#fff8dc";

                                ctx.fillRect(8, 8, 5, 5);

                            } else if (lbl === "Dawn" || lbl === "Golden Hour") {

                                const topC = lbl === "Dawn" ? "#ffd27a" : "#ffac4c";

                                const lowC = lbl === "Dawn" ? "#e87e3c" : "#d95626";

                                ctx.fillStyle = "#ffcb6e";

                                ctx.fillRect(10, 3, 2, 3); ctx.fillRect(4, 6, 2, 2); ctx.fillRect(16, 6, 2, 2);

                                ctx.fillStyle = "#1e1009"; ctx.fillRect(5, 8, 12, 7);

                                ctx.fillStyle = topC; ctx.fillRect(7, 9, 8, 3);

                                ctx.fillStyle = lowC; ctx.fillRect(6, 12, 10, 3);

                                ctx.fillStyle = "#fff6cc"; ctx.fillRect(8, 10, 4, 2);

                                ctx.fillStyle = pxRoot.pxBorderGold; ctx.fillRect(2, 15, 18, 2);

                                ctx.fillStyle = "#6c4124"; ctx.fillRect(5, 18, 12, 1);

                            } else if (lbl === "Full Moon") {

                                ctx.fillStyle = "#1e1009"; ctx.fillRect(6, 4, 10, 14); ctx.fillRect(4, 6, 14, 10);

                                ctx.fillStyle = "#c8d4e6"; ctx.fillRect(6, 5, 10, 12); ctx.fillRect(5, 6, 12, 10);

                                ctx.fillStyle = "#fffbe6"; ctx.fillRect(6, 6, 8, 8);

                                ctx.fillStyle = "#96a8c0"; ctx.fillRect(12, 8, 3, 3); ctx.fillRect(8, 12, 2, 2);

                                ctx.fillStyle = "#dce8fa"; ctx.fillRect(2, 4, 2, 2); ctx.fillRect(18, 14, 2, 2);

                            } else {

                                ctx.fillStyle = "#1e1009"; ctx.fillRect(7, 3, 8, 16); ctx.fillRect(5, 5, 6, 12);

                                ctx.fillStyle = "#a8c0e0"; ctx.fillRect(8, 4, 6, 14); ctx.fillRect(6, 6, 4, 10);

                                ctx.fillStyle = "#f4f2da"; ctx.fillRect(8, 5, 4, 12); ctx.fillRect(7, 6, 2, 8);

                                ctx.fillStyle = "#241309"; ctx.fillRect(11, 6, 5, 10); ctx.fillRect(12, 5, 4, 12);

                                ctx.fillStyle = "#fff3c8"; ctx.fillRect(16, 4, 2, 2); ctx.fillRect(18, 8, 1, 1);

                            }

                        }

                    }



                    Item {

                        width: 48

                        height: 30



                        Canvas {

                            anchors.fill: parent

                            layer.enabled: true

                            renderStrategy: Canvas.Cooperative

                            Component.onCompleted: requestPaint()

                            onPaint: {

                                if (!visible || width <= 0 || height <= 0) return;

                                const ctx = getContext("2d");

                                if (!ctx) return;

                                ctx.reset();

                                ctx.imageSmoothingEnabled = false;

                                const w = Math.floor(width);

                                const h = Math.floor(height);

                                ctx.fillStyle = pxRoot.pxOutline;

                                ctx.fillRect(1, 0, w - 2, h); ctx.fillRect(0, 1, w, h - 2);

                                ctx.fillStyle = pxRoot.pxBorderGold;

                                ctx.fillRect(1, 1, w - 2, 2); ctx.fillRect(1, 1, 2, h - 2);

                                ctx.fillStyle = pxRoot.pxGoldRim;

                                ctx.fillRect(2, 1, w - 4, 1);

                                ctx.fillStyle = pxRoot.pxGoldShadow;

                                ctx.fillRect(1, h - 3, w - 2, 2); ctx.fillRect(w - 3, 1, 2, h - 2);

                                ctx.fillStyle = "#190d07";

                                ctx.fillRect(3, 3, w - 6, h - 6);

                                ctx.fillStyle = "rgba(0, 0, 0, 0.45)";

                                ctx.fillRect(3, 3, w - 6, 2);

                                ctx.fillStyle = "#5c3720";

                                ctx.fillRect(3, h - 4, w - 6, 1);

                                ctx.fillStyle = pxRoot.pxGoldRim;

                                ctx.fillRect(2, 2, 1, 1); ctx.fillRect(w - 3, 2, 1, 1);

                                ctx.fillRect(2, h - 3, 1, 1); ctx.fillRect(w - 3, h - 3, 1, 1);

                            }

                        }



                        Text {

                            anchors.fill: parent

                            horizontalAlignment: Text.AlignHCenter

                            verticalAlignment: Text.AlignVCenter

                            text: ":" + pxRoot.ssStr

                            textFormat: Text.PlainText

                            renderType: Text.QtRendering

                            font.family: pxRoot.monoFont

                            font.pixelSize: pxRoot.safeFs(12)

                            font.bold: true

                            color: pxRoot.pxGoldLight

                        }

                    }

                }

            }

        }



        Item {

            id: dateRibbonWrap

            anchors.horizontalCenter: parent.horizontalCenter

            width: Math.round(dateRibbonRow.implicitWidth + 72)

            height: 30



            Canvas {

                id: dateRibbonCanvas

                anchors.fill: parent

                layer.enabled: true

                renderStrategy: Canvas.Cooperative

                onWidthChanged: requestPaint()

                Component.onCompleted: requestPaint()

                onPaint: {

                    if (!visible || width < 80 || height < 20) return;

                    const ctx = getContext("2d");

                    if (!ctx) return;

                    ctx.reset();

                    ctx.imageSmoothingEnabled = false;

                    const W = Math.floor(width);

                    const H = Math.floor(height);



                    const tailW = 24;

                    const ty = 5;

                    const th = H - 7;

                    for (let side = 0; side < 2; side++) {

                        const isR = side === 1;

                        ctx.fillStyle = "rgba(12, 6, 3, 0.36)";

                        ctx.fillRect(isR ? W - tailW : 2, ty + 3, tailW - 2, th);

                        for (let ry = 0; ry < th; ry++) {

                            const distMid = Math.abs(ry - (th - 1) * 0.5);

                            const cut = Math.max(0, Math.round(7 - distMid * 0.92));

                            const sx = isR ? (W - tailW) : cut;

                            const sw = tailW - cut;

                            ctx.fillStyle = "#1c0a09";

                            ctx.fillRect(sx, ty + ry, sw, 1);

                            if (ry >= 1 && ry < th - 1) {

                                let col = "#87202c";

                                if (ry === 1) col = "#c94a56";

                                else if (ry === 2) col = "#a6313e";

                                else if (ry === th - 2) col = "#4e1118";

                                ctx.fillStyle = col;

                                const ix = isR ? sx : (sx + 2);

                                const iw = Math.max(1, sw - 2);

                                ctx.fillRect(ix, ty + ry, iw, 1);

                                if (ry === 3 || ry === th - 3) {

                                    ctx.fillStyle = "#c9963c";

                                    ctx.fillRect(ix + (isR ? 0 : 2), ty + ry, Math.max(1, iw - 2), 1);

                                }

                            }

                        }

                        const fx = isR ? (W - tailW - 2) : tailW - 6;

                        ctx.fillStyle = "#2b0d10";

                        ctx.fillRect(fx, H - 7, 8, 5);

                    }



                    const bx = 16;

                    const bw = W - 32;

                    const bh = H - 4;

                    ctx.fillStyle = "rgba(12, 6, 3, 0.45)";

                    ctx.fillRect(bx + 3, 3, bw - 2, bh);

                    ctx.fillStyle = pxRoot.pxOutline;

                    ctx.fillRect(bx + 2, 0, bw - 4, bh);

                    ctx.fillRect(bx, 2, bw, bh - 4);

                    ctx.fillStyle = "#2a160c";

                    ctx.fillRect(bx + 2, 2, bw - 4, bh - 4);

                    ctx.fillStyle = "rgba(255, 232, 180, 0.05)";

                    ctx.fillRect(bx + 3, 3, bw - 6, Math.floor((bh - 6) * 0.45));

                    ctx.fillStyle = pxRoot.pxBorderGold;

                    ctx.fillRect(bx + 2, 1, bw - 4, 2);

                    ctx.fillRect(bx + 1, 2, 2, bh - 4);

                    ctx.fillStyle = pxRoot.pxGoldRim;

                    ctx.fillRect(bx + 4, 1, bw - 8, 1);

                    ctx.fillStyle = pxRoot.pxGoldShadow;

                    ctx.fillRect(bx + 2, bh - 3, bw - 4, 2);

                    ctx.fillRect(bx + bw - 3, 2, 2, bh - 4);



                    for (let dx = bx + 6; dx < bx + bw - 6; dx += 4) {

                        ctx.fillStyle = "rgba(204, 152, 60, 0.32)";

                        ctx.fillRect(dx, 5, 2, 1);

                        ctx.fillRect(dx, bh - 6, 2, 1);

                    }



                    const rivets = [bx + 7, bx + bw - 11];

                    for (let i = 0; i < rivets.length; i++) {

                        ctx.fillStyle = pxRoot.pxOutline;

                        ctx.fillRect(rivets[i], 11, 4, 4);

                        ctx.fillStyle = pxRoot.pxGoldBg;

                        ctx.fillRect(rivets[i] + 1, 12, 2, 2);

                        ctx.fillStyle = pxRoot.pxGoldRim;

                        ctx.fillRect(rivets[i] + 1, 12, 1, 1);

                    }

                }

            }



            Row {

                id: dateRibbonRow

                anchors.centerIn: parent

                anchors.verticalCenterOffset: -2

                spacing: 7



                Rectangle {

                    anchors.verticalCenter: parent.verticalCenter

                    width: 6

                    height: 6

                    color: pxRoot.pxOutline

                    Rectangle {

                        anchors.fill: parent

                        anchors.margins: 1

                        color: pxRoot.phaseAccent

                    }

                    Rectangle { x: 1; y: 1; width: 1; height: 1; color: "#ffffff" }

                }



                Text {

                    id: dateRibbonTxt

                    anchors.verticalCenter: parent.verticalCenter

                    text: pxRoot.dateRibbonText

                    textFormat: Text.PlainText

                    renderType: Text.QtRendering

                    font.family: pxRoot.monoFont

                    font.pixelSize: pxRoot.safeFs(10)

                    font.bold: true

                    color: pxRoot.pxParchmentLight

                }

            }

        }



        Rectangle {

            visible: Boolean(pxRoot.lock && pxRoot.lock.mediaActive && pxRoot.lock.mediaTitle && pxRoot.lock.mediaTitle !== "")

            anchors.horizontalCenter: parent.horizontalCenter

            width: 336

            height: 26

            radius: 3

            color: Qt.rgba(0.08, 0.055, 0.05, 0.78)

            border.width: 1

            border.color: pxRoot.cGoldLine68



            Rectangle {

                anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top

                anchors.leftMargin: 4; anchors.rightMargin: 4; anchors.topMargin: 1

                height: 1

                color: Qt.rgba(1.0, 0.94, 0.78, 0.16)

            }

            Rectangle { x: 3; y: 3; width: 3; height: 1; color: pxRoot.pxGoldLight; opacity: 0.55 }

            Rectangle { x: 3; y: 3; width: 1; height: 3; color: pxRoot.pxGoldLight; opacity: 0.55 }

            Rectangle { x: parent.width - 6; y: 3; width: 3; height: 1; color: pxRoot.pxGoldLight; opacity: 0.55 }

            Rectangle { x: parent.width - 4; y: 3; width: 1; height: 3; color: pxRoot.pxGoldLight; opacity: 0.55 }

            Rectangle { x: 3; y: parent.height - 4; width: 3; height: 1; color: pxRoot.pxGoldLight; opacity: 0.45 }

            Rectangle { x: 3; y: parent.height - 6; width: 1; height: 3; color: pxRoot.pxGoldLight; opacity: 0.45 }

            Rectangle { x: parent.width - 6; y: parent.height - 4; width: 3; height: 1; color: pxRoot.pxGoldLight; opacity: 0.45 }

            Rectangle { x: parent.width - 4; y: parent.height - 6; width: 1; height: 3; color: pxRoot.pxGoldLight; opacity: 0.45 }



            RowLayout {

                anchors.fill: parent

                anchors.leftMargin: 10

                anchors.rightMargin: 10

                spacing: 8



                Text {

                    text: (pxRoot.lock && pxRoot.lock.mediaPlaying) ? "\u25b6" : "\u275a\u275a"

                    textFormat: Text.PlainText

                    renderType: Text.QtRendering

                    color: pxRoot.pxGoldLight

                    font.family: pxRoot.monoFont

                    font.pixelSize: pxRoot.safeFs(10)

                }

                Rectangle {

                    Layout.preferredWidth: 1

                    Layout.preferredHeight: 12

                    color: pxRoot.cGoldLine45

                }

                Text {

                    Layout.fillWidth: true

                    text: (pxRoot.lock && pxRoot.lock.mediaArtist ? (pxRoot.lock.mediaArtist + " \u2014 ") : "")

                        + (pxRoot.lock && pxRoot.lock.mediaTitle ? pxRoot.lock.mediaTitle : "")

                    textFormat: Text.PlainText

                    renderType: Text.QtRendering

                    color: pxRoot.pxParchmentLight

                    font.family: pxRoot.monoFont

                    font.pixelSize: pxRoot.safeFs(10)

                    elide: Text.ElideRight

                }

            }

        }

    }



    // =========================================================================

    // LAYER 11–12: AUTH CARD (ZERO-LAG GPU INPUT & CRYSTAL RENDERING)

    // =========================================================================

    Rectangle {

        anchors.fill: authCard

        z: 11

        radius: 6

        color: Qt.rgba(0.02, 0.01, 0.01, 0.50)

        opacity: authCard.opacity

        scale: authCard.scale

        transform: Translate { x: shakeTx.x + 3; y: 4 }

    }



    Rectangle {

        id: authCard

        anchors.right: parent.right

        anchors.bottom: parent.bottom

        anchors.rightMargin: 22

        anchors.bottomMargin: 18

        width: 348

        height: 98

        z: 12

        radius: 5

        color: Qt.rgba(0.075, 0.052, 0.052, 0.80)

        border.width: 1

        border.color: pxRoot.isError ? pxRoot.pxCrimsonLight

                    : (pxRoot.isSuccess ? pxRoot.pxEmerald : pxRoot.cGoldLine78)

        opacity: pxRoot.isSuccess ? 0.0 : (pxRoot.animOk && pxRoot.lock ? (Number(pxRoot.lock.uiAlpha) || 1.0) : 1.0)

        scale: pxRoot.isSuccess ? 0.90 : cardPopScale



        property real cardPopScale: pxRoot.animOk ? 0.84 : 1.0

        layer.enabled: cardPopAnim.running

        layer.smooth: true

        Component.onCompleted: {

            if (pxRoot.animOk) cardPopAnim.start();

        }



        NumberAnimation {

            id: cardPopAnim

            target: authCard

            property: "cardPopScale"

            from: 0.84

            to: 1.0

            duration: 320

            easing.type: Easing.OutBack

            easing.overshoot: 1.25

        }



        Behavior on scale {

            enabled: pxRoot.animOk

            NumberAnimation { duration: 200; easing.type: Easing.OutBack }

        }



        readonly property color cornerTint: pxRoot.isError ? pxRoot.pxCrimsonLight

                                          : (pxRoot.isSuccess ? pxRoot.pxEmerald : pxRoot.pxGoldLight)



        transform: Translate { id: shakeTx; x: pxRoot.lock ? (Number(pxRoot.lock.glitchSplitX) || 0) : 0 }

        SequentialAnimation {

            id: shakeAnim

            NumberAnimation { target: shakeTx; property: "x"; to: -8; duration: 45 }

            NumberAnimation { target: shakeTx; property: "x"; to:  8; duration: 50 }

            NumberAnimation { target: shakeTx; property: "x"; to: -5; duration: 45 }

            NumberAnimation { target: shakeTx; property: "x"; to:  0; duration: 45 }

        }



        Rectangle {

            anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top

            anchors.leftMargin: 6; anchors.rightMargin: 6; anchors.topMargin: 1

            height: 1

            color: Qt.rgba(1.0, 0.94, 0.78, 0.22)

        }

        Rectangle {

            anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom

            anchors.leftMargin: 6; anchors.rightMargin: 6; anchors.bottomMargin: 1

            height: 1

            color: Qt.rgba(0.0, 0.0, 0.0, 0.45)

        }



        Rectangle { x: 4; y: 4; width: 6; height: 1; color: authCard.cornerTint; opacity: 0.75 }

        Rectangle { x: 4; y: 4; width: 1; height: 6; color: authCard.cornerTint; opacity: 0.75 }

        Rectangle { x: 6; y: 6; width: 1; height: 1; color: pxRoot.pxGoldRim; opacity: 0.65 }

        Rectangle { x: parent.width - 10; y: 4; width: 6; height: 1; color: authCard.cornerTint; opacity: 0.75 }

        Rectangle { x: parent.width - 5; y: 4; width: 1; height: 6; color: authCard.cornerTint; opacity: 0.75 }

        Rectangle { x: parent.width - 7; y: 6; width: 1; height: 1; color: pxRoot.pxGoldRim; opacity: 0.65 }

        Rectangle { x: 4; y: parent.height - 5; width: 6; height: 1; color: authCard.cornerTint; opacity: 0.65 }

        Rectangle { x: 4; y: parent.height - 10; width: 1; height: 6; color: authCard.cornerTint; opacity: 0.65 }

        Rectangle { x: 6; y: parent.height - 7; width: 1; height: 1; color: pxRoot.pxGoldRim; opacity: 0.55 }

        Rectangle { x: parent.width - 10; y: parent.height - 5; width: 6; height: 1; color: authCard.cornerTint; opacity: 0.65 }

        Rectangle { x: parent.width - 5; y: parent.height - 10; width: 1; height: 6; color: authCard.cornerTint; opacity: 0.65 }

        Rectangle { x: parent.width - 7; y: parent.height - 7; width: 1; height: 1; color: pxRoot.pxGoldRim; opacity: 0.55 }



        ColumnLayout {

            anchors.fill: parent

            anchors.margins: 10

            spacing: 5



            RowLayout {

                Layout.fillWidth: true

                spacing: 6



                Canvas {

                    id: pxLockCanvas

                    Layout.preferredWidth: 11

                    Layout.preferredHeight: 13

                    layer.enabled: true

                    renderStrategy: Canvas.Cooperative

                    Component.onCompleted: requestPaint()

                    onPaint: {

                        if (!visible || width <= 0 || height <= 0) return;

                        const ctx = getContext("2d");

                        if (!ctx) return;

                        ctx.reset();

                        ctx.imageSmoothingEnabled = false;

                        const spr = pxRoot.isSuccess ? pxRoot.sprPixelLockOpen : pxRoot.sprPixelLock;

                        const pal = pxRoot.isSuccess

                            ? { "O": "#062618", "L": "#a8ffd4", "G": "#1cc472", "D": "#0b6e3c" }

                            : (pxRoot.isError

                                ? { "O": "#2b060d", "L": "#ff99aa", "G": "#e0364c", "D": "#7d1222" }

                                : { "O": pxRoot.pxOutline, "L": pxRoot.pxGoldRim, "G": pxRoot.pxGoldBg, "D": pxRoot.pxGoldShadow });

                        pxRoot.drawSprite(ctx, spr, 1, 1, pal, false, false, 1);

                    }

                }



                Text {

                    Layout.fillWidth: true

                    text: (pxRoot.lock ? String(pxRoot.lock.userName || "") : "") + "@" + (pxRoot.lock ? String(pxRoot.lock.hostName || "") : "")

                    textFormat: Text.PlainText

                    renderType: Text.QtRendering

                    font.family: pxRoot.monoFont

                    font.pixelSize: pxRoot.safeFs(10)

                    color: pxRoot.cParch90

                    elide: Text.ElideRight

                }



                Rectangle {

                    id: capsBadge

                    visible: Boolean(pxRoot.lock && pxRoot.lock.capsLockOn)

                    Layout.preferredHeight: 15

                    Layout.preferredWidth: Math.round(capsTxt.implicitWidth + 10)

                    radius: 2

                    color: pxRoot.cGoldBg92

                    border.width: 1

                    border.color: pxRoot.pxOutline

                    scale: visible ? 1.0 : 0.4

                    Behavior on scale {

                        enabled: pxRoot.animOk

                        NumberAnimation { duration: 180; easing.type: Easing.OutBack; easing.overshoot: 1.4 }

                    }

                    Text {

                        id: capsTxt

                        anchors.fill: parent

                        horizontalAlignment: Text.AlignHCenter

                        verticalAlignment: Text.AlignVCenter

                        text: "CAPS"

                        textFormat: Text.PlainText

                        renderType: Text.QtRendering

                        font.family: pxRoot.monoFont

                        font.pixelSize: pxRoot.safeFs(8)

                        font.bold: true

                        color: pxRoot.pxOutline

                    }

                }



                Rectangle {

                    Layout.preferredHeight: 15

                    Layout.preferredWidth: Math.round(layTxt.implicitWidth + 10)

                    radius: 2

                    color: Qt.rgba(0.03, 0.02, 0.03, 0.56)

                    border.width: 1

                    border.color: pxRoot.cGoldLine52

                    Text {

                        id: layTxt

                        anchors.fill: parent

                        horizontalAlignment: Text.AlignHCenter

                        verticalAlignment: Text.AlignVCenter

                        text: pxRoot.lock ? String(pxRoot.lock.layout || "US") : "US"

                        textFormat: Text.PlainText

                        renderType: Text.QtRendering

                        font.family: pxRoot.monoFont

                        font.pixelSize: pxRoot.safeFs(9)

                        font.bold: true

                        color: pxRoot.pxGoldLight

                    }

                }

            }



            Item {

                Layout.fillWidth: true

                Layout.preferredHeight: 3

                Rectangle {

                    anchors.left: parent.left; anchors.right: parent.right

                    anchors.verticalCenter: parent.verticalCenter

                    height: 1

                    color: pxRoot.cGoldLine24

                }

                Rectangle {

                    anchors.centerIn: parent

                    width: 4; height: 3

                    color: pxRoot.pxOutline

                    Rectangle { anchors.fill: parent; anchors.margins: 1; color: authCard.cornerTint; opacity: 0.72 }

                }

            }



            RowLayout {

                Layout.fillWidth: true

                Layout.preferredHeight: 34

                spacing: 6



                Rectangle {

                    Layout.fillWidth: true

                    Layout.fillHeight: true

                    radius: 3

                    color: Qt.rgba(0.025, 0.018, 0.028, 0.66)

                    border.width: 1

                    border.color: pxRoot.isError ? pxRoot.pxCrimsonLight

                                : (pxRoot.isSuccess ? pxRoot.pxEmerald

                                : (pxRoot.passLen > 0 ? pxRoot.cGoldLight58 : pxRoot.cGoldLight34))



                    Rectangle {

                        anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top

                        anchors.margins: 1

                        height: 2

                        color: Qt.rgba(0, 0, 0, 0.44)

                    }

                    Rectangle {

                        anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom

                        anchors.margins: 1

                        height: 1

                        color: Qt.rgba(1.0, 0.92, 0.72, 0.10)

                    }



                    RowLayout {

                        anchors.fill: parent

                        anchors.leftMargin: 8

                        anchors.rightMargin: 5

                        spacing: 6



                        Item {

                            Layout.fillWidth: true

                            Layout.fillHeight: true

                            clip: true



                            Text {

                                anchors.left: parent.left

                                anchors.verticalCenter: parent.verticalCenter

                                visible: pxRoot.passLen === 0 && !pxRoot.isBusy

                                text: "Passphrase..."

                                textFormat: Text.PlainText

                                renderType: Text.QtRendering

                                font.family: pxRoot.monoFont

                                font.pixelSize: pxRoot.safeFs(11)

                                color: pxRoot.cParch44

                            }



                            Canvas {

                                id: gemCanvas

                                anchors.fill: parent

                                visible: !pxRoot.showPassword && (pxRoot.passLen > 0 || pxRoot.isBusy)

                                renderStrategy: Canvas.Cooperative

                                onWidthChanged: if (pxRoot.passLen > 0) requestPaint()

                                Component.onCompleted: if (pxRoot.passLen > 0) requestPaint()



                                onPaint: {

                                    if (!visible || width <= 0 || height <= 0) return;

                                    const ctx = getContext("2d");

                                    if (!ctx) return;

                                    ctx.reset();

                                    ctx.imageSmoothingEnabled = false;

                                    const total = pxRoot.passLen;

                                    if (total <= 0) {

                                        pxRoot.gemCaretX = 2.0;

                                        return;

                                    }



                                    const sc = 2;

                                    const step = 19;

                                    const padL = 2;

                                    const maxFit = Math.max(1, Math.floor((width - padL - 10) / step));

                                    const overflow = total > maxFit;

                                    const startIdx = overflow ? (total - maxFit) : 0;

                                    const gemW = 9 * sc;

                                    const gemH = 9 * sc;

                                    const baseY = Math.round((height - gemH) * 0.5);

                                    const nowMs = Date.now();

                                    const births = pxRoot.gemBirthTimes;

                                    let curX = padL;



                                    if (overflow) {

                                        ctx.fillStyle = "#f6d887";

                                        ctx.fillRect(0, baseY + 8, 2, 2);

                                        ctx.fillRect(4, baseY + 8, 2, 2);

                                        curX = 9;

                                    }



                                    for (let i = startIdx; i < total; i++) {

                                        const def = pxRoot.gemDefs[pxRoot.gemIndexAt(i)];

                                        const pal = pxRoot.isSuccess ? def.palOk : (pxRoot.isError ? def.palErr : def.pal);



                                        let gScale = 1.0;

                                        let yOff = 0.0;

                                        let sparkle = 0.0;

                                        if (pxRoot.animOk && births && i < births.length) {

                                            const elapsed = nowMs - births[i];

                                            if (elapsed >= 0 && elapsed < pxRoot.gemAnimDurMs) {

                                                const t = Math.max(0.0, Math.min(1.0, elapsed / pxRoot.gemAnimDurMs));

                                                const c1 = 2.0;

                                                const c3 = c1 + 1.0;

                                                const u = t - 1.0;

                                                const back = 1.0 + c3 * u * u * u + c1 * u * u;

                                                gScale = Math.max(0.18, 0.18 + 0.82 * back);

                                                yOff = (1.0 - t) * 3.0;

                                                sparkle = (t > 0.45 && t < 0.85) ? (1.0 - Math.abs(t - 0.65) / 0.20) : 0.0;

                                            }

                                        }



                                        const cxG = curX + gemW * 0.5;

                                        const cyG = baseY + gemH * 0.5 + yOff;



                                        const shW = Math.max(2, Math.round(10 * Math.min(1.15, gScale)));

                                        ctx.fillStyle = "rgba(0, 0, 0, 0.42)";

                                        ctx.fillRect(Math.round(cxG - shW * 0.5), baseY + gemH - 1, shW, 2);



                                        if (Math.abs(gScale - 1.0) < 0.01 && Math.abs(yOff) < 0.2) {

                                            pxRoot.drawSprite(ctx, def.spr, curX, baseY, pal, false, false, sc);

                                        } else {

                                            ctx.save();

                                            ctx.translate(cxG, cyG);

                                            ctx.scale(gScale, gScale);

                                            pxRoot.drawSprite(ctx, def.spr, -Math.round(gemW * 0.5), -Math.round(gemH * 0.5), pal, false, false, sc);

                                            if (sparkle > 0.15) {

                                                ctx.fillStyle = "rgba(255, 252, 230, " + (sparkle * 0.85).toFixed(2) + ")";

                                                ctx.fillRect(-1, -6, 2, 12);

                                                ctx.fillRect(-6, -1, 12, 2);

                                            }

                                            ctx.restore();

                                        }



                                        if (pxRoot.isBusy && ((i - startIdx) % 4) === pxRoot.spinIdx) {

                                            ctx.fillStyle = "rgba(255, 255, 255, 0.72)";

                                            ctx.fillRect(Math.round(cxG - 2), Math.round(cyG - 3), 4, 4);

                                        }



                                        curX += step;

                                    }



                                    pxRoot.gemCaretX = Math.min(width - 4, curX + 1);

                                }

                            }



                            // Pure GPU blinking cursor — zero Canvas repaints!

                            Rectangle {

                                id: gemCaret

                                visible: !pxRoot.showPassword && pxRoot.passLen > 0 && !pxRoot.isBusy

                                width: 2

                                height: 14

                                anchors.verticalCenter: parent.verticalCenter

                                color: pxRoot.isError ? pxRoot.pxCrimsonLight : pxRoot.pxGoldLight

                                opacity: (pxRoot.cursorOn || !pxRoot.animOk) ? 1.0 : 0.0

                                transform: Translate { x: pxRoot.gemCaretX }

                            }



                            Text {

                                anchors.left: parent.left

                                anchors.right: parent.right

                                anchors.verticalCenter: parent.verticalCenter

                                visible: pxRoot.showPassword && (pxRoot.passLen > 0 || pxRoot.isBusy)

                                text: pxRoot.rawBuffer + ((!pxRoot.isBusy && (pxRoot.cursorOn || !pxRoot.animOk)) ? "_" : "")

                                textFormat: Text.PlainText

                                renderType: Text.QtRendering

                                font.family: pxRoot.monoFont

                                font.pixelSize: pxRoot.safeFs(12)

                                color: pxRoot.isError ? pxRoot.pxCrimsonLight : pxRoot.pxParchmentLight

                                elide: Text.ElideLeft

                            }

                        }



                        Text {

                            id: passCountTxt

                            visible: pxRoot.passLen > 0

                            text: "[" + pxRoot.pad2(pxRoot.passLen) + "]"

                            textFormat: Text.PlainText

                            renderType: Text.QtRendering

                            font.family: pxRoot.monoFont

                            font.pixelSize: pxRoot.safeFs(9)

                            color: pxRoot.cGoldLight72

                        }



                        Rectangle {

                            Layout.preferredWidth: 1

                            Layout.preferredHeight: 16

                            color: pxRoot.cGoldLine28

                        }



                        Rectangle {

                            Layout.preferredWidth: 22

                            Layout.preferredHeight: 22

                            radius: 2

                            color: eyeMa.containsMouse ? Qt.rgba(1.0, 0.90, 0.65, 0.14) : "transparent"

                            scale: eyeMa.pressed ? 0.90 : (eyeMa.containsMouse ? 1.06 : 1.0)

                            Behavior on scale {

                                enabled: pxRoot.animOk

                                NumberAnimation { duration: 120; easing.type: Easing.OutBack }

                            }



                            Text {

                                anchors.fill: parent

                                horizontalAlignment: Text.AlignHCenter

                                verticalAlignment: Text.AlignVCenter

                                text: pxRoot.showPassword ? "\uf070" : "\uf06e"

                                textFormat: Text.PlainText

                                renderType: Text.QtRendering

                                font.family: pxRoot.monoFont

                                font.pixelSize: pxRoot.safeFs(11)

                                color: eyeMa.containsMouse ? pxRoot.pxGoldLight : pxRoot.cParch62

                            }



                            MouseArea {

                                id: eyeMa

                                anchors.fill: parent

                                anchors.margins: -2

                                hoverEnabled: true

                                cursorShape: Qt.PointingHandCursor

                                onClicked: pxRoot.showPassword = !pxRoot.showPassword

                            }

                        }

                    }

                }



                Rectangle {

                    Layout.preferredWidth: 34

                    Layout.fillHeight: true

                    radius: 3

                    color: pxRoot.isSuccess ? pxRoot.pxEmerald

                         : (unlockMa.containsMouse ? pxRoot.pxCrimsonLight : pxRoot.cCrimson90)

                    border.width: 1

                    border.color: pxRoot.isSuccess ? "#a8ffd4" : pxRoot.cGoldLight56

                    scale: unlockMa.pressed ? 0.92 : (unlockMa.containsMouse ? 1.04 : 1.0)

                    Behavior on scale {

                        enabled: pxRoot.animOk

                        NumberAnimation { duration: 120; easing.type: Easing.OutBack }

                    }



                    Rectangle {

                        anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top

                        anchors.margins: 1

                        height: 1

                        color: Qt.rgba(1.0, 0.92, 0.86, 0.34)

                    }

                    Rectangle {

                        anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom

                        anchors.margins: 1

                        height: 2

                        color: Qt.rgba(0.18, 0.02, 0.04, 0.52)

                    }



                    Text {

                        anchors.fill: parent

                        horizontalAlignment: Text.AlignHCenter

                        verticalAlignment: Text.AlignVCenter

                        text: pxRoot.isBusy ? "\u2026" : (pxRoot.isSuccess ? "\u2713" : "\u2192")

                        textFormat: Text.PlainText

                        renderType: Text.QtRendering

                        font.family: pxRoot.monoFont

                        font.pixelSize: pxRoot.safeFs(14)

                        font.bold: true

                        color: "#fff8eb"

                        transform: Translate { y: unlockMa.pressed ? 1 : 0 }

                    }



                    MouseArea {

                        id: unlockMa

                        anchors.fill: parent

                        hoverEnabled: true

                        cursorShape: Qt.PointingHandCursor

                        enabled: !pxRoot.isBusy

                        onClicked: pxRoot.trySubmitFromClick()

                    }

                }

            }



            RowLayout {

                Layout.fillWidth: true

                spacing: 6



                Rectangle {

                    Layout.preferredWidth: 4

                    Layout.preferredHeight: 4

                    color: pxRoot.isError ? pxRoot.pxCrimsonLight

                         : (pxRoot.isSuccess ? pxRoot.pxEmerald

                         : (pxRoot.isBusy ? (pxRoot.spinIdx % 2 === 0 ? pxRoot.pxGoldRim : pxRoot.pxLanternAmber)

                         : (pxRoot.passLen > 0 ? pxRoot.pxGoldLight : pxRoot.cGoldLine68)))

                }



                Text {

                    Layout.fillWidth: true

                    text: pxRoot.statusText()

                    textFormat: Text.PlainText

                    renderType: Text.QtRendering

                    font.family: pxRoot.monoFont

                    font.pixelSize: pxRoot.safeFs(9)

                    color: pxRoot.isError ? pxRoot.pxCrimsonLight

                         : (pxRoot.isSuccess ? pxRoot.pxEmerald : pxRoot.cParch62)

                    elide: Text.ElideRight

                }

            }

        }

    }



    // =========================================================================

    // LAYER 11–12: BOTTOM-LEFT STATUS & POWER BAR

    // =========================================================================

    Rectangle {

        anchors.fill: bottomLeftBar

        z: 11

        radius: 4

        color: Qt.rgba(0.02, 0.01, 0.01, 0.48)

        transform: Translate { x: 2; y: 3 }

    }



    Rectangle {

        id: bottomLeftBar

        anchors.left: parent.left

        anchors.bottom: parent.bottom

        anchors.leftMargin: 20

        anchors.bottomMargin: 16

        width: Math.round(bottomLeftRow.implicitWidth + 22)

        height: 30

        radius: 4

        z: 12

        color: Qt.rgba(0.075, 0.052, 0.052, 0.80)

        border.width: 1

        border.color: pxRoot.cGoldLine68



        Rectangle {

            anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top

            anchors.leftMargin: 5; anchors.rightMargin: 5; anchors.topMargin: 1

            height: 1

            color: Qt.rgba(1.0, 0.94, 0.78, 0.20)

        }

        Rectangle {

            anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom

            anchors.leftMargin: 5; anchors.rightMargin: 5; anchors.bottomMargin: 1

            height: 1

            color: Qt.rgba(0.0, 0.0, 0.0, 0.42)

        }

        Rectangle { x: 3; y: 3; width: 4; height: 1; color: pxRoot.pxGoldLight; opacity: 0.62 }

        Rectangle { x: 3; y: 3; width: 1; height: 4; color: pxRoot.pxGoldLight; opacity: 0.62 }

        Rectangle { x: parent.width - 7; y: 3; width: 4; height: 1; color: pxRoot.pxGoldLight; opacity: 0.62 }

        Rectangle { x: parent.width - 4; y: 3; width: 1; height: 4; color: pxRoot.pxGoldLight; opacity: 0.62 }

        Rectangle { x: 3; y: parent.height - 4; width: 4; height: 1; color: pxRoot.pxGoldLight; opacity: 0.52 }

        Rectangle { x: 3; y: parent.height - 7; width: 1; height: 4; color: pxRoot.pxGoldLight; opacity: 0.52 }

        Rectangle { x: parent.width - 7; y: parent.height - 4; width: 4; height: 1; color: pxRoot.pxGoldLight; opacity: 0.52 }

        Rectangle { x: parent.width - 4; y: parent.height - 7; width: 1; height: 4; color: pxRoot.pxGoldLight; opacity: 0.52 }



        Row {

            id: bottomLeftRow

            anchors.centerIn: parent

            spacing: 9



            Row {

                anchors.verticalCenter: parent.verticalCenter

                spacing: 6



                Canvas {

                    id: batteryIconCanvas

                    anchors.verticalCenter: parent.verticalCenter

                    width: 16

                    height: 9

                    layer.enabled: true

                    renderStrategy: Canvas.Cooperative

                    Component.onCompleted: requestPaint()

                    onPaint: {

                        if (!visible || width <= 0 || height <= 0) return;

                        const ctx = getContext("2d");

                        if (!ctx) return;

                        ctx.reset();

                        ctx.imageSmoothingEnabled = false;

                        ctx.fillStyle = pxRoot.pxOutline;

                        ctx.fillRect(0, 0, 14, 9);

                        ctx.fillRect(14, 2, 2, 5);

                        ctx.fillStyle = pxRoot.pxBorderGold;

                        ctx.fillRect(1, 1, 12, 7);

                        ctx.fillStyle = "#1c100a";

                        ctx.fillRect(2, 2, 10, 5);

                        if (!pxRoot.batPresent) {

                            ctx.fillStyle = pxRoot.pxGoldLight;

                            ctx.fillRect(3, 3, 8, 3);

                            ctx.fillStyle = "#ffffff";

                            ctx.fillRect(4, 3, 6, 1);

                        } else {

                            const pct = Math.max(0, Math.min(100, pxRoot.batPct));

                            const fillW = Math.max(1, Math.round(pct / 10.0));

                            const col = pct <= 20 ? "#ff5c72" : (pct <= 45 ? "#f59e0b" : "#1cc472");

                            ctx.fillStyle = col;

                            ctx.fillRect(2, 2, fillW, 5);

                            ctx.fillStyle = "rgba(255, 255, 255, 0.35)";

                            ctx.fillRect(2, 2, fillW, 1);

                        }

                    }

                }



                Text {

                    anchors.verticalCenter: parent.verticalCenter

                    text: pxRoot.batPresent ? ("BAT " + pxRoot.batPct + "%") : "AC"

                    textFormat: Text.PlainText

                    renderType: Text.QtRendering

                    font.family: pxRoot.monoFont

                    font.pixelSize: pxRoot.safeFs(10)

                    font.bold: true

                    color: (pxRoot.batPresent && pxRoot.batPct <= 20) ? pxRoot.pxCrimsonLight : pxRoot.pxParchmentLight

                }

            }



            Rectangle { width: 1; height: 14; anchors.verticalCenter: parent.verticalCenter; color: pxRoot.cGoldLine45 }



            Repeater {

                model: (pxRoot.lock && pxRoot.lock.powerActions) ? pxRoot.lock.powerActions : []

                delegate: Rectangle {

                    id: pwBtn

                    required property var modelData

                    required property int index

                    readonly property bool sel: Boolean(pxRoot.lock && pxRoot.lock.pm === index)

                    height: 20

                    width: Math.round(pwTxt.implicitWidth + 12)

                    radius: 2

                    anchors.verticalCenter: parent.verticalCenter

                    color: sel ? pxRoot.pxCrimson : (pwMa.containsMouse ? Qt.rgba(1.0, 0.90, 0.65, 0.16) : "transparent")

                    border.width: sel ? 1 : (pwMa.containsMouse ? 1 : 0)

                    border.color: sel ? pxRoot.cGoldLight52 : pxRoot.cGoldLine36



                    Rectangle {

                        visible: pwBtn.sel

                        anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top

                        anchors.margins: 1

                        height: 1

                        color: Qt.rgba(1.0, 0.90, 0.85, 0.32)

                    }



                    Text {

                        id: pwTxt

                        anchors.fill: parent

                        horizontalAlignment: Text.AlignHCenter

                        verticalAlignment: Text.AlignVCenter

                        text: pwBtn.modelData ? String(pwBtn.modelData.t || "") : ""

                        textFormat: Text.PlainText

                        renderType: Text.QtRendering

                        font.family: pxRoot.monoFont

                        font.pixelSize: pxRoot.safeFs(10)

                        font.bold: pwBtn.sel

                        color: pwBtn.sel ? "#fff8eb" : pxRoot.cParch84

                        transform: Translate { y: pwMa.pressed ? 1 : 0 }

                    }



                    MouseArea {

                        id: pwMa

                        anchors.fill: parent

                        hoverEnabled: true

                        cursorShape: Qt.PointingHandCursor

                        onClicked: {

                            if (pxRoot.lock && typeof pxRoot.lock.powerActionRequested === "function" && pwBtn.modelData) {

                                pxRoot.lock.powerActionRequested(pwBtn.modelData.act);

                            }

                        }

                    }

                }

            }



            Rectangle { width: 1; height: 14; anchors.verticalCenter: parent.verticalCenter; color: pxRoot.cGoldLine45 }



            Rectangle {

                height: 20

                width: Math.round(testRow.implicitWidth + 12)

                radius: 2

                anchors.verticalCenter: parent.verticalCenter

                color: testMa.containsMouse ? pxRoot.cGoldBg36 : Qt.rgba(0.92, 0.72, 0.30, 0.16)

                border.width: 1

                border.color: pxRoot.cGoldLine68



                Rectangle {

                    anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top

                    anchors.margins: 1

                    height: 1

                    color: Qt.rgba(1.0, 0.95, 0.82, 0.22)

                }



                Row {

                    id: testRow

                    anchors.centerIn: parent

                    spacing: 5

                    transform: Translate { y: testMa.pressed ? 1 : 0 }



                    Rectangle {

                        anchors.verticalCenter: parent.verticalCenter

                        width: 4

                        height: 4

                        color: pxRoot.previewHour >= 0 ? "#f59e0b" : pxRoot.pxEmerald

                        opacity: pxRoot.previewHour >= 0 ? 1.0 : ((pxRoot.liveDotOn || !pxRoot.animOk) ? 1.0 : 0.40)

                    }



                    Text {

                        anchors.verticalCenter: parent.verticalCenter

                        text: (pxRoot.previewHour >= 0 ? "TEST " : "LIVE ") + pxRoot.hhStr + ":" + pxRoot.mmStr

                        textFormat: Text.PlainText

                        renderType: Text.QtRendering

                        font.family: pxRoot.monoFont

                        font.pixelSize: pxRoot.safeFs(9)

                        font.bold: true

                        color: pxRoot.pxGoldLight

                    }

                }



                MouseArea {

                    id: testMa

                    anchors.fill: parent

                    hoverEnabled: true

                    cursorShape: Qt.PointingHandCursor

                    onClicked: pxRoot.cyclePreviewHour()

                }

            }

        }

    }

}

