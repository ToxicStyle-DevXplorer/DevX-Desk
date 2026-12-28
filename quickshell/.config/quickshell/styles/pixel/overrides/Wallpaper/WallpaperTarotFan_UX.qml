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

    readonly property int cardW: Math.round(166 * s)

    readonly property int cardH: Math.round(284 * s)

    readonly property real stepX: Math.round(148 * s)



    readonly property color cGold: "#d4af37"

    readonly property color cGoldBright: "#f4dc86"

    readonly property color cGoldSpec: "#f6df8f"

    readonly property color cGoldDim: "#8f7222"

    readonly property color cBurgundy: "#5c1a28"

    readonly property color cWaxCrimson: "#7d1c2e"

    readonly property color cObsidian: "#0d0c12"

    readonly property color cIvory: "#f5ebd6"

    readonly property color cParchment: "#efe2c6"

    readonly property color cParchmentMid: "#e0d2b6"

    readonly property color cParchmentEdge: "#cbb893"

    readonly property color cInk: "#2a1a12"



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

        return raw.length > 18 ? (raw.slice(0, 17) + "\u2026") : raw;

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

        duration: fan.wall.dur(280)

        easing.type: Easing.OutCubic

    }



    SequentialAnimation {

        id: applyGlowAnim

        NumberAnimation { target: fan; property: "applyGlow"; to: 1.0; duration: fan.wall.dur(90); easing.type: Easing.OutQuad }

        NumberAnimation { target: fan; property: "applyGlow"; to: 0.0; duration: fan.wall.dur(220); easing.type: Easing.OutCubic }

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



    // Пустое состояние (если категория или поиск ничего не нашли)

    Item {

        visible: !fan.wall.wallpapers || fan.wall.wallpapers.length === 0

        anchors.centerIn: parent

        width: Math.round(360 * fan.s)

        height: Math.round(110 * fan.s)



        Text {

            anchors.centerIn: parent

            text: fan.wall.isScanning ? "ILLUMINATING ARCHIVE\u2026" : "NO CARDS MATCH THIS FILTER"

            textFormat: Text.PlainText

            renderType: Text.QtRendering

            font.family: fan.serifFont

            font.pixelSize: Math.max(11, Math.round(13 * fan.s))

            font.letterSpacing: 2.2 * fan.s

            color: Qt.alpha(fan.cIvory, 0.78)

        }

    }



    // =========================================================================

    // ВЕЕР ИЗ 7 ТАРО-КАРТ (-18°, -12°, -6°, 0°, +6°, +12°, +18°)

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



            // 1. Тёплое музейное золотое свечение за центральной активной картой (0°)

            Canvas {

                id: heroHaloCanvas

                visible: slotRoot.isCenter && !fan.wall.perfMode

                anchors.centerIn: parent

                width: parent.width + Math.round(64 * fan.s)

                height: parent.height + Math.round(64 * fan.s)

                z: -2

                opacity: 0.78 + fan.applyGlow * 0.22

                renderStrategy: Canvas.Cooperative

                Component.onCompleted: requestPaint()

                onWidthChanged: requestPaint()

                onHeightChanged: requestPaint()



                onPaint: {

                    if (width <= 0 || height <= 0) return;

                    const ctx = getContext("2d");

                    ctx.clearRect(0, 0, width, height);

                    const cx = width * 0.5;

                    const cy = height * 0.5;

                    const rMax = Math.max(width, height) * 0.52;

                    const g = ctx.createRadialGradient(cx, cy, width * 0.22, cx, cy, rMax);

                    g.addColorStop(0.00, "rgba(246, 223, 143, 0.52)");

                    g.addColorStop(0.42, "rgba(212, 175, 55, 0.26)");

                    g.addColorStop(0.75, "rgba(183, 143, 44, 0.08)");

                    g.addColorStop(1.00, "rgba(212, 175, 55, 0.00)");

                    ctx.fillStyle = g;

                    ctx.fillRect(0, 0, width, height);

                }

            }



            // 2. Мягкая тень под картой (обсидиан)

            Rectangle {

                anchors.fill: parent

                anchors.topMargin: Math.round(6 * fan.s)

                anchors.leftMargin: Math.round(3 * fan.s)

                anchors.rightMargin: Math.round(-5 * fan.s)

                anchors.bottomMargin: Math.round(-7 * fan.s)

                radius: Math.round(6 * fan.s)

                color: Qt.alpha(fan.cObsidian, slotRoot.isCenter ? 0.62 : 0.48)

                z: -1

            }



            // 3. Основной пергаментный корпус Таро-карты (aged cotton-rag cardstock)

            Rectangle {

                id: cardStock

                anchors.fill: parent

                radius: Math.round(5 * fan.s)

                border.width: slotRoot.isCenter ? Math.max(2, Math.round(2.4 * fan.s)) : Math.max(1, Math.round(1.3 * fan.s))

                border.color: slotRoot.isCenter ? fan.cGoldSpec : "#8b7553"



                gradient: Gradient {

                    GradientStop { position: 0.00; color: "#f3e7cd" }

                    GradientStop { position: 0.55; color: "#e6d7b9" }

                    GradientStop { position: 1.00; color: "#d4c19d" }

                }



                // Внешний тонкий сепийный контур (эффект гравированной рамки Таро)

                Rectangle {

                    anchors.fill: parent

                    anchors.margins: Math.round(5 * fan.s)

                    radius: Math.round(2 * fan.s)

                    color: "transparent"

                    border.width: 1

                    border.color: slotRoot.isCenter ? fan.cGold : Qt.alpha(fan.cInk, 0.55)

                }



                // Внутренняя область миниатюры обоев

                Item {

                    id: artFrame

                    anchors.left: parent.left

                    anchors.right: parent.right

                    anchors.top: parent.top

                    anchors.bottom: nameplateBox.top

                    anchors.leftMargin: Math.round(10 * fan.s)

                    anchors.rightMargin: Math.round(10 * fan.s)

                    anchors.topMargin: Math.round(12 * fan.s)

                    anchors.bottomMargin: Math.round(6 * fan.s)



                    Rectangle {

                        anchors.fill: parent

                        color: fan.cObsidian

                        clip: true



                        Image {

                            anchors.fill: parent

                            source: (slotRoot.cardItem && slotRoot.cardItem._fileUrl) ? slotRoot.cardItem._fileUrl : ""

                            fillMode: Image.PreserveAspectCrop

                            asynchronous: true

                            cache: true

                            smooth: true

                            sourceSize: Qt.size(Math.round(fan.cardW * 1.4), Math.round(fan.cardH * 1.2))

                        }



                        // Лёгкое тёплое затемнение неактивных карт для глубины

                        Rectangle {

                            anchors.fill: parent

                            color: fan.cObsidian

                            opacity: slotRoot.isCenter ? 0.0 : (slotRoot.isHovered ? 0.08 : 0.22)

                            Behavior on opacity {

                                enabled: fan.animOk

                                NumberAnimation { duration: fan.wall.dur(140) }

                            }

                        }



                        // Внутренняя тонкая золотая рамка картины

                        Rectangle {

                            anchors.fill: parent

                            color: "transparent"

                            border.width: slotRoot.isCenter ? Math.max(1, Math.round(1.5 * fan.s)) : 1

                            border.color: slotRoot.isCenter ? fan.cGoldBright : Qt.alpha(fan.cGold, 0.72)

                        }

                    }



                    // Четыре миниатюрных золотых ромба по углам рамки картины

                    Repeater {

                        model: [

                            { ax: 0, ay: 0 }, { ax: 1, ay: 0 },

                            { ax: 0, ay: 1 }, { ax: 1, ay: 1 }

                        ]

                        delegate: Rectangle {

                            required property var modelData

                            width: Math.max(4, Math.round(5 * fan.s))

                            height: width

                            rotation: 45

                            color: slotRoot.isCenter ? fan.cGoldSpec : fan.cParchment

                            border.width: 1

                            border.color: slotRoot.isCenter ? fan.cBurgundy : fan.cInk

                            x: modelData.ax === 0 ? -Math.round(width * 0.5) : (artFrame.width - Math.round(width * 0.5))

                            y: modelData.ay === 0 ? -Math.round(height * 0.5) : (artFrame.height - Math.round(height * 0.5))

                        }

                    }



                    // Метка избранного / LIVE в правом нижнем углу картины (если актуально)

                    Rectangle {

                        visible: Boolean(slotRoot.cardItem && (slotRoot.cardItem.isVideo || slotRoot.cardItem.isAnimated))

                        anchors.right: parent.right

                        anchors.bottom: parent.bottom

                        anchors.margins: Math.round(5 * fan.s)

                        width: liveLbl.implicitWidth + Math.round(8 * fan.s)

                        height: Math.round(14 * fan.s)

                        radius: Math.round(2 * fan.s)

                        color: Qt.alpha(fan.cObsidian, 0.78)

                        border.width: 1

                        border.color: fan.cGold



                        Text {

                            id: liveLbl

                            anchors.centerIn: parent

                            text: "LIVE"

                            textFormat: Text.PlainText

                            renderType: Text.QtRendering

                            font.family: fan.serifFont

                            font.pixelSize: Math.max(7, Math.round(8 * fan.s))

                            font.bold: true

                            font.letterSpacing: 1.0

                            color: fan.cGoldBright

                        }

                    }

                }



                // Нижняя пергаментная табличка с названием ("IV · THE WINDMILLS")

                Rectangle {

                    id: nameplateBox

                    anchors.left: parent.left

                    anchors.right: parent.right

                    anchors.bottom: parent.bottom

                    anchors.leftMargin: Math.round(10 * fan.s)

                    anchors.rightMargin: Math.round(10 * fan.s)

                    anchors.bottomMargin: Math.round(9 * fan.s)

                    height: Math.round(24 * fan.s)

                    radius: Math.round(2 * fan.s)

                    color: slotRoot.isCenter ? "#f5ebd6" : "#eadbc0"

                    border.width: 1

                    border.color: slotRoot.isCenter ? "#7a5d1c" : Qt.alpha(fan.cInk, 0.72)



                    Rectangle {

                        anchors.fill: parent

                        anchors.margins: 2

                        color: "transparent"

                        border.width: 1

                        border.color: Qt.alpha(fan.cGoldDim, 0.45)

                    }



                    Text {

                        anchors.fill: parent

                        anchors.leftMargin: Math.round(6 * fan.s)

                        anchors.rightMargin: Math.round(6 * fan.s)

                        horizontalAlignment: Text.AlignHCenter

                        verticalAlignment: Text.AlignVCenter

                        text: slotRoot.cardItem ? (fan.toRoman(slotRoot.wallIdx + 1) + " \u00b7 " + fan.shortCardTitle(slotRoot.cardItem)) : ""

                        textFormat: Text.PlainText

                        renderType: Text.QtRendering

                        font.family: fan.serifFont

                        font.pixelSize: Math.max(8, Math.round(9.5 * fan.s))

                        font.bold: true

                        font.letterSpacing: 0.9 * fan.s

                        color: fan.cInk

                        elide: Text.ElideRight

                    }

                }



                // 4. Овальный картуш с римской цифрой сверху (на 6 боковых неактивных картах)

                Rectangle {

                    visible: !slotRoot.isCenter

                    anchors.horizontalCenter: parent.horizontalCenter

                    anchors.top: parent.top

                    anchors.topMargin: Math.round(3 * fan.s)

                    width: Math.max(Math.round(28 * fan.s), romanTxt.implicitWidth + Math.round(12 * fan.s))

                    height: Math.round(17 * fan.s)

                    radius: Math.round(height * 0.5)

                    color: "#f2e5c9"

                    border.width: 1

                    border.color: "#5b4426"

                    z: 4



                    Text {

                        id: romanTxt

                        anchors.centerIn: parent

                        text: fan.toRoman(slotRoot.wallIdx + 1)

                        textFormat: Text.PlainText

                        renderType: Text.QtRendering

                        font.family: fan.serifFont

                        font.pixelSize: Math.max(8, Math.round(9.5 * fan.s))

                        font.bold: true

                        color: fan.cInk

                    }

                }



                // 5. РУБИНОВО-БОРДОВЫЕ ЗАСТЁЖКИ ПО БОКАМ АКТИВНОЙ КАРТЫ (0°)

                Repeater {

                    model: slotRoot.isCenter ? [-1, 1] : []

                    delegate: Rectangle {

                        required property int modelData

                        width: Math.max(7, Math.round(9 * fan.s))

                        height: width

                        rotation: 45

                        color: fan.cWaxCrimson

                        border.width: Math.max(1, Math.round(1.4 * fan.s))

                        border.color: fan.cGoldSpec

                        x: modelData < 0 ? -Math.round(width * 0.45) : (cardStock.width - Math.round(width * 0.55))

                        y: Math.round(cardStock.height * 0.46 - height * 0.5)

                        z: 6



                        Rectangle {

                            anchors.centerIn: parent

                            width: Math.max(2, Math.round(3 * fan.s))

                            height: width

                            color: "#c8465d"

                        }

                    }

                }



                // 6. ГРАВИРОВАННЫЙ РЫЦАРСКИЙ ШЛЕМ С ПЛЮМАЖЕМ НАД ЦЕНТРАЛЬНОЙ КАРТОЙ (0°)

                Canvas {

                    visible: slotRoot.isCenter

                    anchors.horizontalCenter: parent.horizontalCenter

                    anchors.top: parent.top

                    anchors.topMargin: Math.round(-28 * fan.s)

                    width: Math.round(58 * fan.s)

                    height: Math.round(52 * fan.s)

                    z: 8

                    renderStrategy: Canvas.Cooperative

                    Component.onCompleted: requestPaint()

                    onWidthChanged: requestPaint()

                    onHeightChanged: requestPaint()



                    onPaint: {

                        if (width <= 0 || height <= 0) return;

                        const ctx = getContext("2d");

                        ctx.clearRect(0, 0, width, height);

                        const s = fan.s;

                        const cx = width * 0.5;

                        const baseY = height * 0.86;



                        // Плюмаж (перья, развевающиеся вверх и вправо)

                        const plumeG = ctx.createLinearGradient(cx, baseY - 40 * s, cx + 22 * s, baseY - 22 * s);

                        plumeG.addColorStop(0.0, "#f6df8f");

                        plumeG.addColorStop(0.55, "#d4af37");

                        plumeG.addColorStop(1.0, "#8f7222");

                        ctx.fillStyle = plumeG;

                        ctx.strokeStyle = "#3a2510";

                        ctx.lineWidth = Math.max(0.8, 1.0 * s);

                        ctx.beginPath();

                        ctx.moveTo(cx - 2 * s, baseY - 28 * s);

                        ctx.bezierCurveTo(cx - 4 * s, baseY - 44 * s, cx + 16 * s, baseY - 46 * s, cx + 24 * s, baseY - 30 * s);

                        ctx.bezierCurveTo(cx + 16 * s, baseY - 33 * s, cx + 8 * s, baseY - 30 * s, cx + 6 * s, baseY - 24 * s);

                        ctx.closePath();

                        ctx.fill();

                        ctx.stroke();



                        // Металлический градиент шлема (античная латунь/сталь)

                        const helmG = ctx.createLinearGradient(cx - 14 * s, baseY - 28 * s, cx + 14 * s, baseY);

                        helmG.addColorStop(0.00, "#4c3910");

                        helmG.addColorStop(0.28, "#b78f2c");

                        helmG.addColorStop(0.50, "#f6df8f");

                        helmG.addColorStop(0.74, "#9a7622");

                        helmG.addColorStop(1.00, "#38280b");



                        // Купол шлема и воротник-горжет

                        ctx.fillStyle = helmG;

                        ctx.strokeStyle = "#2a1a12";

                        ctx.lineWidth = Math.max(1.0, 1.3 * s);

                        ctx.beginPath();

                        ctx.moveTo(cx - 13 * s, baseY - 2 * s);

                        ctx.lineTo(cx - 12 * s, baseY - 18 * s);

                        ctx.quadraticCurveTo(cx - 11 * s, baseY - 31 * s, cx, baseY - 32 * s);

                        ctx.quadraticCurveTo(cx + 11 * s, baseY - 31 * s, cx + 12 * s, baseY - 18 * s);

                        ctx.lineTo(cx + 13 * s, baseY - 2 * s);

                        ctx.quadraticCurveTo(cx, baseY + 4 * s, cx - 13 * s, baseY - 2 * s);

                        ctx.closePath();

                        ctx.fill();

                        ctx.stroke();



                        // Забрало с центральным ребром и прорезью для глаз

                        ctx.beginPath();

                        ctx.moveTo(cx - 11 * s, baseY - 17 * s);

                        ctx.lineTo(cx, baseY - 14 * s);

                        ctx.lineTo(cx + 11 * s, baseY - 17 * s);

                        ctx.lineWidth = Math.max(1.4, 2.0 * s);

                        ctx.strokeStyle = "#1b1008";

                        ctx.stroke();



                        ctx.beginPath();

                        ctx.moveTo(cx, baseY - 31 * s);

                        ctx.lineTo(cx, baseY + 1 * s);

                        ctx.lineWidth = Math.max(0.9, 1.1 * s);

                        ctx.strokeStyle = "#f6df8f";

                        ctx.stroke();



                        // Вентиляционные насечки на забрале

                        ctx.fillStyle = "#23140b";

                        for (let v = 0; v < 3; v++) {

                            ctx.fillRect(cx - 8 * s + v * 2.2 * s, baseY - 11 * s + v * 1.2 * s, 1.3 * s, 3.2 * s);

                            ctx.fillRect(cx + 6.5 * s - v * 2.2 * s, baseY - 11 * s + v * 1.2 * s, 1.3 * s, 3.2 * s);

                        }

                    }

                }



                // 7. ГЛЯНЦЕВАЯ БАГРОВАЯ СУРГУЧНАЯ ПЕЧАТЬ В ПРАВОМ ВЕРХНЕМ УГЛУ (0°)

                Canvas {

                    visible: slotRoot.isCenter

                    anchors.right: parent.right

                    anchors.top: parent.top

                    anchors.rightMargin: Math.round(-6 * fan.s)

                    anchors.topMargin: Math.round(6 * fan.s)

                    width: Math.round(36 * fan.s)

                    height: Math.round(36 * fan.s)

                    z: 8

                    renderStrategy: Canvas.Cooperative

                    Component.onCompleted: requestPaint()

                    onWidthChanged: requestPaint()

                    onHeightChanged: requestPaint()



                    onPaint: {

                        if (width <= 0 || height <= 0) return;

                        const ctx = getContext("2d");

                        ctx.clearRect(0, 0, width, height);

                        const s = fan.s;

                        const cx = width * 0.5;

                        const cy = height * 0.5;

                        const baseR = width * 0.42;



                        // Мягкая тень под печатью

                        ctx.fillStyle = "rgba(13, 12, 18, 0.45)";

                        ctx.beginPath();

                        ctx.arc(cx + 1.5 * s, cy + 2 * s, baseR, 0, Math.PI * 2);

                        ctx.fill();



                        // Неровный органический край расплавленного сургуча

                        const waxG = ctx.createRadialGradient(cx - 4 * s, cy - 4 * s, 2 * s, cx, cy, baseR * 1.1);

                        waxG.addColorStop(0.00, "#a8293e");

                        waxG.addColorStop(0.45, "#7d1c2e");

                        waxG.addColorStop(0.85, "#54111e");

                        waxG.addColorStop(1.00, "#380a13");

                        ctx.fillStyle = waxG;

                        ctx.beginPath();

                        const pts = 24;

                        for (let i = 0; i <= pts; i++) {

                            const a = (i / pts) * Math.PI * 2;

                            const wobble = 1.0 + Math.sin(i * 3.0) * 0.06 + Math.cos(i * 5.0) * 0.04;

                            const rx = cx + Math.cos(a) * baseR * wobble;

                            const ry = cy + Math.sin(a) * baseR * wobble;

                            if (i === 0) ctx.moveTo(rx, ry);

                            else ctx.lineTo(rx, ry);

                        }

                        ctx.closePath();

                        ctx.fill();



                        // Вдавленное кольцо штампа

                        ctx.strokeStyle = "rgba(42, 8, 15, 0.72)";

                        ctx.lineWidth = Math.max(1.2, 1.6 * s);

                        ctx.beginPath();

                        ctx.arc(cx, cy, baseR * 0.72, 0, Math.PI * 2);

                        ctx.stroke();



                        // Глянцевый верхне-левый блик сургуча

                        ctx.strokeStyle = "rgba(255, 196, 205, 0.42)";

                        ctx.lineWidth = Math.max(1.0, 1.3 * s);

                        ctx.beginPath();

                        ctx.arc(cx, cy, baseR * 0.78, Math.PI * 1.05, Math.PI * 1.65);

                        ctx.stroke();



                        // Тиснёный геральдический крест/звезда внутри печати

                        ctx.strokeStyle = "rgba(244, 190, 195, 0.36)";

                        ctx.lineWidth = Math.max(0.9, 1.1 * s);

                        ctx.beginPath();

                        ctx.moveTo(cx, cy - baseR * 0.38);

                        ctx.lineTo(cx, cy + baseR * 0.38);

                        ctx.moveTo(cx - baseR * 0.38, cy);

                        ctx.lineTo(cx + baseR * 0.38, cy);

                        ctx.stroke();

                    }

                }

            }



            // 8. Градусная отметка угла под каждой картой (-18°, -12°, -6°, 0°, +6°, +12°, +18°)

            Text {

                visible: fan.showDegreeMarkers && slotRoot.visible

                anchors.horizontalCenter: parent.horizontalCenter

                anchors.top: parent.bottom

                anchors.topMargin: Math.round((slotRoot.isCenter ? 14 : 10) * fan.s)

                text: slotRoot.modelData === 0 ? "0\u00b0" : ((slotRoot.modelData > 0 ? "+" : "") + (slotRoot.modelData * 6) + "\u00b0")

                textFormat: Text.PlainText

                renderType: Text.QtRendering

                font.family: fan.serifFont

                font.pixelSize: Math.max(9, Math.round((slotRoot.isCenter ? 12 : 10.5) * fan.s))

                font.weight: slotRoot.isCenter ? Font.Bold : Font.DemiBold

                font.letterSpacing: 0.8 * fan.s

                color: slotRoot.isCenter ? fan.cGoldSpec : Qt.alpha(fan.cIvory, 0.78)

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

