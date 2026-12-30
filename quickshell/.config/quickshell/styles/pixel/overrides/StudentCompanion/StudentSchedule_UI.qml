pragma ComponentBehavior: Bound

// =========================================================================
// [UI] STUDENT COMPANION — CH.01 Weekly University Schedule (SettingsKit_UI)
// Supports day-by-day tabs (Пн..Вс + Вся неделя), full CRUD (subject, room,
// section/type, start-end, teacher, weekday), and weekly JSON import/edit.
// =========================================================================
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "../../../../services"
import "../../../../components/Settings"

Item {
    id: panel

    required property var ui

    // Active view day: 0..6 (Пн..Вс), -1 = whole week
    property int viewDay: StudentService.currentWeekday
    property bool editing: false
    property bool jsonEditorOpen: false
    property string editingId: ""
    property string errorText: ""
    property int formWeekday: StudentService.currentWeekday
    property string formSubj: ""
    property string formRoom: ""
    property string formType: ""
    property string formStart: "09:30"
    property string formEnd: "11:00"
    property string formTeacher: ""
    property string jsonBuffer: ""

    readonly property var dayShort: ["Пн", "Вт", "Ср", "Чт", "Пт", "Сб", "Вс"]
    readonly property var dayFull: ["Понедельник", "Вторник", "Среда", "Четверг", "Пятница", "Суббота", "Воскресенье"]

    // Single-pass count across all 7 weekdays (instead of 7 scans)
    readonly property var viewDayItems: {
        const counts = [0, 0, 0, 0, 0, 0, 0];
        const list = StudentService.scheduleList || [];
        for (let i = 0; i < list.length; i++) {
            const wd = list[i].weekday;
            if (wd === null || wd === undefined) {
                for (let d = 0; d < 7; d++) counts[d]++;
            } else {
                const idx = Number(wd);
                if (idx >= 0 && idx < 7) counts[idx]++;
            }
        }
        const out = [];
        for (let i = 0; i < 7; i++) {
            out.push({
                value: i,
                label: panel.dayShort[i] + (counts[i] > 0 ? (" · " + counts[i]) : "")
            });
        }
        out.push({ value: -1, label: "Неделя" });
        return out;
    }

    readonly property var formDayItems: [
        { value: 0, label: "Пн" },
        { value: 1, label: "Вт" },
        { value: 2, label: "Ср" },
        { value: 3, label: "Чт" },
        { value: 4, label: "Пт" },
        { value: 5, label: "Сб" },
        { value: 6, label: "Вс" },
        { value: -1, label: "Все" }
    ]

    function _clsStartMin(c) {
        return (c && c._startMin !== undefined) ? c._startMin : StudentService._parseHHMM(c ? c.start : "");
    }
    function _clsEndMin(c) {
        return (c && c._endMin !== undefined) ? c._endMin : StudentService._parseHHMM(c ? c.end : "");
    }

    function _formatGap(gapMin: int): string {
        if (gapMin < 45) return "Перерыв " + gapMin + " мин";
        const h = Math.floor(gapMin / 60);
        const m = gapMin % 60;
        if (h > 0 && m > 0) return "Окно " + h + " ч " + m + " м";
        if (h > 0) return "Окно " + h + " ч";
        return "Окно " + m + " м";
    }

    readonly property var visibleClasses: {
        const list = StudentService.scheduleList || [];
        if (panel.viewDay === -1) return list;
        const out = [];
        for (let i = 0; i < list.length; i++) {
            const c = list[i];
            if (c.weekday === null || c.weekday === undefined || Number(c.weekday) === panel.viewDay) {
                out.push(c);
            }
        }
        out.sort((a, b) => panel._clsStartMin(a) - panel._clsStartMin(b));
        return out;
    }

    readonly property var displayList: {
        const classes = panel.visibleClasses || [];
        const items = [];
        if (panel.viewDay === -1) {
            for (let i = 0; i < classes.length; i++) {
                items.push({ kind: "class", cls: classes[i] });
            }
            return items;
        }
        for (let i = 0; i < classes.length; i++) {
            if (i > 0) {
                const prevEnd = panel._clsEndMin(classes[i - 1]);
                const currStart = panel._clsStartMin(classes[i]);
                if (prevEnd >= 0 && currStart > prevEnd) {
                    const gap = currStart - prevEnd;
                    items.push({
                        kind: "gap",
                        gapMin: gap,
                        isWindow: gap >= 45,
                        label: panel._formatGap(gap)
                    });
                }
            }
            items.push({ kind: "class", cls: classes[i] });
        }
        return items;
    }

    function dayShortLabel(val): string {
        if (val === null || val === undefined || val === -1) return "Каждый день";
        const idx = Number(val);
        return (idx >= 0 && idx < panel.dayShort.length) ? panel.dayShort[idx] : "—";
    }

    function openAddForm(): void {
        panel.jsonEditorOpen = false;
        panel.editingId = "";
        panel.errorText = "";
        panel.formSubj = "";
        panel.formRoom = "";
        panel.formType = "";
        panel.formStart = "09:30";
        panel.formEnd = "11:00";
        panel.formTeacher = "";
        panel.formWeekday = panel.viewDay >= 0 ? panel.viewDay : StudentService.currentWeekday;
        panel.editing = true;
    }

    function openEditForm(item): void {
        panel.jsonEditorOpen = false;
        panel.editingId = item.id || "";
        panel.errorText = "";
        panel.formSubj = item.subject || "";
        panel.formRoom = item.room || "";
        panel.formType = item.type || "";
        panel.formStart = item.start || "";
        panel.formEnd = item.end || "";
        panel.formTeacher = item.teacher || "";
        panel.formWeekday = (item.weekday === null || item.weekday === undefined) ? -1 : Number(item.weekday);
        panel.editing = true;
    }

    function openJsonEditor(): void {
        panel.editing = false;
        panel.errorText = "";
        panel.jsonEditorOpen = !panel.jsonEditorOpen;
        if (panel.jsonEditorOpen) {
            panel.jsonBuffer = StudentService.exportWeeklyJson();
        }
    }

    function applyJsonSchedule(): void {
        const res = StudentService.importWeeklyJson(panel.jsonBuffer);
        if (res && res.ok) {
            panel.errorText = "";
            panel.jsonEditorOpen = false;
            panel.ui.notify("Импортировано пар: " + res.count);
        } else {
            panel.errorText = (res && res.error) ? res.error : "Ошибка импорта JSON.";
        }
    }

    function saveForm(): void {
        let res;
        if (panel.editingId !== "") {
            res = StudentService.updateClass(
                panel.editingId,
                panel.formSubj,
                panel.formRoom,
                panel.formStart,
                panel.formEnd,
                panel.formTeacher,
                panel.formWeekday,
                panel.formType
            );
        } else {
            res = StudentService.addClass(
                panel.formSubj,
                panel.formRoom,
                panel.formStart,
                panel.formEnd,
                panel.formTeacher,
                panel.formWeekday,
                panel.formType
            );
        }
        if (res && res.ok) {
            panel.errorText = "";
            panel.editing = false;
            panel.editingId = "";
            if (panel.formWeekday >= 0 && panel.viewDay !== -1) {
                panel.viewDay = panel.formWeekday;
            }
            panel.ui.notify("Расписание сохранено");
        } else {
            panel.errorText = (res && res.error) ? res.error : "Ошибка сохранения пары.";
        }
    }

    Rectangle {
        visible: panel.ui.isManga
        x: 2; y: 2
        width: parent.width; height: parent.height
        radius: panel.ui.r(20)
        color: panel.ui.hardShadow
    }

    Rectangle {
        anchors.fill: parent
        radius: panel.ui.isManga ? panel.ui.r(20) : panel.ui.r(26)
        color: panel.ui.cardColor
        border.width: panel.ui.isManga ? 1 : panel.ui.cardBorderW
        border.color: panel.ui.isManga ? panel.ui.inkBorder : panel.ui.glass(panel.ui.cText, 0.07)
        clip: true

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 16
            spacing: 12

            // Header Row: Current Day Name + JSON & Add buttons
            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1
                    Text {
                        text: panel.viewDay === -1
                              ? "Вся неделя"
                              : (panel.dayFull[panel.viewDay] + (panel.viewDay === StudentService.currentWeekday ? " · Сегодня" : ""))
                        color: panel.ui.cText
                        font.family: panel.ui.fontUi
                        font.pixelSize: panel.ui.fs(15)
                        font.bold: true
                    }
                    Text {
                        text: panel.visibleClasses.length === 0
                              ? "Пар не запланировано"
                              : ("Занятий: " + panel.visibleClasses.length + " · всего в неделе: " + StudentService.scheduleList.length)
                        color: panel.ui.cTextDim
                        font.family: panel.ui.fontUi
                        font.pixelSize: panel.ui.fs(11)
                    }
                }

                StudentIosButton_UX {
                    ui: panel.ui
                    primary: false
                    implicitHeight: 34
                    icon: "\uf121"
                    text: panel.jsonEditorOpen ? "Закрыть JSON" : "JSON"
                    onClicked: panel.openJsonEditor()
                }

                StudentIosButton_UX {
                    ui: panel.ui
                    primary: !panel.editing
                    implicitHeight: 34
                    text: panel.editing ? "Закрыть форму" : "+ Добавить пару"
                    onClicked: {
                        if (panel.editing) {
                            panel.editing = false;
                            panel.errorText = "";
                        } else {
                            panel.openAddForm();
                        }
                    }
                }
            }

            // Full-width iOS Weekday Selector Bar (zero dots/circles)
            StudentSegmentedBar_UX {
                ui: panel.ui
                Layout.fillWidth: true
                proportionalWidth: true
                trackHeight: 36
                fontSize: panel.ui.fs(12)
                items: panel.viewDayItems
                currentValue: panel.viewDay
                onSelected: (v) => panel.viewDay = Number(v)
            }

            // Weekly JSON Bulk Editor / Importer (lazy Loader: 0 nodes when closed)
            Loader {
                active: panel.jsonEditorOpen
                visible: active
                Layout.fillWidth: true
                Layout.fillHeight: true
                sourceComponent: Rectangle {
                    radius: panel.ui.r(18)
                    color: panel.ui.isManga ? panel.ui.cSurface : panel.ui.glass(panel.ui.cBg, 0.72)
                    border.width: 1
                    border.color: panel.ui.inkBorderActive
                    clip: true

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 14
                        spacing: 10

                        Text {
                            text: "Редактор / импорт расписания JSON ({ \"mon\": [...], \"tue\": [...], ... })"
                            textFormat: Text.PlainText
                            color: panel.ui.accent
                            font.family: panel.ui.fontUi
                            font.pixelSize: panel.ui.fs(12)
                            font.bold: true
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: panel.ui.r(14)
                            color: panel.ui.isManga ? panel.ui.cBg : panel.ui.glass(panel.ui.cBg, 0.85)
                            border.width: 1
                            border.color: panel.ui.inkBorder
                            clip: true

                            Flickable {
                                id: jsonFlick
                                anchors.fill: parent
                                anchors.margins: 10
                                anchors.rightMargin: 2
                                contentWidth: width - 22
                                contentHeight: Math.max(height, jsonEditArea.contentHeight + 16)
                                clip: true
                                pixelAligned: true
                                boundsBehavior: Flickable.StopAtBounds
                                ScrollBar.vertical: SScrollBar { ui: panel.ui }

                                TextEdit {
                                    id: jsonEditArea
                                    width: jsonFlick.width - 24
                                    height: Math.max(jsonFlick.height, contentHeight)
                                    text: panel.jsonBuffer
                                    textFormat: TextEdit.PlainText
                                    onTextChanged: if (text !== panel.jsonBuffer) panel.jsonBuffer = text
                                    color: panel.ui.cText
                                    selectionColor: panel.ui.accent
                                    selectedTextColor: panel.ui.onAccent
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: panel.ui.fs(11)
                                    wrapMode: TextEdit.Wrap
                                    selectByMouse: true
                                }
                            }
                        }

                        Rectangle {
                            visible: panel.errorText !== ""
                            Layout.fillWidth: true
                            implicitHeight: jsonErrTxt.implicitHeight + 12
                            radius: panel.ui.r(12)
                            color: Qt.alpha(panel.ui.cDanger, 0.14)
                            border.width: 1
                            border.color: Qt.alpha(panel.ui.cDanger, 0.50)
                            Text {
                                id: jsonErrTxt
                                anchors.fill: parent
                                anchors.margins: 6
                                text: panel.errorText
                                textFormat: Text.PlainText
                                color: panel.ui.cDanger
                                font.family: panel.ui.fontUi
                                font.pixelSize: panel.ui.fs(11)
                                font.bold: true
                                wrapMode: Text.WordWrap
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8
                            Item { Layout.fillWidth: true }
                            StudentIosButton_UX {
                                ui: panel.ui
                                primary: false
                                implicitHeight: 34
                                text: "Отмена"
                                onClicked: { panel.jsonEditorOpen = false; panel.errorText = ""; }
                            }
                            StudentIosButton_UX {
                                ui: panel.ui
                                implicitHeight: 34
                                text: "Применить JSON"
                                onClicked: panel.applyJsonSchedule()
                            }
                        }
                    }
                }
            }

            // Inline Add / Edit Form Card (lazy Loader: 0 nodes when closed)
            Loader {
                active: panel.editing && !panel.jsonEditorOpen
                visible: active
                Layout.fillWidth: true
                sourceComponent: Rectangle {
                    implicitHeight: formCol.implicitHeight + 24
                    radius: panel.ui.r(18)
                    color: panel.ui.isManga ? panel.ui.cSurface : panel.ui.glass(panel.ui.cBg, 0.65)
                    border.width: 1
                    border.color: panel.ui.inkBorderActive

                    ColumnLayout {
                        id: formCol
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 8

                        Text {
                            text: panel.editingId !== "" ? "Редактирование пары" : "Новая пара"
                            textFormat: Text.PlainText
                            color: panel.ui.accent
                            font.family: panel.ui.fontUi
                            font.pixelSize: panel.ui.fs(12)
                            font.bold: true
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8
                            SettingsKit_UI.SField {
                                ui: panel.ui
                                implicitHeight: 34
                                text: panel.formSubj
                                onTextChanged: if (text !== panel.formSubj) panel.formSubj = text
                                placeholder: "Предмет (напр. CAL1, OOP1)"
                                onAccepted: panel.saveForm()
                            }
                            SettingsKit_UI.SField {
                                ui: panel.ui
                                Layout.fillWidth: false
                                Layout.preferredWidth: 145
                                implicitHeight: 34
                                text: panel.formRoom
                                onTextChanged: if (text !== panel.formRoom) panel.formRoom = text
                                placeholder: "Ауд. (напр. B202)"
                                onAccepted: panel.saveForm()
                            }
                            SettingsKit_UI.SField {
                                ui: panel.ui
                                Layout.fillWidth: false
                                Layout.preferredWidth: 110
                                implicitHeight: 34
                                text: panel.formType
                                onTextChanged: if (text !== panel.formType) panel.formType = text
                                placeholder: "Секция (SEC005)"
                                onAccepted: panel.saveForm()
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8
                            SettingsKit_UI.SField {
                                ui: panel.ui
                                Layout.fillWidth: false
                                Layout.preferredWidth: 82
                                implicitHeight: 34
                                text: panel.formStart
                                onTextChanged: if (text !== panel.formStart) panel.formStart = text
                                placeholder: "13:30"
                            }
                            Text { text: "—"; textFormat: Text.PlainText; color: panel.ui.cTextDim; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 12 }
                            SettingsKit_UI.SField {
                                ui: panel.ui
                                Layout.fillWidth: false
                                Layout.preferredWidth: 82
                                implicitHeight: 34
                                text: panel.formEnd
                                onTextChanged: if (text !== panel.formEnd) panel.formEnd = text
                                placeholder: "15:00"
                            }
                            SettingsKit_UI.SField {
                                ui: panel.ui
                                implicitHeight: 34
                                text: panel.formTeacher
                                onTextChanged: if (text !== panel.formTeacher) panel.formTeacher = text
                                placeholder: "Преподаватель (необязательно)"
                                onAccepted: panel.saveForm()
                            }
                        }

                        StudentSegmentedBar_UX {
                            ui: panel.ui
                            Layout.fillWidth: true
                            proportionalWidth: false
                            trackHeight: 32
                            fontSize: panel.ui.fs(11)
                            items: panel.formDayItems
                            currentValue: panel.formWeekday
                            onSelected: (v) => panel.formWeekday = Number(v)
                        }

                        Rectangle {
                            visible: panel.errorText !== ""
                            Layout.fillWidth: true
                            implicitHeight: errTxt.implicitHeight + 12
                            radius: panel.ui.r(12)
                            color: Qt.alpha(panel.ui.cDanger, 0.14)
                            border.width: 1
                            border.color: Qt.alpha(panel.ui.cDanger, 0.50)
                            Text {
                                id: errTxt
                                anchors.fill: parent
                                anchors.margins: 6
                                text: panel.errorText
                                textFormat: Text.PlainText
                                color: panel.ui.cDanger
                                font.family: panel.ui.fontUi
                                font.pixelSize: panel.ui.fs(11)
                                font.bold: true
                                wrapMode: Text.WordWrap
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8
                            Item { Layout.fillWidth: true }
                            StudentIosButton_UX {
                                ui: panel.ui
                                primary: false
                                implicitHeight: 32
                                text: "Отмена"
                                onClicked: { panel.editing = false; panel.errorText = ""; }
                            }
                            StudentIosButton_UX {
                                ui: panel.ui
                                implicitHeight: 32
                                text: "Сохранить"
                                onClicked: panel.saveForm()
                            }
                        }
                    }
                }
            }

            // Scrollable Class List (scrollbar pushed cleanly right of cards)
            ListView {
                id: classList
                visible: !panel.jsonEditorOpen
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.rightMargin: -10
                clip: true
                reuseItems: true
                pixelAligned: true
                boundsBehavior: Flickable.StopAtBounds
                cacheBuffer: 260
                spacing: 8
                model: panel.displayList
                ScrollBar.vertical: SScrollBar { ui: panel.ui }

                delegate: Item {
                    id: slotWrap
                    required property var modelData
                    readonly property bool isGap: slotWrap.modelData.kind === "gap"
                    readonly property var clsData: slotWrap.isGap ? ({}) : (slotWrap.modelData.cls || ({}))
                    readonly property bool isTodayClass: !slotWrap.isGap && (slotWrap.clsData.weekday === null
                                                         || slotWrap.clsData.weekday === undefined
                                                         || Number(slotWrap.clsData.weekday) === StudentService.currentWeekday)
                    readonly property bool isCurrent: slotWrap.isTodayClass
                                                      && StudentService.statusState === "in_class"
                                                      && StudentService.activeClassId === slotWrap.clsData.id
                    readonly property bool isNext: slotWrap.isTodayClass
                                                   && StudentService.statusState === "upcoming"
                                                   && StudentService.activeClassId === slotWrap.clsData.id
                    readonly property color stateCol: slotWrap.isCurrent ? panel.ui.cSuccess : panel.ui.accent

                    width: ListView.view ? ListView.view.width - 28 : 0
                    height: slotWrap.isGap ? 24 : rowCard.implicitHeight

                    // Subtle break / window divider between classes of the same day
                    RowLayout {
                        visible: slotWrap.isGap
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 10

                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 1
                            color: slotWrap.modelData.isWindow
                                   ? Qt.alpha(panel.ui.accent, panel.ui.isDark ? 0.30 : 0.24)
                                   : panel.ui.glass(panel.ui.cText, 0.10)
                        }

                        Rectangle {
                            radius: panel.ui.r(10)
                            implicitHeight: 20
                            implicitWidth: gapLbl.implicitWidth + 16
                            color: slotWrap.modelData.isWindow
                                   ? Qt.alpha(panel.ui.accent, panel.ui.isDark ? 0.14 : 0.09)
                                   : panel.ui.glass(panel.ui.cText, 0.05)
                            border.width: 1
                            border.color: slotWrap.modelData.isWindow
                                          ? Qt.alpha(panel.ui.accent, 0.32)
                                          : panel.ui.glass(panel.ui.cText, 0.09)
                            Text {
                                id: gapLbl
                                anchors.centerIn: parent
                                text: slotWrap.isGap ? slotWrap.modelData.label : ""
                                color: slotWrap.modelData.isWindow ? panel.ui.accent : panel.ui.cTextDim
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: panel.ui.fs(10)
                                font.bold: Boolean(slotWrap.modelData.isWindow)
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 1
                            color: slotWrap.modelData.isWindow
                                   ? Qt.alpha(panel.ui.accent, panel.ui.isDark ? 0.30 : 0.24)
                                   : panel.ui.glass(panel.ui.cText, 0.10)
                        }
                    }

                    Rectangle {
                        id: rowCard
                        visible: !slotWrap.isGap
                        width: parent.width
                        implicitHeight: rowLay.implicitHeight + 18
                        height: implicitHeight
                        radius: panel.ui.r(18)
                        color: slotWrap.isCurrent
                               ? Qt.alpha(panel.ui.cSuccess, panel.ui.isDark ? 0.13 : 0.09)
                               : (slotWrap.isNext
                                  ? Qt.alpha(panel.ui.accent, panel.ui.isDark ? 0.12 : 0.08)
                                  : (panel.ui.isManga ? panel.ui.cSurface : panel.ui.glass(panel.ui.cBg, 0.55)))
                        border.width: (slotWrap.isCurrent || slotWrap.isNext) ? 1.5 : (panel.ui.isManga ? 1 : 0)
                        border.color: slotWrap.isCurrent
                                      ? Qt.alpha(panel.ui.cSuccess, 0.65)
                                      : (slotWrap.isNext ? Qt.alpha(panel.ui.accent, 0.55) : panel.ui.inkBorder)

                        Behavior on color { enabled: !panel.ui.perfMode && !panel.ui.reduceMotion; ColorAnimation { duration: panel.ui.dur(150) } }

                        Rectangle {
                            visible: slotWrap.isCurrent || slotWrap.isNext
                            anchors.left: parent.left
                            anchors.leftMargin: 4
                            anchors.verticalCenter: parent.verticalCenter
                            width: 3.5
                            height: parent.height * 0.54
                            radius: 2
                            color: slotWrap.stateCol
                        }

                        RowLayout {
                            id: rowLay
                            anchors.fill: parent
                            anchors.leftMargin: (slotWrap.isCurrent || slotWrap.isNext) ? 14 : 12
                            anchors.rightMargin: 12
                            anchors.topMargin: 10
                            anchors.bottomMargin: 10
                            spacing: 12

                            // Day badge when viewing "Неделя"
                            Rectangle {
                                visible: panel.viewDay === -1
                                Layout.preferredWidth: 40
                                Layout.preferredHeight: 42
                                radius: panel.ui.r(12)
                                color: slotWrap.isTodayClass ? Qt.alpha(panel.ui.accent, 0.18) : panel.ui.glass(panel.ui.cText, 0.06)
                                Text {
                                    anchors.centerIn: parent
                                    text: panel.dayShortLabel(slotWrap.clsData.weekday)
                                    color: slotWrap.isTodayClass ? panel.ui.accent : panel.ui.cTextDim
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: panel.ui.fs(11)
                                    font.bold: true
                                }
                            }

                            // Time pill
                            Rectangle {
                                Layout.preferredWidth: 78
                                Layout.preferredHeight: 44
                                radius: panel.ui.r(14)
                                color: slotWrap.isCurrent
                                       ? panel.ui.cSuccess
                                       : (slotWrap.isNext ? Qt.alpha(panel.ui.accent, 0.18) : panel.ui.glass(panel.ui.cText, 0.06))
                                ColumnLayout {
                                    anchors.centerIn: parent
                                    spacing: 0
                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: slotWrap.clsData.start || ""
                                        color: slotWrap.isCurrent ? panel.ui.onColor(panel.ui.cSuccess) : (slotWrap.isNext ? panel.ui.accent : panel.ui.cText)
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: panel.ui.fs(12)
                                        font.bold: true
                                    }
                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: slotWrap.clsData.end || ""
                                        color: slotWrap.isCurrent ? Qt.alpha(panel.ui.onColor(panel.ui.cSuccess), 0.85) : panel.ui.cTextDim
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: panel.ui.fs(10)
                                    }
                                }
                            }

                            // Subject + Section badge + Room & Teacher
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 3

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 8
                                    Text {
                                        text: slotWrap.clsData.subject || ""
                                        color: panel.ui.cText
                                        font.family: panel.ui.fontUi
                                        font.pixelSize: panel.ui.fs(14)
                                        font.bold: true
                                        elide: Text.ElideRight
                                    }
                                    Rectangle {
                                        visible: (slotWrap.clsData.type || "") !== ""
                                        radius: panel.ui.r(8)
                                        color: panel.ui.glass(panel.ui.cText, 0.08)
                                        implicitWidth: secLbl.implicitWidth + 12
                                        implicitHeight: 20
                                        Text {
                                            id: secLbl
                                            anchors.centerIn: parent
                                            text: slotWrap.clsData.type || ""
                                            color: panel.ui.cTextDim
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: panel.ui.fs(10)
                                            font.bold: true
                                        }
                                    }
                                    Rectangle {
                                        visible: slotWrap.isCurrent || slotWrap.isNext
                                        radius: panel.ui.r(9)
                                        color: slotWrap.isCurrent ? panel.ui.cSuccess : Qt.alpha(panel.ui.accent, 0.18)
                                        implicitWidth: tagTxt.implicitWidth + 12
                                        implicitHeight: 20
                                        Text {
                                            id: tagTxt
                                            anchors.centerIn: parent
                                            text: slotWrap.isCurrent ? "Сейчас" : "Далее"
                                            color: slotWrap.isCurrent ? panel.ui.onColor(panel.ui.cSuccess) : panel.ui.accent
                                            font.family: panel.ui.fontUi
                                            font.pixelSize: panel.ui.fs(10)
                                            font.bold: true
                                        }
                                    }
                                    Item { Layout.fillWidth: true }
                                }

                                Text {
                                    text: {
                                        const parts = ["Ауд. " + (slotWrap.clsData.room || "—")];
                                        if (slotWrap.clsData.teacher) parts.push(slotWrap.clsData.teacher);
                                        return parts.join(" · ");
                                    }
                                    color: panel.ui.cTextDim
                                    font.family: panel.ui.fontUi
                                    font.pixelSize: panel.ui.fs(12)
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                            }

                            // Quick Notes button (iOS spring press)
                            Rectangle {
                                implicitWidth: 34
                                implicitHeight: 34
                                radius: panel.ui.r(12)
                                color: noteM.containsMouse ? panel.ui.glass(panel.ui.accent, 0.22) : panel.ui.glass(panel.ui.cText, 0.06)
                                scale: noteM.pressed ? 0.88 : (noteM.containsMouse ? 1.07 : 1.0)
                                Behavior on scale {
                                    enabled: !panel.ui.reduceMotion
                                    NumberAnimation {
                                        duration: noteM.pressed ? 90 : 210
                                        easing.type: noteM.pressed ? Easing.OutQuad : Easing.OutBack
                                        easing.overshoot: 1.25
                                    }
                                }
                                Behavior on color { ColorAnimation { duration: 120 } }
                                Text {
                                    anchors.centerIn: parent
                                    text: "\uf249"
                                    color: noteM.containsMouse ? panel.ui.accent : panel.ui.cText
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 12
                                }
                                MouseArea {
                                    id: noteM
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: panel.ui.openNotesForClass(slotWrap.clsData.subject || "", slotWrap.clsData.id || "")
                                }
                            }

                            // Edit button (iOS spring press)
                            Rectangle {
                                implicitWidth: 34
                                implicitHeight: 34
                                radius: panel.ui.r(12)
                                color: editM.containsMouse ? panel.ui.glass(panel.ui.accent, 0.22) : panel.ui.glass(panel.ui.cText, 0.06)
                                scale: editM.pressed ? 0.88 : (editM.containsMouse ? 1.07 : 1.0)
                                Behavior on scale {
                                    enabled: !panel.ui.reduceMotion
                                    NumberAnimation {
                                        duration: editM.pressed ? 90 : 210
                                        easing.type: editM.pressed ? Easing.OutQuad : Easing.OutBack
                                        easing.overshoot: 1.25
                                    }
                                }
                                Behavior on color { ColorAnimation { duration: 120 } }
                                Text {
                                    anchors.centerIn: parent
                                    text: "\uf044"
                                    color: editM.containsMouse ? panel.ui.accent : panel.ui.cText
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 12
                                }
                                MouseArea {
                                    id: editM
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: panel.openEditForm(slotWrap.clsData)
                                }
                            }

                            // Delete button (iOS spring press)
                            Rectangle {
                                implicitWidth: 34
                                implicitHeight: 34
                                radius: panel.ui.r(12)
                                color: delM.containsMouse ? Qt.alpha(panel.ui.cDanger, 0.22) : panel.ui.glass(panel.ui.cText, 0.06)
                                scale: delM.pressed ? 0.88 : (delM.containsMouse ? 1.07 : 1.0)
                                Behavior on scale {
                                    enabled: !panel.ui.reduceMotion
                                    NumberAnimation {
                                        duration: delM.pressed ? 90 : 210
                                        easing.type: delM.pressed ? Easing.OutQuad : Easing.OutBack
                                        easing.overshoot: 1.25
                                    }
                                }
                                Behavior on color { ColorAnimation { duration: 120 } }
                                Text {
                                    anchors.centerIn: parent
                                    text: "×"
                                    color: delM.containsMouse ? panel.ui.cDanger : panel.ui.cTextDim
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 14
                                    font.bold: true
                                }
                                MouseArea {
                                    id: delM
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        StudentService.deleteClass(slotWrap.clsData.id);
                                        panel.ui.notify("Пара удалена");
                                    }
                                }
                            }
                        }
                    }
                }

                // Empty day state
                ColumnLayout {
                    visible: panel.visibleClasses.length === 0
                    anchors.centerIn: parent
                    spacing: 10
                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: panel.viewDay >= 0 ? (panel.dayFull[panel.viewDay] + " — пар нет") : "Расписание пусто"
                        color: panel.ui.cTextDim
                        font.family: panel.ui.fontUi
                        font.pixelSize: panel.ui.fs(14)
                        font.bold: true
                    }
                    StudentIosButton_UX {
                        Layout.alignment: Qt.AlignHCenter
                        ui: panel.ui
                        primary: false
                        implicitHeight: 34
                        text: "+ Добавить пару"
                        onClicked: panel.openAddForm()
                    }
                }
            }
        }
    }
}
