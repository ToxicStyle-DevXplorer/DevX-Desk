pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../theme"
import "../components/StudentCompanion/StudentGradesMath.js" as GradesMath

QtObject {
    id: root

    // =========================================================================
    // [Core Service] STUDENT COMPANION (Background Schedule, Alerts, Auto-DND)
    // Stays alive when UI overlay is unloaded (550ms lazy Loader in shell.qml).
    // Uses native C++20 scripts/student_helper with stdin payloads & 0-alloc tick.
    // =========================================================================

    readonly property string homeDir: Quickshell.env("HOME") || ""
    readonly property string helperBin: homeDir + "/.config/quickshell/scripts/student_helper"
    readonly property string statePath: homeDir + "/.config/quickshell/config/student_state.json"

    property bool visible: false
    property int schemaVersion: 2
    property bool stateLoaded: false

    readonly property var dayKeys: ["mon", "tue", "wed", "thu", "fri", "sat", "sun"]

    property var scheduleList: [
        // Monday (0)
        { id: "mon_1", weekday: 0, start: "13:30", end: "15:00", subject: "CAL1", room: "B202", type: "SEC005", teacher: "Prof. A" },
        { id: "mon_2", weekday: 0, start: "17:00", end: "18:30", subject: "P1", room: "A606", type: "SEC005", teacher: "Prof. B" },
        // Tuesday (1)
        { id: "tue_1", weekday: 1, start: "08:00", end: "09:30", subject: "INTRO IT", room: "A203", type: "SEC005", teacher: "Prof. C" },
        { id: "tue_2", weekday: 1, start: "11:00", end: "13:00", subject: "AER", room: "A614", type: "SEC009", teacher: "Prof. D" },
        { id: "tue_3", weekday: 1, start: "13:30", end: "15:00", subject: "AE1", room: "A706", type: "SEC009", teacher: "Prof. E" },
        // Wednesday (2)
        { id: "wed_1", weekday: 2, start: "08:00", end: "09:30", subject: "P1", room: "A606", type: "SEC005", teacher: "Prof. B" },
        { id: "wed_2", weekday: 2, start: "11:00", end: "12:30", subject: "OOP1", room: "B103 PC LAB", type: "SEC005", teacher: "Prof. F" },
        { id: "wed_3", weekday: 2, start: "12:30", end: "14:00", subject: "CAL1", room: "B209", type: "SEC005", teacher: "Prof. A" },
        // Thursday (3)
        { id: "thu_1", weekday: 3, start: "11:00", end: "12:00", subject: "MENTAL EDUCATION", room: "B304 CONF", type: "SEC001", teacher: "" },
        { id: "thu_2", weekday: 3, start: "12:00", end: "14:00", subject: "PE1", room: "A502/A504", type: "SEC010", teacher: "Prof. B" },
        // Friday (4)
        { id: "fri_1", weekday: 4, start: "08:00", end: "09:30", subject: "INTRO IT", room: "B103 PC LAB", type: "SEC005", teacher: "Prof. G" },
        { id: "fri_2", weekday: 4, start: "09:30", end: "11:00", subject: "OOP1", room: "B103 PC LAB", type: "SEC005", teacher: "Prof. F" },
        { id: "fri_3", weekday: 4, start: "11:30", end: "13:00", subject: "AE1", room: "A705", type: "SEC009", teacher: "Prof. E" }
    ]
    property var tasksList: []
    property var draftsBySubject: ({})
    property var homeworkList: []
    property var flashcardsList: []
    property var _scannedFlashcards: []
    property var customFlashcards: []
    property var flashcardStats: ({})
    property bool flashcardsLoading: false
    property bool _flashcardsInitialized: false
    property int requestedTab: -1
    property bool groupBySubjectFolder: true
    property string lastSavedPath: ""
    property var recentNotes: []
    property var _pendingImportTarget: ""
    property var gradesData: ({ scale: "4.0", prevGpa: 0.0, prevCredits: 0, subjects: ({}) })
    property bool reportExportBusy: false
    property string lastReportPath: ""
    property string graphMode: "git"
    property var graphSettings: defaultGraphSettings()
    property var graphData: ({ nodes: [], edges: [], subjects: [] })
    property bool graphLoading: false

    // Cached schedule/GPA derived values (avoid repeated scans across sidebar & tabs)
    property int _scheduleVersion: 0
    property int _cachedTodayWd: -99
    property int _cachedTodayVer: -1
    property var _todayClassesCache: []
    property string _lastAlertDateKey: ""

    readonly property var cachedUniqueSubjects: {
        const seen = Object.create(null);
        const out = [];
        const list = root.scheduleList || [];
        for (let i = 0; i < list.length; i++) {
            const name = String(list[i].subject || "").trim();
            if (!name || seen[name]) continue;
            seen[name] = true;
            out.push(name);
        }
        return out;
    }

    readonly property string cachedSemesterGpaBadge: {
        const res = GradesMath.calcSemesterSummary(root.gradesData, root.cachedUniqueSubjects, false, ({}));
        return res.hasAnyGrade ? GradesMath.formatGpa(res.semesterGpa, res.scale) : "";
    }
    readonly property int flashcardsReviewCount: {
        let count = 0;
        const list = root.flashcardsList || [];
        const stats = root.flashcardStats || ({});
        for (let i = 0; i < list.length; i++) {
            const c = list[i];
            if (c && stats[c.id] !== "known") count++;
        }
        return count;
    }
    readonly property int activeHomeworkCount: {
        let count = 0;
        const list = root.homeworkList || [];
        for (let i = 0; i < list.length; i++) {
            if (list[i] && !list[i].done) count++;
        }
        return count;
    }
    property var _pendingPushMeta: null

    property string vaultPath: "~/Documents/ObsidianVault/University"
    property bool autoDnd: true
    property bool dryRunDnd: false
    property string obsidianMode: "separate_per_class"
    property string pushMode: "append_or_create"
    property bool fxOverrideOff: false

    readonly property bool reduceMotion: Theme.uiPerfMode || Theme.uiReduceMotion || root.fxOverrideOff

    // Live evaluated status (strictly real-time system clock)
    property string statusState: "finished" // "in_class" | "upcoming" | "finished"
    property string statusLabel: "Пары закончились"
    property string activeSubject: "Свободное время"
    property string activeRoom: "—"
    property string activeType: ""
    property string activeTeacher: ""
    property string activeTimeRange: ""
    property string activeClassId: ""
    property real activeProgress: 0.0
    property int countdownSeconds: 0
    property string countdownText: "00:00:00"
    property string clockText: "00:00:00"
    property string todayDateText: ""
    property int currentWeekday: 0 // 0=Mon..6=Sun

    // Auto-DND state machine
    property bool _dndManaged: false
    property bool _dndPrevState: false
    property bool _dryRunDndState: false
    property bool dndActive: false

    // Alerts & banner
    property var _sentAlerts: ({})
    property var alertLog: []
    property bool bannerVisible: false
    property string bannerTitle: ""
    property string bannerBody: ""
    property string bannerUrgency: "normal"

    // Obsidian async push & integration state
    property bool pushBusy: false
    signal obsidianPushFinished(bool ok, string savedPath, string action, string errorMsg)
    signal clipboardImageSaved(bool ok, string wikiLink, string errorMsg)
    signal clipboardFallbackTextPaste()
    signal recentNotesUpdated(var notesList)
    signal noteContentLoaded(bool ok, string bodyWithoutFrontmatter, string title, string path, string errorMsg)
    signal flashcardsImported(bool ok, int addedCount, string errorMsg)
    signal flashcardFilePicked(string path)
    signal semesterReportExported(bool ok, string savedPath, string errorMsg)

    // Background-safe independent Hourglass timer
    property int hourglassTotalMs: 25 * 60 * 1000
    property int hourglassRemainingMs: 25 * 60 * 1000
    property bool hourglassRunning: false
    property bool hourglassFinished: false
    property double _hourglassEndEpochMs: 0
    signal hourglassCompleted()

    readonly property var _alertSpecs: [
        { key: "before_start_15", anchor: "start", offsetSec: -900, urgency: "normal",   title: "Пара через 15 минут",    tpl: "start" },
        { key: "before_start_5",  anchor: "start", offsetSec: -300, urgency: "normal",   title: "Пара через 5 минут",     tpl: "start" },
        { key: "class_start",     anchor: "start", offsetSec: 0,    urgency: "critical", title: "Началась пара",          tpl: "dash"  },
        { key: "before_end_15",   anchor: "end",   offsetSec: -900, urgency: "critical", title: "До конца пары 15 минут", tpl: "start" },
        { key: "before_end_10",   anchor: "end",   offsetSec: -600, urgency: "critical", title: "До конца пары 10 минут", tpl: "start" },
        { key: "before_end_5",    anchor: "end",   offsetSec: -300, urgency: "critical", title: "До конца пары 5 минут",  tpl: "start" },
        { key: "class_end",       anchor: "end",   offsetSec: 0,    urgency: "critical", title: "Пара закончилась",       tpl: "start" }
    ]

    // --- IPC Interface ---
    property IpcHandler ipc: IpcHandler {
        target: "student"
        function toggle(): void { root.toggle(); }
        function open(): void { root.open(); }
        function openTab(tabIdx: int): void {
            if (!Theme.isSlotEnabled("StudentCompanion")) {
                console.info("[StylePack] Slot disabled in active style: StudentCompanion");
                return;
            }
            root.requestedTab = tabIdx;
            root.open();
        }
        function close(): void { root.close(); }
        function status(): string {
            return JSON.stringify({
                visible: root.visible,
                state: root.statusState,
                label: root.statusLabel,
                subject: root.activeSubject,
                room: root.activeRoom,
                type: root.activeType,
                timeRange: root.activeTimeRange,
                countdown: root.countdownText,
                progress: root.activeProgress,
                dndActive: root.dndActive,
                dryRunDnd: root.dryRunDnd,
                weekday: root.currentWeekday,
                scheduleCount: root.scheduleList.length,
                flashcardsCount: root.flashcardsList.length,
                flashcardsReviewCount: root.flashcardsReviewCount
            });
        }
        function reload(): void {
            loadStateProc.running = false;
            loadStateProc.running = true;
        }
    }

    function toggle(): void {
        if (!root.visible && !Theme.isSlotEnabled("StudentCompanion")) {
            console.info("[StylePack] Slot disabled in active style: StudentCompanion");
            return;
        }
        root.visible = !root.visible;
    }
    function open(): void {
        if (!Theme.isSlotEnabled("StudentCompanion")) {
            console.info("[StylePack] Slot disabled in active style: StudentCompanion");
            return;
        }
        root.visible = true;
        if (root.stateLoaded && !root._flashcardsInitialized && !root.flashcardsLoading) {
            root._flashcardsInitialized = true;
            root.refreshFlashcards();
        }
    }
    function close(): void { root.visible = false; }

    // --- Helpers ---
    function _pad2(n: int): string { return (n < 10 ? "0" : "") + n; }

    function _parseHHMM(val: string): int {
        if (!val) return -1;
        const s = String(val).trim();
        if (s.length !== 5 || s.charCodeAt(2) !== 58) return -1;
        const h = (s.charCodeAt(0) - 48) * 10 + (s.charCodeAt(1) - 48);
        const m = (s.charCodeAt(3) - 48) * 10 + (s.charCodeAt(4) - 48);
        if (h < 0 || h > 23 || m < 0 || m > 59 || isNaN(h) || isNaN(m)) return -1;
        return h * 60 + m;
    }

    function _formatCountdown(sec: int): string {
        const c = Math.max(0, Math.floor(sec));
        const h = Math.floor(c / 3600);
        const m = Math.floor((c % 3600) / 60);
        const s = c % 60;
        return _pad2(h) + ":" + _pad2(m) + ":" + _pad2(s);
    }

    function _formatDateKey(d) {
        return d.getFullYear() + "-" + _pad2(d.getMonth() + 1) + "-" + _pad2(d.getDate());
    }

    function _formatTimeStr(d) {
        return _pad2(d.getHours()) + ":" + _pad2(d.getMinutes()) + ":" + _pad2(d.getSeconds());
    }

    function _jsWeekdayToIso0(d) {
        return (d.getDay() + 6) % 7;
    }

    function currentDateTime() {
        return new Date();
    }

    function findClass(classId) {
        if (!classId) return null;
        for (let i = 0; i < root.scheduleList.length; i++) {
            if (root.scheduleList[i].id === classId) return root.scheduleList[i];
        }
        return null;
    }

    function classesForDay(weekdayIdx) {
        if (weekdayIdx === -1) return root.scheduleList;
        const out = [];
        for (let i = 0; i < root.scheduleList.length; i++) {
            const c = root.scheduleList[i];
            if (c.weekday === null || c.weekday === undefined || Number(c.weekday) === weekdayIdx) {
                out.push(c);
            }
        }
        return out;
    }

    function countForDay(weekdayIdx) {
        return classesForDay(weekdayIdx).length;
    }

    function uniqueSubjects() {
        return root.cachedUniqueSubjects;
    }

    function slotsForSubject(subjectName) {
        const target = String(subjectName || "").trim();
        if (!target) return [];
        const out = [];
        for (let i = 0; i < root.scheduleList.length; i++) {
            const c = root.scheduleList[i];
            if (String(c.subject || "").trim() === target) out.push(c);
        }
        return out;
    }

    function defaultSlotForSubject(subjectName) {
        const slots = slotsForSubject(subjectName);
        if (slots.length === 0) return null;
        if (slots.length === 1) return slots[0];

        const active = findClass(root.activeClassId);
        if (active && active.subject === subjectName) return active;

        const nowDt = currentDateTime();
        const nowMin = nowDt.getHours() * 60 + nowDt.getMinutes();
        const todayWd = _jsWeekdayToIso0(nowDt);

        const todaySlots = [];
        for (let i = 0; i < slots.length; i++) {
            const wd = slots[i].weekday;
            if (wd === null || wd === undefined || Number(wd) === todayWd) {
                todaySlots.push(slots[i]);
            }
        }
        if (todaySlots.length > 0) {
            let best = todaySlots[0];
            let bestDist = Infinity;
            for (let i = 0; i < todaySlots.length; i++) {
                const sMin = _parseHHMM(todaySlots[i].start);
                const eMin = _parseHHMM(todaySlots[i].end);
                const dist = (sMin <= nowMin && nowMin < eMin) ? 0
                           : Math.min(Math.abs(sMin - nowMin), Math.abs(eMin - nowMin));
                if (dist < bestDist) {
                    bestDist = dist;
                    best = todaySlots[i];
                }
            }
            return best;
        }

        let nextSlot = slots[0];
        let nextDelta = Infinity;
        for (let i = 0; i < slots.length; i++) {
            const wd = Number(slots[i].weekday);
            const delta = (wd - todayWd + 7) % 7;
            const normDelta = delta === 0 ? 7 : delta;
            if (normDelta < nextDelta || (normDelta === nextDelta && slots[i].start < nextSlot.start)) {
                nextDelta = normDelta;
                nextSlot = slots[i];
            }
        }
        return nextSlot;
    }

    function defaultNoteSubject() {
        const active = findClass(root.activeClassId);
        if (active && active.subject) return active.subject;

        const nowDt = currentDateTime();
        const nowMin = nowDt.getHours() * 60 + nowDt.getMinutes();
        const todayWd = _jsWeekdayToIso0(nowDt);

        // Most recently finished class today
        const todayClasses = classesForDay(todayWd);
        let lastFinished = null;
        let lastEndMin = -1;
        for (let i = 0; i < todayClasses.length; i++) {
            const eMin = _parseHHMM(todayClasses[i].end);
            if (eMin >= 0 && eMin <= nowMin && eMin > lastEndMin) {
                lastEndMin = eMin;
                lastFinished = todayClasses[i];
            }
        }
        if (lastFinished && lastFinished.subject) return lastFinished.subject;

        // Next upcoming class in the week
        let bestNext = null;
        let bestDelta = Infinity;
        for (let i = 0; i < root.scheduleList.length; i++) {
            const c = root.scheduleList[i];
            if (c.weekday === null || c.weekday === undefined) continue;
            const wd = Number(c.weekday);
            const delta = (wd - todayWd + 7) % 7;
            if (delta === 0) continue;
            if (delta < bestDelta || (delta === bestDelta && c.start < bestNext.start)) {
                bestDelta = delta;
                bestNext = c;
            }
        }
        if (bestNext && bestNext.subject) return bestNext.subject;

        return root.scheduleList.length > 0 ? String(root.scheduleList[0].subject || "") : "";
    }

    function copyTextToClipboard(text) {
        Quickshell.execDetached(["wl-copy", "--", String(text || "")]);
    }

    function _sortSchedule(arr) {
        const copy = new Array(arr.length);
        for (let i = 0; i < arr.length; i++) {
            const raw = arr[i];
            const item = Object.assign({}, raw);
            item._startMin = _parseHHMM(item.start);
            item._endMin = _parseHHMM(item.end);
            copy[i] = item;
        }
        copy.sort((a, b) => {
            const wa = (a.weekday === null || a.weekday === undefined) ? -1 : Number(a.weekday);
            const wb = (b.weekday === null || b.weekday === undefined) ? -1 : Number(b.weekday);
            if (wa !== wb) return wa - wb;
            if (a._startMin !== b._startMin) return a._startMin - b._startMin;
            if (a._endMin !== b._endMin) return a._endMin - b._endMin;
            return String(a.subject).localeCompare(String(b.subject));
        });
        root._scheduleVersion++;
        root._cachedTodayVer = -1;
        return copy;
    }

    function validateClass(subject, room, start, end, teacher, weekday, clsType) {
        const subj = String(subject || "").trim();
        const rm = String(room || "").trim();
        const sMin = _parseHHMM(start);
        const eMin = _parseHHMM(end);
        const tch = String(teacher || "").trim();
        const tp = String(clsType || "").trim();

        if (!subj) return { ok: false, error: "Укажите название предмета." };
        if (!rm) return { ok: false, error: "Укажите кабинет / аудиторию." };
        if (sMin < 0) return { ok: false, error: "Время начала должно быть в формате ЧЧ:ММ (00:00–23:59)." };
        if (eMin < 0) return { ok: false, error: "Время окончания должно быть в формате ЧЧ:ММ (00:00–23:59)." };
        if (eMin <= sMin) return { ok: false, error: "Время окончания должно быть позже времени начала." };

        let wd = null;
        if (weekday !== null && weekday !== undefined && weekday !== -1 && weekday !== "") {
            const parsed = parseInt(String(weekday), 10);
            if (isNaN(parsed) || parsed < 0 || parsed > 6) {
                return { ok: false, error: "День недели должен быть от 0 (Пн) до 6 (Вс)." };
            }
            wd = parsed;
        }
        return {
            ok: true,
            item: {
                subject: subj,
                room: rm,
                type: tp,
                start: _pad2(Math.floor(sMin / 60)) + ":" + _pad2(sMin % 60),
                end: _pad2(Math.floor(eMin / 60)) + ":" + _pad2(eMin % 60),
                teacher: tch,
                weekday: wd
            }
        };
    }

    // --- Schedule CRUD ---
    function addClass(subject, room, start, end, teacher, weekday, clsType) {
        const res = validateClass(subject, room, start, end, teacher, weekday, clsType);
        if (!res.ok) return res;
        const item = res.item;
        item.id = "cls_" + Date.now().toString(36) + "_" + Math.floor(Math.random() * 1000);
        const next = root.scheduleList.slice();
        next.push(item);
        root.scheduleList = _sortSchedule(next);
        root.ensureAllGradesSubjects();
        scheduleSaveState();
        evaluate();
        return { ok: true, item: item };
    }

    function updateClass(classId, subject, room, start, end, teacher, weekday, clsType) {
        let idx = -1;
        for (let i = 0; i < root.scheduleList.length; i++) {
            if (root.scheduleList[i].id === classId) { idx = i; break; }
        }
        if (idx < 0) return { ok: false, error: "Пара не найдена." };
        const res = validateClass(subject, room, start, end, teacher, weekday, clsType);
        if (!res.ok) return res;
        const item = res.item;
        item.id = classId;
        const next = root.scheduleList.slice();
        next[idx] = item;
        root.scheduleList = _sortSchedule(next);
        root.ensureAllGradesSubjects();
        scheduleSaveState();
        evaluate();
        return { ok: true, item: item };
    }

    function deleteClass(classId) {
        const next = root.scheduleList.filter(c => c.id !== classId);
        if (next.length === root.scheduleList.length) return { ok: false, error: "Пара не найдена." };
        root._scheduleVersion++;
        root._cachedTodayVer = -1;
        root.scheduleList = next;
        scheduleSaveState();
        evaluate();
        return { ok: true };
    }

    // --- Weekly JSON Import / Export ({ "mon": [...], "tue": [...], ... }) ---
    function exportWeeklyJson() {
        const obj = { mon: [], tue: [], wed: [], thu: [], fri: [], sat: [], sun: [] };
        for (let i = 0; i < root.scheduleList.length; i++) {
            const c = root.scheduleList[i];
            const entry = {
                start: c.start || "",
                end: c.end || "",
                title: c.subject || "",
                room: c.room || "",
                type: c.type || "",
                teacher: c.teacher || ""
            };
            if (c.weekday === null || c.weekday === undefined) {
                for (let d = 0; d < 7; d++) obj[root.dayKeys[d]].push(entry);
            } else {
                const k = root.dayKeys[Number(c.weekday)];
                if (k) obj[k].push(entry);
            }
        }
        return JSON.stringify(obj, null, 2);
    }

    function importWeeklyJson(rawText) {
        let parsed;
        try {
            parsed = JSON.parse(String(rawText || "").trim());
        } catch (err) {
            return { ok: false, error: "Неверный формат JSON: " + err };
        }

        const built = [];
        let seq = 1;

        if (Array.isArray(parsed)) {
            for (let i = 0; i < parsed.length; i++) {
                const raw = parsed[i];
                const v = validateClass(raw.subject || raw.title, raw.room, raw.start, raw.end, raw.teacher, raw.weekday, raw.type);
                if (!v.ok) return { ok: false, error: "Запись #" + (i + 1) + ": " + v.error };
                const item = v.item;
                item.id = raw.id || ("cls_" + seq++);
                built.push(item);
            }
        } else if (parsed && typeof parsed === "object") {
            let foundAnyDay = false;
            for (let d = 0; d < root.dayKeys.length; d++) {
                const key = root.dayKeys[d];
                if (!Array.isArray(parsed[key])) continue;
                foundAnyDay = true;
                const list = parsed[key];
                for (let i = 0; i < list.length; i++) {
                    const raw = list[i];
                    const v = validateClass(raw.title || raw.subject, raw.room, raw.start, raw.end, raw.teacher, d, raw.type);
                    if (!v.ok) return { ok: false, error: key.toUpperCase() + " #" + (i + 1) + ": " + v.error };
                    const item = v.item;
                    item.id = key + "_" + (i + 1) + "_" + seq++;
                    built.push(item);
                }
            }
            if (!foundAnyDay) {
                return { ok: false, error: "Ожидается объект с ключами mon, tue, wed, thu, fri, sat, sun." };
            }
        } else {
            return { ok: false, error: "JSON должен быть объектом по дням недели или массивом пар." };
        }

        root.scheduleList = _sortSchedule(built);
        root.ensureAllGradesSubjects();
        scheduleSaveState();
        evaluate();
        return { ok: true, count: built.length };
    }

    // --- Settings ---
    function setAutoDnd(enabled) {
        root.autoDnd = !!enabled;
        scheduleSaveState();
        if (!root.autoDnd) {
            _restoreDndIfManaged("autoDnd выключен пользователем");
        }
        evaluate();
    }

    function setDryRunDnd(enabled) {
        const nextVal = !!enabled;
        if (nextVal === root.dryRunDnd) return;
        _restoreDndIfManaged("переключение режима dryRunDnd");
        root.dryRunDnd = nextVal;
        root.dndActive = nextVal ? root._dryRunDndState : NotifService.dndEnabled;
        scheduleSaveState();
        _recordLog(
            currentDateTime(),
            "Режим DND изменён",
            nextVal ? "Dry-Run включён (тестовый DND)" : "Реальный системный DND (NotifService)",
            "low",
            "dnd_mode",
            "",
            false
        );
        evaluate();
    }

    function setVaultPath(path) {
        const clean = String(path || "").trim();
        if (!clean || clean === root.vaultPath) return;
        root.vaultPath = clean;
        scheduleSaveState();
        root.refreshFlashcards();
    }

    function setPushMode(mode) {
        if (mode !== "create_only" && mode !== "append_or_create" && mode !== "overwrite") return;
        if (mode === root.pushMode) return;
        root.pushMode = mode;
        scheduleSaveState();
    }

    function setGroupBySubjectFolder(enabled) {
        const nextVal = !!enabled;
        if (nextVal === root.groupBySubjectFolder) return;
        root.groupBySubjectFolder = nextVal;
        scheduleSaveState();
    }

    function openInObsidian(absPath) {
        const clean = String(absPath || root.lastSavedPath || "").trim();
        if (!clean) return;
        const uri = "obsidian://open?path=" + encodeURIComponent(clean);
        Quickshell.execDetached(["xdg-open", uri]);
    }

    function handleClipboardPaste(subject, vaultPathArg) {
        const subj = String(subject || "Note").trim() || "Note";
        const vPath = String(vaultPathArg !== undefined ? vaultPathArg : root.vaultPath).trim();
        clipImageProc.command = [root.helperBin, "--paste-clipboard-image", subj, vPath];
        clipImageProc.running = false;
        clipImageProc.running = true;
    }

    function listRecentNotes(subject, vaultPathArg, limit) {
        const subj = String(subject || "").trim();
        if (!subj) {
            root.recentNotes = [];
            root.recentNotesUpdated([]);
            return;
        }
        const vPath = String(vaultPathArg !== undefined ? vaultPathArg : root.vaultPath).trim();
        const lim = Math.max(1, Math.min(20, Math.floor(Number(limit) || 5)));
        recentNotesProc.command = [
            root.helperBin,
            "--list-recent-notes",
            subj,
            vPath,
            String(lim),
            root.groupBySubjectFolder ? "1" : "0"
        ];
        recentNotesProc.running = false;
        recentNotesProc.running = true;
    }

    function readNoteContent(absPath) {
        const clean = String(absPath || "").trim();
        if (!clean) {
            root.noteContentLoaded(false, "", "", "", "Путь к файлу пуст.");
            return;
        }
        readNoteProc.command = [root.helperBin, "--read-note", clean];
        readNoteProc.running = false;
        readNoteProc.running = true;
    }

    // --- Grades & GPA Tracker ---
    function _defaultGradeSubject() {
        return {
            credits: 3,
            absences: 0,
            maxAbsences: 4,
            targetGrade: "A",
            categories: [
                { id: "labs",    name: "Labs",    weight: 30, dropLowest: false, isLab: true,  items: [] },
                { id: "quizzes", name: "Quizzes", weight: 20, dropLowest: true,  isLab: false, items: [] },
                { id: "midterm", name: "Midterm", weight: 20, dropLowest: false, isLab: false, items: [] },
                { id: "final",   name: "Final",   weight: 30, dropLowest: false, isLab: false, items: [] }
            ]
        };
    }

    function ensureAllGradesSubjects() {
        const names = uniqueSubjects();
        const cur = root.gradesData || ({ scale: "4.0", prevGpa: 0.0, prevCredits: 0, subjects: ({}) });
        const curSubs = (cur.subjects && typeof cur.subjects === "object") ? cur.subjects : ({});
        let changed = false;
        const nextSubs = Object.assign({}, curSubs);
        for (let i = 0; i < names.length; i++) {
            const name = names[i];
            if (!name || nextSubs[name]) continue;
            nextSubs[name] = _defaultGradeSubject();
            changed = true;
        }
        if (changed) {
            root.gradesData = {
                scale: cur.scale || "4.0",
                prevGpa: Number(cur.prevGpa || 0),
                prevCredits: Number(cur.prevCredits || 0),
                subjects: nextSubs
            };
        }
    }

    function updateGradesData(nextData) {
        if (!nextData || typeof nextData !== "object") return;
        root.gradesData = nextData;
        scheduleSaveState();
    }

    function exportSemesterReport(vaultPathArg, markdownContent) {
        if (root.reportExportBusy) return;
        const vPath = String(vaultPathArg !== undefined && vaultPathArg !== "" ? vaultPathArg : root.vaultPath).trim();
        const payload = {
            vault_path: vPath,
            date: _formatDateKey(currentDateTime()),
            content: String(markdownContent || "")
        };
        root.reportExportBusy = true;
        exportReportProc.running = false;
        exportReportProc.stdinEnabled = true;
        exportReportProc.command = [root.helperBin, "--export-semester-report-stdin"];
        exportReportProc.running = true;
        exportReportProc.write(JSON.stringify(payload));
        exportReportProc.stdinEnabled = false;
    }

    // --- Knowledge Graph Scanner, Mode & Settings ---
    function defaultGraphSettings() {
        return {
            showTags: true,
            showTasks: true,
            hideOrphans: false,
            studyStatus: "all",
            showArrows: true,
            textFadeThreshold: -0.40,
            nodeSizeScale: 1.00,
            scaleByDegree: true,
            lineThickness: 1.30,
            clickAction: "obsidian",
            centerForce: 0.45,
            repelForce: 11.00,
            linkForce: 0.50,
            linkDistance: 160.0,
            animSpeedMul: 1.00
        };
    }

    function updateGraphSettings(partial) {
        if (!partial || typeof partial !== "object") return;
        const next = Object.assign({}, root.defaultGraphSettings(), root.graphSettings || ({}), partial);
        root.graphSettings = next;
        scheduleSaveState();
    }

    function resetGraphSettings() {
        root.graphSettings = root.defaultGraphSettings();
        scheduleSaveState();
    }

    function setGraphMode(mode) {
        const m = String(mode || "").trim();
        if (m !== "git" && m !== "skill" && m !== "radial" && m !== "metro" && m !== "constellation") return;
        if (m === root.graphMode) return;
        root.graphMode = m;
        scheduleSaveState();
    }

    function refreshGraphData(): void {
        root.graphLoading = true;
        graphProc.command = [root.helperBin, "--scan-graph", root.vaultPath, root.statePath];
        graphProc.running = false;
        graphProc.running = true;
    }

    function setFxEnabled(enabled) {
        root.fxOverrideOff = !enabled;
    }

    function dismissBanner() {
        root.bannerVisible = false;
    }

    function clearAlertLog() {
        root.alertLog = [];
        root.bannerVisible = false;
    }

    // --- Alerts & DND ---
    function _recordLog(nowDt, title, body, urgency, threshold, classId, sendSystem) {
        const entry = {
            time: _formatTimeStr(nowDt),
            date: _formatDateKey(nowDt),
            title: title,
            body: body,
            urgency: urgency,
            threshold: threshold,
            classId: classId
        };
        const updated = [entry].concat(root.alertLog);
        if (updated.length > 100) updated.length = 100;
        root.alertLog = updated;

        if (threshold !== "dnd_event" && threshold !== "dnd_mode" && threshold !== "obsidian_push") {
            root.bannerTitle = title;
            root.bannerBody = body;
            root.bannerUrgency = urgency;
            root.bannerVisible = true;
        }

        if (sendSystem) {
            Quickshell.execDetached(["notify-send", "-u", urgency, "-a", "Student Companion", title, body]);
        }
    }

    function _restoreDndIfManaged(reason) {
        if (!root._dndManaged) return;
        const prev = root._dndPrevState;
        root._dndManaged = false;
        if (!prev) {
            if (root.dryRunDnd) {
                root._dryRunDndState = false;
                root.dndActive = false;
                _recordLog(currentDateTime(), "DND восстановлен", "[DRY-RUN] DND -> ВЫКЛ (" + reason + ")", "low", "dnd_event", "", false);
            } else {
                NotifService.setDnd(false);
                root.dndActive = false;
                _recordLog(currentDateTime(), "DND восстановлен", "[NotifService] DND -> ВЫКЛ (" + reason + ")", "low", "dnd_event", "", false);
            }
        } else {
            root.dndActive = true;
            _recordLog(currentDateTime(), "DND сохранён", "DND был включён пользователем до пары — оставлен включённым (" + reason + ").", "low", "dnd_event", "", false);
        }
    }

    function _syncDnd(inClass, nowDt) {
        if (root.autoDnd && inClass) {
            if (!root._dndManaged) {
                const prev = root.dryRunDnd ? root._dryRunDndState : NotifService.dndEnabled;
                root._dndPrevState = prev;
                root._dndManaged = true;
                if (!prev) {
                    if (root.dryRunDnd) {
                        root._dryRunDndState = true;
                        root.dndActive = true;
                        _recordLog(nowDt, "Авто-DND включён", "[DRY-RUN] DND -> ВКЛ", "low", "dnd_event", "", false);
                    } else {
                        NotifService.setDnd(true);
                        root.dndActive = true;
                        _recordLog(nowDt, "Авто-DND включён", "[NotifService] DND -> ВКЛ", "low", "dnd_event", "", false);
                    }
                } else {
                    root.dndActive = true;
                    _recordLog(nowDt, "Авто-DND: уже включён", "Пользователь включил DND до пары — состояние сохранится.", "low", "dnd_event", "", false);
                }
            }
        } else {
            _restoreDndIfManaged(inClass ? "autoDnd выключен" : "пара завершилась");
            if (!root._dndManaged) {
                root.dndActive = root.dryRunDnd ? root._dryRunDndState : NotifService.dndEnabled;
            }
        }
    }

    function evaluate(): void {
        const nowDt = new Date();
        const h = nowDt.getHours();
        const m = nowDt.getMinutes();
        const s = nowDt.getSeconds();
        const nowSec = h * 3600 + m * 60 + s;
        const dateKey = _formatDateKey(nowDt);
        const isoWd = _jsWeekdayToIso0(nowDt);

        if (root._lastAlertDateKey !== "" && root._lastAlertDateKey !== dateKey) {
            root._sentAlerts = Object.create(null);
        }
        root._lastAlertDateKey = dateKey;

        root.clockText = _pad2(h) + ":" + _pad2(m) + ":" + _pad2(s);
        if (root.todayDateText !== dateKey) root.todayDateText = dateKey;
        if (root.currentWeekday !== isoWd) root.currentWeekday = isoWd;

        if (root._cachedTodayWd !== isoWd || root._cachedTodayVer !== root._scheduleVersion) {
            root._todayClassesCache = classesForDay(isoWd);
            root._cachedTodayWd = isoWd;
            root._cachedTodayVer = root._scheduleVersion;
        }
        const todayClasses = root._todayClassesCache;

        let activeCls = null;
        let activeStartSec = 0;
        let activeEndSec = 0;
        let nextCls = null;
        let nextStartSec = 0;

        for (let i = 0; i < todayClasses.length; i++) {
            const c = todayClasses[i];
            const sMin = (c._startMin !== undefined) ? c._startMin : _parseHHMM(c.start);
            const eMin = (c._endMin !== undefined) ? c._endMin : _parseHHMM(c.end);
            if (sMin < 0 || eMin < 0) continue;
            const sSec = sMin * 60;
            const eSec = eMin * 60;

            if (sSec <= nowSec && nowSec < eSec) {
                activeCls = c;
                activeStartSec = sSec;
                activeEndSec = eSec;
            } else if (sSec > nowSec && nextCls === null) {
                nextCls = c;
                nextStartSec = sSec;
            }

            // Threshold alerts with strict dedup and 60s forward window (integer seconds, 0 allocations)
            for (let j = 0; j < root._alertSpecs.length; j++) {
                const sp = root._alertSpecs[j];
                const anchorSec = sp.anchor === "start" ? sSec : eSec;
                const deltaSec = nowSec - (anchorSec + sp.offsetSec);
                if (deltaSec < 0 || deltaSec >= 60) continue;

                const dKey = dateKey + "|" + c.id + "|" + sp.key;
                if (root._sentAlerts[dKey]) continue;
                root._sentAlerts[dKey] = true;

                const body = sp.tpl === "dash"
                             ? (c.subject + " — " + c.room)
                             : (c.subject + " (" + c.room + ")");
                _recordLog(nowDt, sp.title, body, sp.urgency, sp.key, c.id, true);
            }
        }

        _syncDnd(activeCls !== null, nowDt);

        if (activeCls !== null) {
            const rem = Math.max(0, activeEndSec - nowSec);
            const durSec = Math.max(1, activeEndSec - activeStartSec);
            root.statusState = "in_class";
            root.statusLabel = "Идёт пара";
            root.activeSubject = activeCls.subject;
            root.activeRoom = activeCls.room;
            root.activeType = activeCls.type || "";
            root.activeTeacher = activeCls.teacher || "";
            root.activeTimeRange = activeCls.start + "–" + activeCls.end;
            root.activeClassId = activeCls.id;
            root.activeProgress = Math.max(0.0, Math.min(1.0, (nowSec - activeStartSec) / durSec));
            root.countdownSeconds = rem;
            root.countdownText = _formatCountdown(rem);
        } else if (nextCls !== null) {
            const rem = Math.max(0, nextStartSec - nowSec);
            root.statusState = "upcoming";
            root.statusLabel = "Скоро пара";
            root.activeSubject = nextCls.subject;
            root.activeRoom = nextCls.room;
            root.activeType = nextCls.type || "";
            root.activeTeacher = nextCls.teacher || "";
            root.activeTimeRange = nextCls.start + "–" + nextCls.end;
            root.activeClassId = nextCls.id;
            root.activeProgress = 0.0;
            root.countdownSeconds = rem;
            root.countdownText = _formatCountdown(rem);
        } else {
            root.statusState = "finished";
            root.statusLabel = todayClasses.length === 0 ? "Сегодня выходной" : "Пары закончились";
            root.activeSubject = "Свободное время";
            root.activeRoom = "—";
            root.activeType = "";
            root.activeTeacher = "";
            root.activeTimeRange = "";
            root.activeClassId = "";
            root.activeProgress = 0.0;
            root.countdownSeconds = 0;
            root.countdownText = "00:00:00";
        }
    }

    // --- Independent background-safe Hourglass Timer ---
    function hourglassDurationLabel() {
        const totalMin = Math.round(root.hourglassTotalMs / 60000);
        const h = Math.floor(totalMin / 60);
        const m = totalMin % 60;
        if (h > 0 && m > 0) return h + " ч " + m + " мин";
        if (h > 0) return h + " ч";
        return m + " мин";
    }

    function setHourglassDuration(hours, minutes) {
        const ch = Math.max(0, Math.min(12, Math.floor(hours)));
        const cm = Math.max(0, Math.min(59, Math.floor(minutes)));
        let ms = (ch * 3600 + cm * 60) * 1000;
        if (ms <= 0) ms = 60 * 1000;
        root.hourglassRunning = false;
        root.hourglassFinished = false;
        root.hourglassTotalMs = ms;
        root.hourglassRemainingMs = ms;
    }

    function startHourglass() {
        if (root.hourglassFinished || root.hourglassRemainingMs <= 0) {
            root.hourglassRemainingMs = root.hourglassTotalMs;
            root.hourglassFinished = false;
        }
        root._hourglassEndEpochMs = Date.now() + root.hourglassRemainingMs;
        root.hourglassRunning = true;
    }

    function pauseHourglass() {
        if (!root.hourglassRunning) return;
        root.hourglassRemainingMs = Math.max(0, Math.round(root._hourglassEndEpochMs - Date.now()));
        root.hourglassRunning = false;
    }

    function resetHourglass() {
        root.hourglassRunning = false;
        root.hourglassFinished = false;
        root.hourglassRemainingMs = root.hourglassTotalMs;
    }

    function startHourglassSeconds(sec) {
        const clamped = Math.max(1, Math.floor(Number(sec) || 1));
        const ms = clamped * 1000;
        root.hourglassTotalMs = ms;
        root.hourglassRemainingMs = ms;
        root.hourglassFinished = false;
        root._hourglassEndEpochMs = Date.now() + ms;
        root.hourglassRunning = true;
    }

    // --- Per-subject Note Drafts ---
    function getDraft(subject) {
        const key = String(subject || "").trim();
        if (!key || !root.draftsBySubject || !root.draftsBySubject[key]) {
            return { text: "", topic: "" };
        }
        const entry = root.draftsBySubject[key];
        return {
            text: String(entry.text || ""),
            topic: String(entry.topic || "")
        };
    }

    function setDraft(subject, text, topic) {
        const key = String(subject || "").trim();
        if (!key) return;
        const txt = String(text || "");
        const tp = String(topic || "");
        const prev = root.draftsBySubject[key];
        if (prev && prev.text === txt && prev.topic === tp) return;
        if (!prev && txt === "" && tp === "") return;

        const next = Object.assign({}, root.draftsBySubject);
        if (txt === "" && tp === "") {
            delete next[key];
        } else {
            next[key] = { text: txt, topic: tp };
        }
        root.draftsBySubject = next;
        scheduleSaveState();
    }

    function clearDraft(subject) {
        const key = String(subject || "").trim();
        if (!key || !root.draftsBySubject[key]) return;
        const next = Object.assign({}, root.draftsBySubject);
        delete next[key];
        root.draftsBySubject = next;
        scheduleSaveState();
    }

    // --- Homework collector (`- [ ] ...`) ---
    function _extractHomeworkFromNote(content, subject, dateStr) {
        const subj = String(subject || "").trim();
        const dt = String(dateStr || _formatDateKey(currentDateTime())).trim();
        const lines = String(content || "").split(/\r?\n/);
        const taskRe = /^\s*-\s*\[\s*\]\s+(.+)$/;

        const existingKeys = ({});
        const list = (root.homeworkList || []).slice();
        for (let i = 0; i < list.length; i++) {
            const it = list[i];
            if (it) existingKeys[String(it.subject || "") + "||" + String(it.text || "").trim()] = true;
        }

        const added = [];
        let seq = 0;
        for (let i = 0; i < lines.length; i++) {
            const m = taskRe.exec(lines[i]);
            if (!m) continue;
            const taskText = String(m[1] || "").trim();
            if (!taskText) continue;
            const dKey = subj + "||" + taskText;
            if (existingKeys[dKey]) continue;
            existingKeys[dKey] = true;
            seq++;
            added.push({
                id: "hw_" + Date.now().toString(36) + "_" + seq + "_" + Math.floor(Math.random() * 1000),
                subject: subj,
                text: taskText,
                date: dt,
                done: false
            });
        }
        if (added.length === 0) return;
        root.homeworkList = added.concat(list);
        scheduleSaveState();
    }

    function toggleHomework(hwId) {
        const list = root.homeworkList || [];
        let changed = false;
        const next = [];
        for (let i = 0; i < list.length; i++) {
            const it = list[i];
            if (it && it.id === hwId) {
                next.push({
                    id: it.id,
                    subject: it.subject,
                    text: it.text,
                    date: it.date,
                    done: !it.done
                });
                changed = true;
            } else {
                next.push(it);
            }
        }
        if (!changed) return;
        root.homeworkList = next;
        scheduleSaveState();
    }

    function removeHomework(hwId) {
        const list = root.homeworkList || [];
        const next = list.filter(it => it && it.id !== hwId);
        if (next.length === list.length) return;
        root.homeworkList = next;
        scheduleSaveState();
    }

    function clearDoneHomework() {
        const list = root.homeworkList || [];
        const next = list.filter(it => it && !it.done);
        if (next.length === list.length) return;
        root.homeworkList = next;
        scheduleSaveState();
    }

    // --- Flashcards Scanner, Custom CRUD & Import ---
    function _rebuildFlashcardsList() {
        const seen = ({});
        const merged = [];
        const custom = root.customFlashcards || [];
        for (let i = 0; i < custom.length; i++) {
            const c = custom[i];
            if (!c || !c.front || !c.back) continue;
            const k = String(c.subject || "").toLowerCase() + "||" + String(c.front || "").toLowerCase();
            if (seen[k]) continue;
            seen[k] = true;
            merged.push(c);
        }
        const scanned = root._scannedFlashcards || [];
        for (let i = 0; i < scanned.length; i++) {
            const c = scanned[i];
            if (!c || !c.front || !c.back) continue;
            const k = String(c.subject || "").toLowerCase() + "||" + String(c.front || "").toLowerCase();
            if (seen[k]) continue;
            seen[k] = true;
            merged.push(c);
        }
        root.flashcardsList = merged;
    }

    function refreshFlashcards(): void {
        root.flashcardsLoading = true;
        root._flashcardsInitialized = true;
        flashcardsProc.running = false;
        flashcardsProc.stdinEnabled = true;
        flashcardsProc.command = [root.helperBin, "--scan-flashcards-stdin", root.vaultPath];
        flashcardsProc.running = true;
        flashcardsProc.write(JSON.stringify(root.draftsBySubject || ({})));
        flashcardsProc.stdinEnabled = false;
    }

    function addCustomFlashcard(subject, front, back) {
        const subj = String(subject || "Заметки").trim() || "Заметки";
        const f = String(front || "").trim();
        const b = String(back || "").trim();
        if (!f) return { ok: false, error: "Введите термин или вопрос." };
        if (!b) return { ok: false, error: "Введите ответ или определение." };
        const card = {
            id: "fc_c_" + Date.now().toString(36) + "_" + Math.floor(Math.random() * 1000),
            subject: subj,
            front: f,
            back: b,
            source: "Custom",
            kind: "custom"
        };
        const next = [card].concat(root.customFlashcards || []);
        root.customFlashcards = next;
        root._rebuildFlashcardsList();
        scheduleSaveState();
        return { ok: true, card: card };
    }

    function deleteCustomFlashcard(cardId) {
        const cid = String(cardId || "").trim();
        if (!cid) return false;
        const list = root.customFlashcards || [];
        const next = list.filter(c => c && c.id !== cid);
        if (next.length === list.length) return false;
        root.customFlashcards = next;
        if (root.flashcardStats && root.flashcardStats[cid] !== undefined) {
            const stNext = Object.assign({}, root.flashcardStats);
            delete stNext[cid];
            root.flashcardStats = stNext;
        }
        root._rebuildFlashcardsList();
        scheduleSaveState();
        return true;
    }

    function importFlashcardsFromFile(subject, filePath) {
        const subj = String(subject || "Заметки").trim() || "Заметки";
        const fp = String(filePath || "").trim();
        if (!fp) {
            root.flashcardsImported(false, 0, "Укажите путь к файлу.");
            return;
        }
        root._pendingImportTarget = subj;
        importFcProc.running = false;
        importFcProc.stdinEnabled = true;
        importFcProc.command = [root.helperBin, "--import-flashcards-stdin", subj, "file"];
        importFcProc.running = true;
        importFcProc.write(fp);
        importFcProc.stdinEnabled = false;
    }

    function importFlashcardsFromText(subject, rawText) {
        const subj = String(subject || "Заметки").trim() || "Заметки";
        const txt = String(rawText || "");
        if (!txt.trim()) {
            root.flashcardsImported(false, 0, "Текст для импорта пуст.");
            return;
        }
        root._pendingImportTarget = subj;
        importFcProc.running = false;
        importFcProc.stdinEnabled = true;
        importFcProc.command = [root.helperBin, "--import-flashcards-stdin", subj, "text"];
        importFcProc.running = true;
        importFcProc.write(txt);
        importFcProc.stdinEnabled = false;
    }

    signal filePickerRequested(var filters, string callbackId)

    function pickFlashcardImportFile() {
        root.filePickerRequested([".md", ".txt", ".json", ".tsv", ".csv"], "student-flashcards");
    }

    function deliverPickedFile(callbackId, pickedPath) {
        const picked = String(pickedPath || "").trim();
        if (callbackId === "student-flashcards" && picked !== "") {
            root.flashcardFilePicked(picked);
        }
    }

    function markFlashcard(cardId, status) {
        const cid = String(cardId || "").trim();
        if (!cid || (status !== "known" && status !== "repeat")) return;
        const next = Object.assign({}, root.flashcardStats || ({}));
        next[cid] = status;
        root.flashcardStats = next;
        scheduleSaveState();
    }

    function resetFlashcardProgress(subjectFilter) {
        const target = String(subjectFilter || "ALL").trim();
        if (!target || target === "ALL") {
            root.flashcardStats = ({});
            scheduleSaveState();
            return;
        }
        const next = Object.assign({}, root.flashcardStats || ({}));
        const list = root.flashcardsList || [];
        let changed = false;
        for (let i = 0; i < list.length; i++) {
            const c = list[i];
            if (c && c.subject === target && next[c.id] !== undefined) {
                delete next[c.id];
                changed = true;
            }
        }
        if (changed) {
            root.flashcardStats = next;
            scheduleSaveState();
        }
    }

    function flashcardSubjects() {
        const present = ({});
        const list = root.flashcardsList || [];
        for (let i = 0; i < list.length; i++) {
            const s = list[i] ? String(list[i].subject || "").trim() : "";
            if (s) present[s] = true;
        }
        const out = [];
        const added = ({});
        const schedOrder = uniqueSubjects();
        for (let i = 0; i < schedOrder.length; i++) {
            const s = schedOrder[i];
            if (present[s] && !added[s]) {
                added[s] = true;
                out.push(s);
            }
        }
        const rest = Object.keys(present).filter(s => !added[s]).sort();
        return out.concat(rest);
    }

    // --- Obsidian Push (async via Process array args) ---
    function pushToObsidian(content, classId, vaultArg, modeArg, noteTitle) {
        if (root.pushBusy) return;
        const vPath = String(vaultArg !== undefined ? vaultArg : root.vaultPath).trim();
        const pMode = String(modeArg !== undefined ? modeArg : root.pushMode).trim();
        if (vPath && vPath !== root.vaultPath) root.vaultPath = vPath;
        if ((pMode === "create_only" || pMode === "append_or_create" || pMode === "overwrite") && pMode !== root.pushMode) {
            root.pushMode = pMode;
        }
        scheduleSaveState();

        const dayRu = ["Пн", "Вт", "Ср", "Чт", "Пт", "Сб", "Вс"];
        const selected = findClass(classId)
                      || findClass(root.activeClassId)
                      || defaultSlotForSubject(defaultNoteSubject());
        const nowDt = currentDateTime();
        const weekdayLabel = (selected && selected.weekday !== null && selected.weekday !== undefined
                              && Number(selected.weekday) >= 0 && Number(selected.weekday) < dayRu.length)
                             ? dayRu[Number(selected.weekday)] : "";

        const payload = {
            content: String(content || ""),
            subject: selected ? selected.subject : "Заметка",
            note_title: String(noteTitle || "").trim(),
            date: _formatDateKey(nowDt),
            weekday: weekdayLabel,
            time_start: selected ? selected.start : "",
            time_end: selected ? selected.end : "",
            room: selected ? selected.room : "",
            type: selected ? (selected.type || "") : "",
            teacher: selected ? (selected.teacher || "") : "",
            vault_path: vPath,
            push_mode: pMode,
            group_by_subject_folder: root.groupBySubjectFolder,
            time_now: _formatTimeStr(nowDt)
        };

        root._pendingPushMeta = {
            content: payload.content,
            subject: payload.subject,
            date: payload.date
        };
        root.pushBusy = true;
        pushProc.running = false;
        pushProc.stdinEnabled = true;
        pushProc.command = [root.helperBin, "--push-obsidian-stdin"];
        pushProc.running = true;
        pushProc.write(JSON.stringify(payload));
        pushProc.stdinEnabled = false;
    }

    // --- State Persistence (atomic via student_companion.py) ---
    function scheduleSaveState() {
        if (!root.stateLoaded) return;
        saveDebounceTimer.restart();
    }

    function _buildStateJson() {
        return JSON.stringify({
            schemaVersion: root.schemaVersion,
            config: {
                vaultPath: root.vaultPath,
                autoDnd: root.autoDnd,
                dryRunDnd: root.dryRunDnd,
                obsidianMode: root.obsidianMode,
                pushMode: root.pushMode,
                groupBySubjectFolder: root.groupBySubjectFolder,
                graphMode: root.graphMode
            },
            schedule: root.scheduleList,
            tasks: root.tasksList,
            draftsBySubject: root.draftsBySubject,
            homeworkList: root.homeworkList,
            flashcardStats: root.flashcardStats,
            customFlashcards: root.customFlashcards,
            gradesData: root.gradesData,
            graphSettings: root.graphSettings
        });
    }

    property Timer saveDebounceTimer: Timer {
        interval: 180
        repeat: false
        onTriggered: {
            saveStateProc.running = false;
            saveStateProc.stdinEnabled = true;
            saveStateProc.command = [root.helperBin, "--save-state-stdin", root.statePath];
            saveStateProc.running = true;
            saveStateProc.write(root._buildStateJson());
            saveStateProc.stdinEnabled = false;
        }
    }

    property Timer tickTimer: Timer {
        interval: 1000
        repeat: true
        running: true
        onTriggered: root.evaluate()
    }

    property Timer hourglassTimer: Timer {
        interval: 250
        repeat: true
        running: root.hourglassRunning
        onTriggered: {
            const left = Math.round(root._hourglassEndEpochMs - Date.now());
            if (left <= 0) {
                root.hourglassRemainingMs = 0;
                root.hourglassRunning = false;
                root.hourglassFinished = true;
                _recordLog(
                    currentDateTime(),
                    "Песочные часы: время вышло!",
                    "Завершён таймер на " + root.hourglassDurationLabel() + ".",
                    "critical",
                    "hourglass_done",
                    "",
                    true
                );
                root.hourglassCompleted();
            } else {
                root.hourglassRemainingMs = left;
            }
        }
    }

    property Process loadStateProc: Process {
        command: [root.helperBin, "--load-state", root.statePath]
        stdout: StdioCollector {
            onStreamFinished: {
                const raw = text.trim();
                if (!raw) {
                    root.stateLoaded = true;
                    return;
                }
                try {
                    const res = JSON.parse(raw);
                    if (res && res.ok && res.state) {
                        const st = res.state;
                        if (st.schemaVersion) root.schemaVersion = st.schemaVersion;
                        if (st.config) {
                            if (st.config.vaultPath) root.vaultPath = String(st.config.vaultPath);
                            if (st.config.autoDnd !== undefined) root.autoDnd = !!st.config.autoDnd;
                            if (st.config.dryRunDnd !== undefined) root.dryRunDnd = !!st.config.dryRunDnd;
                            if (st.config.obsidianMode) root.obsidianMode = String(st.config.obsidianMode);
                            if (st.config.pushMode) root.pushMode = String(st.config.pushMode);
                            if (st.config.groupBySubjectFolder !== undefined) root.groupBySubjectFolder = !!st.config.groupBySubjectFolder;
                            if (st.config.graphMode) root.graphMode = String(st.config.graphMode);
                        }
                        if (Array.isArray(st.schedule)) {
                            root.scheduleList = root._sortSchedule(st.schedule);
                        }
                        if (Array.isArray(st.tasks)) {
                            root.tasksList = st.tasks;
                        }
                        if (st.draftsBySubject && typeof st.draftsBySubject === "object" && !Array.isArray(st.draftsBySubject)) {
                            root.draftsBySubject = st.draftsBySubject;
                        }
                        if (Array.isArray(st.homeworkList)) {
                            root.homeworkList = st.homeworkList;
                        }
                        if (st.flashcardStats && typeof st.flashcardStats === "object" && !Array.isArray(st.flashcardStats)) {
                            root.flashcardStats = st.flashcardStats;
                        }
                        if (Array.isArray(st.customFlashcards)) {
                            root.customFlashcards = st.customFlashcards;
                        }
                        if (st.gradesData && typeof st.gradesData === "object" && !Array.isArray(st.gradesData)) {
                            root.gradesData = st.gradesData;
                        }
                        if (st.graphSettings && typeof st.graphSettings === "object" && !Array.isArray(st.graphSettings)) {
                            root.graphSettings = Object.assign(root.defaultGraphSettings(), st.graphSettings);
                        }
                    } else if (res && res.error) {
                        console.warn("StudentService load error:", res.error);
                    }
                } catch (err) {
                    console.warn("StudentService JSON parse error:", err);
                }
                root.ensureAllGradesSubjects();
                root.stateLoaded = true;
                root.evaluate();
                root._rebuildFlashcardsList();
                if (root.visible && !root._flashcardsInitialized) {
                    root.refreshFlashcards();
                }
            }
        }
    }

    property Process saveStateProc: Process {
        stdout: StdioCollector {
            onStreamFinished: {
                const raw = text.trim();
                if (!raw) return;
                try {
                    const res = JSON.parse(raw);
                    if (res && !res.ok && res.error) {
                        console.warn("StudentService save error:", res.error);
                    }
                } catch (err) {
                    console.warn("StudentService save parse error:", err);
                }
            }
        }
    }

    property Process pushProc: Process {
        onRunningChanged: {
            if (!running) Qt.callLater(() => { if (!pushProc.running && root.pushBusy) root.pushBusy = false; });
        }
        stdout: StdioCollector {
            onStreamFinished: {
                const meta = root._pendingPushMeta;
                root._pendingPushMeta = null;
                root.pushBusy = false;
                const raw = text.trim();
                if (!raw) {
                    root.obsidianPushFinished(false, "", "", "Пустой ответ от student_helper");
                    return;
                }
                try {
                    const res = JSON.parse(raw);
                    if (res && res.ok) {
                        const savedPath = String(res.path || "");
                        const act = String(res.action || "created");
                        root.lastSavedPath = savedPath;
                        if (meta) {
                            root._extractHomeworkFromNote(meta.content, meta.subject, meta.date);
                        }
                        root._recordLog(
                            root.currentDateTime(),
                            "Obsidian: заметка сохранена",
                            "[" + act + "] " + savedPath,
                            "low",
                            "obsidian_push",
                            root.activeClassId,
                            false
                        );
                        root.obsidianPushFinished(true, savedPath, act, "");
                        root.refreshFlashcards();
                    } else {
                        const errText = (res && res.error) ? String(res.error) : "Неизвестная ошибка экспорта.";
                        root.obsidianPushFinished(false, "", "", errText);
                    }
                } catch (err) {
                    root.obsidianPushFinished(false, "", "", "Ошибка разбора JSON: " + err);
                }
            }
        }
    }

    property Process flashcardsProc: Process {
        onRunningChanged: {
            if (!running) Qt.callLater(() => { if (!flashcardsProc.running && root.flashcardsLoading) root.flashcardsLoading = false; });
        }
        stdout: StdioCollector {
            onStreamFinished: {
                root.flashcardsLoading = false;
                const raw = text.trim();
                if (!raw) return;
                try {
                    const res = JSON.parse(raw);
                    if (res && res.ok) {
                        root._scannedFlashcards = Array.isArray(res.cards) ? res.cards : [];
                        root._rebuildFlashcardsList();
                    } else if (res && res.error) {
                        console.warn("StudentService flashcards error:", res.error);
                    }
                } catch (err) {
                    console.warn("StudentService flashcards parse error:", err);
                }
            }
        }
    }

    property Process importFcProc: Process {
        stdout: StdioCollector {
            onStreamFinished: {
                const raw = text.trim();
                if (!raw) {
                    root.flashcardsImported(false, 0, "Пустой ответ от student_companion.py");
                    return;
                }
                try {
                    const res = JSON.parse(raw);
                    if (res && res.ok && Array.isArray(res.cards)) {
                        const incoming = res.cards;
                        const existing = (root.customFlashcards || []).slice();
                        const seen = ({});
                        for (let i = 0; i < existing.length; i++) {
                            const c = existing[i];
                            if (c) seen[String(c.subject || "").toLowerCase() + "||" + String(c.front || "").toLowerCase()] = true;
                        }
                        const added = [];
                        for (let i = 0; i < incoming.length; i++) {
                            const c = incoming[i];
                            if (!c || !c.front || !c.back) continue;
                            const k = String(c.subject || "").toLowerCase() + "||" + String(c.front || "").toLowerCase();
                            if (seen[k]) continue;
                            seen[k] = true;
                            added.push(c);
                        }
                        if (added.length > 0) {
                            root.customFlashcards = added.concat(existing);
                            root._rebuildFlashcardsList();
                            root.scheduleSaveState();
                        }
                        root.flashcardsImported(true, added.length, added.length === 0 ? "Новых карточек не найдено (возможно, дубликаты)." : "");
                    } else {
                        root.flashcardsImported(false, 0, (res && res.error) ? String(res.error) : "Не удалось импортировать карточки.");
                    }
                } catch (err) {
                    root.flashcardsImported(false, 0, "Ошибка разбора JSON: " + err);
                }
            }
        }
    }

    property Process clipImageProc: Process {
        stdout: StdioCollector {
            onStreamFinished: {
                const raw = text.trim();
                if (!raw) {
                    root.clipboardFallbackTextPaste();
                    return;
                }
                try {
                    const res = JSON.parse(raw);
                    if (res && res.ok && res.hasImage && res.wikiLink) {
                        root.clipboardImageSaved(true, String(res.wikiLink), "");
                    } else if (res && res.ok && !res.hasImage) {
                        root.clipboardFallbackTextPaste();
                    } else {
                        root.clipboardImageSaved(false, "", (res && res.error) ? String(res.error) : "Не удалось вставить изображение.");
                    }
                } catch (err) {
                    root.clipboardFallbackTextPaste();
                }
            }
        }
    }

    property Process recentNotesProc: Process {
        stdout: StdioCollector {
            onStreamFinished: {
                const raw = text.trim();
                if (!raw) {
                    root.recentNotes = [];
                    root.recentNotesUpdated([]);
                    return;
                }
                try {
                    const res = JSON.parse(raw);
                    if (res && res.ok && Array.isArray(res.notes)) {
                        root.recentNotes = res.notes;
                        root.recentNotesUpdated(res.notes);
                    }
                } catch (err) {
                    console.warn("StudentService recentNotes parse error:", err);
                }
            }
        }
    }

    property Process readNoteProc: Process {
        stdout: StdioCollector {
            onStreamFinished: {
                const raw = text.trim();
                if (!raw) {
                    root.noteContentLoaded(false, "", "", "", "Пустой ответ от student_companion.py");
                    return;
                }
                try {
                    const res = JSON.parse(raw);
                    if (res && res.ok) {
                        root.noteContentLoaded(true, String(res.body || ""), String(res.title || ""), String(res.path || ""), "");
                    } else {
                        root.noteContentLoaded(false, "", "", "", (res && res.error) ? String(res.error) : "Не удалось загрузить файл.");
                    }
                } catch (err) {
                    root.noteContentLoaded(false, "", "", "", "Ошибка разбора JSON: " + err);
                }
            }
        }
    }

    property Process exportReportProc: Process {
        onRunningChanged: {
            if (!running) Qt.callLater(() => { if (!exportReportProc.running && root.reportExportBusy) root.reportExportBusy = false; });
        }
        stdout: StdioCollector {
            onStreamFinished: {
                root.reportExportBusy = false;
                const raw = text.trim();
                if (!raw) {
                    root.semesterReportExported(false, "", "Пустой ответ от student_helper");
                    return;
                }
                try {
                    const res = JSON.parse(raw);
                    if (res && res.ok) {
                        const savedPath = String(res.path || "");
                        root.lastReportPath = savedPath;
                        root._recordLog(
                            root.currentDateTime(),
                            "Obsidian: Semester Report",
                            savedPath,
                            "low",
                            "obsidian_push",
                            "",
                            false
                        );
                        root.semesterReportExported(true, savedPath, "");
                    } else {
                        root.semesterReportExported(false, "", (res && res.error) ? String(res.error) : "Ошибка экспорта отчёта.");
                    }
                } catch (err) {
                    root.semesterReportExported(false, "", "Ошибка разбора JSON: " + err);
                }
            }
        }
    }

    property Process graphProc: Process {
        onRunningChanged: {
            if (!running) Qt.callLater(() => { if (!graphProc.running && root.graphLoading) root.graphLoading = false; });
        }
        stdout: StdioCollector {
            onStreamFinished: {
                root.graphLoading = false;
                const raw = text.trim();
                if (!raw) return;
                try {
                    const res = JSON.parse(raw);
                    if (res && res.ok) {
                        root.graphData = {
                            nodes: Array.isArray(res.nodes) ? res.nodes : [],
                            edges: Array.isArray(res.edges) ? res.edges : [],
                            subjects: Array.isArray(res.subjects) ? res.subjects : []
                        };
                    } else if (res && res.error) {
                        console.warn("StudentService graph error:", res.error);
                    }
                } catch (err) {
                    console.warn("StudentService graph parse error:", err);
                }
            }
        }
    }

    Component.onCompleted: {
        root.scheduleList = root._sortSchedule(root.scheduleList);
        root.ensureAllGradesSubjects();
        root.evaluate();
        loadStateProc.running = true;
    }

    Component.onDestruction: {
        tickTimer.stop();
        hourglassTimer.stop();
        saveDebounceTimer.stop();
        if (loadStateProc.running) loadStateProc.running = false;
        if (flashcardsProc.running) flashcardsProc.running = false;
        if (graphProc.running) graphProc.running = false;
        if (recentNotesProc.running) recentNotesProc.running = false;
        if (readNoteProc.running) readNoteProc.running = false;
        root._restoreDndIfManaged("перезагрузка Quickshell");
    }
}
