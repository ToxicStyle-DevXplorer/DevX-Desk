// =========================================================================
// [UI] DEVX VAULTLAB — TAB 1: KEY FORGE (PASSWORDS / DICEWARE / TOKENS / SSH / WG)
// =========================================================================
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell.Io

Flickable {
    id: forge
    required property var host

    contentWidth: width
    contentHeight: forgeCol.implicitHeight
    interactive: contentHeight > height
    pixelAligned: true
    clip: true
    boundsBehavior: Flickable.StopAtBounds

    // Mode family: 0=Password, 1=Passphrase, 2=Pronounceable, 3=Crypto/Token, 4=SSH/WG, 5=PIN
    property int modeFamily: 0
    property string cryptoSubMode: "hex256"
    property int pwLength: 24
    property bool optLower: true
    property bool optUpper: true
    property bool optDigits: true
    property bool optSymbols: true
    property bool optBrackets: false
    property bool optExcludeSimilar: true
    property string customChars: ""

    property int diceWords: 5
    property string diceSep: "-"
    property bool diceCap: true
    property bool diceNum: true
    property string apiPrefix: "devx_live_"
    property int pinLen: 6

    // SSH / WG / Age output state
    property string sshType: "ed25519"
    property string sshComment: "devx@arch"
    property string sshFileName: "id_ed25519_devx"
    property bool sshSaveToDisk: false
    property string keypairTitle: ""
    property string keypairPub: ""
    property string keypairPriv: ""
    property string keypairExtra: ""
    property bool keypairBusy: false
    property string _pendingKpStdin: ""

    Component.onDestruction: {
        if (kpProc.running) kpProc.running = false;
        keypairPriv = "";
        keypairExtra = "";
    }

    // Break currentKey into contiguous runs by char class (100% Text.PlainText, color-coded!)
    readonly property var highlightedSegments: {
        const s = host.currentKey || "";
        if (s === "") return [];
        const segs = [];
        let curKind = "";
        let curText = "";
        for (let i = 0; i < s.length; i++) {
            const ch = s.charAt(i);
            let k = "sym";
            if ((ch >= "a" && ch <= "z") || (ch >= "A" && ch <= "Z")) k = "alpha";
            else if (ch >= "0" && ch <= "9") k = "digit";
            if (k === curKind) {
                curText += ch;
            } else {
                if (curText !== "") segs.push({ kind: curKind, text: curText });
                curKind = k;
                curText = ch;
            }
        }
        if (curText !== "") segs.push({ kind: curKind, text: curText });
        return segs;
    }

    readonly property color strengthColor: {
        const st = host.currentStrength;
        if (st === "weak") return host.cDanger;
        if (st === "fair") return host.cWarning;
        if (st === "strong") return host.cInfo;
        return host.cSuccess;
    }

    readonly property real strengthRatio: Math.max(0.05, Math.min(1.0, (host.currentEntropyBits || 0) / 128.0))

    function buildConfig(countVal: int): var {
        let modeName = "password";
        let lenVal = pwLength;
        if (modeFamily === 1) modeName = "passphrase";
        else if (modeFamily === 2) modeName = "pronounceable";
        else if (modeFamily === 3) modeName = cryptoSubMode;
        else if (modeFamily === 5) { modeName = "pin"; lenVal = pinLen; }
        return {
            mode: modeName,
            length: lenVal,
            lower: optLower,
            upper: optUpper,
            digits: optDigits,
            symbols: optSymbols,
            brackets: optBrackets,
            excludeSimilar: optExcludeSimilar,
            customChars: customChars,
            words: diceWords,
            separator: diceSep,
            capitalize: diceCap,
            includeNumber: diceNum,
            prefix: apiPrefix,
            count: countVal
        };
    }

    function regenerateNow(): void {
        if (modeFamily === 4) {
            generateSsh("ed25519");
            return;
        }
        host.generateKey(buildConfig(1));
    }

    function generateBatch6(): void {
        if (modeFamily === 4) modeFamily = 0;
        host.generateKey(buildConfig(6));
    }

    function generateSsh(t: string): void {
        if (kpProc.running) kpProc.running = false;
        sshType = t;
        keypairBusy = true;
        _pendingKpStdin = JSON.stringify({
            type: t,
            comment: sshComment,
            saveToSsh: sshSaveToDisk,
            fileName: sshFileName
        });
        kpProc.stdinEnabled = true;
        kpProc.command = [host.helperPath, "--gen-ssh-stdin"];
        kpProc.running = true;
    }

    function generateWgOrAge(m: string): void {
        if (kpProc.running) kpProc.running = false;
        keypairBusy = true;
        _pendingKpStdin = "";
        kpProc.stdinEnabled = false;
        kpProc.command = [host.helperPath, "--gen-wg", m];
        kpProc.running = true;
    }

    function applyPreset(pid: string): void {
        host.touchActivity();
        if (pid === "ultra32") {
            modeFamily = 0; pwLength = 32; optLower = true; optUpper = true; optDigits = true; optSymbols = true; optBrackets = true; optExcludeSimilar = true;
            regenerateNow();
        } else if (pid === "wpa3") {
            modeFamily = 0; pwLength = 24; optLower = true; optUpper = true; optDigits = true; optSymbols = false; optBrackets = false; optExcludeSimilar = true;
            regenerateNow();
        } else if (pid === "dice5") {
            modeFamily = 1; diceWords = 5; diceSep = "-"; diceCap = true; diceNum = true;
            regenerateNow();
        } else if (pid === "pin6") {
            modeFamily = 5; pinLen = 6;
            regenerateNow();
        } else if (pid === "jwt256") {
            modeFamily = 3; cryptoSubMode = "base64url"; pwLength = 32;
            regenerateNow();
        } else if (pid === "ssh") {
            modeFamily = 4;
            generateSsh("ed25519");
        } else if (pid === "wg") {
            modeFamily = 4;
            generateWgOrAge("wg");
        }
    }

    Process {
        id: kpProc
        onStarted: {
            if (forge._pendingKpStdin !== "") {
                write(forge._pendingKpStdin);
                forge._pendingKpStdin = "";
            }
            stdinEnabled = false;
        }
        onRunningChanged: if (!running) forge.keypairBusy = false
        onExited: (exitCode) => {
            forge.keypairBusy = false;
            forge._pendingKpStdin = "";
            if (exitCode !== 0 && forge.host.errorText === "") {
                forge.host.setStatus("Keypair generator exited (" + exitCode + ")", true);
            }
        }
        stdout: StdioCollector {
            onStreamFinished: {
                forge.keypairBusy = false;
                const raw = (text || "").trim();
                if (!raw) return;
                try {
                    const d = JSON.parse(raw);
                    if (!d.ok) {
                        forge.host.setStatus(String(d.error || "Keypair generation failed"), true);
                        return;
                    }
                    if (d.fingerprint !== undefined) {
                        forge.keypairTitle = "SSH " + String(d.type || "ed25519").toUpperCase();
                        forge.keypairPub = String(d.pub || "");
                        forge.keypairPriv = String(d.priv || "");
                        forge.keypairExtra = String(d.fingerprint || "") + (d.savedPath ? (" · Saved: " + d.savedPath) : "");
                        forge.host.currentKey = forge.keypairPub;
                        forge.host.currentEntropyBits = d.type === "rsa" ? 128 : 128;
                        forge.host.currentStrength = "unbreakable";
                        forge.host.currentCrackTime = "Centuries+ (Heat death)";
                        forge.host.setStatus(forge.keypairTitle + " keypair ready", false);
                    } else {
                        const m = String(d.mode || "wg").toUpperCase();
                        forge.keypairTitle = m === "AGE" ? "AGE X25519" : ("WIREGUARD X25519" + (d.nativeFallback ? " (Native)" : ""));
                        forge.keypairPub = String(d.pub || "");
                        forge.keypairPriv = String(d.priv || "");
                        forge.keypairExtra = d.psk ? ("PSK: " + d.psk) : "";
                        forge.host.currentKey = forge.keypairPriv;
                        forge.host.currentEntropyBits = 256;
                        forge.host.currentStrength = "unbreakable";
                        forge.host.currentCrackTime = "Centuries+ (Heat death)";
                        forge.host.setStatus(forge.keypairTitle + " keypair generated", false);
                    }
                } catch (e) {
                    forge.host.setStatus("Failed to parse keypair", true);
                }
            }
        }
    }

    ColumnLayout {
        id: forgeCol
        width: forge.width
        spacing: 10

        // 1. GENERATED KEY HERO CARD (Color-coded character classes + Action bar)
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: heroCol.implicitHeight + 24
            radius: forge.host.rad14
            color: forge.host.cCard
            border.width: 1
            border.color: forge.host.cBorder

            ColumnLayout {
                id: heroCol
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12 }
                spacing: 10

                // Color-coded monospace output box
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: Math.max(54, keyFlow.implicitHeight + 20)
                    radius: forge.host.rad10
                    color: forge.host.cElevated
                    border.width: 1
                    border.color: forge.host.cBorder

                    Flow {
                        id: keyFlow
                        anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 12; rightMargin: 12 }
                        spacing: 0

                        Repeater {
                            model: forge.highlightedSegments
                            delegate: Text {
                                id: segTxt
                                required property var modelData
                                text: modelData.text
                                textFormat: Text.PlainText
                                renderType: Text.QtRendering
                                font.family: forge.host.fMono
                                font.pixelSize: forge.host.currentKey.length > 44 ? 13 : 17
                                font.bold: true
                                wrapMode: Text.WrapAnywhere
                                color: {
                                    if (segTxt.modelData.kind === "digit") return forge.host.isDark ? forge.host.cInfo : "#0369A1";
                                    if (segTxt.modelData.kind === "sym") return forge.host.isDark ? forge.host.cWarning : "#B45309";
                                    return forge.host.cText;
                                }
                            }
                        }
                    }

                    Text {
                        visible: forge.host.currentKey === ""
                        anchors.centerIn: parent
                        text: "Press Space or click Regenerate"
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        font.family: forge.host.fMono
                        font.pixelSize: 12
                        color: forge.host.cTextDim
                    }
                }

                // Live Entropy Bar + Verdict + GPU Crack Time
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 7
                        radius: 4
                        color: forge.host.cElevated

                        Rectangle {
                            height: parent.height
                            width: Math.round(parent.width * forge.strengthRatio)
                            radius: 4
                            color: forge.strengthColor
                            Behavior on width {
                                enabled: forge.host.animOn
                                NumberAnimation { duration: forge.host.d(200); easing.type: Easing.OutCubic }
                            }
                        }
                    }

                    Text {
                        text: Math.round(forge.host.currentEntropyBits) + " bits · " + forge.host.currentStrength.toUpperCase() + " · " + forge.host.currentCrackTime
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        font.family: forge.host.fMono
                        font.pixelSize: 10
                        font.bold: true
                        color: forge.strengthColor
                    }
                }

                // Action Buttons Row
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Repeater {
                        model: [
                            { id: "regen", label: "↻ Regenerate", primary: true },
                            { id: "copy",  label: "󰆏 Copy (Safe)", primary: false },
                            { id: "type",  label: "󰌌 Auto-Type", primary: false },
                            { id: "save",  label: "󰌋 Save KeePassXC", primary: false },
                            { id: "qr",    label: "󰐲 QR", primary: false },
                            { id: "batch", label: "⊞ ×6 Grid", primary: false }
                        ]
                        delegate: Rectangle {
                            id: actBtn
                            required property var modelData
                            Layout.fillWidth: modelData.id === "regen" || modelData.id === "copy"
                            Layout.preferredWidth: actT.implicitWidth + 18
                            Layout.preferredHeight: 32
                            radius: forge.host.rad8
                            color: modelData.primary ? forge.host.cAccent : forge.host.cElevated
                            border.width: 1
                            border.color: modelData.primary ? forge.host.cAccent : forge.host.cBorder
                            scale: (forge.host.animOn && actMa.pressed) ? 0.94 : 1.0
                            Behavior on scale {
                                enabled: forge.host.animOn
                                NumberAnimation {
                                    duration: actMa.pressed ? 70 : forge.host.d(170)
                                    easing.type: actMa.pressed ? Easing.OutQuad : Easing.OutBack
                                    easing.overshoot: 1.35
                                }
                            }

                            Text {
                                id: actT
                                anchors.centerIn: parent
                                text: actBtn.modelData.label
                                textFormat: Text.PlainText
                                renderType: Text.QtRendering
                                font.family: forge.host.fMono
                                font.pixelSize: 10
                                font.bold: true
                                color: actBtn.modelData.primary ? forge.host.cOnAccent : forge.host.cText
                            }
                            MouseArea {
                                id: actMa
                                anchors.fill: parent
                                hoverEnabled: false
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    const id = actBtn.modelData.id;
                                    if (id === "regen") forge.regenerateNow();
                                    else if (id === "copy") forge.host.copySecretSafe(forge.host.currentKey, "Key");
                                    else if (id === "type") forge.host.runAutoType("", forge.host.currentKey, "pass", false);
                                    else if (id === "save") forge.host.openSaveFlow();
                                    else if (id === "qr") forge.host.openQrFlow(forge.host.currentKey);
                                    else if (id === "batch") forge.generateBatch6();
                                }
                            }
                        }
                    }
                }
            }
        }

        // 2. 7 ONE-CLICK PRESETS
        Flow {
            Layout.fillWidth: true
            spacing: 6

            Repeater {
                model: [
                    { id: "ultra32", label: "⚡ Ultra 32" },
                    { id: "wpa3",    label: "󰖩 Wi-Fi WPA3" },
                    { id: "dice5",   label: "󰇊 Diceware 5" },
                    { id: "pin6",    label: "󰌆 PIN 6" },
                    { id: "jwt256",  label: "󰗹 JWT 256b" },
                    { id: "ssh",     label: "󰣀 SSH Ed25519" },
                    { id: "wg",      label: "󰖂 WG / X25519" }
                ]
                delegate: Rectangle {
                    id: prePill
                    required property var modelData
                    height: 28
                    width: preT.implicitWidth + 16
                    radius: forge.host.rad8
                    color: forge.host.cCard
                    border.width: 1
                    border.color: forge.host.cBorder
                    scale: (forge.host.animOn && preMa.pressed) ? 0.94 : 1.0
                    Behavior on scale { enabled: forge.host.animOn; NumberAnimation { duration: 130; easing.type: Easing.OutBack } }

                    Text {
                        id: preT
                        anchors.centerIn: parent
                        text: prePill.modelData.label
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        font.family: forge.host.fMono
                        font.pixelSize: 10
                        font.bold: true
                        color: forge.host.cText
                    }
                    MouseArea {
                        id: preMa
                        anchors.fill: parent
                        hoverEnabled: false
                        cursorShape: Qt.PointingHandCursor
                        onClicked: forge.applyPreset(prePill.modelData.id)
                    }
                }
            }
        }

        // 3. MODE FAMILY SWITCHER (GPU Translate iOS Capsule, NO Liquid Glass)
        Rectangle {
            id: modeBar
            Layout.fillWidth: true
            Layout.preferredHeight: 34
            radius: forge.host.rad10
            color: forge.host.cCard
            border.width: 1
            border.color: forge.host.cBorder
            readonly property real segW: Math.max(0, (width - 8) / 6)

            Rectangle {
                x: 4; y: 4
                width: Math.round(modeBar.segW)
                height: modeBar.height - 8
                radius: Math.max(5, forge.host.rad10 - 3)
                color: forge.host.cAccent
                transform: Translate {
                    x: Math.round(forge.modeFamily * modeBar.segW)
                    Behavior on x {
                        enabled: forge.host.animOn
                        NumberAnimation { duration: forge.host.d(220); easing.type: Easing.OutBack; easing.overshoot: 0.85 }
                    }
                }
            }

            RowLayout {
                anchors.fill: parent
                anchors.margins: 4
                spacing: 0

                Repeater {
                    model: ["Password", "Passphrase", "Syllables", "Crypto/Token", "SSH / WG", "PIN"]
                    delegate: Item {
                        id: mBtn
                        required property string modelData
                        required property int index
                        readonly property bool sel: forge.modeFamily === index
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        Text {
                            anchors.fill: parent
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            text: mBtn.modelData
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: forge.host.fMono
                            font.pixelSize: 10
                            font.bold: mBtn.sel
                            color: mBtn.sel ? forge.host.cOnAccent : forge.host.cTextDim
                        }
                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: false
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                forge.modeFamily = mBtn.index;
                                if (mBtn.index !== 4) forge.regenerateNow();
                            }
                        }
                    }
                }
            }
        }

        // 4. MODE-SPECIFIC CONTROLS CARD
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: ctrlCol.implicitHeight + 20
            radius: forge.host.rad12
            color: forge.host.cCard
            border.width: 1
            border.color: forge.host.cBorder

            ColumnLayout {
                id: ctrlCol
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 10 }
                spacing: 10

                // Password / Pronounceable / Base64 / Nanoid / API length slider
                ColumnLayout {
                    visible: forge.modeFamily === 0 || forge.modeFamily === 2 ||
                             (forge.modeFamily === 3 && (forge.cryptoSubMode === "base64" || forge.cryptoSubMode === "base64url" || forge.cryptoSubMode === "nanoid" || forge.cryptoSubMode === "api_prefixed"))
                    Layout.fillWidth: true
                    spacing: 4

                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            text: "LENGTH"
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: forge.host.fMono
                            font.pixelSize: 10
                            font.bold: true
                            color: forge.host.cAccentFg
                        }
                        Item { Layout.fillWidth: true }
                        Text {
                            text: forge.pwLength + " chars"
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: forge.host.fMono
                            font.pixelSize: 11
                            font.bold: true
                            color: forge.host.cText
                        }
                    }

                    Item {
                        id: lenTrack
                        Layout.fillWidth: true
                        Layout.preferredHeight: 24
                        readonly property int minL: 8
                        readonly property int maxL: forge.modeFamily === 2 ? 64 : 128
                        readonly property real norm: Math.max(0, Math.min(1, (forge.pwLength - minL) / Math.max(1, maxL - minL)))

                        Rectangle {
                            anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter }
                            height: 6; radius: 3
                            color: forge.host.cElevated
                            Rectangle {
                                height: parent.height
                                width: Math.round(parent.width * lenTrack.norm)
                                radius: 3
                                color: forge.host.cAccent
                            }
                        }
                        Rectangle {
                            x: Math.round(Math.max(0, Math.min(parent.width - width, parent.width * lenTrack.norm - width * 0.5)))
                            anchors.verticalCenter: parent.verticalCenter
                            width: 14; height: 14; radius: 7
                            color: forge.host.cAccent
                            border.width: 2
                            border.color: forge.host.cBg
                        }
                        MouseArea {
                            anchors.fill: parent
                            preventStealing: true
                            cursorShape: Qt.PointingHandCursor
                            function updateFromX(mx: real): void {
                                const ratio = Math.max(0, Math.min(1, mx / Math.max(1, lenTrack.width)));
                                const v = Math.round(lenTrack.minL + ratio * (lenTrack.maxL - lenTrack.minL));
                                if (v !== forge.pwLength) forge.pwLength = v;
                            }
                            onPressed: function(m) { updateFromX(m.x); }
                            onPositionChanged: function(m) { if (pressed) updateFromX(m.x); }
                            onReleased: forge.regenerateNow()
                        }
                    }
                }

                // Character class toggles (Mode 0)
                Flow {
                    visible: forge.modeFamily === 0
                    Layout.fillWidth: true
                    spacing: 6

                    Repeater {
                        model: [
                            { key: "optLower",          label: "a-z" },
                            { key: "optUpper",          label: "A-Z" },
                            { key: "optDigits",         label: "0-9" },
                            { key: "optSymbols",        label: "!@#$" },
                            { key: "optBrackets",       label: "()[]{}" },
                            { key: "optExcludeSimilar", label: "No 0O1lI|" }
                        ]
                        delegate: Rectangle {
                            id: clsPill
                            required property var modelData
                            readonly property bool on: Boolean(forge[modelData.key])
                            height: 28
                            width: clsT.implicitWidth + 18
                            radius: forge.host.rad8
                            color: on ? forge.host.cAccentTint : forge.host.cElevated
                            border.width: 1
                            border.color: on ? forge.host.cAccent : forge.host.cBorder
                            scale: (forge.host.animOn && clsMa.pressed) ? 0.94 : 1.0
                            Behavior on scale { enabled: forge.host.animOn; NumberAnimation { duration: 120; easing.type: Easing.OutBack } }

                            Text {
                                id: clsT
                                anchors.centerIn: parent
                                text: (clsPill.on ? "✓ " : "") + clsPill.modelData.label
                                textFormat: Text.PlainText
                                renderType: Text.QtRendering
                                font.family: forge.host.fMono
                                font.pixelSize: 10
                                font.bold: clsPill.on
                                color: clsPill.on ? forge.host.cAccentFg : forge.host.cTextDim
                            }
                            MouseArea {
                                id: clsMa
                                anchors.fill: parent
                                hoverEnabled: false
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    forge[clsPill.modelData.key] = !forge[clsPill.modelData.key];
                                    forge.regenerateNow();
                                }
                            }
                        }
                    }

                    // Custom extra chars input
                    Rectangle {
                        height: 28
                        width: 160
                        radius: forge.host.rad8
                        color: forge.host.cElevated
                        border.width: 1
                        border.color: custInp.activeFocus ? forge.host.cAccent : forge.host.cBorder
                        TextInput {
                            id: custInp
                            anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
                            verticalAlignment: TextInput.AlignVCenter
                            text: forge.customChars
                            color: forge.host.cText
                            font.family: forge.host.fMono
                            font.pixelSize: 10
                            clip: true
                            onTextEdited: forge.customChars = text
                            onEditingFinished: forge.regenerateNow()
                            onActiveFocusChanged: forge.host.setInputFocus(this, activeFocus)
                            Text {
                                anchors.fill: parent
                                verticalAlignment: Text.AlignVCenter
                                visible: custInp.text === ""
                                text: "Custom chars…"
                                textFormat: Text.PlainText
                                renderType: Text.QtRendering
                                font.family: forge.host.fMono
                                font.pixelSize: 10
                                color: forge.host.cTextDim
                            }
                        }
                    }
                }

                // Diceware Passphrase controls (Mode 1)
                RowLayout {
                    visible: forge.modeFamily === 1
                    Layout.fillWidth: true
                    spacing: 8

                    Text {
                        text: "WORDS:"
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        font.family: forge.host.fMono
                        font.pixelSize: 10
                        color: forge.host.cTextDim
                    }
                    Repeater {
                        model: [3, 4, 5, 6, 8, 10]
                        delegate: Rectangle {
                            id: wPill
                            required property int modelData
                            readonly property bool sel: forge.diceWords === modelData
                            Layout.preferredWidth: 30
                            Layout.preferredHeight: 26
                            radius: forge.host.rad6
                            color: sel ? forge.host.cAccent : forge.host.cElevated
                            Text {
                                anchors.centerIn: parent
                                text: String(wPill.modelData)
                                textFormat: Text.PlainText
                                renderType: Text.QtRendering
                                font.family: forge.host.fMono
                                font.pixelSize: 10
                                font.bold: wPill.sel
                                color: wPill.sel ? forge.host.cOnAccent : forge.host.cText
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: { forge.diceWords = wPill.modelData; forge.regenerateNow(); }
                            }
                        }
                    }

                    Text {
                        text: "SEP:"
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        font.family: forge.host.fMono
                        font.pixelSize: 10
                        color: forge.host.cTextDim
                    }
                    Repeater {
                        model: ["-", "_", ".", " "]
                        delegate: Rectangle {
                            id: sPill
                            required property string modelData
                            readonly property bool sel: forge.diceSep === modelData
                            Layout.preferredWidth: 28
                            Layout.preferredHeight: 26
                            radius: forge.host.rad6
                            color: sel ? forge.host.cAccent : forge.host.cElevated
                            Text {
                                anchors.centerIn: parent
                                text: sPill.modelData === " " ? "␣" : sPill.modelData
                                textFormat: Text.PlainText
                                renderType: Text.QtRendering
                                font.family: forge.host.fMono
                                font.pixelSize: 11
                                font.bold: sPill.sel
                                color: sPill.sel ? forge.host.cOnAccent : forge.host.cText
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: { forge.diceSep = sPill.modelData; forge.regenerateNow(); }
                            }
                        }
                    }

                    Item { Layout.fillWidth: true }

                    Rectangle {
                        Layout.preferredHeight: 26
                        Layout.preferredWidth: 52
                        radius: forge.host.rad6
                        color: forge.diceCap ? forge.host.cAccentTint : forge.host.cElevated
                        border.width: 1
                        border.color: forge.diceCap ? forge.host.cAccent : forge.host.cBorder
                        Text {
                            anchors.centerIn: parent
                            text: "Abc"
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: forge.host.fMono
                            font.pixelSize: 10
                            color: forge.diceCap ? forge.host.cAccentFg : forge.host.cTextDim
                        }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { forge.diceCap = !forge.diceCap; forge.regenerateNow(); } }
                    }

                    Rectangle {
                        Layout.preferredHeight: 26
                        Layout.preferredWidth: 52
                        radius: forge.host.rad6
                        color: forge.diceNum ? forge.host.cAccentTint : forge.host.cElevated
                        border.width: 1
                        border.color: forge.diceNum ? forge.host.cAccent : forge.host.cBorder
                        Text {
                            anchors.centerIn: parent
                            text: "+12"
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: forge.host.fMono
                            font.pixelSize: 10
                            color: forge.diceNum ? forge.host.cAccentFg : forge.host.cTextDim
                        }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { forge.diceNum = !forge.diceNum; forge.regenerateNow(); } }
                    }
                }

                // Crypto / Token sub-modes (Mode 3)
                Flow {
                    visible: forge.modeFamily === 3
                    Layout.fillWidth: true
                    spacing: 6

                    Repeater {
                        model: ["hex128", "hex256", "hex512", "base64", "base64url", "uuidv4", "uuidv7", "nanoid", "api_prefixed"]
                        delegate: Rectangle {
                            id: tokPill
                            required property string modelData
                            readonly property bool sel: forge.cryptoSubMode === modelData
                            height: 28
                            width: tokT.implicitWidth + 16
                            radius: forge.host.rad8
                            color: sel ? forge.host.cAccent : forge.host.cElevated
                            Text {
                                id: tokT
                                anchors.centerIn: parent
                                text: tokPill.modelData
                                textFormat: Text.PlainText
                                renderType: Text.QtRendering
                                font.family: forge.host.fMono
                                font.pixelSize: 10
                                font.bold: tokPill.sel
                                color: tokPill.sel ? forge.host.cOnAccent : forge.host.cText
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: { forge.cryptoSubMode = tokPill.modelData; forge.regenerateNow(); }
                            }
                        }
                    }

                    Rectangle {
                        visible: forge.cryptoSubMode === "api_prefixed"
                        height: 28
                        width: 140
                        radius: forge.host.rad8
                        color: forge.host.cElevated
                        border.width: 1
                        border.color: prefInp.activeFocus ? forge.host.cAccent : forge.host.cBorder
                        TextInput {
                            id: prefInp
                            anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
                            verticalAlignment: TextInput.AlignVCenter
                            text: forge.apiPrefix
                            color: forge.host.cText
                            font.family: forge.host.fMono
                            font.pixelSize: 10
                            clip: true
                            onTextEdited: forge.apiPrefix = text
                            onEditingFinished: forge.regenerateNow()
                            onActiveFocusChanged: forge.host.setInputFocus(this, activeFocus)
                        }
                    }
                }

                // SSH / WireGuard / Age Generator (Mode 4)
                ColumnLayout {
                    visible: forge.modeFamily === 4
                    Layout.fillWidth: true
                    spacing: 8

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        Repeater {
                            model: [
                                { id: "ed25519", label: "SSH Ed25519" },
                                { id: "rsa",     label: "SSH RSA-4096" },
                                { id: "wg",      label: "WireGuard X25519" },
                                { id: "age",     label: "Age Key" }
                            ]
                            delegate: Rectangle {
                                id: kpBtn
                                required property var modelData
                                Layout.fillWidth: true
                                Layout.preferredHeight: 32
                                radius: forge.host.rad8
                                color: forge.host.cElevated
                                border.width: 1
                                border.color: forge.host.cBorder
                                opacity: forge.keypairBusy ? 0.55 : 1.0
                                scale: (forge.host.animOn && kpMa.pressed) ? 0.94 : 1.0
                                Behavior on scale { enabled: forge.host.animOn; NumberAnimation { duration: 130; easing.type: Easing.OutBack } }

                                Text {
                                    anchors.centerIn: parent
                                    text: kpBtn.modelData.label
                                    textFormat: Text.PlainText
                                    renderType: Text.QtRendering
                                    font.family: forge.host.fMono
                                    font.pixelSize: 10
                                    font.bold: true
                                    color: forge.host.cText
                                }
                                MouseArea {
                                    id: kpMa
                                    anchors.fill: parent
                                    enabled: !forge.keypairBusy
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        const k = kpBtn.modelData.id;
                                        if (k === "ed25519" || k === "rsa") forge.generateSsh(k);
                                        else forge.generateWgOrAge(k);
                                    }
                                }
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 28
                            radius: forge.host.rad8
                            color: forge.host.cElevated
                            border.width: 1
                            border.color: forge.host.cBorder
                            TextInput {
                                anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
                                verticalAlignment: TextInput.AlignVCenter
                                text: forge.sshComment
                                color: forge.host.cText
                                font.family: forge.host.fMono
                                font.pixelSize: 10
                                clip: true
                                onTextEdited: forge.sshComment = text
                                onActiveFocusChanged: forge.host.setInputFocus(this, activeFocus)
                            }
                        }

                        Rectangle {
                            Layout.preferredHeight: 28
                            Layout.preferredWidth: saveSshT.implicitWidth + 16
                            radius: forge.host.rad8
                            color: forge.sshSaveToDisk ? forge.host.cAccentTint : forge.host.cElevated
                            border.width: 1
                            border.color: forge.sshSaveToDisk ? forge.host.cAccent : forge.host.cBorder
                            Text {
                                id: saveSshT
                                anchors.centerIn: parent
                                text: (forge.sshSaveToDisk ? "✓ " : "") + "Save ~/.ssh/"
                                textFormat: Text.PlainText
                                renderType: Text.QtRendering
                                font.family: forge.host.fMono
                                font.pixelSize: 10
                                color: forge.sshSaveToDisk ? forge.host.cAccentFg : forge.host.cTextDim
                            }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: forge.sshSaveToDisk = !forge.sshSaveToDisk }
                        }
                    }

                    Rectangle {
                        visible: forge.keypairPub !== ""
                        Layout.fillWidth: true
                        implicitHeight: kpOutCol.implicitHeight + 16
                        radius: forge.host.rad10
                        color: forge.host.cElevated
                        border.width: 1
                        border.color: forge.host.cBorder

                        ColumnLayout {
                            id: kpOutCol
                            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 8 }
                            spacing: 6

                            RowLayout {
                                Layout.fillWidth: true
                                Text {
                                    text: forge.keypairTitle
                                    textFormat: Text.PlainText
                                    renderType: Text.QtRendering
                                    font.family: forge.host.fMono
                                    font.pixelSize: 10
                                    font.bold: true
                                    color: forge.host.cAccentFg
                                }
                                Item { Layout.fillWidth: true }
                                Rectangle {
                                    Layout.preferredHeight: 24
                                    Layout.preferredWidth: 82
                                    radius: forge.host.rad6
                                    color: forge.host.cCard
                                    border.width: 1; border.color: forge.host.cBorder
                                    Text { anchors.centerIn: parent; text: "Copy Pub"; textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: forge.host.fMono; font.pixelSize: 9; color: forge.host.cText }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: forge.host.copySecretSafe(forge.keypairPub, "Public Key") }
                                }
                                Rectangle {
                                    Layout.preferredHeight: 24
                                    Layout.preferredWidth: 112
                                    radius: forge.host.rad6
                                    color: forge.host.cDangerTint
                                    border.width: 1; border.color: forge.host.cDanger
                                    Text { anchors.centerIn: parent; text: "Copy Priv (Safe)"; textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: forge.host.fMono; font.pixelSize: 9; font.bold: true; color: forge.host.isDark ? forge.host.cDanger : "#B91C1C" }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: forge.host.copySecretSafe(forge.keypairPriv, "Private Key") }
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                text: "PUB: " + forge.keypairPub
                                textFormat: Text.PlainText
                                renderType: Text.QtRendering
                                font.family: forge.host.fMono
                                font.pixelSize: 10
                                color: forge.host.cText
                                elide: Text.ElideMiddle
                            }

                            Text {
                                visible: forge.keypairExtra !== ""
                                Layout.fillWidth: true
                                text: forge.keypairExtra
                                textFormat: Text.PlainText
                                renderType: Text.QtRendering
                                font.family: forge.host.fMono
                                font.pixelSize: 9
                                color: forge.host.cTextDim
                                elide: Text.ElideRight
                            }
                        }
                    }
                }

                // PIN selector (Mode 5)
                RowLayout {
                    visible: forge.modeFamily === 5
                    Layout.fillWidth: true
                    spacing: 8

                    Text {
                        text: "PIN DIGITS (rejects 1234 / 0000):"
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        font.family: forge.host.fMono
                        font.pixelSize: 10
                        color: forge.host.cTextDim
                    }
                    Repeater {
                        model: [4, 6, 8]
                        delegate: Rectangle {
                            id: pPill
                            required property int modelData
                            readonly property bool sel: forge.pinLen === modelData
                            Layout.preferredWidth: 44
                            Layout.preferredHeight: 28
                            radius: forge.host.rad8
                            color: sel ? forge.host.cAccent : forge.host.cElevated
                            Text {
                                anchors.centerIn: parent
                                text: pPill.modelData + "d"
                                textFormat: Text.PlainText
                                renderType: Text.QtRendering
                                font.family: forge.host.fMono
                                font.pixelSize: 11
                                font.bold: pPill.sel
                                color: pPill.sel ? forge.host.cOnAccent : forge.host.cText
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: { forge.pinLen = pPill.modelData; forge.regenerateNow(); }
                            }
                        }
                    }
                }
            }
        }

        // 5. BATCH ×6 GRID (click any card to safe-copy!)
        ColumnLayout {
            visible: forge.host.batchItems.length > 0
            Layout.fillWidth: true
            spacing: 6

            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: "BATCH VARIANTS (CLICK TO SAFE-COPY)"
                    textFormat: Text.PlainText
                    renderType: Text.QtRendering
                    font.family: forge.host.fMono
                    font.pixelSize: 10
                    font.bold: true
                    color: forge.host.cAccentFg
                }
                Item { Layout.fillWidth: true }
                Text {
                    text: "Clear"
                    textFormat: Text.PlainText
                    renderType: Text.QtRendering
                    font.family: forge.host.fMono
                    font.pixelSize: 10
                    color: forge.host.cTextDim
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: forge.host.batchItems = [] }
                }
            }

            GridLayout {
                Layout.fillWidth: true
                columns: 2
                columnSpacing: 8
                rowSpacing: 6

                Repeater {
                    model: forge.host.batchItems
                    delegate: Rectangle {
                        id: bCard
                        required property string modelData
                        Layout.fillWidth: true
                        Layout.preferredHeight: 36
                        radius: forge.host.rad8
                        color: forge.host.cCard
                        border.width: 1
                        border.color: forge.host.cBorder
                        scale: (forge.host.animOn && bMa.pressed) ? 0.96 : 1.0
                        Behavior on scale { enabled: forge.host.animOn; NumberAnimation { duration: 130; easing.type: Easing.OutBack } }

                        Text {
                            anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                            verticalAlignment: Text.AlignVCenter
                            text: bCard.modelData
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: forge.host.fMono
                            font.pixelSize: 11
                            color: forge.host.cText
                            elide: Text.ElideRight
                        }
                        MouseArea {
                            id: bMa
                            anchors.fill: parent
                            hoverEnabled: false
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                forge.host.currentKey = bCard.modelData;
                                forge.host.copySecretSafe(bCard.modelData, "Variant");
                            }
                        }
                    }
                }
            }
        }
    }
}
