import QtQuick

// =========================================================================
// DEVX MUSIC PLAYER — 5-MODE CAVA VISUALIZER + PEAK HOLD CAPS
// Modes: 0=MIRROR BARS, 1=SUB-BASS WAVE, 2=RADIAL RING, 3=HALFTONE DOTS, 4=PERIMETER EQ
// =========================================================================
Item {
    id: cavaRoot
    required property var mp
    property int forceMode: -1
    readonly property int activeMode: forceMode >= 0 ? forceMode : mp.cavaMode

    // Peak hold arrays (48 bands)
    property var peakVals: new Array(48).fill(0)
    property var peakHoldFrames: new Array(48).fill(0)
    property var peakVel: new Array(48).fill(0)
    property real switchScale: 1.0
    property real switchAlpha: 1.0

    onActiveModeChanged: {
        if (mp.perfMode || mp.reduceMotion || mp.durMul <= 0) {
            cavaCanvas.requestPaint()
            return
        }
        modeSwitchAnim.restart()
    }

    SequentialAnimation {
        id: modeSwitchAnim
        ParallelAnimation {
            NumberAnimation { target: cavaRoot; property: "switchScale"; to: 0.94; duration: mp.dur(85); easing.type: Easing.OutQuad }
            NumberAnimation { target: cavaRoot; property: "switchAlpha"; to: 0.0; duration: mp.dur(85); easing.type: Easing.OutQuad }
        }
        ScriptAction { script: cavaCanvas.requestPaint() }
        ParallelAnimation {
            NumberAnimation { target: cavaRoot; property: "switchScale"; to: 1.0; duration: mp.dur(165); easing.type: Easing.OutBack; easing.overshoot: 1.4 }
            NumberAnimation { target: cavaRoot; property: "switchAlpha"; to: 1.0; duration: mp.dur(140); easing.type: Easing.OutCubic }
        }
    }

    Connections {
        target: cavaRoot.mp
        function onCavaFrame() {
            if (!cavaRoot.visible || !cavaRoot.mp.open) return
            cavaRoot.updatePeaks()
            cavaCanvas.requestPaint()
        }
    }

    function updatePeaks() {
        const bars = mp.cavaBars || []
        const n = Math.min(48, bars.length)
        for (let i = 0; i < n; i++) {
            const v = Math.min(1.0, (bars[i] || 0) * mp.cavaGain)
            if (v >= peakVals[i]) {
                peakVals[i] = v
                peakHoldFrames[i] = 10 // ~180ms at 55-60fps
                peakVel[i] = 0.0
            } else if (peakHoldFrames[i] > 0) {
                peakHoldFrames[i]--
            } else {
                peakVel[i] += 0.0045
                peakVals[i] = Math.max(v, peakVals[i] - peakVel[i])
            }
        }
    }

    Canvas {
        id: cavaCanvas
        anchors.fill: parent
        scale: cavaRoot.switchScale
        opacity: cavaRoot.switchAlpha
        transformOrigin: Item.Center

        property color accCol: mp.accent
        property color crimCol: mp.cCrimson
        property color txtCol: mp.cText
        property bool darkMode: mp.isDark
        onAccColChanged: requestPaint()
        onDarkModeChanged: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        Component.onCompleted: requestPaint()

        onPaint: {
            var ctx = getContext("2d")
            ctx.clearRect(0, 0, width, height)
            if (width <= 8 || height <= 8) return

            var bars = cavaRoot.mp.cavaBars || []
            var gain = cavaRoot.mp.cavaGain || 1.0
            var acc = cavaRoot.mp.accent
            var crim = cavaRoot.mp.cCrimson
            var cyan = cavaRoot.mp.cCyan
            var txt = cavaRoot.mp.cText
            var mode = cavaRoot.activeMode
            var idle = cavaRoot.mp.idlePhase || 0
            var hasAudio = cavaRoot.mp.cavaHasAudio
            var isDark = cavaRoot.mp.isDark
            var perf = cavaRoot.mp.perfMode
            var count = perf ? 32 : 48

            function bandVal(i) {
                var idx = Math.min(47, Math.floor(i * 48 / count))
                var raw = bars[idx] || 0
                if (!hasAudio && !cavaRoot.mp.playing) {
                    return 0.028 + 0.018 * Math.sin(idle * 1.1 + i * 0.35)
                }
                return Math.max(0.015, Math.min(1.0, raw * gain))
            }

            if (mode === 0) {
                // 0: MIRROR BARS (bass in center, highs at edges + Peak Hold Caps)
                var midY = height * 0.5
                var maxH = height * 0.44
                var step = width / count
                var bw = Math.max(3, Math.floor(step * 0.62))
                for (var i = 0; i < count; i++) {
                    var distFromCenter = Math.abs((i + 0.5) - count * 0.5) / (count * 0.5)
                    var srcBand = Math.min(count - 1, Math.floor(distFromCenter * count))
                    var v = bandVal(srcBand)
                    var bh = Math.max(2, v * maxH)
                    var x = Math.floor(i * step + (step - bw) * 0.5)

                    var isHot = v > 0.68
                    ctx.fillStyle = isHot
                        ? Qt.rgba(crim.r, crim.g, crim.b, 0.88)
                        : Qt.rgba(acc.r, acc.g, acc.b, isDark ? 0.72 : 0.68)
                    ctx.fillRect(x, midY - bh, bw, bh * 2)

                    if (!perf) {
                        var pkIdx = Math.min(47, Math.floor(srcBand * 48 / count))
                        var pv = Math.max(v, cavaRoot.peakVals[pkIdx] || 0)
                        var ph = pv * maxH
                        ctx.fillStyle = pv > 0.72
                            ? Qt.rgba(crim.r, crim.g, crim.b, 0.96)
                            : Qt.rgba(txt.r, txt.g, txt.b, isDark ? 0.82 : 0.72)
                        ctx.fillRect(x, midY - ph - 3, bw, 2)
                        ctx.fillRect(x, midY + ph + 1, bw, 2)
                    }
                }
            } else if (mode === 1) {
                // 1: SUB-BASS WAVE (smooth Bezier envelope, symmetric)
                var cy = height * 0.5
                var amp = height * 0.40
                var pts = []
                for (var j = 0; j < count; j++) {
                    var px = (j / (count - 1)) * width
                    var py = bandVal(j) * amp
                    pts.push({ x: px, y: py })
                }
                var grad = ctx.createLinearGradient(0, cy - amp, 0, cy + amp)
                grad.addColorStop(0.0, Qt.rgba(crim.r, crim.g, crim.b, 0.78))
                grad.addColorStop(0.5, Qt.rgba(acc.r, acc.g, acc.b, 0.52))
                grad.addColorStop(1.0, Qt.rgba(crim.r, crim.g, crim.b, 0.78))

                ctx.beginPath()
                ctx.moveTo(pts[0].x, cy - pts[0].y)
                for (var k = 0; k < pts.length - 1; k++) {
                    var mx = (pts[k].x + pts[k + 1].x) * 0.5
                    var my = cy - (pts[k].y + pts[k + 1].y) * 0.5
                    ctx.quadraticCurveTo(pts[k].x, cy - pts[k].y, mx, my)
                }
                ctx.lineTo(pts[pts.length - 1].x, cy - pts[pts.length - 1].y)
                for (var k2 = pts.length - 1; k2 > 0; k2--) {
                    var mx2 = (pts[k2].x + pts[k2 - 1].x) * 0.5
                    var my2 = cy + (pts[k2].y + pts[k2 - 1].y) * 0.5
                    ctx.quadraticCurveTo(pts[k2].x, cy + pts[k2].y, mx2, my2)
                }
                ctx.closePath()
                ctx.fillStyle = grad
                ctx.fill()

                ctx.strokeStyle = Qt.rgba(cyan.r, cyan.g, cyan.b, isDark ? 0.58 : 0.45)
                ctx.lineWidth = 1.5
                ctx.stroke()
            } else if (mode === 2) {
                // 2: RADIAL RING (48 rays, 4-diagonal bass symmetry)
                var rcx = width * 0.5
                var rcy = height * 0.5
                var baseR = Math.min(width, height) * 0.24
                var maxR = Math.min(width, height) * 0.21
                ctx.beginPath()
                ctx.arc(rcx, rcy, baseR - 2, 0, Math.PI * 2)
                ctx.strokeStyle = Qt.rgba(acc.r, acc.g, acc.b, 0.35)
                ctx.lineWidth = 1.5
                ctx.stroke()

                for (var ri = 0; ri < count; ri++) {
                    var angle = (ri / count) * Math.PI * 2 - Math.PI * 0.5
                    var qIdx = (ri % Math.max(1, Math.floor(count / 4)))
                    var symIdx = Math.min(count - 1, qIdx * 3)
                    var rv = bandVal(symIdx)
                    var rLen = 4 + rv * maxR
                    ctx.beginPath()
                    ctx.moveTo(rcx + Math.cos(angle) * baseR, rcy + Math.sin(angle) * baseR)
                    ctx.lineTo(rcx + Math.cos(angle) * (baseR + rLen), rcy + Math.sin(angle) * (baseR + rLen))
                    ctx.strokeStyle = rv > 0.66
                        ? Qt.rgba(crim.r, crim.g, crim.b, 0.92)
                        : Qt.rgba(acc.r, acc.g, acc.b, 0.78)
                    ctx.lineWidth = rv > 0.66 ? 3.0 : 2.0
                    ctx.stroke()
                }
            } else if (mode === 3) {
                // 3: HALFTONE DOTS (manga screentone matrix reactive to frequencies)
                var cols = perf ? 20 : 28
                var rows = perf ? 9 : 12
                var cw = width / cols
                var ch = height / rows
                var maxRad = Math.min(cw, ch) * 0.42
                for (var c = 0; c < cols; c++) {
                    var fv = bandVal(Math.floor(c * count / cols))
                    var litRows = Math.ceil(fv * rows)
                    for (var r = 0; r < rows; r++) {
                        var fromBot = rows - 1 - r
                        if (fromBot >= litRows) continue
                        var normRow = fromBot / Math.max(1, rows - 1)
                        var rad = Math.max(1.4, maxRad * (0.35 + 0.65 * fv))
                        var dx = (c + 0.5) * cw
                        var dy = (r + 0.5) * ch
                        ctx.beginPath()
                        ctx.arc(dx, dy, rad, 0, Math.PI * 2)
                        if (normRow > 0.72) ctx.fillStyle = Qt.rgba(crim.r, crim.g, crim.b, 0.88)
                        else if (normRow > 0.35) ctx.fillStyle = Qt.rgba(acc.r, acc.g, acc.b, 0.74)
                        else ctx.fillStyle = Qt.rgba(txt.r, txt.g, txt.b, isDark ? 0.38 : 0.32)
                        ctx.fill()
                    }
                }
            } else {
                // 4: PERIMETER EQ (bottom, left, right edges — keeps center clean!)
                var segW = width / count
                for (var b = 0; b < count; b++) {
                    var bv = bandVal(b)
                    var barH = 3 + bv * Math.min(72, height * 0.16)
                    ctx.fillStyle = bv > 0.70
                        ? Qt.rgba(crim.r, crim.g, crim.b, 0.82)
                        : Qt.rgba(acc.r, acc.g, acc.b, 0.64)
                    ctx.fillRect(b * segW + 2, height - barH, Math.max(2, segW - 4), barH)
                }
                var sideN = Math.floor(count / 2)
                var segH = height / sideN
                for (var s = 0; s < sideN; s++) {
                    var sv = bandVal(s)
                    var barW = 3 + sv * Math.min(48, width * 0.08)
                    ctx.fillStyle = sv > 0.68
                        ? Qt.rgba(crim.r, crim.g, crim.b, 0.78)
                        : Qt.rgba(acc.r, acc.g, acc.b, 0.56)
                    ctx.fillRect(0, height - (s + 1) * segH + 2, barW, Math.max(2, segH - 4))
                    ctx.fillRect(width - barW, height - (s + 1) * segH + 2, barW, Math.max(2, segH - 4))
                }
            }
        }
    }
}
