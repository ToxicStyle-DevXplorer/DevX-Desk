pragma ComponentBehavior: Bound

import QtQuick

Item {
    id: fan

    required property var wall
    required property string serifFont
    property real uiScale: 1.0
    property bool showDegreeMarkers: true

    signal applyRequested(var item, string normPos)
    signal stepped(int delta)

    readonly property real s: uiScale
    readonly property int px: Math.max(2, Math.round(2 * s))
    readonly property string pixelFont: wall.fontPixel || serifFont || "monospace"

    readonly property int cardW: Math.round((166 * s) / px) * px
    readonly property int cardH: Math.round((284 * s) / px) * px
    readonly property real stepX: Math.round(148 * s)

    readonly property color cGold: wall.cGold
    readonly property color cGoldBright: wall.cGoldBright
    readonly property color cGoldSpec: wall.cGoldSpec
    readonly property color cGoldDim: wall.cBronzeDark
    readonly property color cBronzeDeep: wall.cBronzeDeep
    readonly property color cBurgundy: wall.cBurgundy
    readonly property color cWaxCrimson: wall.cWaxCrimson
    readonly property color cObsidian: wall.cObsidian
    readonly property color cBgDeep: wall.cPixelBgDeep
    readonly property color cPanel: wall.cPixelPanel
    readonly property color cIvory: wall.cIvory
    readonly property color cParchment: wall.cParchment
    readonly property color cParchmentMid: wall.cParchmentMid
    readonly property color cParchmentEdge: wall.cParchmentEdge
    readonly property color cInk: wall.cInk
    readonly property color cLive: wall.cPixelLive

    readonly property bool animOk: !wall.perfMode && !wall.reduceMotion && wall.durMul > 0

    property real fanSlideOffset: 0.0
    property int prevIndex: 0
    property int pendingDir: 0
    property real applyGlow: 0.0

    function wrapIndex(idx: int, total: int): int {
        if (total <= 0) return -1;
        return ((idx % total) + total) % total;
    }

    function toRoman(num: int): string {
        if (num <= 0) return "";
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

    function shortCardTitle(item): string {
        if (!item) return "";
        const raw = item._cleanName || ((item.path || "").split("/").pop().replace(/\.[^/.]+$/, "").replace(/[_\-]+/g, " ").toUpperCase());
        return raw.length > 16 ? (raw.slice(0, 15) + "..") : raw;
    }

    function stepBy(delta: int): void {
        const total = wall.wallpapers ? wall.wallpapers.length : 0;
        if (total <= 1) return;
        pendingDir = delta >= 0 ? 1 : -1;
        wall.currentIndex = wrapIndex(wall.currentIndex + delta, total);
    }

    function flashApply(): void {
        if (!animOk) return;
        applyGlowAnim.restart();
    }

    Component.onCompleted: prevIndex = wall.currentIndex
    Component.onDestruction: {
        slideAnim.stop();
        applyGlowAnim.stop();
    }

    NumberAnimation {
        id: slideAnim
        target: fan
        property: "fanSlideOffset"
        to: 0.0
        duration: fan.wall.dur(260)
        easing.type: Easing.OutCubic
    }

    SequentialAnimation {
        id: applyGlowAnim
        NumberAnimation { target: fan; property: "applyGlow"; to: 1.0; duration: fan.wall.dur(90); easing.type: Easing.OutQuad }
        NumberAnimation { target: fan; property: "applyGlow"; to: 0.0; duration: fan.wall.dur(200); easing.type: Easing.OutCubic }
    }

    Connections {
        target: fan.wall
        function onCurrentIndexChanged(): void {
            if (fan.wall.isRestoringWallIndex) {
                fan.prevIndex = fan.wall.currentIndex;
                return;
            }
            const total = fan.wall.wallpapers ? fan.wall.wallpapers.length : 0;
            let dir = 1;
            if (fan.pendingDir !== 0) {
                dir = fan.pendingDir;
                fan.pendingDir = 0;
            } else if (total > 1) {
                const diff = fan.wall.currentIndex - fan.prevIndex;
                if (diff > total * 0.5) dir = -1;
                else if (diff < -total * 0.5) dir = 1;
                else dir = diff >= 0 ? 1 : -1;
            }
            fan.prevIndex = fan.wall.currentIndex;
            fan.stepped(dir);

            if (fan.animOk && total > 1) {
                slideAnim.stop();
                fan.fanSlideOffset = dir;
                slideAnim.start();
            } else {
                fan.fanSlideOffset = 0.0;
            }
        }
    }

    // Прокрутка веера колесом мыши
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.NoButton
        onWheel: (wheel) => {
            const dy = wheel.angleDelta.y !== 0 ? wheel.angleDelta.y : wheel.angleDelta.x;
            if (dy > 0) fan.stepBy(-1);
            else if (dy < 0) fan.stepBy(1);
            wheel.accepted = true;
        }
    }

    // Пустое состояние в 16-bit рамке
    Item {
        visible: !fan.wall.wallpapers || fan.wall.wallpapers.length === 0
        anchors.centerIn: parent
        width: Math.round(360 * fan.s)
        height: Math.round(64 * fan.s)

        Rectangle {
            x: fan.px * 2
            y: fan.px * 2
            width: parent.width
            height: parent.height
            color: fan.cBgDeep
        }

        Rectangle {
            anchors.fill: parent
            color: Qt.alpha(fan.cPanel, 0.94)
            border.width: fan.px
            border.color: fan.cGold

            Text {
                anchors.centerIn: parent
                text: fan.wall.isScanning ? "SCANNING ARCHIVE..." : "NO CARDS MATCH THIS FILTER"
                textFormat: Text.PlainText
                renderType: Text.NativeRendering
                font.family: fan.pixelFont
                font.pixelSize: Math.max(10, Math.round(12 * fan.s))
                font.bold: true
                font.letterSpacing: 1.4 * fan.s
                color: fan.cIvory
            }
        }
    }

    // =========================================================================
    // ВЕЕР ИЗ 7 ПИКСЕЛЬНЫХ ТАРО-КАРТ (-18°, -12°, -6°, 0°, +6°, +12°, +18°)
    // =========================================================================
    Repeater {
        model: [-3, -2, -1, 0, 1, 2, 3]

        delegate: Item {
            id: slotRoot
            required property int modelData

            readonly property int totalCount: fan.wall.wallpapers ? fan.wall.wallpapers.length : 0
            readonly property bool slotVisible: totalCount > 0 && (Math.abs(modelData) * 2 < totalCount || modelData === 0)
            readonly property int wallIdx: slotVisible ? fan.wrapIndex(fan.wall.currentIndex + modelData, totalCount) : -1
            readonly property var cardItem: (wallIdx >= 0 && wallIdx < totalCount) ? fan.wall.wallpapers[wallIdx] : null
            readonly property bool isCenter: modelData === 0
            readonly property bool isHovered: cardMa.containsMouse && fan.wall.hoverFx
            readonly property bool isFav: Boolean(cardItem && cardItem.path && fan.wall.favoritePaths[cardItem.path])
            readonly property string cardArtSrc: {
                if (!cardItem || cardItem.broken) return "";
                if (cardItem._cardUrl && cardItem._cardUrl !== "") return cardItem._cardUrl;
                if (cardItem._fullUrl && cardItem._fullUrl !== "") return cardItem._fullUrl;
                return cardItem._fileUrl || "";
            }

            readonly property real effOff: modelData + fan.fanSlideOffset
            readonly property real absOff: Math.abs(effOff)
            readonly property real angleDeg: effOff * 6.0
            readonly property real arcDrop: effOff * effOff * 12.5 * fan.s
            readonly property real centerLift: Math.max(0.0, 1.0 - absOff) * 24 * fan.s
            property real hoverLift: (isHovered && !isCenter) ? (12 * fan.s) : 0.0

            readonly property real baseScale: isCenter ? 1.12 : Math.max(0.90, 0.99 - Math.abs(modelData) * 0.025)
            readonly property real cardScale: baseScale + (isHovered && !isCenter ? 0.03 : 0.0) + (isCenter ? fan.applyGlow * 0.035 : 0.0)

            visible: slotVisible && cardItem !== null
            width: fan.cardW
            height: fan.cardH
            x: Math.round(fan.width * 0.5 + effOff * fan.stepX - width * 0.5)
            y: Math.round(fan.height - height - 86 * fan.s + arcDrop - centerLift - hoverLift)
            z: isCenter ? 40 : (20 - Math.abs(modelData) * 3 + (isHovered ? 8 : 0))
            rotation: angleDeg
            scale: cardScale
            transformOrigin: Item.Bottom
            opacity: Math.max(0.0, Math.min(1.0, 1.18 - absOff * 0.08))

            Behavior on hoverLift {
                enabled: fan.animOk
                NumberAnimation { duration: fan.wall.dur(140); easing.type: Easing.OutCubic }
            }
            Behavior on scale {
                enabled: fan.animOk
                NumberAnimation { duration: fan.wall.dur(160); easing.type: Easing.OutCubic }
            }

            // 1. 16-bit ступенчатое золотое сияние за центральной картой (0°)
            Canvas {
                id: heroHaloCanvas
                visible: slotRoot.isCenter && !fan.wall.perfMode
                anchors.centerIn: parent
                width: parent.width + fan.px * 16
                height: parent.height + fan.px * 16
                z: -2
                opacity: 0.78 + fan.applyGlow * 0.22
                renderStrategy: Canvas.Cooperative
                Component.onCompleted: requestPaint()
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()

                Connections {
                    target: fan
                    function onPxChanged(): void { heroHaloCanvas.requestPaint(); }
                }

                onPaint: {
                    if (width <= 0 || height <= 0) return;
                    const ctx = getContext("2d");
                    ctx.imageSmoothingEnabled = false;
                    ctx.clearRect(0, 0, width, height);

                    const p = fan.px;
                    const cols = Math.floor(width / p);
                    const rows = Math.floor(height / p);

                    function frame(inset, thick, col) {
                        ctx.fillStyle = col;
                        const x0 = inset;
                        const y0 = inset;
                        const w = cols - inset * 2;
                        const h = rows - inset * 2;
                        if (w <= 0 || h <= 0) return;
                        ctx.fillRect((x0 + 1) * p, y0 * p, (w - 2) * p, thick * p);
                        ctx.fillRect((x0 + 1) * p, (y0 + h - thick) * p, (w - 2) * p, thick * p);
                        ctx.fillRect(x0 * p, (y0 + 1) * p, thick * p, (h - 2) * p);
                        ctx.fillRect((x0 + w - thick) * p, (y0 + 1) * p, thick * p, (h - 2) * p);
                    }

                    frame(6, 2, "rgba(246, 223, 143, 0.42)");
                    frame(4, 2, "rgba(212, 175, 55, 0.24)");
                    frame(2, 2, "rgba(183, 143, 44, 0.12)");

                    // Дизеринг-искры по периметру ореола
                    ctx.fillStyle = "rgba(246, 223, 143, 0.65)";
                    for (let x = 4; x < cols - 4; x += 6) {
                        ctx.fillRect(x * p, p, p, p);
                        ctx.fillRect((x + 3) * p, (rows - 2) * p, p, p);
                    }
                    for (let y = 6; y < rows - 6; y += 8) {
                        ctx.fillRect(p, y * p, p, p);
                        ctx.fillRect((cols - 2) * p, (y + 4) * p, p, p);
                    }
                }
            }

            // 2. Жёсткая пиксельная тень под картой
            Rectangle {
                x: fan.px * 2
                y: fan.px * 3
                width: parent.width
                height: parent.height
                color: Qt.alpha(fan.cBgDeep, slotRoot.isCenter ? 0.85 : 0.70)
                z: -1
            }

            // 3. Основной 16-bit пергаментный корпус карты
            Rectangle {
                id: cardStock
                anchors.fill: parent
                color: slotRoot.isCenter ? fan.cParchment : fan.cParchmentMid
                border.width: fan.px
                border.color: slotRoot.isCenter ? fan.cGoldSpec : "#7d6847"

                // Внешняя тёмная пиксельная обводка для чёткого силуэта
                Rectangle {
                    anchors.fill: parent
                    anchors.margins: -fan.px
                    color: "transparent"
                    border.width: fan.px
                    border.color: fan.cObsidian
                    z: -1
                }

                // Верхняя/левая светлая и нижняя/правая тёмная фаска пергамента
                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.leftMargin: fan.px
                    anchors.rightMargin: fan.px
                    anchors.topMargin: fan.px
                    height: fan.px
                    color: fan.cIvory
                }
                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.leftMargin: fan.px
                    anchors.rightMargin: fan.px
                    anchors.bottomMargin: fan.px
                    height: fan.px
                    color: fan.cParchmentEdge
                }

                // Внутренняя тонкая гравированная рамка карты
                Rectangle {
                    anchors.fill: parent
                    anchors.margins: fan.px * 2
                    color: "transparent"
                    border.width: Math.max(1, Math.floor(fan.px * 0.5))
                    border.color: slotRoot.isCenter ? fan.cGold : Qt.alpha(fan.cInk, 0.58)
                }

                // Внутренняя область обложки обоев в высоком разрешении
                Item {
                    id: artFrame
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.bottom: nameplateBox.top
                    anchors.leftMargin: fan.px * 4
                    anchors.rightMargin: fan.px * 4
                    anchors.topMargin: fan.px * 5
                    anchors.bottomMargin: fan.px * 3

                    Rectangle {
                        anchors.fill: parent
                        color: fan.cPanel
                        clip: true

                        Image {
                            id: cardImg
                            anchors.fill: parent
                            source: slotRoot.cardArtSrc
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            cache: true
                            smooth: true
                            mipmap: true
                            // Ландшафтный sourceSize (960x640..1920x1200) — убирает мыло на 16:9 фото
                            sourceSize: Qt.size(fan.wall.cardSourceWidth, fan.wall.cardSourceHeight)
                        }

                        // Пиксельная заглушка при загрузке или отсутствии превью
                        Item {
                            anchors.fill: parent
                            visible: cardImg.status !== Image.Ready

                            Rectangle {
                                anchors.fill: parent
                                color: fan.cPanel
                            }
                            Text {
                                anchors.centerIn: parent
                                text: cardImg.status === Image.Error ? "NO PREVIEW" : "LOADING..."
                                textFormat: Text.PlainText
                                renderType: Text.NativeRendering
                                font.family: fan.pixelFont
                                font.pixelSize: Math.max(8, Math.round(9 * fan.s))
                                font.bold: true
                                color: fan.cGoldDim
                            }
                        }

                        // Лёгкое затемнение неактивных карт для глубины
                        Rectangle {
                            anchors.fill: parent
                            color: fan.cObsidian
                            opacity: slotRoot.isCenter ? 0.0 : (slotRoot.isHovered ? 0.06 : 0.22)
                            Behavior on opacity {
                                enabled: fan.animOk
                                NumberAnimation { duration: fan.wall.dur(140) }
                            }
                        }

                        // Пиксельная рамка картины
                        Rectangle {
                            anchors.fill: parent
                            color: "transparent"
                            border.width: fan.px
                            border.color: slotRoot.isCenter ? fan.cGoldBright : fan.cGoldDim
                        }
                    }

                    // 4 квадратные пиксельные заклёпки по углам картины
                    Repeater {
                        model: [
                            { ax: 0, ay: 0 }, { ax: 1, ay: 0 },
                            { ax: 0, ay: 1 }, { ax: 1, ay: 1 }
                        ]
                        delegate: Rectangle {
                            required property var modelData
                            width: fan.px * 2
                            height: fan.px * 2
                            color: slotRoot.isCenter ? fan.cGoldSpec : fan.cParchment
                            border.width: Math.max(1, Math.floor(fan.px * 0.5))
                            border.color: slotRoot.isCenter ? fan.cBurgundy : fan.cInk
                            x: modelData.ax === 0 ? -Math.floor(fan.px * 0.5) : (artFrame.width - width + Math.floor(fan.px * 0.5))
                            y: modelData.ay === 0 ? -Math.floor(fan.px * 0.5) : (artFrame.height - height + Math.floor(fan.px * 0.5))
                        }
                    }

                    // Пиксельная звёздочка избранного в левом верхнем углу картины
                    Rectangle {
                        visible: slotRoot.isFav
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.margins: fan.px * 2
                        width: fan.px * 8
                        height: fan.px * 8
                        color: Qt.alpha(fan.cBgDeep, 0.86)
                        border.width: Math.max(1, Math.floor(fan.px * 0.5))
                        border.color: fan.cGoldBright

                        Text {
                            anchors.centerIn: parent
                            text: "*"
                            textFormat: Text.PlainText
                            renderType: Text.NativeRendering
                            font.family: fan.pixelFont
                            font.pixelSize: Math.max(9, Math.round(11 * fan.s))
                            font.bold: true
                            color: fan.cGoldBright
                        }
                    }

                    // Пиксельный бейдж LIVE в правом нижнем углу картины
                    Rectangle {
                        visible: Boolean(slotRoot.cardItem && (slotRoot.cardItem.isVideo || slotRoot.cardItem.isAnimated))
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.margins: fan.px * 2
                        width: liveRow.implicitWidth + fan.px * 4
                        height: Math.max(fan.px * 7, liveLbl.implicitHeight + fan.px * 2)
                        color: Qt.alpha(fan.cBgDeep, 0.90)
                        border.width: Math.max(1, Math.floor(fan.px * 0.5))
                        border.color: fan.cLive

                        Row {
                            id: liveRow
                            anchors.centerIn: parent
                            spacing: fan.px

                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: fan.px * 2
                                height: fan.px * 2
                                color: fan.cLive
                            }

                            Text {
                                id: liveLbl
                                anchors.verticalCenter: parent.verticalCenter
                                text: "LIVE"
                                textFormat: Text.PlainText
                                renderType: Text.NativeRendering
                                font.family: fan.pixelFont
                                font.pixelSize: Math.max(7, Math.round(8 * fan.s))
                                font.bold: true
                                font.letterSpacing: 0.8
                                color: fan.cIvory
                            }
                        }
                    }
                }

                // Нижняя пиксельная пергаментная табличка с названием ("I · 10177")
                Rectangle {
                    id: nameplateBox
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.leftMargin: fan.px * 4
                    anchors.rightMargin: fan.px * 4
                    anchors.bottomMargin: fan.px * 4
                    height: fan.px * 12
                    color: slotRoot.isCenter ? "#f5ebd6" : "#eadbc0"
                    border.width: fan.px
                    border.color: slotRoot.isCenter ? "#7a5d1c" : fan.cInk

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: fan.px
                        color: "transparent"
                        border.width: Math.max(1, Math.floor(fan.px * 0.5))
                        border.color: Qt.alpha(fan.cGoldDim, 0.55)
                    }

                    Text {
                        anchors.fill: parent
                        anchors.leftMargin: fan.px * 3
                        anchors.rightMargin: fan.px * 3
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        text: slotRoot.cardItem ? (fan.toRoman(slotRoot.wallIdx + 1) + " - " + fan.shortCardTitle(slotRoot.cardItem)) : ""
                        textFormat: Text.PlainText
                        renderType: Text.NativeRendering
                        font.family: fan.pixelFont
                        font.pixelSize: Math.max(8, Math.round(9 * fan.s))
                        font.bold: true
                        font.letterSpacing: 0.6 * fan.s
                        color: fan.cInk
                        elide: Text.ElideRight
                    }
                }

                // 4. Пиксельный картуш с римской цифрой сверху (на 6 боковых картах)
                Rectangle {
                    visible: !slotRoot.isCenter
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: parent.top
                    anchors.topMargin: fan.px
                    width: Math.max(fan.px * 14, romanTxt.implicitWidth + fan.px * 6)
                    height: fan.px * 8
                    color: "#f2e5c9"
                    border.width: fan.px
                    border.color: "#4c3610"
                    z: 4

                    Text {
                        id: romanTxt
                        anchors.centerIn: parent
                        text: fan.toRoman(slotRoot.wallIdx + 1)
                        textFormat: Text.PlainText
                        renderType: Text.NativeRendering
                        font.family: fan.pixelFont
                        font.pixelSize: Math.max(8, Math.round(9 * fan.s))
                        font.bold: true
                        color: fan.cInk
                    }
                }

                // 5. ПИКСЕЛЬНЫЕ РУБИНОВЫЕ ЗАСТЁЖКИ ПО БОКАМ АКТИВНОЙ КАРТЫ (0°)
                Repeater {
                    model: slotRoot.isCenter ? [-1, 1] : []
                    delegate: Item {
                        required property int modelData
                        width: fan.px * 5
                        height: fan.px * 5
                        x: modelData < 0 ? -fan.px * 2 : (cardStock.width - fan.px * 3)
                        y: Math.round((cardStock.height * 0.46 - height * 0.5) / fan.px) * fan.px
                        z: 6

                        Rectangle {
                            anchors.fill: parent
                            color: fan.cGoldSpec
                            border.width: Math.max(1, Math.floor(fan.px * 0.5))
                            border.color: fan.cObsidian
                        }
                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: fan.px
                            color: fan.cWaxCrimson
                        }
                        Rectangle {
                            x: fan.px
                            y: fan.px
                            width: fan.px
                            height: fan.px
                            color: "#f497a8"
                        }
                    }
                }

                // 6. 16-BIT ПИКСЕЛЬНЫЙ РЫЦАРСКИЙ ШЛЕМ С ПЛЮМАЖЕМ НАД ЦЕНТРАЛЬНОЙ КАРТОЙ (0°)
                Canvas {
                    id: helmCanvas
                    visible: slotRoot.isCenter
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: parent.top
                    anchors.topMargin: -fan.px * 13
                    width: fan.px * 20
                    height: fan.px * 18
                    z: 8
                    renderStrategy: Canvas.Cooperative
                    Component.onCompleted: requestPaint()
                    onWidthChanged: requestPaint()
                    onHeightChanged: requestPaint()

                    Connections {
                        target: fan
                        function onPxChanged(): void { helmCanvas.requestPaint(); }
                    }

                    onPaint: {
                        if (width <= 0 || height <= 0) return;
                        const ctx = getContext("2d");
                        ctx.imageSmoothingEnabled = false;
                        ctx.clearRect(0, 0, width, height);

                        const p = fan.px;
                        const palette = {
                            "d": "#1a1009",
                            "K": "#0d0c12",
                            "B": "#4c3910",
                            "b": "#8f7222",
                            "G": "#d4af37",
                            "O": "#f6df8f",
                            "R": "#a8293e"
                        };
                        const sprite = [
                            ".........OOOO.......",
                            "........OOGGGGO.....",
                            ".......OGGbbGGGO....",
                            ".......OG....bGGO...",
                            "........RR....bGO...",
                            "......dddddddd......",
                            ".....dOOGOGGbbd.....",
                            "....dOOGGOGGGbbd....",
                            "....dOGGGOGGGbbd....",
                            "....dKKKKOOKKKKd....",
                            "....dOGbKOOKbGbd....",
                            "....dOGGGOOGGGbd....",
                            "....dOGKGOOGKGbd....",
                            "....dOGGGOOGGGbd....",
                            "....dOGbGOOGbGbd....",
                            "...dOOGGGGGGGGbbd...",
                            "...dBBBBBBBBBBBBd...",
                            "....dddddddddddd...."
                        ];

                        for (let r = 0; r < sprite.length; r++) {
                            const row = sprite[r];
                            for (let c = 0; c < row.length; c++) {
                                const ch = row[c];
                                if (ch === ".") continue;
                                ctx.fillStyle = palette[ch] || "#d4af37";
                                ctx.fillRect(c * p, r * p, p, p);
                            }
                        }
                    }
                }

                // 7. 16-BIT БАГРОВАЯ СУРГУЧНАЯ ПЕЧАТЬ В ПРАВОМ ВЕРХНЕМ УГЛУ (0°)
                Canvas {
                    id: sealCanvas
                    visible: slotRoot.isCenter
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.rightMargin: -fan.px * 3
                    anchors.topMargin: fan.px * 2
                    width: fan.px * 14
                    height: fan.px * 14
                    z: 8
                    renderStrategy: Canvas.Cooperative
                    Component.onCompleted: requestPaint()
                    onWidthChanged: requestPaint()
                    onHeightChanged: requestPaint()

                    Connections {
                        target: fan
                        function onPxChanged(): void { sealCanvas.requestPaint(); }
                    }

                    onPaint: {
                        if (width <= 0 || height <= 0) return;
                        const ctx = getContext("2d");
                        ctx.imageSmoothingEnabled = false;
                        ctx.clearRect(0, 0, width, height);

                        const p = fan.px;
                        const palette = {
                            "d": "#1d060b",
                            "S": "#4a0e1a",
                            "W": "#7d1c2e",
                            "L": "#a8293e",
                            "H": "#f8b4c0",
                            "C": "#e598a6"
                        };
                        const sprite = [
                            "....dddddd....",
                            "..ddLLLLLLdd..",
                            ".dLLHWWWWWWdd.",
                            ".dLHWWSSWWWWd.",
                            "dLLWSSCCSSWWdd",
                            "dLWWSWCCWSWWWd",
                            "dLWSSCCCCSSWWd",
                            "dLWSSCCCCSSWWd",
                            "dLWWSWCCWSWWWd",
                            "dWWWSWCCWSWSSd",
                            ".dWWSSSSSSWSd.",
                            ".ddWWWWWSSSWd.",
                            "..ddSSSSSSdd..",
                            "....dddddd...."
                        ];

                        for (let r = 0; r < sprite.length; r++) {
                            const row = sprite[r];
                            for (let c = 0; c < row.length; c++) {
                                const ch = row[c];
                                if (ch === ".") continue;
                                ctx.fillStyle = palette[ch] || "#7d1c2e";
                                ctx.fillRect(c * p, r * p, p, p);
                            }
                        }
                    }
                }
            }

            // 8. Пиксельная градусная отметка под каждой картой (-18° .. 0° .. +18°)
            Item {
                visible: fan.showDegreeMarkers && slotRoot.visible
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: parent.bottom
                anchors.topMargin: Math.round((slotRoot.isCenter ? 14 : 10) * fan.s)
                width: degTxt.implicitWidth + fan.px * 2
                height: degTxt.implicitHeight + fan.px

                Text {
                    x: fan.px
                    y: fan.px
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.horizontalCenterOffset: fan.px * 0.5
                    text: degTxt.text
                    textFormat: Text.PlainText
                    renderType: Text.NativeRendering
                    font.family: fan.pixelFont
                    font.pixelSize: degTxt.font.pixelSize
                    font.bold: true
                    color: fan.cBgDeep
                }

                Text {
                    id: degTxt
                    anchors.centerIn: parent
                    text: slotRoot.modelData === 0 ? "0\u00b0" : ((slotRoot.modelData > 0 ? "+" : "") + (slotRoot.modelData * 6) + "\u00b0")
                    textFormat: Text.PlainText
                    renderType: Text.NativeRendering
                    font.family: fan.pixelFont
                    font.pixelSize: Math.max(9, Math.round((slotRoot.isCenter ? 11.5 : 10) * fan.s))
                    font.bold: true
                    font.letterSpacing: 0.6 * fan.s
                    color: slotRoot.isCenter ? fan.cGoldSpec : Qt.alpha(fan.cIvory, 0.82)
                }
            }

            // Клики: по боковой карте — выбрать в центр, по центральной — применить обои
            MouseArea {
                id: cardMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: (mouse) => {
                    if (!slotRoot.cardItem) return;
                    if (slotRoot.isCenter) {
                        const pt = cardMa.mapToItem(fan.wall.keyScope, mouse.x, mouse.y);
                        const nx = Math.max(0.05, Math.min(0.95, pt.x / Math.max(1, fan.wall.width)));
                        const ny = Math.max(0.05, Math.min(0.95, pt.y / Math.max(1, fan.wall.height)));
                        fan.applyRequested(slotRoot.cardItem, nx.toFixed(2) + "," + ny.toFixed(2));
                    } else {
                        fan.stepBy(slotRoot.modelData);
                    }
                }
                onDoubleClicked: (mouse) => {
                    if (!slotRoot.cardItem) return;
                    if (!slotRoot.isCenter) fan.stepBy(slotRoot.modelData);
                    fan.applyRequested(slotRoot.cardItem, "0.50,0.50");
                }
            }
        }
    }
}