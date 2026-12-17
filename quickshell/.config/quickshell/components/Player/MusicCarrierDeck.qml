import QtQuick
import QtQuick.Layouts

// =========================================================================
// DEVX MUSIC PLAYER — SWITCHABLE PHYSICAL CARRIER DECK
// 0=COVER, 1=VINYL (inertia + tonearm), 2=CASSETTE (reel physics), 3=RADAR
// =========================================================================
Item {
    id: deck
    required property var mp

    readonly property var trk: mp.currentTrack
    readonly property string coverUrl: (trk && trk.coverPath && trk.coverPath !== "") ? ("file://" + trk.coverPath) : ""
    readonly property string fmtStamp: {
        if (!trk) return "IDLE // NO MEDIA"
        let s = trk.codec || "AUDIO"
        if (trk.bitDepth > 0) s += " · " + trk.bitDepth + "bit"
        if (trk.sampleRate > 0) s += " · " + trk.sampleRate + "kHz"
        else if (trk.bitrate > 0) s += " · " + trk.bitrate + "k"
        return s
    }

    // Physics state for VINYL & CASSETTE
    property real vinylAngle: 0.0
    property real vinylOmega: 0.0
    property real leftReelAngle: 0.0
    property real rightReelAngle: 0.0
    property real radarSweep: 0.0
    property real hoverNormX: 0.5
    property real hoverNormY: 0.5
    property real flipScaleX: 1.0
    property real flipTilt: 0.0

    property int displayedMode: mp.carrierMode

    Connections {
        target: deck.mp
        function onCarrierModeChanged() {
            if (mp.perfMode || mp.reduceMotion || mp.durMul <= 0) {
                deck.displayedMode = mp.carrierMode
                return
            }
            carrierFlipAnim.restart()
        }
        function onCavaFrame() {
            if (!deck.visible || !mp.open) return
            if (deck.displayedMode === 2) cassetteWaveCanvas.requestPaint()
            else if (deck.displayedMode === 3) radarCanvas.requestPaint()
        }
    }

    SequentialAnimation {
        id: carrierFlipAnim
        ParallelAnimation {
            NumberAnimation { target: deck; property: "flipScaleX"; to: 0.0; duration: mp.dur(90); easing.type: Easing.InQuad }
            NumberAnimation { target: deck; property: "flipTilt"; to: 2.4; duration: mp.dur(90); easing.type: Easing.InQuad }
        }
        ScriptAction { script: deck.displayedMode = mp.carrierMode }
        ParallelAnimation {
            NumberAnimation { target: deck; property: "flipScaleX"; to: 1.0; duration: mp.dur(155); easing.type: Easing.OutBack; easing.overshoot: 1.4 }
            NumberAnimation { target: deck; property: "flipTilt"; to: 0.0; duration: mp.dur(155); easing.type: Easing.OutCubic }
        }
    }

    // Lightweight 30-50Hz inertia timer (only active while open + animated mode + spinning/decaying)
    Timer {
        interval: mp.perfMode ? 40 : 22
        repeat: true
        running: mp.open && !mp.reduceMotion && mp.durMul > 0 && (
                     (deck.displayedMode === 1 && (mp.playing || deck.vinylOmega > 0.04)) ||
                     (deck.displayedMode === 2 && mp.playing) ||
                     (deck.displayedMode === 3 && (mp.playing || !mp.perfMode))
                 )
        onTriggered: {
            if (deck.displayedMode === 1) {
                const targetOmega = mp.playing ? (2.15 * mp.playbackSpeed) : 0.0
                const lerp = mp.playing ? 0.095 : 0.055 // 450ms spin-up, ~700ms inertia spin-down
                deck.vinylOmega += (targetOmega - deck.vinylOmega) * lerp
                if (!mp.playing && deck.vinylOmega < 0.03) deck.vinylOmega = 0.0
                deck.vinylAngle = (deck.vinylAngle + deck.vinylOmega) % 360
            } else if (deck.displayedMode === 2) {
                const prog = Math.max(0.05, Math.min(0.95, mp.trackProgress))
                const base = 2.6 * mp.playbackSpeed
                // Full spool spins slower, empty spool spins faster!
                deck.leftReelAngle = (deck.leftReelAngle + base * (0.65 + prog * 1.15)) % 360
                deck.rightReelAngle = (deck.rightReelAngle + base * (1.80 - prog * 1.15)) % 360
            } else if (deck.displayedMode === 3) {
                deck.radarSweep = (deck.radarSweep + 0.032 + mp.bassEnergy * 0.04) % (Math.PI * 2)
                radarCanvas.requestPaint()
            }
        }
    }

    Item {
        id: deckStage
        anchors.fill: parent
        scale: 1.0 + (mp.fxHeavy ? mp.beatPump * 0.022 : 0)
        rotation: deck.flipTilt
        transform: Scale {
            origin.x: deckStage.width * 0.5
            origin.y: deckStage.height * 0.5
            xScale: deck.flipScaleX
        }

        // =============================================================
        // MODE 0: COVER ART (Clean artwork + manga corner + cursor sheen)
        // =============================================================
        Item {
            anchors.fill: parent
            visible: deck.displayedMode === 0

            Rectangle {
                id: coverBox
                anchors.centerIn: parent
                width: Math.min(parent.width - 14, parent.height - 14)
                height: width
                radius: mp.r(16)
                color: mp.glass(mp.cBg, 0.82)
                border.width: 2
                border.color: mp.cMangaBorder
                clip: true

                Image {
                    anchors.fill: parent
                    source: deck.coverUrl
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: true
                    sourceSize.width: 480
                    sourceSize.height: 480
                    visible: deck.coverUrl !== "" && status === Image.Ready
                }

                // Fallback emblem when track has no artwork
                Column {
                    anchors.centerIn: parent
                    spacing: 8
                    visible: deck.coverUrl === ""
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "\uf001"
                        font.family: mp.fontMono
                        font.pixelSize: 48
                        color: Qt.alpha(mp.accent, 0.65)
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: deck.trk ? (deck.trk.codec || "AUDIO") : "NO TRACK"
                        font.family: mp.fontMono
                        font.pixelSize: mp.fs(11)
                        font.bold: true
                        color: mp.cTextDim
                    }
                }

                // Subtle hover sheen
                Rectangle {
                    visible: mp.hoverFx && deckMouse.containsMouse
                    width: parent.width * 1.4
                    height: parent.height * 1.4
                    x: (deck.hoverNormX - 0.7) * parent.width
                    y: (deck.hoverNormY - 0.7) * parent.height
                    rotation: -32
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: "transparent" }
                        GradientStop { position: 0.5; color: Qt.alpha("#ffffff", mp.isDark ? 0.08 : 0.16) }
                        GradientStop { position: 1.0; color: "transparent" }
                    }
                }
            }
        }

        // =============================================================
        // MODE 1: VINYL (Micro-grooves Canvas + Spinning Label + Tonearm)
        // =============================================================
        Item {
            anchors.fill: parent
            visible: deck.displayedMode === 1

            Item {
                id: platter
                width: Math.min(parent.width - 22, parent.height - 16)
                height: width
                anchors.centerIn: parent
                anchors.horizontalCenterOffset: -10
                rotation: deck.vinylAngle

                // Static micro-grooves drawn ONCE per resize/theme (0% CPU per frame)
                Canvas {
                    anchors.fill: parent
                    property bool darkMode: mp.isDark
                    property color accCol: mp.accent
                    onDarkModeChanged: requestPaint()
                    onAccColChanged: requestPaint()
                    onWidthChanged: requestPaint()
                    Component.onCompleted: requestPaint()
                    onPaint: {
                        var ctx = getContext("2d")
                        ctx.clearRect(0, 0, width, height)
                        var cx = width * 0.5
                        var cy = height * 0.5
                        var r = width * 0.48

                        // Vinyl body (adapts honestly to Light/Dark)
                        ctx.beginPath()
                        ctx.arc(cx, cy, r, 0, Math.PI * 2)
                        ctx.fillStyle = darkMode ? "#111218" : "#1e2028"
                        ctx.fill()
                        ctx.lineWidth = 2
                        ctx.strokeStyle = Qt.rgba(accCol.r, accCol.g, accCol.b, 0.55)
                        ctx.stroke()

                        // Concentric grooves
                        for (var gr = r * 0.46; gr < r - 4; gr += 4.5) {
                            ctx.beginPath()
                            ctx.arc(cx, cy, gr, 0, Math.PI * 2)
                            ctx.strokeStyle = "rgba(255,255,255,0.065)"
                            ctx.lineWidth = 1
                            ctx.stroke()
                        }

                        // Specular wedge highlight
                        ctx.beginPath()
                        ctx.moveTo(cx, cy)
                        ctx.arc(cx, cy, r - 2, -0.75, -0.35)
                        ctx.closePath()
                        ctx.fillStyle = "rgba(255,255,255,0.07)"
                        ctx.fill()
                    }
                }

                // Center album artwork label
                Rectangle {
                    anchors.centerIn: parent
                    width: parent.width * 0.42
                    height: width
                    radius: width * 0.5
                    color: mp.accent
                    border.width: 2
                    border.color: mp.onAccent
                    clip: true

                    Image {
                        anchors.fill: parent
                        source: deck.coverUrl
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        sourceSize.width: 220
                        sourceSize.height: 220
                        visible: deck.coverUrl !== "" && status === Image.Ready
                    }

                    // Spindle hole
                    Rectangle {
                        anchors.centerIn: parent
                        width: 12; height: 12; radius: 6
                        color: mp.cBg
                        border.width: 1.5
                        border.color: mp.cMangaBorder
                    }
                }
            }

            // Tonearm (lowers onto vinyl on Play, returns to rest on Pause)
            Item {
                id: tonearmPivot
                width: 22; height: 22
                anchors.top: parent.top
                anchors.right: parent.right
                anchors.topMargin: 16
                anchors.rightMargin: 14

                Rectangle {
                    anchors.fill: parent
                    radius: 11
                    color: mp.cSurface
                    border.width: 2
                    border.color: mp.cMangaBorder
                }

                Item {
                    anchors.centerIn: parent
                    width: 4
                    height: platter.height * 0.68
                    transformOrigin: Item.Top
                    rotation: mp.playing ? 26 : 4
                    Behavior on rotation {
                        enabled: !mp.perfMode && !mp.reduceMotion && mp.durMul > 0
                        NumberAnimation { duration: mp.dur(420); easing.type: Easing.OutCubic }
                    }

                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 6
                        width: 4
                        height: parent.height - 16
                        radius: 2
                        color: mp.cText
                    }
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        width: 10; height: 18; radius: 2
                        color: mp.playing ? mp.accent : mp.cTextDim
                    }
                }
            }
        }

        // =============================================================
        // MODE 2: CASSETTE (Tape shell + speed-proportional reels + mini Cava)
        // =============================================================
        Item {
            anchors.fill: parent
            visible: deck.displayedMode === 2

            Rectangle {
                anchors.centerIn: parent
                width: parent.width - 14
                height: Math.min(parent.height - 20, 178)
                radius: mp.r(14)
                color: mp.glass(mp.cBg, 0.88)
                border.width: 2
                border.color: mp.cMangaBorder

                // Sticker label strip
                Rectangle {
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.margins: 10
                    height: 54
                    radius: mp.r(8)
                    color: mp.glass(mp.accent, mp.isDark ? 0.22 : 0.16)
                    border.width: 1
                    border.color: Qt.alpha(mp.accent, 0.55)

                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.margins: 10
                        spacing: 2
                        Text {
                            width: parent.width
                            text: deck.trk ? deck.trk.title : "SIDE A // DEVX TAPE"
                            color: mp.cText
                            font.family: mp.fontUi
                            font.pixelSize: mp.fs(12)
                            font.bold: true
                            elide: Text.ElideRight
                        }
                        Text {
                            width: parent.width
                            text: deck.trk ? (deck.trk.artist + " · " + deck.fmtStamp) : "CHROME TYPE II · 90 MIN"
                            color: mp.cTextDim
                            font.family: mp.fontMono
                            font.pixelSize: mp.fs(10)
                            elide: Text.ElideRight
                        }
                    }
                }

                // Tape window with left/right reels and live mini-Cava
                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.leftMargin: 16
                    anchors.rightMargin: 16
                    anchors.bottomMargin: 18
                    height: 76
                    radius: mp.r(10)
                    color: mp.isDark ? Qt.rgba(0, 0, 0, 0.48) : Qt.rgba(0.06, 0.07, 0.10, 0.10)
                    border.width: 1.5
                    border.color: mp.cMangaBorder

                    // Left spool
                    Item {
                        width: 48; height: 48
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left
                        anchors.leftMargin: 14
                        rotation: deck.leftReelAngle
                        Rectangle {
                            anchors.fill: parent; radius: 24
                            color: "transparent"; border.width: 2; border.color: mp.accent
                        }
                        Repeater {
                            model: 3
                            Rectangle {
                                required property int index
                                anchors.centerIn: parent
                                width: 4; height: 22; radius: 2
                                color: mp.cText
                                rotation: index * 60
                            }
                        }
                    }

                    // Center live mini-Cava window
                    Canvas {
                        id: cassetteWaveCanvas
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.leftMargin: 74
                        anchors.rightMargin: 74
                        height: 44
                        onWidthChanged: requestPaint()
                        Component.onCompleted: requestPaint()
                        onPaint: {
                            var ctx = getContext("2d")
                            ctx.clearRect(0, 0, width, height)
                            var bars = deck.mp.cavaBars || []
                            var n = 16
                            var sw = width / n
                            var acc = deck.mp.accent
                            var crim = deck.mp.cCrimson
                            for (var i = 0; i < n; i++) {
                                var v = Math.min(1.0, (bars[i * 2] || 0.08) * deck.mp.cavaGain)
                                var h = Math.max(3, v * (height - 4))
                                ctx.fillStyle = v > 0.68
                                    ? Qt.rgba(crim.r, crim.g, crim.b, 0.92)
                                    : Qt.rgba(acc.r, acc.g, acc.b, 0.85)
                                ctx.fillRect(i * sw + 1, (height - h) * 0.5, Math.max(2, sw - 3), h)
                            }
                        }
                    }

                    // Right spool
                    Item {
                        width: 48; height: 48
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.right: parent.right
                        anchors.rightMargin: 14
                        rotation: deck.rightReelAngle
                        Rectangle {
                            anchors.fill: parent; radius: 24
                            color: "transparent"; border.width: 2; border.color: mp.cCrimson
                        }
                        Repeater {
                            model: 3
                            Rectangle {
                                required property int index
                                anchors.centerIn: parent
                                width: 4; height: 22; radius: 2
                                color: mp.cText
                                rotation: index * 60
                            }
                        }
                    }
                }
            }
        }

        // =============================================================
        // MODE 3: TACTICAL RADAR (Dual-ring oscilloscope + sweep)
        // =============================================================
        Item {
            anchors.fill: parent
            visible: deck.displayedMode === 3

            Canvas {
                id: radarCanvas
                anchors.fill: parent
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()
                Component.onCompleted: requestPaint()
                onPaint: {
                    var ctx = getContext("2d")
                    ctx.clearRect(0, 0, width, height)
                    var cx = width * 0.5
                    var cy = height * 0.5
                    var maxR = Math.min(width, height) * 0.44
                    var acc = deck.mp.accent
                    var crim = deck.mp.cCrimson
                    var txt = deck.mp.cText
                    var bars = deck.mp.cavaBars || []

                    // Outer dashed reticle
                    ctx.save()
                    ctx.setLineDash([5, 6])
                    ctx.beginPath()
                    ctx.arc(cx, cy, maxR, 0, Math.PI * 2)
                    ctx.strokeStyle = Qt.rgba(txt.r, txt.g, txt.b, 0.25)
                    ctx.lineWidth = 1.5
                    ctx.stroke()
                    ctx.restore()

                    // Sweep arc
                    ctx.beginPath()
                    ctx.arc(cx, cy, maxR - 6, deck.radarSweep, deck.radarSweep + Math.PI * 0.45)
                    ctx.strokeStyle = Qt.rgba(acc.r, acc.g, acc.b, 0.85)
                    ctx.lineWidth = 3
                    ctx.stroke()

                    // Closed Cava oscilloscope polygon
                    var baseR = maxR * 0.55
                    ctx.beginPath()
                    for (var i = 0; i <= 48; i++) {
                        var idx = i % 48
                        var a = (idx / 48) * Math.PI * 2 - Math.PI * 0.5
                        var v = Math.min(1.0, (bars[idx] || 0.06) * deck.mp.cavaGain)
                        var rr = baseR + v * (maxR * 0.40)
                        var px = cx + Math.cos(a) * rr
                        var py = cy + Math.sin(a) * rr
                        if (i === 0) ctx.moveTo(px, py)
                        else ctx.lineTo(px, py)
                    }
                    ctx.closePath()
                    ctx.fillStyle = Qt.rgba(acc.r, acc.g, acc.b, 0.16)
                    ctx.fill()
                    ctx.strokeStyle = deck.mp.bassEnergy > 0.62
                        ? Qt.rgba(crim.r, crim.g, crim.b, 0.92)
                        : Qt.rgba(acc.r, acc.g, acc.b, 0.92)
                    ctx.lineWidth = 2
                    ctx.stroke()
                }
            }

            Column {
                anchors.centerIn: parent
                spacing: 2
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: deck.trk && deck.trk.bpm > 0 ? (deck.trk.bpm + " BPM") : "HUD // EQ"
                    color: mp.cText
                    font.family: mp.fontMono
                    font.pixelSize: mp.fs(13)
                    font.bold: true
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Math.round(mp.bassEnergy * 100) + "% BASS"
                    color: mp.accent
                    font.family: mp.fontMono
                    font.pixelSize: mp.fs(10)
                    font.bold: true
                }
            }
        }
    }

    // Brutalist format stamp badge (top-left)
    Rectangle {
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.margins: 8
        height: 22
        width: stampTxt.implicitWidth + 14
        radius: mp.r(6)
        color: mp.dropInvertActive ? mp.cText : mp.glass(mp.cBg, 0.86)
        border.width: 1.5
        border.color: mp.cMangaBorder

        Text {
            id: stampTxt
            anchors.centerIn: parent
            text: deck.fmtStamp
            color: mp.dropInvertActive ? mp.cBg : mp.cText
            font.family: mp.fontMono
            font.pixelSize: mp.fs(9)
            font.bold: true
        }
    }

    // Carrier mode switch pill (top-right)
    Rectangle {
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.margins: 8
        height: 22
        width: modePillTxt.implicitWidth + 14
        radius: mp.r(6)
        color: mp.glass(mp.accent, 0.22)
        border.width: 1
        border.color: mp.accent

        Text {
            id: modePillTxt
            anchors.centerIn: parent
            text: ["COVER", "VINYL", "CASSETTE", "RADAR"][mp.carrierMode] || "COVER"
            color: mp.accent
            font.family: mp.fontMono
            font.pixelSize: mp.fs(9)
            font.bold: true
        }
    }

    MouseArea {
        id: deckMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onPositionChanged: (m) => {
            deck.hoverNormX = width > 0 ? m.x / width : 0.5
            deck.hoverNormY = height > 0 ? m.y / height : 0.5
        }
        onClicked: mp.cycleCarrier(1)
        onWheel: (w) => {
            mp.cycleCarrier(w.angleDelta.y < 0 ? 1 : -1)
        }
    }
}
