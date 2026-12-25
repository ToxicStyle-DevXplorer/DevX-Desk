.pragma library

// =========================================================================
// [Lib] STUDENT COMPANION — Grades, Drop-Lowest, GPA/CGPA & What-If Math
// Pure JS calculation library with zero UI side effects.
// =========================================================================

var LAB_STATUS_ORDER = ["not_started", "in_progress", "submitted", "graded"];

var LAB_STATUS_LABELS = {
    "not_started": "Не начата",
    "in_progress": "В работе",
    "submitted":   "На проверке",
    "graded":      "Оценена"
};

var _TARGET_MAP_45 = { "A+": 95, "A": 90, "B+": 85, "B": 80, "C+": 75, "C": 70, "D+": 65, "D": 60 };
var _TARGET_MAP_40 = { "A": 93, "A-": 90, "B+": 87, "B": 83, "B-": 80, "C+": 77, "C": 73, "C-": 70, "D+": 67, "D": 60 };

function defaultSubjectData() {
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

function defaultGradesData() {
    return {
        scale: "4.0",
        prevGpa: 0.0,
        prevCredits: 0,
        subjects: {}
    };
}

function cloneObj(obj) {
    if (obj === null || obj === undefined || typeof obj !== "object") return obj;
    if (Array.isArray(obj)) {
        var arr = new Array(obj.length);
        for (var i = 0; i < obj.length; i++) arr[i] = cloneObj(obj[i]);
        return arr;
    }
    var out = {};
    var keys = Object.keys(obj);
    for (var j = 0; j < keys.length; j++) {
        var k = keys[j];
        out[k] = cloneObj(obj[k]);
    }
    return out;
}

function nextLabStatus(cur) {
    var idx = LAB_STATUS_ORDER.indexOf(String(cur || "not_started"));
    if (idx < 0) return "in_progress";
    return LAB_STATUS_ORDER[(idx + 1) % LAB_STATUS_ORDER.length];
}

function labStatusLabel(status) {
    var key = String(status || "not_started");
    return LAB_STATUS_LABELS[key] || "Не начата";
}

function percentToGrade(pct, scale) {
    if (pct === null || pct === undefined || isNaN(Number(pct))) {
        return { letter: "—", points: 0.0 };
    }
    var p = Number(pct);
    var sc = String(scale || "4.0");
    if (sc === "4.5") {
        if (p >= 95) return { letter: "A+", points: 4.5 };
        if (p >= 90) return { letter: "A",  points: 4.0 };
        if (p >= 85) return { letter: "B+", points: 3.5 };
        if (p >= 80) return { letter: "B",  points: 3.0 };
        if (p >= 75) return { letter: "C+", points: 2.5 };
        if (p >= 70) return { letter: "C",  points: 2.0 };
        if (p >= 65) return { letter: "D+", points: 1.5 };
        if (p >= 60) return { letter: "D",  points: 1.0 };
        return { letter: "F", points: 0.0 };
    }
    var letter4 = "F";
    var pts4 = 0.0;
    if (p >= 93)      { letter4 = "A";  pts4 = 4.0; }
    else if (p >= 90) { letter4 = "A-"; pts4 = 3.7; }
    else if (p >= 87) { letter4 = "B+"; pts4 = 3.3; }
    else if (p >= 83) { letter4 = "B";  pts4 = 3.0; }
    else if (p >= 80) { letter4 = "B-"; pts4 = 2.7; }
    else if (p >= 77) { letter4 = "C+"; pts4 = 2.3; }
    else if (p >= 73) { letter4 = "C";  pts4 = 2.0; }
    else if (p >= 70) { letter4 = "C-"; pts4 = 1.7; }
    else if (p >= 67) { letter4 = "D+"; pts4 = 1.3; }
    else if (p >= 60) { letter4 = "D";  pts4 = 1.0; }

    if (sc === "100") {
        return { letter: letter4, points: p };
    }
    return { letter: letter4, points: pts4 };
}

function targetGradeToPercent(letter, scale) {
    var sc = String(scale || "4.0");
    var key = String(letter || "A").toUpperCase().trim();
    var tbl = (sc === "4.5") ? _TARGET_MAP_45 : _TARGET_MAP_40;
    return tbl[key] !== undefined ? tbl[key] : 90;
}

function isItemGraded(cat, item) {
    if (!item) return false;
    if (cat && cat.isLab) {
        if (item.status) return item.status === "graded";
        return !!item.graded;
    }
    return !!item.graded;
}

function calcCategory(cat, whatIfActive, whatIfScores) {
    var items = (cat && Array.isArray(cat.items)) ? cat.items : [];
    var entries = [];
    for (var i = 0; i < items.length; i++) {
        var it = items[i];
        if (!it) continue;
        if (isItemGraded(cat, it)) {
            var maxS = Number(it.maxScore);
            if (isFinite(maxS) && maxS > 0) {
                var rawS = Number(it.score);
                var pct = isFinite(rawS) ? (rawS / maxS) * 100.0 : 0.0;
                pct = Math.max(0.0, Math.min(150.0, pct));
                entries.push({ id: String(it.id || ("i_" + i)), pct: pct, isSimulated: false });
            }
        } else if (whatIfActive && whatIfScores && whatIfScores[it.id] !== undefined) {
            var simVal = Number(whatIfScores[it.id]);
            if (isFinite(simVal)) {
                entries.push({ id: String(it.id), pct: Math.max(0.0, Math.min(100.0, simVal)), isSimulated: true });
            }
        }
    }

    if (items.length === 0 && whatIfActive && whatIfScores && cat && whatIfScores["cat:" + cat.id] !== undefined) {
        var catSim = Number(whatIfScores["cat:" + cat.id]);
        if (isFinite(catSim)) {
            entries.push({ id: "cat:" + cat.id, pct: Math.max(0.0, Math.min(100.0, catSim)), isSimulated: true });
        }
    }

    if (entries.length === 0) {
        return { hasGrades: false, avg: null, droppedId: "", gradedCount: 0, hasSimulated: false };
    }

    var hasSim = false;
    for (var s = 0; s < entries.length; s++) {
        if (entries[s].isSimulated) { hasSim = true; break; }
    }

    var droppedId = "";
    var sum = 0.0;
    var count = 0;

    if (cat && cat.dropLowest && entries.length >= 2) {
        var minIdx = 0;
        for (var j = 1; j < entries.length; j++) {
            if (entries[j].pct < entries[minIdx].pct) {
                minIdx = j;
            }
        }
        droppedId = entries[minIdx].id;
        for (var k = 0; k < entries.length; k++) {
            if (k === minIdx) continue;
            sum += entries[k].pct;
            count++;
        }
    } else {
        for (var m = 0; m < entries.length; m++) {
            sum += entries[m].pct;
            count++;
        }
    }

    var avg = count > 0 ? (sum / count) : null;
    return {
        hasGrades: avg !== null,
        avg: avg,
        droppedId: droppedId,
        gradedCount: entries.length,
        hasSimulated: hasSim
    };
}

function calcNeededForTarget(subjectObj, subjRes, scale) {
    var totalWeight = Number(subjRes.totalWeight || 0);
    if (totalWeight <= 0) {
        return { status: "no_data", needed: null, maxPossible: 0, text: "Задайте веса категорий" };
    }
    var targetLetter = (subjectObj && subjectObj.targetGrade) ? String(subjectObj.targetGrade) : "A";
    var targetPct = targetGradeToPercent(targetLetter, scale);
    var targetPoints = (targetPct / 100.0) * totalWeight;

    var cats = (subjectObj && Array.isArray(subjectObj.categories)) ? subjectObj.categories : [];
    var ungradedCats = [];
    var remWeight = 0.0;
    for (var i = 0; i < cats.length; i++) {
        var c = cats[i];
        var w = Math.max(0, Number(c.weight || 0));
        if (w <= 0) continue;
        var cr = subjRes.byCatId[c.id];
        if (!cr || !cr.hasGrades) {
            ungradedCats.push(c);
            remWeight += w;
        }
    }

    if (remWeight <= 0) {
        if (!subjRes.hasGrades) {
            return { status: "no_data", needed: null, maxPossible: 0, text: "Добавьте оценки для расчёта" };
        }
        if (subjRes.currentPercent >= targetPct - 1e-6) {
            return { status: "achieved", needed: 0, maxPossible: subjRes.currentPercent, text: "Цель " + targetLetter + " достигнута ✓" };
        }
        return {
            status: "impossible",
            needed: null,
            maxPossible: subjRes.currentPercent,
            text: "Все категории оценены · " + subjRes.currentPercent.toFixed(1) + "%"
        };
    }

    var remLabel = ungradedCats.length === 1
        ? String(ungradedCats[0].name || "остаток")
        : ("ост. " + Math.round(remWeight) + "%");
    var needed = ((targetPoints - subjRes.earnedWeighted) / remWeight) * 100.0;
    var maxPossible = ((subjRes.earnedWeighted + remWeight) / totalWeight) * 100.0;

    if (needed <= 0) {
        return { status: "achieved", needed: 0, maxPossible: maxPossible, text: "Цель уже достигнута ✓" };
    }
    if (needed > 100.0) {
        return {
            status: "impossible",
            needed: needed,
            maxPossible: maxPossible,
            text: "Недостижимо · макс. возможно: " + maxPossible.toFixed(1) + "%"
        };
    }
    return {
        status: "reachable",
        needed: needed,
        maxPossible: maxPossible,
        text: "Нужно ≥ " + needed.toFixed(1) + "% на " + remLabel
    };
}

function calcSubject(subjectObj, scale, whatIfActive, whatIfScores) {
    var subj = subjectObj || defaultSubjectData();
    var cats = Array.isArray(subj.categories) ? subj.categories : [];
    var totalWeight = 0.0;
    var gradedWeight = 0.0;
    var earnedWeighted = 0.0;
    var byCatId = {};

    for (var i = 0; i < cats.length; i++) {
        var c = cats[i];
        if (!c) continue;
        var w = Math.max(0, Number(c.weight || 0));
        totalWeight += w;
        var cr = calcCategory(c, whatIfActive, whatIfScores);
        byCatId[c.id] = cr;
        if (cr.hasGrades && w > 0) {
            gradedWeight += w;
            earnedWeighted += (cr.avg / 100.0) * w;
        }
    }

    var hasGrades = gradedWeight > 0;
    var currentPercent = hasGrades ? (earnedWeighted / gradedWeight) * 100.0 : null;
    var gradeInfo = hasGrades ? percentToGrade(currentPercent, scale) : { letter: "—", points: 0.0 };

    var absCount = Math.max(0, Number(subj.absences || 0));
    var maxAbs = Math.max(1, Number(subj.maxAbsences || 4));
    var attStatus = "ok";
    if (absCount >= maxAbs) attStatus = "danger";
    else if (absCount / maxAbs >= 0.75) attStatus = "warning";

    var partial = {
        hasGrades: hasGrades,
        currentPercent: currentPercent,
        letter: gradeInfo.letter,
        points: gradeInfo.points,
        totalWeight: totalWeight,
        gradedWeight: gradedWeight,
        earnedWeighted: earnedWeighted,
        byCatId: byCatId,
        attendanceStatus: attStatus,
        absences: absCount,
        maxAbsences: maxAbs,
        credits: Math.max(0, Number(subj.credits !== undefined ? subj.credits : 3))
    };
    partial.neededInfo = calcNeededForTarget(subj, partial, scale);
    return partial;
}

function calcSemesterSummary(gradesData, subjectNames, whatIfActive, whatIfScores) {
    var gd = gradesData || defaultGradesData();
    var scale = String(gd.scale || "4.0");
    var subjectsMap = (gd.subjects && typeof gd.subjects === "object") ? gd.subjects : {};
    var names = Array.isArray(subjectNames) ? subjectNames : [];

    var totalCredits = 0.0;
    var gradedCredits = 0.0;
    var weightedPoints = 0.0;
    var bySubject = {};

    for (var i = 0; i < names.length; i++) {
        var name = String(names[i] || "").trim();
        if (!name) continue;
        var sObj = subjectsMap[name] || defaultSubjectData();
        var sRes = calcSubject(sObj, scale, whatIfActive, whatIfScores);
        bySubject[name] = sRes;
        var cr = Math.max(0, Number(sObj.credits !== undefined ? sObj.credits : 3));
        totalCredits += cr;
        if (sRes.hasGrades && cr > 0) {
            gradedCredits += cr;
            weightedPoints += sRes.points * cr;
        }
    }

    var semesterGpa = gradedCredits > 0 ? (weightedPoints / gradedCredits) : null;
    var prevGpa = Math.max(0, Number(gd.prevGpa || 0));
    var prevCredits = Math.max(0, Number(gd.prevCredits || 0));
    var cgpa = null;
    if (prevCredits > 0) {
        if (gradedCredits > 0) {
            cgpa = (prevGpa * prevCredits + weightedPoints) / (prevCredits + gradedCredits);
        } else {
            cgpa = prevGpa;
        }
    }

    return {
        hasAnyGrade: gradedCredits > 0,
        semesterGpa: semesterGpa,
        cgpa: cgpa,
        totalCredits: totalCredits,
        gradedCredits: gradedCredits,
        scale: scale,
        bySubject: bySubject
    };
}

function formatGpa(val, scale) {
    if (val === null || val === undefined || isNaN(Number(val))) return "";
    var n = Number(val);
    return String(scale || "4.0") === "100" ? (n.toFixed(1) + "%") : n.toFixed(2);
}

function applyWeightPreset(subjectObj, presetId) {
    var base = cloneObj(subjectObj || defaultSubjectData());
    var oldCats = Array.isArray(base.categories) ? base.categories : [];

    var specs = [];
    if (presetId === "40/20/40") {
        specs = [
            { id: "labs",    name: "Labs",    weight: 40, dropLowest: false, isLab: true },
            { id: "midterm", name: "Midterm", weight: 20, dropLowest: false, isLab: false },
            { id: "final",   name: "Final",   weight: 40, dropLowest: false, isLab: false }
        ];
    } else if (presetId === "50/50") {
        specs = [
            { id: "midterm", name: "Midterm", weight: 50, dropLowest: false, isLab: false },
            { id: "final",   name: "Final",   weight: 50, dropLowest: false, isLab: false }
        ];
    } else {
        specs = [
            { id: "labs",    name: "Labs",    weight: 30, dropLowest: false, isLab: true },
            { id: "quizzes", name: "Quizzes", weight: 20, dropLowest: true,  isLab: false },
            { id: "midterm", name: "Midterm", weight: 20, dropLowest: false, isLab: false },
            { id: "final",   name: "Final",   weight: 30, dropLowest: false, isLab: false }
        ];
    }

    var usedOld = {};
    var nextCats = [];
    for (var i = 0; i < specs.length; i++) {
        var sp = specs[i];
        var found = null;
        for (var j = 0; j < oldCats.length; j++) {
            if (usedOld[j]) continue;
            var oc = oldCats[j];
            if (oc.id === sp.id || String(oc.name || "").toLowerCase() === sp.name.toLowerCase()) {
                found = oc;
                usedOld[j] = true;
                break;
            }
        }
        nextCats.push({
            id: found ? found.id : sp.id,
            name: found ? found.name : sp.name,
            weight: sp.weight,
            dropLowest: found ? !!found.dropLowest : sp.dropLowest,
            isLab: found ? !!found.isLab : sp.isLab,
            items: (found && Array.isArray(found.items)) ? found.items : []
        });
    }

    // Keep any extra categories that contain items so nothing is lost
    for (var k = 0; k < oldCats.length; k++) {
        if (usedOld[k]) continue;
        var extra = oldCats[k];
        if (extra && Array.isArray(extra.items) && extra.items.length > 0) {
            extra.weight = 0;
            nextCats.push(extra);
        }
    }

    base.categories = nextCats;
    return base;
}

function detectPresetId(categories) {
    if (!Array.isArray(categories)) return "";
    var nonZero = [];
    for (var i = 0; i < categories.length; i++) {
        var w = Number(categories[i].weight || 0);
        if (w > 0) nonZero.push(w);
    }
    var sig = nonZero.join("/");
    if (sig === "30/20/20/30") return "30/20/20/30";
    if (sig === "40/20/40") return "40/20/40";
    if (sig === "50/50") return "50/50";
    return "";
}

function buildSemesterReportMarkdown(gradesData, subjectNames, dateStr) {
    var summary = calcSemesterSummary(gradesData, subjectNames, false, {});
    var gd = gradesData || defaultGradesData();
    var lines = [];
    lines.push("# Semester Report");
    lines.push("");
    lines.push("- **Дата отчёта:** " + (dateStr || ""));
    lines.push("- **Шкала:** `" + summary.scale + "`");
    lines.push("- **Semester GPA:** **" + (summary.hasAnyGrade ? formatGpa(summary.semesterGpa, summary.scale) : "—") + "**");
    if (summary.cgpa !== null) {
        lines.push("- **CGPA:** **" + formatGpa(summary.cgpa, summary.scale) + "** (пред. кредитов: " + Number(gd.prevCredits || 0) + ")");
    }
    lines.push("- **Кредитов в семестре:** " + summary.totalCredits);
    lines.push("");
    lines.push("| Предмет | Кредиты | Текущий % | Оценка | Пропуски | Статус |");
    lines.push("| --- | --- | --- | --- | --- | --- |");

    for (var i = 0; i < subjectNames.length; i++) {
        var name = String(subjectNames[i] || "").trim();
        if (!name) continue;
        var sObj = (gd.subjects && gd.subjects[name]) ? gd.subjects[name] : defaultSubjectData();
        var sRes = summary.bySubject[name];
        var pctTxt = sRes.hasGrades ? (sRes.currentPercent.toFixed(1) + "%") : "—";
        var statusTxt = sRes.attendanceStatus === "danger"
            ? "Риск (пропуски)"
            : (sRes.hasGrades
                ? (sRes.currentPercent >= 70 ? "OK" : "Внимание")
                : "Нет оценок");
        lines.push(
            "| " + name
            + " | " + sRes.credits
            + " | " + pctTxt
            + " | " + sRes.letter
            + " | " + sRes.absences + " / " + sRes.maxAbsences
            + " | " + statusTxt + " |"
        );
    }

    lines.push("");
    lines.push("## Детализация по категориям");
    lines.push("");
    for (var j = 0; j < subjectNames.length; j++) {
        var subjName = String(subjectNames[j] || "").trim();
        if (!subjName) continue;
        var obj = (gd.subjects && gd.subjects[subjName]) ? gd.subjects[subjName] : defaultSubjectData();
        var res = summary.bySubject[subjName];
        lines.push("### " + subjName);
        var cats = Array.isArray(obj.categories) ? obj.categories : [];
        for (var c = 0; c < cats.length; c++) {
            var cat = cats[c];
            var cr = res.byCatId[cat.id];
            var avgStr = (cr && cr.hasGrades) ? (cr.avg.toFixed(1) + "%") : "—";
            lines.push("- **" + cat.name + "** (" + cat.weight + "%): " + avgStr + (cat.dropLowest ? " · _drop lowest_" : ""));
        }
        lines.push("");
    }
    return lines.join("\n").trim() + "\n";
}
