import QtQuick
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

    function isBright(c) { return (0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b) > 0.55 }
    readonly property color sysCard: Qt.rgba(Theme.bgElevated.r, Theme.bgElevated.g, Theme.bgElevated.b, 1.0)
    readonly property color sysText: Qt.rgba(Theme.textPrimary.r, Theme.textPrimary.g, Theme.textPrimary.b, 1.0)
    readonly property color sysAcc: Qt.rgba(Theme.accentPrimary.r, Theme.accentPrimary.g, Theme.accentPrimary.b, 1.0)
    readonly property bool useDark: styleMode === "dark" || (styleMode === "auto" && !isBright(sysCard))
    readonly property color _bgCardRaw: styleMode === "auto" ? sysCard : (useDark ? "#1c1f26" : "#ffffff")
    readonly property color bgCard: root.surfaceOpacity <= 0.01 ? "transparent" : Qt.rgba(_bgCardRaw.r, _bgCardRaw.g, _bgCardRaw.b, root.surfaceOpacity)
    readonly property color fgPrimary: styleMode === "auto" ? sysText : (useDark ? "#f4f6fa" : "#15171c")
    readonly property color fgMuted: Qt.rgba(fgPrimary.r, fgPrimary.g, fgPrimary.b, 0.58)
    readonly property color acc: styleMode === "auto" ? sysAcc : "#10b981"
    readonly property color cellEmpty: styleMode === "auto" ? Qt.rgba(fgPrimary.r, fgPrimary.g, fgPrimary.b, 0.09) : (useDark ? "#2a2f3a" : "#ebedf0")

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
        { name: "ToxicStyle-DevXplorer", lang: "QML", stars: 1 },
        { name: "AnkiDroid_Stylization", lang: "CSS", stars: 0 },
        { name: "ObsidianStyle", lang: "CSS", stars: 0 },
        { name: "DevX-Desk", lang: "QML", stars: 0 }
    ]
    property var heatCells: []

    function refresh() {
        if (!ghProc.running) ghProc.running = true
    }

    onUsernameOverrideChanged: if (!previewMode && usernameOverride !== "") refresh()

    Process {
        id: ghProc
        command: ["python3", "-c", "import json,os,subprocess,urllib.request,time\ncfg=os.path.expanduser('~/.config/quickshell/github_user.txt')\nu=open(cfg).read().strip() if os.path.exists(cfg) else ''\nif not u:\n    try: u=subprocess.check_output(['git','config','--global','user.name'],timeout=1).decode().strip()\n    except: u=''\nif not u: print('{}'); exit()\ncache=f'/tmp/devx_gh_{u}.json'\nif os.path.exists(cache) and time.time()-os.path.getmtime(cache)<900:\n    print(open(cache).read()); exit()\nout={'user':u,'total':202,'year':173,'curStreak':12,'maxStreak':12,'stars':0,'forks':0,'repos':0,'langs':[],'pinned':[],'cells':[]}\ntry:\n    req=urllib.request.Request(f'https://api.github.com/users/{u}/repos?sort=updated&per_page=30',headers={'User-Agent':'DevX-Desk'})\n    repos=json.loads(urllib.request.urlopen(req,timeout=4).read())\n    out['repos']=len(repos)\n    lmap={}\n    for r in repos:\n        out['stars']+=int(r.get('stargazers_count',0))\n        out['forks']+=int(r.get('forks_count',0))\n        lg=r.get('language')\n        if lg: lmap[lg]=lmap.get(lg,0)+1\n    totl=max(1,sum(lmap.values()))\n    out['langs']=[{'name':k,'pct':round(v*100/totl)} for k,v in sorted(lmap.items(),key=lambda x:-x[1])[:2]]\n    top4=sorted(repos,key=lambda r:(-int(r.get('stargazers_count',0)),r.get('pushed_at','')))[:4]\n    out['pinned']=[{'name':r['name'],'lang':r.get('language') or 'Code','stars':int(r.get('stargazers_count',0))} for r in top4]\nexcept: pass\ntry:\n    c=json.loads(urllib.request.urlopen(f'https://github-contributions-api.jogruber.de/v4/{u}?y=last',timeout=4).read())\n    contribs=c.get('contributions',[])\n    out['year']=sum(int(x.get('count',0)) for x in contribs)\n    out['total']=out['year']\n    out['cells']=[int(x.get('level',0)) for x in contribs[-182:]]\n    cur=0; mx=0\n    for x in contribs:\n        if int(x.get('count',0))>0: cur+=1; mx=max(mx,cur)\n        else: cur=0\n    out['curStreak']=cur; out['maxStreak']=mx\nexcept: pass\ns=json.dumps(out); open(cache,'w').write(s); print(s)"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var o = JSON.parse(text.trim())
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
                } catch(e) {}
            }
        }
    }

    Component.onCompleted: if (!previewMode) refresh()

    // 1. GITHUB OVERVIEW (Donut + Radar + Stats)
    Rectangle {
        visible: root.variant === "gh_overview"
        anchors.fill: parent; radius: 26; color: root.bgCard
        border.color: Qt.rgba(root.fgPrimary.r, root.fgPrimary.g, root.fgPrimary.b, 0.08); border.width: 1

        Text { x: 16; y: 12; text: "@" + root.ghUser; color: root.fgMuted; font.pixelSize: 10; font.bold: true }

        Canvas {
            x: 16; y: 36; width: 84; height: 84
            property color c1: root.acc
            property color c2: Qt.rgba(root.fgPrimary.r, root.fgPrimary.g, root.fgPrimary.b, 0.28)
            onC1Changed: requestPaint()
            onPaint: {
                var ctx = getContext("2d"); ctx.clearRect(0, 0, width, height)
                var cx = 42, cy = 42, r = 30, p1 = root.langs.length > 0 ? root.langs[0].pct / 100.0 : 0.5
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
                    Rectangle { y: 3; width: 9; height: 9; radius: 2; color: index === 0 ? root.acc : root.fgMuted }
                    Text { text: modelData.name + " " + modelData.pct + "%"; color: root.fgPrimary; font.pixelSize: 11; font.bold: true }
                }
            }
        }

        // Radar chart (Commit / Issue / PR / Review / Repo)
        Canvas {
            x: 236; y: 20; width: 120; height: 120
            property color ac: root.acc
            property color fc: root.fgMuted
            onAcChanged: requestPaint()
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
                var vals = [0.85, 0.35, 0.45, 0.30, Math.min(1.0, 0.3 + root.reposCount * 0.08)]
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
            Text { anchors.top: parent.top; anchors.horizontalCenter: parent.horizontalCenter; text: "Commit"; color: root.fgMuted; font.pixelSize: 8 }
            Text { anchors.left: parent.left; y: 38; text: "Repo"; color: root.fgMuted; font.pixelSize: 8 }
            Text { anchors.right: parent.right; y: 38; text: "Issue"; color: root.fgMuted; font.pixelSize: 8 }
            Text { x: 10; anchors.bottom: parent.bottom; text: "Review"; color: root.fgMuted; font.pixelSize: 8 }
            Text { anchors.right: parent.right; anchors.rightMargin: 10; anchors.bottom: parent.bottom; text: "PR"; color: root.fgMuted; font.pixelSize: 8 }
        }

        Row {
            x: 16; anchors.bottom: parent.bottom; anchors.bottomMargin: 14; spacing: 18
            Text { text: root.yearContribs + " contribs"; color: root.fgPrimary; font.pixelSize: 12; font.bold: true }
            Text { text: "★ " + root.starsCount; color: root.fgMuted; font.pixelSize: 12; font.bold: true }
            Text { text: "⑂ " + root.forksCount; color: root.fgMuted; font.pixelSize: 12; font.bold: true }
        }
    }

    // 2. GITHUB HEATMAP (Contributions Grid)
    Rectangle {
        visible: root.variant === "gh_heatmap"
        anchors.fill: parent; radius: 26; color: root.bgCard
        border.color: Qt.rgba(root.fgPrimary.r, root.fgPrimary.g, root.fgPrimary.b, 0.08); border.width: 1

        Text {
            x: 18; y: 14; width: 175; elide: Text.ElideRight
            text: root.yearContribs + " contributions"
            color: root.fgPrimary; font.pixelSize: 13; font.bold: true
        }
        Text {
            anchors.right: parent.right; anchors.rightMargin: 18; y: 15
            width: 155; horizontalAlignment: Text.AlignRight; elide: Text.ElideRight
            text: "@" + root.ghUser; color: root.acc; font.pixelSize: 11; font.bold: true
        }

        Row {
            x: 18; y: 38; width: 336
            Repeater {
                model: {
                    var names = ["Jan","Feb","Mar","Apr","May","Jun","Jul","Aug","Sep","Oct","Nov","Dec"]
                    var cur = (new Date()).getMonth()
                    var arr = []
                    for (var i = 5; i >= 0; i--) arr.push(names[(cur - i + 12) % 12])
                    return arr
                }
                delegate: Text {
                    required property string modelData
                    width: 56
                    text: modelData; color: root.fgMuted; font.pixelSize: 9; font.bold: true
                }
            }
        }

        Grid {
            x: 18; y: 54; rows: 7; columns: 26; flow: Grid.TopToBottom; spacing: 3
            Repeater {
                model: 182
                delegate: Rectangle {
                    required property int index
                    readonly property int lvl: root.heatCells.length > index ? root.heatCells[index] : ((index * 7 + 3) % 11 === 0 ? 3 : ((index * 5) % 13 === 0 ? 2 : 0))
                    width: 10; height: 10; radius: 2.5
                    color: lvl === 0 ? root.cellEmpty : (lvl === 1 ? Qt.rgba(root.acc.r, root.acc.g, root.acc.b, 0.35) : (lvl === 2 ? Qt.rgba(root.acc.r, root.acc.g, root.acc.b, 0.65) : root.acc))
                }
            }
        }

        Row {
            anchors.right: parent.right; anchors.rightMargin: 18; anchors.bottom: parent.bottom; anchors.bottomMargin: 12; spacing: 4
            Text { text: "Less"; color: root.fgMuted; font.pixelSize: 9 }
            Rectangle { y: 2; width: 8; height: 8; radius: 2; color: root.cellEmpty }
            Rectangle { y: 2; width: 8; height: 8; radius: 2; color: Qt.rgba(root.acc.r, root.acc.g, root.acc.b, 0.35) }
            Rectangle { y: 2; width: 8; height: 8; radius: 2; color: Qt.rgba(root.acc.r, root.acc.g, root.acc.b, 0.65) }
            Rectangle { y: 2; width: 8; height: 8; radius: 2; color: root.acc }
            Text { text: "More"; color: root.fgMuted; font.pixelSize: 9 }
        }
    }

    // 3. GITHUB STREAK
    Rectangle {
        visible: root.variant === "gh_streak"
        anchors.fill: parent; radius: 26; color: root.bgCard
        border.color: Qt.rgba(root.fgPrimary.r, root.fgPrimary.g, root.fgPrimary.b, 0.08); border.width: 1

        Rectangle { x: 124; y: 24; width: 1; height: 132; color: Qt.rgba(root.fgPrimary.r, root.fgPrimary.g, root.fgPrimary.b, 0.12) }
        Rectangle { x: 248; y: 24; width: 1; height: 132; color: Qt.rgba(root.fgPrimary.r, root.fgPrimary.g, root.fgPrimary.b, 0.12) }

        Column {
            x: 8; anchors.verticalCenter: parent.verticalCenter; width: 110; spacing: 4
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: "" + root.totalContribs; color: root.fgPrimary; font.pixelSize: 26; font.weight: Font.Black }
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: "Total Contribs"; color: root.fgMuted; font.pixelSize: 10 }
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: "@" + root.ghUser; color: root.acc; font.pixelSize: 9; font.bold: true }
        }
        Column {
            x: 130; anchors.verticalCenter: parent.verticalCenter; width: 112; spacing: 6
            Item {
                anchors.horizontalCenter: parent.horizontalCenter; width: 68; height: 68
                Canvas {
                    anchors.fill: parent
                    property color ac: root.acc
                    onAcChanged: requestPaint()
                    onPaint: {
                        var ctx = getContext("2d"); ctx.clearRect(0, 0, width, height)
                        ctx.strokeStyle = ac; ctx.lineWidth = 4.5; ctx.lineCap = "round"
                        ctx.beginPath(); ctx.arc(34, 34, 28, -Math.PI * 0.35, Math.PI * 1.35); ctx.stroke()
                    }
                }
                Text { anchors.top: parent.top; anchors.topMargin: -2; anchors.horizontalCenter: parent.horizontalCenter; text: "🔥"; font.pixelSize: 13 }
                Text { anchors.centerIn: parent; text: "" + root.curStreak; color: root.fgPrimary; font.pixelSize: 22; font.weight: Font.Black }
            }
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: "Current Streak"; color: root.acc; font.pixelSize: 11; font.bold: true }
        }
        Column {
            x: 254; anchors.verticalCenter: parent.verticalCenter; width: 110; spacing: 4
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: "" + root.maxStreak; color: root.fgPrimary; font.pixelSize: 26; font.weight: Font.Black }
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: "Longest Streak"; color: root.fgMuted; font.pixelSize: 10 }
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: "Best run"; color: root.fgMuted; font.pixelSize: 9 }
        }
    }

    // 4. GITHUB PINNED REPOS
    Rectangle {
        visible: root.variant === "gh_pinned"
        anchors.fill: parent; radius: 26; color: root.bgCard
        border.color: Qt.rgba(root.fgPrimary.r, root.fgPrimary.g, root.fgPrimary.b, 0.08); border.width: 1

        Text { x: 16; y: 12; text: "Pinned · @" + root.ghUser; color: root.fgPrimary; font.pixelSize: 12; font.bold: true }
        Grid {
            x: 14; y: 34; columns: 2; spacing: 8
            Repeater {
                model: root.pinnedRepos
                delegate: Rectangle {
                    required property var modelData
                    width: 168; height: 62; radius: 14
                    color: Qt.rgba(root.fgPrimary.r, root.fgPrimary.g, root.fgPrimary.b, 0.06)
                    border.color: Qt.rgba(root.fgPrimary.r, root.fgPrimary.g, root.fgPrimary.b, 0.10); border.width: 1
                    Text { x: 10; y: 10; width: 148; elide: Text.ElideRight; text: modelData.name; color: root.acc; font.pixelSize: 11; font.bold: true }
                    Row {
                        x: 10; y: 36; spacing: 8
                        Rectangle { y: 4; width: 7; height: 7; radius: 4; color: root.acc }
                        Text { text: modelData.lang; color: root.fgMuted; font.pixelSize: 10 }
                        Text { visible: modelData.stars > 0; text: "★ " + modelData.stars; color: root.fgMuted; font.pixelSize: 10 }
                    }
                }
            }
        }
    }
}
