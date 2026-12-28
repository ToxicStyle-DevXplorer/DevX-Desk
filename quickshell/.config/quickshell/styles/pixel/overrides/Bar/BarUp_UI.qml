pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import "../../../../theme"
import "../../../../services"

Item {
    id: topIsland
    required property var barWindow
    readonly property var ui: barWindow.ui

    readonly property int slotStep: 24
    readonly property int activeIndex: Math.max(0, Math.min(barWindow.maxVisibleWs - 1, barWindow.activeWsId - 1))
    readonly property bool containsPointer: plaqueHover.hovered || wsTrackHover.hovered || popupHovered
    readonly property var winModeIcons: ({ "pin": "\uf08d", "full": "\uf065", "float": "\uf2d2" })

    // Маппинг Nerd Font глифов -> кастомные 1px пиксель-арт спрайты
    readonly property var glyphSpriteMap: ({
        "\uf0ac": "globe", "\uf269": "globe", "\uf268": "globe",
        "\uf120": "term",
        "\uf121": "code", "\ue62b": "code", "\ue632": "code",
        "\uf2c6": "chat", "\uf1ff": "chat", "\uf198": "chat",
        "\uf07b": "folder",
        "\uf249": "doc", "\uf02d": "doc"
    })

    // =========================================================================
    // КАСТОМНЫЕ 1px ПИКСЕЛЬ-АРТ СПРАЙТЫ
    // =========================================================================
    readonly property var sprGlobe: [
        "....OOOOO....",
        "..OOLGLGGOO..",
        ".OLRGGBGGLGO.",
        ".OBBBBBBBBBO.",
        "OLGBGGBGGBGSO",
        "OGGBGGBGGBGSO",
        "OBBBBBBBBBBBO",
        "OGGBGGBGGBGSO",
        "OSGBGGBGGBDSO",
        ".OBBBBBBBBDO.",
        ".OSGSSBSSGDO.",
        "..OOSSGSSOO..",
        "....OOOOO...."
    ]

    readonly property var sprTerm: [
        "II..........",
        ".II.........",
        "..II........",
        "...II.......",
        "..II........",
        ".II.........",
        "II...IIIIII.",
        ".....SSSSSS."
    ]

    readonly property var sprCode: [
        ".........I......",
        "........II......",
        "..II....I...II..",
        ".II....II....II.",
        "II.....I......II",
        ".II...II.....II.",
        "..II..I.....II..",
        ".....II.........",
        ".....I.........."
    ]

    readonly property var sprChat: [
        "..........OO",
        ".......OOLLO",
        "....OOLLLWLO",
        ".OOLLLLWGWLO",
        "OOLLLLGGGWO.",
        ".OOOMMMGWWO.",
        "....OOGWWO..",
        "....OGGWO...",
        "....OOOOO..."
    ]

    readonly property var sprFolder: [
        "OOOOO........",
        "OLLMOOOOOOOO.",
        "OLMMLLLLLLLOO",
        "OOOOOOOOOOOOO",
        "OLLLLLLLLLLMO",
        "OLMMMMMMMMMSO",
        "OMMMMMMMMMMSO",
        "OMMMMMMMMMDSO",
        "ODDDDDDDDDDDO",
        "OOOOOOOOOOOOO"
    ]

    readonly property var sprDoc: [
        "OOOOOOOOO..",
        "OLLLLLLLOO.",
        "OLMMMMMLDSO",
        "OLMIIIIMOOO",
        "OLMMMMMMMDO",
        "OLMIIIIIMDO",
        "OLMMMMMMMDO",
        "OLMIIIIMMDO",
        "OLMMMMMMMDO",
        "ODDDDDDDDDO",
        "OOOOOOOOOOO"
    ]

    readonly property var sprStoneCoin: [
        "...OOOOO...",
        ".OOLLLLLOO.",
        ".OLMMMMMSO.",
        "OLMMMMMMDSO",
        "OLMMMMMMDSO",
        "OMMMMMMMDSO",
        "OMMMMMMDDSO",
        "OSMMMMMDDSO",
        ".OSMMMMDSO.",
        ".OODDDDDOO.",
        "...OOOOO..."
    ]

    readonly property var sprAmberDot: [
        "..OOO..",
        ".OGRGO.",
        "OGRLGDO",
        "OGGGGDO",
        "OGGGDDO",
        ".OGDDO.",
        "..OOO.."
    ]

    readonly property var sprDiamond: [
        "....O....",
        "...OLO...",
        "..OLRLO..",
        ".OLRGGDO.",
        "OLGGGGGDO",
        ".OGGGDDO.",
        "..OGDDO..",
        "...ODO...",
        "....O...."
    ]

    readonly property var sprDividerLeaf: [
        ".......OOO.",
        ".....OOMLO.",
        "....OMLLMO.",
        "...OMLVMMO.",
        "..OMLVMMDO.",
        ".OMLVMMDSO.",
        ".OMVMMDSO..",
        ".OMVMDSO...",
        ".OVMDDO....",
        ".OVOOO.....",
        "OV.........",
        "O.........."
    ]

    readonly property var sprGridTile: [
        "OOOOO..OOOOO",
        "OLLIO..OLLIO",
        "OIIIO..OIIIO",
        "OIIIO..OIIIO",
        "OOOOO..OOOOO",
        "............",
        "............",
        "OOOOO..OOOOO",
        "OIIIO..OIIIO",
        "OIIIO..OIIIO",
        "OIIIO..OIIIO",
        "OOOOO..OOOOO"
    ]

    readonly property var sprSwapArrows: [
        ".........II...",
        "..........II..",
        ".IIIIIIIIIIII.",
        ".IIIIIIIIIIII.",
        "..........II..",
        ".........II...",
        "..............",
        "...II.........",
        "..II..........",
        ".IIIIIIIIIIII.",
        ".IIIIIIIIIIII.",
        "..II..........",
        "...II........."
    ]

    // Предвычисленные траектории 7 разлетающихся листьев (0% CPU в простое)
    readonly property var leafBurstSpec: [
        { dx: -24, dy: -16, rot: -85,  tone: "orange", maple: true,  flip: false },
        { dx: -14, dy: -22, rot: -45,  tone: "gold",   maple: false, flip: true  },
        { dx:   2, dy: -24, rot:  25,  tone: "red",    maple: true,  flip: false },
        { dx:  18, dy: -20, rot:  65,  tone: "green",  maple: false, flip: false },
        { dx:  26, dy:  -8, rot:  95,  tone: "orange", maple: true,  flip: true  },
        { dx: -20, dy:  14, rot: -110, tone: "red",    maple: false, flip: true  },
        { dx:  20, dy:  16, rot:  120, tone: "gold",   maple: false, flip: false }
    ]

    function drawPixelIcon(ctx: var, cw: real, ch: real, kind: string, urgent: bool): void {
        if (cw <= 0 || ch <= 0) return;
        ctx.setTransform(1, 0, 0, 1, 0, 0);
        ctx.globalAlpha = 1.0;
        ctx.clearRect(0, 0, cw, ch);
        ctx.imageSmoothingEnabled = false;
        const u = topIsland.ui;
        let spr = null;
        let pal = null;

        if (kind === "globe") {
            spr = sprGlobe;
            pal = {
                "O": u.pxOutline,
                "L": urgent ? "#fff9ec" : u.pxGoldLight,
                "R": urgent ? "#ffffff" : u.pxGoldRim,
                "G": urgent ? u.pxGoldLight : u.pxGoldBg,
                "S": urgent ? u.pxGoldBg : u.pxGoldMid,
                "B": urgent ? u.pxRedDark : u.pxBorderOuter,
                "D": urgent ? u.pxRedDark : u.pxGoldShadow
            };
        } else if (kind === "term") {
            spr = sprTerm;
            pal = {
                "I": urgent ? "#fff9ec" : u.pxInk,
                "S": urgent ? u.pxGoldLight : u.pxInkDim
            };
        } else if (kind === "code") {
            spr = sprCode;
            pal = { "I": urgent ? "#fff9ec" : u.pxInk };
        } else if (kind === "chat") {
            spr = sprChat;
            pal = {
                "O": u.pxOutline,
                "W": "#fff9ec",
                "L": u.pxParchmentLight,
                "G": u.pxParchmentShade,
                "M": u.pxInkDim
            };
        } else if (kind === "folder") {
            spr = sprFolder;
            pal = {
                "O": u.pxOutline,
                "L": u.pxGoldLight,
                "M": u.pxGoldBg,
                "S": u.pxBorderOuter,
                "D": u.pxGoldShadow
            };
        } else if (kind === "doc") {
            spr = sprDoc;
            pal = {
                "O": u.pxOutline,
                "L": u.pxParchmentLight,
                "M": u.pxParchment,
                "S": u.pxParchmentShade,
                "D": u.pxBorderGold,
                "I": u.pxInkDim
            };
        } else if (kind === "stone") {
            spr = sprStoneCoin;
            pal = {
                "O": u.pxOutline,
                "L": urgent ? "#fff9ec" : u.pxStoneLight,
                "M": urgent ? u.pxParchmentShade : u.pxStone,
                "S": urgent ? u.pxStone : u.pxStoneMid,
                "D": urgent ? u.pxRedDark : u.pxStoneDark
            };
        } else if (kind === "dot") {
            spr = sprAmberDot;
            pal = {
                "O": u.pxBorderOuter,
                "G": u.pxGoldBg,
                "R": u.pxGoldLight,
                "L": u.pxGoldRim,
                "D": u.pxGoldDark
            };
        } else if (kind === "diamond") {
            spr = sprDiamond;
            pal = {
                "O": u.pxOutline,
                "L": urgent ? u.pxGoldRim : u.pxGoldLight,
                "R": "#fff9ec",
                "G": urgent ? u.pxOrangeBadge : u.pxGoldBg,
                "D": urgent ? u.pxRedDark : u.pxGoldDark
            };
        } else if (kind === "leaf") {
            spr = sprDividerLeaf;
            pal = {
                "O": u.pxOutline,
                "L": u.pxLeafLight,
                "M": u.pxLeafGreen,
                "S": u.pxMoss,
                "D": u.pxLeafDark,
                "V": u.pxBranch
            };
        } else if (kind === "grid") {
            spr = sprGridTile;
            pal = { "O": u.pxOutline, "L": u.pxFrameBronze, "I": u.pxInk };
        } else if (kind === "swap") {
            spr = sprSwapArrows;
            pal = { "I": u.pxInk };
        }

        if (!spr || !pal) return;
        const sw = spr[0].length;
        const sh = spr.length;
        const ox = Math.floor((cw - sw) / 2);
        const oy = Math.floor((ch - sh) / 2);
        u.drawSprite(ctx, spr, ox, oy, pal, false, false, 1);
    }

    property int hoveredWsId: -1
    property bool popupHovered: false
    property double _lastWheelMs: 0
    property double _lastCycleWheelMs: 0
    property string clipMiniStatus: ""
    property var hoveredWindows: []

    function triggerClipNotice(label: string): void {
        clipMiniStatus = label || "COPY";
        clipStatusTimer.restart();
    }

    Component.onDestruction: {
        closePopupTimer.stop();
        clipStatusTimer.stop();
        activeTile.stopAllAnims();
    }

    Connections {
        target: topIsland.barWindow
        function onShownChanged(): void {
            if (!topIsland.barWindow.shown) {
                topIsland.popupHovered = false;
                topIsland.hoveredWsId = -1;
                closePopupTimer.stop();
                activeTile.snapTo(activeTile.targetCenterX, topIsland.barWindow.activeWsId);
            }
        }
        function onActiveWsIdChanged(): void {
            if (!activeTile._initialized) return;
            const newId = topIsland.barWindow.activeWsId;
            const newIdx = Math.max(0, Math.min(topIsland.barWindow.maxVisibleWs - 1, newId - 1));
            const newTargetX = newIdx * topIsland.slotStep + topIsland.slotStep * 0.5;
            if (Math.abs(newTargetX - activeTile.toCenterX) < 0.5) {
                activeTile.pendingWsId = newId;
                if (!activeTile.inTransition) activeTile.displayWsId = newId;
            } else {
                activeTile.startTransition(newTargetX, newId);
            }
        }
    }

    Timer {
        id: clipStatusTimer
        interval: 950
        onTriggered: topIsland.clipMiniStatus = ""
    }

    Timer {
        id: closePopupTimer
        interval: 220
        onTriggered: {
            if (!topIsland.popupHovered && !wsTrackHover.hovered) {
                topIsland.hoveredWsId = -1;
            }
        }
    }

    function normalizeAddr(raw: string): string {
        return raw.startsWith("0x") ? raw : ("0x" + raw);
    }

    function hyprWorkspace(wsArg: var): void {
        const arg = String(wsArg || "").trim();
        if (arg !== "") Quickshell.execDetached(["hyprctl", "dispatch", "workspace", arg]);
    }

    function hyprFocusWindow(addr: string, fallbackWs: int): void {
        const a = String(addr || "").trim();
        if (a !== "") Quickshell.execDetached(["hyprctl", "dispatch", "focuswindow", "address:" + normalizeAddr(a)]);
        else if (fallbackWs > 0) Quickshell.execDetached(["hyprctl", "dispatch", "workspace", String(fallbackWs)]);
    }

    function hyprCloseWindow(addr: string): void {
        const a = String(addr || "").trim();
        if (a !== "") Quickshell.execDetached(["hyprctl", "dispatch", "closewindow", "address:" + normalizeAddr(a)]);
    }

    function hyprCycleWindow(dir: string): void {
        const d = String(dir || "").trim();
        Quickshell.execDetached(d !== "" ? ["hyprctl", "dispatch", "cyclenext", d] : ["hyprctl", "dispatch", "cyclenext"]);
    }

    function handleClipboardModifiers(mouse: var): bool {
        if (mouse.modifiers & Qt.ControlModifier) {
            if (mouse.button === Qt.LeftButton) { barWindow.copyActiveWindowMeta(); return true; }
            if (mouse.button === Qt.RightButton) { barWindow.smartPaste("up"); return true; }
            if (mouse.button === Qt.MiddleButton) { barWindow.captureRegion(); return true; }
        }
        return false;
    }

    function focusClient(item: var): void {
        if (!item) return;
        const rawAddr = item.address || "";
        const waylandWin = item.wayland || null;
        const targetWs = topIsland.hoveredWsId;
        topIsland.popupHovered = false;
        topIsland.hoveredWsId = -1;
        Qt.callLater(() => {
            if (rawAddr !== "") topIsland.hyprFocusWindow(rawAddr, targetWs);
            else if (targetWs > 0) topIsland.hyprWorkspace(targetWs);
            if (waylandWin && typeof waylandWin.activate === "function") waylandWin.activate();
        });
    }

    function closeClient(item: var): void {
        if (!item || !item.address) return;
        topIsland.hyprCloseWindow(item.address);
    }

    function rebuildHoveredWindows(): void {
        const targetWs = hoveredWsId;
        if (targetWs <= 0 || !Hyprland.toplevels || !Hyprland.toplevels.values) {
            if (hoveredWindows.length > 0) hoveredWindows = [];
            return;
        }
        const wins = Hyprland.toplevels.values;
        const focusedAddr = (Hyprland.focusedToplevel && Hyprland.focusedToplevel.address) ? Hyprland.focusedToplevel.address : "";
        const result = [];
        for (let i = 0; i < wins.length; i++) {
            const w = wins[i];
            if (!w || !w.workspace || w.workspace.id !== targetWs) continue;
            const ipc = w.lastIpcObject;
            const appClass = ipc ? (ipc["class"] || ipc.initialClass || w.appId || "window") : (w.appId || "window");
            const title = w.title || (ipc ? ipc.title : "") || appClass;
            const addr = w.address || (ipc ? ipc.address : "") || "";
            const info = ui.clientInfoForWindow(w);
            result.push({
                "wayland": w.wayland || null,
                "address": addr,
                "appClass": appClass,
                "title": title,
                "glyph": info.glyph !== "" ? info.glyph : "\uf2d0",
                "isFocused": (focusedAddr !== "" && addr === focusedAddr),
                "isFloating": Boolean(ipc && ipc.floating),
                "isFullscreen": Boolean(w.fullscreen && w.fullscreen !== 0)
            });
        }
        hoveredWindows = result;
    }

    onHoveredWsIdChanged: rebuildHoveredWindows()

    Connections {
        target: topIsland.barWindow
        enabled: topIsland.hoveredWsId > 0
        function onWsSnapshotChanged(): void { topIsland.rebuildHoveredWindows(); }
    }

    // Позиционирование полного 72px холста слева
    x: Math.max(0, barWindow.barMargin - 4)
    y: barWindow.shown ? 0 : barWindow.hiddenY
    width: Math.max(180, leftRow.implicitWidth + 64)
    height: barWindow.plaqueCanvasH

    Behavior on y {
        enabled: !topIsland.ui.perfMode
        NumberAnimation { duration: topIsland.ui.uiDur(210); easing.type: topIsland.ui.uiEaseStd }
    }
    Behavior on width {
        enabled: !topIsland.ui.perfMode
        NumberAnimation { duration: topIsland.ui.uiDur(180); easing.type: topIsland.ui.uiEaseStd }
    }

    // Детализированная 1px орнаментальная пергаментная табличка (вариант "left")
    Canvas {
        id: plaqueBg
        anchors.fill: parent
        renderStrategy: Canvas.Cooperative
        readonly property bool darkFlag: topIsland.ui.isDark
        onDarkFlagChanged: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        Component.onCompleted: requestPaint()
        onPaint: topIsland.ui.paintOrnatePlaque(getContext("2d"), width, height, "left")
    }

    // Зона кликов/hover строго по телу таблички
    Item {
        id: plaqueBodyZone
        x: topIsland.barWindow.plaquePadX
        y: topIsland.barWindow.plaqueBodyY
        width: Math.max(40, parent.width - topIsland.barWindow.plaquePadX * 2)
        height: topIsland.barWindow.plaqueBodyH

        HoverHandler { id: plaqueHover }

        WheelHandler {
            target: plaqueBodyZone
            onWheel: function(event) {
                const now = Date.now();
                if (now - topIsland._lastWheelMs < 60) return;
                topIsland._lastWheelMs = now;
                if (event.angleDelta.y > 0) topIsland.hyprWorkspace("e-1");
                else if (event.angleDelta.y < 0) topIsland.hyprWorkspace("e+1");
            }
        }

        MouseArea {
            anchors.fill: parent
            hoverEnabled: false
            acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
            z: 2
            onDoubleClicked: function(mouse) {
                if (mouse.button === Qt.LeftButton && mouse.modifiers === Qt.NoModifier) {
                    topIsland.barWindow.toggleEmptyWorkspace();
                }
            }
            onClicked: function(mouse) {
                if (topIsland.handleClipboardModifiers(mouse)) return;
                if (mouse.button === Qt.MiddleButton) SystemState.runDevxWall();
                else if (mouse.button === Qt.RightButton) {
                    if (mouse.modifiers & Qt.ShiftModifier) SystemState.togglePowerMenu();
                    else Theme.openComponentStyle("bar", "Top Bar");
                }
            }
        }

        Row {
            id: leftRow
            anchors.centerIn: parent
            spacing: 7
            z: 10

            // --- ТРЕК ВОРКСПЕЙСОВ: КВАДРАТИК -> КАПЛЯ (iOS) -> КВАДРАТИК + ЛИСТЬЯ ---
            Item {
                id: wsTrack
                anchors.verticalCenter: parent.verticalCenter
                width: topIsland.barWindow.maxVisibleWs * topIsland.slotStep
                height: 24

                HoverHandler {
                    id: wsTrackHover
                    onHoveredChanged: {
                        if (hovered) closePopupTimer.stop();
                        else closePopupTimer.restart();
                    }
                }

                // Неактивные слоты (иконки, точки, urgent-медальон, MouseArea)
                Row {
                    anchors.fill: parent
                    spacing: 0
                    z: 2

                    Repeater {
                        model: topIsland.barWindow.maxVisibleWs

                        delegate: Item {
                            id: wsSlot
                            required property int index
                            readonly property int wsId: index + 1
                            readonly property bool isCurrent: topIsland.barWindow.activeWsId === wsId
                            readonly property bool coveredByActive: wsSlot.isCurrent && !activeTile.inTravel && activeTile.displayWsId === wsSlot.wsId && activeTile.clampedMorph < 0.55
                            readonly property int winCount: topIsland.barWindow.wsSnapshot.counts[wsId]
                            readonly property bool occupied: winCount > 0
                            readonly property bool isUrgent: SystemState.urgentWsId === wsId
                            readonly property string appGlyph: topIsland.barWindow.wsSnapshot.bestGlyphs[wsId]
                            readonly property bool isHovered: topIsland.hoveredWsId === wsId
                            readonly property string spriteKind: {
                                if (appGlyph !== "" && topIsland.glyphSpriteMap[appGlyph] !== undefined)
                                    return topIsland.glyphSpriteMap[appGlyph];
                                if (appGlyph === "")
                                    return occupied ? "stone" : "dot";
                                return "";
                            }

                            width: topIsland.slotStep
                            height: 24

                            // Срочный (urgent) воркспейс — круглый сургучно-оранжевый медальон
                            Rectangle {
                                visible: !wsSlot.coveredByActive && wsSlot.isUrgent
                                anchors.centerIn: parent
                                width: 20
                                height: 20
                                radius: 10
                                color: topIsland.ui.pxOrangeBadge
                                border.width: 1
                                border.color: topIsland.ui.pxOutline

                                Rectangle {
                                    anchors.fill: parent
                                    anchors.margins: 1
                                    radius: 9
                                    color: "transparent"
                                    border.width: 1
                                    border.color: Qt.alpha(topIsland.ui.pxGoldLight, 0.55)
                                }
                            }

                            // Подсветка при наведении на неактивный слот
                            Rectangle {
                                visible: !wsSlot.coveredByActive && !wsSlot.isUrgent && wsSlot.isHovered
                                anchors.centerIn: parent
                                width: 21
                                height: 21
                                color: Qt.alpha(topIsland.ui.pxGoldBg, 0.25)
                                border.width: 1
                                border.color: topIsland.ui.pxBorderGold
                            }

                            // Кастомный 1px пиксель-арт спрайт (всегда отрисован в текстуре, скрывается через opacity без вспышек)
                            Canvas {
                                visible: wsSlot.spriteKind !== ""
                                opacity: wsSlot.coveredByActive ? 0.0 : 1.0
                                anchors.centerIn: parent
                                width: 18
                                height: 16
                                renderStrategy: Canvas.Immediate

                                readonly property string curKind: wsSlot.spriteKind
                                readonly property bool curUrgent: wsSlot.isUrgent
                                readonly property bool darkFlag: topIsland.ui.isDark

                                onCurKindChanged: if (curKind !== "") requestPaint()
                                onCurUrgentChanged: if (curKind !== "") requestPaint()
                                onDarkFlagChanged: if (curKind !== "") requestPaint()
                                Component.onCompleted: if (curKind !== "") requestPaint()

                                onPaint: if (curKind !== "") topIsland.drawPixelIcon(getContext("2d"), width, height, curKind, curUrgent)
                            }

                            // Fallback на Nerd Font для редких приложений
                            Text {
                                anchors.centerIn: parent
                                visible: !wsSlot.coveredByActive && wsSlot.spriteKind === "" && wsSlot.appGlyph !== ""
                                text: wsSlot.appGlyph
                                textFormat: Text.PlainText
                                renderType: Text.QtRendering
                                font.family: topIsland.ui.uiFontMono
                                font.pixelSize: topIsland.ui.fs12
                                font.bold: true
                                color: wsSlot.isUrgent ? "#fff9ec" : topIsland.ui.pxInk
                            }

                            // Индикатор нескольких окон на слоте
                            Rectangle {
                                visible: !wsSlot.coveredByActive && wsSlot.winCount > 1
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.bottom: parent.bottom
                                width: Math.min(12, 4 + (wsSlot.winCount - 1) * 3)
                                height: 2
                                color: wsSlot.isUrgent ? topIsland.ui.pxGoldRim : topIsland.ui.pxBorderGold
                            }

                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                                onEntered: {
                                    closePopupTimer.stop();
                                    topIsland.hoveredWsId = wsSlot.wsId;
                                }
                                onExited: closePopupTimer.restart()
                                onClicked: function(mouse) {
                                    if (topIsland.handleClipboardModifiers(mouse)) return;
                                    if (mouse.button === Qt.LeftButton) {
                                        topIsland.hoveredWsId = -1;
                                        topIsland.hyprWorkspace(wsSlot.wsId);
                                    } else if (mouse.button === Qt.MiddleButton) {
                                        SystemState.runDevxWall();
                                    } else if (mouse.button === Qt.RightButton) {
                                        SystemState.togglePowerMenu();
                                    }
                                }
                            }
                        }
                    }
                }

                // Слой вылетающих пиксельных листьев (чистый GPU, 0% CPU в покое)
                Item {
                    id: leafBurstLayer
                    anchors.fill: parent
                    z: 8
                    property bool active: false
                    property real progress: 0.0
                    property real originX: 12
                    property real originY: 12

                    function trigger(cx: real): void {
                        if (topIsland.ui.perfMode || !topIsland.barWindow.shown) return;
                        originX = cx;
                        originY = 12;
                        active = true;
                        burstAnim.restart();
                    }

                    NumberAnimation {
                        id: burstAnim
                        target: leafBurstLayer
                        property: "progress"
                        from: 0.0
                        to: 1.0
                        duration: topIsland.ui.uiDur(440)
                        easing.type: Easing.OutCubic
                        onStopped: {
                            leafBurstLayer.active = false;
                            leafBurstLayer.progress = 0.0;
                        }
                    }

                    Repeater {
                        model: topIsland.leafBurstSpec

                        delegate: Canvas {
                            id: burstLeaf
                            required property var modelData
                            readonly property real t: leafBurstLayer.progress

                            visible: true
                            width: 12
                            height: 10
                            x: leafBurstLayer.originX - width * 0.5
                            y: leafBurstLayer.originY - height * 0.5
                            renderStrategy: Canvas.Immediate

                            opacity: leafBurstLayer.active
                                     ? (t < 0.14 ? (t / 0.14) : Math.max(0.0, 1.0 - (t - 0.14) / 0.86))
                                     : 0.0
                            scale: t < 0.22 ? (0.45 + 0.65 * (t / 0.22)) : (1.10 - 0.35 * ((t - 0.22) / 0.78))
                            rotation: modelData.rot * t
                            transform: Translate {
                                x: burstLeaf.modelData.dx * burstLeaf.t
                                y: burstLeaf.modelData.dy * burstLeaf.t + 10.0 * burstLeaf.t * burstLeaf.t
                            }

                            readonly property bool darkFlag: topIsland.ui.isDark
                            onDarkFlagChanged: requestPaint()
                            Component.onCompleted: requestPaint()
                            onPaint: {
                                if (width <= 0 || height <= 0) return;
                                const ctx = getContext("2d");
                                ctx.setTransform(1, 0, 0, 1, 0, 0);
                                ctx.globalAlpha = 1.0;
                                ctx.clearRect(0, 0, width, height);
                                ctx.imageSmoothingEnabled = false;
                                if (modelData.maple) {
                                    topIsland.ui.drawAutumnLeaf(ctx, 0, 0, modelData.tone, modelData.flip, false);
                                } else {
                                    topIsland.ui.drawSmallLeaf(ctx, 2, 2, modelData.tone, modelData.flip, false);
                                }
                            }
                        }
                    }
                }

                // Морфинг активного воркспейса: квадратик -> микро-круглешок -> капля (iOS) -> квадратик
                Item {
                    id: activeTile
                    anchors.fill: parent
                    z: 6

                    readonly property real targetCenterX: topIsland.activeIndex * topIsland.slotStep + topIsland.slotStep * 0.5
                    property bool _initialized: false
                    property bool inTransition: false
                    property bool inTravel: false

                    property real fromCenterX: 12
                    property real toCenterX: 12
                    property real travelT: 1.0
                    property real wakePhase: 0.0
                    property real morph: 0.0          // 0 = квадрат 22x22, 1 = микро-круглешок 10x10
                    property int moveDir: 1
                    property real travelDist: 0
                    property int travelDur: 230

                    property int displayWsId: topIsland.barWindow.activeWsId
                    property int pendingWsId: topIsland.barWindow.activeWsId

                    // Рябь в точке приземления капли
                    property bool splashActive: false
                    property real splashProgress: 0.0
                    property real splashX: 12

                    // Вычисляемая геометрия текущей капли
                    readonly property real clampedMorph: Math.max(0.0, Math.min(1.0, morph))
                    readonly property real curSize: Math.max(10.0, 22.0 - 12.0 * morph)
                    readonly property real curRadius: clampedMorph * (curSize * 0.5)
                    readonly property real liveCenterX: fromCenterX + (toCenterX - fromCenterX) * travelT

                    readonly property real speedBell: inTravel ? Math.sin(Math.PI * Math.max(0.0, Math.min(1.0, wakePhase))) : 0.0
                    readonly property real tailStretch: speedBell * Math.min(1.0, travelDist / 32.0)
                    readonly property real arcY: -1.8 * speedBell
                    readonly property real centerY: 12.0 + arcY

                    // Основная капля (растягивается по ходу движения)
                    readonly property real beadW: 10.0 + 5.0 * tailStretch
                    readonly property real beadH: 10.0 - 2.0 * tailStretch
                    readonly property real beadX: liveCenterX - beadW * 0.5
                    readonly property real beadY: centerY - beadH * 0.5

                    // Перешеек хвоста (сливается с основной каплей без шва)
                    readonly property real t1Size: 7.4 * (0.55 + 0.45 * tailStretch)
                    readonly property real t1Cx: liveCenterX - moveDir * (3.8 + 3.2 * tailStretch)
                    readonly property real t1Cy: centerY + 0.4 * tailStretch

                    // Отрывающаяся средняя капля (с запасом под золотую заливку)
                    readonly property real t2Size: Math.max(3.6, 5.2 * (0.45 + 0.55 * tailStretch))
                    readonly property real t2Cx: liveCenterX - moveDir * (7.2 + 6.4 * tailStretch)
                    readonly property real t2Cy: centerY + 0.8 * tailStretch

                    // Микро-капля шлейфа (без чёрной обводки)
                    readonly property real t3Size: Math.max(2.4, 3.2 * tailStretch)
                    readonly property real t3Cx: liveCenterX - moveDir * (10.5 + 8.5 * tailStretch)
                    readonly property real t3Cy: centerY + 1.0 * tailStretch

                    Component.onCompleted: {
                        const cx = targetCenterX;
                        fromCenterX = cx;
                        toCenterX = cx;
                        splashX = cx;
                        travelT = 1.0;
                        displayWsId = topIsland.barWindow.activeWsId;
                        pendingWsId = topIsland.barWindow.activeWsId;
                        _initialized = true;
                    }

                    function stopAllAnims(): void {
                        dropFullSeq.stop();
                        dropTravelSeq.stop();
                        splashAnim.stop();
                        splashActive = false;
                        splashProgress = 0.0;
                    }

                    function snapTo(cx: real, wsId: int): void {
                        stopAllAnims();
                        fromCenterX = cx;
                        toCenterX = cx;
                        travelT = 1.0;
                        wakePhase = 0.0;
                        morph = 0.0;
                        inTravel = false;
                        inTransition = false;
                        pendingWsId = wsId;
                        displayWsId = wsId;
                    }

                    function startTransition(newTargetX: real, newWsId: int): void {
                        if (topIsland.ui.perfMode || !topIsland.barWindow.shown) {
                            snapTo(newTargetX, newWsId);
                            return;
                        }
                        const snapX = liveCenterX;
                        const wasShrunk = inTransition && morph >= 0.65;
                        dropFullSeq.stop();
                        dropTravelSeq.stop();

                        const dist = Math.abs(newTargetX - snapX);
                        if (dist < 1.0) {
                            snapTo(newTargetX, newWsId);
                            return;
                        }

                        fromCenterX = snapX;
                        toCenterX = newTargetX;
                        moveDir = (newTargetX >= snapX) ? 1 : -1;
                        travelDist = dist;
                        travelDur = topIsland.ui.uiDur(Math.min(330, Math.round(215 + dist * 0.68)));
                        travelT = 0.0;
                        wakePhase = 0.0;
                        pendingWsId = newWsId;
                        inTransition = true;
                        inTravel = false;

                        if (wasShrunk) {
                            dropTravelSeq.restart();
                        } else {
                            dropFullSeq.restart();
                        }
                    }

                    // Рябь при ударе капли о целевой слот
                    NumberAnimation {
                        id: splashAnim
                        target: activeTile
                        property: "splashProgress"
                        from: 0.0
                        to: 1.0
                        duration: topIsland.ui.uiDur(220)
                        easing.type: Easing.OutCubic
                        onStarted: activeTile.splashActive = true
                        onStopped: {
                            activeTile.splashActive = false;
                            activeTile.splashProgress = 0.0;
                        }
                    }

                    // Полный цикл: квадратик -> круглешок -> капля катится -> листья + квадратик
                    SequentialAnimation {
                        id: dropFullSeq

                        NumberAnimation {
                            target: activeTile
                            property: "morph"
                            to: 1.0
                            duration: topIsland.ui.uiDur(100)
                            easing.type: Easing.InOutCubic
                        }
                        ScriptAction {
                            script: {
                                activeTile.displayWsId = activeTile.pendingWsId;
                                activeTile.inTravel = true;
                            }
                        }
                        ParallelAnimation {
                            NumberAnimation {
                                target: activeTile
                                property: "travelT"
                                from: 0.0
                                to: 1.0
                                duration: activeTile.travelDur
                                easing.type: Easing.OutBack
                                easing.overshoot: 1.14
                            }
                            NumberAnimation {
                                target: activeTile
                                property: "wakePhase"
                                from: 0.0
                                to: 1.0
                                duration: activeTile.travelDur
                                easing.type: Easing.Linear
                            }
                        }
                        ScriptAction {
                            script: {
                                activeTile.inTravel = false;
                                activeTile.wakePhase = 0.0;
                                activeTile.displayWsId = activeTile.pendingWsId;
                                activeTile.splashX = activeTile.toCenterX;
                                leafBurstLayer.trigger(activeTile.toCenterX);
                                splashAnim.restart();
                            }
                        }
                        NumberAnimation {
                            target: activeTile
                            property: "morph"
                            to: 0.0
                            duration: topIsland.ui.uiDur(165)
                            easing.type: Easing.OutBack
                            easing.overshoot: 1.32
                        }
                        ScriptAction {
                            script: {
                                activeTile.fromCenterX = activeTile.toCenterX;
                                activeTile.travelT = 1.0;
                                activeTile.inTransition = false;
                            }
                        }
                    }

                    // Бесшовное перенаправление при быстром переключении на лету
                    SequentialAnimation {
                        id: dropTravelSeq

                        NumberAnimation {
                            target: activeTile
                            property: "morph"
                            to: 1.0
                            duration: topIsland.ui.uiDur(35)
                            easing.type: Easing.OutQuad
                        }
                        ScriptAction {
                            script: {
                                activeTile.displayWsId = activeTile.pendingWsId;
                                activeTile.inTravel = true;
                            }
                        }
                        ParallelAnimation {
                            NumberAnimation {
                                target: activeTile
                                property: "travelT"
                                from: 0.0
                                to: 1.0
                                duration: activeTile.travelDur
                                easing.type: Easing.OutBack
                                easing.overshoot: 1.14
                            }
                            NumberAnimation {
                                target: activeTile
                                property: "wakePhase"
                                from: 0.0
                                to: 1.0
                                duration: activeTile.travelDur
                                easing.type: Easing.Linear
                            }
                        }
                        ScriptAction {
                            script: {
                                activeTile.inTravel = false;
                                activeTile.wakePhase = 0.0;
                                activeTile.displayWsId = activeTile.pendingWsId;
                                activeTile.splashX = activeTile.toCenterX;
                                leafBurstLayer.trigger(activeTile.toCenterX);
                                splashAnim.restart();
                            }
                        }
                        NumberAnimation {
                            target: activeTile
                            property: "morph"
                            to: 0.0
                            duration: topIsland.ui.uiDur(165)
                            easing.type: Easing.OutBack
                            easing.overshoot: 1.32
                        }
                        ScriptAction {
                            script: {
                                activeTile.fromCenterX = activeTile.toCenterX;
                                activeTile.travelT = 1.0;
                                activeTile.inTransition = false;
                            }
                        }
                    }

                    // Золотая рябь при приземлении капли на новом окне
                    Rectangle {
                        readonly property real t: activeTile.splashProgress
                        visible: activeTile.splashActive
                        width: 10.0 + 18.0 * t
                        height: 10.0 + 18.0 * t
                        x: activeTile.splashX - width * 0.5
                        y: 12.0 - height * 0.5
                        radius: Math.max(1.0, 5.0 - 3.5 * t)
                        color: "transparent"
                        border.width: 1
                        border.color: topIsland.ui.pxGoldLight
                        antialiasing: true
                        opacity: 0.85 * (1.0 - t)
                    }

                    // 1) Слой морфинга квадратик <-> микро-круглешок (без тёмной подложки под полупрозрачными слоями)
                    Rectangle {
                        id: squareLayer
                        visible: !activeTile.inTravel && activeTile.clampedMorph < 0.99
                        x: activeTile.liveCenterX - activeTile.curSize * 0.5
                        y: activeTile.centerY - activeTile.curSize * 0.5
                        width: activeTile.curSize
                        height: activeTile.curSize
                        radius: activeTile.curRadius
                        color: topIsland.ui.pxGoldBg
                        border.width: 1
                        border.color: topIsland.ui.pxOutline
                        antialiasing: activeTile.clampedMorph > 0.01

                        // Оригинальная пиксельная фаска (только рамка/блики поверх светло-золотой основы)
                        Item {
                            anchors.fill: parent
                            anchors.margins: 1
                            opacity: Math.max(0.0, 1.0 - activeTile.clampedMorph * 4.5)
                            visible: opacity > 0.01

                            Rectangle {
                                anchors.fill: parent
                                radius: Math.max(0.0, activeTile.curRadius - 1.0)
                                color: "transparent"
                                border.width: 1
                                border.color: topIsland.ui.pxGoldDark
                                antialiasing: activeTile.clampedMorph > 0.01
                            }
                            Rectangle { x: 1; y: 1; width: parent.width - 3; height: 2; color: topIsland.ui.pxGoldLight }
                            Rectangle { x: 1; y: 1; width: 2; height: parent.height - 3; color: topIsland.ui.pxGoldLight }
                            Rectangle { x: 2; y: 1; width: parent.width - 5; height: 1; color: topIsland.ui.pxGoldRim }
                            Rectangle { x: 2; y: parent.height - 2; width: parent.width - 3; height: 1; color: topIsland.ui.pxGoldShadow }
                            Rectangle { x: parent.width - 2; y: 2; width: 1; height: parent.height - 3; color: topIsland.ui.pxGoldShadow }
                        }

                        // Глянцевый блик капли (проявляется по мере превращения в круглешок)
                        Rectangle {
                            x: Math.round(parent.width * 0.26)
                            y: 2
                            width: Math.max(2, parent.width * 0.30)
                            height: 2
                            radius: 1
                            color: topIsland.ui.pxGoldLight
                            opacity: Math.max(0.0, (activeTile.clampedMorph - 0.35) / 0.65)
                            visible: opacity > 0.01

                            Rectangle {
                                x: 0
                                y: 0
                                width: 1.5
                                height: 1.5
                                radius: 0.75
                                color: "#fff9ec"
                            }
                        }

                        // Номер воркспейса
                        Text {
                            anchors.centerIn: parent
                            text: String(activeTile.displayWsId)
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: topIsland.ui.uiFontMono
                            font.pixelSize: topIsland.ui.fs12
                            font.bold: true
                            color: topIsland.ui.pxOutline
                            opacity: Math.max(0.0, 1.0 - activeTile.clampedMorph * 2.4)
                            visible: opacity > 0.01
                        }
                    }

                    // 2) Слой летящей капли с бесшовным 2-проходным хвостом
                    Item {
                        id: dropLayer
                        anchors.fill: parent
                        visible: activeTile.inTravel || activeTile.clampedMorph >= 0.99

                        // Микро-капля в конце шлейфа (чистое золото, без чёрного квадратика)
                        Rectangle {
                            visible: activeTile.tailStretch > 0.28
                            x: activeTile.t3Cx - width * 0.5
                            y: activeTile.t3Cy - height * 0.5
                            width: activeTile.t3Size
                            height: activeTile.t3Size
                            radius: width * 0.5
                            color: topIsland.ui.pxGoldBg
                            border.width: 0
                            antialiasing: true
                            opacity: Math.min(0.95, (activeTile.tailStretch - 0.28) * 1.5)
                        }

                        // Средняя отрывающаяся капля
                        Rectangle {
                            visible: activeTile.tailStretch > 0.14
                            x: activeTile.t2Cx - width * 0.5
                            y: activeTile.t2Cy - height * 0.5
                            width: activeTile.t2Size
                            height: activeTile.t2Size
                            radius: width * 0.5
                            color: topIsland.ui.pxGoldBg
                            border.width: 1
                            border.color: Qt.alpha(topIsland.ui.pxOutline, 0.72)
                            antialiasing: true
                            opacity: Math.min(1.0, (activeTile.tailStretch - 0.14) * 1.5)

                            Rectangle {
                                visible: parent.width >= 4.0
                                x: 1.5
                                y: 1
                                width: 1.5
                                height: 1.5
                                radius: 0.75
                                color: topIsland.ui.pxGoldLight
                            }
                        }

                        // Проход 1: единая внешняя обводка (основная капля + перешеек хвоста)
                        Rectangle {
                            visible: activeTile.tailStretch > 0.06
                            x: activeTile.t1Cx - width * 0.5
                            y: activeTile.t1Cy - height * 0.5
                            width: activeTile.t1Size
                            height: activeTile.t1Size
                            radius: width * 0.5
                            color: topIsland.ui.pxOutline
                            antialiasing: true
                        }
                        Rectangle {
                            x: activeTile.beadX
                            y: activeTile.beadY
                            width: activeTile.beadW
                            height: activeTile.beadH
                            radius: height * 0.5
                            color: topIsland.ui.pxOutline
                            antialiasing: true
                        }

                        // Проход 2: единая золотая заливка без внутреннего шва + блики
                        Rectangle {
                            visible: activeTile.tailStretch > 0.06
                            x: activeTile.t1Cx - width * 0.5
                            y: activeTile.t1Cy - height * 0.5
                            width: Math.max(2, activeTile.t1Size - 2)
                            height: Math.max(2, activeTile.t1Size - 2)
                            radius: width * 0.5
                            color: topIsland.ui.pxGoldBg
                            antialiasing: true

                            Rectangle {
                                visible: parent.width >= 3.0
                                x: 1
                                y: 1
                                width: 1.5
                                height: 1.5
                                radius: 0.75
                                color: topIsland.ui.pxGoldRim
                            }
                        }
                        Rectangle {
                            x: activeTile.beadX + 1
                            y: activeTile.beadY + 1
                            width: activeTile.beadW - 2
                            height: activeTile.beadH - 2
                            radius: height * 0.5
                            color: topIsland.ui.pxGoldBg
                            antialiasing: true

                            // Лёгкая нижняя тень капли
                            Rectangle {
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: 0.5
                                width: Math.max(2, parent.width - 4)
                                height: 1
                                radius: 0.5
                                color: topIsland.ui.pxGoldShadow
                                opacity: 0.7
                            }

                            // Глянцевый блик со стороны движения
                            Rectangle {
                                x: activeTile.moveDir > 0
                                   ? Math.max(2, parent.width - width - 2)
                                   : 2
                                y: 1
                                width: Math.max(2, parent.width * 0.34)
                                height: 2
                                radius: 1
                                color: topIsland.ui.pxGoldLight

                                Rectangle {
                                    x: activeTile.moveDir > 0 ? Math.max(0, parent.width - 1.5) : 0
                                    y: 0
                                    width: 1.5
                                    height: 1.5
                                    radius: 0.75
                                    color: "#fff9ec"
                                }
                            }
                        }
                    }
                }
            }

            // --- ГРАНЁНЫЙ ЯНТАРНЫЙ РОМБ (SPECIAL WORKSPACE) ---
            Item {
                anchors.verticalCenter: parent.verticalCenter
                width: 12
                height: 20

                Canvas {
                    anchors.centerIn: parent
                    width: 11
                    height: 11
                    renderStrategy: Canvas.Cooperative
                    readonly property bool spActive: SystemState.hasSpecialWorkspace
                    readonly property bool darkFlag: topIsland.ui.isDark
                    onSpActiveChanged: requestPaint()
                    onDarkFlagChanged: requestPaint()
                    Component.onCompleted: requestPaint()
                    onPaint: topIsland.drawPixelIcon(getContext("2d"), width, height, "diamond", spActive)
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: false
                    cursorShape: Qt.PointingHandCursor
                    onClicked: function(mouse) {
                        if (topIsland.handleClipboardModifiers(mouse)) return;
                        SystemState.toggleSpecialWorkspace();
                    }
                }
            }

            // --- ПИКСЕЛЬНЫЙ ЗЕЛЁНЫЙ ЛИСТ-РАЗДЕЛИТЕЛЬ ---
            Canvas {
                anchors.verticalCenter: parent.verticalCenter
                width: 13
                height: 16
                renderStrategy: Canvas.Cooperative
                readonly property bool darkFlag: topIsland.ui.isDark
                onDarkFlagChanged: requestPaint()
                Component.onCompleted: requestPaint()
                onPaint: topIsland.drawPixelIcon(getContext("2d"), width, height, "leaf", false)
            }

            // --- РЕЖИМ ОКНА (2x2 GRID / FLOAT / FULL / PIN / SUBMAP) ---
            Item {
                anchors.verticalCenter: parent.verticalCenter
                width: 18
                height: 20
                readonly property bool isDefaultGrid: SystemState.submap === "" && SystemState.activeWindowMode === "tile"

                Canvas {
                    visible: parent.isDefaultGrid
                    anchors.centerIn: parent
                    width: 14
                    height: 14
                    renderStrategy: Canvas.Cooperative
                    readonly property bool darkFlag: topIsland.ui.isDark
                    onDarkFlagChanged: requestPaint()
                    Component.onCompleted: requestPaint()
                    onPaint: topIsland.drawPixelIcon(getContext("2d"), width, height, "grid", false)
                }

                Text {
                    anchors.centerIn: parent
                    visible: !parent.isDefaultGrid
                    text: SystemState.submap !== ""
                          ? "\uf11c"
                          : (topIsland.winModeIcons[SystemState.activeWindowMode] || "\uf009")
                    textFormat: Text.PlainText
                    renderType: Text.QtRendering
                    font.family: topIsland.ui.uiFontMono
                    font.pixelSize: topIsland.ui.fs13
                    color: topIsland.ui.pxOrangeBadge
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: false
                    cursorShape: Qt.PointingHandCursor
                    onClicked: function(mouse) {
                        if (topIsland.handleClipboardModifiers(mouse)) return;
                        SystemState.toggleFloating();
                    }
                }
            }

            // --- ПЕРЕКЛЮЧЕНИЕ ОКОН (⇄) / ЗОЛОТОЙ БЕЙДЖ БУФЕРА ---
            Item {
                anchors.verticalCenter: parent.verticalCenter
                width: topIsland.clipMiniStatus !== "" ? (clipMiniBadge.implicitWidth + 4) : 18
                height: 20

                Canvas {
                    visible: topIsland.clipMiniStatus === ""
                    anchors.centerIn: parent
                    width: 16
                    height: 15
                    renderStrategy: Canvas.Cooperative
                    readonly property bool darkFlag: topIsland.ui.isDark
                    onDarkFlagChanged: requestPaint()
                    Component.onCompleted: requestPaint()
                    onPaint: topIsland.drawPixelIcon(getContext("2d"), width, height, "swap", false)
                }

                Rectangle {
                    id: clipMiniBadge
                    visible: topIsland.clipMiniStatus !== ""
                    anchors.centerIn: parent
                    implicitWidth: clipMiniTxt.implicitWidth + 8
                    height: 16
                    color: topIsland.ui.pxGoldBg
                    border.width: 1
                    border.color: topIsland.ui.pxOutline

                    Text {
                        id: clipMiniTxt
                        anchors.centerIn: parent
                        text: topIsland.clipMiniStatus
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        font.family: topIsland.ui.uiFontMono
                        font.pixelSize: topIsland.ui.fs8
                        font.bold: true
                        color: topIsland.ui.pxOutline
                    }
                }

                WheelHandler {
                    onWheel: function(event) {
                        const now = Date.now();
                        if (now - topIsland._lastCycleWheelMs < 60) return;
                        topIsland._lastCycleWheelMs = now;
                        if (event.angleDelta.y > 0) topIsland.hyprCycleWindow("prev");
                        else topIsland.hyprCycleWindow("");
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: false
                    cursorShape: Qt.PointingHandCursor
                    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                    onClicked: function(mouse) {
                        if (topIsland.handleClipboardModifiers(mouse)) return;
                        if (mouse.button === Qt.RightButton) topIsland.hyprCycleWindow("prev");
                        else topIsland.hyprCycleWindow("");
                    }
                }
            }
        }
    }

    // =========================================================================
    // ЖИВОЕ ПРЕВЬЮ ОКОН (ОРНАМЕНТАЛЬНЫЙ ПЕРГАМЕНТНЫЙ ПОПАП НА ЦЕПЯХ)
    // =========================================================================
    PopupWindow {
        id: wsPreviewPopup
        anchor.window: topIsland.barWindow
        // Стыкуем прямо к нижней кромке бара; при появлении щели 1-2px замени 0 на -2
        anchor.rect.x: Math.max(4, topIsland.x)
        anchor.rect.y: Math.max(0, topIsland.y + topIsland.barWindow.plaqueBodyY + topIsland.barWindow.plaqueBodyH - 1)

        implicitWidth: popupLoader.active ? popupLoader.implicitWidth : 368
        implicitHeight: popupLoader.active ? popupLoader.implicitHeight : 148
        visible: topIsland.hoveredWsId > 0 && topIsland.barWindow.shown
        color: "transparent"

        Loader {
            id: popupLoader
            active: wsPreviewPopup.visible
            sourceComponent: Component {
                Item {
                    id: popupWrap

                    // Палитра тёмного резного дерева (гармонирует с верхним баром и учитывает тёмную тему)
                    readonly property color woodOutline: topIsland.ui.pxOutline
                    readonly property color woodDark: topIsland.ui.isDark ? "#23130a" : "#3f2210"
                    readonly property color woodMid: topIsland.ui.isDark ? "#3d2212" : "#6b3d1e"
                    readonly property color woodLight: topIsland.ui.isDark ? "#663a1e" : "#965c32"
                    readonly property color woodGrain: topIsland.ui.isDark ? "#190c06" : "#4b2914"
                    readonly property color brassDark: topIsland.ui.pxGoldShadow
                    readonly property color brassMid: topIsland.ui.pxGoldMid
                    readonly property color brassMain: topIsland.ui.pxGoldBg
                    readonly property color brassLight: topIsland.ui.pxGoldLight
                    readonly property color brassRim: "#fff9ec"
                    readonly property color waxDark: topIsland.ui.isDark ? "#4a170f" : "#5e1f14"
                    readonly property color waxMid: topIsland.ui.pxRedDark
                    readonly property color waxLight: topIsland.ui.isDark ? "#b3543a" : "#b85538"
                    readonly property color paperBase: topIsland.ui.pxParchment
                    readonly property color paperShade: topIsland.ui.pxParchmentShade
                    readonly property color paperLight: topIsland.ui.pxParchmentLight
                    readonly property color paperVignette: topIsland.ui.isDark
                                                           ? Qt.rgba(0.06, 0.03, 0.01, 0.42)
                                                           : Qt.rgba(0.45, 0.28, 0.12, 0.16)

                    // Размеры рамок и карточек
                    readonly property int chainH: 16
                    readonly property int outerPad: 12
                    readonly property int frameThick: 12
                    readonly property int innerPad: 12

                    readonly property int winCount: topIsland.hoveredWindows.length
                    readonly property int cols: Math.max(1, Math.min(2, winCount))
                    readonly property int cardGap: 12
                    readonly property int cardFrameThick: 8
                    readonly property int titleBarH: 30
                    readonly property int cardStripH: 3

                    readonly property int contentW: winCount >= 2 ? (214 * 2 + cardGap) : 320
                    readonly property int cardW: winCount === 1 ? contentW : 214
                    readonly property int innerCardW: cardW - cardFrameThick * 2
                    readonly property int previewH: winCount === 1 ? 152 : 111
                    readonly property int cardH: previewH + cardStripH + titleBarH + cardFrameThick * 2
                    readonly property bool isActiveWs: topIsland.hoveredWsId === topIsland.barWindow.activeWsId

                    readonly property int frameW: contentW + innerPad * 2 + frameThick * 2
                    readonly property int frameH: popupCol.implicitHeight + innerPad * 2 + frameThick * 2

                    // Координаты цепей внутри плоской нижней грани верхнего бара
                    readonly property real plaqueLeftLocal: (topIsland.x + topIsland.barWindow.plaquePadX + 30) - wsPreviewPopup.anchor.rect.x
                    readonly property real plaqueRightLocal: (topIsland.x + topIsland.width - topIsland.barWindow.plaquePadX - 30) - wsPreviewPopup.anchor.rect.x
                    readonly property real frameMinAttach: outerPad + 38
                    readonly property real frameMaxAttach: outerPad + frameW - 38
                    readonly property int leftChainX: Math.round(Math.max(frameMinAttach, Math.min(frameMaxAttach - 76, plaqueLeftLocal)))
                    readonly property int rightChainX: Math.round(Math.min(frameMaxAttach, Math.max(leftChainX + 76, plaqueRightLocal)))

                    property bool copyFlash: false

                    // Детализированная пиксельная шестерёнка (13x13)
                    readonly property var sprGear: [
                        ".....OOO.....",
                        ".OO..OMO..OO.",
                        "OMLOOMLMOOLMO",
                        ".OMMLMMMLMMO.",
                        "..MMOOOOOMM..",
                        "OOMMO...OMMOO",
                        "OMLMO...OMSMO",
                        "OOMMO...OMMOO",
                        "..MMOOOOOMM..",
                        ".OMSMMMMSMMO.",
                        "OMSMOOMSMOOMO",
                        ".OO..OSO..OO.",
                        ".....OOO....."
                    ]

                    // 1px пиксельный жёлудь (7x8)
                    readonly property var sprAcorn: [
                        "...O...",
                        "..OOO..",
                        ".OMLMO.",
                        ".OOOOO.",
                        ".OBGBO.",
                        ".OBBDO.",
                        "..ODO..",
                        "...O..."
                    ]

                    // Пиксельная гроздь из 3 ягод (7x6)
                    readonly property var sprBerries: [
                        "..O.O..",
                        ".ORWRO.",
                        "OOOROO.",
                        "ORWORO.",
                        "ORORDO.",
                        ".OO.OO."
                    ]

                    // Отрисовка пиксельной кнопки/бейджа с объёмной 3px деревянной рамкой и латунными заклёпками
                    function drawWoodPlate(ctx: var, w: int, h: int, faceCol: var, topHi: var, botSh: var, innerRing: var, rivetCol: var): void {
                        // Внешний контур
                        ctx.fillStyle = woodOutline;
                        ctx.fillRect(0, 0, w, h);

                        // 2px резная деревянная обводка (итого рамка 3px вместе с контуром)
                        ctx.fillStyle = woodMid;
                        ctx.fillRect(1, 1, w - 2, h - 2);
                        ctx.fillStyle = woodLight;
                        ctx.fillRect(1, 1, w - 2, 1);
                        ctx.fillRect(1, 1, 1, h - 2);
                        ctx.fillStyle = woodDark;
                        ctx.fillRect(1, h - 2, w - 2, 1);
                        ctx.fillRect(w - 2, 1, 1, h - 2);

                        // Небольшие штрихи фактуры дерева на рамке
                        ctx.fillStyle = woodGrain;
                        if (w > 26) {
                            ctx.fillRect(Math.floor(w * 0.30), 2, 4, 1);
                            ctx.fillRect(Math.floor(w * 0.65), h - 3, 5, 1);
                        }
                        if (h > 20) {
                            ctx.fillRect(2, Math.floor(h * 0.45), 1, 3);
                            ctx.fillRect(w - 3, Math.floor(h * 0.55), 1, 3);
                        }

                        // Внутренний тёмный паз вокруг заливки кнопки
                        ctx.fillStyle = woodOutline;
                        ctx.fillRect(3, 3, w - 6, h - 6);

                        // Тело кнопки/бейджа
                        const ix = 4;
                        const iy = 4;
                        const iw = w - 8;
                        const ih = h - 8;
                        ctx.fillStyle = faceCol;
                        ctx.fillRect(ix, iy, iw, ih);

                        // Внутреннее кольцо (например, для OPEN ↗ или активного акцента)
                        if (innerRing !== null) {
                            ctx.fillStyle = innerRing;
                            ctx.fillRect(ix, iy, iw, 1);
                            ctx.fillRect(ix, iy + ih - 1, iw, 1);
                            ctx.fillRect(ix, iy, 1, ih);
                            ctx.fillRect(ix + iw - 1, iy, 1, ih);
                        } else {
                            ctx.fillStyle = topHi;
                            ctx.fillRect(ix, iy, iw, 1);
                            ctx.fillRect(ix, iy, 1, ih - 1);
                            ctx.fillStyle = botSh;
                            ctx.fillRect(ix, iy + ih - 1, iw, 1);
                            ctx.fillRect(ix + iw - 1, iy + 1, 1, ih - 1);
                        }

                        // 4 микро-заклёпки по углам деревянной рамки
                        if (rivetCol !== null) {
                            const rPts = [[1, 1], [w - 2, 1], [1, h - 2], [w - 2, h - 2]];
                            for (let i = 0; i < rPts.length; i++) {
                                ctx.fillStyle = woodOutline;
                                ctx.fillRect(rPts[i][0], rPts[i][1], 1, 1);
                                ctx.fillStyle = rivetCol;
                                const ox = rPts[i][0] === 1 ? 2 : w - 3;
                                const oy = rPts[i][1] === 1 ? 2 : h - 3;
                                ctx.fillRect(ox, oy, 1, 1);
                            }
                        }
                    }

                    // Отрисовка металлического кованого уголка с заклёпками (26x26 внешний / 18x18 карточка)
                    function drawCornerBracket(ctx: var, x: real, y: real, size: int, flipX: bool, flipY: bool, pal: var): void {
                        const put = function(lx, ly, lw, lh, color) {
                            const dx = flipX ? (size - lx - lw) : lx;
                            const dy = flipY ? (size - ly - lh) : ly;
                            ctx.fillStyle = color;
                            ctx.fillRect(Math.round(x + dx), Math.round(y + dy), Math.round(lw), Math.round(lh));
                        };

                        if (size >= 24) {
                            // Крупный уголок внешней рамки попапа (26x26)
                            put(0, 0, 24, 9, pal.O);
                            put(24, 1, 1, 7, pal.O);
                            put(25, 2, 1, 5, pal.O);
                            put(0, 0, 9, 24, pal.O);
                            put(1, 24, 7, 1, pal.O);
                            put(2, 25, 5, 1, pal.O);
                            // Диагональная внутренняя косынка (контур)
                            put(9, 9, 6, 1, pal.O);
                            put(9, 10, 5, 1, pal.O);
                            put(9, 11, 4, 1, pal.O);
                            put(9, 12, 3, 1, pal.O);
                            put(9, 13, 2, 1, pal.O);
                            put(9, 14, 1, 1, pal.O);

                            // Основная латунная заливка
                            put(1, 1, 23, 7, pal.M);
                            put(24, 2, 1, 5, pal.M);
                            put(1, 1, 7, 23, pal.M);
                            put(2, 24, 5, 1, pal.M);
                            put(8, 8, 6, 1, pal.M);
                            put(8, 9, 5, 1, pal.M);
                            put(8, 10, 4, 1, pal.M);
                            put(8, 11, 3, 1, pal.M);
                            put(8, 12, 2, 1, pal.M);
                            put(8, 13, 1, 1, pal.M);

                            // Верхний/левый блик
                            put(1, 1, 22, 1, pal.L);
                            put(1, 1, 1, 22, pal.L);
                            put(2, 2, 6, 1, pal.R);
                            put(2, 2, 1, 6, pal.R);
                            put(8, 2, 14, 1, pal.L);
                            put(2, 8, 1, 14, pal.L);

                            // Нижняя/правая тень фаски и внутренняя гравировка
                            put(1, 7, 23, 1, pal.S);
                            put(7, 1, 1, 23, pal.S);
                            put(1, 6, 22, 1, pal.D);
                            put(6, 1, 1, 22, pal.D);
                            put(10, 9, 3, 1, pal.S);
                            put(9, 10, 1, 3, pal.S);
                            put(11, 8, 1, 1, pal.L);
                            put(8, 11, 1, 1, pal.L);

                            // 4 объёмные заклёпки (3x3 с бликом)
                            const rivets = [[3, 3], [18, 3], [3, 18]];
                            for (let i = 0; i < rivets.length; i++) {
                                const rx = rivets[i][0];
                                const ry = rivets[i][1];
                                put(rx, ry, 3, 3, pal.O);
                                put(rx, ry, 2, 2, pal.M);
                                put(rx, ry, 1, 1, pal.R);
                                put(rx + 2, ry + 2, 1, 1, pal.S);
                            }
                            // Малая заклёпка на косынке
                            put(8, 8, 2, 2, pal.O);
                            put(8, 8, 1, 1, pal.R);
                        } else {
                            // Крупный уголок карточки окна (18x18, 3 заклёпки)
                            put(0, 0, 16, 7, pal.O);
                            put(16, 1, 1, 5, pal.O);
                            put(17, 2, 1, 3, pal.O);
                            put(0, 0, 7, 16, pal.O);
                            put(1, 16, 5, 1, pal.O);
                            put(2, 17, 3, 1, pal.O);
                            put(7, 7, 4, 1, pal.O);
                            put(7, 8, 3, 1, pal.O);
                            put(7, 9, 2, 1, pal.O);
                            put(7, 10, 1, 1, pal.O);

                            put(1, 1, 15, 5, pal.M);
                            put(16, 2, 1, 3, pal.M);
                            put(1, 1, 5, 15, pal.M);
                            put(2, 16, 3, 1, pal.M);
                            put(6, 6, 4, 1, pal.M);
                            put(6, 7, 3, 1, pal.M);
                            put(6, 8, 2, 1, pal.M);
                            put(6, 9, 1, 1, pal.M);

                            put(1, 1, 14, 1, pal.L);
                            put(1, 1, 1, 14, pal.L);
                            put(1, 1, 4, 1, pal.R);
                            put(1, 1, 1, 4, pal.R);
                            put(1, 5, 15, 1, pal.S);
                            put(5, 1, 1, 15, pal.S);
                            put(7, 7, 2, 1, pal.S);
                            put(7, 8, 1, 1, pal.S);

                            const cardRivets = [[2, 2], [12, 2], [2, 12]];
                            for (let i = 0; i < cardRivets.length; i++) {
                                const rx = cardRivets[i][0];
                                const ry = cardRivets[i][1];
                                put(rx, ry, 2, 2, pal.O);
                                put(rx, ry, 1, 1, pal.R);
                            }
                        }
                    }

                    // Малая бронзовая застёжка-накладка для середины длинных деревянных граней
                    function drawEdgeClasp(ctx: var, x: int, y: int, horiz: bool, thick: int, hot: bool): void {
                        const len = thick >= 10 ? 12 : 8;
                        const w = horiz ? len : thick;
                        const h = horiz ? thick : len;
                        const O = woodOutline;
                        const M = hot ? brassMain : brassMid;
                        const L = hot ? brassLight : brassMain;
                        const S = hot ? brassDark : woodDark;
                        const R = brassRim;

                        ctx.fillStyle = O;
                        ctx.fillRect(x, y, w, h);
                        ctx.fillStyle = M;
                        ctx.fillRect(x + 1, y + 1, w - 2, h - 2);
                        ctx.fillStyle = L;
                        ctx.fillRect(x + 1, y + 1, horiz ? w - 2 : 1, horiz ? 1 : h - 2);
                        ctx.fillStyle = S;
                        ctx.fillRect(x + (horiz ? 1 : w - 2), y + (horiz ? h - 2 : 1), horiz ? w - 2 : 1, horiz ? 1 : h - 2);

                        // Центральная пара заклёпок
                        if (horiz) {
                            ctx.fillStyle = O;
                            ctx.fillRect(x + 2, y + Math.floor(h / 2) - 1, 2, 2);
                            ctx.fillRect(x + w - 4, y + Math.floor(h / 2) - 1, 2, 2);
                            ctx.fillStyle = R;
                            ctx.fillRect(x + 2, y + Math.floor(h / 2) - 1, 1, 1);
                            ctx.fillRect(x + w - 4, y + Math.floor(h / 2) - 1, 1, 1);
                        } else {
                            ctx.fillStyle = O;
                            ctx.fillRect(x + Math.floor(w / 2) - 1, y + 2, 2, 2);
                            ctx.fillRect(x + Math.floor(w / 2) - 1, y + h - 4, 2, 2);
                            ctx.fillStyle = R;
                            ctx.fillRect(x + Math.floor(w / 2) - 1, y + 2, 1, 1);
                            ctx.fillRect(x + Math.floor(w / 2) - 1, y + h - 4, 1, 1);
                        }
                    }

                    // Усиленная латунная цепь с заклёпанными кронштейнами
                    function drawChainHanger(ctx: var, cx: int): void {
                        const x = Math.round(cx);

                        // Тень от нижней скобы на деревянную рамку
                        ctx.fillStyle = Qt.rgba(0, 0, 0, 0.38);
                        ctx.fillRect(x - 12, 22, 24, 3);

                        // Верхняя планка под табличкой бара
                        ctx.fillStyle = woodOutline;
                        ctx.fillRect(x - 11, 0, 22, 4);
                        ctx.fillStyle = brassMid;
                        ctx.fillRect(x - 10, 1, 20, 2);
                        ctx.fillStyle = brassLight;
                        ctx.fillRect(x - 10, 1, 20, 1);
                        ctx.fillStyle = woodOutline;
                        ctx.fillRect(x - 8, 1, 2, 2);
                        ctx.fillRect(x + 6, 1, 2, 2);
                        ctx.fillStyle = brassRim;
                        ctx.fillRect(x - 8, 1, 1, 1);
                        ctx.fillRect(x + 6, 1, 1, 1);

                        // Верхнее горизонтальное звено цепи
                        ctx.fillStyle = woodOutline;
                        ctx.fillRect(x - 6, 3, 12, 5);
                        ctx.fillStyle = brassMain;
                        ctx.fillRect(x - 5, 4, 10, 3);
                        ctx.fillStyle = brassLight;
                        ctx.fillRect(x - 5, 4, 9, 1);
                        ctx.fillStyle = brassDark;
                        ctx.fillRect(x - 5, 6, 10, 1);
                        ctx.fillStyle = woodOutline;
                        ctx.fillRect(x - 2, 5, 4, 1);

                        // Центральное вертикальное звено
                        ctx.fillStyle = woodOutline;
                        ctx.fillRect(x - 4, 6, 8, 6);
                        ctx.fillStyle = brassMid;
                        ctx.fillRect(x - 3, 7, 6, 4);
                        ctx.fillStyle = brassLight;
                        ctx.fillRect(x - 3, 7, 2, 3);
                        ctx.fillStyle = brassDark;
                        ctx.fillRect(x + 1, 7, 2, 4);
                        ctx.fillStyle = woodOutline;
                        ctx.fillRect(x - 1, 7, 2, 4);

                        // Нижняя шейка цепи
                        ctx.fillStyle = woodOutline;
                        ctx.fillRect(x - 6, 11, 12, 4);
                        ctx.fillStyle = brassMain;
                        ctx.fillRect(x - 5, 12, 10, 2);
                        ctx.fillStyle = brassLight;
                        ctx.fillRect(x - 5, 12, 8, 1);

                        // Массивная нижняя скоба с 4 заклёпками поверх 12px деревянной рамки
                        ctx.fillStyle = woodOutline;
                        ctx.fillRect(x - 12, 14, 24, 9);
                        ctx.fillStyle = woodMid;
                        ctx.fillRect(x - 11, 15, 22, 7);
                        ctx.fillStyle = brassMain;
                        ctx.fillRect(x - 11, 15, 22, 3);
                        ctx.fillStyle = brassLight;
                        ctx.fillRect(x - 10, 15, 20, 1);
                        ctx.fillStyle = brassDark;
                        ctx.fillRect(x - 11, 21, 22, 1);

                        // Заклёпки по углам скобы
                        const sr = [[x - 9, 16], [x + 7, 16], [x - 9, 19], [x + 7, 19]];
                        for (let i = 0; i < sr.length; i++) {
                            ctx.fillStyle = woodOutline;
                            ctx.fillRect(sr[i][0], sr[i][1], 2, 2);
                            ctx.fillStyle = brassRim;
                            ctx.fillRect(sr[i][0], sr[i][1], 1, 1);
                        }
                        // Центральное кольцо-держатель
                        ctx.fillStyle = woodOutline;
                        ctx.fillRect(x - 2, 14, 4, 8);
                        ctx.fillStyle = brassMain;
                        ctx.fillRect(x - 1, 15, 2, 6);
                        ctx.fillStyle = brassRim;
                        ctx.fillRect(x - 1, 15, 1, 4);
                    }

                    implicitWidth: frameW + outerPad * 2
                    implicitHeight: chainH + frameH + outerPad + 2
                    width: implicitWidth
                    height: implicitHeight

                    Component.onDestruction: copyFlashTimer.stop()

                    Timer {
                        id: copyFlashTimer
                        interval: 900
                        onTriggered: popupWrap.copyFlash = false
                    }

                    HoverHandler {
                        onHoveredChanged: {
                            topIsland.popupHovered = hovered;
                            if (hovered) closePopupTimer.stop();
                            else closePopupTimer.restart();
                        }
                    }

                    // Тень под внешним попапом
                    Rectangle {
                        x: popupWrap.outerPad + 3
                        y: popupWrap.chainH + 3
                        width: popupWrap.frameW
                        height: popupWrap.frameH
                        color: Qt.rgba(0, 0, 0, 0.34)
                        z: 0
                    }

                    // Основной корпус попапа
                    Item {
                        id: parchmentBox
                        x: popupWrap.outerPad
                        y: popupWrap.chainH
                        width: popupWrap.frameW
                        height: popupWrap.frameH
                        z: 2

                        // 1) Тёмная резная деревянная рама (12px) + пергамент + кованые уголки (26x26) + скобы
                        Canvas {
                            id: outerFrameCanvas
                            anchors.fill: parent
                            renderStrategy: Canvas.Cooperative
                            readonly property bool darkFlag: topIsland.ui.isDark
                            onDarkFlagChanged: requestPaint()
                            onWidthChanged: requestPaint()
                            onHeightChanged: requestPaint()
                            Component.onCompleted: requestPaint()
                            onPaint: {
                                if (width <= 0 || height <= 0) return;
                                const ctx = getContext("2d");
                                ctx.setTransform(1, 0, 0, 1, 0, 0);
                                ctx.globalAlpha = 1.0;
                                ctx.clearRect(0, 0, width, height);
                                ctx.imageSmoothingEnabled = false;

                                const w = Math.floor(width);
                                const h = Math.floor(height);
                                const ft = popupWrap.frameThick;

                                // Внешний контур + массивная рама из тёмного дерева
                                ctx.fillStyle = popupWrap.woodOutline;
                                ctx.fillRect(0, 0, w, h);

                                ctx.fillStyle = popupWrap.woodMid;
                                ctx.fillRect(1, 1, w - 2, h - 2);

                                // Верхний и левый объёмный блик дерева
                                ctx.fillStyle = popupWrap.woodLight;
                                ctx.fillRect(1, 1, w - 2, 2);
                                ctx.fillRect(1, 1, 2, h - 2);
                                ctx.fillStyle = Qt.rgba(1.0, 0.90, 0.72, 0.22);
                                ctx.fillRect(2, 2, w - 4, 1);
                                ctx.fillRect(2, 2, 1, h - 4);

                                // Нижняя и правая тень дерева
                                ctx.fillStyle = popupWrap.woodDark;
                                ctx.fillRect(1, h - 3, w - 2, 2);
                                ctx.fillRect(w - 3, 1, 2, h - 2);

                                // Прорезь-фаска посередине деревянных брусьев + фактура волокон и стыков
                                ctx.fillStyle = popupWrap.woodGrain;
                                ctx.fillRect(4, 5, w - 8, 1);
                                ctx.fillRect(4, h - 6, w - 8, 1);
                                ctx.fillRect(5, 4, 1, h - 8);
                                ctx.fillRect(w - 6, 4, 1, h - 8);

                                for (let gx = 28; gx < w - 28; gx += 34) {
                                    ctx.fillStyle = popupWrap.woodGrain;
                                    ctx.fillRect(gx, 3, 11, 1);
                                    ctx.fillRect(gx + 14, 7, 7, 1);
                                    ctx.fillRect(gx + 6, h - 8, 9, 1);
                                    ctx.fillRect(gx + 18, h - 4, 12, 1);
                                    ctx.fillStyle = popupWrap.woodLight;
                                    ctx.fillRect(gx + 2, 4, 6, 1);
                                    ctx.fillRect(gx + 10, h - 7, 5, 1);
                                }
                                for (let gy = 30; gy < h - 30; gy += 32) {
                                    ctx.fillStyle = popupWrap.woodGrain;
                                    ctx.fillRect(3, gy, 1, 8);
                                    ctx.fillRect(7, gy + 12, 1, 6);
                                    ctx.fillRect(w - 8, gy + 5, 1, 7);
                                    ctx.fillRect(w - 4, gy + 16, 1, 8);
                                }

                                // Внутренняя латунная окантовка + тёмный паз вокруг пергамента
                                ctx.fillStyle = popupWrap.brassDark;
                                ctx.fillRect(ft - 3, ft - 3, w - (ft - 3) * 2, h - (ft - 3) * 2);
                                ctx.fillStyle = popupWrap.brassMain;
                                ctx.fillRect(ft - 2, ft - 2, w - (ft - 2) * 2, h - (ft - 2) * 2);
                                ctx.fillStyle = popupWrap.woodOutline;
                                ctx.fillRect(ft - 1, ft - 1, w - (ft - 1) * 2, h - (ft - 1) * 2);

                                // Пергаментная основа
                                const ix = ft;
                                const iy = ft;
                                const iw = w - ft * 2;
                                const ih = h - ft * 2;
                                ctx.fillStyle = popupWrap.paperBase;
                                ctx.fillRect(ix, iy, iw, ih);

                                // Ступенчатая виньетка и падающая внутренняя тень от толстой рамы
                                ctx.fillStyle = popupWrap.paperShade;
                                ctx.fillRect(ix, iy, iw, 5);
                                ctx.fillRect(ix, iy, 5, ih);
                                ctx.fillRect(ix, iy + ih - 5, iw, 5);
                                ctx.fillRect(ix + iw - 5, iy, 5, ih);

                                ctx.fillStyle = Qt.rgba(0.18, 0.09, 0.03, topIsland.ui.isDark ? 0.35 : 0.22);
                                ctx.fillRect(ix, iy, iw, 2);
                                ctx.fillRect(ix, iy, 2, ih);
                                ctx.fillStyle = Qt.rgba(0.18, 0.09, 0.03, topIsland.ui.isDark ? 0.20 : 0.11);
                                ctx.fillRect(ix + 2, iy + 2, iw - 4, 2);
                                ctx.fillRect(ix + 2, iy + 2, 2, ih - 4);
                                ctx.fillRect(ix, iy + ih - 2, iw, 2);
                                ctx.fillRect(ix + iw - 2, iy, 2, ih);

                                // Тонкая декоративная золотая нить по периметру пергамента с отступом
                                ctx.fillStyle = Qt.alpha(topIsland.ui.pxBorderGold, 0.55);
                                ctx.fillRect(ix + 5, iy + 4, iw - 10, 1);
                                ctx.fillRect(ix + 5, iy + ih - 5, iw - 10, 1);
                                ctx.fillRect(ix + 4, iy + 5, 1, ih - 10);
                                ctx.fillRect(ix + iw - 5, iy + 5, 1, ih - 10);

                                // Мягкая фактура состаренного пергамента (статичная, 0% CPU)
                                ctx.fillStyle = popupWrap.paperVignette;
                                for (let py = iy + 18; py < iy + ih - 16; py += 28) {
                                    ctx.fillRect(ix + 12 + ((py * 7) % 23), py, 18, 1);
                                    ctx.fillRect(ix + iw - 44 - ((py * 5) % 19), py + 11, 14, 1);
                                }
                                for (let px = ix + 24; px < ix + iw - 24; px += 41) {
                                    ctx.fillRect(px, iy + 14 + ((px * 3) % 15), 2, 1);
                                    ctx.fillRect(px + 9, iy + ih - 22 - ((px * 5) % 11), 2, 1);
                                }

                                // 4 центральные бронзовые скобы-накладки на сторонах рамы
                                popupWrap.drawEdgeClasp(ctx, Math.floor(w / 2) - 6, 0, true, ft, false);
                                popupWrap.drawEdgeClasp(ctx, Math.floor(w / 2) - 6, h - ft, true, ft, false);
                                popupWrap.drawEdgeClasp(ctx, 0, Math.floor(h / 2) - 6, false, ft, false);
                                popupWrap.drawEdgeClasp(ctx, w - ft, Math.floor(h / 2) - 6, false, ft, false);

                                // 4 массивных кованых уголка (26x26)
                                const cPal = {
                                    "O": popupWrap.woodOutline,
                                    "R": popupWrap.brassRim,
                                    "L": popupWrap.brassLight,
                                    "M": popupWrap.brassMain,
                                    "D": popupWrap.brassMid,
                                    "S": popupWrap.brassDark
                                };
                                popupWrap.drawCornerBracket(ctx, 0, 0, 26, false, false, cPal);
                                popupWrap.drawCornerBracket(ctx, w - 26, 0, 26, true, false, cPal);
                                popupWrap.drawCornerBracket(ctx, 0, h - 26, 26, false, true, cPal);
                                popupWrap.drawCornerBracket(ctx, w - 26, h - 26, 26, true, true, cPal);
                            }
                        }

                        // 2) Внутреннее содержимое попапа
                        ColumnLayout {
                            id: popupCol
                            anchors {
                                left: parent.left
                                right: parent.right
                                top: parent.top
                                margins: popupWrap.frameThick + popupWrap.innerPad
                            }
                            spacing: 8

                            // --- ШАПКА: [WS 01][3 WIN] ... [COPY] [OPEN ↗] [⚙] ---
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 6

                                // Стыкованный двойной бейдж WS 0X + N WIN
                                Item {
                                    Layout.preferredHeight: 28
                                    Layout.preferredWidth: wsBadgeItem.implicitWidth + winCountBadge.implicitWidth - 1

                                    Row {
                                        anchors.fill: parent
                                        spacing: -1

                                        // WS 0X в резной деревянной рамке с заклёпками
                                        Item {
                                            id: wsBadgeItem
                                            implicitWidth: wsBadgeTxt.implicitWidth + 24
                                            width: implicitWidth
                                            height: 28
                                            z: 2

                                            Canvas {
                                                anchors.fill: parent
                                                renderStrategy: Canvas.Cooperative
                                                readonly property bool activeFlag: popupWrap.isActiveWs
                                                readonly property bool darkFlag: topIsland.ui.isDark
                                                onActiveFlagChanged: requestPaint()
                                                onDarkFlagChanged: requestPaint()
                                                onWidthChanged: requestPaint()
                                                Component.onCompleted: requestPaint()
                                                onPaint: {
                                                    if (width <= 0 || height <= 0) return;
                                                    const ctx = getContext("2d");
                                                    ctx.setTransform(1, 0, 0, 1, 0, 0);
                                                    ctx.globalAlpha = 1.0;
                                                    ctx.clearRect(0, 0, width, height);
                                                    ctx.imageSmoothingEnabled = false;
                                                    popupWrap.drawWoodPlate(
                                                        ctx,
                                                        Math.floor(width),
                                                        Math.floor(height),
                                                        activeFlag ? popupWrap.brassMain : popupWrap.brassMid,
                                                        activeFlag ? popupWrap.brassRim : popupWrap.brassLight,
                                                        popupWrap.brassDark,
                                                        null,
                                                        popupWrap.brassLight
                                                    );
                                                }
                                            }

                                            Text {
                                                id: wsBadgeTxt
                                                anchors.centerIn: parent
                                                readonly property int num: Math.max(1, topIsland.hoveredWsId)
                                                text: num < 10 ? ("WS 0" + num) : ("WS " + num)
                                                textFormat: Text.PlainText
                                                renderType: Text.QtRendering
                                                font.family: topIsland.ui.uiFontMono
                                                font.pixelSize: topIsland.ui.fs9
                                                font.bold: true
                                                color: popupWrap.woodOutline
                                            }
                                        }

                                        // Сургучный бейдж N WIN / EMPTY с объёмной рамкой и парой листьев
                                        Item {
                                            id: winCountBadge
                                            implicitWidth: winCountTxt.implicitWidth + 20
                                            width: implicitWidth
                                            height: 28
                                            z: 1

                                            Canvas {
                                                anchors.fill: parent
                                                renderStrategy: Canvas.Cooperative
                                                readonly property bool hasWins: popupWrap.winCount > 0
                                                readonly property bool darkFlag: topIsland.ui.isDark
                                                onHasWinsChanged: requestPaint()
                                                onDarkFlagChanged: requestPaint()
                                                onWidthChanged: requestPaint()
                                                Component.onCompleted: requestPaint()
                                                onPaint: {
                                                    if (width <= 0 || height <= 0) return;
                                                    const ctx = getContext("2d");
                                                    ctx.setTransform(1, 0, 0, 1, 0, 0);
                                                    ctx.globalAlpha = 1.0;
                                                    ctx.clearRect(0, 0, width, height);
                                                    ctx.imageSmoothingEnabled = false;
                                                    popupWrap.drawWoodPlate(
                                                        ctx,
                                                        Math.floor(width),
                                                        Math.floor(height),
                                                        hasWins ? popupWrap.waxMid : popupWrap.paperShade,
                                                        hasWins ? popupWrap.waxLight : popupWrap.paperLight,
                                                        hasWins ? popupWrap.waxDark : popupWrap.brassMid,
                                                        null,
                                                        hasWins ? popupWrap.brassMain : popupWrap.brassDark
                                                    );
                                                }
                                            }

                                            Text {
                                                id: winCountTxt
                                                anchors.centerIn: parent
                                                text: popupWrap.winCount > 0 ? (popupWrap.winCount + " WIN") : "EMPTY"
                                                textFormat: Text.PlainText
                                                renderType: Text.QtRendering
                                                font.family: topIsland.ui.uiFontMono
                                                font.pixelSize: topIsland.ui.fs8
                                                font.bold: true
                                                color: popupWrap.winCount > 0 ? "#fff9ec" : topIsland.ui.pxInkDim
                                            }

                                            Canvas {
                                                visible: popupWrap.winCount > 0
                                                anchors.right: parent.right
                                                anchors.top: parent.top
                                                anchors.rightMargin: -6
                                                anchors.topMargin: -6
                                                width: 14
                                                height: 12
                                                renderStrategy: Canvas.Cooperative
                                                readonly property bool darkFlag: topIsland.ui.isDark
                                                onDarkFlagChanged: requestPaint()
                                                Component.onCompleted: requestPaint()
                                                onPaint: {
                                                    if (width <= 0 || height <= 0) return;
                                                    const ctx = getContext("2d");
                                                    ctx.setTransform(1, 0, 0, 1, 0, 0);
                                                    ctx.globalAlpha = 1.0;
                                                    ctx.clearRect(0, 0, width, height);
                                                    ctx.imageSmoothingEnabled = false;
                                                    topIsland.ui.drawSmallLeaf(ctx, 1, 3, "green", false, false);
                                                    topIsland.ui.drawSmallLeaf(ctx, 5, 1, "orange", true, false);
                                                }
                                            }
                                        }
                                    }
                                }

                                Item { Layout.fillWidth: true }

                                // Кнопка COPY в деревянной обводке (тёплый пергамент, не резкий белый)
                                Item {
                                    Layout.preferredHeight: 28
                                    Layout.preferredWidth: Math.max(54, copyListTxt.implicitWidth + 20)

                                    Canvas {
                                        anchors.fill: parent
                                        renderStrategy: Canvas.Cooperative
                                        readonly property bool hot: copyListMouse.containsMouse
                                        readonly property bool flash: popupWrap.copyFlash
                                        readonly property bool darkFlag: topIsland.ui.isDark
                                        onHotChanged: requestPaint()
                                        onFlashChanged: requestPaint()
                                        onDarkFlagChanged: requestPaint()
                                        onWidthChanged: requestPaint()
                                        Component.onCompleted: requestPaint()
                                        onPaint: {
                                            if (width <= 0 || height <= 0) return;
                                            const ctx = getContext("2d");
                                            ctx.setTransform(1, 0, 0, 1, 0, 0);
                                            ctx.globalAlpha = 1.0;
                                            ctx.clearRect(0, 0, width, height);
                                            ctx.imageSmoothingEnabled = false;
                                            const activeFill = flash || hot;
                                            popupWrap.drawWoodPlate(
                                                ctx,
                                                Math.floor(width),
                                                Math.floor(height),
                                                activeFill ? popupWrap.brassMain : popupWrap.paperLight,
                                                activeFill ? popupWrap.brassRim : "#fff8e8",
                                                activeFill ? popupWrap.brassDark : popupWrap.paperShade,
                                                null,
                                                popupWrap.brassMain
                                            );
                                        }
                                    }

                                    Text {
                                        id: copyListTxt
                                        anchors.centerIn: parent
                                        text: popupWrap.copyFlash ? "DONE" : "COPY"
                                        textFormat: Text.PlainText
                                        renderType: Text.QtRendering
                                        font.family: topIsland.ui.uiFontMono
                                        font.pixelSize: topIsland.ui.fs8
                                        font.bold: true
                                        color: popupWrap.woodOutline
                                    }

                                    MouseArea {
                                        id: copyListMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            topIsland.barWindow.copyWorkspaceList(topIsland.hoveredWsId, topIsland.hoveredWindows);
                                            popupWrap.copyFlash = true;
                                            copyFlashTimer.restart();
                                        }
                                    }
                                }

                                // Кнопка OPEN ↗ в деревянной обводке с терракотово-медным внутренним ободком
                                Item {
                                    Layout.preferredHeight: 28
                                    Layout.preferredWidth: goWsTxt.implicitWidth + 22

                                    Canvas {
                                        anchors.fill: parent
                                        renderStrategy: Canvas.Cooperative
                                        readonly property bool hot: goWsMouse.containsMouse
                                        readonly property bool darkFlag: topIsland.ui.isDark
                                        onHotChanged: requestPaint()
                                        onDarkFlagChanged: requestPaint()
                                        onWidthChanged: requestPaint()
                                        Component.onCompleted: requestPaint()
                                        onPaint: {
                                            if (width <= 0 || height <= 0) return;
                                            const ctx = getContext("2d");
                                            ctx.setTransform(1, 0, 0, 1, 0, 0);
                                            ctx.globalAlpha = 1.0;
                                            ctx.clearRect(0, 0, width, height);
                                            ctx.imageSmoothingEnabled = false;
                                            popupWrap.drawWoodPlate(
                                                ctx,
                                                Math.floor(width),
                                                Math.floor(height),
                                                hot ? popupWrap.brassLight : popupWrap.brassMain,
                                                popupWrap.brassRim,
                                                popupWrap.brassDark,
                                                hot ? popupWrap.brassRim : topIsland.ui.pxOrangeBadge,
                                                popupWrap.brassLight
                                            );
                                        }
                                    }

                                    Text {
                                        id: goWsTxt
                                        anchors.centerIn: parent
                                        text: "OPEN ↗"
                                        textFormat: Text.PlainText
                                        renderType: Text.QtRendering
                                        font.family: topIsland.ui.uiFontMono
                                        font.pixelSize: topIsland.ui.fs8
                                        font.bold: true
                                        color: popupWrap.woodOutline
                                    }

                                    MouseArea {
                                        id: goWsMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            const target = topIsland.hoveredWsId;
                                            if (target > 0) topIsland.hyprWorkspace(target);
                                            topIsland.popupHovered = false;
                                            topIsland.hoveredWsId = -1;
                                        }
                                    }
                                }

                                // Кнопка настроек (шестерёнка) в деревянной обводке
                                Item {
                                    Layout.preferredHeight: 28
                                    Layout.preferredWidth: 28

                                    Canvas {
                                        anchors.fill: parent
                                        renderStrategy: Canvas.Cooperative
                                        readonly property bool hot: cfgMouse.containsMouse
                                        readonly property bool darkFlag: topIsland.ui.isDark
                                        onHotChanged: requestPaint()
                                        onDarkFlagChanged: requestPaint()
                                        Component.onCompleted: requestPaint()
                                        onPaint: {
                                            if (width <= 0 || height <= 0) return;
                                            const ctx = getContext("2d");
                                            ctx.setTransform(1, 0, 0, 1, 0, 0);
                                            ctx.globalAlpha = 1.0;
                                            ctx.clearRect(0, 0, width, height);
                                            ctx.imageSmoothingEnabled = false;
                                            popupWrap.drawWoodPlate(
                                                ctx,
                                                Math.floor(width),
                                                Math.floor(height),
                                                hot ? popupWrap.brassMain : popupWrap.paperShade,
                                                hot ? popupWrap.brassRim : popupWrap.paperLight,
                                                hot ? popupWrap.brassDark : popupWrap.brassMid,
                                                null,
                                                popupWrap.brassMain
                                            );
                                            topIsland.ui.drawSprite(ctx, popupWrap.sprGear, 7, 7, {
                                                "O": popupWrap.woodOutline,
                                                "M": hot ? popupWrap.brassRim : popupWrap.woodMid,
                                                "L": hot ? "#ffffff" : popupWrap.woodLight,
                                                "S": popupWrap.woodDark
                                            }, false, false, 1);
                                        }
                                    }

                                    MouseArea {
                                        id: cfgMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            topIsland.popupHovered = false;
                                            topIsland.hoveredWsId = -1;
                                            Theme.openComponentStyle("bar", "Top Bar");
                                        }
                                    }
                                }
                            }

                            // --- ОРНАМЕНТАЛЬНЫЙ РАЗДЕЛИТЕЛЬ С ТЁМНЫМ ДЕРЕВЯННЫМ ФОНОМ И ЗАВИТКАМИ ---
                            Canvas {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 20
                                renderStrategy: Canvas.Cooperative
                                readonly property bool darkFlag: topIsland.ui.isDark
                                onDarkFlagChanged: requestPaint()
                                onWidthChanged: requestPaint()
                                Component.onCompleted: requestPaint()
                                onPaint: {
                                    if (width <= 0 || height <= 0) return;
                                    const ctx = getContext("2d");
                                    ctx.setTransform(1, 0, 0, 1, 0, 0);
                                    ctx.globalAlpha = 1.0;
                                    ctx.clearRect(0, 0, width, height);
                                    ctx.imageSmoothingEnabled = false;

                                    const w = Math.floor(width);
                                    const cx = Math.floor(w / 2);
                                    const cy = 10;

                                    // 1) Приглушённая фоновая полоса (утопленный желобок во всю ширину)
                                    ctx.fillStyle = topIsland.ui.isDark
                                                    ? Qt.rgba(0.08, 0.04, 0.02, 0.55)
                                                    : Qt.rgba(0.46, 0.29, 0.14, 0.14);
                                    ctx.fillRect(0, cy - 4, w, 9);
                                    ctx.fillStyle = topIsland.ui.isDark
                                                    ? Qt.rgba(0.04, 0.02, 0.01, 0.45)
                                                    : Qt.rgba(0.46, 0.29, 0.14, 0.22);
                                    ctx.fillRect(0, cy - 4, w, 1);
                                    ctx.fillRect(0, cy + 4, w, 1);

                                    // 2) Двойные горизонтальные золотые линии и концевые ромбы
                                    ctx.fillStyle = popupWrap.brassDark;
                                    ctx.fillRect(4, cy - 1, w - 8, 1);
                                    ctx.fillStyle = popupWrap.brassMain;
                                    ctx.fillRect(4, cy, w - 8, 1);
                                    ctx.fillStyle = Qt.alpha(popupWrap.brassLight, 0.65);
                                    ctx.fillRect(6, cy + 1, w - 12, 1);

                                    // Наконечники слева и справа
                                    const drawCap = function(ex) {
                                        ctx.fillStyle = popupWrap.woodOutline;
                                        ctx.fillRect(ex - 2, cy - 2, 5, 5);
                                        ctx.fillStyle = popupWrap.brassMain;
                                        ctx.fillRect(ex - 1, cy - 1, 3, 3);
                                        ctx.fillStyle = popupWrap.brassRim;
                                        ctx.fillRect(ex - 1, cy - 1, 1, 1);
                                    };
                                    drawCap(3);
                                    drawCap(w - 4);

                                    // 3) Центральная резная деревянная планка-баннер с заострёнными краями
                                    const bw = Math.min(w - 44, 178);
                                    const bx = Math.floor((w - bw) / 2);
                                    const by = cy - 6;
                                    const bh = 13;

                                    // Лёгкая тень под планкой
                                    ctx.fillStyle = Qt.rgba(0, 0, 0, 0.24);
                                    ctx.fillRect(bx + 2, by + bh, bw - 4, 2);

                                    // Заострённый контур и тёмное дерево
                                    ctx.fillStyle = popupWrap.woodOutline;
                                    ctx.fillRect(bx + 4, by, bw - 8, bh);
                                    ctx.fillRect(bx + 2, by + 2, bw - 4, bh - 4);
                                    ctx.fillRect(bx, by + 4, bw, bh - 8);

                                    ctx.fillStyle = popupWrap.woodDark;
                                    ctx.fillRect(bx + 5, by + 1, bw - 10, bh - 2);
                                    ctx.fillRect(bx + 3, by + 3, bw - 6, bh - 6);
                                    ctx.fillRect(bx + 1, by + 5, bw - 2, bh - 10);

                                    // Средний слой дерева + верхний и нижний латунные бортики
                                    ctx.fillStyle = popupWrap.woodMid;
                                    ctx.fillRect(bx + 6, by + 2, bw - 12, bh - 4);
                                    ctx.fillStyle = popupWrap.brassDark;
                                    ctx.fillRect(bx + 6, by + bh - 2, bw - 12, 1);
                                    ctx.fillStyle = popupWrap.brassMain;
                                    ctx.fillRect(bx + 6, by + 1, bw - 12, 1);
                                    ctx.fillStyle = popupWrap.woodGrain;
                                    ctx.fillRect(bx + 12, by + 5, bw - 24, 1);
                                    ctx.fillRect(bx + 18, by + 8, bw - 36, 1);

                                    // Декоративные заклёпки на краях деревянной планки
                                    const rivets = [[bx + 6, cy - 1], [bx + bw - 8, cy - 1]];
                                    for (let i = 0; i < rivets.length; i++) {
                                        ctx.fillStyle = popupWrap.woodOutline;
                                        ctx.fillRect(rivets[i][0], rivets[i][1], 2, 2);
                                        ctx.fillStyle = popupWrap.brassRim;
                                        ctx.fillRect(rivets[i][0], rivets[i][1], 1, 1);
                                    }

                                    // 4) Симметричные золотые S-завитки поверх тёмной деревянной планки
                                    const drawScroll = function(dir) {
                                        const px = function(ox, oy, cw, ch, col) {
                                            ctx.fillStyle = col;
                                            const rx = dir < 0 ? (cx - ox - cw) : (cx + ox + 1);
                                            ctx.fillRect(rx, cy + oy, cw, ch);
                                        };
                                        // Несущий золотой ус от камня к краю
                                        px(7, -1, 56, 3, popupWrap.woodOutline);
                                        px(7, 0, 55, 1, popupWrap.brassMain);
                                        px(8, -1, 20, 1, popupWrap.brassLight);

                                        // Ближняя петля (крупная)
                                        px(14, -4, 10, 3, popupWrap.brassMain);
                                        px(14, -4, 8, 1, popupWrap.brassLight);
                                        px(22, -3, 3, 2, popupWrap.brassMain);
                                        px(14, 2, 10, 3, popupWrap.brassMain);
                                        px(14, 4, 8, 1, popupWrap.brassDark);
                                        px(22, 1, 3, 2, popupWrap.brassMain);
                                        px(17, -2, 2, 1, popupWrap.brassRim);

                                        // Средний завиток
                                        px(30, -3, 9, 2, popupWrap.brassMain);
                                        px(36, -4, 4, 2, popupWrap.brassLight);
                                        px(38, -2, 2, 2, popupWrap.brassDark);
                                        px(30, 2, 9, 2, popupWrap.brassMain);
                                        px(36, 3, 4, 2, popupWrap.brassDark);

                                        // Дальняя завитушка с искрой
                                        px(46, -2, 6, 2, popupWrap.brassLight);
                                        px(50, -3, 3, 2, popupWrap.brassMain);
                                        px(46, 1, 6, 2, popupWrap.brassMain);
                                        px(57, -1, 3, 3, popupWrap.brassMain);
                                        px(58, 0, 1, 1, popupWrap.brassRim);

                                        // Малая точка вне планки
                                        px(Math.floor(bw / 2) + 4, -1, 3, 3, popupWrap.woodOutline);
                                        px(Math.floor(bw / 2) + 5, 0, 1, 1, popupWrap.brassLight);
                                    };
                                    if (bw >= 146) {
                                        drawScroll(-1);
                                        drawScroll(1);
                                    }

                                    // 5) Центральная золотая оправа и крупный гранёный янтарный ромб (15x15)
                                    const dSpr = [
                                        ".......O.......",
                                        "......OMO......",
                                        ".....OMLMO.....",
                                        "....OMLRLMO....",
                                        "...OMLRRGLMO...",
                                        "..OMLRGGGDGMO..",
                                        ".OMLGGGGGGDGMO.",
                                        "OMRGGGGGGGGDGSO",
                                        ".OMGGGGGGGDGMO.",
                                        "..OMGGGGDDGMO..",
                                        "...OMGGDDGMO...",
                                        "....OMDDGMO....",
                                        ".....OMDMO.....",
                                        "......OSO......",
                                        ".......O......."
                                    ];
                                    topIsland.ui.drawSprite(ctx, dSpr, cx - 7, cy - 7, {
                                        "O": popupWrap.woodOutline,
                                        "M": popupWrap.brassMain,
                                        "L": popupWrap.brassLight,
                                        "R": popupWrap.brassRim,
                                        "G": topIsland.ui.pxOrangeBadge,
                                        "D": popupWrap.brassDark,
                                        "S": popupWrap.woodDark
                                    }, false, false, 1);
                                }
                            }

                            // --- ПУСТОЕ СОСТОЯНИЕ (БЕЗ КНОПКИ + NEW WINDOW) ---
                            Item {
                                visible: popupWrap.winCount === 0
                                Layout.fillWidth: true
                                Layout.preferredHeight: 82

                                Canvas {
                                    anchors.fill: parent
                                    renderStrategy: Canvas.Cooperative
                                    readonly property bool darkFlag: topIsland.ui.isDark
                                    onDarkFlagChanged: requestPaint()
                                    onWidthChanged: requestPaint()
                                    Component.onCompleted: requestPaint()
                                    onPaint: {
                                        if (width <= 0 || height <= 0) return;
                                        const ctx = getContext("2d");
                                        ctx.setTransform(1, 0, 0, 1, 0, 0);
                                        ctx.globalAlpha = 1.0;
                                        ctx.clearRect(0, 0, width, height);
                                        ctx.imageSmoothingEnabled = false;
                                        const w = Math.floor(width);
                                        const h = Math.floor(height);

                                        ctx.fillStyle = popupWrap.paperShade;
                                        ctx.fillRect(1, 1, w - 2, h - 2);
                                        ctx.fillStyle = popupWrap.brassDark;
                                        for (let x = 4; x < w - 4; x += 8) {
                                            ctx.fillRect(x, 2, Math.min(4, w - 4 - x), 1);
                                            ctx.fillRect(x, h - 3, Math.min(4, w - 4 - x), 1);
                                        }
                                        for (let y = 4; y < h - 4; y += 8) {
                                            ctx.fillRect(2, y, 1, Math.min(4, h - 4 - y));
                                            ctx.fillRect(w - 3, y, 1, Math.min(4, h - 4 - y));
                                        }
                                    }
                                }

                                Column {
                                    anchors.centerIn: parent
                                    spacing: 5

                                    Canvas {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        width: 14
                                        height: 14
                                        renderStrategy: Canvas.Cooperative
                                        readonly property bool darkFlag: topIsland.ui.isDark
                                        onDarkFlagChanged: requestPaint()
                                        Component.onCompleted: requestPaint()
                                        onPaint: topIsland.drawPixelIcon(getContext("2d"), width, height, "stone", false)
                                    }

                                    Text {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        text: "NO WINDOWS"
                                        textFormat: Text.PlainText
                                        renderType: Text.QtRendering
                                        font.family: topIsland.ui.uiFontMono
                                        font.pixelSize: topIsland.ui.fs9
                                        font.bold: true
                                        color: topIsland.ui.pxInkDim
                                    }
                                }
                            }

                            // --- СЕТКА КАРТОЧЕК ОКОН (ТОЛЬКО ОТКРЫТЫЕ ОКНА) ---
                            Grid {
                                Layout.fillWidth: true
                                columns: popupWrap.cols
                                spacing: popupWrap.cardGap
                                visible: popupWrap.winCount > 0

                                Repeater {
                                    model: topIsland.hoveredWindows

                                    delegate: Item {
                                        id: winThumbCard
                                        required property var modelData
                                        readonly property bool isFocused: Boolean(modelData.isFocused)
                                        readonly property bool isFloating: Boolean(modelData.isFloating)
                                        readonly property bool isFullscreen: Boolean(modelData.isFullscreen)
                                        readonly property bool isHovered: thumbMouse.containsMouse
                                        readonly property bool isHot: isFocused || isHovered
                                        readonly property string spriteKind: topIsland.glyphSpriteMap[modelData.glyph] !== undefined
                                                                             ? topIsland.glyphSpriteMap[modelData.glyph]
                                                                             : ""
                                        readonly property string stateBadgeText: isFocused
                                                                                 ? "ACTIVE"
                                                                                 : (isFullscreen ? "FULL" : (isFloating ? "FLOAT" : ""))

                                        width: popupWrap.cardW
                                        height: popupWrap.cardH

                                        // Многослойный золотой ореол вокруг активного / выбранного окна
                                        Rectangle {
                                            visible: winThumbCard.isHot
                                            anchors.fill: parent
                                            anchors.margins: -5
                                            color: Qt.alpha(popupWrap.brassMain, winThumbCard.isFocused ? 0.14 : 0.08)
                                            z: 0
                                        }
                                        Rectangle {
                                            visible: winThumbCard.isHot
                                            anchors.fill: parent
                                            anchors.margins: -3
                                            color: Qt.alpha(popupWrap.brassLight, winThumbCard.isFocused ? 0.20 : 0.12)
                                            border.width: 1
                                            border.color: Qt.alpha(popupWrap.brassLight, winThumbCard.isFocused ? 0.42 : 0.24)
                                            z: 0
                                        }
                                        Rectangle {
                                            visible: winThumbCard.isHot
                                            anchors.fill: parent
                                            anchors.margins: -1
                                            color: Qt.alpha(popupWrap.brassMain, 0.24)
                                            border.width: 1
                                            border.color: Qt.alpha(popupWrap.brassMain, 0.85)
                                            z: 1
                                        }

                                        // Мягкая тень под обычной карточкой
                                        Rectangle {
                                            visible: !winThumbCard.isHot
                                            x: 2
                                            y: 2
                                            width: parent.width
                                            height: parent.height
                                            color: Qt.rgba(0, 0, 0, 0.24)
                                            z: 0
                                        }

                                        // Внутренняя полость карточки
                                        Item {
                                            anchors.fill: parent
                                            anchors.margins: popupWrap.cardFrameThick
                                            z: 2

                                            // Область превью окна
                                            Item {
                                                id: previewArea
                                                anchors { left: parent.left; right: parent.right; top: parent.top }
                                                height: popupWrap.previewH
                                                clip: true

                                                // Фактурное паспарту-задник (красиво смотрится за портретными окнами вроде Gemini)
                                                Canvas {
                                                    anchors.fill: parent
                                                    renderStrategy: Canvas.Cooperative
                                                    readonly property bool darkFlag: topIsland.ui.isDark
                                                    onDarkFlagChanged: requestPaint()
                                                    onWidthChanged: requestPaint()
                                                    onHeightChanged: requestPaint()
                                                    Component.onCompleted: requestPaint()
                                                    onPaint: {
                                                        if (width <= 0 || height <= 0) return;
                                                        const ctx = getContext("2d");
                                                        ctx.setTransform(1, 0, 0, 1, 0, 0);
                                                        ctx.globalAlpha = 1.0;
                                                        ctx.clearRect(0, 0, width, height);
                                                        ctx.imageSmoothingEnabled = false;
                                                        const w = Math.floor(width);
                                                        const h = Math.floor(height);

                                                        ctx.fillStyle = topIsland.ui.isDark ? "#231a13" : "#d9c8a4";
                                                        ctx.fillRect(0, 0, w, h);

                                                        // Тонкая диагональная штриховка паспарту
                                                        ctx.fillStyle = topIsland.ui.isDark
                                                                        ? Qt.rgba(1, 0.9, 0.7, 0.04)
                                                                        : Qt.rgba(0.45, 0.28, 0.12, 0.08);
                                                        for (let d = -h; d < w; d += 8) {
                                                            for (let sy = 0; sy < h; sy += 4) {
                                                                const sx = d + sy;
                                                                if (sx >= 0 && sx < w) ctx.fillRect(sx, sy, 1, 1);
                                                            }
                                                        }

                                                        // Сдержанный декоративный крест по краям
                                                        ctx.fillStyle = Qt.rgba(0.28, 0.15, 0.05, 0.18);
                                                        ctx.fillRect(0, 0, w, 4);
                                                        ctx.fillRect(0, 0, 4, h);
                                                        ctx.fillRect(0, h - 4, w, 4);
                                                        ctx.fillRect(w - 4, 0, 4, h);
                                                    }
                                                }

                                                // Заглушка-спрайт если нет живого превью
                                                Canvas {
                                                    anchors.centerIn: parent
                                                    width: 24
                                                    height: 24
                                                    visible: !liveView.hasContent && winThumbCard.spriteKind !== ""
                                                    renderStrategy: Canvas.Cooperative
                                                    readonly property string kind: winThumbCard.spriteKind
                                                    readonly property bool darkFlag: topIsland.ui.isDark
                                                    onKindChanged: requestPaint()
                                                    onDarkFlagChanged: requestPaint()
                                                    Component.onCompleted: requestPaint()
                                                    onPaint: if (kind !== "") topIsland.drawPixelIcon(getContext("2d"), width, height, kind, false)
                                                }

                                                Text {
                                                    anchors.centerIn: parent
                                                    visible: !liveView.hasContent && winThumbCard.spriteKind === ""
                                                    text: winThumbCard.modelData.glyph
                                                    textFormat: Text.PlainText
                                                    renderType: Text.QtRendering
                                                    font.family: topIsland.ui.uiFontMono
                                                    font.pixelSize: 22
                                                    color: topIsland.ui.pxInkDim
                                                }

                                                ScreencopyView {
                                                    id: liveView
                                                    anchors.fill: parent
                                                    captureSource: winThumbCard.modelData.wayland
                                                    live: wsPreviewPopup.visible && !topIsland.ui.perfMode
                                                    constraintSize: Qt.size(popupWrap.innerCardW, popupWrap.previewH)
                                                    visible: hasContent
                                                }

                                                // Внутренняя ступенчатая тень-глубина по периметру окна
                                                Rectangle {
                                                    anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                                                    height: 3
                                                    color: Qt.rgba(0.08, 0.04, 0.01, 0.34)
                                                    z: 3
                                                }
                                                Rectangle {
                                                    anchors.left: parent.left; anchors.top: parent.top; anchors.bottom: parent.bottom
                                                    width: 3
                                                    color: Qt.rgba(0.08, 0.04, 0.01, 0.24)
                                                    z: 3
                                                }
                                                Rectangle {
                                                    anchors.right: parent.right; anchors.top: parent.top; anchors.bottom: parent.bottom
                                                    width: 2
                                                    color: Qt.rgba(0.08, 0.04, 0.01, 0.18)
                                                    z: 3
                                                }
                                                Rectangle {
                                                    anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                                                    height: 2
                                                    color: Qt.rgba(0.08, 0.04, 0.01, 0.20)
                                                    z: 3
                                                }

                                                // Бейдж ACTIVE / FULL / FLOAT в правом верхнем углу превью
                                                Rectangle {
                                                    visible: winThumbCard.stateBadgeText !== ""
                                                    anchors.top: parent.top
                                                    anchors.right: parent.right
                                                    anchors.topMargin: 6
                                                    anchors.rightMargin: 7
                                                    implicitWidth: badgeRow.implicitWidth + 10
                                                    height: 17
                                                    color: winThumbCard.isFocused ? popupWrap.waxMid : popupWrap.woodMid
                                                    border.width: 1
                                                    border.color: popupWrap.woodOutline
                                                    z: 5

                                                    Rectangle {
                                                        anchors.fill: parent
                                                        anchors.margins: 1
                                                        color: "transparent"
                                                        border.width: 1
                                                        border.color: winThumbCard.isFocused ? popupWrap.brassMain : popupWrap.brassDark
                                                    }

                                                    Row {
                                                        id: badgeRow
                                                        anchors.centerIn: parent
                                                        spacing: 4

                                                        Rectangle {
                                                            visible: winThumbCard.isFocused
                                                            width: 4
                                                            height: 4
                                                            radius: 2
                                                            anchors.verticalCenter: parent.verticalCenter
                                                            color: popupWrap.brassLight
                                                        }

                                                        Text {
                                                            text: winThumbCard.stateBadgeText
                                                            textFormat: Text.PlainText
                                                            renderType: Text.QtRendering
                                                            font.family: topIsland.ui.uiFontMono
                                                            font.pixelSize: topIsland.ui.fs8
                                                            font.bold: true
                                                            color: "#fff9ec"
                                                        }
                                                    }
                                                }
                                            }

                                            // Скульптурная 3px бронзовая перемычка между превью и заголовком
                                            Canvas {
                                                anchors {
                                                    left: parent.left
                                                    right: parent.right
                                                    top: previewArea.bottom
                                                }
                                                height: popupWrap.cardStripH
                                                renderStrategy: Canvas.Cooperative
                                                readonly property bool hot: winThumbCard.isHot
                                                readonly property bool darkFlag: topIsland.ui.isDark
                                                onHotChanged: requestPaint()
                                                onDarkFlagChanged: requestPaint()
                                                onWidthChanged: requestPaint()
                                                Component.onCompleted: requestPaint()
                                                onPaint: {
                                                    if (width <= 0 || height <= 0) return;
                                                    const ctx = getContext("2d");
                                                    ctx.setTransform(1, 0, 0, 1, 0, 0);
                                                    ctx.globalAlpha = 1.0;
                                                    ctx.clearRect(0, 0, width, height);
                                                    ctx.imageSmoothingEnabled = false;
                                                    const w = Math.floor(width);
                                                    ctx.fillStyle = popupWrap.woodOutline;
                                                    ctx.fillRect(0, 0, w, 1);
                                                    ctx.fillStyle = hot ? popupWrap.brassLight : popupWrap.brassMain;
                                                    ctx.fillRect(0, 1, w, 1);
                                                    ctx.fillStyle = hot ? popupWrap.brassDark : popupWrap.woodDark;
                                                    ctx.fillRect(0, 2, w, 1);
                                                    // Маленькая заклёпка по центру перемычки
                                                    const mx = Math.floor(w / 2);
                                                    ctx.fillStyle = popupWrap.woodOutline;
                                                    ctx.fillRect(mx - 2, 0, 4, 3);
                                                    ctx.fillStyle = hot ? popupWrap.brassRim : popupWrap.brassLight;
                                                    ctx.fillRect(mx - 1, 1, 2, 1);
                                                }
                                            }

                                            // Нижняя панель заголовка (30px): гнездо иконки + название + ● IDLE
                                            Rectangle {
                                                id: titleBar
                                                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                                                height: popupWrap.titleBarH
                                                color: winThumbCard.isHovered
                                                       ? popupWrap.brassMain
                                                       : (winThumbCard.isFocused ? popupWrap.paperLight : popupWrap.paperBase)

                                                Rectangle {
                                                    anchors { left: parent.left; right: parent.right; top: parent.top }
                                                    height: 1
                                                    color: winThumbCard.isHovered
                                                           ? popupWrap.brassRim
                                                           : Qt.alpha("#fff9ec", 0.55)
                                                }
                                                Rectangle {
                                                    anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                                                    height: 2
                                                    color: winThumbCard.isHovered
                                                           ? popupWrap.brassDark
                                                           : popupWrap.paperShade
                                                }

                                                RowLayout {
                                                    anchors { fill: parent; leftMargin: 7; rightMargin: 7 }
                                                    spacing: 6

                                                    // Иконка в утопленном квадратном бронзовом гнезде (20x20)
                                                    Rectangle {
                                                        Layout.preferredWidth: 20
                                                        Layout.preferredHeight: 20
                                                        color: winThumbCard.isHovered ? popupWrap.paperLight : popupWrap.paperShade
                                                        border.width: 1
                                                        border.color: winThumbCard.isHot ? popupWrap.woodOutline : popupWrap.brassDark

                                                        Rectangle {
                                                            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 1 }
                                                            height: 1
                                                            color: Qt.rgba(0.15, 0.08, 0.02, 0.20)
                                                        }

                                                        Canvas {
                                                            anchors.centerIn: parent
                                                            visible: winThumbCard.spriteKind !== ""
                                                            width: 16
                                                            height: 16
                                                            renderStrategy: Canvas.Cooperative
                                                            readonly property string kind: winThumbCard.spriteKind
                                                            readonly property bool darkFlag: topIsland.ui.isDark
                                                            onKindChanged: requestPaint()
                                                            onDarkFlagChanged: requestPaint()
                                                            Component.onCompleted: requestPaint()
                                                            onPaint: if (kind !== "") topIsland.drawPixelIcon(getContext("2d"), width, height, kind, false)
                                                        }

                                                        Text {
                                                            anchors.centerIn: parent
                                                            visible: winThumbCard.spriteKind === ""
                                                            text: winThumbCard.modelData.glyph
                                                            textFormat: Text.PlainText
                                                            renderType: Text.QtRendering
                                                            font.family: topIsland.ui.uiFontMono
                                                            font.pixelSize: 10
                                                            color: topIsland.ui.pxInk
                                                        }
                                                    }

                                                    Text {
                                                        Layout.fillWidth: true
                                                        text: winThumbCard.modelData.title
                                                        textFormat: Text.PlainText
                                                        renderType: Text.QtRendering
                                                        font.family: topIsland.ui.uiFontDisplay
                                                        font.pixelSize: topIsland.ui.fs9
                                                        font.bold: winThumbCard.isHot
                                                        color: popupWrap.woodOutline
                                                        elide: Text.ElideRight
                                                    }

                                                    // Компактная плашка ● IDLE для неактивных окон
                                                    Rectangle {
                                                        visible: !winThumbCard.isFocused
                                                        Layout.alignment: Qt.AlignVCenter
                                                        implicitWidth: idleRow.implicitWidth + 8
                                                        height: 15
                                                        color: winThumbCard.isHovered
                                                               ? Qt.alpha(popupWrap.paperLight, 0.65)
                                                               : popupWrap.paperShade
                                                        border.width: 1
                                                        border.color: winThumbCard.isHovered ? popupWrap.woodMid : popupWrap.brassDark

                                                        Row {
                                                            id: idleRow
                                                            anchors.centerIn: parent
                                                            spacing: 3

                                                            Rectangle {
                                                                width: 5
                                                                height: 5
                                                                radius: 2.5
                                                                anchors.verticalCenter: parent.verticalCenter
                                                                color: popupWrap.brassMain
                                                                border.width: 1
                                                                border.color: popupWrap.woodOutline
                                                            }

                                                            Text {
                                                                text: "IDLE"
                                                                textFormat: Text.PlainText
                                                                renderType: Text.QtRendering
                                                                font.family: topIsland.ui.uiFontMono
                                                                font.pixelSize: topIsland.ui.fs8
                                                                font.bold: true
                                                                color: winThumbCard.isHovered ? popupWrap.woodOutline : topIsland.ui.pxInkDim
                                                            }
                                                        }
                                                    }
                                                }
                                            }
                                        }

                                        // Массивная 8px деревянная рамка карточки + 4 уголка 18x18 + 4 бронзовые застёжки
                                        Canvas {
                                            anchors.fill: parent
                                            renderStrategy: Canvas.Cooperative
                                            z: 6
                                            readonly property bool focused: winThumbCard.isFocused
                                            readonly property bool hot: winThumbCard.isHot
                                            readonly property bool darkFlag: topIsland.ui.isDark
                                            onFocusedChanged: requestPaint()
                                            onHotChanged: requestPaint()
                                            onDarkFlagChanged: requestPaint()
                                            onWidthChanged: requestPaint()
                                            onHeightChanged: requestPaint()
                                            Component.onCompleted: requestPaint()
                                            onPaint: {
                                                if (width <= 0 || height <= 0) return;
                                                const ctx = getContext("2d");
                                                ctx.setTransform(1, 0, 0, 1, 0, 0);
                                                ctx.globalAlpha = 1.0;
                                                ctx.clearRect(0, 0, width, height);
                                                ctx.imageSmoothingEnabled = false;

                                                const w = Math.floor(width);
                                                const h = Math.floor(height);
                                                const ft = popupWrap.cardFrameThick;

                                                // Базовая заливка рамки (резное тёмное дерево или позолоченное дерево для активного окна)
                                                ctx.fillStyle = popupWrap.woodOutline;
                                                ctx.fillRect(0, 0, w, h);

                                                ctx.fillStyle = focused ? popupWrap.brassMid : (hot ? popupWrap.woodLight : popupWrap.woodMid);
                                                ctx.fillRect(1, 1, w - 2, h - 2);

                                                ctx.fillStyle = focused ? popupWrap.brassLight : (hot ? popupWrap.brassMain : popupWrap.woodLight);
                                                ctx.fillRect(1, 1, w - 2, 2);
                                                ctx.fillRect(1, 1, 2, h - 2);

                                                ctx.fillStyle = focused ? popupWrap.brassDark : popupWrap.woodDark;
                                                ctx.fillRect(1, h - 3, w - 2, 2);
                                                ctx.fillRect(w - 3, 1, 2, h - 2);

                                                // Прорезь и фактура дерева вдоль брусьев карточки
                                                ctx.fillStyle = focused ? popupWrap.brassDark : popupWrap.woodGrain;
                                                ctx.fillRect(4, 4, w - 8, 1);
                                                ctx.fillRect(4, h - 5, w - 8, 1);
                                                ctx.fillRect(4, 4, 1, h - 8);
                                                ctx.fillRect(w - 5, 4, 1, h - 8);

                                                for (let gx = 24; gx < w - 24; gx += 32) {
                                                    ctx.fillRect(gx, 2, 8, 1);
                                                    ctx.fillRect(gx + 10, h - 3, 7, 1);
                                                }
                                                for (let gy = 26; gy < h - 26; gy += 30) {
                                                    ctx.fillRect(2, gy, 1, 6);
                                                    ctx.fillRect(w - 3, gy + 8, 1, 6);
                                                }

                                                // Внутренний золотой ободок + тёмный паз вокруг полости окна
                                                ctx.fillStyle = hot ? popupWrap.brassMain : popupWrap.brassDark;
                                                ctx.fillRect(ft - 2, ft - 2, w - (ft - 2) * 2, h - (ft - 2) * 2);
                                                ctx.fillStyle = popupWrap.woodOutline;
                                                ctx.fillRect(ft - 1, ft - 1, w - (ft - 1) * 2, h - (ft - 1) * 2);

                                                // Вырезаем прозрачное окно для содержимого карточки
                                                ctx.clearRect(ft, ft, w - ft * 2, h - ft * 2);

                                                // 4 центральные бронзовые накладки-застёжки на сторонах рамки карточки
                                                popupWrap.drawEdgeClasp(ctx, Math.floor(w / 2) - 4, 0, true, ft, hot);
                                                popupWrap.drawEdgeClasp(ctx, Math.floor(w / 2) - 4, h - ft, true, ft, hot);
                                                popupWrap.drawEdgeClasp(ctx, 0, Math.floor(h / 2) - 4, false, ft, hot);
                                                popupWrap.drawEdgeClasp(ctx, w - ft, Math.floor(h / 2) - 4, false, ft, hot);

                                                // 4 крупных металлических уголка (18x18)
                                                const cPal = hot
                                                    ? {
                                                          "O": popupWrap.woodOutline,
                                                          "R": popupWrap.brassRim,
                                                          "L": popupWrap.brassLight,
                                                          "M": popupWrap.brassMain,
                                                          "S": popupWrap.brassDark
                                                      }
                                                    : {
                                                          "O": popupWrap.woodOutline,
                                                          "R": popupWrap.brassLight,
                                                          "L": popupWrap.brassMain,
                                                          "M": popupWrap.brassMid,
                                                          "S": popupWrap.woodDark
                                                      };

                                                popupWrap.drawCornerBracket(ctx, 0, 0, 18, false, false, cPal);
                                                popupWrap.drawCornerBracket(ctx, w - 18, 0, 18, true, false, cPal);
                                                popupWrap.drawCornerBracket(ctx, 0, h - 18, 18, false, true, cPal);
                                                popupWrap.drawCornerBracket(ctx, w - 18, h - 18, 18, true, true, cPal);

                                                // Небольшой осенний листок на углу активной (focused) карточки
                                                if (focused) {
                                                    topIsland.ui.drawSmallLeaf(ctx, 11, -1, "orange", false, false);
                                                }
                                            }
                                        }

                                        // ЛКМ: фокус на окно, СКМ: закрыть окно
                                        MouseArea {
                                            id: thumbMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                                            z: 8
                                            onClicked: function(mouse) {
                                                if (mouse.button === Qt.MiddleButton) topIsland.closeClient(winThumbCard.modelData);
                                                else topIsland.focusClient(winThumbCard.modelData);
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Две усиленные латунные цепи с заклёпанными скобами
                    Canvas {
                        id: chainsCanvas
                        x: 0
                        y: 0
                        width: popupWrap.width
                        height: popupWrap.chainH + 10
                        renderStrategy: Canvas.Cooperative
                        z: 8
                        readonly property int lx: popupWrap.leftChainX
                        readonly property int rx: popupWrap.rightChainX
                        readonly property bool darkFlag: topIsland.ui.isDark
                        onLxChanged: requestPaint()
                        onRxChanged: requestPaint()
                        onDarkFlagChanged: requestPaint()
                        onWidthChanged: requestPaint()
                        Component.onCompleted: requestPaint()
                        onPaint: {
                            if (width <= 0 || height <= 0) return;
                            const ctx = getContext("2d");
                            ctx.setTransform(1, 0, 0, 1, 0, 0);
                            ctx.globalAlpha = 1.0;
                            ctx.clearRect(0, 0, width, height);
                            ctx.imageSmoothingEnabled = false;
                            popupWrap.drawChainHanger(ctx, lx);
                            popupWrap.drawChainHanger(ctx, rx);
                        }
                    }

                    // Богатый осенний декор по краям рамки (ветки, листья, ягоды, жёлуди)
                    Canvas {
                        id: outerLeavesCanvas
                        anchors.fill: parent
                        renderStrategy: Canvas.Cooperative
                        z: 9
                        readonly property bool darkFlag: topIsland.ui.isDark
                        onDarkFlagChanged: requestPaint()
                        onWidthChanged: requestPaint()
                        onHeightChanged: requestPaint()
                        Component.onCompleted: requestPaint()
                        onPaint: {
                            if (width <= 0 || height <= 0) return;
                            const ctx = getContext("2d");
                            ctx.setTransform(1, 0, 0, 1, 0, 0);
                            ctx.globalAlpha = 1.0;
                            ctx.clearRect(0, 0, width, height);
                            ctx.imageSmoothingEnabled = false;

                            const u = topIsland.ui;
                            const w = Math.floor(width);
                            const h = Math.floor(height);
                            const ty = popupWrap.chainH;
                            const op = popupWrap.outerPad;

                            const berryPal = {
                                "O": popupWrap.woodOutline,
                                "R": popupWrap.waxLight,
                                "W": "#fff3e0",
                                "D": popupWrap.waxDark
                            };
                            const acornPal = {
                                "O": popupWrap.woodOutline,
                                "M": popupWrap.woodMid,
                                "L": popupWrap.woodLight,
                                "B": popupWrap.brassMain,
                                "G": popupWrap.brassLight,
                                "D": popupWrap.brassDark
                            };

                            // Ветки, выходящие из деревянной рамки
                            ctx.fillStyle = u.pxBranch;
                            ctx.fillRect(op - 5, ty + 28, 6, 2);
                            ctx.fillRect(op - 3, ty + 30, 3, 9);
                            ctx.fillRect(w - op - 1, ty + 25, 6, 2);
                            ctx.fillRect(w - op, ty + 27, 3, 10);
                            ctx.fillRect(op - 4, h - 28, 5, 2);
                            ctx.fillRect(w - op - 1, h - 29, 5, 2);

                            // Левая верхняя гроздь: листья + ягоды
                            u.drawAutumnLeaf(ctx, 0, ty + 22, "orange", false, false);
                            u.drawSmallLeaf(ctx, 4, ty + 33, "green", false, false);
                            u.drawSprite(ctx, popupWrap.sprBerries, 1, ty + 39, berryPal, false, false, 1);

                            // Правая верхняя гроздь: листья + ягоды
                            u.drawAutumnLeaf(ctx, w - 12, ty + 20, "red", true, false);
                            u.drawSmallLeaf(ctx, w - 12, ty + 31, "gold", true, false);
                            u.drawSprite(ctx, popupWrap.sprBerries, w - 9, ty + 37, berryPal, false, false, 1);

                            // Средние акценты по бокам
                            const midY = Math.floor((ty + h) / 2);
                            u.drawSmallLeaf(ctx, 2, midY - 6, "gold", false, false);
                            u.drawSmallLeaf(ctx, w - 11, midY + 4, "green", true, false);

                            // Нижняя левая гроздь: кленовый лист + красный лист + жёлудь
                            u.drawAutumnLeaf(ctx, 1, h - 27, "orange", false, false);
                            u.drawSmallLeaf(ctx, 6, h - 14, "red", true, false);
                            u.drawSprite(ctx, popupWrap.sprAcorn, 12, h - 11, acornPal, false, false, 1);

                            // Нижняя правая гроздь: кленовый лист + жёлтый лист + жёлудь
                            u.drawAutumnLeaf(ctx, w - 13, h - 28, "red", true, false);
                            u.drawSmallLeaf(ctx, w - 15, h - 14, "gold", false, false);
                            u.drawSprite(ctx, popupWrap.sprAcorn, w - 19, h - 11, acornPal, false, false, 1);
                        }
                    }
                }
            }
        }
    }
}