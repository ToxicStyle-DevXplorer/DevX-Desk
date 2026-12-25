pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import "../../../theme"

Item {
    id: root
    property string variant: "gh_overview"
    property string styleMode: "auto"
    property real surfaceOpacity: 1.0
    property bool previewMode: false
    property string usernameOverride: ""

    implicitWidth: 372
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
    readonly property color fgMuted: Qt.rgba(fgPrimary.r, fgPrimary.g, fgPrimary.b, 0.58)
    readonly property color acc: styleMode === "auto" ? sysAcc : "#10b981"
    readonly property color cellEmpty: styleMode === "auto" ? Qt.rgba(fgPrimary.r, fgPrimary.g, fgPrimary.b, 0.09) : (useDark ? "#2a2f3a" : "#ebedf0")

    readonly property string helperPath: Quickshell.env("HOME") + "/.config/quickshell/scripts/widgets_helper"

    property string ghUser: "devx"
    property int totalContribs: 202
    property int yearContribs: 173
    property int curStreak: 12
    property int maxStreak: 12
    property int starsCount: 1
    property int forksCount: 0
    property int reposCount: 6
    property var langs: [{ name: "QML", pct: 52 }, { name: "CSS", pct: 48 }]
    property var pinnedRepos: [
        { name: "DevX-Desk", lang: "QML", stars: 1 },
        { name: "hypr-config", lang: "Lua", stars: 0 },
        { name: "quickshell-ui", lang: "QML", stars: 0 },
        { name: "dotfiles", lang: "Shell", stars: 0 }
    ]
    property var heatCells: []
    readonly property var monthLabels: {
        var names = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
        var cur = (new Date()).getMonth()
        var arr = []
        for (var i = 5; i >= 0; i--) arr.push(names[(cur - i + 12) % 12])
        return arr
    }

    function refresh() {
        if (ghProc.running) return
        ghProc.command = usernameOverride !== "" ? [helperPath, "--github", usernameOverride] : [helperPath, "--github"]
        ghProc.running = true
    }

    onUsernameOverrideChanged: if (!previewMode && usernameOverride !== "") refresh()

    Process {
        id: ghProc
        command: [root.helperPath, "--github"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var o = JSON.parse((this.text || "").trim())
                    if (o.user) {
                        root.ghUser = o.user
                        root.totalContribs = o.total || 0
                        root.yearContribs = o.year || 0
                        root.curStreak = o.curStreak || 0
                        root.maxStreak = o.maxStreak || 0
                        root.starsCount = o.stars || 0
                        root.forksCount = o.forks || 0
                        root.reposCount = o.repos || 0
                        if (o.langs && o.langs.length > 0) root.langs = o.langs
                        if (o.pinned && o.pinned.length > 0) root.pinnedRepos = o.pinned
                        if (o.cells && o.cells.length > 0) root.heatCells = o.cells
                    }
                } catch (e) {}
            }
        }
    }

    Timer {
        interval: 900000
        running: !root.previewMode
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }

    Loader {
        anchors.fill: parent
        sourceComponent: {
            switch (root.variant) {
            case "gh_overview": return compOverview
            case "gh_heatmap": return compHeatmap
            case "gh_streak": return compStreak
            case "gh_pinned": return compPinned
            default: return compOverview
            }
        }
    }

    // 1. GITHUB OVERVIEW (Donut + Radar + Stats)
    Component {
        id: compOverview
        Rectangle {
            radius: 26; color: root.bgCard
            border.color: Qt.rgba(root.fgPrimary.r, root.fgPrimary.g, root.fgPrimary.b, 0.08); border.width: 1

            Text { x: 16; y: 12; textFormat: Text.PlainText; text: "@" + root.ghUser; color: root.fgMuted; font.pixelSize: 10; font.bold: true }

            Canvas {
                x: 16; y: 36; width: 84; height: 84
                renderStrategy: Canvas.Cooperative
                property color c1: root.acc
                property color c2: Qt.rgba(root.fgPrimary.r, root.fgPrimary.g, root.fgPrimary.b, 0.28)
                property var langsRef: root.langs
                onC1Changed: requestPaint()
                onLangsRefChanged: requestPaint()
                onPaint: {
                    var ctx = getContext("2d"); ctx.clearRect(0, 0, width, height)
                    var cx = 42, cy = 42, r = 30, p1 = langsRef.length > 0 ? langsRef[0].pct / 100.0 : 0.5
                    ctx.lineWidth = 14
                    ctx.strokeStyle = c2
                    ctx.beginPath(); ctx.arc(cx, cy, r, 0, Math.PI * 2); ctx.stroke()
                    ctx.strokeStyle = c1
                    ctx.beginPath(); ctx.arc(cx, cy, r, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * p1); ctx.stroke()
                }
            }
            Column {
                x: 110; y: 58; spacing: 6
                Repeater {
                    model: root.langs
                    delegate: Row {
                        required property var modelData
                        required property int index
                        spacing: 6
                        Rectangle { y: 3; width: 9; height: 9; radius: 2; color: parent.index === 0 ? root.acc : root.fgMuted }
                        Text { textFormat: Text.PlainText; text: parent.modelData.name + " " + parent.modelData.pct + "%"; color: root.fgPrimary; font.pixelSize: 11; font.bold: true }
                    }
                }
            }

            Canvas {
                x: 236; y: 20; width: 120; height: 120
                renderStrategy: Canvas.Cooperative
                property color ac: root.acc
                property color fc: root.fgMuted
                property int reposRef: root.reposCount
                onAcChanged: requestPaint()
                onReposRefChanged: requestPaint()
                onPaint: {
                    var ctx = getContext("2d"); ctx.clearRect(0, 0, width, height)
                    var cx = 60, cy = 62, R = 42
                    ctx.strokeStyle = Qt.rgba(fc.r, fc.g, fc.b, 0.25); ctx.lineWidth = 1
                    for (var ring = 1; ring <= 3; ring++) {
                        var rr = R * ring / 3.0
                        ctx.beginPath()
                        for (var i = 0; i < 5; i++) {
                            var ang = -Math.PI / 2 + i * Math.PI * 2 / 5
                            var px = cx + rr * Math.cos(ang), py = cy + rr * Math.sin(ang)
                            if (i === 0) ctx.moveTo(px, py); else ctx.lineTo(px, py)
                        }
                        ctx.closePath(); ctx.stroke()
                    }
                    var vals = [0.85, 0.35, 0.45, 0.30, Math.min(1.0, 0.3 + reposRef * 0.08)]
                    ctx.fillStyle = Qt.rgba(ac.r, ac.g, ac.b, 0.38)
                    ctx.strokeStyle = ac; ctx.lineWidth = 2
                    ctx.beginPath()
                    for (var j = 0; j < 5; j++) {
                        var a2 = -Math.PI / 2 + j * Math.PI * 2 / 5
                        var vx = cx + R * vals[j] * Math.cos(a2), vy = cy + R * vals[j] * Math.sin(a2)
                        if (j === 0) ctx.moveTo(vx, vy); else ctx.lineTo(vx, vy)
                    }
                    ctx.closePath(); ctx.fill(); ctx.stroke()
                }
                Text { anchors.top: parent.top; anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: "Commit"; color: root.fgMuted; font.pixelSize: 8 }
                Text { anchors.left: parent.left; y: 38; textFormat: Text.PlainText; text: "Repo"; color: root.fgMuted; font.pixelSize: 8 }
                Text { anchors.right: parent.right; y: 38; textFormat: Text.PlainText; text: "Issue"; color: root.fgMuted; font.pixelSize: 8 }
                Text { x: 10; anchors.bottom: parent.bottom; textFormat: Text.PlainText; text: "Review"; color: root.fgMuted; font.pixelSize: 8 }
                Text { anchors.right: parent.right; anchors.rightMargin: 10; anchors.bottom: parent.bottom; textFormat: Text.PlainText; text: "PR"; color: root.fgMuted; font.pixelSize: 8 }
            }

            Row {
                x: 16; anchors.bottom: parent.bottom; anchors.bottomMargin: 14; spacing: 18
                Text { textFormat: Text.PlainText; text: root.yearContribs + " contribs"; color: root.fgPrimary; font.pixelSize: 12; font.bold: true }
                Text { textFormat: Text.PlainText; text: "★ " + root.starsCount; color: root.fgMuted; font.pixelSize: 12; font.bold: true }
                Text { textFormat: Text.PlainText; text: "⑂ " + root.forksCount; color: root.fgMuted; font.pixelSize: 12; font.bold: true }
            }
        }
    }

    // 2. GITHUB HEATMAP (Contributions Grid — single Canvas instead of 182 Rectangles)
    Component {
        id: compHeatmap
        Rectangle {
            radius: 26; color: root.bgCard
            border.color: Qt.rgba(root.fgPrimary.r, root.fgPrimary.g, root.fgPrimary.b, 0.08); border.width: 1

            Text {
                x: 18; y: 14; width: 175; elide: Text.ElideRight; textFormat: Text.PlainText
                text: root.yearContribs + " contributions"
                color: root.fgPrimary; font.pixelSize: 13; font.bold: true
            }
            Text {
                anchors.right: parent.right; anchors.rightMargin: 18; y: 15
                width: 155; horizontalAlignment: Text.AlignRight; elide: Text.ElideRight; textFormat: Text.PlainText
                text: "@" + root.ghUser; color: root.acc; font.pixelSize: 11; font.bold: true
            }

            Row {
                x: 18; y: 38; width: 336
                Repeater {
                    model: root.monthLabels
                    delegate: Text {
                        required property string modelData
                        width: 56; textFormat: Text.PlainText
                        text: modelData; color: root.fgMuted; font.pixelSize: 9; font.bold: true
                    }
                }
            }

            Canvas {
                x: 18; y: 54; width: 335; height: 88
                renderStrategy: Canvas.Cooperative
                property var cellsRef: root.heatCells
                property color accCol: root.acc
                property color emptyCol: root.cellEmpty
                onCellsRefChanged: requestPaint()
                onAccColChanged: requestPaint()
                onEmptyColChanged: requestPaint()
                onPaint: {
                    var ctx = getContext("2d"); ctx.clearRect(0, 0, width, height)
                    var c1 = Qt.rgba(accCol.r, accCol.g, accCol.b, 0.35)
                    var c2 = Qt.rgba(accCol.r, accCol.g, accCol.b, 0.65)
                    var cols = 26, rows = 7, sz = 10, gap = 3, step = sz + gap
                    for (var idx = 0; idx < 182; idx++) {
                        var col = Math.floor(idx / rows)
                        var row = idx % rows
                        var lvl = cellsRef.length > idx
                            ? cellsRef[idx]
                            : ((idx * 7 + 3) % 11 === 0 ? 3 : ((idx * 5) % 13 === 0 ? 2 : 0))
                        ctx.fillStyle = lvl === 0 ? emptyCol : (lvl === 1 ? c1 : (lvl === 2 ? c2 : accCol))
                        ctx.beginPath()
                        ctx.roundedRect(col * step, row * step, sz, sz, 2.5, 2.5)
                        ctx.fill()
                    }
                }
            }

            Row {
                anchors.right: parent.right; anchors.rightMargin: 18; anchors.bottom: parent.bottom; anchors.bottomMargin: 12; spacing: 4
                Text { textFormat: Text.PlainText; text: "Less"; color: root.fgMuted; font.pixelSize: 9 }
                Rectangle { y: 2; width: 8; height: 8; radius: 2; color: root.cellEmpty }
                Rectangle { y: 2; width: 8; height: 8; radius: 2; color: Qt.rgba(root.acc.r, root.acc.g, root.acc.b, 0.35) }
                Rectangle { y: 2; width: 8; height: 8; radius: 2; color: Qt.rgba(root.acc.r, root.acc.g, root.acc.b, 0.65) }
                Rectangle { y: 2; width: 8; height: 8; radius: 2; color: root.acc }
                Text { textFormat: Text.PlainText; text: "More"; color: root.fgMuted; font.pixelSize: 9 }
            }
        }
    }

    // 3. GITHUB STREAK
    Component {
        id: compStreak
        Rectangle {
            radius: 26; color: root.bgCard
            border.color: Qt.rgba(root.fgPrimary.r, root.fgPrimary.g, root.fgPrimary.b, 0.08); border.width: 1

            Rectangle { x: 124; y: 24; width: 1; height: 132; color: Qt.rgba(root.fgPrimary.r, root.fgPrimary.g, root.fgPrimary.b, 0.12) }
            Rectangle { x: 248; y: 24; width: 1; height: 132; color: Qt.rgba(root.fgPrimary.r, root.fgPrimary.g, root.fgPrimary.b, 0.12) }

            Column {
                x: 8; anchors.verticalCenter: parent.verticalCenter; width: 110; spacing: 4
                Text { anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: "" + root.totalContribs; color: root.fgPrimary; font.pixelSize: 26; font.weight: Font.Black }
                Text { anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: "Total Contribs"; color: root.fgMuted; font.pixelSize: 10 }
                Text { anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: "@" + root.ghUser; color: root.acc; font.pixelSize: 9; font.bold: true }
            }
            Column {
                x: 130; anchors.verticalCenter: parent.verticalCenter; width: 112; spacing: 6
                Item {
                    anchors.horizontalCenter: parent.horizontalCenter; width: 68; height: 68
                    Canvas {
                        anchors.fill: parent
                        renderStrategy: Canvas.Cooperative
                        layer.enabled: true
                        property color ac: root.acc
                        onAcChanged: requestPaint()
                        onPaint: {
                            var ctx = getContext("2d"); ctx.clearRect(0, 0, width, height)
                            ctx.strokeStyle = ac; ctx.lineWidth = 4.5; ctx.lineCap = "round"
                            ctx.beginPath(); ctx.arc(34, 34, 28, -Math.PI * 0.35, Math.PI * 1.35); ctx.stroke()
                        }
                    }
                    Text { anchors.top: parent.top; anchors.topMargin: -2; anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: "🔥"; font.pixelSize: 13 }
                    Text { anchors.centerIn: parent; textFormat: Text.PlainText; text: "" + root.curStreak; color: root.fgPrimary; font.pixelSize: 22; font.weight: Font.Black }
                }
                Text { anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: "Current Streak"; color: root.acc; font.pixelSize: 11; font.bold: true }
            }
            Column {
                x: 254; anchors.verticalCenter: parent.verticalCenter; width: 110; spacing: 4
                Text { anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: "" + root.maxStreak; color: root.fgPrimary; font.pixelSize: 26; font.weight: Font.Black }
                Text { anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: "Longest Streak"; color: root.fgMuted; font.pixelSize: 10 }
                Text { anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: "Best run"; color: root.fgMuted; font.pixelSize: 9 }
            }
        }
    }

    // 4. GITHUB PINNED REPOS
    Component {
        id: compPinned
        Rectangle {
            radius: 26; color: root.bgCard
            border.color: Qt.rgba(root.fgPrimary.r, root.fgPrimary.g, root.fgPrimary.b, 0.08); border.width: 1

            Text { x: 16; y: 12; textFormat: Text.PlainText; text: "Pinned · @" + root.ghUser; color: root.fgPrimary; font.pixelSize: 12; font.bold: true }
            Grid {
                x: 14; y: 34; columns: 2; spacing: 8
                Repeater {
                    model: root.pinnedRepos
                    delegate: Rectangle {
                        id: pinDel
                        required property var modelData
                        width: 168; height: 62; radius: 14
                        color: Qt.rgba(root.fgPrimary.r, root.fgPrimary.g, root.fgPrimary.b, 0.06)
                        border.color: Qt.rgba(root.fgPrimary.r, root.fgPrimary.g, root.fgPrimary.b, 0.10); border.width: 1
                        Text { x: 10; y: 10; width: 148; elide: Text.ElideRight; textFormat: Text.PlainText; text: pinDel.modelData.name; color: root.acc; font.pixelSize: 11; font.bold: true }
                        Row {
                            x: 10; y: 36; spacing: 8
                            Rectangle { y: 4; width: 7; height: 7; radius: 4; color: root.acc }
                            Text { textFormat: Text.PlainText; text: pinDel.modelData.lang; color: root.fgMuted; font.pixelSize: 10 }
                            Text { visible: pinDel.modelData.stars > 0; textFormat: Text.PlainText; text: "★ " + pinDel.modelData.stars; color: root.fgMuted; font.pixelSize: 10 }
                        }
                    }
                }
            }
        }
    }
}
