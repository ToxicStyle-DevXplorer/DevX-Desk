pragma ComponentBehavior: Bound
// =========================================================================
// [UI] STUDENT COMPANION — CH.06 Grades, Labs, Attendance & GPA Tracker
// Pure DevX-Desk / SettingsKit_UI aesthetic across all 12 OS styles:
// GPA Hero, What-If local simulation, CGPA editor, Drop lowest, Attendance
// alerts, Target Final calculator, Weight presets, and Obsidian export.
// =========================================================================
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "../../../../services"
import "../../../../components/Settings"
import "StudentGradesMath.js" as GradesMath

ColumnLayout {
    id: grades

    required property var ui

    property string selectedSubject: ""
    property bool whatIfActive: false
    property var whatIfScores: ({}) // Strictly local simulation — NEVER persisted
    property var _pendingWhatIfMap: null
    property bool cgpaEditorOpen: false
    property bool addCategoryOpen: false
    property string prevGpaBuf: ""
    property string prevCreditsBuf: ""
    property string newCatNameBuf: ""
    property string newCatWeightBuf: ""
    property bool newCatIsLabBuf: false
    property string reportStatusMsg: ""
    property bool reportStatusErr: false

    readonly property var subjects: StudentService.cachedUniqueSubjects
    readonly property string effectiveSubject: {
        if (grades.selectedSubject && grades.subjects.indexOf(grades.selectedSubject) !== -1) {
            return grades.selectedSubject;
        }
        const defSubj = StudentService.defaultNoteSubject();
        if (defSubj && grades.subjects.indexOf(defSubj) !== -1) return defSubj;
        return grades.subjects.length > 0 ? grades.subjects[0] : "";
    }

    readonly property var summary: GradesMath.calcSemesterSummary(
        StudentService.gradesData,
        grades.subjects,
        grades.whatIfActive,
        grades.whatIfScores
    )

    readonly property var currentSubjectObj: {
        const gd = StudentService.gradesData || GradesMath.defaultGradesData();
        const subs = (gd.subjects && typeof gd.subjects === "object") ? gd.subjects : ({});
        if (grades.effectiveSubject && subs[grades.effectiveSubject]) {
            return subs[grades.effectiveSubject];
        }
        return GradesMath.defaultSubjectData();
    }

    readonly property var currentSubjectCalc: {
        if (grades.effectiveSubject && grades.summary.bySubject[grades.effectiveSubject]) {
            return grades.summary.bySubject[grades.effectiveSubject];
        }
        return GradesMath.calcSubject(grades.currentSubjectObj, grades.summary.scale, grades.whatIfActive, grades.whatIfScores);
    }

    readonly property var scaleBarItems: [
        { value: "4.0", label: "4.0" },
        { value: "4.5", label: "4.5" },
        { value: "100", label: "100%" }
    ]

    readonly property var subjectBarItems: {
        const out = [];
        for (let i = 0; i < grades.subjects.length; i++) {
            out.push({ value: grades.subjects[i], label: grades.subjects[i] });
        }
        return out;
    }

    readonly property var targetGradeItems: [
        { value: "A",  label: "A" },
        { value: "B+", label: "B+" },
        { value: "B",  label: "B" },
        { value: "C+", label: "C+" },
        { value: "C",  label: "C" }
    ]

    readonly property var presetBarItems: [
        { value: "30/20/20/30", label: "30/20/20/30" },
        { value: "40/20/40",    label: "40/20/40" },
        { value: "50/50",       label: "50/50" }
    ]

    readonly property string activePresetId: GradesMath.detectPresetId(grades.currentSubjectObj.categories || [])

    spacing: 12

    // --- Color Helpers ---
    function scoreColor(pct) {
        if (pct === null || pct === undefined || isNaN(Number(pct))) return grades.ui.cTextDim;
        const p = Number(pct);
        if (p >= 85) return grades.ui.cSuccess;
        if (p >= 70) return grades.ui.cWarning;
        return grades.ui.cDanger;
    }

    function attendanceColor(status) {
        if (status === "danger") return grades.ui.cDanger;
        if (status === "warning") return grades.ui.cWarning;
        return grades.ui.cText;
    }

    function labStatusColor(status) {
        if (status === "graded") return grades.ui.cSuccess;
        if (status === "submitted") return grades.ui.cInfo;
        if (status === "in_progress") return grades.ui.cWarning;
        return grades.ui.cTextDim;
    }

    function neededColor(status) {
        if (status === "achieved") return grades.ui.cSuccess;
        if (status === "impossible") return grades.ui.cDanger;
        if (status === "reachable") return grades.ui.accent;
        return grades.ui.cTextDim;
    }

    // --- Immutable Data Mutation Helpers ---
    function _mutateGrades(mutatorFn) {
        const draft = GradesMath.cloneObj(StudentService.gradesData || GradesMath.defaultGradesData());
        if (!draft.subjects || typeof draft.subjects !== "object") draft.subjects = ({});
        mutatorFn(draft);
        StudentService.updateGradesData(draft);
    }

    function _mutateCurrentSubject(mutatorFn) {
        const subj = grades.effectiveSubject;
        if (!subj) return;
        _mutateGrades((draft) => {
            if (!draft.subjects[subj]) {
                draft.subjects[subj] = GradesMath.defaultSubjectData();
            }
            mutatorFn(draft.subjects[subj]);
        });
    }

    function setScale(newScale) {
        _mutateGrades((d) => { d.scale = String(newScale); });
    }

    function saveCgpaInputs() {
        const g = parseFloat(grades.prevGpaBuf.replace(",", "."));
        const c = parseInt(grades.prevCreditsBuf, 10);
        _mutateGrades((d) => {
            d.prevGpa = isFinite(g) ? Math.max(0, Math.min(100, g)) : 0.0;
            d.prevCredits = isFinite(c) ? Math.max(0, Math.min(500, c)) : 0;
        });
        grades.cgpaEditorOpen = false;
        grades.ui.notify("CGPA обновлён");
    }

    function toggleWhatIf() {
        whatIfThrottleTimer.stop();
        grades._pendingWhatIfMap = null;
        if (grades.whatIfActive) {
            grades.whatIfActive = false;
            grades.whatIfScores = ({});
        } else {
            grades.whatIfActive = true;
        }
    }

    function resetWhatIf() {
        whatIfThrottleTimer.stop();
        grades._pendingWhatIfMap = null;
        grades.whatIfScores = ({});
    }

    function setWhatIfScore(key, val) {
        const clamped = Math.max(0, Math.min(100, Math.round(Number(val))));
        const base = grades._pendingWhatIfMap || grades.whatIfScores || ({});
        if (base[key] === clamped) return;
        const next = Object.assign({}, base);
        next[key] = clamped;
        grades._pendingWhatIfMap = next;
        if (!whatIfThrottleTimer.running) whatIfThrottleTimer.start();
    }

    Timer {
        id: whatIfThrottleTimer
        interval: 35
        repeat: false
        onTriggered: {
            if (grades._pendingWhatIfMap !== null) {
                grades.whatIfScores = grades._pendingWhatIfMap;
                grades._pendingWhatIfMap = null;
            }
        }
    }

    function bumpCredits(delta) {
        _mutateCurrentSubject((s) => {
            s.credits = Math.max(1, Math.min(12, Math.round(Number(s.credits || 3)) + delta));
        });
    }

    function bumpAbsences(delta) {
        _mutateCurrentSubject((s) => {
            s.absences = Math.max(0, Math.min(50, Math.round(Number(s.absences || 0)) + delta));
        });
    }

    function bumpMaxAbsences(delta) {
        _mutateCurrentSubject((s) => {
            s.maxAbsences = Math.max(1, Math.min(30, Math.round(Number(s.maxAbsences || 4)) + delta));
        });
    }

    function setTargetGrade(letter) {
        _mutateCurrentSubject((s) => { s.targetGrade = String(letter); });
    }

    function applyPreset(presetId) {
        const subj = grades.effectiveSubject;
        if (!subj) return;
        _mutateGrades((draft) => {
            const cur = draft.subjects[subj] || GradesMath.defaultSubjectData();
            draft.subjects[subj] = GradesMath.applyWeightPreset(cur, presetId);
        });
        grades.ui.notify("Применён пресет " + presetId);
    }

    function addCategory() {
        const name = grades.newCatNameBuf.trim();
        if (!name) return;
        const wParsed = parseFloat(grades.newCatWeightBuf.replace(",", "."));
        const wVal = isFinite(wParsed) ? Math.max(0, Math.min(100, wParsed)) : 10;
        const isLab = grades.newCatIsLabBuf;
        _mutateCurrentSubject((s) => {
            if (!Array.isArray(s.categories)) s.categories = [];
            s.categories.push({
                id: "cat_" + Date.now().toString(36) + "_" + Math.floor(Math.random() * 100),
                name: name,
                weight: wVal,
                dropLowest: false,
                isLab: isLab,
                items: []
            });
        });
        grades.newCatNameBuf = "";
        grades.newCatWeightBuf = "";
        grades.newCatIsLabBuf = false;
        grades.addCategoryOpen = false;
        grades.ui.notify("Категория добавлена");
    }

    function deleteCategory(catId) {
        _mutateCurrentSubject((s) => {
            if (!Array.isArray(s.categories) || s.categories.length <= 1) return;
            s.categories = s.categories.filter(c => c && c.id !== catId);
        });
    }

    function bumpCategoryWeight(catId, delta) {
        _mutateCurrentSubject((s) => {
            const cats = s.categories || [];
            for (let i = 0; i < cats.length; i++) {
                if (cats[i].id === catId) {
                    cats[i].weight = Math.max(0, Math.min(100, Math.round(Number(cats[i].weight || 0)) + delta));
                    break;
                }
            }
        });
    }

    function setCategoryDropLowest(catId, enabled) {
        _mutateCurrentSubject((s) => {
            const cats = s.categories || [];
            for (let i = 0; i < cats.length; i++) {
                if (cats[i].id === catId) {
                    cats[i].dropLowest = !!enabled;
                    break;
                }
            }
        });
    }

    function addItem(catId) {
        _mutateCurrentSubject((s) => {
            const cats = s.categories || [];
            for (let i = 0; i < cats.length; i++) {
                if (cats[i].id !== catId) continue;
                const cat = cats[i];
                if (!Array.isArray(cat.items)) cat.items = [];
                const num = cat.items.length + 1;
                const prefix = cat.isLab ? "Lab" : (cat.name || "Item").replace(/s$/i, "");
                cat.items.push({
                    id: cat.id + "_" + Date.now().toString(36) + "_" + Math.floor(Math.random() * 1000),
                    title: prefix + " " + num,
                    score: 0,
                    maxScore: 100,
                    graded: false,
                    status: "not_started",
                    due: ""
                });
                break;
            }
        });
    }

    function deleteItem(catId, itemId) {
        _mutateCurrentSubject((s) => {
            const cats = s.categories || [];
            for (let i = 0; i < cats.length; i++) {
                if (cats[i].id !== catId) continue;
                cats[i].items = (cats[i].items || []).filter(it => it && it.id !== itemId);
                break;
            }
        });
    }

    function updateItemField(catId, itemId, field, rawVal) {
        _mutateCurrentSubject((s) => {
            const cats = s.categories || [];
            for (let i = 0; i < cats.length; i++) {
                if (cats[i].id !== catId) continue;
                const items = cats[i].items || [];
                for (let j = 0; j < items.length; j++) {
                    if (items[j].id !== itemId) continue;
                    const it = items[j];
                    if (field === "score") {
                        const v = parseFloat(String(rawVal).replace(",", "."));
                        if (isFinite(v)) {
                            it.score = Math.max(0, Math.min(10000, v));
                            if (cats[i].isLab) {
                                it.status = "graded";
                                it.graded = true;
                            } else {
                                it.graded = true;
                            }
                        }
                    } else if (field === "maxScore") {
                        const mx = parseFloat(String(rawVal).replace(",", "."));
                        if (isFinite(mx) && mx > 0) {
                            it.maxScore = Math.max(1, Math.min(10000, mx));
                        }
                    } else if (field === "title") {
                        const clean = String(rawVal || "").trim();
                        if (clean) it.title = clean;
                    } else if (field === "due") {
                        it.due = String(rawVal || "").trim();
                    }
                    break;
                }
                break;
            }
        });
    }

    function cycleLabItemStatus(catId, itemId) {
        _mutateCurrentSubject((s) => {
            const cats = s.categories || [];
            for (let i = 0; i < cats.length; i++) {
                if (cats[i].id !== catId) continue;
                const items = cats[i].items || [];
                for (let j = 0; j < items.length; j++) {
                    if (items[j].id !== itemId) continue;
                    const nxt = GradesMath.nextLabStatus(items[j].status);
                    items[j].status = nxt;
                    items[j].graded = (nxt === "graded");
                    break;
                }
                break;
            }
        });
    }

    function toggleNormalItemGraded(catId, itemId) {
        _mutateCurrentSubject((s) => {
            const cats = s.categories || [];
            for (let i = 0; i < cats.length; i++) {
                if (cats[i].id !== catId) continue;
                const items = cats[i].items || [];
                for (let j = 0; j < items.length; j++) {
                    if (items[j].id !== itemId) continue;
                    const nxt = !items[j].graded;
                    items[j].graded = nxt;
                    items[j].status = nxt ? "graded" : "not_started";
                    break;
                }
                break;
            }
        });
    }

    function triggerExportReport() {
        const md = GradesMath.buildSemesterReportMarkdown(
            StudentService.gradesData,
            grades.subjects,
            StudentService.todayDateText || Qt.formatDate(new Date(), "yyyy-MM-dd")
        );
        StudentService.exportSemesterReport(StudentService.vaultPath, md);
    }

    Component.onCompleted: {
        StudentService.ensureAllGradesSubjects();
        grades.prevGpaBuf = Number((StudentService.gradesData && StudentService.gradesData.prevGpa) || 0) > 0
                            ? String(StudentService.gradesData.prevGpa) : "";
        grades.prevCreditsBuf = Number((StudentService.gradesData && StudentService.gradesData.prevCredits) || 0) > 0
                                ? String(StudentService.gradesData.prevCredits) : "";
    }

    Component.onDestruction: {
        whatIfThrottleTimer.stop();
    }

    Connections {
        target: StudentService
        function onSemesterReportExported(ok, savedPath, errorMsg) {
            if (ok) {
                grades.reportStatusErr = false;
                grades.reportStatusMsg = "Экспортировано: " + savedPath.split("/").pop();
            } else {
                grades.reportStatusErr = true;
                grades.reportStatusMsg = "Ошибка: " + errorMsg;
            }
        }
    }

    // =========================================================================
    // BLOCK 1: TOP GPA HERO CARD
    // =========================================================================
    Item {
        Layout.fillWidth: true
        implicitHeight: heroCol.implicitHeight + 28

        Rectangle {
            visible: grades.ui.isManga
            x: 2; y: 2
            width: parent.width; height: parent.height
            radius: grades.ui.r(20)
            color: grades.whatIfActive ? grades.ui.hardShadowActive : grades.ui.hardShadow
        }

        Rectangle {
            anchors.fill: parent
            radius: grades.ui.isManga ? grades.ui.r(20) : grades.ui.r(26)
            color: grades.ui.cardColor
            border.width: grades.whatIfActive ? 1.5 : (grades.ui.isManga ? 1 : grades.ui.cardBorderW)
            border.color: grades.whatIfActive
                          ? Qt.alpha(grades.ui.accent, 0.65)
                          : (grades.ui.isManga ? grades.ui.inkBorder : grades.ui.glass(grades.ui.cText, 0.07))
            clip: true

            Rectangle {
                anchors.fill: parent
                radius: parent.radius
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: Qt.alpha(grades.whatIfActive ? grades.ui.accent : grades.ui.cInfo, grades.ui.isDark ? 0.12 : 0.07) }
                    GradientStop { position: 0.65; color: "transparent" }
                    GradientStop { position: 1.0; color: Qt.alpha(grades.ui.accent, grades.ui.isDark ? 0.06 : 0.03) }
                }
            }

            ColumnLayout {
                id: heroCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 14
                spacing: 10

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12

                    // Left: Big Semester GPA + CGPA + Credits
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2

                        RowLayout {
                            spacing: 8
                            Text {
                                text: grades.ui.isTui
                                      ? (grades.summary.scale === "100" ? "── AVERAGE ──" : "── SEMESTER GPA ──")
                                      : (grades.summary.scale === "100" ? "AVERAGE" : "SEMESTER GPA")
                                color: grades.ui.cTextDim
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 10
                                font.bold: true
                                font.letterSpacing: grades.ui.isTui ? 1.2 : 0
                            }
                            Rectangle {
                                visible: grades.whatIfActive
                                radius: grades.ui.r(8)
                                color: Qt.alpha(grades.ui.accent, 0.20)
                                implicitWidth: simLbl.implicitWidth + 12
                                implicitHeight: 19
                                Text {
                                    id: simLbl
                                    anchors.centerIn: parent
                                    text: "Симуляция · не сохраняется"
                                    color: grades.ui.accent
                                    font.family: grades.ui.fontUi
                                    font.pixelSize: grades.ui.fs(10)
                                    font.bold: true
                                }
                            }
                        }

                        RowLayout {
                            spacing: 12
                            Text {
                                text: grades.summary.hasAnyGrade
                                      ? GradesMath.formatGpa(grades.summary.semesterGpa, grades.summary.scale)
                                      : "—"
                                color: grades.whatIfActive ? grades.ui.accent : grades.ui.cText
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: grades.ui.fs(28)
                                font.bold: true
                            }

                            ColumnLayout {
                                spacing: 2
                                Text {
                                    visible: grades.summary.cgpa !== null
                                    text: "CGPA " + (grades.summary.cgpa !== null ? GradesMath.formatGpa(grades.summary.cgpa, grades.summary.scale) : "—")
                                    color: grades.ui.cInfo
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: grades.ui.fs(12)
                                    font.bold: true
                                }
                                Text {
                                    text: grades.summary.totalCredits + " кр. · оценено " + grades.summary.gradedCredits + " кр."
                                    color: grades.ui.cTextDim
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: grades.ui.fs(10)
                                }
                            }
                        }
                    }

                    // Right: Scale, What-If, CGPA, Export
                    RowLayout {
                        Layout.alignment: Qt.AlignVCenter | Qt.AlignRight
                        spacing: 8

                        StudentSegmentedBar_UX {
                            ui: grades.ui
                            autoWidth: true
                            proportionalWidth: false
                            trackHeight: 32
                            fontSize: grades.ui.fs(11)
                            items: grades.scaleBarItems
                            currentValue: grades.summary.scale
                            onSelected: (v) => grades.setScale(v)
                        }

                        StudentIosButton_UX {
                            ui: grades.ui
                            primary: grades.whatIfActive
                            tint: grades.ui.accent
                            implicitHeight: 32
                            icon: "\uf0e7"
                            text: "What-If"
                            onClicked: grades.toggleWhatIf()
                        }

                        StudentIosButton_UX {
                            visible: grades.whatIfActive
                            ui: grades.ui
                            primary: false
                            implicitHeight: 32
                            text: "Сбросить"
                            onClicked: grades.resetWhatIf()
                        }

                        StudentIosButton_UX {
                            ui: grades.ui
                            primary: grades.cgpaEditorOpen
                            implicitHeight: 32
                            text: "CGPA"
                            onClicked: {
                                grades.cgpaEditorOpen = !grades.cgpaEditorOpen;
                                if (grades.cgpaEditorOpen) {
                                    grades.prevGpaBuf = Number((StudentService.gradesData && StudentService.gradesData.prevGpa) || 0) > 0
                                                        ? String(StudentService.gradesData.prevGpa) : "";
                                    grades.prevCreditsBuf = Number((StudentService.gradesData && StudentService.gradesData.prevCredits) || 0) > 0
                                                            ? String(StudentService.gradesData.prevCredits) : "";
                                }
                            }
                        }

                        StudentIosButton_UX {
                            ui: grades.ui
                            primary: false
                            implicitHeight: 32
                            icon: "\uf0c7"
                            enabled: !StudentService.reportExportBusy
                            text: StudentService.reportExportBusy ? "…" : "Экспорт"
                            onClicked: grades.triggerExportReport()
                        }

                        StudentIosButton_UX {
                            visible: StudentService.lastReportPath !== ""
                            ui: grades.ui
                            primary: false
                            implicitHeight: 32
                            icon: "\uf08e"
                            text: ""
                            onClicked: StudentService.openInObsidian(StudentService.lastReportPath)
                        }
                    }
                }

                // Lazy Collapsible CGPA Editor Row
                Loader {
                    active: grades.cgpaEditorOpen
                    visible: active
                    Layout.fillWidth: true
                    Layout.preferredHeight: item ? item.implicitHeight : 0
                    sourceComponent: RowLayout {
                        spacing: 10

                        Text {
                            text: "Прошлые семестры:"
                            textFormat: Text.PlainText
                            color: grades.ui.cTextDim
                            font.family: grades.ui.fontUi
                            font.pixelSize: grades.ui.fs(11)
                        }
                        SettingsKit_UI.SField {
                            ui: grades.ui
                            Layout.fillWidth: false
                            Layout.preferredWidth: 120
                            implicitHeight: 30
                            text: grades.prevGpaBuf
                            placeholder: "Пред. GPA"
                            onTextChanged: grades.prevGpaBuf = text
                            onAccepted: grades.saveCgpaInputs()
                        }
                        SettingsKit_UI.SField {
                            ui: grades.ui
                            Layout.fillWidth: false
                            Layout.preferredWidth: 130
                            implicitHeight: 30
                            text: grades.prevCreditsBuf
                            placeholder: "Пред. кредиты"
                            onTextChanged: grades.prevCreditsBuf = text
                            onAccepted: grades.saveCgpaInputs()
                        }
                        StudentIosButton_UX {
                            ui: grades.ui
                            primary: true
                            implicitHeight: 30
                            text: "Сохранить"
                            onClicked: grades.saveCgpaInputs()
                        }
                        Item { Layout.fillWidth: true }
                        Text {
                            visible: grades.reportStatusMsg !== ""
                            text: grades.reportStatusMsg
                            textFormat: Text.PlainText
                            color: grades.reportStatusErr ? grades.ui.cDanger : grades.ui.cSuccess
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: grades.ui.fs(10)
                        }
                    }
                }
            }
        }
    }

    // =========================================================================
    // BLOCK 2: FULL-WIDTH SUBJECT SELECTOR
    // =========================================================================
    StudentSegmentedBar_UX {
        visible: grades.subjectBarItems.length > 0
        ui: grades.ui
        Layout.fillWidth: true
        proportionalWidth: true
        trackHeight: 36
        fontSize: grades.ui.fs(12)
        items: grades.subjectBarItems
        currentValue: grades.effectiveSubject
        onSelected: (v) => {
            grades.selectedSubject = String(v);
            grades.addCategoryOpen = false;
        }
    }

    // =========================================================================
    // BLOCKS 3 & 4: SCROLLABLE SUBJECT SUMMARY + CATEGORIES & ITEMS
    // =========================================================================
    Flickable {
        id: mainFlick
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.rightMargin: -10
        clip: true
        pixelAligned: true
        readonly property bool needsScroll: mainCol.implicitHeight > mainFlick.height + 4
        contentWidth: width - 24
        contentHeight: needsScroll ? (mainCol.implicitHeight + 12) : height
        boundsBehavior: Flickable.StopAtBounds
        interactive: needsScroll
        ScrollBar.vertical: SScrollBar {
            ui: grades.ui
            visible: mainFlick.needsScroll
            enabled: mainFlick.needsScroll
            policy: mainFlick.needsScroll ? ScrollBar.AsNeeded : ScrollBar.AlwaysOff
        }

        ColumnLayout {
            id: mainCol
            width: mainFlick.needsScroll ? (mainFlick.width - 28) : (mainFlick.width - 10)
            spacing: 12

            // -----------------------------------------------------------------
            // BLOCK 3: SUBJECT SUMMARY CARD
            // -----------------------------------------------------------------
            Item {
                Layout.fillWidth: true
                implicitHeight: sumCol.implicitHeight + 28

                Rectangle {
                    visible: grades.ui.isManga
                    x: 2; y: 2
                    width: parent.width; height: parent.height
                    radius: grades.ui.r(20)
                    color: grades.ui.hardShadow
                }

                Rectangle {
                    anchors.fill: parent
                    radius: grades.ui.isManga ? grades.ui.r(20) : grades.ui.r(26)
                    color: grades.ui.cardColor
                    border.width: grades.ui.isManga ? 1 : grades.ui.cardBorderW
                    border.color: grades.ui.isManga ? grades.ui.inkBorder : grades.ui.glass(grades.ui.cText, 0.07)

                    ColumnLayout {
                        id: sumCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 14
                        spacing: 10

                        // Row A: Percent + Letter + Weight Warning + Credits + Attendance
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10

                            Text {
                                text: grades.currentSubjectCalc.hasGrades
                                      ? (grades.currentSubjectCalc.currentPercent.toFixed(1) + "%")
                                      : "—"
                                color: grades.scoreColor(grades.currentSubjectCalc.currentPercent)
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: grades.ui.fs(24)
                                font.bold: true
                            }

                            Rectangle {
                                radius: grades.ui.r(10)
                                color: Qt.alpha(grades.scoreColor(grades.currentSubjectCalc.currentPercent), grades.ui.isDark ? 0.22 : 0.14)
                                implicitWidth: letterLbl.implicitWidth + 16
                                implicitHeight: 26
                                Text {
                                    id: letterLbl
                                    anchors.centerIn: parent
                                    text: grades.currentSubjectCalc.letter
                                    color: grades.scoreColor(grades.currentSubjectCalc.currentPercent)
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: grades.ui.fs(13)
                                    font.bold: true
                                }
                            }

                            Rectangle {
                                visible: Math.abs(grades.currentSubjectCalc.totalWeight - 100) > 0.01
                                radius: grades.ui.r(9)
                                color: Qt.alpha(grades.ui.cWarning, 0.18)
                                border.width: 1
                                border.color: Qt.alpha(grades.ui.cWarning, 0.45)
                                implicitWidth: wWarnLbl.implicitWidth + 14
                                implicitHeight: 24
                                Text {
                                    id: wWarnLbl
                                    anchors.centerIn: parent
                                    text: "Сумма весов: " + Math.round(grades.currentSubjectCalc.totalWeight) + "%"
                                    color: grades.ui.cWarning
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: grades.ui.fs(10)
                                    font.bold: true
                                }
                            }

                            Item { Layout.fillWidth: true }

                            // Inline Credits Stepper
                            Rectangle {
                                implicitHeight: 30
                                implicitWidth: credRow.implicitWidth + 10
                                radius: grades.ui.r(12)
                                color: grades.ui.glass(grades.ui.cBg, 0.62)
                                border.width: 1
                                border.color: grades.ui.glass(grades.ui.cText, 0.10)
                                Row {
                                    id: credRow
                                    anchors.centerIn: parent
                                    spacing: 4
                                    Rectangle {
                                        width: 22; height: 22; radius: 7
                                        color: cMinM.containsMouse ? grades.ui.glass(grades.ui.cText, 0.14) : "transparent"
                                        Text { anchors.centerIn: parent; text: "−"; color: grades.ui.cText; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 12; font.bold: true }
                                        MouseArea { id: cMinM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: grades.bumpCredits(-1) }
                                    }
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: grades.currentSubjectCalc.credits + " кр."
                                        color: grades.ui.cText
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: grades.ui.fs(11)
                                        font.bold: true
                                    }
                                    Rectangle {
                                        width: 22; height: 22; radius: 7
                                        color: cPluM.containsMouse ? grades.ui.glass(grades.ui.cText, 0.14) : "transparent"
                                        Text { anchors.centerIn: parent; text: "+"; color: grades.ui.cText; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 12; font.bold: true }
                                        MouseArea { id: cPluM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: grades.bumpCredits(1) }
                                    }
                                }
                            }

                            // Inline Attendance Stepper
                            Rectangle {
                                readonly property color attCol: grades.attendanceColor(grades.currentSubjectCalc.attendanceStatus)
                                implicitHeight: 30
                                implicitWidth: attRow.implicitWidth + 14
                                radius: grades.ui.r(12)
                                color: grades.currentSubjectCalc.attendanceStatus === "ok"
                                       ? grades.ui.glass(grades.ui.cBg, 0.62)
                                       : Qt.alpha(attCol, grades.ui.isDark ? 0.18 : 0.12)
                                border.width: 1
                                border.color: grades.currentSubjectCalc.attendanceStatus === "ok"
                                              ? grades.ui.glass(grades.ui.cText, 0.10)
                                              : Qt.alpha(attCol, 0.55)
                                Row {
                                    id: attRow
                                    anchors.centerIn: parent
                                    spacing: 5
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: "Пропущено:"
                                        color: grades.ui.cTextDim
                                        font.family: grades.ui.fontUi
                                        font.pixelSize: grades.ui.fs(11)
                                    }
                                    Rectangle {
                                        width: 22; height: 22; radius: 7
                                        color: aMinM.containsMouse ? grades.ui.glass(grades.ui.cText, 0.14) : "transparent"
                                        Text { anchors.centerIn: parent; text: "−"; color: grades.ui.cText; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 12; font.bold: true }
                                        MouseArea { id: aMinM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: grades.bumpAbsences(-1) }
                                    }
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: grades.currentSubjectCalc.absences + " / " + grades.currentSubjectCalc.maxAbsences
                                        color: grades.attendanceColor(grades.currentSubjectCalc.attendanceStatus)
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: grades.ui.fs(11)
                                        font.bold: true
                                    }
                                    Rectangle {
                                        width: 22; height: 22; radius: 7
                                        color: aPluM.containsMouse ? grades.ui.glass(grades.ui.cText, 0.14) : "transparent"
                                        Text { anchors.centerIn: parent; text: "+"; color: grades.ui.cText; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 12; font.bold: true }
                                        MouseArea { id: aPluM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: grades.bumpAbsences(1) }
                                    }
                                    Rectangle {
                                        width: 1; height: 14
                                        anchors.verticalCenter: parent.verticalCenter
                                        color: grades.ui.glass(grades.ui.cText, 0.12)
                                    }
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: "лимит"
                                        color: grades.ui.cTextDim
                                        font.family: grades.ui.fontUi
                                        font.pixelSize: grades.ui.fs(10)
                                    }
                                    Rectangle {
                                        width: 18; height: 18; radius: 6
                                        color: lMinM.containsMouse ? grades.ui.glass(grades.ui.cText, 0.14) : "transparent"
                                        Text { anchors.centerIn: parent; text: "−"; color: grades.ui.cTextDim; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11; font.bold: true }
                                        MouseArea { id: lMinM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: grades.bumpMaxAbsences(-1) }
                                    }
                                    Rectangle {
                                        width: 18; height: 18; radius: 6
                                        color: lPluM.containsMouse ? grades.ui.glass(grades.ui.cText, 0.14) : "transparent"
                                        Text { anchors.centerIn: parent; text: "+"; color: grades.ui.cTextDim; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11; font.bold: true }
                                        MouseArea { id: lPluM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: grades.bumpMaxAbsences(1) }
                                    }
                                }
                            }
                        }

                        // Row B: Progress Bar
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 7
                            radius: 3.5
                            color: grades.ui.glass(grades.ui.cText, 0.10)
                            clip: true

                            Rectangle {
                                anchors.left: parent.left
                                anchors.top: parent.top
                                anchors.bottom: parent.bottom
                                readonly property real pct: grades.currentSubjectCalc.hasGrades
                                                            ? Math.max(0, Math.min(1, grades.currentSubjectCalc.currentPercent / 100.0))
                                                            : 0
                                width: Math.round(parent.width * pct)
                                radius: 3.5
                                color: grades.scoreColor(grades.currentSubjectCalc.currentPercent)
                                Behavior on width {
                                    enabled: !grades.ui.reduceMotion && !grades.ui.perfMode
                                    NumberAnimation { duration: 240; easing.type: Easing.OutCubic }
                                }
                            }
                        }

                        // Row C: Final Target Calculator
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10

                            Text {
                                text: "Цель:"
                                color: grades.ui.cTextDim
                                font.family: grades.ui.fontUi
                                font.pixelSize: grades.ui.fs(11)
                            }

                            StudentSegmentedBar_UX {
                                ui: grades.ui
                                autoWidth: true
                                proportionalWidth: false
                                trackHeight: 30
                                fontSize: grades.ui.fs(11)
                                items: grades.targetGradeItems
                                currentValue: String(grades.currentSubjectObj.targetGrade || "A")
                                onSelected: (v) => grades.setTargetGrade(v)
                            }

                            Rectangle {
                                readonly property string nStatus: grades.currentSubjectCalc.neededInfo ? grades.currentSubjectCalc.neededInfo.status : "no_data"
                                readonly property color nCol: grades.neededColor(nStatus)
                                radius: grades.ui.r(10)
                                implicitHeight: 28
                                implicitWidth: neededTxt.implicitWidth + 20
                                color: Qt.alpha(nCol, grades.ui.isDark ? 0.18 : 0.11)
                                border.width: 1
                                border.color: Qt.alpha(nCol, 0.36)
                                Text {
                                    id: neededTxt
                                    anchors.centerIn: parent
                                    text: grades.currentSubjectCalc.neededInfo ? grades.currentSubjectCalc.neededInfo.text : ""
                                    color: parent.nCol
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: grades.ui.fs(11)
                                    font.bold: true
                                }
                            }

                            Item { Layout.fillWidth: true }
                        }

                        // Row D: Weight Presets + Add Category
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10

                            Text {
                                text: "Веса:"
                                color: grades.ui.cTextDim
                                font.family: grades.ui.fontUi
                                font.pixelSize: grades.ui.fs(11)
                            }

                            StudentSegmentedBar_UX {
                                ui: grades.ui
                                autoWidth: true
                                proportionalWidth: false
                                trackHeight: 30
                                fontSize: grades.ui.fs(11)
                                active: grades.activePresetId !== ""
                                items: grades.presetBarItems
                                currentValue: grades.activePresetId
                                onSelected: (v) => grades.applyPreset(String(v))
                            }

                            Item { Layout.fillWidth: true }

                            StudentIosButton_UX {
                                ui: grades.ui
                                primary: false
                                implicitHeight: 30
                                icon: grades.addCategoryOpen ? "\uf00d" : "\uf067"
                                text: "Категория"
                                onClicked: grades.addCategoryOpen = !grades.addCategoryOpen
                            }
                        }

                        // Lazy Collapsible Add Category Bar
                        Loader {
                            active: grades.addCategoryOpen
                            visible: active
                            Layout.fillWidth: true
                            Layout.preferredHeight: item ? item.implicitHeight : 0
                            sourceComponent: RowLayout {
                                spacing: 8

                                SettingsKit_UI.SField {
                                    ui: grades.ui
                                    implicitHeight: 32
                                    text: grades.newCatNameBuf
                                    placeholder: "Название (напр. Homework)"
                                    onTextChanged: grades.newCatNameBuf = text
                                    onAccepted: grades.addCategory()
                                }
                                SettingsKit_UI.SField {
                                    ui: grades.ui
                                    Layout.fillWidth: false
                                    Layout.preferredWidth: 96
                                    implicitHeight: 32
                                    text: grades.newCatWeightBuf
                                    placeholder: "Вес %"
                                    onTextChanged: grades.newCatWeightBuf = text
                                    onAccepted: grades.addCategory()
                                }
                                Text {
                                    text: "Labs"
                                    textFormat: Text.PlainText
                                    color: grades.ui.cTextDim
                                    font.family: grades.ui.fontUi
                                    font.pixelSize: grades.ui.fs(11)
                                }
                                SettingsKit_UI.SToggle {
                                    ui: grades.ui
                                    checked: grades.newCatIsLabBuf
                                    onToggled: (v) => grades.newCatIsLabBuf = v
                                }
                                StudentIosButton_UX {
                                    ui: grades.ui
                                    primary: true
                                    implicitHeight: 32
                                    text: "Добавить"
                                    onClicked: grades.addCategory()
                                }
                            }
                        }
                    }
                }
            }

            // -----------------------------------------------------------------
            // BLOCK 4: CATEGORY CARDS (Grades, Labs & What-If Sliders)
            // -----------------------------------------------------------------
            Repeater {
                model: Array.isArray(grades.currentSubjectObj.categories) ? grades.currentSubjectObj.categories : []

                delegate: Item {
                    id: catWrap
                    required property var modelData
                    readonly property string catId: String(catWrap.modelData.id || "")
                    readonly property bool catIsLab: Boolean(catWrap.modelData.isLab)
                    readonly property var catCalc: grades.currentSubjectCalc.byCatId[catId]
                                                   || ({ hasGrades: false, avg: null, droppedId: "", gradedCount: 0, hasSimulated: false })
                    readonly property var catItems: Array.isArray(catWrap.modelData.items) ? catWrap.modelData.items : []

                    Layout.fillWidth: true
                    implicitHeight: catCol.implicitHeight + 26

                    Rectangle {
                        visible: grades.ui.isManga
                        x: 2; y: 2
                        width: parent.width; height: parent.height
                        radius: grades.ui.r(20)
                        color: grades.ui.hardShadow
                    }

                    Rectangle {
                        anchors.fill: parent
                        radius: grades.ui.isManga ? grades.ui.r(20) : grades.ui.r(24)
                        color: grades.ui.cardColor
                        border.width: grades.ui.isManga ? 1 : grades.ui.cardBorderW
                        border.color: grades.ui.isManga ? grades.ui.inkBorder : grades.ui.glass(grades.ui.cText, 0.07)

                        ColumnLayout {
                            id: catCol
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.margins: 13
                            spacing: 9

                            // Category Header
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8

                                Text {
                                    text: String(catWrap.modelData.name || "Category")
                                    color: grades.ui.cText
                                    font.family: grades.ui.fontUi
                                    font.pixelSize: grades.ui.fs(14)
                                    font.bold: true
                                }

                                // Weight Stepper
                                Rectangle {
                                    implicitHeight: 26
                                    implicitWidth: wtRow.implicitWidth + 8
                                    radius: grades.ui.r(9)
                                    color: grades.ui.glass(grades.ui.cBg, 0.58)
                                    border.width: 1
                                    border.color: grades.ui.glass(grades.ui.cText, 0.10)
                                    Row {
                                        id: wtRow
                                        anchors.centerIn: parent
                                        spacing: 3
                                        Rectangle {
                                            width: 18; height: 18; radius: 5
                                            color: wmM.containsMouse ? grades.ui.glass(grades.ui.cText, 0.14) : "transparent"
                                            Text { anchors.centerIn: parent; text: "−"; color: grades.ui.cTextDim; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11; font.bold: true }
                                            MouseArea { id: wmM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: grades.bumpCategoryWeight(catWrap.catId, -5) }
                                        }
                                        Text {
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: Math.round(Number(catWrap.modelData.weight || 0)) + "%"
                                            color: grades.ui.cText
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: grades.ui.fs(10)
                                            font.bold: true
                                        }
                                        Rectangle {
                                            width: 18; height: 18; radius: 5
                                            color: wpM.containsMouse ? grades.ui.glass(grades.ui.cText, 0.14) : "transparent"
                                            Text { anchors.centerIn: parent; text: "+"; color: grades.ui.cTextDim; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11; font.bold: true }
                                            MouseArea { id: wpM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: grades.bumpCategoryWeight(catWrap.catId, 5) }
                                        }
                                    }
                                }

                                // Category Average Pill
                                Rectangle {
                                    implicitHeight: 24
                                    implicitWidth: avgLbl.implicitWidth + 12
                                    radius: grades.ui.r(9)
                                    color: catWrap.catCalc.hasGrades
                                           ? Qt.alpha(catWrap.catCalc.hasSimulated ? grades.ui.accent : grades.scoreColor(catWrap.catCalc.avg), 0.16)
                                           : grades.ui.glass(grades.ui.cText, 0.06)
                                    Text {
                                        id: avgLbl
                                        anchors.centerIn: parent
                                        text: catWrap.catCalc.hasGrades ? (catWrap.catCalc.avg.toFixed(1) + "%") : "—"
                                        color: catWrap.catCalc.hasGrades
                                               ? (catWrap.catCalc.hasSimulated ? grades.ui.accent : grades.scoreColor(catWrap.catCalc.avg))
                                               : grades.ui.cTextDim
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: grades.ui.fs(10)
                                        font.bold: true
                                    }
                                }

                                Item { Layout.fillWidth: true }

                                Text {
                                    text: "Drop lowest"
                                    color: Boolean(catWrap.modelData.dropLowest) ? grades.ui.accent : grades.ui.cTextDim
                                    font.family: grades.ui.fontUi
                                    font.pixelSize: grades.ui.fs(10)
                                }

                                SettingsKit_UI.SToggle {
                                    ui: grades.ui
                                    checked: Boolean(catWrap.modelData.dropLowest)
                                    onToggled: (v) => grades.setCategoryDropLowest(catWrap.catId, v)
                                }

                                StudentIosButton_UX {
                                    ui: grades.ui
                                    primary: false
                                    implicitHeight: 28
                                    icon: "\uf067"
                                    text: "Добавить"
                                    onClicked: grades.addItem(catWrap.catId)
                                }

                                Rectangle {
                                    visible: (grades.currentSubjectObj.categories || []).length > 1
                                    implicitWidth: 24
                                    implicitHeight: 24
                                    radius: grades.ui.r(8)
                                    color: delCatM.containsMouse ? Qt.alpha(grades.ui.cDanger, 0.20) : "transparent"
                                    Text {
                                        anchors.centerIn: parent
                                        text: "×"
                                        color: delCatM.containsMouse ? grades.ui.cDanger : grades.ui.cTextDim
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 13
                                        font.bold: true
                                    }
                                    MouseArea {
                                        id: delCatM
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: grades.deleteCategory(catWrap.catId)
                                    }
                                }
                            }

                            // Lazy Category-level What-If slider when empty
                            Loader {
                                active: grades.whatIfActive && catWrap.catItems.length === 0
                                visible: active
                                Layout.fillWidth: true
                                Layout.preferredHeight: item ? item.implicitHeight : 0
                                sourceComponent: RowLayout {
                                    spacing: 10

                                    Text {
                                        text: "What-If прогноз:"
                                        textFormat: Text.PlainText
                                        color: grades.ui.accent
                                        font.family: grades.ui.fontUi
                                        font.pixelSize: grades.ui.fs(11)
                                        font.bold: true
                                    }
                                    SettingsKit_UI.SSlider {
                                        ui: grades.ui
                                        from: 0
                                        to: 100
                                        stepSize: 1
                                        value: grades.whatIfScores["cat:" + catWrap.catId] !== undefined
                                               ? Number(grades.whatIfScores["cat:" + catWrap.catId]) : 85
                                        onMoved: (v) => grades.setWhatIfScore("cat:" + catWrap.catId, v)
                                    }
                                    Text {
                                        Layout.preferredWidth: 46
                                        horizontalAlignment: Text.AlignRight
                                        text: (grades.whatIfScores["cat:" + catWrap.catId] !== undefined
                                               ? Math.round(Number(grades.whatIfScores["cat:" + catWrap.catId])) + "%"
                                               : "—")
                                        textFormat: Text.PlainText
                                        color: grades.ui.accent
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: grades.ui.fs(11)
                                        font.bold: true
                                    }
                                }
                            }

                            Text {
                                visible: !grades.whatIfActive && catWrap.catItems.length === 0
                                text: "Пока нет работ — нажмите «+ Добавить» или включите «What-If» для прогноза"
                                color: Qt.alpha(grades.ui.cTextDim, 0.72)
                                font.family: grades.ui.fontUi
                                font.pixelSize: grades.ui.fs(11)
                            }

                            // Items inside category
                            Repeater {
                                model: catWrap.catItems

                                delegate: Rectangle {
                                    id: itemCard
                                    required property var modelData
                                    readonly property string itId: String(itemCard.modelData.id || "")
                                    readonly property bool isGraded: GradesMath.isItemGraded(catWrap.modelData, itemCard.modelData)
                                    readonly property bool isDropped: catWrap.catCalc.droppedId !== "" && catWrap.catCalc.droppedId === itId
                                    readonly property string labSt: String(itemCard.modelData.status || (isGraded ? "graded" : "not_started"))

                                    Layout.fillWidth: true
                                    implicitHeight: itCol.implicitHeight + 14
                                    radius: grades.ui.r(14)
                                    color: grades.ui.isManga ? grades.ui.cSurface : grades.ui.glass(grades.ui.cBg, 0.52)
                                    border.width: itemCard.isDropped ? 1 : (grades.ui.isManga ? 1 : 0)
                                    border.color: itemCard.isDropped ? Qt.alpha(grades.ui.cWarning, 0.45) : grades.ui.inkBorder
                                    opacity: itemCard.isDropped ? 0.68 : 1.0

                                    ColumnLayout {
                                        id: itCol
                                        anchors.fill: parent
                                        anchors.margins: 7
                                        spacing: 6

                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: 8

                                            // Title
                                            SettingsKit_UI.SField {
                                                ui: grades.ui
                                                Layout.fillWidth: true
                                                implicitHeight: 30
                                                text: String(itemCard.modelData.title || "")
                                                placeholder: "Название"
                                                onAccepted: (v) => grades.updateItemField(catWrap.catId, itemCard.itId, "title", v)
                                            }

                                            // Dropped badge
                                            Rectangle {
                                                visible: itemCard.isDropped
                                                implicitHeight: 22
                                                implicitWidth: drpTxt.implicitWidth + 10
                                                radius: grades.ui.r(8)
                                                color: Qt.alpha(grades.ui.cWarning, 0.20)
                                                Text {
                                                    id: drpTxt
                                                    anchors.centerIn: parent
                                                    text: "dropped"
                                                    color: grades.ui.cWarning
                                                    font.family: "JetBrainsMono Nerd Font"
                                                    font.pixelSize: 9
                                                    font.bold: true
                                                }
                                            }

                                            // Lab cycling 4-state chip OR normal graded toggle
                                            Rectangle {
                                                readonly property color stCol: catWrap.catIsLab
                                                                               ? grades.labStatusColor(itemCard.labSt)
                                                                               : (itemCard.isGraded ? grades.ui.cSuccess : grades.ui.cTextDim)
                                                implicitHeight: 28
                                                implicitWidth: stChipTxt.implicitWidth + 16
                                                radius: grades.ui.r(10)
                                                color: Qt.alpha(stCol, grades.ui.isDark ? 0.20 : 0.13)
                                                border.width: 1
                                                border.color: Qt.alpha(stCol, 0.45)
                                                scale: stChipM.pressed ? 0.94 : 1.0
                                                Behavior on scale {
                                                    enabled: !grades.ui.reduceMotion && !grades.ui.perfMode
                                                    NumberAnimation { duration: 100; easing.type: Easing.OutBack; easing.overshoot: 1.15 }
                                                }
                                                Text {
                                                    id: stChipTxt
                                                    anchors.centerIn: parent
                                                    text: catWrap.catIsLab
                                                          ? GradesMath.labStatusLabel(itemCard.labSt)
                                                          : (itemCard.isGraded ? "Оценено" : "Ожидание")
                                                    color: parent.stCol
                                                    font.family: grades.ui.fontUi
                                                    font.pixelSize: grades.ui.fs(10)
                                                    font.bold: true
                                                    font.strikeout: itemCard.isDropped
                                                }
                                                MouseArea {
                                                    id: stChipM
                                                    anchors.fill: parent
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: {
                                                        if (catWrap.catIsLab) grades.cycleLabItemStatus(catWrap.catId, itemCard.itId);
                                                        else grades.toggleNormalItemGraded(catWrap.catId, itemCard.itId);
                                                    }
                                                }
                                            }

                                            // Score / MaxScore
                                            SettingsKit_UI.SField {
                                                ui: grades.ui
                                                Layout.fillWidth: false
                                                Layout.preferredWidth: 56
                                                implicitHeight: 30
                                                text: itemCard.isGraded ? String(itemCard.modelData.score) : ""
                                                placeholder: "—"
                                                onAccepted: (v) => grades.updateItemField(catWrap.catId, itemCard.itId, "score", v)
                                            }
                                            Text {
                                                text: "/"
                                                color: grades.ui.cTextDim
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: 12
                                            }
                                            SettingsKit_UI.SField {
                                                ui: grades.ui
                                                Layout.fillWidth: false
                                                Layout.preferredWidth: 56
                                                implicitHeight: 30
                                                text: String(itemCard.modelData.maxScore || 100)
                                                placeholder: "100"
                                                onAccepted: (v) => grades.updateItemField(catWrap.catId, itemCard.itId, "maxScore", v)
                                            }

                                            // Due date
                                            SettingsKit_UI.SField {
                                                ui: grades.ui
                                                Layout.fillWidth: false
                                                Layout.preferredWidth: 96
                                                implicitHeight: 30
                                                text: String(itemCard.modelData.due || "")
                                                placeholder: "YYYY-MM-DD"
                                                onAccepted: (v) => grades.updateItemField(catWrap.catId, itemCard.itId, "due", v)
                                            }

                                            // Delete item
                                            Rectangle {
                                                implicitWidth: 26
                                                implicitHeight: 26
                                                radius: grades.ui.r(8)
                                                color: delItM.containsMouse ? Qt.alpha(grades.ui.cDanger, 0.22) : grades.ui.glass(grades.ui.cText, 0.05)
                                                Text {
                                                    anchors.centerIn: parent
                                                    text: "×"
                                                    color: delItM.containsMouse ? grades.ui.cDanger : grades.ui.cTextDim
                                                    font.family: "JetBrainsMono Nerd Font"
                                                    font.pixelSize: 13
                                                    font.bold: true
                                                }
                                                MouseArea {
                                                    id: delItM
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: grades.deleteItem(catWrap.catId, itemCard.itId)
                                                }
                                            }
                                        }

                                        // Lazy What-If slider for ungraded items
                                        Loader {
                                            active: grades.whatIfActive && !itemCard.isGraded
                                            visible: active
                                            Layout.fillWidth: true
                                            Layout.leftMargin: 4
                                            Layout.rightMargin: 4
                                            Layout.preferredHeight: item ? item.implicitHeight : 0
                                            sourceComponent: RowLayout {
                                                spacing: 8

                                                Text {
                                                    text: "What-If:"
                                                    textFormat: Text.PlainText
                                                    color: grades.ui.accent
                                                    font.family: grades.ui.fontUi
                                                    font.pixelSize: grades.ui.fs(10)
                                                    font.bold: true
                                                }
                                                SettingsKit_UI.SSlider {
                                                    ui: grades.ui
                                                    from: 0
                                                    to: 100
                                                    stepSize: 1
                                                    value: grades.whatIfScores[itemCard.itId] !== undefined
                                                           ? Number(grades.whatIfScores[itemCard.itId]) : 85
                                                    onMoved: (v) => grades.setWhatIfScore(itemCard.itId, v)
                                                }
                                                Text {
                                                    Layout.preferredWidth: 44
                                                    horizontalAlignment: Text.AlignRight
                                                    text: grades.whatIfScores[itemCard.itId] !== undefined
                                                          ? (Math.round(Number(grades.whatIfScores[itemCard.itId])) + "%")
                                                          : "—"
                                                    textFormat: Text.PlainText
                                                    color: grades.ui.accent
                                                    font.family: "JetBrainsMono Nerd Font"
                                                    font.pixelSize: grades.ui.fs(11)
                                                    font.bold: true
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
        }
    }
}
