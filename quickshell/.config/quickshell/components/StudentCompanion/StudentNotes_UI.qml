// =========================================================================
// [UI] STUDENT COMPANION — CH.02 Manga Page Markdown Editor -> Obsidian
// =========================================================================
import QtQuick
import QtQuick.Layouts
import "../../theme"
import "../../services"

Rectangle {
    id: notes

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

    property string selectedClassId: "" // "" = auto current/next
    property bool classDropdownOpen: false
    property string statusMessage: ""
    property bool statusIsError: false

    // Hard impact states triggered strictly by StudentService.obsidianPushFinished
    property bool pageInverted: false
    property bool showSavedStamp: false
    property bool showErrorStamp: false

    readonly property var classOptions: {
        const opts = [{ id: "", label: "АВТО (ТЕКУЩАЯ / СЛЕДУЮЩАЯ ПАРА)" }];
        const list = StudentService.scheduleList || [];
        for (let i = 0; i < list.length; i++) {
            const c = list[i];
            opts.push({
                id: c.id || "",
                label: (c.start || "") + " · " + (c.subject || "") + " (" + (c.room || "") + ")"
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

    color: notes.bgCard
    radius: 0
    border.width: 2
    border.color: notes.borderDefault
    clip: true

    Component.onCompleted: {
        vaultInput.text = StudentService.vaultPath;
    }

    Connections {
        target: StudentService
        function onVaultPathChanged() {
            if (!vaultInput.activeFocus) {
                vaultInput.text = StudentService.vaultPath;
            }
        }
        function onObsidianPushFinished(ok, savedPath, action, errorMsg) {
            if (ok) {
                const act = action === "appended" ? "APPENDED" : (action === "overwritten" ? "OVERWRITTEN" : "CREATED");
                notes.statusIsError = false;
                notes.statusMessage = "[" + act + "] " + savedPath;
                notes.showErrorStamp = false;
                errorStampTimer.stop();
                notes.showSavedStamp = true;
                savedStampTimer.restart();
                if (!StudentService.reduceMotion) {
                    notes.pageInverted = true;
                    impactFlashTimer.restart();
                }
            } else {
                notes.statusIsError = true;
                notes.statusMessage = "[ERROR] " + errorMsg;
                notes.showSavedStamp = false;
                savedStampTimer.stop();
                notes.pageInverted = false;
                impactFlashTimer.stop();
                notes.showErrorStamp = true;
                errorStampTimer.restart();
            }
        }
    }

    Timer {
        id: impactFlashTimer
        interval: 120
        repeat: false
        onTriggered: notes.pageInverted = false
    }

    Timer {
        id: savedStampTimer
        interval: 2000
        repeat: false
        onTriggered: notes.showSavedStamp = false
    }

    Timer {
        id: errorStampTimer
        interval: 2200
        repeat: false
        onTriggered: notes.showErrorStamp = false
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 10
        spacing: 7

        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            Text {
                text: "OBSIDIAN // EDITOR"
                color: notes.textPrimary
                font.family: Theme.fontDisplay
                font.pixelSize: 12
                font.bold: true
                font.letterSpacing: 1.0
                Layout.fillWidth: true
            }
            Text {
                text: "PAGE // " + (StudentService.todayDateText || Qt.formatDate(new Date(), "yyyy-MM-dd"))
                color: notes.textSecondary
                font.family: Theme.fontMono
                font.pixelSize: 10
                font.letterSpacing: 0.8
            }
        }

        // Class binding selector (pure QtQuick inline dropdown)
        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            z: 20

            Text {
                text: "ПАРА"
                color: notes.textSecondary
                font.family: Theme.fontMono
                font.pixelSize: 10
                font.bold: true
                Layout.preferredWidth: 46
            }

            Rectangle {
                id: classSelector
                Layout.fillWidth: true
                implicitHeight: 28
                color: notes.bgBase
                border.width: 2
                border.color: notes.classDropdownOpen ? notes.borderActive : notes.borderDefault
                radius: 0

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    Text {
                        text: notes.selectedClassLabel
                        color: notes.textPrimary
                        font.family: Theme.fontMono
                        font.pixelSize: 10
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                    Text {
                        text: notes.classDropdownOpen ? "▴" : "▾"
                        color: notes.textPrimary
                        font.family: Theme.fontMono
                        font.pixelSize: 11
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
                    anchors.topMargin: -2
                    height: Math.min(140, notes.classOptions.length * 26 + 4)
                    color: notes.bgBase
                    border.width: 2
                    border.color: notes.borderActive
                    radius: 0
                    z: 40

                    ListView {
                        anchors.fill: parent
                        anchors.margins: 2
                        clip: true
                        model: notes.classOptions
                        delegate: Rectangle {
                            id: optRow
                            required property var modelData
                            readonly property bool isSel: notes.selectedClassId === optRow.modelData.id
                            width: ListView.view.width
                            height: 26
                            color: (optMouse.containsMouse || optRow.isSel) ? notes.paperWhite : notes.bgBase
                            radius: 0
                            Text {
                                anchors.fill: parent
                                anchors.leftMargin: 8
                                anchors.rightMargin: 8
                                verticalAlignment: Text.AlignVCenter
                                text: optRow.modelData.label
                                color: (optMouse.containsMouse || optRow.isSel) ? notes.bgBase : notes.textPrimary
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                elide: Text.ElideRight
                            }
                            MouseArea {
                                id: optMouse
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

        // Vault path input
        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Text {
                text: "VAULT"
                color: notes.textSecondary
                font.family: Theme.fontMono
                font.pixelSize: 10
                font.bold: true
                Layout.preferredWidth: 46
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 28
                color: notes.bgBase
                border.width: 2
                border.color: vaultInput.activeFocus ? notes.borderActive : notes.borderDefault
                radius: 0
                TextInput {
                    id: vaultInput
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    verticalAlignment: TextInput.AlignVCenter
                    color: notes.textPrimary
                    selectionColor: notes.paperWhite
                    selectedTextColor: notes.bgBase
                    font.family: Theme.fontMono
                    font.pixelSize: 10
                    clip: true
                    onEditingFinished: StudentService.setVaultPath(vaultInput.text)
                }
                Text {
                    visible: vaultInput.text.length === 0
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.left: parent.left
                    anchors.leftMargin: 8
                    text: "~/Documents/ObsidianVault/University"
                    color: notes.textSecondary
                    font.family: Theme.fontMono
                    font.pixelSize: 10
                }
            }
        }

        // Push mode buttons
        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Text {
                text: "РЕЖИМ"
                color: notes.textSecondary
                font.family: Theme.fontMono
                font.pixelSize: 10
                font.bold: true
                Layout.preferredWidth: 46
            }

            Repeater {
                model: [
                    { key: "create_only", label: "СОЗДАТЬ" },
                    { key: "append_or_create", label: "ДОПИСАТЬ" },
                    { key: "overwrite", label: "ПЕРЕЗАПИСАТЬ" }
                ]
                delegate: Rectangle {
                    id: modeBtn
                    required property var modelData
                    readonly property bool selected: StudentService.pushMode === modeBtn.modelData.key
                    Layout.fillWidth: true
                    implicitHeight: 26
                    radius: 0
                    color: modeBtn.selected ? notes.paperWhite : (modeMouse.containsMouse ? notes.bgElevated : notes.bgBase)
                    border.width: 2
                    border.color: modeBtn.selected ? notes.borderActive : notes.borderDefault
                    Behavior on color { ColorAnimation { duration: 70 } }

                    Text {
                        anchors.centerIn: parent
                        text: modeBtn.modelData.label
                        color: modeBtn.selected ? notes.bgBase : notes.textPrimary
                        font.family: Theme.fontMono
                        font.pixelSize: 10
                        font.bold: true
                        font.letterSpacing: 0.6
                    }
                    MouseArea {
                        id: modeMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: StudentService.setPushMode(modeBtn.modelData.key)
                    }
                }
            }
        }

        // Manga page Markdown editor
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            color: notes.pageInverted ? notes.paperWhite : "#101012"
            border.width: 2
            border.color: notes.pageInverted ? notes.bgBase : notes.borderDefault
            radius: 0
            clip: true

            Rectangle {
                anchors.fill: parent
                anchors.margins: 6
                color: "transparent"
                border.width: 1
                border.color: notes.pageInverted ? notes.bgBase : "#2D2D30"
                radius: 0
            }

            // Corner typographic crop marks
            Item {
                anchors.fill: parent
                anchors.margins: 2
                z: 4
                Rectangle { x: 0; y: 0; width: 10; height: 2; color: notes.pageInverted ? notes.bgInk : notes.borderActive }
                Rectangle { x: 0; y: 0; width: 2; height: 10; color: notes.pageInverted ? notes.bgInk : notes.borderActive }
                Rectangle { anchors.right: parent.right; y: 0; width: 10; height: 2; color: notes.pageInverted ? notes.bgInk : notes.borderActive }
                Rectangle { anchors.right: parent.right; y: 0; width: 2; height: 10; color: notes.pageInverted ? notes.bgInk : notes.borderActive }
                Rectangle { x: 0; anchors.bottom: parent.bottom; width: 10; height: 2; color: notes.pageInverted ? notes.bgInk : notes.borderActive }
                Rectangle { x: 0; anchors.bottom: parent.bottom; width: 2; height: 10; color: notes.pageInverted ? notes.bgInk : notes.borderActive }
                Rectangle { anchors.right: parent.right; anchors.bottom: parent.bottom; width: 10; height: 2; color: notes.pageInverted ? notes.bgInk : notes.borderActive }
                Rectangle { anchors.right: parent.right; anchors.bottom: parent.bottom; width: 2; height: 10; color: notes.pageInverted ? notes.bgInk : notes.borderActive }
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 10
                spacing: 4

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    Text {
                        text: "YAML // SUBJECT · DATE · ROOM · TAGS"
                        color: notes.pageInverted ? notes.bgBase : notes.textSecondary
                        font.family: Theme.fontMono
                        font.pixelSize: 9
                        font.letterSpacing: 0.6
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                    }
                    Text {
                        text: noteEdit.text.length + " CH"
                        color: notes.pageInverted ? notes.bgBase : notes.textSecondary
                        font.family: Theme.fontMono
                        font.pixelSize: 9
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 1
                    color: notes.pageInverted ? notes.bgInk : notes.borderMuted
                }

                Flickable {
                    id: noteFlick
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    contentWidth: width
                    contentHeight: Math.max(height, noteEdit.contentHeight + 12)
                    clip: true

                    TextEdit {
                        id: noteEdit
                        width: noteFlick.width
                        height: Math.max(noteFlick.height, contentHeight)
                        color: notes.pageInverted ? notes.bgBase : notes.textPrimary
                        selectionColor: notes.paperWhite
                        selectedTextColor: notes.bgBase
                        font.family: Theme.fontMono
                        font.pixelSize: 12
                        wrapMode: TextEdit.Wrap
                        selectByMouse: true
                    }

                    Text {
                        visible: noteEdit.text.length === 0
                        anchors.left: parent.left
                        anchors.top: parent.top
                        text: "# Конспект лекции\n\n- Ключевые определения\n- Формулы / примеры\n- Вопросы к семинару"
                        color: "#6A6A70"
                        font.family: Theme.fontMono
                        font.pixelSize: 12
                    }
                }
            }

            // Hard rotated SAVED stamp
            Rectangle {
                visible: notes.showSavedStamp
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.rightMargin: 22
                anchors.topMargin: 24
                rotation: -7
                color: notes.bgBase
                border.width: 2
                border.color: notes.borderActive
                radius: 0
                implicitWidth: savedInner.implicitWidth + 8
                implicitHeight: savedInner.implicitHeight + 8
                z: 10

                Rectangle {
                    id: savedInner
                    anchors.centerIn: parent
                    color: notes.paperWhite
                    border.width: 2
                    border.color: notes.bgBase
                    radius: 0
                    implicitWidth: savedLbl.implicitWidth + 22
                    implicitHeight: savedLbl.implicitHeight + 8

                    Text {
                        id: savedLbl
                        anchors.centerIn: parent
                        text: "SAVED"
                        color: notes.bgBase
                        font.family: Theme.fontMono
                        font.pixelSize: 15
                        font.bold: true
                        font.letterSpacing: 2.5
                    }
                }
            }

            // Hard rotated ERROR stamp with static diagonal hatching
            Rectangle {
                visible: notes.showErrorStamp
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.rightMargin: 20
                anchors.topMargin: 24
                rotation: -6
                color: notes.bgBase
                border.width: 2
                border.color: notes.borderActive
                radius: 0
                implicitWidth: 118
                implicitHeight: 42
                z: 10
                clip: true

                Canvas {
                    anchors.fill: parent
                    onWidthChanged: if (visible) requestPaint()
                    onHeightChanged: if (visible) requestPaint()
                    onVisibleChanged: if (visible) requestPaint()
                    onPaint: {
                        const ctx = getContext("2d");
                        ctx.reset();
                        ctx.strokeStyle = "#F2F2F0";
                        ctx.globalAlpha = 0.25;
                        ctx.lineWidth = 2;
                        for (let x = -height; x < width + height; x += 8) {
                            ctx.beginPath();
                            ctx.moveTo(x, 0);
                            ctx.lineTo(x + height, height);
                            ctx.stroke();
                        }
                    }
                }

                Rectangle {
                    anchors.centerIn: parent
                    color: notes.bgBase
                    border.width: 1
                    border.color: notes.paperWhite
                    radius: 0
                    implicitWidth: errLbl.implicitWidth + 14
                    implicitHeight: errLbl.implicitHeight + 4

                    Text {
                        id: errLbl
                        anchors.centerIn: parent
                        text: "ERROR"
                        color: notes.paperWhite
                        font.family: Theme.fontMono
                        font.pixelSize: 14
                        font.bold: true
                        font.letterSpacing: 2.2
                    }
                }
            }
        }

        // Action row
        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Text {
                Layout.fillWidth: true
                text: "FILE: YYYY-MM-DD — Subject.md"
                color: notes.textSecondary
                font.family: Theme.fontMono
                font.pixelSize: 9
                font.letterSpacing: 0.6
                elide: Text.ElideRight
            }

            Rectangle {
                implicitWidth: 88
                implicitHeight: 34
                radius: 0
                color: clrMouse.containsMouse ? notes.paperWhite : notes.bgBase
                border.width: 2
                border.color: notes.borderMuted
                Behavior on color { ColorAnimation { duration: 70 } }
                Text {
                    anchors.centerIn: parent
                    text: "ОЧИСТИТЬ"
                    color: clrMouse.containsMouse ? notes.bgBase : notes.textSecondary
                    font.family: Theme.fontMono
                    font.pixelSize: 10
                    font.bold: true
                }
                MouseArea {
                    id: clrMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        noteEdit.text = "";
                        notes.statusMessage = "";
                        notes.showSavedStamp = false;
                        notes.showErrorStamp = false;
                    }
                }
            }

            Rectangle {
                implicitWidth: 168
                implicitHeight: 34
                radius: 0
                color: pushMouse.pressed ? notes.bgInk : (pushMouse.containsMouse ? notes.bgBase : notes.paperWhite)
                border.width: 2
                border.color: notes.borderActive
                opacity: StudentService.pushBusy ? 0.6 : 1.0
                Behavior on color { ColorAnimation { duration: 70 } }
                Text {
                    anchors.centerIn: parent
                    text: StudentService.pushBusy ? "SAVING..." : "PUSH В OBSIDIAN"
                    color: (pushMouse.pressed || pushMouse.containsMouse) ? notes.textPrimary : notes.bgBase
                    font.family: Theme.fontMono
                    font.pixelSize: 11
                    font.bold: true
                    font.letterSpacing: 1.0
                }
                MouseArea {
                    id: pushMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    enabled: !StudentService.pushBusy
                    cursorShape: Qt.PointingHandCursor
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

        // Status bar (real saved path or real error)
        Rectangle {
            visible: notes.statusMessage !== ""
            Layout.fillWidth: true
            implicitHeight: statusTxt.implicitHeight + 12
            radius: 0
            color: notes.statusIsError ? notes.bgInk : notes.bgElevated
            border.width: 2
            border.color: notes.borderDefault

            Rectangle {
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: 4
                color: notes.paperWhite
            }

            Text {
                id: statusTxt
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 8
                anchors.topMargin: 6
                anchors.bottomMargin: 6
                text: notes.statusMessage
                color: notes.textPrimary
                font.family: Theme.fontMono
                font.pixelSize: 10
                wrapMode: Text.WrapAnywhere
            }
        }
    }
}
