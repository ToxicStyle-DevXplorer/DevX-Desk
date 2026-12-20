// =========================================================================
// [UX] STUDIO DOCK — Right-Edge Hover-Reveal Dock for 7 Studios + Drag & Drop
// - 4px right-edge trigger (>200ms hover) or SUPER+B reveals vertical strip
// - Nested hover (>250ms) on any icon opens 3 recent files + "Создать пустой"
// - DropArea: drop file onto studio icon -> open; drop multiple onto Archive -> pack
// =========================================================================
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../../theme"
import "../../services"

PanelWindow {
    id: dockWin

    WlrLayershell.namespace: "devx-studio-dock"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.exclusionMode: ExclusionMode.Ignore
    exclusiveZone: 0
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    anchors {
        right: true
        top: true
        bottom: true
    }

    implicitWidth: 320
    color: "transparent"

    property bool revealed: false
    property string hoveredStudioId: ""
    property real hoveredIconY: 0
    property bool subMenuOpen: false
    property string dropStudioId: ""

    readonly property bool effectiveRevealed: revealed || StudioRouter.dockOpen || dropStudioId !== ""

    // Precision Wayland input mask: only right 4px sensor + revealed strip + active submenu catch events
    mask: Region {
        Region { item: rightEdgeSensor }
        Region { item: dockStrip }
        Region { item: subMenuCard }
    }

    // Open delay (>200ms hover on 4px right edge)
    Timer {
        id: edgeOpenTimer
        interval: 210
        repeat: false
        onTriggered: dockWin.revealed = true
    }

    // Close grace timer when pointer leaves strip & submenu
    Timer {
        id: closeGraceTimer
        interval: 340
        repeat: false
        onTriggered: {
            if (!edgeHover.hovered && !stripHover.hovered && !subHover.hovered && dockWin.dropStudioId === "") {
                dockWin.revealed = false;
                dockWin.subMenuOpen = false;
                dockWin.hoveredStudioId = "";
                if (StudioRouter.dockOpen) StudioRouter.dockOpen = false;
            }
        }
    }

    // Nested hover delay (>250ms on studio icon -> show 3 recent files + New)
    Timer {
        id: subOpenTimer
        interval: 260
        repeat: false
        onTriggered: {
            if (dockWin.hoveredStudioId !== "" && dockWin.effectiveRevealed) {
                dockWin.subMenuOpen = true;
            }
        }
    }

    // 4px Right-Edge Trigger Sensor (vertically centered, zero conflict with Bar/Island/ShortcutsDock)
    Item {
        id: rightEdgeSensor
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        width: 5
        height: 280
        z: 5

        HoverHandler {
            id: edgeHover
            onHoveredChanged: {
                if (hovered) {
                    closeGraceTimer.stop();
                    if (!dockWin.effectiveRevealed) edgeOpenTimer.restart();
                } else {
                    edgeOpenTimer.stop();
                    closeGraceTimer.restart();
                }
            }
        }
    }

    // Vertical Slide-Out Dock Capsule (7 Studios + Edit Widgets)
    Item {
        id: dockStrip
        anchors.verticalCenter: parent.verticalCenter
        anchors.right: parent.right
        anchors.rightMargin: dockWin.effectiveRevealed ? 10 : -64
        width: 52
        height: stripCol.implicitHeight + 20
        opacity: dockWin.effectiveRevealed ? 1.0 : 0.0
        z: 20

        Behavior on anchors.rightMargin {
            enabled: !Theme.uiPerfMode
            NumberAnimation { duration: Theme.uiDur(210); easing.type: Easing.OutExpo }
        }
        Behavior on opacity {
            NumberAnimation { duration: Theme.uiDur(160); easing.type: Easing.OutCubic }
        }

        HoverHandler {
            id: stripHover
            onHoveredChanged: {
                if (hovered) closeGraceTimer.stop();
                else closeGraceTimer.restart();
            }
        }

        // Hard offset shadow
        Rectangle {
            x: 2
            y: 3
            width: parent.width
            height: parent.height
            radius: Theme.uiRad(14)
            color: Theme.uiIsDark ? Qt.rgba(0, 0, 0, 0.58) : Qt.alpha(Theme.uiText, 0.14)
        }

        Rectangle {
            anchors.fill: parent
            radius: Theme.uiRad(14)
            color: Theme.uiIsDark ? Qt.alpha("#0B0C11", 0.94) : Qt.alpha(Theme.uiBg, 0.95)
            border.width: 1.5
            border.color: Qt.alpha(Theme.uiAccent, 0.48)
            clip: true

            // Right accent edge blade
            Rectangle {
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: 2
                gradient: Gradient {
                    GradientStop { position: 0.0; color: "transparent" }
                    GradientStop { position: 0.25; color: "#FF2A6D" }
                    GradientStop { position: 0.50; color: Theme.uiAccent }
                    GradientStop { position: 0.75; color: "#05D9E8" }
                    GradientStop { position: 1.0; color: "transparent" }
                }
            }

            Column {
                id: stripCol
                anchors.centerIn: parent
                spacing: 6

                Repeater {
                    model: StudioRouter.studioDefs
                    delegate: Item {
                        id: stIconSlot
                        required property var modelData
                        readonly property bool isAct: StudioRouter.visible && StudioRouter.activeStudioId === modelData.id
                        readonly property bool isHov: stM.containsMouse || dockWin.hoveredStudioId === modelData.id
                        readonly property bool isDrop: dockWin.dropStudioId === modelData.id

                        width: 38
                        height: 38

                        Rectangle {
                            anchors.fill: parent
                            radius: Theme.uiRad(10)
                            color: stIconSlot.isDrop
                                   ? Qt.alpha(Theme.uiAccent, 0.34)
                                   : (stIconSlot.isAct
                                      ? Qt.alpha(Theme.uiAccent, 0.22)
                                      : (stIconSlot.isHov ? Qt.alpha(Theme.uiAccent, 0.14) : Qt.alpha(Theme.uiCard, 0.85)))
                            border.width: (stIconSlot.isAct || stIconSlot.isHov || stIconSlot.isDrop) ? 1.5 : 1
                            border.color: (stIconSlot.isAct || stIconSlot.isHov || stIconSlot.isDrop) ? Theme.uiAccent : Theme.uiBorder

                            scale: stM.pressed ? 0.92 : (stIconSlot.isHov ? 1.07 : 1.0)
                            Behavior on scale {
                                enabled: !Theme.uiPerfMode
                                NumberAnimation { duration: 130; easing.type: Easing.OutBack; easing.overshoot: 1.5 }
                            }

                            Text {
                                anchors.centerIn: parent
                                text: stIconSlot.modelData.icon
                                color: (stIconSlot.isAct || stIconSlot.isHov) ? Theme.uiAccent : Theme.uiText
                                font.family: Theme.uiFontMono
                                font.pixelSize: 14
                            }

                            // Missing dependency subtle dot
                            Rectangle {
                                visible: !StudioDepsService.studioReady(stIconSlot.modelData.id)
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                anchors.margins: 3
                                width: 6
                                height: 6
                                radius: 3
                                color: Theme.uiWarning
                            }
                        }

                        MouseArea {
                            id: stM
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: {
                                closeGraceTimer.stop();
                                dockWin.hoveredStudioId = stIconSlot.modelData.id;
                                let pt = stIconSlot.mapToItem(dockWin.contentItem, 0, stIconSlot.height * 0.5);
                                if (pt) dockWin.hoveredIconY = pt.y;
                                subOpenTimer.restart();
                            }
                            onExited: {
                                subOpenTimer.stop();
                                closeGraceTimer.restart();
                            }
                            onClicked: {
                                dockWin.subMenuOpen = false;
                                dockWin.revealed = false;
                                StudioRouter.openWith(stIconSlot.modelData.id, "");
                            }
                        }

                        // Drag & Drop directly onto studio icon
                        DropArea {
                            anchors.fill: parent
                            onEntered: (drag) => {
                                if (drag.hasUrls) dockWin.dropStudioId = stIconSlot.modelData.id;
                            }
                            onExited: {
                                if (dockWin.dropStudioId === stIconSlot.modelData.id) dockWin.dropStudioId = "";
                            }
                            onDropped: (drop) => {
                                dockWin.dropStudioId = "";
                                if (!drop.hasUrls || drop.urls.length === 0) return;
                                let paths = [];
                                for (let i = 0; i < drop.urls.length; i++) {
                                    let p = StudioRouter.normalizePath(String(drop.urls[i]));
                                    if (p) paths.push(p);
                                }
                                if (paths.length === 0) return;
                                dockWin.revealed = false;
                                dockWin.subMenuOpen = false;
                                if (stIconSlot.modelData.id === "ArchiveStudio" && paths.length > 1) {
                                    StudioRouter.openPackArchive(paths);
                                } else {
                                    StudioRouter.openWith(stIconSlot.modelData.id, paths[0]);
                                }
                            }
                        }
                    }
                }

                Rectangle {
                    width: 24
                    height: 1
                    anchors.horizontalCenter: parent.horizontalCenter
                    color: Theme.uiBorder
                }

                // Edit Desktop Widgets quick toggle
                Rectangle {
                    width: 38
                    height: 32
                    radius: Theme.uiRad(8)
                    color: ewM.containsMouse ? Qt.alpha(Theme.uiAccent, 0.18) : Qt.alpha(Theme.uiText, 0.05)
                    border.width: 1
                    border.color: ewM.containsMouse ? Theme.uiAccent : Theme.uiBorder
                    Text {
                        anchors.centerIn: parent
                        text: "\uf044"
                        color: ewM.containsMouse ? Theme.uiAccent : Theme.uiTextDim
                        font.family: Theme.uiFontMono
                        font.pixelSize: 12
                    }
                    MouseArea {
                        id: ewM
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: {
                            closeGraceTimer.stop();
                            dockWin.subMenuOpen = false;
                        }
                        onExited: closeGraceTimer.restart()
                        onClicked: {
                            dockWin.revealed = false;
                            StudioRouter.dockOpen = false;
                            StudioRouter.toggleWidgetsEditModeRequested();
                        }
                    }
                }
            }
        }
    }

    // Nested Hover Submenu (to the left of hovered icon: 3 recent files + "Создать пустой")
    Rectangle {
        id: subMenuCard
        readonly property var meta: StudioRouter.studioMeta(dockWin.hoveredStudioId)
        readonly property var recents: StudioRouter.recentsFor(dockWin.hoveredStudioId).slice(0, 3)

        visible: dockWin.effectiveRevealed && dockWin.subMenuOpen && meta !== null
        width: 236
        height: subCol.implicitHeight + 20
        anchors.right: dockStrip.left
        anchors.rightMargin: 8
        y: Math.max(24, Math.min(dockWin.height - height - 24, Math.round(dockWin.hoveredIconY - height * 0.5)))
        radius: Theme.uiRad(12)
        color: Theme.uiIsDark ? Qt.alpha("#0C0D13", 0.96) : Qt.alpha(Theme.uiBg, 0.98)
        border.width: 1.5
        border.color: Qt.alpha(Theme.uiAccent, 0.58)
        z: 30

        HoverHandler {
            id: subHover
            onHoveredChanged: {
                if (hovered) closeGraceTimer.stop();
                else closeGraceTimer.restart();
            }
        }

        ColumnLayout {
            id: subCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 10
            spacing: 6

            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                Text {
                    text: subMenuCard.meta ? subMenuCard.meta.icon : ""
                    color: Theme.uiAccent
                    font.family: Theme.uiFontMono
                    font.pixelSize: 12
                }
                Text {
                    Layout.fillWidth: true
                    text: subMenuCard.meta ? subMenuCard.meta.name : ""
                    color: Theme.uiText
                    font.family: Theme.uiFontDisplay
                    font.pixelSize: 12
                    font.bold: true
                    elide: Text.ElideRight
                }
            }

            Text {
                Layout.fillWidth: true
                text: subMenuCard.meta ? subMenuCard.meta.desc : ""
                color: Theme.uiTextDim
                font.family: Theme.uiFontDisplay
                font.pixelSize: 10
                wrapMode: Text.WordWrap
            }

            // Create empty canvas button
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 28
                radius: Theme.uiRad(7)
                color: newCanvM.containsMouse ? Qt.alpha(Theme.uiAccent, 0.25) : Qt.alpha(Theme.uiAccent, 0.14)
                border.width: 1
                border.color: Qt.alpha(Theme.uiAccent, 0.58)

                Text {
                    anchors.centerIn: parent
                    text: "+ Создать пустой"
                    color: Theme.uiAccent
                    font.family: Theme.uiFontDisplay
                    font.pixelSize: 11
                    font.bold: true
                }
                MouseArea {
                    id: newCanvM
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        let sid = dockWin.hoveredStudioId;
                        dockWin.subMenuOpen = false;
                        dockWin.revealed = false;
                        StudioRouter.openWith(sid, "");
                    }
                }
            }

            // Up to 3 recent files for this studio
            Rectangle {
                visible: subMenuCard.recents.length > 0
                Layout.fillWidth: true
                Layout.preferredHeight: 1
                color: Theme.uiBorder
            }

            Repeater {
                model: subMenuCard.recents
                delegate: Rectangle {
                    id: rItem
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.preferredHeight: 26
                    radius: Theme.uiRad(6)
                    color: rM.containsMouse ? Qt.alpha(Theme.uiAccent, 0.16) : "transparent"

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.leftMargin: 6
                        anchors.rightMargin: 6
                        text: rItem.modelData.name || StudioRouter.baseName(rItem.modelData.path)
                        color: rM.containsMouse ? Theme.uiAccent : Theme.uiText
                        font.family: Theme.uiFontMono
                        font.pixelSize: 10
                        elide: Text.ElideMiddle
                    }
                    MouseArea {
                        id: rM
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            let sid = dockWin.hoveredStudioId;
                            dockWin.subMenuOpen = false;
                            dockWin.revealed = false;
                            StudioRouter.openWith(sid, rItem.modelData.path);
                        }
                    }
                }
            }
        }
    }
}
