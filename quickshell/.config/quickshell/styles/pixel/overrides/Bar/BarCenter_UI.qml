pragma ComponentBehavior: Bound
import QtQuick
import "../../../../services"

Item {
    id: centerArch
    required property var barWindow
    readonly property var ui: barWindow.ui
    readonly property bool containsPointer: archHover.hovered

    property date nowTime: new Date()
    readonly property int curHour: nowTime.getHours()
    readonly property bool isDaytime: curHour >= 6 && curHour < 20
    readonly property string timeStr: Qt.formatTime(nowTime, "HH:mm")

    anchors.horizontalCenter: parent.horizontalCenter
    y: barWindow.shown ? 0 : barWindow.hiddenY
    width: 224
    height: 76

    Behavior on y {
        enabled: !centerArch.ui.perfMode
        NumberAnimation { duration: centerArch.ui.uiDur(220); easing.type: centerArch.ui.uiEaseStd }
    }

    Timer {
        interval: 15000
        repeat: true
        triggeredOnStart: true
        running: centerArch.barWindow.shown
        onTriggered: centerArch.nowTime = new Date()
    }

    HoverHandler { id: archHover }

    // Мягкое тёплое сияние двух фонариков (GPU Opacity, 0 Canvas перерисовок)
    Rectangle {
        visible: !centerArch.ui.perfMode && centerArch.barWindow.shown
        x: 11; y: 38; width: 28; height: 28; radius: 14
        color: centerArch.ui.pxLanternGlow
        opacity: 0.28
        SequentialAnimation on opacity {
            running: centerArch.barWindow.shown && !centerArch.ui.perfMode
            loops: Animation.Infinite
            NumberAnimation { to: 0.16; duration: 1400; easing.type: Easing.InOutSine }
            NumberAnimation { to: 0.34; duration: 1400; easing.type: Easing.InOutSine }
        }
    }

    Rectangle {
        visible: !centerArch.ui.perfMode && centerArch.barWindow.shown
        x: parent.width - 39; y: 38; width: 28; height: 28; radius: 14
        color: centerArch.ui.pxLanternGlow
        opacity: 0.28
        SequentialAnimation on opacity {
            running: centerArch.barWindow.shown && !centerArch.ui.perfMode
            loops: Animation.Infinite
            NumberAnimation { to: 0.34; duration: 1550; easing.type: Easing.InOutSine }
            NumberAnimation { to: 0.16; duration: 1550; easing.type: Easing.InOutSine }
        }
    }

    // Пиксель-арт каменной арки, плюща, осенней листвы и фонариков (2px сетка, рисуется 1 раз)
    Canvas {
        id: archCanvas
        anchors.fill: parent
        renderStrategy: Canvas.Cooperative

        readonly property bool darkFlag: centerArch.ui.isDark
        onDarkFlagChanged: requestPaint()
        Component.onCompleted: requestPaint()

        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            ctx.imageSmoothingEnabled = false;
            const u = centerArch.ui;
            const p = 2;

            function px(x, y, rw, rh, col) {
                ctx.fillStyle = col;
                ctx.fillRect(x * p, y * p, rw * p, rh * p);
            }

            // Координаты на сетке 112x38 (224x76 px)
            const cx = 56;

            // 1. Верхняя каменная перемычка (карниз)
            px(16, 0, 80, 5, u.pxStone);
            px(15, 0, 82, 1, u.pxOutline);
            px(17, 1, 78, 1, u.pxStoneLight);
            px(16, 4, 80, 1, u.pxStoneDark);
            px(16, 5, 80, 1, u.pxOutline);

            // 2. Внутреннее пергаментное окно-арка под часы
            for (let row = 5; row <= 21; row++) {
                const dy = row - 22;
                const half = Math.min(26, Math.round(Math.sqrt(Math.max(0, 26 * 26 - dy * dy * 1.35))));
                if (half > 4) {
                    px(cx - half, row, half * 2, 1, u.pxParchment);
                    if (row <= 7) px(cx - half + 2, row, half * 2 - 4, 1, u.pxParchmentShade);
                }
            }
            // Нижняя золотая/каменная рамка циферблата
            px(30, 21, 52, 1, u.pxBorderGold);
            px(29, 22, 54, 1, u.pxOutline);

            // 3. Каменная дуга арки вокруг циферблата
            for (let row = 4; row <= 22; row++) {
                const dy = row - 22;
                const inner = Math.min(26, Math.round(Math.sqrt(Math.max(0, 26 * 26 - dy * dy * 1.35))));
                const outer = Math.min(35, inner + 8);
                // Левая дуга
                px(cx - outer, row, outer - inner, 1, u.pxStone);
                px(cx - outer, row, 1, 1, u.pxOutline);
                px(cx - outer + 1, row, 2, 1, u.pxStoneLight);
                px(cx - inner - 1, row, 1, 1, u.pxOutline);
                px(cx - inner - 2, row, 1, 1, u.pxStoneDark);
                // Правая дуга
                px(cx + inner, row, outer - inner, 1, u.pxStone);
                px(cx + outer - 1, row, 1, 1, u.pxOutline);
                px(cx + outer - 3, row, 2, 1, u.pxStoneDark);
                px(cx + inner, row, 1, 1, u.pxOutline);
                px(cx + inner + 1, row, 1, 1, u.pxStoneLight);
            }

            // 4. Левая и правая каменные колонны-консоли (ступенчатые вниз)
            function drawPillar(x0) {
                px(x0,     18, 12, 6, u.pxStone);
                px(x0,     18, 12, 1, u.pxOutline);
                px(x0,     18, 1,  6, u.pxOutline);
                px(x0 + 11,18, 1,  6, u.pxOutline);
                px(x0 + 1, 19, 10, 1, u.pxStoneLight);
                px(x0 + 2, 21, 2,  2, u.pxBorderGold); // резная заклёпка
                px(x0 + 8, 21, 2,  2, u.pxBorderGold);

                px(x0 + 2, 24, 8, 5, u.pxStoneDark);
                px(x0 + 1, 24, 1, 5, u.pxOutline);
                px(x0 + 10,24, 1, 5, u.pxOutline);
                px(x0 + 3, 25, 5, 3, u.pxStone);

                px(x0 + 4, 29, 4, 4, u.pxStoneDark);
                px(x0 + 3, 29, 1, 4, u.pxOutline);
                px(x0 + 8, 29, 1, 4, u.pxOutline);
                px(x0 + 5, 33, 2, 2, u.pxOutline);
            }
            drawPillar(19);
            drawPillar(81);

            // 5. Фонарики на цепях по бокам арки
            function drawLantern(lx) {
                // Цепь
                for (let cy = 9; cy <= 20; cy += 2) {
                    px(lx + 2, cy, 1, 1, u.pxOutline);
                    px(lx + 2, cy + 1, 1, 1, u.pxStoneDeep);
                }
                // Крыша фонаря
                px(lx + 1, 21, 3, 1, u.pxOutline);
                px(lx,     22, 5, 1, u.pxStoneDeep);
                // Корпус + светящееся стекло
                px(lx,     23, 1, 5, u.pxOutline);
                px(lx + 4, 23, 1, 5, u.pxOutline);
                px(lx + 1, 23, 3, 5, u.pxLanternGlow);
                px(lx + 2, 24, 1, 3, "#fff9d6");
                // Дно фонаря
                px(lx,     28, 5, 1, u.pxStoneDeep);
                px(lx + 1, 29, 3, 1, u.pxOutline);
                px(lx + 2, 30, 1, 1, u.pxOutline);
            }
            drawLantern(10);
            drawLantern(97);

            // 6. Осенняя листва на плечах арки + свисающий плющ
            function drawLeafCluster(ox, oy) {
                px(ox,     oy,     7, 4, u.pxOutline);
                px(ox + 1, oy,     5, 3, u.pxAutumn1);
                px(ox + 2, oy + 1, 3, 2, u.pxAutumn3);
                px(ox + 1, oy + 2, 2, 2, u.pxAutumn2);
            }
            drawLeafCluster(12, 1);
            drawLeafCluster(22, 0);
            drawLeafCluster(83, 0);
            drawLeafCluster(92, 1);

            // Свисающие плети плюща
            const vinePts = [
                [35, 3], [36, 5], [35, 7], [34, 9], [35, 11],
                [76, 3], [77, 5], [78, 7], [77, 9], [76, 11], [77, 13], [76, 15]
            ];
            for (let i = 0; i < vinePts.length; i++) {
                px(vinePts[i][0], vinePts[i][1], 1, 2, u.pxMoss);
                if (i % 2 === 0) px(vinePts[i][0] + 1, vinePts[i][1], 1, 1, u.pxLeafLight);
            }
        }
    }

    // Солнце / луна + часы внутри арки
    Row {
        anchors.horizontalCenter: parent.horizontalCenter
        y: 19
        spacing: 7

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: centerArch.isDaytime ? "\uf185" : "\uf186"
            textFormat: Text.PlainText
            renderType: Text.QtRendering
            font.family: centerArch.ui.uiFontMono
            font.pixelSize: centerArch.ui.fs13
            color: centerArch.isDaytime ? centerArch.ui.pxGoldBg : centerArch.ui.pxBlueBt
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: centerArch.timeStr
            textFormat: Text.PlainText
            renderType: Text.QtRendering
            font.family: centerArch.ui.uiFontMono
            font.pixelSize: centerArch.ui.fs14
            font.bold: true
            color: centerArch.ui.pxInk
        }
    }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: false
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: function(mouse) {
            if (mouse.button === Qt.RightButton) SystemState.toggleDashboard();
            else SystemState.toggleControlCenter();
        }
    }
}