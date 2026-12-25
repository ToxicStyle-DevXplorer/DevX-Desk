pragma ComponentBehavior: Bound
// =========================================================================
// [UI] STUDIO PLACEHOLDER VIEW — Fallback Host View
// Shows active studio info, loaded file / payload, StudioDepCard & peer jump.
// =========================================================================
import QtQuick
import QtQuick.Layouts
import "../../theme"
import "../../services"

Item {
    id: placeholderRoot
    anchors.fill: parent

    readonly property var meta: StudioRouter.studioMeta(StudioRouter.activeStudioId)

    ColumnLayout {
        anchors.centerIn: parent
        width: Math.min(parent.width - 56, 560)
        spacing: 14

        RowLayout {
            Layout.fillWidth: true
            spacing: 12

            Rectangle {
                Layout.preferredWidth: 44
                Layout.preferredHeight: 44
                radius: Theme.uiRad(12)
                color: Qt.alpha(Theme.uiAccent, 0.16)
                border.width: 1
                border.color: Qt.alpha(Theme.uiAccent, 0.55)
                Text {
                    anchors.centerIn: parent
                    text: placeholderRoot.meta ? placeholderRoot.meta.icon : "\uf0ad"
                    textFormat: Text.PlainText
                    color: Theme.uiAccent
                    font.family: Theme.uiFontMono
                    font.pixelSize: 18
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2
                Text {
                    Layout.fillWidth: true
                    text: placeholderRoot.meta ? placeholderRoot.meta.name : StudioRouter.activeStudioId
                    textFormat: Text.PlainText
                    color: Theme.uiText
                    font.family: Theme.uiFontDisplay
                    font.pixelSize: 18
                    font.bold: true
                }
                Text {
                    Layout.fillWidth: true
                    text: placeholderRoot.meta ? placeholderRoot.meta.desc : ""
                    textFormat: Text.PlainText
                    color: Theme.uiTextDim
                    font.family: Theme.uiFontDisplay
                    font.pixelSize: 12
                }
            }
        }

        // Active target path or payload card
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: infoCol.implicitHeight + 22
            radius: Theme.uiRad(10)
            color: Theme.uiCard
            border.width: 1
            border.color: Theme.uiBorder

            ColumnLayout {
                id: infoCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.margins: 12
                spacing: 6

                Text {
                    text: "АКТИВНЫЙ ФАЙЛ / КОНТЕКСТ"
                    textFormat: Text.PlainText
                    color: Theme.uiTextDim
                    font.family: Theme.uiFontMono
                    font.pixelSize: 9
                    font.bold: true
                }
                Text {
                    Layout.fillWidth: true
                    text: {
                        if (StudioRouter.activePath !== "") return StudioRouter.shortenPath(StudioRouter.activePath);
                        if (StudioRouter.activePayload && StudioRouter.activePayload.fromCodeEditor) {
                            return "Блок из CodeEditor (" + (StudioRouter.activePayload.lang || "text") + ", " + (StudioRouter.activePayload.blockText || "").length + " симв.)";
                        }
                        if (StudioRouter.activePayload && StudioRouter.activePayload.mode === "pack") {
                            return "Упаковка в новый архив (" + ((StudioRouter.activePayload.files || []).length) + " файлов)";
                        }
                        return "Пустой холст";
                    }
                    textFormat: Text.PlainText
                    color: Theme.uiText
                    font.family: Theme.uiFontMono
                    font.pixelSize: 12
                    wrapMode: Text.Wrap
                }
            }
        }

        StudioDepCard {
            studioId: StudioRouter.activeStudioId
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            StudioButton_UX {
                visible: StudioRouter.activePath !== "" && EditorService.isLikelyEditableFile(StudioRouter.activePath, "")
                implicitHeight: 30
                active: true
                label: "Открыть в CodeEditor"
                onTriggered: StudioRouter.switchPeerStudio("CodeEditor")
            }

            StudioButton_UX {
                visible: StudioRouter.navStack.length > 0
                implicitHeight: 30
                label: "← Назад (Esc)"
                onTriggered: StudioRouter.goBack()
            }
        }
    }
}
