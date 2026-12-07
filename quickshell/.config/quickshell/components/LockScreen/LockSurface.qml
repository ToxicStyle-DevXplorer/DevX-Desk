import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import Quickshell.Wayland
import "../../theme"

WlSessionLockSurface {
    id: root

    required property var auth // { buffer, fail, busy, leaving, errorMsg, submit() } из lock.qml
    property string layout: "EN"

    // ---- Динамическая палитра (подхватывает цвета обоев + Theme) ----
    property color extractedAccent: Theme.accentPrimary
    property bool hasExtractedColor: false

    readonly property color palAccent: hasExtractedColor ? extractedAccent : Theme.accentPrimary
    readonly property color palAccentSoft: Qt.lighter(palAccent, 1.26)
    readonly property color palAccentDeep: Qt.darker(palAccent, 1.42)
    readonly property color palBg: Qt.tint(Theme.bgBase, Qt.rgba(palAccent.r, palAccent.g, palAccent.b, 0.14))
    readonly property color palSurface: Qt.tint(Theme.bgElevated, Qt.rgba(palAccent.r, palAccent.g, palAccent.b, 0.16))
    readonly property color palBorder: Qt.tint(Theme.borderDefault, Qt.rgba(palAccent.r, palAccent.g, palAccent.b, 0.28))

    readonly property color mute: Theme.borderActive
    readonly property color grey: Theme.textSecondary
    readonly property color fg: Theme.textPrimary
    readonly property color gold: "#DFBE7A"
    readonly property color goldBright: "#F5DDA8"
    readonly property color goldDark: "#8F6D32"
    readonly property color red: "#F43F5E"
    readonly property color green: "#22C55E"
    readonly property color amber: "#FACC15"

    color: palBg

    readonly property var bat: UPower.displayDevice
    property date now: new Date()
    property string hostName: "NonameArch"
    property string kernelVer: ""
    property string uptimeStr: "0M"
    property bool capsLockOn: false
    property bool blink: true

    // ---- Состояние лирики песен ----
    property bool mediaActive: false
    property bool mediaPlaying: false
    property string mediaArtist: ""
    property string mediaTitle: ""
    property string lyricPrev: ""
    property string lyricCurr: ""
    property string lyricNext: ""

    // Плавный ход секундной стрелки (20 FPS)
    Timer {
        running: !root.auth.leaving
        repeat: true
        interval: 50
        triggeredOnStart: true
        onTriggered: {
            let d = new Date();
            root.now = d;
            root.blink = (d.getMilliseconds() < 500);
        }
    }

    Process {
        id: hostProc
        command: ["uname", "-n"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                let h = text.trim();
                if (h !== "") root.hostName = h;
            }
        }
    }

    Process {
        id: sysInfoProc
        command: ["sh", "-c", "uname -r; awk '{m=int($1/60); h=int(m/60); m=m%60; if(h>0) printf \"%dH %02dM\",h,m; else printf \"%dM\",m}' /proc/uptime"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                let lines = text.trim().split("\n");
                if (lines.length > 0 && lines[0].trim() !== "") root.kernelVer = lines[0].trim();
                if (lines.length > 1 && lines[1].trim() !== "") root.uptimeStr = lines[1].trim();
            }
        }
    }

    Process {
        id: capsProc
        command: ["sh", "-c", "cat /sys/class/leds/input*::capslock/brightness 2>/dev/null | grep -q '1' && echo 1 || echo 0"]
        stdout: StdioCollector {
            onStreamFinished: root.capsLockOn = (text.trim() === "1")
        }
    }

    Timer {
        interval: 800
        running: !root.auth.leaving
        repeat: true
        triggeredOnStart: true
        onTriggered: if (!capsProc.running) capsProc.running = true
    }

    // ---- Синхронизация лирики (playerctl + lrclib/lrc) ----
    Process {
        id: lyricsProc
        command: ["python3", Qt.resolvedUrl("lyrics_sync.py").toString().replace("file://", "")]
        stdout: StdioCollector {
            onStreamFinished: {
                let raw = text.trim();
                if (!raw) return;
                try {
                    let obj = JSON.parse(raw);
                    root.mediaActive = !!obj.active;
                    root.mediaPlaying = !!obj.playing;
                    root.mediaArtist = obj.artist || "";
                    root.mediaTitle = obj.title || "";
                    root.lyricPrev = obj.prev || "";
                    root.lyricCurr = obj.curr || "";
                    root.lyricNext = obj.next || "";
                } catch (e) {}
            }
        }
    }

    Timer {
        interval: 420
        running: !root.auth.leaving
        repeat: true
        triggeredOnStart: true
        onTriggered: if (!lyricsProc.running) lyricsProc.running = true
    }

    // ---- CAVA AUDIO VISUALIZER (48 полос, изолированный конфиг) ----
    readonly property int cavaCount: 48
    property var cavaBars: new Array(48).fill(0)
    property real bassEnergy: 0
    property bool cavaHasAudio: false
    property real idlePhase: 0

    NumberAnimation on idlePhase {
        running: !root.auth.leaving
        from: 0
        to: Math.PI * 2
        duration: 3600
        loops: Animation.Infinite
    }

    Process {
        id: cavaProc
        running: !root.auth.leaving
        command: [
            "sh", "-c",
            "command -v cava >/dev/null 2>&1 || exit 0; " +
            "CFG=/tmp/devx-lock-cava-$$.conf; " +
            "trap 'rm -f \"$CFG\"' EXIT INT TERM; " +
            "printf '[general]\\nframerate = 60\\nbars = 48\\n[output]\\nmethod = raw\\nraw_target = /dev/stdout\\ndata_format = ascii\\nascii_max_range = 100\\nbar_delimiter = 59\\n' > \"$CFG\"; " +
            "exec cava -p \"$CFG\""
        ]
        stdout: SplitParser {
            onRead: (line) => {
                if (!line) return;
                let parts = line.trim().split(";");
                let next = root.cavaBars.slice();
                let maxVal = 0;
                let bassSum = 0;
                let n = Math.min(root.cavaCount, parts.length);
                for (let i = 0; i < n; i++) {
                    if (parts[i] === "") continue;
                    let target = Math.max(0, Math.min(100, parseInt(parts[i], 10) || 0)) / 100.0;
                    next[i] = next[i] * 0.45 + target * 0.55;
                    if (next[i] > maxVal) maxVal = next[i];
                    if (i < 6) bassSum += next[i];
                }
                root.cavaBars = next;
                root.cavaHasAudio = maxVal > 0.015;
                root.bassEnergy = bassSum / 6.0;
            }
        }
    }

    // ---- Скрытый сэмплер палитры обоев ----
    Canvas {
        id: colorSampler
        width: 32
        height: 32
        visible: false
        readonly property string wallUrl: "file://" + Quickshell.env("HOME") + "/.cache/devx-current-wall.img"
        Component.onCompleted: loadImage(wallUrl)
        onImageLoaded: requestPaint()
        onPaint: {
            if (!isImageLoaded(wallUrl)) return;
            try {
                var ctx = getContext("2d");
                ctx.clearRect(0, 0, 32, 32);
                ctx.drawImage(wallUrl, 0, 0, 32, 32);
                var data = ctx.getImageData(0, 0, 32, 32).data;
                var bestScore = -1;
                var bestR = 0, bestG = 0, bestB = 0;
                var sumR = 0, sumG = 0, sumB = 0, count = 0;

                for (var i = 0; i < data.length; i += 4) {
                    var r = data[i] / 255.0;
                    var g = data[i + 1] / 255.0;
                    var b = data[i + 2] / 255.0;
                    var maxC = Math.max(r, g, b);
                    var minC = Math.min(r, g, b);
                    var delta = maxC - minC;
                    var lum = 0.2126 * r + 0.7152 * g + 0.0722 * b;

                    if (lum > 0.08 && lum < 0.92) {
                        sumR += r; sumG += g; sumB += b; count++;
                    }
                    var sat = maxC > 0 ? delta / maxC : 0;
                    var lumWeight = 1.0 - Math.abs(lum - 0.56) * 1.4;
                    var score = sat * 2.2 + Math.max(0, lumWeight);
                    if (sat > 0.14 && lum > 0.16 && lum < 0.86 && score > bestScore) {
                        bestScore = score;
                        bestR = r; bestG = g; bestB = b;
                    }
                }

                if (bestScore > 0) {
                    var peak = Math.max(bestR, bestG, bestB);
                    if (peak > 0.01 && peak < 0.72) {
                        var boost = 0.76 / peak;
                        bestR = Math.min(0.92, bestR * boost);
                        bestG = Math.min(0.92, bestG * boost);
                        bestB = Math.min(0.92, bestB * boost);
                    }
                    root.extractedAccent = Qt.rgba(bestR, bestG, bestB, 1.0);
                    root.hasExtractedColor = true;
                } else if (count > 0) {
                    root.extractedAccent = Qt.rgba(sumR / count, sumG / count, sumB / count, 1.0);
                    root.hasExtractedColor = true;
                }
            } catch (e) {
                root.hasExtractedColor = false;
            }
        }
    }

    // ---- Анимации ----
    property real reveal: 0
    property real uiAlpha: 0
    property bool flash: false
    property real keyPulse: 0
    property real shakeX: 0
    property real ringAngle: 0

    NumberAnimation on ringAngle {
        running: !root.auth.leaving
        from: 0
        to: 360
        duration: 28000
        loops: Animation.Infinite
    }

    function triggerKeyPulse() {
        keyPulse = 1.0;
        pulseDecay.restart();
    }

    NumberAnimation {
        id: pulseDecay
        target: root
        property: "keyPulse"
        from: 1.0
        to: 0.0
        duration: 280
        easing.type: Easing.OutCubic
    }

    SequentialAnimation {
        id: bootSequence
        running: false
        PropertyAction { target: root; property: "reveal"; value: 0 }
        PropertyAction { target: root; property: "uiAlpha"; value: 0 }
        PauseAnimation { duration: 80 }
        NumberAnimation { target: root; property: "reveal"; to: 1; duration: 640; easing.type: Easing.OutBack; easing.overshoot: 1.06 }
        NumberAnimation { target: root; property: "uiAlpha"; to: 1; duration: 340; easing.type: Easing.OutCubic }
    }

    ParallelAnimation {
        id: deniedAnim
        SequentialAnimation {
            loops: 3
            PropertyAction { target: root; property: "flash"; value: true }
            PauseAnimation { duration: 90 }
            PropertyAction { target: root; property: "flash"; value: false }
            PauseAnimation { duration: 75 }
        }
        SequentialAnimation {
            NumberAnimation { target: root; property: "shakeX"; to: -16; duration: 45; easing.type: Easing.OutQuad }
            NumberAnimation { target: root; property: "shakeX"; to: 14; duration: 55; easing.type: Easing.InOutQuad }
            NumberAnimation { target: root; property: "shakeX"; to: -10; duration: 50; easing.type: Easing.InOutQuad }
            NumberAnimation { target: root; property: "shakeX"; to: 6; duration: 45; easing.type: Easing.InOutQuad }
            NumberAnimation { target: root; property: "shakeX"; to: 0; duration: 45; easing.type: Easing.OutQuad }
        }
    }

    Connections {
        target: root.auth
        function onFailChanged() {
            if (root.auth.fail) {
                deniedAnim.restart();
                stage.forceActiveFocus();
            }
        }
    }

    Component.onCompleted: {
        bootSequence.restart();
        stage.forceActiveFocus();
    }

    // ---- Меню питания (↑, ←→, Enter) ----
    readonly property var powerActions: [
        { t: "SLEEP",     go: () => Quickshell.execDetached(["systemctl", "suspend"]) },
        { t: "REBOOT",    go: () => Quickshell.execDetached(["systemctl", "reboot"]) },
        { t: "POWER OFF", go: () => Quickshell.execDetached(["systemctl", "poweroff"]) }
    ]
    property int pm: -1

    function handleKey(e) {
        if (pm >= 0) {
            if (e.key === Qt.Key_Left || e.key === Qt.Key_Right) {
                let d = e.key === Qt.Key_Right ? 1 : -1;
                pm = Math.max(0, Math.min(powerActions.length - 1, pm + d));
                triggerKeyPulse();
            } else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) {
                let p = powerActions[pm];
                pm = -1;
                p.go();
            } else if (e.key === Qt.Key_Down || e.key === Qt.Key_Escape) {
                pm = -1;
                triggerKeyPulse();
            } else if (e.key !== Qt.Key_Up) {
                pm = -1;
                return false;
            }
            return true;
        }
        if (e.key === Qt.Key_Up) {
            pm = 0;
            triggerKeyPulse();
            return true;
        }
        return false;
    }

    component Lb: Text {
        property real px: 12
        font {
            family: Theme.fontMono
            pixelSize: px
            letterSpacing: px * 0.14
            capitalization: Font.AllUppercase
        }
        color: root.grey
    }

    // ---- Холст 1920×1080 ----
    Item {
        id: stage
        focus: true
        readonly property real s: Math.min(root.width / 1920, root.height / 1080)
        width: s > 0 ? root.width / s : 1920
        height: s > 0 ? root.height / s : 1080
        scale: s > 0 ? s : 1
        transformOrigin: Item.TopLeft
        opacity: root.auth.leaving ? 0 : 1
        Behavior on opacity { NumberAnimation { duration: 420; easing.type: Easing.OutCubic } }

        Keys.onPressed: (e) => {
            if (root.auth.leaving || root.auth.busy) {
                e.accepted = true;
                return;
            }
            if (root.handleKey(e)) {
                e.accepted = true;
            } else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) {
                root.triggerKeyPulse();
                root.auth.submit();
                e.accepted = true;
            } else if (e.key === Qt.Key_Escape) {
                root.auth.buffer = "";
                root.auth.fail = false;
                root.auth.errorMsg = "";
                root.triggerKeyPulse();
                e.accepted = true;
            } else if (e.key === Qt.Key_Backspace) {
                if (e.modifiers & Qt.ControlModifier) {
                    root.auth.buffer = "";
                } else if (root.auth.buffer.length > 0) {
                    root.auth.buffer = root.auth.buffer.slice(0, -1);
                }
                root.auth.fail = false;
                root.auth.errorMsg = "";
                root.triggerKeyPulse();
                e.accepted = true;
            } else if (e.text && e.text.length > 0 &&
                       !(e.modifiers & Qt.ControlModifier) &&
                       !(e.modifiers & Qt.AltModifier) &&
                       !(e.modifiers & Qt.MetaModifier)) {
                let code = e.text.charCodeAt(0);
                if (code >= 32 && code !== 127) {
                    root.auth.buffer += e.text;
                    root.auth.fail = false;
                    root.auth.errorMsg = "";
                    root.triggerKeyPulse();
                    e.accepted = true;
                }
            }
        }

        // Обои с плавным наездом и размытием
        Item {
            id: bgSource
            anchors.fill: parent
            visible: false
            Image {
                id: wallBgImage
                anchors.fill: parent
                source: "file://" + Quickshell.env("HOME") + "/.cache/devx-current-wall.img"
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: false
                scale: 1.06 - 0.06 * root.uiAlpha
            }
        }

        MultiEffect {
            anchors.fill: bgSource
            anchors.margins: -32
            source: bgSource
            blurEnabled: true
            blurMax: 42
            blur: 0.65
            visible: wallBgImage.status === Image.Ready
            opacity: wallBgImage.status === Image.Ready ? (0.24 * root.uiAlpha) : 0.0
        }

        // Тонированная виньетка в цвет палитры обоев
        Canvas {
            anchors.fill: parent
            property color tintCol: root.palAccent
            onTintColChanged: requestPaint()
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            onPaint: {
                var ctx = getContext("2d");
                ctx.clearRect(0, 0, width, height);
                var c = root.palAccent;
                var grad = ctx.createRadialGradient(width / 2, height * 0.42, 120, width / 2, height * 0.5, width * 0.72);
                grad.addColorStop(0, Qt.rgba(c.r, c.g, c.b, 0.14));
                grad.addColorStop(0.55, Qt.rgba(c.r * 0.25, c.g * 0.25, c.b * 0.3, 0.58));
                grad.addColorStop(1, "rgba(6, 7, 12, 0.90)");
                ctx.fillStyle = grad;
                ctx.fillRect(0, 0, width, height);
            }
        }

        MouseArea {
            anchors.fill: parent
            onClicked: stage.forceActiveFocus()
        }

        // ---- ГЛАВНЫЙ СЛОЙ HUD ----
        Item {
            id: hudLayer
            width: stage.width
            height: stage.height
            x: root.shakeX
            scale: root.auth.leaving ? 1.07 : 1.0
            transformOrigin: Item.Center
            Behavior on scale { NumberAnimation { duration: 420; easing.type: Easing.OutCubic } }

            // Угловые рамки кадра в цвет палитры
            Repeater {
                model: [
                    { cx: 28, cy: 24, sx: 1,  sy: 1  },
                    { cx: hudLayer.width - 28, cy: 24, sx: -1, sy: 1  },
                    { cx: 28, cy: hudLayer.height - 24, sx: 1,  sy: -1 },
                    { cx: hudLayer.width - 28, cy: hudLayer.height - 24, sx: -1, sy: -1 }
                ]
                delegate: Item {
                    required property var modelData
                    x: modelData.cx
                    y: modelData.cy
                    opacity: 0.7 * root.uiAlpha
                    Rectangle {
                        x: modelData.sx > 0 ? 0 : -26
                        y: 0
                        width: 26; height: 2
                        color: root.flash ? root.red : root.palAccentSoft
                    }
                    Rectangle {
                        x: 0
                        y: modelData.sy > 0 ? 0 : -26
                        width: 2; height: 26
                        color: root.flash ? root.red : root.palAccent
                    }
                }
            }

            // ---- ВЕРХНЯЯ ПАНЕЛЬ ТЕЛЕМЕТРИИ ----
            Row {
                x: 44
                y: 34
                spacing: 14
                opacity: root.uiAlpha

                Rectangle {
                    width: 34; height: 34; radius: 17
                    color: root.palSurface
                    border.width: 1
                    border.color: root.flash ? root.red : root.palAccent

                    Rectangle {
                        anchors.centerIn: parent
                        width: 10; height: 10; radius: 5
                        color: root.flash ? root.red : root.palAccentSoft
                    }
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "DevX-Lock"
                    font { family: Theme.fontMono; pixelSize: 18; bold: true }
                    color: root.fg
                }

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    height: 28
                    width: userHostText.implicitWidth + 24
                    radius: 8
                    color: root.palSurface
                    border.width: 1
                    border.color: root.palBorder

                    Text {
                        id: userHostText
                        anchors.centerIn: parent
                        text: (Quickshell.env("USER") || "noname") + "@" + root.hostName
                        font { family: Theme.fontMono; pixelSize: 12 }
                        color: root.fg
                        opacity: 0.85
                    }
                }

                Lb {
                    anchors.verticalCenter: parent.verticalCenter
                    px: 11
                    color: root.grey
                    text: (root.kernelVer !== "" ? "LINUX " + root.kernelVer + " · " : "") + "UP " + root.uptimeStr
                }
            }

            Row {
                anchors { right: parent.right; rightMargin: 44 }
                y: 34
                spacing: 12
                opacity: root.uiAlpha

                Rectangle {
                    height: 30
                    width: capsRow.implicitWidth + 22
                    radius: 8
                    color: root.palSurface
                    border.width: 1
                    border.color: root.capsLockOn ? root.amber : root.palBorder

                    Row {
                        id: capsRow
                        anchors.centerIn: parent
                        spacing: 8
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 7; height: 7; radius: 3.5
                            color: root.capsLockOn ? root.amber : root.palBorder
                        }
                        Lb {
                            px: 11
                            text: "CAPS"
                            color: root.capsLockOn ? root.amber : root.grey
                        }
                    }
                }

                Rectangle {
                    visible: root.bat && root.bat.isLaptopBattery
                    height: 30
                    width: batRow.implicitWidth + 22
                    radius: 8
                    color: root.palSurface
                    border.width: 1
                    border.color: root.palBorder

                    Row {
                        id: batRow
                        anchors.centerIn: parent
                        spacing: 8

                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 36; height: 7; radius: 3.5
                            color: root.palBorder
                            Rectangle {
                                width: parent.width * Math.max(0, Math.min(1, root.bat ? root.bat.percentage : 0))
                                height: parent.height
                                radius: 3.5
                                color: (root.bat && Math.round(root.bat.percentage * 100) <= 20) ? root.red : root.palAccentSoft
                            }
                        }

                        Lb {
                            px: 11
                            text: (root.bat ? Math.round(root.bat.percentage * 100) : 100) + "%"
                            color: root.fg
                        }
                    }
                }

                Rectangle {
                    height: 30
                    width: langRow.implicitWidth + 22
                    radius: 8
                    color: root.palSurface
                    border.width: 1
                    border.color: root.palAccent

                    Row {
                        id: langRow
                        anchors.centerIn: parent
                        spacing: 8
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 7; height: 7; radius: 3.5
                            color: root.palAccentSoft
                        }
                        Lb {
                            px: 11
                            text: root.layout
                            color: root.fg
                        }
                    }
                }
            }

            // =====================================================================
            // ЦЕНТРАЛЬНАЯ КОМПОЗИЦИЯ (100% СИММЕТРИЯ ПО ОСИ Y = 260):
            // [1. ЛОГОТИП СЛЕВА] —— [2. ГОРНЫЕ ЧАСЫ ПО ЦЕНТРУ] —— [3. DIGITAL ЧАСЫ СПРАВА]
            // =====================================================================
            Item {
                id: centerShowcase
                width: 1360
                height: 500
                x: (hudLayer.width - width) / 2
                y: 112

                readonly property real axisY: 260
                readonly property real sideOffset: 495 // Симметричное смещение центров левого и правого модулей от центра (680)

                // ---- ЛЕВАЯ СИММЕТРИЧНАЯ ЛИНИЯ HUD ----
                Rectangle {
                    x: (centerShowcase.width / 2 - centerShowcase.sideOffset) + 124
                    y: centerShowcase.axisY
                    width: (centerShowcase.width / 2 - 256) - x
                    height: 1
                    color: root.palAccent
                    opacity: 0.6 * root.uiAlpha

                    Rectangle {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        width: 5; height: 5; radius: 2.5
                        color: root.palAccentSoft
                    }
                    Rectangle {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        width: 5; height: 5; radius: 2.5
                        color: root.palAccentSoft
                    }
                }

                // ---- ПРАВАЯ СИММЕТРИЧНАЯ ЛИНИЯ HUD (ЗЕРКАЛЬНАЯ КОПИЯ ЛЕВОЙ) ----
                Rectangle {
                    x: (centerShowcase.width / 2 + 256)
                    y: centerShowcase.axisY
                    width: ((centerShowcase.width / 2 + centerShowcase.sideOffset) - 138) - x
                    height: 1
                    color: root.palAccent
                    opacity: 0.6 * root.uiAlpha

                    Rectangle {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        width: 5; height: 5; radius: 2.5
                        color: root.palAccentSoft
                    }
                    Rectangle {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        width: 5; height: 5; radius: 2.5
                        color: root.palAccentSoft
                    }
                }

                // ---- 1. ЛОГОТИП ВОЗЛЕ ЧАСОВ (СЛЕВА, БЕЗ ALPINE EDITION) ----
                Item {
                    id: logoModule
                    width: 260
                    height: 260
                    x: (centerShowcase.width / 2 - centerShowcase.sideOffset) - width / 2
                    y: centerShowcase.axisY - height / 2
                    opacity: root.uiAlpha
                    scale: 0.92 + 0.08 * root.uiAlpha

                    Canvas {
                        anchors.fill: parent
                        rotation: root.ringAngle
                        property color ringCol: root.palAccent
                        onRingColChanged: requestPaint()
                        onWidthChanged: requestPaint()
                        onHeightChanged: requestPaint()
                        onPaint: {
                            var ctx = getContext("2d");
                            ctx.clearRect(0, 0, width, height);
                            var cx = width / 2, cy = height / 2;
                            var c = root.palAccent;
                            var cs = root.palAccentSoft;

                            ctx.strokeStyle = Qt.rgba(c.r, c.g, c.b, 0.35);
                            ctx.lineWidth = 1.5;
                            ctx.setLineDash([6, 8]);
                            ctx.beginPath();
                            ctx.arc(cx, cy, 114, 0, Math.PI * 2);
                            ctx.stroke();

                            ctx.setLineDash([]);
                            ctx.strokeStyle = Qt.rgba(cs.r, cs.g, cs.b, 0.65);
                            ctx.lineWidth = 2;
                            ctx.beginPath();
                            ctx.arc(cx, cy, 102, -0.35, 0.35);
                            ctx.stroke();
                            ctx.beginPath();
                            ctx.arc(cx, cy, 102, Math.PI - 0.35, Math.PI + 0.35);
                            ctx.stroke();
                        }
                    }

                    Rectangle {
                        anchors.centerIn: parent
                        width: 184
                        height: 184
                        radius: 92
                        color: root.palSurface
                        border.width: 1
                        border.color: root.flash ? root.red : root.palAccent

                        Canvas {
                            anchors.fill: parent
                            property real pulse: root.bassEnergy
                            property color crestCol: root.palAccent
                            onPulseChanged: requestPaint()
                            onCrestColChanged: requestPaint()
                            onWidthChanged: requestPaint()
                            onHeightChanged: requestPaint()
                            onPaint: {
                                var ctx = getContext("2d");
                                ctx.clearRect(0, 0, width, height);
                                var cx = width / 2;
                                var cy = height / 2 - 12;
                                var c = root.palAccent;
                                var cs = root.palAccentSoft;

                                var glow = ctx.createRadialGradient(cx, cy, 6, cx, cy, 64);
                                glow.addColorStop(0, Qt.rgba(cs.r, cs.g, cs.b, 0.28 + 0.22 * root.bassEnergy));
                                glow.addColorStop(1, Qt.rgba(c.r, c.g, c.b, 0.0));
                                ctx.fillStyle = glow;
                                ctx.beginPath();
                                ctx.arc(cx, cy, 64, 0, Math.PI * 2);
                                ctx.fill();

                                var grad = ctx.createLinearGradient(cx - 38, cy - 42, cx + 38, cy + 36);
                                grad.addColorStop(0, "#FFFFFF");
                                grad.addColorStop(0.45, cs);
                                grad.addColorStop(1, c);

                                ctx.fillStyle = grad;
                                ctx.beginPath();
                                ctx.moveTo(cx, cy - 42);
                                ctx.lineTo(cx + 14, cy - 14);
                                ctx.lineTo(cx + 4, cy - 18);
                                ctx.lineTo(cx + 38, cy + 34);
                                ctx.lineTo(cx + 15, cy + 24);
                                ctx.quadraticCurveTo(cx, cy + 2, cx - 15, cy + 24);
                                ctx.lineTo(cx - 38, cy + 34);
                                ctx.lineTo(cx - 7, cy - 22);
                                ctx.lineTo(cx - 14, cy - 26);
                                ctx.closePath();
                                ctx.fill();

                                ctx.fillStyle = "rgba(10, 12, 18, 0.30)";
                                ctx.beginPath();
                                ctx.moveTo(cx, cy - 42);
                                ctx.lineTo(cx + 14, cy - 14);
                                ctx.lineTo(cx + 4, cy - 18);
                                ctx.lineTo(cx + 38, cy + 34);
                                ctx.lineTo(cx + 12, cy + 12);
                                ctx.closePath();
                                ctx.fill();
                            }
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 28
                            text: "DEVX // OS"
                            font { family: Theme.fontMono; pixelSize: 13; bold: true; letterSpacing: 2 }
                            color: root.fg
                        }
                    }
                }

                // ---- 2. ЦЕНТРАЛЬНЫЕ СКУЛЬПТУРНЫЕ ГОРНЫЕ ЧАСЫ ----
                Item {
                    id: mountainClock
                    width: 500
                    height: 500
                    x: (centerShowcase.width - width) / 2
                    y: centerShowcase.axisY - (height / 2 + 12)
                    scale: (0.86 + 0.14 * root.reveal) * (1.0 + 0.008 * root.keyPulse)
                    opacity: root.reveal

                    Rectangle {
                        x: 102
                        y: 22
                        width: 158
                        height: 158
                        radius: 79
                        color: root.flash ? root.red : root.palAccentSoft
                        opacity: 0.18 + 0.24 * root.bassEnergy + 0.1 * root.keyPulse
                        scale: 1.0 + 0.08 * root.bassEnergy
                    }

                    Canvas {
                        id: clockArtCanvas
                        anchors.fill: parent
                        property bool errorFlash: root.flash
                        onErrorFlashChanged: requestPaint()
                        onWidthChanged: requestPaint()
                        onHeightChanged: requestPaint()

                        function traceClockSilhouette(ctx, cx, cy, sc) {
                            function px(x) { return cx + x * sc; }
                            function py(y) { return cy + y * sc; }

                            ctx.beginPath();
                            ctx.moveTo(px(-4), py(-202));
                            ctx.lineTo(px(14), py(-186));
                            ctx.lineTo(px(22), py(-192));
                            ctx.lineTo(px(58), py(-140));
                            ctx.lineTo(px(74), py(-132));
                            ctx.lineTo(px(96), py(-146));
                            ctx.lineTo(px(124), py(-126));
                            ctx.lineTo(px(138), py(-128));
                            ctx.lineTo(px(184), py(-76));
                            ctx.lineTo(px(208), py(-56));
                            ctx.lineTo(px(218), py(-46));
                            ctx.lineTo(px(244), py(-10));
                            ctx.lineTo(px(230), py(6));
                            ctx.bezierCurveTo(px(202), py(24), px(188), py(66), px(162), py(92));
                            ctx.bezierCurveTo(px(136), py(118), px(124), py(154), px(92), py(166));
                            ctx.bezierCurveTo(px(54), py(180), px(34), py(214), px(-4), py(214));
                            ctx.bezierCurveTo(px(-42), py(214), px(-64), py(176), px(-102), py(162));
                            ctx.bezierCurveTo(px(-138), py(148), px(-158), py(116), px(-186), py(92));
                            ctx.bezierCurveTo(px(-208), py(72), px(-214), py(42), px(-244), py(22));
                            ctx.lineTo(px(-234), py(-6));
                            ctx.lineTo(px(-212), py(-32));
                            ctx.lineTo(px(-204), py(-58));
                            ctx.lineTo(px(-186), py(-76));
                            ctx.lineTo(px(-178), py(-106));
                            ctx.lineTo(px(-150), py(-144));
                            ctx.lineTo(px(-104), py(-114));
                            ctx.lineTo(px(-84), py(-138));
                            ctx.lineTo(px(-70), py(-136));
                            ctx.lineTo(px(-48), py(-168));
                            ctx.lineTo(px(-38), py(-166));
                            ctx.lineTo(px(-18), py(-192));
                            ctx.closePath();
                        }

                        function drawPine(ctx, x, y, h, w, color) {
                            ctx.fillStyle = color;
                            var tiers = 4;
                            for (var t = 0; t < tiers; t++) {
                                var topY = y - h + (t * h * 0.22);
                                var botY = y - h * (0.48 - t * 0.16);
                                var halfW = w * (0.34 + t * 0.22);
                                ctx.beginPath();
                                ctx.moveTo(x, topY);
                                ctx.lineTo(x + halfW, botY);
                                ctx.lineTo(x - halfW, botY);
                                ctx.closePath();
                                ctx.fill();
                            }
                            ctx.fillRect(x - w * 0.08, y - h * 0.12, w * 0.16, h * 0.14);
                        }

                        onPaint: {
                            var ctx = getContext("2d");
                            ctx.clearRect(0, 0, width, height);
                            var cx = width / 2;
                            var cy = height / 2 + 12;
                            var sc = 0.96;

                            var sunX = cx - 88 * sc;
                            var sunY = cy - 166 * sc;
                            var sunR = 62 * sc;

                            ctx.save();
                            ctx.shadowColor = "rgba(0, 0, 0, 0.55)";
                            ctx.shadowBlur = 18;
                            ctx.shadowOffsetY = 6;
                            var sunGrad = ctx.createLinearGradient(sunX - sunR, sunY - sunR, sunX + sunR, sunY + sunR);
                            sunGrad.addColorStop(0, "#EBC986");
                            sunGrad.addColorStop(0.5, "#CFA55B");
                            sunGrad.addColorStop(1, "#9B7636");
                            ctx.fillStyle = sunGrad;
                            ctx.beginPath();
                            ctx.arc(sunX, sunY, sunR, 0, Math.PI * 2);
                            ctx.fill();
                            ctx.restore();

                            ctx.strokeStyle = "#F5DDA8";
                            ctx.lineWidth = 1.5;
                            ctx.beginPath();
                            ctx.arc(sunX, sunY, sunR - 0.5, 0, Math.PI * 2);
                            ctx.stroke();

                            ctx.save();
                            ctx.shadowColor = "rgba(0, 0, 0, 0.72)";
                            ctx.shadowBlur = 28;
                            ctx.shadowOffsetY = 12;
                            traceClockSilhouette(ctx, cx, cy, sc);
                            ctx.fillStyle = "#181B1F";
                            ctx.fill();
                            ctx.restore();

                            ctx.save();
                            traceClockSilhouette(ctx, cx, cy, sc);
                            ctx.clip();

                            var snowGrad = ctx.createLinearGradient(cx - 40, cy - 210, cx + 180, cy + 40);
                            snowGrad.addColorStop(0, "#E3DFD7");
                            snowGrad.addColorStop(0.6, "#CFC9BE");
                            snowGrad.addColorStop(1, "#B8B1A4");
                            ctx.fillStyle = snowGrad;
                            ctx.fillRect(0, 0, width, height);

                            ctx.fillStyle = "rgba(120, 114, 104, 0.14)";
                            ctx.beginPath();
                            ctx.moveTo(cx - 4 * sc, cy - 202 * sc);
                            ctx.lineTo(cx + 26 * sc, cy - 110 * sc);
                            ctx.lineTo(cx - 48 * sc, cy - 168 * sc);
                            ctx.closePath();
                            ctx.fill();

                            ctx.beginPath();
                            ctx.moveTo(cx + 96 * sc, cy - 146 * sc);
                            ctx.lineTo(cx + 112 * sc, cy - 60 * sc);
                            ctx.lineTo(cx + 184 * sc, cy - 76 * sc);
                            ctx.closePath();
                            ctx.fill();

                            var midGrad = ctx.createLinearGradient(cx + 20, cy - 40, cx + 220, cy + 80);
                            midGrad.addColorStop(0, "#7A7E82");
                            midGrad.addColorStop(1, "#53585D");
                            ctx.fillStyle = midGrad;
                            ctx.beginPath();
                            ctx.moveTo(cx + 20 * sc, cy + 10 * sc);
                            ctx.lineTo(cx + 76 * sc, cy - 32 * sc);
                            ctx.lineTo(cx + 104 * sc, cy - 14 * sc);
                            ctx.lineTo(cx + 148 * sc, cy - 48 * sc);
                            ctx.lineTo(cx + 188 * sc, cy - 22 * sc);
                            ctx.lineTo(cx + 224 * sc, cy - 42 * sc);
                            ctx.lineTo(cx + 250 * sc, cy + 90 * sc);
                            ctx.lineTo(cx + 20 * sc, cy + 90 * sc);
                            ctx.closePath();
                            ctx.fill();

                            var slateGrad = ctx.createLinearGradient(cx - 220, cy - 120, cx + 140, cy + 140);
                            slateGrad.addColorStop(0, "#383E44");
                            slateGrad.addColorStop(0.55, "#262A2F");
                            slateGrad.addColorStop(1, "#191C20");
                            ctx.fillStyle = slateGrad;
                            ctx.beginPath();
                            ctx.moveTo(cx - 255 * sc, cy + 30 * sc);
                            ctx.lineTo(cx - 150 * sc, cy - 144 * sc);
                            ctx.lineTo(cx - 104 * sc, cy - 114 * sc);
                            ctx.lineTo(cx - 64 * sc, cy - 86 * sc);
                            ctx.lineTo(cx - 22 * sc, cy - 64 * sc);
                            ctx.lineTo(cx + 18 * sc, cy - 26 * sc);
                            ctx.lineTo(cx + 68 * sc, cy + 8 * sc);
                            ctx.lineTo(cx + 116 * sc, cy + 44 * sc);
                            ctx.lineTo(cx + 178 * sc, cy + 72 * sc);
                            ctx.lineTo(cx + 150 * sc, cy + 160 * sc);
                            ctx.lineTo(cx - 220 * sc, cy + 160 * sc);
                            ctx.closePath();
                            ctx.fill();

                            ctx.strokeStyle = "rgba(255, 255, 255, 0.14)";
                            ctx.lineWidth = 1.5;
                            ctx.beginPath();
                            ctx.moveTo(cx - 150 * sc, cy - 144 * sc);
                            ctx.lineTo(cx - 64 * sc, cy - 86 * sc);
                            ctx.lineTo(cx - 22 * sc, cy - 64 * sc);
                            ctx.lineTo(cx + 68 * sc, cy + 8 * sc);
                            ctx.lineTo(cx + 178 * sc, cy + 72 * sc);
                            ctx.stroke();

                            var valleyGrad = ctx.createLinearGradient(cx, cy + 60, cx, cy + 220);
                            valleyGrad.addColorStop(0, "#15181C");
                            valleyGrad.addColorStop(1, "#0B0D10");
                            ctx.fillStyle = valleyGrad;
                            ctx.beginPath();
                            ctx.moveTo(cx - 250 * sc, cy + 72 * sc);
                            ctx.quadraticCurveTo(cx - 145 * sc, cy + 62 * sc, cx - 76 * sc, cy + 96 * sc);
                            ctx.quadraticCurveTo(cx + 10 * sc, cy + 124 * sc, cx + 112 * sc, cy + 86 * sc);
                            ctx.lineTo(cx + 240 * sc, cy + 48 * sc);
                            ctx.lineTo(cx + 240 * sc, cy + 230 * sc);
                            ctx.lineTo(cx - 250 * sc, cy + 230 * sc);
                            ctx.closePath();
                            ctx.fill();

                            var trees = [
                                { x: -34, y: 122, h: 42, w: 18 },
                                { x: -16, y: 128, h: 52, w: 22 },
                                { x: 4,   y: 132, h: 40, w: 17 },
                                { x: 24,  y: 136, h: 48, w: 20 },
                                { x: 46,  y: 132, h: 58, w: 24 },
                                { x: 68,  y: 126, h: 46, w: 19 },
                                { x: 92,  y: 122, h: 64, w: 26 },
                                { x: 116, y: 114, h: 52, w: 22 },
                                { x: 142, y: 102, h: 68, w: 28 },
                                { x: 168, y: 84,  h: 56, w: 23 },
                                { x: 192, y: 66,  h: 62, w: 25 },
                                { x: 214, y: 46,  h: 48, w: 20 }
                            ];
                            for (var i = 0; i < trees.length; i++) {
                                var tr = trees[i];
                                drawPine(ctx, cx + tr.x * sc, cy + tr.y * sc, tr.h * sc, tr.w * sc, "#0A0C0F");
                            }

                            ctx.textAlign = "center";
                            ctx.textBaseline = "middle";
                            ctx.font = "600 " + Math.round(30 * sc) + "px Georgia, serif";

                            ctx.fillStyle = "#1E2226";
                            ctx.fillText("12", cx - 2 * sc, cy - 134 * sc);

                            ctx.strokeStyle = "#2A2E33";
                            ctx.lineWidth = 2.2 * sc;
                            ctx.beginPath();
                            ctx.moveTo(cx - 56 * sc, cy - 132 * sc);
                            ctx.lineTo(cx - 50 * sc, cy - 120 * sc);
                            ctx.moveTo(cx + 52 * sc, cy - 132 * sc);
                            ctx.lineTo(cx + 46 * sc, cy - 120 * sc);
                            ctx.stroke();

                            ctx.fillStyle = "#1E2226";
                            ctx.fillText("3", cx + 148 * sc, cy - 12 * sc);

                            ctx.fillStyle = "#E4C482";
                            ctx.fillText("9", cx - 166 * sc, cy - 8 * sc);

                            ctx.fillStyle = "#E4C482";
                            ctx.fillText("6", cx - 10 * sc, cy + 168 * sc);

                            ctx.restore();

                            ctx.save();
                            traceClockSilhouette(ctx, cx, cy, sc);
                            var rimGrad = ctx.createLinearGradient(cx - 220, cy - 200, cx + 220, cy + 210);
                            if (root.flash) {
                                rimGrad.addColorStop(0, "#F43F5E");
                                rimGrad.addColorStop(1, "#FB7185");
                            } else {
                                rimGrad.addColorStop(0, "#F6DFAA");
                                rimGrad.addColorStop(0.35, "#C79E52");
                                rimGrad.addColorStop(0.7, "#8C692E");
                                rimGrad.addColorStop(1, "#E8C884");
                            }
                            ctx.strokeStyle = rimGrad;
                            ctx.lineWidth = 5.5 * sc;
                            ctx.lineJoin = "round";
                            ctx.stroke();

                            ctx.strokeStyle = "rgba(255, 245, 215, 0.38)";
                            ctx.lineWidth = 1.2 * sc;
                            ctx.stroke();
                            ctx.restore();
                        }
                    }

                    Item {
                        id: handsCenter
                        x: mountainClock.width / 2 - 2
                        y: mountainClock.height / 2 + 12

                        readonly property real secVal: root.now.getSeconds() + root.now.getMilliseconds() / 1000.0
                        readonly property real minVal: root.now.getMinutes() + secVal / 60.0
                        readonly property real hourVal: (root.now.getHours() % 12) + minVal / 60.0

                        Item {
                            rotation: handsCenter.hourVal * 30
                            Rectangle {
                                x: -4.5
                                y: -106
                                width: 9
                                height: 124
                                radius: 4.5
                                gradient: Gradient {
                                    GradientStop { position: 0.0; color: root.goldBright }
                                    GradientStop { position: 0.5; color: root.gold }
                                    GradientStop { position: 1.0; color: root.goldDark }
                                }
                                border.width: 1
                                border.color: "#5C4319"
                            }
                        }

                        Item {
                            rotation: handsCenter.minVal * 6
                            Rectangle {
                                x: -3.2
                                y: -148
                                width: 6.4
                                height: 172
                                radius: 3.2
                                gradient: Gradient {
                                    GradientStop { position: 0.0; color: root.goldBright }
                                    GradientStop { position: 0.5; color: root.gold }
                                    GradientStop { position: 1.0; color: root.goldDark }
                                }
                                border.width: 1
                                border.color: "#5C4319"
                            }
                        }

                        Item {
                            rotation: handsCenter.secVal * 6
                            Rectangle {
                                x: -1.1
                                y: -166
                                width: 2.2
                                height: 202
                                radius: 1.1
                                color: root.flash ? root.red : root.goldBright
                            }
                            Rectangle {
                                x: -4
                                y: 20
                                width: 8
                                height: 8
                                radius: 4
                                color: root.gold
                            }
                        }

                        Rectangle {
                            anchors.centerIn: parent
                            width: 22
                            height: 22
                            radius: 11
                            color: root.gold
                            border.width: 2
                            border.color: "#5C4319"

                            Rectangle {
                                anchors.centerIn: parent
                                width: 8
                                height: 8
                                radius: 4
                                color: root.goldBright
                            }
                        }
                    }
                }

                // ---- 3. ПРАВЫЕ DIGITAL ЧАСЫ (НЕ СИЛЬНО ВЫТЯНУТО, СТРОГО ПО ЦЕНТРУ КОНТЕЙНЕРА) ----
                Item {
                    id: rightDigitalModule
                    width: 264
                    height: 204
                    x: (centerShowcase.width / 2 + centerShowcase.sideOffset) - width / 2
                    y: centerShowcase.axisY - height / 2
                    opacity: root.uiAlpha
                    scale: 0.94 + 0.06 * root.uiAlpha

                    // Мягкое внешнее свечение
                    Rectangle {
                        anchors.centerIn: parent
                        width: parent.width + 18
                        height: parent.height + 18
                        radius: 44
                        color: root.flash ? root.red : root.palAccent
                        opacity: 0.22 + 0.16 * root.bassEnergy + 0.08 * root.keyPulse
                    }

                    Canvas {
                        id: digitalClockCanvas
                        anchors.fill: parent

                        readonly property string timeStr: Qt.formatTime(root.now, "hhmm")
                        property color accentCol: root.palAccent
                        property bool errorFlash: root.flash

                        onTimeStrChanged: requestPaint()
                        onAccentColChanged: requestPaint()
                        onErrorFlashChanged: requestPaint()
                        onWidthChanged: requestPaint()
                        onHeightChanged: requestPaint()

                        function roundRectPath(ctx, x, y, w, h, r) {
                            ctx.beginPath();
                            ctx.moveTo(x + r, y);
                            ctx.lineTo(x + w - r, y);
                            ctx.quadraticCurveTo(x + w, y, x + w, y + r);
                            ctx.lineTo(x + w, y + h - r);
                            ctx.quadraticCurveTo(x + w, y + h, x + w - r, y + h);
                            ctx.lineTo(x + r, y + h);
                            ctx.quadraticCurveTo(x, y + h, x, y + h - r);
                            ctx.lineTo(x, y + r);
                            ctx.quadraticCurveTo(x, y, x + r, y);
                            ctx.closePath();
                        }

                        onPaint: {
                            var ctx = getContext("2d");
                            ctx.clearRect(0, 0, width, height);

                            var radius = 36;
                            ctx.save();
                            roundRectPath(ctx, 1, 1, width - 2, height - 2, radius);
                            ctx.clip();

                            // Градиент карточки в палитре обоев/темы
                            var bgGrad = ctx.createLinearGradient(0, 0, width * 0.9, height);
                            if (root.flash) {
                                bgGrad.addColorStop(0.0, "#9F1239");
                                bgGrad.addColorStop(0.5, "#E11D48");
                                bgGrad.addColorStop(1.0, "#FDA4AF");
                            } else {
                                bgGrad.addColorStop(0.0, root.palAccentDeep);
                                bgGrad.addColorStop(0.45, root.palAccent);
                                bgGrad.addColorStop(1.0, root.palAccentSoft);
                            }
                            ctx.fillStyle = bgGrad;
                            ctx.fillRect(0, 0, width, height);

                            // Мягкий верхний свет
                            var topBloom = ctx.createRadialGradient(width * 0.62, height * 0.14, 6, width * 0.62, height * 0.18, width * 0.65);
                            topBloom.addColorStop(0.0, "rgba(255, 255, 255, 0.30)");
                            topBloom.addColorStop(1.0, "rgba(255, 255, 255, 0.0)");
                            ctx.fillStyle = topBloom;
                            ctx.fillRect(0, 0, width, height);

                            // Световая дуга в правом нижнем углу за минутами
                            var arcGrad = ctx.createRadialGradient(width * 0.85, height * 0.95, 12, width * 0.82, height * 0.88, width * 0.56);
                            arcGrad.addColorStop(0.0, "rgba(255, 255, 255, 0.34)");
                            arcGrad.addColorStop(0.75, "rgba(255, 255, 255, 0.18)");
                            arcGrad.addColorStop(1.0, "rgba(255, 255, 255, 0.0)");
                            ctx.fillStyle = arcGrad;
                            ctx.beginPath();
                            ctx.arc(width * 0.84, height * 0.94, width * 0.52, 0, Math.PI * 2);
                            ctx.fill();

                            // Естественные пропорции (не сильно вытянутые) + точное центрирование в контейнере
                            var hh = timeStr.slice(0, 2);
                            var mm = timeStr.slice(2, 4);

                            ctx.save();
                            ctx.translate(width / 2, height / 2);
                            ctx.scale(0.88, 1.04);

                            ctx.font = "900 102px 'Inter', 'SF Pro Display', 'Noto Sans', 'DejaVu Sans', sans-serif";
                            ctx.textBaseline = "alphabetic";
                            ctx.textAlign = "left";
                            ctx.lineJoin = "miter";
                            ctx.miterLimit = 3;

                            var mH = ctx.measureText(hh);
                            var mM = ctx.measureText(mm);
                            var gap = 5;
                            var totalW = mH.width + gap + mM.width;
                            var startX = -totalW / 2;

                            var asc = Math.max(mH.actualBoundingBoxAscent || 74, mM.actualBoundingBoxAscent || 74);
                            var desc = Math.max(mH.actualBoundingBoxDescent || 2, mM.actualBoundingBoxDescent || 2);
                            var baselineY = (asc - desc) / 2;

                            // Часы (HH): чёткий белый контур
                            ctx.fillStyle = "rgba(255, 255, 255, 0.08)";
                            ctx.fillText(hh, startX, baselineY);

                            ctx.strokeStyle = "#F8FAFF";
                            ctx.lineWidth = 2.2;
                            ctx.strokeText(hh, startX, baselineY);

                            // Минуты (MM): плотная белая заливка
                            ctx.fillStyle = "#F8FAFF";
                            ctx.fillText(mm, startX + mH.width + gap, baselineY);

                            ctx.restore();
                            ctx.restore();

                            // Стеклянная рамка по краю карточки
                            ctx.save();
                            roundRectPath(ctx, 1, 1, width - 2, height - 2, radius);
                            ctx.strokeStyle = "rgba(255, 255, 255, 0.28)";
                            ctx.lineWidth = 1.4;
                            ctx.stroke();
                            ctx.restore();
                        }
                    }

                    // Компактная плашка с датой и секундами (без cava // standby)
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: parent.height + 14
                        width: 224
                        height: 34
                        radius: 10
                        color: root.palSurface
                        border.width: 1
                        border.color: root.palBorder

                        Row {
                            anchors.centerIn: parent
                            spacing: 8

                            Lb {
                                px: 11
                                color: root.fg
                                text: Qt.locale("en_US").toString(root.now, "ddd · dd MMM")
                            }

                            Lb {
                                px: 11
                                color: root.palAccentSoft
                                text: ":" + Qt.formatTime(root.now, "ss")
                            }
                        }
                    }
                }
            }

            // =====================================================================
            // КАПСУЛА ПАРОЛЯ + ПОДСКАЗКА + КНОПКИ ПИТАНИЯ
            // =====================================================================
            Column {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 632
                spacing: 12
                opacity: root.uiAlpha

                Rectangle {
                    id: passCapsule
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 400
                    height: 44
                    radius: 12
                    color: root.palSurface
                    scale: 1.0 + 0.012 * root.keyPulse
                    border.width: 1
                    border.color: root.flash || root.auth.fail
                                  ? root.red
                                  : (root.auth.busy
                                     ? root.palAccentSoft
                                     : (root.auth.buffer.length > 0 ? root.palAccent : root.palBorder))
                    Behavior on border.color { ColorAnimation { duration: 140 } }

                    Rectangle {
                        anchors.left: parent.left
                        anchors.leftMargin: 16
                        anchors.verticalCenter: parent.verticalCenter
                        width: 8; height: 8; radius: 4
                        color: root.flash || root.auth.fail
                               ? root.red
                               : (root.auth.buffer.length > 0 || root.auth.busy ? root.palAccentSoft : root.palBorder)
                    }

                    Row {
                        anchors.centerIn: parent
                        spacing: 7
                        visible: root.auth.buffer.length > 0

                        Repeater {
                            model: Math.min(root.auth.buffer.length, 20)
                            delegate: Rectangle {
                                required property int index
                                readonly property bool isLast: index === Math.min(root.auth.buffer.length, 20) - 1
                                width: isLast ? 8.5 + 2 * root.keyPulse : 7.5
                                height: isLast ? 8.5 + 2 * root.keyPulse : 7.5
                                radius: width / 2
                                anchors.verticalCenter: parent.verticalCenter
                                color: root.flash || root.auth.fail
                                       ? root.red
                                       : (isLast ? "#FFFFFF" : root.palAccentSoft)
                            }
                        }
                    }

                    Lb {
                        anchors.centerIn: parent
                        px: 11
                        visible: root.auth.buffer.length === 0
                        color: root.grey
                        text: root.auth.busy ? "verifying passkey..." : "enter passkey"
                    }

                    Lb {
                        anchors.right: parent.right
                        anchors.rightMargin: 16
                        anchors.verticalCenter: parent.verticalCenter
                        px: 10
                        color: root.auth.buffer.length > 0 ? root.palAccentSoft : root.grey
                        text: root.auth.buffer.length > 0
                              ? (root.auth.buffer.length < 10 ? "0" + root.auth.buffer.length : String(root.auth.buffer.length))
                              : "LOCK"
                    }
                }

                Lb {
                    anchors.horizontalCenter: parent.horizontalCenter
                    px: 12
                    color: root.flash || root.auth.fail
                           ? root.red
                           : (root.auth.leaving || root.auth.busy || root.pm >= 0 ? root.palAccentSoft : root.grey)
                    text: root.auth.leaving
                          ? "access granted · welcome"
                          : root.auth.busy
                            ? "authenticating…"
                            : root.auth.fail
                              ? (root.auth.errorMsg || "denied · try again")
                              : root.pm >= 0
                                ? ("enter · " + root.powerActions[root.pm].t + "      ←→ · select      ↓ · back")
                                : root.auth.buffer.length > 0
                                  ? "enter · unlock      esc · clear"
                                  : "type password      ↑ · power menu"
                }

                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 12

                    Repeater {
                        model: root.powerActions
                        delegate: Rectangle {
                            required property var modelData
                            required property int index
                            readonly property bool active: root.pm === index || ma.containsMouse
                            width: 112
                            height: 28
                            radius: 7
                            color: active ? root.palBorder : root.palSurface
                            border.width: 1
                            border.color: active ? root.palAccentSoft : root.palBorder

                            Lb {
                                anchors.centerIn: parent
                                px: 10
                                color: active ? "#FFFFFF" : root.grey
                                text: modelData.t
                            }

                            MouseArea {
                                id: ma
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: modelData.go()
                            }
                        }
                    }
                }
            }

            // =====================================================================
            // ЛИРИКА ПЕСЕН НАД CAVA-ПЛЕЕРОМ
            // =====================================================================
            Item {
                id: lyricsContainer
                width: 880
                height: 128
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: cavaDock.top
                anchors.bottomMargin: 12
                visible: root.mediaActive && (root.lyricCurr !== "" || root.mediaTitle !== "")
                opacity: root.uiAlpha

                Rectangle {
                    anchors.fill: parent
                    radius: 16
                    color: Qt.rgba(root.palSurface.r, root.palSurface.g, root.palSurface.b, 0.62)
                    border.width: 1
                    border.color: Qt.rgba(root.palAccent.r, root.palAccent.g, root.palAccent.b, 0.26)
                }

                Column {
                    anchors.centerIn: parent
                    width: parent.width - 48
                    spacing: 5

                    // Название трека и исполнителя
                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 8

                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 6; height: 6; radius: 3
                            color: root.mediaPlaying ? root.palAccentSoft : root.grey
                        }

                        Text {
                            text: (root.mediaArtist !== "" ? (root.mediaArtist + " — ") : "") + root.mediaTitle
                            font { family: Theme.fontMono; pixelSize: 11; letterSpacing: 1.1 }
                            color: root.palAccentSoft
                            elide: Text.ElideRight
                            maximumLineCount: 1
                        }
                    }

                    // Предыдущая строка лирики
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        text: root.lyricPrev
                        visible: root.lyricPrev !== ""
                        font { family: Theme.fontSans || Theme.fontMono; pixelSize: 13 }
                        color: root.grey
                        opacity: 0.55
                        elide: Text.ElideRight
                        maximumLineCount: 1
                    }

                    // Активная текущая строка лирики
                    Text {
                        id: activeLyricText
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        text: root.lyricCurr !== "" ? root.lyricCurr : "♪"
                        font { family: Theme.fontSans || Theme.fontMono; pixelSize: 19; bold: true }
                        color: "#FFFFFF"
                        elide: Text.ElideRight
                        maximumLineCount: 1

                        Behavior on text {
                            SequentialAnimation {
                                NumberAnimation { target: activeLyricText; property: "opacity"; to: 0.25; duration: 75 }
                                PropertyAction { target: activeLyricText; property: "text" }
                                NumberAnimation { target: activeLyricText; property: "opacity"; to: 1.0; duration: 150; easing.type: Easing.OutCubic }
                            }
                        }
                    }

                    // Следующая строка лирики
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        text: root.lyricNext
                        visible: root.lyricNext !== ""
                        font { family: Theme.fontSans || Theme.fontMono; pixelSize: 13 }
                        color: root.grey
                        opacity: 0.55
                        elide: Text.ElideRight
                        maximumLineCount: 1
                    }
                }
            }

            // =====================================================================
            // СИММЕТРИЧНЫЙ CAVA АУДИО-ВИЗУАЛИЗАТОР В НИЖНЕЙ ЧАСТИ ЭКРАНА
            // =====================================================================
            Item {
                id: cavaDock
                width: 960
                height: 92
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 28
                opacity: root.uiAlpha

                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    width: parent.width
                    height: 1
                    color: root.palAccent
                    opacity: 0.45
                }

                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 4
                    spacing: 6

                    Repeater {
                        model: root.cavaCount
                        delegate: Item {
                            required property int index
                            readonly property int distFromCenter: Math.abs(index - (root.cavaCount / 2 - 0.5))
                            readonly property int freqIdx: Math.min(root.cavaCount - 1, Math.floor(distFromCenter * 1.85))
                            readonly property real rawVal: root.cavaBars[freqIdx] || 0
                            readonly property real idleVal: 0.08 + 0.07 * Math.sin(root.idlePhase + distFromCenter * 0.35)
                            readonly property real norm: root.cavaHasAudio ? Math.max(0.05, rawVal) : idleVal

                            width: 12
                            height: 80

                            Rectangle {
                                anchors.bottom: parent.bottom
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: 8
                                height: Math.max(4, parent.height * parent.norm)
                                radius: 4
                                gradient: Gradient {
                                    GradientStop { position: 0.0; color: "#FFFFFF" }
                                    GradientStop { position: 0.35; color: root.palAccentSoft }
                                    GradientStop { position: 1.0; color: root.palAccentDeep }
                                }
                                opacity: root.cavaHasAudio ? 0.94 : 0.45
                            }

                            Rectangle {
                                anchors.horizontalCenter: parent.horizontalCenter
                                y: parent.height - Math.max(4, parent.height * parent.norm) - 6
                                width: 8
                                height: 2.5
                                radius: 1.25
                                color: "#FFFFFF"
                                opacity: root.cavaHasAudio ? 0.85 : 0.25
                            }
                        }
                    }
                }
            }
        }
    }
}
