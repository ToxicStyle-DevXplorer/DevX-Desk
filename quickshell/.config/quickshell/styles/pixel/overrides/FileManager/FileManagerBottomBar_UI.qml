pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts

Rectangle {
    id: bottomBarRoot
    required property var host
    required property var keyFocusTarget
    readonly property alias actionInput: actionInput

    Layout.fillWidth: true
    height: 38
    radius: host.r14
    color: host.actionMode === "trash" ? host.cDanger15 : host.cSurf52
    border.width: host.actionMode !== "" ? 2 : 1
    border.color: host.actionMode === "trash" ? host.cDanger
                : (host.actionMode !== "" ? host.accent : host.cText08)
    Behavior on color { enabled: !bottomBarRoot.host.perfMode; ColorAnimation { duration: bottomBarRoot.host.dur(150) } }
    Behavior on border.color { enabled: !bottomBarRoot.host.perfMode; ColorAnimation { duration: bottomBarRoot.host.dur(150) } }

    // Режим статуса и подсказок
    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 14
        anchors.rightMargin: 14
        visible: bottomBarRoot.host.actionMode === ""
        spacing: 12

        Text {
            text: bottomBarRoot.host.filteredItems.length + " items" + (bottomBarRoot.host.selectedPaths.length > 0 ? ("  •  " + bottomBarRoot.host.selectedPaths.length + " marked") : "")
            textFormat: Text.PlainText
            color: bottomBarRoot.host.cText
            font.family: bottomBarRoot.host.fontUi
            font.pixelSize: bottomBarRoot.host.fs11
            font.weight: Font.Medium
        }

        Text {
            visible: bottomBarRoot.host.statusError !== ""
            text: "\uf071  " + bottomBarRoot.host.statusError
            textFormat: Text.PlainText
            color: bottomBarRoot.host.cDanger
            font.family: bottomBarRoot.host.fontUi
            font.pixelSize: bottomBarRoot.host.fs11
            font.bold: true
            elide: Text.ElideRight
            Layout.fillWidth: true
        }

        Text {
            visible: bottomBarRoot.host.statusToast !== "" && bottomBarRoot.host.statusError === ""
            text: "\uf00c  " + bottomBarRoot.host.statusToast
            textFormat: Text.PlainText
            color: bottomBarRoot.host.cSuccess
            font.family: bottomBarRoot.host.fontUi
            font.pixelSize: bottomBarRoot.host.fs11
            font.bold: true
            elide: Text.ElideRight
            Layout.fillWidth: true
        }

        Item {
            Layout.fillWidth: true
            visible: bottomBarRoot.host.statusError === "" && bottomBarRoot.host.statusToast === ""
        }

        Text {
            visible: bottomBarRoot.host.statusError === "" && bottomBarRoot.host.statusToast === ""
            text: "Space: Mark • Ctrl+C/X/V • Ctrl+Shift+C: Path • Ctrl+Shift+V: PasteSys • Ctrl+T/W: Tabs • Alt+←/→: Hist • F2 • Del"
            textFormat: Text.PlainText
            color: bottomBarRoot.host.cTextDim
            font.family: bottomBarRoot.host.fontUi
            font.pixelSize: bottomBarRoot.host.fs10
            elide: Text.ElideLeft
        }
    }

    // Режим ввода (mkdir / mkfile / rename)
    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 14
        anchors.rightMargin: 14
        visible: bottomBarRoot.host.actionMode === "mkdir" || bottomBarRoot.host.actionMode === "mkfile" || bottomBarRoot.host.actionMode === "rename"
        spacing: 10

        Text {
            text: bottomBarRoot.host.actionMode === "mkdir" ? "NEW FOLDER:"
                : (bottomBarRoot.host.actionMode === "mkfile" ? "NEW FILE:" : "RENAME:")
            textFormat: Text.PlainText
            color: bottomBarRoot.host.accent
            font.family: bottomBarRoot.host.fontUi
            font.pixelSize: bottomBarRoot.host.fs11
            font.bold: true
        }
        TextInput {
            id: actionInput
            Layout.fillWidth: true
            color: bottomBarRoot.host.cText
            font.family: bottomBarRoot.host.fontUi
            font.pixelSize: bottomBarRoot.host.fs12
            selectionColor: bottomBarRoot.host.accent
            selectedTextColor: bottomBarRoot.host.cOnAccent
            selectByMouse: true
            clip: true
            Keys.onReturnPressed: bottomBarRoot.host.commitAction()
            Keys.onEnterPressed: bottomBarRoot.host.commitAction()
            Keys.onEscapePressed: {
                bottomBarRoot.host.actionMode = ""
                if (bottomBarRoot.keyFocusTarget) bottomBarRoot.keyFocusTarget.forceActiveFocus()
            }
        }
        Text {
            text: "Enter — OK  |  Esc — Cancel"
            textFormat: Text.PlainText
            color: bottomBarRoot.host.cTextDim
            font.family: bottomBarRoot.host.fontUi
            font.pixelSize: bottomBarRoot.host.fs10
        }
    }

    // Режим подтверждения Trash
    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 14
        anchors.rightMargin: 14
        visible: bottomBarRoot.host.actionMode === "trash"
        spacing: 10

        Text {
            text: "\uf1f8"
            textFormat: Text.PlainText
            color: bottomBarRoot.host.cDanger
            font.family: bottomBarRoot.host.fontMono
            font.pixelSize: bottomBarRoot.host.fs13
        }
        Text {
            Layout.fillWidth: true
            text: bottomBarRoot.host.selectedPaths.length > 0
                  ? ("Move " + bottomBarRoot.host.selectedPaths.length + " marked item(s) to Trash?  (Enter — Confirm, Esc — Cancel)")
                  : ("Move '" + (bottomBarRoot.host.selectedItem ? bottomBarRoot.host.selectedItem.name : "") + "' to Trash?  (Enter — Confirm, Esc — Cancel)")
            textFormat: Text.PlainText
            color: bottomBarRoot.host.cText
            font.family: bottomBarRoot.host.fontUi
            font.pixelSize: bottomBarRoot.host.fs12
            font.weight: Font.Medium
            elide: Text.ElideRight
        }
    }
}
