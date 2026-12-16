import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import "../../../theme"
import "../../../services"
import ".."

Rectangle {
    required property var netRoot
    id: drawerContainer
    Layout.fillWidth: true
    Layout.preferredHeight: netRoot.activeDrawer !== "" ? 50 : 0
    visible: netRoot.activeDrawer !== ""
    enabled: netRoot.activeDrawer !== ""
    opacity: netRoot.activeDrawer !== "" ? 1.0 : 0.0
    radius: Theme.uiRad(8)
    color: Theme.uiCard
    border.width: 1
    border.color: Theme.uiBorder
    clip: true

    Behavior on opacity { NumberAnimation { duration: netRoot.animFast; easing.type: Easing.OutCubic } }

    // 1. Список соседних Wi-Fi сетей + Reset
    RowLayout {
        visible: netRoot.activeDrawer === "wifi"
        enabled: netRoot.activeDrawer === "wifi"
        anchors.fill: parent
        anchors.margins: 6
        spacing: netRoot.gridGap

        Row {
            spacing: 4
            Repeater {
                model: netRoot.nearbyNetworks
                delegate: Rectangle {
                    height: 36; width: netCol.implicitWidth + 12; radius: Theme.uiRad(6)
                    color: modelData.active ? Theme.uiAccent : (netItemHover.hovered ? Qt.alpha(Theme.uiAccent, 0.12) : Theme.uiElevated)
                    border.width: 1; border.color: (modelData.active || netItemHover.hovered) ? Theme.uiAccent : Theme.uiBorder
                    scale: netItemMa.pressed ? 0.94 : 1.0

                    Behavior on color { ColorAnimation { duration: netRoot.animFast } }
                    Behavior on border.color { ColorAnimation { duration: netRoot.animFast } }
                    Behavior on scale { NumberAnimation { duration: netRoot.animFast; easing.type: Easing.OutQuint } }

                    Column {
                        id: netCol
                        anchors.centerIn: parent
                        spacing: 1
                        Text { text: modelData.ssid; font.family: Theme.uiFontMono; font.pixelSize: 7; font.bold: true; color: modelData.active ? Theme.uiOnAccent : Theme.uiText }
                        Text { text: modelData.sig + "% · " + (modelData.sec || "OPEN"); font.family: Theme.uiFontMono; font.pixelSize: 7; color: modelData.active ? Theme.uiOnAccent : Theme.uiTextDim }
                    }

                    HoverHandler { id: netItemHover }
                    MouseArea {
                        id: netItemMa
                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                        onClicked: Quickshell.execDetached(["nmcli", "dev", "wifi", "connect", modelData.ssid])
                    }
                }
            }
        }

        Item { Layout.fillWidth: true }

        Rectangle {
            height: 36; width: 58; radius: Theme.uiRad(6)
            color: resetWifiHover.hovered ? Qt.alpha(Theme.uiAccent, 0.14) : Theme.uiElevated
            border.width: 1; border.color: resetWifiHover.hovered ? Theme.uiAccent : Theme.uiBorder
            scale: resetWifiMa.pressed ? 0.93 : 1.0

            Behavior on color { ColorAnimation { duration: netRoot.animFast } }
            Behavior on border.color { ColorAnimation { duration: netRoot.animFast } }
            Behavior on scale { NumberAnimation { duration: netRoot.animFast; easing.type: Easing.OutQuint } }

            Text { anchors.centerIn: parent; text: "󰑐 RESET"; font.family: Theme.uiFontMono; font.pixelSize: 7; font.bold: true; color: Theme.uiAccent }
            HoverHandler { id: resetWifiHover }
            MouseArea { id: resetWifiMa; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: netRoot.reconnectWifi() }
        }
    }

    // 2. Попиксельно чёткий QR-код + пароль Hotspot
    RowLayout {
        visible: netRoot.activeDrawer === "qr"
        enabled: netRoot.activeDrawer === "qr"
        anchors.fill: parent
        anchors.margins: 5
        spacing: 8

        Rectangle {
            visible: !netRoot.qrNoPsk && netRoot.qrMatrix.length > 0
            Layout.preferredWidth: 40
            Layout.preferredHeight: 40
            radius: Theme.uiRad(4)
            color: "#FFFFFF"
            clip: true

            Canvas {
                id: qrCanvas
                anchors.fill: parent
                anchors.margins: 2
                smooth: false
                antialiasing: false
                property var mat: netRoot.qrMatrix
                readonly property int n: (mat && mat.length) ? mat.length : 1
                canvasSize: Qt.size(n * 4, n * 4)

                onMatChanged: requestPaint()
                onVisibleChanged: if (visible) requestPaint()
                onPaint: {
                    let ctx = getContext("2d");
                    ctx.imageSmoothingEnabled = false;
                    ctx.fillStyle = "#FFFFFF";
                    ctx.fillRect(0, 0, canvasSize.width, canvasSize.height);
                    if (!mat || mat.length === 0) return;
                    let dim = mat.length;
                    ctx.fillStyle = "#000000";
                    for (let r = 0; r < dim; r++) {
                        for (let c = 0; c < dim; c++) {
                            if (mat[r][c]) ctx.fillRect(c * 4, r * 4, 4, 4);
                        }
                    }
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2
            Text {
                text: netRoot.qrNoPsk
                      ? ("NO PSK FOR " + netRoot.ssidName + " (802.1X / OPEN)")
                      : ("SCAN TO JOIN WI-FI (" + netRoot.ssidName + ")")
                font.family: Theme.uiFontMono; font.pixelSize: 8; font.bold: true; color: Theme.uiText
            }
            Text {
                text: "Hotspot Pass: " + netRoot.hotspotPass + " · ↓" + netRoot.todayRxText + " ↑" + netRoot.todayTxText
                font.family: Theme.uiFontMono; font.pixelSize: 7; color: Theme.uiTextDim
            }
        }

        Rectangle {
            height: 26; width: 62; radius: Theme.uiRad(6)
            color: newPassHover.hovered ? Qt.alpha(Theme.uiAccent, 0.15) : Theme.uiElevated
            border.width: 1; border.color: Theme.uiAccent
            scale: newPassMa.pressed ? 0.93 : 1.0

            Behavior on color { ColorAnimation { duration: netRoot.animFast } }
            Behavior on scale { NumberAnimation { duration: netRoot.animFast; easing.type: Easing.OutQuint } }

            Text { anchors.centerIn: parent; text: "NEW PASS"; font.family: Theme.uiFontMono; font.pixelSize: 7; font.bold: true; color: Theme.uiAccent }
            HoverHandler { id: newPassHover }
            MouseArea { id: newPassMa; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: netRoot.regenHotspotPass() }
        }
    }

    // 3. Сетка скрытых сетевых и DevOps утилит
    GridLayout {
        visible: netRoot.activeDrawer === "dev"
        enabled: netRoot.activeDrawer === "dev"
        anchors.fill: parent
        anchors.margins: 5
        columns: 6
        rowSpacing: 4
        columnSpacing: 4

        Repeater {
            model: [
                { lbl: netRoot.hotspotActive ? "HS:ON" : "HOTSPOT", act: () => netRoot.toggleHotspot(), on: netRoot.hotspotActive },
                { lbl: netRoot.isMetered ? "MTR:ON" : "METER", act: () => netRoot.toggleMetered(), on: netRoot.isMetered },
                { lbl: netRoot.proxyActive ? "PRX:ON" : "PROXY", act: () => netRoot.toggleProxy(), on: netRoot.proxyActive },
                { lbl: netRoot.gitProxyActive ? "GIT:PRX" : "GIT:DIR", act: () => netRoot.toggleGitProxy(), on: netRoot.gitProxyActive },
                { lbl: netRoot.killSwitchActive ? "KILL:ON" : "KILLSW", act: () => netRoot.toggleKillSwitch(), on: netRoot.killSwitchActive },
                { lbl: "HEAL", act: () => netRoot.runAutoHeal(), on: false },
                { lbl: "PORTAL", act: () => Quickshell.execDetached(["xdg-open", netRoot.portalUrl]), on: netRoot.captivePortalDetected },
                { lbl: "MAC SPOOF", act: () => netRoot.spoofMacAddress(), on: false },
                { lbl: "ADB WIFI", act: () => netRoot.connectAdbWifi(), on: false },
                { lbl: "TUNNEL:3K", act: () => netRoot.startQuickTunnel(), on: false },
                { lbl: "SEND URL", act: () => netRoot.sendClipboardToPhone(), on: false },
                { lbl: "DIAG COPY", act: () => netRoot.exportDiagnostics(), on: false }
            ]
            delegate: Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 18
                radius: Theme.uiRad(5)
                color: modelData.on ? Theme.uiAccent : (devCellHover.hovered ? Qt.alpha(Theme.uiAccent, 0.14) : Theme.uiElevated)
                border.width: 1
                border.color: (modelData.on || devCellHover.hovered) ? Theme.uiAccent : Theme.uiBorder
                scale: devCellMa.pressed ? 0.92 : 1.0

                Behavior on color { ColorAnimation { duration: netRoot.animFast } }
                Behavior on border.color { ColorAnimation { duration: netRoot.animFast } }
                Behavior on scale { NumberAnimation { duration: netRoot.animFast; easing.type: Easing.OutQuint } }

                Text {
                    anchors.centerIn: parent
                    text: modelData.lbl
                    font.family: Theme.uiFontMono; font.pixelSize: 7; font.bold: true
                    color: modelData.on ? Theme.uiOnAccent : Theme.uiText
                }

                HoverHandler { id: devCellHover }
                MouseArea { id: devCellMa; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: modelData.act() }
            }
        }
    }
}
