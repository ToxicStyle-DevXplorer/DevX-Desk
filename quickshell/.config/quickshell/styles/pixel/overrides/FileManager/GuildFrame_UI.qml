pragma ComponentBehavior: Bound
// =========================================================================
// [UI] GUILD FRAME — Carved Dark-Walnut Frame, Candles & Title Scroll Banner
// Renders the Runeforge Adventurers' Guild outer wooden frame, carved corner
// flourishes, brass scroll banner, wax-seal close stamp & glowing candles.
// Static Canvas repaints only on resize (0% idle CPU).
// =========================================================================
import QtQuick

Item {
    id: frameRoot

    required property var host

    // Layout metrics consumed by FileManager.qml
    readonly property int framePadX: 20
    readonly property int headerH: 46
    readonly property int framePadBottom: 8

    // Static outer carved walnut frame + title backing + burning wax candles
    Canvas {
        id: frameCanvas
        anchors.fill: parent
        renderStrategy: Canvas.Cooperative
        Component.onCompleted: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()

        onPaint: {
            if (width <= 0 || height <= 0) return;
            const ctx = getContext("2d");
            if (!ctx) return;
            ctx.imageSmoothingEnabled = false;
            ctx.clearRect(0, 0, width, height);

            const W = Math.round(width);
            const H = Math.round(height);
            const px = frameRoot.framePadX;
            const hh = frameRoot.headerH;

            function r(x, y, w, h, c) {
                if (w <= 0 || h <= 0) return;
                ctx.fillStyle = c;
                ctx.fillRect(Math.round(x), Math.round(y), Math.round(w), Math.round(h));
            }

            // 1. Base walnut wood frame body
            r(0, 0, W, H, "#3B2314");

            // 2. Outer dark ink silhouette border
            r(0, 0, W, 2, "#1E1008");
            r(0, H - 2, W, 2, "#1E1008");
            r(0, 0, 2, H, "#1E1008");
            r(W - 2, 0, 2, H, "#1E1008");

            // 3. Outer carved wood & antique brass bevel rim
            r(2, 2, W - 4, 2, "#9E723C");
            r(2, 4, W - 4, 2, "#5E3B22");
            r(2, H - 4, W - 4, 2, "#241309");
            r(2, H - 6, W - 4, 2, "#6E4920");
            r(2, 2, 2, H - 4, "#8C6130");
            r(4, 2, 2, H - 4, "#5E3B22");
            r(W - 4, 2, 2, H - 4, "#241309");
            r(W - 6, 2, 2, H - 4, "#5E3B22");

            // 4. Top header beam with subtle horizontal wood grain
            r(6, 6, W - 12, hh - 8, "#4A2F1D");
            r(6, 6, W - 12, 2, "#6E482C");
            r(6, hh - 4, W - 12, 2, "#1E1008");
            r(6, hh - 2, W - 12, 2, "#9E723C");
            ctx.fillStyle = "rgba(30, 16, 8, 0.25)";
            for (let gx = 16; gx < W - 30; gx += 74) {
                ctx.fillRect(gx, 14, 34, 1);
                ctx.fillRect(gx + 22, 28, 28, 1);
            }

            // 5. Recessed wooden shelf behind the 2-row toolbar (y = hh .. hh+96)
            const shelfH = 98;
            r(6, hh, W - 12, shelfH, "#4A2F1D");
            r(6, hh, W - 12, 2, "#321D10");
            r(6, hh + 48, W - 12, 2, "#2A180D");
            r(6, hh + 50, W - 12, 1, "#623E25");
            // Subtle grain lines across wood shelf
            ctx.fillStyle = "rgba(30, 16, 8, 0.22)";
            for (let gx = 20; gx < W - 40; gx += 92) {
                ctx.fillRect(gx, hh + 14, 42, 1);
                ctx.fillRect(gx + 18, hh + 34, 36, 1);
                ctx.fillRect(gx + 8, hh + 68, 44, 1);
                ctx.fillRect(gx + 26, hh + 84, 30, 1);
            }
            // Lower brass trim separating toolbar shelf from main parchment panels
            r(6, hh + shelfH - 3, W - 12, 1, "#1E1008");
            r(6, hh + shelfH - 2, W - 12, 2, "#9E723C");

            // 6. Left & right carved pillars with brass scroll-leaf flourishes
            function drawPillarFlourish(cx, y) {
                r(cx - 3, y, 6, 2, "#9E723C");
                r(cx - 4, y + 2, 2, 6, "#7D582E");
                r(cx + 2, y + 2, 2, 6, "#B88B4E");
                r(cx - 2, y + 4, 4, 2, "#C99955");
                r(cx - 3, y + 8, 6, 2, "#6E4920");
            }
            r(6, hh, px - 6, H - hh - 6, "#422717");
            r(px - 2, hh, 2, H - hh - 6, "#7D582E");
            r(W - px, hh, px - 6, H - hh - 6, "#422717");
            r(W - px, hh, 2, H - hh - 6, "#7D582E");
            for (let py = hh + shelfH + 24; py < H - 48; py += 58) {
                drawPillarFlourish(12, py);
                drawPillarFlourish(W - 12, py);
            }

            // Corner brass scroll accents in header
            function drawHeaderScroll(sx, ox) {
                function d(dx, dy, w, h, c) {
                    const x = sx > 0 ? (ox + dx) : (ox - dx - w);
                    r(x, dy, w, h, c);
                }
                d(0, 11, 28, 3, "#9E723C");
                d(2, 14, 18, 2, "#C99955");
                d(24, 13, 12, 3, "#7D582E");
                d(0, 29, 26, 3, "#7D582E");
                d(2, 27, 16, 2, "#B88B4E");
                d(8, 17, 10, 8, "#6E4920");
                d(10, 19, 6, 4, "#D6A65C");
                d(34, 18, 8, 6, "#9E723C");
                d(42, 20, 6, 2, "#C99955");
            }
            drawHeaderScroll(1, 14);
            drawHeaderScroll(-1, W - 14);

            // 7. Two glowing wax candles in brass wall sconces on toolbar shelf (left & right)
            function drawCandle(cx, baseY) {
                // Soft warm radial candlelight halo
                const g = ctx.createRadialGradient(cx, baseY - 38, 2, cx, baseY - 38, 42);
                g.addColorStop(0.0, "rgba(255, 224, 130, 0.42)");
                g.addColorStop(0.42, "rgba(255, 175, 70, 0.16)");
                g.addColorStop(1.0, "rgba(255, 150, 40, 0.0)");
                ctx.fillStyle = g;
                ctx.fillRect(cx - 42, baseY - 80, 84, 86);

                // Brass wall sconce bracket
                r(cx - 7, baseY - 2, 14, 3, "#1E1008");
                r(cx - 6, baseY - 1, 12, 2, "#C99955");
                r(cx - 4, baseY + 1, 8, 3, "#9E723C");
                r(cx - 2, baseY + 4, 4, 6, "#6E4920");
                r(cx - 5, baseY + 9, 10, 3, "#8C6130");
                r(cx - 4, baseY + 10, 8, 1, "#D6A65C");

                // Beeswax candle body with melted drip
                r(cx - 5, baseY - 26, 10, 25, "#1E1008");
                r(cx - 4, baseY - 25, 8, 24, "#EFE0BE");
                r(cx - 4, baseY - 25, 2, 24, "#FFF7E2");
                r(cx + 2, baseY - 25, 2, 24, "#D2B686");
                // Wax drip on side
                r(cx + 1, baseY - 25, 2, 9, "#FFF5DC");
                r(cx - 3, baseY - 25, 2, 5, "#FFF5DC");

                // Wick
                r(cx, baseY - 29, 1, 4, "#26160B");

                // Candle flame (warm outer orange -> bright cream core)
                r(cx - 3, baseY - 39, 7, 10, "rgba(255, 140, 35, 0.55)");
                r(cx - 2, baseY - 41, 5, 11, "#F59E0B");
                r(cx - 1, baseY - 43, 3, 2, "#F59E0B");
                r(cx - 1, baseY - 39, 3, 8, "#FFE68A");
                r(cx, baseY - 37, 1, 5, "#FFFDF2");
            }

            drawCandle(32, hh + 66);
            drawCandle(W - 32, hh + 66);
        }
    }

    // Top Header Bar (Title Scroll Banner + Right Window Buttons + Red Wax Seal ×)
    Item {
        id: headerBar
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: frameRoot.headerH

        // CENTER: Ornate curled parchment title scroll banner
        Item {
            id: titleBanner
            readonly property int maxBannerW: Math.max(240, headerBar.width - 260)
            anchors.centerIn: parent
            height: 32
            width: Math.min(maxBannerW, titleTxt.implicitWidth + 68)

            // Shadow
            Rectangle { x: 2; y: 3; width: parent.width; height: parent.height; color: "#551E1008" }

            // Left scroll curl flap
            Rectangle {
                x: -6; y: 3; width: 12; height: parent.height - 6
                color: "#DFC89A"; border.width: 2; border.color: "#5E3B22"
            }
            // Right scroll curl flap
            Rectangle {
                x: parent.width - 6; y: 3; width: 12; height: parent.height - 6
                color: "#DFC89A"; border.width: 2; border.color: "#5E3B22"
            }

            // Main parchment banner body
            Rectangle {
                anchors.fill: parent
                color: "#F3E7CC"
                border.width: 2
                border.color: "#7D582E"

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 2
                    color: "transparent"
                    border.width: 1
                    border.color: "#C99955"
                }

                // Small brass rivets on banner corners
                Rectangle { x: 5; y: 5; width: 2; height: 2; color: "#7D582E" }
                Rectangle { x: parent.width - 7; y: 5; width: 2; height: 2; color: "#7D582E" }
                Rectangle { x: 5; y: parent.height - 7; width: 2; height: 2; color: "#7D582E" }
                Rectangle { x: parent.width - 7; y: parent.height - 7; width: 2; height: 2; color: "#7D582E" }

                Text {
                    id: titleTxt
                    anchors.centerIn: parent
                    width: Math.min(implicitWidth, Math.max(120, titleBanner.maxBannerW - 44))
                    horizontalAlignment: Text.AlignHCenter
                    text: "RUNEFORGE ADVENTURERS' GUILD • ARCHIVES & FILE MANAGER v1.4"
                    textFormat: Text.PlainText
                    renderType: Text.QtRendering
                    color: "#26160B"
                    font.family: frameRoot.host.fontUi
                    font.pixelSize: 13
                    font.bold: true
                    font.letterSpacing: 0.6
                    elide: Text.ElideRight
                }
            }
        }

        // RIGHT: Carved bronze window controls + crimson wax seal ×
        Row {
            anchors.right: parent.right
            anchors.rightMargin: 16
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6

            // Minimize / hide
            BronzeRoundBtn {
                glyph: "−"
                onClicked: frameRoot.host.open = false
            }
            // Maximize toggle
            BronzeRoundBtn {
                glyph: frameRoot.host.winMaximized ? "❐" : "□"
                onClicked: frameRoot.host.toggleWinMaximize()
            }
            // Red Wax Seal Close Stamp
            Rectangle {
                id: waxBtn
                width: 28
                height: 28
                radius: 14
                color: waxMa.containsMouse ? "#C84336" : "#9B2C24"
                border.width: 2
                border.color: waxMa.containsMouse ? "#F28A78" : "#5E1610"

                // Inner stamped ring
                Rectangle {
                    anchors.centerIn: parent
                    width: 20
                    height: 20
                    radius: 10
                    color: "transparent"
                    border.width: 1
                    border.color: "#E06C5E"
                    opacity: 0.72
                }

                Text {
                    anchors.centerIn: parent
                    anchors.verticalCenterOffset: -1
                    text: "×"
                    textFormat: Text.PlainText
                    renderType: Text.QtRendering
                    color: "#F9E6C8"
                    font.family: frameRoot.host.fontMono
                    font.pixelSize: 15
                    font.bold: true
                }

                MouseArea {
                    id: waxMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: frameRoot.host.open = false
                }
            }
        }
    }

    component BronzeRoundBtn: Rectangle {
        id: brb
        property string glyph: ""
        signal clicked()

        width: 22
        height: 22
        radius: 11
        color: brbMa.containsMouse ? "#D6A65C" : "#B38240"
        border.width: 2
        border.color: "#4B3019"

        Rectangle {
            anchors.centerIn: parent
            width: 14
            height: 14
            radius: 7
            color: "transparent"
            border.width: 1
            border.color: "#FFE08A"
            opacity: 0.45
        }

        Text {
            anchors.centerIn: parent
            anchors.verticalCenterOffset: -1
            text: brb.glyph
            textFormat: Text.PlainText
            renderType: Text.QtRendering
            color: "#26160B"
            font.family: frameRoot.host.fontMono
            font.pixelSize: 11
            font.bold: true
        }

        MouseArea {
            id: brbMa
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: brb.clicked()
        }
    }
}
