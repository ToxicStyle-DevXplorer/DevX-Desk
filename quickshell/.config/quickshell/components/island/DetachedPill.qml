import QtQuick
import "../../theme"

Item {
    id: pillRoot

    // Ссылка на основную капсулу для синхронизации координат и цвета
    required property Item anchorCard
    property string side: "right" // "right" или "left"
    property bool active: false

    // Контент капли
    property string icon: ""
    property string text: ""
    property color accentColor: Theme.accentPrimary
    property bool pulsing: false

    signal clicked()

    // Плавный прогресс отрыва: 0.0 (внутри овала) -> 1.0 (полностью отделилась)
    property real splitProgress: active ? 1.0 : 0.0

    Behavior on splitProgress {
        SpringAnimation {
            spring: 4.8
            damping: 0.56
            epsilon: 0.005
        }
    }

    onSplitProgressChanged: bridgeCanvas.requestPaint()
    onWidthChanged: bridgeCanvas.requestPaint()

    visible: splitProgress > 0.01

    readonly property real pillHeight: 28
    readonly property real maxGap: 10
    readonly property real currentGap: maxGap * Math.max(0, (splitProgress - 0.35) / 0.65)
    readonly property real pillWidth: Math.max(pillHeight, contentRow.implicitWidth + (text.length > 0 ? 18 : 0))

    // Позиционирование относительно края основной капсулы
    readonly property real travelOffset: (pillWidth + currentGap) * Math.min(1.0, splitProgress * 1.15)
    readonly property real targetX: side === "right"
                                   ? (anchorCard.x + anchorCard.width - pillWidth + travelOffset)
                                   : (anchorCard.x - travelOffset)

    x: targetX
    y: anchorCard.y + anchorCard.cornerRadius
    width: pillWidth
    height: pillHeight

    // Масштабирование при появлении/исчезновении
    scale: 0.72 + 0.28 * Math.min(1.0, splitProgress * 1.2)
    opacity: Math.min(1.0, splitProgress * 2.5)

    // =========================================================================
    // ВЯЗКАЯ ПЕРЕМЫЧКА (METABALL LIQUID BRIDGE)
    // =========================================================================
    // Рисуется только пока расстояние между краями меньше порога разрыва (0..18px)
    Canvas {
        id: bridgeCanvas
        z: -1
        visible: pillRoot.splitProgress > 0.05 && pillRoot.splitProgress < 0.88

        // Покрываем зазор между основной капсулой и каплей
        x: pillRoot.side === "right" ? -32 : pillRoot.width - 6
        y: 0
        width: 38
        height: pillRoot.pillHeight

        onPaint: {
            let ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);

            let p = pillRoot.splitProgress;
            if (p <= 0.05 || p >= 0.88) return;

            // Коэффициент натяжения (0 = толстая шейка, 1 = момент разрыва)
            let stretch = Math.min(1.0, Math.max(0.0, (p - 0.1) / 0.78));
            let neckHalfHeight = (pillRoot.pillHeight * 0.44) * Math.pow(1.0 - stretch, 1.4);

            if (neckHalfHeight < 0.8) return;

            let midY = height / 2;
            let leftX = pillRoot.side === "right" ? 0 : 6;
            let rightX = pillRoot.side === "right" ? 32 : width;
            let midX = (leftX + rightX) / 2;

            ctx.fillStyle = Theme.bgBase;
            ctx.beginPath();
            ctx.moveTo(leftX, 2);
            ctx.quadraticCurveTo(midX, midY - neckHalfHeight, rightX, 2);
            ctx.lineTo(rightX, height - 2);
            ctx.quadraticCurveTo(midX, midY + neckHalfHeight, leftX, height - 2);
            ctx.closePath();
            ctx.fill();

            // Тонкая обводка по краям перемычки в цвет границы острова
            ctx.strokeStyle = Theme.borderActive;
            ctx.lineWidth = 1;
            ctx.beginPath();
            ctx.moveTo(leftX, 2);
            ctx.quadraticCurveTo(midX, midY - neckHalfHeight, rightX, 2);
            ctx.stroke();

            ctx.beginPath();
            ctx.moveTo(leftX, height - 2);
            ctx.quadraticCurveTo(midX, midY + neckHalfHeight, rightX, height - 2);
            ctx.stroke();
        }
    }

    // =========================================================================
    // САМА ОТДЕЛИВШАЯСЯ КАПЛЯ
    // =========================================================================
    Rectangle {
        id: bubbleBody
        anchors.fill: parent
        radius: pillRoot.pillHeight / 2
        color: Theme.bgBase
        border.width: 1
        border.color: pillRoot.pulsing ? pillRoot.accentColor : Theme.borderActive
        antialiasing: true

        // Пульсация ободка для активных процессов (запись экрана, таймер)
        SequentialAnimation on border.color {
            running: pillRoot.active && pillRoot.pulsing
            loops: Animation.Infinite
            ColorAnimation { to: pillRoot.accentColor; duration: 700; easing.type: Easing.InOutSine }
            ColorAnimation { to: Theme.borderActive; duration: 700; easing.type: Easing.InOutSine }
        }

        Row {
            id: contentRow
            anchors.centerIn: parent
            spacing: 5

            // Индикатор-точка или иконка
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: pillRoot.icon
                font.family: Theme.fontMono
                font.pixelSize: 11
                color: pillRoot.accentColor
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                visible: pillRoot.text.length > 0
                text: pillRoot.text
                font.family: Theme.fontMono
                font.pixelSize: 10
                font.bold: true
                color: Theme.textPrimary
            }
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: pillRoot.clicked()
        }
    }
}