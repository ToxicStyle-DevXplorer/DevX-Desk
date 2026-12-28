pragma ComponentBehavior: Bound



import QtQuick

import QtQuick.Layouts



Item {

    id: hdr



    required property var wall

    required property string serifFont

    property alias searchInput: searchInput

    property real uiScale: 1.0



    readonly property real s: uiScale

    readonly property color cGold: "#d4af37"

    readonly property color cGoldBright: "#f4dc86"

    readonly property color cGoldDim: "#8f7222"

    readonly property color cBurgundy: "#5c1a28"

    readonly property color cWaxCrimson: "#7d1c2e"

    readonly property color cObsidian: "#0d0c12"

    readonly property color cIvory: "#f5ebd6"



    readonly property string activeTitle: {

        const it = wall.activeItem;

        if (!it) return wall.isScanning ? "SCANNING ARCHIVE" : "NO WALLPAPERS";

        return it._cleanName || ((it.path || "").split("/").pop().replace(/\.[^/.]+$/, "").replace(/[_\-]+/g, " ").toUpperCase());

    }



    function aspectRatioLabel(w: int, h: int): string {

        if (w <= 0 || h <= 0) return "";

        const ratio = w / h;

        if (Math.abs(ratio - 16 / 9) < 0.08) return "16:9";

        if (Math.abs(ratio - 16 / 10) < 0.08) return "16:10";

        if (Math.abs(ratio - 21 / 9) < 0.14) return "21:9";

        if (Math.abs(ratio - 4 / 3) < 0.08) return "4:3";

        if (Math.abs(ratio - 3 / 2) < 0.08) return "3:2";

        return (Math.round(ratio * 10) / 10).toString() + ":1";

    }



    readonly property string metaLine: {

        if (wall.confirmDelete) return "PRESS DEL / X AGAIN TO TRASH  \u00b7  ESC TO CANCEL";

        if (wall.statusFlashText !== "") return wall.statusFlashText;

        const it = wall.activeItem;

        if (!it) return "ARCHIVE READY";

        const parts = [];

        if (it.w > 0 && it.h > 0) parts.push(it.w + "\u00d7" + it.h);

        const rInfo = wall.resolutionMeta(it.w, it.h);

        if (rInfo && rInfo.tag) parts.push(rInfo.tag);

        if (it.isVideo) parts.push("LIVE VIDEO");

        else if (it.isAnimated) parts.push("ANIMATED");

        else parts.push("GOLDEN HOUR");

        const ar = aspectRatioLabel(it.w, it.h);

        if (ar !== "") parts.push(ar);

        return parts.join("  \u00b7  ");

    }



    readonly property string activeCatId: {

        if (wall.selectedCategory && wall.selectedCategory !== "all") return wall.selectedCategory;

        return "all";

    }



    readonly property var categoryModel: [

        { id: "all",     label: "ALL",     yOff: 4,  rot: -2.6 },

        { id: "castles", label: "CASTLES", yOff: 1,  rot: -1.1 },

        { id: "mages",   label: "MAGES",   yOff: 0,  rot:  0.0 },

        { id: "forests", label: "FORESTS", yOff: 1,  rot:  1.1 },

        { id: "night",   label: "NIGHT",   yOff: 4,  rot:  2.6 }

    ]



    function selectCategory(catId: string): void {

        if (catId === "all") {

            wall.selectedCategory = "all";

            wall.onlyFavorites = false;

            wall.mediaFilter = "all";

            wall.selectedClusterHex = "";

            wall.searchOpen = false;

            wall.searchQuery = "";

        } else {

            wall.selectedCategory = (wall.selectedCategory === catId) ? "all" : catId;

            wall.onlyFavorites = false;

            wall.mediaFilter = "all";

            wall.searchOpen = false;

        }

        wall.keyScope.forceActiveFocus();

    }



    width: Math.min(parent ? parent.width : 1280, Math.round(980 * s))

    implicitHeight: col.implicitHeight

    height: implicitHeight



    Column {

        id: col

        anchors.top: parent.top

        anchors.horizontalCenter: parent.horizontalCenter

        spacing: Math.round(4 * hdr.s)



        // =====================================================================

        // 1. ПАРЯЩАЯ БАРХАТНАЯ БОРДОВО-ЗОЛОТАЯ ГЕРАЛЬДИЧЕСКАЯ ЛЕНТА-БАННЕР

        // =====================================================================

        Item {

            id: ribbonBox

            anchors.horizontalCenter: parent.horizontalCenter

            readonly property real maxTitleW: Math.round(520 * hdr.s)

            readonly property real measuredW: Math.min(maxTitleW, Math.max(240 * hdr.s, titleText.implicitWidth + 52 * hdr.s))

            width: measuredW + Math.round(280 * hdr.s)

            height: Math.round(104 * hdr.s)



            Canvas {

                id: ribbonCanvas

                anchors.fill: parent

                renderStrategy: Canvas.Cooperative

                Component.onCompleted: requestPaint()

                onWidthChanged: requestPaint()

                onHeightChanged: requestPaint()



                onPaint: {

                    if (width <= 0 || height <= 0) return;

                    const ctx = getContext("2d");

                    ctx.clearRect(0, 0, width, height);



                    const s = hdr.s;

                    const cx = width * 0.5;

                    const topY = 30 * s;

                    const ribH = 44 * s;

                    const arch = 11 * s;

                    const bodyHalf = Math.max(120 * s, (width - 244 * s) * 0.5);



                    // Металлический градиент античного золота для филиграни и рамок

                    const goldGrad = ctx.createLinearGradient(cx - bodyHalf - 110 * s, topY - 16 * s, cx + bodyHalf + 110 * s, topY + ribH + 22 * s);

                    goldGrad.addColorStop(0.00, "#7a5d1c");

                    goldGrad.addColorStop(0.18, "#d4af37");

                    goldGrad.addColorStop(0.36, "#f6df8f");

                    goldGrad.addColorStop(0.50, "#d4af37");

                    goldGrad.addColorStop(0.66, "#f6df8f");

                    goldGrad.addColorStop(0.84, "#b78f2c");

                    goldGrad.addColorStop(1.00, "#6e5317");



                    function drawRubyBud(bx, by, r) {

                        ctx.save();

                        ctx.beginPath();

                        ctx.ellipse(bx, by, r * 1.15, r * 0.78, 0, 0, Math.PI * 2);

                        ctx.fillStyle = "#7d1c2e";

                        ctx.fill();

                        ctx.strokeStyle = "#f4dc86";

                        ctx.lineWidth = Math.max(0.8, 1.0 * s);

                        ctx.stroke();

                        ctx.fillStyle = "rgba(255, 240, 210, 0.72)";

                        ctx.beginPath();

                        ctx.arc(bx - r * 0.3, by - r * 0.2, Math.max(0.8, r * 0.25), 0, Math.PI * 2);

                        ctx.fill();

                        ctx.restore();

                    }



                    // 1.1. Симметричные ласточкины хвосты и ажурные завитки Art Nouveau по бокам

                    for (let side = -1; side <= 1; side += 2) {

                        ctx.save();

                        ctx.translate(cx, topY + ribH * 0.5);

                        ctx.scale(side, 1);

                        ctx.lineCap = "round";

                        ctx.lineJoin = "round";



                        const tailX = bodyHalf - 8 * s;



                        // Задняя теневая складка ленты

                        ctx.beginPath();

                        ctx.moveTo(tailX - 4 * s, 10 * s);

                        ctx.lineTo(tailX + 18 * s, 16 * s);

                        ctx.lineTo(tailX + 8 * s, 32 * s);

                        ctx.lineTo(tailX - 10 * s, 26 * s);

                        ctx.closePath();

                        ctx.fillStyle = "#3b280b";

                        ctx.fill();



                        // Изогнутый золотой ласточкин хвост

                        ctx.beginPath();

                        ctx.moveTo(tailX + 2 * s, 6 * s);

                        ctx.quadraticCurveTo(tailX + 34 * s, 4 * s, tailX + 58 * s, 16 * s);

                        ctx.lineTo(tailX + 42 * s, 26 * s);

                        ctx.lineTo(tailX + 56 * s, 38 * s);

                        ctx.quadraticCurveTo(tailX + 26 * s, 36 * s, tailX - 2 * s, 28 * s);

                        ctx.closePath();

                        const tailG = ctx.createLinearGradient(tailX, 6 * s, tailX + 58 * s, 38 * s);

                        tailG.addColorStop(0.00, "#664c16");

                        tailG.addColorStop(0.32, "#c89f32");

                        tailG.addColorStop(0.55, "#f4dc86");

                        tailG.addColorStop(0.82, "#a17d24");

                        tailG.addColorStop(1.00, "#5c4312");

                        ctx.fillStyle = tailG;

                        ctx.fill();

                        ctx.strokeStyle = "#f4dc86";

                        ctx.lineWidth = Math.max(0.9, 1.15 * s);

                        ctx.stroke();



                        // Пышная филигрань аканта и завитки сверху/сбоку от ленты

                        ctx.strokeStyle = goldGrad;

                        ctx.lineWidth = Math.max(1.2, 1.8 * s);

                        ctx.beginPath();

                        ctx.moveTo(bodyHalf - 4 * s, -4 * s);

                        ctx.bezierCurveTo(bodyHalf + 26 * s, -24 * s, bodyHalf + 68 * s, -28 * s, bodyHalf + 88 * s, -12 * s);

                        ctx.bezierCurveTo(bodyHalf + 104 * s, 2 * s, bodyHalf + 86 * s, 22 * s, bodyHalf + 68 * s, 12 * s);

                        ctx.bezierCurveTo(bodyHalf + 56 * s, 5 * s, bodyHalf + 64 * s, -8 * s, bodyHalf + 76 * s, -4 * s);

                        ctx.stroke();



                        // Верхний летящий усик к центру короны

                        ctx.lineWidth = Math.max(1.0, 1.45 * s);

                        ctx.beginPath();

                        ctx.moveTo(bodyHalf - 34 * s, -14 * s);

                        ctx.bezierCurveTo(bodyHalf - 6 * s, -34 * s, bodyHalf + 30 * s, -34 * s, bodyHalf + 52 * s, -18 * s);

                        ctx.stroke();



                        // Нижний завиток под ласточкиным хвостом

                        ctx.lineWidth = Math.max(0.9, 1.25 * s);

                        ctx.beginPath();

                        ctx.moveTo(bodyHalf + 28 * s, 32 * s);

                        ctx.bezierCurveTo(bodyHalf + 52 * s, 44 * s, bodyHalf + 84 * s, 38 * s, bodyHalf + 92 * s, 20 * s);

                        ctx.stroke();



                        // Коронные ветви от верхнего апекса

                        ctx.lineWidth = Math.max(1.0, 1.35 * s);

                        ctx.beginPath();

                        ctx.moveTo(10 * s, -30 * s);

                        ctx.bezierCurveTo(36 * s, -42 * s, 68 * s, -34 * s, 96 * s, -20 * s);

                        ctx.stroke();



                        // Рубиново-бордовые бутоны и золотые ягодки в завитках

                        drawRubyBud(bodyHalf + 76 * s, -18 * s, 4.2 * s);

                        drawRubyBud(bodyHalf + 84 * s, 22 * s, 3.4 * s);



                        ctx.fillStyle = "#f4dc86";

                        ctx.beginPath();

                        ctx.arc(bodyHalf + 52 * s, -18 * s, 2.0 * s, 0, Math.PI * 2);

                        ctx.arc(bodyHalf + 92 * s, 20 * s, 1.8 * s, 0, Math.PI * 2);

                        ctx.arc(96 * s, -20 * s, 1.9 * s, 0, Math.PI * 2);

                        ctx.fill();



                        ctx.restore();

                    }



                    // 1.2. Мягкая объёмная тень под основной лентой

                    ctx.save();

                    ctx.beginPath();

                    ctx.moveTo(cx - bodyHalf, topY + arch + 4 * s);

                    ctx.quadraticCurveTo(cx, topY - arch + 4 * s, cx + bodyHalf, topY + arch + 4 * s);

                    ctx.lineTo(cx + bodyHalf, topY + ribH + arch + 5 * s);

                    ctx.quadraticCurveTo(cx, topY + ribH - arch + 5 * s, cx - bodyHalf, topY + ribH + arch + 5 * s);

                    ctx.closePath();

                    ctx.fillStyle = "rgba(13, 12, 18, 0.52)";

                    ctx.fill();

                    ctx.restore();



                    // 1.3. Основная изогнутая бархатная бордовая лента

                    const velvetGrad = ctx.createLinearGradient(cx - bodyHalf, topY, cx + bodyHalf, topY);

                    velvetGrad.addColorStop(0.00, "#3b0f18");

                    velvetGrad.addColorStop(0.22, "#5c1a28");

                    velvetGrad.addColorStop(0.50, "#752234");

                    velvetGrad.addColorStop(0.78, "#5c1a28");

                    velvetGrad.addColorStop(1.00, "#3b0f18");



                    ctx.beginPath();

                    ctx.moveTo(cx - bodyHalf, topY + arch);

                    ctx.quadraticCurveTo(cx, topY - arch, cx + bodyHalf, topY + arch);

                    ctx.lineTo(cx + bodyHalf, topY + ribH + arch);

                    ctx.quadraticCurveTo(cx, topY + ribH - arch, cx - bodyHalf, topY + ribH + arch);

                    ctx.closePath();

                    ctx.fillStyle = velvetGrad;

                    ctx.fill();



                    // Лёгкий верхний бархатный блик внутри ленты

                    const sheen = ctx.createLinearGradient(cx, topY - arch, cx, topY + ribH + arch);

                    sheen.addColorStop(0.00, "rgba(244, 220, 134, 0.14)");

                    sheen.addColorStop(0.45, "rgba(244, 220, 134, 0.00)");

                    sheen.addColorStop(1.00, "rgba(13, 12, 18, 0.34)");

                    ctx.fillStyle = sheen;

                    ctx.fill();



                    // Внешняя гравированная золотая кайма

                    ctx.lineWidth = Math.max(1.6, 2.2 * s);

                    ctx.strokeStyle = goldGrad;

                    ctx.stroke();



                    // Внутренние тонкие золотые прожилки

                    ctx.beginPath();

                    ctx.moveTo(cx - bodyHalf + 7 * s, topY + arch + 4.5 * s);

                    ctx.quadraticCurveTo(cx, topY - arch + 4.5 * s, cx + bodyHalf - 7 * s, topY + arch + 4.5 * s);

                    ctx.moveTo(cx - bodyHalf + 7 * s, topY + ribH + arch - 4.5 * s);

                    ctx.quadraticCurveTo(cx, topY + ribH - arch - 4.5 * s, cx + bodyHalf - 7 * s, topY + ribH + arch - 4.5 * s);

                    ctx.lineWidth = Math.max(0.75, 0.95 * s);

                    ctx.strokeStyle = "rgba(246, 223, 143, 0.65)";

                    ctx.stroke();



                    // 1.4. Центральный золотой гребень-финиал над вершиной ленты

                    const crestY = topY - arch * 0.55;

                    ctx.save();

                    ctx.translate(cx, crestY);

                    ctx.strokeStyle = goldGrad;

                    ctx.fillStyle = goldGrad;

                    ctx.lineWidth = Math.max(1.0, 1.35 * s);



                    // Центральный остроконечный лепесток-корона

                    ctx.beginPath();

                    ctx.moveTo(0, -16 * s);

                    ctx.quadraticCurveTo(5 * s, -7 * s, 0, 2 * s);

                    ctx.quadraticCurveTo(-5 * s, -7 * s, 0, -16 * s);

                    ctx.fill();



                    // Боковые лепестки финиала

                    for (let side = -1; side <= 1; side += 2) {

                        ctx.beginPath();

                        ctx.moveTo(side * 2 * s, -2 * s);

                        ctx.quadraticCurveTo(side * 12 * s, -12 * s, side * 16 * s, -4 * s);

                        ctx.quadraticCurveTo(side * 10 * s, 2 * s, side * 2 * s, 2 * s);

                        ctx.stroke();

                    }



                    // Рубиновый ромб в сердцевине короны

                    ctx.rotate(Math.PI / 4);

                    ctx.fillStyle = "#7d1c2e";

                    ctx.strokeStyle = "#f6df8f";

                    ctx.lineWidth = Math.max(0.9, 1.1 * s);

                    ctx.fillRect(-3.6 * s, -3.6 * s, 7.2 * s, 7.2 * s);

                    ctx.strokeRect(-3.6 * s, -3.6 * s, 7.2 * s, 7.2 * s);

                    ctx.restore();

                }

            }



            // Тиснёная тень под заголовком

            Text {

                anchors.centerIn: titleText

                anchors.verticalCenterOffset: Math.max(1, Math.round(1.5 * hdr.s))

                width: titleText.width

                horizontalAlignment: Text.AlignHCenter

                text: hdr.activeTitle

                textFormat: Text.PlainText

                renderType: Text.QtRendering

                font.family: hdr.serifFont

                font.pixelSize: Math.max(16, Math.round(25 * hdr.s))

                font.weight: Font.Bold

                font.letterSpacing: 2.8 * hdr.s

                color: "#220a10"

                elide: Text.ElideRight

            }



            // Главный заголовок цвета слоновой кости (#f5ebd6)

            Text {

                id: titleText

                anchors.centerIn: parent

                anchors.verticalCenterOffset: Math.round(2 * hdr.s)

                width: Math.min(ribbonBox.maxTitleW, Math.max(190 * hdr.s, implicitWidth))

                horizontalAlignment: Text.AlignHCenter

                text: hdr.activeTitle

                textFormat: Text.PlainText

                renderType: Text.QtRendering

                font.family: hdr.serifFont

                font.pixelSize: Math.max(16, Math.round(25 * hdr.s))

                font.weight: Font.Bold

                font.letterSpacing: 2.8 * hdr.s

                color: hdr.cIvory

                elide: Text.ElideRight

            }

        }



        // =====================================================================

        // 2. ПОДЗАГОЛОВОК МЕТАДАННЫХ (2560×1440 · GOLDEN HOUR · 16:9)

        // =====================================================================

        Text {

            anchors.horizontalCenter: parent.horizontalCenter

            text: hdr.metaLine

            textFormat: Text.PlainText

            renderType: Text.QtRendering

            font.family: hdr.serifFont

            font.pixelSize: Math.max(9, Math.round(11 * hdr.s))

            font.weight: Font.DemiBold

            font.letterSpacing: 2.0 * hdr.s

            color: hdr.wall.confirmDelete ? "#F43F5E" : Qt.alpha(hdr.cIvory, 0.90)

        }



        // =====================================================================

        // 3. ИЗОГНУТАЯ ДУГА КАТЕГОРИЙ (ALL · CASTLES · MAGES · FORESTS · NIGHT)

        // =====================================================================

        Item {

            id: arcContainer

            anchors.horizontalCenter: parent.horizontalCenter

            width: Math.max(Math.round(540 * hdr.s), catRow.implicitWidth + Math.round(128 * hdr.s))

            height: Math.round(52 * hdr.s)



            Canvas {

                id: arcCanvas

                anchors.fill: parent

                renderStrategy: Canvas.Cooperative

                Component.onCompleted: requestPaint()

                onWidthChanged: requestPaint()

                onHeightChanged: requestPaint()



                onPaint: {

                    if (width <= 0 || height <= 0) return;

                    const ctx = getContext("2d");

                    ctx.clearRect(0, 0, width, height);



                    const s = hdr.s;

                    const cx = width * 0.5;

                    const lineGrad = ctx.createLinearGradient(0, 0, width, 0);

                    lineGrad.addColorStop(0.00, "rgba(143, 114, 34, 0.0)");

                    lineGrad.addColorStop(0.10, "rgba(212, 175, 55, 0.78)");

                    lineGrad.addColorStop(0.50, "rgba(246, 223, 143, 0.92)");

                    lineGrad.addColorStop(0.90, "rgba(212, 175, 55, 0.78)");

                    lineGrad.addColorStop(1.00, "rgba(143, 114, 34, 0.0)");



                    // Верхняя тонкая дуга

                    ctx.strokeStyle = lineGrad;

                    ctx.lineWidth = Math.max(0.9, 1.15 * s);

                    ctx.beginPath();

                    ctx.moveTo(18 * s, 16 * s);

                    ctx.quadraticCurveTo(cx, -2 * s, width - 18 * s, 16 * s);

                    ctx.stroke();



                    // Нижняя тонкая дуга

                    ctx.beginPath();

                    ctx.moveTo(24 * s, 40 * s);

                    ctx.quadraticCurveTo(cx, 22 * s, width - 24 * s, 40 * s);

                    ctx.stroke();



                    // Миниатюрный стилизованный золотой лист у левого края рядом с "ALL"

                    ctx.save();

                    ctx.translate(42 * s, 27 * s);

                    ctx.rotate(-0.22);

                    const leafG = ctx.createLinearGradient(-8 * s, 0, 8 * s, 0);

                    leafG.addColorStop(0.0, "#b78f2c");

                    leafG.addColorStop(0.5, "#f6df8f");

                    leafG.addColorStop(1.0, "#d4af37");

                    ctx.fillStyle = leafG;

                    ctx.beginPath();

                    ctx.moveTo(-7 * s, 1 * s);

                    ctx.quadraticCurveTo(0, -5 * s, 8 * s, -1 * s);

                    ctx.quadraticCurveTo(1 * s, 5 * s, -7 * s, 1 * s);

                    ctx.fill();

                    ctx.strokeStyle = "#4c3910";

                    ctx.lineWidth = 0.7 * s;

                    ctx.beginPath();

                    ctx.moveTo(-6 * s, 1 * s);

                    ctx.lineTo(6 * s, -0.5 * s);

                    ctx.stroke();

                    ctx.restore();



                    // Симметричный филигранный узел-подвеска под нижней дугой по центру

                    ctx.save();

                    ctx.translate(cx, 35 * s);

                    ctx.strokeStyle = "#d4af37";

                    ctx.lineWidth = Math.max(0.9, 1.1 * s);

                    ctx.lineCap = "round";

                    for (let side = -1; side <= 1; side += 2) {

                        ctx.beginPath();

                        ctx.moveTo(0, 0);

                        ctx.bezierCurveTo(side * 10 * s, -2 * s, side * 18 * s, 8 * s, side * 10 * s, 11 * s);

                        ctx.bezierCurveTo(side * 5 * s, 13 * s, side * 2 * s, 7 * s, side * 6 * s, 6 * s);

                        ctx.stroke();

                    }

                    ctx.fillStyle = "#f4dc86";

                    ctx.beginPath();

                    ctx.arc(0, 5 * s, 2.0 * s, 0, Math.PI * 2);

                    ctx.fill();

                    ctx.restore();

                }

            }



            Row {

                id: catRow

                anchors.horizontalCenter: parent.horizontalCenter

                anchors.top: parent.top

                anchors.topMargin: Math.round(10 * hdr.s)

                spacing: Math.round(14 * hdr.s)



                Repeater {

                    model: hdr.categoryModel



                    delegate: Row {

                        id: catEntry

                        required property var modelData

                        required property int index

                        readonly property bool isActive: hdr.activeCatId === modelData.id



                        spacing: Math.round(14 * hdr.s)



                        Item {

                            width: catLabel.implicitWidth + Math.round(10 * hdr.s)

                            height: Math.round(24 * hdr.s)

                            y: Math.round(catEntry.modelData.yOff * hdr.s)

                            rotation: catEntry.modelData.rot



                            Text {

                                id: catLabel

                                anchors.centerIn: parent

                                text: catEntry.modelData.label

                                textFormat: Text.PlainText

                                renderType: Text.QtRendering

                                font.family: hdr.serifFont

                                font.pixelSize: Math.max(9, Math.round(11 * hdr.s))

                                font.weight: catEntry.isActive ? Font.Bold : Font.DemiBold

                                font.letterSpacing: 2.0 * hdr.s

                                color: catEntry.isActive

                                       ? hdr.cIvory

                                       : (catMa.containsMouse ? hdr.cGoldBright : Qt.alpha(hdr.cGoldBright, 0.80))

                            }



                            // Бордовый ромб-самоцвет в золотой оправе строго под активной категорией

                            Rectangle {

                                visible: catEntry.isActive

                                width: Math.max(5, Math.round(6 * hdr.s))

                                height: width

                                rotation: 45

                                color: hdr.cWaxCrimson

                                border.width: 1

                                border.color: hdr.cGoldBright

                                anchors.horizontalCenter: parent.horizontalCenter

                                anchors.bottom: parent.bottom

                                anchors.bottomMargin: Math.round(-6 * hdr.s)

                            }



                            MouseArea {

                                id: catMa

                                anchors.fill: parent

                                hoverEnabled: true

                                cursorShape: Qt.PointingHandCursor

                                onClicked: hdr.selectCategory(catEntry.modelData.id)

                            }

                        }



                        Text {

                            visible: catEntry.index < hdr.categoryModel.length - 1

                            y: Math.round(((catEntry.modelData.yOff + (catEntry.index === 0 || catEntry.index === 3 ? 2 : 0)) * 0.5) * hdr.s)

                            anchors.verticalCenter: parent.verticalCenter

                            text: "\u00b7"

                            textFormat: Text.PlainText

                            renderType: Text.QtRendering

                            font.family: hdr.serifFont

                            font.pixelSize: Math.max(10, Math.round(13 * hdr.s))

                            color: Qt.alpha(hdr.cGold, 0.72)

                        }

                    }

                }

            }

        }



        // =====================================================================

        // 4. СКРЫВАЕМАЯ СТРОКА ПОИСКА (открывается по "/")

        // =====================================================================

        Rectangle {

            anchors.horizontalCenter: parent.horizontalCenter

            visible: hdr.wall.searchOpen || hdr.wall.searchQuery !== ""

            width: Math.round(310 * hdr.s)

            height: Math.round(30 * hdr.s)

            radius: Math.round(15 * hdr.s)

            color: Qt.alpha(hdr.cObsidian, 0.90)

            border.width: 1

            border.color: searchInput.activeFocus ? hdr.cGoldBright : Qt.alpha(hdr.cGold, 0.65)



            RowLayout {

                anchors.fill: parent

                anchors.leftMargin: Math.round(14 * hdr.s)

                anchors.rightMargin: Math.round(12 * hdr.s)

                spacing: 8



                Text {

                    text: "\u2726"

                    textFormat: Text.PlainText

                    renderType: Text.QtRendering

                    font.pixelSize: Math.max(9, Math.round(11 * hdr.s))

                    color: hdr.cGold

                }



                TextInput {

                    id: searchInput

                    Layout.fillWidth: true

                    font.family: hdr.serifFont

                    font.pixelSize: Math.max(10, Math.round(12 * hdr.s))

                    color: hdr.cIvory

                    clip: true

                    selectByMouse: true

                    Component.onCompleted: text = hdr.wall.searchQuery

                    onTextEdited: hdr.wall.searchQuery = text

                    Keys.onEscapePressed: hdr.wall.closeSearchOrPicker()

                    Keys.onReturnPressed: {

                        hdr.wall.keyScope.forceActiveFocus();

                        hdr.wall.applyWallpaper(hdr.wall.activeItem, "0.50,0.50");

                    }

                    Connections {

                        target: hdr.wall

                        function onSearchQueryChanged(): void {

                            if (searchInput.text !== hdr.wall.searchQuery) {

                                searchInput.text = hdr.wall.searchQuery;

                            }

                        }

                    }



                    Text {

                        anchors.fill: parent

                        verticalAlignment: Text.AlignVCenter

                        visible: searchInput.text === ""

                        text: "Search archive..."

                        textFormat: Text.PlainText

                        renderType: Text.QtRendering

                        font.family: hdr.serifFont

                        font.italic: true

                        font.pixelSize: Math.max(9, Math.round(11 * hdr.s))

                        color: Qt.alpha(hdr.cIvory, 0.42)

                    }

                }



                Text {

                    visible: hdr.wall.searchQuery !== ""

                    text: "\u2715"

                    textFormat: Text.PlainText

                    renderType: Text.QtRendering

                    font.pixelSize: Math.max(9, Math.round(10 * hdr.s))

                    color: hdr.cGold

                    MouseArea {

                        anchors.fill: parent

                        anchors.margins: -4

                        cursorShape: Qt.PointingHandCursor

                        onClicked: {

                            hdr.wall.searchQuery = "";

                            searchInput.forceActiveFocus();

                        }

                    }

                }

            }

        }

    }

}

