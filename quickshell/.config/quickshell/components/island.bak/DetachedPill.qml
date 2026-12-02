import QtQuick
import "../../theme"

Item {
    id: pillRoot

    required property Item anchorCard
    property string side: "right" // "right" или "left"
    property bool active: false
    // Когда основной остров раскрывается, капля мгновенно поглощается, не улетая вбок
    property bool swallowing: false

    property string icon: ""
    property string text: ""
    property color accentColor: Theme.accentPrimary
    property bool pulsing: false

    signal clicked()
    signal doubleClicked()
    signal wheelDelta(real deltaY)

    property real splitProgress: active ? 1.0 : 0.0

    Behavior on splitProgress {
        SpringAnimation {
            spring: pillRoot.swallowing ? 9.5 : 5.0
            damping: pillRoot.swallowing ? 0.85 : 0.62
            epsilon: 0.005
        }
    }

    visible: splitProgress > 0.02

    readonly property real pillHeight: 28
    readonly property real maxGap: 10
    readonly property real currentGap: maxGap * Math.max(0, (splitProgress - 0.35) / 0.65)
    // Округление до 2px + табличные цифры убирают вибрацию при тике таймера/секундомера
    readonly property real pillWidth: Math.max(pillHeight, Math.ceil((contentRow.implicitWidth + (text.length > 0 ? 18 : 12)) / 2) * 2)

    readonly property real travelOffset: (pillWidth + currentGap) * Math.min(1.0, splitProgress * 1.15)
    readonly property real gapFromCard: travelOffset - pillWidth

    readonly property real targetX: side === "right"
                                   ? (anchorCard.x + anchorCard.width - pillWidth + travelOffset)
                                   : (anchorCard.x - travelOffset)

    x: targetX
    y: anchorCard.y + anchorCard.cornerRadius
    width: pillWidth
    height: pillHeight
    opacity: pillRoot.swallowing
             ? Math.max(0.0, (splitProgress - 0.45) / 0.55)
             : Math.min(1.0, splitProgress * 2.5)

    onGapFromCardChanged: if (bridgeCanvas.visible) bridgeCanvas.requestPaint()
    onWidthChanged: if (bridgeCanvas.visible) bridgeCanvas.requestPaint()

    // =========================================================================
    // ВЯЗКАЯ ПЕРЕМЫЧКА (METABALL LIQUID BRIDGE)
    // =========================================================================
    Canvas {
        id: bridgeCanvas
        z: 1
        visible: !pillRoot.swallowing && pillRoot.gapFromCard > -6.0 && pillRoot.gapFromCard < 10.0 && pillRoot.splitProgress > 0.05
        onVisibleChanged: if (visible) requestPaint()

        x: pillRoot.side === "right" ? -18 : (pillRoot.width - 8)
        y: 0
        width: 26
        height: pillRoot.pillHeight

        onPaint: {
            let ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);

            let gap = pillRoot.gapFromCard;
            if (gap <= -6.0 || gap >= 10.0) return;

            let stretch = Math.min(1.0, Math.max(0.0, (gap + 6.0) / 16.0));
            let neckHalfHeight = (pillRoot.pillHeight * 0.44) * Math.pow(1.0 - stretch, 1.45);
            if (neckHalfHeight < 0.8) return;

            let midY = height / 2;
            let leftX = 0;
            let rightX = width;

            if (pillRoot.side === "right") {
                leftX = Math.max(0, 12 - gap);
                rightX = 24;
            } else {
                leftX = 2;
                rightX = Math.min(width, 14 + gap);
            }

            if (rightX - leftX < 2) return;
            let midX = (leftX + rightX) / 2;

            ctx.fillStyle = Theme.bgBase;
            ctx.beginPath();
            ctx.moveTo(leftX, 2);
            ctx.quadraticCurveTo(midX, midY - neckHalfHeight, rightX, 2);
            ctx.lineTo(rightX, height - 2);
            ctx.quadraticCurveTo(midX, midY + neckHalfHeight, leftX, height - 2);
            ctx.closePath();
            ctx.fill();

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
        z: 2
        anchors.fill: parent
        radius: pillRoot.pillHeight / 2
        color: Theme.bgBase
        border.width: 1
        border.color: pillRoot.pulsing ? pillRoot.accentColor : Theme.borderActive
        antialiasing: true

        transformOrigin: pillRoot.side === "right" ? Item.Left : Item.Right
        scale: (0.80 + 0.20 * Math.min(1.0, pillRoot.splitProgress * 1.2)) * (pillMa.pressed ? 0.92 : 1.0)

        SequentialAnimation on border.color {
            running: pillRoot.active && pillRoot.pulsing && !pillRoot.swallowing
            loops: Animation.Infinite
            ColorAnimation { to: pillRoot.accentColor; duration: 700; easing.type: Easing.InOutSine }
            ColorAnimation { to: Theme.borderActive; duration: 700; easing.type: Easing.InOutSine }
        }

        Row {
            id: contentRow
            anchors.centerIn: parent
            spacing: 5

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
                font.features: ({ "tnum": 1 })
                color: Theme.textPrimary
            }
        }

        WheelHandler {
            onWheel: (event) => pillRoot.wheelDelta(event.angleDelta.y)
        }

        MouseArea {
            id: pillMa
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: pillRoot.clicked()
            onDoubleClicked: pillRoot.doubleClicked()
        }
    }
}