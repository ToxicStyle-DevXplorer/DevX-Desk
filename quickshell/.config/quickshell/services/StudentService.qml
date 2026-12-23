pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../theme"

QtObject {
    id: root

    // =========================================================================
    // [Core Service] STUDENT COMPANION (Background Schedule, Alerts, Auto-DND)
    // Stays alive when UI overlay is unloaded (550ms lazy Loader in shell.qml).
    // =========================================================================

    readonly property string scriptPath: Quickshell.env("HOME") + "/.config/quickshell/scripts/student_companion.py"
    readonly property string statePath: Quickshell.env("HOME") + "/.config/quickshell/config/student_state.json"

    property bool visible: false
    property int schemaVersion: 2
    property bool stateLoaded: false

    readonly property var dayKeys: ["mon", "tue", "wed", "thu", "fri", "sat", "sun"]

    property var scheduleList: [
        // Monday (0)
        { id: "mon_1", weekday: 0, start: "13:30", end: "15:00", subject: "CAL1", room: "B202", type: "SEC005", teacher: "Safarov Utkir" },
        { id: "mon_2", weekday: 0, start: "17:00", end: "18:30", subject: "P1", room: "A606", type: "SEC005", teacher: "Tashkhodjayev Rustam" },
        // Tuesday (1)
        { id: "tue_1", weekday: 1, start: "08:00", end: "09:30", subject: "INTRO IT", room: "A203", type: "SEC005", teacher: "Abdullaev Sarvar" },
        { id: "tue_2", weekday: 1, start: "11:00", end: "13:00", subject: "AER", room: "A614", type: "SEC009", teacher: "Neyaskulova Rano" },
        { id: "tue_3", weekday: 1, start: "13:30", end: "15:00", subject: "AE1", room: "A706", type: "SEC009", teacher: "Ergasheva Nazima" },
        // Wednesday (2)
        { id: "wed_1", weekday: 2, start: "08:00", end: "09:30", subject: "P1", room: "A606", type: "SEC005", teacher: "Tashkhodjayev Rustam" },
        { id: "wed_2", weekday: 2, start: "11:00", end: "12:30", subject: "OOP1", room: "B103 PC LAB", type: "SEC005", teacher: "Suvanov Sharof" },
        { id: "wed_3", weekday: 2, start: "12:30", end: "14:00", subject: "CAL1", room: "B209", type: "SEC005", teacher: "Safarov Utkir" },
        // Thursday (3)
        { id: "thu_1", weekday: 3, start: "11:00", end: "12:00", subject: "MENTAL EDUCATION", room: "B304 CONF", type: "SEC001", teacher: "" },
        { id: "thu_2", weekday: 3, start: "12:00", end: "14:00", subject: "PE1", room: "A502/A504", type: "SEC010", teacher: "Tashkhodjayev Rustam" },
        // Friday (4)
        { id: "fri_1", weekday: 4, start: "08:00", end: "09:30", subject: "INTRO IT", room: "B103 PC LAB", type: "SEC005", teacher: "Anvarov Akobirkhuja" },
        { id: "fri_2", weekday: 4, start: "09:30", end: "11:00", subject: "OOP1", room: "B103 PC LAB", type: "SEC005", teacher: "Suvanov Sharof" },
        { id: "fri_3", weekday: 4, start: "11:30", end: "13:00", subject: "AE1", room: "A705", type: "SEC009", teacher: "Ergasheva Nazima" }
    ]
    property var tasksList: []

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

    // Obsidian async push state
    property bool pushBusy: false
    signal obsidianPushFinished(bool ok, string savedPath, string action, string errorMsg)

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
                scheduleCount: root.scheduleList.length
            });
        }
        function reload(): void {
            loadStateProc.running = false;
            loadStateProc.running = true;
        }
    }

    function toggle() { root.visible = !root.visible; }
    function open() { root.visible = true; }
    function close() { root.visible = false; }

    // --- Helpers ---
    function _pad2(n) { return (n < 10 ? "0" : "") + n; }

    function _parseHHMM(val) {
        if (!val) return -1;
        const m = /^([01]\d|2[0-3]):([0-5]\d)$/.exec(String(val).trim());
        if (!m) return -1;
        return parseInt(m[1], 10) * 60 + parseInt(m[2], 10);
    }

    function _formatCountdown(sec) {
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

    function _sortSchedule(arr) {
        const copy = arr.slice();
        copy.sort((a, b) => {
            const wa = (a.weekday === null || a.weekday === undefined) ? -1 : Number(a.weekday);
            const wb = (b.weekday === null || b.weekday === undefined) ? -1 : Number(b.weekday);
            if (wa !== wb) return wa - wb;
            if (a.start !== b.start) return a.start < b.start ? -1 : 1;
            if (a.end !== b.end) return a.end < b.end ? -1 : 1;
            return String(a.subject).localeCompare(String(b.subject));
        });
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
        scheduleSaveState();
        evaluate();
        return { ok: true, item: item };
    }

    function deleteClass(classId) {
        const next = root.scheduleList.filter(c => c.id !== classId);
        if (next.length === root.scheduleList.length) return { ok: false, error: "Пара не найдена." };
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
    }

    function setPushMode(mode) {
        if (mode !== "create_only" && mode !== "append_or_create" && mode !== "overwrite") return;
        if (mode === root.pushMode) return;
        root.pushMode = mode;
        scheduleSaveState();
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

        if (threshold !== "dnd_event" && threshold !== "dnd_mode") {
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

    function evaluate() {
        const nowDt = currentDateTime();
        const nowMs = nowDt.getTime();
        const dateKey = _formatDateKey(nowDt);
        const isoWd = _jsWeekdayToIso0(nowDt);

        root.clockText = _formatTimeStr(nowDt);
        root.todayDateText = dateKey;
        root.currentWeekday = isoWd;

        const todayClasses = classesForDay(isoWd);

        let activeCls = null;
        let activeStartMs = 0;
        let activeEndMs = 0;
        let nextCls = null;
        let nextStartMs = 0;

        for (let i = 0; i < todayClasses.length; i++) {
            const c = todayClasses[i];
            const sMin = _parseHHMM(c.start);
            const eMin = _parseHHMM(c.end);
            if (sMin < 0 || eMin < 0) continue;
            const sMs = new Date(nowDt.getFullYear(), nowDt.getMonth(), nowDt.getDate(), Math.floor(sMin / 60), sMin % 60, 0, 0).getTime();
            const eMs = new Date(nowDt.getFullYear(), nowDt.getMonth(), nowDt.getDate(), Math.floor(eMin / 60), eMin % 60, 0, 0).getTime();

            if (sMs <= nowMs && nowMs < eMs) {
                activeCls = c;
                activeStartMs = sMs;
                activeEndMs = eMs;
            } else if (sMs > nowMs && nextCls === null) {
                nextCls = c;
                nextStartMs = sMs;
            }

            // Threshold alerts with strict dedup and 60s forward window
            for (let j = 0; j < root._alertSpecs.length; j++) {
                const sp = root._alertSpecs[j];
                const anchorMs = sp.anchor === "start" ? sMs : eMs;
                const eventMs = anchorMs + sp.offsetSec * 1000;
                const deltaSec = (nowMs - eventMs) / 1000.0;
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
            const rem = Math.max(0, Math.floor((activeEndMs - nowMs) / 1000));
            const durMs = Math.max(1000, activeEndMs - activeStartMs);
            root.statusState = "in_class";
            root.statusLabel = "Идёт пара";
            root.activeSubject = activeCls.subject;
            root.activeRoom = activeCls.room;
            root.activeType = activeCls.type || "";
            root.activeTeacher = activeCls.teacher || "";
            root.activeTimeRange = activeCls.start + "–" + activeCls.end;
            root.activeClassId = activeCls.id;
            root.activeProgress = Math.max(0.0, Math.min(1.0, (nowMs - activeStartMs) / durMs));
            root.countdownSeconds = rem;
            root.countdownText = _formatCountdown(rem);
        } else if (nextCls !== null) {
            const rem = Math.max(0, Math.floor((nextStartMs - nowMs) / 1000));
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

    // --- Obsidian Push (async via Process array args) ---
    function pushToObsidian(content, classId, vaultArg, modeArg) {
        if (root.pushBusy) return;
        const vPath = String(vaultArg !== undefined ? vaultArg : root.vaultPath).trim();
        const pMode = String(modeArg !== undefined ? modeArg : root.pushMode).trim();
        if (vPath && vPath !== root.vaultPath) root.vaultPath = vPath;
        if ((pMode === "create_only" || pMode === "append_or_create" || pMode === "overwrite") && pMode !== root.pushMode) {
            root.pushMode = pMode;
        }
        scheduleSaveState();

        const selected = findClass(classId) || findClass(root.activeClassId);
        const nowDt = currentDateTime();
        const payload = {
            content: String(content || ""),
            subject: selected ? selected.subject : "Общий конспект",
            date: _formatDateKey(nowDt),
            time_start: selected ? selected.start : (_pad2(nowDt.getHours()) + ":" + _pad2(nowDt.getMinutes())),
            time_end: selected ? selected.end : "",
            room: selected ? selected.room : "",
            type: selected ? (selected.type || "") : "",
            teacher: selected ? (selected.teacher || "") : "",
            vault_path: vPath,
            push_mode: pMode,
            time_now: _formatTimeStr(nowDt)
        };

        root.pushBusy = true;
        pushProc.command = ["python3", root.scriptPath, "--push-obsidian", JSON.stringify(payload)];
        pushProc.running = false;
        pushProc.running = true;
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
                pushMode: root.pushMode
            },
            schedule: root.scheduleList,
            tasks: root.tasksList
        });
    }

    property Timer saveDebounceTimer: Timer {
        interval: 180
        repeat: false
        onTriggered: {
            saveStateProc.command = ["python3", root.scriptPath, "--save-state", root._buildStateJson(), root.statePath];
            saveStateProc.running = false;
            saveStateProc.running = true;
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
        command: ["python3", root.scriptPath, "--load-state", root.statePath]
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
                        }
                        if (Array.isArray(st.schedule)) {
                            root.scheduleList = root._sortSchedule(st.schedule);
                        }
                        if (Array.isArray(st.tasks)) {
                            root.tasksList = st.tasks;
                        }
                    } else if (res && res.error) {
                        console.warn("StudentService load error:", res.error);
                    }
                } catch (err) {
                    console.warn("StudentService JSON parse error:", err);
                }
                root.stateLoaded = true;
                root.evaluate();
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
        stdout: StdioCollector {
            onStreamFinished: {
                root.pushBusy = false;
                const raw = text.trim();
                if (!raw) {
                    root.obsidianPushFinished(false, "", "", "Пустой ответ от student_companion.py");
                    return;
                }
                try {
                    const res = JSON.parse(raw);
                    if (res && res.ok) {
                        const savedPath = String(res.path || "");
                        const act = String(res.action || "created");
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

    Component.onCompleted: {
        root.evaluate();
        loadStateProc.running = true;
    }

    Component.onDestruction: {
        root._restoreDndIfManaged("перезагрузка Quickshell");
    }
}
