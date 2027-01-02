pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import "../../theme"

Rectangle {
    id: carouselBand
    required property var wall
    color: "#0b0b0e"
    clip: true

    // Skewed badges are provided by standalone WallpaperSkewBadge_UI.qml (same directory)

    // Single cached diagonal hatching Canvas
    Canvas {
        anchors.fill: parent
        renderStrategy: Canvas.Cooperative
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        Component.onCompleted: requestPaint()

        onPaint: {
            const ctx = getContext("2d");
            if (!ctx || width <= 0 || height <= 0) return;
            ctx.clearRect(0, 0, width, height);
            ctx.save();
            ctx.strokeStyle = "#17171c";
            ctx.lineWidth = 1.0;
            const step = 18;
            ctx.beginPath();
            for (let x = -height; x < width + height; x += step) {
                ctx.moveTo(x, height);
                ctx.lineTo(x + height, 0);
            }
            ctx.stroke();
            ctx.restore();
        }
    }

    // Crisp top divider
    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: 2
        color: carouselBand.wall.cBorderDim
    }

    // Left tall arrow '<'
    Rectangle {
        id: leftArrowBtn
        z: 20
        anchors.left: parent.left
        anchors.leftMargin: Math.round(carouselBand.width * 0.015)
        anchors.verticalCenter: parent.verticalCenter
        width: Math.round(Math.max(36, carouselBand.width * 0.028))
        height: Math.round(carouselBand.height * 0.68)
        color: leftArrM.containsMouse ? "#27272a" : "#121216"
        border.width: 1.5
        border.color: leftArrM.containsMouse ? "#fafafa" : "#3f3f46"

        Text {
            anchors.centerIn: parent
            text: "<"
            textFormat: Text.PlainText
            renderType: Text.QtRendering
            font.family: Theme.fontMono
            font.pixelSize: 22
            font.weight: Font.Bold
            color: "#fafafa"
        }

        MouseArea {
            id: leftArrM
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: carouselBand.wall.stepWallpaper(-1)
        }
    }

    // Right tall arrow '>'
    Rectangle {
        id: rightArrowBtn
        z: 20
        anchors.right: parent.right
        anchors.rightMargin: Math.round(carouselBand.width * 0.015)
        anchors.verticalCenter: parent.verticalCenter
        width: Math.round(Math.max(36, carouselBand.width * 0.028))
        height: Math.round(carouselBand.height * 0.68)
        color: rightArrM.containsMouse ? "#27272a" : "#121216"
        border.width: 1.5
        border.color: rightArrM.containsMouse ? "#fafafa" : "#3f3f46"

        Text {
            anchors.centerIn: parent
            text: ">"
            textFormat: Text.PlainText
            renderType: Text.QtRendering
            font.family: Theme.fontMono
            font.pixelSize: 22
            font.weight: Font.Bold
            color: "#fafafa"
        }

        MouseArea {
            id: rightArrM
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: carouselBand.wall.stepWallpaper(1)
        }
    }

    // 5-card skewed parallelogram carousel
    ListView {
        id: thumbList
        anchors.left: leftArrowBtn.right
        anchors.right: rightArrowBtn.left
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.leftMargin: 18
        anchors.rightMargin: 18
        orientation: ListView.Horizontal
        spacing: Math.round(Math.max(14, carouselBand.width * 0.012))
        clip: false
        boundsBehavior: Flickable.StopAtBounds
        model: carouselBand.wall.wallpapers
        currentIndex: carouselBand.wall.currentIndex
        highlightMoveDuration: 220
        preferredHighlightBegin: Math.max(0, (width - cardSlotW) * 0.5)
        preferredHighlightEnd: Math.max(0, (width + cardSlotW) * 0.5)
        highlightRangeMode: ListView.ApplyRange

        readonly property real cardSlotW: Math.round(Math.max(180, (width - spacing * 4) / 5.1))
        readonly property real cardSlotH: Math.round(height * 0.74)

        WheelHandler {
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: (wheel) => {
                const d = wheel.angleDelta.y !== 0 ? wheel.angleDelta.y : wheel.angleDelta.x;
                if (d > 0) carouselBand.wall.stepWallpaper(-1);
                else if (d < 0) carouselBand.wall.stepWallpaper(1);
                wheel.accepted = true;
            }
        }

        delegate: Item {
            id: cardDelegate
            required property var modelData
            required property int index

            readonly property bool isSel: index === carouselBand.wall.currentIndex
            readonly property bool isAct: Boolean(modelData && modelData.path && String(modelData.path) === carouselBand.wall.currentSystemWall)
            readonly property bool isLive: Boolean(modelData && (modelData.isVideo || modelData.isAnimated))
            readonly property color cardAccent: carouselBand.wall.itemAccent(modelData)
            readonly property color cardContrast: carouselBand.wall.itemContrast(modelData)
            readonly property real cardW: thumbList.cardSlotW
            readonly property real cardH: thumbList.cardSlotH
            readonly property real skewAmt: Math.round(cardH * 0.14)

            width: thumbList.cardSlotW
            height: thumbList.height
            z: isSel ? 10 : 1

            Item {
                id: cardBody
                width: cardDelegate.cardW
                height: cardDelegate.cardH
                anchors.horizontalCenter: parent.horizontalCenter
                y: Math.round((parent.height - height) * 0.5 + (cardDelegate.isSel ? -10 : 4))
                scale: cardDelegate.isSel ? 1.06 : 1.0

                Behavior on y { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

                // Hard offset black parallelogram shadow
                Shape {
                    width: parent.width
                    height: parent.height
                    x: cardDelegate.isSel ? 6 : 4
                    y: cardDelegate.isSel ? 6 : 4
                    ShapePath {
                        strokeWidth: 0
                        strokeColor: "transparent"
                        fillColor: "#000000"
                        startX: cardDelegate.skewAmt; startY: 0
                        PathLine { x: cardBody.width; y: 0 }
                        PathLine { x: cardBody.width - cardDelegate.skewAmt; y: cardBody.height }
                        PathLine { x: 0; y: cardBody.height }
                        PathLine { x: cardDelegate.skewAmt; y: 0 }
                    }
                }

                // Vector parallelogram mask
                Item {
                    id: cardMask
                    anchors.fill: parent
                    visible: false
                    layer.enabled: carouselBand.wall.visible && !carouselBand.wall.applying
                    layer.smooth: true
                    Shape {
                        anchors.fill: parent
                        ShapePath {
                            strokeWidth: 0
                            strokeColor: "transparent"
                            fillColor: "#ffffff"
                            startX: cardDelegate.skewAmt; startY: 0
                            PathLine { x: cardBody.width; y: 0 }
                            PathLine { x: cardBody.width - cardDelegate.skewAmt; y: cardBody.height }
                            PathLine { x: 0; y: cardBody.height }
                            PathLine { x: cardDelegate.skewAmt; y: 0 }
                        }
                    }
                }

                // Thumbnail + bottom scrim
                Item {
                    id: cardSrc
                    anchors.fill: parent
                    visible: false
                    layer.enabled: carouselBand.wall.visible && !carouselBand.wall.applying
                    layer.smooth: true

                    Rectangle {
                        anchors.fill: parent
                        color: "#15151a"
                    }

                    Image {
                        anchors.fill: parent
                        source: (cardDelegate.modelData && !cardDelegate.modelData.broken)
                                ? carouselBand.wall.toFileUrl(String(cardDelegate.modelData.thumbPath || cardDelegate.modelData.path || ""))
                                : ""
                        fillMode: Image.PreserveAspectCrop
                        sourceSize: Qt.size(480, 270)
                        asynchronous: true
                        cache: true
                    }

                    Rectangle {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        height: parent.height * 0.54
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: "transparent" }
                            GradientStop { position: 1.0; color: "#eb09090b" }
                        }
                    }
                }

                MultiEffect {
                    anchors.fill: parent
                    visible: cardSrc.layer.enabled && cardMask.layer.enabled
                    source: cardSrc.layer.enabled ? cardSrc : null
                    maskEnabled: cardMask.layer.enabled
                    maskSource: cardMask.layer.enabled ? cardMask : null
                    maskSpreadAtMin: 0.03
                    brightness: cardDelegate.isSel ? 0.04 : -0.10
                }

                // Outer parallelogram border (ALWAYS in this wallpaper's OWN dynamic accentColor!)
                Shape {
                    anchors.fill: parent
                    ShapePath {
                        fillColor: "transparent"
                        strokeColor: cardDelegate.cardAccent
                        strokeWidth: cardDelegate.isSel ? 3.5 : 2.0
                        startX: cardDelegate.skewAmt; startY: 0
                        PathLine { x: cardBody.width; y: 0 }
                        PathLine { x: cardBody.width - cardDelegate.skewAmt; y: cardBody.height }
                        PathLine { x: 0; y: cardBody.height }
                        PathLine { x: cardDelegate.skewAmt; y: 0 }
                    }
                }

                // Double crisp white inner border on selected card
                Shape {
                    visible: cardDelegate.isSel
                    anchors.fill: parent
                    ShapePath {
                        fillColor: "transparent"
                        strokeColor: "#ffffff"
                        strokeWidth: 1.4
                        startX: cardDelegate.skewAmt + 2.5; startY: 3
                        PathLine { x: cardBody.width - 3.5; y: 3 }
                        PathLine { x: cardBody.width - cardDelegate.skewAmt - 2.5; y: cardBody.height - 3 }
                        PathLine { x: 3.5; y: cardBody.height - 3 }
                        PathLine { x: cardDelegate.skewAmt + 2.5; y: 3 }
                    }
                }

                // Top-right badges: LIVE / ACTIVE (green) / PREVIEW (cardAccent)
                Row {
                    anchors.top: parent.top
                    anchors.right: parent.right
                    anchors.topMargin: 8
                    anchors.rightMargin: 10
                    spacing: 5

                    WallpaperSkewBadge_UI {
                        visible: cardDelegate.isLive
                        badgeText: "LIVE"
                        fillColor: "#18181b"
                        textColor: cardDelegate.cardAccent
                        skewDeg: -8
                        fontPx: 9
                        padX: 7
                        padY: 2
                        shadowOffset: 2
                    }

                    WallpaperSkewBadge_UI {
                        visible: cardDelegate.isAct
                        badgeText: "ACTIVE"
                        fillColor: "#22c55e"
                        textColor: "#052e16"
                        skewDeg: -8
                        fontPx: 9
                        padX: 7
                        padY: 2
                        shadowOffset: 2
                    }

                    WallpaperSkewBadge_UI {
                        visible: cardDelegate.isSel
                        badgeText: "PREVIEW"
                        fillColor: cardDelegate.cardAccent
                        textColor: cardDelegate.cardContrast
                        skewDeg: -8
                        fontPx: 9
                        padX: 7
                        padY: 2
                        shadowOffset: 2
                    }
                }

                // Bottom-left: 01 NAME
                Text {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.leftMargin: Math.round(cardDelegate.skewAmt * 0.55 + 8)
                    anchors.rightMargin: Math.round(cardDelegate.skewAmt * 0.75 + 10)
                    anchors.bottomMargin: 8
                    text: carouselBand.wall.pad2(cardDelegate.index + 1) + " " + carouselBand.wall.itemDisplayTitle(cardDelegate.modelData)
                    textFormat: Text.PlainText
                    renderType: Text.QtRendering
                    font.family: Theme.fontMono
                    font.pixelSize: 11
                    font.weight: cardDelegate.isSel ? Font.ExtraBold : Font.Bold
                    color: cardDelegate.isSel ? cardDelegate.cardAccent : "#f4f4f5"
                    elide: Text.ElideRight
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        carouselBand.wall.jumpToWallpaper(cardDelegate.index);
                        carouselBand.wall.keyScope.forceActiveFocus();
                    }
                    onDoubleClicked: {
                        carouselBand.wall.jumpToWallpaper(cardDelegate.index);
                        carouselBand.wall.triggerApply(cardDelegate.modelData);
                    }
                }
            }
        }
    }
}
