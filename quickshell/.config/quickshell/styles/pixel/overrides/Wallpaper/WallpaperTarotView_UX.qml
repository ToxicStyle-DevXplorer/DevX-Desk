pragma ComponentBehavior: Bound



import QtQuick

import QtQuick.Layouts

import "../../../../components/Shared"



Item {

    id: view



    required property var wall



    // Интерфейс, который вызывает WallpaperPicker.qml

    readonly property bool searchFocused: headerInst.searchInput.activeFocus

    property bool grimoireOpen: false

    property real astrolabeAngle: 0.0

    property string serifFont: "serif"



    // Палитра Dark Art Nouveau Luxury × Grimoire

    readonly property color cObsidian: "#0d0c12"

    readonly property color cGold: "#d4af37"

    readonly property color cGoldBright: "#f4dc86"

    readonly property color cGoldSpec: "#f6df8f"

    readonly property color cGoldDim: "#8f7222"

    readonly property color cBurgundy: "#5c1a28"

    readonly property color cIvory: "#f5ebd6"

    readonly property color cInk: "#23170b"



    readonly property real uiScale: Math.max(0.66, Math.min(1.22, Math.min(width / 1520, height / 880)))

    readonly property bool animOk: !wall.perfMode && !wall.reduceMotion && wall.durMul > 0



    // Состояние фонового кроссфейда полноэкранных обоев

    property string displayedBgSrc: ""

    property string outgoingBgSrc: ""

    property real bgProgress: 1.0

    property bool isApplying: false



    readonly property var activeItem: wall.activeItem

    readonly property string targetBgSrc: {

        if (!activeItem || activeItem.broken) return "";

        const raw = (activeItem.isVideo && activeItem.thumbPath) ? activeItem.thumbPath : (activeItem.path || activeItem.thumbPath || "");

        return raw !== "" ? ("file://" + raw) : "";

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



    function pickSerifFont(): string {

        const wanted = [

            "Cinzel",

            "Cormorant Garamond",

            "EB Garamond",

            "Playfair Display",

            "Libre Baskerville",

            "Noto Serif",

            "Liberation Serif",

            "DejaVu Serif"

        ];

        const installed = Qt.fontFamilies();

        for (let i = 0; i < wanted.length; i++) {

            if (installed.indexOf(wanted[i]) !== -1) return wanted[i];

        }

        return "serif";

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

        if (!animOk) {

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

        if (!activeItem || isApplying) return;

        const chosen = activeItem;

        const nPos = pos || "0.50,0.50";

        if (!animOk) {

            wall.applyWallpaper(chosen, nPos);

            return;

        }

        isApplying = true;

        applyTimer.pendingItem = chosen;

        applyTimer.pendingPos = nPos;

        fanInst.flashApply();

        applyTimer.restart();

    }



    Component.onCompleted: {

        serifFont = pickSerifFont();

        syncBgSource(true);

    }



    Component.onDestruction: {

        bgFadeAnim.stop();

        applyTimer.stop();

    }



    onTargetBgSrcChanged: syncBgSource(wall.isRestoringWallIndex)



    NumberAnimation {

        id: bgFadeAnim

        target: view

        property: "bgProgress"

        from: 0.0

        to: 1.0

        duration: view.wall.dur(360)

        easing.type: Easing.OutCubic

        onFinished: view.outgoingBgSrc = ""

    }



    Timer {

        id: applyTimer

        interval: Math.max(80, view.wall.dur(140))

        property var pendingItem: null

        property string pendingPos: "0.50,0.50"

        onTriggered: {

            view.isApplying = false;

            view.wall.applyWallpaper(pendingItem || view.activeItem, pendingPos);

        }

    }



    // =========================================================================

    // 1. ПОЛНОЭКРАННЫЙ ФОН ОБОЕВ (100% VIEWPORT)

    // =========================================================================

    Rectangle {

        anchors.fill: parent

        color: view.cObsidian



        Image {

            anchors.fill: parent

            visible: view.bgProgress < 1.0 && view.outgoingBgSrc !== ""

            source: view.outgoingBgSrc

            fillMode: Image.PreserveAspectCrop

            asynchronous: true

            cache: true

            smooth: true

            sourceSize: Qt.size(Math.min(1920, view.wall.monitorWidth || 1920), Math.min(1200, view.wall.monitorHeight || 1200))

            opacity: 1.0 - view.bgProgress

        }



        Image {

            anchors.fill: parent

            source: view.displayedBgSrc

            fillMode: Image.PreserveAspectCrop

            asynchronous: true

            cache: true

            smooth: true

            sourceSize: Qt.size(Math.min(1920, view.wall.monitorWidth || 1920), Math.min(1200, view.wall.monitorHeight || 1200))

            opacity: view.bgProgress

            scale: view.animOk ? (1.03 - 0.03 * view.bgProgress) : 1.0

        }



        Loader {

            anchors.fill: parent

            active: view.wall.visible && !view.wall.peekMode && Boolean(view.activeItem && view.activeItem.isAnimated && !view.activeItem.broken)

            sourceComponent: Component {

                AnimatedImage {

                    source: "file://" + view.activeItem.path

                    fillMode: Image.PreserveAspectCrop

                    playing: view.wall.visible && !view.wall.peekMode

                    asynchronous: true

                    opacity: view.bgProgress

                }

            }

        }

    }



    // =========================================================================

    // 2. СЛОЙ ОФОРМЛЕНИЯ (СКРЫВАЕТСЯ ПРИ УДЕРЖАНИИ SPACE = PEEK MODE)

    // =========================================================================

    Item {

        id: chromeLayer

        anchors.fill: parent

        opacity: view.wall.peekMode ? 0.0 : 1.0



        Behavior on opacity {

            enabled: view.animOk

            NumberAnimation { duration: view.wall.dur(160) }

        }



        // Периметровая рамка, угловые виньетки, созвездия и астролябия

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



        // Верхняя центральная лента-заголовок + дуга категорий

        WallpaperTarotHeader_UI {

            id: headerInst

            wall: view.wall

            serifFont: view.serifFont

            uiScale: view.uiScale

            anchors.top: parent.top

            anchors.topMargin: Math.round(22 * view.uiScale)

            anchors.horizontalCenter: parent.horizontalCenter

        }



        // Веер из 7 Таро-карт (нижний центр)

        WallpaperTarotFan_UX {

            id: fanInst

            wall: view.wall

            serifFont: view.serifFont

            uiScale: view.uiScale

            anchors.left: parent.left

            anchors.right: parent.right

            anchors.bottom: parent.bottom

            height: Math.round(480 * view.uiScale)

            onApplyRequested: (item, normPos) => view.triggerDrop(normPos)

            onStepped: (delta) => { view.astrolabeAngle += delta * 15.0; }

        }



        // =====================================================================

        // НИЖНИЙ ЛЕВЫЙ УГОЛ: ПОЛУМЕСЯЦ, МЕДАЛЬОН-РОЗЕТКА (GRIMOIRE) И СТАТУС

        // =====================================================================

        Item {

            id: leftCornerCluster

            anchors.left: parent.left

            anchors.bottom: parent.bottom

            anchors.leftMargin: Math.round(36 * view.uiScale)

            anchors.bottomMargin: Math.round(34 * view.uiScale)

            width: Math.round(340 * view.uiScale)

            height: Math.round(108 * view.uiScale)



            // Парящий золотой полумесяц со звёздами над медальоном

            Canvas {

                anchors.left: parent.left

                anchors.top: parent.top

                anchors.leftMargin: Math.round(22 * view.uiScale)

                width: Math.round(118 * view.uiScale)

                height: Math.round(54 * view.uiScale)

                renderStrategy: Canvas.Cooperative

                Component.onCompleted: requestPaint()

                onWidthChanged: requestPaint()

                onHeightChanged: requestPaint()



                onPaint: {

                    if (width <= 0 || height <= 0) return;

                    const ctx = getContext("2d");

                    ctx.clearRect(0, 0, width, height);

                    const s = view.uiScale;



                    // Мини-созвездие рядом с луной

                    ctx.strokeStyle = "rgba(212, 175, 55, 0.34)";

                    ctx.lineWidth = Math.max(0.7, 0.8 * s);

                    ctx.beginPath();

                    ctx.moveTo(46 * s, 26 * s);

                    ctx.lineTo(68 * s, 14 * s);

                    ctx.lineTo(92 * s, 32 * s);

                    ctx.lineTo(108 * s, 22 * s);

                    ctx.stroke();



                    // Золотой полумесяц

                    const mx = 28 * s;

                    const my = 32 * s;

                    const mr = 10.5 * s;

                    const moonG = ctx.createLinearGradient(mx - mr, my - mr, mx + mr, my + mr);

                    moonG.addColorStop(0.0, "#f6df8f");

                    moonG.addColorStop(0.6, "#d4af37");

                    moonG.addColorStop(1.0, "#8f7222");

                    ctx.fillStyle = moonG;

                    ctx.beginPath();

                    ctx.arc(mx, my, mr, 0.25 * Math.PI, 1.75 * Math.PI, false);

                    ctx.arc(mx + 4.8 * s, my - 1.2 * s, mr * 0.84, 1.68 * Math.PI, 0.32 * Math.PI, true);

                    ctx.closePath();

                    ctx.fill();



                    // Искры-звёзды

                    const pts = [[18, 12, 1.9], [46, 26, 1.2], [68, 14, 1.4], [92, 32, 1.3], [108, 22, 1.0]];

                    for (let i = 0; i < pts.length; i++) {

                        const px = pts[i][0] * s;

                        const py = pts[i][1] * s;

                        const pr = pts[i][2] * s;

                        ctx.fillStyle = "rgba(246, 223, 143, 0.24)";

                        ctx.beginPath();

                        ctx.arc(px, py, pr * 2.5, 0, Math.PI * 2);

                        ctx.fill();

                        if (i === 0) {

                            ctx.strokeStyle = "rgba(245, 235, 214, 0.85)";

                            ctx.lineWidth = Math.max(0.7, 0.8 * s);

                            ctx.beginPath();

                            ctx.moveTo(px - 5 * s, py); ctx.lineTo(px + 5 * s, py);

                            ctx.moveTo(px, py - 5 * s); ctx.lineTo(px, py + 5 * s);

                            ctx.stroke();

                        }

                        ctx.fillStyle = "#f5ebd6";

                        ctx.beginPath();

                        ctx.arc(px, py, pr, 0, Math.PI * 2);

                        ctx.fill();

                    }

                }

            }



            Row {

                anchors.left: parent.left

                anchors.bottom: parent.bottom

                spacing: Math.round(14 * view.uiScale)



                // Античный золотой медальон-кнопка (открывает Grimoire / Matugen)

                Item {

                    id: grimoireBtn

                    width: Math.round(50 * view.uiScale)

                    height: width

                    scale: gMa.containsMouse ? 1.07 : 1.0



                    Behavior on scale {

                        enabled: view.animOk

                        NumberAnimation { duration: view.wall.dur(120) }

                    }



                    Canvas {

                        anchors.fill: parent

                        renderStrategy: Canvas.Cooperative

                        Component.onCompleted: requestPaint()

                        onWidthChanged: requestPaint()

                        onHeightChanged: requestPaint()



                        onPaint: {

                            if (width <= 0 || height <= 0) return;

                            const ctx = getContext("2d");

                            ctx.clearRect(0, 0, width, height);

                            const s = view.uiScale;

                            const cx = width * 0.5;

                            const cy = height * 0.5;

                            const r = width * 0.46;



                            // Внешняя гравированная золотая монета

                            const g = ctx.createLinearGradient(0, 0, width, height);

                            g.addColorStop(0.00, "#f6df8f");

                            g.addColorStop(0.45, "#d4af37");

                            g.addColorStop(0.85, "#8f7222");

                            g.addColorStop(1.00, "#4c3910");



                            ctx.fillStyle = g;

                            ctx.beginPath();

                            ctx.arc(cx, cy, r, 0, Math.PI * 2);

                            ctx.fill();

                            ctx.strokeStyle = "#2a1a12";

                            ctx.lineWidth = Math.max(1.0, 1.2 * s);

                            ctx.stroke();



                            // Внутренний тёмный медальон

                            ctx.fillStyle = view.grimoireOpen ? "#5c1a28" : "#1a1314";

                            ctx.beginPath();

                            ctx.arc(cx, cy, r * 0.78, 0, Math.PI * 2);

                            ctx.fill();

                            ctx.strokeStyle = "#f4dc86";

                            ctx.lineWidth = Math.max(0.9, 1.0 * s);

                            ctx.stroke();



                            // Тонкая 8-лепестковая золотая розетка внутри

                            ctx.strokeStyle = "#f4dc86";

                            ctx.lineWidth = Math.max(0.8, 1.0 * s);

                            for (let k = 0; k < 8; k++) {

                                const a = (k * 45) * Math.PI / 180;

                                ctx.beginPath();

                                ctx.moveTo(cx + Math.cos(a) * r * 0.18, cy + Math.sin(a) * r * 0.18);

                                ctx.lineTo(cx + Math.cos(a) * r * 0.54, cy + Math.sin(a) * r * 0.54);

                                ctx.stroke();

                            }

                            ctx.fillStyle = "#d4af37";

                            ctx.beginPath();

                            ctx.arc(cx, cy, r * 0.20, 0, Math.PI * 2);

                            ctx.fill();

                        }

                    }



                    MouseArea {

                        id: gMa

                        anchors.fill: parent

                        hoverEnabled: true

                        cursorShape: Qt.PointingHandCursor

                        onClicked: {

                            view.grimoireOpen = !view.grimoireOpen;

                            view.wall.keyScope.forceActiveFocus();

                        }

                    }

                }



                // Две аккуратные строки статуса цвета слоновой кости (как в референсе)

                Column {

                    anchors.verticalCenter: parent.verticalCenter

                    spacing: Math.round(3 * view.uiScale)



                    Text {

                        text: {

                            const tot = view.wall.wallpapers ? view.wall.wallpapers.length : 0;

                            const ws = view.wall.targetWorkspace > 0 ? ("  WS 0" + view.wall.targetWorkspace) : "";

                            return view.toRoman(tot) + " OF CARDS  \u00b7" + ws;

                        }

                        textFormat: Text.PlainText

                        renderType: Text.QtRendering

                        font.family: view.serifFont

                        font.pixelSize: Math.max(9, Math.round(11 * view.uiScale))

                        font.bold: true

                        font.letterSpacing: 1.6 * view.uiScale

                        color: view.cIvory

                    }



                    Text {

                        text: "ACTIVE: " + headerInst.activeTitle

                        textFormat: Text.PlainText

                        renderType: Text.QtRendering

                        font.family: view.serifFont

                        font.pixelSize: Math.max(9, Math.round(11 * view.uiScale))

                        font.letterSpacing: 1.2 * view.uiScale

                        color: Qt.alpha(view.cIvory, 0.88)

                        width: Math.round(265 * view.uiScale)

                        elide: Text.ElideRight

                    }

                }

            }

        }



        // =====================================================================

        // ВЫДВИЖНОЙ GRIMOIRE-СВИТОК (Matugen, схема, переход, WS, FIT, COPY, DEL)

        // =====================================================================

        Rectangle {

            id: grimoirePanel

            visible: view.grimoireOpen

            anchors.left: leftCornerCluster.left

            anchors.bottom: leftCornerCluster.top

            anchors.bottomMargin: Math.round(12 * view.uiScale)

            width: Math.round(350 * view.uiScale)

            height: grimCol.implicitHeight + Math.round(28 * view.uiScale)

            radius: Math.round(6 * view.uiScale)

            color: Qt.alpha(view.cObsidian, 0.94)

            border.width: 1

            border.color: view.cGold



            Rectangle {

                anchors.fill: parent

                anchors.margins: Math.round(5 * view.uiScale)

                radius: Math.round(4 * view.uiScale)

                color: "transparent"

                border.width: 1

                border.color: Qt.alpha(view.cGoldDim, 0.65)

            }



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

                        text: "\u2726 ALCHEMY & CONTROLS"

                        textFormat: Text.PlainText

                        renderType: Text.QtRendering

                        font.family: view.serifFont

                        font.pixelSize: Math.max(9, Math.round(11 * view.uiScale))

                        font.bold: true

                        font.letterSpacing: 1.6

                        color: view.cGoldBright

                    }

                    StyleTriggerBtn_UI {

                        Layout.alignment: Qt.AlignVCenter

                        moduleId: "devx-wallpaper-picker"

                        moduleTitle: "Wallpapers"

                        btnSize: Math.round(24 * view.uiScale)

                    }

                }



                // Свотчи палитры Matugen

                RowLayout {

                    Layout.fillWidth: true

                    spacing: 8



                    Rectangle {

                        height: Math.round(24 * view.uiScale)

                        width: autoTxt.implicitWidth + Math.round(14 * view.uiScale)

                        radius: Math.round(height * 0.5)

                        color: view.wall.selectedAccentHex === "" ? view.cBurgundy : Qt.alpha(view.cObsidian, 0.8)

                        border.width: 1

                        border.color: view.wall.selectedAccentHex === "" ? view.cGoldBright : Qt.alpha(view.cGold, 0.45)



                        Text {

                            id: autoTxt

                            anchors.centerIn: parent

                            text: "AUTO"

                            textFormat: Text.PlainText

                            renderType: Text.QtRendering

                            font.family: view.serifFont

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

                        spacing: 6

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

                                radius: Math.round(width * 0.5)

                                color: hexStr

                                border.width: isChosen ? 2 : 1

                                border.color: isChosen ? view.cGoldBright : Qt.alpha(view.cIvory, 0.45)

                                scale: isChosen ? 1.15 : 1.0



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

                    columnSpacing: 8

                    rowSpacing: 8



                    Rectangle {

                        Layout.fillWidth: true

                        Layout.preferredHeight: Math.round(28 * view.uiScale)

                        radius: Math.round(4 * view.uiScale)

                        color: Qt.alpha(view.cBurgundy, 0.35)

                        border.width: 1

                        border.color: Qt.alpha(view.cGold, 0.6)

                        Text {

                            anchors.centerIn: parent

                            text: view.wall.matugenSchemes[view.wall.effectiveSchemeIndex].label

                            textFormat: Text.PlainText

                            renderType: Text.QtRendering

                            font.family: view.serifFont

                            font.pixelSize: Math.max(8, Math.round(9 * view.uiScale))

                            font.bold: true

                            color: view.cIvory

                        }

                        MouseArea {

                            anchors.fill: parent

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

                        radius: Math.round(4 * view.uiScale)

                        color: view.wall.matugenMode === "light" ? Qt.alpha(view.cGold, 0.25) : Qt.alpha(view.cObsidian, 0.7)

                        border.width: 1

                        border.color: Qt.alpha(view.cGold, 0.6)

                        Text {

                            anchors.centerIn: parent

                            text: view.wall.matugenMode === "dark" ? "MODE: DARK" : "MODE: LIGHT"

                            textFormat: Text.PlainText

                            renderType: Text.QtRendering

                            font.family: view.serifFont

                            font.pixelSize: Math.max(8, Math.round(9 * view.uiScale))

                            font.bold: true

                            color: view.cIvory

                        }

                        MouseArea {

                            anchors.fill: parent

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

                        radius: Math.round(4 * view.uiScale)

                        color: Qt.alpha(view.cObsidian, 0.7)

                        border.width: 1

                        border.color: Qt.alpha(view.cGold, 0.5)

                        Text {

                            anchors.centerIn: parent

                            text: "FX: " + view.wall.currentTransition.toUpperCase()

                            textFormat: Text.PlainText

                            renderType: Text.QtRendering

                            font.family: view.serifFont

                            font.pixelSize: Math.max(8, Math.round(9 * view.uiScale))

                            color: view.cGoldBright

                        }

                        MouseArea {

                            anchors.fill: parent

                            cursorShape: Qt.PointingHandCursor

                            onClicked: view.wall.transitionIndex = (view.wall.transitionIndex + 1) % view.wall.transitionEffects.length

                        }

                    }



                    Rectangle {

                        Layout.fillWidth: true

                        Layout.preferredHeight: Math.round(28 * view.uiScale)

                        radius: Math.round(4 * view.uiScale)

                        color: view.wall.targetWorkspace > 0 ? view.cBurgundy : Qt.alpha(view.cObsidian, 0.7)

                        border.width: 1

                        border.color: view.wall.targetWorkspace > 0 ? view.cGoldBright : Qt.alpha(view.cGold, 0.5)

                        Text {

                            anchors.centerIn: parent

                            text: view.wall.targetWorkspace === 0 ? "WS: ALL" : ("WS: 0" + view.wall.targetWorkspace)

                            textFormat: Text.PlainText

                            renderType: Text.QtRendering

                            font.family: view.serifFont

                            font.pixelSize: Math.max(8, Math.round(9 * view.uiScale))

                            font.bold: true

                            color: view.cIvory

                        }

                        MouseArea {

                            anchors.fill: parent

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

                    spacing: 8



                    Rectangle {

                        Layout.fillWidth: true

                        Layout.preferredHeight: Math.round(28 * view.uiScale)

                        radius: Math.round(4 * view.uiScale)

                        color: Qt.alpha(view.cObsidian, 0.75)

                        border.width: 1

                        border.color: Qt.alpha(view.cGold, 0.5)

                        opacity: (view.activeItem && !view.activeItem.isVideo) ? 1.0 : 0.45

                        Text {

                            anchors.centerIn: parent

                            text: view.wall.isCropping ? "CROP..." : "FIT [C]"

                            textFormat: Text.PlainText

                            renderType: Text.QtRendering

                            font.family: view.serifFont

                            font.pixelSize: Math.max(8, Math.round(9 * view.uiScale))

                            font.bold: true

                            color: view.cIvory

                        }

                        MouseArea {

                            anchors.fill: parent

                            cursorShape: Qt.PointingHandCursor

                            onClicked: view.wall.cropToMonitor(view.activeItem)

                        }

                    }



                    Rectangle {

                        Layout.fillWidth: true

                        Layout.preferredHeight: Math.round(28 * view.uiScale)

                        radius: Math.round(4 * view.uiScale)

                        color: Qt.alpha(view.cObsidian, 0.75)

                        border.width: 1

                        border.color: Qt.alpha(view.cGold, 0.5)

                        Text {

                            anchors.centerIn: parent

                            text: "COPY [Y]"

                            textFormat: Text.PlainText

                            renderType: Text.QtRendering

                            font.family: view.serifFont

                            font.pixelSize: Math.max(8, Math.round(9 * view.uiScale))

                            font.bold: true

                            color: view.cIvory

                        }

                        MouseArea {

                            anchors.fill: parent

                            cursorShape: Qt.PointingHandCursor

                            onClicked: view.wall.copyWallpaperPath(view.activeItem)

                        }

                    }



                    Rectangle {

                        Layout.fillWidth: true

                        Layout.preferredHeight: Math.round(28 * view.uiScale)

                        radius: Math.round(4 * view.uiScale)

                        color: view.wall.confirmDelete ? "#991b1b" : Qt.alpha(view.cObsidian, 0.75)

                        border.width: 1

                        border.color: view.wall.confirmDelete ? "#fca5a5" : "#a83848"

                        Text {

                            anchors.centerIn: parent

                            text: view.wall.confirmDelete ? "CONFIRM?" : "DEL [X]"

                            textFormat: Text.PlainText

                            renderType: Text.QtRendering

                            font.family: view.serifFont

                            font.pixelSize: Math.max(8, Math.round(9 * view.uiScale))

                            font.bold: true

                            color: view.wall.confirmDelete ? "#ffffff" : "#fda4af"

                        }

                        MouseArea {

                            anchors.fill: parent

                            cursorShape: Qt.PointingHandCursor

                            onClicked: view.wall.requestDeleteWallpaper(view.activeItem)

                        }

                    }

                }

            }

        }



        // =====================================================================

        // НИЖНИЙ ПРАВЫЙ УГОЛ: ТРЕУГОЛЬНИК ИЗ 3 АНТИЧНЫХ МОНЕТ-МЕДАЛЬОНОВ

        // =====================================================================

        Item {

            id: rightMedallions

            anchors.right: parent.right

            anchors.bottom: parent.bottom

            anchors.rightMargin: Math.round(38 * view.uiScale)

            anchors.bottomMargin: Math.round(34 * view.uiScale)

            width: Math.round(182 * view.uiScale)

            height: Math.round(208 * view.uiScale)



            // 1. Главная сияющая золотая монета "APPLY WALLPAPER"

            Item {

                id: applyCoinWrap

                anchors.top: parent.top

                anchors.horizontalCenter: parent.horizontalCenter

                anchors.horizontalCenterOffset: Math.round(16 * view.uiScale)

                width: Math.round(104 * view.uiScale)

                height: width

                scale: applyMa.containsMouse ? 1.06 : 1.0

                opacity: view.activeItem ? 1.0 : 0.45



                Behavior on scale {

                    enabled: view.animOk

                    NumberAnimation { duration: view.wall.dur(120) }

                }



                // Мягкий тёплый золотой ореол

                Canvas {

                    visible: !view.wall.perfMode

                    anchors.centerIn: parent

                    width: parent.width + Math.round(44 * view.uiScale)

                    height: width

                    opacity: applyMa.containsMouse ? 1.0 : 0.78

                    renderStrategy: Canvas.Cooperative

                    Component.onCompleted: requestPaint()

                    onWidthChanged: requestPaint()

                    onHeightChanged: requestPaint()



                    onPaint: {

                        if (width <= 0 || height <= 0) return;

                        const ctx = getContext("2d");

                        ctx.clearRect(0, 0, width, height);

                        const cx = width * 0.5;

                        const g = ctx.createRadialGradient(cx, cx, cx * 0.42, cx, cx, cx);

                        g.addColorStop(0.0, "rgba(246, 223, 143, 0.48)");

                        g.addColorStop(0.5, "rgba(212, 175, 55, 0.22)");

                        g.addColorStop(1.0, "rgba(212, 175, 55, 0.00)");

                        ctx.fillStyle = g;

                        ctx.fillRect(0, 0, width, height);

                    }

                }



                // Гравированная золотая монета с двойным кольцом и короной

                Canvas {

                    anchors.fill: parent

                    renderStrategy: Canvas.Cooperative

                    Component.onCompleted: requestPaint()

                    onWidthChanged: requestPaint()

                    onHeightChanged: requestPaint()



                    onPaint: {

                        if (width <= 0 || height <= 0) return;

                        const ctx = getContext("2d");

                        ctx.clearRect(0, 0, width, height);

                        const s = view.uiScale;

                        const cx = width * 0.5;

                        const r = width * 0.48;



                        // Внешний металлический обод монеты

                        const rimG = ctx.createLinearGradient(0, 0, width, height);

                        rimG.addColorStop(0.00, "#f6df8f");

                        rimG.addColorStop(0.35, "#d4af37");

                        rimG.addColorStop(0.75, "#9c7a24");

                        rimG.addColorStop(1.00, "#5c4412");

                        ctx.fillStyle = rimG;

                        ctx.beginPath();

                        ctx.arc(cx, cx, r, 0, Math.PI * 2);

                        ctx.fill();

                        ctx.strokeStyle = "#3a280a";

                        ctx.lineWidth = Math.max(1.2, 1.5 * s);

                        ctx.stroke();



                        // Внутренняя светлая грань

                        const faceG = ctx.createRadialGradient(cx - 8 * s, cx - 10 * s, 4 * s, cx, cx, r * 0.90);

                        faceG.addColorStop(0.00, "#fbf0be");

                        faceG.addColorStop(0.48, "#e6c35a");

                        faceG.addColorStop(0.88, "#b78f2c");

                        faceG.addColorStop(1.00, "#8f6c1c");

                        ctx.fillStyle = faceG;

                        ctx.beginPath();

                        ctx.arc(cx, cx, r * 0.90, 0, Math.PI * 2);

                        ctx.fill();



                        // Двойные гравированные бронзовые кольца

                        ctx.strokeStyle = "#5b4212";

                        ctx.lineWidth = Math.max(1.0, 1.2 * s);

                        ctx.beginPath();

                        ctx.arc(cx, cx, r * 0.85, 0, Math.PI * 2);

                        ctx.stroke();



                        ctx.strokeStyle = "rgba(76, 57, 16, 0.55)";

                        ctx.lineWidth = Math.max(0.7, 0.85 * s);

                        ctx.beginPath();

                        ctx.arc(cx, cx, r * 0.77, 0, Math.PI * 2);

                        ctx.stroke();



                        // Тонкая контурная корона в верхней части монеты

                        const cyCrown = cx - 16 * s;

                        ctx.strokeStyle = "#2b1c0c";

                        ctx.lineWidth = Math.max(1.1, 1.35 * s);

                        ctx.lineJoin = "round";

                        ctx.beginPath();

                        ctx.moveTo(cx - 10 * s, cyCrown + 4 * s);

                        ctx.lineTo(cx - 12 * s, cyCrown - 5 * s);

                        ctx.lineTo(cx - 5 * s,  cyCrown - 1 * s);

                        ctx.lineTo(cx,          cyCrown - 8 * s);

                        ctx.lineTo(cx + 5 * s,  cyCrown - 1 * s);

                        ctx.lineTo(cx + 12 * s, cyCrown - 5 * s);

                        ctx.lineTo(cx + 10 * s, cyCrown + 4 * s);

                        ctx.closePath();

                        ctx.stroke();



                        ctx.fillStyle = "#2b1c0c";

                        ctx.beginPath();

                        ctx.arc(cx - 12 * s, cyCrown - 6.5 * s, 1.3 * s, 0, Math.PI * 2);

                        ctx.arc(cx,          cyCrown - 9.5 * s, 1.5 * s, 0, Math.PI * 2);

                        ctx.arc(cx + 12 * s, cyCrown - 6.5 * s, 1.3 * s, 0, Math.PI * 2);

                        ctx.fill();

                    }

                }



                Text {

                    anchors.horizontalCenter: parent.horizontalCenter

                    anchors.verticalCenter: parent.verticalCenter

                    anchors.verticalCenterOffset: Math.round(11 * view.uiScale)

                    horizontalAlignment: Text.AlignHCenter

                    text: "APPLY\nWALLPAPER"

                    textFormat: Text.PlainText

                    renderType: Text.QtRendering

                    font.family: view.serifFont

                    font.pixelSize: Math.max(8, Math.round(9.5 * view.uiScale))

                    font.weight: Font.Bold

                    font.letterSpacing: 1.0 * view.uiScale

                    lineHeight: 1.12

                    color: view.cInk

                }



                MouseArea {

                    id: applyMa

                    anchors.fill: parent

                    hoverEnabled: true

                    cursorShape: Qt.PointingHandCursor

                    onClicked: view.triggerDrop("0.50,0.50")

                }

            }



            // 2. Тёмный обсидиановый медальон "RANDOM" (8-лучевая звезда-компас)

            Column {

                anchors.left: parent.left

                anchors.bottom: parent.bottom

                spacing: Math.round(7 * view.uiScale)



                Item {

                    anchors.horizontalCenter: parent.horizontalCenter

                    width: Math.round(64 * view.uiScale)

                    height: width

                    scale: rndMa.containsMouse ? 1.07 : 1.0



                    Behavior on scale {

                        enabled: view.animOk

                        NumberAnimation { duration: view.wall.dur(120) }

                    }



                    Canvas {

                        anchors.fill: parent

                        renderStrategy: Canvas.Cooperative

                        Component.onCompleted: requestPaint()

                        onWidthChanged: requestPaint()

                        onHeightChanged: requestPaint()



                        onPaint: {

                            if (width <= 0 || height <= 0) return;

                            const ctx = getContext("2d");

                            ctx.clearRect(0, 0, width, height);

                            const s = view.uiScale;

                            const cx = width * 0.5;

                            const r = width * 0.46;



                            // Обсидиановая эмаль с лёгкой радиальной глубиной

                            const bg = ctx.createRadialGradient(cx, cx, r * 0.1, cx, cx, r);

                            bg.addColorStop(0.0, rndMa.containsMouse ? "#471522" : "#1d161d");

                            bg.addColorStop(1.0, "#0d0c12");

                            ctx.fillStyle = bg;

                            ctx.beginPath();

                            ctx.arc(cx, cx, r, 0, Math.PI * 2);

                            ctx.fill();



                            // Двойной латунный обод

                            ctx.strokeStyle = "#d4af37";

                            ctx.lineWidth = Math.max(1.3, 1.6 * s);

                            ctx.stroke();



                            ctx.strokeStyle = "rgba(244, 220, 134, 0.52)";

                            ctx.lineWidth = Math.max(0.8, 0.95 * s);

                            ctx.beginPath();

                            ctx.arc(cx, cx, r * 0.84, 0, Math.PI * 2);

                            ctx.stroke();



                            // 8-лучевой золотой компас-стрелки внутри

                            ctx.strokeStyle = "#f4dc86";

                            ctx.fillStyle = "#f4dc86";

                            ctx.lineWidth = Math.max(1.1, 1.3 * s);

                            ctx.lineCap = "round";

                            for (let i = 0; i < 8; i++) {

                                const ang = (i * 45) * Math.PI / 180;

                                const len = (i % 2 === 0) ? r * 0.56 : r * 0.42;

                                const ex = cx + Math.cos(ang) * len;

                                const ey = cx + Math.sin(ang) * len;

                                ctx.beginPath();

                                ctx.moveTo(cx, cx);

                                ctx.lineTo(ex, ey);

                                ctx.stroke();



                                // Наконечник стрелки на главных 4 лучах

                                if (i % 2 === 0) {

                                    const ah = 4.2 * s;

                                    ctx.beginPath();

                                    ctx.moveTo(ex, ey);

                                    ctx.lineTo(ex - Math.cos(ang - 0.55) * ah, ey - Math.sin(ang - 0.55) * ah);

                                    ctx.moveTo(ex, ey);

                                    ctx.lineTo(ex - Math.cos(ang + 0.55) * ah, ey - Math.sin(ang + 0.55) * ah);

                                    ctx.stroke();

                                }

                            }

                        }

                    }



                    MouseArea {

                        id: rndMa

                        anchors.fill: parent

                        hoverEnabled: true

                        cursorShape: Qt.PointingHandCursor

                        onClicked: view.wall.applyRandomWallpaper()

                    }

                }



                Text {

                    anchors.horizontalCenter: parent.horizontalCenter

                    text: "RANDOM"

                    textFormat: Text.PlainText

                    renderType: Text.QtRendering

                    font.family: view.serifFont

                    font.pixelSize: Math.max(8, Math.round(9.5 * view.uiScale))

                    font.bold: true

                    font.letterSpacing: 1.5 * view.uiScale

                    color: view.cIvory

                }

            }



            // 3. Тёмный обсидиановый медальон "CLOSE" (гравированный крест ×)

            Column {

                anchors.right: parent.right

                anchors.bottom: parent.bottom

                spacing: Math.round(7 * view.uiScale)



                Item {

                    anchors.horizontalCenter: parent.horizontalCenter

                    width: Math.round(64 * view.uiScale)

                    height: width

                    scale: clsMa.containsMouse ? 1.07 : 1.0



                    Behavior on scale {

                        enabled: view.animOk

                        NumberAnimation { duration: view.wall.dur(120) }

                    }



                    Canvas {

                        anchors.fill: parent

                        renderStrategy: Canvas.Cooperative

                        Component.onCompleted: requestPaint()

                        onWidthChanged: requestPaint()

                        onHeightChanged: requestPaint()



                        onPaint: {

                            if (width <= 0 || height <= 0) return;

                            const ctx = getContext("2d");

                            ctx.clearRect(0, 0, width, height);

                            const s = view.uiScale;

                            const cx = width * 0.5;

                            const r = width * 0.46;



                            const bg = ctx.createRadialGradient(cx, cx, r * 0.1, cx, cx, r);

                            bg.addColorStop(0.0, clsMa.containsMouse ? "#521625" : "#1d161d");

                            bg.addColorStop(1.0, "#0d0c12");

                            ctx.fillStyle = bg;

                            ctx.beginPath();

                            ctx.arc(cx, cx, r, 0, Math.PI * 2);

                            ctx.fill();



                            ctx.strokeStyle = "#d4af37";

                            ctx.lineWidth = Math.max(1.3, 1.6 * s);

                            ctx.stroke();



                            ctx.strokeStyle = "rgba(244, 220, 134, 0.52)";

                            ctx.lineWidth = Math.max(0.8, 0.95 * s);

                            ctx.beginPath();

                            ctx.arc(cx, cx, r * 0.84, 0, Math.PI * 2);

                            ctx.stroke();



                            // Сбалансированный гравированный крест ×

                            const d = r * 0.36;

                            ctx.strokeStyle = clsMa.containsMouse ? "#f6df8f" : "#f5ebd6";

                            ctx.lineWidth = Math.max(1.8, 2.2 * s);

                            ctx.lineCap = "round";

                            ctx.beginPath();

                            ctx.moveTo(cx - d, cx - d);

                            ctx.lineTo(cx + d, cx + d);

                            ctx.moveTo(cx + d, cx - d);

                            ctx.lineTo(cx - d, cx + d);

                            ctx.stroke();

                        }

                    }



                    MouseArea {

                        id: clsMa

                        anchors.fill: parent

                        hoverEnabled: true

                        cursorShape: Qt.PointingHandCursor

                        onClicked: view.wall.closePicker()

                    }

                }



                Text {

                    anchors.horizontalCenter: parent.horizontalCenter

                    text: "CLOSE"

                    textFormat: Text.PlainText

                    renderType: Text.QtRendering

                    font.family: view.serifFont

                    font.pixelSize: Math.max(8, Math.round(9.5 * view.uiScale))

                    font.bold: true

                    font.letterSpacing: 1.5 * view.uiScale

                    color: view.cIvory

                }

            }

        }

    }

}

