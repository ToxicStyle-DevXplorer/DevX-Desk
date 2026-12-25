pragma ComponentBehavior: Bound

// =========================================================================
// [UI] SHORTCUTS DOCK ITEM — Single Manga-Edit App Shortcut Tile
// Supports 4 hover behaviors (jump, magnify, hybrid, static), live state
// slash indicators (running / multi-window / focused / minimized), tooltip & click FX.
// =========================================================================
import QtQuick
import "../../theme"

Item {
    id: tileSlot

    required property var dock
    required property var appData
    required property int itemIndex
    required property real hoverCursorX   // local X inside dock row (-1 when not hovering)
    required property real slotCenterX    // center X of this slot inside dock row

    readonly property int baseSize: dock.dockIconSize
    readonly property string hoverMode: dock.dockHoverMode
    readonly property bool animOk: dock.animOk
    readonly property bool isHovered: itemMouse.containsMouse

    // Smooth magnification wave calculation for macOS Magnification mode
    readonly property real magnifyBoost: {
        if (hoverMode !== "magnify" || hoverCursorX < 0 || !animOk) {
            return 1.0;
        }
        let dist = Math.abs(slotCenterX - hoverCursorX);
        let sigma = Math.max(48, baseSize * 1.55);
        let limit = sigma * 2.1;
        if (dist > limit) return 1.0;
        let influence = Math.cos((dist / limit) * (Math.PI * 0.5));
        return 1.0 + 0.42 * influence * influence;
    }

    readonly property real targetScale: {
        if (!animOk) return 1.0;
        if (hoverMode === "magnify") return magnifyBoost;
        if (hoverMode === "hybrid") return isHovered ? 1.18 : 1.0;
        if (hoverMode === "jump") return isHovered ? 1.06 : 1.0;
        return 1.0; // static
    }

    readonly property real targetLiftY: {
        if (!animOk) return 0;
        if (hoverMode === "jump") return isHovered ? -13 : 0;
        if (hoverMode === "hybrid") return isHovered ? -8 : 0;
        if (hoverMode === "magnify") return -Math.round((magnifyBoost - 1.0) * baseSize * 0.42);
        return 0; // static
    }

    // Dynamic slot width only in magnify mode (slotCenterX is independent of width -> zero binding loop)
    readonly property real desiredSlotW: (hoverMode === "magnify" && animOk)
                                         ? Math.round(baseSize * (0.94 + (magnifyBoost - 1.0) * 0.92)) + 6
                                         : (baseSize + 8)

    width: desiredSlotW
    height: baseSize + 16

    Behavior on width {
        enabled: tileSlot.animOk
        NumberAnimation { duration: Theme.uiDur(130); easing.type: Easing.OutCubic }
    }

    readonly property bool isRunning: !!appData.running
    readonly property bool isMinimized: !!appData.minimized
    readonly property bool isFocused: !!appData.focused
    readonly property int winCount: appData.windowCount || (isRunning ? 1 : 0)
    readonly property string iconSource: dock.resolveIconSource(appData.icon || "")
    readonly property int tileRadius: dock.tileRadius
    readonly property int iconPixelSize: Math.round(baseSize * 0.64)

    // --- Manga HUD Tooltip above hovered icon (lazy Loader: 0 nodes when not hovered) ---
    Loader {
        active: tileSlot.isHovered && !tileSlot.dock.ctxMenuOpen
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: tileBody.top
        anchors.bottomMargin: 10
        z: 60
        sourceComponent: Rectangle {
            height: 24
            width: tipRow.implicitWidth + 18
            radius: tileSlot.dock.tipRadius
            color: tileSlot.dock.tipBgColor
            border.width: 1
            border.color: tileSlot.isMinimized ? Theme.uiWarning : Theme.uiAccent

            Rectangle {
                anchors.left: parent.left
                anchors.leftMargin: 3
                anchors.verticalCenter: parent.verticalCenter
                width: 3
                height: 12
                color: tileSlot.isMinimized ? Theme.uiWarning : Theme.uiAccent
            }

            Row {
                id: tipRow
                anchors.centerIn: parent
                spacing: 6
                leftPadding: 4
                Text {
                    text: tileSlot.appData.name || tileSlot.appData.id || "App"
                    textFormat: Text.PlainText
                    color: Theme.uiText
                    font.family: Theme.uiFontDisplay
                    font.pixelSize: 11
                    font.bold: true
                }
                Text {
                    visible: tileSlot.winCount > 1
                    text: "×" + tileSlot.winCount
                    textFormat: Text.PlainText
                    color: Theme.uiAccent
                    font.family: Theme.uiFontMono
                    font.pixelSize: 10
                    font.bold: true
                    anchors.verticalCenter: parent.verticalCenter
                }
                Text {
                    visible: tileSlot.isMinimized || tileSlot.isRunning
                    text: tileSlot.isMinimized ? "MIN" : (tileSlot.isFocused ? "ACT" : "RUN")
                    textFormat: Text.PlainText
                    color: tileSlot.isMinimized ? Theme.uiWarning : Theme.uiAccent
                    font.family: Theme.uiFontMono
                    font.pixelSize: 9
                    font.bold: true
                    anchors.verticalCenter: parent.verticalCenter
                }
            }
        }
    }

    // --- Main Icon Tile Container (combines hover + launch FX cleanly without fighting) ---
    Item {
        id: tileBody
        width: tileSlot.baseSize
        height: tileSlot.baseSize
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 12

        property real hoverScale: tileSlot.targetScale
        property real hoverY: tileSlot.targetLiftY

        Behavior on hoverScale {
            enabled: tileSlot.animOk
            NumberAnimation {
                duration: Theme.uiDur(tileSlot.hoverMode === "jump" ? 190 : 145)
                easing.type: tileSlot.hoverMode === "jump" ? Easing.OutBack : Easing.OutCubic
                easing.overshoot: tileSlot.hoverMode === "jump" ? 1.8 : 0.0
            }
        }
        Behavior on hoverY {
            enabled: tileSlot.animOk
            NumberAnimation {
                duration: Theme.uiDur(tileSlot.hoverMode === "jump" ? 200 : 145)
                easing.type: tileSlot.hoverMode === "jump" ? Easing.OutBack : Easing.OutCubic
                easing.overshoot: tileSlot.hoverMode === "jump" ? 1.7 : 0.0
            }
        }

        transform: [
            Scale {
                origin.x: tileBody.width * 0.5
                origin.y: tileBody.height
                xScale: tileBody.hoverScale * itemFx.launchScaleX
                yScale: tileBody.hoverScale * itemFx.launchScaleY
            },
            Translate {
                x: itemFx.launchOffsetX
                y: tileBody.hoverY + itemFx.launchOffsetY
            }
        ]

        // Sharp manga offset shadow
        Rectangle {
            visible: (Theme.uiIsManga || Theme.uiIsDark) && tileSlot.dock.dockBgAlpha > 0.08
            x: 2
            y: 2
            width: parent.width
            height: parent.height
            radius: tileSlot.tileRadius
            color: tileSlot.dock.tileShadowColor
        }

        // High-contrast kinetic tile background (always stays sharp regardless of dock transparency)
        Rectangle {
            id: tileCard
            anchors.fill: parent
            radius: tileSlot.tileRadius
            color: tileSlot.isHovered
                   ? tileSlot.dock.tileCardHoverColor
                   : (tileSlot.isFocused ? tileSlot.dock.tileCardFocusColor : tileSlot.dock.tileCardBaseColor)
            border.width: (tileSlot.isHovered || tileSlot.isFocused) ? 1.5 : 1
            border.color: tileSlot.isHovered
                          ? Theme.uiAccent
                          : (tileSlot.isMinimized
                             ? tileSlot.dock.tileBorderMinColor
                             : (tileSlot.isFocused ? tileSlot.dock.tileBorderFocusColor : tileSlot.dock.tileBorderNormalColor))
            clip: tileSlot.isHovered || tileSlot.isFocused

            Behavior on border.color {
                enabled: tileSlot.animOk
                ColorAnimation { duration: Theme.uiDur(120) }
            }
            Behavior on color {
                enabled: tileSlot.animOk
                ColorAnimation { duration: Theme.uiDur(120) }
            }

            // Subtle 45° diagonal top-left corner accent cut
            Rectangle {
                visible: tileSlot.isHovered || tileSlot.isFocused
                x: -6
                y: -6
                width: 14
                height: 14
                rotation: 45
                color: tileSlot.isMinimized ? Theme.uiWarning : Theme.uiAccent
                opacity: tileSlot.isHovered ? 0.95 : 0.68
            }

            // Static hover glow ring
            Rectangle {
                visible: tileSlot.isHovered && tileSlot.hoverMode === "static"
                anchors.fill: parent
                anchors.margins: 2
                radius: Math.max(2, tileSlot.tileRadius - 2)
                color: tileSlot.dock.tileStaticGlowFill
                border.width: 1
                border.color: tileSlot.dock.tileStaticGlowBorder
            }

            // Hybrid hover bottom manga slash highlight
            Rectangle {
                visible: tileSlot.isHovered && tileSlot.hoverMode === "hybrid"
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: 2.5
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: "#FF2A6D" }
                    GradientStop { position: 0.5; color: Theme.uiAccent }
                    GradientStop { position: 1.0; color: "#05D9E8" }
                }
            }

            // System Application Icon
            Image {
                id: appIconImg
                anchors.centerIn: parent
                width: tileSlot.iconPixelSize
                height: width
                source: tileSlot.iconSource
                sourceSize.width: 96
                sourceSize.height: 96
                cache: true
                smooth: true
                mipmap: true
                asynchronous: true
                fillMode: Image.PreserveAspectFit
                visible: status === Image.Ready
                opacity: tileSlot.isMinimized ? 0.76 : 1.0
            }

            // Clean Fallback Emblem (lazy Loader: 0 nodes when system icon is loaded)
            Loader {
                active: appIconImg.status !== Image.Ready
                anchors.centerIn: parent
                width: tileSlot.iconPixelSize
                height: width
                sourceComponent: Item {
                    anchors.fill: parent

                    Rectangle {
                        anchors.fill: parent
                        radius: Math.max(4, Math.round(width * 0.22))
                        color: tileSlot.dock.tileFallbackFill
                        border.width: 1
                        border.color: tileSlot.dock.tileFallbackBorder
                    }

                    Text {
                        anchors.centerIn: parent
                        text: tileSlot.appData.glyph || ((tileSlot.appData.name || tileSlot.appData.id || "?").slice(0, 2).toUpperCase())
                        textFormat: Text.PlainText
                        color: Theme.uiAccent
                        font.family: tileSlot.appData.glyph ? Theme.uiFontMono : Theme.uiFontDisplay
                        font.pixelSize: Math.max(12, Math.round(parent.width * 0.46))
                        font.bold: true
                    }
                }
            }

            // Multi-window count badge (when 2+ windows of this app exist on the active workspace)
            Rectangle {
                visible: tileSlot.winCount >= 2 && !tileSlot.isMinimized
                anchors.top: parent.top
                anchors.right: parent.right
                anchors.margins: 2
                width: Math.max(14, cntTxt.implicitWidth + 6)
                height: 14
                radius: 4
                color: Theme.uiAccent
                border.width: 1
                border.color: Theme.uiBg

                Text {
                    id: cntTxt
                    anchors.centerIn: parent
                    text: String(Math.min(9, tileSlot.winCount))
                    textFormat: Text.PlainText
                    color: Theme.uiOnAccent
                    font.family: Theme.uiFontMono
                    font.pixelSize: 8
                    font.bold: true
                }
            }

            // Minimized micro-badge in top-right corner
            Rectangle {
                visible: tileSlot.isMinimized
                anchors.top: parent.top
                anchors.right: parent.right
                anchors.margins: 3
                width: 8
                height: 8
                radius: 2
                color: Theme.uiWarning
                border.width: 1
                border.color: Theme.uiBg
            }
        }

        // Launch FX Layer (Kinetic Bounce / Katana Slash / Shatter Pulse / Glitch Zoom)
        ShortcutsFx_UX {
            id: itemFx
            dock: tileSlot.dock
            tileRadius: tileSlot.tileRadius
        }
    }

    // --- Manga State Indicator Under Icon (always crisp & clear of any decorative labels) ---
    Item {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 3
        width: 26
        height: 4
        visible: tileSlot.isRunning || tileSlot.isMinimized

        // Multi-window micro-slashes (2+ windows on active workspace)
        Row {
            visible: tileSlot.isRunning && !tileSlot.isMinimized && tileSlot.winCount >= 2
            anchors.centerIn: parent
            spacing: 3
            Repeater {
                model: Math.max(0, Math.min(3, tileSlot.winCount))
                delegate: Rectangle {
                    width: 6
                    height: tileSlot.isFocused ? 3 : 2
                    radius: 0.5
                    color: tileSlot.isFocused ? Theme.uiAccent : tileSlot.dock.indicatorTextDim78
                }
            }
        }

        // Single-window active / running blade slash
        Rectangle {
            visible: tileSlot.isRunning && !tileSlot.isMinimized && tileSlot.winCount < 2
            anchors.centerIn: parent
            width: tileSlot.isFocused ? 18 : 11
            height: tileSlot.isFocused ? 3 : 2
            radius: 0.5
            color: tileSlot.isFocused ? Theme.uiAccent : tileSlot.dock.indicatorTextDim72

            Behavior on width {
                enabled: tileSlot.animOk
                NumberAnimation { duration: Theme.uiDur(150); easing.type: Easing.OutCubic }
            }

            Rectangle {
                visible: tileSlot.isFocused
                anchors.centerIn: parent
                width: parent.width + 4
                height: 1
                color: tileSlot.dock.indicatorFocusGlow
            }
        }

        // Minimized dashed 2-segment indicator (special:minimized)
        Row {
            visible: tileSlot.isMinimized
            anchors.centerIn: parent
            spacing: 3
            Rectangle { width: 5; height: 2; radius: 0.5; color: Theme.uiWarning; opacity: 0.90 }
            Rectangle { width: 5; height: 2; radius: 0.5; color: Theme.uiWarning; opacity: 0.55 }
        }
    }

    // --- Pointer Interaction (LMB: Launch/Focus/Restore, RMB: Context Menu) ---
    MouseArea {
        id: itemMouse
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: (mouse) => {
            if (mouse.button === Qt.RightButton) {
                let targetPanel = tileSlot.dock.activePanelItem;
                let pt = targetPanel ? tileSlot.mapToItem(targetPanel, tileSlot.width * 0.5, 0) : null;
                tileSlot.dock.openContextMenu(tileSlot.appData, pt ? pt.x : 0);
            } else {
                tileSlot.dock.closeContextMenu();
                itemFx.trigger(tileSlot.dock.dockLaunchAnim);
                tileSlot.dock.triggerPanelPulse();
                tileSlot.dock.activateApp(tileSlot.appData);
            }
        }
    }
}
