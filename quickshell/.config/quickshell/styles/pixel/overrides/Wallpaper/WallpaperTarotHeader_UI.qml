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
    readonly property int px: Math.max(2, Math.round(2 * s))
    readonly property string pixelFont: wall.fontPixel || serifFont || "monospace"

    readonly property color cGold: wall.cGold
    readonly property color cGoldBright: wall.cGoldBright
    readonly property color cGoldSpec: wall.cGoldSpec
    readonly property color cGoldDim: wall.cBronzeDark
    readonly property color cBronzeDeep: wall.cBronzeDeep
    readonly property color cBurgundy: wall.cBurgundy
    readonly property color cBurgundyDeep: wall.cBurgundyDeep
    readonly property color cBurgundyLit: wall.cBurgundyLit
    readonly property color cWaxCrimson: wall.cWaxCrimson
    readonly property color cObsidian: wall.cObsidian
    readonly property color cBgDeep: wall.cPixelBgDeep
    readonly property color cPanel: wall.cPixelPanel
    readonly property color cSlate: wall.cPixelSlate
    readonly property color cIvory: wall.cIvory
    readonly property color cStatic: wall.cPixelStatic
    readonly property color cLive: wall.cPixelLive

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
        if (wall.confirmDelete) return "PRESS DEL / X AGAIN TO TRASH  ::  ESC TO CANCEL";
        if (wall.statusFlashText !== "") return wall.statusFlashText;
        const it = wall.activeItem;
        if (!it) return "ARCHIVE READY";
        const parts = [];
        if (it.w > 0 && it.h > 0) parts.push(it.w + "x" + it.h);
        const rInfo = wall.resolutionMeta(it.w, it.h);
        if (rInfo && rInfo.tag) parts.push(rInfo.tag);
        if (it.isVideo) parts.push("LIVE VIDEO");
        else if (it.isAnimated) parts.push("ANIMATED");
        else parts.push("STATIC");
        const ar = aspectRatioLabel(it.w, it.h);
        if (ar !== "") parts.push(ar);
        return parts.join("  |  ");
    }

    readonly property string activeFilterId: wall.mediaFilter || "all"

    readonly property var filterModel: [
        { id: "all",    label: "ALL",    count: wall.totalAllowedCount, accent: hdr.cGoldBright },
        { id: "static", label: "STATIC", count: wall.staticCount,       accent: hdr.cStatic },
        { id: "live",   label: "LIVE",   count: wall.liveCount,         accent: hdr.cLive }
    ]

    function selectMediaFilter(filterId: string): void {
        if (filterId === "all") {
            wall.mediaFilter = "all";
            wall.onlyFavorites = false;
            wall.selectedClusterHex = "";
            wall.searchOpen = false;
            wall.searchQuery = "";
        } else {
            wall.onlyFavorites = false;
            wall.searchOpen = false;
            wall.setMediaFilter(filterId);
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
        spacing: hdr.px * 4

        // =====================================================================
        // 1. 16-BIT ПИКСЕЛЬНЫЙ ГЕРАЛЬДИЧЕСКИЙ БАННЕР-ЛЕНТА
        // =====================================================================
        Item {
            id: ribbonBox
            anchors.horizontalCenter: parent.horizontalCenter
            readonly property int maxTitleW: Math.round(520 * hdr.s)
            readonly property int bodyW: Math.ceil(Math.min(maxTitleW, Math.max(240 * hdr.s, titleText.implicitWidth + 56 * hdr.s)) / hdr.px) * hdr.px
            width: bodyW + hdr.px * 56
            height: hdr.px * 38

            Canvas {
                id: ribbonCanvas
                anchors.fill: parent
                renderStrategy: Canvas.Cooperative
                Component.onCompleted: requestPaint()
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()

                Connections {
                    target: hdr
                    function onPxChanged(): void { ribbonCanvas.requestPaint(); }
                }

                onPaint: {
                    if (width <= 0 || height <= 0) return;
                    const ctx = getContext("2d");
                    ctx.imageSmoothingEnabled = false;
                    ctx.clearRect(0, 0, width, height);

                    const p = hdr.px;
                    const cols = Math.floor(width / p);
                    const cx = Math.floor(cols / 2);
                    const bodyCols = Math.max(60, Math.floor(ribbonBox.bodyW / p));
                    const halfBody = Math.floor(bodyCols / 2);
                    const bx0 = cx - halfBody;
                    const bx1 = bx0 + bodyCols;
                    const by0 = 10;
                    const bh = 22;

                    function rect(gx, gy, gw, gh, col) {
                        if (gw <= 0 || gh <= 0) return;
                        ctx.fillStyle = col;
                        ctx.fillRect(gx * p, gy * p, gw * p, gh * p);
                    }

                    // 1.1. Симметричные пиксельные «ласточкины хвосты» и золотые крылья
                    for (let side = -1; side <= 1; side += 2) {
                        const isLeft = side < 0;
                        function wingRect(offX, gy, gw, gh, col) {
                            const gx = isLeft ? (bx0 - offX - gw) : (bx1 + offX);
                            rect(gx, gy, gw, gh, col);
                        }

                        // Жёсткая тень хвоста
                        wingRect(0, by0 + 6, 20, 14, "#08070d");
                        wingRect(16, by0 + 8, 6, 12, "#08070d");

                        // Складка ленты (тёмная бронза)
                        wingRect(-2, by0 + 18, 5, 5, "#2a1a12");
                        wingRect(0, by0 + 17, 4, 4, "#4c3910");

                        // Тело золотого ласточкиного хвоста (ступенчатый вырез)
                        wingRect(0, by0 + 4, 18, 13, "#8f7222");
                        wingRect(0, by0 + 5, 16, 11, "#d4af37");
                        wingRect(0, by0 + 6, 14, 3,  "#f6df8f");
                        wingRect(0, by0 + 13, 15, 3, "#b78f2c");

                        // Вырез «ласточкин хвост» с края
                        wingRect(14, by0 + 4, 7, 4,  "#d4af37");
                        wingRect(15, by0 + 5, 5, 2,  "#f6df8f");
                        wingRect(14, by0 + 13, 7, 4, "#b78f2c");
                        wingRect(15, by0 + 14, 5, 2, "#d4af37");

                        // Тёмная обводка хвоста
                        wingRect(0, by0 + 3, 21, 1,  "#0d0c12");
                        wingRect(0, by0 + 17, 21, 1, "#0d0c12");

                        // Декоративные пиксель-искры по краям крыла
                        wingRect(23, by0 + 9, 2, 2,  "#f4dc86");
                        wingRect(24, by0 + 10, 1, 1, "#f5ebd6");
                        wingRect(12, by0 + 1, 3, 1,  "#d4af37");
                        wingRect(15, by0 + 0, 2, 1,  "#f6df8f");
                    }

                    // 1.2. Жёсткая пиксельная тень под основным корпусом ленты
                    rect(bx0 + 2, by0 + 2, bodyCols, bh, "#08070d");

                    // 1.3. Внешняя тёмная обводка со срезанными на 1px пиксельными углами
                    rect(bx0 + 1, by0 - 1, bodyCols - 2, bh + 2, "#0d0c12");
                    rect(bx0 - 1, by0 + 1, bodyCols + 2, bh - 2, "#0d0c12");

                    // Золотой корпус рамки
                    rect(bx0 + 1, by0, bodyCols - 2, bh, "#d4af37");
                    rect(bx0, by0 + 1, bodyCols, bh - 2, "#d4af37");

                    // Верхняя и нижняя пиксельная фаска золота
                    rect(bx0 + 2, by0, bodyCols - 4, 1, "#f6df8f");
                    rect(bx0 + 2, by0 + bh - 1, bodyCols - 4, 1, "#8f7222");

                    // Внутренний тёмный контур
                    rect(bx0 + 2, by0 + 2, bodyCols - 4, bh - 4, "#240a11");

                    // Бархатный бордовый центр с 16-bit полосовым градиентом
                    rect(bx0 + 3, by0 + 3, bodyCols - 6, bh - 6, "#5c1a28");
                    rect(bx0 + 3, by0 + 3, bodyCols - 6, 3,      "#6f2031");
                    rect(bx0 + 3, by0 + bh - 6, bodyCols - 6, 3, "#3b0f18");

                    // Боковые золотые штифты внутри ленты
                    rect(bx0 + 5, by0 + 9, 2, 4, "#d4af37");
                    rect(bx0 + 5, by0 + 9, 1, 2, "#f6df8f");
                    rect(bx1 - 7, by0 + 9, 2, 4, "#d4af37");
                    rect(bx1 - 7, by0 + 9, 1, 2, "#f6df8f");

                    // 1.4. Пиксельная золотая корона-гребень с рубином над центром
                    const crown = [
                        "......#......",
                        ".....###.....",
                        ".#..#RRR#..#.",
                        "###.##R##.###",
                        ".###########.",
                        "..##OOOOO##..",
                        "...#######..."
                    ];
                    const cw = crown[0].length;
                    const cStartX = cx - Math.floor(cw / 2);
                    const cStartY = by0 - 6;
                    for (let r = 0; r < crown.length; r++) {
                        for (let c = 0; c < cw; c++) {
                            const ch = crown[r][c];
                            if (ch === ".") continue;
                            let col = "#d4af37";
                            if (ch === "R") col = "#ff4d6d";
                            else if (ch === "O") col = "#f6df8f";
                            else if (r <= 1) col = "#f6df8f";
                            rect(cStartX + c, cStartY + r, 1, 1, col);
                        }
                    }

                    // Тёмные рубиновые точки по углам короны
                    rect(cx, cStartY + 3, 1, 1, "#7d1c2e");
                }
            }

            // Пиксельная тень под заголовком
            Text {
                anchors.centerIn: titleText
                anchors.horizontalCenterOffset: hdr.px
                anchors.verticalCenterOffset: hdr.px
                width: titleText.width
                horizontalAlignment: Text.AlignHCenter
                text: hdr.activeTitle
                textFormat: Text.PlainText
                renderType: Text.NativeRendering
                font.family: hdr.pixelFont
                font.pixelSize: Math.max(14, Math.round(21 * hdr.s))
                font.weight: Font.Bold
                font.letterSpacing: 2.0 * hdr.s
                color: "#1a070c"
                elide: Text.ElideRight
            }

            // Главный заголовок цвета слоновой кости
            Text {
                id: titleText
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: parent.top
                anchors.topMargin: hdr.px * 10 + Math.round((hdr.px * 22 - implicitHeight) * 0.5)
                width: Math.min(ribbonBox.maxTitleW, Math.max(190 * hdr.s, implicitWidth))
                horizontalAlignment: Text.AlignHCenter
                text: hdr.activeTitle
                textFormat: Text.PlainText
                renderType: Text.NativeRendering
                font.family: hdr.pixelFont
                font.pixelSize: Math.max(14, Math.round(21 * hdr.s))
                font.weight: Font.Bold
                font.letterSpacing: 2.0 * hdr.s
                color: hdr.cIvory
                elide: Text.ElideRight
            }
        }

        // =====================================================================
        // 2. ПИКСЕЛЬНАЯ СТРОКА МЕТАДАННЫХ (1920x1080 | FHD | STATIC | 16:9)
        // =====================================================================
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: metaTxt.implicitWidth + hdr.px * 10
            height: metaTxt.implicitHeight + hdr.px * 4
            color: Qt.alpha(hdr.cBgDeep, 0.72)
            border.width: hdr.px
            border.color: hdr.wall.confirmDelete ? "#f43f5e" : Qt.alpha(hdr.cGoldDim, 0.75)

            Text {
                anchors.centerIn: metaTxt
                anchors.horizontalCenterOffset: hdr.px * 0.5
                anchors.verticalCenterOffset: hdr.px * 0.5
                text: hdr.metaLine
                textFormat: Text.PlainText
                renderType: Text.NativeRendering
                font.family: hdr.pixelFont
                font.pixelSize: Math.max(9, Math.round(10 * hdr.s))
                font.bold: true
                font.letterSpacing: 1.4 * hdr.s
                color: hdr.cBgDeep
            }

            Text {
                id: metaTxt
                anchors.centerIn: parent
                text: hdr.metaLine
                textFormat: Text.PlainText
                renderType: Text.NativeRendering
                font.family: hdr.pixelFont
                font.pixelSize: Math.max(9, Math.round(10 * hdr.s))
                font.bold: true
                font.letterSpacing: 1.4 * hdr.s
                color: hdr.wall.confirmDelete ? "#fda4af" : hdr.cIvory
            }
        }

        // =====================================================================
        // 3. ПИКСЕЛЬНАЯ ПАНЕЛЬ ФИЛЬТРОВ (ALL | STATIC | LIVE)
        // =====================================================================
        Item {
            id: filterBarWrap
            anchors.horizontalCenter: parent.horizontalCenter
            width: filterRow.implicitWidth + hdr.px * 26
            height: hdr.px * 20

            // Пиксельные направляющие рельсы и торцевые украшения
            Canvas {
                id: filterRailCanvas
                anchors.fill: parent
                renderStrategy: Canvas.Cooperative
                Component.onCompleted: requestPaint()
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()

                Connections {
                    target: hdr
                    function onPxChanged(): void { filterRailCanvas.requestPaint(); }
                }

                onPaint: {
                    if (width <= 0 || height <= 0) return;
                    const ctx = getContext("2d");
                    ctx.imageSmoothingEnabled = false;
                    ctx.clearRect(0, 0, width, height);

                    const p = hdr.px;
                    const cols = Math.floor(width / p);
                    const rows = Math.floor(height / p);
                    const midY = Math.floor(rows / 2);

                    function rect(gx, gy, gw, gh, col) {
                        if (gw <= 0 || gh <= 0) return;
                        ctx.fillStyle = col;
                        ctx.fillRect(gx * p, gy * p, gw * p, gh * p);
                    }

                    // Тонкие золотые рельсы сверху и снизу
                    rect(8, 1, cols - 16, 1, "rgba(212, 175, 55, 0.72)");
                    rect(12, 0, cols - 24, 1, "rgba(246, 223, 143, 0.35)");
                    rect(8, rows - 3, cols - 16, 1, "rgba(212, 175, 55, 0.72)");
                    rect(12, rows - 2, cols - 24, 1, "rgba(143, 114, 34, 0.45)");

                    // Левый и правый пиксельные орнаменты-наконечники
                    rect(2, midY, 5, 1, "#d4af37");
                    rect(4, midY - 1, 2, 3, "#f6df8f");
                    rect(1, midY, 1, 1, "#f5ebd6");

                    rect(cols - 7, midY, 5, 1, "#d4af37");
                    rect(cols - 6, midY - 1, 2, 3, "#f6df8f");
                    rect(cols - 2, midY, 1, 1, "#f5ebd6");
                }
            }

            Row {
                id: filterRow
                anchors.centerIn: parent
                spacing: hdr.px * 4

                Repeater {
                    model: hdr.filterModel

                    delegate: Item {
                        id: tabItem
                        required property var modelData
                        required property int index

                        readonly property bool isActive: hdr.activeFilterId === modelData.id
                        readonly property color accentCol: modelData.accent

                        width: tabInnerRow.implicitWidth + hdr.px * 10
                        height: hdr.px * 13

                        // Жёсткая пиксельная тень кнопки
                        Rectangle {
                            x: hdr.px
                            y: hdr.px
                            width: parent.width
                            height: parent.height
                            color: hdr.cBgDeep
                        }

                        // Корпус пиксельной вкладки
                        Rectangle {
                            anchors.fill: parent
                            color: tabItem.isActive
                                   ? hdr.cBurgundy
                                   : (tabMa.containsMouse ? hdr.cSlate : Qt.alpha(hdr.cPanel, 0.94))
                            border.width: hdr.px
                            border.color: tabItem.isActive
                                          ? hdr.cGoldBright
                                          : (tabMa.containsMouse ? hdr.cGold : hdr.cGoldDim)

                            // Верхняя светлая фаска для активной вкладки
                            Rectangle {
                                visible: tabItem.isActive
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.leftMargin: hdr.px
                                anchors.rightMargin: hdr.px
                                anchors.topMargin: hdr.px
                                height: hdr.px
                                color: hdr.cBurgundyLit
                            }

                            Row {
                                id: tabInnerRow
                                anchors.centerIn: parent
                                spacing: hdr.px * 3

                                // Квадратный пиксельный индикатор типа
                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: hdr.px * 3
                                    height: hdr.px * 3
                                    color: tabItem.isActive ? tabItem.accentCol : Qt.alpha(tabItem.accentCol, 0.65)
                                    border.width: Math.max(1, Math.floor(hdr.px * 0.5))
                                    border.color: hdr.cObsidian
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: tabItem.modelData.label
                                    textFormat: Text.PlainText
                                    renderType: Text.NativeRendering
                                    font.family: hdr.pixelFont
                                    font.pixelSize: Math.max(9, Math.round(10.5 * hdr.s))
                                    font.bold: true
                                    font.letterSpacing: 1.4 * hdr.s
                                    color: tabItem.isActive
                                           ? hdr.cIvory
                                           : (tabMa.containsMouse ? hdr.cGoldBright : hdr.cGold)
                                }

                                // Пиксельный бейдж-счётчик количества обоев
                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: cntTxt.implicitWidth + hdr.px * 4
                                    height: cntTxt.implicitHeight + hdr.px * 2
                                    color: tabItem.isActive ? hdr.cBurgundyDeep : hdr.cObsidian
                                    border.width: Math.max(1, Math.floor(hdr.px * 0.5))
                                    border.color: tabItem.isActive ? hdr.cGold : hdr.cGoldDim

                                    Text {
                                        id: cntTxt
                                        anchors.centerIn: parent
                                        text: String(tabItem.modelData.count)
                                        textFormat: Text.PlainText
                                        renderType: Text.NativeRendering
                                        font.family: hdr.pixelFont
                                        font.pixelSize: Math.max(8, Math.round(9 * hdr.s))
                                        font.bold: true
                                        color: tabItem.isActive ? hdr.cGoldSpec : hdr.cIvory
                                    }
                                }
                            }
                        }

                        // Пиксельный указатель-самоцвет строго под активным фильтром
                        Rectangle {
                            visible: tabItem.isActive
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.top: parent.bottom
                            anchors.topMargin: hdr.px
                            width: hdr.px * 3
                            height: hdr.px * 3
                            color: hdr.cWaxCrimson
                            border.width: Math.max(1, Math.floor(hdr.px * 0.5))
                            border.color: hdr.cGoldBright
                        }

                        MouseArea {
                            id: tabMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: hdr.selectMediaFilter(tabItem.modelData.id)
                        }
                    }
                }
            }
        }

        // =====================================================================
        // 4. СКРЫВАЕМАЯ 16-BIT СТРОКА ПОИСКА (открывается по "/")
        // =====================================================================
        Item {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: hdr.wall.searchOpen || hdr.wall.searchQuery !== ""
            width: Math.round(320 * hdr.s)
            height: Math.round(30 * hdr.s)

            // Пиксельная тень поля поиска
            Rectangle {
                x: hdr.px
                y: hdr.px
                width: parent.width
                height: parent.height
                color: hdr.cBgDeep
            }

            Rectangle {
                anchors.fill: parent
                color: Qt.alpha(hdr.cPanel, 0.96)
                border.width: hdr.px
                border.color: searchInput.activeFocus ? hdr.cGoldBright : hdr.cGold

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: hdr.px * 5
                    anchors.rightMargin: hdr.px * 4
                    spacing: hdr.px * 3

                    Text {
                        text: ">"
                        textFormat: Text.PlainText
                        renderType: Text.NativeRendering
                        font.family: hdr.pixelFont
                        font.pixelSize: Math.max(10, Math.round(12 * hdr.s))
                        font.bold: true
                        color: hdr.cGoldBright
                    }

                    TextInput {
                        id: searchInput
                        Layout.fillWidth: true
                        font.family: hdr.pixelFont
                        font.pixelSize: Math.max(10, Math.round(11 * hdr.s))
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
                            text: "SEARCH ARCHIVE..."
                            textFormat: Text.PlainText
                            renderType: Text.NativeRendering
                            font.family: hdr.pixelFont
                            font.pixelSize: Math.max(9, Math.round(10 * hdr.s))
                            color: Qt.alpha(hdr.cIvory, 0.42)
                        }
                    }

                    Rectangle {
                        visible: hdr.wall.searchQuery !== ""
                        width: hdr.px * 8
                        height: hdr.px * 8
                        color: clrMa.containsMouse ? hdr.cBurgundy : hdr.cObsidian
                        border.width: Math.max(1, Math.floor(hdr.px * 0.5))
                        border.color: hdr.cGoldDim

                        Text {
                            anchors.centerIn: parent
                            text: "X"
                            textFormat: Text.PlainText
                            renderType: Text.NativeRendering
                            font.family: hdr.pixelFont
                            font.pixelSize: Math.max(8, Math.round(9 * hdr.s))
                            font.bold: true
                            color: hdr.cGoldBright
                        }

                        MouseArea {
                            id: clrMa
                            anchors.fill: parent
                            hoverEnabled: true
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
}