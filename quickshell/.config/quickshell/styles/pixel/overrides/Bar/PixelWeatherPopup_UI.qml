pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

PopupWindow {
    id: weatherPopup
    required property var barWindow
    required property Item anchorItem
    readonly property var ui: barWindow.ui

    property bool open: false
    property real animProg: 0.0

    // Состояние от C-демона pixel_weather_helper
    property string framePath: ""
    property string city: ""
    property string desc: "Loading..."
    property string hourLabel: "12:00"
    property int curHour: 12
    property real curTemp: 0
    property int sceneIndex: 3
    property string activeScene: "fuji"
    property string _pendingScene: ""
    property bool sceneFlashActive: false
    property real switchScale: 1.0
    property real switchOpacity: 1.0
    property bool isWet: false
    property color inkBg: "#1a2433"
    property color inkText: "#fdf0d5"
    property color inkDim: "#a4b8c8"
    property bool scrubbing: false
    property int lastSentHour: -1

    // Состояние календаря и графа контрибьюций GitHub
    readonly property date todayDate: new Date()
    property int viewYear: todayDate.getFullYear()
    property int viewMonth: todayDate.getMonth()
    property string selectedIsoKey: ""
    property string githubNick: ""
    property string ghLoadedNick: ""
    property int ghLoadedYear: -1
    property bool ghLoading: false
    property int ghTotal: 0
    property int ghStreak: 0
    property int ghBestStreak: 0
    property int ghActivePct: 0
    property string graphStatus: "Enter nickname below"
    property var contribLevels: ({})
    property var contribCounts: ({})

    // Состояние hover по квадратикам 53x7
    property int hoverCol: -1
    property int hoverRow: -1
    property string hoverDateKey: ""
    property int hoverCount: -1
    property int hoverLevel: 0

    // === Палитра Golden Hour Autumn Almanac ===
    readonly property bool isDarkMode: Boolean(weatherPopup.ui.isDark)
    readonly property color alUmber:           isDarkMode ? "#1b0e08" : "#2c160b"
    readonly property color alWoodDark:        isDarkMode ? "#2a160c" : "#492715"
    readonly property color alWoodMid:         isDarkMode ? "#3e2213" : "#673b21"
    readonly property color alWoodLight:       isDarkMode ? "#56321c" : "#87522e"
    readonly property color alWoodSpec:        isDarkMode ? "#78492a" : "#a96e3d"
    readonly property color alBrassDark:       isDarkMode ? "#5f3f1d" : "#7c5124"
    readonly property color alBrassMid:        isDarkMode ? "#9d7236" : "#b9873d"
    readonly property color alBrassLight:      isDarkMode ? "#c89d50" : "#dfa955"
    readonly property color alBrassRim:        isDarkMode ? "#e4be73" : "#f4d68c"
    readonly property color alParchmentBase:   isDarkMode ? "#2c2017" : "#f3e3c2"
    readonly property color alParchmentLite:   isDarkMode ? "#37281c" : "#faf0da"
    readonly property color alParchmentWarm:   isDarkMode ? "#241911" : "#e5cda0"
    readonly property color alParchmentEdge:   isDarkMode ? "#1e140e" : "#d4b482"
    readonly property color alPlaqueTop:       isDarkMode ? "#4c351e" : "#f3dca6"
    readonly property color alPlaqueBot:       isDarkMode ? "#362413" : "#e0bd79"
    readonly property color alInk:             isDarkMode ? "#f3e2c3" : "#3a2112"
    readonly property color alInkMuted:        isDarkMode ? "#a99275" : "#8e6d4a"
    readonly property color alCrimson:         isDarkMode ? "#8b2d1f" : "#a93521"
    readonly property color alCrimsonDark:     isDarkMode ? "#5b1c13" : "#6e2115"

    // Дополнительные тона блока календаря
    readonly property color alBurgundyUmber:   isDarkMode ? "#240c08" : "#4a1911"
    readonly property color alBurgundyHi:      isDarkMode ? "#8b3b28" : "#b8553b"
    readonly property color alBurgundyTop:     isDarkMode ? "#69251b" : "#953827"
    readonly property color alBurgundyBot:     isDarkMode ? "#481710" : "#6c2217"
    readonly property color alCalOutBg:        isDarkMode ? "#251a12" : "#e6cfa4"
    readonly property color alCalGridLine:     isDarkMode ? "#4c3626" : "#caa270"
    readonly property color alCalCornerTick:   isDarkMode ? Qt.rgba(214 / 255, 170 / 255, 98 / 255, 0.16)
                                                          : Qt.rgba(176 / 255, 132 / 255, 74 / 255, 0.28)

    // Дополнительные тона блока графа контрибьюций
    readonly property color alGraphWellBg:     isDarkMode ? "#1f150f" : "#ead7b0"
    readonly property color alGraphWellBorder: isDarkMode ? "#593d25" : "#aa824d"
    readonly property color alGraphWellShade:  isDarkMode ? "#140d09" : "#cbb082"

    readonly property var monthNames: [
        "January", "February", "March", "April", "May", "June",
        "July", "August", "September", "October", "November", "December"
    ]
    readonly property var shortMonths: [
        "Jan", "Feb", "Mar", "Apr", "May", "Jun",
        "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"
    ]
    readonly property var shortDays: ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]
    readonly property var weekDays: ["MO", "TU", "WE", "TH", "FR", "SA", "SU"]
    readonly property var monthCells: buildMonthCells(viewYear, viewMonth)
    readonly property var graphMonths: buildGraphMonths(viewYear)
    readonly property string calRibbonText: buildCalendarRibbonText()

    readonly property string helperBin: (Quickshell.env("HOME") || "") + "/.config/quickshell/scripts/pixel_weather_helper"
    readonly property string ghHelper: (Quickshell.env("HOME") || "") + "/.config/quickshell/scripts/gh_contrib_fetch.py"
    readonly property var sceneList: [
        "coast", "castle", "rivendale", "fuji", "paris", "san-francisco"
    ]
    readonly property var sceneLabels: ({
        "coast":         "COAST",
        "castle":        "CASTLE",
        "rivendale":     "VALLEY",
        "fuji":          "FUJI",
        "paris":         "PARIS",
        "san-francisco": "SF"
    })
    readonly property string sceneDisplayText: (sceneLabels[activeScene] || activeScene.toUpperCase())
                                               + "  " + (sceneIndex + 1) + "/" + sceneList.length

    // === Геометрия окна (пропорции ~1.18:1) ===
    readonly property int bleedPad: 8
    readonly property int framePad: 12
    readonly property int innerGapX: 4
    readonly property int headerH: 38
    readonly property int upperH: 272
    readonly property int calW: 318
    readonly property int cardImgW: 266
    readonly property int cardImgH: 272
    readonly property int astroDialH: 66
    readonly property int chartZoneH: astroDialH
    readonly property int graphSectionH: 144
    readonly property int footerH: 32
    readonly property int innerW: calW + 8 + cardImgW // 592
    readonly property int boxW: innerW + (framePad + innerGapX) * 2 // 624
    readonly property int boxH: 3 + headerH + 8 + upperH + 10 + graphSectionH + 8 + footerH + 4 + framePad // 531
    readonly property int totalW: boxW + bleedPad * 2 // 640
    readonly property int totalH: boxH + bleedPad * 2 // 547

    function buildMonthCells(year: int, monthIdx: int): var {
        const firstDow = (new Date(year, monthIdx, 1).getDay() + 6) % 7;
        const daysInMonth = new Date(year, monthIdx + 1, 0).getDate();
        const daysInPrev = new Date(year, monthIdx, 0).getDate();
        const tY = todayDate.getFullYear();
        const tM = todayDate.getMonth();
        const tD = todayDate.getDate();

        const cells = [];
        for (let i = 0; i < 42; i++) {
            const offset = i - firstDow;
            let dayNum = 0;
            let inMonth = false;
            let isToday = false;
            let isoKey = "";
            if (offset < 0) {
                dayNum = daysInPrev + offset + 1;
            } else if (offset >= daysInMonth) {
                dayNum = offset - daysInMonth + 1;
            } else {
                dayNum = offset + 1;
                inMonth = true;
                isToday = (year === tY && monthIdx === tM && dayNum === tD);
                const mm = monthIdx + 1;
                isoKey = year + "-" + (mm < 10 ? "0" + mm : mm) + "-" + (dayNum < 10 ? "0" + dayNum : dayNum);
            }
            cells.push({
                "day": dayNum,
                "inMonth": inMonth,
                "isToday": isToday,
                "isoKey": isoKey
            });
        }
        return cells;
    }

    function isoWeekNumber(dt: var): int {
        const tmp = new Date(Date.UTC(dt.getFullYear(), dt.getMonth(), dt.getDate()));
        const dayNum = tmp.getUTCDay() || 7;
        tmp.setUTCDate(tmp.getUTCDate() + 4 - dayNum);
        const yearStart = new Date(Date.UTC(tmp.getUTCFullYear(), 0, 1));
        return Math.ceil((((tmp.getTime() - yearStart.getTime()) / 86400000) + 1) / 7);
    }

    function dayPhaseLabel(hourVal: int): string {
        if (hourVal >= 5 && hourVal <= 7)   return "Dawn";
        if (hourVal >= 8 && hourVal <= 11)  return "Morning";
        if (hourVal >= 12 && hourVal <= 15) return "Midday";
        if (hourVal >= 16 && hourVal <= 18) return "Golden Hour";
        if (hourVal >= 19 && hourVal <= 21) return "Dusk";
        return "Night";
    }

    function buildCalendarRibbonText(): string {
        let dt = null;
        if (selectedIsoKey !== "") {
            const p = selectedIsoKey.split("-");
            if (p.length === 3 && Number(p[0]) === viewYear && Number(p[1]) - 1 === viewMonth) {
                dt = new Date(Number(p[0]), Number(p[1]) - 1, Number(p[2]));
            }
        }
        if (!dt) {
            if (viewYear === todayDate.getFullYear() && viewMonth === todayDate.getMonth()) {
                dt = todayDate;
            } else {
                dt = new Date(viewYear, viewMonth, 1);
            }
        }
        return "Week " + isoWeekNumber(dt)
               + " \u2022 " + shortMonths[dt.getMonth()] + " " + dt.getDate()
               + " \u2022 " + dayPhaseLabel(curHour)
               + " \u2022 " + shortDays[dt.getDay()];
    }

    function graphStartUtc(year: int): real {
        const jan1 = new Date(year, 0, 1);
        const jan1Offset = (jan1.getDay() + 6) % 7;
        return Date.UTC(year, 0, 1) - jan1Offset * 86400000;
    }

    function buildGraphMonths(year: int): var {
        const startUtc = graphStartUtc(year);
        const list = [];
        for (let m = 0; m < 12; m++) {
            const col = Math.floor((Date.UTC(year, m, 1) - startUtc) / (7 * 86400000));
            list.push({ "label": shortMonths[m], "col": Math.max(0, Math.min(51, col)) });
        }
        return list;
    }

    function formatWithCommas(num: int): string {
        return String(num).replace(/\B(?=(\d{3})+(?!\d))/g, ",");
    }

    function prevMonth(): void {
        const prevY = viewYear;
        selectedIsoKey = "";
        if (viewMonth === 0) { viewMonth = 11; viewYear--; }
        else { viewMonth--; }
        if (viewYear !== prevY && githubNick !== "") loadGithubGraph(githubNick, false);
    }

    function nextMonth(): void {
        const prevY = viewYear;
        selectedIsoKey = "";
        if (viewMonth === 11) { viewMonth = 0; viewYear++; }
        else { viewMonth++; }
        if (viewYear !== prevY && githubNick !== "") loadGithubGraph(githubNick, false);
    }

    function jumpToToday(): void {
        const prevY = viewYear;
        selectedIsoKey = "";
        viewYear = todayDate.getFullYear();
        viewMonth = todayDate.getMonth();
        if (viewYear !== prevY && githubNick !== "") loadGithubGraph(githubNick, false);
    }

    function toggle(): void {
        if (open) hide();
        else show();
    }

    function show(): void {
        if (open) return;
        open = true;
        closeAnim.stop();
        if (stopProcTimer.running) {
            stopProcTimer.stop();
            if (daemonProc.running) daemonProc.running = false;
        }
        if (!daemonProc.running) {
            daemonProc.command = [helperBin, "--scene", activeScene];
            daemonProc.running = true;
        }
        if (githubNick !== "" && (ghLoadedNick.toLowerCase() !== githubNick.toLowerCase() || ghLoadedYear !== viewYear)) {
            loadGithubGraph(githubNick, false);
        }
        if (ui.perfMode) animProg = 1.0;
        else openAnim.restart();
    }

    function hide(): void {
        if (!open) return;
        open = false;
        scrubbing = false;
        lastSentHour = -1;
        _pendingScene = "";
        sceneFlashActive = false;
        clearGraphHover();
        sceneFlashTimer.stop();
        tickTimer.stop();
        sendCmd("quit");
        stopProcTimer.restart();
        openAnim.stop();
        if (ui.perfMode) animProg = 0.0;
        else closeAnim.restart();
    }

    function sendCmd(cmd: string): void {
        if (!daemonProc.running) return;
        try { daemonProc.write(cmd + "\n"); } catch (e) {}
    }

    function selectScene(sceneId: string): void {
        const idx = sceneList.indexOf(sceneId);
        if (idx < 0) return;
        sceneIndex = idx;
        activeScene = sceneId;
        _pendingScene = sceneId;
        sceneFlashActive = true;
        sceneFlashTimer.restart();
        if (!ui.perfMode) switchPulseAnim.restart();
        sendCmd("scene " + sceneId);
    }

    function cycleScene(delta: int): void {
        const len = sceneList.length;
        const nextIdx = ((sceneIndex + delta) % len + len) % len;
        selectScene(sceneList[nextIdx]);
    }

    function scrubAt(mx: real): void {
        const trackX0 = 18.0;
        const trackW = Math.max(1.0, (weatherPopup.cardImgW - 10) - 36.0);
        const norm = Math.max(0.0, Math.min(1.0, (mx - trackX0) / trackW));
        const h = Math.max(0, Math.min(23, Math.round(norm * 23.0)));
        if (h !== lastSentHour) {
            lastSentHour = h;
            sendCmd("hour " + h);
        }
    }

    function pasteFromClipboard(): void {
        if (pasteProc.running) pasteProc.running = false;
        pasteProc.running = true;
    }

    function sanitizeNick(rawNick: string): string {
        return String(rawNick || "")
            .trim()
            .replace(/^https?:\/\/(?:www\.)?github\.com\//i, "")
            .replace(/^\/+|\/+$/g, "")
            .split("/")[0]
            .replace(/^@+/, "");
    }

    function loadGithubGraph(rawNick: string, force: bool): void {
        const cleaned = sanitizeNick(rawNick);
        if (cleaned === "") {
            githubNick = "";
            ghLoadedNick = "";
            ghLoadedYear = -1;
            ghLoading = false;
            contribLevels = ({});
            contribCounts = ({});
            graphStatus = "Enter nickname below";
            return;
        }
        githubNick = cleaned;
        if (nickInput.text !== cleaned) nickInput.text = cleaned;
        ghLoading = true;
        clearGraphHover();
        graphStatus = "Loading @" + cleaned + "...";
        if (ghProc.running) ghProc.running = false;
        ghProc.command = ["python3", ghHelper, cleaned, String(viewYear), force ? "1" : "0"];
        ghProc.running = true;
    }

    function clearGraphHover(): void {
        if (hoverCol !== -1 || hoverRow !== -1) {
            hoverCol = -1;
            hoverRow = -1;
            hoverDateKey = "";
            hoverCount = -1;
            hoverLevel = 0;
        }
    }

    function updateGraphHover(mx: real, my: real): void {
        const col = Math.floor(mx / 10);
        const row = Math.floor(my / 10);
        if (col < 0 || col >= 53 || row < 0 || row >= 7) {
            clearGraphHover();
            return;
        }
        const dt = new Date(graphStartUtc(viewYear) + (col * 7 + row) * 86400000);
        if (dt.getUTCFullYear() !== viewYear) {
            clearGraphHover();
            return;
        }
        if (col === hoverCol && row === hoverRow) return;
        const mm = dt.getUTCMonth() + 1;
        const dd = dt.getUTCDate();
        const key = viewYear + "-" + (mm < 10 ? "0" + mm : mm) + "-" + (dd < 10 ? "0" + dd : dd);
        const cMap = contribCounts || ({});
        const lMap = contribLevels || ({});
        hoverCol = col;
        hoverRow = row;
        hoverDateKey = key;
        hoverLevel = Number(lMap[key] || 0);
        hoverCount = (cMap[key] !== undefined) ? Number(cMap[key]) : (hoverLevel === 0 ? 0 : -1);
    }

    // === Палитра ячеек графа ===
    function levelColor(lvl: int): color {
        if (weatherPopup.isDarkMode) {
            if (lvl === 1) return "#275332";
            if (lvl === 2) return "#368045";
            if (lvl === 3) return "#53b05d";
            if (lvl >= 4)  return "#93df86";
            return "#2d2017";
        }
        if (lvl === 1) return "#b3d88a";
        if (lvl === 2) return "#61b05b";
        if (lvl === 3) return "#2f8645";
        if (lvl >= 4)  return "#1a592d";
        return "#e2cda4";
    }

    function levelBorder(lvl: int): color {
        if (weatherPopup.isDarkMode) {
            if (lvl === 1) return "#16301d";
            if (lvl === 2) return "#1d4626";
            if (lvl === 3) return "#2d6834";
            if (lvl >= 4)  return "#478a44";
            return "#412f22";
        }
        if (lvl === 1) return "#7c9e58";
        if (lvl === 2) return "#3a7a3a";
        if (lvl === 3) return "#1c582d";
        if (lvl >= 4)  return "#11371c";
        return "#c3a372";
    }

    function levelHighlight(lvl: int): string {
        if (weatherPopup.isDarkMode) {
            if (lvl >= 4) return "rgba(232, 255, 224, 0.56)";
            if (lvl > 0)  return "rgba(205, 245, 200, 0.28)";
            return "rgba(255, 222, 174, 0.08)";
        }
        if (lvl >= 4) return "rgba(166, 226, 174, 0.30)";
        if (lvl > 0)  return "rgba(244, 255, 224, 0.42)";
        return "rgba(255, 248, 228, 0.56)";
    }

    function drawContribCell(ctx: var, x: real, y: real, lvl: int, hovered: bool): void {
        const px = Math.round(x);
        const py = Math.round(y);
        const fill = weatherPopup.levelColor(lvl);
        const brd = weatherPopup.levelBorder(lvl);
        const hi = weatherPopup.levelHighlight(lvl);

        if (hovered) {
            ctx.fillStyle = weatherPopup.alUmber;
            ctx.fillRect(px - 1, py - 1, 10, 10);
            ctx.fillStyle = "#f6d67a";
            ctx.fillRect(px, py, 8, 8);
            ctx.fillStyle = brd;
            ctx.fillRect(px + 1, py + 1, 6, 6);
            ctx.fillStyle = fill;
            ctx.fillRect(px + 2, py + 2, 4, 4);
            ctx.fillStyle = hi;
            ctx.fillRect(px + 2, py + 2, 2, 1);
            return;
        }

        ctx.fillStyle = brd;
        ctx.fillRect(px, py, 8, 8);
        ctx.fillStyle = fill;
        ctx.fillRect(px + 1, py + 1, 6, 6);
        ctx.fillStyle = hi;
        ctx.fillRect(px + 1, py + 1, 4, 1);
        ctx.fillRect(px + 1, py + 1, 1, 4);
        ctx.fillStyle = lvl > 0 ? "rgba(22, 14, 8, 0.22)" : "rgba(92, 62, 32, 0.14)";
        ctx.fillRect(px + 5, py + 6, 2, 1);
        ctx.fillRect(px + 6, py + 5, 1, 2);
    }

    function drawWoodGrain(ctx: var, x: real, y: real, w: real, h: real, horiz: bool): void {
        const dark = weatherPopup.isDarkMode;
        const streakDark = dark ? "rgba(18, 9, 4, 0.34)" : "rgba(42, 20, 9, 0.24)";
        const streakLite = dark ? "rgba(130, 82, 42, 0.16)" : "rgba(190, 128, 70, 0.18)";
        if (horiz) {
            for (let i = 2; i < h - 1; i += 3) {
                const seg = 26 + ((i * 17) % 38);
                const off = (i * 23) % 41;
                ctx.fillStyle = (i % 2 === 0) ? streakDark : streakLite;
                for (let sx = x + off; sx < x + w - 8; sx += seg + 18) {
                    const rw = Math.min(seg, x + w - sx - 4);
                    if (rw > 4) ctx.fillRect(sx, y + i, rw, 1);
                }
            }
        } else {
            for (let i = 2; i < w - 1; i += 3) {
                const seg = 22 + ((i * 19) % 34);
                const off = (i * 29) % 37;
                ctx.fillStyle = (i % 2 === 0) ? streakDark : streakLite;
                for (let sy = y + off; sy < y + h - 8; sy += seg + 16) {
                    const rh = Math.min(seg, y + h - sy - 4);
                    if (rh > 4) ctx.fillRect(x + i, sy, 1, rh);
                }
            }
        }
    }

    function drawParchmentTexture(ctx: var, x: real, y: real, w: real, h: real): void {
        const dark = weatherPopup.isDarkMode;
        ctx.fillStyle = weatherPopup.alParchmentBase;
        ctx.fillRect(x, y, w, h);

        ctx.fillStyle = dark ? "rgba(15, 8, 4, 0.25)" : "rgba(152, 108, 56, 0.14)";
        ctx.fillRect(x, y, w, 4);
        ctx.fillRect(x, y + h - 4, w, 4);
        ctx.fillRect(x, y, 4, h);
        ctx.fillRect(x + w - 4, y, 4, h);

        ctx.fillStyle = dark ? "rgba(15, 8, 4, 0.12)" : "rgba(152, 108, 56, 0.07)";
        ctx.fillRect(x + 4, y + 4, w - 8, 6);
        ctx.fillRect(x + 4, y + h - 10, w - 8, 6);

        for (let i = 0; i < 95; i++) {
            const px = x + 6 + ((i * 97 + (i % 7) * 31) % Math.max(10, Math.floor(w - 14)));
            const py = y + 6 + ((i * 61 + (i % 5) * 43) % Math.max(10, Math.floor(h - 14)));
            const s = (i % 9 === 0) ? 2 : 1;
            ctx.fillStyle = (i % 3 === 0)
                ? (dark ? "rgba(255, 224, 175, 0.035)" : "rgba(255, 250, 232, 0.35)")
                : (dark ? "rgba(0, 0, 0, 0.14)" : "rgba(136, 94, 48, 0.09)");
            ctx.fillRect(px, py, s, s);
        }
    }

    function drawRosette(ctx: var, cx: real, cy: real, r: real): void {
        const ix = Math.round(cx);
        const iy = Math.round(cy);
        const ir = Math.round(r);

        ctx.fillStyle = weatherPopup.alUmber;
        ctx.fillRect(ix - ir, iy - ir + 2, ir * 2 + 1, ir * 2 - 3);
        ctx.fillRect(ix - ir + 2, iy - ir, ir * 2 - 3, ir * 2 + 1);
        ctx.fillRect(ix - ir + 1, iy - ir + 1, ir * 2 - 1, ir * 2 - 1);

        ctx.fillStyle = weatherPopup.alBrassDark;
        ctx.fillRect(ix - ir + 1, iy - ir + 2, ir * 2 - 1, ir * 2 - 3);
        ctx.fillRect(ix - ir + 2, iy - ir + 1, ir * 2 - 3, ir * 2 - 1);

        ctx.fillStyle = weatherPopup.alBrassLight;
        ctx.fillRect(ix - ir + 2, iy - ir + 1, ir * 2 - 4, 2);
        ctx.fillRect(ix - ir + 1, iy - ir + 2, 2, ir * 2 - 4);

        const m = Math.max(3, ir - 2);
        ctx.fillStyle = weatherPopup.alWoodDark;
        ctx.fillRect(ix - m, iy - m + 1, m * 2 + 1, m * 2 - 1);
        ctx.fillRect(ix - m + 1, iy - m, m * 2 - 1, m * 2 + 1);

        ctx.fillStyle = weatherPopup.alBrassMid;
        for (let k = -m + 2; k <= m - 2; k++) {
            ctx.fillRect(ix + k, iy + k, 1, 1);
            ctx.fillRect(ix + k, iy - k, 1, 1);
        }
        ctx.fillStyle = weatherPopup.alBrassLight;
        ctx.fillRect(ix - m + 1, iy, m * 2 - 1, 1);
        ctx.fillRect(ix, iy - m + 1, 1, m * 2 - 1);

        ctx.fillStyle = weatherPopup.alUmber;
        ctx.fillRect(ix - 1, iy - 1, 3, 3);
        ctx.fillStyle = weatherPopup.alBrassRim;
        ctx.fillRect(ix - 1, iy - 1, 2, 2);
        ctx.fillStyle = "#fff7de";
        ctx.fillRect(ix - 1, iy - 1, 1, 1);
    }

    function drawDiamondLattice(ctx: var, x: real, y: real, w: real, h: real): void {
        if (w < 16 || h < 12) return;
        const x0 = Math.round(x);
        const y0 = Math.round(y);
        const W = Math.round(w);
        const H = Math.round(h);

        ctx.fillStyle = weatherPopup.alUmber;
        ctx.fillRect(x0, y0, W, H);
        ctx.fillStyle = weatherPopup.alWoodDark;
        ctx.fillRect(x0 + 1, y0 + 1, W - 2, H - 2);

        ctx.fillStyle = "rgba(18, 8, 4, 0.35)";
        ctx.fillRect(x0 + 1, y0 + 1, W - 2, 2);

        ctx.save();
        ctx.beginPath();
        ctx.rect(x0 + 1, y0 + 1, W - 2, H - 2);
        ctx.clip();

        const step = 18;
        ctx.lineCap = "square";

        ctx.strokeStyle = weatherPopup.alUmber;
        ctx.lineWidth = 3.2;
        ctx.beginPath();
        for (let sx = x0 - H; sx < x0 + W + H; sx += step) {
            ctx.moveTo(sx, y0);
            ctx.lineTo(sx + H, y0 + H);
            ctx.moveTo(sx + H, y0);
            ctx.lineTo(sx, y0 + H);
        }
        ctx.stroke();

        ctx.strokeStyle = weatherPopup.alWoodLight;
        ctx.lineWidth = 1.6;
        ctx.beginPath();
        for (let sx = x0 - H; sx < x0 + W + H; sx += step) {
            ctx.moveTo(sx, y0);
            ctx.lineTo(sx + H, y0 + H);
            ctx.moveTo(sx + H, y0);
            ctx.lineTo(sx, y0 + H);
        }
        ctx.stroke();

        ctx.strokeStyle = weatherPopup.alBrassMid;
        ctx.lineWidth = 0.9;
        ctx.beginPath();
        for (let sx = x0 - H; sx < x0 + W + H; sx += step) {
            ctx.moveTo(sx - 0.5, y0);
            ctx.lineTo(sx + H - 0.5, y0 + H);
        }
        ctx.stroke();

        for (let sx = x0; sx < x0 + W + step; sx += step) {
            ctx.fillStyle = weatherPopup.alBrassDark;
            ctx.fillRect(Math.round(sx + step * 0.5) - 1, Math.round(y0 + H * 0.5) - 1, 3, 3);
            ctx.fillStyle = weatherPopup.alBrassRim;
            ctx.fillRect(Math.round(sx + step * 0.5), Math.round(y0 + H * 0.5), 1, 1);
            ctx.fillStyle = weatherPopup.alBrassLight;
            ctx.fillRect(Math.round(sx) - 1, y0 + 2, 2, 2);
            ctx.fillRect(Math.round(sx) - 1, y0 + H - 4, 2, 2);
        }

        ctx.restore();

        ctx.fillStyle = weatherPopup.alBrassMid;
        ctx.fillRect(x0, y0, W, 1);
        ctx.fillStyle = weatherPopup.alBrassDark;
        ctx.fillRect(x0, y0 + H - 1, W, 1);
    }

    function drawScrollCurl(ctx: var, x: real, y: real, flipX: bool): void {
        const s = flipX ? -1 : 1;
        const pts = [
            [0, 6], [2, 6], [4, 5], [5, 3], [5, 1], [3, 0], [1, 0], [0, 2],
            [6, 7], [8, 6], [10, 5], [12, 4], [14, 4],
            [2, 10], [4, 11], [6, 11], [7, 9]
        ];
        ctx.fillStyle = weatherPopup.alUmber;
        for (let i = 0; i < pts.length; i++) {
            ctx.fillRect(Math.round(x + pts[i][0] * s), Math.round(y + pts[i][1] + 1), 2, 2);
        }
        ctx.fillStyle = weatherPopup.alBrassLight;
        for (let i = 0; i < pts.length; i++) {
            ctx.fillRect(Math.round(x + pts[i][0] * s), Math.round(y + pts[i][1]), 2, 1);
        }
        ctx.fillStyle = weatherPopup.alBrassRim;
        ctx.fillRect(Math.round(x + 3 * s), Math.round(y), 1, 1);
        ctx.fillRect(Math.round(x + 12 * s), Math.round(y + 4), 2, 1);
    }

    function drawAlmanacMaple(ctx: var, x: real, y: real, palette: string, flipX: bool, flipY: bool): void {
        const p = palette === "red"
            ? { o: "#2c1209", d: "#7f1f14", m: "#b9361c", l: "#e1682a", v: "#f3b15c" }
            : (palette === "gold"
                ? { o: "#2c1709", d: "#8c5718", m: "#c78626", l: "#eab447", v: "#fae08e" }
                : { o: "#2c1409", d: "#943316", m: "#cf5d20", l: "#ea8f34", v: "#f8ca68" });

        const rows = [
            "......o......",
            ".....olo.....",
            "..o.olmlo.o..",
            ".olo.dmd.olo.",
            ".olmdomdomlo.",
            "..dmmdvdmmd..",
            "o.odmvvvmmo.o",
            ".ommmvvvmmdo.",
            "..odddvdddo..",
            "...o.omo.o...",
            "......o......",
            "......o......"
        ];
        const H = rows.length;
        const W = rows[0].length;
        for (let r = 0; r < H; r++) {
            for (let c = 0; c < W; c++) {
                const ch = rows[r][c];
                if (ch === ".") continue;
                const dx = flipX ? (W - 1 - c) : c;
                const dy = flipY ? (H - 1 - r) : r;
                ctx.fillStyle = p[ch];
                ctx.fillRect(Math.round(x + dx), Math.round(y + dy), 1, 1);
            }
        }
    }

    function drawAlmanacOak(ctx: var, x: real, y: real, tint: string, flipX: bool, flipY: bool): void {
        const p = tint === "olive"
            ? { o: "#261a0e", d: "#3f5324", m: "#627a34", l: "#8fa64a" }
            : { o: "#2b160b", d: "#8c5c1e", m: "#c69032", l: "#ecc562" };
        const rows = [
            "....oo...",
            "...ollo..",
            "..ollmo..",
            ".oommdoo.",
            "oolmmdloo",
            ".odmmdo..",
            "..oddo...",
            "...oo...."
        ];
        const H = rows.length;
        const W = rows[0].length;
        for (let r = 0; r < H; r++) {
            for (let c = 0; c < W; c++) {
                const ch = rows[r][c];
                if (ch === ".") continue;
                const dx = flipX ? (W - 1 - c) : c;
                const dy = flipY ? (H - 1 - r) : r;
                ctx.fillStyle = p[ch];
                ctx.fillRect(Math.round(x + dx), Math.round(y + dy), 1, 1);
            }
        }
    }

    function drawAlmanacBerries(ctx: var, x: real, y: real): void {
        const spots = [[0, 3], [4, 0], [5, 4]];
        for (let i = 0; i < spots.length; i++) {
            const bx = Math.round(x + spots[i][0]);
            const by = Math.round(y + spots[i][1]);
            ctx.fillStyle = "#2a1009";
            ctx.fillRect(bx, by, 4, 4);
            ctx.fillStyle = "#8c1e16";
            ctx.fillRect(bx + 1, by + 1, 2, 2);
            ctx.fillStyle = "#d93f2b";
            ctx.fillRect(bx + 1, by + 1, 1, 2);
            ctx.fillStyle = "#ffe6cf";
            ctx.fillRect(bx + 1, by + 1, 1, 1);
        }
    }

    function drawAlmanacBook(ctx: var, x: real, y: real): void {
        ctx.save();
        ctx.translate(x + 14, y + 17);
        ctx.rotate(-0.18);

        ctx.fillStyle = "rgba(20, 9, 4, 0.42)";
        ctx.fillRect(-9, -11, 21, 27);

        ctx.fillStyle = weatherPopup.alUmber;
        ctx.fillRect(-11, -14, 21, 26);

        ctx.fillStyle = weatherPopup.alCrimson;
        ctx.fillRect(-9, -13, 18, 22);
        ctx.fillStyle = weatherPopup.alCrimsonDark;
        ctx.fillRect(-10, -13, 4, 23);
        ctx.fillRect(-9, 6, 18, 3);

        ctx.fillStyle = "#cf5c40";
        ctx.fillRect(-8, -12, 16, 2);

        ctx.fillStyle = weatherPopup.alBrassLight;
        ctx.fillRect(-10, -9, 4, 2);
        ctx.fillRect(-10, -2, 4, 2);
        ctx.fillRect(-10, 5, 4, 2);
        ctx.fillStyle = weatherPopup.alBrassRim;
        ctx.fillRect(-10, -9, 2, 1);
        ctx.fillRect(-10, -2, 2, 1);
        ctx.fillRect(-10, 5, 2, 1);

        ctx.fillStyle = weatherPopup.alBrassLight;
        ctx.fillRect(-4, -10, 11, 1);
        ctx.fillRect(-4, 4, 11, 1);
        ctx.fillRect(6, -10, 1, 15);
        ctx.fillRect(-4, -10, 1, 15);

        ctx.fillStyle = weatherPopup.alBrassRim;
        ctx.fillRect(1, -5, 1, 5);
        ctx.fillRect(-1, -3, 5, 1);
        ctx.fillStyle = weatherPopup.alBrassLight;
        ctx.fillRect(0, -4, 3, 3);

        ctx.fillStyle = weatherPopup.alUmber;
        ctx.fillRect(-9, 9, 19, 4);
        ctx.fillStyle = "#f4e6c7";
        ctx.fillRect(-8, 10, 17, 2);
        ctx.fillStyle = "#d5b683";
        ctx.fillRect(-8, 11, 17, 1);

        ctx.fillStyle = weatherPopup.alUmber;
        ctx.fillRect(1, 11, 4, 7);
        ctx.fillStyle = weatherPopup.alBrassLight;
        ctx.fillRect(2, 11, 2, 5);
        ctx.fillStyle = weatherPopup.alBrassRim;
        ctx.fillRect(2, 11, 1, 4);
        ctx.fillStyle = weatherPopup.alUmber;
        ctx.fillRect(2, 15, 2, 1);

        ctx.restore();
    }

    function drawMiniMoon(ctx: var, x: real, y: real): void {
        const rows = [
            "..ooo..",
            ".oll...",
            "olm....",
            "oll....",
            "ollm...",
            ".ollmo.",
            "..ooo.."
        ];
        for (let r = 0; r < rows.length; r++) {
            for (let c = 0; c < rows[r].length; c++) {
                const ch = rows[r][c];
                if (ch === ".") continue;
                ctx.fillStyle = ch === "o" ? "#fbe9be" : (ch === "l" ? "#f4d38c" : "#cf9e4e");
                ctx.fillRect(Math.round(x + c), Math.round(y + r), 1, 1);
            }
        }
    }

    function drawMiniSun(ctx: var, x: real, y: real): void {
        const rows = [
            "...r...",
            ".r.r.r.",
            "..lll..",
            "rrlmorr",
            "..lll..",
            ".r.r.r.",
            "...r..."
        ];
        for (let r = 0; r < rows.length; r++) {
            for (let c = 0; c < rows[r].length; c++) {
                const ch = rows[r][c];
                if (ch === ".") continue;
                ctx.fillStyle = ch === "r" ? "#e0a243" : (ch === "l" ? "#f6cc6f" : (ch === "o" ? "#de8d33" : "#fff1c2"));
                ctx.fillRect(Math.round(x + c), Math.round(y + r), 1, 1);
            }
        }
    }

    function drawCalFiligreeDivider(ctx: var, cx: real, cy: real): void {
        const ix = Math.round(cx);
        const iy = Math.round(cy);
        ctx.fillStyle = weatherPopup.isDarkMode ? "rgba(218, 174, 102, 0.34)" : "rgba(244, 210, 146, 0.42)";
        ctx.fillRect(ix, iy - 3, 1, 7);
        ctx.fillRect(ix - 2, iy - 2, 1, 1);
        ctx.fillRect(ix + 2, iy - 2, 1, 1);
        ctx.fillRect(ix - 1, iy - 1, 1, 1);
        ctx.fillRect(ix + 1, iy - 1, 1, 1);
        ctx.fillRect(ix - 3, iy, 1, 1);
        ctx.fillRect(ix + 3, iy, 1, 1);
        ctx.fillRect(ix - 1, iy + 1, 1, 1);
        ctx.fillRect(ix + 1, iy + 1, 1, 1);
        ctx.fillRect(ix - 2, iy + 2, 1, 1);
        ctx.fillRect(ix + 2, iy + 2, 1, 1);
        ctx.fillStyle = weatherPopup.isDarkMode ? "rgba(244, 214, 140, 0.50)" : "rgba(255, 232, 178, 0.62)";
        ctx.fillRect(ix, iy, 1, 1);
    }

    function drawDayMarker(ctx: var, cx: real, cy: real, lvl: int): void {
        const ix = Math.round(cx);
        const iy = Math.round(cy);
        if (lvl >= 3) {
            const star = [
                "...o...",
                "..olo..",
                "ooogooo",
                ".olylo.",
                "..ogo..",
                ".oo.oo.",
                "o.....o"
            ];
            const ox = ix - 3;
            const oy = iy - 3;
            for (let r = 0; r < star.length; r++) {
                for (let c = 0; c < star[r].length; c++) {
                    const ch = star[r][c];
                    if (ch === ".") continue;
                    ctx.fillStyle = ch === "o" ? "#5c3312" : (ch === "l" ? "#f4c95e" : (ch === "g" ? "#d5962c" : "#fff1b8"));
                    ctx.fillRect(ox + c, oy + r, 1, 1);
                }
            }
        } else if (lvl > 0) {
            const outerCol = weatherPopup.isDarkMode ? "#162b1a" : "#254a2b";
            const midCol = lvl === 2 ? "#2d7e42" : "#4b9c59";
            const specCol = lvl === 2 ? "#7fd88d" : "#a8e6b0";
            ctx.fillStyle = outerCol;
            ctx.fillRect(ix - 2, iy - 1, 5, 3);
            ctx.fillRect(ix - 1, iy - 2, 3, 5);
            ctx.fillStyle = midCol;
            ctx.fillRect(ix - 1, iy - 1, 3, 3);
            ctx.fillStyle = specCol;
            ctx.fillRect(ix - 1, iy - 1, 1, 1);
        }
    }

    function drawCalCornerFlourish(ctx: var, x: real, y: real, w: real, h: real): void {
        const x0 = Math.round(x);
        const y0 = Math.round(y);
        const x1 = Math.round(x + w - 1);
        const y1 = Math.round(y + h - 1);
        ctx.fillStyle = weatherPopup.alCalCornerTick;
        ctx.fillRect(x0 + 2, y0 + 2, 4, 1);
        ctx.fillRect(x0 + 2, y0 + 2, 1, 4);
        ctx.fillRect(x0 + 4, y0 + 4, 1, 1);
        ctx.fillRect(x1 - 5, y1 - 2, 4, 1);
        ctx.fillRect(x1 - 2, y1 - 5, 1, 4);
        ctx.fillRect(x1 - 4, y1 - 4, 1, 1);
    }

    // === Рисовалки приборов погодной карточки ===
    function drawWeatherCornerScroll(ctx: var, x: real, y: real, flipX: bool, flipY: bool): void {
        const wp = weatherPopup;
        const rows = [
            "ooooooo..oo",
            "orrlllo.olo",
            "orrmddoo.o.",
            "olmd..o....",
            "olmo.......",
            "olo........",
            "oo.........",
            ".o.o.......",
            "o.o........",
            "oo........."
        ];
        const H = rows.length;
        const W = rows[0].length;
        for (let r = 0; r < H; r++) {
            for (let c = 0; c < W; c++) {
                const ch = rows[r][c];
                if (ch === ".") continue;
                const dx = flipX ? (W - 1 - c) : c;
                const dy = flipY ? (H - 1 - r) : r;
                ctx.fillStyle = ch === "o" ? wp.alUmber
                    : (ch === "r" ? wp.alBrassRim
                    : (ch === "l" ? wp.alBrassLight
                    : (ch === "m" ? wp.alBrassMid : wp.alBrassDark)));
                ctx.fillRect(Math.round(x + dx), Math.round(y + dy), 1, 1);
            }
        }
    }

    function drawCompassCrown(ctx: var, w: real, h: real): void {
        const wp = weatherPopup;
        const cx = Math.floor(w * 0.5);
        const cy = 11;

        function px(x, y, rw, rh, col) {
            ctx.fillStyle = col;
            ctx.fillRect(Math.round(x), Math.round(y), Math.round(rw), Math.round(rh));
        }

        px(2, 10, 12, 6, wp.alUmber);
        px(3, 11, 10, 4, wp.alBrassDark);
        px(3, 11, 10, 1, wp.alBrassRim);
        px(4, 12, 8, 2, wp.alBrassMid);
        px(1, 12, 3, 2, wp.alUmber);
        px(2, 12, 2, 1, wp.alBrassLight);

        px(w - 14, 10, 12, 6, wp.alUmber);
        px(w - 13, 11, 10, 4, wp.alBrassDark);
        px(w - 13, 11, 10, 1, wp.alBrassRim);
        px(w - 12, 12, 8, 2, wp.alBrassMid);
        px(w - 4, 12, 3, 2, wp.alUmber);
        px(w - 4, 12, 2, 1, wp.alBrassLight);

        px(cx - 8, cy + 9, 17, 2, "rgba(22, 9, 4, 0.42)");

        px(cx - 10, cy - 8, 21, 17, wp.alUmber);
        px(cx - 8, cy - 10, 17, 21, wp.alUmber);
        px(cx - 9, cy - 9, 19, 19, wp.alUmber);

        px(cx - 9, cy - 7, 19, 15, wp.alBrassDark);
        px(cx - 7, cy - 9, 15, 19, wp.alBrassDark);
        px(cx - 8, cy - 8, 17, 17, wp.alBrassMid);
        px(cx - 7, cy - 9, 15, 1, wp.alBrassRim);
        px(cx - 9, cy - 7, 1, 15, wp.alBrassRim);

        px(cx - 7, cy - 6, 15, 13, wp.alUmber);
        px(cx - 6, cy - 7, 13, 15, wp.alUmber);
        px(cx - 6, cy - 5, 13, 11, "#1e1612");
        px(cx - 5, cy - 6, 11, 13, "#1e1612");
        px(cx - 4, cy - 4, 9, 9, "#2a201a");

        px(cx - 6, cy, 2, 1, wp.alBrassMid);
        px(cx + 5, cy, 2, 1, wp.alBrassMid);
        px(cx, cy + 5, 1, 2, wp.alBrassMid);

        px(cx - 1, cy - 6, 1, 4, "#f9e3ad");
        px(cx + 1, cy - 6, 1, 4, "#f9e3ad");
        px(cx, cy - 5, 1, 1, "#f9e3ad");
        px(cx, cy - 4, 1, 1, "#f9e3ad");

        px(cx, cy - 2, 1, 2, "#e0482d");
        px(cx - 1, cy - 1, 3, 2, "#a93521");
        px(cx, cy - 1, 1, 1, "#ff9975");
        px(cx, cy + 1, 1, 3, "#e9dcc0");
        px(cx - 1, cy + 1, 3, 1, "#cbb38a");

        px(cx, cy, 1, 1, "#fff5cc");
    }

    // Зеркальный (реверсивный) латунный термометр для левого угла: трубка слева, шкала справа
    function drawBrassThermometerReversed(ctx: var, w: real, h: real, tempVal: real): void {
        const wp = weatherPopup;
        const tubeCx = 14;
        const tubeTop = 14;
        const tubeBot = 102;
        const tubeSpan = tubeBot - tubeTop;
        const bulbCy = 120;

        const clamped = Math.max(-20.0, Math.min(20.0, isNaN(tempVal) ? 0.0 : tempVal));
        const frac = (clamped + 20.0) / 40.0;
        const fillTop = Math.round(tubeBot - frac * tubeSpan);
        const isFrost = tempVal < 0;

        const fluidDark  = isFrost ? "#244970" : "#7a1b12";
        const fluidMid   = isFrost ? "#3b76aa" : "#bf3620";
        const fluidHi    = isFrost ? "#85c7f2" : "#f07c48";
        const fluidGlint = isFrost ? "#e1f4ff" : "#ffd6b0";

        function r(x, y, rw, rh, col) {
            ctx.fillStyle = col;
            ctx.fillRect(Math.round(x), Math.round(y), Math.round(rw), Math.round(rh));
        }

        // Полупрозрачная шкала справа от трубки
        r(20, 8, 30, 102, "rgba(24, 12, 6, 0.62)");
        r(49, 8, 1, 102, wp.alBrassMid);
        r(20, 8, 30, 1, wp.alBrassLight);
        r(20, 109, 30, 1, wp.alBrassDark);
        r(47, 10, 1, 1, wp.alBrassRim);
        r(47, 107, 1, 1, wp.alBrassRim);

        // Латунные обоймы крепления трубки
        r(tubeCx - 9, 9, 19, 4, wp.alUmber);
        r(tubeCx - 8, 10, 17, 2, wp.alBrassMid);
        r(tubeCx - 8, 10, 17, 1, wp.alBrassRim);

        r(tubeCx - 11, bulbCy - 4, 23, 8, wp.alUmber);
        r(tubeCx - 10, bulbCy - 3, 21, 6, wp.alBrassDark);
        r(tubeCx - 10, bulbCy - 3, 21, 2, wp.alBrassLight);
        r(tubeCx - 9, bulbCy - 3, 19, 1, wp.alBrassRim);
        r(tubeCx - 12, bulbCy - 2, 2, 4, wp.alUmber);
        r(tubeCx - 11, bulbCy - 1, 1, 2, wp.alBrassRim);
        r(tubeCx + 11, bulbCy - 2, 2, 4, wp.alUmber);
        r(tubeCx + 11, bulbCy - 1, 1, 2, wp.alBrassLight);

        // Верхний латунный шпиль
        r(tubeCx - 3, 1, 7, 10, wp.alUmber);
        r(tubeCx - 1, 0, 3, 2, wp.alUmber);
        r(tubeCx - 2, 2, 5, 8, wp.alBrassMid);
        r(tubeCx - 2, 2, 2, 8, wp.alBrassRim);
        r(tubeCx, 1, 1, 2, wp.alBrassRim);
        r(tubeCx + 2, 2, 1, 8, wp.alBrassDark);

        // Оправа стеклянной трубки
        r(tubeCx - 5, 11, 11, 103, wp.alUmber);
        r(tubeCx - 4, 12, 9, 101, wp.alBrassDark);
        r(tubeCx - 4, 12, 1, 101, wp.alBrassLight);
        r(tubeCx + 4, 12, 1, 101, wp.alWoodDark);

        // Стеклянный канал и блик
        r(tubeCx - 3, tubeTop - 1, 7, tubeSpan + 16, "#141215");
        r(tubeCx - 2, tubeTop, 5, tubeSpan + 14, "#242228");
        r(tubeCx - 2, tubeTop + 1, 1, tubeSpan + 10, "rgba(255, 244, 224, 0.28)");

        // Золотая отметка 0°
        r(tubeCx - 7, 58, 15, 1, "rgba(244, 214, 140, 0.72)");

        // Риски шкалы справа от трубки
        for (let t = -20; t <= 20; t += 5) {
            const ty = Math.round(tubeBot - ((t + 20.0) / 40.0) * tubeSpan);
            const major = (t % 10 === 0);
            const tw = major ? 5 : 3;
            r(tubeCx + 5, ty, tw, 1, t === 0 ? wp.alBrassRim : (major ? "#f6e5c0" : wp.alBrassMid));
        }

        // Столбик жидкости
        const neckBot = bulbCy - 6;
        if (fillTop < neckBot) {
            r(tubeCx - 2, fillTop, 5, neckBot - fillTop, fluidDark);
            r(tubeCx - 1, fillTop, 3, neckBot - fillTop, fluidMid);
            r(tubeCx - 1, fillTop, 1, neckBot - fillTop, fluidHi);
            r(tubeCx - 1, fillTop, 2, 1, fluidGlint);
        }

        // Латунная колба-резервуар снизу
        r(tubeCx - 8, bulbCy - 6, 17, 13, wp.alUmber);
        r(tubeCx - 6, bulbCy - 8, 13, 17, wp.alUmber);
        r(tubeCx - 7, bulbCy - 7, 15, 15, wp.alUmber);

        r(tubeCx - 7, bulbCy - 5, 15, 11, wp.alBrassDark);
        r(tubeCx - 5, bulbCy - 7, 11, 15, wp.alBrassDark);
        r(tubeCx - 6, bulbCy - 6, 13, 13, wp.alBrassMid);
        r(tubeCx - 5, bulbCy - 7, 11, 1, wp.alBrassRim);
        r(tubeCx - 7, bulbCy - 5, 1, 11, wp.alBrassRim);

        r(tubeCx - 5, bulbCy - 4, 11, 9, wp.alUmber);
        r(tubeCx - 4, bulbCy - 5, 9, 11, wp.alUmber);
        r(tubeCx - 4, bulbCy - 3, 9, 7, fluidDark);
        r(tubeCx - 3, bulbCy - 4, 7, 9, fluidDark);
        r(tubeCx - 3, bulbCy - 3, 7, 7, fluidMid);
        r(tubeCx - 3, bulbCy - 3, 3, 4, fluidHi);
        r(tubeCx - 2, bulbCy - 3, 2, 2, fluidGlint);

        // Нижняя капля-наконечник
        r(tubeCx - 2, bulbCy + 8, 5, 3, wp.alUmber);
        r(tubeCx - 1, bulbCy + 9, 3, 3, wp.alUmber);
        r(tubeCx - 1, bulbCy + 9, 2, 2, wp.alBrassLight);
        r(tubeCx, bulbCy + 11, 1, 1, wp.alBrassDark);
    }

    function drawAstroSun(ctx: var, cx: real, cy: real): void {
        const ix = Math.round(cx);
        const iy = Math.round(cy);
        ctx.fillStyle = "rgba(245, 198, 92, 0.24)";
        ctx.fillRect(ix - 7, iy - 5, 15, 11);
        ctx.fillRect(ix - 5, iy - 7, 11, 15);
        ctx.fillStyle = "rgba(255, 224, 130, 0.34)";
        ctx.fillRect(ix - 5, iy - 5, 11, 11);

        const rows = [
            "....r....",
            ".r..r..r.",
            "..ogggo..",
            ".ogllggo.",
            "rrglylgrr",
            ".ogllggo.",
            "..ogggo..",
            ".r..r..r.",
            "....r...."
        ];
        const ox = ix - 4;
        const oy = iy - 4;
        for (let r = 0; r < rows.length; r++) {
            for (let c = 0; c < rows[r].length; c++) {
                const ch = rows[r][c];
                if (ch === ".") continue;
                ctx.fillStyle = ch === "r" ? "#e5a33b"
                    : (ch === "o" ? "#7a4114"
                    : (ch === "g" ? "#d9922c"
                    : (ch === "l" ? "#f9d678" : "#fff7d1")));
                ctx.fillRect(ox + c, oy + r, 1, 1);
            }
        }
    }

    function drawAstroMoon(ctx: var, cx: real, cy: real): void {
        const ix = Math.round(cx);
        const iy = Math.round(cy);
        ctx.fillStyle = "rgba(220, 200, 150, 0.20)";
        ctx.fillRect(ix - 6, iy - 5, 13, 11);
        ctx.fillRect(ix - 5, iy - 6, 11, 13);

        const rows = [
            "..oooo...",
            ".olllyo..",
            "olllmo...",
            "olllm....",
            "olllmo...",
            ".olllyo..",
            "..oooo..."
        ];
        const ox = ix - 4;
        const oy = iy - 3;
        for (let r = 0; r < rows.length; r++) {
            for (let c = 0; c < rows[r].length; c++) {
                const ch = rows[r][c];
                if (ch === ".") continue;
                ctx.fillStyle = ch === "o" ? "#4b3822"
                    : (ch === "m" ? "#c9a86b"
                    : (ch === "l" ? "#f2dfb3" : "#fff7df"));
                ctx.fillRect(ox + c, oy + r, 1, 1);
            }
        }
    }

    function drawAstroDial(ctx: var, w: real, h: real, hourVal: int, isHover: bool): void {
        const wp = weatherPopup;
        const W = Math.floor(w);
        const H = Math.floor(h);
        if (W < 60 || H < 40) return;

        function f(x, y, rw, rh, col) {
            ctx.fillStyle = col;
            ctx.fillRect(Math.round(x), Math.round(y), Math.round(rw), Math.round(rh));
        }

        f(0, 0, W, 1, wp.alUmber);
        f(0, 1, W, 1, wp.alBrassRim);
        f(0, 2, W, 1, wp.alBrassMid);
        f(0, 3, W, 1, wp.alBrassDark);
        f(0, 4, W, 1, wp.alUmber);

        const bgGrad = ctx.createLinearGradient(0, 5, 0, H - 2);
        bgGrad.addColorStop(0.0, "#12131c");
        bgGrad.addColorStop(0.45, "#1b1718");
        bgGrad.addColorStop(0.75, "#231912");
        bgGrad.addColorStop(1.0, "#140c08");
        ctx.fillStyle = bgGrad;
        ctx.fillRect(0, 5, W, H - 7);

        f(0, 5, 1, H - 5, wp.alBrassDark);
        f(W - 1, 5, 1, H - 5, wp.alBrassDark);
        f(0, H - 2, W, 1, wp.alBrassMid);
        f(0, H - 1, W, 1, wp.alUmber);
        f(3, 7, W - 6, 1, "rgba(223, 169, 85, 0.25)");
        f(3, H - 15, W - 6, 1, "rgba(223, 169, 85, 0.22)");

        f(3, 7, 2, 2, wp.alBrassLight);
        f(W - 5, 7, 2, 2, wp.alBrassLight);

        const constA = [[22, 16], [36, 12], [48, 19], [60, 14]];
        const constB = [[186, 13], [201, 18], [218, 12], [233, 21]];
        ctx.strokeStyle = "rgba(232, 186, 98, 0.24)";
        ctx.lineWidth = 1;
        ctx.beginPath();
        for (let i = 0; i < constA.length - 1; i++) {
            ctx.moveTo(constA[i][0] + 0.5, constA[i][1] + 0.5);
            ctx.lineTo(constA[i + 1][0] + 0.5, constA[i + 1][1] + 0.5);
        }
        for (let i = 0; i < constB.length - 1; i++) {
            ctx.moveTo(constB[i][0] + 0.5, constB[i][1] + 0.5);
            ctx.lineTo(constB[i + 1][0] + 0.5, constB[i + 1][1] + 0.5);
        }
        ctx.stroke();

        const stars = constA.concat(constB).concat([
            [92, 12], [110, 21], [156, 14], [172, 24],
            [12, 27], [244, 15], [74, 24], [228, 36]
        ]);
        for (let i = 0; i < stars.length; i++) {
            const sx = stars[i][0];
            const sy = stars[i][1];
            f(sx, sy, 1, 1, i < 8 ? "#fae2a0" : "rgba(244, 214, 140, 0.55)");
            if (i === 1 || i === 5 || i === 8) {
                f(sx - 1, sy, 3, 1, "rgba(255, 240, 194, 0.28)");
                f(sx, sy - 1, 1, 3, "rgba(255, 240, 194, 0.28)");
            }
        }

        const trackX0 = 18.0;
        const trackW = Math.max(20.0, W - 36.0);
        const horizonY = 30.0;
        const amp = 13.0;

        ctx.fillStyle = "rgba(223, 169, 85, 0.14)";
        ctx.beginPath();
        const xDawn = trackX0 + (6.0 / 23.0) * trackW;
        const xDusk = trackX0 + (18.0 / 23.0) * trackW;
        ctx.moveTo(xDawn, horizonY);
        for (let s = 0; s <= 24; s++) {
            const hh = 6.0 + (s / 24.0) * 12.0;
            const px = trackX0 + (hh / 23.0) * trackW;
            const py = horizonY - Math.sin(((hh - 6.0) / 12.0) * Math.PI) * amp;
            ctx.lineTo(px, py);
        }
        ctx.lineTo(xDusk, horizonY);
        ctx.closePath();
        ctx.fill();

        ctx.fillStyle = "rgba(74, 108, 152, 0.14)";
        for (let hh = 0; hh < 23; hh++) {
            if (hh >= 6 && hh < 18) continue;
            const x1 = trackX0 + (hh / 23.0) * trackW;
            const x2 = trackX0 + ((hh + 1) / 23.0) * trackW;
            const yMid = horizonY - Math.sin(((hh + 0.5 - 6.0) / 12.0) * Math.PI) * amp;
            if (yMid > horizonY) {
                f(x1, horizonY + 1, Math.ceil(x2 - x1), Math.round(yMid - horizonY), "rgba(74, 108, 152, 0.13)");
            }
        }

        f(trackX0 - 6, horizonY, trackW + 12, 1, "rgba(218, 174, 102, 0.42)");
        f(xDawn - 1, horizonY - 1, 3, 3, wp.alBrassLight);
        f(xDawn, horizonY, 1, 1, "#fff2c6");
        f(xDusk - 1, horizonY - 1, 3, 3, wp.alBrassLight);
        f(xDusk, horizonY, 1, 1, "#fff2c6");

        for (let step = 0; step <= 69; step++) {
            const hh = (step / 69.0) * 23.0;
            const isDay = (hh >= 6.0 && hh <= 18.0);
            const px = trackX0 + (hh / 23.0) * trackW;
            const py = horizonY - Math.sin(((hh - 6.0) / 12.0) * Math.PI) * amp;
            if (step % 2 === 0 || isDay) {
                f(px, py, isDay ? 2 : 1, 1, isDay ? "rgba(244, 214, 140, 0.78)" : "rgba(170, 190, 218, 0.52)");
            }
        }

        f(trackX0 - 4, 48, trackW + 8, 1, "rgba(218, 174, 102, 0.34)");
        for (let hh = 0; hh <= 23; hh++) {
            const tx = trackX0 + (hh / 23.0) * trackW;
            const major = (hh % 6 === 0 || hh === 23);
            f(tx, major ? 45 : 47, 1, major ? 5 : 2, major ? wp.alBrassRim : "rgba(218, 174, 102, 0.36)");
        }

        const clampedH = Math.max(0, Math.min(23, hourVal));
        const activeX = trackX0 + (clampedH / 23.0) * trackW;
        const activeY = horizonY - Math.sin(((clampedH - 6.0) / 12.0) * Math.PI) * amp;
        const isDayNow = (clampedH >= 6 && clampedH < 19);

        f(activeX, 6, 1, 41, isHover ? "rgba(255, 240, 186, 0.85)" : "rgba(244, 214, 140, 0.48)");
        f(activeX - 1, 46, 3, 3, wp.alUmber);
        f(activeX, 45, 1, 4, wp.alBrassRim);

        if (isDayNow) wp.drawAstroSun(ctx, activeX, activeY);
        else wp.drawAstroMoon(ctx, activeX, activeY);
    }

    // Универсальная отрисовка чеканной кнопки для футера
    function drawAlmanacButton(ctx: var, w: real, h: real, hovered: bool, variant: string): void {
        const wp = weatherPopup;
        const W = Math.floor(w);
        const H = Math.floor(h);
        if (W < 10 || H < 10) return;

        ctx.fillStyle = "rgba(22, 9, 4, 0.28)";
        ctx.fillRect(2, H - 1, W - 4, 2);

        ctx.fillStyle = wp.alUmber;
        ctx.fillRect(1, 0, W - 2, H - 1);
        ctx.fillRect(0, 1, W, H - 3);

        const isCrimson = (variant === "crimson");
        const isBrass   = (variant === "brass");

        const rimTop = isCrimson
            ? (hovered ? "#ff9f7f" : wp.alBrassLight)
            : (hovered ? "#fff0be" : wp.alBrassRim);
        const rimMid = isCrimson
            ? (hovered ? wp.alCrimsonDark : wp.alBrassDark)
            : (hovered ? wp.alBrassMid : wp.alBrassDark);

        ctx.fillStyle = rimMid;
        ctx.fillRect(1, 1, W - 2, H - 3);
        ctx.fillStyle = rimTop;
        ctx.fillRect(1, 1, W - 2, 1);
        ctx.fillRect(1, 1, 1, H - 3);

        const g = ctx.createLinearGradient(0, 2, 0, H - 3);
        if (isCrimson) {
            if (hovered) {
                g.addColorStop(0.0, "#c8462c");
                g.addColorStop(1.0, wp.alCrimsonDark.toString());
            } else {
                g.addColorStop(0.0, wp.alCrimson.toString());
                g.addColorStop(1.0, wp.alCrimsonDark.toString());
            }
        } else if (isBrass) {
            if (hovered) {
                g.addColorStop(0.0, "#f9e09d");
                g.addColorStop(1.0, "#cf9337");
            } else {
                g.addColorStop(0.0, wp.alPlaqueTop.toString());
                g.addColorStop(1.0, wp.alPlaqueBot.toString());
            }
        } else {
            if (hovered) {
                g.addColorStop(0.0, wp.alPlaqueTop.toString());
                g.addColorStop(1.0, wp.alPlaqueBot.toString());
            } else {
                g.addColorStop(0.0, wp.alParchmentLite.toString());
                g.addColorStop(1.0, wp.alParchmentWarm.toString());
            }
        }
        ctx.fillStyle = g;
        ctx.fillRect(2, 2, W - 4, H - 5);

        ctx.fillStyle = isCrimson ? "rgba(255, 224, 198, 0.25)" : "rgba(255, 248, 222, 0.40)";
        ctx.fillRect(3, 2, W - 6, 1);
        ctx.fillStyle = isCrimson ? "rgba(24, 6, 4, 0.28)" : "rgba(74, 42, 18, 0.16)";
        ctx.fillRect(3, H - 4, W - 6, 1);

        // Крошечные латунные заклёпки на широких кнопках
        if (W >= 54) {
            ctx.fillStyle = isCrimson ? wp.alBrassRim : wp.alBrassDark;
            ctx.fillRect(4, Math.floor(H * 0.5) - 1, 2, 2);
            ctx.fillRect(W - 6, Math.floor(H * 0.5) - 1, 2, 2);
            ctx.fillStyle = isCrimson ? "#fff4cf" : wp.alBrassRim;
            ctx.fillRect(4, Math.floor(H * 0.5) - 1, 1, 1);
            ctx.fillRect(W - 6, Math.floor(H * 0.5) - 1, 1, 1);
        }
    }

    Component.onCompleted: {
        lastUserProc.running = true;
    }

    Component.onDestruction: {
        tickTimer.stop();
        stopProcTimer.stop();
        sceneFlashTimer.stop();
        openAnim.stop();
        closeAnim.stop();
        switchPulseAnim.stop();
        if (pasteProc.running) pasteProc.running = false;
        if (ghProc.running) ghProc.running = false;
        if (lastUserProc.running) lastUserProc.running = false;
        if (daemonProc.running) {
            sendCmd("quit");
            daemonProc.running = false;
        }
    }

    Connections {
        target: weatherPopup.barWindow
        function onShownChanged(): void {
            if (!weatherPopup.barWindow.shown && weatherPopup.open) weatherPopup.hide();
        }
    }

    HyprlandFocusGrab {
        id: focusGrab
        windows: [weatherPopup]
        active: weatherPopup.open
        onCleared: {
            if (weatherPopup.open) weatherPopup.hide();
        }
    }

    Process {
        id: lastUserProc
        command: ["python3", weatherPopup.ghHelper, "--last"]
        stdout: StdioCollector {
            onStreamFinished: {
                const saved = weatherPopup.sanitizeNick(String(text || ""));
                if (saved !== "" && weatherPopup.githubNick === "") {
                    weatherPopup.githubNick = saved;
                    nickInput.text = saved;
                    if (weatherPopup.open) {
                        weatherPopup.loadGithubGraph(saved, false);
                    } else {
                        weatherPopup.graphStatus = "Saved: @" + saved;
                    }
                }
            }
        }
    }

    Process {
        id: ghProc
        command: []
        stdout: StdioCollector {
            onStreamFinished: {
                weatherPopup.ghLoading = false;
                const raw = String(text || "").trim();
                if (raw === "" || raw[0] !== "{") {
                    weatherPopup.graphStatus = "Fetch error";
                    return;
                }
                try {
                    const d = JSON.parse(raw);
                    if (!d.ok) {
                        weatherPopup.contribLevels = ({});
                        weatherPopup.contribCounts = ({});
                        weatherPopup.ghLoadedNick = "";
                        weatherPopup.ghLoadedYear = -1;
                        weatherPopup.graphStatus = String(d.error || "Failed to load");
                        return;
                    }
                    weatherPopup.contribLevels = d.levels || ({});
                    weatherPopup.contribCounts = d.counts || ({});
                    weatherPopup.ghTotal = Number(d.total || 0);
                    weatherPopup.ghStreak = Number(d.currentStreak || 0);
                    weatherPopup.ghBestStreak = Number(d.longestStreak || 0);
                    weatherPopup.ghActivePct = Number(d.activePct || 0);
                    weatherPopup.ghLoadedNick = String(d.user || weatherPopup.githubNick);
                    weatherPopup.ghLoadedYear = Number(d.year || weatherPopup.viewYear);
                    weatherPopup.graphStatus =
                        weatherPopup.formatWithCommas(weatherPopup.ghTotal)
                        + " in " + weatherPopup.ghLoadedYear
                        + " \u2022 Streak: " + weatherPopup.ghStreak + "d"
                        + " \u2022 Best: " + weatherPopup.ghBestStreak + "d"
                        + " \u2022 Active: " + weatherPopup.ghActivePct + "%"
                        + (d.stale ? " (cached)" : "");
                } catch (e) {
                    weatherPopup.graphStatus = "Parse error";
                }
            }
        }
    }

    Process {
        id: pasteProc
        command: ["wl-paste", "--no-newline"]
        stdout: StdioCollector {
            onStreamFinished: {
                const clip = String(text || "").replace(/[\r\n]+/g, "").trim();
                if (clip !== "") {
                    nickInput.forceActiveFocus();
                    nickInput.insert(nickInput.cursorPosition, clip);
                }
            }
        }
    }

    anchor.window: weatherPopup.barWindow
    anchor.rect.x: Math.max(4, Math.round(weatherPopup.anchorItem.x + (weatherPopup.anchorItem.width - weatherPopup.totalW) * 0.5))
    anchor.rect.y: Math.round(weatherPopup.anchorItem.y + 38)

    implicitWidth: totalW
    implicitHeight: totalH + 16
    visible: open || animProg > 0.005
    color: "transparent"

    NumberAnimation {
        id: openAnim
        target: weatherPopup
        property: "animProg"
        from: weatherPopup.animProg
        to: 1.0
        duration: weatherPopup.ui.uiDur(360)
        easing.type: Easing.OutBack
        easing.overshoot: 1.24
    }

    NumberAnimation {
        id: closeAnim
        target: weatherPopup
        property: "animProg"
        from: weatherPopup.animProg
        to: 0.0
        duration: weatherPopup.ui.uiDur(210)
        easing.type: Easing.InCubic
    }

    ParallelAnimation {
        id: switchPulseAnim
        NumberAnimation {
            target: weatherPopup
            property: "switchScale"
            from: 1.028
            to: 1.0
            duration: weatherPopup.ui.uiDur(170)
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            target: weatherPopup
            property: "switchOpacity"
            from: 0.78
            to: 1.0
            duration: weatherPopup.ui.uiDur(150)
            easing.type: Easing.OutQuad
        }
    }

    Timer {
        id: sceneFlashTimer
        interval: 1200
        repeat: false
        onTriggered: weatherPopup.sceneFlashActive = false
    }

    Process {
        id: daemonProc
        command: []
        stdinEnabled: true

        stdout: SplitParser {
            onRead: function(line) {
                const raw = String(line || "").trim();
                if (!raw || raw[0] !== "{") return;
                try {
                    const d = JSON.parse(raw);
                    if (d.frame) weatherPopup.framePath = "file://" + d.frame;
                    if (d.city !== undefined) weatherPopup.city = String(d.city);
                    if (d.desc !== undefined) weatherPopup.desc = String(d.desc);
                    if (d.hourLabel !== undefined) weatherPopup.hourLabel = String(d.hourLabel);
                    if (d.hour !== undefined) weatherPopup.curHour = Number(d.hour);
                    if (d.temp !== undefined) weatherPopup.curTemp = Number(d.temp);
                    if (d.scene !== undefined) {
                        const sc = String(d.scene);
                        if (weatherPopup._pendingScene === "" || weatherPopup._pendingScene === sc) {
                            weatherPopup._pendingScene = "";
                            const idx = weatherPopup.sceneList.indexOf(sc);
                            if (idx >= 0) weatherPopup.sceneIndex = idx;
                            weatherPopup.activeScene = sc;
                        }
                    }
                    if (d.wet !== undefined) weatherPopup.isWet = Boolean(d.wet);
                    if (d.inkBg) weatherPopup.inkBg = d.inkBg;
                    if (d.inkText) weatherPopup.inkText = d.inkText;
                    if (d.inkDim) weatherPopup.inkDim = d.inkDim;
                } catch (e) {}
            }
        }
    }

    Timer {
        id: tickTimer
        interval: weatherPopup.isWet ? 80 : 125
        repeat: true
        running: weatherPopup.open && daemonProc.running && !weatherPopup.ui.perfMode
        onTriggered: weatherPopup.sendCmd("tick")
    }

    Timer {
        id: stopProcTimer
        interval: 220
        repeat: false
        onTriggered: {
            if (!weatherPopup.open && daemonProc.running) daemonProc.running = false;
        }
    }

    // --- Основной контейнер с пружинным выездом сверху вниз ---
    Item {
        id: cardRoot
        width: weatherPopup.totalW
        height: weatherPopup.totalH
        opacity: Math.max(0.0, Math.min(1.0, weatherPopup.animProg * 1.45))

        transform: [
            Scale {
                origin.x: cardRoot.width * 0.5
                origin.y: 0
                xScale: 0.90 + 0.10 * weatherPopup.animProg
                yScale: 0.76 + 0.24 * weatherPopup.animProg
            },
            Translate {
                y: (1.0 - weatherPopup.animProg) * -30
            }
        ]

        // 1. ВНЕШНЯЯ РЕЗНАЯ ДЕРЕВЯННО-ЛАТУННАЯ РАМА + ПЕРГАМЕНТНАЯ ОСНОВА
        Canvas {
            id: frameCanvas
            anchors.fill: parent
            z: 0
            renderStrategy: Canvas.Cooperative
            readonly property bool darkFlag: weatherPopup.isDarkMode
            onDarkFlagChanged: requestPaint()
            Component.onCompleted: requestPaint()

            onPaint: {
                const ctx = getContext("2d");
                ctx.reset();
                ctx.imageSmoothingEnabled = false;

                const wp = weatherPopup;
                const x0 = wp.bleedPad;
                const y0 = wp.bleedPad;
                const W = wp.boxW;
                const H = wp.boxH;
                const x1 = x0 + W - 1;
                const y1 = y0 + H - 1;
                const hdrTop = y0 + 3;
                const hdrBot = hdrTop + wp.headerH;
                const parchX = x0 + wp.framePad;
                const parchY = hdrBot + 4;
                const parchW = W - wp.framePad * 2;
                const parchH = H - (parchY - y0) - wp.framePad;

                function r(x, y, rw, rh, col) {
                    ctx.fillStyle = col;
                    ctx.fillRect(x, y, rw, rh);
                }

                r(x0 + 5, y1 + 1, W - 10, 3, "rgba(22, 10, 4, 0.42)");
                r(x0 + 7, y1 + 4, W - 14, 2, "rgba(22, 10, 4, 0.22)");
                r(x0 + 10, y1 + 6, W - 20, 2, "rgba(22, 10, 4, 0.10)");

                r(x0 + 3, y0,     W - 6, H,     wp.alUmber);
                r(x0,     y0 + 3, W,     H - 6, wp.alUmber);
                r(x0 + 1, y0 + 2, W - 2, H - 4, wp.alUmber);
                r(x0 + 2, y0 + 1, W - 4, H - 2, wp.alUmber);

                r(x0 + 2, y0 + 2, W - 4, H - 4, wp.alWoodMid);
                r(x0 + 3, y0 + 1, W - 6, 2,     wp.alWoodLight);
                r(x0 + 1, y0 + 3, 2,     H - 6, wp.alWoodLight);
                r(x0 + 3, y1 - 2, W - 6, 2,     wp.alWoodDark);
                r(x1 - 2, y0 + 3, 2,     H - 6, wp.alWoodDark);

                wp.drawWoodGrain(ctx, x0 + 3, hdrTop, W - 6, wp.headerH, true);
                wp.drawWoodGrain(ctx, x0 + 3, parchY + parchH, W - 6, wp.framePad - 2, true);
                wp.drawWoodGrain(ctx, x0 + 3, parchY, wp.framePad - 3, parchH, false);
                wp.drawWoodGrain(ctx, x1 - wp.framePad + 1, parchY, wp.framePad - 3, parchH, false);

                r(x0 + 3, y0 + 1, W - 6, 1, wp.alBrassLight);
                r(x0 + 3, y0 + 2, W - 6, 1, wp.alBrassMid);
                r(x0 + 2, y0 + 3, 1, H - 6, wp.alBrassLight);
                r(x0 + 3, y0 + 3, 1, H - 6, wp.alBrassDark);
                r(x0 + 3, y1 - 1, W - 6, 1, wp.alBrassDark);
                r(x1 - 1, y0 + 3, 1, H - 6, wp.alBrassDark);
                r(x1 - 2, y0 + 3, 1, H - 6, wp.alBrassMid);

                r(parchX - 2, parchY - 2, parchW + 4, parchH + 4, wp.alUmber);
                r(parchX - 1, parchY - 1, parchW + 2, parchH + 2, wp.alBrassMid);
                r(parchX,     parchY - 1, parchW,     1,          wp.alBrassRim);
                r(parchX - 1, parchY,     1,          parchH,     wp.alBrassRim);
                r(parchX,     parchY + parchH, parchW, 1,         wp.alBrassDark);
                r(parchX + parchW, parchY, 1,         parchH,     wp.alBrassDark);

                r(x0 + 3, hdrBot,     W - 6, 1, wp.alUmber);
                r(x0 + 3, hdrBot + 1, W - 6, 1, wp.alBrassRim);
                r(x0 + 3, hdrBot + 2, W - 6, 1, wp.alBrassMid);
                r(x0 + 3, hdrBot + 3, W - 6, 1, wp.alBrassDark);

                wp.drawParchmentTexture(ctx, parchX, parchY, parchW, parchH);

                r(parchX, parchY, parchW, 2, "rgba(38, 19, 9, 0.24)");
                r(parchX, parchY + 2, parchW, 2, "rgba(38, 19, 9, 0.10)");

                const sideYs = [parchY + 52, parchY + Math.round(parchH * 0.5), parchY + parchH - 52];
                for (let i = 0; i < sideYs.length; i++) {
                    const sy = sideYs[i];
                    r(x0 + 5, sy, 3, 3, wp.alUmber);
                    r(x0 + 5, sy, 2, 2, wp.alBrassLight);
                    r(x0 + 5, sy, 1, 1, wp.alBrassRim);
                    r(x1 - 7, sy, 3, 3, wp.alUmber);
                    r(x1 - 7, sy, 2, 2, wp.alBrassLight);
                    r(x1 - 7, sy, 1, 1, wp.alBrassRim);
                }
                const botXs = [x0 + 88, x0 + Math.round(W * 0.5), x1 - 90];
                for (let i = 0; i < botXs.length; i++) {
                    const bx = botXs[i];
                    r(bx, y1 - 7, 3, 3, wp.alUmber);
                    r(bx, y1 - 7, 2, 2, wp.alBrassLight);
                    r(bx, y1 - 7, 1, 1, wp.alBrassRim);
                }

                wp.drawRosette(ctx, x0 + 6, y1 - 6, 5);
                wp.drawRosette(ctx, x1 - 6, y1 - 6, 5);

                wp.drawAlmanacOak(ctx, x0 - 4, y0 - 4, "olive", false, false);
                wp.drawAlmanacOak(ctx, x1 - 5, y0 - 4, "gold", true, false);
                wp.drawAlmanacBerries(ctx, x0 - 3, y1 - 12);
                wp.drawAlmanacOak(ctx, x0 + 6, y1 - 3, "gold", false, true);
                wp.drawAlmanacMaple(ctx, x1 - 9, y1 - 6, "orange", true, true);
                wp.drawAlmanacOak(ctx, x1 - 19, y1 - 3, "olive", true, true);
            }
        }

        // 2. ВЕРХНЯЯ РЕЗНАЯ ШАПКА
        Item {
            id: headerBand
            x: weatherPopup.bleedPad + 3
            y: weatherPopup.bleedPad + 3
            width: weatherPopup.boxW - 6
            height: weatherPopup.headerH
            z: 20

            Canvas {
                id: headerArtCanvas
                anchors.fill: parent
                renderStrategy: Canvas.Cooperative
                readonly property bool darkFlag: weatherPopup.isDarkMode
                readonly property real pLeft: headerPlaque.x
                readonly property real pWidth: headerPlaque.width
                readonly property real closeX: hdrCloseBtn.x

                onDarkFlagChanged: requestPaint()
                onPLeftChanged: requestPaint()
                onPWidthChanged: requestPaint()
                onCloseXChanged: requestPaint()
                onWidthChanged: requestPaint()
                Component.onCompleted: requestPaint()

                onPaint: {
                    const ctx = getContext("2d");
                    ctx.reset();
                    ctx.imageSmoothingEnabled = false;
                    const wp = weatherPopup;

                    wp.drawRosette(ctx, 13, 19, 9);

                    const leftLatEnd = Math.round(headerPlaque.x - 24);
                    if (leftLatEnd > 28) {
                        wp.drawDiamondLattice(ctx, 27, 7, leftLatEnd - 27, 24);
                    }

                    const rightLatStart = Math.round(headerPlaque.x + headerPlaque.width + 26);
                    const rightLatEnd = Math.round(hdrCloseBtn.x - 8);
                    if (rightLatEnd > rightLatStart + 12) {
                        wp.drawDiamondLattice(ctx, rightLatStart, 7, rightLatEnd - rightLatStart, 24);
                    }

                    wp.drawScrollCurl(ctx, headerPlaque.x - 32, 14, false);
                    wp.drawScrollCurl(ctx, headerPlaque.x + headerPlaque.width + 31, 14, true);
                }
            }

            Item {
                id: headerPlaque
                anchors.centerIn: parent
                width: Math.max(168, headerTitleText.implicitWidth + 46)
                height: 24
                z: 4

                Canvas {
                    anchors.fill: parent
                    renderStrategy: Canvas.Cooperative
                    readonly property bool darkFlag: weatherPopup.isDarkMode
                    onDarkFlagChanged: requestPaint()
                    onWidthChanged: requestPaint()
                    Component.onCompleted: requestPaint()

                    onPaint: {
                        const ctx = getContext("2d");
                        ctx.reset();
                        ctx.imageSmoothingEnabled = false;
                        const wp = weatherPopup;
                        const W = Math.floor(width);
                        const H = Math.floor(height);

                        ctx.fillStyle = "rgba(18, 8, 4, 0.36)";
                        ctx.fillRect(2, H - 1, W - 4, 2);

                        ctx.fillStyle = wp.alUmber;
                        ctx.fillRect(2, 0, W - 4, H - 1);
                        ctx.fillRect(0, 2, W, H - 5);
                        ctx.fillRect(1, 1, W - 2, H - 3);

                        ctx.fillStyle = wp.alBrassDark;
                        ctx.fillRect(2, 1, W - 4, H - 3);
                        ctx.fillStyle = wp.alBrassRim;
                        ctx.fillRect(2, 1, W - 4, 1);
                        ctx.fillRect(1, 2, 1, H - 5);
                        ctx.fillStyle = wp.alBrassMid;
                        ctx.fillRect(2, H - 3, W - 4, 1);
                        ctx.fillRect(W - 2, 2, 1, H - 5);

                        const grad = ctx.createLinearGradient(0, 2, 0, H - 3);
                        grad.addColorStop(0.0, wp.alPlaqueTop.toString());
                        grad.addColorStop(0.5, wp.alParchmentBase.toString());
                        grad.addColorStop(1.0, wp.alPlaqueBot.toString());
                        ctx.fillStyle = grad;
                        ctx.fillRect(3, 3, W - 6, H - 7);

                        ctx.fillStyle = wp.alBrassMid;
                        ctx.fillRect(4, 3, W - 8, 1);
                        ctx.fillRect(4, H - 5, W - 8, 1);

                        const rivets = [9, W - 11];
                        for (let i = 0; i < rivets.length; i++) {
                            ctx.fillStyle = wp.alBrassDark;
                            ctx.fillRect(rivets[i], 10, 3, 3);
                            ctx.fillStyle = wp.alBrassRim;
                            ctx.fillRect(rivets[i], 10, 2, 2);
                        }
                    }
                }

                Text {
                    id: headerTitleText
                    anchors.centerIn: parent
                    anchors.verticalCenterOffset: -0.5
                    text: weatherPopup.monthNames[weatherPopup.viewMonth].toUpperCase() + " " + weatherPopup.viewYear
                    textFormat: Text.PlainText
                    renderType: Text.QtRendering
                    font.family: weatherPopup.ui.uiFontDisplay
                    font.pixelSize: weatherPopup.ui.fs13
                    font.bold: true
                    font.letterSpacing: 0.9
                    color: weatherPopup.alInk
                }
            }

            Canvas {
                id: bookIconCanvas
                x: Math.round(headerPlaque.x - 20)
                y: 2
                width: 28
                height: 36
                z: 8
                renderStrategy: Canvas.Cooperative
                readonly property bool darkFlag: weatherPopup.isDarkMode
                onDarkFlagChanged: requestPaint()
                Component.onCompleted: requestPaint()

                onPaint: {
                    const ctx = getContext("2d");
                    ctx.reset();
                    ctx.imageSmoothingEnabled = false;
                    weatherPopup.drawAlmanacBook(ctx, 0, 0);
                }
            }

            Canvas {
                id: leafClusterCanvas
                x: Math.round(headerPlaque.x + headerPlaque.width - 10)
                y: -2
                width: 38
                height: 40
                z: 8
                renderStrategy: Canvas.Cooperative
                readonly property bool darkFlag: weatherPopup.isDarkMode
                onDarkFlagChanged: requestPaint()
                Component.onCompleted: requestPaint()

                onPaint: {
                    const ctx = getContext("2d");
                    ctx.reset();
                    ctx.imageSmoothingEnabled = false;
                    const wp = weatherPopup;
                    wp.drawAlmanacOak(ctx, 18, 4, "gold", false, false);
                    wp.drawAlmanacOak(ctx, 16, 17, "olive", true, true);
                    wp.drawAlmanacMaple(ctx, 4, 8, "orange", false, false);
                    wp.drawAlmanacMaple(ctx, 13, 13, "red", true, true);
                    wp.drawAlmanacBerries(ctx, 7, 22);
                    ctx.fillStyle = wp.alBrassRim;
                    ctx.fillRect(28, 22, 2, 2);
                }
            }

            Item {
                id: hdrCloseBtn
                anchors.right: parent.right
                anchors.rightMargin: 6
                anchors.verticalCenter: parent.verticalCenter
                width: 26
                height: 26
                z: 6

                Canvas {
                    anchors.fill: parent
                    renderStrategy: Canvas.Cooperative
                    readonly property bool hovered: hdrCloseMa.containsMouse
                    readonly property bool darkFlag: weatherPopup.isDarkMode
                    onHoveredChanged: requestPaint()
                    onDarkFlagChanged: requestPaint()
                    Component.onCompleted: requestPaint()

                    onPaint: {
                        const ctx = getContext("2d");
                        ctx.reset();
                        ctx.imageSmoothingEnabled = false;
                        const wp = weatherPopup;
                        const W = Math.floor(width);
                        const H = Math.floor(height);

                        ctx.fillStyle = wp.alUmber;
                        ctx.fillRect(1, 0, W - 2, H);
                        ctx.fillRect(0, 1, W, H - 2);

                        ctx.fillStyle = hdrCloseMa.containsMouse ? wp.alCrimsonDark : wp.alBrassDark;
                        ctx.fillRect(1, 1, W - 2, H - 2);
                        ctx.fillStyle = hdrCloseMa.containsMouse ? "#e8785a" : wp.alBrassRim;
                        ctx.fillRect(1, 1, W - 2, 1);
                        ctx.fillRect(1, 1, 1, H - 2);

                        ctx.fillStyle = hdrCloseMa.containsMouse ? wp.alCrimson : wp.alParchmentBase;
                        ctx.fillRect(3, 3, W - 6, H - 6);
                        ctx.fillStyle = hdrCloseMa.containsMouse ? wp.alCrimsonDark : wp.alParchmentWarm;
                        ctx.fillRect(3, H - 5, W - 6, 2);
                        ctx.fillRect(W - 5, 3, 2, H - 6);

                        ctx.fillStyle = hdrCloseMa.containsMouse ? wp.alCrimsonDark : wp.alBrassMid;
                        ctx.fillRect(4, 4, W - 8, 1);
                        ctx.fillRect(4, 4, 1, H - 8);
                    }
                }

                Text {
                    anchors.centerIn: parent
                    anchors.verticalCenterOffset: -0.5
                    text: "\u00d7"
                    textFormat: Text.PlainText
                    renderType: Text.QtRendering
                    font.family: weatherPopup.ui.uiFontMono
                    font.pixelSize: weatherPopup.ui.fs13
                    font.bold: true
                    color: hdrCloseMa.containsMouse ? "#fff6e5" : weatherPopup.alInk
                }

                MouseArea {
                    id: hdrCloseMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: weatherPopup.hide()
                }
            }
        }

        // 3. СОДЕРЖИМОЕ ПОД РЕЗНОЙ ШАПКОЙ
        ColumnLayout {
            id: contentCol
            anchors.left: parent.left
            anchors.leftMargin: weatherPopup.bleedPad + weatherPopup.framePad + weatherPopup.innerGapX
            anchors.right: parent.right
            anchors.rightMargin: weatherPopup.bleedPad + weatherPopup.framePad + weatherPopup.innerGapX
            anchors.top: parent.top
            anchors.topMargin: weatherPopup.bleedPad + 3 + weatherPopup.headerH + 8
            anchors.bottom: parent.bottom
            anchors.bottomMargin: weatherPopup.bleedPad + weatherPopup.framePad + 4
            spacing: 0
            z: 5

            // === ВЕРХНИЙ БЛОК: КАЛЕНДАРЬ СЛЕВА + ПОГОДА СПРАВА ===
            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: weatherPopup.upperH
                spacing: 8

                // === ЛЕВЫЙ БЛОК: КАЛЕНДАРЬ-АЛЬМАНАХ ===
                Item {
                    id: calCard
                    Layout.preferredWidth: weatherPopup.calW
                    Layout.preferredHeight: weatherPopup.upperH

                    Canvas {
                        id: calFrameCanvas
                        anchors.fill: parent
                        z: 0
                        renderStrategy: Canvas.Cooperative
                        readonly property bool darkFlag: weatherPopup.isDarkMode
                        onDarkFlagChanged: requestPaint()
                        onWidthChanged: requestPaint()
                        onHeightChanged: requestPaint()
                        Component.onCompleted: requestPaint()

                        onPaint: {
                            const ctx = getContext("2d");
                            ctx.reset();
                            ctx.imageSmoothingEnabled = false;
                            const wp = weatherPopup;
                            const W = Math.floor(width);
                            const H = Math.floor(height);

                            function f(x, y, rw, rh, col) {
                                ctx.fillStyle = col;
                                ctx.fillRect(x, y, rw, rh);
                            }

                            f(3, H - 1, W - 6, 2, "rgba(38, 19, 9, 0.22)");

                            f(2, 0, W - 4, H - 1, wp.alUmber);
                            f(0, 2, W, H - 5, wp.alUmber);
                            f(1, 1, W - 2, H - 3, wp.alUmber);

                            f(1, 1, W - 2, H - 3, wp.alWoodMid);
                            f(2, 1, W - 4, 2, wp.alWoodLight);
                            f(1, 2, 2, H - 5, wp.alWoodLight);
                            f(2, H - 4, W - 4, 2, wp.alWoodDark);
                            f(W - 3, 2, 2, H - 5, wp.alWoodDark);

                            f(2, 1, W - 4, 1, wp.alBrassRim);
                            f(2, 2, W - 4, 1, wp.alBrassMid);
                            f(2, 2, 1, H - 5, wp.alBrassLight);
                            f(W - 3, 2, 1, H - 5, wp.alBrassDark);
                            f(2, H - 3, W - 4, 1, wp.alBrassDark);

                            f(4, 4, W - 8, H - 9, wp.alUmber);
                            f(5, 5, W - 10, H - 11, wp.alParchmentBase);
                            f(5, 5, W - 10, 28, wp.isDarkMode ? "#322419" : "#f5e6c8");
                            f(5, 5, W - 10, 2, wp.isDarkMode ? "#3e2d1e" : "#fbf2dd");
                            f(5, H - 15, W - 10, 10, wp.alWoodDark);
                            f(5, H - 15, W - 10, 1, wp.alBrassLight);
                            f(5, H - 14, W - 10, 1, wp.alBrassDark);
                            f(5, H - 7, W - 10, 1, wp.alBrassMid);

                            const pts = [[4, 4], [W - 6, 4], [4, H - 9], [W - 6, H - 9]];
                            for (let i = 0; i < pts.length; i++) {
                                f(pts[i][0], pts[i][1], 2, 2, wp.alBrassDark);
                                f(pts[i][0], pts[i][1], 1, 1, wp.alBrassRim);
                            }
                        }
                    }

                    Canvas {
                        id: calNavDecoCanvas
                        x: 0
                        y: -3
                        width: parent.width
                        height: 38
                        z: 3
                        renderStrategy: Canvas.Cooperative
                        readonly property bool darkFlag: weatherPopup.isDarkMode
                        readonly property real bX: calBannerItem.x
                        readonly property real bW: calBannerItem.width
                        onDarkFlagChanged: requestPaint()
                        onBXChanged: requestPaint()
                        onBWChanged: requestPaint()
                        Component.onCompleted: requestPaint()

                        onPaint: {
                            const ctx = getContext("2d");
                            ctx.reset();
                            ctx.imageSmoothingEnabled = false;
                            const wp = weatherPopup;
                            const bx = Math.round(calBannerItem.x);
                            const bw = Math.round(calBannerItem.width);

                            wp.drawScrollCurl(ctx, bx - 15, 16, false);
                            wp.drawScrollCurl(ctx, bx + bw + 14, 16, true);

                            wp.drawAlmanacOak(ctx, bx - 10, 2, "olive", false, false);
                            wp.drawAlmanacOak(ctx, bx + bw + 1, 2, "gold", true, false);
                            wp.drawAlmanacOak(ctx, bx - 2, 0, "gold", false, false);
                            wp.drawAlmanacOak(ctx, bx + bw - 7, 0, "olive", true, false);

                            ctx.fillStyle = wp.alBrassMid;
                            ctx.fillRect(36, 20, 2, 2);
                            ctx.fillRect(Math.floor(width) - 38, 20, 2, 2);
                        }
                    }

                    Item {
                        id: calNavBar
                        x: 6
                        y: 6
                        width: parent.width - 12
                        height: 24
                        z: 5

                        Item {
                            id: calPrevBtn
                            anchors.left: parent.left
                            anchors.leftMargin: 3
                            anchors.verticalCenter: parent.verticalCenter
                            width: 24
                            height: 21

                            Canvas {
                                anchors.fill: parent
                                renderStrategy: Canvas.Cooperative
                                readonly property bool hovered: prevMa.containsMouse
                                readonly property bool darkFlag: weatherPopup.isDarkMode
                                onHoveredChanged: requestPaint()
                                onDarkFlagChanged: requestPaint()
                                Component.onCompleted: requestPaint()

                                onPaint: {
                                    const ctx = getContext("2d");
                                    ctx.reset();
                                    ctx.imageSmoothingEnabled = false;
                                    const wp = weatherPopup;
                                    const W = Math.floor(width);
                                    const H = Math.floor(height);
                                    ctx.fillStyle = wp.alUmber;
                                    ctx.fillRect(1, 0, W - 2, H);
                                    ctx.fillRect(0, 1, W, H - 2);
                                    ctx.fillStyle = prevMa.containsMouse ? wp.alBrassMid : wp.alBrassDark;
                                    ctx.fillRect(1, 1, W - 2, H - 2);
                                    ctx.fillStyle = wp.alBrassRim;
                                    ctx.fillRect(1, 1, W - 2, 1);
                                    ctx.fillRect(1, 1, 1, H - 2);
                                    ctx.fillStyle = prevMa.containsMouse ? wp.alPlaqueTop : wp.alParchmentBase;
                                    ctx.fillRect(3, 3, W - 6, H - 6);
                                    ctx.fillStyle = prevMa.containsMouse ? wp.alPlaqueBot : wp.alParchmentWarm;
                                    ctx.fillRect(3, H - 5, W - 6, 2);
                                    ctx.fillStyle = wp.alBrassMid;
                                    ctx.fillRect(4, 4, W - 8, 1);
                                }
                            }

                            Text {
                                anchors.centerIn: parent
                                anchors.verticalCenterOffset: -0.5
                                text: "<"
                                textFormat: Text.PlainText
                                renderType: Text.QtRendering
                                font.family: weatherPopup.ui.uiFontMono
                                font.pixelSize: weatherPopup.ui.fs11
                                font.bold: true
                                color: weatherPopup.alInk
                            }

                            MouseArea {
                                id: prevMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: weatherPopup.prevMonth()
                            }
                        }

                        Item {
                            id: calBannerItem
                            anchors.centerIn: parent
                            width: Math.max(150, Math.min(parent.width - 78, calBannerTitle.implicitWidth + 46))
                            height: 22

                            Canvas {
                                anchors.fill: parent
                                renderStrategy: Canvas.Cooperative
                                readonly property bool darkFlag: weatherPopup.isDarkMode
                                readonly property bool hovered: calTodayMa.containsMouse
                                onDarkFlagChanged: requestPaint()
                                onHoveredChanged: requestPaint()
                                onWidthChanged: requestPaint()
                                Component.onCompleted: requestPaint()

                                onPaint: {
                                    const ctx = getContext("2d");
                                    ctx.reset();
                                    ctx.imageSmoothingEnabled = false;
                                    const wp = weatherPopup;
                                    const W = Math.floor(width);
                                    const H = Math.floor(height);

                                    ctx.fillStyle = "rgba(32, 14, 6, 0.25)";
                                    ctx.fillRect(3, H - 1, W - 6, 2);

                                    ctx.fillStyle = wp.alUmber;
                                    ctx.fillRect(4, 0, W - 8, H - 1);
                                    ctx.fillRect(2, 1, W - 4, H - 3);
                                    ctx.fillRect(0, 4, W, H - 9);

                                    ctx.fillStyle = wp.alBrassDark;
                                    ctx.fillRect(4, 1, W - 8, H - 3);
                                    ctx.fillRect(1, 4, W - 2, H - 9);
                                    ctx.fillStyle = wp.alBrassRim;
                                    ctx.fillRect(4, 1, W - 8, 1);
                                    ctx.fillRect(2, 3, W - 4, 1);
                                    ctx.fillStyle = wp.alBrassMid;
                                    ctx.fillRect(4, H - 3, W - 8, 1);

                                    const grad = ctx.createLinearGradient(0, 2, 0, H - 3);
                                    grad.addColorStop(0.0, (calTodayMa.containsMouse ? wp.alPlaqueTop : wp.alParchmentLite).toString());
                                    grad.addColorStop(1.0, (calTodayMa.containsMouse ? wp.alPlaqueBot : wp.alParchmentBase).toString());
                                    ctx.fillStyle = grad;
                                    ctx.fillRect(4, 3, W - 8, H - 7);
                                    ctx.fillRect(2, 5, W - 4, H - 11);

                                    ctx.fillStyle = wp.alBrassMid;
                                    ctx.fillRect(6, 3, W - 12, 1);
                                    ctx.fillRect(6, H - 5, W - 12, 1);

                                    ctx.fillStyle = wp.alBrassDark;
                                    ctx.fillRect(5, 10, 2, 2);
                                    ctx.fillRect(W - 7, 10, 2, 2);
                                }
                            }

                            Text {
                                id: calBannerTitle
                                anchors.centerIn: parent
                                anchors.verticalCenterOffset: -0.5
                                text: weatherPopup.monthNames[weatherPopup.viewMonth].toUpperCase() + " " + weatherPopup.viewYear
                                textFormat: Text.PlainText
                                renderType: Text.QtRendering
                                font.family: weatherPopup.ui.uiFontDisplay
                                font.pixelSize: weatherPopup.ui.fs11
                                font.bold: true
                                font.letterSpacing: 0.5
                                color: weatherPopup.alInk
                            }

                            Item {
                                anchors.left: parent.left
                                anchors.leftMargin: 6
                                anchors.verticalCenter: parent.verticalCenter
                                width: 16
                                height: parent.height

                                Text {
                                    anchors.centerIn: parent
                                    text: "<"
                                    textFormat: Text.PlainText
                                    renderType: Text.QtRendering
                                    font.family: weatherPopup.ui.uiFontMono
                                    font.pixelSize: weatherPopup.ui.fs9
                                    font.bold: true
                                    color: inPrevMa.containsMouse ? weatherPopup.alCrimson : weatherPopup.alBrassDark
                                }

                                MouseArea {
                                    id: inPrevMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: weatherPopup.prevMonth()
                                }
                            }

                            Item {
                                anchors.right: parent.right
                                anchors.rightMargin: 6
                                anchors.verticalCenter: parent.verticalCenter
                                width: 16
                                height: parent.height

                                Text {
                                    anchors.centerIn: parent
                                    text: ">"
                                    textFormat: Text.PlainText
                                    renderType: Text.QtRendering
                                    font.family: weatherPopup.ui.uiFontMono
                                    font.pixelSize: weatherPopup.ui.fs9
                                    font.bold: true
                                    color: inNextMa.containsMouse ? weatherPopup.alCrimson : weatherPopup.alBrassDark
                                }

                                MouseArea {
                                    id: inNextMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: weatherPopup.nextMonth()
                                }
                            }

                            MouseArea {
                                id: calTodayMa
                                anchors.top: parent.top
                                anchors.bottom: parent.bottom
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.leftMargin: 22
                                anchors.rightMargin: 22
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: weatherPopup.jumpToToday()
                            }
                        }

                        Item {
                            id: calNextBtn
                            anchors.right: parent.right
                            anchors.rightMargin: 3
                            anchors.verticalCenter: parent.verticalCenter
                            width: 24
                            height: 21

                            Canvas {
                                anchors.fill: parent
                                renderStrategy: Canvas.Cooperative
                                readonly property bool hovered: nextMa.containsMouse
                                readonly property bool darkFlag: weatherPopup.isDarkMode
                                onHoveredChanged: requestPaint()
                                onDarkFlagChanged: requestPaint()
                                Component.onCompleted: requestPaint()

                                onPaint: {
                                    const ctx = getContext("2d");
                                    ctx.reset();
                                    ctx.imageSmoothingEnabled = false;
                                    const wp = weatherPopup;
                                    const W = Math.floor(width);
                                    const H = Math.floor(height);
                                    ctx.fillStyle = wp.alUmber;
                                    ctx.fillRect(1, 0, W - 2, H);
                                    ctx.fillRect(0, 1, W, H - 2);
                                    ctx.fillStyle = nextMa.containsMouse ? wp.alBrassMid : wp.alBrassDark;
                                    ctx.fillRect(1, 1, W - 2, H - 2);
                                    ctx.fillStyle = wp.alBrassRim;
                                    ctx.fillRect(1, 1, W - 2, 1);
                                    ctx.fillRect(1, 1, 1, H - 2);
                                    ctx.fillStyle = nextMa.containsMouse ? wp.alPlaqueTop : wp.alParchmentBase;
                                    ctx.fillRect(3, 3, W - 6, H - 6);
                                    ctx.fillStyle = nextMa.containsMouse ? wp.alPlaqueBot : wp.alParchmentWarm;
                                    ctx.fillRect(3, H - 5, W - 6, 2);
                                    ctx.fillStyle = wp.alBrassMid;
                                    ctx.fillRect(4, 4, W - 8, 1);
                                }
                            }

                            Text {
                                anchors.centerIn: parent
                                anchors.verticalCenterOffset: -0.5
                                text: ">"
                                textFormat: Text.PlainText
                                renderType: Text.QtRendering
                                font.family: weatherPopup.ui.uiFontMono
                                font.pixelSize: weatherPopup.ui.fs11
                                font.bold: true
                                color: weatherPopup.alInk
                            }

                            MouseArea {
                                id: nextMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: weatherPopup.nextMonth()
                            }
                        }
                    }

                    Item {
                        id: calWeekdayBar
                        x: 6
                        y: 33
                        width: parent.width - 12
                        height: 22
                        z: 4

                        readonly property real cellW: (width - 2) / 7.0

                        Canvas {
                            anchors.fill: parent
                            renderStrategy: Canvas.Cooperative
                            readonly property bool darkFlag: weatherPopup.isDarkMode
                            onDarkFlagChanged: requestPaint()
                            onWidthChanged: requestPaint()
                            Component.onCompleted: requestPaint()

                            onPaint: {
                                const ctx = getContext("2d");
                                ctx.reset();
                                ctx.imageSmoothingEnabled = false;
                                const wp = weatherPopup;
                                const W = Math.floor(width);
                                const H = Math.floor(height);

                                ctx.fillStyle = wp.alBurgundyUmber;
                                ctx.fillRect(0, 0, W, H);

                                const grad = ctx.createLinearGradient(0, 1, 0, H - 2);
                                grad.addColorStop(0.0, wp.alBurgundyTop.toString());
                                grad.addColorStop(1.0, wp.alBurgundyBot.toString());
                                ctx.fillStyle = grad;
                                ctx.fillRect(1, 1, W - 2, H - 2);

                                ctx.fillStyle = wp.alBurgundyHi;
                                ctx.fillRect(1, 1, W - 2, 1);
                                ctx.fillStyle = wp.alBrassRim;
                                ctx.fillRect(1, H - 2, W - 2, 1);
                                ctx.fillStyle = wp.alBrassDark;
                                ctx.fillRect(1, H - 1, W - 2, 1);

                                for (let i = 0; i < 42; i++) {
                                    const tx = 14 + ((i * 37) % Math.max(20, W - 28));
                                    const ty = 3 + ((i * 11) % (H - 7));
                                    ctx.fillStyle = i % 2 === 0 ? "rgba(255, 224, 178, 0.06)" : "rgba(24, 6, 4, 0.14)";
                                    ctx.fillRect(tx, ty, 2, 1);
                                }

                                wp.drawMiniMoon(ctx, 4, 7);
                                wp.drawMiniSun(ctx, W - 11, 7);

                                const cw = (W - 2) / 7.0;
                                for (let c = 1; c < 7; c++) {
                                    wp.drawCalFiligreeDivider(ctx, 1 + c * cw, 10);
                                }
                            }
                        }

                        Row {
                            x: 1
                            y: 1
                            width: parent.width - 2
                            height: parent.height - 3
                            spacing: 0

                            Repeater {
                                model: weatherPopup.weekDays
                                delegate: Item {
                                    id: wdCell
                                    required property string modelData
                                    required property int index
                                    width: calWeekdayBar.cellW
                                    height: parent.height

                                    Text {
                                        anchors.centerIn: parent
                                        anchors.horizontalCenterOffset: wdCell.index === 0 ? 4 : (wdCell.index === 6 ? -4 : 0)
                                        text: wdCell.modelData
                                        textFormat: Text.PlainText
                                        renderType: Text.QtRendering
                                        font.family: weatherPopup.ui.uiFontDisplay
                                        font.pixelSize: weatherPopup.ui.fs9
                                        font.bold: true
                                        font.letterSpacing: 0.4
                                        color: "#f9ebd0"
                                    }
                                }
                            }
                        }
                    }

                    Item {
                        id: calTableWrap
                        x: 6
                        y: 55
                        width: parent.width - 12
                        height: parent.height - 70
                        z: 4

                        readonly property real cellW: (width - 2) / 7.0
                        readonly property real cellH: (height - 2) / 6.0

                        Canvas {
                            id: calGridLines
                            anchors.fill: parent
                            renderStrategy: Canvas.Cooperative
                            readonly property bool darkFlag: weatherPopup.isDarkMode
                            readonly property var cellsData: weatherPopup.monthCells
                            onDarkFlagChanged: requestPaint()
                            onCellsDataChanged: requestPaint()
                            onWidthChanged: requestPaint()
                            onHeightChanged: requestPaint()
                            Component.onCompleted: requestPaint()

                            onPaint: {
                                const ctx = getContext("2d");
                                ctx.reset();
                                ctx.imageSmoothingEnabled = false;
                                const wp = weatherPopup;
                                const W = Math.floor(width);
                                const H = Math.floor(height);
                                if (W < 20 || H < 40) return;

                                ctx.fillStyle = wp.alUmber;
                                ctx.fillRect(0, 0, W, H);
                                ctx.fillStyle = wp.alParchmentBase;
                                ctx.fillRect(1, 1, W - 2, H - 2);

                                const cells = weatherPopup.monthCells || [];
                                for (let idx = 0; idx < 42; idx++) {
                                    const c = idx % 7;
                                    const r = Math.floor(idx / 7);
                                    const x0 = 1 + Math.round(c * calTableWrap.cellW);
                                    const y0 = 1 + Math.round(r * calTableWrap.cellH);
                                    const cw = (1 + Math.round((c + 1) * calTableWrap.cellW)) - x0;
                                    const ch = (1 + Math.round((r + 1) * calTableWrap.cellH)) - y0;
                                    const item = cells[idx];
                                    const inM = item ? Boolean(item.inMonth) : false;

                                    ctx.fillStyle = inM ? wp.alParchmentLite : wp.alCalOutBg;
                                    ctx.fillRect(x0, y0, cw, ch);

                                    ctx.fillStyle = wp.isDarkMode
                                        ? (inM ? "rgba(255, 224, 175, 0.05)" : "rgba(0, 0, 0, 0.14)")
                                        : (inM ? "rgba(255, 252, 240, 0.72)" : "rgba(255, 244, 218, 0.25)");
                                    ctx.fillRect(x0 + 1, y0 + 1, cw - 2, 1);
                                    ctx.fillRect(x0 + 1, y0 + 1, 1, ch - 2);

                                    if (inM && ((idx + r) % 3 === 0 || (item && item.isToday))) {
                                        wp.drawCalCornerFlourish(ctx, x0, y0, cw, ch);
                                    }
                                }

                                ctx.fillStyle = wp.alCalGridLine;
                                for (let c = 1; c < 7; c++) {
                                    const gx = 1 + Math.round(c * calTableWrap.cellW);
                                    ctx.fillRect(gx, 1, 1, H - 2);
                                }
                                for (let r = 1; r < 6; r++) {
                                    const gy = 1 + Math.round(r * calTableWrap.cellH);
                                    ctx.fillRect(1, gy, W - 2, 1);
                                }

                                ctx.fillStyle = "rgba(44, 22, 11, 0.18)";
                                ctx.fillRect(1, 1, W - 2, 2);

                                ctx.fillStyle = wp.alBrassDark;
                                ctx.fillRect(0, 0, 1, H);
                                ctx.fillRect(W - 1, 0, 1, H);
                                ctx.fillRect(0, H - 1, W, 1);
                            }
                        }

                        Item {
                            x: 1
                            y: 1
                            width: parent.width - 2
                            height: parent.height - 2

                            Repeater {
                                model: weatherPopup.monthCells

                                delegate: Item {
                                    id: dayCell
                                    required property var modelData
                                    required property int index
                                    readonly property int col: index % 7
                                    readonly property int row: Math.floor(index / 7)
                                    readonly property bool isToday: Boolean(modelData.isToday)
                                    readonly property bool inMonth: Boolean(modelData.inMonth)
                                    readonly property bool isSelected: inMonth && modelData.isoKey !== "" && modelData.isoKey === weatherPopup.selectedIsoKey
                                    readonly property int dayLvl: (inMonth && modelData.isoKey !== "")
                                                                  ? Number((weatherPopup.contribLevels || ({}))[modelData.isoKey] || 0)
                                                                  : 0

                                    x: Math.round(col * calTableWrap.cellW)
                                    y: Math.round(row * calTableWrap.cellH)
                                    width: Math.round((col + 1) * calTableWrap.cellW) - x
                                    height: Math.round((row + 1) * calTableWrap.cellH) - y
                                    z: isToday ? 6 : (isSelected ? 4 : 1)

                                    Rectangle {
                                        visible: !dayCell.isToday && dayMa.containsMouse && dayCell.inMonth
                                        anchors.fill: parent
                                        anchors.margins: 1
                                        color: Qt.alpha(weatherPopup.alBrassLight, 0.22)
                                    }

                                    Rectangle {
                                        visible: !dayCell.isToday && dayCell.isSelected
                                        anchors.fill: parent
                                        anchors.margins: 1
                                        color: Qt.alpha(weatherPopup.alBrassLight, 0.14)
                                        border.width: 2
                                        border.color: weatherPopup.alBrassMid
                                    }

                                    Canvas {
                                        visible: dayCell.isToday
                                        x: -3
                                        y: -3
                                        width: parent.width + 6
                                        height: parent.height + 6
                                        renderStrategy: Canvas.Cooperative
                                        readonly property bool darkFlag: weatherPopup.isDarkMode
                                        onDarkFlagChanged: if (visible) requestPaint()
                                        onVisibleChanged: if (visible) requestPaint()
                                        Component.onCompleted: if (visible) requestPaint()

                                        onPaint: {
                                            const ctx = getContext("2d");
                                            ctx.reset();
                                            ctx.imageSmoothingEnabled = false;
                                            const wp = weatherPopup;
                                            const W = Math.floor(width);
                                            const H = Math.floor(height);
                                            if (W < 16 || H < 16) return;

                                            ctx.fillStyle = "rgba(44, 22, 11, 0.34)";
                                            ctx.fillRect(2, H - 1, W - 4, 2);

                                            ctx.fillStyle = wp.alUmber;
                                            ctx.fillRect(2, 0, W - 4, H - 1);
                                            ctx.fillRect(0, 2, W, H - 5);
                                            ctx.fillRect(1, 1, W - 2, H - 3);

                                            const g = ctx.createLinearGradient(0, 1, 0, H - 2);
                                            g.addColorStop(0.0, "#f5d379");
                                            g.addColorStop(0.5, "#d89c3b");
                                            g.addColorStop(1.0, "#9b5e1d");
                                            ctx.fillStyle = g;
                                            ctx.fillRect(2, 1, W - 4, H - 3);
                                            ctx.fillRect(1, 2, W - 2, H - 5);

                                            ctx.fillStyle = "#fff1c1";
                                            ctx.fillRect(3, 1, W - 6, 1);
                                            ctx.fillRect(1, 3, 1, H - 7);

                                            ctx.fillStyle = wp.alUmber;
                                            ctx.fillRect(4, 4, W - 8, H - 9);
                                            ctx.fillStyle = wp.isDarkMode ? "#3d2d1f" : "#fcf4df";
                                            ctx.fillRect(5, 5, W - 10, H - 11);
                                            ctx.fillStyle = wp.isDarkMode ? "#2f2217" : "#f0dcb3";
                                            ctx.fillRect(5, H - 8, W - 10, 2);

                                            ctx.fillStyle = "#b57424";
                                            ctx.fillRect(5, 5, 2, 2);
                                            ctx.fillRect(W - 7, 5, 2, 2);
                                            ctx.fillRect(5, H - 8, 2, 2);
                                            ctx.fillRect(W - 7, H - 8, 2, 2);
                                            ctx.fillStyle = "#fff0b6";
                                            ctx.fillRect(5, 5, 1, 1);
                                            ctx.fillRect(5, H - 8, 1, 1);

                                            wp.drawAlmanacMaple(ctx, W - 12, -1, "orange", false, false);
                                        }
                                    }

                                    Text {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        anchors.verticalCenter: parent.verticalCenter
                                        anchors.verticalCenterOffset: (dayCell.dayLvl > 0 && !dayCell.isToday) ? -4 : (dayCell.isToday ? -1 : 0)
                                        text: String(dayCell.modelData.day)
                                        textFormat: Text.PlainText
                                        renderType: Text.QtRendering
                                        font.family: weatherPopup.ui.uiFontDisplay
                                        font.pixelSize: dayCell.isToday ? weatherPopup.ui.fs11 : weatherPopup.ui.fs10
                                        font.bold: dayCell.isToday || dayCell.inMonth
                                        opacity: dayCell.inMonth ? 1.0 : 0.62
                                        color: dayCell.isToday
                                            ? (weatherPopup.isDarkMode ? "#fff2cf" : "#2c160b")
                                            : (dayCell.inMonth ? weatherPopup.alInk : weatherPopup.alInkMuted)
                                    }

                                    Canvas {
                                        visible: dayCell.dayLvl > 0 && !dayCell.isToday
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        anchors.bottom: parent.bottom
                                        anchors.bottomMargin: 2
                                        width: 9
                                        height: 9
                                        renderStrategy: Canvas.Cooperative
                                        readonly property int markerLvl: dayCell.dayLvl
                                        readonly property bool darkFlag: weatherPopup.isDarkMode
                                        onMarkerLvlChanged: if (visible) requestPaint()
                                        onDarkFlagChanged: if (visible) requestPaint()
                                        onVisibleChanged: if (visible) requestPaint()
                                        Component.onCompleted: if (visible) requestPaint()

                                        onPaint: {
                                            const ctx = getContext("2d");
                                            ctx.reset();
                                            ctx.imageSmoothingEnabled = false;
                                            weatherPopup.drawDayMarker(ctx, 4, 4, dayCell.dayLvl);
                                        }
                                    }

                                    MouseArea {
                                        id: dayMa
                                        anchors.fill: parent
                                        hoverEnabled: dayCell.inMonth
                                        cursorShape: dayCell.inMonth ? Qt.PointingHandCursor : Qt.ArrowCursor
                                        onClicked: {
                                            if (dayCell.inMonth && dayCell.modelData.isoKey !== "") {
                                                weatherPopup.selectedIsoKey =
                                                    (weatherPopup.selectedIsoKey === dayCell.modelData.isoKey)
                                                    ? ""
                                                    : dayCell.modelData.isoKey;
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    Canvas {
                        x: -5
                        y: -5
                        width: parent.width + 10
                        height: 36
                        z: 10
                        renderStrategy: Canvas.Cooperative
                        readonly property bool darkFlag: weatherPopup.isDarkMode
                        onDarkFlagChanged: requestPaint()
                        Component.onCompleted: requestPaint()

                        onPaint: {
                            const ctx = getContext("2d");
                            ctx.reset();
                            ctx.imageSmoothingEnabled = false;
                            const wp = weatherPopup;
                            const W = Math.floor(width);
                            wp.drawAlmanacOak(ctx, 6, 0, "olive", false, false);
                            wp.drawAlmanacMaple(ctx, 0, 2, "orange", false, false);
                            wp.drawAlmanacBerries(ctx, 0, 12);
                            wp.drawAlmanacOak(ctx, W - 12, 1, "gold", true, false);
                        }
                    }

                    Item {
                        id: calRibbonWrap
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: parent.height - 18
                        width: Math.min(parent.width - 24, calRibbonTxt.implicitWidth + 32)
                        height: 19
                        z: 9

                        Canvas {
                            anchors.fill: parent
                            renderStrategy: Canvas.Cooperative
                            readonly property bool darkFlag: weatherPopup.isDarkMode
                            onDarkFlagChanged: requestPaint()
                            onWidthChanged: requestPaint()
                            Component.onCompleted: requestPaint()

                            onPaint: {
                                const ctx = getContext("2d");
                                ctx.reset();
                                ctx.imageSmoothingEnabled = false;
                                const wp = weatherPopup;
                                const W = Math.floor(width);
                                const H = Math.floor(height);

                                ctx.fillStyle = "rgba(32, 14, 6, 0.30)";
                                ctx.fillRect(6, H - 1, W - 12, 1);

                                ctx.fillStyle = wp.alUmber;
                                ctx.fillRect(5, 0, W - 10, H - 1);
                                ctx.fillRect(2, 3, W - 4, H - 7);
                                ctx.fillRect(0, 6, W, H - 13);

                                ctx.fillStyle = wp.alBrassDark;
                                ctx.fillRect(5, 1, W - 10, H - 3);
                                ctx.fillRect(2, 4, W - 4, H - 9);
                                ctx.fillStyle = wp.alBrassRim;
                                ctx.fillRect(5, 1, W - 10, 1);
                                ctx.fillRect(3, 3, 2, 1);
                                ctx.fillRect(W - 5, 3, 2, 1);

                                const grad = ctx.createLinearGradient(0, 2, 0, H - 3);
                                grad.addColorStop(0.0, wp.alParchmentLite.toString());
                                grad.addColorStop(1.0, wp.alParchmentWarm.toString());
                                ctx.fillStyle = grad;
                                ctx.fillRect(6, 2, W - 12, H - 6);
                                ctx.fillRect(4, 4, W - 8, H - 10);

                                ctx.fillStyle = wp.alBrassMid;
                                ctx.fillRect(7, H - 5, W - 14, 1);
                                ctx.fillStyle = wp.alBrassDark;
                                ctx.fillRect(6, 8, 2, 2);
                                ctx.fillRect(W - 8, 8, 2, 2);
                            }
                        }

                        Text {
                            id: calRibbonTxt
                            anchors.centerIn: parent
                            anchors.verticalCenterOffset: -0.5
                            text: weatherPopup.calRibbonText
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: weatherPopup.ui.uiFontDisplay
                            font.pixelSize: weatherPopup.ui.fs8
                            font.bold: true
                            color: weatherPopup.alInk
                        }
                    }
                }

                // === ПРАВЫЙ БЛОК: ПОГОДНАЯ КАРТОЧКА ===
                Item {
                    id: weatherWrap
                    Layout.preferredWidth: weatherPopup.cardImgW
                    Layout.preferredHeight: weatherPopup.cardImgH

                    Canvas {
                        id: weatherFrameCanvas
                        anchors.fill: parent
                        z: 0
                        renderStrategy: Canvas.Cooperative
                        readonly property bool darkFlag: weatherPopup.isDarkMode
                        onDarkFlagChanged: requestPaint()
                        onWidthChanged: requestPaint()
                        onHeightChanged: requestPaint()
                        Component.onCompleted: requestPaint()

                        onPaint: {
                            const ctx = getContext("2d");
                            ctx.reset();
                            ctx.imageSmoothingEnabled = false;
                            const wp = weatherPopup;
                            const W = Math.floor(width);
                            const H = Math.floor(height);

                            function f(x, y, rw, rh, col) {
                                ctx.fillStyle = col;
                                ctx.fillRect(x, y, rw, rh);
                            }

                            f(3, H - 1, W - 6, 2, "rgba(38, 19, 9, 0.24)");

                            f(2, 0, W - 4, H - 1, wp.alUmber);
                            f(0, 2, W, H - 5, wp.alUmber);
                            f(1, 1, W - 2, H - 3, wp.alUmber);

                            f(1, 1, W - 2, H - 3, wp.alWoodMid);
                            f(2, 1, W - 4, 2, wp.alWoodLight);
                            f(1, 2, 2, H - 5, wp.alWoodLight);
                            f(2, H - 4, W - 4, 2, wp.alWoodDark);
                            f(W - 3, 2, 2, H - 5, wp.alWoodDark);

                            wp.drawWoodGrain(ctx, 3, 1, W - 6, 4, true);
                            wp.drawWoodGrain(ctx, 3, H - 6, W - 6, 4, true);
                            wp.drawWoodGrain(ctx, 1, 4, 4, H - 9, false);
                            wp.drawWoodGrain(ctx, W - 5, 4, 4, H - 9, false);

                            f(2, 1, W - 4, 1, wp.alBrassRim);
                            f(2, 2, W - 4, 1, wp.alBrassMid);
                            f(2, 2, 1, H - 5, wp.alBrassLight);
                            f(W - 3, 2, 1, H - 5, wp.alBrassDark);
                            f(2, H - 3, W - 4, 1, wp.alBrassDark);

                            f(4, 4, W - 8, H - 9, wp.alUmber);
                        }
                    }

                    Item {
                        id: sceneBox
                        x: 5
                        y: 5
                        width: parent.width - 10
                        height: parent.height - 10
                        z: 1
                        clip: true

                        Rectangle {
                            anchors.fill: parent
                            color: weatherPopup.inkBg
                            z: 0
                        }

                        Image {
                            id: frameImg
                            anchors.fill: parent
                            source: weatherPopup.framePath
                            smooth: true
                            mipmap: true
                            cache: false
                            asynchronous: false
                            fillMode: Image.Stretch
                            opacity: weatherPopup.switchOpacity
                            scale: weatherPopup.switchScale
                            z: 1
                        }

                        Rectangle {
                            x: 0
                            y: 0
                            width: parent.width
                            height: 54
                            z: 2
                            gradient: Gradient {
                                GradientStop { position: 0.0; color: Qt.rgba(0.08, 0.04, 0.02, 0.44) }
                                GradientStop { position: 1.0; color: "transparent" }
                            }
                        }

                        Rectangle {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: weatherPopup.astroDialH
                            color: "transparent"
                            border.width: 1
                            border.color: Qt.rgba(0.95, 0.84, 0.55, 0.24)
                            z: 3
                        }

                        // Город и описание (сдвинуты правее от левого термометра)
                        Column {
                            id: cityHeaderCol
                            x: 9
                            y: 12
                            spacing: 1
                            width: Math.max(84, parent.width - 108)
                            z: 5

                            Item {
                                width: parent.width
                                height: cityTxt.implicitHeight
                                Text {
                                    x: 1; y: 1
                                    width: parent.width
                                    text: weatherPopup.city !== "" ? weatherPopup.city : "Weather"
                                    textFormat: Text.PlainText
                                    renderType: Text.QtRendering
                                    font.family: weatherPopup.ui.uiFontDisplay
                                    font.pixelSize: weatherPopup.ui.fs11
                                    font.bold: true
                                    color: Qt.rgba(0.11, 0.05, 0.02, 0.85)
                                    elide: Text.ElideRight
                                }
                                Text {
                                    id: cityTxt
                                    width: parent.width
                                    text: weatherPopup.city !== "" ? weatherPopup.city : "Weather"
                                    textFormat: Text.PlainText
                                    renderType: Text.QtRendering
                                    font.family: weatherPopup.ui.uiFontDisplay
                                    font.pixelSize: weatherPopup.ui.fs11
                                    font.bold: true
                                    color: "#fdf3da"
                                    elide: Text.ElideRight
                                }
                            }

                            Item {
                                width: parent.width
                                height: descTxt.implicitHeight
                                Text {
                                    x: 1; y: 1
                                    width: parent.width
                                    text: weatherPopup.desc
                                    textFormat: Text.PlainText
                                    renderType: Text.QtRendering
                                    font.family: weatherPopup.ui.uiFontMono
                                    font.pixelSize: weatherPopup.ui.fs8
                                    color: Qt.rgba(0.11, 0.05, 0.02, 0.82)
                                    elide: Text.ElideRight
                                }
                                Text {
                                    id: descTxt
                                    width: parent.width
                                    text: weatherPopup.desc
                                    textFormat: Text.PlainText
                                    renderType: Text.QtRendering
                                    font.family: weatherPopup.ui.uiFontMono
                                    font.pixelSize: weatherPopup.ui.fs8
                                    color: "#f2dfb5"
                                    opacity: 0.94
                                    elide: Text.ElideRight
                                }
                            }
                        }

                        MouseArea {
                            id: sceneClickMa
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: weatherPopup.astroDialH
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            z: 6
                            onClicked: function(mouse) {
                                if (mouse.button === Qt.RightButton) weatherPopup.cycleScene(-1);
                                else weatherPopup.cycleScene(1);
                            }
                        }

                        Rectangle {
                            id: scenePill
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: sceneBox.height - weatherPopup.astroDialH - height - 8
                            width: scenePillTxt.implicitWidth + 16
                            height: 18
                            z: 7
                            color: Qt.rgba(0.11, 0.055, 0.03, 0.88)
                            border.width: 1
                            border.color: weatherPopup.sceneFlashActive ? weatherPopup.alBrassRim : weatherPopup.alBrassMid
                            opacity: (sceneClickMa.containsMouse || weatherPopup.sceneFlashActive) ? 1.0 : 0.0
                            visible: opacity > 0.01

                            Behavior on opacity {
                                enabled: !weatherPopup.ui.perfMode
                                NumberAnimation { duration: 150; easing.type: Easing.OutQuad }
                            }

                            Text {
                                id: scenePillTxt
                                anchors.centerIn: parent
                                text: weatherPopup.sceneDisplayText
                                textFormat: Text.PlainText
                                renderType: Text.QtRendering
                                font.family: weatherPopup.ui.uiFontDisplay
                                font.pixelSize: weatherPopup.ui.fs8
                                font.bold: true
                                font.letterSpacing: 0.4
                                color: "#faebd0"
                            }
                        }

                        Item {
                            id: astroDial
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            height: weatherPopup.astroDialH
                            z: 8

                            Canvas {
                                id: astroDialCanvas
                                anchors.fill: parent
                                renderStrategy: Canvas.Cooperative
                                readonly property int hourVal: weatherPopup.curHour
                                readonly property bool hoverFlag: dialScrubMa.containsMouse || dialScrubMa.pressed
                                readonly property bool darkFlag: weatherPopup.isDarkMode
                                onHourValChanged: requestPaint()
                                onHoverFlagChanged: requestPaint()
                                onDarkFlagChanged: requestPaint()
                                onWidthChanged: requestPaint()
                                onHeightChanged: requestPaint()
                                Component.onCompleted: requestPaint()

                                onPaint: {
                                    const ctx = getContext("2d");
                                    ctx.reset();
                                    ctx.imageSmoothingEnabled = false;
                                    weatherPopup.drawAstroDial(
                                        ctx, width, height,
                                        weatherPopup.curHour,
                                        dialScrubMa.containsMouse || dialScrubMa.pressed
                                    );
                                }
                            }

                            Rectangle {
                                id: dialHourBadge
                                readonly property real trackW: Math.max(20.0, astroDial.width - 36.0)
                                readonly property real px: 18.0 + (Math.max(0, Math.min(23, weatherPopup.curHour)) / 23.0) * trackW
                                readonly property real py: 30.0 - Math.sin(((Math.max(0, Math.min(23, weatherPopup.curHour)) - 6.0) / 12.0) * Math.PI) * 13.0

                                width: dialHourTxt.implicitWidth + 10
                                height: 13
                                x: Math.max(5, Math.min(astroDial.width - width - 5, Math.round(px - width * 0.5)))
                                y: py <= 25.0 ? 32 : 7
                                color: Qt.rgba(0.10, 0.06, 0.03, 0.90)
                                border.width: 1
                                border.color: (dialScrubMa.containsMouse || dialScrubMa.pressed)
                                              ? weatherPopup.alBrassRim
                                              : weatherPopup.alBrassMid
                                z: 3

                                Text {
                                    id: dialHourTxt
                                    anchors.centerIn: parent
                                    text: weatherPopup.hourLabel
                                    textFormat: Text.PlainText
                                    renderType: Text.QtRendering
                                    font.family: weatherPopup.ui.uiFontMono
                                    font.pixelSize: weatherPopup.ui.fs8
                                    font.bold: true
                                    color: "#fae6b4"
                                }
                            }

                            Item {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: 2
                                height: 11
                                z: 2

                                Repeater {
                                    model: [
                                        { idx: 0,  lbl: "00:00" },
                                        { idx: 6,  lbl: "06:00" },
                                        { idx: 12, lbl: "12:00" },
                                        { idx: 18, lbl: "18:00" }
                                    ]
                                    delegate: Text {
                                        id: axisLbl
                                        required property var modelData
                                        readonly property real trackW: Math.max(20.0, astroDial.width - 36.0)
                                        readonly property real rawX: 18.0 + (axisLbl.modelData.idx / 23.0) * trackW - implicitWidth * 0.5
                                        x: Math.max(4, Math.min(parent.width - implicitWidth - 4, Math.round(rawX)))
                                        text: axisLbl.modelData.lbl
                                        textFormat: Text.PlainText
                                        renderType: Text.QtRendering
                                        font.family: weatherPopup.ui.uiFontMono
                                        font.pixelSize: 7
                                        color: "#cfa86e"
                                    }
                                }
                            }

                            MouseArea {
                                id: dialScrubMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.SizeHorCursor
                                z: 5

                                onEntered: weatherPopup.scrubbing = true
                                onPositionChanged: function(mouse) {
                                    weatherPopup.scrubbing = true;
                                    weatherPopup.scrubAt(mouse.x);
                                }
                                onPressed: function(mouse) {
                                    weatherPopup.scrubbing = true;
                                    weatherPopup.scrubAt(mouse.x);
                                }
                                onExited: {
                                    if (!pressed) {
                                        weatherPopup.scrubbing = false;
                                        weatherPopup.lastSentHour = -1;
                                        weatherPopup.sendCmd("now");
                                    }
                                }
                                onReleased: {
                                    if (!containsMouse) {
                                        weatherPopup.scrubbing = false;
                                        weatherPopup.lastSentHour = -1;
                                        weatherPopup.sendCmd("now");
                                    }
                                }
                            }
                        }
                    }

                    Canvas {
                        id: weatherTrimCanvas
                        x: -5
                        y: -5
                        width: parent.width + 10
                        height: parent.height + 10
                        z: 10
                        renderStrategy: Canvas.Cooperative
                        readonly property bool darkFlag: weatherPopup.isDarkMode
                        onDarkFlagChanged: requestPaint()
                        Component.onCompleted: requestPaint()

                        onPaint: {
                            const ctx = getContext("2d");
                            ctx.reset();
                            ctx.imageSmoothingEnabled = false;
                            const wp = weatherPopup;
                            const W = Math.floor(width);
                            const H = Math.floor(height);

                            wp.drawWeatherCornerScroll(ctx, 4, 4, false, false);
                            wp.drawWeatherCornerScroll(ctx, W - 15, 4, true, false);
                            wp.drawWeatherCornerScroll(ctx, 4, H - 14, false, true);
                            wp.drawWeatherCornerScroll(ctx, W - 15, H - 14, true, true);

                            wp.drawAlmanacOak(ctx, 1, 0, "gold", false, false);
                            wp.drawAlmanacMaple(ctx, W - 13, H - 14, "orange", true, true);
                            wp.drawAlmanacOak(ctx, W - 22, H - 9, "olive", true, true);
                            wp.drawAlmanacBerries(ctx, W - 10, H - 23);
                            wp.drawAlmanacOak(ctx, 0, H - 12, "olive", false, true);
                        }
                    }

                    Canvas {
                        id: compassCrownCanvas
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: -6
                        width: 52
                        height: 24
                        z: 12
                        renderStrategy: Canvas.Cooperative
                        readonly property bool darkFlag: weatherPopup.isDarkMode
                        onDarkFlagChanged: requestPaint()
                        Component.onCompleted: requestPaint()

                        onPaint: {
                            const ctx = getContext("2d");
                            ctx.reset();
                            ctx.imageSmoothingEnabled = false;
                            weatherPopup.drawCompassCrown(ctx, width, height);
                        }
                    }

                    // Реверсивный латунный термометр в левом углу карточки (трубка слева, шкала справа)
                    Item {
                        id: thermometerItem
                        anchors.left: parent.left
                        anchors.leftMargin: 6
                        y: 50
                        width: 50
                        height: 138
                        z: 12

                        Canvas {
                            id: thermometerCanvas
                            anchors.fill: parent
                            renderStrategy: Canvas.Cooperative
                            readonly property real curTempVal: weatherPopup.curTemp
                            readonly property bool darkFlag: weatherPopup.isDarkMode
                            onCurTempValChanged: requestPaint()
                            onDarkFlagChanged: requestPaint()
                            Component.onCompleted: requestPaint()

                            onPaint: {
                                const ctx = getContext("2d");
                                ctx.reset();
                                ctx.imageSmoothingEnabled = false;
                                weatherPopup.drawBrassThermometerReversed(ctx, width, height, weatherPopup.curTemp);
                            }
                        }

                        Repeater {
                            model: [
                                { lbl: "+20\u00b0", yPos: 14,  zero: false },
                                { lbl: "+10\u00b0", yPos: 36,  zero: false },
                                { lbl: "0\u00b0",   yPos: 58,  zero: true  },
                                { lbl: "-10\u00b0", yPos: 80,  zero: false },
                                { lbl: "-20\u00b0", yPos: 102, zero: false }
                            ]
                            delegate: Text {
                                id: thermoLbl
                                required property var modelData
                                x: 25
                                width: 23
                                y: Math.round(thermoLbl.modelData.yPos - implicitHeight * 0.5)
                                horizontalAlignment: Text.AlignLeft
                                text: thermoLbl.modelData.lbl
                                textFormat: Text.PlainText
                                renderType: Text.QtRendering
                                font.family: weatherPopup.ui.uiFontMono
                                font.pixelSize: 7
                                font.bold: thermoLbl.modelData.zero
                                color: thermoLbl.modelData.zero ? "#fae08e" : "#f5e3be"
                            }
                        }
                    }
                }
            }

            // === БЛОК ГОДОВОГО ГРАФА КОНТРИБЬЮЦИЙ GITHUB 53x7 ===
            Item {
                id: graphSection
                Layout.fillWidth: true
                Layout.topMargin: 10
                Layout.preferredHeight: weatherPopup.graphSectionH

                Item {
                    id: graphBox
                    x: 0
                    y: 10
                    width: parent.width
                    height: parent.height - 10
                    z: 1

                    Canvas {
                        id: graphFrameCanvas
                        anchors.fill: parent
                        z: 0
                        renderStrategy: Canvas.Cooperative
                        readonly property bool darkFlag: weatherPopup.isDarkMode
                        readonly property int curYear: weatherPopup.viewYear
                        onDarkFlagChanged: requestPaint()
                        onCurYearChanged: requestPaint()
                        onWidthChanged: requestPaint()
                        onHeightChanged: requestPaint()
                        Component.onCompleted: requestPaint()

                        onPaint: {
                            const ctx = getContext("2d");
                            ctx.reset();
                            ctx.imageSmoothingEnabled = false;
                            const wp = weatherPopup;
                            const W = Math.floor(width);
                            const H = Math.floor(height);
                            if (W < 60 || H < 60) return;

                            function f(x, y, rw, rh, col) {
                                ctx.fillStyle = col;
                                ctx.fillRect(Math.round(x), Math.round(y), Math.round(rw), Math.round(rh));
                            }

                            f(3, H - 1, W - 6, 2, "rgba(38, 19, 9, 0.22)");

                            f(2, 0, W - 4, H - 1, wp.alUmber);
                            f(0, 2, W, H - 5, wp.alUmber);
                            f(1, 1, W - 2, H - 3, wp.alUmber);

                            f(1, 1, W - 2, H - 3, wp.alWoodMid);
                            f(2, 1, W - 4, 2, wp.alWoodLight);
                            f(1, 2, 2, H - 5, wp.alWoodLight);
                            f(2, H - 4, W - 4, 2, wp.alWoodDark);
                            f(W - 3, 2, 2, H - 5, wp.alWoodDark);

                            wp.drawWoodGrain(ctx, 4, 1, W - 8, 4, true);
                            wp.drawWoodGrain(ctx, 4, H - 6, W - 8, 4, true);
                            wp.drawWoodGrain(ctx, 1, 4, 4, H - 9, false);
                            wp.drawWoodGrain(ctx, W - 5, 4, 4, H - 9, false);

                            f(2, 1, W - 4, 1, wp.alBrassRim);
                            f(2, 2, W - 4, 1, wp.alBrassMid);
                            f(2, 2, 1, H - 5, wp.alBrassLight);
                            f(W - 3, 2, 1, H - 5, wp.alBrassDark);
                            f(2, H - 3, W - 4, 1, wp.alBrassDark);

                            f(4, 4, W - 8, H - 9, wp.alUmber);
                            wp.drawParchmentTexture(ctx, 5, 5, W - 10, H - 11);

                            const wx = 40;
                            const wy = 29;
                            const ww = 536;
                            const wh = 74;
                            f(wx - 1, wy - 1, ww + 2, wh + 2, wp.alGraphWellBorder);
                            f(wx, wy, ww, wh, wp.alGraphWellBg);
                            f(wx, wy, ww, 2, wp.alGraphWellShade);
                            f(wx, wy, 2, wh, wp.alGraphWellShade);
                            f(wx + 1, wy + wh - 1, ww - 1, 1, wp.isDarkMode ? "rgba(255, 224, 175, 0.08)" : "rgba(255, 252, 236, 0.72)");
                            f(wx + ww - 1, wy + 1, 1, wh - 1, wp.isDarkMode ? "rgba(255, 224, 175, 0.08)" : "rgba(255, 252, 236, 0.72)");

                            const gm = wp.graphMonths || [];
                            for (let i = 0; i < gm.length; i++) {
                                const tx = 44 + gm[i].col * 10;
                                f(tx, wy - 3, 1, 2, wp.alBrassMid);
                                f(tx, wy + 1, 1, 2, wp.isDarkMode ? "rgba(218, 174, 102, 0.20)" : "rgba(124, 81, 36, 0.24)");
                            }

                            f(12, 106, W - 24, 1, wp.isDarkMode ? "rgba(218, 174, 102, 0.22)" : "rgba(148, 106, 56, 0.30)");
                            f(12, 107, W - 24, 1, wp.isDarkMode ? "rgba(12, 6, 3, 0.42)" : "rgba(255, 248, 226, 0.60)");
                            f(5, 108, W - 10, 20, wp.isDarkMode ? "rgba(20, 11, 6, 0.26)" : "rgba(214, 184, 132, 0.22)");

                            const rivets = [[4, 4], [W - 6, 4], [4, H - 9], [W - 6, H - 9]];
                            for (let i = 0; i < rivets.length; i++) {
                                f(rivets[i][0], rivets[i][1], 2, 2, wp.alBrassDark);
                                f(rivets[i][0], rivets[i][1], 1, 1, wp.alBrassRim);
                            }

                            f(W - 10, 64, 2, 2, wp.alBrassDark);
                            f(W - 10, 64, 1, 1, wp.alBrassRim);
                        }
                    }

                    Item {
                        x: 44
                        y: 15
                        width: 528
                        height: 12
                        z: 2

                        Repeater {
                            model: weatherPopup.graphMonths
                            delegate: Text {
                                id: gmLbl
                                required property var modelData
                                x: gmLbl.modelData.col * 10
                                text: gmLbl.modelData.label
                                textFormat: Text.PlainText
                                renderType: Text.QtRendering
                                font.family: weatherPopup.ui.uiFontDisplay
                                font.pixelSize: weatherPopup.ui.fs8
                                font.bold: true
                                color: weatherPopup.alInkMuted
                            }
                        }
                    }

                    Item {
                        x: 13
                        y: 32
                        width: 24
                        height: 68
                        z: 2

                        Text {
                            y: 0; width: parent.width; height: 8
                            horizontalAlignment: Text.AlignRight
                            verticalAlignment: Text.AlignVCenter
                            text: "Mon"
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: weatherPopup.ui.uiFontMono
                            font.pixelSize: 7
                            color: weatherPopup.alInkMuted
                        }
                        Text {
                            y: 20; width: parent.width; height: 8
                            horizontalAlignment: Text.AlignRight
                            verticalAlignment: Text.AlignVCenter
                            text: "Wed"
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: weatherPopup.ui.uiFontMono
                            font.pixelSize: 7
                            color: weatherPopup.alInkMuted
                        }
                        Text {
                            y: 40; width: parent.width; height: 8
                            horizontalAlignment: Text.AlignRight
                            verticalAlignment: Text.AlignVCenter
                            text: "Fri"
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: weatherPopup.ui.uiFontMono
                            font.pixelSize: 7
                            color: weatherPopup.alInkMuted
                        }
                    }

                    Canvas {
                        id: contribCanvas
                        x: 43
                        y: 31
                        width: 530
                        height: 70
                        z: 3
                        renderStrategy: Canvas.Cooperative

                        readonly property bool darkFlag: weatherPopup.isDarkMode
                        readonly property int curYear: weatherPopup.viewYear
                        readonly property var dataMap: weatherPopup.contribLevels
                        readonly property int hiCol: weatherPopup.hoverCol
                        readonly property int hiRow: weatherPopup.hoverRow

                        onDarkFlagChanged: requestPaint()
                        onCurYearChanged: requestPaint()
                        onDataMapChanged: requestPaint()
                        onHiColChanged: requestPaint()
                        onHiRowChanged: requestPaint()
                        Component.onCompleted: requestPaint()

                        onPaint: {
                            const ctx = getContext("2d");
                            ctx.reset();
                            ctx.imageSmoothingEnabled = false;
                            const yr = weatherPopup.viewYear;
                            const startUtc = weatherPopup.graphStartUtc(yr);
                            const map = weatherPopup.contribLevels || ({});

                            for (let col = 0; col < 53; col++) {
                                for (let row = 0; row < 7; row++) {
                                    const dt = new Date(startUtc + (col * 7 + row) * 86400000);
                                    if (dt.getUTCFullYear() !== yr) continue;

                                    const mm = dt.getUTCMonth() + 1;
                                    const dd = dt.getUTCDate();
                                    const key = yr + "-" + (mm < 10 ? "0" + mm : mm) + "-" + (dd < 10 ? "0" + dd : dd);
                                    const lvl = Number(map[key] || 0);
                                    const isHover = (col === weatherPopup.hoverCol && row === weatherPopup.hoverRow);
                                    weatherPopup.drawContribCell(ctx, 1 + col * 10, 1 + row * 10, lvl, isHover);
                                }
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: weatherPopup.hoverDateKey !== "" ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onPositionChanged: function(mouse) {
                                weatherPopup.updateGraphHover(mouse.x - 1, mouse.y - 1);
                            }
                            onExited: weatherPopup.clearGraphHover()
                            onClicked: {
                                if (weatherPopup.hoverDateKey !== "") {
                                    const parts = weatherPopup.hoverDateKey.split("-");
                                    if (parts.length === 3) {
                                        const mIdx = Number(parts[1]) - 1;
                                        if (mIdx >= 0 && mIdx <= 11) {
                                            weatherPopup.viewMonth = mIdx;
                                            weatherPopup.selectedIsoKey = weatherPopup.hoverDateKey;
                                        }
                                    }
                                }
                            }
                        }
                    }

                    RowLayout {
                        x: 13
                        y: 110
                        width: parent.width - 26
                        height: 16
                        spacing: 6
                        z: 3

                        Text {
                            text: "Less"
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: weatherPopup.ui.uiFontDisplay
                            font.pixelSize: weatherPopup.ui.fs8
                            color: weatherPopup.alInkMuted
                        }

                        Row {
                            spacing: 2
                            Layout.alignment: Qt.AlignVCenter
                            Repeater {
                                model: [0, 1, 2, 3, 4]
                                delegate: Canvas {
                                    id: legCell
                                    required property int modelData
                                    width: 8
                                    height: 8
                                    renderStrategy: Canvas.Cooperative
                                    readonly property bool darkFlag: weatherPopup.isDarkMode
                                    onDarkFlagChanged: requestPaint()
                                    Component.onCompleted: requestPaint()
                                    onPaint: {
                                        const ctx = getContext("2d");
                                        ctx.reset();
                                        ctx.imageSmoothingEnabled = false;
                                        weatherPopup.drawContribCell(ctx, 0, 0, legCell.modelData, false);
                                    }
                                }
                            }
                        }

                        Text {
                            text: "More"
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: weatherPopup.ui.uiFontDisplay
                            font.pixelSize: weatherPopup.ui.fs8
                            color: weatherPopup.alInkMuted
                        }

                        Canvas {
                            width: 7
                            height: 7
                            Layout.alignment: Qt.AlignVCenter
                            Layout.leftMargin: 2
                            Layout.rightMargin: 2
                            renderStrategy: Canvas.Cooperative
                            readonly property bool darkFlag: weatherPopup.isDarkMode
                            onDarkFlagChanged: requestPaint()
                            Component.onCompleted: requestPaint()
                            onPaint: {
                                const ctx = getContext("2d");
                                ctx.reset();
                                ctx.imageSmoothingEnabled = false;
                                const wp = weatherPopup;
                                ctx.fillStyle = wp.alBrassDark;
                                ctx.fillRect(3, 1, 1, 5);
                                ctx.fillRect(1, 3, 5, 1);
                                ctx.fillRect(2, 2, 3, 3);
                                ctx.fillStyle = wp.alBrassRim;
                                ctx.fillRect(3, 2, 1, 2);
                                ctx.fillRect(2, 3, 2, 1);
                            }
                        }

                        Rectangle {
                            visible: weatherPopup.ghLoading
                            width: 6
                            height: 6
                            Layout.alignment: Qt.AlignVCenter
                            color: weatherPopup.isDarkMode ? "#f0a64c" : "#c76c1f"
                            border.width: 1
                            border.color: weatherPopup.alUmber
                        }

                        Text {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignRight
                            text: weatherPopup.graphStatus
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: weatherPopup.ui.uiFontMono
                            font.pixelSize: weatherPopup.ui.fs8
                            font.bold: weatherPopup.ghLoading
                            color: weatherPopup.ghLoading
                                   ? (weatherPopup.isDarkMode ? "#f6be6e" : "#a84a16")
                                   : weatherPopup.alInkMuted
                            elide: Text.ElideRight
                        }
                    }
                }

                Canvas {
                    id: graphTrimCanvas
                    x: -5
                    y: 5
                    width: parent.width + 10
                    height: parent.height
                    z: 8
                    renderStrategy: Canvas.Cooperative
                    readonly property bool darkFlag: weatherPopup.isDarkMode
                    onDarkFlagChanged: requestPaint()
                    Component.onCompleted: requestPaint()

                    onPaint: {
                        const ctx = getContext("2d");
                        ctx.reset();
                        ctx.imageSmoothingEnabled = false;
                        const wp = weatherPopup;
                        const W = Math.floor(width);
                        const H = Math.floor(height);

                        wp.drawWeatherCornerScroll(ctx, 4, 4, false, false);
                        wp.drawWeatherCornerScroll(ctx, W - 15, 4, true, false);
                        wp.drawWeatherCornerScroll(ctx, 4, H - 14, false, true);
                        wp.drawWeatherCornerScroll(ctx, W - 15, H - 14, true, true);

                        wp.drawAlmanacOak(ctx, 0, H - 12, "olive", false, true);
                        wp.drawAlmanacBerries(ctx, 1, H - 20);
                        wp.drawAlmanacMaple(ctx, W - 13, H - 14, "orange", true, true);
                        wp.drawAlmanacOak(ctx, W - 21, H - 9, "gold", true, true);
                    }
                }

                Canvas {
                    id: graphBannerDecoCanvas
                    anchors.left: parent.left
                    anchors.right: parent.right
                    y: -3
                    height: 30
                    z: 9
                    renderStrategy: Canvas.Cooperative
                    readonly property bool darkFlag: weatherPopup.isDarkMode
                    readonly property real bX: graphBannerWrap.x
                    readonly property real bW: graphBannerWrap.width
                    onDarkFlagChanged: requestPaint()
                    onBXChanged: requestPaint()
                    onBWChanged: requestPaint()
                    Component.onCompleted: requestPaint()

                    onPaint: {
                        const ctx = getContext("2d");
                        ctx.reset();
                        ctx.imageSmoothingEnabled = false;
                        const wp = weatherPopup;
                        const bx = Math.round(graphBannerWrap.x);
                        const bw = Math.round(graphBannerWrap.width);

                        wp.drawScrollCurl(ctx, bx - 17, 10, false);
                        wp.drawScrollCurl(ctx, bx + bw + 16, 10, true);

                        wp.drawAlmanacOak(ctx, bx - 11, 2, "olive", false, false);
                        wp.drawAlmanacMaple(ctx, bx - 16, 8, "orange", false, false);
                        wp.drawAlmanacBerries(ctx, bx - 11, 15);

                        wp.drawAlmanacOak(ctx, bx + bw + 2, 2, "gold", true, false);
                        wp.drawAlmanacMaple(ctx, bx + bw + 4, 8, "red", true, false);
                        wp.drawAlmanacBerries(ctx, bx + bw + 5, 15);
                    }
                }

                Item {
                    id: graphBannerWrap
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 0
                    width: graphBannerTxt.implicitWidth + 42
                    height: 22
                    z: 10

                    Canvas {
                        anchors.fill: parent
                        renderStrategy: Canvas.Cooperative
                        readonly property bool darkFlag: weatherPopup.isDarkMode
                        onDarkFlagChanged: requestPaint()
                        onWidthChanged: requestPaint()
                        Component.onCompleted: requestPaint()

                        onPaint: {
                            const ctx = getContext("2d");
                            ctx.reset();
                            ctx.imageSmoothingEnabled = false;
                            const wp = weatherPopup;
                            const W = Math.floor(width);
                            const H = Math.floor(height);

                            ctx.fillStyle = "rgba(22, 9, 4, 0.34)";
                            ctx.fillRect(4, H - 1, W - 8, 2);

                            ctx.fillStyle = wp.alUmber;
                            ctx.fillRect(4, 0, W - 8, H - 1);
                            ctx.fillRect(2, 1, W - 4, H - 3);
                            ctx.fillRect(0, 4, W, H - 9);

                            ctx.fillStyle = wp.alBrassDark;
                            ctx.fillRect(4, 1, W - 8, H - 3);
                            ctx.fillRect(1, 4, W - 2, H - 9);
                            ctx.fillStyle = wp.alBrassRim;
                            ctx.fillRect(4, 1, W - 8, 1);
                            ctx.fillRect(2, 3, W - 4, 1);
                            ctx.fillStyle = wp.alBrassMid;
                            ctx.fillRect(4, H - 3, W - 8, 1);

                            const grad = ctx.createLinearGradient(0, 2, 0, H - 3);
                            grad.addColorStop(0.0, wp.alPlaqueTop.toString());
                            grad.addColorStop(0.5, wp.alParchmentBase.toString());
                            grad.addColorStop(1.0, wp.alPlaqueBot.toString());
                            ctx.fillStyle = grad;
                            ctx.fillRect(4, 3, W - 8, H - 7);
                            ctx.fillRect(2, 5, W - 4, H - 11);

                            ctx.fillStyle = wp.alBrassMid;
                            ctx.fillRect(7, 3, W - 14, 1);
                            ctx.fillRect(7, H - 5, W - 14, 1);

                            const rivets = [7, W - 9];
                            for (let i = 0; i < rivets.length; i++) {
                                ctx.fillStyle = wp.alBrassDark;
                                ctx.fillRect(rivets[i], 9, 3, 3);
                                ctx.fillStyle = wp.alBrassRim;
                                ctx.fillRect(rivets[i], 9, 2, 2);
                            }
                        }
                    }

                    Text {
                        id: graphBannerTxt
                        anchors.centerIn: parent
                        anchors.verticalCenterOffset: -0.5
                        text: "ANNUAL CONTRIBUTION GRAPH"
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        font.family: weatherPopup.ui.uiFontDisplay
                        font.pixelSize: weatherPopup.ui.fs9
                        font.bold: true
                        font.letterSpacing: 0.6
                        color: weatherPopup.alInk
                    }
                }

                Item {
                    id: graphTooltip
                    visible: weatherPopup.hoverDateKey !== ""
                    z: 16
                    width: hoverTipRow.implicitWidth + 16
                    height: 20
                    x: Math.max(8, Math.min(graphBox.width - width - 8,
                                            Math.round(44 + weatherPopup.hoverCol * 10 + 4 - width * 0.5)))
                    y: 10 + (weatherPopup.hoverRow <= 1
                             ? (32 + (weatherPopup.hoverRow + 1) * 10 + 4)
                             : (32 + weatherPopup.hoverRow * 10 - height - 4))

                    Canvas {
                        anchors.fill: parent
                        renderStrategy: Canvas.Cooperative
                        readonly property bool darkFlag: weatherPopup.isDarkMode
                        onDarkFlagChanged: requestPaint()
                        onWidthChanged: requestPaint()
                        Component.onCompleted: requestPaint()

                        onPaint: {
                            const ctx = getContext("2d");
                            ctx.reset();
                            ctx.imageSmoothingEnabled = false;
                            const wp = weatherPopup;
                            const W = Math.floor(width);
                            const H = Math.floor(height);

                            ctx.fillStyle = "rgba(16, 7, 3, 0.42)";
                            ctx.fillRect(2, H - 1, W - 4, 2);

                            ctx.fillStyle = wp.alUmber;
                            ctx.fillRect(2, 0, W - 4, H - 1);
                            ctx.fillRect(0, 2, W, H - 5);
                            ctx.fillRect(1, 1, W - 2, H - 3);

                            ctx.fillStyle = wp.alBrassMid;
                            ctx.fillRect(2, 1, W - 4, H - 3);
                            ctx.fillRect(1, 2, W - 2, H - 5);
                            ctx.fillStyle = wp.alBrassRim;
                            ctx.fillRect(2, 1, W - 4, 1);
                            ctx.fillRect(1, 2, 1, H - 5);
                            ctx.fillStyle = wp.alBrassDark;
                            ctx.fillRect(2, H - 3, W - 4, 1);

                            const g = ctx.createLinearGradient(0, 2, 0, H - 3);
                            if (wp.isDarkMode) {
                                g.addColorStop(0.0, "#312116");
                                g.addColorStop(1.0, "#20140d");
                            } else {
                                g.addColorStop(0.0, wp.alParchmentLite.toString());
                                g.addColorStop(1.0, wp.alPlaqueTop.toString());
                            }
                            ctx.fillStyle = g;
                            ctx.fillRect(3, 2, W - 6, H - 5);

                            ctx.fillStyle = wp.alBrassDark;
                            ctx.fillRect(4, 8, 2, 2);
                            ctx.fillRect(W - 6, 8, 2, 2);
                            ctx.fillStyle = wp.alBrassRim;
                            ctx.fillRect(4, 8, 1, 1);
                            ctx.fillRect(W - 6, 8, 1, 1);
                        }
                    }

                    Row {
                        id: hoverTipRow
                        anchors.centerIn: parent
                        anchors.verticalCenterOffset: -0.5
                        spacing: 5

                        Rectangle {
                            width: 7
                            height: 7
                            anchors.verticalCenter: parent.verticalCenter
                            color: weatherPopup.levelColor(weatherPopup.hoverLevel)
                            border.width: 1
                            border.color: weatherPopup.levelBorder(weatherPopup.hoverLevel)
                        }

                        Text {
                            id: hoverTipTxt
                            anchors.verticalCenter: parent.verticalCenter
                            text: {
                                if (weatherPopup.hoverCount >= 0) {
                                    return weatherPopup.hoverDateKey + " \u2022 "
                                           + weatherPopup.hoverCount
                                           + (weatherPopup.hoverCount === 1 ? " commit" : " commits");
                                }
                                if (weatherPopup.hoverLevel > 0) {
                                    return weatherPopup.hoverDateKey + " \u2022 level " + weatherPopup.hoverLevel;
                                }
                                return weatherPopup.hoverDateKey + " \u2022 no commits";
                            }
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: weatherPopup.ui.uiFontMono
                            font.pixelSize: weatherPopup.ui.fs8
                            font.bold: true
                            color: weatherPopup.alInk
                        }
                    }
                }
            }

            // === НИЖНЯЯ СТРОКА: АЛЬМАНАХ-ФУТЕР (ШАГ 5/5) ===
            RowLayout {
                Layout.fillWidth: true
                Layout.topMargin: 8
                Layout.preferredHeight: weatherPopup.footerH
                spacing: 6

                // Резное утопленное поле ввода @GitHub nickname...
                Item {
                    id: nickInputWrap
                    Layout.fillWidth: true
                    Layout.preferredHeight: 30

                    Canvas {
                        anchors.fill: parent
                        renderStrategy: Canvas.Cooperative
                        readonly property bool focused: nickInput.activeFocus
                        readonly property bool darkFlag: weatherPopup.isDarkMode
                        onFocusedChanged: requestPaint()
                        onDarkFlagChanged: requestPaint()
                        onWidthChanged: requestPaint()
                        Component.onCompleted: requestPaint()

                        onPaint: {
                            const ctx = getContext("2d");
                            ctx.reset();
                            ctx.imageSmoothingEnabled = false;
                            const wp = weatherPopup;
                            const W = Math.floor(width);
                            const H = Math.floor(height);
                            if (W < 20 || H < 12) return;

                            // Внешняя умбра и латунная оправа поля
                            ctx.fillStyle = wp.alUmber;
                            ctx.fillRect(1, 0, W - 2, H);
                            ctx.fillRect(0, 1, W, H - 2);

                            ctx.fillStyle = nickInput.activeFocus ? wp.alBrassRim : wp.alBrassMid;
                            ctx.fillRect(1, 1, W - 2, H - 2);
                            ctx.fillStyle = nickInput.activeFocus ? "#fff0be" : wp.alBrassLight;
                            ctx.fillRect(1, 1, W - 2, 1);
                            ctx.fillRect(1, 1, 1, H - 2);
                            ctx.fillStyle = wp.alBrassDark;
                            ctx.fillRect(1, H - 2, W - 2, 1);

                            // Внутренний вдавленный пергамент
                            ctx.fillStyle = nickInput.activeFocus ? wp.alParchmentLite : wp.alParchmentWarm;
                            ctx.fillRect(3, 3, W - 6, H - 6);

                            // Лёгкая внутренняя тень по верхнему и левому краю
                            ctx.fillStyle = wp.isDarkMode ? "rgba(0, 0, 0, 0.28)" : "rgba(92, 58, 28, 0.16)";
                            ctx.fillRect(3, 3, W - 6, 2);
                            ctx.fillRect(3, 3, 2, H - 6);

                            // Нижний светлый блик
                            ctx.fillStyle = wp.isDarkMode ? "rgba(255, 224, 175, 0.08)" : "rgba(255, 250, 232, 0.65)";
                            ctx.fillRect(4, H - 4, W - 8, 1);
                        }
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 9
                        anchors.rightMargin: 5
                        spacing: 5

                        Text {
                            text: "@"
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: weatherPopup.ui.uiFontDisplay
                            font.pixelSize: weatherPopup.ui.fs11
                            font.bold: true
                            color: nickInput.activeFocus ? weatherPopup.alCrimson : weatherPopup.alBrassDark
                        }

                        Item {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            clip: true

                            Text {
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                visible: nickInput.text.length === 0
                                text: "GitHub nickname..."
                                textFormat: Text.PlainText
                                renderType: Text.QtRendering
                                font.family: weatherPopup.ui.uiFontMono
                                font.pixelSize: weatherPopup.ui.fs10
                                color: weatherPopup.alInkMuted
                            }

                            TextInput {
                                id: nickInput
                                anchors.fill: parent
                                verticalAlignment: TextInput.AlignVCenter
                                font.family: weatherPopup.ui.uiFontMono
                                font.pixelSize: weatherPopup.ui.fs10
                                color: weatherPopup.alInk
                                selectionColor: weatherPopup.alBrassLight
                                selectedTextColor: weatherPopup.alUmber
                                selectByMouse: true
                                activeFocusOnPress: true
                                focus: true

                                Keys.onPressed: function(event) {
                                    if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_V) {
                                        weatherPopup.pasteFromClipboard();
                                        event.accepted = true;
                                    } else if (event.key === Qt.Key_Escape) {
                                        weatherPopup.hide();
                                        event.accepted = true;
                                    }
                                }

                                onAccepted: weatherPopup.loadGithubGraph(text, true)
                            }
                        }

                        // Латунно-пергаментная кнопка PASTE
                        Item {
                            Layout.preferredWidth: 46
                            Layout.preferredHeight: 20

                            Canvas {
                                anchors.fill: parent
                                renderStrategy: Canvas.Cooperative
                                readonly property bool hovered: pasteMa.containsMouse
                                readonly property bool darkFlag: weatherPopup.isDarkMode
                                onHoveredChanged: requestPaint()
                                onDarkFlagChanged: requestPaint()
                                Component.onCompleted: requestPaint()
                                onPaint: weatherPopup.drawAlmanacButton(getContext("2d"), width, height, pasteMa.containsMouse, "parchment")
                            }

                            Text {
                                anchors.centerIn: parent
                                anchors.verticalCenterOffset: -0.5
                                text: "PASTE"
                                textFormat: Text.PlainText
                                renderType: Text.QtRendering
                                font.family: weatherPopup.ui.uiFontDisplay
                                font.pixelSize: weatherPopup.ui.fs8
                                font.bold: true
                                color: weatherPopup.alInk
                            }

                            MouseArea {
                                id: pasteMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: weatherPopup.pasteFromClipboard()
                            }
                        }

                        // Золотая кнопка LOAD
                        Item {
                            Layout.preferredWidth: 46
                            Layout.preferredHeight: 20

                            Canvas {
                                anchors.fill: parent
                                renderStrategy: Canvas.Cooperative
                                readonly property bool hovered: loadMa.containsMouse
                                readonly property bool darkFlag: weatherPopup.isDarkMode
                                onHoveredChanged: requestPaint()
                                onDarkFlagChanged: requestPaint()
                                Component.onCompleted: requestPaint()
                                onPaint: weatherPopup.drawAlmanacButton(getContext("2d"), width, height, loadMa.containsMouse, "brass")
                            }

                            Text {
                                anchors.centerIn: parent
                                anchors.verticalCenterOffset: -0.5
                                text: weatherPopup.ghLoading ? "..." : "LOAD"
                                textFormat: Text.PlainText
                                renderType: Text.QtRendering
                                font.family: weatherPopup.ui.uiFontDisplay
                                font.pixelSize: weatherPopup.ui.fs8
                                font.bold: true
                                color: weatherPopup.alInk
                            }

                            MouseArea {
                                id: loadMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: weatherPopup.loadGithubGraph(nickInput.text, true)
                            }
                        }
                    }
                }

                // Чеканная кнопка Refresh
                Item {
                    Layout.preferredWidth: 74
                    Layout.preferredHeight: 30

                    Canvas {
                        anchors.fill: parent
                        renderStrategy: Canvas.Cooperative
                        readonly property bool hovered: refMa.containsMouse
                        readonly property bool darkFlag: weatherPopup.isDarkMode
                        onHoveredChanged: requestPaint()
                        onDarkFlagChanged: requestPaint()
                        Component.onCompleted: requestPaint()
                        onPaint: weatherPopup.drawAlmanacButton(getContext("2d"), width, height, refMa.containsMouse, "parchment")
                    }

                    Row {
                        anchors.centerIn: parent
                        anchors.verticalCenterOffset: -0.5
                        spacing: 4
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "\uf021"
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: weatherPopup.ui.uiFontMono
                            font.pixelSize: weatherPopup.ui.fs9
                            color: weatherPopup.alInk
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Refresh"
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: weatherPopup.ui.uiFontDisplay
                            font.pixelSize: weatherPopup.ui.fs8
                            font.bold: true
                            color: weatherPopup.alInk
                        }
                    }

                    MouseArea {
                        id: refMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            weatherPopup.sendCmd("refresh");
                            if (weatherPopup.githubNick !== "") {
                                weatherPopup.loadGithubGraph(weatherPopup.githubNick, true);
                            }
                        }
                    }
                }

                // Карминовая сургучная кнопка × Close
                Item {
                    Layout.preferredWidth: 66
                    Layout.preferredHeight: 30

                    Canvas {
                        anchors.fill: parent
                        renderStrategy: Canvas.Cooperative
                        readonly property bool hovered: clsMa.containsMouse
                        readonly property bool darkFlag: weatherPopup.isDarkMode
                        onHoveredChanged: requestPaint()
                        onDarkFlagChanged: requestPaint()
                        Component.onCompleted: requestPaint()
                        onPaint: weatherPopup.drawAlmanacButton(getContext("2d"), width, height, clsMa.containsMouse, "crimson")
                    }

                    Text {
                        anchors.centerIn: parent
                        anchors.verticalCenterOffset: -0.5
                        text: "\u00d7 Close"
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        font.family: weatherPopup.ui.uiFontDisplay
                        font.pixelSize: weatherPopup.ui.fs8
                        font.bold: true
                        color: "#fff4df"
                    }

                    MouseArea {
                        id: clsMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: weatherPopup.hide()
                    }
                }
            }
        }
    }
}