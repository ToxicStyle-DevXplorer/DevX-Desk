pragma ComponentBehavior: Bound
// =========================================================================
// [UI] FILE MANAGER BOTTOM BAR — Dark Walnut Guild Archive Status Bar
// Displays Selected item, Total Items / Folders, Connection status, plus
// parchment input modes for New Folder, New Document, Rename & Incinerate.
// Preserves `readonly property alias actionInput: actionInput` contract.
// =========================================================================
import QtQuick
import QtQuick.Layouts

Rectangle {
    id: bottomBarRoot
    required property var host
    required property var keyFocusTarget
    readonly property alias actionInput: actionInput

    Layout.fillWidth: true
    Layout.preferredHeight: 30
    color: host.actionMode === "trash" ? "#4F1A15" : "#331E11"
    clip: true

    Rectangle {
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: 2
        color: bottomBarRoot.host.actionMode === "trash" ? "#C84336" : "#7D582E"
    }

    // Normal Status Mode
    RowLayout {
        anchors.fill: parent
        anchors.topMargin: 2
        anchors.leftMargin: 12
        anchors.rightMargin: 12
        visible: bottomBarRoot.host.actionMode === ""
        spacing: 10

        Text {
            visible: bottomBarRoot.host.statusError !== ""
            Layout.fillWidth: true
            text: "\uf071  " + bottomBarRoot.host.statusError
            textFormat: Text.PlainText
            renderType: Text.QtRendering
            color: "#F8A59C"
            font.family: bottomBarRoot.host.fontUi
            font.pixelSize: 11
            font.bold: true
            elide: Text.ElideRight
        }

        Text {
            visible: bottomBarRoot.host.statusToast !== "" && bottomBarRoot.host.statusError === ""
            Layout.fillWidth: true
            text: "\uf00c  " + bottomBarRoot.host.statusToast
            textFormat: Text.PlainText
            renderType: Text.QtRendering
            color: "#9DE085"
            font.family: bottomBarRoot.host.fontUi
            font.pixelSize: 11
            font.bold: true
            elide: Text.ElideRight
        }

        RowLayout {
            visible: bottomBarRoot.host.statusError === "" && bottomBarRoot.host.statusToast === ""
            Layout.fillWidth: true
            spacing: 12

            Text {
                text: {
                    const marked = bottomBarRoot.host.selectedPaths.length;
                    if (marked > 0) return "Selected " + marked + " items";
                    const it = bottomBarRoot.host.selectedItem;
                    if (!it) return "Selected 0 items";
                    return it.isDir ? ("Selected 1 folder (" + it.name + ")") : ("Selected 1 item (" + (it.sizeText || "0 B") + ")");
                }
                textFormat: Text.PlainText
                renderType: Text.QtRendering
                color: "#EFE0BE"
                font.family: bottomBarRoot.host.fontUi
                font.pixelSize: 11
                elide: Text.ElideRight
            }

            Text {
                text: "|"
                textFormat: Text.PlainText
                renderType: Text.QtRendering
                color: "#7D582E"
                font.pixelSize: 11
            }

            Text {
                text: "Total: " + bottomBarRoot.host.filteredItems.length + " Items, " + bottomBarRoot.host.folderCount() + " Folders"
                textFormat: Text.PlainText
                renderType: Text.QtRendering
                color: "#D9C398"
                font.family: bottomBarRoot.host.fontUi
                font.pixelSize: 11
            }

            Text {
                text: "|"
                textFormat: Text.PlainText
                renderType: Text.QtRendering
                color: "#7D582E"
                font.pixelSize: 11
            }

            Text {
                Layout.fillWidth: true
                text: "Connection: Runeforge Guild Archive (Connected)"
                textFormat: Text.PlainText
                renderType: Text.QtRendering
                color: "#C9AD88"
                font.family: bottomBarRoot.host.fontUi
                font.pixelSize: 11
                elide: Text.ElideRight
            }
        }

        Text {
            visible: bottomBarRoot.host.statusError === "" && bottomBarRoot.host.statusToast === ""
            text: "2× ЛКМ: Runeforge IDE"
            textFormat: Text.PlainText
            renderType: Text.QtRendering
            color: "#F5C754"
            font.family: bottomBarRoot.host.fontMono
            font.pixelSize: 10
            font.bold: true
        }
    }

    // Input Mode (mkdir / mkfile / rename)
    RowLayout {
        anchors.fill: parent
        anchors.topMargin: 2
        anchors.leftMargin: 12
        anchors.rightMargin: 12
        visible: bottomBarRoot.host.actionMode === "mkdir" || bottomBarRoot.host.actionMode === "mkfile" || bottomBarRoot.host.actionMode === "rename"
        spacing: 8

        Text {
            text: bottomBarRoot.host.actionMode === "mkdir"
                  ? "NEW FOLDER:"
                  : (bottomBarRoot.host.actionMode === "mkfile" ? "NEW DOCUMENT:" : "RENAME:")
            textFormat: Text.PlainText
            renderType: Text.QtRendering
            color: "#F5C754"
            font.family: bottomBarRoot.host.fontUi
            font.pixelSize: 11
            font.bold: true
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 22
            color: "#F3E7CC"
            border.width: 1
            border.color: "#C99955"

            TextInput {
                id: actionInput
                anchors.fill: parent
                anchors.leftMargin: 6
                anchors.rightMargin: 6
                verticalAlignment: TextInput.AlignVCenter
                color: "#26160B"
                font.family: bottomBarRoot.host.fontUi
                font.pixelSize: 11
                selectionColor: "#C99955"
                selectedTextColor: "#26160B"
                selectByMouse: true
                clip: true
                renderType: Text.QtRendering
                Keys.onReturnPressed: bottomBarRoot.host.commitAction()
                Keys.onEnterPressed: bottomBarRoot.host.commitAction()
                Keys.onEscapePressed: {
                    bottomBarRoot.host.actionMode = "";
                    if (bottomBarRoot.keyFocusTarget) bottomBarRoot.keyFocusTarget.forceActiveFocus();
                }
            }
        }

        Text {
            text: "Enter — OK  |  Esc — Cancel"
            textFormat: Text.PlainText
            renderType: Text.QtRendering
            color: "#D9C398"
            font.family: bottomBarRoot.host.fontUi
            font.pixelSize: 10
        }
    }

    // Incinerate / Trash Confirm Mode
    RowLayout {
        anchors.fill: parent
        anchors.topMargin: 2
        anchors.leftMargin: 12
        anchors.rightMargin: 12
        visible: bottomBarRoot.host.actionMode === "trash"
        spacing: 10

        Text {
            text: "\uf06d"
            textFormat: Text.PlainText
            renderType: Text.QtRendering
            color: "#FF8A7A"
            font.family: bottomBarRoot.host.fontMono
            font.pixelSize: 12
        }
        Text {
            Layout.fillWidth: true
            text: bottomBarRoot.host.selectedPaths.length > 0
                  ? ("Incinerate " + bottomBarRoot.host.selectedPaths.length + " marked item(s)? (Enter — Confirm, Esc — Cancel)")
                  : ("Incinerate '" + (bottomBarRoot.host.selectedItem ? bottomBarRoot.host.selectedItem.name : "") + "'? (Enter — Confirm, Esc — Cancel)")
            textFormat: Text.PlainText
            renderType: Text.QtRendering
            color: "#F9E6C8"
            font.family: bottomBarRoot.host.fontUi
            font.pixelSize: 11
            font.bold: true
            elide: Text.ElideRight
        }
    }
}
