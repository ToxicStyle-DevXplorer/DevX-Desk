import QtQuick

// =========================================================================
// DEVX MUSIC PLAYER — 160-BAR INTERACTIVE WAVEFORM SCRUBBER
// Gaussian cursor magnify + Lyric Scrub Preview tooltip + shimmer skeleton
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
    readonly property int hoverMs: Math.round(hoverRatio * Math.max(0, mp.durationMs))
    readonly property string hoverLyric: hovering ? mp.lyricAtMs(hoverMs) : ""

    NumberAnimation on shimmerPhase {
        from: 0.0
        to: 1.0
        duration: 1100
        loops: Animation.Infinite
        running: mp.open && mp.waveformLoading && !mp.perfMode && !mp.reduceMotion
    }

    Timer {
        id: seekDebounce
        interval: 40
        repeat: false
        onTriggered: {
            if (mp.durationMs > 0) {
                mp.seekToMs(Math.round(waveRoot.dragRatio * mp.durationMs))
            }
        }
    }

    onHoverRatioChanged: waveCanvas.requestPaint()
    onHoveringChanged: waveCanvas.requestPaint()
    onActiveRatioChanged: waveCanvas.requestPaint()
    onShimmerPhaseChanged: if (mp.waveformLoading) waveCanvas.requestPaint()

    Connections {
        target: waveRoot.mp
        function onWaveformPeaksChanged() { waveCanvas.requestPaint() }
        function onWaveformRevealChanged() { waveCanvas.requestPaint() }
        function onWaveformLoadingChanged() { waveCanvas.requestPaint() }
        function onAccentChanged() { waveCanvas.requestPaint() }
        function onIsDarkChanged() { waveCanvas.requestPaint() }
    }

    Canvas {
        id: waveCanvas
        anchors.fill: parent
        scale: 1.0
        transform: Scale {
            origin.y: waveCanvas.height * 0.5
            yScale: waveRoot.dragging ? 0.92 : 1.0
            Behavior on yScale { enabled: !mp.perfMode && mp.durMul > 0; NumberAnimation { duration: 90; easing.type: Easing.OutQuad } }
        }
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        Component.onCompleted: requestPaint()

        onPaint: {
            var ctx = getContext("2d")
            ctx.clearRect(0, 0, width, height)
            if (width <= 10 || height <= 4) return

            var peaks = waveRoot.mp.waveformPeaks || []
            var count = peaks.length > 0 ? peaks.length : 160
            var step = width / count
            var bw = Math.max(1.5, step - 1.5)
            var midY = height * 0.5
            var maxH = height * 0.88
            var prog = waveRoot.activeRatio
            var rev = waveRoot.mp.waveformReveal
            var acc = waveRoot.mp.accent
            var crim = waveRoot.mp.cCrimson
            var cyan = waveRoot.mp.cCyan
            var dim = waveRoot.mp.cTextDim
            var txt = waveRoot.mp.cText
            var loading = waveRoot.mp.waveformLoading
            var hoverIdx = waveRoot.hovering ? (waveRoot.hoverRatio * count) : -999

            for (var i = 0; i < count; i++) {
                var normX = i / count
                var x = i * step
                var p = loading
                        ? (0.18 + 0.08 * Math.sin((normX - waveRoot.shimmerPhase) * Math.PI * 4))
                        : (peaks[i] !== undefined ? peaks[i] : 0.16)

                // Left-to-right reveal wave
                var revK = loading ? 1.0 : Math.max(0.08, Math.min(1.0, (rev * 1.18 - normX) * 5.0))

                // Gaussian hover magnify (5 nearest bars)
                var dist = Math.abs(i - hoverIdx)
                var mag = (waveRoot.hovering && dist < 5.5) ? (1.0 + 0.24 * Math.exp(-(dist * dist) / 5.5)) : 1.0

                var h = Math.max(2, p * maxH * revK * mag)
                var y = midY - h * 0.5

                if (loading) {
                    var shim = Math.exp(-Math.pow((normX - waveRoot.shimmerPhase) * 6.0, 2))
                    ctx.fillStyle = Qt.rgba(acc.r, acc.g, acc.b, 0.16 + shim * 0.36)
                } else if (waveRoot.hovering && dist < 1.6) {
                    ctx.fillStyle = Qt.rgba(cyan.r, cyan.g, cyan.b, 0.95)
                } else if (normX <= prog) {
                    if (p > 0.72) ctx.fillStyle = Qt.rgba(crim.r, crim.g, crim.b, 0.94)
                    else ctx.fillStyle = Qt.rgba(acc.r, acc.g, acc.b, 0.90)
                } else {
                    ctx.fillStyle = Qt.rgba(dim.r, dim.g, dim.b, waveRoot.mp.isDark ? 0.28 : 0.32)
                }
                ctx.fillRect(x, y, bw, h)
            }

            // Playhead needle
            var px = Math.max(1, Math.min(width - 2, prog * width))
            ctx.fillStyle = Qt.rgba(txt.r, txt.g, txt.b, 0.95)
            ctx.fillRect(px - 1, 0, 2, height)
        }
    }

    // Floating Lyric Scrub Preview tooltip
    Rectangle {
        id: scrubTip
        visible: waveRoot.hovering && mp.durationMs > 0
        z: 60
        y: -height - 8
        x: Math.max(4, Math.min(waveRoot.width - width - 4, waveRoot.hoverRatio * waveRoot.width - width * 0.5))
        Behavior on x { enabled: !mp.perfMode && mp.durMul > 0; NumberAnimation { duration: 60; easing.type: Easing.OutCubic } }
        width: Math.min(340, tipRow.implicitWidth + 18)
        height: 26
        radius: mp.r(6)
        color: mp.cBg
        border.width: 1.5
        border.color: mp.cCyan

        Row {
            id: tipRow
            anchors.centerIn: parent
            spacing: 8
            Text {
                text: mp.formatTime(waveRoot.hoverMs)
                color: mp.cCyan
                font.family: mp.fontMono
                font.pixelSize: mp.fs(10)
                font.bold: true
            }
            Text {
                visible: waveRoot.hoverLyric !== ""
                text: waveRoot.hoverLyric
                color: mp.cText
                font.family: mp.fontUi
                font.pixelSize: mp.fs(10)
                elide: Text.ElideRight
                width: Math.min(250, implicitWidth)
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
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
            if (mp.durationMs > 0) mp.seekToMs(Math.round(r * mp.durationMs))
        }
        onReleased: {
            if (waveRoot.dragging) {
                seekDebounce.stop()
                if (mp.durationMs > 0) mp.seekToMs(Math.round(waveRoot.dragRatio * mp.durationMs))
                waveRoot.dragging = false
            }
        }
    }
}
