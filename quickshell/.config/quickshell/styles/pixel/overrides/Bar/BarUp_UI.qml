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
    // КАСТОМНЫЕ 1px ПИКСЕЛЬ-АРТ СПРАЙТЫ (выверены по ширине и симметрии)
    // =========================================================================
    // Латунный глобус (13x13)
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

    // Терминал >_ (12x8)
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

    // Код </> (16x9)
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

    // Бумажный самолётик / мессенджер (12x9)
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

    // Папка (13x10)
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

    // Свиток / заметка (11x11)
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

    // Резной каменный кружок — занятый WS без спец. спрайта (11x11)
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

    // Светящаяся янтарная бусинка — пустой WS (7x7)
    readonly property var sprAmberDot: [
        "..OOO..",
        ".OGRGO.",
        "OGRLGDO",
        "OGGGGDO",
        "OGGGDDO",
        ".OGDDO.",
        "..OOO.."
    ]

    // Гранёный янтарный ромб — Special WS (9x9)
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

    // Зелёный лист-разделитель с жилкой (11x12)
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

    // Сетка окон 2x2 (12x12)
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

    // Переключатель окон ⇄ (14x13)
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

    function drawPixelIcon(ctx: var, cw: real, ch: real, kind: string, urgent: bool): void {
        ctx.reset();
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
            pal = {
                "I": urgent ? "#fff9ec" : u.pxInk
            };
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
            pal = {
                "O": u.pxOutline,
                "L": u.pxFrameBronze,
                "I": u.pxInk
            };
        } else if (kind === "swap") {
            spr = sprSwapArrows;
            pal = {
                "I": u.pxInk
            };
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
    }

    Connections {
        target: topIsland.barWindow
        function onShownChanged(): void {
            if (!topIsland.barWindow.shown) {
                topIsland.popupHovered = false;
                topIsland.hoveredWsId = -1;
                closePopupTimer.stop();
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

    // Позиционирование полного 72px холста слева (тело таблички на y=10..54, поля для филиграни 14px)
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

    // Зона кликов/hover строго по телу таблички (листья/филигрань не воруют клики)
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

        // Горизонтальное содержимое строго по центру внутренней пергаментной рамки
        Row {
            id: leftRow
            anchors.centerIn: parent
            spacing: 7
            z: 10

            // --- ТРЕК ВОРКСПЕЙСОВ ---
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

                Row {
                    anchors.fill: parent
                    spacing: 0

                    Repeater {
                        model: topIsland.barWindow.maxVisibleWs

                        delegate: Item {
                            id: wsSlot
                            required property int index
                            readonly property int wsId: index + 1
                            readonly property bool isCurrent: topIsland.barWindow.activeWsId === wsId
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

                            // 1. Активный воркспейс — резная золотая плитка с фаской и заклёпкой
                            Item {
                                visible: wsSlot.isCurrent
                                anchors.centerIn: parent
                                width: 22
                                height: 22

                                Rectangle { anchors.fill: parent; color: topIsland.ui.pxOutline }
                                Rectangle {
                                    anchors.fill: parent
                                    anchors.margins: 1
                                    color: topIsland.ui.pxGoldDark
                                    Rectangle { anchors { fill: parent; margins: 1 } color: topIsland.ui.pxGoldBg }
                                    // Верхний и левый золотой блик
                                    Rectangle { x: 1; y: 1; width: parent.width - 3; height: 2; color: topIsland.ui.pxGoldLight }
                                    Rectangle { x: 1; y: 1; width: 2; height: parent.height - 3; color: topIsland.ui.pxGoldLight }
                                    Rectangle { x: 2; y: 1; width: parent.width - 5; height: 1; color: topIsland.ui.pxGoldRim }
                                    // Нижняя и правая тень фаски
                                    Rectangle { x: 2; y: parent.height - 2; width: parent.width - 3; height: 1; color: topIsland.ui.pxGoldShadow }
                                    Rectangle { x: parent.width - 2; y: 2; width: 1; height: parent.height - 3; color: topIsland.ui.pxGoldShadow }
                                }
                                Text {
                                    anchors.centerIn: parent
                                    text: String(wsSlot.wsId)
                                    textFormat: Text.PlainText
                                    renderType: Text.QtRendering
                                    font.family: topIsland.ui.uiFontMono
                                    font.pixelSize: topIsland.ui.fs12
                                    font.bold: true
                                    color: topIsland.ui.pxOutline
                                }
                            }

                            // 2. Срочный (urgent) воркспейс — круглый сургучно-оранжевый медальон
                            Rectangle {
                                visible: !wsSlot.isCurrent && wsSlot.isUrgent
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

                            // 3. Подсветка при наведении на неактивный слот
                            Rectangle {
                                visible: !wsSlot.isCurrent && !wsSlot.isUrgent && wsSlot.isHovered
                                anchors.centerIn: parent
                                width: 21
                                height: 21
                                color: Qt.alpha(topIsland.ui.pxGoldBg, 0.25)
                                border.width: 1
                                border.color: topIsland.ui.pxBorderGold
                            }

                            // 4. Кастомный 1px пиксель-арт спрайт (глобус, >_, </>, камень, янтарная точка...)
                            Canvas {
                                id: wsIconCanvas
                                visible: !wsSlot.isCurrent && wsSlot.spriteKind !== ""
                                anchors.centerIn: parent
                                width: 18
                                height: 16
                                renderStrategy: Canvas.Cooperative

                                readonly property string curKind: wsSlot.spriteKind
                                readonly property bool curUrgent: wsSlot.isUrgent
                                readonly property bool darkFlag: topIsland.ui.isDark

                                onCurKindChanged: if (visible) requestPaint()
                                onCurUrgentChanged: if (visible) requestPaint()
                                onDarkFlagChanged: if (visible) requestPaint()
                                onVisibleChanged: if (visible) requestPaint()
                                Component.onCompleted: if (visible) requestPaint()

                                onPaint: topIsland.drawPixelIcon(getContext("2d"), width, height, curKind, curUrgent)
                            }

                            // 5. Fallback на Nerd Font для редких приложений без спец. спрайта
                            Text {
                                anchors.centerIn: parent
                                visible: !wsSlot.isCurrent && wsSlot.spriteKind === "" && wsSlot.appGlyph !== ""
                                text: wsSlot.appGlyph
                                textFormat: Text.PlainText
                                renderType: Text.QtRendering
                                font.family: topIsland.ui.uiFontMono
                                font.pixelSize: topIsland.ui.fs12
                                font.bold: true
                                color: wsSlot.isUrgent ? "#fff9ec" : topIsland.ui.pxInk
                            }

                            // 6. Индикатор нескольких окон на слоте (крошечная золотая насечка снизу)
                            Rectangle {
                                visible: !wsSlot.isCurrent && wsSlot.winCount > 1
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.bottom: parent.bottom
                                width: Math.min(12, 4 + (wsSlot.winCount - 1) * 3)
                                height: 2
                                color: wsSlot.isUrgent ? topIsland.ui.pxGoldRim : topIsland.ui.pxBorderGold
                                border.width: 0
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
    // ЖИВОЕ ПРЕВЬЮ ОКОН (ОРНАМЕНТАЛЬНЫЙ ПЕРГАМЕНТНЫЙ ПОПАП)
    // =========================================================================
    PopupWindow {
        id: wsPreviewPopup
        anchor.window: topIsland.barWindow
        anchor.rect.x: Math.max(8, topIsland.x + 24 + (Math.max(1, topIsland.hoveredWsId) - 1) * topIsland.slotStep - 16)
        anchor.rect.y: topIsland.y + topIsland.barWindow.plaqueBodyY + topIsland.barWindow.plaqueBodyH + 8

        implicitWidth: popupLoader.active ? popupLoader.implicitWidth : 234
        implicitHeight: popupLoader.active ? popupLoader.implicitHeight : 64
        visible: topIsland.hoveredWsId > 0 && topIsland.barWindow.shown
        color: "transparent"

        Loader {
            id: popupLoader
            active: wsPreviewPopup.visible
            sourceComponent: Component {
                Rectangle {
                    id: popupWrap
                    readonly property int winCount: topIsland.hoveredWindows.length
                    readonly property int cols: Math.max(1, Math.min(2, winCount))
                    readonly property bool isActiveWs: topIsland.hoveredWsId === topIsland.barWindow.activeWsId

                    implicitWidth: winCount > 0 ? (cols * 172 + (cols - 1) * 6 + 24) : 232
                    implicitHeight: popupCol.implicitHeight + 24
                    width: implicitWidth
                    height: implicitHeight
                    color: topIsland.ui.pxParchment
                    border.width: 2
                    border.color: topIsland.ui.pxOutline

                    // Внутренняя двойная золотая/деревянная фаска с уголками-листьями
                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 2
                        color: "transparent"
                        border.width: 2
                        border.color: topIsland.ui.pxBorderOuter

                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: 2
                            color: "transparent"
                            border.width: 1
                            border.color: topIsland.ui.pxBorderGold
                        }
                    }

                    // Крошечные пиксельные заклёпки по 4 углам
                    Canvas {
                        anchors.fill: parent
                        renderStrategy: Canvas.Cooperative
                        Component.onCompleted: requestPaint()
                        onWidthChanged: requestPaint()
                        onHeightChanged: requestPaint()
                        onPaint: {
                            const ctx = getContext("2d");
                            ctx.reset();
                            ctx.imageSmoothingEnabled = false;
                            const u = topIsland.ui;
                            const pts = [
                                [5, 5], [width - 7, 5],
                                [5, height - 7], [width - 7, height - 7]
                            ];
                            for (let i = 0; i < pts.length; i++) {
                                ctx.fillStyle = u.pxGoldShadow;
                                ctx.fillRect(pts[i][0], pts[i][1], 2, 2);
                                ctx.fillStyle = u.pxGoldRim;
                                ctx.fillRect(pts[i][0], pts[i][1], 1, 1);
                            }
                            u.drawSmallLeaf(ctx, 2, -1, "green", false, false);
                            u.drawSmallLeaf(ctx, width - 11, -1, "orange", true, false);
                        }
                    }

                    HoverHandler {
                        onHoveredChanged: {
                            topIsland.popupHovered = hovered;
                            if (hovered) closePopupTimer.stop();
                            else closePopupTimer.restart();
                        }
                    }

                    ColumnLayout {
                        id: popupCol
                        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12 }
                        spacing: 7

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            Rectangle {
                                Layout.preferredHeight: 20
                                Layout.preferredWidth: wsBadgeTxt.implicitWidth + 10
                                color: popupWrap.isActiveWs ? topIsland.ui.pxGoldBg : topIsland.ui.pxParchmentShade
                                border.width: 1
                                border.color: topIsland.ui.pxOutline

                                Text {
                                    id: wsBadgeTxt
                                    anchors.centerIn: parent
                                    text: "WS 0" + Math.max(1, topIsland.hoveredWsId)
                                    textFormat: Text.PlainText
                                    renderType: Text.QtRendering
                                    font.family: topIsland.ui.uiFontMono
                                    font.pixelSize: topIsland.ui.fs9
                                    font.bold: true
                                    color: topIsland.ui.pxOutline
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                text: popupWrap.winCount > 0 ? (popupWrap.winCount + " WIN") : "EMPTY"
                                textFormat: Text.PlainText
                                renderType: Text.QtRendering
                                font.family: topIsland.ui.uiFontMono
                                font.pixelSize: topIsland.ui.fs8
                                font.bold: true
                                color: topIsland.ui.pxInkDim
                            }

                            Rectangle {
                                Layout.preferredHeight: 20
                                Layout.preferredWidth: copyListTxt.implicitWidth + 10
                                color: copyListMouse.containsMouse ? topIsland.ui.pxGoldBg : topIsland.ui.pxParchmentShade
                                border.width: 1
                                border.color: copyListMouse.containsMouse ? topIsland.ui.pxOutline : topIsland.ui.pxBorderOuter

                                Text {
                                    id: copyListTxt
                                    anchors.centerIn: parent
                                    text: "COPY"
                                    textFormat: Text.PlainText
                                    renderType: Text.QtRendering
                                    font.family: topIsland.ui.uiFontMono
                                    font.pixelSize: topIsland.ui.fs8
                                    font.bold: true
                                    color: topIsland.ui.pxInk
                                }

                                MouseArea {
                                    id: copyListMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: topIsland.barWindow.copyWorkspaceList(topIsland.hoveredWsId, topIsland.hoveredWindows)
                                }
                            }

                            Rectangle {
                                Layout.preferredHeight: 20
                                Layout.preferredWidth: goWsTxt.implicitWidth + 10
                                color: goWsMouse.containsMouse ? topIsland.ui.pxGoldBg : topIsland.ui.pxParchmentShade
                                border.width: 1
                                border.color: goWsMouse.containsMouse ? topIsland.ui.pxOutline : topIsland.ui.pxBorderOuter

                                Text {
                                    id: goWsTxt
                                    anchors.centerIn: parent
                                    text: "OPEN ↗"
                                    textFormat: Text.PlainText
                                    renderType: Text.QtRendering
                                    font.family: topIsland.ui.uiFontMono
                                    font.pixelSize: topIsland.ui.fs8
                                    font.bold: true
                                    color: topIsland.ui.pxInk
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
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 1
                            color: topIsland.ui.pxBorderGold
                        }

                        Grid {
                            Layout.fillWidth: true
                            columns: 2
                            spacing: 6
                            visible: popupWrap.winCount > 0

                            Repeater {
                                model: topIsland.hoveredWindows

                                delegate: Rectangle {
                                    id: winThumbCard
                                    required property var modelData
                                    readonly property bool isHot: modelData.isFocused || thumbMouse.containsMouse

                                    width: 172
                                    height: 118
                                    color: topIsland.ui.pxParchmentShade
                                    border.width: 2
                                    border.color: isHot ? topIsland.ui.pxOrangeBadge : topIsland.ui.pxBorderOuter

                                    Item {
                                        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 2 }
                                        height: 88
                                        clip: true

                                        Text {
                                            anchors.centerIn: parent
                                            visible: !liveView.hasContent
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
                                            constraintSize: Qt.size(168, 88)
                                            visible: hasContent
                                        }
                                    }

                                    Rectangle {
                                        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 2 }
                                        height: 24
                                        color: thumbMouse.containsMouse ? topIsland.ui.pxGoldBg : topIsland.ui.pxParchment

                                        RowLayout {
                                            anchors { fill: parent; leftMargin: 6; rightMargin: 6 }
                                            spacing: 5

                                            Text {
                                                text: winThumbCard.modelData.glyph
                                                textFormat: Text.PlainText
                                                renderType: Text.QtRendering
                                                font.family: topIsland.ui.uiFontMono
                                                font.pixelSize: 10
                                                color: topIsland.ui.pxInk
                                            }

                                            Text {
                                                Layout.fillWidth: true
                                                text: winThumbCard.modelData.title
                                                textFormat: Text.PlainText
                                                renderType: Text.QtRendering
                                                font.family: topIsland.ui.uiFontDisplay
                                                font.pixelSize: topIsland.ui.fs9
                                                font.bold: winThumbCard.isHot
                                                color: topIsland.ui.pxInk
                                                elide: Text.ElideRight
                                            }
                                        }
                                    }

                                    MouseArea {
                                        id: thumbMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                                        z: 6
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
            }
        }
    }
}