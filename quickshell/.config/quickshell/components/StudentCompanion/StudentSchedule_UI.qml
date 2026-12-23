// =========================================================================
// [UI] STUDENT COMPANION — CH.01 Weekly University Schedule (SettingsKit_UI)
// Supports day-by-day tabs (Пн..Вс + Вся неделя), full CRUD (subject, room,
// section/type, start-end, teacher, weekday), and weekly JSON import/edit.
// =========================================================================
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "../../services"
import "../Settings"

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

    readonly property var dayShort: ["Пн", "Вт", "Ср", "Чт", "Пт", "Сб", "Вс"]
    readonly property var dayFull: ["Понедельник", "Вторник", "Среда", "Четверг", "Пятница", "Суббота", "Воскресенье"]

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
        return out;
    }

    function dayShortLabel(val) {
        if (val === null || val === undefined || val === -1) return "Каждый день";
        const idx = Number(val);
        return (idx >= 0 && idx < panel.dayShort.length) ? panel.dayShort[idx] : "—";
    }

    function countForWeekday(idx) {
        const list = StudentService.scheduleList || [];
        let n = 0;
        for (let i = 0; i < list.length; i++) {
            const c = list[i];
            if (c.weekday === null || c.weekday === undefined || Number(c.weekday) === idx) n++;
        }
        return n;
    }

    function openAddForm() {
        panel.jsonEditorOpen = false;
        panel.editing = true;
        panel.editingId = "";
        panel.errorText = "";
        subjInput.text = "";
        roomInput.text = "";
        typeInput.text = "";
        startInput.text = "09:30";
        endInput.text = "11:00";
        teacherInput.text = "";
        panel.formWeekday = panel.viewDay >= 0 ? panel.viewDay : StudentService.currentWeekday;
    }

    function openEditForm(item) {
        panel.jsonEditorOpen = false;
        panel.editing = true;
        panel.editingId = item.id || "";
        panel.errorText = "";
        subjInput.text = item.subject || "";
        roomInput.text = item.room || "";
        typeInput.text = item.type || "";
        startInput.text = item.start || "";
        endInput.text = item.end || "";
        teacherInput.text = item.teacher || "";
        panel.formWeekday = (item.weekday === null || item.weekday === undefined) ? -1 : Number(item.weekday);
    }

    function openJsonEditor() {
        panel.editing = false;
        panel.errorText = "";
        panel.jsonEditorOpen = !panel.jsonEditorOpen;
        if (panel.jsonEditorOpen) {
            jsonEditArea.text = StudentService.exportWeeklyJson();
        }
    }

    function applyJsonSchedule() {
        const res = StudentService.importWeeklyJson(jsonEditArea.text);
        if (res && res.ok) {
            panel.errorText = "";
            panel.jsonEditorOpen = false;
            panel.ui.notify("Импортировано пар: " + res.count);
        } else {
            panel.errorText = (res && res.error) ? res.error : "Ошибка импорта JSON.";
        }
    }

    function saveForm() {
        let res;
        if (panel.editingId !== "") {
            res = StudentService.updateClass(
                panel.editingId,
                subjInput.text,
                roomInput.text,
                startInput.text,
                endInput.text,
                teacherInput.text,
                panel.formWeekday,
                typeInput.text
            );
        } else {
            res = StudentService.addClass(
                subjInput.text,
                roomInput.text,
                startInput.text,
                endInput.text,
                teacherInput.text,
                panel.formWeekday,
                typeInput.text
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

                SettingsKit_UI.SButton {
                    ui: panel.ui
                    primary: false
                    implicitHeight: 34
                    icon: "\uf121"
                    text: panel.jsonEditorOpen ? "Закрыть JSON" : "JSON"
                    onClicked: panel.openJsonEditor()
                }

                SettingsKit_UI.SButton {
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

            // Weekday Selector Strip (Пн..Вс + Неделя)
            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Repeater {
                    model: 7
                    delegate: SettingsKit_UI.SChip {
                        id: dayTab
                        required property int index
                        readonly property int cnt: panel.countForWeekday(dayTab.index)
                        readonly property bool isToday: StudentService.currentWeekday === dayTab.index
                        ui: panel.ui
                        Layout.fillWidth: true
                        implicitHeight: 32
                        text: panel.dayShort[dayTab.index] + (dayTab.cnt > 0 ? (" · " + dayTab.cnt) : "")
                        dotColor: dayTab.isToday ? (panel.viewDay === dayTab.index ? panel.ui.onAccent : panel.ui.cSuccess) : "transparent"
                        selected: panel.viewDay === dayTab.index
                        onClicked: panel.viewDay = dayTab.index
                    }
                }

                SettingsKit_UI.SChip {
                    ui: panel.ui
                    implicitHeight: 32
                    text: "Неделя"
                    selected: panel.viewDay === -1
                    onClicked: panel.viewDay = -1
                }
            }

            // Weekly JSON Bulk Editor / Importer
            Rectangle {
                visible: panel.jsonEditorOpen
                Layout.fillWidth: true
                Layout.fillHeight: true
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
                            ScrollBar.vertical: SScrollBar { ui: panel.ui }

                            TextEdit {
                                id: jsonEditArea
                                width: jsonFlick.width - 24
                                height: Math.max(jsonFlick.height, contentHeight)
                                color: panel.ui.cText
                                selectionColor: panel.ui.accent
                                selectedTextColor: panel.ui.onAccent
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: panel.ui.fs(11)
                                wrapMode: TextEdit.WrapAnywhere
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
                        SettingsKit_UI.SButton {
                            ui: panel.ui
                            primary: false
                            implicitHeight: 34
                            text: "Отмена"
                            onClicked: { panel.jsonEditorOpen = false; panel.errorText = ""; }
                        }
                        SettingsKit_UI.SButton {
                            ui: panel.ui
                            implicitHeight: 34
                            text: "Применить JSON"
                            onClicked: panel.applyJsonSchedule()
                        }
                    }
                }
            }

            // Inline Add / Edit Form Card
            Rectangle {
                visible: panel.editing && !panel.jsonEditorOpen
                Layout.fillWidth: true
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
                        color: panel.ui.accent
                        font.family: panel.ui.fontUi
                        font.pixelSize: panel.ui.fs(12)
                        font.bold: true
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        SettingsKit_UI.SField {
                            id: subjInput
                            ui: panel.ui
                            implicitHeight: 34
                            placeholder: "Предмет (напр. CAL1, OOP1)"
                            onAccepted: panel.saveForm()
                        }
                        SettingsKit_UI.SField {
                            id: roomInput
                            ui: panel.ui
                            Layout.fillWidth: false
                            Layout.preferredWidth: 145
                            implicitHeight: 34
                            placeholder: "Ауд. (напр. B202)"
                            onAccepted: panel.saveForm()
                        }
                        SettingsKit_UI.SField {
                            id: typeInput
                            ui: panel.ui
                            Layout.fillWidth: false
                            Layout.preferredWidth: 110
                            implicitHeight: 34
                            placeholder: "Секция (SEC005)"
                            onAccepted: panel.saveForm()
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        SettingsKit_UI.SField {
                            id: startInput
                            ui: panel.ui
                            Layout.fillWidth: false
                            Layout.preferredWidth: 82
                            implicitHeight: 34
                            placeholder: "13:30"
                        }
                        Text { text: "—"; color: panel.ui.cTextDim; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 12 }
                        SettingsKit_UI.SField {
                            id: endInput
                            ui: panel.ui
                            Layout.fillWidth: false
                            Layout.preferredWidth: 82
                            implicitHeight: 34
                            placeholder: "15:00"
                        }
                        SettingsKit_UI.SField {
                            id: teacherInput
                            ui: panel.ui
                            implicitHeight: 34
                            placeholder: "Преподаватель (необязательно)"
                            onAccepted: panel.saveForm()
                        }
                    }

                    // Weekday picker for form
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 5
                        Repeater {
                            model: ["Пн", "Вт", "Ср", "Чт", "Пт", "Сб", "Вс"]
                            delegate: SettingsKit_UI.SChip {
                                id: wdPick
                                required property string modelData
                                required property int index
                                ui: panel.ui
                                Layout.fillWidth: true
                                implicitHeight: 28
                                text: wdPick.modelData
                                selected: panel.formWeekday === wdPick.index
                                onClicked: panel.formWeekday = wdPick.index
                            }
                        }
                        SettingsKit_UI.SChip {
                            ui: panel.ui
                            implicitHeight: 28
                            text: "Все"
                            selected: panel.formWeekday === -1
                            onClicked: panel.formWeekday = -1
                        }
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
                        SettingsKit_UI.SButton {
                            ui: panel.ui
                            primary: false
                            implicitHeight: 32
                            text: "Отмена"
                            onClicked: { panel.editing = false; panel.errorText = ""; }
                        }
                        SettingsKit_UI.SButton {
                            ui: panel.ui
                            implicitHeight: 32
                            text: "Сохранить"
                            onClicked: panel.saveForm()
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
                spacing: 8
                model: panel.visibleClasses
                ScrollBar.vertical: SScrollBar { ui: panel.ui }

                delegate: Rectangle {
                    id: rowCard
                    required property var modelData
                    readonly property bool isTodayClass: rowCard.modelData.weekday === null
                                                         || rowCard.modelData.weekday === undefined
                                                         || Number(rowCard.modelData.weekday) === StudentService.currentWeekday
                    readonly property bool isCurrent: rowCard.isTodayClass
                                                      && StudentService.statusState === "in_class"
                                                      && StudentService.activeClassId === rowCard.modelData.id
                    readonly property bool isNext: rowCard.isTodayClass
                                                   && StudentService.statusState === "upcoming"
                                                   && StudentService.activeClassId === rowCard.modelData.id
                    readonly property color stateCol: rowCard.isCurrent ? panel.ui.cSuccess : panel.ui.accent

                    width: classList.width - 28
                    implicitHeight: rowLay.implicitHeight + 18
                    radius: panel.ui.r(18)
                    color: rowCard.isCurrent
                           ? Qt.alpha(panel.ui.cSuccess, panel.ui.isDark ? 0.13 : 0.09)
                           : (rowCard.isNext
                              ? Qt.alpha(panel.ui.accent, panel.ui.isDark ? 0.12 : 0.08)
                              : (panel.ui.isManga ? panel.ui.cSurface : panel.ui.glass(panel.ui.cBg, 0.55)))
                    border.width: (rowCard.isCurrent || rowCard.isNext) ? 1.5 : (panel.ui.isManga ? 1 : 0)
                    border.color: rowCard.isCurrent
                                  ? Qt.alpha(panel.ui.cSuccess, 0.65)
                                  : (rowCard.isNext ? Qt.alpha(panel.ui.accent, 0.55) : panel.ui.inkBorder)
                    clip: true

                    Behavior on color { ColorAnimation { duration: panel.ui.dur(150) } }

                    Rectangle {
                        visible: rowCard.isCurrent || rowCard.isNext
                        anchors.left: parent.left
                        anchors.leftMargin: 4
                        anchors.verticalCenter: parent.verticalCenter
                        width: 3.5
                        height: parent.height * 0.54
                        radius: 2
                        color: rowCard.stateCol
                    }

                    RowLayout {
                        id: rowLay
                        anchors.fill: parent
                        anchors.leftMargin: (rowCard.isCurrent || rowCard.isNext) ? 14 : 12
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
                            color: rowCard.isTodayClass ? Qt.alpha(panel.ui.accent, 0.18) : panel.ui.glass(panel.ui.cText, 0.06)
                            Text {
                                anchors.centerIn: parent
                                text: panel.dayShortLabel(rowCard.modelData.weekday)
                                color: rowCard.isTodayClass ? panel.ui.accent : panel.ui.cTextDim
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
                            color: rowCard.isCurrent
                                   ? panel.ui.cSuccess
                                   : (rowCard.isNext ? Qt.alpha(panel.ui.accent, 0.18) : panel.ui.glass(panel.ui.cText, 0.06))
                            ColumnLayout {
                                anchors.centerIn: parent
                                spacing: 0
                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: rowCard.modelData.start || ""
                                    color: rowCard.isCurrent ? panel.ui.onColor(panel.ui.cSuccess) : (rowCard.isNext ? panel.ui.accent : panel.ui.cText)
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: panel.ui.fs(12)
                                    font.bold: true
                                }
                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: rowCard.modelData.end || ""
                                    color: rowCard.isCurrent ? Qt.alpha(panel.ui.onColor(panel.ui.cSuccess), 0.85) : panel.ui.cTextDim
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
                                    text: rowCard.modelData.subject || ""
                                    color: panel.ui.cText
                                    font.family: panel.ui.fontUi
                                    font.pixelSize: panel.ui.fs(14)
                                    font.bold: true
                                    elide: Text.ElideRight
                                }
                                Rectangle {
                                    visible: (rowCard.modelData.type || "") !== ""
                                    radius: panel.ui.r(8)
                                    color: panel.ui.glass(panel.ui.cText, 0.08)
                                    implicitWidth: secLbl.implicitWidth + 12
                                    implicitHeight: 20
                                    Text {
                                        id: secLbl
                                        anchors.centerIn: parent
                                        text: rowCard.modelData.type || ""
                                        color: panel.ui.cTextDim
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: panel.ui.fs(10)
                                        font.bold: true
                                    }
                                }
                                Rectangle {
                                    visible: rowCard.isCurrent || rowCard.isNext
                                    radius: panel.ui.r(9)
                                    color: rowCard.isCurrent ? panel.ui.cSuccess : Qt.alpha(panel.ui.accent, 0.18)
                                    implicitWidth: tagTxt.implicitWidth + 12
                                    implicitHeight: 20
                                    Text {
                                        id: tagTxt
                                        anchors.centerIn: parent
                                        text: rowCard.isCurrent ? "Сейчас" : "Далее"
                                        color: rowCard.isCurrent ? panel.ui.onColor(panel.ui.cSuccess) : panel.ui.accent
                                        font.family: panel.ui.fontUi
                                        font.pixelSize: panel.ui.fs(10)
                                        font.bold: true
                                    }
                                }
                                Item { Layout.fillWidth: true }
                            }

                            Text {
                                text: {
                                    const parts = ["Ауд. " + (rowCard.modelData.room || "—")];
                                    if (rowCard.modelData.teacher) parts.push(rowCard.modelData.teacher);
                                    return parts.join(" · ");
                                }
                                color: panel.ui.cTextDim
                                font.family: panel.ui.fontUi
                                font.pixelSize: panel.ui.fs(12)
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                        }

                        // Edit button
                        Rectangle {
                            implicitWidth: 34
                            implicitHeight: 34
                            radius: panel.ui.r(12)
                            color: editM.containsMouse ? panel.ui.glass(panel.ui.accent, 0.22) : panel.ui.glass(panel.ui.cText, 0.06)
                            Behavior on color { ColorAnimation { duration: panel.ui.dur(120) } }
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
                                onClicked: panel.openEditForm(rowCard.modelData)
                            }
                        }

                        // Delete button
                        Rectangle {
                            implicitWidth: 34
                            implicitHeight: 34
                            radius: panel.ui.r(12)
                            color: delM.containsMouse ? Qt.alpha(panel.ui.cDanger, 0.22) : panel.ui.glass(panel.ui.cText, 0.06)
                            Behavior on color { ColorAnimation { duration: panel.ui.dur(120) } }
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
                                    StudentService.deleteClass(rowCard.modelData.id);
                                    panel.ui.notify("Пара удалена");
                                }
                            }
                        }
                    }
                }

                // Empty day state
                ColumnLayout {
                    visible: classList.count === 0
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
                    SettingsKit_UI.SButton {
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
