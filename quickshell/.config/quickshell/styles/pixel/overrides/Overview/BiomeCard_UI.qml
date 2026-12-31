pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell.Wayland
import "../../../../services"

Item {
    id: root
    required property var host
    required property var biome
    required property var clients
    required property bool isActiveWs
    required property bool isDragTarget
    required property bool isSearchMatch
    required property bool hasSearchQuery

    readonly property bool isHighlighted: isActiveWs || isDragTarget
    readonly property int winCount: clients ? clients.length : 0
    readonly property var shownClients: {
        if (!clients || clients.length === 0) return [];
        return clients.length > 6 ? clients.slice(0, 6) : clients;
    }
    readonly property int overflowCount: winCount > 6 ? (winCount - 6) : 0
    readonly property bool isNarrow: width < 310

    readonly property string footerCategory: {
        if (winCount === 0) return biome.subtitle || "STANDBY // IDLE";
        const first = clients[0];
        if (first && first._categoryTag) return first._categoryTag;
        return biome.subtitle || "ACTIVE // ZONE";
    }

    x: biome.x
    y: biome.y
    width: biome.w
    height: biome.h
    opacity: (hasSearchQuery && !isSearchMatch) ? 0.36 : 1.0

    // Soft outer gold halo when active workspace or drag target
    Rectangle {
        visible: root.isHighlighted
        anchors.fill: parent
        anchors.margins: -5
        color: "#f0b64d"
        opacity: root.isDragTarget ? 0.28 : 0.16
    }

    // Main biome card frame
    Rectangle {
        anchors.fill: parent
        color: "#12101a"
        border.width: 2
        border.color: root.isHighlighted ? "#f0b64d" : (root.biome.borderColor || "#575068")

        // Background click switches workspace; LMB drag (>8px) pans the whole map
        MouseArea {
            id: cardBgMouse
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton
            cursorShape: cardPanning ? Qt.ClosedHandCursor : Qt.PointingHandCursor

            property real startSX: 0
            property real startSY: 0
            property bool cardPanning: false

            onPressed: (mouse) => {
                if (!root.host || !root.host.viewportItem) return;
                const pt = mapToItem(root.host.viewportItem, mouse.x, mouse.y);
                startSX = pt.x;
                startSY = pt.y;
                cardPanning = false;
            }
            onPositionChanged: (mouse) => {
                if (!pressed || !root.host || !root.host.viewportItem) return;
                const pt = mapToItem(root.host.viewportItem, mouse.x, mouse.y);
                const dx = pt.x - startSX;
                const dy = pt.y - startSY;
                if (!cardPanning && Math.hypot(dx, dy) > 8) {
                    cardPanning = true;
                    root.host.startCardPan();
                }
                if (cardPanning) root.host.panBy(dx, dy);
            }
            onReleased: {
                if (cardPanning) {
                    cardPanning = false;
                    if (root.host) root.host.endCardPan();
                } else if (containsMouse && root.host && root.biome.id > 0) {
                    root.host.switchWorkspace(root.biome.id);
                }
            }
            onCanceled: {
                if (cardPanning) {
                    cardPanning = false;
                    if (root.host) root.host.endCardPan();
                }
            }
            Component.onDestruction: {
                if (cardPanning && root.host) {
                    cardPanning = false;
                    root.host.endCardPan();
                }
            }
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 2
            spacing: 0

            // === HEADER (30px) ===
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 30
                color: "#161320"

                Rectangle {
                    anchors.bottom: parent.bottom
                    anchors.left: parent.left
                    anchors.right: parent.right
                    height: 1
                    color: "#2c253a"
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 8
                    spacing: 7

                    Rectangle {
                        Layout.preferredWidth: 8
                        Layout.preferredHeight: 8
                        color: root.biome.dotColor || "#f0b64d"
                    }

                    Text {
                        Layout.fillWidth: true
                        text: root.biome.title
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        font.family: "Silkscreen"
                        font.pixelSize: 11
                        font.bold: true
                        color: root.isHighlighted ? "#f3e8d0" : "#e3d6bc"
                        elide: Text.ElideRight
                    }

                    Rectangle {
                        visible: root.isActiveWs
                        Layout.preferredWidth: Math.round(liveTxt.implicitWidth + 12)
                        Layout.preferredHeight: 18
                        color: "#649c4f"
                        border.width: 1
                        border.color: "#1a2e14"

                        Text {
                            id: liveTxt
                            anchors.centerIn: parent
                            text: "LIVE"
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: "Silkscreen"
                            font.pixelSize: 9
                            font.bold: true
                            color: "#0e1d0b"
                        }
                    }

                    Rectangle {
                        Layout.preferredWidth: 22
                        Layout.preferredHeight: 20
                        color: "#0e0c14"
                        border.width: 1
                        border.color: root.isHighlighted ? "#f0b64d" : "#c8943e"

                        Text {
                            anchors.centerIn: parent
                            text: String(root.winCount)
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 11
                            font.bold: true
                            color: root.winCount > 0 ? "#f0b64d" : "#cbb894"
                        }
                    }
                }
            }

            // === CENTER BIOME BODY ===
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true

                // Split-tone atmospheric backdrop
                Rectangle {
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    anchors.left: parent.left
                    width: Math.round(parent.width * 0.5)
                    color: root.biome.bgLeft || "#171422"
                }
                Rectangle {
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    anchors.right: parent.right
                    width: parent.width - Math.round(parent.width * 0.5)
                    color: root.biome.bgRight || "#1d1828"
                }

                // Warm orb for Clockwork / Throne
                Rectangle {
                    visible: Boolean(root.biome.orbColor)
                    width: root.isNarrow ? 86 : 78
                    height: width
                    radius: Math.round(width / 2)
                    x: root.isNarrow ? Math.round((parent.width - width) * 0.5) : Math.round(parent.width * 0.68)
                    y: root.isNarrow ? Math.round((parent.height - height) * 0.52) : Math.round(parent.height * 0.34)
                    color: root.biome.orbColor || "#c87d2e"
                    opacity: 0.42
                }
                Rectangle {
                    visible: Boolean(root.biome.orbColor)
                    width: root.isNarrow ? 54 : 48
                    height: width
                    radius: Math.round(width / 2)
                    x: root.isNarrow ? Math.round((parent.width - width) * 0.5) : Math.round(parent.width * 0.68) + 15
                    y: root.isNarrow ? Math.round((parent.height - height) * 0.52) + 16 : Math.round(parent.height * 0.34) + 15
                    color: "#f0b64d"
                    opacity: 0.28
                }

                // Populated state: real live ScreencopyView miniature windows (up to 6)
                Grid {
                    id: miniGrid
                    visible: root.winCount > 0
                    anchors.fill: parent
                    anchors.margins: 10
                    columns: root.shownClients.length >= 5 ? 3 : (root.shownClients.length >= 2 ? 2 : 1)
                    rowSpacing: 8
                    columnSpacing: 8

                    readonly property int cellRows: root.shownClients.length >= 3 ? 2 : 1
                    readonly property int cellW: Math.max(24, Math.floor((width - (columns - 1) * columnSpacing) / columns))
                    readonly property int cellH: Math.max(24, Math.floor((height - (cellRows - 1) * rowSpacing) / cellRows))

                    Repeater {
                        model: root.shownClients

                        Rectangle {
                            id: miniWin
                            required property var modelData
                            required property int index
                            readonly property var waylandToplevel: (root.host && root.host.waylandByAddr)
                                ? (root.host.waylandByAddr[modelData._addrClean] || null) : null
                            readonly property var bars: root.host ? root.host.barsForClient(modelData) : []

                            width: miniGrid.cellW
                            height: miniGrid.cellH
                            color: "#0e0c14"
                            border.width: 2
                            border.color: winMouse.containsMouse ? "#f0b64d" : "#6e4f23"
                            clip: true

                            // Focus / Middle-close / Drag-to-move MouseArea (below ColumnLayout so clsM wins on X)
                            MouseArea {
                                id: winMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                                cursorShape: pressed ? Qt.ClosedHandCursor : Qt.PointingHandCursor

                                property real startX: 0
                                property real startY: 0
                                property bool dragging: false

                                Component.onDestruction: {
                                    if (dragging && root.host) {
                                        dragging = false;
                                        root.host.cancelDrag();
                                    }
                                }

                                onPressed: (mouse) => {
                                    if (mouse.button === Qt.MiddleButton) return;
                                    startX = mouse.x;
                                    startY = mouse.y;
                                    dragging = false;
                                }
                                onPositionChanged: (mouse) => {
                                    if (!(mouse.buttons & Qt.LeftButton) || !root.host || !root.host.stageItem) return;
                                    const dist = Math.hypot(mouse.x - startX, mouse.y - startY) * (root.host.zoom || 1.0);
                                    if (!dragging && dist > 14) {
                                        dragging = true;
                                        const pt = mapToItem(root.host.stageItem, mouse.x, mouse.y);
                                        root.host.beginDrag(miniWin.modelData, pt.x, pt.y);
                                    } else if (dragging && root.host.dragClient !== null) {
                                        const pt = mapToItem(root.host.stageItem, mouse.x, mouse.y);
                                        root.host.updateDrag(pt.x, pt.y);
                                    }
                                }
                                onReleased: (mouse) => {
                                    if (mouse.button === Qt.MiddleButton) {
                                        if (!dragging && containsMouse && root.host) {
                                            root.host.closeWindow(String(miniWin.modelData.address || ""));
                                        }
                                        return;
                                    }
                                    if (dragging) {
                                        dragging = false;
                                        if (root.host && root.host.dragClient !== null) root.host.finishDrag();
                                    } else if (containsMouse && root.host) {
                                        root.host.focusClient(miniWin.modelData);
                                    }
                                }
                                onCanceled: {
                                    if (dragging && root.host) {
                                        dragging = false;
                                        root.host.cancelDrag();
                                    }
                                }
                            }

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 1
                                spacing: 0

                                // Mini titlebar (20px)
                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 20
                                    color: "#221b2b"

                                    Rectangle {
                                        anchors.bottom: parent.bottom
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        height: 1
                                        color: "#3a2f47"
                                    }

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 6
                                        anchors.rightMargin: 3
                                        spacing: 4

                                        Text {
                                            Layout.fillWidth: true
                                            text: String(miniWin.modelData.title || miniWin.modelData.class || "Window")
                                            textFormat: Text.PlainText
                                            renderType: Text.QtRendering
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 10
                                            color: "#f0e3c8"
                                            elide: Text.ElideRight
                                        }

                                        Rectangle {
                                            Layout.preferredWidth: 16
                                            Layout.preferredHeight: 16
                                            color: clsM.containsMouse ? "#b83b32" : "transparent"

                                            Text {
                                                anchors.centerIn: parent
                                                text: "×"
                                                textFormat: Text.PlainText
                                                renderType: Text.QtRendering
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: 11
                                                color: clsM.containsMouse ? "#f3e8d0" : "#9b8fa8"
                                            }

                                            MouseArea {
                                                id: clsM
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    if (root.host) root.host.closeWindow(String(miniWin.modelData.address || ""));
                                                }
                                            }
                                        }
                                    }
                                }

                                // Real live window preview via ScreencopyView
                                Item {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    clip: true

                                    ScreencopyView {
                                        id: liveCapture
                                        anchors.fill: parent
                                        captureSource: (root.host && root.host.visible && miniWin.waylandToplevel) ? miniWin.waylandToplevel : null
                                        live: Boolean(root.host && root.host.visible && SystemState.overviewOpen && (root.isActiveWs || winMouse.containsMouse))
                                        paintCursor: false
                                        constraintSize: Qt.size(Math.max(1, Math.round(width)), Math.max(1, Math.round(height)))
                                        visible: Boolean(captureSource)
                                        opacity: hasContent ? 1.0 : 0.0
                                    }

                                    // Fallback only when Wayland frame is unavailable (e.g. minimized/hidden)
                                    ColumnLayout {
                                        anchors.fill: parent
                                        anchors.margins: 8
                                        spacing: 5
                                        visible: !liveCapture.hasContent

                                        Column {
                                            Layout.fillWidth: true
                                            spacing: 4
                                            Repeater {
                                                model: miniWin.bars
                                                Rectangle {
                                                    required property var modelData
                                                    width: parent ? Math.max(16, Math.round(parent.width * modelData.w)) : 16
                                                    height: 4
                                                    color: modelData.c
                                                    opacity: 0.72
                                                }
                                            }
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            Layout.fillHeight: true
                                            text: String(miniWin.modelData.title || miniWin.modelData.class || "")
                                            textFormat: Text.PlainText
                                            renderType: Text.QtRendering
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 9
                                            color: "#cbb894"
                                            wrapMode: Text.Wrap
                                            elide: Text.ElideRight
                                            visible: miniWin.height >= 72
                                        }
                                    }

                                    // Subtle translucent app class pill over bottom-left
                                    Rectangle {
                                        visible: miniWin.height >= 90 && String(miniWin.modelData.class || "") !== ""
                                        anchors.left: parent.left
                                        anchors.bottom: parent.bottom
                                        anchors.margins: 5
                                        width: Math.min(parent.width - 10, Math.round(clsPillTxt.implicitWidth + 10))
                                        height: 16
                                        color: "#cc14111c"
                                        border.width: 1
                                        border.color: "#3a2f47"

                                        Text {
                                            id: clsPillTxt
                                            anchors.centerIn: parent
                                            width: Math.min(implicitWidth, parent.width - 6)
                                            text: String(miniWin.modelData.class || "")
                                            textFormat: Text.PlainText
                                            renderType: Text.QtRendering
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 9
                                            color: "#cbb894"
                                            elide: Text.ElideRight
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // Overflow pill (+N) if more than 6 windows on this workspace
                Rectangle {
                    visible: root.overflowCount > 0
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.margins: 8
                    width: Math.round(ovTxt.implicitWidth + 12)
                    height: 18
                    color: "#221b2b"
                    border.width: 1
                    border.color: "#c8943e"
                    Text {
                        id: ovTxt
                        anchors.centerIn: parent
                        text: "+" + root.overflowCount
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 10
                        font.bold: true
                        color: "#f0b64d"
                    }
                }

                // Empty state: parchment quick-launch pixel buttons (wide row or narrow 2+1 stack)
                Loader {
                    anchors.centerIn: parent
                    active: root.winCount === 0 && root.biome.id > 0
                    sourceComponent: root.isNarrow ? narrowLaunchComp : wideLaunchComp
                }

                Component {
                    id: wideLaunchComp
                    Row {
                        spacing: 8
                        Repeater {
                            model: root.host ? root.host.quickLaunchDefs : []
                            Rectangle {
                                id: qBtn
                                required property var modelData
                                width: Math.round(qTxt.implicitWidth + 16)
                                height: 28
                                color: qM.containsMouse ? "#f0b64d" : "#e6dac3"
                                border.width: 1
                                border.color: "#0d0805"
                                Text {
                                    id: qTxt
                                    anchors.centerIn: parent
                                    text: qBtn.modelData.label
                                    textFormat: Text.PlainText
                                    renderType: Text.QtRendering
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 11
                                    font.bold: true
                                    color: "#1c1410"
                                }
                                MouseArea {
                                    id: qM
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: if (root.host) root.host.dispatchAppOnWorkspace(root.biome.id, qBtn.modelData.bins)
                                }
                            }
                        }
                    }
                }

                Component {
                    id: narrowLaunchComp
                    Column {
                        spacing: 12
                        Row {
                            anchors.horizontalCenter: parent.horizontalCenter
                            spacing: 8
                            Repeater {
                                model: (root.host && root.host.quickLaunchDefs.length >= 2) ? root.host.quickLaunchDefs.slice(0, 2) : []
                                Rectangle {
                                    id: nBtn1
                                    required property var modelData
                                    width: Math.round(nt1.implicitWidth + 14)
                                    height: 28
                                    color: nm1.containsMouse ? "#f0b64d" : "#e6dac3"
                                    border.width: 1
                                    border.color: "#0d0805"
                                    Text {
                                        id: nt1
                                        anchors.centerIn: parent
                                        text: nBtn1.modelData.label
                                        textFormat: Text.PlainText
                                        renderType: Text.QtRendering
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 11
                                        font.bold: true
                                        color: "#1c1410"
                                    }
                                    MouseArea {
                                        id: nm1
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: if (root.host) root.host.dispatchAppOnWorkspace(root.biome.id, nBtn1.modelData.bins)
                                    }
                                }
                            }
                        }
                        Rectangle {
                            id: nBtn2
                            anchors.horizontalCenter: parent.horizontalCenter
                            visible: Boolean(root.host && root.host.quickLaunchDefs.length >= 3)
                            readonly property var third: (root.host && root.host.quickLaunchDefs.length >= 3) ? root.host.quickLaunchDefs[2] : null
                            width: Math.round(nt2.implicitWidth + 18)
                            height: 28
                            color: nm2.containsMouse ? "#f0b64d" : "#e6dac3"
                            border.width: 1
                            border.color: "#0d0805"
                            Text {
                                id: nt2
                                anchors.centerIn: parent
                                text: nBtn2.third ? nBtn2.third.label : "Files"
                                textFormat: Text.PlainText
                                renderType: Text.QtRendering
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 11
                                font.bold: true
                                color: "#1c1410"
                            }
                            MouseArea {
                                id: nm2
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: if (root.host && nBtn2.third) root.host.dispatchAppOnWorkspace(root.biome.id, nBtn2.third.bins)
                            }
                        }
                    }
                }
            }

            // === FOOTER (26px) ===
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 26
                color: "#110e18"

                Rectangle {
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    height: 1
                    color: "#2a2438"
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    spacing: 6

                    Text {
                        Layout.fillWidth: true
                        text: root.footerCategory
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 10
                        color: "#9b8fa8"
                        elide: Text.ElideRight
                    }

                    Text {
                        text: root.biome.levelText + (root.isActiveWs ? " · ACTIVE" : "")
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 10
                        font.bold: true
                        color: (root.isActiveWs || root.winCount > 0) ? "#f0b64d" : "#a89275"
                    }
                }
            }
        }
    }
}
