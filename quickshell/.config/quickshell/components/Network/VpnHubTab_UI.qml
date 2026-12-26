pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

Item {
    id: vpnRoot

    required property var host
    required property bool tabActive

    property bool busy: false
    property bool panicArmed: false
    property string statusText: ""
    property string errorText: ""
    property var lastPanicStopped: []

    property var tools: ({ tailscale: false, warp: false, proton: false, mullvad: false, nmcli: true })
    property var ts: ({ installed: false, connected: false, state: "Checking…", selfName: "", selfIp: "", activeExitNode: "", peers: [] })
    property var warp: ({ installed: false, connected: false, connecting: false, statusText: "Checking…" })
    property var nmVpns: []

    readonly property var providers: [
        { key: "tailscale", title: "Tailscale",       sub: "Mesh & Exit Nodes",   url: "https://login.tailscale.com/admin/machines", pkg: "sudo pacman -S tailscale" },
        { key: "warp",      title: "Cloudflare WARP", sub: "1.1.1.1 Tunnel",      url: "https://one.one.one.one/",                   pkg: "yay -S cloudflare-warp-bin" },
        { key: "proton",    title: "Proton VPN Free", sub: "Free / Privacy VPN",  url: "https://account.protonvpn.com/signup",       pkg: "yay -S proton-vpn-gtk-app" },
        { key: "mullvad",   title: "Mullvad VPN",     sub: "Anonymous WireGuard", url: "https://mullvad.net/account",                pkg: "yay -S mullvad-vpn-bin" }
    ]

    function applyVpnPayload(d: var): void {
        if (!d) return;
        if (d.tools) tools = d.tools;
        if (d.tailscale) ts = d.tailscale;
        if (d.warp) warp = d.warp;
        if (Array.isArray(d.nmVpns)) nmVpns = d.nmVpns;
        if (Array.isArray(d.stopped)) lastPanicStopped = d.stopped;
        errorText = d.error ? String(d.error) : "";
        if (d.message) {
            statusText = String(d.message);
            statusClearTimer.restart();
        }
    }

    function runVpnCmd(args: var): void {
        if (vpnProc.running) return;
        busy = true;
        errorText = "";
        vpnProc.command = [host.helperPath].concat(args);
        vpnProc.running = true;
    }

    function refreshStatus(): void {
        runVpnCmd(["--vpn-status"]);
    }

    function triggerPanicKill(): void {
        if (!panicArmed) {
            panicArmed = true;
            panicResetTimer.restart();
            return;
        }
        panicResetTimer.stop();
        panicArmed = false;
        statusText = "Running PANIC KILL-SWITCH…";
        runVpnCmd(["--vpn-panic-kill"]);
    }

    function toggleNmVpn(name: string, active: bool): void {
        if (nmActProc.running) return;
        busy = true;
        statusText = (active ? "Disconnecting " : "Connecting ") + name + "…";
        nmActProc.command = [host.helperPath, "vpn-toggle", name, active ? "down" : "up"];
        nmActProc.running = true;
    }

    function launchProviderAction(key: string): void {
        if (key === "tailscale") {
            runVpnCmd(["--vpn-tailscale", ts.connected ? "down" : "up"]);
        } else if (key === "warp") {
            runVpnCmd(["--vpn-warp", warp.connected ? "disconnect" : "connect"]);
        } else if (key === "proton") {
            Quickshell.execDetached(["protonvpn-cli", "connect", "--fastest"]);
            statusText = "Launching Proton VPN CLI…";
            statusClearTimer.restart();
        } else if (key === "mullvad") {
            Quickshell.execDetached(["mullvad", "connect"]);
            statusText = "Connecting Mullvad…";
            statusClearTimer.restart();
        }
    }

    onTabActiveChanged: {
        if (tabActive) {
            openTimer.restart();
        } else {
            openTimer.stop();
            panicResetTimer.stop();
            panicArmed = false;
            if (vpnProc.running) vpnProc.running = false;
            if (nmActProc.running) nmActProc.running = false;
            busy = false;
        }
    }

    Component.onCompleted: {
        if (tabActive) openTimer.restart();
    }

    Component.onDestruction: {
        openTimer.stop();
        statusClearTimer.stop();
        panicResetTimer.stop();
        if (vpnProc.running) vpnProc.running = false;
        if (nmActProc.running) nmActProc.running = false;
    }

    Timer {
        id: openTimer
        interval: 60
        repeat: false
        onTriggered: if (vpnRoot.tabActive) vpnRoot.refreshStatus()
    }

    Timer {
        id: statusClearTimer
        interval: 4500
        repeat: false
        onTriggered: vpnRoot.statusText = ""
    }

    Timer {
        id: panicResetTimer
        interval: 3500
        repeat: false
        onTriggered: vpnRoot.panicArmed = false
    }

    Process {
        id: vpnProc
        stdout: StdioCollector {
            onStreamFinished: {
                vpnRoot.busy = false;
                try {
                    const parsed = JSON.parse((text || "").trim() || "{}");
                    vpnRoot.applyVpnPayload(parsed);
                } catch (e) {
                    vpnRoot.errorText = "VPN status parse error";
                }
            }
        }
        onExited: { vpnRoot.busy = false; }
    }

    Process {
        id: nmActProc
        onExited: {
            vpnRoot.busy = false;
            vpnRoot.refreshStatus();
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 10

        // 1. Top Control Strip + Prominent Red PANIC: KILL ALL VPN Button
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 50
            radius: vpnRoot.host.rad12
            color: vpnRoot.panicArmed ? vpnRoot.host.cDanger14 : vpnRoot.host.cCard
            border.width: 1
            border.color: vpnRoot.panicArmed ? vpnRoot.host.cDanger : vpnRoot.host.cBorder

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 10
                spacing: 10

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1
                    Text {
                        text: "VPN HUB & EMERGENCY KILL-SWITCH"
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        font.family: vpnRoot.host.fMono
                        font.pixelSize: vpnRoot.host.fs10
                        font.bold: true
                        color: vpnRoot.host.cAccent
                    }
                    Text {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        text: vpnRoot.errorText !== ""
                              ? vpnRoot.errorText
                              : (vpnRoot.statusText !== ""
                                 ? vpnRoot.statusText
                                 : (vpnRoot.panicArmed
                                    ? "Click again to disconnect ALL VPNs & flush DNS"
                                    : "Tailscale · Cloudflare WARP · WireGuard · Proton · Mullvad"))
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        font.family: vpnRoot.host.fMono
                        font.pixelSize: vpnRoot.host.fs9
                        color: vpnRoot.errorText !== "" ? vpnRoot.host.cDanger : (vpnRoot.panicArmed ? vpnRoot.host.cDanger : vpnRoot.host.cTextDim)
                    }
                }

                // Refresh button
                Rectangle {
                    Layout.preferredWidth: 30
                    Layout.preferredHeight: 30
                    radius: vpnRoot.host.rad8
                    color: vpnRoot.host.cElevated
                    border.width: 1
                    border.color: refMa.containsMouse ? vpnRoot.host.cAccent : vpnRoot.host.cBorder
                    opacity: vpnRoot.busy ? 0.5 : 1.0
                    scale: refMa.pressed ? 0.94 : 1.0
                    Behavior on scale { enabled: vpnRoot.host.allowAnims; NumberAnimation { duration: vpnRoot.host.d(170); easing.type: Easing.OutBack } }

                    Text {
                        anchors.centerIn: parent
                        text: vpnRoot.busy ? "…" : "󰑐"
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        font.family: vpnRoot.host.fMono
                        font.pixelSize: vpnRoot.host.fs12
                        color: vpnRoot.host.cText
                    }
                    MouseArea {
                        id: refMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: vpnRoot.refreshStatus()
                    }
                }

                // PANIC: KILL ALL VPN button
                Rectangle {
                    Layout.preferredHeight: 32
                    Layout.preferredWidth: Math.ceil(panicTxt.implicitWidth) + 22
                    radius: vpnRoot.host.rad9
                    color: vpnRoot.host.cDanger
                    border.width: vpnRoot.panicArmed ? 2 : 1
                    border.color: vpnRoot.panicArmed ? "#FFFFFF" : vpnRoot.host.cDanger
                    scale: panicMa.pressed ? 0.94 : 1.0
                    Behavior on scale { enabled: vpnRoot.host.allowAnims; NumberAnimation { duration: vpnRoot.host.d(170); easing.type: Easing.OutBack; easing.overshoot: 1.15 } }

                    Text {
                        id: panicTxt
                        anchors.centerIn: parent
                        text: vpnRoot.panicArmed ? "󰀨 CONFIRM KILL ALL" : "󰀨 PANIC: KILL ALL VPN"
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        font.family: vpnRoot.host.fMono
                        font.pixelSize: vpnRoot.host.fs10
                        font.bold: true
                        color: "#FFFFFF"
                    }
                    MouseArea {
                        id: panicMa
                        anchors.fill: parent
                        hoverEnabled: false
                        enabled: !vpnRoot.busy
                        cursorShape: Qt.PointingHandCursor
                        onClicked: vpnRoot.triggerPanicKill()
                    }
                }
            }
        }

        // 2. Scrollable VPN Hub Body
        Flickable {
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentHeight: hubCol.implicitHeight
            clip: true
            pixelAligned: true
            boundsBehavior: Flickable.StopAtBounds
            interactive: contentHeight > height

            ColumnLayout {
                id: hubCol
                width: parent.width
                spacing: 10

                // A. TAILSCALE CARD + EXIT NODE SELECTOR
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: tsCol.implicitHeight + 20
                    radius: vpnRoot.host.rad12
                    color: vpnRoot.ts.connected ? vpnRoot.host.cSuccess12 : vpnRoot.host.cCard
                    border.width: 1
                    border.color: vpnRoot.ts.connected ? vpnRoot.host.cSuccess : vpnRoot.host.cBorder

                    ColumnLayout {
                        id: tsCol
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 8

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10

                            Text {
                                text: "󱗼"
                                textFormat: Text.PlainText
                                renderType: Text.QtRendering
                                font.family: vpnRoot.host.fMono
                                font.pixelSize: vpnRoot.host.fs15
                                color: vpnRoot.ts.connected ? vpnRoot.host.cSuccess : vpnRoot.host.cTextDim
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2
                                Text {
                                    text: "Tailscale" + (vpnRoot.ts.selfName ? (" · " + vpnRoot.ts.selfName) : "")
                                    textFormat: Text.PlainText
                                    renderType: Text.QtRendering
                                    font.family: vpnRoot.host.fDisplay
                                    font.pixelSize: vpnRoot.host.fs12
                                    font.bold: true
                                    color: vpnRoot.host.cText
                                }
                                Text {
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                    text: vpnRoot.ts.connected
                                          ? ((vpnRoot.ts.selfIp || "Running") + (vpnRoot.ts.activeExitNode ? (" · Exit: " + vpnRoot.ts.activeExitNode) : " · Direct"))
                                          : String(vpnRoot.ts.state || "Stopped")
                                    textFormat: Text.PlainText
                                    renderType: Text.QtRendering
                                    font.family: vpnRoot.host.fMono
                                    font.pixelSize: vpnRoot.host.fs10
                                    color: vpnRoot.ts.connected ? vpnRoot.host.cSuccess : vpnRoot.host.cTextDim
                                }
                            }

                            // Clear Exit Node pill
                            Rectangle {
                                visible: vpnRoot.ts.connected && vpnRoot.ts.activeExitNode !== ""
                                Layout.preferredHeight: 26
                                Layout.preferredWidth: Math.ceil(clrExTxt.implicitWidth) + 14
                                radius: vpnRoot.host.rad7
                                color: vpnRoot.host.cElevated
                                border.width: 1; border.color: vpnRoot.host.cBorder
                                scale: clrExMa.pressed ? 0.94 : 1.0
                                Behavior on scale { enabled: vpnRoot.host.allowAnims; NumberAnimation { duration: vpnRoot.host.d(160); easing.type: Easing.OutBack } }
                                Text {
                                    id: clrExTxt; anchors.centerIn: parent
                                    text: "Clear Exit"; textFormat: Text.PlainText; renderType: Text.QtRendering
                                    font.family: vpnRoot.host.fMono; font.pixelSize: vpnRoot.host.fs9; color: vpnRoot.host.cText
                                }
                                MouseArea {
                                    id: clrExMa; anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: vpnRoot.runVpnCmd(["--vpn-tailscale", "exit-node", "none"])
                                }
                            }

                            // Tailscale Up/Down button
                            Rectangle {
                                Layout.preferredHeight: 28
                                Layout.preferredWidth: Math.ceil(tsBtnTxt.implicitWidth) + 18
                                radius: vpnRoot.host.rad8
                                color: vpnRoot.ts.connected ? vpnRoot.host.cElevated : vpnRoot.host.cAccent
                                border.width: 1
                                border.color: vpnRoot.ts.connected ? vpnRoot.host.cBorder : vpnRoot.host.cAccent
                                opacity: vpnRoot.ts.installed ? 1.0 : 0.45
                                scale: tsBtnMa.pressed ? 0.94 : 1.0
                                Behavior on scale { enabled: vpnRoot.host.allowAnims; NumberAnimation { duration: vpnRoot.host.d(170); easing.type: Easing.OutBack } }

                                Text {
                                    id: tsBtnTxt; anchors.centerIn: parent
                                    text: vpnRoot.ts.connected ? "Disconnect" : "Connect"
                                    textFormat: Text.PlainText; renderType: Text.QtRendering
                                    font.family: vpnRoot.host.fMono; font.pixelSize: vpnRoot.host.fs10; font.bold: true
                                    color: vpnRoot.ts.connected ? vpnRoot.host.cText : vpnRoot.host.cOnAccent
                                }
                                MouseArea {
                                    id: tsBtnMa; anchors.fill: parent
                                    enabled: vpnRoot.ts.installed && !vpnRoot.busy
                                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    onClicked: vpnRoot.runVpnCmd(["--vpn-tailscale", vpnRoot.ts.connected ? "down" : "up"])
                                }
                            }
                        }

                        // Tailnet peers list
                        ColumnLayout {
                            visible: vpnRoot.ts.connected && Array.isArray(vpnRoot.ts.peers) && vpnRoot.ts.peers.length > 0
                            Layout.fillWidth: true
                            spacing: 4

                            Repeater {
                                model: (vpnRoot.ts && Array.isArray(vpnRoot.ts.peers)) ? vpnRoot.ts.peers : []
                                delegate: Rectangle {
                                    id: peerRow
                                    required property var modelData
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 32
                                    radius: vpnRoot.host.rad8
                                    color: modelData.exitNodeActive ? vpnRoot.host.cAccent14 : vpnRoot.host.cElevated
                                    border.width: 1
                                    border.color: modelData.exitNodeActive ? vpnRoot.host.cAccent : vpnRoot.host.cBorder

                                    RowLayout {
                                        anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 8; spacing: 8
                                        Rectangle {
                                            Layout.preferredWidth: 7; Layout.preferredHeight: 7; radius: 3.5
                                            color: peerRow.modelData.online ? vpnRoot.host.cSuccess : vpnRoot.host.cTextDim
                                        }
                                        Text {
                                            Layout.fillWidth: true; elide: Text.ElideRight
                                            text: peerRow.modelData.hostName + (peerRow.modelData.ip ? (" · " + peerRow.modelData.ip) : "")
                                            textFormat: Text.PlainText; renderType: Text.QtRendering
                                            font.family: vpnRoot.host.fMono; font.pixelSize: vpnRoot.host.fs10
                                            color: vpnRoot.host.cText
                                        }
                                        Text {
                                            visible: Boolean(peerRow.modelData.os)
                                            text: String(peerRow.modelData.os || "")
                                            textFormat: Text.PlainText; renderType: Text.QtRendering
                                            font.family: vpnRoot.host.fMono; font.pixelSize: vpnRoot.host.fs9
                                            color: vpnRoot.host.cTextDim
                                        }
                                        Rectangle {
                                            visible: Boolean(peerRow.modelData.exitNodeOption || peerRow.modelData.exitNodeActive)
                                            Layout.preferredHeight: 22
                                            Layout.preferredWidth: Math.ceil(exBtnTxt.implicitWidth) + 12
                                            radius: vpnRoot.host.rad7
                                            color: peerRow.modelData.exitNodeActive ? vpnRoot.host.cAccent : vpnRoot.host.cCard
                                            border.width: 1
                                            border.color: peerRow.modelData.exitNodeActive ? vpnRoot.host.cAccent : vpnRoot.host.cBorder
                                            Text {
                                                id: exBtnTxt; anchors.centerIn: parent
                                                text: peerRow.modelData.exitNodeActive ? "Exit Active" : "Use Exit"
                                                textFormat: Text.PlainText; renderType: Text.QtRendering
                                                font.family: vpnRoot.host.fMono; font.pixelSize: vpnRoot.host.fs9; font.bold: true
                                                color: peerRow.modelData.exitNodeActive ? vpnRoot.host.cOnAccent : vpnRoot.host.cText
                                            }
                                            MouseArea {
                                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                onClicked: vpnRoot.runVpnCmd([
                                                    "--vpn-tailscale", "exit-node",
                                                    peerRow.modelData.exitNodeActive ? "none" : (peerRow.modelData.ip || peerRow.modelData.hostName)
                                                ])
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // B. CLOUDFLARE WARP CARD
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 56
                    radius: vpnRoot.host.rad12
                    color: vpnRoot.warp.connected ? vpnRoot.host.cSuccess12 : vpnRoot.host.cCard
                    border.width: 1
                    border.color: vpnRoot.warp.connected ? vpnRoot.host.cSuccess : vpnRoot.host.cBorder

                    RowLayout {
                        anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 10; spacing: 10

                        Text {
                            text: "󰅟"
                            textFormat: Text.PlainText; renderType: Text.QtRendering
                            font.family: vpnRoot.host.fMono; font.pixelSize: vpnRoot.host.fs15
                            color: vpnRoot.warp.connected ? vpnRoot.host.cSuccess : vpnRoot.host.cTextDim
                        }

                        ColumnLayout {
                            Layout.fillWidth: true; spacing: 2
                            Text {
                                text: "Cloudflare WARP"
                                textFormat: Text.PlainText; renderType: Text.QtRendering
                                font.family: vpnRoot.host.fDisplay; font.pixelSize: vpnRoot.host.fs12; font.bold: true
                                color: vpnRoot.host.cText
                            }
                            Text {
                                Layout.fillWidth: true; elide: Text.ElideRight
                                text: String(vpnRoot.warp.statusText || "Disconnected")
                                textFormat: Text.PlainText; renderType: Text.QtRendering
                                font.family: vpnRoot.host.fMono; font.pixelSize: vpnRoot.host.fs10
                                color: vpnRoot.warp.connected ? vpnRoot.host.cSuccess : vpnRoot.host.cTextDim
                            }
                        }

                        Rectangle {
                            Layout.preferredHeight: 28
                            Layout.preferredWidth: Math.ceil(wBtnTxt.implicitWidth) + 18
                            radius: vpnRoot.host.rad8
                            color: vpnRoot.warp.connected ? vpnRoot.host.cElevated : vpnRoot.host.cAccent
                            border.width: 1
                            border.color: vpnRoot.warp.connected ? vpnRoot.host.cBorder : vpnRoot.host.cAccent
                            opacity: vpnRoot.warp.installed ? 1.0 : 0.45
                            scale: wBtnMa.pressed ? 0.94 : 1.0
                            Behavior on scale { enabled: vpnRoot.host.allowAnims; NumberAnimation { duration: vpnRoot.host.d(170); easing.type: Easing.OutBack } }

                            Text {
                                id: wBtnTxt; anchors.centerIn: parent
                                text: vpnRoot.warp.connected ? "Disconnect" : "Connect"
                                textFormat: Text.PlainText; renderType: Text.QtRendering
                                font.family: vpnRoot.host.fMono; font.pixelSize: vpnRoot.host.fs10; font.bold: true
                                color: vpnRoot.warp.connected ? vpnRoot.host.cText : vpnRoot.host.cOnAccent
                            }
                            MouseArea {
                                id: wBtnMa; anchors.fill: parent
                                enabled: vpnRoot.warp.installed && !vpnRoot.busy
                                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                onClicked: vpnRoot.runVpnCmd(["--vpn-warp", vpnRoot.warp.connected ? "disconnect" : "connect"])
                            }
                        }
                    }
                }

                // C. WIREGUARD / NETWORKMANAGER PROFILES
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Text {
                        text: "WIREGUARD & NETWORKMANAGER VPN (" + vpnRoot.nmVpns.length + ")"
                        textFormat: Text.PlainText; renderType: Text.QtRendering
                        font.family: vpnRoot.host.fMono; font.pixelSize: vpnRoot.host.fs9; font.bold: true
                        color: vpnRoot.host.cTextDim
                    }

                    Rectangle {
                        visible: vpnRoot.nmVpns.length === 0
                        Layout.fillWidth: true; Layout.preferredHeight: 40; radius: vpnRoot.host.rad10
                        color: vpnRoot.host.cCard; border.width: 1; border.color: vpnRoot.host.cBorder
                        Text {
                            anchors.centerIn: parent
                            text: "No local WireGuard / OpenVPN profiles in NetworkManager"
                            textFormat: Text.PlainText; renderType: Text.QtRendering
                            font.family: vpnRoot.host.fMono; font.pixelSize: vpnRoot.host.fs10; color: vpnRoot.host.cTextDim
                        }
                    }

                    Repeater {
                        model: vpnRoot.nmVpns
                        delegate: Rectangle {
                            id: nmCard
                            required property var modelData
                            readonly property bool isAct: Boolean(modelData && modelData.active)
                            Layout.fillWidth: true; Layout.preferredHeight: 50; radius: vpnRoot.host.rad10
                            color: isAct ? vpnRoot.host.cSuccess12 : vpnRoot.host.cCard
                            border.width: 1; border.color: isAct ? vpnRoot.host.cSuccess : vpnRoot.host.cBorder

                            RowLayout {
                                anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 10; spacing: 10
                                Text {
                                    text: "󰦝"; textFormat: Text.PlainText; renderType: Text.QtRendering
                                    font.family: vpnRoot.host.fMono; font.pixelSize: vpnRoot.host.fs15
                                    color: nmCard.isAct ? vpnRoot.host.cSuccess : vpnRoot.host.cTextDim
                                }
                                ColumnLayout {
                                    Layout.fillWidth: true; spacing: 1
                                    Text {
                                        Layout.fillWidth: true; elide: Text.ElideRight
                                        text: nmCard.modelData.name + " [" + String(nmCard.modelData.type || "vpn").toUpperCase() + "]"
                                        textFormat: Text.PlainText; renderType: Text.QtRendering
                                        font.family: vpnRoot.host.fDisplay; font.pixelSize: vpnRoot.host.fs12; font.bold: true
                                        color: vpnRoot.host.cText
                                    }
                                    Text {
                                        Layout.fillWidth: true; elide: Text.ElideRight
                                        text: nmCard.isAct ? (nmCard.modelData.ip || nmCard.modelData.iface || "Active") : "Inactive"
                                        textFormat: Text.PlainText; renderType: Text.QtRendering
                                        font.family: vpnRoot.host.fMono; font.pixelSize: vpnRoot.host.fs10; color: vpnRoot.host.cTextDim
                                    }
                                }
                                Rectangle {
                                    Layout.preferredHeight: 26; Layout.preferredWidth: Math.ceil(nmBtnT.implicitWidth) + 16
                                    radius: vpnRoot.host.rad7
                                    color: nmCard.isAct ? vpnRoot.host.cElevated : vpnRoot.host.cAccent
                                    border.width: 1; border.color: nmCard.isAct ? vpnRoot.host.cBorder : vpnRoot.host.cAccent
                                    scale: nmBtnM.pressed ? 0.94 : 1.0
                                    Behavior on scale { enabled: vpnRoot.host.allowAnims; NumberAnimation { duration: vpnRoot.host.d(160); easing.type: Easing.OutBack } }
                                    Text {
                                        id: nmBtnT; anchors.centerIn: parent
                                        text: nmCard.isAct ? "Disconnect" : "Connect"
                                        textFormat: Text.PlainText; renderType: Text.QtRendering
                                        font.family: vpnRoot.host.fMono; font.pixelSize: vpnRoot.host.fs10; font.bold: true
                                        color: nmCard.isAct ? vpnRoot.host.cText : vpnRoot.host.cOnAccent
                                    }
                                    MouseArea {
                                        id: nmBtnM; anchors.fill: parent; enabled: !vpnRoot.busy; cursorShape: Qt.PointingHandCursor
                                        onClicked: vpnRoot.toggleNmVpn(nmCard.modelData.name, nmCard.isAct)
                                    }
                                }
                            }
                        }
                    }
                }

                // D. COMPACT VPN PROVIDERS DIRECTORY
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Text {
                        text: "VPN PROVIDERS (ACCOUNT & QUICK LAUNCH)"
                        textFormat: Text.PlainText; renderType: Text.QtRendering
                        font.family: vpnRoot.host.fMono; font.pixelSize: vpnRoot.host.fs9; font.bold: true
                        color: vpnRoot.host.cTextDim
                    }

                    GridLayout {
                        Layout.fillWidth: true
                        columns: 2
                        columnSpacing: 8
                        rowSpacing: 8

                        Repeater {
                            model: vpnRoot.providers
                            delegate: Rectangle {
                                id: provCard
                                required property var modelData
                                readonly property bool isInstalled: Boolean(vpnRoot.tools && vpnRoot.tools[modelData.key])
                                Layout.fillWidth: true
                                Layout.preferredHeight: 58
                                radius: vpnRoot.host.rad10
                                color: vpnRoot.host.cCard
                                border.width: 1
                                border.color: isInstalled ? vpnRoot.host.cAccent40 : vpnRoot.host.cBorder

                                RowLayout {
                                    anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 8; spacing: 6

                                    ColumnLayout {
                                        Layout.fillWidth: true; spacing: 2
                                        Text {
                                            Layout.fillWidth: true; elide: Text.ElideRight
                                            text: provCard.modelData.title
                                            textFormat: Text.PlainText; renderType: Text.QtRendering
                                            font.family: vpnRoot.host.fDisplay; font.pixelSize: vpnRoot.host.fs11; font.bold: true
                                            color: vpnRoot.host.cText
                                        }
                                        Text {
                                            Layout.fillWidth: true; elide: Text.ElideRight
                                            text: provCard.modelData.sub
                                            textFormat: Text.PlainText; renderType: Text.QtRendering
                                            font.family: vpnRoot.host.fMono; font.pixelSize: vpnRoot.host.fs9
                                            color: vpnRoot.host.cTextDim
                                        }
                                    }

                                    // Portal / Signup web link
                                    Rectangle {
                                        Layout.preferredHeight: 24; Layout.preferredWidth: Math.ceil(webT.implicitWidth) + 12
                                        radius: vpnRoot.host.rad7; color: vpnRoot.host.cElevated
                                        border.width: 1; border.color: webM.containsMouse ? vpnRoot.host.cAccent : vpnRoot.host.cBorder
                                        scale: webM.pressed ? 0.94 : 1.0
                                        Behavior on scale { enabled: vpnRoot.host.allowAnims; NumberAnimation { duration: vpnRoot.host.d(160); easing.type: Easing.OutBack } }
                                        Text {
                                            id: webT; anchors.centerIn: parent
                                            text: "Web ↗"; textFormat: Text.PlainText; renderType: Text.QtRendering
                                            font.family: vpnRoot.host.fMono; font.pixelSize: vpnRoot.host.fs9; color: vpnRoot.host.cText
                                        }
                                        MouseArea {
                                            id: webM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                            onClicked: Quickshell.execDetached(["xdg-open", provCard.modelData.url])
                                        }
                                    }

                                    // Launch / Connect (if installed) or copy install cmd
                                    Rectangle {
                                        Layout.preferredHeight: 24; Layout.preferredWidth: Math.ceil(runT.implicitWidth) + 12
                                        radius: vpnRoot.host.rad7
                                        color: provCard.isInstalled ? vpnRoot.host.cAccent : vpnRoot.host.cElevated
                                        border.width: 1; border.color: provCard.isInstalled ? vpnRoot.host.cAccent : vpnRoot.host.cBorder
                                        scale: runM.pressed ? 0.94 : 1.0
                                        Behavior on scale { enabled: vpnRoot.host.allowAnims; NumberAnimation { duration: vpnRoot.host.d(160); easing.type: Easing.OutBack } }
                                        Text {
                                            id: runT; anchors.centerIn: parent
                                            text: provCard.isInstalled ? "Run" : "Install"
                                            textFormat: Text.PlainText; renderType: Text.QtRendering
                                            font.family: vpnRoot.host.fMono; font.pixelSize: vpnRoot.host.fs9; font.bold: provCard.isInstalled
                                            color: provCard.isInstalled ? vpnRoot.host.cOnAccent : vpnRoot.host.cTextDim
                                        }
                                        MouseArea {
                                            id: runM; anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                if (provCard.isInstalled) {
                                                    vpnRoot.launchProviderAction(provCard.modelData.key);
                                                } else {
                                                    Quickshell.execDetached(["wl-copy", "--", provCard.modelData.pkg]);
                                                    vpnRoot.statusText = "Copied: " + provCard.modelData.pkg;
                                                    statusClearTimer.restart();
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
