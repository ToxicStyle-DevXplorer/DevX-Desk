import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import "../../../theme"

Item {
    id: root
    property string variant: "m3_music_compact"
    property string styleMode: "auto"
    property real surfaceOpacity: 1.0
    property bool previewMode: false

    readonly property bool isWide: variant === "m3_music_large" || variant === "m3_music_bar" || variant === "m3_music_lyrics_2"
    readonly property bool isOval: variant === "m3_music_oval"
    implicitWidth: isWide ? 372 : 180
    implicitHeight: isOval ? 84 : 180

    readonly property bool darkTheme: styleMode === "dark" ? true : (styleMode === "light" ? false : ((Theme.bgBase.r * 0.299 + Theme.bgBase.g * 0.587 + Theme.bgBase.b * 0.114) < 0.5))
    readonly property color _bgBase: darkTheme ? "#1c1c1e" : "#f2f2f5"
    readonly property color bgCard: surfaceOpacity <= 0.01 ? "transparent" : Qt.rgba(_bgBase.r, _bgBase.g, _bgBase.b, Math.max(0, Math.min(1, surfaceOpacity)))
    readonly property color pillBg: darkTheme ? "#2c2c30" : "#e2e2e6"
    readonly property color btnBg: darkTheme ? "#3a3a40" : "#b8b8be"
    readonly property color btnDarkBg: darkTheme ? "#484850" : "#6b6b70"
    readonly property color fgPrimary: darkTheme ? "#f2f2f7" : "#1c1c1e"
    readonly property color fgDim: darkTheme ? "#98989f" : "#636366"

    property bool playing: false
    property string trackTitle: "No Music Playing"
    property string trackSub: "Tap to Play"
    property string artUrl: ""
    property real progress: 0.62
    property real trackLenSec: 0
    property string timeLabel: "2:05 / 3:24"
    property bool seeking: false
    property string trackUrl: ""
    property real trackPosSec: 0
    property var lyricLines: []
    property bool lyricsSynced: false
    property string lastLyricKey: ""
    readonly property int activeLyricIndex: {
        if (lyricLines.length === 0) return 0
        if (lyricsSynced) {
            var idx = 0
            for (var i = 0; i < lyricLines.length; i++) {
                if (lyricLines[i].timeSec <= trackPosSec + 0.25) idx = i
                else break
            }
            return idx
        }
        var ratio = trackLenSec > 0 ? Math.max(0, Math.min(0.999, trackPosSec / trackLenSec)) : 0
        return Math.min(lyricLines.length - 1, Math.floor(ratio * lyricLines.length))
    }
    readonly property string lyricsScript: Quickshell.env("HOME") + "/.config/quickshell/scripts/lyrics_reader.py"

    function fmtSec(s) {
        s = Math.max(0, Math.floor(s))
        var m = Math.floor(s / 60)
        var r = s % 60
        return m + ":" + (r < 10 ? "0" + r : r)
    }

    function sendCmd(cmd) {
        if (previewMode) {
            if (cmd === "play-pause") playing = !playing
            return
        }
        Quickshell.execDetached(["playerctl", cmd])
        pollTimer.restart()
    }

    function seekToRatio(ratio) {
        var r = Math.max(0, Math.min(1, ratio))
        progress = r
        if (previewMode || trackLenSec <= 0) return
        var sec = Math.round(r * trackLenSec)
        timeLabel = fmtSec(sec) + " / " + fmtSec(trackLenSec)
        Quickshell.execDetached(["playerctl", "position", String(sec)])
    }

    Timer {
        id: pollTimer
        interval: 1500; running: !root.previewMode; repeat: true; triggeredOnStart: true
        onTriggered: {
            if (root.seeking) return
            mprisProc.running = false
            mprisProc.running = true
        }
    }

    Process {
        id: lyricsProc
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var d = JSON.parse(this.text || "{}")
                    root.lyricsSynced = !!d.synced
                    root.lyricLines = d.lines || []
                } catch (e) {
                    root.lyricLines = []
                }
            }
        }
    }

    Process {
        id: mprisProc
        command: ["sh", "-c", "playerctl metadata --format '{{status}}||{{title}}||{{artist}}||{{position}}||{{mpris:length}}||{{mpris:artUrl}}||{{xesam:url}}' 2>/dev/null || true"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (root.seeking) return
                var t = (this.text || "").trim()
                if (!t) {
                    root.playing = false
                    root.trackTitle = "No Music Playing"
                    root.trackSub = "Tap to Play"
                    root.artUrl = ""
                    root.trackLenSec = 0
                    root.progress = 0.0
                    root.timeLabel = "0:00 / 0:00"
                    return
                }
                var parts = t.split("||")
                root.playing = (parts[0] || "").toLowerCase() === "playing"
                root.trackTitle = (parts[1] && parts[1].length > 0) ? parts[1] : "Music"
                root.trackSub = (parts[2] && parts[2].length > 0) ? parts[2] : (root.playing ? "Playing" : "Paused")
                var posUs = parseFloat(parts[3] || "0")
                var lenUs = parseFloat(parts[4] || "0")
                root.artUrl = (parts[5] || "").trim()
                root.trackUrl = (parts[6] || "").trim()
                root.trackPosSec = posUs / 1000000.0
                if (root.variant === "m3_music_lyrics" || root.variant === "m3_music_lyrics_2") {
                    var key = root.trackUrl + "||" + root.trackTitle + "||" + root.trackSub
                    if (key !== root.lastLyricKey) {
                        root.lastLyricKey = key
                        lyricsProc.command = ["python3", root.lyricsScript, root.trackUrl, root.trackTitle, root.trackSub]
                        lyricsProc.running = false
                        lyricsProc.running = true
                    }
                }
                if (lenUs > 0) {
                    root.trackLenSec = lenUs / 1000000.0
                    root.progress = Math.max(0, Math.min(1, posUs / lenUs))
                    root.timeLabel = root.fmtSec(posUs / 1000000) + " / " + root.fmtSec(root.trackLenSec)
                } else {
                    root.trackLenSec = 0
                    root.progress = 0.0
                    root.timeLabel = "0:00 / 0:00"
                }
            }
        }
    }

    // Математически выровненные векторные иконки (без сдвигов шрифтов)
    component MusicIcon: Canvas {
        id: mi
        property string kind: "play" // play | pause | prev | next
        property color iconCol: root.fgPrimary
        onKindChanged: requestPaint()
        onIconColChanged: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onPaint: {
            var ctx = getContext("2d")
            ctx.reset()
            var cx = width / 2, cy = height / 2
            var s = Math.min(width, height)
            ctx.fillStyle = iconCol
            ctx.strokeStyle = iconCol
            ctx.lineJoin = "round"
            ctx.lineCap = "round"

            if (kind === "play") {
                // Оптически центрированный треугольник
                var h = s * 0.48
                var w = h * 0.86
                var x0 = cx - w * 0.42
                var x1 = cx + w * 0.58
                ctx.beginPath()
                ctx.moveTo(x0, cy - h / 2)
                ctx.lineTo(x1, cy)
                ctx.lineTo(x0, cy + h / 2)
                ctx.closePath()
                ctx.fill()
            } else if (kind === "pause") {
                var bw = Math.max(2, s * 0.14)
                var bh = s * 0.46
                var gap = s * 0.14
                ctx.beginPath()
                ctx.roundedRect(cx - gap / 2 - bw, cy - bh / 2, bw, bh, bw / 2, bw / 2)
                ctx.roundedRect(cx + gap / 2, cy - bh / 2, bw, bh, bw / 2, bw / 2)
                ctx.fill()
            } else if (kind === "prev") {
                var th = s * 0.40
                var tw = th * 0.78
                var barW = Math.max(2, s * 0.10)
                var totalW = barW + tw * 0.9
                var leftX = cx - totalW / 2
                ctx.beginPath()
                ctx.roundedRect(leftX, cy - th / 2, barW, th, barW / 2, barW / 2)
                ctx.fill()
                ctx.beginPath()
                ctx.moveTo(leftX + barW + tw * 0.9, cy - th / 2)
                ctx.lineTo(leftX + barW + 1, cy)
                ctx.lineTo(leftX + barW + tw * 0.9, cy + th / 2)
                ctx.closePath()
                ctx.fill()
            } else if (kind === "next") {
                var th2 = s * 0.40
                var tw2 = th2 * 0.78
                var barW2 = Math.max(2, s * 0.10)
                var totalW2 = barW2 + tw2 * 0.9
                var rightX = cx + totalW2 / 2
                ctx.beginPath()
                ctx.roundedRect(rightX - barW2, cy - th2 / 2, barW2, th2, barW2 / 2, barW2 / 2)
                ctx.fill()
                ctx.beginPath()
                ctx.moveTo(rightX - barW2 - tw2 * 0.9, cy - th2 / 2)
                ctx.lineTo(rightX - barW2 - 1, cy)
                ctx.lineTo(rightX - barW2 - tw2 * 0.9, cy + th2 / 2)
                ctx.closePath()
                ctx.fill()
            }
        }
    }

    component ScallopBadge: Canvas {
        id: sc
        property color fillCol: root.btnBg
        property int lobes: 10
        property real amp: 0.08
        onFillColChanged: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onPaint: {
            var ctx = getContext("2d")
            ctx.reset()
            var cx = width / 2, cy = height / 2
            var r = Math.min(width, height) * 0.46
            ctx.beginPath()
            var steps = 140
            for (var i = 0; i <= steps; i++) {
                var a = (i / steps) * Math.PI * 2
                var rad = r * (1.0 + amp * Math.cos(lobes * a))
                var px = cx + rad * Math.cos(a)
                var py = cy + rad * Math.sin(a)
                if (i === 0) ctx.moveTo(px, py)
                else ctx.lineTo(px, py)
            }
            ctx.closePath()
            ctx.fillStyle = fillCol
            ctx.fill()
        }
    }

    component WavyBar: Item {
        id: wb
        property real prog: root.progress
        property color activeCol: root.fgDim
        property color trackCol: Qt.alpha(root.fgDim, 0.3)

        Canvas {
            id: wbCanvas
            anchors.fill: parent
            property real p: wb.prog
            property color ac: wb.activeCol
            onPChanged: requestPaint()
            onAcChanged: requestPaint()
            onWidthChanged: requestPaint()
            onPaint: {
                var ctx = getContext("2d")
                ctx.reset()
                var cy = height / 2
                var pad = 5
                var w = Math.max(10, width - pad * 2)
                var splitX = pad + w * Math.max(0, Math.min(1, p))

                ctx.beginPath()
                ctx.moveTo(splitX, cy)
                ctx.lineTo(pad + w, cy)
                ctx.strokeStyle = wb.trackCol
                ctx.lineWidth = 2.5
                ctx.lineCap = "round"
                ctx.stroke()

                ctx.beginPath()
                for (var x = pad; x <= splitX; x += 2) {
                    var y = cy + Math.sin((x - pad) * 0.42) * 3.0
                    if (x === pad) ctx.moveTo(x, y)
                    else ctx.lineTo(x, y)
                }
                ctx.strokeStyle = ac
                ctx.lineWidth = 2.5
                ctx.lineCap = "round"
                ctx.stroke()

                ctx.beginPath()
                ctx.arc(splitX, cy, 4.2, 0, Math.PI * 2)
                ctx.fillStyle = ac
                ctx.fill()
            }
        }

        MouseArea {
            anchors.fill: parent
            anchors.margins: -4
            preventStealing: true
            cursorShape: Qt.PointingHandCursor
            function updateSeek(mx) {
                var pad = 5
                var r = Math.max(0, Math.min(1, (mx - pad) / Math.max(1, wb.width - pad * 2)))
                root.progress = r
                if (!root.previewMode && root.trackLenSec > 0) {
                    root.timeLabel = root.fmtSec(Math.round(r * root.trackLenSec)) + " / " + root.fmtSec(root.trackLenSec)
                }
            }
            onPressed: (m) => { root.seeking = true; updateSeek(m.x) }
            onPositionChanged: (m) => { if (pressed) updateSeek(m.x) }
            onReleased: (m) => {
                var pad = 5
                var r = Math.max(0, Math.min(1, (m.x - pad) / Math.max(1, wb.width - pad * 2)))
                root.seeking = false
                root.seekToRatio(r)
            }
        }
    }

    component MascotArt: Canvas {
        id: ma
        property color toneDark: root.darkTheme ? "#d4d4dc" : "#2b2b30"
        property color toneMid: root.darkTheme ? "#7a7a84" : "#9c9ca6"
        property color toneLight: root.darkTheme ? "#3c3c44" : "#d8d8e0"
        onToneDarkChanged: requestPaint()
        onWidthChanged: requestPaint()
        onPaint: {
            var ctx = getContext("2d")
            ctx.reset()
            var w = width, h = height
            ctx.fillStyle = toneMid
            ctx.beginPath()
            ctx.ellipse(w * 0.16, h * 0.66, w * 0.68, h * 0.44, 0, 0, Math.PI * 2)
            ctx.fill()
            ctx.fillStyle = toneDark
            ctx.beginPath()
            ctx.arc(w * 0.48, h * 0.42, w * 0.23, 0, Math.PI * 2)
            ctx.fill()
            ctx.fillStyle = toneLight
            ctx.beginPath()
            ctx.arc(w * 0.50, h * 0.43, w * 0.17, 0, Math.PI * 2)
            ctx.fill()
            ctx.strokeStyle = toneDark
            ctx.lineWidth = Math.max(2, w * 0.05)
            ctx.beginPath()
            ctx.arc(w * 0.49, h * 0.43, w * 0.21, Math.PI * 1.05, Math.PI * 1.95)
            ctx.stroke()
            ctx.fillStyle = toneDark
            ctx.beginPath()
            ctx.ellipse(w * 0.25, h * 0.40, w * 0.08, w * 0.12, 0, 0, Math.PI * 2)
            ctx.fill()
        }
    }

    component CoverArt: Item {
        id: ca
        property real cornerRadius: width / 2
        MascotArt { anchors.fill: parent; visible: root.artUrl === "" || artImg.status !== Image.Ready }
        Image {
            id: artImg
            anchors.fill: parent
            source: root.artUrl
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            visible: false
        }
        Rectangle {
            id: artMask
            anchors.fill: parent
            radius: ca.cornerRadius
            visible: false
            layer.enabled: true
        }
        MultiEffect {
            anchors.fill: parent
            source: artImg
            maskEnabled: true
            maskSource: artMask
            visible: root.artUrl !== "" && artImg.status === Image.Ready
        }
    }

    // 1. Music Compact (2x2)
    Item {
        visible: root.variant === "m3_music_compact"
        anchors.fill: parent
        Rectangle {
            anchors.centerIn: parent; width: 158; height: 158; radius: 79
            color: root.bgCard
            Rectangle {
                anchors.top: parent.top; anchors.right: parent.right; anchors.topMargin: 6; anchors.rightMargin: 6
                width: 68; height: 32; radius: 16; color: root.btnBg
                Row {
                    anchors.centerIn: parent; spacing: 10
                    MusicIcon { width: 16; height: 16; kind: "prev"; MouseArea { anchors.fill: parent; anchors.margins: -5; onClicked: root.sendCmd("previous") } }
                    MusicIcon { width: 16; height: 16; kind: "next"; MouseArea { anchors.fill: parent; anchors.margins: -5; onClicked: root.sendCmd("next") } }
                }
            }
            Column {
                anchors.centerIn: parent; spacing: 6; width: 122
                Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: root.playing ? root.trackTitle : root.trackSub; color: root.fgPrimary; font.pixelSize: 12; font.weight: Font.Medium }
                WavyBar { width: 114; height: 16; anchors.horizontalCenter: parent.horizontalCenter; prog: root.progress }
            }
            Rectangle {
                anchors.bottom: parent.bottom; anchors.left: parent.left; anchors.bottomMargin: 8; anchors.leftMargin: 8
                width: 44; height: 40; radius: 14; color: root.btnBg
                MusicIcon { anchors.centerIn: parent; width: 20; height: 20; kind: root.playing ? "pause" : "play" }
                MouseArea { anchors.fill: parent; onClicked: root.sendCmd("play-pause") }
            }
        }
    }

    // 2. Music Mascot (2x2)
    Item {
        visible: root.variant === "m3_music_mascot"
        anchors.fill: parent
        ScallopBadge {
            anchors.centerIn: parent; width: 164; height: 164; lobes: 10; amp: 0.06; fillCol: root.bgCard
            CoverArt { anchors.centerIn: parent; width: 112; height: 112; cornerRadius: 56 }
            Rectangle {
                anchors.top: parent.top; anchors.right: parent.right; anchors.topMargin: 10; anchors.rightMargin: 10
                width: 64; height: 30; radius: 15; color: root.btnBg
                Row {
                    anchors.centerIn: parent; spacing: 10
                    MusicIcon { width: 14; height: 14; kind: "prev"; MouseArea { anchors.fill: parent; anchors.margins: -5; onClicked: root.sendCmd("previous") } }
                    MusicIcon { width: 14; height: 14; kind: "next"; MouseArea { anchors.fill: parent; anchors.margins: -5; onClicked: root.sendCmd("next") } }
                }
            }
            Rectangle {
                anchors.bottom: parent.bottom; anchors.left: parent.left; anchors.bottomMargin: 12; anchors.leftMargin: 12
                width: 42; height: 42; radius: 21; color: root.btnBg
                MusicIcon { anchors.centerIn: parent; width: 18; height: 18; kind: root.playing ? "pause" : "play" }
                MouseArea { anchors.fill: parent; onClicked: root.sendCmd("play-pause") }
            }
        }
    }

    // 3. Music Simple (2x2)
    Item {
        visible: root.variant === "m3_music_simple"
        anchors.fill: parent
        Rectangle {
            anchors.fill: parent; radius: 28; color: root.bgCard
            Column {
                anchors.centerIn: parent; spacing: 10
                Rectangle {
                    width: 144; height: 64; radius: 32; color: root.pillBg
                    CoverArt { anchors.fill: parent; cornerRadius: 32 }
                    Rectangle { anchors.centerIn: parent; width: 34; height: 34; radius: 17; color: Qt.alpha(root._bgBase, 0.72) }
                    MusicIcon { anchors.centerIn: parent; width: 20; height: 20; kind: root.playing ? "pause" : "play" }
                    MouseArea { anchors.fill: parent; onClicked: root.sendCmd("play-pause") }
                }
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter; spacing: 14
                    ScallopBadge {
                        width: 62; height: 62; lobes: 10; amp: 0.06; fillCol: root.btnBg
                        MusicIcon { anchors.centerIn: parent; width: 20; height: 20; kind: "prev" }
                        MouseArea { anchors.fill: parent; onClicked: root.sendCmd("previous") }
                    }
                    ScallopBadge {
                        width: 62; height: 62; lobes: 10; amp: 0.06; fillCol: root.btnBg
                        MusicIcon { anchors.centerIn: parent; width: 20; height: 20; kind: "next" }
                        MouseArea { anchors.fill: parent; onClicked: root.sendCmd("next") }
                    }
                }
            }
        }
    }

    // 4. Music Art (2x2)
    Item {
        visible: root.variant === "m3_music_art"
        anchors.fill: parent
        Rectangle {
            anchors.fill: parent; radius: 28; color: root.bgCard
            Grid {
                anchors.centerIn: parent; columns: 2; spacing: 10
                Rectangle {
                    width: 64; height: 64; radius: 32; color: root.pillBg
                    CoverArt { anchors.fill: parent; cornerRadius: 32 }
                }
                Rectangle {
                    width: 64; height: 64; radius: 32; color: root.btnBg
                    MusicIcon { anchors.centerIn: parent; width: 24; height: 24; kind: root.playing ? "pause" : "play" }
                    MouseArea { anchors.fill: parent; onClicked: root.sendCmd("play-pause") }
                }
                ScallopBadge {
                    width: 64; height: 64; lobes: 10; amp: 0.06; fillCol: root.btnBg
                    MusicIcon { anchors.centerIn: parent; width: 20; height: 20; kind: "prev" }
                    MouseArea { anchors.fill: parent; onClicked: root.sendCmd("previous") }
                }
                ScallopBadge {
                    width: 64; height: 64; lobes: 10; amp: 0.06; fillCol: root.btnBg
                    MusicIcon { anchors.centerIn: parent; width: 20; height: 20; kind: "next" }
                    MouseArea { anchors.fill: parent; onClicked: root.sendCmd("next") }
                }
            }
        }
    }

    // 5. Music Player (2x2)
    Item {
        visible: root.variant === "m3_music_player"
        anchors.fill: parent
        Rectangle {
            anchors.fill: parent; radius: 28; color: root.bgCard
            Column {
                anchors.fill: parent; anchors.margins: 12; spacing: 8
                Rectangle {
                    width: parent.width; height: 62; radius: 31; color: root.pillBg
                    CoverArt { anchors.right: parent.right; anchors.rightMargin: 6; anchors.verticalCenter: parent.verticalCenter; width: 50; height: 50; cornerRadius: 25 }
                    Text {
                        anchors.left: parent.left; anchors.leftMargin: 14; anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 74; elide: Text.ElideRight
                        text: root.playing ? root.trackTitle : root.trackSub
                        color: root.fgPrimary; font.pixelSize: 12; font.weight: Font.Medium
                    }
                }
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter; spacing: 12
                    Rectangle {
                        width: 30; height: 30; radius: 15; color: root.btnBg
                        MusicIcon { anchors.centerIn: parent; width: 14; height: 14; kind: "prev" }
                        MouseArea { anchors.fill: parent; onClicked: root.sendCmd("previous") }
                    }
                    ScallopBadge {
                        width: 36; height: 36; lobes: 10; amp: 0.07; fillCol: root.btnBg
                        MusicIcon { anchors.centerIn: parent; width: 16; height: 16; kind: root.playing ? "pause" : "play" }
                        MouseArea { anchors.fill: parent; onClicked: root.sendCmd("play-pause") }
                    }
                    Rectangle {
                        width: 30; height: 30; radius: 15; color: root.btnBg
                        MusicIcon { anchors.centerIn: parent; width: 14; height: 14; kind: "next" }
                        MouseArea { anchors.fill: parent; onClicked: root.sendCmd("next") }
                    }
                }
                WavyBar { width: parent.width; height: 16; prog: root.progress }
                Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: root.timeLabel; color: root.fgPrimary; font.pixelSize: 10; font.weight: Font.Medium }
            }
        }
    }

    // 6. Lyrics (2x2)
    Item {
        visible: root.variant === "m3_music_lyrics"
        anchors.fill: parent
        Rectangle {
            anchors.fill: parent; radius: 28; color: root.bgCard; clip: true
            ScallopBadge { anchors.horizontalCenter: parent.horizontalCenter; anchors.top: parent.top; anchors.topMargin: -34; width: 68; height: 68; lobes: 10; amp: 0.07; fillCol: root.pillBg }
            ScallopBadge { anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom; anchors.bottomMargin: -34; width: 68; height: 68; lobes: 10; amp: 0.07; fillCol: root.pillBg }

            Text {
                visible: !root.previewMode && root.lyricLines.length === 0
                anchors.centerIn: parent; width: parent.width - 24
                horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap
                text: "No lyrics found for\nthis track"
                color: root.fgPrimary; font.pixelSize: 13; font.bold: true
            }
            Text {
                visible: root.previewMode
                anchors.centerIn: parent; width: parent.width - 24
                horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap
                text: "Now I just can't\nget enough"
                color: root.fgPrimary; font.pixelSize: 14; font.bold: true
            }

            Item {
                id: lyr1VP
                visible: !root.previewMode && root.lyricLines.length > 0
                anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12; anchors.topMargin: 28; anchors.bottomMargin: 28; clip: true
                readonly property real lineHeight: 28
                readonly property real centerY: (height - lineHeight) * 0.5
                Repeater {
                    model: root.variant === "m3_music_lyrics" ? root.lyricLines : []
                    delegate: Item {
                        width: lyr1VP.width; height: lyr1VP.lineHeight
                        readonly property int rel: index - root.activeLyricIndex
                        readonly property int dist: Math.abs(rel)
                        readonly property bool isCur: rel === 0
                        visible: dist <= 2
                        y: lyr1VP.centerY + rel * lyr1VP.lineHeight
                        opacity: isCur ? 1.0 : (dist === 1 ? 0.32 : 0.0)
                        scale: isCur ? 1.0 : 0.88
                        Behavior on y { NumberAnimation { duration: 340; easing.type: Easing.OutQuint } }
                        Behavior on opacity { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
                        Behavior on scale { NumberAnimation { duration: 300; easing.type: Easing.OutQuint } }
                        Text {
                            anchors.centerIn: parent; width: parent.width
                            horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight
                            text: modelData.text; color: isCur ? root.fgPrimary : root.fgDim
                            font.pixelSize: 13; font.bold: isCur
                        }
                        MouseArea {
                            anchors.fill: parent; enabled: root.lyricsSynced && modelData.timeSec >= 0; cursorShape: Qt.PointingHandCursor
                            onClicked: Quickshell.execDetached(["playerctl", "position", String(Math.round(modelData.timeSec))])
                        }
                    }
                }
            }
        }
    }

    // 7. Music Oval (2x1)
    Item {
        visible: root.variant === "m3_music_oval"
        anchors.fill: parent
        Rectangle {
            anchors.fill: parent; radius: 42; color: root.bgCard
            Row {
                anchors.centerIn: parent; spacing: 18
                MusicIcon { anchors.verticalCenter: parent.verticalCenter; width: 18; height: 18; kind: "prev"; MouseArea { anchors.fill: parent; anchors.margins: -8; onClicked: root.sendCmd("previous") } }
                ScallopBadge {
                    width: 48; height: 48; lobes: 8; amp: 0.07; fillCol: root.btnBg
                    MusicIcon { anchors.centerIn: parent; width: 20; height: 20; kind: root.playing ? "pause" : "play" }
                    MouseArea { anchors.fill: parent; onClicked: root.sendCmd("play-pause") }
                }
                MusicIcon { anchors.verticalCenter: parent.verticalCenter; width: 18; height: 18; kind: "next"; MouseArea { anchors.fill: parent; anchors.margins: -8; onClicked: root.sendCmd("next") } }
            }
        }
    }

    // 8. Music Large (4x2)
    Item {
        visible: root.variant === "m3_music_large"
        anchors.fill: parent
        Rectangle {
            anchors.fill: parent; radius: 28; color: root.bgCard
            Column {
                anchors.fill: parent; anchors.margins: 14; spacing: 7
                Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: root.trackTitle; color: root.fgPrimary; font.pixelSize: 14; font.bold: true }
                Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: root.trackSub; color: root.fgDim; font.pixelSize: 11 }
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter; spacing: 14
                    ScallopBadge {
                        width: 48; height: 48; lobes: 10; amp: 0.07; fillCol: root.btnBg
                        MusicIcon { anchors.centerIn: parent; width: 18; height: 18; kind: "prev" }
                        MouseArea { anchors.fill: parent; onClicked: root.sendCmd("previous") }
                    }
                    Rectangle {
                        width: 116; height: 48; radius: 24; color: root.btnBg
                        MusicIcon { anchors.centerIn: parent; width: 22; height: 22; kind: root.playing ? "pause" : "play" }
                        MouseArea { anchors.fill: parent; onClicked: root.sendCmd("play-pause") }
                    }
                    ScallopBadge {
                        width: 48; height: 48; lobes: 10; amp: 0.07; fillCol: root.btnBg
                        MusicIcon { anchors.centerIn: parent; width: 18; height: 18; kind: "next" }
                        MouseArea { anchors.fill: parent; onClicked: root.sendCmd("next") }
                    }
                }
                Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: root.timeLabel; color: root.fgPrimary; font.pixelSize: 11; font.weight: Font.Medium }
                WavyBar { width: 220; height: 16; anchors.horizontalCenter: parent.horizontalCenter; prog: root.progress }
            }
        }
    }

    // 9. Music Bar (4x2)
    Item {
        visible: root.variant === "m3_music_bar"
        anchors.fill: parent
        Rectangle {
            anchors.centerIn: parent; width: 356; height: 84; radius: 42; color: root.bgCard
            RowLayout {
                anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12; spacing: 12
                Rectangle {
                    Layout.preferredWidth: 58; Layout.preferredHeight: 58; radius: 29; color: root.pillBg
                    CoverArt { anchors.fill: parent; cornerRadius: 29 }
                }
                Column {
                    Layout.fillWidth: true; spacing: 2
                    Text { width: parent.width; elide: Text.ElideRight; text: root.trackTitle; color: root.fgPrimary; font.pixelSize: 14; font.bold: true }
                    Text { width: parent.width; elide: Text.ElideRight; text: root.trackSub; color: root.fgDim; font.pixelSize: 12 }
                }
                Rectangle {
                    Layout.preferredWidth: 124; Layout.preferredHeight: 46; radius: 23; color: root.btnBg
                    Row {
                        anchors.centerIn: parent; spacing: 10
                        MusicIcon { anchors.verticalCenter: parent.verticalCenter; width: 15; height: 15; kind: "prev"; MouseArea { anchors.fill: parent; anchors.margins: -6; onClicked: root.sendCmd("previous") } }
                        ScallopBadge {
                            width: 48; height: 48; lobes: 10; amp: 0.07; fillCol: root.btnDarkBg
                            MusicIcon { anchors.centerIn: parent; width: 20; height: 20; kind: root.playing ? "pause" : "play"; iconCol: "#ffffff" }
                            MouseArea { anchors.fill: parent; onClicked: root.sendCmd("play-pause") }
                        }
                        MusicIcon { anchors.verticalCenter: parent.verticalCenter; width: 15; height: 15; kind: "next"; MouseArea { anchors.fill: parent; anchors.margins: -6; onClicked: root.sendCmd("next") } }
                    }
                }
            }
        }
    }

    // 10. Lyrics 2 (4x2)
    Item {
        visible: root.variant === "m3_music_lyrics_2"
        anchors.fill: parent
        Rectangle {
            anchors.fill: parent; radius: 28; color: root.bgCard; clip: true
            ScallopBadge { anchors.left: parent.left; anchors.leftMargin: 36; anchors.top: parent.top; anchors.topMargin: -40; width: 76; height: 76; lobes: 10; amp: 0.07; fillCol: root.pillBg }
            ScallopBadge { anchors.right: parent.right; anchors.rightMargin: 36; anchors.bottom: parent.bottom; anchors.bottomMargin: -40; width: 76; height: 76; lobes: 10; amp: 0.07; fillCol: root.pillBg }

            Text {
                visible: !root.previewMode && root.lyricLines.length === 0
                anchors.centerIn: parent; width: parent.width - 36
                horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap
                text: "No lyrics found for\nthis track"
                color: root.fgPrimary; font.pixelSize: 14; font.bold: true
            }
            Column {
                visible: root.previewMode
                anchors.centerIn: parent; width: parent.width - 36; spacing: 6
                Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: "Poured on a symphony"; color: root.fgDim; font.pixelSize: 12 }
                Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: "Now I just can't get enough"; color: root.fgPrimary; font.pixelSize: 15; font.bold: true }
                Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: "Put your wings on me, wings on me"; color: root.fgDim; font.pixelSize: 12 }
            }

            Item {
                id: lyr2VP
                visible: !root.previewMode && root.lyricLines.length > 0
                anchors.fill: parent; anchors.leftMargin: 20; anchors.rightMargin: 20; anchors.topMargin: 22; anchors.bottomMargin: 22; clip: true
                readonly property real lineHeight: 32
                readonly property real centerY: (height - lineHeight) * 0.5
                Repeater {
                    model: root.variant === "m3_music_lyrics_2" ? root.lyricLines : []
                    delegate: Item {
                        width: lyr2VP.width; height: lyr2VP.lineHeight
                        readonly property int rel: index - root.activeLyricIndex
                        readonly property int dist: Math.abs(rel)
                        readonly property bool isCur: rel === 0
                        visible: dist <= 2
                        y: lyr2VP.centerY + rel * lyr2VP.lineHeight
                        opacity: isCur ? 1.0 : (dist === 1 ? 0.36 : 0.0)
                        scale: isCur ? 1.0 : 0.88
                        Behavior on y { NumberAnimation { duration: 340; easing.type: Easing.OutQuint } }
                        Behavior on opacity { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
                        Behavior on scale { NumberAnimation { duration: 300; easing.type: Easing.OutQuint } }
                        Text {
                            anchors.centerIn: parent; width: parent.width
                            horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
                            text: modelData.text; color: isCur ? root.fgPrimary : root.fgDim
                            font.pixelSize: isCur ? 15 : 13; font.bold: isCur
                        }
                        MouseArea {
                            anchors.fill: parent; enabled: root.lyricsSynced && modelData.timeSec >= 0; cursorShape: Qt.PointingHandCursor
                            onClicked: Quickshell.execDetached(["playerctl", "position", String(Math.round(modelData.timeSec))])
                        }
                    }
                }
            }
        }
    }
}
