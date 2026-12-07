import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import "../../../../theme"
import "../../../../services"
import ".."

Rectangle {
    required property var pomoRoot
    id: drawerContainer
    Layout.fillWidth: true
    Layout.preferredHeight: pomoRoot.activeDrawer !== "" ? 52 : 0
    visible: pomoRoot.activeDrawer !== ""
    enabled: pomoRoot.activeDrawer !== ""
    opacity: pomoRoot.activeDrawer !== "" ? 1.0 : 0.0
    radius: 8
    color: Theme.bgElevated
    border.width: 1
    border.color: Theme.accentPrimary
    clip: true

    Behavior on opacity { NumberAnimation { duration: pomoRoot.animFast; easing.type: Easing.OutCubic } }

    Connections {
        target: pomoRoot
        function onActiveDrawerChanged() {
            if (pomoRoot.activeDrawer !== "tasks") todoInput.focus = false;
            if (pomoRoot.activeDrawer !== "notes") scratchEdit.focus = false;
            if (pomoRoot.activeDrawer === "") pomoRoot.hasActiveInput = false;
        }
    }

    // --- 1. Todo список ---
    ColumnLayout {
        visible: pomoRoot.activeDrawer === "tasks"
        enabled: pomoRoot.activeDrawer === "tasks"
        anchors.fill: parent
        anchors.margins: 5
        spacing: 4

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 19
            radius: 5
            color: Theme.bgCard
            border.width: 1
            border.color: todoInput.activeFocus ? Theme.accentPrimary : Theme.borderDefault
            Behavior on border.color { ColorAnimation { duration: pomoRoot.animFast } }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 6; anchors.rightMargin: 4
                spacing: 4

                TextInput {
                    id: todoInput
                    Layout.fillWidth: true
                    font.family: Theme.fontMono; font.pixelSize: 8
                    color: Theme.textPrimary
                    selectionColor: Theme.accentPrimary
                    selectedTextColor: Theme.bgBase
                    clip: true
                    enabled: pomoRoot.activeDrawer === "tasks"
                    onVisibleChanged: if (!visible) focus = false
                    onActiveFocusChanged: pomoRoot.hasActiveInput = activeFocus
                    Keys.onReturnPressed: {
                        pomoRoot.addTodo(text);
                        text = "";
                    }
                    Keys.onEscapePressed: focus = false

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: todoInput.text.length === 0
                        text: "+ Add task (Enter to add, LMB done, RMB del)..."
                        font.family: Theme.fontMono; font.pixelSize: 7
                        color: Theme.textSecondary
                    }
                }

                Text {
                    visible: todoInput.text.length > 0
                    text: "×"
                    font.family: Theme.fontMono; font.pixelSize: 10; font.bold: true
                    color: clearInputHover.hovered ? "#F43F5E" : Theme.textSecondary
                    Behavior on color { ColorAnimation { duration: pomoRoot.animFast } }
                    HoverHandler { id: clearInputHover }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: todoInput.text = ""
                    }
                }
            }
        }

        Row {
            spacing: 4
            Repeater {
                model: pomoRoot.visibleTodosModel
                delegate: Rectangle {
                    height: 17
                    width: Math.min(118, tTxt.implicitWidth + 10)
                    radius: 4
                    clip: true
                    color: todoChipHover.hovered ? Qt.alpha(model.done ? "#22C55E" : Theme.accentPrimary, 0.12) : Theme.bgCard
                    border.width: 1
                    border.color: model.done ? "#22C55E" : (todoChipHover.hovered ? Theme.accentPrimary : Theme.borderDefault)
                    scale: todoChipMa.pressed ? 0.94 : 1.0

                    Behavior on color { ColorAnimation { duration: pomoRoot.animFast } }
                    Behavior on border.color { ColorAnimation { duration: pomoRoot.animFast } }
                    Behavior on scale { NumberAnimation { duration: pomoRoot.animFast; easing.type: Easing.OutQuint } }

                    Text {
                        id: tTxt
                        anchors.centerIn: parent
                        width: Math.min(108, implicitWidth)
                        elide: Text.ElideRight
                        text: (model.done ? "✓ " : "○ ") + model.text
                        font.family: Theme.fontMono; font.pixelSize: 7
                        font.strikeout: model.done
                        color: model.done ? Theme.textSecondary : Theme.textPrimary
                    }

                    HoverHandler { id: todoChipHover }
                    MouseArea {
                        id: todoChipMa
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        cursorShape: Qt.PointingHandCursor
                        onClicked: (mouse) => {
                            if (mouse.button === Qt.RightButton) pomoRoot.removeTodo(index);
                            else pomoRoot.toggleTodo(index);
                        }
                    }
                }
            }

            Rectangle {
                visible: pomoRoot.todoList.length > 3
                height: 17
                width: moreTxt.implicitWidth + 8
                radius: 4
                color: moreHover.hovered ? Qt.alpha(Theme.accentPrimary, 0.16) : Theme.bgCard
                border.width: 1
                border.color: Theme.accentPrimary
                scale: moreMa.pressed ? 0.92 : 1.0

                Behavior on color { ColorAnimation { duration: pomoRoot.animFast } }
                Behavior on scale { NumberAnimation { duration: pomoRoot.animFast; easing.type: Easing.OutQuint } }

                Text {
                    id: moreTxt
                    anchors.centerIn: parent
                    text: "+" + (pomoRoot.todoList.length - 3)
                    font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true
                    color: Theme.accentPrimary
                }

                HoverHandler { id: moreHover }
                MouseArea {
                    id: moreMa
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: pomoRoot.clearDoneTodos()
                }
            }
        }
    }

    // --- 2. Scratchpad (текст задаётся императивно, курсор никогда не прыгает) ---
    Rectangle {
        visible: pomoRoot.activeDrawer === "notes"
        enabled: pomoRoot.activeDrawer === "notes"
        anchors.fill: parent
        anchors.margins: 5
        radius: 5
        color: Theme.bgCard
        border.width: 1
        border.color: scratchEdit.activeFocus ? Theme.accentPrimary : Theme.borderDefault
        Behavior on border.color { ColorAnimation { duration: pomoRoot.animFast } }

        TextEdit {
            id: scratchEdit
            anchors.fill: parent
            anchors.margins: 4
            font.family: Theme.fontMono
            font.pixelSize: 8
            color: Theme.textPrimary
            selectionColor: Theme.accentPrimary
            selectedTextColor: Theme.bgBase
            wrapMode: TextEdit.Wrap
            clip: true

            enabled: pomoRoot.activeDrawer === "notes"
            onVisibleChanged: if (!visible) focus = false
            onActiveFocusChanged: pomoRoot.hasActiveInput = activeFocus
            Keys.onEscapePressed: focus = false
            onTextChanged: {
                if (pomoRoot.stateLoaded && text !== pomoRoot.scratchNote) {
                    pomoRoot.scratchNote = text;
                    pomoRoot.scheduleSave();
                }
            }

            Component.onCompleted: {
                if (pomoRoot.stateLoaded && text !== pomoRoot.scratchNote) {
                    text = pomoRoot.scratchNote;
                }
            }

            Connections {
                target: pomoRoot
                function onStateLoadedChanged() {
                    if (pomoRoot.stateLoaded && !scratchEdit.activeFocus && scratchEdit.text !== pomoRoot.scratchNote) {
                        scratchEdit.text = pomoRoot.scratchNote;
                    }
                }
            }

            Text {
                visible: scratchEdit.text.length === 0
                text: "Quick scratchpad (Esc to unfocus, auto-saved)..."
                font.family: Theme.fontMono; font.pixelSize: 8
                color: Theme.textSecondary
            }
        }
    }
}
