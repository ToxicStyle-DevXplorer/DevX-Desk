pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import "../../../theme"

Item {
    id: root
    property string variant: "music_player"
    property string styleMode: "auto"
    property real surfaceOpacity: 1.0
    property bool previewMode: false

    readonly property bool is4x2: variant === "music_large_2" || variant === "music_bar_2" || variant === "music_large" || variant === "music_bar"
    implicitWidth: is4x2 ? 372 : 180
    implicitHeight: 180
    width: implicitWidth
    height: implicitHeight

    function isBright(c) { return (0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b) > 0.56 }
    readonly property color sysCard: Qt.rgba(Theme.uiCard.r, Theme.uiCard.g, Theme.uiCard.b, 1.0)
    readonly property color sysText: Qt.rgba(Theme.uiText.r, Theme.uiText.g, Theme.uiText.b, 1.0)
    readonly property color _sysAccRaw: Qt.rgba(Theme.uiAccent.r, Theme.uiAccent.g, Theme.uiAccent.b, 1.0)
    readonly property bool useDark: styleMode === "dark" || (styleMode === "auto" && !isBright(sysCard))
    readonly property color sysAcc: (!useDark && _sysAccRaw.hslLightness > 0.48)
        ? Qt.hsla(_sysAccRaw.hslHue, Math.min(1, _sysAccRaw.hslSaturation * 1.08), 0.40, 1.0)
        : _sysAccRaw
    readonly property color _bgCardRaw: styleMode === "auto" ? sysCard : (useDark ? "#1c1f26" : "#ffffff")
    readonly property color bgCard: root.surfaceOpacity <= 0.01 ? "transparent" : Qt.rgba(_bgCardRaw.r, _bgCardRaw.g, _bgCardRaw.b, root.surfaceOpacity)
    readonly property color fgPrimary: styleMode === "auto" ? sysText : (useDark ? "#f4f6fa" : "#15171c")
    readonly property color tileBg: styleMode === "auto" ? Qt.rgba(fgPrimary.r, fgPrimary.g, fgPrimary.b, 0.11) : (useDark ? "#2a2f3a" : "#eceef2")
    readonly property color accentBlue: styleMode === "auto" ? sysAcc : "#2563eb"
    readonly property color accentPink: styleMode === "auto" ? Qt.darker(sysAcc, 1.15) : "#ec4899"
    readonly property color onAcc: isBright(accentBlue) ? "#111318" : "#ffffff"

    readonly property string helperPath: Quickshell.env("HOME") + "/.config/quickshell/scripts/widgets_helper"

    property bool isPlaying: false
    property string trackTitle: "No Music Playing"
    property string trackArtist: "Tap to play"
    property string artUrl: ""

    component MediaIcon: Canvas {
        property string iconType: "play"
        property color iconColor: root.onAcc
        property real iconSize: 18
        width: iconSize
        height: iconSize
        renderStrategy: Canvas.Cooperative
        onIconTypeChanged: requestPaint()
        onIconColorChanged: requestPaint()
        onIconSizeChanged: requestPaint()
        onPaint: {
            var ctx = getContext("2d")
            ctx.clearRect(0, 0, width, height)
            ctx.fillStyle = iconColor
            ctx.strokeStyle = iconColor
            var w = width, h = height, cx = w * 0.5, cy = h * 0.5

            if (iconType === "play") {
                var pw = w * 0.62, ph = h * 0.72
                var x0 = cx - pw * 0.38, x1 = cx + pw * 0.62
                var y0 = cy - ph * 0.5, y1 = cy + ph * 0.5
                ctx.lineJoin = "round"
                ctx.lineWidth = Math.max(1.5, w * 0.08)
                ctx.beginPath()
                ctx.moveTo(x0, y0)
                ctx.lineTo(x1, cy)
                ctx.lineTo(x0, y1)
                ctx.closePath()
                ctx.fill()
                ctx.stroke()
            } else if (iconType === "pause") {
                var bw = Math.max(2.5, w * 0.22)
                var bh = h * 0.66
                var gap = w * 0.18
                var rx = Math.min(2.0, bw * 0.35)
                ctx.beginPath(); ctx.roundedRect(cx - gap * 0.5 - bw, cy - bh * 0.5, bw, bh, rx, rx); ctx.fill()
                ctx.beginPath(); ctx.roundedRect(cx + gap * 0.5, cy - bh * 0.5, bw, bh, rx, rx); ctx.fill()
            } else if (iconType === "next") {
                var tw = w * 0.32, th = h * 0.54
                var barW = Math.max(2.0, w * 0.11)
                var leftX = cx - tw - barW * 0.2
                ctx.beginPath()
                ctx.moveTo(leftX, cy - th * 0.5); ctx.lineTo(leftX + tw, cy); ctx.lineTo(leftX, cy + th * 0.5)
                ctx.closePath(); ctx.fill()
                ctx.beginPath()
                ctx.moveTo(leftX + tw * 0.85, cy - th * 0.5); ctx.lineTo(leftX + tw * 1.85, cy); ctx.lineTo(leftX + tw * 0.85, cy + th * 0.5)
                ctx.closePath(); ctx.fill()
                ctx.beginPath(); ctx.roundedRect(cx + tw * 0.9, cy - th * 0.5, barW, th, 1, 1); ctx.fill()
            } else if (iconType === "prev") {
                var twp = w * 0.32, thp = h * 0.54
                var barWp = Math.max(2.0, w * 0.11)
                var rightX = cx + twp + barWp * 0.2
                ctx.beginPath(); ctx.roundedRect(cx - twp * 0.9 - barWp, cy - thp * 0.5, barWp, thp, 1, 1); ctx.fill()
                ctx.beginPath()
                ctx.moveTo(rightX, cy - thp * 0.5); ctx.lineTo(rightX - twp, cy); ctx.lineTo(rightX, cy + thp * 0.5)
                ctx.closePath(); ctx.fill()
                ctx.beginPath()
                ctx.moveTo(rightX - twp * 0.85, cy - thp * 0.5); ctx.lineTo(rightX - twp * 1.85, cy); ctx.lineTo(rightX - twp * 0.85, cy + thp * 0.5)
                ctx.closePath(); ctx.fill()
            } else if (iconType === "note") {
                var r = w * 0.13
                var lx = cx - w * 0.20, ly = cy + h * 0.24
                var rxp = cx + w * 0.22, ryp = cy + h * 0.16
                ctx.beginPath(); ctx.arc(lx, ly, r, 0, Math.PI * 2); ctx.fill()
                ctx.beginPath(); ctx.arc(rxp, ryp, r, 0, Math.PI * 2); ctx.fill()
                var sw = Math.max(2.0, w * 0.09)
                ctx.lineWidth = sw
                ctx.lineCap = "round"
                ctx.beginPath()
                ctx.moveTo(lx + r * 0.72, ly)
                ctx.lineTo(lx + r * 0.72, cy - h * 0.28)
                ctx.lineTo(rxp + r * 0.72, cy - h * 0.36)
                ctx.lineTo(rxp + r * 0.72, ryp)
                ctx.stroke()
            } else if (iconType === "plus") {
                var lw = Math.max(2.0, w * 0.13), len = w * 0.58
                ctx.beginPath(); ctx.roundedRect(cx - len * 0.5, cy - lw * 0.5, len, lw, 1, 1); ctx.fill()
                ctx.beginPath(); ctx.roundedRect(cx - lw * 0.5, cy - len * 0.5, lw, len, 1, 1); ctx.fill()
            } else if (iconType === "minus") {
                var lwm = Math.max(2.0, w * 0.13), lenm = w * 0.58
                ctx.beginPath(); ctx.roundedRect(cx - lenm * 0.5, cy - lwm * 0.5, lenm, lwm, 1, 1); ctx.fill()
            }
        }
    }

    component RoundedArt: Item {
        id: ra
        property string artUrl: ""
        property real artRadius: 16
        property color fallbackColor: "#2563eb"
        property color noteColor: "#ffffff"
        property real noteSize: 36
        readonly property bool ready: artUrl !== "" && artImg.status === Image.Ready

        Rectangle {
            anchors.fill: parent
            radius: ra.artRadius
            color: ra.fallbackColor
            MediaIcon {
                anchors.centerIn: parent
                iconType: "note"
                iconColor: ra.noteColor
                iconSize: ra.noteSize
                visible: !ra.ready
            }
        }

        Image {
            id: artImg
            anchors.fill: parent
            source: ra.artUrl
            fillMode: Image.PreserveAspectCrop
            sourceSize: Qt.size(200, 200)
            cache: true
            asynchronous: true
            visible: false
            layer.enabled: ra.ready
            layer.smooth: true
        }

        Rectangle {
            id: artMask
            anchors.fill: parent
            radius: ra.artRadius
            visible: false
            layer.enabled: ra.ready
        }

        MultiEffect {
            anchors.fill: parent
            source: artImg.layer.enabled ? artImg : null
            maskEnabled: artMask.layer.enabled
            maskSource: artMask.layer.enabled ? artMask : null
            visible: ra.ready
        }
    }

    Process {
        id: metaProc
        command: [root.helperPath, "--music"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var o = JSON.parse((this.text || "").trim())
                    if (o.active) {
                        root.isPlaying = !!o.playing
                        root.trackTitle = (o.title && o.title.length > 0) ? o.title : "Playing"
                        root.trackArtist = o.artist || ""
                        root.artUrl = o.artUrl || ""
                    } else {
                        root.isPlaying = false
                        root.trackTitle = "No Music Playing"
                        root.trackArtist = "Tap to play"
                        root.artUrl = ""
                    }
                } catch (e) {}
            }
        }
    }

    function runArgs(argv) {
        if (previewMode) {
            if (argv.length >= 2 && argv[1] === "play-pause") isPlaying = !isPlaying
            return
        }
        Quickshell.execDetached(argv)
        refreshTimer.restart()
    }

    Timer {
        id: refreshTimer
        interval: 2000; running: !root.previewMode; repeat: true; triggeredOnStart: true
        onTriggered: if (!metaProc.running) metaProc.running = true
    }

    Loader {
        anchors.fill: parent
        sourceComponent: {
            switch (root.variant) {
            case "music_player": return compPlayer
            case "music_compact": return compCompact
            case "music_simple": return compSimple
            case "music_disk": return compDisk
            case "music_large_2": return compLarge2
            case "music_bar_2": return compBar2
            case "music_large": return compLarge
            case "music_bar": return compBar
            default: return compPlayer
            }
        }
    }

    // 1. MUSIC PLAYER (2x2: 180x180)
    Component {
        id: compPlayer
        Rectangle {
            radius: 26; color: root.bgCard
            border.color: Qt.rgba(root.fgPrimary.r, root.fgPrimary.g, root.fgPrimary.b, 0.08); border.width: 1
            RoundedArt {
                x: 12; y: 12; width: 108; height: 108; artRadius: 16
                artUrl: root.artUrl; fallbackColor: root.accentBlue; noteColor: "#ffffff"; noteSize: 38
            }
            Rectangle {
                x: 128; y: 12; width: 40; height: 108; radius: 14
                gradient: Gradient {
                    GradientStop { position: 0.0; color: root.tileBg }
                    GradientStop { position: 0.55; color: Qt.lighter(root.accentBlue, 1.25) }
                    GradientStop { position: 1.0; color: root.tileBg }
                }
                MediaIcon { anchors.top: parent.top; anchors.topMargin: 10; anchors.horizontalCenter: parent.horizontalCenter; iconType: "plus"; iconColor: root.fgPrimary; iconSize: 13 }
                MediaIcon { anchors.bottom: parent.bottom; anchors.bottomMargin: 10; anchors.horizontalCenter: parent.horizontalCenter; iconType: "minus"; iconColor: root.fgPrimary; iconSize: 13 }
                MouseArea {
                    anchors.fill: parent
                    onClicked: (mouse) => root.runArgs(["wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", mouse.y < height / 2 ? "5%+" : "5%-"])
                }
            }
            Rectangle {
                x: 12; y: 128; width: 47; height: 40; radius: 12; color: root.tileBg
                MediaIcon { anchors.centerIn: parent; iconType: "prev"; iconColor: root.fgPrimary; iconSize: 15 }
                MouseArea { anchors.fill: parent; onClicked: root.runArgs(["playerctl", "previous"]) }
            }
            Rectangle {
                x: 66; y: 128; width: 48; height: 40; radius: 12; color: root.tileBg
                MediaIcon { anchors.centerIn: parent; iconType: "next"; iconColor: root.fgPrimary; iconSize: 15 }
                MouseArea { anchors.fill: parent; onClicked: root.runArgs(["playerctl", "next"]) }
            }
            Rectangle {
                x: 121; y: 128; width: 47; height: 40; radius: 12; color: root.accentBlue
                MediaIcon { anchors.centerIn: parent; iconType: root.isPlaying ? "pause" : "play"; iconColor: root.onAcc; iconSize: 15 }
                MouseArea { anchors.fill: parent; onClicked: root.runArgs(["playerctl", "play-pause"]) }
            }
        }
    }

    // 2. MUSIC COMPACT (2x2: 180x180)
    Component {
        id: compCompact
        Rectangle {
            radius: 26; color: root.bgCard
            border.color: Qt.rgba(root.fgPrimary.r, root.fgPrimary.g, root.fgPrimary.b, 0.08); border.width: 1
            RoundedArt {
                x: 12; y: 12; width: 156; height: 108; artRadius: 16
                artUrl: root.artUrl; fallbackColor: root.accentPink; noteColor: "#ffffff"; noteSize: 42
            }
            Rectangle {
                x: 12; y: 128; width: 47; height: 40; radius: 12; color: root.tileBg
                MediaIcon { anchors.centerIn: parent; iconType: "prev"; iconColor: root.fgPrimary; iconSize: 15 }
                MouseArea { anchors.fill: parent; onClicked: root.runArgs(["playerctl", "previous"]) }
            }
            Rectangle {
                x: 66; y: 128; width: 48; height: 40; radius: 12; color: root.accentPink
                MediaIcon { anchors.centerIn: parent; iconType: root.isPlaying ? "pause" : "play"; iconColor: root.onAcc; iconSize: 15 }
                MouseArea { anchors.fill: parent; onClicked: root.runArgs(["playerctl", "play-pause"]) }
            }
            Rectangle {
                x: 121; y: 128; width: 47; height: 40; radius: 12; color: root.tileBg
                MediaIcon { anchors.centerIn: parent; iconType: "next"; iconColor: root.fgPrimary; iconSize: 15 }
                MouseArea { anchors.fill: parent; onClicked: root.runArgs(["playerctl", "next"]) }
            }
        }
    }

    // 3. MUSIC SIMPLE (2x2: 180x180)
    Component {
        id: compSimple
        Item {
            Rectangle {
                x: 0; y: 0; width: 86; height: 86; radius: 22; color: root.bgCard
                MediaIcon { anchors.centerIn: parent; iconType: "note"; iconColor: root.fgPrimary; iconSize: 28 }
            }
            Rectangle {
                x: 94; y: 0; width: 86; height: 86; radius: 22; color: root.accentPink
                MediaIcon { anchors.centerIn: parent; iconType: root.isPlaying ? "pause" : "play"; iconColor: root.onAcc; iconSize: 24 }
                MouseArea { anchors.fill: parent; onClicked: root.runArgs(["playerctl", "play-pause"]) }
            }
            Rectangle {
                x: 0; y: 94; width: 86; height: 86; radius: 22; color: root.bgCard
                MediaIcon { anchors.centerIn: parent; iconType: "prev"; iconColor: root.fgPrimary; iconSize: 22 }
                MouseArea { anchors.fill: parent; onClicked: root.runArgs(["playerctl", "previous"]) }
            }
            Rectangle {
                x: 94; y: 94; width: 86; height: 86; radius: 22; color: root.bgCard
                MediaIcon { anchors.centerIn: parent; iconType: "next"; iconColor: root.fgPrimary; iconSize: 22 }
                MouseArea { anchors.fill: parent; onClicked: root.runArgs(["playerctl", "next"]) }
            }
        }
    }

    // 4. MUSIC DISK (2x2: 180x180)
    Component {
        id: compDisk
        Rectangle {
            radius: 30; color: root.accentBlue
            Rectangle {
                anchors.centerIn: parent; width: 136; height: 136; radius: 68; color: "#ffffff"
                MediaIcon { anchors.top: parent.top; anchors.topMargin: 13; anchors.horizontalCenter: parent.horizontalCenter; iconType: "minus"; iconColor: "#111318"; iconSize: 13 }
                MediaIcon { anchors.bottom: parent.bottom; anchors.bottomMargin: 13; anchors.horizontalCenter: parent.horizontalCenter; iconType: "plus"; iconColor: "#111318"; iconSize: 13 }
                MediaIcon { anchors.left: parent.left; anchors.leftMargin: 12; anchors.verticalCenter: parent.verticalCenter; iconType: "prev"; iconColor: "#111318"; iconSize: 15 }
                MediaIcon { anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; iconType: "next"; iconColor: "#111318"; iconSize: 15 }
                MouseArea {
                    anchors.fill: parent
                    onClicked: (mouse) => {
                        var dx = mouse.x - width / 2, dy = mouse.y - height / 2
                        if (Math.abs(dx) > Math.abs(dy)) root.runArgs(["playerctl", dx < 0 ? "previous" : "next"])
                        else root.runArgs(["wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", dy < 0 ? "5%-" : "5%+"])
                    }
                }
                Rectangle {
                    anchors.centerIn: parent; width: 58; height: 58; radius: 29; color: root.accentBlue
                    MediaIcon { anchors.centerIn: parent; iconType: root.isPlaying ? "pause" : "play"; iconColor: root.onAcc; iconSize: 20 }
                    MouseArea { anchors.fill: parent; onClicked: root.runArgs(["playerctl", "play-pause"]) }
                }
            }
        }
    }

    // 5. MUSIC LARGE 2 (4x2: 372x180)
    Component {
        id: compLarge2
        Item {
            Item {
                anchors.centerIn: parent; width: 268; height: 168
                Rectangle {
                    x: 0; y: 0; width: 88; height: 80; radius: 22; color: root.bgCard
                    MediaIcon { anchors.centerIn: parent; iconType: "note"; iconColor: root.fgPrimary; iconSize: 26 }
                }
                Rectangle {
                    x: 96; y: 0; width: 88; height: 80; radius: 22; color: root.bgCard
                    MediaIcon { anchors.centerIn: parent; iconType: "prev"; iconColor: root.fgPrimary; iconSize: 20 }
                    MouseArea { anchors.fill: parent; onClicked: root.runArgs(["playerctl", "previous"]) }
                }
                Rectangle {
                    x: 0; y: 88; width: 88; height: 80; radius: 22; color: root.accentBlue
                    MediaIcon { anchors.centerIn: parent; iconType: root.isPlaying ? "pause" : "play"; iconColor: root.onAcc; iconSize: 22 }
                    MouseArea { anchors.fill: parent; onClicked: root.runArgs(["playerctl", "play-pause"]) }
                }
                Rectangle {
                    x: 96; y: 88; width: 88; height: 80; radius: 22; color: root.bgCard
                    MediaIcon { anchors.centerIn: parent; iconType: "next"; iconColor: root.fgPrimary; iconSize: 20 }
                    MouseArea { anchors.fill: parent; onClicked: root.runArgs(["playerctl", "next"]) }
                }
                Rectangle {
                    x: 192; y: 0; width: 76; height: 168; radius: 24
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: root.bgCard }
                        GradientStop { position: 0.55; color: Qt.lighter(root.accentBlue, 1.25) }
                        GradientStop { position: 1.0; color: root.bgCard }
                    }
                    MediaIcon { anchors.top: parent.top; anchors.topMargin: 16; anchors.horizontalCenter: parent.horizontalCenter; iconType: "plus"; iconColor: root.fgPrimary; iconSize: 16 }
                    MediaIcon { anchors.bottom: parent.bottom; anchors.bottomMargin: 16; anchors.horizontalCenter: parent.horizontalCenter; iconType: "minus"; iconColor: root.fgPrimary; iconSize: 16 }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: (mouse) => root.runArgs(["wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", mouse.y < height / 2 ? "5%+" : "5%-"])
                    }
                }
            }
        }
    }

    // 6. MUSIC BAR 2 (4x2: 372x180)
    Component {
        id: compBar2
        Item {
            Item {
                anchors.centerIn: parent; width: 348; height: 86
                Rectangle {
                    x: 0; y: 0; width: 82; height: 86; radius: 22; color: root.accentBlue
                    MediaIcon { anchors.centerIn: parent; iconType: "note"; iconColor: root.onAcc; iconSize: 26 }
                }
                Rectangle {
                    x: 90; y: 0; width: 168; height: 86; radius: 22; color: root.bgCard
                    Item {
                        x: 0; y: 0; width: 83; height: 86
                        MediaIcon { anchors.centerIn: parent; iconType: "prev"; iconColor: root.fgPrimary; iconSize: 20 }
                        MouseArea { anchors.fill: parent; onClicked: root.runArgs(["playerctl", "previous"]) }
                    }
                    Rectangle { x: 83; y: 22; width: 2; height: 42; radius: 1; color: root.tileBg }
                    Item {
                        x: 85; y: 0; width: 83; height: 86
                        MediaIcon { anchors.centerIn: parent; iconType: "next"; iconColor: root.fgPrimary; iconSize: 20 }
                        MouseArea { anchors.fill: parent; onClicked: root.runArgs(["playerctl", "next"]) }
                    }
                }
                Rectangle {
                    x: 266; y: 0; width: 82; height: 86; radius: 22; color: root.accentBlue
                    MediaIcon { anchors.centerIn: parent; iconType: root.isPlaying ? "pause" : "play"; iconColor: root.onAcc; iconSize: 22 }
                    MouseArea { anchors.fill: parent; onClicked: root.runArgs(["playerctl", "play-pause"]) }
                }
            }
        }
    }

    // 7. MUSIC LARGE (4x2: 372x180)
    Component {
        id: compLarge
        Rectangle {
            radius: 28; color: root.bgCard
            border.color: Qt.rgba(root.fgPrimary.r, root.fgPrimary.g, root.fgPrimary.b, 0.08); border.width: 1
            RoundedArt {
                x: 12; y: 12; width: 156; height: 156; artRadius: 20
                artUrl: root.artUrl; fallbackColor: root.accentPink; noteColor: "#ffffff"; noteSize: 52
            }
            Rectangle {
                x: 178; y: 12; width: 182; height: 78; radius: 18; color: root.accentPink
                MediaIcon { anchors.centerIn: parent; iconType: root.isPlaying ? "pause" : "play"; iconColor: root.onAcc; iconSize: 24 }
                MouseArea { anchors.fill: parent; onClicked: root.runArgs(["playerctl", "play-pause"]) }
            }
            Rectangle {
                x: 178; y: 98; width: 87; height: 70; radius: 16; color: root.tileBg
                MediaIcon { anchors.centerIn: parent; iconType: "prev"; iconColor: root.fgPrimary; iconSize: 18 }
                MouseArea { anchors.fill: parent; onClicked: root.runArgs(["playerctl", "previous"]) }
            }
            Rectangle {
                x: 273; y: 98; width: 87; height: 70; radius: 16; color: root.tileBg
                MediaIcon { anchors.centerIn: parent; iconType: "next"; iconColor: root.fgPrimary; iconSize: 18 }
                MouseArea { anchors.fill: parent; onClicked: root.runArgs(["playerctl", "next"]) }
            }
        }
    }

    // 8. MUSIC BAR (4x2: 372x180)
    Component {
        id: compBar
        Item {
            Rectangle {
                anchors.centerIn: parent; width: 356; height: 84; radius: 22; color: root.bgCard
                border.color: Qt.rgba(root.fgPrimary.r, root.fgPrimary.g, root.fgPrimary.b, 0.08); border.width: 1
                RoundedArt {
                    x: 12; y: 12; width: 60; height: 60; artRadius: 14
                    artUrl: root.artUrl; fallbackColor: root.tileBg; noteColor: root.fgPrimary; noteSize: 22
                }
                Column {
                    x: 84; anchors.verticalCenter: parent.verticalCenter; width: 142; spacing: 2
                    Text { width: parent.width; textFormat: Text.PlainText; text: root.trackTitle; color: root.fgPrimary; font.pixelSize: 13; font.weight: Font.Bold; elide: Text.ElideRight }
                    Text { width: parent.width; textFormat: Text.PlainText; text: root.trackArtist !== "" ? root.trackArtist : "Tap to play"; color: Qt.rgba(root.fgPrimary.r, root.fgPrimary.g, root.fgPrimary.b, 0.65); font.pixelSize: 11; elide: Text.ElideRight }
                }
                Rectangle {
                    x: 236; y: 16; width: 52; height: 52; radius: 14; color: root.accentPink
                    MediaIcon { anchors.centerIn: parent; iconType: root.isPlaying ? "pause" : "play"; iconColor: root.onAcc; iconSize: 18 }
                    MouseArea { anchors.fill: parent; onClicked: root.runArgs(["playerctl", "play-pause"]) }
                }
                Rectangle {
                    x: 294; y: 16; width: 50; height: 52; radius: 14; color: root.tileBg
                    MediaIcon { anchors.centerIn: parent; iconType: "next"; iconColor: root.fgPrimary; iconSize: 17 }
                    MouseArea { anchors.fill: parent; onClicked: root.runArgs(["playerctl", "next"]) }
                }
            }
        }
    }
}
