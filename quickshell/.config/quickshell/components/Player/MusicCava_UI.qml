pragma ComponentBehavior: Bound
import QtQuick

// =========================================================================
// DEVX MUSIC PLAYER — 5-MODE CAVA VISUALIZER + PEAK HOLD CAPS (60–144 FPS)
// Modes: 0=MIRROR BARS, 1=SUB-BASS WAVE, 2=RADIAL RING, 3=HALFTONE DOTS, 4=PERIMETER EQ
// =========================================================================
Item {
    id: cavaRoot
    required property var mp
    property int forceMode: -1
    readonly property int activeMode: forceMode >= 0 ? forceMode : mp.cavaMode

    // Zero-GC typed peak-hold & geometry buffers
    readonly property var peakVals: new Float32Array(48)
    readonly property var peakHoldFrames: new Int16Array(48)
    readonly property var peakVel: new Float32Array(48)
    readonly property var _ptsX: new Float32Array(48)
    readonly property var _ptsY: new Float32Array(48)
    readonly property var _trig48: {
        const cos = new Float32Array(48)
        const sin = new Float32Array(48)
        for (let i = 0; i < 48; i++) {
            const ang = (i / 48.0) * Math.PI * 2.0 - Math.PI * 0.5
            cos[i] = Math.cos(ang)
            sin[i] = Math.sin(ang)
        }
        return { cos: cos, sin: sin }
    }
    readonly property var _trig32: {
        const cos = new Float32Array(32)
        const sin = new Float32Array(32)
        for (let i = 0; i < 32; i++) {
            const ang = (i / 32.0) * Math.PI * 2.0 - Math.PI * 0.5
            cos[i] = Math.cos(ang)
            sin[i] = Math.sin(ang)
        }
        return { cos: cos, sin: sin }
    }

    property real switchScale: 1.0
    property real switchAlpha: 1.0

    function _rgbaCss(c: color, a: real): string {
        return "rgba(" + Math.round(c.r * 255) + "," + Math.round(c.g * 255) + "," + Math.round(c.b * 255) + "," + a + ")"
    }

    // Cached CSS color strings (zero Qt.rgba allocations inside 60 FPS loops!)
    readonly property string cssCrim96: _rgbaCss(mp.cCrimson, 0.96)
    readonly property string cssCrim92: _rgbaCss(mp.cCrimson, 0.92)
    readonly property string cssCrim88: _rgbaCss(mp.cCrimson, 0.88)
    readonly property string cssCrim82: _rgbaCss(mp.cCrimson, 0.82)
    readonly property string cssCrim78: _rgbaCss(mp.cCrimson, 0.78)
    readonly property string cssAcc78:  _rgbaCss(mp.accent, 0.78)
    readonly property string cssAcc74:  _rgbaCss(mp.accent, 0.74)
    readonly property string cssAcc70:  _rgbaCss(mp.accent, mp.isDark ? 0.72 : 0.68)
    readonly property string cssAcc64:  _rgbaCss(mp.accent, 0.64)
    readonly property string cssAcc56:  _rgbaCss(mp.accent, 0.56)
    readonly property string cssAcc52:  _rgbaCss(mp.accent, 0.52)
    readonly property string cssAcc35:  _rgbaCss(mp.accent, 0.35)
    readonly property string cssCyanWave: _rgbaCss(mp.cCyan, mp.isDark ? 0.58 : 0.45)
    readonly property string cssTxtPeak:  _rgbaCss(mp.cText, mp.isDark ? 0.82 : 0.72)
    readonly property string cssTxtDot:   _rgbaCss(mp.cText, mp.isDark ? 0.38 : 0.32)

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
            NumberAnimation { target: cavaRoot; property: "switchScale"; to: 0.94; duration: cavaRoot.mp.dur(85); easing.type: Easing.OutQuad }
            NumberAnimation { target: cavaRoot; property: "switchAlpha"; to: 0.0; duration: cavaRoot.mp.dur(85); easing.type: Easing.OutQuad }
        }
        ScriptAction { script: cavaCanvas.requestPaint() }
        ParallelAnimation {
            NumberAnimation { target: cavaRoot; property: "switchScale"; to: 1.0; duration: cavaRoot.mp.dur(165); easing.type: Easing.OutBack; easing.overshoot: 1.4 }
            NumberAnimation { target: cavaRoot; property: "switchAlpha"; to: 1.0; duration: cavaRoot.mp.dur(140); easing.type: Easing.OutCubic }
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

    function updatePeaks(): void {
        const bars = mp.cavaBars
        const gain = mp.cavaGain
        const pv = peakVals
        const ph = peakHoldFrames
        const pvel = peakVel
        for (let i = 0; i < 48; i++) {
            const v = Math.min(1.0, (bars[i] || 0) * gain)
            if (v >= pv[i]) {
                pv[i] = v
                ph[i] = 10
                pvel[i] = 0.0
            } else if (ph[i] > 0) {
                ph[i]--
            } else {
                pvel[i] += 0.0045
                const nextV = pv[i] - pvel[i]
                pv[i] = nextV > v ? nextV : v
            }
        }
    }

    Canvas {
        id: cavaCanvas
        anchors.fill: parent
        renderStrategy: Canvas.Cooperative
        scale: cavaRoot.switchScale
        opacity: cavaRoot.switchAlpha
        transformOrigin: Item.Center

        property color accCol: cavaRoot.mp.accent
        property bool darkMode: cavaRoot.mp.isDark
        property var _waveGrad: null
        property real _waveGradH: -1
        property string _waveGradKey: ""

        onAccColChanged: { _waveGrad = null; if (cavaRoot.visible && cavaRoot.mp.open) requestPaint() }
        onDarkModeChanged: { _waveGrad = null; if (cavaRoot.visible && cavaRoot.mp.open) requestPaint() }
        onWidthChanged: if (cavaRoot.visible && cavaRoot.mp.open) requestPaint()
        onHeightChanged: { _waveGrad = null; if (cavaRoot.visible && cavaRoot.mp.open) requestPaint() }
        Component.onCompleted: if (cavaRoot.visible && cavaRoot.mp.open) requestPaint()

        onPaint: {
            if (!cavaRoot.visible || !cavaRoot.mp.open) return
            if (width <= 8 || height <= 8) return
            const ctx = getContext("2d")
            ctx.clearRect(0, 0, width, height)

            const bars = cavaRoot.mp.cavaBars
            const gain = cavaRoot.mp.cavaGain || 1.0
            const mode = cavaRoot.activeMode
            const idle = cavaRoot.mp.idlePhase || 0
            const hasAudio = cavaRoot.mp.cavaHasAudio
            const playing = cavaRoot.mp.playing
            const perf = cavaRoot.mp.perfMode
            const count = perf ? 32 : 48
            const scale48 = 48.0 / count

            function bandVal(i) {
                const idx = Math.min(47, Math.floor(i * scale48))
                const raw = bars[idx] || 0
                if (!hasAudio && !playing) {
                    return 0.028 + 0.018 * Math.sin(idle * 1.1 + i * 0.35)
                }
                const g = raw * gain
                return g < 0.015 ? 0.015 : (g > 1.0 ? 1.0 : g)
            }

            if (mode === 0) {
                // 0: MIRROR BARS (batched by color, zero per-bar string allocations)
                const midY = height * 0.5
                const maxH = height * 0.44
                const step = width / count
                const bw = Math.max(3, Math.floor(step * 0.62))
                const halfCount = count * 0.5
                const pvArr = cavaRoot.peakVals

                for (let i = 0; i < count; i++) {
                    const distFromCenter = Math.abs((i + 0.5) - halfCount) / halfCount
                    const srcBand = Math.min(count - 1, Math.floor(distFromCenter * count))
                    const v = bandVal(srcBand)
                    const bh = Math.max(2, v * maxH)
                    const x = Math.floor(i * step + (step - bw) * 0.5)

                    ctx.fillStyle = v > 0.68 ? cavaRoot.cssCrim88 : cavaRoot.cssAcc70
                    ctx.fillRect(x, midY - bh, bw, bh * 2)

                    if (!perf) {
                        const pkIdx = Math.min(47, Math.floor(srcBand * scale48))
                        const pv = Math.max(v, pvArr[pkIdx] || 0)
                        const ph = pv * maxH
                        ctx.fillStyle = pv > 0.72 ? cavaRoot.cssCrim96 : cavaRoot.cssTxtPeak
                        ctx.fillRect(x, midY - ph - 3, bw, 2)
                        ctx.fillRect(x, midY + ph + 1, bw, 2)
                    }
                }
            } else if (mode === 1) {
                // 1: SUB-BASS WAVE (cached gradient + reusable typed arrays)
                const cy = height * 0.5
                const amp = height * 0.40
                const ptsX = cavaRoot._ptsX
                const ptsY = cavaRoot._ptsY
                const invSpan = 1.0 / (count - 1)
                for (let j = 0; j < count; j++) {
                    ptsX[j] = j * invSpan * width
                    ptsY[j] = bandVal(j) * amp
                }

                const gKey = cavaRoot.cssCrim78 + "|" + cavaRoot.cssAcc52
                if (!_waveGrad || _waveGradH !== height || _waveGradKey !== gKey) {
                    const g = ctx.createLinearGradient(0, cy - amp, 0, cy + amp)
                    g.addColorStop(0.0, cavaRoot.cssCrim78)
                    g.addColorStop(0.5, cavaRoot.cssAcc52)
                    g.addColorStop(1.0, cavaRoot.cssCrim78)
                    _waveGrad = g
                    _waveGradH = height
                    _waveGradKey = gKey
                }

                ctx.beginPath()
                ctx.moveTo(ptsX[0], cy - ptsY[0])
                for (let k = 0; k < count - 1; k++) {
                    const mx = (ptsX[k] + ptsX[k + 1]) * 0.5
                    const my = cy - (ptsY[k] + ptsY[k + 1]) * 0.5
                    ctx.quadraticCurveTo(ptsX[k], cy - ptsY[k], mx, my)
                }
                ctx.lineTo(ptsX[count - 1], cy - ptsY[count - 1])
                for (let k2 = count - 1; k2 > 0; k2--) {
                    const mx2 = (ptsX[k2] + ptsX[k2 - 1]) * 0.5
                    const my2 = cy + (ptsY[k2] + ptsY[k2 - 1]) * 0.5
                    ctx.quadraticCurveTo(ptsX[k2], cy + ptsY[k2], mx2, my2)
                }
                ctx.closePath()
                ctx.fillStyle = _waveGrad
                ctx.fill()

                ctx.strokeStyle = cavaRoot.cssCyanWave
                ctx.lineWidth = 1.5
                ctx.stroke()
            } else if (mode === 2) {
                // 2: RADIAL RING (precomputed cos/sin + 2-bucket batched strokes!)
                const rcx = width * 0.5
                const rcy = height * 0.5
                const minDim = Math.min(width, height)
                const baseR = minDim * 0.24
                const maxR = minDim * 0.21
                const trig = perf ? cavaRoot._trig32 : cavaRoot._trig48
                const cosT = trig.cos
                const sinT = trig.sin
                const qMod = Math.max(1, Math.floor(count / 4))

                ctx.beginPath()
                ctx.arc(rcx, rcy, baseR - 2, 0, Math.PI * 2)
                ctx.strokeStyle = cavaRoot.cssAcc35
                ctx.lineWidth = 1.5
                ctx.stroke()

                // Pass 1: normal accent rays
                ctx.beginPath()
                for (let ri = 0; ri < count; ri++) {
                    const rv = bandVal(Math.min(count - 1, (ri % qMod) * 3))
                    if (rv > 0.66) continue
                    const rLen = 4 + rv * maxR
                    const ca = cosT[ri], sa = sinT[ri]
                    ctx.moveTo(rcx + ca * baseR, rcy + sa * baseR)
                    ctx.lineTo(rcx + ca * (baseR + rLen), rcy + sa * (baseR + rLen))
                }
                ctx.strokeStyle = cavaRoot.cssAcc78
                ctx.lineWidth = 2.0
                ctx.stroke()

                // Pass 2: hot crimson rays
                ctx.beginPath()
                for (let ri2 = 0; ri2 < count; ri2++) {
                    const rv2 = bandVal(Math.min(count - 1, (ri2 % qMod) * 3))
                    if (rv2 <= 0.66) continue
                    const rLen2 = 4 + rv2 * maxR
                    const ca2 = cosT[ri2], sa2 = sinT[ri2]
                    ctx.moveTo(rcx + ca2 * baseR, rcy + sa2 * baseR)
                    ctx.lineTo(rcx + ca2 * (baseR + rLen2), rcy + sa2 * (baseR + rLen2))
                }
                ctx.strokeStyle = cavaRoot.cssCrim92
                ctx.lineWidth = 3.0
                ctx.stroke()
            } else if (mode === 3) {
                // 3: HALFTONE DOTS (3 batched fill() calls instead of 336!)
                const cols = perf ? 20 : 28
                const rows = perf ? 9 : 12
                const cw = width / cols
                const ch = height / rows
                const maxRad = Math.min(cw, ch) * 0.42
                const invRows = 1.0 / Math.max(1, rows - 1)
                const twoPi = Math.PI * 2.0

                // Precompute per-column values once
                const colRad = cavaRoot._ptsX
                const colLit = cavaRoot._ptsY
                for (let c = 0; c < cols; c++) {
                    const fv = bandVal(Math.floor(c * count / cols))
                    colLit[c] = Math.ceil(fv * rows)
                    colRad[c] = Math.max(1.4, maxRad * (0.35 + 0.65 * fv))
                }

                // Bucket 0: bottom dots (normRow <= 0.35), Bucket 1: mid (0.35..0.72), Bucket 2: hot (> 0.72)
                const styles = [cavaRoot.cssTxtDot, cavaRoot.cssAcc74, cavaRoot.cssCrim88]
                for (let bucket = 0; bucket < 3; bucket++) {
                    ctx.beginPath()
                    for (let r = 0; r < rows; r++) {
                        const fromBot = rows - 1 - r
                        const normRow = fromBot * invRows
                        const bIdx = normRow > 0.72 ? 2 : (normRow > 0.35 ? 1 : 0)
                        if (bIdx !== bucket) continue
                        const dy = (r + 0.5) * ch
                        for (let c = 0; c < cols; c++) {
                            if (fromBot >= colLit[c]) continue
                            const dx = (c + 0.5) * cw
                            const rad = colRad[c]
                            ctx.moveTo(dx + rad, dy)
                            ctx.arc(dx, dy, rad, 0, twoPi)
                        }
                    }
                    ctx.fillStyle = styles[bucket]
                    ctx.fill()
                }
            } else {
                // 4: PERIMETER EQ (zero per-bar string allocations)
                const segW = width / count
                const bw = Math.max(2, segW - 4)
                const maxBotH = Math.min(72, height * 0.16)
                for (let b = 0; b < count; b++) {
                    const bv = bandVal(b)
                    const barH = 3 + bv * maxBotH
                    ctx.fillStyle = bv > 0.70 ? cavaRoot.cssCrim82 : cavaRoot.cssAcc64
                    ctx.fillRect(b * segW + 2, height - barH, bw, barH)
                }
                const sideN = Math.floor(count / 2)
                const segH = height / sideN
                const bhSide = Math.max(2, segH - 4)
                const maxSideW = Math.min(48, width * 0.08)
                for (let s = 0; s < sideN; s++) {
                    const sv = bandVal(s)
                    const barW = 3 + sv * maxSideW
                    const sy = height - (s + 1) * segH + 2
                    ctx.fillStyle = sv > 0.68 ? cavaRoot.cssCrim78 : cavaRoot.cssAcc56
                    ctx.fillRect(0, sy, barW, bhSide)
                    ctx.fillRect(width - barW, sy, barW, bhSide)
                }
            }
        }
    }
}
