import QtQuick
import QtQuick.Shapes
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
        NumberAnimation {
            duration: pillRoot.swallowing ? 180 : 340
            easing.type: Easing.OutQuint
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

    // =========================================================================
    // АППАРАТНАЯ ВЯЗКАЯ ПЕРЕМЫЧКА НА GPU (QTQUICK.SHAPES БЕЗ CPU CANVAS)
    // =========================================================================
    Shape {
        id: bridgeShape
        z: 1
        visible: !pillRoot.swallowing && pillRoot.gapFromCard > -6.0 && pillRoot.gapFromCard < 10.0 && pillRoot.splitProgress > 0.05
        antialiasing: true
        preferredRendererType: Shape.CurveRenderer

        x: pillRoot.side === "right" ? -18 : (pillRoot.width - 8)
        y: 0
        width: 26
        height: pillRoot.pillHeight

        // Предвычисленные геометрические параметры кривой Безье (0 JS-выделений памяти)
        readonly property real clampedGap: Math.min(10.0, Math.max(-6.0, pillRoot.gapFromCard))
        readonly property real stretch: (clampedGap + 6.0) / 16.0
        readonly property real neckHalfHeight: (pillRoot.pillHeight * 0.44) * Math.pow(1.0 - stretch, 1.45)
        readonly property real midY: height * 0.5

        readonly property real leftX: pillRoot.side === "right"
                                      ? Math.max(0.0, 12.0 - clampedGap)
                                      : 2.0
        readonly property real rightX: pillRoot.side === "right"
                                       ? 24.0
                                       : Math.min(width, 14.0 + clampedGap)
        readonly property real midX: (leftX + rightX) * 0.5
        readonly property bool validNeck: neckHalfHeight >= 0.8 && (rightX - leftX) >= 2.0

        // Заливка тела перемычки
        ShapePath {
            strokeWidth: 0
            strokeColor: "transparent"
            fillColor: bridgeShape.validNeck ? Theme.bgBase : "transparent"

            startX: bridgeShape.leftX
            startY: 2

            PathQuad {
                x: bridgeShape.rightX
                y: 2
                controlX: bridgeShape.midX
                controlY: bridgeShape.midY - bridgeShape.neckHalfHeight
            }
            PathLine {
                x: bridgeShape.rightX
                y: bridgeShape.height - 2
            }
            PathQuad {
                x: bridgeShape.leftX
                y: bridgeShape.height - 2
                controlX: bridgeShape.midX
                controlY: bridgeShape.midY + bridgeShape.neckHalfHeight
            }
            PathLine {
                x: bridgeShape.leftX
                y: 2
            }
        }

        // Верхняя контурная дуга (только кривая, без вертикальных торцов, как в оригинале)
        ShapePath {
            strokeWidth: 1
            strokeColor: bridgeShape.validNeck ? Theme.borderActive : "transparent"
            fillColor: "transparent"

            startX: bridgeShape.leftX
            startY: 2

            PathQuad {
                x: bridgeShape.rightX
                y: 2
                controlX: bridgeShape.midX
                controlY: bridgeShape.midY - bridgeShape.neckHalfHeight
            }
        }

        // Нижняя контурная дуга
        ShapePath {
            strokeWidth: 1
            strokeColor: bridgeShape.validNeck ? Theme.borderActive : "transparent"
            fillColor: "transparent"

            startX: bridgeShape.leftX
            startY: bridgeShape.height - 2

            PathQuad {
                x: bridgeShape.rightX
                y: bridgeShape.height - 2
                controlX: bridgeShape.midX
                controlY: bridgeShape.midY + bridgeShape.neckHalfHeight
            }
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
        border.color: pillMa.containsMouse ? pillRoot.accentColor : Theme.borderActive
        antialiasing: true

        // Кэшируем в FBO только на время анимации полёта/масштабирования, в статике FBO выключен
        layer.enabled: pillRoot.splitProgress > 0.02 && pillRoot.splitProgress < 0.99
        layer.smooth: true

        transformOrigin: pillRoot.side === "right" ? Item.Left : Item.Right
        scale: (0.80 + 0.20 * Math.min(1.0, pillRoot.splitProgress * 1.2)) * (pillMa.pressed ? 0.92 : 1.0)

        // Пульсация через отдельное свойство-множитель, чтобы не ломать биндинг border.color
        property real pulsePhase: 0.0
        readonly property bool isPulsingNow: pillRoot.active && pillRoot.pulsing && !pillRoot.swallowing

        onIsPulsingNowChanged: {
            if (!isPulsingNow) {
                pulsePhase = 0.0;
                border.color = Qt.binding(function() {
                    return pillMa.containsMouse ? pillRoot.accentColor : Theme.borderActive;
                });
            }
        }

        SequentialAnimation on border.color {
            running: bubbleBody.isPulsingNow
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
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: pillRoot.clicked()
            onDoubleClicked: pillRoot.doubleClicked()
        }
    }
}