pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../../theme"

Rectangle {
    id: updateDrawer
    required property var devxRoot
    readonly property var sty: devxRoot.sty

    readonly property bool hasUpdate: devxRoot.riceUpdatesCount > 0
    readonly property bool isBusy: devxRoot.riceUpdateStatus === "checking" || devxRoot.riceUpdateStatus === "updating"
    readonly property color accentCol: {
        if (devxRoot.riceUpdateStatus === "error") return updateDrawer.sty.dangerSolid;
        if (devxRoot.riceUpdateStatus === "updated" || devxRoot.riceUpdateStatus === "up_to_date") return updateDrawer.sty.successSolid;
        if (hasUpdate) return updateDrawer.sty.warningSolid;
        return updateDrawer.sty.accent;
    }

    radius: updateDrawer.sty.rad(8)
    color: updateDrawer.sty.card
    border.width: 1
    border.color: accentCol
    clip: true

    Behavior on border.color { enabled: updateDrawer.sty.allowAnims; ColorAnimation { duration: updateDrawer.devxRoot.animFast } }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 8
        anchors.rightMargin: 8
        spacing: updateDrawer.devxRoot.gridGap

        Rectangle {
            Layout.preferredWidth: 7
            Layout.preferredHeight: 7
            radius: 3.5
            color: updateDrawer.accentCol
            Behavior on color { enabled: updateDrawer.sty.allowAnims; ColorAnimation { duration: updateDrawer.devxRoot.animFast } }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 1

            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                Text {
                    text: {
                        if (updateDrawer.devxRoot.riceUpdateStatus === "checking") return "CHECKING GITHUB...";
                        if (updateDrawer.devxRoot.riceUpdateStatus === "updating") return "STASH • PULL • REBUILD...";
                        if (updateDrawer.devxRoot.riceUpdateStatus === "updated")  return "DEVX-DESK UPDATED OK";
                        if (updateDrawer.devxRoot.riceUpdateStatus === "error")    return "PATCH ERROR";
                        if (updateDrawer.devxRoot.riceUpdatesCount > 0)            return "NEW PATCH AVAILABLE (+" + updateDrawer.devxRoot.riceUpdatesCount + ")";
                        if (updateDrawer.devxRoot.riceUpdateStatus === "up_to_date") return "DEVX-DESK UP TO DATE";
                        return "DEVX-DESK OTA PATCHES";
                    }
                    textFormat: Text.PlainText
                    renderType: Text.QtRendering
                    font.family: updateDrawer.sty.fontMono
                    font.pixelSize: 8
                    font.bold: true
                    color: updateDrawer.accentCol
                }
                Text {
                    visible: updateDrawer.devxRoot.riceLocalSha !== ""
                    text: updateDrawer.devxRoot.riceLocalSha + (updateDrawer.devxRoot.riceUpdatesCount > 0 && updateDrawer.devxRoot.riceRemoteSha !== "" ? (" → " + updateDrawer.devxRoot.riceRemoteSha) : "")
                    textFormat: Text.PlainText
                    renderType: Text.QtRendering
                    font.family: updateDrawer.sty.fontMono
                    font.pixelSize: 7
                    color: updateDrawer.sty.textDim
                }
            }

            Text {
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: updateDrawer.devxRoot.riceUpdateError !== ""
                      ? updateDrawer.devxRoot.riceUpdateError
                      : (updateDrawer.devxRoot.riceUpdateDetail !== ""
                         ? (updateDrawer.devxRoot.riceLatestPatchMsg !== ""
                            ? (updateDrawer.devxRoot.riceLatestPatchMsg + " • " + updateDrawer.devxRoot.riceUpdateDetail)
                            : updateDrawer.devxRoot.riceUpdateDetail)
                         : (updateDrawer.devxRoot.riceLatestPatchMsg !== ""
                            ? updateDrawer.devxRoot.riceLatestPatchMsg
                            : "github.com/ToxicStyle-DevXplorer/DevX-Desk"))
                textFormat: Text.PlainText
                renderType: Text.QtRendering
                font.family: updateDrawer.sty.fontMono
                font.pixelSize: 7
                color: updateDrawer.devxRoot.riceUpdateError !== "" ? updateDrawer.sty.danger : updateDrawer.sty.textDim
            }
        }

        Rectangle {
            Layout.preferredWidth: 50
            Layout.preferredHeight: 24
            radius: updateDrawer.sty.rad(6)
            color: chkHover.hovered ? Qt.alpha(updateDrawer.sty.accent, 0.16) : updateDrawer.sty.elevated
            border.width: 1
            border.color: chkHover.hovered ? updateDrawer.sty.accent : updateDrawer.sty.border
            opacity: updateDrawer.isBusy ? 0.5 : 1.0
            scale: chkMa.pressed ? 0.92 : 1.0
            Behavior on color { enabled: updateDrawer.sty.allowAnims; ColorAnimation { duration: updateDrawer.devxRoot.animFast } }
            Behavior on scale { enabled: updateDrawer.sty.allowAnims; NumberAnimation { duration: updateDrawer.devxRoot.animFast; easing.type: Easing.OutQuint } }

            Text {
                anchors.fill: parent
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                text: "󰑓 CHK"
                textFormat: Text.PlainText
                font.family: updateDrawer.sty.fontMono; font.pixelSize: 7; font.bold: true
                color: chkHover.hovered ? updateDrawer.sty.accent : updateDrawer.sty.text
            }
            HoverHandler { id: chkHover }
            MouseArea {
                id: chkMa
                anchors.fill: parent
                hoverEnabled: false
                enabled: !updateDrawer.isBusy
                cursorShape: Qt.PointingHandCursor
                onClicked: updateDrawer.devxRoot.checkRiceUpdates(true)
            }
        }

        Rectangle {
            Layout.preferredWidth: 66
            Layout.preferredHeight: 24
            radius: updateDrawer.sty.rad(6)
            color: updateDrawer.isBusy
                   ? updateDrawer.sty.elevated
                   : (updateDrawer.hasUpdate ? updateDrawer.sty.accent : (updHover.hovered ? Qt.alpha(updateDrawer.sty.accent, 0.20) : updateDrawer.sty.elevated))
            border.width: 1
            border.color: updateDrawer.hasUpdate ? updateDrawer.sty.accent : (updHover.hovered ? updateDrawer.sty.accent : updateDrawer.sty.border)
            opacity: updateDrawer.isBusy ? 0.55 : 1.0
            scale: updMa.pressed ? 0.92 : 1.0
            Behavior on color { enabled: updateDrawer.sty.allowAnims; ColorAnimation { duration: updateDrawer.devxRoot.animFast } }
            Behavior on scale { enabled: updateDrawer.sty.allowAnims; NumberAnimation { duration: updateDrawer.devxRoot.animFast; easing.type: Easing.OutQuint } }

            Text {
                anchors.fill: parent
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                text: updateDrawer.devxRoot.riceUpdateStatus === "updating"
                      ? "SYNC..."
                      : (updateDrawer.hasUpdate ? "󰚰 PATCH" : "󰚰 UPDATE")
                textFormat: Text.PlainText
                font.family: updateDrawer.sty.fontMono; font.pixelSize: 7; font.bold: true
                color: (!updateDrawer.isBusy && updateDrawer.hasUpdate) ? updateDrawer.sty.onAccent : (updHover.hovered ? updateDrawer.sty.accent : updateDrawer.sty.text)
            }
            HoverHandler { id: updHover }
            MouseArea {
                id: updMa
                anchors.fill: parent
                hoverEnabled: false
                enabled: !updateDrawer.isBusy
                cursorShape: Qt.PointingHandCursor
                onClicked: updateDrawer.devxRoot.applyRiceUpdate()
            }
        }
    }
}
