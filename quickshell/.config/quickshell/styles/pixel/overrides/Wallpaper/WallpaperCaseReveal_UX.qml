pragma ComponentBehavior: Bound

import QtQuick

// Brawl Stars Case-Opening x 128-bit Pixel Tarot Card Reveal:
//   0.00..0.20s  Card flies to center, golden pixel sunbeams spin up
//   0.20..0.48s  2 rhythmic charge pulses, pixel shake, glowing cracks leak light
//   0.46..0.68s  Dispatches real wallpaper switch under blinding light burst + 8 card shards blast out
//   0.68..0.88s  Full-screen light dissolves cleanly into the new wallpaper
Item {
    id: revealRoot

    required property string cardArtSrc
    required property string cardTitle
    required property string romanNum
    required property bool isLive
    required property string pixelFont
    required property real uiScale
    property int px: 2
    property int cardSrcW: 960
    property int cardSrcH: 640

    property real elapsed: 0.0
    property bool _dispatched: false
    property bool _peakSignaled: false
    readonly property real totalDur: 0.76

    readonly property int cardW: Math.round(210 * uiScale)
    readonly property int cardH: Math.round(344 * uiScale)

    signal dispatchRequested()
    signal lightPeakReached()
    signal skipped()
    signal finished()

    // Computed animation envelopes (144 FPS pure GPU bindings)
    readonly property real summonT: Math.min(1.0, elapsed / 0.20)
    readonly property real outBackSummon: {
        const u = summonT - 1.0;
        const c1 = 1.70158;
        const c3 = c1 + 1.0;
        return 1.0 + c3 * u * u * u + c1 * u * u;
    }
    readonly property real pulseEnv: {
        if (elapsed < 0.20 || elapsed >= 0.48) return 0.0;
        const pt = (elapsed - 0.20) / 0.28;
        const p1 = Math.sin(Math.min(1.0, pt * 2.0) * Math.PI) * 0.14;
        const p2 = pt > 0.48 ? Math.sin(Math.min(1.0, (pt - 0.48) / 0.52) * Math.PI) * 0.24 : 0.0;
        return p1 + p2 + pt * 0.28;
    }
    readonly property real cardScale: elapsed < 0.20
                                    ? (0.90 + 0.40 * outBackSummon)
                                    : (1.30 + pulseEnv)
    readonly property real cardYOff: elapsed < 0.20 ? ((1.0 - outBackSummon) * height * 0.30) : 0.0
    readonly property real shakeAmp: elapsed > 0.19 && elapsed < 0.48 ? (2.0 + ((elapsed - 0.19) / 0.29) * 7.5) : 0.0
    readonly property real shakeX: shakeAmp > 0 ? Math.round(Math.sin(elapsed * 130.0) * shakeAmp) : 0
    readonly property real shakeY: shakeAmp > 0 ? Math.round(Math.cos(elapsed * 117.0) * shakeAmp) : 0
    readonly property real crackProg: Math.max(0.0, Math.min(1.0, (elapsed - 0.18) / 0.29))
    readonly property real shatterT: Math.max(0.0, elapsed - 0.48)

    readonly property real backdropOpacity: elapsed < 0.20
                                          ? (elapsed / 0.20) * 0.72
                                          : (elapsed < 0.58 ? 0.72 : Math.max(0.0, 0.72 * (1.0 - (elapsed - 0.58) / 0.26)))
    readonly property real raysOpacity: elapsed < 0.18
                                      ? (elapsed / 0.18) * 0.55
                                      : (elapsed < 0.56 ? Math.min(0.95, 0.55 + crackProg * 0.40) : Math.max(0.0, 0.95 * (1.0 - (elapsed - 0.56) / 0.28)))
    readonly property real lightFloodOpacity: {
        if (elapsed < 0.30) return 0.0;
        if (elapsed < 0.48) return Math.pow((elapsed - 0.30) / 0.18, 2.0) * 0.42;
        if (elapsed < 0.58) return 0.42 + ((elapsed - 0.48) / 0.10) * 0.58;
        if (elapsed < 0.63) return 1.0;
        return Math.max(0.0, 1.0 - (elapsed - 0.63) / 0.13);
    }

    readonly property var shardSpecs: [
        { col: 0, row: 0, vx: -520, vy: -420, rot: -145 },
        { col: 1, row: 0, vx: -180, vy: -560, rot: -82  },
        { col: 2, row: 0, vx:  210, vy: -540, rot:  96  },
        { col: 3, row: 0, vx:  540, vy: -390, rot:  158 },
        { col: 0, row: 1, vx: -560, vy:  240, rot: -120 },
        { col: 1, row: 1, vx: -220, vy:  360, rot: -70  },
        { col: 2, row: 1, vx:  200, vy:  340, rot:  75  },
        { col: 3, row: 1, vx:  560, vy:  220, rot:  130 }
    ]

    readonly property var moteSpecs: {
        const out = [];
        for (let i = 0; i < 20; i++) {
            const ang = (i / 20.0) * 6.283185;
            const h = (((i * 1664525 + 1013904223) >>> 0) % 1000) / 1000.0;
            out.push({
                "ang": ang,
                "r0": 30.0 + h * 70.0,
                "spd": 320.0 + h * 540.0,
                "sz": (i % 3 === 0) ? 4 : 3,
                "col": (i % 2 === 0) ? "#fff9e0" : "#f6df8f"
            });
        }
        return out;
    }

    function skipToEnd(): void {
        if (!revealRoot._dispatched) {
            revealRoot._dispatched = true;
            revealRoot.dispatchRequested();
        }
        revealAnim.running = false;
        revealRoot.skipped();
    }

    Component.onCompleted: {
        raysCanvas.requestPaint();
        revealAnim.running = true;
    }
    Component.onDestruction: revealAnim.running = false

    FrameAnimation {
        id: revealAnim
        running: false
        onTriggered: {
            const dt = Math.min(0.05, frameTime);
            revealRoot.elapsed += dt;
            if (revealRoot.crackProg > 0.0 && revealRoot.elapsed < 0.50) {
                cardCracksCanvas.requestPaint();
            }
            if (revealRoot.elapsed >= 0.46 && !revealRoot._dispatched) {
                revealRoot._dispatched = true;
                revealRoot.dispatchRequested();
            }
            if (revealRoot.elapsed >= 0.60 && !revealRoot._peakSignaled) {
                revealRoot._peakSignaled = true;
                revealRoot.lightPeakReached();
            }
            if (revealRoot.elapsed >= revealRoot.totalDur) {
                revealAnim.running = false;
                revealRoot.finished();
            }
        }
    }

    // Backdrop dimming
    Rectangle {
        anchors.fill: parent
        color: "#09070d"
        opacity: revealRoot.backdropOpacity
    }

    // Click anywhere to skip cleanly
    MouseArea {
        anchors.fill: parent
        hoverEnabled: false
        onClicked: revealRoot.skipToEnd()
    }

    // Rotating 128-bit golden pixel sunbeam rays behind the card (512px GPU-scaled = ~1 MB VRAM)
    Canvas {
        id: raysCanvas
        readonly property real diam: Math.ceil(Math.hypot(revealRoot.width, revealRoot.height)) + 64
        width: 512
        height: 512
        anchors.centerIn: parent
        rotation: revealRoot.elapsed * 72.0
        scale: (diam / 512.0) * (0.72 + Math.min(0.65, revealRoot.elapsed * 1.1))
        opacity: revealRoot.raysOpacity
        renderStrategy: Canvas.Cooperative
        Component.onCompleted: requestPaint()

        onPaint: {
            if (width <= 0 || height <= 0) return;
            const ctx = getContext("2d");
            if (!ctx) return;
            ctx.reset();
            const cx = width * 0.5;
            const cy = height * 0.5;
            const R = width * 0.5;
            const rays = 12;
            for (let i = 0; i < rays; i++) {
                const a0 = (i / rays) * Math.PI * 2.0;
                const a1 = a0 + (Math.PI / rays) * (i % 2 === 0 ? 0.52 : 0.30);
                const g = ctx.createRadialGradient(cx, cy, 8, cx, cy, R);
                if (i % 2 === 0) {
                    g.addColorStop(0.0, "rgba(255, 249, 224, 0.85)");
                    g.addColorStop(0.32, "rgba(246, 223, 143, 0.38)");
                    g.addColorStop(1.0, "rgba(212, 175, 55, 0.0)");
                } else {
                    g.addColorStop(0.0, "rgba(255, 224, 150, 0.55)");
                    g.addColorStop(0.45, "rgba(184, 135, 61, 0.16)");
                    g.addColorStop(1.0, "rgba(184, 135, 61, 0.0)");
                }
                ctx.fillStyle = g;
                ctx.beginPath();
                ctx.moveTo(cx, cy);
                ctx.lineTo(cx + Math.cos(a0) * R, cy + Math.sin(a0) * R);
                ctx.lineTo(cx + Math.cos(a1) * R, cy + Math.sin(a1) * R);
                ctx.closePath();
                ctx.fill();
            }
        }
    }

    // Center intact Tarot card (0.00..0.48s)
    Item {
        id: heroCardWrap
        visible: revealRoot.elapsed < 0.48
        width: revealRoot.cardW
        height: revealRoot.cardH
        anchors.centerIn: parent
        scale: revealRoot.cardScale
        transform: Translate {
            x: revealRoot.shakeX
            y: revealRoot.cardYOff + revealRoot.shakeY
        }

        // Golden aura behind card
        Rectangle {
            anchors.fill: parent
            anchors.margins: -revealRoot.px * 4
            color: "#f6df8f"
            opacity: 0.18 + revealRoot.crackProg * 0.46
        }

        // Outer parchment + gold frame
        Rectangle {
            anchors.fill: parent
            color: "#efe2c6"
            border.width: revealRoot.px * 2
            border.color: revealRoot.crackProg > 0.55 ? "#fff9e0" : "#d4af37"

            Rectangle {
                anchors.fill: parent
                anchors.margins: revealRoot.px * 3
                color: "#14111b"
                border.width: revealRoot.px
                border.color: "#8f7222"

                Image {
                    anchors.fill: parent
                    anchors.margins: revealRoot.px
                    anchors.bottomMargin: Math.round(36 * revealRoot.uiScale)
                    source: revealRoot.cardArtSrc
                    fillMode: Image.PreserveAspectCrop
                    cache: true
                    asynchronous: false
                    smooth: true
                    mipmap: true
                    sourceSize: Qt.size(Math.max(1, revealRoot.cardSrcW), Math.max(1, revealRoot.cardSrcH))
                }

                // Bottom title strip
                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    height: Math.round(34 * revealRoot.uiScale)
                    color: "#221810"
                    border.width: revealRoot.px
                    border.color: "#d4af37"

                    Text {
                        anchors.fill: parent
                        anchors.leftMargin: 6
                        anchors.rightMargin: 6
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        text: (revealRoot.romanNum !== "" ? (revealRoot.romanNum + " - ") : "") + revealRoot.cardTitle
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        font.family: revealRoot.pixelFont
                        font.pixelSize: Math.max(9, Math.round(10 * revealRoot.uiScale))
                        font.bold: true
                        color: "#f5ebd6"
                        elide: Text.ElideRight
                    }
                }

                // Optional LIVE tag
                Rectangle {
                    visible: revealRoot.isLive
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.rightMargin: 6
                    anchors.bottomMargin: Math.round(40 * revealRoot.uiScale)
                    width: liveLbl.implicitWidth + 10
                    height: 16
                    color: "#7d1c2e"
                    border.width: 1
                    border.color: "#ff4d6d"

                    Text {
                        id: liveLbl
                        anchors.fill: parent
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        text: "LIVE"
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        font.family: revealRoot.pixelFont
                        font.pixelSize: 9
                        font.bold: true
                        color: "#ffffff"
                    }
                }
            }
        }

        // Glowing golden-white pixel cracks carving open the card
        Canvas {
            id: cardCracksCanvas
            anchors.fill: parent
            visible: revealRoot.crackProg > 0.01
            renderStrategy: Canvas.Cooperative

            onPaint: {
                if (!visible || width <= 0 || height <= 0) return;
                const ctx = getContext("2d");
                if (!ctx) return;
                ctx.reset();
                ctx.imageSmoothingEnabled = false;

                const p = Math.max(2, revealRoot.px);
                const prog = revealRoot.crackProg;
                const cx = width * 0.5;
                const cy = height * 0.48;
                const maxLen = Math.hypot(width, height) * 0.56 * prog;

                // Growing central radiant core leaking light
                const coreR = Math.round((8 + prog * 28) / p) * p;
                ctx.fillStyle = "rgba(255, 249, 224, " + Math.min(0.95, 0.3 + prog * 0.7).toFixed(2) + ")";
                ctx.fillRect(Math.round(cx - coreR * 0.5), Math.round(cy - coreR * 0.5), coreR, coreR);

                const rays = [0.35, 1.15, 2.05, 2.85, 3.65, 4.50, 5.25, 5.95];
                for (let r = 0; r < rays.length; r++) {
                    const ang = rays[r];
                    const steps = 14;
                    const len = maxLen * (r % 2 === 0 ? 1.0 : 0.74);
                    for (let i = 0; i < steps; i++) {
                        const t = i / steps;
                        const d = t * len;
                        const jit = Math.sin(i * 3.1 + r * 1.9) * 10.0;
                        const rx = Math.round((cx + Math.cos(ang) * d - Math.sin(ang) * jit) / p) * p;
                        const ry = Math.round((cy + Math.sin(ang) * d + Math.cos(ang) * jit) / p) * p;
                        const wPx = t < 0.4 ? p * 3 : (t < 0.75 ? p * 2 : p);
                        ctx.fillStyle = "#f6df8f";
                        ctx.fillRect(rx - p, ry - p, wPx + p * 2, wPx + p * 2);
                        ctx.fillStyle = "#ffffff";
                        ctx.fillRect(rx, ry, wPx, wPx);
                    }
                }
            }
        }
    }

    // 8 shattered card shards blasting outward after t = 0.48s
    Item {
        visible: revealRoot.shatterT > 0.0 && revealRoot.elapsed < 0.86
        width: revealRoot.cardW
        height: revealRoot.cardH
        anchors.centerIn: parent
        scale: 1.56

        Repeater {
            model: revealRoot.shardSpecs
            delegate: Item {
                id: cardShard
                required property var modelData
                readonly property real sw: revealRoot.cardW / 4.0
                readonly property real sh: revealRoot.cardH / 2.0
                readonly property real sx: modelData.col * sw
                readonly property real sy: modelData.row * sh
                readonly property real t: revealRoot.shatterT

                x: sx
                y: sy
                width: Math.ceil(sw) + 1
                height: Math.ceil(sh) + 1
                clip: true
                rotation: modelData.rot * t
                opacity: Math.max(0.0, 1.0 - t / 0.34)
                transform: Translate {
                    x: cardShard.modelData.vx * cardShard.t
                    y: cardShard.modelData.vy * cardShard.t + 680.0 * cardShard.t * cardShard.t
                }

                Rectangle {
                    x: -cardShard.sx
                    y: -cardShard.sy
                    width: revealRoot.cardW
                    height: revealRoot.cardH
                    color: "#efe2c6"
                    border.width: revealRoot.px * 2
                    border.color: "#f6df8f"

                    Image {
                        anchors.fill: parent
                        anchors.margins: revealRoot.px * 3
                        source: revealRoot.cardArtSrc
                        fillMode: Image.PreserveAspectCrop
                        cache: true
                        asynchronous: false
                        smooth: true
                        mipmap: true
                        sourceSize: Qt.size(Math.max(1, revealRoot.cardSrcW), Math.max(1, revealRoot.cardSrcH))
                    }
                }

                Rectangle {
                    anchors.fill: parent
                    color: "transparent"
                    border.width: revealRoot.px
                    border.color: "#fff9e0"
                }
            }
        }
    }

    // 20 radiant pixel light motes bursting outward from the cracked card
    Repeater {
        model: revealRoot.moteSpecs
        delegate: Rectangle {
            id: lightMote
            required property var modelData
            readonly property real activeT: Math.max(0.0, revealRoot.elapsed - 0.22)
            readonly property real r: modelData.r0 + Math.min(0.26, activeT) * 110.0 + Math.max(0.0, revealRoot.elapsed - 0.48) * modelData.spd
            visible: activeT > 0.0 && opacity > 0.01
            width: modelData.sz * revealRoot.px
            height: modelData.sz * revealRoot.px
            color: modelData.col
            opacity: revealRoot.elapsed < 0.48
                   ? Math.min(0.95, activeT * 3.5)
                   : Math.max(0.0, 1.0 - (revealRoot.elapsed - 0.48) / 0.32)
            transform: Translate {
                x: revealRoot.width * 0.5 + Math.cos(lightMote.modelData.ang) * lightMote.r - lightMote.width * 0.5
                y: revealRoot.height * 0.5 + Math.sin(lightMote.modelData.ang) * lightMote.r - lightMote.height * 0.5
            }
        }
    }

    // Full-screen radiant golden-ivory light flood (hides the instant desktop wallpaper swap!)
    Rectangle {
        anchors.fill: parent
        opacity: revealRoot.lightFloodOpacity
        gradient: Gradient {
            GradientStop { position: 0.0; color: "#fffdf0" }
            GradientStop { position: 0.55; color: "#fff4c6" }
            GradientStop { position: 1.0; color: "#f6df8f" }
        }
    }
}
