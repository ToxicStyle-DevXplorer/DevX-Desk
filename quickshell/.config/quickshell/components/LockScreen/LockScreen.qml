import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pam
import "../../theme"
import "../../services"

WlSessionLock {
    id: sessionLock

    locked: SystemState.locked === true

    onLockedChanged: {
        if (locked) {
            authState.reset();
        }
    }

    Timer {
        id: pamWatchdog
        interval: 8000
        repeat: false
        onTriggered: {
            if (authState.busy) {
                pam.abort();
                authState.busy = false;
                authState.passwordBuffer = "";
                authState.fail = true;
                authState.errorMsg = "pam timeout";
                authState.authFailed();
            }
        }
    }

    PamContext {
        id: pam
        configDirectory: "/etc/pam.d"
        config: "system-auth"
        user: Quickshell.env("USER") || "noname"

        onPamMessage: {
            console.log("[LockScreen] PAM message:", message, "required:", responseRequired, "isError:", messageIsError);
            if (messageIsError && message !== "") {
                authState.errorMsg = message;
            }
            if (responseRequired) {
                respond(authState.passwordBuffer);
            }
        }

        onCompleted: (result) => {
            pamWatchdog.stop();
            console.log("[LockScreen] PAM completed:", result);
            authState.busy = false;
            if (result === PamResult.Success) {
                authState.passwordBuffer = "";
                authState.ok = true;
                unlockTimer.restart();
            } else {
                authState.passwordBuffer = "";
                authState.fail = true;
                if (authState.errorMsg === "") {
                    authState.errorMsg = "denied · try again";
                }
                authState.authFailed();
            }
        }

        onError: (err) => {
            pamWatchdog.stop();
            console.error("[LockScreen] PAM error:", err, PamError.toString(err));
            authState.busy = false;
            authState.passwordBuffer = "";
            authState.fail = true;
            authState.errorMsg = "PAM: " + PamError.toString(err);
            authState.authFailed();
        }
    }

    Timer {
        id: unlockTimer
        interval: 420
        repeat: false
        onTriggered: SystemState.locked = false
    }

    QtObject {
        id: authState
        property string passwordBuffer: ""
        property string errorMsg: ""
        property bool busy: false
        property bool ok: false
        property bool fail: false
        property date now: new Date()
        property string hostName: "NonameArch"

        signal authFailed()
        signal lockOpened()

        function reset() {
            passwordBuffer = "";
            errorMsg = "";
            busy = false;
            ok = false;
            fail = false;
            now = new Date();
            lockOpened();
        }

        function submit() {
            if (busy || ok) return;
            if (passwordBuffer.length === 0) {
                fail = true;
                errorMsg = "type password";
                authFailed();
                return;
            }
            busy = true;
            fail = false;
            errorMsg = "";
            console.log("[LockScreen] Submitting PAM for:", pam.user);
            pamWatchdog.restart();
            let started = pam.start();
            if (started === false) {
                pamWatchdog.stop();
                busy = false;
                passwordBuffer = "";
                fail = true;
                errorMsg = "PAM START FAILED";
                authFailed();
            }
        }
    }

    Process {
        id: hostProc
        command: ["uname", "-n"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                let h = text.trim();
                if (h !== "") authState.hostName = h;
            }
        }
    }

    Timer {
        interval: 500
        running: sessionLock.locked
        repeat: true
        triggeredOnStart: true
        onTriggered: authState.now = new Date()
    }

    WlSessionLockSurface {
        id: root
        color: Theme.bgBase

        readonly property color bg: Theme.bgBase
        readonly property color s2: Theme.bgElevated
        readonly property color s3: Theme.borderDefault
        readonly property color mute: Theme.borderActive
        readonly property color grey: Theme.textSecondary
        readonly property color fg: Theme.textPrimary
        readonly property color red: "#F43F5E"
        readonly property color accent: Theme.accentPrimary

        property bool blink: true
        Timer {
            running: sessionLock.locked
            repeat: true
            interval: 500
            onTriggered: root.blink = !root.blink
        }

        // ---- Поэтапное включение приборки ----
        property real knurl: 0
        property real test: 0
        property real face: 0
        property int step: 0
        property bool flash: false

        SequentialAnimation {
            id: bootSequence
            running: false
            PropertyAction { target: root; property: "knurl"; value: 0 }
            PropertyAction { target: root; property: "test"; value: 0 }
            PropertyAction { target: root; property: "face"; value: 0 }
            PropertyAction { target: root; property: "step"; value: 0 }
            PauseAnimation { duration: 180 }
            NumberAnimation { target: root; property: "knurl"; to: 1; duration: 520; easing.type: Easing.InOutSine }
            PropertyAction { target: root; property: "step"; value: 1 }
            NumberAnimation { target: root; property: "test"; to: 1; duration: 480; easing.type: Easing.OutCubic }
            PropertyAction { target: root; property: "step"; value: 2 }
            PauseAnimation { duration: 90 }
            NumberAnimation { target: root; property: "test"; to: 0; duration: 440; easing.type: Easing.InOutCubic }
            PropertyAction { target: root; property: "step"; value: 3 }
            NumberAnimation { target: root; property: "face"; to: 1; duration: 380; easing.type: Easing.OutQuart }
            PropertyAction { target: root; property: "step"; value: 4 }
        }

        SequentialAnimation {
            id: deniedAnim
            loops: 3
            PropertyAction { target: root; property: "flash"; value: true }
            PauseAnimation { duration: 100 }
            PropertyAction { target: root; property: "flash"; value: false }
            PauseAnimation { duration: 80 }
        }

        // ---- Тахометр (32 глифа) ----
        readonly property int n: 32
        property real wave: 0
        NumberAnimation on wave {
            running: authState.busy
            from: 0
            to: 1
            duration: 600
            loops: Animation.Infinite
        }

        readonly property real level: authState.ok
                                      ? 1
                                      : (authState.busy ? 0.94 : Math.max(test, Math.min(authState.passwordBuffer.length / n, 1)))
        property real needle: level
        Behavior on needle {
            enabled: root.step >= 3
            SpringAnimation { spring: 4; damping: 0.26; epsilon: 0.002 }
        }
        function deg(v) { return -84 + 168 * v; }

        // ---- Внешнее кольцо питания (↑ для выбора, ←→, Enter) ----
        readonly property var powerActions: [
            { t: "sleep",     a: 37, go: () => SystemState.runPowerAction("suspend") },
            { t: "reboot",    a: 52, go: () => SystemState.runPowerAction("reboot") },
            { t: "power off", a: 68, go: () => SystemState.runPowerAction("poweroff") }
        ]
        property int pm: -1

        function handleKey(e) {
            if (pm >= 0) {
                if (e.key === Qt.Key_Left || e.key === Qt.Key_Right) {
                    let d = e.key === Qt.Key_Right ? 1 : -1;
                    pm = Math.max(0, Math.min(powerActions.length - 1, pm + d));
                } else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) {
                    let p = powerActions[pm];
                    pm = -1;
                    p.go();
                } else if (e.key === Qt.Key_Down || e.key === Qt.Key_Escape) {
                    pm = -1;
                } else if (e.key !== Qt.Key_Up) {
                    pm = -1;
                    return false;
                }
                return true;
            }
            if (e.key === Qt.Key_Up) {
                pm = 0;
                return true;
            }
            return false;
        }

        function trySubmit() {
            if (authState.busy || authState.ok) return;
            authState.submit();
        }

        Connections {
            target: authState
            function onLockOpened() {
                root.pm = -1;
                bootSequence.restart();
                pwd.forceActiveFocus();
                focusRetryTimer.restart();
            }
            function onAuthFailed() {
                deniedAnim.restart();
                pwd.forceActiveFocus();
                focusRetryTimer.restart();
            }
            function onPasswordBufferChanged() {
                if (pwd.text !== authState.passwordBuffer) {
                    pwd.text = authState.passwordBuffer;
                }
            }
        }

        Component.onCompleted: {
            bootSequence.restart();
            pwd.forceActiveFocus();
            focusRetryTimer.restart();
        }

        onVisibleChanged: {
            if (visible) {
                pwd.forceActiveFocus();
                focusRetryTimer.restart();
            }
        }

        // ---- Корневой FocusScope + невидимый TextInput для надёжного захвата клавиатуры в Wayland ----
        FocusScope {
            id: keyCapture
            anchors.fill: parent
            focus: true
            enabled: !authState.busy && !authState.ok

            TextInput {
                id: pwd
                width: 1
                height: 1
                opacity: 0
                focus: true
                enabled: !authState.busy && !authState.ok
                echoMode: TextInput.Password
                inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase

                onTextChanged: {
                    if (authState.busy || authState.ok) return;
                    if (text !== authState.passwordBuffer) {
                        authState.passwordBuffer = text;
                        authState.fail = false;
                        authState.errorMsg = "";
                    }
                }

                onAccepted: root.trySubmit()

                Keys.onReturnPressed: (e) => {
                    root.trySubmit();
                    e.accepted = true;
                }

                Keys.onEnterPressed: (e) => {
                    root.trySubmit();
                    e.accepted = true;
                }

                Keys.onPressed: (e) => {
                    if (root.handleKey(e)) {
                        e.accepted = true;
                    } else if (e.key === Qt.Key_Escape) {
                        authState.passwordBuffer = "";
                        authState.fail = false;
                        authState.errorMsg = "";
                        e.accepted = true;
                    }
                }
            }

            // Резервный перехват, если фокус временно на FocusScope, а не на TextInput
            Keys.onPressed: (e) => {
                if (!pwd.activeFocus) {
                    pwd.forceActiveFocus();
                }
                if (root.handleKey(e)) {
                    e.accepted = true;
                    return;
                }
                if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) {
                    root.trySubmit();
                    e.accepted = true;
                    return;
                }
                if (e.key === Qt.Key_Escape) {
                    authState.passwordBuffer = "";
                    authState.fail = false;
                    authState.errorMsg = "";
                    e.accepted = true;
                    return;
                }
                if (e.key === Qt.Key_Backspace) {
                    if (e.modifiers & Qt.ControlModifier) {
                        authState.passwordBuffer = "";
                    } else if (authState.passwordBuffer.length > 0) {
                        authState.passwordBuffer = authState.passwordBuffer.slice(0, -1);
                    }
                    authState.fail = false;
                    authState.errorMsg = "";
                    e.accepted = true;
                    return;
                }
                if (e.text && e.text.length > 0 &&
                    !(e.modifiers & Qt.ControlModifier) &&
                    !(e.modifiers & Qt.AltModifier) &&
                    !(e.modifiers & Qt.MetaModifier)) {
                    let code = e.text.charCodeAt(0);
                    if (code >= 32 && code !== 127) {
                        authState.passwordBuffer += e.text;
                        authState.fail = false;
                        authState.errorMsg = "";
                        e.accepted = true;
                    }
                }
            }
        }

        Timer {
            id: focusRetryTimer
            interval: 60
            repeat: false
            onTriggered: {
                if (sessionLock.locked) {
                    pwd.forceActiveFocus();
                }
            }
        }

        Timer {
            interval: 120
            running: sessionLock.locked && !pwd.activeFocus
            repeat: true
            onTriggered: pwd.forceActiveFocus()
        }

        // ---- Переиспользуемые компоненты ----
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

        component Arc: Item {
            id: arc
            property string text
            property real r
            property real a: 0
            property real px: 12
            property color color: root.grey
            property bool button: false
            property int hov: 0
            signal hit()
            readonly property string up: text.toUpperCase()
            FontMetrics {
                id: fm
                font { family: Theme.fontMono; pixelSize: arc.px }
            }
            readonly property real adv: fm.advanceWidth("M") + px * 0.14
            Repeater {
                model: arc.up.split("")
                delegate: Text {
                    required property string modelData
                    required property int index
                    readonly property real b: arc.a + (index + 0.5 - arc.up.length / 2) * arc.adv / arc.r * 180 / Math.PI
                    x: arc.r * Math.sin(b * Math.PI / 180) - width / 2
                    y: -arc.r * Math.cos(b * Math.PI / 180) - height / 2
                    rotation: b
                    text: modelData
                    font { family: Theme.fontMono; pixelSize: arc.px }
                    color: arc.button && arc.hov > 0 ? root.fg : arc.color
                    MouseArea {
                        x: (parent.width - arc.adv) / 2
                        y: -8
                        width: arc.adv
                        height: parent.height + 16
                        enabled: arc.button
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onContainsMouseChanged: arc.hov += containsMouse ? 1 : -1
                        onClicked: arc.hit()
                    }
                }
            }
        }

        component Polar: Rectangle {
            property real a
            property real r
            x: r * Math.sin(a * Math.PI / 180) - width / 2
            y: -r * Math.cos(a * Math.PI / 180) - height / 2
            rotation: a
        }

        component DotGlyph: Item {
            id: dg
            property string ch: "0"
            property real dot: 10
            property real gap: 4
            property color color: root.fg
            readonly property var map: ({
                "0": [0,1,1,1,0, 1,0,0,0,1, 1,0,0,1,1, 1,0,1,0,1, 1,1,0,0,1, 1,0,0,0,1, 0,1,1,1,0],
                "1": [0,0,1,0,0, 0,1,1,0,0, 0,0,1,0,0, 0,0,1,0,0, 0,0,1,0,0, 0,0,1,0,0, 0,1,1,1,0],
                "2": [0,1,1,1,0, 1,0,0,0,1, 0,0,0,0,1, 0,0,1,1,0, 0,1,0,0,0, 1,0,0,0,0, 1,1,1,1,1],
                "3": [0,1,1,1,0, 1,0,0,0,1, 0,0,0,0,1, 0,0,1,1,0, 0,0,0,0,1, 1,0,0,0,1, 0,1,1,1,0],
                "4": [0,0,0,1,0, 0,0,1,1,0, 0,1,0,1,0, 1,0,0,1,0, 1,1,1,1,1, 0,0,0,1,0, 0,0,0,1,0],
                "5": [1,1,1,1,1, 1,0,0,0,0, 1,1,1,1,0, 0,0,0,0,1, 0,0,0,0,1, 1,0,0,0,1, 0,1,1,1,0],
                "6": [0,1,1,1,0, 1,0,0,0,0, 1,0,0,0,0, 1,1,1,1,0, 1,0,0,0,1, 1,0,0,0,1, 0,1,1,1,0],
                "7": [1,1,1,1,1, 0,0,0,0,1, 0,0,0,1,0, 0,0,1,0,0, 0,1,0,0,0, 0,1,0,0,0, 0,1,0,0,0],
                "8": [0,1,1,1,0, 1,0,0,0,1, 1,0,0,0,1, 0,1,1,1,0, 1,0,0,0,1, 1,0,0,0,1, 0,1,1,1,0],
                "9": [0,1,1,1,0, 1,0,0,0,1, 1,0,0,0,1, 0,1,1,1,1, 0,0,0,0,1, 0,0,0,0,1, 0,1,1,1,0],
                ":": [0,0,0,0,0, 0,0,1,0,0, 0,0,1,0,0, 0,0,0,0,0, 0,0,1,0,0, 0,0,1,0,0, 0,0,0,0,0]
            })
            readonly property var bits: map[ch] || map["0"]
            readonly property int cols: ch === ":" ? 3 : 5
            width: cols * dot + (cols - 1) * gap
            height: 7 * dot + 6 * gap

            Repeater {
                model: dg.cols * 7
                delegate: Rectangle {
                    required property int index
                    readonly property int c: index % dg.cols
                    readonly property int r: Math.floor(index / dg.cols)
                    readonly property int srcCol: dg.ch === ":" ? (c + 1) : c
                    x: c * (dg.dot + dg.gap)
                    y: r * (dg.dot + dg.gap)
                    width: dg.dot
                    height: dg.dot
                    radius: dg.dot / 2
                    color: dg.color
                    visible: dg.bits[r * 5 + srcCol] === 1
                }
            }
        }

        // ---- Виртуальный холст 1920×1080 ----
        Item {
            id: stage
            readonly property real s: Math.min(root.width / 1920, root.height / 1080)
            width: s > 0 ? root.width / s : 1920
            height: s > 0 ? root.height / s : 1080
            scale: s > 0 ? s : 1
            transformOrigin: Item.TopLeft
            opacity: authState.ok ? 0 : 1
            Behavior on opacity { NumberAnimation { duration: 360; easing.type: Easing.OutCubic } }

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
                }
            }

            MultiEffect {
                anchors.fill: bgSource
                anchors.margins: -24
                source: bgSource
                blurEnabled: true
                blurMax: 32
                blur: 0.55
                visible: wallBgImage.status === Image.Ready
                opacity: wallBgImage.status === Image.Ready ? 0.14 : 0.0
            }

            Canvas {
                anchors.fill: parent
                opacity: 0.22 * root.face
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()
                onPaint: {
                    var ctx = getContext("2d");
                    ctx.clearRect(0, 0, width, height);
                    ctx.fillStyle = root.s2;
                    var step = 32;
                    for (var y = 16; y < height; y += step) {
                        for (var x = 16; x < width; x += step) {
                            ctx.beginPath();
                            ctx.arc(x, y, 1.5, 0, Math.PI * 2);
                            ctx.fill();
                        }
                    }
                }
            }

            MouseArea {
                anchors.fill: parent
                onClicked: pwd.forceActiveFocus()
            }

            // ---- ДИСК-ПРИБОРКА В НИЖНЕЙ ЧАСТИ ЭКРАНА ----
            Item {
                id: dial
                x: stage.width / 2
                y: stage.height

                Repeater {
                    model: 240
                    delegate: Polar {
                        required property int index
                        readonly property real d: root.knurl - ((index * 1.5) % 360 + 450) % 360 / 180
                        a: index * 1.5
                        r: 760
                        width: 2.5
                        height: 22
                        visible: d >= 0 || root.knurl >= 1
                        color: d < 0.06 && root.knurl < 1 ? root.fg : root.mute
                    }
                }

                Rectangle {
                    x: -2.5; y: -808
                    width: 5; height: 24; radius: 2.5
                    color: root.fg
                    opacity: root.knurl
                }
                Arc {
                    r: 860
                    px: 11
                    color: root.mute
                    opacity: root.face
                    text: "↑ · POWER      ESC · CLEAR      ENTER · UNLOCK"
                }

                Repeater {
                    model: ["dial", "glyph", "needle", "auth"]
                    delegate: Arc {
                        required property string modelData
                        required property int index
                        readonly property bool done: root.step > index
                        r: 845
                        a: -76 + index * 13
                        visible: root.step >= index
                        opacity: done || root.blink ? 1 : 0.4
                        text: "0" + (index + 1) + " " + modelData + " · " + (done ? (index === 3 ? "ready" : "ok") : "··")
                    }
                }

                Arc { r: 845; a: -22; color: root.mute; opacity: root.face; text: authState.hostName }
                Arc { r: 845; a: 22; color: root.mute; opacity: root.face; text: SystemState.layout || "EN" }

                Repeater {
                    model: root.powerActions
                    delegate: Arc {
                        required property var modelData
                        required property int index
                        r: 845
                        a: modelData.a
                        button: true
                        color: root.pm === index ? root.fg : root.grey
                        opacity: root.face
                        text: modelData.t
                        onHit: modelData.go()
                    }
                }

                Polar {
                    a: root.powerActions[Math.max(0, root.pm)].a
                    r: 885
                    width: 4
                    height: 16
                    radius: 2
                    color: root.fg
                    opacity: root.pm >= 0 ? 1 : 0
                    Behavior on a { SpringAnimation { spring: 5; damping: 0.35 } }
                    Behavior on opacity { NumberAnimation { duration: 150 } }
                }

                Repeater {
                    model: root.n
                    delegate: Polar {
                        required property int index
                        readonly property bool lit: index < Math.round(root.needle * root.n)
                        readonly property bool dip: authState.busy && Math.abs(index - root.wave * root.n) < 2
                        a: root.deg((index + 0.5) / root.n)
                        r: 610
                        width: 10
                        height: 36
                        radius: 5
                        visible: root.step >= 1 || root.test > 0
                        color: root.flash ? root.red : (lit && !dip ? root.fg : root.s3)
                        Behavior on color { ColorAnimation { duration: 90 } }
                    }
                }

                Repeater {
                    model: 5
                    delegate: Lb {
                        required property int index
                        readonly property real a: root.deg(index / 4) * Math.PI / 180
                        x: 658 * Math.sin(a) - width / 2
                        y: -658 * Math.cos(a) - height / 2
                        px: 13
                        text: String(index * root.n / 4)
                        opacity: root.face
                    }
                }

                Repeater {
                    model: 60
                    delegate: Polar {
                        required property int index
                        a: root.deg(index / 59)
                        r: 320
                        width: 5
                        height: 5
                        radius: 2.5
                        opacity: root.knurl
                        color: index === authState.now.getSeconds()
                               ? root.fg
                               : (index < authState.now.getSeconds() ? root.mute : root.s2)
                    }
                }

                Item {
                    rotation: root.deg(root.needle + (authState.busy ? 0.015 * Math.sin(root.wave * 4 * Math.PI) : 0))
                    opacity: root.step >= 1 ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 200 } }
                    Rectangle {
                        x: -2
                        y: -578
                        width: 4
                        height: 230
                        radius: 2
                        color: root.fg
                        Rectangle { width: 4; height: 44; radius: 2; color: root.red }
                    }
                }

                Rectangle {
                    x: -8; y: -200
                    width: 16; height: 16; radius: 8
                    color: root.red
                    opacity: 1 - root.face
                }

                Row {
                    id: clockRow
                    x: -width / 2
                    y: -266
                    spacing: 12
                    opacity: root.face

                    readonly property string hh: Qt.formatTime(authState.now, "hh")
                    readonly property string mm: Qt.formatTime(authState.now, "mm")

                    DotGlyph { ch: clockRow.hh.charAt(0); dot: 10; gap: 4; color: root.fg }
                    DotGlyph { ch: clockRow.hh.charAt(1); dot: 10; gap: 4; color: root.fg }
                    DotGlyph { ch: ":"; dot: 10; gap: 4; color: root.fg; opacity: root.blink ? 1.0 : 0.2 }
                    DotGlyph { ch: clockRow.mm.charAt(0); dot: 10; gap: 4; color: root.fg }
                    DotGlyph { ch: clockRow.mm.charAt(1); dot: 10; gap: 4; color: root.fg }
                }

                Lb {
                    x: -width / 2
                    y: -134
                    px: 12
                    text: Qt.locale("en_US").toString(authState.now, "ddd · d MMM")
                    opacity: root.face
                }

                Text {
                    x: -width / 2
                    y: -102
                    opacity: root.face
                    text: Quickshell.env("USER") || "noname"
                    font { family: Theme.fontMono; pixelSize: 22; bold: true }
                    color: root.fg
                }

                Lb {
                    x: -width / 2
                    y: -56
                    px: 12
                    opacity: root.face
                    color: root.flash || authState.fail ? root.red : root.grey
                    text: authState.ok
                          ? "welcome"
                          : authState.busy
                            ? "ignition…"
                            : authState.fail
                              ? (authState.errorMsg || "denied · try again")
                              : root.pm >= 0
                                ? ("enter · " + root.powerActions[root.pm].t + "      ↓ · back")
                                : authState.passwordBuffer.length > 0
                                  ? (authState.passwordBuffer.length + " · enter to unlock")
                                  : "type password"
                }
            }

            // Верхний левый угол
            Column {
                x: 44
                y: 36
                spacing: 6
                opacity: root.face

                Text {
                    text: "DEVX // GLYPH"
                    font { family: Theme.fontMono; pixelSize: 22; bold: true; letterSpacing: 2.2 }
                    color: root.fg
                }

                Lb { px: 11; text: "lockscreen" }
            }

            // Верхний правый угол: CAPS, BAT, LAYOUT
            Row {
                anchors { right: parent.right; rightMargin: 44 }
                y: 40
                spacing: 24
                opacity: root.face

                Row {
                    spacing: 8
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 8; height: 8; radius: 4
                        color: SystemState.capsLockOn ? "#FACC15" : root.s3
                    }
                    Lb {
                        px: 11
                        text: "caps"
                        color: SystemState.capsLockOn ? "#FACC15" : root.grey
                    }
                }

                Row {
                    visible: SystemState.hasBattery
                    spacing: 8
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 8; height: 8; radius: 4
                        color: SystemState.batteryPercent <= 20 ? root.red : "#22C55E"
                    }
                    Lb {
                        px: 11
                        text: SystemState.batteryPercent + "%"
                        color: root.fg
                    }
                }

                Row {
                    spacing: 8
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 8; height: 8; radius: 4
                        color: root.accent
                    }
                    Lb {
                        px: 11
                        text: SystemState.layout || "EN"
                        color: root.fg
                    }
                }
            }
        }
    }
}
