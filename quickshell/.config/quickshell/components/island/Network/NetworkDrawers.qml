pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import "../../../theme"

Rectangle {
    id: drawerContainer
    required property var netRoot
    readonly property var sty: netRoot.sty
    radius: drawerContainer.sty.rad(8)
    color: drawerContainer.sty.card
    border.width: 1
    border.color: drawerContainer.sty.border
    clip: true

    // Статичная модель 12 DevOps/сетевых утилит (0 пересозданий делегатов при клике!)
    readonly property var devToolsSpec: [
        { id: "hs",     offLbl: "HOTSPOT",   onLbl: "HS:ON" },
        { id: "mtr",    offLbl: "METER",     onLbl: "MTR:ON" },
        { id: "prx",    offLbl: "PROXY",     onLbl: "PRX:ON" },
        { id: "gitprx", offLbl: "GIT:DIR",   onLbl: "GIT:PRX" },
        { id: "kill",   offLbl: "KILLSW",    onLbl: "KILL:ON" },
        { id: "heal",   offLbl: "HEAL",      onLbl: "HEAL" },
        { id: "portal", offLbl: "PORTAL",    onLbl: "PORTAL" },
        { id: "mac",    offLbl: "MAC SPOOF", onLbl: "MAC SPOOF" },
        { id: "adb",    offLbl: "ADB WIFI",  onLbl: "ADB WIFI" },
        { id: "tunnel", offLbl: "TUNNEL:3K", onLbl: "TUNNEL:3K" },
        { id: "clip",   offLbl: "SEND URL",  onLbl: "SEND URL" },
        { id: "diag",   offLbl: "DIAG COPY", onLbl: "DIAG COPY" }
    ]

    function isToolOn(tid: string): bool {
        if (tid === "hs") return netRoot.hotspotActive;
        if (tid === "mtr") return netRoot.isMetered;
        if (tid === "prx") return netRoot.proxyActive;
        if (tid === "gitprx") return netRoot.gitProxyActive;
        if (tid === "kill") return netRoot.killSwitchActive;
        if (tid === "portal") return netRoot.captivePortalDetected;
        return false;
    }

    function runTool(tid: string): void {
        if (tid === "hs") netRoot.toggleHotspot();
        else if (tid === "mtr") netRoot.toggleMetered();
        else if (tid === "prx") netRoot.toggleProxy();
        else if (tid === "gitprx") netRoot.toggleGitProxy();
        else if (tid === "kill") netRoot.toggleKillSwitch();
        else if (tid === "heal") netRoot.runAutoHeal();
        else if (tid === "portal") Quickshell.execDetached(["xdg-open", netRoot.portalUrl]);
        else if (tid === "mac") netRoot.spoofMacAddress();
        else if (tid === "adb") netRoot.connectAdbWifi();
        else if (tid === "tunnel") netRoot.startQuickTunnel();
        else if (tid === "clip") netRoot.sendClipboardToPhone();
        else if (tid === "diag") netRoot.exportDiagnostics();
    }

    // Один ленивый Loader для 3 режимов дровера (wifi / qr / dev)
    Loader {
        anchors.fill: parent
        sourceComponent: drawerContainer.netRoot.activeDrawer === "wifi"
                         ? wifiDrawerComp
                         : (drawerContainer.netRoot.activeDrawer === "qr"
                            ? qrDrawerComp
                            : (drawerContainer.netRoot.activeDrawer === "dev" ? devDrawerComp : null))
    }

    // 1. Список соседних Wi-Fi сетей + Reset
    Component {
        id: wifiDrawerComp
        RowLayout {
            anchors.fill: parent
            anchors.margins: 6
            spacing: drawerContainer.netRoot.gridGap

            Row {
                spacing: 4
                Repeater {
                    model: drawerContainer.netRoot.nearbyNetworks
                    delegate: Rectangle {
                        id: netChip
                        required property var modelData
                        height: 36; width: netCol.implicitWidth + 12; radius: drawerContainer.sty.rad(6)
                        color: modelData.active ? drawerContainer.sty.accent : (netItemHover.hovered ? Qt.alpha(drawerContainer.sty.accent, 0.12) : drawerContainer.sty.elevated)
                        border.width: 1; border.color: (modelData.active || netItemHover.hovered) ? drawerContainer.sty.accent : drawerContainer.sty.border
                        scale: netItemMa.pressed ? 0.94 : 1.0

                        Behavior on color { enabled: drawerContainer.sty.allowAnims; ColorAnimation { duration: drawerContainer.netRoot.animFast } }
                        Behavior on border.color { enabled: drawerContainer.sty.allowAnims; ColorAnimation { duration: drawerContainer.netRoot.animFast } }
                        Behavior on scale { enabled: drawerContainer.sty.allowAnims; NumberAnimation { duration: drawerContainer.netRoot.animFast; easing.type: Easing.OutQuint } }

                        Column {
                            id: netCol
                            anchors.centerIn: parent
                            spacing: 1
                            Text {
                                text: netChip.modelData.ssid
                                textFormat: Text.PlainText
                                font.family: drawerContainer.sty.fontMono; font.pixelSize: 7; font.bold: true
                                color: netChip.modelData.active ? drawerContainer.sty.onAccent : drawerContainer.sty.text
                            }
                            Text {
                                text: netChip.modelData.sig + "% · " + (netChip.modelData.sec || "OPEN")
                                textFormat: Text.PlainText
                                font.family: drawerContainer.sty.fontMono; font.pixelSize: 7
                                color: netChip.modelData.active ? drawerContainer.sty.onAccent : drawerContainer.sty.textDim
                            }
                        }

                        HoverHandler { id: netItemHover }
                        MouseArea {
                            id: netItemMa
                            anchors.fill: parent; hoverEnabled: false; cursorShape: Qt.PointingHandCursor
                            onClicked: Quickshell.execDetached(["nmcli", "dev", "wifi", "connect", netChip.modelData.ssid])
                        }
                    }
                }
            }

            Item { Layout.fillWidth: true }

            Rectangle {
                Layout.preferredHeight: 36
                Layout.preferredWidth: 58
                radius: drawerContainer.sty.rad(6)
                color: resetWifiHover.hovered ? Qt.alpha(drawerContainer.sty.accent, 0.14) : drawerContainer.sty.elevated
                border.width: 1; border.color: resetWifiHover.hovered ? drawerContainer.sty.accent : drawerContainer.sty.border
                scale: resetWifiMa.pressed ? 0.93 : 1.0

                Behavior on color { enabled: drawerContainer.sty.allowAnims; ColorAnimation { duration: drawerContainer.netRoot.animFast } }
                Behavior on border.color { enabled: drawerContainer.sty.allowAnims; ColorAnimation { duration: drawerContainer.netRoot.animFast } }
                Behavior on scale { enabled: drawerContainer.sty.allowAnims; NumberAnimation { duration: drawerContainer.netRoot.animFast; easing.type: Easing.OutQuint } }

                Text {
                    anchors.fill: parent
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    text: "󰑐 RESET"
                    textFormat: Text.PlainText
                    font.family: drawerContainer.sty.fontMono; font.pixelSize: 7; font.bold: true; color: drawerContainer.sty.accent
                }
                HoverHandler { id: resetWifiHover }
                MouseArea { id: resetWifiMa; anchors.fill: parent; hoverEnabled: false; cursorShape: Qt.PointingHandCursor; onClicked: drawerContainer.netRoot.reconnectWifi() }
            }
        }
    }

    // 2. Попиксельно чёткий QR-код + пароль Hotspot
    Component {
        id: qrDrawerComp
        RowLayout {
            anchors.fill: parent
            anchors.margins: 5
            spacing: 8

            Rectangle {
                visible: !drawerContainer.netRoot.qrNoPsk && drawerContainer.netRoot.qrMatrix.length > 0
                Layout.preferredWidth: 40
                Layout.preferredHeight: 40
                radius: drawerContainer.sty.rad(4)
                color: "#FFFFFF"
                clip: true

                Canvas {
                    id: qrCanvas
                    anchors.fill: parent
                    anchors.margins: 2
                    smooth: false
                    antialiasing: false
                    renderStrategy: Canvas.Cooperative
                    layer.enabled: true
                    property var mat: drawerContainer.netRoot.qrMatrix
                    readonly property int n: (mat && mat.length) ? mat.length : 1
                    canvasSize: Qt.size(n * 4, n * 4)

                    onMatChanged: if (visible) requestPaint()
                    onVisibleChanged: if (visible) requestPaint()
                    onPaint: {
                        if (!visible || !mat || mat.length === 0) return;
                        let ctx = getContext("2d");
                        ctx.imageSmoothingEnabled = false;
                        ctx.fillStyle = "#FFFFFF";
                        ctx.fillRect(0, 0, canvasSize.width, canvasSize.height);
                        let dim = mat.length;
                        ctx.fillStyle = "#000000";
                        for (let r = 0; r < dim; r++) {
                            let row = mat[r];
                            if (!row) continue;
                            for (let c = 0; c < row.length; c++) {
                                if (row[c]) ctx.fillRect(c * 4, r * 4, 4, 4);
                            }
                        }
                    }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2
                Text {
                    text: drawerContainer.netRoot.qrNoPsk
                          ? ("NO PSK FOR " + drawerContainer.netRoot.ssidName + " (802.1X / OPEN)")
                          : ("SCAN TO JOIN WI-FI (" + drawerContainer.netRoot.ssidName + ")")
                    textFormat: Text.PlainText
                    font.family: drawerContainer.sty.fontMono; font.pixelSize: 8; font.bold: true; color: drawerContainer.sty.text
                }
                Text {
                    text: "Hotspot Pass: " + drawerContainer.netRoot.hotspotPass + " · ↓" + drawerContainer.netRoot.todayRxText + " ↑" + drawerContainer.netRoot.todayTxText
                    textFormat: Text.PlainText
                    font.family: drawerContainer.sty.fontMono; font.pixelSize: 7; color: drawerContainer.sty.textDim
                }
            }

            Rectangle {
                Layout.preferredHeight: 26
                Layout.preferredWidth: 62
                radius: drawerContainer.sty.rad(6)
                color: newPassHover.hovered ? Qt.alpha(drawerContainer.sty.accent, 0.15) : drawerContainer.sty.elevated
                border.width: 1; border.color: drawerContainer.sty.accent
                scale: newPassMa.pressed ? 0.93 : 1.0

                Behavior on color { enabled: drawerContainer.sty.allowAnims; ColorAnimation { duration: drawerContainer.netRoot.animFast } }
                Behavior on scale { enabled: drawerContainer.sty.allowAnims; NumberAnimation { duration: drawerContainer.netRoot.animFast; easing.type: Easing.OutQuint } }

                Text {
                    anchors.fill: parent
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    text: "NEW PASS"
                    textFormat: Text.PlainText
                    font.family: drawerContainer.sty.fontMono; font.pixelSize: 7; font.bold: true; color: drawerContainer.sty.accent
                }
                HoverHandler { id: newPassHover }
                MouseArea { id: newPassMa; anchors.fill: parent; hoverEnabled: false; cursorShape: Qt.PointingHandCursor; onClicked: drawerContainer.netRoot.regenHotspotPass() }
            }
        }
    }

    // 3. Сетка скрытых сетевых и DevOps утилит (статичная модель, 0 пересозданий)
    Component {
        id: devDrawerComp
        GridLayout {
            anchors.fill: parent
            anchors.margins: 5
            columns: 6
            rowSpacing: 4
            columnSpacing: 4

            Repeater {
                model: drawerContainer.devToolsSpec
                delegate: Rectangle {
                    id: devCell
                    required property var modelData
                    readonly property bool isOn: drawerContainer.isToolOn(modelData.id)
                    Layout.fillWidth: true
                    Layout.preferredHeight: 18
                    radius: drawerContainer.sty.rad(5)
                    color: isOn ? drawerContainer.sty.accent : (devCellHover.hovered ? Qt.alpha(drawerContainer.sty.accent, 0.14) : drawerContainer.sty.elevated)
                    border.width: 1
                    border.color: (isOn || devCellHover.hovered) ? drawerContainer.sty.accent : drawerContainer.sty.border
                    scale: devCellMa.pressed ? 0.92 : 1.0

                    Behavior on color { enabled: drawerContainer.sty.allowAnims; ColorAnimation { duration: drawerContainer.netRoot.animFast } }
                    Behavior on border.color { enabled: drawerContainer.sty.allowAnims; ColorAnimation { duration: drawerContainer.netRoot.animFast } }
                    Behavior on scale { enabled: drawerContainer.sty.allowAnims; NumberAnimation { duration: drawerContainer.netRoot.animFast; easing.type: Easing.OutQuint } }

                    Text {
                        anchors.fill: parent
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        text: devCell.isOn ? devCell.modelData.onLbl : devCell.modelData.offLbl
                        textFormat: Text.PlainText
                        font.family: drawerContainer.sty.fontMono; font.pixelSize: 7; font.bold: true
                        color: devCell.isOn ? drawerContainer.sty.onAccent : drawerContainer.sty.text
                    }

                    HoverHandler { id: devCellHover }
                    MouseArea {
                        id: devCellMa
                        anchors.fill: parent
                        hoverEnabled: false
                        cursorShape: Qt.PointingHandCursor
                        onClicked: drawerContainer.runTool(devCell.modelData.id)
                    }
                }
            }
        }
    }
}
