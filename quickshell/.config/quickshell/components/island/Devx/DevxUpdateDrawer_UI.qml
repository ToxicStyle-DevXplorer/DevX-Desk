// =========================================================================
// [UI] DEVX ISLAND — OPT-IN GITHUB OTA PATCH & UPDATE DRAWER
// Shows DevX-Desk patch status (local vs GitHub), latest commit summary,
// and explicit CHECK / UPDATE buttons for users running this rice
// =========================================================================
import QtQuick
import QtQuick.Layouts
import Quickshell
import "../../../theme"
import "../../../services"
import ".."

Rectangle {
    id: updateDrawer
    required property var devxRoot

    readonly property bool isOpen: devxRoot.activeDrawer === "update"
    readonly property bool hasUpdate: devxRoot.riceUpdatesCount > 0
    readonly property bool isBusy: devxRoot.riceUpdateStatus === "checking" || devxRoot.riceUpdateStatus === "updating"
    readonly property color accentCol: {
        if (devxRoot.riceUpdateStatus === "error") return "#F43F5E";
        if (devxRoot.riceUpdateStatus === "updated" || devxRoot.riceUpdateStatus === "up_to_date") return "#22C55E";
        if (hasUpdate) return "#F59E0B";
        return Theme.uiAccent;
    }

    Layout.fillWidth: true
    Layout.preferredHeight: isOpen ? 44 : 0
    visible: opacity > 0.01
    enabled: isOpen
    opacity: isOpen ? 1.0 : 0.0
    radius: Theme.uiRad(8)
    color: Theme.uiCard
    border.width: 1
    border.color: accentCol
    clip: true

    Behavior on opacity { NumberAnimation { duration: devxRoot.animFast; easing.type: Easing.OutCubic } }
    Behavior on border.color { ColorAnimation { duration: devxRoot.animFast } }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 8
        anchors.rightMargin: 8
        spacing: devxRoot.gridGap
        opacity: updateDrawer.isOpen ? 1.0 : 0.0
        transform: Translate {
            y: updateDrawer.isOpen ? 0 : -4
            Behavior on y { NumberAnimation { duration: devxRoot.animSmooth; easing.type: Easing.OutQuint } }
        }
        Behavior on opacity { NumberAnimation { duration: devxRoot.animFast } }

        // Status dot
        Rectangle {
            width: 7; height: 7; radius: 3.5
            color: updateDrawer.accentCol
            Behavior on color { ColorAnimation { duration: devxRoot.animFast } }
        }

        // Patch info column
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 1

            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                Text {
                    text: {
                        if (devxRoot.riceUpdateStatus === "checking") return "CHECKING GITHUB...";
                        if (devxRoot.riceUpdateStatus === "updating") return "DOWNLOADING & APPLYING PATCH...";
                        if (devxRoot.riceUpdateStatus === "updated")  return "DEVX-DESK UPDATED OK";
                        if (devxRoot.riceUpdateStatus === "error")    return "PATCH ERROR";
                        if (devxRoot.riceUpdatesCount > 0)            return "NEW PATCH AVAILABLE (+" + devxRoot.riceUpdatesCount + ")";
                        if (devxRoot.riceUpdateStatus === "up_to_date") return "DEVX-DESK UP TO DATE";
                        return "DEVX-DESK OTA PATCHES";
                    }
                    font.family: Theme.uiFontMono
                    font.pixelSize: 8
                    font.bold: true
                    color: updateDrawer.accentCol
                }
                Text {
                    visible: devxRoot.riceLocalSha !== ""
                    text: devxRoot.riceLocalSha + (devxRoot.riceUpdatesCount > 0 && devxRoot.riceRemoteSha !== "" ? (" → " + devxRoot.riceRemoteSha) : "")
                    font.family: Theme.uiFontMono
                    font.pixelSize: 7
                    color: Theme.uiTextDim
                }
            }

            Text {
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: devxRoot.riceUpdateError !== ""
                      ? devxRoot.riceUpdateError
                      : (devxRoot.riceLatestPatchMsg !== ""
                         ? devxRoot.riceLatestPatchMsg
                         : "github.com/ToxicStyle-DevXplorer/DevX-Desk")
                font.family: Theme.uiFontMono
                font.pixelSize: 7
                color: devxRoot.riceUpdateError !== "" ? "#FCA5A5" : Theme.uiTextDim
            }
        }

        // Opt-in CHECK button
        Rectangle {
            Layout.preferredWidth: 50
            Layout.preferredHeight: 24
            radius: Theme.uiRad(6)
            color: chkHover.hovered ? Qt.alpha(Theme.uiAccent, 0.16) : Theme.uiElevated
            border.width: 1
            border.color: chkHover.hovered ? Theme.uiAccent : Theme.uiBorder
            opacity: updateDrawer.isBusy ? 0.5 : 1.0
            scale: chkMa.pressed ? 0.92 : 1.0
            Behavior on color { ColorAnimation { duration: devxRoot.animFast } }
            Behavior on scale { NumberAnimation { duration: devxRoot.animFast; easing.type: Easing.OutQuint } }

            Text {
                anchors.centerIn: parent
                text: "󰑓 CHK"
                font.family: Theme.uiFontMono; font.pixelSize: 7; font.bold: true
                color: chkHover.hovered ? Theme.uiAccent : Theme.uiText
            }
            HoverHandler { id: chkHover }
            MouseArea {
                id: chkMa
                anchors.fill: parent
                enabled: !updateDrawer.isBusy
                cursorShape: Qt.PointingHandCursor
                onClicked: devxRoot.checkRiceUpdates(true)
            }
        }

        // Opt-in APPLY PATCH / UPDATE button
        Rectangle {
            Layout.preferredWidth: 66
            Layout.preferredHeight: 24
            radius: Theme.uiRad(6)
            color: updateDrawer.isBusy
                   ? Theme.uiElevated
                   : (updateDrawer.hasUpdate ? Theme.uiAccent : (updHover.hovered ? Qt.alpha(Theme.uiAccent, 0.20) : Theme.uiElevated))
            border.width: 1
            border.color: updateDrawer.hasUpdate ? Theme.uiAccent : (updHover.hovered ? Theme.uiAccent : Theme.uiBorder)
            opacity: updateDrawer.isBusy ? 0.55 : 1.0
            scale: updMa.pressed ? 0.92 : 1.0
            Behavior on color { ColorAnimation { duration: devxRoot.animFast } }
            Behavior on scale { NumberAnimation { duration: devxRoot.animFast; easing.type: Easing.OutQuint } }

            Text {
                anchors.centerIn: parent
                text: devxRoot.riceUpdateStatus === "updating"
                      ? "SYNC..."
                      : (updateDrawer.hasUpdate ? "󰚰 PATCH" : "󰚰 UPDATE")
                font.family: Theme.uiFontMono; font.pixelSize: 7; font.bold: true
                color: (!updateDrawer.isBusy && updateDrawer.hasUpdate) ? Theme.uiOnAccent : (updHover.hovered ? Theme.uiAccent : Theme.uiText)
            }
            HoverHandler { id: updHover }
            MouseArea {
                id: updMa
                anchors.fill: parent
                enabled: !updateDrawer.isBusy
                cursorShape: Qt.PointingHandCursor
                onClicked: devxRoot.applyRiceUpdate()
            }
        }
    }
}
