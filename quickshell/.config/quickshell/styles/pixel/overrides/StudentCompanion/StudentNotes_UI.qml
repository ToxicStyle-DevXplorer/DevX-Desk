pragma ComponentBehavior: Bound

// =========================================================================
// [UI] STUDENT COMPANION — CH.02 Obsidian Markdown Notes (SettingsKit_UI)
// Dynamic subject filter chips, live JSON metadata (room/professor/section),
// per-subject Markdown templates with quick-fill micro-bar, Copy MD & Push.
// =========================================================================
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "../../../../services"
import "../../../../components/Settings"
import "StudentTemplates.js" as Templates

Item {
    id: notes

    required property var ui

    property string selectedSubject: ""
    property string selectedClassId: ""
    property string activeTemplateId: ""
    property var fieldValues: ({})
    property bool _loadingDraft: false
    property string _draftOwnerSubject: ""

    property string statusMessage: ""
    property bool statusIsError: false
    property bool pageFlashed: false
    property bool showSavedStamp: false
    property bool showErrorStamp: false
    property bool lastPushSucceeded: false
    property bool recentExpanded: true

    readonly property var dayShort: ["Пн", "Вт", "Ср", "Чт", "Пт", "Сб", "Вс"]

    readonly property var subjects: StudentService.uniqueSubjects()
    readonly property string smartDefaultSubject: StudentService.defaultNoteSubject()

    readonly property var effectiveSubject: {
        if (notes.selectedSubject && notes.subjects.indexOf(notes.selectedSubject) !== -1) {
            return notes.selectedSubject;
        }
        if (notes.smartDefaultSubject) return notes.smartDefaultSubject;
        return notes.subjects.length > 0 ? notes.subjects[0] : "";
    }

    readonly property var subjectSlots: StudentService.slotsForSubject(notes.effectiveSubject)

    readonly property var activeSlot: {
        if (notes.selectedClassId) {
            const explicit = StudentService.findClass(notes.selectedClassId);
            if (explicit && explicit.subject === notes.effectiveSubject) return explicit;
        }
        return StudentService.defaultSlotForSubject(notes.effectiveSubject);
    }

    readonly property var templateList: Templates.templatesForSubject(notes.effectiveSubject)

    readonly property var subjectItems: {
        const out = [];
        for (let i = 0; i < notes.subjects.length; i++) {
            const s = notes.subjects[i];
            out.push({ value: s, label: s });
        }
        return out;
    }

    readonly property var slotItems: {
        const out = [];
        for (let i = 0; i < notes.subjectSlots.length; i++) {
            const sl = notes.subjectSlots[i];
            out.push({ value: sl.id, label: notes.slotChipLabel(sl) });
        }
        return out;
    }

    readonly property var pushModeItems: [
        { value: "create_only", label: "Создать новый" },
        { value: "append_or_create", label: "Дописать" },
        { value: "overwrite", label: "Перезаписать" }
    ]

    readonly property var templateItems: {
        const out = [];
        for (let i = 0; i < notes.templateList.length; i++) {
            const t = notes.templateList[i];
            out.push({ value: t.id, label: t.label });
        }
        return out;
    }

    readonly property var activeTemplate: {
        if (!notes.activeTemplateId) return null;
        for (let i = 0; i < notes.templateList.length; i++) {
            if (notes.templateList[i].id === notes.activeTemplateId) return notes.templateList[i];
        }
        return null;
    }

    readonly property string liveFilePreview: {
        const d = StudentService.todayDateText || Qt.formatDate(new Date(), "yyyy-MM-dd");
        const subj = notes.effectiveSubject || "Заметка";
        const safeSubj = subj.replace(/[\\/:*?"<>|]/g, "").trim() || "Заметка";
        const t = topicInput.text.trim();
        const baseName = t !== "" ? (d + " — " + safeSubj + " — " + t + ".md") : (d + " — " + safeSubj + ".md");
        return StudentService.groupBySubjectFolder ? (safeSubj + "/" + baseName) : baseName;
    }

    readonly property var formattedRecentNotes: {
        const list = StudentService.recentNotes || [];
        const out = new Array(list.length);
        const datePrefixRe = /^\d{4}-\d{2}-\d{2}\s*[—–-]\s*/;
        for (let i = 0; i < list.length; i++) {
            const it = list[i] || ({});
            out[i] = {
                shortName: String(it.name || "").replace(datePrefixRe, ""),
                mtimeLabel: String(it.mtimeLabel || ""),
                path: String(it.path || "")
            };
        }
        return out;
    }

    onEffectiveSubjectChanged: notes.refreshRecent()

    function refreshRecent() {
        StudentService.listRecentNotes(notes.effectiveSubject, vaultInput.text || StudentService.vaultPath, 5);
    }

    function insertCalloutAtCursor(snippet) {
        if (!snippet) return;
        const pos = Math.max(0, Math.min(noteEdit.text.length, noteEdit.cursorPosition));
        const before = noteEdit.text.slice(0, pos);
        const prefix = (pos === 0 || before.endsWith("\n")) ? "" : "\n";
        const full = prefix + snippet;
        noteEdit.insert(pos, full);
        noteEdit.cursorPosition = pos + full.length;
        noteEdit.forceActiveFocus();
    }

    function flushDraftNow() {
        if (notes._loadingDraft) return;
        const owner = notes._draftOwnerSubject || notes.effectiveSubject;
        if (!owner) return;
        StudentService.setDraft(owner, noteEdit.text, topicInput.text);
    }

    function loadDraftFor(subj) {
        draftSaveTimer.stop();
        notes._loadingDraft = true;
        const draft = StudentService.getDraft(subj);
        noteEdit.text = draft.text || "";
        topicInput.text = draft.topic || "";
        notes._draftOwnerSubject = subj || "";
        notes._loadingDraft = false;
    }

    function selectSubject(subj) {
        if (notes._draftOwnerSubject && notes._draftOwnerSubject !== subj) {
            notes.flushDraftNow();
        }
        notes.selectedSubject = subj;
        const bestSlot = StudentService.defaultSlotForSubject(subj);
        notes.selectedClassId = bestSlot ? bestSlot.id : "";
        notes.activeTemplateId = "";
        notes.fieldValues = ({});
        notes.loadDraftFor(subj);
    }

    function loadNoteFromPath(subject, absPath) {
        if (subject && String(subject).trim() !== "") {
            const subj = String(subject).trim();
            if (notes._draftOwnerSubject && notes._draftOwnerSubject !== subj) {
                notes.flushDraftNow();
            }
            notes.selectedSubject = subj;
            const bestSlot = StudentService.defaultSlotForSubject(subj);
            notes.selectedClassId = bestSlot ? bestSlot.id : "";
        }
        if (absPath && String(absPath).trim() !== "") {
            StudentService.readNoteContent(String(absPath).trim());
        }
    }

    function selectClass(subject, classId) {
        const clsObj = classId ? StudentService.findClass(classId) : null;
        const resolvedSubj = (subject && String(subject).trim() !== "")
                             ? String(subject).trim()
                             : (clsObj ? String(clsObj.subject || "").trim() : notes.effectiveSubject);
        if (notes._draftOwnerSubject && notes._draftOwnerSubject !== resolvedSubj) {
            notes.flushDraftNow();
        }
        notes.selectedSubject = resolvedSubj;
        if (classId && clsObj) {
            notes.selectedClassId = classId;
        } else {
            const best = StudentService.defaultSlotForSubject(resolvedSubj);
            notes.selectedClassId = best ? best.id : "";
        }
        notes.activeTemplateId = "";
        notes.fieldValues = ({});
        notes.loadDraftFor(resolvedSubj);
        noteEdit.forceActiveFocus();
    }

    function triggerPush() {
        if (StudentService.pushBusy) return;
        notes.flushDraftNow();
        StudentService.pushToObsidian(
            noteEdit.text,
            notes.activeSlot ? notes.activeSlot.id : "",
            vaultInput.text,
            StudentService.pushMode,
            topicInput.text
        );
    }

    function slotChipLabel(slot) {
        const wd = (slot.weekday !== null && slot.weekday !== undefined && Number(slot.weekday) >= 0 && Number(slot.weekday) < 7)
                   ? (notes.dayShort[Number(slot.weekday)] + " ") : "";
        return wd + (slot.start || "") + " · " + (slot.room || "—");
    }

    function metadataText(slot) {
        if (!slot) return "Нет расписания для этого предмета";
        const parts = [];
        if (slot.room) parts.push("Ауд. " + slot.room);
        if (slot.teacher) parts.push(slot.teacher);
        if (slot.type) parts.push(slot.type);
        const wd = (slot.weekday !== null && slot.weekday !== undefined && Number(slot.weekday) >= 0 && Number(slot.weekday) < 7)
                   ? (notes.dayShort[Number(slot.weekday)] + " ") : "";
        if (slot.start && slot.end) parts.push(wd + slot.start + "–" + slot.end);
        return parts.join(" · ");
    }

    function insertSnippet(snippet) {
        if (!snippet) return;
        const cur = noteEdit.text;
        const sep = cur.length === 0 ? "" : (cur.endsWith("\n\n") ? "" : (cur.endsWith("\n") ? "\n" : "\n\n"));
        noteEdit.text = cur + sep + snippet;
        noteEdit.cursorPosition = noteEdit.text.length;
        noteEdit.forceActiveFocus();
    }

    function handleTemplateById(tplId) {
        for (let i = 0; i < notes.templateList.length; i++) {
            if (notes.templateList[i].id === tplId) {
                notes.handleTemplateClick(notes.templateList[i]);
                return;
            }
        }
    }

    function handleTemplateClick(tpl) {
        if (!tpl) return;
        const hasFields = tpl.fields && tpl.fields.length > 0;
        if (!hasFields) {
            notes.activeTemplateId = tpl.id;
            notes.fieldValues = ({});
            insertSnippet(Templates.renderTemplate(tpl, {}));
            notes.ui.notify("Шаблон вставлен: " + tpl.label);
            return;
        }
        if (notes.activeTemplateId === tpl.id) {
            insertSnippet(Templates.renderTemplate(tpl, notes.fieldValues));
            notes.ui.notify("Шаблон вставлен: " + tpl.label);
        } else {
            notes.activeTemplateId = tpl.id;
            notes.fieldValues = ({});
        }
    }

    function setFieldValue(key, val) {
        const next = Object.assign({}, notes.fieldValues);
        next[key] = val;
        notes.fieldValues = next;
    }

    function copyFullMarkdown() {
        const d = StudentService.todayDateText || Qt.formatDate(new Date(), "yyyy-MM-dd");
        const fm = Templates.buildFrontmatterPreview(notes.activeSlot || { subject: notes.effectiveSubject || "Заметка" }, d, topicInput.text.trim());
        const body = noteEdit.text.trim() !== ""
                     ? noteEdit.text
                     : (notes.activeTemplate ? Templates.renderTemplate(notes.activeTemplate, notes.fieldValues) : "");
        StudentService.copyTextToClipboard(fm + body);
        notes.ui.notify("Markdown скопирован");
    }

    function syncDefaultSelection() {
        if (!notes.selectedSubject || notes.subjects.indexOf(notes.selectedSubject) === -1) {
            const defSubj = notes.smartDefaultSubject || (notes.subjects.length > 0 ? notes.subjects[0] : "");
            if (defSubj) {
                notes.selectedSubject = defSubj;
                const best = StudentService.defaultSlotForSubject(defSubj);
                notes.selectedClassId = best ? best.id : "";
            }
        }
    }

    Component.onCompleted: {
        vaultInput.text = StudentService.vaultPath;
        notes.syncDefaultSelection();
        notes.loadDraftFor(notes.effectiveSubject);
        notes.refreshRecent();
    }

    Component.onDestruction: {
        notes.flushDraftNow();
    }

    Connections {
        target: StudentService
        function onVaultPathChanged() {
            vaultInput.text = StudentService.vaultPath;
            notes.refreshRecent();
        }
        function onGroupBySubjectFolderChanged() {
            notes.refreshRecent();
        }
        function onScheduleListChanged() {
            notes.syncDefaultSelection();
        }
        function onStateLoadedChanged() {
            if (StudentService.stateLoaded) {
                if (noteEdit.text === "" && topicInput.text === "") {
                    notes.loadDraftFor(notes.effectiveSubject);
                }
                notes.refreshRecent();
            }
        }
        function onClipboardImageSaved(ok, wikiLink, errorMsg) {
            if (ok && wikiLink) {
                noteEdit.insert(noteEdit.cursorPosition, wikiLink);
                noteEdit.forceActiveFocus();
                notes.ui.notify("Скриншот добавлен");
            } else {
                notes.statusIsError = true;
                notes.statusMessage = "Ошибка вставки фото: " + (errorMsg || "неизвестно");
            }
        }
        function onClipboardFallbackTextPaste() {
            noteEdit.paste();
        }
        function onNoteContentLoaded(ok, bodyWithoutFrontmatter, title, path, errorMsg) {
            if (!ok) {
                notes.statusIsError = true;
                notes.statusMessage = "Ошибка загрузки: " + (errorMsg || "неизвестно");
                return;
            }
            draftSaveTimer.stop();
            notes._loadingDraft = true;
            noteEdit.text = bodyWithoutFrontmatter || "";
            topicInput.text = title || "";
            notes._loadingDraft = false;
            notes.flushDraftNow();
            StudentService.setPushMode("overwrite");
            StudentService.lastSavedPath = path;
            notes.lastPushSucceeded = true;
            notes.statusIsError = false;
            notes.statusMessage = "Загружен: " + path.split("/").pop();
            notes.ui.notify("Конспект загружен");
            noteEdit.forceActiveFocus();
        }
        function onObsidianPushFinished(ok, savedPath, action, errorMsg) {
            if (ok) {
                const act = action === "appended" ? "Дописано" : (action === "overwritten" ? "Перезаписано" : "Создано");
                notes.lastPushSucceeded = true;
                notes.statusIsError = false;
                notes.statusMessage = act + ": " + savedPath;
                notes.showErrorStamp = false;
                errorStampTimer.stop();
                notes.showSavedStamp = true;
                savedStampTimer.restart();
                notes.refreshRecent();
                if (!StudentService.reduceMotion) {
                    notes.pageFlashed = true;
                    impactFlashTimer.restart();
                }
            } else {
                notes.lastPushSucceeded = false;
                notes.statusIsError = true;
                notes.statusMessage = "Ошибка: " + errorMsg;
                notes.showSavedStamp = false;
                savedStampTimer.stop();
                notes.pageFlashed = false;
                impactFlashTimer.stop();
                notes.showErrorStamp = true;
                errorStampTimer.restart();
            }
        }
    }

    Timer { id: impactFlashTimer; interval: 160; repeat: false; onTriggered: notes.pageFlashed = false }
    Timer { id: savedStampTimer; interval: 2200; repeat: false; onTriggered: notes.showSavedStamp = false }
    Timer { id: errorStampTimer; interval: 2400; repeat: false; onTriggered: notes.showErrorStamp = false }
    Timer { id: draftSaveTimer; interval: 800; repeat: false; onTriggered: notes.flushDraftNow() }

    Rectangle {
        visible: notes.ui.isManga
        x: 2; y: 2
        width: parent.width; height: parent.height
        radius: notes.ui.r(20)
        color: notes.ui.hardShadow
    }

    Rectangle {
        anchors.fill: parent
        radius: notes.ui.isManga ? notes.ui.r(20) : notes.ui.r(26)
        color: notes.ui.cardColor
        border.width: notes.ui.isManga ? 1 : notes.ui.cardBorderW
        border.color: notes.ui.isManga ? notes.ui.inkBorder : notes.ui.glass(notes.ui.cText, 0.07)
        clip: true

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 16
            spacing: 9

            // 1. Full-width iOS Subject Filter Bar (zero dots/circles)
            StudentSegmentedBar_UX {
                ui: notes.ui
                Layout.fillWidth: true
                proportionalWidth: true
                trackHeight: 36
                fontSize: notes.ui.fs(12)
                items: notes.subjectItems
                currentValue: notes.effectiveSubject
                onSelected: (v) => notes.selectSubject(String(v))
            }

            // Dynamic Metadata Pill Strip (live from student_state.json) + compact iOS Slot Picker
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: Math.max(metaRow.implicitHeight + 10, notes.subjectSlots.length > 1 ? 40 : 34)
                radius: notes.ui.r(14)
                color: notes.ui.isManga ? notes.ui.cSurface : notes.ui.glass(notes.ui.cBg, 0.58)
                border.width: notes.ui.isManga ? 1 : 0
                border.color: notes.ui.inkBorder

                RowLayout {
                    id: metaRow
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 6
                    anchors.topMargin: 5
                    anchors.bottomMargin: 5
                    spacing: 8

                    Text {
                        text: notes.metadataText(notes.activeSlot)
                        color: notes.ui.cText
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: notes.ui.fs(11)
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }

                    StudentSegmentedBar_UX {
                        visible: notes.subjectSlots.length > 1
                        ui: notes.ui
                        autoWidth: true
                        proportionalWidth: false
                        trackHeight: 28
                        fontSize: notes.ui.fs(11)
                        items: notes.slotItems
                        currentValue: notes.activeSlot ? notes.activeSlot.id : ""
                        onSelected: (v) => notes.selectedClassId = String(v)
                    }
                }
            }

            // Recent Notes Collapsible Strip for Active Subject
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Rectangle {
                    implicitHeight: 26
                    implicitWidth: recHdrRow.implicitWidth + 14
                    radius: notes.ui.r(10)
                    color: recHdrM.containsMouse ? notes.ui.glass(notes.ui.cText, 0.09) : "transparent"
                    Row {
                        id: recHdrRow
                        anchors.centerIn: parent
                        spacing: 5
                        Text {
                            text: notes.recentExpanded ? "\uf078" : "\uf054"
                            color: notes.ui.cTextDim
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 9
                        }
                        Text {
                            text: "Недавние (" + StudentService.recentNotes.length + "):"
                            color: notes.ui.cTextDim
                            font.family: notes.ui.fontUi
                            font.pixelSize: notes.ui.fs(11)
                        }
                    }
                    MouseArea {
                        id: recHdrM
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: notes.recentExpanded = !notes.recentExpanded
                    }
                }

                Flickable {
                    visible: notes.recentExpanded
                    Layout.fillWidth: true
                    Layout.preferredHeight: 28
                    contentWidth: recentChipsRow.implicitWidth
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    interactive: contentWidth > width

                    Row {
                        id: recentChipsRow
                        spacing: 6
                        anchors.verticalCenter: parent.verticalCenter

                        Text {
                            visible: StudentService.recentNotes.length === 0
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Нет сохранённых конспектов по этому предмету"
                            color: Qt.alpha(notes.ui.cTextDim, 0.7)
                            font.family: notes.ui.fontUi
                            font.pixelSize: notes.ui.fs(11)
                        }

                        Repeater {
                            model: notes.formattedRecentNotes
                            delegate: Rectangle {
                                id: recChip
                                required property var modelData
                                height: 26
                                width: recChipRow.implicitWidth + 14
                                radius: notes.ui.r(10)
                                color: recLoadM.containsMouse
                                       ? Qt.alpha(notes.ui.accent, notes.ui.isDark ? 0.22 : 0.14)
                                       : notes.ui.glass(notes.ui.cText, 0.06)
                                border.width: 1
                                border.color: recLoadM.containsMouse
                                              ? Qt.alpha(notes.ui.accent, 0.48)
                                              : notes.ui.glass(notes.ui.cText, 0.09)

                                Row {
                                    id: recChipRow
                                    anchors.centerIn: parent
                                    spacing: 6

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: recChip.modelData.shortName
                                        textFormat: Text.PlainText
                                        color: notes.ui.cText
                                        font.family: notes.ui.fontUi
                                        font.pixelSize: notes.ui.fs(11)
                                        elide: Text.ElideRight
                                        width: Math.min(implicitWidth, 165)
                                    }

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: recChip.modelData.mtimeLabel
                                        textFormat: Text.PlainText
                                        color: notes.ui.cTextDim
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 9
                                    }

                                    Item {
                                        width: 16
                                        height: 18
                                        anchors.verticalCenter: parent.verticalCenter
                                        z: 2
                                        Text {
                                            anchors.centerIn: parent
                                            text: "\uf08e"
                                            color: openObsM.containsMouse ? notes.ui.accent : notes.ui.cTextDim
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 10
                                        }
                                        MouseArea {
                                            id: openObsM
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: (mouse) => {
                                                mouse.accepted = true;
                                                StudentService.openInObsidian(String(recChip.modelData.path || ""));
                                            }
                                        }
                                    }
                                }

                                MouseArea {
                                    id: recLoadM
                                    anchors.fill: parent
                                    anchors.rightMargin: 22
                                    hoverEnabled: true
                                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: (mouse) => {
                                        if (mouse.button === Qt.RightButton) {
                                            StudentService.openInObsidian(String(recChip.modelData.path || ""));
                                        } else {
                                            StudentService.readNoteContent(String(recChip.modelData.path || ""));
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                Item { visible: !notes.recentExpanded; Layout.fillWidth: true }
            }

            // 2. Topic / Filename + Obsidian Vault Path
            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    spacing: 3
                    Text {
                        text: "Тема / имя файла (необязательно)"
                        color: notes.ui.cTextDim
                        font.family: notes.ui.fontUi
                        font.pixelSize: notes.ui.fs(11)
                    }
                    SettingsKit_UI.SField {
                        id: topicInput
                        ui: notes.ui
                        implicitHeight: 34
                        placeholder: "напр. Производные, Lab 2, Матрицы"
                        onTextChanged: if (!notes._loadingDraft) draftSaveTimer.restart()
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1.25
                    spacing: 3
                    Text {
                        text: "Папка Obsidian Vault"
                        color: notes.ui.cTextDim
                        font.family: notes.ui.fontUi
                        font.pixelSize: notes.ui.fs(11)
                    }
                    SettingsKit_UI.SField {
                        id: vaultInput
                        ui: notes.ui
                        implicitHeight: 34
                        placeholder: "~/Documents/ObsidianVault/University"
                        onAccepted: (val) => StudentService.setVaultPath(val)
                    }
                }
            }

            // 3. Push Mode iOS Segmented Bar + Subject Folder Toggle + Char Counter
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Text {
                    text: "Режим:"
                    color: notes.ui.cTextDim
                    font.family: notes.ui.fontUi
                    font.pixelSize: notes.ui.fs(11)
                }

                StudentSegmentedBar_UX {
                    ui: notes.ui
                    autoWidth: false
                    Layout.fillWidth: false
                    Layout.preferredWidth: 340
                    proportionalWidth: true
                    trackHeight: 32
                    fontSize: notes.ui.fs(11)
                    items: notes.pushModeItems
                    currentValue: StudentService.pushMode
                    onSelected: (v) => StudentService.setPushMode(String(v))
                }

                // Toggle: group notes into <Vault>/<Subject>/ subfolders
                Rectangle {
                    implicitHeight: 32
                    implicitWidth: foldRow.implicitWidth + 20
                    radius: Math.max(8, notes.ui.r(12))
                    color: StudentService.groupBySubjectFolder
                           ? Qt.alpha(notes.ui.accent, notes.ui.isDark ? 0.24 : 0.16)
                           : (foldM.containsMouse ? notes.ui.glass(notes.ui.cText, 0.09) : notes.ui.glass(notes.ui.cText, 0.05))
                    border.width: 1
                    border.color: StudentService.groupBySubjectFolder
                                  ? Qt.alpha(notes.ui.accent, 0.52)
                                  : notes.ui.glass(notes.ui.cText, 0.10)
                    scale: foldM.pressed ? 0.95 : 1.0
                    Behavior on scale {
                        enabled: !notes.ui.reduceMotion
                        NumberAnimation { duration: 110; easing.type: Easing.OutBack; easing.overshoot: 1.15 }
                    }
                    Row {
                        id: foldRow
                        anchors.centerIn: parent
                        spacing: 6
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: StudentService.groupBySubjectFolder ? "\uf07c" : "\uf07b"
                            color: StudentService.groupBySubjectFolder ? notes.ui.accent : notes.ui.cTextDim
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 11
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Папки по предметам"
                            color: StudentService.groupBySubjectFolder ? notes.ui.accent : notes.ui.cTextDim
                            font.family: notes.ui.fontUi
                            font.pixelSize: notes.ui.fs(11)
                            font.bold: StudentService.groupBySubjectFolder
                        }
                    }
                    MouseArea {
                        id: foldM
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: StudentService.setGroupBySubjectFolder(!StudentService.groupBySubjectFolder)
                    }
                }

                Item { Layout.fillWidth: true }

                Text {
                    text: (StudentService.todayDateText || Qt.formatDate(new Date(), "yyyy-MM-dd")) + " · " + noteEdit.text.length + " симв."
                    color: notes.ui.cTextDim
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: notes.ui.fs(10)
                }
            }

            // 4. Full-width iOS Subject Template Filter Bar
            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                Text {
                    text: "Шаблоны:"
                    color: notes.ui.cTextDim
                    font.family: notes.ui.fontUi
                    font.pixelSize: notes.ui.fs(11)
                }

                StudentSegmentedBar_UX {
                    ui: notes.ui
                    Layout.fillWidth: true
                    proportionalWidth: true
                    trackHeight: 32
                    fontSize: notes.ui.fs(11)
                    items: notes.templateItems
                    currentValue: notes.activeTemplateId
                    onSelected: (v) => notes.handleTemplateById(String(v))
                }
            }

            // Quick Obsidian Callout Chips
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Text {
                    text: "Callouts:"
                    color: notes.ui.cTextDim
                    font.family: notes.ui.fontUi
                    font.pixelSize: notes.ui.fs(11)
                }

                StudentIosButton_UX {
                    ui: notes.ui
                    primary: false
                    tint: notes.ui.cDanger
                    implicitHeight: 28
                    text: "Важно"
                    onClicked: notes.insertCalloutAtCursor("> [!important] Важно\n> ")
                }

                StudentIosButton_UX {
                    ui: notes.ui
                    primary: false
                    tint: notes.ui.cInfo
                    implicitHeight: 28
                    text: "Вопрос"
                    onClicked: notes.insertCalloutAtCursor("> [!question] Вопрос\n> ")
                }

                StudentIosButton_UX {
                    ui: notes.ui
                    primary: false
                    tint: notes.ui.cSuccess
                    implicitHeight: 28
                    text: "Пример"
                    onClicked: notes.insertCalloutAtCursor("> [!example] Пример\n> ")
                }

                StudentIosButton_UX {
                    ui: notes.ui
                    primary: false
                    tint: notes.ui.cWarning
                    implicitHeight: 28
                    text: "Экзамен"
                    onClicked: notes.insertCalloutAtCursor("> [!warning] Будет на экзамене\n> ")
                }

                Item { Layout.fillWidth: true }
            }

            // Quick-Fill Micro-Bar for parameterized templates (lazy Loader: 0 nodes when inactive)
            Loader {
                active: notes.activeTemplate !== null && notes.activeTemplate.fields && notes.activeTemplate.fields.length > 0
                visible: active
                Layout.fillWidth: true
                sourceComponent: Rectangle {
                    implicitHeight: quickRow.implicitHeight + 12
                    radius: notes.ui.r(14)
                    color: notes.ui.glass(notes.ui.accent, notes.ui.isDark ? 0.14 : 0.09)
                    border.width: 1
                    border.color: Qt.alpha(notes.ui.accent, 0.42)

                    RowLayout {
                        id: quickRow
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 8
                        anchors.topMargin: 6
                        anchors.bottomMargin: 6
                        spacing: 8

                        Repeater {
                            model: (notes.activeTemplate && notes.activeTemplate.fields) ? notes.activeTemplate.fields : []
                            delegate: RowLayout {
                                id: qFieldWrap
                                required property var modelData
                                Layout.fillWidth: true
                                spacing: 5
                                Text {
                                    text: qFieldWrap.modelData.label + ":"
                                    textFormat: Text.PlainText
                                    color: notes.ui.cText
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: notes.ui.fs(10)
                                    font.bold: true
                                }
                                SettingsKit_UI.SField {
                                    id: qField
                                    ui: notes.ui
                                    implicitHeight: 28
                                    placeholder: qFieldWrap.modelData.placeholder || ""
                                    onTextChanged: notes.setFieldValue(qFieldWrap.modelData.key, qField.text)
                                    onAccepted: {
                                        notes.setFieldValue(qFieldWrap.modelData.key, qField.text);
                                        if (notes.activeTemplate) {
                                            notes.insertSnippet(Templates.renderTemplate(notes.activeTemplate, notes.fieldValues));
                                            notes.ui.notify("Шаблон вставлен: " + notes.activeTemplate.label);
                                        }
                                    }
                                }
                            }
                        }

                        StudentIosButton_UX {
                            ui: notes.ui
                            implicitHeight: 28
                            text: "Вставить"
                            onClicked: {
                                if (notes.activeTemplate) {
                                    notes.insertSnippet(Templates.renderTemplate(notes.activeTemplate, notes.fieldValues));
                                    notes.ui.notify("Шаблон вставлен: " + notes.activeTemplate.label);
                                }
                            }
                        }

                        StudentIosButton_UX {
                            ui: notes.ui
                            primary: false
                            implicitHeight: 28
                            text: "Копировать"
                            onClicked: {
                                if (notes.activeTemplate) {
                                    StudentService.copyTextToClipboard(Templates.renderTemplate(notes.activeTemplate, notes.fieldValues));
                                    notes.ui.notify("Фрагмент скопирован");
                                }
                            }
                        }
                    }
                }
            }

            // Markdown editor surface
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: notes.ui.r(18)
                color: notes.pageFlashed
                       ? Qt.alpha(notes.ui.cSuccess, notes.ui.isDark ? 0.22 : 0.14)
                       : (notes.ui.isManga ? notes.ui.cSurface : notes.ui.glass(notes.ui.cBg, 0.7))
                border.width: (notes.pageFlashed || noteEdit.activeFocus) ? 1.5 : 1
                border.color: notes.pageFlashed
                              ? notes.ui.cSuccess
                              : (noteEdit.activeFocus ? notes.ui.accent : (notes.ui.isManga ? notes.ui.inkBorder : notes.ui.glass(notes.ui.cText, 0.10)))

                Behavior on color { enabled: !notes.ui.perfMode && !notes.ui.reduceMotion; ColorAnimation { duration: notes.ui.dur(140) } }
                Behavior on border.color { enabled: !notes.ui.perfMode && !notes.ui.reduceMotion; ColorAnimation { duration: notes.ui.dur(140) } }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 14
                    spacing: 8

                    Text {
                        text: "YAML: subject · date · professor · room · section · day · time_start · time_end · tags"
                        textFormat: Text.PlainText
                        color: notes.ui.cTextDim
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: notes.ui.fs(10)
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }

                    Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: notes.ui.glass(notes.ui.cText, 0.08) }

                    Flickable {
                        id: noteFlick
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.rightMargin: -10
                        contentWidth: width - 24
                        contentHeight: Math.max(height, noteEdit.contentHeight + 16)
                        clip: true
                        pixelAligned: true
                        boundsBehavior: Flickable.StopAtBounds
                        ScrollBar.vertical: SScrollBar { ui: notes.ui }

                        TextEdit {
                            id: noteEdit
                            width: noteFlick.width - 28
                            height: Math.max(noteFlick.height, contentHeight)
                            textFormat: TextEdit.PlainText
                            color: notes.ui.cText
                            selectionColor: notes.ui.accent
                            selectedTextColor: notes.ui.onAccent
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: notes.ui.fs(13)
                            wrapMode: TextEdit.Wrap
                            selectByMouse: true
                            onTextChanged: if (!notes._loadingDraft) draftSaveTimer.restart()
                            Keys.onPressed: (event) => {
                                if (event.key === Qt.Key_Tab && event.modifiers === Qt.NoModifier) {
                                    noteEdit.insert(noteEdit.cursorPosition, "    ");
                                    event.accepted = true;
                                } else if ((event.modifiers & Qt.ControlModifier)
                                           && !(event.modifiers & Qt.ShiftModifier)
                                           && event.key === Qt.Key_V) {
                                    StudentService.handleClipboardPaste(
                                        notes.effectiveSubject || "Note",
                                        vaultInput.text || StudentService.vaultPath
                                    );
                                    event.accepted = true;
                                } else if ((event.modifiers & Qt.ControlModifier)
                                           && (event.key === Qt.Key_S || event.key === Qt.Key_Return || event.key === Qt.Key_Enter)) {
                                    if (!StudentService.pushBusy) {
                                        notes.triggerPush();
                                    }
                                    event.accepted = true;
                                }
                            }
                        }

                        Text {
                            visible: noteEdit.text.length === 0
                            anchors.left: parent.left
                            anchors.top: parent.top
                            text: "# Выбери шаблон выше или начни писать конспект..."
                            textFormat: Text.PlainText
                            color: Qt.alpha(notes.ui.cTextDim, 0.65)
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: notes.ui.fs(13)
                        }
                    }
                }

                // SAVED / ERROR stamp (lazy Loader: 0 nodes at rest)
                Loader {
                    active: notes.showSavedStamp || notes.showErrorStamp
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.rightMargin: 20
                    anchors.topMargin: 20
                    z: 10
                    sourceComponent: Rectangle {
                        readonly property bool isErr: notes.showErrorStamp
                        rotation: notes.ui.isManga ? (isErr ? -5 : -6) : 0
                        radius: notes.ui.r(12)
                        color: isErr ? notes.ui.cDanger : notes.ui.cSuccess
                        implicitWidth: stampLbl.implicitWidth + 24
                        implicitHeight: stampLbl.implicitHeight + 12
                        Text {
                            id: stampLbl
                            anchors.centerIn: parent
                            text: parent.isErr ? "ERROR" : "SAVED"
                            textFormat: Text.PlainText
                            color: notes.ui.onColor(parent.isErr ? notes.ui.cDanger : notes.ui.cSuccess)
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: notes.ui.fs(13)
                            font.bold: true
                            font.letterSpacing: 1.8
                        }
                    }
                }
            }

            // Bottom action row
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Text {
                    Layout.fillWidth: true
                    text: notes.statusMessage !== "" ? notes.statusMessage : notes.liveFilePreview
                    color: notes.statusMessage === ""
                           ? notes.ui.cTextDim
                           : (notes.statusIsError ? notes.ui.cDanger : notes.ui.cSuccess)
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: notes.ui.fs(11)
                    elide: Text.ElideMiddle
                }

                StudentIosButton_UX {
                    ui: notes.ui
                    primary: false
                    implicitHeight: 36
                    text: "Копировать MD"
                    onClicked: notes.copyFullMarkdown()
                }

                StudentIosButton_UX {
                    ui: notes.ui
                    primary: false
                    implicitHeight: 36
                    text: "Очистить"
                    onClicked: {
                        draftSaveTimer.stop();
                        notes._loadingDraft = true;
                        noteEdit.text = "";
                        topicInput.text = "";
                        notes._loadingDraft = false;
                        StudentService.clearDraft(notes.effectiveSubject);
                        notes.statusMessage = "";
                        notes.showSavedStamp = false;
                        notes.showErrorStamp = false;
                    }
                }

                StudentIosButton_UX {
                    visible: StudentService.lastSavedPath !== "" && notes.lastPushSucceeded
                    ui: notes.ui
                    primary: false
                    implicitHeight: 36
                    icon: "\uf08e"
                    text: "Открыть в Obsidian"
                    onClicked: StudentService.openInObsidian(StudentService.lastSavedPath)
                }

                StudentIosButton_UX {
                    ui: notes.ui
                    implicitHeight: 36
                    enabled: !StudentService.pushBusy
                    icon: "\uf0c7"
                    text: StudentService.pushBusy ? "Сохранение..." : "Push в Obsidian"
                    onClicked: notes.triggerPush()
                }
            }
        }
    }
}
