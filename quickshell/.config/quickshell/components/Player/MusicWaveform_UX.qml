pragma ComponentBehavior: Bound
import QtQuick

// =========================================================================
// DEVX MUSIC PLAYER — 160-BAR INTERACTIVE WAVEFORM SCRUBBER (60–144 FPS)
// Gaussian cursor magnify + Lazy Lyric Scrub Preview tooltip + pixel-throttled paint
// =========================================================================
Item {
    id: waveRoot
    required property var mp

    property bool hovering: false
    property bool dragging: false
    property real hoverRatio: 0.0
    property real dragRatio: 0.0
    property real shimmerPhase: 0.0

    readonly property real activeRatio: dragging ? dragRatio : mp.trackProgress
    readonly property int playheadPx: Math.round(activeRatio * waveCanvas.width)
    readonly property int hoverMs: Math.round(hoverRatio * Math.max(0, mp.durationMs))
    readonly property string hoverLyric: hovering ? mp.lyricAtMs(hoverMs) : ""

    function _rgbaCss(c: color, a: real): string {
        return "rgba(" + Math.round(c.r * 255) + "," + Math.round(c.g * 255) + "," + Math.round(c.b * 255) + "," + a + ")"
    }

    // Cached CSS color strings (zero Qt.rgba allocations in 160-bar paint loop!)
    readonly property string cssAcc90: _rgbaCss(mp.accent, 0.90)
    readonly property string cssCrim94: _rgbaCss(mp.cCrimson, 0.94)
    readonly property string cssCyan95: _rgbaCss(mp.cCyan, 0.95)
    readonly property string cssDimBar: _rgbaCss(mp.cTextDim, mp.isDark ? 0.28 : 0.32)
    readonly property string cssTxt95: _rgbaCss(mp.cText, 0.95)
    readonly property string cssAccPrefix: "rgba(" + Math.round(mp.accent.r * 255) + "," + Math.round(mp.accent.g * 255) + "," + Math.round(mp.accent.b * 255) + ","

    NumberAnimation on shimmerPhase {
        from: 0.0
        to: 1.0
        duration: 1100
        loops: Animation.Infinite
        running: waveRoot.mp.open && waveRoot.mp.waveformLoading && !waveRoot.mp.perfMode && !waveRoot.mp.reduceMotion
    }

    Timer {
        id: seekDebounce
        interval: 40
        repeat: false
        onTriggered: {
            if (waveRoot.mp.durationMs > 0) {
                waveRoot.mp.seekToMs(Math.round(waveRoot.dragRatio * waveRoot.mp.durationMs))
            }
        }
    }

    onHoverRatioChanged: if (visible && mp.open) waveCanvas.requestPaint()
    onHoveringChanged: if (visible && mp.open) waveCanvas.requestPaint()
    // Repaint only when the playhead actually moves by >= 1 pixel (cuts repaints 5-10x!)
    onPlayheadPxChanged: if (visible && mp.open) waveCanvas.requestPaint()
    onShimmerPhaseChanged: if (visible && mp.open && mp.waveformLoading) waveCanvas.requestPaint()

    Connections {
        target: waveRoot.mp
        function onWaveformPeaksChanged() { if (waveRoot.visible && waveRoot.mp.open) waveCanvas.requestPaint() }
        function onWaveformRevealChanged() { if (waveRoot.visible && waveRoot.mp.open) waveCanvas.requestPaint() }
        function onWaveformLoadingChanged() { if (waveRoot.visible && waveRoot.mp.open) waveCanvas.requestPaint() }
        function onAccentChanged() { if (waveRoot.visible && waveRoot.mp.open) waveCanvas.requestPaint() }
        function onIsDarkChanged() { if (waveRoot.visible && waveRoot.mp.open) waveCanvas.requestPaint() }
    }

    Canvas {
        id: waveCanvas
        anchors.fill: parent
        renderStrategy: Canvas.Cooperative
        transform: Scale {
            origin.y: waveCanvas.height * 0.5
            yScale: waveRoot.dragging ? 0.92 : 1.0
            Behavior on yScale { enabled: waveRoot.mp.allowAnims; NumberAnimation { duration: 90; easing.type: Easing.OutQuad } }
        }
        onWidthChanged: if (waveRoot.visible && waveRoot.mp.open) requestPaint()
        onHeightChanged: if (waveRoot.visible && waveRoot.mp.open) requestPaint()
        Component.onCompleted: if (waveRoot.visible && waveRoot.mp.open) requestPaint()

        onPaint: {
            if (!waveRoot.visible || !waveRoot.mp.open) return
            if (width <= 10 || height <= 4) return
            const ctx = getContext("2d")
            ctx.clearRect(0, 0, width, height)

            const peaks = waveRoot.mp.waveformPeaks || []
            const count = peaks.length > 0 ? peaks.length : 160
            const invCount = 1.0 / count
            const step = width * invCount
            const bw = Math.max(1.5, step - 1.5)
            const midY = height * 0.5
            const maxH = height * 0.88
            const prog = waveRoot.activeRatio
            const rev = waveRoot.mp.waveformReveal
            const loading = waveRoot.mp.waveformLoading
            const hov = waveRoot.hovering
            const hoverIdx = hov ? (waveRoot.hoverRatio * count) : -999
            const shimP = waveRoot.shimmerPhase

            const colAcc = waveRoot.cssAcc90
            const colCrim = waveRoot.cssCrim94
            const colCyan = waveRoot.cssCyan95
            const colDim = waveRoot.cssDimBar
            const accPfx = waveRoot.cssAccPrefix

            for (let i = 0; i < count; i++) {
                const normX = i * invCount
                const x = i * step
                const p = loading
                        ? (0.18 + 0.08 * Math.sin((normX - shimP) * Math.PI * 4))
                        : (peaks[i] !== undefined ? peaks[i] : 0.16)

                const revK = loading ? 1.0 : Math.max(0.08, Math.min(1.0, (rev * 1.18 - normX) * 5.0))
                const dist = hov ? Math.abs(i - hoverIdx) : 999
                const mag = (hov && dist < 5.5) ? (1.0 + 0.24 * Math.exp(-(dist * dist) / 5.5)) : 1.0

                const h = Math.max(2, p * maxH * revK * mag)
                const y = midY - h * 0.5

                if (loading) {
                    const shim = Math.exp(-Math.pow((normX - shimP) * 6.0, 2))
                    ctx.fillStyle = accPfx + (0.16 + shim * 0.36).toFixed(2) + ")"
                } else if (hov && dist < 1.6) {
                    ctx.fillStyle = colCyan
                } else if (normX <= prog) {
                    ctx.fillStyle = p > 0.72 ? colCrim : colAcc
                } else {
                    ctx.fillStyle = colDim
                }
                ctx.fillRect(x, y, bw, h)
            }

            // Playhead needle
            const px = Math.max(1, Math.min(width - 2, prog * width))
            ctx.fillStyle = waveRoot.cssTxt95
            ctx.fillRect(px - 1, 0, 2, height)
        }
    }

    // Lazy Floating Lyric Scrub Preview tooltip (0 nodes while not hovering!)
    Loader {
        active: waveRoot.hovering && waveRoot.mp.durationMs > 0
        z: 60
        sourceComponent: Component {
            Rectangle {
                id: scrubTip
                x: 0
                y: -height - 8
                width: Math.min(340, tipRow.implicitWidth + 18)
                height: 26
                radius: waveRoot.mp.rad6
                color: waveRoot.mp.cBg
                border.width: 1.5
                border.color: waveRoot.mp.cCyan

                transform: Translate {
                    x: Math.max(4, Math.min(waveRoot.width - scrubTip.width - 4, waveRoot.hoverRatio * waveRoot.width - scrubTip.width * 0.5))
                    Behavior on x { enabled: waveRoot.mp.allowAnims; NumberAnimation { duration: 60; easing.type: Easing.OutCubic } }
                }

                Row {
                    id: tipRow
                    anchors.centerIn: parent
                    spacing: 8
                    Text {
                        text: waveRoot.mp.formatTime(waveRoot.hoverMs)
                        textFormat: Text.PlainText
                        color: waveRoot.mp.cCyan
                        font.family: waveRoot.mp.fontMono
                        font.pixelSize: waveRoot.mp.fs10
                        font.bold: true
                    }
                    Text {
                        visible: waveRoot.hoverLyric !== ""
                        text: waveRoot.hoverLyric
                        textFormat: Text.PlainText
                        color: waveRoot.mp.cText
                        font.family: waveRoot.mp.fontUi
                        font.pixelSize: waveRoot.mp.fs10
                        elide: Text.ElideRight
                        width: Math.min(250, implicitWidth)
                    }
                }
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        preventStealing: true
        cursorShape: Qt.PointingHandCursor
        onEntered: waveRoot.hovering = true
        onExited: waveRoot.hovering = false
        onPositionChanged: (m) => {
            const r = Math.max(0.0, Math.min(1.0, width > 0 ? (m.x / width) : 0.0))
            waveRoot.hoverRatio = r
            if (waveRoot.dragging) {
                waveRoot.dragRatio = r
                seekDebounce.restart()
            }
        }
        onPressed: (m) => {
            const r = Math.max(0.0, Math.min(1.0, width > 0 ? (m.x / width) : 0.0))
            waveRoot.dragging = true
            waveRoot.dragRatio = r
            waveRoot.hoverRatio = r
            if (waveRoot.mp.durationMs > 0) waveRoot.mp.seekToMs(Math.round(r * waveRoot.mp.durationMs))
        }
        onReleased: {
            if (waveRoot.dragging) {
                seekDebounce.stop()
                if (waveRoot.mp.durationMs > 0) waveRoot.mp.seekToMs(Math.round(waveRoot.dragRatio * waveRoot.mp.durationMs))
                waveRoot.dragging = false
            }
        }
    }
}
