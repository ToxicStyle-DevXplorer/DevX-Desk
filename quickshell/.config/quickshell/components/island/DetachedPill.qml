import QtQuick
import QtQuick.Shapes
import "../../theme"

Item {
    id: pillRoot

    required property Item anchorCard
    property color baseBorderColor: Theme.borderDefault
    property string side: "right" // "right" или "left"
    property bool active: false
    // Когда основной остров раскрывается, капля мгновенно поглощается, не улетая вбок
    property bool swallowing: false
    readonly property bool hovered: pillHover.hovered

    property string icon: ""
    property string text: ""
    property string hoverText: ""
    property color accentColor: Theme.accentPrimary
    property bool pulsing: false
    property bool badgeDot: false
    property color badgeColor: "#F43F5E"
    property real progress: -1.0 // 0.0 .. 1.0 (отрицательное значение отключает индикатор)
    property real maxWidth: 196

    signal clicked()
    signal doubleClicked()
    signal rightClicked()
    signal middleClicked()
    signal longPressed()
    signal wheelDelta(real deltaY)

    // --- Единая сетка отступов и таймингов ---
    readonly property int gridGap: 6
    readonly property int animFast: 150
    readonly property int animSmooth: 280

    property real splitProgress: active ? 1.0 : 0.0

    Behavior on splitProgress {
        NumberAnimation {
            duration: pillRoot.swallowing ? 170 : 300
            easing.type: Easing.OutQuint
        }
    }

    visible: splitProgress > 0.02

    readonly property string displayText: (pillHover.hovered && hoverText.length > 0) ? hoverText : text
    // 24px высота сателлита идеально центрируется внутри 28px-выреза основного острова (2px сверху и снизу)
    readonly property real pillHeight: 24
    readonly property real maxGap: 9
    readonly property real currentGap: maxGap * Math.max(0, (splitProgress - 0.35) / 0.65)

    // Округление до 2px + табличные цифры убирают вибрацию при тике таймера/секундомера
    readonly property real rawPillWidth: Math.ceil((contentRow.implicitWidth + (displayText.length > 0 ? 16 : 12)) / 2) * 2
    readonly property real targetPillWidth: Math.min(maxWidth, Math.max(pillHeight, rawPillWidth))
    property real pillWidth: targetPillWidth

    Behavior on pillWidth {
        enabled: pillRoot.splitProgress > 0.15 && !pillRoot.swallowing
        NumberAnimation {
            duration: pillRoot.animFast
            easing.type: Easing.OutQuint
        }
    }

    readonly property real travelOffset: (pillWidth + currentGap) * Math.min(1.0, splitProgress * 1.15)
    readonly property real gapFromCard: travelOffset - pillWidth

    readonly property real targetX: side === "right"
                                   ? (anchorCard.x + anchorCard.width - pillWidth + travelOffset)
                                   : (anchorCard.x - travelOffset)

    x: targetX
    y: anchorCard.y + anchorCard.cornerRadius + 2
    width: pillWidth
    height: pillHeight
    opacity: pillRoot.swallowing
             ? Math.max(0.0, (splitProgress - 0.45) / 0.55)
             : Math.min(1.0, splitProgress * 2.5)

    // =========================================================================
    // АППАРАТНАЯ ВЯЗКАЯ ПЕРЕМЫЧКА НА GPU (БЕСШОВНАЯ СТЫКОВКА С ОСНОВНЫМ ОСТРОВОМ)
    // =========================================================================
    Shape {
        id: bridgeShape
        z: 1
        visible: !pillRoot.swallowing
                 && pillRoot.gapFromCard > -4.0
                 && pillRoot.gapFromCard < 9.0
                 && pillRoot.splitProgress > 0.15
                 && neckOpacity > 0.02
        antialiasing: true
        preferredRendererType: Shape.CurveRenderer

        x: pillRoot.side === "right" ? -18 : (pillRoot.width - 8)
        y: 0
        width: 26
        height: pillRoot.pillHeight

        // Предвычисленные геометрические параметры кривой Безье
        readonly property real clampedGap: Math.min(9.0, Math.max(-4.0, pillRoot.gapFromCard))
        readonly property real stretch: (clampedGap + 4.0) / 13.0
        readonly property real neckHalfHeight: (pillRoot.pillHeight * 0.46) * Math.pow(1.0 - stretch, 1.4)
        readonly property real neckOpacity: Math.min(1.0, Math.max(0.0, (neckHalfHeight - 0.5) / 1.8))
        readonly property real midY: height * 0.5

        readonly property real leftX: pillRoot.side === "right"
                                      ? Math.max(0.0, 12.0 - clampedGap)
                                      : 2.0
        readonly property real rightX: pillRoot.side === "right"
                                       ? 24.0
                                       : Math.min(width, 14.0 + clampedGap)
        readonly property real midX: (leftX + rightX) * 0.5
        readonly property bool validNeck: neckHalfHeight >= 0.5 && (rightX - leftX) >= 2.0
        readonly property color strokeCol: Qt.tint(
            pillRoot.baseBorderColor,
            Qt.alpha(pillRoot.accentColor, bubbleBody.borderTintAlpha * 0.55)
        )

        opacity: neckOpacity

        // Заливка тела перемычки (0.5 .. height - 0.5 точно совпадает с линией 1px-рамки)
        ShapePath {
            strokeWidth: 0
            strokeColor: "transparent"
            fillColor: bridgeShape.validNeck ? Theme.bgBase : "transparent"

            startX: bridgeShape.leftX
            startY: 0.5

            PathQuad {
                x: bridgeShape.rightX
                y: 0.5
                controlX: bridgeShape.midX
                controlY: bridgeShape.midY - bridgeShape.neckHalfHeight
            }
            PathLine {
                x: bridgeShape.rightX
                y: bridgeShape.height - 0.5
            }
            PathQuad {
                x: bridgeShape.leftX
                y: bridgeShape.height - 0.5
                controlX: bridgeShape.midX
                controlY: bridgeShape.midY + bridgeShape.neckHalfHeight
            }
            PathLine {
                x: bridgeShape.leftX
                y: 0.5
            }
        }

        // Верхняя контурная дуга
        ShapePath {
            strokeWidth: 1
            strokeColor: bridgeShape.validNeck ? bridgeShape.strokeCol : "transparent"
            fillColor: "transparent"

            startX: bridgeShape.leftX
            startY: 0.5

            PathQuad {
                x: bridgeShape.rightX
                y: 0.5
                controlX: bridgeShape.midX
                controlY: bridgeShape.midY - bridgeShape.neckHalfHeight
            }
        }

        // Нижняя контурная дуга
        ShapePath {
            strokeWidth: 1
            strokeColor: bridgeShape.validNeck ? bridgeShape.strokeCol : "transparent"
            fillColor: "transparent"

            startX: bridgeShape.leftX
            startY: bridgeShape.height - 0.5

            PathQuad {
                x: bridgeShape.rightX
                y: bridgeShape.height - 0.5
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
        border.width: 1

        // Плавный коэффициент наведения и пульсация без конфликта декларативных биндингов
        property real hoverMix: pillHover.hovered ? 1.0 : 0.0
        Behavior on hoverMix { NumberAnimation { duration: pillRoot.animFast; easing.type: Easing.OutCubic } }

        property real pulsePhase: 0.0
        readonly property bool isPulsingNow: pillRoot.active && pillRoot.pulsing && !pillRoot.swallowing

        onIsPulsingNowChanged: {
            if (!isPulsingNow) pulsePhase = 0.0;
        }

        SequentialAnimation on pulsePhase {
            running: bubbleBody.isPulsingNow
            loops: Animation.Infinite
            NumberAnimation { to: 1.0; duration: 750; easing.type: Easing.InOutSine }
            NumberAnimation { to: 0.0; duration: 750; easing.type: Easing.InOutSine }
        }

        readonly property real borderTintAlpha: Math.max(bubbleBody.hoverMix * 0.85, bubbleBody.pulsePhase * 0.65)
        color: Qt.tint(Theme.bgBase, Qt.alpha(pillRoot.accentColor, bubbleBody.hoverMix * 0.10))
        border.color: Qt.tint(pillRoot.baseBorderColor, Qt.alpha(pillRoot.accentColor, borderTintAlpha))

        // Кэшируем в FBO только на время анимации полёта/масштабирования
        layer.enabled: pillRoot.splitProgress > 0.02 && pillRoot.splitProgress < 0.99
        layer.smooth: true

        transformOrigin: pillRoot.side === "right" ? Item.Left : Item.Right
        scale: (0.84 + 0.16 * Math.min(1.0, pillRoot.splitProgress * 1.2)) * (pillMa.pressed ? 0.92 : 1.0)
        Behavior on scale { NumberAnimation { duration: pillRoot.animFast; easing.type: Easing.OutQuint } }

        // Тонкий встроенный индикатор прогресса вдоль нижней кромки капли
        Rectangle {
            visible: opacity > 0.01
            opacity: pillRoot.progress >= 0.0 ? 1.0 : 0.0
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 2
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.max(8, parent.width - pillRoot.pillHeight * 0.85)
            height: 2
            radius: 1
            color: Theme.bgElevated
            Behavior on opacity { NumberAnimation { duration: pillRoot.animFast; easing.type: Easing.OutCubic } }

            Rectangle {
                width: parent.width * Math.max(0.0, Math.min(1.0, pillRoot.progress))
                height: parent.height
                radius: 1
                color: pillRoot.accentColor
                Behavior on width { NumberAnimation { duration: pillRoot.animFast; easing.type: Easing.OutQuint } }
            }
        }

        Row {
            id: contentRow
            anchors.centerIn: parent
            anchors.verticalCenterOffset: pillRoot.progress >= 0.0 ? -1 : 0
            spacing: 5

            Text {
                id: iconGlyph
                anchors.verticalCenter: parent.verticalCenter
                text: pillRoot.icon
                font.family: Theme.fontMono
                font.pixelSize: 10
                color: pillRoot.accentColor
                Behavior on color { ColorAnimation { duration: pillRoot.animFast } }
            }

            Text {
                id: labelTxt
                anchors.verticalCenter: parent.verticalCenter
                visible: pillRoot.displayText.length > 0
                width: Math.min(implicitWidth, Math.max(24, pillRoot.maxWidth - iconGlyph.implicitWidth - 24))
                elide: Text.ElideRight
                text: pillRoot.displayText
                font.family: Theme.fontMono
                font.pixelSize: 10
                font.bold: true
                font.features: ({ "tnum": 1 })
                color: Theme.textPrimary
            }
        }

        // Компактная точка-индикатор внимания
        Rectangle {
            visible: opacity > 0.01
            opacity: pillRoot.badgeDot ? 1.0 : 0.0
            scale: pillRoot.badgeDot ? 1.0 : 0.5
            anchors.top: parent.top
            anchors.right: parent.right
            anchors.topMargin: 2
            anchors.rightMargin: 3
            width: 5
            height: 5
            radius: 2.5
            color: pillRoot.badgeColor
            border.width: 1
            border.color: Theme.bgBase

            Behavior on opacity { NumberAnimation { duration: pillRoot.animFast; easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: pillRoot.animFast; easing.type: Easing.OutQuint } }
        }

        HoverHandler {
            id: pillHover
        }

        WheelHandler {
            enabled: pillRoot.active && !pillRoot.swallowing
            onWheel: (event) => pillRoot.wheelDelta(event.angleDelta.y)
        }

        MouseArea {
            id: pillMa
            anchors.fill: parent
            enabled: pillRoot.active && !pillRoot.swallowing
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            pressAndHoldInterval: 450
            cursorShape: Qt.PointingHandCursor

            onClicked: (mouse) => {
                if (mouse.button === Qt.RightButton) {
                    pillRoot.rightClicked();
                } else if (mouse.button === Qt.MiddleButton) {
                    pillRoot.middleClicked();
                } else {
                    pillRoot.clicked();
                }
            }
            onDoubleClicked: (mouse) => {
                if (mouse.button === Qt.LeftButton) {
                    pillRoot.doubleClicked();
                }
            }
            onPressAndHold: (mouse) => {
                if (mouse.button === Qt.LeftButton) {
                    pillRoot.longPressed();
                }
            }
        }
    }
}
