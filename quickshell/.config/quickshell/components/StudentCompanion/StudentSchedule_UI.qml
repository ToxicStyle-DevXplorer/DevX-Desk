// =========================================================================
// [UI] STUDENT COMPANION — CH.01 Schedule CRUD (Pure QtQuick Monochrome)
// =========================================================================
import QtQuick
import QtQuick.Layouts
import "../../theme"
import "../../services"

Rectangle {
    id: panel

    readonly property color bgBase: "#0E0E0F"
    readonly property color bgInk: "#050505"
    readonly property color bgCard: "#121214"
    readonly property color bgElevated: "#18181B"
    readonly property color paperWhite: "#F2F2F0"
    readonly property color borderDefault: "#F2F2F0"
    readonly property color borderActive: "#FFFFFF"
    readonly property color borderMuted: "#3A3A3E"
    readonly property color textPrimary: "#F2F2F0"
    readonly property color textSecondary: "#A3A3A8"
    readonly property color matrixOff: "#232326"

    property bool editing: false
    property string editingId: ""
    property string errorText: ""
    property int selectedWeekday: -1 // -1 = every day, 0..6 = Mon..Sun

    readonly property var weekdayShortList: ["ВСЕ", "ПН", "ВТ", "СР", "ЧТ", "ПТ", "СБ", "ВС"]

    color: panel.bgCard
    radius: 0
    border.width: 2
    border.color: panel.borderDefault
    clip: true

    function weekdayText(val) {
        if (val === null || val === undefined || val === -1) return "КАЖДЫЙ ДЕНЬ";
        const idx = Number(val) + 1;
        return (idx >= 1 && idx < panel.weekdayShortList.length) ? panel.weekdayShortList[idx] : "КАЖДЫЙ ДЕНЬ";
    }

    function openAddForm() {
        panel.editing = true;
        panel.editingId = "";
        panel.errorText = "";
        subjInput.text = "";
        roomInput.text = "";
        startInput.text = "16:00";
        endInput.text = "17:30";
        teacherInput.text = "";
        panel.selectedWeekday = -1;
        subjInput.forceActiveFocus();
    }

    function openEditForm(item) {
        panel.editing = true;
        panel.editingId = item.id || "";
        panel.errorText = "";
        subjInput.text = item.subject || "";
        roomInput.text = item.room || "";
        startInput.text = item.start || "";
        endInput.text = item.end || "";
        teacherInput.text = item.teacher || "";
        panel.selectedWeekday = (item.weekday === null || item.weekday === undefined) ? -1 : Number(item.weekday);
        subjInput.forceActiveFocus();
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
                panel.selectedWeekday
            );
        } else {
            res = StudentService.addClass(
                subjInput.text,
                roomInput.text,
                startInput.text,
                endInput.text,
                teacherInput.text,
                panel.selectedWeekday
            );
        }
        if (res && res.ok) {
            panel.errorText = "";
            panel.editing = false;
            panel.editingId = "";
        } else {
            panel.errorText = (res && res.error) ? res.error : "Ошибка сохранения пары.";
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 10
        spacing: 8

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Text {
                text: "SCHEDULE // LIST"
                color: panel.textPrimary
                font.family: Theme.fontDisplay
                font.pixelSize: 12
                font.bold: true
                font.letterSpacing: 1.0
                Layout.fillWidth: true
            }

            Rectangle {
                id: addBtn
                radius: 0
                implicitWidth: addLbl.implicitWidth + 20
                implicitHeight: 26
                color: panel.editing
                       ? (addMouse.containsMouse ? panel.paperWhite : panel.bgBase)
                       : (addMouse.containsMouse ? panel.bgBase : panel.paperWhite)
                border.width: 2
                border.color: panel.borderDefault
                Behavior on color { ColorAnimation { duration: 70 } }

                Text {
                    id: addLbl
                    anchors.centerIn: parent
                    text: panel.editing ? "ЗАКРЫТЬ ФОРМУ" : "+ ДОБАВИТЬ ПАРУ"
                    color: panel.editing
                           ? (addMouse.containsMouse ? panel.bgBase : panel.textPrimary)
                           : (addMouse.containsMouse ? panel.textPrimary : panel.bgBase)
                    font.family: Theme.fontMono
                    font.pixelSize: 10
                    font.bold: true
                    font.letterSpacing: 0.7
                }

                MouseArea {
                    id: addMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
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
        }

        // Inline Add / Edit Form
        Rectangle {
            visible: panel.editing
            Layout.fillWidth: true
            implicitHeight: formCol.implicitHeight + 16
            color: panel.bgElevated
            border.width: 2
            border.color: panel.borderActive
            radius: 0

            ColumnLayout {
                id: formCol
                anchors.fill: parent
                anchors.margins: 8
                spacing: 6

                Text {
                    text: panel.editingId !== "" ? "EDIT // ПАРА" : "NEW // ПАРА"
                    color: panel.textPrimary
                    font.family: Theme.fontMono
                    font.pixelSize: 10
                    font.bold: true
                    font.letterSpacing: 1.0
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 28
                        color: panel.bgBase
                        border.width: subjInput.activeFocus ? 2 : 1
                        border.color: subjInput.activeFocus ? panel.borderActive : panel.borderMuted
                        radius: 0
                        TextInput {
                            id: subjInput
                            anchors.fill: parent
                            anchors.leftMargin: 7
                            anchors.rightMargin: 7
                            verticalAlignment: TextInput.AlignVCenter
                            color: panel.textPrimary
                            selectionColor: panel.paperWhite
                            selectedTextColor: panel.bgBase
                            font.family: Theme.fontMono
                            font.pixelSize: 11
                            clip: true
                            Keys.onReturnPressed: panel.saveForm()
                            Keys.onEnterPressed: panel.saveForm()
                        }
                        Text {
                            visible: subjInput.text.length === 0
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            anchors.leftMargin: 7
                            text: "Предмет"
                            color: panel.textSecondary
                            font.family: Theme.fontMono
                            font.pixelSize: 11
                        }
                    }

                    Rectangle {
                        Layout.preferredWidth: 116
                        implicitHeight: 28
                        color: panel.bgBase
                        border.width: roomInput.activeFocus ? 2 : 1
                        border.color: roomInput.activeFocus ? panel.borderActive : panel.borderMuted
                        radius: 0
                        TextInput {
                            id: roomInput
                            anchors.fill: parent
                            anchors.leftMargin: 7
                            anchors.rightMargin: 7
                            verticalAlignment: TextInput.AlignVCenter
                            color: panel.textPrimary
                            selectionColor: panel.paperWhite
                            selectedTextColor: panel.bgBase
                            font.family: Theme.fontMono
                            font.pixelSize: 11
                            clip: true
                            Keys.onReturnPressed: panel.saveForm()
                        }
                        Text {
                            visible: roomInput.text.length === 0
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            anchors.leftMargin: 7
                            text: "Ауд. / каб."
                            color: panel.textSecondary
                            font.family: Theme.fontMono
                            font.pixelSize: 11
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Rectangle {
                        Layout.preferredWidth: 72
                        implicitHeight: 28
                        color: panel.bgBase
                        border.width: startInput.activeFocus ? 2 : 1
                        border.color: startInput.activeFocus ? panel.borderActive : panel.borderMuted
                        radius: 0
                        TextInput {
                            id: startInput
                            anchors.fill: parent
                            horizontalAlignment: TextInput.AlignHCenter
                            verticalAlignment: TextInput.AlignVCenter
                            color: panel.textPrimary
                            selectionColor: panel.paperWhite
                            selectedTextColor: panel.bgBase
                            font.family: Theme.fontMono
                            font.pixelSize: 11
                            maximumLength: 5
                        }
                    }

                    Text { text: "—"; color: panel.textSecondary; font.family: Theme.fontMono; font.pixelSize: 12 }

                    Rectangle {
                        Layout.preferredWidth: 72
                        implicitHeight: 28
                        color: panel.bgBase
                        border.width: endInput.activeFocus ? 2 : 1
                        border.color: endInput.activeFocus ? panel.borderActive : panel.borderMuted
                        radius: 0
                        TextInput {
                            id: endInput
                            anchors.fill: parent
                            horizontalAlignment: TextInput.AlignHCenter
                            verticalAlignment: TextInput.AlignVCenter
                            color: panel.textPrimary
                            selectionColor: panel.paperWhite
                            selectedTextColor: panel.bgBase
                            font.family: Theme.fontMono
                            font.pixelSize: 11
                            maximumLength: 5
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 28
                        color: panel.bgBase
                        border.width: teacherInput.activeFocus ? 2 : 1
                        border.color: teacherInput.activeFocus ? panel.borderActive : panel.borderMuted
                        radius: 0
                        TextInput {
                            id: teacherInput
                            anchors.fill: parent
                            anchors.leftMargin: 7
                            anchors.rightMargin: 7
                            verticalAlignment: TextInput.AlignVCenter
                            color: panel.textPrimary
                            selectionColor: panel.paperWhite
                            selectedTextColor: panel.bgBase
                            font.family: Theme.fontMono
                            font.pixelSize: 11
                            clip: true
                        }
                        Text {
                            visible: teacherInput.text.length === 0
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            anchors.leftMargin: 7
                            text: "Преподаватель (необяз.)"
                            color: panel.textSecondary
                            font.family: Theme.fontMono
                            font.pixelSize: 10
                        }
                    }
                }

                // Weekday flat chip selector (-1..6)
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 4

                    Repeater {
                        model: panel.weekdayShortList
                        delegate: Rectangle {
                            id: wdChip
                            required property string modelData
                            required property int index
                            readonly property int wdValue: wdChip.index - 1
                            readonly property bool selected: panel.selectedWeekday === wdChip.wdValue
                            Layout.fillWidth: true
                            implicitHeight: 22
                            radius: 0
                            color: wdChip.selected ? panel.paperWhite : (wdMouse.containsMouse ? panel.bgCard : panel.bgBase)
                            border.width: wdChip.selected ? 2 : 1
                            border.color: wdChip.selected ? panel.borderActive : panel.borderMuted

                            Text {
                                anchors.centerIn: parent
                                text: wdChip.modelData
                                color: wdChip.selected ? panel.bgBase : panel.textSecondary
                                font.family: Theme.fontMono
                                font.pixelSize: 9
                                font.bold: wdChip.selected
                            }
                            MouseArea {
                                id: wdMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: panel.selectedWeekday = wdChip.wdValue
                            }
                        }
                    }
                }

                Rectangle {
                    visible: panel.errorText !== ""
                    Layout.fillWidth: true
                    implicitHeight: errTxt.implicitHeight + 8
                    color: panel.bgInk
                    border.width: 1
                    border.color: panel.borderActive
                    radius: 0

                    Text {
                        id: errTxt
                        anchors.fill: parent
                        anchors.margins: 4
                        text: "[ERR] " + panel.errorText
                        color: panel.textPrimary
                        font.family: Theme.fontMono
                        font.pixelSize: 10
                        wrapMode: Text.WordWrap
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    Item { Layout.fillWidth: true }

                    Rectangle {
                        implicitWidth: 82
                        implicitHeight: 26
                        radius: 0
                        color: cancelMouse.containsMouse ? panel.paperWhite : panel.bgBase
                        border.width: 1
                        border.color: panel.borderMuted
                        Behavior on color { ColorAnimation { duration: 70 } }
                        Text {
                            anchors.centerIn: parent
                            text: "ОТМЕНА"
                            color: cancelMouse.containsMouse ? panel.bgBase : panel.textSecondary
                            font.family: Theme.fontMono
                            font.pixelSize: 10
                            font.bold: true
                        }
                        MouseArea {
                            id: cancelMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                panel.editing = false;
                                panel.errorText = "";
                            }
                        }
                    }

                    Rectangle {
                        implicitWidth: 104
                        implicitHeight: 26
                        radius: 0
                        color: saveMouse.containsMouse ? panel.bgBase : panel.paperWhite
                        border.width: 2
                        border.color: panel.borderActive
                        Behavior on color { ColorAnimation { duration: 70 } }
                        Text {
                            anchors.centerIn: parent
                            text: "СОХРАНИТЬ"
                            color: saveMouse.containsMouse ? panel.textPrimary : panel.bgBase
                            font.family: Theme.fontMono
                            font.pixelSize: 10
                            font.bold: true
                        }
                        MouseArea {
                            id: saveMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: panel.saveForm()
                        }
                    }
                }
            }
        }

        // Scrollable class list
        ListView {
            id: classList
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: 7
            model: StudentService.scheduleList

            delegate: Rectangle {
                id: rowCard
                required property var modelData
                readonly property bool isCurrent: StudentService.statusState === "in_class"
                                                  && StudentService.activeClassId === rowCard.modelData.id
                readonly property bool isNext: StudentService.statusState === "upcoming"
                                               && StudentService.activeClassId === rowCard.modelData.id

                width: classList.width
                implicitHeight: rowLay.implicitHeight + 14
                radius: 0
                color: rowCard.isCurrent ? panel.bgElevated : panel.bgBase
                border.width: rowCard.isCurrent ? 2 : 1
                border.color: rowCard.isCurrent ? panel.borderActive : (rowCard.isNext ? panel.borderDefault : panel.borderMuted)

                Rectangle {
                    visible: rowCard.isCurrent || rowCard.isNext
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    width: rowCard.isCurrent ? 5 : 3
                    color: panel.paperWhite
                }

                RowLayout {
                    id: rowLay
                    anchors.fill: parent
                    anchors.leftMargin: (rowCard.isCurrent || rowCard.isNext) ? 12 : 8
                    anchors.rightMargin: 8
                    anchors.topMargin: 7
                    anchors.bottomMargin: 7
                    spacing: 10

                    Rectangle {
                        Layout.preferredWidth: 72
                        Layout.preferredHeight: 40
                        radius: 0
                        color: rowCard.isCurrent ? panel.paperWhite : panel.bgCard
                        border.width: 2
                        border.color: rowCard.isCurrent ? panel.borderActive : panel.borderDefault

                        ColumnLayout {
                            anchors.centerIn: parent
                            spacing: 0
                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: rowCard.modelData.start || ""
                                color: rowCard.isCurrent ? panel.bgBase : panel.textPrimary
                                font.family: Theme.fontMono
                                font.pixelSize: 12
                                font.bold: true
                            }
                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: rowCard.modelData.end || ""
                                color: rowCard.isCurrent ? panel.bgInk : panel.textSecondary
                                font.family: Theme.fontMono
                                font.pixelSize: 9
                            }
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            Text {
                                text: rowCard.modelData.subject || ""
                                color: panel.textPrimary
                                font.family: Theme.fontDisplay
                                font.pixelSize: 12
                                font.bold: true
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                            Rectangle {
                                visible: rowCard.isCurrent || rowCard.isNext
                                radius: 0
                                color: rowCard.isCurrent ? panel.paperWhite : "transparent"
                                border.width: 1
                                border.color: panel.borderDefault
                                implicitWidth: tagTxt.implicitWidth + 10
                                implicitHeight: 16
                                Text {
                                    id: tagTxt
                                    anchors.centerIn: parent
                                    text: rowCard.isCurrent ? "NOW" : "NEXT"
                                    color: rowCard.isCurrent ? panel.bgBase : panel.textPrimary
                                    font.family: Theme.fontMono
                                    font.pixelSize: 9
                                    font.bold: true
                                    font.letterSpacing: 0.8
                                }
                            }
                        }

                        Text {
                            text: {
                                const parts = [rowCard.modelData.room || ""];
                                if (rowCard.modelData.teacher) parts.push(rowCard.modelData.teacher);
                                parts.push(panel.weekdayText(rowCard.modelData.weekday));
                                return parts.join(" // ");
                            }
                            color: panel.textSecondary
                            font.family: Theme.fontMono
                            font.pixelSize: 10
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                    }

                    Rectangle {
                        implicitWidth: 46
                        implicitHeight: 26
                        radius: 0
                        color: editMouse.containsMouse ? panel.paperWhite : panel.bgCard
                        border.width: 1
                        border.color: panel.borderDefault
                        Behavior on color { ColorAnimation { duration: 60 } }
                        Text {
                            anchors.centerIn: parent
                            text: "EDIT"
                            color: editMouse.containsMouse ? panel.bgBase : panel.textPrimary
                            font.family: Theme.fontMono
                            font.pixelSize: 9
                            font.bold: true
                        }
                        MouseArea {
                            id: editMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: panel.openEditForm(rowCard.modelData)
                        }
                    }

                    Rectangle {
                        implicitWidth: 30
                        implicitHeight: 26
                        radius: 0
                        color: delMouse.containsMouse ? panel.paperWhite : panel.bgCard
                        border.width: 1
                        border.color: panel.borderMuted
                        Behavior on color { ColorAnimation { duration: 60 } }
                        Text {
                            anchors.centerIn: parent
                            text: "×"
                            color: delMouse.containsMouse ? panel.bgBase : panel.textPrimary
                            font.family: Theme.fontMono
                            font.pixelSize: 13
                            font.bold: true
                        }
                        MouseArea {
                            id: delMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: StudentService.deleteClass(rowCard.modelData.id)
                        }
                    }
                }
            }

            Text {
                visible: classList.count === 0
                anchors.centerIn: parent
                text: "EMPTY // НАЖМИТЕ «+ ДОБАВИТЬ ПАРУ»"
                color: panel.textSecondary
                font.family: Theme.fontMono
                font.pixelSize: 11
            }
        }
    }
}
