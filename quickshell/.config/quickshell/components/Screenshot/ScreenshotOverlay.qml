import QtQuick
import Quickshell
import Quickshell.Io
import "../../theme"

Item {
    id: root
    focus: true

    signal requestQuit()

    // Режимы: "region", "window", "screen", "color"
    property string mode: "region"

    // Метаданные монитора и окон Hyprland
    property var windowsList: []
    property int imgWidth: 1920
    property int imgHeight: 1080

    // Состояние выделения (в экранных координатах Item)
    property bool hasSelection: false
    property real selX: 0
    property real selY: 0
    property real selW: 0
    property real selH: 0

    // Состояние для режима Window
    property int hoveredWinIdx: -1
    property bool windowLocked: false
    property string activeWinName: ""

    // Состояние для режима Color
    property string pickedHex: "#FFFFFF"
    property color pickedColor: "#FFFFFF"
    property bool colorCanvasReady: false

    // Курсор и перетаскивание
    property real curX: width / 2
    property real curY: height / 2
    property bool pointerInside: false

    // Тип перетаскивания: "none", "create", "move", "nw", "n", "ne", "e", "se", "s", "sw", "w"
    property string dragAction: "none"
    property real dragStartX: 0
    property real dragStartY: 0
    property real origX: 0
    property real origY: 0
    property real origW: 0
    property real origH: 0

    // Палитра из Theme
    readonly property color bgDock: Qt.rgba(Theme.bgElevated.r, Theme.bgElevated.g, Theme.bgElevated.b, 0.94)
    readonly property color borderDock: Theme.borderDefault
    readonly property color accent: Theme.accentPrimary
    readonly property color fg: Theme.textPrimary
    readonly property color fgMuted: Theme.textSecondary
    readonly property bool accentIsLight: (0.299 * accent.r + 0.587 * accent.g + 0.114 * accent.b) > 0.58
    readonly property color onAccentColor: accentIsLight ? "#0B0E14" : "#FFFFFF"

    // Загрузка метаданных окон и размеров монитора
    Process {
        id: metaLoader
        command: ["cat", "/tmp/devx-shot-meta.json"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let obj = JSON.parse(text);
                    root.imgWidth = obj.width || 1920;
                    root.imgHeight = obj.height || 1080;
                    root.windowsList = obj.windows || [];
                } catch (e) {}
            }
        }
    }

    // Запуск backend-действия (capture / edit / ocr / color / cleanup)
    property bool actionRunning: false
    Process {
        id: actionProc
        onExited: root.requestQuit()
    }

    function scaleRectToImage(rx, ry, rw, rh) {
        let sx = root.width > 0 ? (root.imgWidth / root.width) : 1.0;
        let sy = root.height > 0 ? (root.imgHeight / root.height) : 1.0;
        return {
            x: Math.round(rx * sx),
            y: Math.round(ry * sy),
            w: Math.max(1, Math.round(rw * sx)),
            h: Math.max(1, Math.round(rh * sy))
        };
    }

    function executeAction(act) {
        if (root.actionRunning) return;
        let scriptPath = Quickshell.env("HOME") + "/.config/scripts/screenshot_action.py";

        if (act === "cleanup") {
            root.actionRunning = true;
            actionProc.command = ["python3", scriptPath, "--action", "cleanup"];
            actionProc.running = true;
            return;
        }

        if (root.mode === "color") {
            root.actionRunning = true;
            actionProc.command = ["python3", scriptPath, "--action", "color", "--hex", root.pickedHex];
            actionProc.running = true;
            return;
        }

        if (!root.hasSelection || root.selW < 2 || root.selH < 2) {
            noSelFlash.restart();
            return;
        }

        let r = scaleRectToImage(root.selX, root.selY, root.selW, root.selH);
        root.actionRunning = true;
        actionProc.command = [
            "python3", scriptPath,
            "--action", act,
            "--x", String(r.x),
            "--y", String(r.y),
            "--w", String(r.w),
            "--h", String(r.h)
        ];
        actionProc.running = true;
    }

    function switchMode(newMode) {
        mode = newMode;
        dragAction = "none";
        windowLocked = false;
        hoveredWinIdx = -1;
        activeWinName = "";

        if (newMode === "screen") {
            hasSelection = true;
            selX = 0;
            selY = 0;
            selW = root.width;
            selH = root.height;
        } else if (newMode === "window") {
            hasSelection = false;
            updateHoveredWindow(curX, curY);
        } else if (newMode === "color") {
            hasSelection = false;
            samplePixelAt(curX, curY);
        } else {
            // region
            hasSelection = false;
        }
        root.forceActiveFocus();
    }

    function updateHoveredWindow(mx, my) {
        if (root.mode !== "window" || root.windowLocked) return;
        let sx = root.width > 0 ? (root.imgWidth / root.width) : 1.0;
        let sy = root.height > 0 ? (root.imgHeight / root.height) : 1.0;
        let ix = mx * sx;
        let iy = my * sy;

        let found = -1;
        for (let i = 0; i < root.windowsList.length; i++) {
            let w = root.windowsList[i];
            if (ix >= w.x && ix <= w.x + w.w && iy >= w.y && iy <= w.y + w.h) {
                found = i;
                break;
            }
        }
        hoveredWinIdx = found;
        if (found >= 0) {
            let win = root.windowsList[found];
            hasSelection = true;
            selX = win.x / sx;
            selY = win.y / sy;
            selW = win.w / sx;
            selH = win.h / sy;
            activeWinName = win.class || "Window";
        } else {
            hasSelection = false;
            activeWinName = "";
        }
    }

    // Скрытый Canvas для мгновенного чтения цвета пикселя (режим Color)
    Canvas {
        id: pixelProbe
        width: root.imgWidth
        height: root.imgHeight
        visible: false
        readonly property string freezeUrl: "file:///tmp/devx-shot-freeze.png"
        Component.onCompleted: loadImage(freezeUrl)
        onImageLoaded: {
            requestPaint();
        }
        onPaint: {
            if (!isImageLoaded(freezeUrl)) return;
            var ctx = getContext("2d");
            ctx.drawImage(freezeUrl, 0, 0, width, height);
            root.colorCanvasReady = true;
            root.samplePixelAt(root.curX, root.curY);
        }
    }

    function samplePixelAt(mx, my) {
        if (!root.colorCanvasReady) return;
        let sx = root.width > 0 ? (root.imgWidth / root.width) : 1.0;
        let sy = root.height > 0 ? (root.imgHeight / root.height) : 1.0;
        let px = Math.max(0, Math.min(root.imgWidth - 1, Math.round(mx * sx)));
        let py = Math.max(0, Math.min(root.imgHeight - 1, Math.round(my * sy)));
        try {
            let ctx = pixelProbe.getContext("2d");
            let d = ctx.getImageData(px, py, 1, 1).data;
            let r = d[0], g = d[1], b = d[2];
            let hex = "#" + ((1 << 24) + (r << 16) + (g << 8) + b).toString(16).slice(1).toUpperCase();
            root.pickedHex = hex;
            root.pickedColor = Qt.rgba(r / 255.0, g / 255.0, b / 255.0, 1.0);
        } catch (e) {}
    }

    // Определение маркера изменения размера под курсором в режиме Region
    function hitTestHandle(mx, my) {
        if (root.mode !== "region" || !root.hasSelection) return "none";
        let pad = 10;
        let x1 = root.selX, y1 = root.selY;
        let x2 = root.selX + root.selW, y2 = root.selY + root.selH;
        let xm = (x1 + x2) / 2, ym = (y1 + y2) / 2;

        if (Math.abs(mx - x1) <= pad && Math.abs(my - y1) <= pad) return "nw";
        if (Math.abs(mx - x2) <= pad && Math.abs(my - y1) <= pad) return "ne";
        if (Math.abs(mx - x2) <= pad && Math.abs(my - y2) <= pad) return "se";
        if (Math.abs(mx - x1) <= pad && Math.abs(my - y2) <= pad) return "sw";
        if (Math.abs(mx - xm) <= pad && Math.abs(my - y1) <= pad) return "n";
        if (Math.abs(mx - x2) <= pad && Math.abs(my - ym) <= pad) return "e";
        if (Math.abs(mx - xm) <= pad && Math.abs(my - y2) <= pad) return "s";
        if (Math.abs(mx - x1) <= pad && Math.abs(my - ym) <= pad) return "w";

        if (mx > x1 && mx < x2 && my > y1 && my < y2) return "move";
        return "none";
    }

    Component.onCompleted: {
        root.forceActiveFocus();
    }

    // Горячие клавиши: Enter — сфоткать, Esc — выход, 1/2/3/4 — режимы, E — Edit, T — Text OCR
    Keys.onPressed: (e) => {
        if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) {
            root.executeAction("capture");
            e.accepted = true;
        } else if (e.key === Qt.Key_Escape) {
            root.executeAction("cleanup");
            e.accepted = true;
        } else if (e.key === Qt.Key_1) {
            root.switchMode("region");
            e.accepted = true;
        } else if (e.key === Qt.Key_2) {
            root.switchMode("window");
            e.accepted = true;
        } else if (e.key === Qt.Key_3) {
            root.switchMode("screen");
            e.accepted = true;
        } else if (e.key === Qt.Key_4) {
            root.switchMode("color");
            e.accepted = true;
        } else if (e.key === Qt.Key_E) {
            root.executeAction("edit");
            e.accepted = true;
        } else if (e.key === Qt.Key_T) {
            root.executeAction("ocr");
            e.accepted = true;
        } else if (e.key === Qt.Key_Tab) {
            let order = ["region", "window", "screen", "color"];
            let nextIdx = (order.indexOf(root.mode) + 1) % order.length;
            root.switchMode(order[nextIdx]);
            e.accepted = true;
        }
    }

    // 1. Замороженный снимок экрана на весь фон
    Image {
        id: freezeBg
        anchors.fill: parent
        source: "file:///tmp/devx-shot-freeze.png"
        fillMode: Image.Stretch
        cache: false
        asynchronous: false
    }

    // 2. Затемнение вокруг выделенной области (4 прямоугольника, вырез остаётся 100% ярким)
    Item {
        anchors.fill: parent
        visible: !root.actionRunning

        // Полное затемнение, если выделения пока нет
        Rectangle {
            anchors.fill: parent
            visible: !root.hasSelection
            color: Qt.rgba(0.02, 0.03, 0.06, 0.46)
        }

        // Верхняя полоса
        Rectangle {
            visible: root.hasSelection
            x: 0; y: 0
            width: parent.width
            height: Math.max(0, root.selY)
            color: Qt.rgba(0.02, 0.03, 0.06, 0.50)
        }
        // Нижняя полоса
        Rectangle {
            visible: root.hasSelection
            x: 0; y: root.selY + root.selH
            width: parent.width
            height: Math.max(0, parent.height - (root.selY + root.selH))
            color: Qt.rgba(0.02, 0.03, 0.06, 0.50)
        }
        // Левая полоса
        Rectangle {
            visible: root.hasSelection
            x: 0; y: root.selY
            width: Math.max(0, root.selX)
            height: Math.max(0, root.selH)
            color: Qt.rgba(0.02, 0.03, 0.06, 0.50)
        }
        // Правая полоса
        Rectangle {
            visible: root.hasSelection
            x: root.selX + root.selW; y: root.selY
            width: Math.max(0, parent.width - (root.selX + root.selW))
            height: Math.max(0, root.selH)
            color: Qt.rgba(0.02, 0.03, 0.06, 0.50)
        }
    }

    // 3. Полноэкранные пунктирные направляющие перекрестия (как на фото 1)
    Canvas {
        id: crosshairGuides
        anchors.fill: parent
        visible: !root.actionRunning && root.pointerInside && root.dragAction === "none" && (root.mode === "region" || root.mode === "color")
        property real mx: root.curX
        property real my: root.curY
        onMxChanged: requestPaint()
        onMyChanged: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onPaint: {
            var ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);
            ctx.strokeStyle = "rgba(255, 255, 255, 0.34)";
            ctx.lineWidth = 1;
            ctx.setLineDash([4, 4]);

            // Вертикальная линия
            ctx.beginPath();
            ctx.moveTo(Math.round(mx) + 0.5, 0);
            ctx.lineTo(Math.round(mx) + 0.5, height);
            ctx.stroke();

            // Горизонтальная линия
            ctx.beginPath();
            ctx.moveTo(0, Math.round(my) + 0.5);
            ctx.lineTo(width, Math.round(my) + 0.5);
            ctx.stroke();
        }
    }

    // 4. Рамка выделения + маркеры изменения размера + бейдж с размерами
    Item {
        id: selectionBox
        visible: !root.actionRunning && root.hasSelection && root.selW > 1 && root.selH > 1
        x: root.selX
        y: root.selY
        width: root.selW
        height: root.selH

        Behavior on x { enabled: root.mode === "window" && !root.windowLocked; NumberAnimation { duration: 70; easing.type: Easing.OutCubic } }
        Behavior on y { enabled: root.mode === "window" && !root.windowLocked; NumberAnimation { duration: 70; easing.type: Easing.OutCubic } }
        Behavior on width { enabled: root.mode === "window" && !root.windowLocked; NumberAnimation { duration: 70; easing.type: Easing.OutCubic } }
        Behavior on height { enabled: root.mode === "window" && !root.windowLocked; NumberAnimation { duration: 70; easing.type: Easing.OutCubic } }

        // Внешнее мягкое свечение рамки
        Rectangle {
            anchors.fill: parent
            anchors.margins: -3
            color: "transparent"
            radius: root.mode === "window" ? 10 : 2
            border.width: 3
            border.color: Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.28)
        }

        // Основная чёткая рамка выделения
        Rectangle {
            anchors.fill: parent
            color: "transparent"
            radius: root.mode === "window" ? 8 : 0
            border.width: 2
            border.color: root.accent
        }

        // 8 маркеров изменения размера в режиме Region
        Repeater {
            model: (root.mode === "region" && root.selW > 16 && root.selH > 16) ? [
                { rx: 0,   ry: 0   },
                { rx: 0.5, ry: 0   },
                { rx: 1,   ry: 0   },
                { rx: 1,   ry: 0.5 },
                { rx: 1,   ry: 1   },
                { rx: 0.5, ry: 1   },
                { rx: 0,   ry: 1   },
                { rx: 0,   ry: 0.5 }
            ] : []
            delegate: Rectangle {
                required property var modelData
                width: 9
                height: 9
                radius: 4.5
                x: selectionBox.width * modelData.rx - width / 2
                y: selectionBox.height * modelData.ry - height / 2
                color: "#FFFFFF"
                border.width: 2
                border.color: root.accent
            }
        }

        // Плашка с размерами / именем окна над выделением
        Rectangle {
            id: dimBadge
            readonly property var imgRect: root.scaleRectToImage(root.selX, root.selY, root.selW, root.selH)
            height: 24
            width: dimText.implicitWidth + 16
            radius: 6
            color: root.bgDock
            border.width: 1
            border.color: root.accent
            x: Math.max(4, Math.min(root.width - width - 4 - selectionBox.x, 0))
            y: selectionBox.y > 32 ? -30 : 8
            visible: root.mode !== "screen"

            Text {
                id: dimText
                anchors.centerIn: parent
                font { family: Theme.fontMono; pixelSize: 11; bold: true }
                color: root.fg
                text: (root.mode === "window" && root.activeWinName !== "" ? (root.activeWinName + " · ") : "")
                      + dimBadge.imgRect.w + " × " + dimBadge.imgRect.h
            }
        }
    }

    // 5. Интерактивная область мыши по всему экрану
    MouseArea {
        id: canvasMouse
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton

        cursorShape: {
            if (root.mode === "color") return Qt.CrossCursor;
            if (root.mode === "window") return Qt.PointingHandCursor;
            if (root.mode === "screen") return Qt.ArrowCursor;
            let h = root.dragAction !== "none" ? root.dragAction : root.hitTestHandle(root.curX, root.curY);
            if (h === "nw" || h === "se") return Qt.SizeFDiagCursor;
            if (h === "ne" || h === "sw") return Qt.SizeBDiagCursor;
            if (h === "n" || h === "s") return Qt.SizeVerCursor;
            if (h === "e" || h === "w") return Qt.SizeHorCursor;
            if (h === "move") return Qt.SizeAllCursor;
            return Qt.CrossCursor;
        }

        onEntered: root.pointerInside = true
        onExited: root.pointerInside = false

        onPositionChanged: (mouse) => {
            root.pointerInside = true;
            root.curX = mouse.x;
            root.curY = mouse.y;

            if (root.mode === "color") {
                root.samplePixelAt(mouse.x, mouse.y);
                return;
            }

            if (root.mode === "window") {
                root.updateHoveredWindow(mouse.x, mouse.y);
                return;
            }

            if (root.mode === "region" && root.dragAction !== "none") {
                let dx = mouse.x - root.dragStartX;
                let dy = mouse.y - root.dragStartY;

                if (root.dragAction === "create") {
                    let nx = Math.min(root.dragStartX, mouse.x);
                    let ny = Math.min(root.dragStartY, mouse.y);
                    let nw = Math.abs(mouse.x - root.dragStartX);
                    let nh = Math.abs(mouse.y - root.dragStartY);
                    root.selX = Math.max(0, nx);
                    root.selY = Math.max(0, ny);
                    root.selW = Math.min(root.width - root.selX, nw);
                    root.selH = Math.min(root.height - root.selY, nh);
                    root.hasSelection = (root.selW > 2 && root.selH > 2);
                } else if (root.dragAction === "move") {
                    root.selX = Math.max(0, Math.min(root.width - root.origW, root.origX + dx));
                    root.selY = Math.max(0, Math.min(root.height - root.origH, root.origY + dy));
                } else {
                    // Изменение размера за углы/стороны
                    let x1 = root.origX;
                    let y1 = root.origY;
                    let x2 = root.origX + root.origW;
                    let y2 = root.origY + root.origH;

                    if (root.dragAction.indexOf("w") !== -1) x1 = Math.min(x2 - 8, Math.max(0, root.origX + dx));
                    if (root.dragAction.indexOf("e") !== -1) x2 = Math.max(x1 + 8, Math.min(root.width, x2 + dx));
                    if (root.dragAction.indexOf("n") !== -1) y1 = Math.min(y2 - 8, Math.max(0, root.origY + dy));
                    if (root.dragAction.indexOf("s") !== -1) y2 = Math.max(y1 + 8, Math.min(root.height, y2 + dy));

                    root.selX = x1;
                    root.selY = y1;
                    root.selW = x2 - x1;
                    root.selH = y2 - y1;
                }
            }
        }

        onPressed: (mouse) => {
            root.forceActiveFocus();
            if (mouse.button === Qt.RightButton) {
                if (root.mode === "region" && root.hasSelection) {
                    root.hasSelection = false;
                } else if (root.mode === "window" && root.windowLocked) {
                    root.windowLocked = false;
                    root.updateHoveredWindow(mouse.x, mouse.y);
                } else {
                    root.executeAction("cleanup");
                }
                return;
            }

            if (root.mode === "color") {
                root.samplePixelAt(mouse.x, mouse.y);
                root.executeAction("color");
                return;
            }

            if (root.mode === "window") {
                if (root.windowLocked) {
                    root.windowLocked = false;
                    root.updateHoveredWindow(mouse.x, mouse.y);
                } else if (root.hoveredWinIdx >= 0) {
                    root.windowLocked = true;
                }
                return;
            }

            if (root.mode === "region") {
                let hit = root.hitTestHandle(mouse.x, mouse.y);
                root.dragStartX = mouse.x;
                root.dragStartY = mouse.y;
                if (hit !== "none") {
                    root.dragAction = hit;
                    root.origX = root.selX;
                    root.origY = root.selY;
                    root.origW = root.selW;
                    root.origH = root.selH;
                } else {
                    root.dragAction = "create";
                    root.selX = mouse.x;
                    root.selY = mouse.y;
                    root.selW = 0;
                    root.selH = 0;
                    root.hasSelection = false;
                }
            }
        }

        onReleased: (mouse) => {
            if (root.mode === "region" && root.dragAction !== "none") {
                root.dragAction = "none";
                if (root.selW < 4 || root.selH < 4) {
                    root.hasSelection = false;
                }
            }
        }

        onDoubleClicked: (mouse) => {
            if (mouse.button === Qt.LeftButton && root.hasSelection && root.mode !== "color") {
                root.executeAction("capture");
            }
        }
    }

    // 6. Плавающий бейдж пипетки рядом с курсором в режиме Color
    Rectangle {
        visible: !root.actionRunning && root.mode === "color" && root.pointerInside
        x: Math.min(root.width - width - 16, root.curX + 18)
        y: Math.min(root.height - height - 88, root.curY + 18)
        width: colorTipRow.implicitWidth + 18
        height: 32
        radius: 9
        color: root.bgDock
        border.width: 1
        border.color: root.accent

        Row {
            id: colorTipRow
            anchors.centerIn: parent
            spacing: 8

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 16
                height: 16
                radius: 4
                color: root.pickedColor
                border.width: 1
                border.color: "#FFFFFF"
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: root.pickedHex
                font { family: Theme.fontMono; pixelSize: 12; bold: true }
                color: root.fg
            }
        }
    }

    // 7. НИЖНЯЯ ПЛАВАЮЩАЯ ПАНЕЛЬ УПРАВЛЕНИЯ (как на скриншотах 2 и 3)
    Rectangle {
        id: bottomDock
        visible: !root.actionRunning
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 28
        height: 48
        width: dockRow.implicitWidth + 20
        radius: 14
        color: root.bgDock
        border.width: 1
        border.color: root.borderDock

        property real shakeOffset: 0
        transform: Translate { x: bottomDock.shakeOffset }

        SequentialAnimation {
            id: noSelFlash
            NumberAnimation { target: bottomDock; property: "shakeOffset"; to: -8; duration: 45 }
            NumberAnimation { target: bottomDock; property: "shakeOffset"; to: 8; duration: 55 }
            NumberAnimation { target: bottomDock; property: "shakeOffset"; to: -5; duration: 45 }
            NumberAnimation { target: bottomDock; property: "shakeOffset"; to: 0; duration: 40 }
        }

        Row {
            id: dockRow
            anchors.centerIn: parent
            spacing: 6

            // Кнопки переключения режимов: Region | Window | Screen | Color
            Repeater {
                model: [
                    { id: "region", label: "Region" },
                    { id: "window", label: "Window" },
                    { id: "screen", label: "Screen" },
                    { id: "color",  label: "Color"  }
                ]
                delegate: Rectangle {
                    required property var modelData
                    readonly property bool active: root.mode === modelData.id
                    height: 34
                    width: modeItemRow.implicitWidth + 20
                    radius: 9
                    color: active ? root.accent : (modeMa.containsMouse ? Qt.rgba(1, 1, 1, 0.08) : "transparent")
                    Behavior on color { ColorAnimation { duration: 120 } }

                    Row {
                        id: modeItemRow
                        anchors.centerIn: parent
                        spacing: 7

                        // Мини-иконка режима
                        Canvas {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 14
                            height: 14
                            property color iconCol: active ? root.onAccentColor : root.fgMuted
                            onIconColChanged: requestPaint()
                            onPaint: {
                                var ctx = getContext("2d");
                                ctx.clearRect(0, 0, 14, 14);
                                ctx.strokeStyle = iconCol;
                                ctx.fillStyle = iconCol;
                                ctx.lineWidth = 1.4;

                                if (modelData.id === "region") {
                                    ctx.setLineDash([2.5, 2]);
                                    ctx.strokeRect(2, 2, 10, 10);
                                } else if (modelData.id === "window") {
                                    ctx.strokeRect(1.5, 2.5, 11, 9);
                                    ctx.fillRect(1.5, 2.5, 11, 2.5);
                                } else if (modelData.id === "screen") {
                                    ctx.strokeRect(1.5, 2, 11, 8);
                                    ctx.beginPath();
                                    ctx.moveTo(4.5, 12);
                                    ctx.lineTo(9.5, 12);
                                    ctx.moveTo(7, 10);
                                    ctx.lineTo(7, 12);
                                    ctx.stroke();
                                } else if (modelData.id === "color") {
                                    ctx.beginPath();
                                    ctx.arc(7, 7, 4.5, 0, Math.PI * 2);
                                    ctx.stroke();
                                    ctx.beginPath();
                                    ctx.arc(7, 7, 1.6, 0, Math.PI * 2);
                                    ctx.fill();
                                }
                            }
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: modelData.label
                            font { family: Theme.fontMono; pixelSize: 12; bold: active }
                            color: active ? root.onAccentColor : root.fg
                        }
                    }

                    MouseArea {
                        id: modeMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.switchMode(modelData.id)
                    }
                }
            }

            // Разделитель
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 1
                height: 22
                color: root.borderDock
            }

            // Статус выделения (No region / W × H / Window Name / HEX)
            Item {
                anchors.verticalCenter: parent.verticalCenter
                height: 34
                width: Math.max(114, statusRow.implicitWidth + 20)

                Row {
                    id: statusRow
                    anchors.centerIn: parent
                    spacing: 7

                    Rectangle {
                        visible: root.mode === "color"
                        anchors.verticalCenter: parent.verticalCenter
                        width: 12
                        height: 12
                        radius: 3
                        color: root.pickedColor
                        border.width: 1
                        border.color: "#FFFFFF"
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        font { family: Theme.fontMono; pixelSize: 12; bold: root.hasSelection || root.mode === "color" }
                        color: (root.hasSelection || root.mode === "color") ? root.fg : root.fgMuted
                        text: {
                            if (root.mode === "color") return root.pickedHex;
                            if (!root.hasSelection) return "No region";
                            let r = root.scaleRectToImage(root.selX, root.selY, root.selW, root.selH);
                            if (root.mode === "window" && root.activeWinName !== "") {
                                return root.activeWinName + " · " + r.w + " × " + r.h;
                            }
                            return r.w + " × " + r.h;
                        }
                    }
                }
            }

            // Кнопка Capture (Enter)
            Rectangle {
                id: captureBtn
                readonly property bool ready: root.hasSelection || root.mode === "color"
                height: 34
                width: capRow.implicitWidth + 22
                radius: 9
                color: ready
                       ? (capMa.containsMouse ? Qt.lighter(root.accent, 1.12) : root.accent)
                       : Qt.rgba(1, 1, 1, 0.06)
                Behavior on color { ColorAnimation { duration: 120 } }

                Row {
                    id: capRow
                    anchors.centerIn: parent
                    spacing: 6

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "✓"
                        font { family: Theme.fontMono; pixelSize: 13; bold: true }
                        color: captureBtn.ready ? root.onAccentColor : root.fgMuted
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.mode === "color" ? "Copy" : "Capture"
                        font { family: Theme.fontMono; pixelSize: 12; bold: true }
                        color: captureBtn.ready ? root.onAccentColor : root.fgMuted
                    }
                }

                MouseArea {
                    id: capMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: captureBtn.ready ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: root.executeAction("capture")
                }
            }

            // Кнопка Edit (satty / swappy)
            Rectangle {
                visible: root.mode !== "color"
                height: 34
                width: editRow.implicitWidth + 18
                radius: 9
                color: editMa.containsMouse ? Qt.rgba(1, 1, 1, 0.09) : "transparent"
                opacity: root.hasSelection ? 1.0 : 0.45

                Row {
                    id: editRow
                    anchors.centerIn: parent
                    spacing: 5

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "✎"
                        font { family: Theme.fontMono; pixelSize: 12 }
                        color: root.fg
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Edit"
                        font { family: Theme.fontMono; pixelSize: 12 }
                        color: root.fg
                    }
                }

                MouseArea {
                    id: editMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: root.hasSelection ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: root.executeAction("edit")
                }
            }

            // Кнопка Text (OCR через tesseract)
            Rectangle {
                visible: root.mode !== "color"
                height: 34
                width: ocrRow.implicitWidth + 18
                radius: 9
                color: ocrMa.containsMouse ? Qt.rgba(1, 1, 1, 0.09) : "transparent"
                opacity: root.hasSelection ? 1.0 : 0.45

                Row {
                    id: ocrRow
                    anchors.centerIn: parent
                    spacing: 5

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "⎘"
                        font { family: Theme.fontMono; pixelSize: 12 }
                        color: root.fg
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Text"
                        font { family: Theme.fontMono; pixelSize: 12 }
                        color: root.fg
                    }
                }

                MouseArea {
                    id: ocrMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: root.hasSelection ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: root.executeAction("ocr")
                }
            }

            // Разделитель перед кнопкой закрытия
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 1
                height: 22
                color: root.borderDock
            }

            // Кнопка закрытия (× / Esc)
            Rectangle {
                height: 34
                width: 34
                radius: 9
                color: closeMa.containsMouse ? Qt.rgba(0.95, 0.25, 0.35, 0.25) : "transparent"

                Text {
                    anchors.centerIn: parent
                    text: "×"
                    font { family: Theme.fontMono; pixelSize: 16; bold: true }
                    color: closeMa.containsMouse ? "#F43F5E" : root.fgMuted
                }

                MouseArea {
                    id: closeMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.executeAction("cleanup")
                }
            }
        }
    }
}
