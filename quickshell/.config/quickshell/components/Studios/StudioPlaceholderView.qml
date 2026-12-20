// =========================================================================
// [UI] STUDIO PLACEHOLDER VIEW — Phase 1 Host View (Replaced in Phases 2-4)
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
                    color: Theme.uiText
                    font.family: Theme.uiFontDisplay
                    font.pixelSize: 18
                    font.bold: true
                }
                Text {
                    Layout.fillWidth: true
                    text: placeholderRoot.meta ? placeholderRoot.meta.desc : ""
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
                        return "Пустой холст (готово к подключению движка в следующей фазе)";
                    }
                    color: Theme.uiText
                    font.family: Theme.uiFontMono
                    font.pixelSize: 12
                    wrapMode: Text.WrapAnywhere
                }
            }
        }

        // Missing CLI dependency card (shown cleanly if external tool not installed)
        StudioDepCard {
            studioId: StudioRouter.activeStudioId
        }

        // Quick action buttons
        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Rectangle {
                visible: StudioRouter.activePath !== "" && EditorService.isLikelyEditableFile(StudioRouter.activePath, "")
                Layout.preferredHeight: 30
                Layout.preferredWidth: openCodeTxt.implicitWidth + 20
                radius: Theme.uiRad(8)
                color: openCodeM.containsMouse ? Qt.alpha(Theme.uiAccent, 0.25) : Qt.alpha(Theme.uiAccent, 0.14)
                border.width: 1
                border.color: Qt.alpha(Theme.uiAccent, 0.6)
                Text {
                    id: openCodeTxt
                    anchors.centerIn: parent
                    text: "Открыть в CodeEditor"
                    color: Theme.uiAccent
                    font.family: Theme.uiFontDisplay
                    font.pixelSize: 11
                    font.bold: true
                }
                MouseArea {
                    id: openCodeM
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: StudioRouter.switchPeerStudio("CodeEditor")
                }
            }

            Rectangle {
                visible: StudioRouter.navStack.length > 0
                Layout.preferredHeight: 30
                Layout.preferredWidth: backBtnTxt.implicitWidth + 20
                radius: Theme.uiRad(8)
                color: backBtnM.containsMouse ? Qt.alpha(Theme.uiText, 0.12) : Qt.alpha(Theme.uiText, 0.06)
                border.width: 1
                border.color: Theme.uiBorder
                Text {
                    id: backBtnTxt
                    anchors.centerIn: parent
                    text: "← Назад (Esc)"
                    color: Theme.uiText
                    font.family: Theme.uiFontDisplay
                    font.pixelSize: 11
                    font.weight: Font.Medium
                }
                MouseArea {
                    id: backBtnM
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: StudioRouter.goBack()
                }
            }
        }
    }
}
