pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import "../../theme"

Item {
    id: stage
    required property var wall
    clip: true

    // ~14 degree diagonal split line geometry
    readonly property real diagTan: Math.tan(14.0 * Math.PI / 180.0)
    readonly property real dx: diagTan * height * 0.5
    readonly property real splitTopX: width * 0.5 + dx
    readonly property real splitBotX: width * 0.5 - dx

    function makeRng(seedVal: int): var {
        let s = seedVal >>> 0;
        return function() {
            s += 0x6D2B79F5;
            let t = Math.imul(s ^ (s >>> 15), 1 | s);
            t ^= t + Math.imul(t ^ (t >>> 7), 61 | t);
            return ((t ^ (t >>> 14)) >>> 0) / 4294967296.0;
        };
    }

    // Skewed badges are provided by standalone WallpaperSkewBadge_UI.qml (same directory)

    // Empty state fallback
    Rectangle {
        anchors.fill: parent
        visible: stage.wall.wallpapers.length === 0
        color: "#0c0c10"

        Column {
            anchors.centerIn: parent
            spacing: 10

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: stage.wall.isScanning ? "SCANNING WALLPAPERS..." : "NO WALLPAPERS FOUND"
                textFormat: Text.PlainText
                renderType: Text.QtRendering
                font.family: stage.wall.fontDisplay
                font.pixelSize: Math.round(Math.max(28, stage.height * 0.068))
                font.bold: true
                font.italic: true
                font.letterSpacing: 3
                color: "#f4f4f5"
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: stage.wall.wallpaperDirs.join("  ·  ")
                textFormat: Text.PlainText
                renderType: Text.QtRendering
                font.family: Theme.fontMono
                font.pixelSize: Math.round(Math.max(11, stage.wall.fs11))
                color: "#a1a1aa"
            }
        }
    }

    // --- LEFT VECTOR MASK (diagonal polygon) ---
    Item {
        id: leftMask
        anchors.fill: parent
        visible: false
        layer.enabled: stage.wall.visible && !stage.wall.applying
        layer.smooth: true

        Shape {
            anchors.fill: parent
            ShapePath {
                strokeWidth: 0
                strokeColor: "transparent"
                fillColor: "#ffffff"
                startX: 0; startY: 0
                PathLine { x: stage.splitTopX + 2; y: 0 }
                PathLine { x: stage.splitBotX + 2; y: stage.height }
                PathLine { x: 0; y: stage.height }
                PathLine { x: 0; y: 0 }
            }
        }
    }

    // --- RIGHT VECTOR MASK (diagonal polygon) ---
    Item {
        id: rightMask
        anchors.fill: parent
        visible: false
        layer.enabled: stage.wall.visible && !stage.wall.applying
        layer.smooth: true

        Shape {
            anchors.fill: parent
            ShapePath {
                strokeWidth: 0
                strokeColor: "transparent"
                fillColor: "#ffffff"
                startX: stage.splitTopX - 2; startY: 0
                PathLine { x: stage.width; y: 0 }
                PathLine { x: stage.width; y: stage.height }
                PathLine { x: stage.splitBotX - 2; y: stage.height }
                PathLine { x: stage.splitTopX - 2; y: 0 }
            }
        }
    }

    // --- LEFT HALF SOURCE: CURRENT WALLPAPER ---
    Item {
        id: leftSource
        anchors.fill: parent
        visible: false
        layer.enabled: stage.wall.visible && !stage.wall.applying
        layer.smooth: true

        Rectangle {
            anchors.fill: parent
            color: "#0e0e12"
        }

        Image {
            anchors.fill: parent
            source: stage.wall.currentItem ? stage.wall.toFileUrl(stage.wall.framePathFor(stage.wall.currentItem)) : ""
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: true
            sourceSize.width: Math.min(2560, Math.round(stage.width * 1.1))
            sourceSize.height: Math.min(1600, Math.round(stage.height * 1.4))
            visible: stage.wall.currentItem !== null
        }

        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0.0; color: "#5509090b" }
                GradientStop { position: 0.55; color: "#3309090b" }
                GradientStop { position: 1.0; color: "#cc09090b" }
            }
        }

        // Subtle Ben-Day halftone dots tinted with currentAccentDark
        Canvas {
            id: leftHalftoneCanvas
            anchors.fill: parent
            renderStrategy: Canvas.Cooperative
            property color dotColor: stage.wall.currentAccentDark
            onDotColorChanged: requestPaint()
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            Component.onCompleted: requestPaint()

            onPaint: {
                const ctx = getContext("2d");
                if (!ctx || width <= 0 || height <= 0) return;
                ctx.clearRect(0, 0, width, height);
                ctx.save();
                ctx.fillStyle = dotColor.toString();
                const spacing = 14;
                const maxX = Math.max(stage.splitTopX, stage.splitBotX) + 40;
                for (let y = 0; y < height; y += spacing) {
                    const rowShift = ((y / spacing) % 2) * (spacing * 0.5);
                    const fy = y / height;
                    for (let x = rowShift; x < maxX; x += spacing) {
                        const fx = x / maxX;
                        const density = Math.max(0, (1.0 - fx) * 0.35 + fy * 0.55 - 0.18);
                        if (density <= 0.02) continue;
                        const rad = Math.min(3.4, density * 4.2);
                        ctx.globalAlpha = Math.min(0.42, density * 0.55);
                        ctx.beginPath();
                        ctx.arc(x, y, rad, 0, Math.PI * 2);
                        ctx.fill();
                    }
                }
                ctx.restore();
            }
        }
    }

    MultiEffect {
        anchors.fill: parent
        visible: stage.wall.wallpapers.length > 0 && leftSource.layer.enabled && leftMask.layer.enabled
        source: leftSource.layer.enabled ? leftSource : null
        maskEnabled: leftMask.layer.enabled
        maskSource: leftMask.layer.enabled ? leftMask : null
        maskSpreadAtMin: 0.02
        saturation: -0.45
        brightness: -0.22
        contrast: 0.08
    }

    // --- RIGHT HALF SOURCE: SELECTED PREVIEW ---
    Item {
        id: rightSource
        anchors.fill: parent
        visible: false
        layer.enabled: stage.wall.visible && !stage.wall.applying
        layer.smooth: true

        Rectangle {
            anchors.fill: parent
            color: "#09090b"
        }

        Image {
            anchors.fill: parent
            source: stage.wall.activeItem ? stage.wall.toFileUrl(stage.wall.framePathFor(stage.wall.activeItem)) : ""
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: true
            sourceSize.width: Math.min(2560, Math.round(stage.width * 1.1))
            sourceSize.height: Math.min(1600, Math.round(stage.height * 1.4))
            visible: stage.wall.activeItem !== null
        }

        Loader {
            anchors.fill: parent
            active: stage.wall.visible && !stage.wall.applying && !stage.wall.peekMode
                    && Boolean(stage.wall.activeItem && stage.wall.activeItem.isAnimated && !stage.wall.activeItem.broken)
            sourceComponent: Component {
                AnimatedImage {
                    source: stage.wall.activeItem ? stage.wall.toFileUrl(String(stage.wall.activeItem.path || "")) : ""
                    fillMode: Image.PreserveAspectCrop
                    playing: stage.wall.visible && !stage.wall.applying && !stage.wall.peekMode
                    cache: false
                }
            }
        }

        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0.0; color: "#2209090b" }
                GradientStop { position: 0.6; color: "#1409090b" }
                GradientStop { position: 1.0; color: "#b809090b" }
            }
        }

        // Expressive Ben-Day halftone + tapered wedge speedlines (NO 1px spokes!)
        Canvas {
            id: rightFxCanvas
            anchors.fill: parent
            renderStrategy: Canvas.Cooperative
            // Bind to non-animated itemAccent so switching repaints once, not every animation frame
            property color accentCol: stage.wall.itemAccent(stage.wall.activeItem)
            onAccentColChanged: requestPaint()
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            Component.onCompleted: requestPaint()

            onPaint: {
                const ctx = getContext("2d");
                if (!ctx || width <= 0 || height <= 0) return;
                ctx.clearRect(0, 0, width, height);
                ctx.save();

                // 1. Halftone along diagonal slash & right/bottom edges
                const spacing = 12;
                const minX = Math.min(stage.splitTopX, stage.splitBotX) - 20;
                ctx.fillStyle = accentCol.toString();
                for (let y = 0; y < height; y += spacing) {
                    const rowShift = ((y / spacing) % 2) * (spacing * 0.5);
                    const diagX = stage.splitTopX + (stage.splitBotX - stage.splitTopX) * (y / height);
                    for (let x = Math.max(minX, Math.floor(minX / spacing) * spacing) + rowShift; x < width; x += spacing) {
                        if (x < diagX - 4) continue;
                        const dSlash = Math.max(0, 1.0 - (x - diagX) / (width * 0.14));
                        const dRight = Math.max(0, (x - width * 0.84) / (width * 0.16));
                        const dBottom = Math.max(0, (y - height * 0.72) / (height * 0.28));
                        const d = Math.max(dSlash * 0.95, dRight * 0.9, dBottom * 0.65);
                        if (d <= 0.12) continue;
                        const rad = Math.min(4.2, d * 4.4);
                        ctx.globalAlpha = Math.min(0.56, d * 0.65);
                        ctx.beginPath();
                        ctx.arc(x, y, rad, 0, Math.PI * 2);
                        ctx.fill();
                    }
                }

                // 2. Sharp tapered wedge speedlines piercing inward from edges
                const focalX = width * 0.74;
                const focalY = height * 0.43;
                const rng = stage.makeRng(771319);
                const wedgeCount = 26;
                for (let i = 0; i < wedgeCount; i++) {
                    const side = i % 3;
                    let bx = 0, by = 0;
                    if (side === 0) {
                        bx = width + 18;
                        by = rng() * height;
                    } else if (side === 1) {
                        bx = stage.splitTopX + rng() * (width - stage.splitTopX);
                        by = -18;
                    } else {
                        bx = stage.splitBotX + rng() * (width - stage.splitBotX);
                        by = height + 18;
                    }
                    const dx = focalX - bx;
                    const dy = focalY - by;
                    const lenFull = Math.hypot(dx, dy);
                    if (lenFull < 10) continue;
                    const ux = dx / lenFull;
                    const uy = dy / lenFull;
                    const px = -uy;
                    const py = ux;

                    const reach = lenFull * (0.28 + rng() * 0.34);
                    const tipX = bx + ux * reach;
                    const tipY = by + uy * reach;
                    const halfW = 5.0 + rng() * 14.0;
                    const isAccent = (i % 3 === 0);

                    ctx.globalAlpha = isAccent ? 0.38 : 0.28;
                    ctx.fillStyle = isAccent ? accentCol.toString() : "#ffffff";
                    ctx.beginPath();
                    ctx.moveTo(bx + px * halfW, by + py * halfW);
                    ctx.lineTo(tipX, tipY);
                    ctx.lineTo(bx - px * halfW, by - py * halfW);
                    ctx.closePath();
                    ctx.fill();
                }

                ctx.restore();
            }
        }
    }

    MultiEffect {
        anchors.fill: parent
        visible: stage.wall.wallpapers.length > 0 && rightSource.layer.enabled && rightMask.layer.enabled
        source: rightSource.layer.enabled ? rightSource : null
        maskEnabled: rightMask.layer.enabled
        maskSource: rightMask.layer.enabled ? rightMask : null
        maskSpreadAtMin: 0.02
    }

    // --- CENTRAL KATANA SLASH (variable-width blade + angular sparks) ---
    Canvas {
        id: slashCanvas
        anchors.fill: parent
        renderStrategy: Canvas.Cooperative
        visible: stage.wall.wallpapers.length > 0
        // Bind to non-animated itemAccent so switching repaints once, not every animation frame
        property color accentCol: stage.wall.itemAccent(stage.wall.activeItem)
        onAccentColChanged: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        Component.onCompleted: requestPaint()

        onPaint: {
            const ctx = getContext("2d");
            if (!ctx || width <= 0 || height <= 0) return;
            ctx.clearRect(0, 0, width, height);
            ctx.save();

            const x1 = stage.splitTopX;
            const y1 = -6;
            const x2 = stage.splitBotX;
            const y2 = height + 6;
            const dx = x2 - x1;
            const dy = y2 - y1;
            const len = Math.hypot(dx, dy);
            const px = -dy / len;
            const py = dx / len;

            function drawTapered(halfEnd: real, halfMid: real, fillCol: string, alpha: real): void {
                const mx = (x1 + x2) * 0.5;
                const my = (y1 + y2) * 0.5;
                ctx.globalAlpha = alpha;
                ctx.fillStyle = fillCol;
                ctx.beginPath();
                ctx.moveTo(x1 + px * halfEnd, y1 + py * halfEnd);
                ctx.lineTo(mx + px * halfMid, my + py * halfMid);
                ctx.lineTo(x2 + px * halfEnd, y2 + py * halfEnd);
                ctx.lineTo(x2 - px * halfEnd, y2 - py * halfEnd);
                ctx.lineTo(mx - px * halfMid, my - py * halfMid);
                ctx.lineTo(x1 - px * halfEnd, y1 - py * halfEnd);
                ctx.closePath();
                ctx.fill();
            }

            drawTapered(9.0, 14.5, "#09090b", 1.0);
            drawTapered(5.2, 8.8, accentCol.toString(), 0.92);
            drawTapered(2.2, 4.8, "#ffffff", 1.0);

            const rng = stage.makeRng(40491);
            for (let i = 0; i < 16; i++) {
                const t = 0.08 + rng() * 0.84;
                const sx = x1 + dx * t;
                const sy = y1 + dy * t;
                const side = rng() < 0.5 ? -1 : 1;
                const off = side * (10 + rng() * 34);
                const ang = Math.atan2(dy, dx) + side * (0.2 + rng() * 0.7);
                const sl = 8 + rng() * 24;
                const sw = 1.6 + rng() * 3.0;
                const bx = sx + px * off;
                const by = sy + py * off;
                ctx.globalAlpha = 0.88;
                ctx.fillStyle = (i % 3 === 0) ? accentCol.toString() : "#ffffff";
                ctx.beginPath();
                ctx.moveTo(bx + Math.cos(ang) * sl, by + Math.sin(ang) * sl);
                ctx.lineTo(bx - Math.sin(ang) * sw, by + Math.cos(ang) * sw);
                ctx.lineTo(bx - Math.cos(ang) * (sl * 0.35), by - Math.sin(ang) * (sl * 0.35));
                ctx.lineTo(bx + Math.sin(ang) * sw, by - Math.cos(ang) * sw);
                ctx.closePath();
                ctx.fill();
            }
            ctx.restore();
        }
    }

    // Centered tilted VS // PREVIEW plaque with +5,+5 hard shadow
    Item {
        visible: stage.wall.wallpapers.length > 0
        x: Math.round((stage.splitTopX + stage.splitBotX) * 0.5 - width * 0.5)
        y: Math.round(stage.height * 0.46 - height * 0.5)
        width: Math.round(vsTxt.implicitWidth + 28)
        height: Math.round(vsTxt.implicitHeight + 14)
        rotation: -5

        Rectangle {
            width: parent.width
            height: parent.height
            x: 5
            y: 5
            color: "#09090b"
        }
        Rectangle {
            anchors.fill: parent
            color: "#fafafa"
            border.width: 2.5
            border.color: "#09090b"
        }
        Text {
            id: vsTxt
            anchors.centerIn: parent
            text: "VS // PREVIEW"
            textFormat: Text.PlainText
            renderType: Text.QtRendering
            font.family: Theme.fontMono
            font.pixelSize: Math.round(Math.max(11, stage.height * 0.02))
            font.weight: Font.ExtraBold
            font.letterSpacing: 1.5
            color: "#09090b"
        }
    }

    // --- LEFT BOTTOM HUD: CURRENT (clean frameless) ---
    Item {
        visible: stage.wall.wallpapers.length > 0
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        anchors.leftMargin: Math.round(stage.width * 0.032)
        anchors.bottomMargin: Math.round(stage.height * 0.055)
        width: Math.round(stage.width * 0.40)
        height: Math.round(stage.height * 0.42)

        Text {
            anchors.left: parent.left
            anchors.bottom: leftHudCol.top
            anchors.bottomMargin: -22
            width: parent.width * 1.15
            text: stage.wall.itemDisplayTitle(stage.wall.currentItem)
            textFormat: Text.PlainText
            renderType: Text.QtRendering
            font.family: stage.wall.fontDisplay
            font.pixelSize: Math.round(Math.min(130, stage.height * 0.165))
            font.weight: Font.Bold
            font.italic: true
            style: Text.Outline
            styleColor: stage.wall.currentAccentDark
            color: "transparent"
            opacity: 0.55
            elide: Text.ElideRight
        }

        Column {
            id: leftHudCol
            anchors.left: parent.left
            anchors.bottom: parent.bottom
            width: parent.width
            spacing: 8

            WallpaperSkewBadge_UI {
                badgeText: stage.wall.hasRealCurrent ? "CURRENT" : "DEFAULT"
                fillColor: stage.wall.currentAccent
                textColor: stage.wall.currentContrast
                shadowOffset: 3
                fontPx: Math.round(Math.max(10, stage.wall.fs10))
            }

            Text {
                width: parent.width
                text: stage.wall.itemFileName(stage.wall.currentItem)
                textFormat: Text.PlainText
                renderType: Text.QtRendering
                font.family: stage.wall.fontDisplay
                font.pixelSize: Math.round(Math.max(24, stage.height * 0.056))
                font.weight: Font.Bold
                font.italic: true
                font.letterSpacing: 1.0
                color: "#fafafa"
                elide: Text.ElideRight
            }

            Row {
                spacing: 10
                Rectangle {
                    width: 3
                    height: Math.round(leftSpecTxt.implicitHeight)
                    color: stage.wall.currentAccent
                }
                Text {
                    id: leftSpecTxt
                    text: stage.wall.currentItem
                          ? ((stage.wall.currentItem.w || 0) + "×" + (stage.wall.currentItem.h || 0)
                             + " · " + stage.wall.itemExt(stage.wall.currentItem)
                             + " · " + (stage.wall.currentItem.sizeHuman || ""))
                          : "NO ACTIVE FILE"
                    textFormat: Text.PlainText
                    renderType: Text.QtRendering
                    font.family: Theme.fontMono
                    font.pixelSize: Math.round(Math.max(11, stage.wall.fs11))
                    color: "#d4d4d8"
                }
            }
        }
    }

    // --- RIGHT BOTTOM HUD: SELECTED PREVIEW CARD ---
    Item {
        visible: stage.wall.activeItem !== null
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.rightMargin: Math.round(stage.width * 0.032)
        anchors.bottomMargin: Math.round(stage.height * 0.05)
        width: Math.round(Math.min(640, Math.max(360, stage.width * 0.34)))
        height: Math.round(rightHudCol.implicitHeight + 36)

        // Hard offset black shadow
        Rectangle {
            width: parent.width
            height: parent.height
            x: 6
            y: 6
            color: "#09090b"
        }

        Rectangle {
            anchors.fill: parent
            color: "#d909090b"
            border.width: 1.5
            border.color: stage.wall.confirmDelete ? "#f43f5e" : stage.wall.selectedAccent

            // Corner reticle ticks
            Rectangle { width: 14; height: 3; color: "#fafafa"; anchors.top: parent.top; anchors.left: parent.left; anchors.topMargin: -1; anchors.leftMargin: -1 }
            Rectangle { width: 3; height: 14; color: "#fafafa"; anchors.top: parent.top; anchors.left: parent.left; anchors.topMargin: -1; anchors.leftMargin: -1 }
            Rectangle { width: 14; height: 3; color: "#fafafa"; anchors.bottom: parent.bottom; anchors.right: parent.right; anchors.bottomMargin: -1; anchors.rightMargin: -1 }
            Rectangle { width: 3; height: 14; color: "#fafafa"; anchors.bottom: parent.bottom; anchors.right: parent.right; anchors.bottomMargin: -1; anchors.rightMargin: -1 }

            Column {
                id: rightHudCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.leftMargin: 20
                anchors.rightMargin: 20
                spacing: 10

                Row {
                    spacing: 10

                    WallpaperSkewBadge_UI {
                        badgeText: "SELECTED // " + stage.wall.pad2(stage.wall.currentIndex + 1)
                        fillColor: stage.wall.selectedAccent
                        textColor: stage.wall.selectedContrast
                        fontPx: Math.round(Math.max(10, stage.wall.fs10))
                        shadowOffset: 3
                    }

                    // Favorite star toggle
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 26
                        height: 22
                        color: "#121216"
                        border.width: 1
                        border.color: stage.wall.isActiveFavorite ? "#facc15" : "#52525b"

                        Text {
                            anchors.centerIn: parent
                            text: stage.wall.isActiveFavorite ? "★" : "☆"
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: Theme.fontMono
                            font.pixelSize: 13
                            color: stage.wall.isActiveFavorite ? "#facc15" : "#a1a1aa"
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: stage.wall.toggleFavorite(stage.wall.activeItem)
                        }
                    }
                }

                // Bold italic condensed title with hard black offset shadow
                Item {
                    width: parent.width
                    height: Math.round(selTitleTxt.implicitHeight + 4)

                    Text {
                        x: 4
                        y: 4
                        width: parent.width
                        text: stage.wall.itemDisplayTitle(stage.wall.activeItem)
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        font.family: stage.wall.fontDisplay
                        font.pixelSize: Math.round(Math.max(32, stage.height * 0.075))
                        font.weight: Font.Bold
                        font.italic: true
                        font.letterSpacing: 1.5
                        color: "#09090b"
                        elide: Text.ElideRight
                    }

                    Text {
                        id: selTitleTxt
                        width: parent.width
                        text: stage.wall.itemDisplayTitle(stage.wall.activeItem)
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        font.family: stage.wall.fontDisplay
                        font.pixelSize: Math.round(Math.max(32, stage.height * 0.075))
                        font.weight: Font.Bold
                        font.italic: true
                        font.letterSpacing: 1.5
                        color: "#ffffff"
                        elide: Text.ElideRight
                    }
                }

                Text {
                    width: parent.width
                    text: stage.wall.confirmDelete
                          ? "PRESS DEL / X AGAIN TO TRASH FILE (ESC TO CANCEL)"
                          : (stage.wall.statusFlashText !== ""
                             ? stage.wall.statusFlashText
                             : (stage.wall.activeItem
                                ? ((stage.wall.activeItem.w || 0) + "×" + (stage.wall.activeItem.h || 0)
                                   + " · " + stage.wall.itemExt(stage.wall.activeItem)
                                   + " · EFFECT: " + stage.wall.activeEffect)
                                : ""))
                    textFormat: Text.PlainText
                    renderType: Text.QtRendering
                    font.family: Theme.fontMono
                    font.pixelSize: Math.round(Math.max(11, stage.wall.fs11))
                    font.bold: stage.wall.confirmDelete
                    color: stage.wall.confirmDelete ? "#f43f5e" : "#d4d4d8"
                    elide: Text.ElideRight
                }

                Row {
                    spacing: 12

                    Item {
                        width: Math.round(randTxt.implicitWidth + 28)
                        height: 36
                        enabled: stage.wall.wallpapers.length >= 2
                        opacity: enabled ? 1.0 : 0.4

                        Rectangle {
                            width: parent.width
                            height: parent.height
                            x: 3
                            y: 3
                            color: "#09090b"
                        }
                        Rectangle {
                            anchors.fill: parent
                            color: randM.containsMouse ? "#27272a" : "#121216"
                            border.width: 1.5
                            border.color: randM.containsMouse ? "#fafafa" : "#52525b"
                        }
                        Text {
                            id: randTxt
                            anchors.centerIn: parent
                            text: "RANDOM [R]"
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: Theme.fontMono
                            font.pixelSize: Math.round(Math.max(11, stage.wall.fs11))
                            font.weight: Font.Bold
                            color: "#fafafa"
                        }
                        MouseArea {
                            id: randM
                            anchors.fill: parent
                            hoverEnabled: true
                            enabled: parent.enabled
                            cursorShape: Qt.PointingHandCursor
                            onClicked: stage.wall.selectRandom()
                        }
                    }

                    Item {
                        width: Math.round(applyBtnTxt.implicitWidth + 36)
                        height: 36

                        Rectangle {
                            width: parent.width
                            height: parent.height
                            x: 4
                            y: 4
                            color: "#09090b"
                        }
                        Rectangle {
                            anchors.fill: parent
                            color: applyM.containsMouse ? Qt.lighter(stage.wall.selectedAccent, 1.12) : stage.wall.selectedAccent
                            border.width: 1.5
                            border.color: "#ffffff"
                        }
                        Text {
                            id: applyBtnTxt
                            anchors.centerIn: parent
                            text: "APPLY — ↵"
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: Theme.fontMono
                            font.pixelSize: Math.round(Math.max(11, stage.wall.fs11))
                            font.weight: Font.ExtraBold
                            font.letterSpacing: 1.0
                            color: stage.wall.selectedContrast
                        }
                        MouseArea {
                            id: applyM
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: stage.wall.triggerApply(stage.wall.activeItem)
                        }
                    }
                }
            }
        }
    }
}
