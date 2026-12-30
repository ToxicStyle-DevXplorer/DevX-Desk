pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtMultimedia
import "../../../../components/Shared"

Item {
    id: view

    required property var wall

    // Интерфейс, который вызывает WallpaperPicker.qml
    readonly property bool searchFocused: headerInst.searchInput.activeFocus
    property bool grimoireOpen: false
    property real astrolabeAngle: 0.0
    readonly property string pixelFont: wall.fontPixel || "monospace"

    // Палитра 16-bit Pixel Grimoire
    readonly property color cObsidian: wall.cObsidian
    readonly property color cBgDeep: wall.cPixelBgDeep
    readonly property color cPanel: wall.cPixelPanel
    readonly property color cSlate: wall.cPixelSlate
    readonly property color cGold: wall.cGold
    readonly property color cGoldBright: wall.cGoldBright
    readonly property color cGoldSpec: wall.cGoldSpec
    readonly property color cGoldDim: wall.cBronzeDark
    readonly property color cBevelHi: wall.cPixelBevelHi
    readonly property color cBevelLo: wall.cPixelBevelLo
    readonly property color cBurgundy: wall.cBurgundy
    readonly property color cBurgundyDeep: wall.cBurgundyDeep
    readonly property color cWaxCrimson: wall.cWaxCrimson
    readonly property color cIvory: wall.cIvory
    readonly property color cInk: "#23170b"

    readonly property real uiScale: Math.max(0.66, Math.min(1.0, Math.min(width / 1920, height / 1080)))
    readonly property int px: Math.max(2, Math.round(2 * uiScale))
    readonly property bool animOk: !wall.perfMode && !wall.reduceMotion && wall.durMul > 0

    // Состояние фонового кроссфейда (при листании) и закрывающих FX (Case Reveal -> 128-bit Wall Shatter)
    property string displayedBgSrc: ""
    property string outgoingBgSrc: ""
    property real bgProgress: 1.0
    property bool shatterActive: false
    property int shatterGen: 0
    property string shatterWallSrc: ""
    property bool revealActive: false
    property bool revealCardActive: false
    property var revealItem: null
    property int revealIndex: 0
    property string revealPos: "0.50,0.50"
    property bool revealLightPeak: false

    readonly property var activeItem: wall.activeItem
    readonly property string targetBgSrc: {
        if (!activeItem || activeItem.broken) return "";
        if (activeItem._fullUrl && activeItem._fullUrl !== "") return activeItem._fullUrl;
        const raw = (activeItem.isVideo && activeItem.thumbPath) ? activeItem.thumbPath : (activeItem.path || activeItem.thumbPath || "");
        return raw !== "" ? wall.toFileUrl(raw) : "";
    }

    function toRoman(num: int): string {
        if (num <= 0) return "0";
        if (num > 39) return String(num);
        const map = [[10, "X"], [9, "IX"], [5, "V"], [4, "IV"], [1, "I"]];
        let n = num;
        let out = "";
        for (let i = 0; i < map.length; i++) {
            while (n >= map[i][0]) {
                out += map[i][1];
                n -= map[i][0];
            }
        }
        return out;
    }

    function resolveCurrentWallSrc(): string {
        const curPath = view.wall.currentSystemWall || "";
        if (curPath !== "") {
            const list = view.wall.allWallpapers || [];
            for (let i = 0; i < list.length; i++) {
                const it = list[i];
                if (it && it.path === curPath && !it.broken) {
                    if (it._fullUrl && it._fullUrl !== "") return it._fullUrl;
                    const raw = (it.isVideo && it.thumbPath) ? it.thumbPath : (it.path || it.thumbPath || "");
                    if (raw !== "") return view.wall.toFileUrl(raw);
                }
            }
        }
        return displayedBgSrc !== "" ? displayedBgSrc : targetBgSrc;
    }

    function syncBgSource(immediate: bool): void {
        if (immediate || displayedBgSrc === "" || displayedBgSrc === targetBgSrc) {
            bgFadeAnim.stop();
            displayedBgSrc = targetBgSrc;
            outgoingBgSrc = "";
            bgProgress = 1.0;
            return;
        }
        outgoingBgSrc = displayedBgSrc;
        displayedBgSrc = targetBgSrc;
        if (!animOk || revealActive) {
            bgFadeAnim.stop();
            outgoingBgSrc = "";
            bgProgress = 1.0;
        } else {
            bgFadeAnim.restart();
        }
    }

    function focusSearch(): void {
        wall.searchOpen = true;
        Qt.callLater(function() { headerInst.searchInput.forceActiveFocus(); });
    }

    function stepDeck(delta: int): void {
        fanInst.stepBy(delta);
    }

    function triggerDrop(pos: string): void {
        if (!activeItem || revealActive) return;
        const chosen = activeItem;
        const nPos = pos || "0.50,0.50";
        if (!animOk) {
            wall.applyWallpaper(chosen, nPos, false);
            return;
        }
        bgFadeAnim.stop();
        shatterActive = false;
        shatterWallSrc = resolveCurrentWallSrc();
        revealItem = chosen;
        revealIndex = Math.max(0, wall.currentIndex);
        revealPos = nPos;
        revealLightPeak = false;
        revealCardActive = true;
        revealActive = true;
    }

    function finishRevealNow(): void {
        const it = revealLoader.item;
        if (it && typeof it["skipToEnd"] === "function") {
            it["skipToEnd"]();
        } else if (revealActive && revealItem) {
            view.wall.applyWallpaper(revealItem, revealPos, true);
        }
        shatterActive = false;
        shatterWallSrc = "";
        revealCardActive = false;
        revealActive = false;
        revealLightPeak = false;
        revealItem = null;
        view.wall.closePicker();
    }

    Component.onCompleted: syncBgSource(true)

    Component.onDestruction: {
        bgFadeAnim.stop();
        shatterActive = false;
        shatterWallSrc = "";
        revealCardActive = false;
        revealActive = false;
        revealLightPeak = false;
        revealItem = null;
    }

    Connections {
        target: view.wall
        function onVisibleChanged(): void {
            if (!view.wall.visible) {
                view.shatterActive = false;
                view.shatterWallSrc = "";
                view.outgoingBgSrc = "";
                view.revealCardActive = false;
                view.revealActive = false;
                view.revealLightPeak = false;
                view.revealItem = null;
            }
        }
    }

    onTargetBgSrcChanged: syncBgSource(wall.isRestoringWallIndex)
    onGrimoireOpenChanged: grimoireIconCanvas.requestPaint()

    NumberAnimation {
        id: bgFadeAnim
        target: view
        property: "bgProgress"
        from: 0.0
        to: 1.0
        duration: view.wall.dur(220)
        easing.type: Easing.OutCubic
        onFinished: view.outgoingBgSrc = ""
    }

    // =========================================================================
    // 1. ПОЛНОЭКРАННЫЙ ФОН ОБОЕВ В ВЫСОКОМ РАЗРЕШЕНИИ (100% VIEWPORT)
    // =========================================================================
    Rectangle {
        anchors.fill: parent
        color: view.cObsidian
        opacity: view.revealLightPeak ? 0.0 : 1.0

        Image {
            anchors.fill: parent
            visible: view.bgProgress < 1.0 && view.outgoingBgSrc !== ""
            source: view.outgoingBgSrc
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: true
            smooth: true
            mipmap: true
            sourceSize: Qt.size(view.wall.bgSourceWidth, view.wall.bgSourceHeight)
            opacity: 1.0 - view.bgProgress
        }

        Image {
            anchors.fill: parent
            source: view.displayedBgSrc
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: true
            smooth: true
            mipmap: true
            sourceSize: Qt.size(view.wall.bgSourceWidth, view.wall.bgSourceHeight)
            opacity: view.bgProgress
            scale: 1.0
        }

        // Нативный HD live-предпросмотр для видео-обоев (выгружается при закрытии пикера)
        Loader {
            id: liveVideoLoader
            anchors.fill: parent
            active: view.wall.visible && !view.revealLightPeak && Boolean(view.activeItem && view.activeItem.isVideo && !view.activeItem.broken && !view.wall.perfMode)
            sourceComponent: Component {
                Item {
                    id: liveVidHost
                    anchors.fill: parent
                    property bool sourceReady: false

                    Component.onDestruction: livePreviewPlayer.stop()

                    MediaPlayer {
                        id: livePreviewPlayer
                        source: (view.activeItem && view.activeItem.isVideo) ? view.wall.toFileUrl(view.activeItem.path) : ""
                        loops: MediaPlayer.Infinite
                        autoPlay: true
                        videoOutput: liveVideoOut
                        onSourceChanged: {
                            liveVidHost.sourceReady = false;
                            if (source.toString() !== "") play();
                        }
                        onMediaStatusChanged: {
                            if (mediaStatus === MediaPlayer.BufferedMedia || mediaStatus === MediaPlayer.BufferingMedia) {
                                liveVidHost.sourceReady = true;
                            }
                        }
                    }

                    VideoOutput {
                        id: liveVideoOut
                        anchors.fill: parent
                        fillMode: VideoOutput.PreserveAspectCrop
                        visible: liveVidHost.sourceReady && livePreviewPlayer.playbackState === MediaPlayer.PlayingState
                        opacity: view.bgProgress
                    }
                }
            }
        }

        Loader {
            anchors.fill: parent
            active: view.wall.visible && !view.revealLightPeak && !view.wall.peekMode && Boolean(view.activeItem && view.activeItem.isAnimated && !view.activeItem.broken)
            sourceComponent: Component {
                AnimatedImage {
                    source: (view.activeItem && view.activeItem.isAnimated) ? view.wall.toFileUrl(view.activeItem.path) : ""
                    fillMode: Image.PreserveAspectCrop
                    playing: view.wall.visible && !view.wall.peekMode
                    asynchronous: true
                    smooth: true
                    opacity: view.bgProgress
                }
            }
        }

        // 128-bit Pixel Wall Shatter вынесен на верхний уровень (z: 80) — срабатывает ПОСЛЕ выбора обоев
    }

    // =========================================================================
    // 2. СЛОЙ ПИКСЕЛЬНОГО ОФОРМЛЕНИЯ (СКРЫВАЕТСЯ ПРИ УДЕРЖАНИИ SPACE ИЛИ REVEAL)
    // =========================================================================
    Item {
        id: chromeLayer
        anchors.fill: parent
        opacity: (view.wall.peekMode || view.revealActive) ? 0.0 : 1.0

        Behavior on opacity {
            enabled: view.animOk
            NumberAnimation { duration: view.wall.dur(140) }
        }

        // Периметровая рамка, угловые пиксель-орнаменты, созвездия и астролябия
        WallpaperTarotOrnaments_UI {
            anchors.fill: parent
            obsidianColor: view.cObsidian
            goldColor: view.cGold
            goldDimColor: view.cGoldDim
            burgundyColor: view.cBurgundy
            uiScale: view.uiScale
            astrolabeAngle: view.astrolabeAngle
            animateWheel: view.animOk
            perfMode: view.wall.perfMode
            vignetteStrength: view.wall.peekMode ? 0.0 : 1.0
        }

        // Клик по пустому пространству закрывает Grimoire или сам пикер
        MouseArea {
            anchors.fill: parent
            hoverEnabled: false
            onClicked: {
                if (view.grimoireOpen) view.grimoireOpen = false;
                else view.wall.closePicker();
            }
        }

        // Верхний пиксельный баннер-заголовок + фильтры ALL / STATIC / LIVE
        WallpaperTarotHeader_UI {
            id: headerInst
            wall: view.wall
            serifFont: view.pixelFont
            uiScale: view.uiScale
            anchors.top: parent.top
            anchors.topMargin: Math.round(22 * view.uiScale)
            anchors.horizontalCenter: parent.horizontalCenter
        }

        // Веер из 7 пиксельных Таро-карт (нижний центр)
        WallpaperTarotFan_UX {
            id: fanInst
            wall: view.wall
            serifFont: view.pixelFont
            uiScale: view.uiScale
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: Math.round(480 * view.uiScale)
            onApplyRequested: (item, normPos) => view.triggerDrop(normPos)
            onStepped: (delta) => { view.astrolabeAngle += delta * 15.0; }
        }

        // =====================================================================
        // НИЖНИЙ ЛЕВЫЙ УГОЛ: 16-BIT ПОЛУМЕСЯЦ, КВАДРАТНЫЙ GRIMOIRE И СТАТУС
        // =====================================================================
        Item {
            id: leftCornerCluster
            anchors.left: parent.left
            anchors.bottom: parent.bottom
            anchors.leftMargin: Math.round(34 * view.uiScale)
            anchors.bottomMargin: Math.round(32 * view.uiScale)
            width: Math.round(360 * view.uiScale)
            height: Math.round(98 * view.uiScale)

            // 16-bit пиксельный полумесяц и звёздный узор над кнопкой
            Canvas {
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.leftMargin: Math.round(8 * view.uiScale)
                width: Math.round(124 * view.uiScale)
                height: Math.round(40 * view.uiScale)
                renderStrategy: Canvas.Cooperative
                Component.onCompleted: requestPaint()
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()

                onPaint: {
                    if (width <= 0 || height <= 0) return;
                    const ctx = getContext("2d");
                    ctx.imageSmoothingEnabled = false;
                    ctx.clearRect(0, 0, width, height);

                    const p = view.px;
                    function dot(gx, gy, col) {
                        ctx.fillStyle = col;
                        ctx.fillRect(gx * p, gy * p, p, p);
                    }

                    // Пиксельный полумесяц (8x9 спрайт)
                    const moonRows = [
                        "..###...",
                        ".##.....",
                        "##......",
                        "##......",
                        "##......",
                        "##......",
                        ".##.....",
                        "..###..."
                    ];
                    for (let r = 0; r < moonRows.length; r++) {
                        for (let c = 0; c < moonRows[r].length; c++) {
                            if (moonRows[r][c] === "#") {
                                dot(2 + c, 4 + r, (r < 3 || c === 2) ? "#f6df8f" : "#d4af37");
                            }
                        }
                    }

                    // Маленькая 4-лучевая пиксель-звезда
                    dot(13, 4, "#f5ebd6");
                    dot(13, 3, "#d4af37"); dot(13, 5, "#d4af37");
                    dot(12, 4, "#d4af37"); dot(14, 4, "#d4af37");

                    // Пиксельная пунктирная линия созвездия
                    const nodes = [[18, 10], [26, 5], [35, 12], [44, 7]];
                    ctx.fillStyle = "rgba(212, 175, 55, 0.45)";
                    for (let i = 0; i < nodes.length - 1; i++) {
                        const x0 = nodes[i][0];
                        const y0 = nodes[i][1];
                        const x1 = nodes[i + 1][0];
                        const y1 = nodes[i + 1][1];
                        const steps = Math.max(Math.abs(x1 - x0), Math.abs(y1 - y0));
                        for (let t = 1; t < steps; t += 2) {
                            const gx = Math.round(x0 + (x1 - x0) * (t / steps));
                            const gy = Math.round(y0 + (y1 - y0) * (t / steps));
                            ctx.fillRect(gx * p, gy * p, p, p);
                        }
                    }
                    for (let i = 0; i < nodes.length; i++) {
                        dot(nodes[i][0], nodes[i][1], "#f5ebd6");
                    }
                }
            }

            Row {
                anchors.left: parent.left
                anchors.bottom: parent.bottom
                spacing: Math.round(12 * view.uiScale)

                // Квадратная 16-bit пиксельная плитка Grimoire (вместо круглой монеты)
                Item {
                    id: grimoireBtn
                    width: view.px * 22
                    height: width

                    // Жёсткая пиксельная тень
                    Rectangle {
                        x: view.px
                        y: view.px
                        width: parent.width
                        height: parent.height
                        color: view.cBgDeep
                    }

                    // Корпус плитки с пиксельной фаской
                    Rectangle {
                        anchors.fill: parent
                        color: view.grimoireOpen
                               ? view.cBurgundy
                               : (gMa.containsMouse ? view.cSlate : view.cPanel)
                        border.width: view.px
                        border.color: (view.grimoireOpen || gMa.containsMouse) ? view.cGoldBright : view.cGold

                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: view.px
                            color: "transparent"
                            border.width: view.px
                            border.color: view.cObsidian
                        }
                    }

                    Canvas {
                        id: grimoireIconCanvas
                        anchors.fill: parent
                        renderStrategy: Canvas.Cooperative
                        Component.onCompleted: requestPaint()
                        onWidthChanged: requestPaint()
                        onHeightChanged: requestPaint()

                        onPaint: {
                            if (width <= 0 || height <= 0) return;
                            const ctx = getContext("2d");
                            ctx.imageSmoothingEnabled = false;
                            ctx.clearRect(0, 0, width, height);

                            const p = view.px;
                            const ox = 5;
                            const oy = 5;
                            const mainCol = (view.grimoireOpen || gMa.containsMouse) ? "#f6df8f" : "#d4af37";
                            const gemCol = view.grimoireOpen ? "#ff4d6d" : "#7d1c2e";

                            // 12x12 пиксельный символ гримуара / рунической звезды
                            const sprite = [
                                ".....##.....",
                                ".....##.....",
                                "..#..##..#..",
                                "...#.OO.#...",
                                "....OOOO....",
                                "####OXXO####",
                                "####OXXO####",
                                "....OOOO....",
                                "...#.OO.#...",
                                "..#..##..#..",
                                ".....##.....",
                                ".....##....."
                            ];

                            for (let r = 0; r < sprite.length; r++) {
                                for (let c = 0; c < sprite[r].length; c++) {
                                    const ch = sprite[r][c];
                                    if (ch === ".") continue;
                                    ctx.fillStyle = (ch === "X") ? gemCol : (ch === "O" ? "#f5ebd6" : mainCol);
                                    ctx.fillRect((ox + c) * p, (oy + r) * p, p, p);
                                }
                            }
                        }
                    }

                    MouseArea {
                        id: gMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onContainsMouseChanged: grimoireIconCanvas.requestPaint()
                        onClicked: {
                            view.grimoireOpen = !view.grimoireOpen;
                            view.wall.keyScope.forceActiveFocus();
                        }
                    }
                }

                // Пиксельная статусная табличка
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(Math.round(290 * view.uiScale), Math.max(Math.round(190 * view.uiScale), statusCol.implicitWidth + view.px * 10))
                    height: statusCol.implicitHeight + view.px * 6
                    color: Qt.alpha(view.cPanel, 0.90)
                    border.width: view.px
                    border.color: view.cGoldDim

                    // 4 угловых золотых пикселя
                    Rectangle { x: 0; y: 0; width: view.px; height: view.px; color: view.cGoldBright }
                    Rectangle { x: parent.width - view.px; y: 0; width: view.px; height: view.px; color: view.cGoldBright }
                    Rectangle { x: 0; y: parent.height - view.px; width: view.px; height: view.px; color: view.cGoldBright }
                    Rectangle { x: parent.width - view.px; y: parent.height - view.px; width: view.px; height: view.px; color: view.cGoldBright }

                    Column {
                        id: statusCol
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.leftMargin: view.px * 5
                        anchors.rightMargin: view.px * 5
                        spacing: Math.round(3 * view.uiScale)

                        Text {
                            width: parent.width
                            text: {
                                const tot = view.wall.wallpapers ? view.wall.wallpapers.length : 0;
                                const flt = view.wall.mediaFilter !== "all" ? (" [" + view.wall.mediaFilter.toUpperCase() + "]") : "";
                                const ws = view.wall.targetWorkspace > 0 ? (" WS0" + view.wall.targetWorkspace) : "";
                                return view.toRoman(tot) + " CARDS" + flt + ws + "  [G]";
                            }
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: view.pixelFont
                            font.pixelSize: Math.max(9, Math.round(10 * view.uiScale))
                            font.bold: true
                            font.letterSpacing: 1.0
                            color: view.cGoldBright
                            elide: Text.ElideRight
                        }

                        Text {
                            width: parent.width
                            text: "ACTIVE: " + headerInst.activeTitle
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: view.pixelFont
                            font.pixelSize: Math.max(9, Math.round(10 * view.uiScale))
                            font.letterSpacing: 0.8
                            color: view.cIvory
                            elide: Text.ElideRight
                        }
                    }
                }
            }
        }

        // =====================================================================
        // ВЫДВИЖНОЕ 16-BIT GRIMOIRE-ОКНО (Matugen, схема, переход, WS, FIT, COPY, DEL)
        // =====================================================================
        Item {
            id: grimoirePanelWrap
            visible: view.grimoireOpen
            anchors.left: leftCornerCluster.left
            anchors.bottom: leftCornerCluster.top
            anchors.bottomMargin: Math.round(12 * view.uiScale)
            width: Math.round(356 * view.uiScale)
            height: grimCol.implicitHeight + Math.round(28 * view.uiScale)

            // Жёсткая пиксельная тень окна
            Rectangle {
                x: view.px * 2
                y: view.px * 2
                width: parent.width
                height: parent.height
                color: view.cBgDeep
            }

            Rectangle {
                id: grimoirePanel
                anchors.fill: parent
                color: Qt.alpha(view.cPanel, 0.97)
                border.width: view.px
                border.color: view.cGold

                // Внутренняя двойная пиксельная обводка
                Rectangle {
                    anchors.fill: parent
                    anchors.margins: view.px * 2
                    color: "transparent"
                    border.width: view.px
                    border.color: view.cGoldDim
                }

                // 4 угловые пиксель-заклёпки
                Rectangle { x: view.px; y: view.px; width: view.px * 2; height: view.px * 2; color: view.cGoldBright }
                Rectangle { x: parent.width - view.px * 3; y: view.px; width: view.px * 2; height: view.px * 2; color: view.cGoldBright }
                Rectangle { x: view.px; y: parent.height - view.px * 3; width: view.px * 2; height: view.px * 2; color: view.cGoldBright }
                Rectangle { x: parent.width - view.px * 3; y: parent.height - view.px * 3; width: view.px * 2; height: view.px * 2; color: view.cGoldBright }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: false
                }

                ColumnLayout {
                    id: grimCol
                    anchors.fill: parent
                    anchors.margins: Math.round(14 * view.uiScale)
                    spacing: Math.round(10 * view.uiScale)

                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            Layout.fillWidth: true
                            text: ":: ALCHEMY & CONTROLS"
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: view.pixelFont
                            font.pixelSize: Math.max(9, Math.round(11 * view.uiScale))
                            font.bold: true
                            font.letterSpacing: 1.2
                            color: view.cGoldBright
                        }
                        StyleTriggerBtn_UI {
                            Layout.alignment: Qt.AlignVCenter
                            moduleId: "devx-wallpaper-picker"
                            moduleTitle: "Wallpapers"
                            btnSize: Math.round(24 * view.uiScale)
                        }
                    }

                    // Пиксельный разделитель
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: view.px
                        color: view.cGoldDim
                    }

                    // Квадратные пиксель-свотчи палитры Matugen
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Math.round(8 * view.uiScale)

                        Rectangle {
                            height: Math.round(24 * view.uiScale)
                            width: autoTxt.implicitWidth + Math.round(14 * view.uiScale)
                            color: view.wall.selectedAccentHex === "" ? view.cBurgundy : view.cObsidian
                            border.width: view.px
                            border.color: view.wall.selectedAccentHex === "" ? view.cGoldBright : view.cGoldDim

                            Text {
                                id: autoTxt
                                anchors.centerIn: parent
                                text: "AUTO"
                                textFormat: Text.PlainText
                                renderType: Text.QtRendering
                                font.family: view.pixelFont
                                font.pixelSize: Math.max(8, Math.round(9 * view.uiScale))
                                font.bold: true
                                color: view.cIvory
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: view.wall.applySystemPalette("")
                            }
                        }

                        Row {
                            spacing: Math.round(6 * view.uiScale)
                            Repeater {
                                model: 6
                                delegate: Rectangle {
                                    id: swDot
                                    required property int index
                                    readonly property bool hasCol: index < view.wall.activePalette.length
                                    readonly property string hexStr: hasCol ? String(view.wall.activePalette[index]) : "#000000"
                                    readonly property bool isChosen: hasCol && view.wall.selectedAccentHex === hexStr

                                    visible: hasCol
                                    width: Math.round(20 * view.uiScale)
                                    height: width
                                    color: hexStr
                                    border.width: view.px
                                    border.color: isChosen ? view.cGoldBright : view.cObsidian

                                    Rectangle {
                                        visible: swDot.isChosen
                                        anchors.centerIn: parent
                                        width: view.px * 2
                                        height: view.px * 2
                                        color: "#ffffff"
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: view.wall.applySystemPalette(swDot.isChosen ? "" : swDot.hexStr)
                                    }
                                }
                            }
                        }

                        Item { Layout.fillWidth: true }
                    }

                    // Схема / Режим / Переход / Воркспейс
                    GridLayout {
                        Layout.fillWidth: true
                        columns: 2
                        columnSpacing: Math.round(8 * view.uiScale)
                        rowSpacing: Math.round(8 * view.uiScale)

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: Math.round(28 * view.uiScale)
                            color: schBtnMa.containsMouse ? view.cSlate : view.cBurgundyDeep
                            border.width: view.px
                            border.color: schBtnMa.containsMouse ? view.cGoldBright : view.cGold
                            Text {
                                anchors.centerIn: parent
                                text: view.wall.matugenSchemes[view.wall.effectiveSchemeIndex].label
                                textFormat: Text.PlainText
                                renderType: Text.QtRendering
                                font.family: view.pixelFont
                                font.pixelSize: Math.max(8, Math.round(9 * view.uiScale))
                                font.bold: true
                                color: view.cIvory
                            }
                            MouseArea {
                                id: schBtnMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    view.wall.userOverrodeScheme = true;
                                    view.wall.schemeIndex = (view.wall.effectiveSchemeIndex + 1) % view.wall.matugenSchemes.length;
                                    if (view.wall.activeItem) view.wall.applySystemPalette(view.wall.selectedAccentHex);
                                }
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: Math.round(28 * view.uiScale)
                            color: view.wall.matugenMode === "light" ? view.cGoldDim : (modeBtnMa.containsMouse ? view.cSlate : view.cObsidian)
                            border.width: view.px
                            border.color: modeBtnMa.containsMouse ? view.cGoldBright : view.cGold
                            Text {
                                anchors.centerIn: parent
                                text: view.wall.matugenMode === "dark" ? "MODE: DARK" : "MODE: LIGHT"
                                textFormat: Text.PlainText
                                renderType: Text.QtRendering
                                font.family: view.pixelFont
                                font.pixelSize: Math.max(8, Math.round(9 * view.uiScale))
                                font.bold: true
                                color: view.cIvory
                            }
                            MouseArea {
                                id: modeBtnMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    view.wall.matugenMode = (view.wall.matugenMode === "dark") ? "light" : "dark";
                                    if (view.wall.activeItem) view.wall.applySystemPalette(view.wall.selectedAccentHex);
                                }
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: Math.round(28 * view.uiScale)
                            color: fxBtnMa.containsMouse ? view.cSlate : view.cObsidian
                            border.width: view.px
                            border.color: fxBtnMa.containsMouse ? view.cGoldBright : view.cGoldDim
                            Text {
                                anchors.centerIn: parent
                                text: "FX: " + view.wall.currentTransition.toUpperCase()
                                textFormat: Text.PlainText
                                renderType: Text.QtRendering
                                font.family: view.pixelFont
                                font.pixelSize: Math.max(8, Math.round(9 * view.uiScale))
                                font.bold: true
                                color: view.cGoldBright
                            }
                            MouseArea {
                                id: fxBtnMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: view.wall.transitionIndex = (view.wall.transitionIndex + 1) % view.wall.transitionEffects.length
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: Math.round(28 * view.uiScale)
                            color: view.wall.targetWorkspace > 0 ? view.cBurgundy : (wsBtnMa.containsMouse ? view.cSlate : view.cObsidian)
                            border.width: view.px
                            border.color: (view.wall.targetWorkspace > 0 || wsBtnMa.containsMouse) ? view.cGoldBright : view.cGoldDim
                            Text {
                                anchors.centerIn: parent
                                text: view.wall.targetWorkspace === 0 ? "WS: ALL" : ("WS: 0" + view.wall.targetWorkspace)
                                textFormat: Text.PlainText
                                renderType: Text.QtRendering
                                font.family: view.pixelFont
                                font.pixelSize: Math.max(8, Math.round(9 * view.uiScale))
                                font.bold: true
                                color: view.cIvory
                            }
                            MouseArea {
                                id: wsBtnMa
                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                cursorShape: Qt.PointingHandCursor
                                onClicked: (m) => {
                                    if (m.button === Qt.RightButton) {
                                        if (view.wall.targetWorkspace > 0) view.wall.unbindWorkspace(String(view.wall.targetWorkspace));
                                        view.wall.targetWorkspace = 0;
                                    } else {
                                        view.wall.targetWorkspace = (view.wall.targetWorkspace + 1) % 10;
                                    }
                                }
                            }
                        }
                    }

                    // FIT [C], COPY [Y], DEL [X]
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Math.round(8 * view.uiScale)

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: Math.round(28 * view.uiScale)
                            color: fitBtnMa.containsMouse ? view.cSlate : view.cObsidian
                            border.width: view.px
                            border.color: fitBtnMa.containsMouse ? view.cGoldBright : view.cGoldDim
                            opacity: (view.activeItem && !view.activeItem.isVideo) ? 1.0 : 0.45
                            Text {
                                anchors.centerIn: parent
                                text: view.wall.isCropping ? "CROP..." : "FIT [C]"
                                textFormat: Text.PlainText
                                renderType: Text.QtRendering
                                font.family: view.pixelFont
                                font.pixelSize: Math.max(8, Math.round(9 * view.uiScale))
                                font.bold: true
                                color: view.cIvory
                            }
                            MouseArea {
                                id: fitBtnMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: view.wall.cropToMonitor(view.activeItem)
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: Math.round(28 * view.uiScale)
                            color: copyBtnMa.containsMouse ? view.cSlate : view.cObsidian
                            border.width: view.px
                            border.color: copyBtnMa.containsMouse ? view.cGoldBright : view.cGoldDim
                            Text {
                                anchors.centerIn: parent
                                text: "COPY [Y]"
                                textFormat: Text.PlainText
                                renderType: Text.QtRendering
                                font.family: view.pixelFont
                                font.pixelSize: Math.max(8, Math.round(9 * view.uiScale))
                                font.bold: true
                                color: view.cIvory
                            }
                            MouseArea {
                                id: copyBtnMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: view.wall.copyWallpaperPath(view.activeItem)
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: Math.round(28 * view.uiScale)
                            color: view.wall.confirmDelete ? "#991b1b" : (delBtnMa.containsMouse ? "#3b0f18" : view.cObsidian)
                            border.width: view.px
                            border.color: view.wall.confirmDelete ? "#fca5a5" : "#a83848"
                            Text {
                                anchors.centerIn: parent
                                text: view.wall.confirmDelete ? "CONFIRM?" : "DEL [X]"
                                textFormat: Text.PlainText
                                renderType: Text.QtRendering
                                font.family: view.pixelFont
                                font.pixelSize: Math.max(8, Math.round(9 * view.uiScale))
                                font.bold: true
                                color: view.wall.confirmDelete ? "#ffffff" : "#fda4af"
                            }
                            MouseArea {
                                id: delBtnMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: view.wall.requestDeleteWallpaper(view.activeItem)
                            }
                        }
                    }
                }
            }
        }
        // Закрывающее 128-bit Brawl Stars Case Reveal overlay (вылет карты в центр, трещины, вспышка света)
    }

    // Фаза 2 (после выбора): 128-bit Pixel Wall Shatter — старые обои ломаются на 6x4 квадратики,
    // открывая уже применённые новые обои на реальном рабочем столе
    Loader {
        id: shatterLoader
        anchors.fill: parent
        z: 80
        active: view.wall.visible && view.shatterActive && view.shatterWallSrc !== ""
        sourceComponent: Component {
            Item {
                anchors.fill: parent

                WallpaperShatterFX_UX {
                    anchors.fill: parent
                    oldSource: view.shatterWallSrc
                    srcW: view.wall.bgSourceWidth
                    srcH: view.wall.bgSourceHeight
                    px: view.px
                    triggerGen: view.shatterGen
                    onFinished: {
                        view.shatterActive = false;
                        view.shatterWallSrc = "";
                        view.revealCardActive = false;
                        view.revealActive = false;
                        view.revealLightPeak = false;
                        view.revealItem = null;
                        view.wall.closePicker();
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: false
                    onClicked: view.finishRevealNow()
                }
            }
        }
    }

    // Фаза 1 (выбор): Brawl Stars Case Reveal — вылет карточки в центр, трещины, вспышка света
    Loader {
        id: revealLoader
        anchors.fill: parent
        z: 90
        active: view.wall.visible && view.revealCardActive && view.revealItem !== null
        sourceComponent: Component {
            WallpaperCaseReveal_UX {
                anchors.fill: parent
                cardArtSrc: {
                    const it = view.revealItem;
                    if (!it || it.broken) return "";
                    if (it._cardUrl && it._cardUrl !== "") return it._cardUrl;
                    if (it._fullUrl && it._fullUrl !== "") return it._fullUrl;
                    return it._fileUrl || "";
                }
                cardTitle: {
                    const it = view.revealItem;
                    if (!it) return "";
                    return it._cleanName || ((it.path || "").split("/").pop().replace(/\.[^/.]+$/, "").replace(/[_\-]+/g, " ").toUpperCase());
                }
                romanNum: view.toRoman(view.revealIndex + 1)
                isLive: Boolean(view.revealItem && (view.revealItem.isVideo || view.revealItem.isAnimated))
                pixelFont: view.pixelFont
                uiScale: view.uiScale
                px: view.px
                cardSrcW: view.wall.cardSourceWidth
                cardSrcH: view.wall.cardSourceHeight
                onDispatchRequested: {
                    if (view.revealItem) {
                        view.wall.applyWallpaper(view.revealItem, view.revealPos, true);
                    }
                }
                onLightPeakReached: {
                    view.revealLightPeak = true;
                    if (view.shatterWallSrc !== "") {
                        view.shatterGen = view.shatterGen + 1;
                        view.shatterActive = true;
                    }
                }
                onSkipped: {
                    view.shatterActive = false;
                    view.shatterWallSrc = "";
                    view.revealCardActive = false;
                    view.revealActive = false;
                    view.revealLightPeak = false;
                    view.revealItem = null;
                    view.wall.closePicker();
                }
                onFinished: {
                    view.revealCardActive = false;
                    if (!view.shatterActive) {
                        view.revealActive = false;
                        view.revealLightPeak = false;
                        view.revealItem = null;
                        view.wall.closePicker();
                    }
                }
            }
        }
    }
}