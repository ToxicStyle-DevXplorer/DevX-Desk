pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../../theme"

Rectangle {
    id: drawerContainer
    required property var pomoRoot
    readonly property var sty: pomoRoot.sty
    radius: drawerContainer.sty.rad(8)
    color: drawerContainer.sty.card
    border.width: 1
    border.color: drawerContainer.sty.accent
    clip: true

    Component.onDestruction: pomoRoot.hasActiveInput = false

    // Ленивый Loader между списком задач и блокнотом
    Loader {
        anchors.fill: parent
        sourceComponent: drawerContainer.pomoRoot.activeDrawer === "tasks"
                         ? tasksDrawerComp
                         : (drawerContainer.pomoRoot.activeDrawer === "notes" ? notesDrawerComp : null)
    }

    // --- 1. Todo список ---
    Component {
        id: tasksDrawerComp
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 5
            spacing: 4

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 19
                radius: drawerContainer.sty.rad(5)
                color: drawerContainer.sty.elevated
                border.width: 1
                border.color: todoInput.activeFocus ? drawerContainer.sty.accent : drawerContainer.sty.border
                Behavior on border.color { enabled: drawerContainer.sty.allowAnims; ColorAnimation { duration: drawerContainer.pomoRoot.animFast } }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 6; anchors.rightMargin: 4
                    spacing: 4

                    TextInput {
                        id: todoInput
                        Layout.fillWidth: true
                        font.family: drawerContainer.sty.fontMono; font.pixelSize: 8
                        color: drawerContainer.sty.text
                        selectionColor: drawerContainer.sty.accent
                        selectedTextColor: drawerContainer.sty.onAccent
                        clip: true
                        onActiveFocusChanged: drawerContainer.pomoRoot.hasActiveInput = activeFocus
                        Keys.onReturnPressed: {
                            drawerContainer.pomoRoot.addTodo(text);
                            text = "";
                        }
                        Keys.onEscapePressed: focus = false

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: todoInput.text.length === 0
                            text: "+ Add task (Enter to add, LMB done, RMB del)..."
                            textFormat: Text.PlainText
                            font.family: drawerContainer.sty.fontMono; font.pixelSize: 7
                            color: drawerContainer.sty.textDim
                        }
                    }

                    Text {
                        visible: todoInput.text.length > 0
                        text: "×"
                        textFormat: Text.PlainText
                        font.family: drawerContainer.sty.fontMono; font.pixelSize: 10; font.bold: true
                        color: clearInputHover.hovered ? drawerContainer.sty.danger : drawerContainer.sty.textDim
                        Behavior on color { enabled: drawerContainer.sty.allowAnims; ColorAnimation { duration: drawerContainer.pomoRoot.animFast } }
                        HoverHandler { id: clearInputHover }
                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: false
                            cursorShape: Qt.PointingHandCursor
                            onClicked: todoInput.text = ""
                        }
                    }
                }
            }

            Row {
                spacing: 4
                Repeater {
                    model: drawerContainer.pomoRoot.visibleTodosModel
                    delegate: Rectangle {
                        id: todoChip
                        required property string text
                        required property bool done
                        required property int index
                        height: 17
                        width: Math.min(118, tTxt.implicitWidth + 10)
                        radius: drawerContainer.sty.rad(4)
                        color: todoChipHover.hovered ? Qt.alpha(done ? drawerContainer.sty.successSolid : drawerContainer.sty.accent, 0.12) : drawerContainer.sty.elevated
                        border.width: 1
                        border.color: done ? drawerContainer.sty.successSolid : (todoChipHover.hovered ? drawerContainer.sty.accent : drawerContainer.sty.border)
                        scale: todoChipMa.pressed ? 0.94 : 1.0

                        Behavior on color { enabled: drawerContainer.sty.allowAnims; ColorAnimation { duration: drawerContainer.pomoRoot.animFast } }
                        Behavior on border.color { enabled: drawerContainer.sty.allowAnims; ColorAnimation { duration: drawerContainer.pomoRoot.animFast } }
                        Behavior on scale { enabled: drawerContainer.sty.allowAnims; NumberAnimation { duration: drawerContainer.pomoRoot.animFast; easing.type: Easing.OutQuint } }

                        Text {
                            id: tTxt
                            anchors.centerIn: parent
                            width: Math.min(108, implicitWidth)
                            elide: Text.ElideRight
                            text: (todoChip.done ? "✓ " : "○ ") + todoChip.text
                            textFormat: Text.PlainText
                            font.family: drawerContainer.sty.fontMono; font.pixelSize: 7
                            font.strikeout: todoChip.done
                            color: todoChip.done ? drawerContainer.sty.textDim : drawerContainer.sty.text
                        }

                        HoverHandler { id: todoChipHover }
                        MouseArea {
                            id: todoChipMa
                            anchors.fill: parent
                            hoverEnabled: false
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            cursorShape: Qt.PointingHandCursor
                            onClicked: (mouse) => {
                                if (mouse.button === Qt.RightButton) drawerContainer.pomoRoot.removeTodo(todoChip.index);
                                else drawerContainer.pomoRoot.toggleTodo(todoChip.index);
                            }
                        }
                    }
                }

                Rectangle {
                    visible: drawerContainer.pomoRoot.todoList.length > 3
                    height: 17
                    width: moreTxt.implicitWidth + 8
                    radius: drawerContainer.sty.rad(4)
                    color: moreHover.hovered ? Qt.alpha(drawerContainer.sty.accent, 0.16) : drawerContainer.sty.elevated
                    border.width: 1
                    border.color: drawerContainer.sty.accent
                    scale: moreMa.pressed ? 0.92 : 1.0

                    Behavior on color { enabled: drawerContainer.sty.allowAnims; ColorAnimation { duration: drawerContainer.pomoRoot.animFast } }
                    Behavior on scale { enabled: drawerContainer.sty.allowAnims; NumberAnimation { duration: drawerContainer.pomoRoot.animFast; easing.type: Easing.OutQuint } }

                    Text {
                        id: moreTxt
                        anchors.centerIn: parent
                        text: "+" + (drawerContainer.pomoRoot.todoList.length - 3)
                        textFormat: Text.PlainText
                        font.family: drawerContainer.sty.fontMono; font.pixelSize: 7; font.bold: true
                        color: drawerContainer.sty.accent
                    }

                    HoverHandler { id: moreHover }
                    MouseArea {
                        id: moreMa
                        anchors.fill: parent
                        hoverEnabled: false
                        cursorShape: Qt.PointingHandCursor
                        onClicked: drawerContainer.pomoRoot.clearDoneTodos()
                    }
                }
            }
        }
    }

    // --- 2. Scratchpad (текст задаётся императивно, TextEdit.PlainText) ---
    Component {
        id: notesDrawerComp
        Rectangle {
            anchors.fill: parent
            anchors.margins: 5
            radius: drawerContainer.sty.rad(5)
            color: drawerContainer.sty.elevated
            border.width: 1
            border.color: scratchEdit.activeFocus ? drawerContainer.sty.accent : drawerContainer.sty.border
            Behavior on border.color { enabled: drawerContainer.sty.allowAnims; ColorAnimation { duration: drawerContainer.pomoRoot.animFast } }

            TextEdit {
                id: scratchEdit
                anchors.fill: parent
                anchors.margins: 4
                textFormat: TextEdit.PlainText
                font.family: drawerContainer.sty.fontMono
                font.pixelSize: 8
                color: drawerContainer.sty.text
                selectionColor: drawerContainer.sty.accent
                selectedTextColor: drawerContainer.sty.onAccent
                wrapMode: TextEdit.Wrap
                clip: true

                onActiveFocusChanged: drawerContainer.pomoRoot.hasActiveInput = activeFocus
                Keys.onEscapePressed: focus = false
                onTextChanged: {
                    if (drawerContainer.pomoRoot.stateLoaded && text !== drawerContainer.pomoRoot.scratchNote) {
                        drawerContainer.pomoRoot.scratchNote = text;
                        drawerContainer.pomoRoot.scheduleSave();
                    }
                }

                Component.onCompleted: {
                    if (drawerContainer.pomoRoot.stateLoaded && text !== drawerContainer.pomoRoot.scratchNote) {
                        text = drawerContainer.pomoRoot.scratchNote;
                    }
                }

                Connections {
                    target: drawerContainer.pomoRoot
                    function onStateLoadedChanged(): void {
                        if (drawerContainer.pomoRoot.stateLoaded && !scratchEdit.activeFocus && scratchEdit.text !== drawerContainer.pomoRoot.scratchNote) {
                            scratchEdit.text = drawerContainer.pomoRoot.scratchNote;
                        }
                    }
                }

                Text {
                    visible: scratchEdit.text.length === 0
                    text: "Quick scratchpad (Esc to unfocus, auto-saved)..."
                    textFormat: Text.PlainText
                    font.family: drawerContainer.sty.fontMono; font.pixelSize: 8
                    color: drawerContainer.sty.textDim
                }
            }
        }
    }
}
