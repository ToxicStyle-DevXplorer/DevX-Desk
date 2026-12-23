// =========================================================================
// [UI] STUDENT COMPANION — CH.02 Obsidian Markdown Notes (SettingsKit_UI)
// =========================================================================
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "../../services"
import "../Settings"

Item {
    id: notes

    required property var ui

    property string selectedClassId: "" // "" = auto current/next
    property bool classDropdownOpen: false
    property string statusMessage: ""
    property bool statusIsError: false

    property bool pageFlashed: false
    property bool showSavedStamp: false
    property bool showErrorStamp: false

    readonly property var dayShort: ["Пн", "Вт", "Ср", "Чт", "Пт", "Сб", "Вс"]

    readonly property var classOptions: {
        const opts = [{ id: "", label: "Авто (текущая / следующая пара)" }];
        const list = StudentService.scheduleList || [];
        for (let i = 0; i < list.length; i++) {
            const c = list[i];
            const wd = (c.weekday !== null && c.weekday !== undefined && Number(c.weekday) >= 0 && Number(c.weekday) < 7)
                       ? (notes.dayShort[Number(c.weekday)] + " ") : "";
            const sec = c.type ? (" [" + c.type + "]") : "";
            opts.push({
                id: c.id || "",
                label: wd + (c.start || "") + " · " + (c.subject || "") + sec + " (" + (c.room || "") + ")"
            });
        }
        return opts;
    }

    readonly property string selectedClassLabel: {
        for (let i = 0; i < notes.classOptions.length; i++) {
            if (notes.classOptions[i].id === notes.selectedClassId) return notes.classOptions[i].label;
        }
        return notes.classOptions[0].label;
    }

    Component.onCompleted: {
        vaultInput.text = StudentService.vaultPath;
    }

    Connections {
        target: StudentService
        function onVaultPathChanged() {
            vaultInput.text = StudentService.vaultPath;
        }
        function onObsidianPushFinished(ok, savedPath, action, errorMsg) {
            if (ok) {
                const act = action === "appended" ? "Дописано" : (action === "overwritten" ? "Перезаписано" : "Создано");
                notes.statusIsError = false;
                notes.statusMessage = act + ": " + savedPath;
                notes.showErrorStamp = false;
                errorStampTimer.stop();
                notes.showSavedStamp = true;
                savedStampTimer.restart();
                if (!StudentService.reduceMotion) {
                    notes.pageFlashed = true;
                    impactFlashTimer.restart();
                }
            } else {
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
            spacing: 10

            // Top row: Class selector + Vault path
            RowLayout {
                Layout.fillWidth: true
                spacing: 10
                z: 20

                // Class dropdown
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    spacing: 4
                    Text {
                        text: "Привязка к паре"
                        color: notes.ui.cTextDim
                        font.family: notes.ui.fontUi
                        font.pixelSize: notes.ui.fs(11)
                    }
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 36
                        radius: notes.ui.r(14)
                        color: notes.ui.isManga ? notes.ui.cSurface : notes.ui.glass(notes.ui.cBg, 0.7)
                        border.width: notes.classDropdownOpen ? 1.5 : 1
                        border.color: notes.classDropdownOpen ? notes.ui.accent : (notes.ui.isManga ? notes.ui.inkBorder : notes.ui.glass(notes.ui.cText, 0.12))

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            Text {
                                text: notes.selectedClassLabel
                                color: notes.ui.cText
                                font.family: notes.ui.fontUi
                                font.pixelSize: notes.ui.fs(12)
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                            Text {
                                text: notes.classDropdownOpen ? "▴" : "▾"
                                color: notes.ui.accent
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 12
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: notes.classDropdownOpen = !notes.classDropdownOpen
                        }

                        Rectangle {
                            visible: notes.classDropdownOpen
                            anchors.top: parent.bottom
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.topMargin: 4
                            height: Math.min(168, notes.classOptions.length * 30 + 8)
                            radius: notes.ui.r(16)
                            color: notes.ui.cSurface
                            border.width: 1.5
                            border.color: notes.ui.accent
                            z: 50
                            clip: true

                            ListView {
                                anchors.fill: parent
                                anchors.margins: 4
                                clip: true
                                model: notes.classOptions
                                delegate: Rectangle {
                                    id: optRow
                                    required property var modelData
                                    readonly property bool isSel: notes.selectedClassId === optRow.modelData.id
                                    width: ListView.view.width
                                    height: 30
                                    radius: notes.ui.r(10)
                                    color: optRow.isSel
                                           ? notes.ui.accent
                                           : (optM.containsMouse ? notes.ui.glass(notes.ui.accent, 0.18) : "transparent")
                                    Text {
                                        anchors.fill: parent
                                        anchors.leftMargin: 10
                                        anchors.rightMargin: 10
                                        verticalAlignment: Text.AlignVCenter
                                        text: optRow.modelData.label
                                        color: optRow.isSel ? notes.ui.onAccent : notes.ui.cText
                                        font.family: notes.ui.fontUi
                                        font.pixelSize: notes.ui.fs(12)
                                        font.bold: optRow.isSel
                                        elide: Text.ElideRight
                                    }
                                    MouseArea {
                                        id: optM
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            notes.selectedClassId = optRow.modelData.id;
                                            notes.classDropdownOpen = false;
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // Obsidian Vault path
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    spacing: 4
                    Text {
                        text: "Папка Obsidian Vault"
                        color: notes.ui.cTextDim
                        font.family: notes.ui.fontUi
                        font.pixelSize: notes.ui.fs(11)
                    }
                    SettingsKit_UI.SField {
                        id: vaultInput
                        ui: notes.ui
                        implicitHeight: 36
                        placeholder: "~/Documents/ObsidianVault/University"
                        onAccepted: (val) => StudentService.setVaultPath(val)
                    }
                }
            }

            // Push mode selector chips
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Text {
                    text: "Режим записи:"
                    color: notes.ui.cTextDim
                    font.family: notes.ui.fontUi
                    font.pixelSize: notes.ui.fs(12)
                }

                Repeater {
                    model: [
                        { key: "create_only", label: "Создать новый" },
                        { key: "append_or_create", label: "Дописать" },
                        { key: "overwrite", label: "Перезаписать" }
                    ]
                    delegate: SettingsKit_UI.SChip {
                        id: modeChip
                        required property var modelData
                        ui: notes.ui
                        implicitHeight: 30
                        text: modeChip.modelData.label
                        selected: StudentService.pushMode === modeChip.modelData.key
                        onClicked: StudentService.setPushMode(modeChip.modelData.key)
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
                clip: true

                Behavior on color { ColorAnimation { duration: notes.ui.dur(140) } }
                Behavior on border.color { ColorAnimation { duration: notes.ui.dur(140) } }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 14
                    spacing: 8

                    Text {
                        text: "Авто-frontmatter YAML: subject · date · room · teacher · tags"
                        color: notes.ui.cTextDim
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: notes.ui.fs(10)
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
                        ScrollBar.vertical: SScrollBar { ui: notes.ui }

                        TextEdit {
                            id: noteEdit
                            width: noteFlick.width - 28
                            height: Math.max(noteFlick.height, contentHeight)
                            color: notes.ui.cText
                            selectionColor: notes.ui.accent
                            selectedTextColor: notes.ui.onAccent
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: notes.ui.fs(13)
                            wrapMode: TextEdit.Wrap
                            selectByMouse: true
                        }

                        Text {
                            visible: noteEdit.text.length === 0
                            anchors.left: parent.left
                            anchors.top: parent.top
                            text: "# Конспект лекции\n\n- Ключевые определения\n- Формулы и примеры\n- Вопросы к семинару"
                            color: Qt.alpha(notes.ui.cTextDim, 0.65)
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: notes.ui.fs(13)
                        }
                    }
                }

                // SAVED badge
                Rectangle {
                    visible: notes.showSavedStamp
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.rightMargin: 20
                    anchors.topMargin: 20
                    rotation: notes.ui.isManga ? -6 : 0
                    radius: notes.ui.r(12)
                    color: notes.ui.cSuccess
                    implicitWidth: savedLbl.implicitWidth + 24
                    implicitHeight: savedLbl.implicitHeight + 12
                    z: 10
                    Text {
                        id: savedLbl
                        anchors.centerIn: parent
                        text: "SAVED"
                        color: notes.ui.onColor(notes.ui.cSuccess)
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: notes.ui.fs(13)
                        font.bold: true
                        font.letterSpacing: 1.8
                    }
                }

                // ERROR badge
                Rectangle {
                    visible: notes.showErrorStamp
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.rightMargin: 20
                    anchors.topMargin: 20
                    rotation: notes.ui.isManga ? -5 : 0
                    radius: notes.ui.r(12)
                    color: notes.ui.cDanger
                    implicitWidth: errLbl.implicitWidth + 24
                    implicitHeight: errLbl.implicitHeight + 12
                    z: 10
                    Text {
                        id: errLbl
                        anchors.centerIn: parent
                        text: "ERROR"
                        color: notes.ui.onColor(notes.ui.cDanger)
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: notes.ui.fs(13)
                        font.bold: true
                        font.letterSpacing: 1.8
                    }
                }
            }

            // Bottom action row
            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                Text {
                    Layout.fillWidth: true
                    text: notes.statusMessage !== "" ? notes.statusMessage : "Файл: YYYY-MM-DD — Предмет.md"
                    color: notes.statusMessage === ""
                           ? notes.ui.cTextDim
                           : (notes.statusIsError ? notes.ui.cDanger : notes.ui.cSuccess)
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: notes.ui.fs(11)
                    elide: Text.ElideMiddle
                }

                SettingsKit_UI.SButton {
                    ui: notes.ui
                    primary: false
                    implicitHeight: 36
                    text: "Очистить"
                    onClicked: {
                        noteEdit.text = "";
                        notes.statusMessage = "";
                        notes.showSavedStamp = false;
                        notes.showErrorStamp = false;
                    }
                }

                SettingsKit_UI.SButton {
                    ui: notes.ui
                    implicitHeight: 36
                    enabled: !StudentService.pushBusy
                    icon: "\uf0c7"
                    text: StudentService.pushBusy ? "Сохранение..." : "Push в Obsidian"
                    onClicked: {
                        StudentService.pushToObsidian(
                            noteEdit.text,
                            notes.selectedClassId,
                            vaultInput.text,
                            StudentService.pushMode
                        );
                    }
                }
            }
        }
    }
}
