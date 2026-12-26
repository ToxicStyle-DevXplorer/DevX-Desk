pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import "../../theme"

Item {
    id: pillRoot
    property var sty: Theme.resolveStyle("island")
    Connections {
        target: Theme
        function onComponentOverrideChanged(id: string): void {
            if (id === "" || id === "island") pillRoot.sty = Theme.resolveStyle("island");
        }
    }

    required property Item anchorCard
    property color baseBorderColor: pillRoot.sty.border
    property string side: "right" // "right" или "left"
    property bool active: false
    // Когда основной остров раскрывается, капля мгновенно поглощается, не улетая вбок
    property bool swallowing: false
    readonly property bool hovered: pillHover.hovered

    property string icon: ""
    property string text: ""
    property string hoverText: ""
    property color accentColor: pillRoot.sty.accent
    property bool pulsing: false
    property bool badgeDot: false
    property color badgeColor: pillRoot.sty.dangerSolid
    property real progress: -1.0 // 0.0 .. 1.0 (отрицательное значение отключает индикатор)
    property real maxWidth: 204

    signal clicked()
    signal doubleClicked()
    signal rightClicked()
    signal middleClicked()
    signal longPressed()
    signal wheelDelta(real deltaY)

    // --- Единая сетка отступов и таймингов (из Settings) ---
    readonly property int gridGap: 6
    readonly property int animFast: pillRoot.sty.dur(145)
    readonly property int animSmooth: pillRoot.sty.dur(260)

    property real splitProgress: active ? 1.0 : 0.0

    Behavior on splitProgress {
        enabled: pillRoot.sty.allowAnims
        NumberAnimation {
            duration: pillRoot.sty.dur(pillRoot.swallowing ? 165 : 290)
            easing.type: pillRoot.sty.easeStd
        }
    }

    visible: splitProgress > 0.02

    readonly property string displayText: (pillHover.hovered && hoverText.length > 0) ? hoverText : text
    // 26px высота сателлита идеально центрируется внутри 30px-капсулы основного острова (по 2px сверху и снизу)
    readonly property real pillHeight: 26
    readonly property real pillRadius: Math.min(pillHeight / 2, Math.max(7, Math.round((pillHeight / 2) * Math.max(0.65, pillRoot.sty.rMul))))
    readonly property real maxGap: 9
    readonly property real currentGap: maxGap * Math.max(0, (splitProgress - 0.35) / 0.65)

    // Округление до 2px + табличные цифры убирают вибрацию при тике таймера/секундомера
    readonly property real rawPillWidth: Math.ceil((contentRow.implicitWidth + (displayText.length > 0 ? 18 : 14)) / 2) * 2
    readonly property real targetPillWidth: Math.min(maxWidth, Math.max(pillHeight, rawPillWidth))
    property real pillWidth: targetPillWidth

    Behavior on pillWidth {
        enabled: pillRoot.sty.allowAnims && pillRoot.splitProgress > 0.15 && !pillRoot.swallowing
        NumberAnimation {
            duration: pillRoot.animFast
            easing.type: pillRoot.sty.easeStd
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
    // ЛЕНИВАЯ АППАРАТНАЯ ВЯЗКАЯ ПЕРЕМЫЧКА НА GPU (ТОЛЬКО ВО ВРЕМЯ ОТРЫВА)
    // =========================================================================
    Loader {
        z: 1
        active: !Theme.uiPerfMode
                && !pillRoot.swallowing
                && pillRoot.gapFromCard > -4.0
                && pillRoot.gapFromCard < 9.0
                && pillRoot.splitProgress > 0.15
        visible: active
        sourceComponent: bridgeShapeComp
    }

    Component {
        id: bridgeShapeComp
        Shape {
            id: bridgeShape
            antialiasing: true
            preferredRendererType: Shape.CurveRenderer

            x: pillRoot.side === "right" ? -18 : (pillRoot.width - 8)
            y: 0
            width: 26
            height: pillRoot.pillHeight

            readonly property real clampedGap: Math.min(9.0, Math.max(-4.0, pillRoot.gapFromCard))
            readonly property real stretch: (clampedGap + 4.0) / 13.0
            readonly property real neckHalfHeight: (pillRoot.pillHeight * 0.46) * Math.pow(Math.max(0.0, 1.0 - stretch), 1.4)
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
            readonly property color fillCol: Qt.alpha(pillRoot.sty.bg, pillRoot.sty.alpha)
            readonly property color strokeCol: Qt.tint(
                pillRoot.baseBorderColor,
                Qt.alpha(pillRoot.accentColor, Math.max(0.28, bubbleBody.borderTintAlpha * 0.65))
            )

            opacity: neckOpacity
            visible: neckOpacity > 0.02

            ShapePath {
                strokeWidth: 0
                strokeColor: "transparent"
                fillColor: bridgeShape.validNeck ? bridgeShape.fillCol : "transparent"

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
    }

    // =========================================================================
    // САМА ОТДЕЛИВШАЯСЯ ХРУСТАЛЬНАЯ КАПЛЯ
    // =========================================================================
    Rectangle {
        id: bubbleBody
        z: 2
        anchors.fill: parent
        radius: pillRoot.pillRadius
        border.width: 1
        clip: true

        property real hoverMix: pillHover.hovered ? 1.0 : 0.0
        Behavior on hoverMix { enabled: pillRoot.sty.allowAnims; NumberAnimation { duration: pillRoot.animFast; easing.type: Easing.OutCubic } }

        property real pulsePhase: 0.0
        readonly property bool isPulsingNow: pillRoot.visible && pillRoot.active && pillRoot.pulsing && !pillRoot.swallowing

        onIsPulsingNowChanged: {
            if (!isPulsingNow) pulsePhase = 0.0;
        }

        SequentialAnimation on pulsePhase {
            running: bubbleBody.isPulsingNow && pillRoot.sty.allowAnims
            loops: Animation.Infinite
            NumberAnimation { to: 1.0; duration: 760; easing.type: Easing.InOutSine }
            NumberAnimation { to: 0.0; duration: 760; easing.type: Easing.InOutSine }
            onRunningChanged: if (!running) bubbleBody.pulsePhase = 0.0
        }

        readonly property real borderTintAlpha: Math.max(bubbleBody.hoverMix * 0.85, bubbleBody.pulsePhase * 0.72)
        readonly property color surfaceBase: Qt.alpha(pillRoot.sty.bg, pillRoot.sty.alpha)
        color: Qt.tint(surfaceBase, Qt.alpha(pillRoot.accentColor, bubbleBody.hoverMix * (pillRoot.sty.isDark ? 0.12 : 0.08) + bubbleBody.pulsePhase * 0.06))
        border.color: Qt.tint(pillRoot.baseBorderColor, Qt.alpha(pillRoot.accentColor, borderTintAlpha))

        // Кэшируем в FBO строго на время полёта/отрыва (никогда в покое!)
        layer.enabled: pillRoot.splitProgress > 0.02 && pillRoot.splitProgress < 0.99
        layer.smooth: true

        transformOrigin: pillRoot.side === "right" ? Item.Left : Item.Right
        scale: (0.84 + 0.16 * Math.min(1.0, pillRoot.splitProgress * 1.2)) * (pillMa.pressed ? 0.92 : 1.0)
        Behavior on scale { enabled: pillRoot.sty.allowAnims; NumberAnimation { duration: pillRoot.animFast; easing.type: pillRoot.sty.easeStd } }

        // Внутренний верхний Specular-ободок
        Rectangle {
            anchors.fill: parent
            anchors.margins: 1
            radius: Math.max(0, parent.radius - 1)
            color: "transparent"
            border.width: 1
            border.color: pillRoot.sty.specTop
            opacity: pillRoot.sty.isDark ? 0.45 : 0.78
            enabled: false
        }

        // Тонкий встроенный индикатор прогресса вдоль нижней кромки капли (GPU Scale)
        Rectangle {
            visible: opacity > 0.01
            opacity: pillRoot.progress >= 0.0 ? 1.0 : 0.0
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 2.5
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.max(8, parent.width - pillRoot.pillHeight * 0.85)
            height: 2
            radius: 1
            color: pillRoot.sty.trackBg
            Behavior on opacity { enabled: pillRoot.sty.allowAnims; NumberAnimation { duration: pillRoot.animFast; easing.type: Easing.OutCubic } }

            Rectangle {
                anchors.fill: parent
                radius: 1
                color: pillRoot.accentColor
                transform: Scale {
                    origin.x: 0
                    xScale: Math.max(0.0, Math.min(1.0, pillRoot.progress))
                    Behavior on xScale { enabled: pillRoot.sty.allowAnims; NumberAnimation { duration: pillRoot.animFast; easing.type: pillRoot.sty.easeStd } }
                }
                Behavior on color { enabled: pillRoot.sty.allowAnims; ColorAnimation { duration: pillRoot.animFast } }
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
                textFormat: Text.PlainText
                font.family: pillRoot.sty.fontMono
                font.pixelSize: 10
                color: pillRoot.accentColor
                Behavior on color { enabled: pillRoot.sty.allowAnims; ColorAnimation { duration: pillRoot.animFast } }
            }

            Text {
                id: labelTxt
                anchors.verticalCenter: parent.verticalCenter
                visible: pillRoot.displayText.length > 0
                width: Math.min(implicitWidth, Math.max(24, pillRoot.maxWidth - iconGlyph.implicitWidth - 26))
                elide: Text.ElideRight
                text: pillRoot.displayText
                textFormat: Text.PlainText
                font.family: pillRoot.sty.fontMono
                font.pixelSize: 10
                font.bold: true
                font.features: ({ "tnum": 1 })
                color: pillRoot.sty.text
            }
        }

        // Компактная точка-индикатор внимания
        Rectangle {
            visible: opacity > 0.01
            opacity: pillRoot.badgeDot ? 1.0 : 0.0
            scale: pillRoot.badgeDot ? 1.0 : 0.5
            anchors.top: parent.top
            anchors.right: parent.right
            anchors.topMargin: 2.5
            anchors.rightMargin: 3.5
            width: 5.5
            height: 5.5
            radius: 2.75
            color: pillRoot.badgeColor
            border.width: 1
            border.color: pillRoot.sty.bg

            Behavior on opacity { enabled: pillRoot.sty.allowAnims; NumberAnimation { duration: pillRoot.animFast; easing.type: Easing.OutCubic } }
            Behavior on scale { enabled: pillRoot.sty.allowAnims; NumberAnimation { duration: pillRoot.animFast; easing.type: pillRoot.sty.easeStd } }
        }

        HoverHandler {
            id: pillHover
            enabled: pillRoot.active && !pillRoot.swallowing
        }

        WheelHandler {
            enabled: pillRoot.active && !pillRoot.swallowing
            onWheel: (event) => pillRoot.wheelDelta(event.angleDelta.y)
        }

        MouseArea {
            id: pillMa
            anchors.fill: parent
            enabled: pillRoot.active && !pillRoot.swallowing
            hoverEnabled: false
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
