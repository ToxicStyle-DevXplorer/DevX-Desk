// =========================================================================
// [UI] DEVX VAULTLAB — TAB 3: .ENV GENERATOR, QR CANVAS, RAM HISTORY & AUDIT
// =========================================================================
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell.Io

Flickable {
    id: toolsTab
    required property var host

    contentWidth: width
    contentHeight: toolsCol.implicitHeight
    interactive: contentHeight > height
    pixelAligned: true
    clip: true
    boundsBehavior: Flickable.StopAtBounds

    // 1. Multi-key .env / JSON / TOML generator
    property string blockFormat: "env" // "env" | "json" | "toml"
    property string blockOutput: ""
    property bool blockBusy: false

    // 2. QR Canvas state
    property string qrInput: host.qrPayload !== "" ? host.qrPayload : host.currentKey
    property var qrRows: []
    property int qrSize: 0

    // 3. Password Auditor state
    property string auditInput: ""
    property bool auditBusy: false
    property int auditScore: -1
    property real auditBits: 0
    property string auditStrength: ""
    property string auditCrack: ""
    property var auditIssues: []
    property bool auditHibpChecked: false
    property int auditHibpCount: -1
    property string auditHibpError: ""
    property string _pendingEnvStdin: ""
    property string _pendingQrStdin: ""
    property string _pendingAuditStdin: ""

    Component.onCompleted: {
        if (qrInput !== "") generateQr();
    }

    Component.onDestruction: {
        if (envProc.running) envProc.running = false;
        if (qrProc.running) qrProc.running = false;
        if (auditProc.running) auditProc.running = false;
        blockOutput = "";
        auditInput = "";
        qrInput = "";
        qrRows = [];
    }

    Connections {
        target: toolsTab.host
        function onQrPayloadChanged(): void {
            if (toolsTab.host.qrPayload !== "") {
                toolsTab.qrInput = toolsTab.host.qrPayload;
                toolsTab.generateQr();
            }
        }
    }

    function generateEnvBlock(): void {
        if (envProc.running) envProc.running = false;
        blockBusy = true;
        _pendingEnvStdin = JSON.stringify({ mode: "base64url", length: 32, count: 5 });
        envProc.stdinEnabled = true;
        envProc.command = [host.helperPath, "--gen-stdin"];
        envProc.running = true;
    }

    function formatEnvItems(items: var): string {
        if (!Array.isArray(items) || items.length < 5) return "";
        const keys = ["JWT_SECRET", "DB_PASSWORD", "ENCRYPTION_KEY", "API_KEY", "SESSION_SECRET"];
        if (blockFormat === "json") {
            const obj = {};
            for (let i = 0; i < keys.length; i++) obj[keys[i]] = items[i];
            return JSON.stringify(obj, null, 2);
        }
        if (blockFormat === "toml") {
            let out = "[secrets]\n";
            for (let i = 0; i < keys.length; i++) out += keys[i] + " = \"" + items[i] + "\"\n";
            return out.trim();
        }
        let env = "";
        for (let i = 0; i < keys.length; i++) env += keys[i] + "=" + items[i] + "\n";
        return env.trim();
    }

    property var _lastEnvItems: []

    function generateQr(): void {
        if (qrInput === "") {
            qrRows = [];
            qrSize = 0;
            return;
        }
        if (qrProc.running) qrProc.running = false;
        _pendingQrStdin = JSON.stringify({ text: qrInput });
        qrProc.stdinEnabled = true;
        qrProc.command = [host.helperPath, "--qr-stdin"];
        qrProc.running = true;
    }

    function runAudit(withHibp: bool): void {
        const pw = auditInput !== "" ? auditInput : host.currentKey;
        if (!pw) {
            host.setStatus("Enter a password or generate one in Key Forge", true);
            return;
        }
        if (auditInput === "") auditInput = pw;
        if (auditProc.running) auditProc.running = false;
        auditBusy = true;
        _pendingAuditStdin = JSON.stringify({ password: pw, checkHibp: withHibp });
        auditProc.stdinEnabled = true;
        auditProc.command = [host.helperPath, "--audit-stdin"];
        auditProc.running = true;
    }

    Process {
        id: envProc
        onStarted: {
            if (toolsTab._pendingEnvStdin !== "") {
                write(toolsTab._pendingEnvStdin);
                toolsTab._pendingEnvStdin = "";
            }
            stdinEnabled = false;
        }
        onRunningChanged: if (!running) toolsTab.blockBusy = false
        onExited: { toolsTab.blockBusy = false; toolsTab._pendingEnvStdin = ""; }
        stdout: StdioCollector {
            onStreamFinished: {
                toolsTab.blockBusy = false;
                const raw = (text || "").trim();
                if (!raw) return;
                try {
                    const d = JSON.parse(raw);
                    if (d.ok && Array.isArray(d.items)) {
                        toolsTab._lastEnvItems = d.items;
                        toolsTab.blockOutput = toolsTab.formatEnvItems(d.items);
                    }
                } catch (e) {}
            }
        }
    }

    Process {
        id: qrProc
        onStarted: {
            if (toolsTab._pendingQrStdin !== "") {
                write(toolsTab._pendingQrStdin);
                toolsTab._pendingQrStdin = "";
            }
            stdinEnabled = false;
        }
        onExited: toolsTab._pendingQrStdin = ""
        stdout: StdioCollector {
            onStreamFinished: {
                const raw = (text || "").trim();
                if (!raw) return;
                try {
                    const d = JSON.parse(raw);
                    if (d.ok && Array.isArray(d.rows)) {
                        toolsTab.qrRows = d.rows;
                        toolsTab.qrSize = Number(d.size) || d.rows.length;
                        qrCanvas.requestPaint();
                    } else if (d.error) {
                        toolsTab.host.setStatus(String(d.error), true);
                    }
                } catch (e) {}
            }
        }
    }

    Process {
        id: auditProc
        onStarted: {
            if (toolsTab._pendingAuditStdin !== "") {
                write(toolsTab._pendingAuditStdin);
                toolsTab._pendingAuditStdin = "";
            }
            stdinEnabled = false;
        }
        onRunningChanged: if (!running) toolsTab.auditBusy = false
        onExited: { toolsTab.auditBusy = false; toolsTab._pendingAuditStdin = ""; }
        stdout: StdioCollector {
            onStreamFinished: {
                toolsTab.auditBusy = false;
                const raw = (text || "").trim();
                if (!raw) return;
                try {
                    const d = JSON.parse(raw);
                    if (d.ok) {
                        toolsTab.auditScore = Number(d.score) || 0;
                        toolsTab.auditBits = Number(d.entropyBits) || 0;
                        toolsTab.auditStrength = String(d.strength || "");
                        toolsTab.auditCrack = String(d.crackTime || "");
                        toolsTab.auditIssues = Array.isArray(d.issues) ? d.issues : [];
                        toolsTab.auditHibpChecked = Boolean(d.hibpChecked);
                        toolsTab.auditHibpCount = d.hibpCount !== undefined ? Number(d.hibpCount) : -1;
                        toolsTab.auditHibpError = String(d.hibpError || "");
                    } else if (d.error) {
                        toolsTab.host.setStatus(String(d.error), true);
                    }
                } catch (e) {}
            }
        }
    }

    ColumnLayout {
        id: toolsCol
        width: toolsTab.width
        spacing: 10

        // TOP ROW: .env / JSON / TOML Generator + QR Code Canvas side by side
        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            // 1. MULTI-KEY .ENV / JSON / TOML BLOCK GENERATOR
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 246
                radius: toolsTab.host.rad12
                color: toolsTab.host.cCard
                border.width: 1
                border.color: toolsTab.host.cBorder

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 8

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        Text {
                            text: "MULTI-SECRET BLOCK"
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: toolsTab.host.fMono
                            font.pixelSize: 10
                            font.bold: true
                            color: toolsTab.host.cAccentFg
                        }
                        Item { Layout.fillWidth: true }
                        Repeater {
                            model: ["env", "json", "toml"]
                            delegate: Rectangle {
                                id: fmtPill
                                required property string modelData
                                readonly property bool sel: toolsTab.blockFormat === modelData
                                Layout.preferredWidth: 42
                                Layout.preferredHeight: 22
                                radius: toolsTab.host.rad6
                                color: sel ? toolsTab.host.cAccent : toolsTab.host.cElevated
                                Text {
                                    anchors.centerIn: parent
                                    text: fmtPill.modelData.toUpperCase()
                                    textFormat: Text.PlainText
                                    renderType: Text.QtRendering
                                    font.family: toolsTab.host.fMono
                                    font.pixelSize: 9
                                    font.bold: fmtPill.sel
                                    color: fmtPill.sel ? toolsTab.host.cOnAccent : toolsTab.host.cTextDim
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        toolsTab.blockFormat = fmtPill.modelData;
                                        if (toolsTab._lastEnvItems.length > 0) {
                                            toolsTab.blockOutput = toolsTab.formatEnvItems(toolsTab._lastEnvItems);
                                        }
                                    }
                                }
                            }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: toolsTab.host.rad8
                        color: toolsTab.host.cElevated
                        border.width: 1
                        border.color: toolsTab.host.cBorder
                        clip: true

                        Text {
                            anchors.fill: parent
                            anchors.margins: 8
                            text: toolsTab.blockOutput !== ""
                                  ? toolsTab.blockOutput
                                  : "Generates JWT_SECRET, DB_PASSWORD, ENCRYPTION_KEY, API_KEY, SESSION_SECRET in one click."
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: toolsTab.host.fMono
                            font.pixelSize: 10
                            color: toolsTab.blockOutput !== "" ? toolsTab.host.cText : toolsTab.host.cTextDim
                            wrapMode: Text.WrapAnywhere
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 28
                            radius: toolsTab.host.rad8
                            color: toolsTab.host.cAccent
                            opacity: toolsTab.blockBusy ? 0.55 : 1.0
                            Text { anchors.centerIn: parent; text: "⚡ Generate 5 Keys"; textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: toolsTab.host.fMono; font.pixelSize: 10; font.bold: true; color: toolsTab.host.cOnAccent }
                            MouseArea { anchors.fill: parent; enabled: !toolsTab.blockBusy; cursorShape: Qt.PointingHandCursor; onClicked: toolsTab.generateEnvBlock() }
                        }
                        Rectangle {
                            Layout.preferredWidth: 108
                            Layout.preferredHeight: 28
                            radius: toolsTab.host.rad8
                            color: toolsTab.host.cElevated
                            border.width: 1; border.color: toolsTab.host.cBorder
                            opacity: toolsTab.blockOutput !== "" ? 1.0 : 0.45
                            Text { anchors.centerIn: parent; text: "Copy (Safe)"; textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: toolsTab.host.fMono; font.pixelSize: 10; color: toolsTab.host.cText }
                            MouseArea { anchors.fill: parent; enabled: toolsTab.blockOutput !== ""; cursorShape: Qt.PointingHandCursor; onClicked: toolsTab.host.copySecretSafe(toolsTab.blockOutput, "Secret block") }
                        }
                    }
                }
            }

            // 2. QR CODE RENDERER ON CANVAS
            Rectangle {
                Layout.preferredWidth: 256
                Layout.preferredHeight: 246
                radius: toolsTab.host.rad12
                color: toolsTab.host.cCard
                border.width: 1
                border.color: toolsTab.host.cBorder

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 6

                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            text: "QR TRANSFER"
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: toolsTab.host.fMono
                            font.pixelSize: 10
                            font.bold: true
                            color: toolsTab.host.cAccentFg
                        }
                        Item { Layout.fillWidth: true }
                        Text {
                            text: "Use Key"
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: toolsTab.host.fMono
                            font.pixelSize: 9
                            color: toolsTab.host.cAccentFg
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: { toolsTab.qrInput = toolsTab.host.currentKey; toolsTab.generateQr(); }
                            }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 26
                        radius: toolsTab.host.rad6
                        color: toolsTab.host.cElevated
                        border.width: 1; border.color: toolsTab.host.cBorder
                        TextInput {
                            anchors { fill: parent; leftMargin: 6; rightMargin: 6 }
                            verticalAlignment: TextInput.AlignVCenter
                            text: toolsTab.qrInput
                            color: toolsTab.host.cText
                            font.family: toolsTab.host.fMono
                            font.pixelSize: 9
                            clip: true
                            onTextEdited: toolsTab.qrInput = text
                            onAccepted: toolsTab.generateQr()
                            onActiveFocusChanged: toolsTab.host.setInputFocus(this, activeFocus)
                            Text { anchors.fill: parent; verticalAlignment: Text.AlignVCenter; visible: toolsTab.qrInput === ""; text: "Secret, WIFI:... or otpauth://"; textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: toolsTab.host.fMono; font.pixelSize: 9; color: toolsTab.host.cTextDim }
                        }
                    }

                    Rectangle {
                        Layout.alignment: Qt.AlignHCenter
                        Layout.preferredWidth: 164
                        Layout.preferredHeight: 164
                        radius: toolsTab.host.rad8
                        color: "#FFFFFF"
                        border.width: 1
                        border.color: toolsTab.host.cBorder

                        Canvas {
                            id: qrCanvas
                            anchors.fill: parent
                            anchors.margins: 8
                            onPaint: {
                                const ctx = getContext("2d");
                                ctx.fillStyle = "#FFFFFF";
                                ctx.fillRect(0, 0, width, height);
                                const rows = toolsTab.qrRows;
                                const n = toolsTab.qrSize;
                                if (!rows || n <= 0) return;
                                const cell = Math.floor(Math.min(width, height) / n);
                                const offX = Math.floor((width - cell * n) / 2);
                                const offY = Math.floor((height - cell * n) / 2);
                                ctx.fillStyle = "#0F1117";
                                for (let y = 0; y < rows.length; y++) {
                                    const r = rows[y];
                                    for (let x = 0; x < r.length; x++) {
                                        if (r.charAt(x) === "1") {
                                            ctx.fillRect(offX + x * cell, offY + y * cell, cell, cell);
                                        }
                                    }
                                }
                            }
                        }

                        Text {
                            visible: toolsTab.qrSize === 0
                            anchors.centerIn: parent
                            text: "No QR"
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: toolsTab.host.fMono
                            font.pixelSize: 10
                            color: "#6B7280"
                        }
                    }
                }
            }
        }

        // 3. PASSWORD AUDITOR (Local patterns + HIBP k-Anonymity)
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: audCol.implicitHeight + 20
            radius: toolsTab.host.rad12
            color: toolsTab.host.cCard
            border.width: 1
            border.color: toolsTab.host.cBorder

            ColumnLayout {
                id: audCol
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 10 }
                spacing: 8

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    Text {
                        text: "PASSWORD AUDITOR (LOCAL + HIBP k-ANONYMITY)"
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        font.family: toolsTab.host.fMono
                        font.pixelSize: 10
                        font.bold: true
                        color: toolsTab.host.cAccentFg
                    }
                    Item { Layout.fillWidth: true }
                    Text {
                        visible: toolsTab.auditScore >= 0
                        text: "SCORE " + toolsTab.auditScore + "/100 · " + Math.round(toolsTab.auditBits) + " bits · " + toolsTab.auditCrack
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        font.family: toolsTab.host.fMono
                        font.pixelSize: 10
                        font.bold: true
                        color: toolsTab.auditScore < 40 ? toolsTab.host.cDanger : (toolsTab.auditScore < 70 ? toolsTab.host.cWarning : toolsTab.host.cSuccess)
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 30
                        radius: toolsTab.host.rad8
                        color: toolsTab.host.cElevated
                        border.width: 1; border.color: toolsTab.host.cBorder
                        TextInput {
                            anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
                            verticalAlignment: TextInput.AlignVCenter
                            echoMode: TextInput.Password
                            text: toolsTab.auditInput
                            color: toolsTab.host.cText
                            font.family: toolsTab.host.fMono
                            font.pixelSize: 10
                            clip: true
                            onTextEdited: toolsTab.auditInput = text
                            onAccepted: toolsTab.runAudit(false)
                            onActiveFocusChanged: toolsTab.host.setInputFocus(this, activeFocus)
                            Text { anchors.fill: parent; verticalAlignment: Text.AlignVCenter; visible: toolsTab.auditInput === ""; text: "Enter password to audit (empty = current Forge key)"; textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: toolsTab.host.fMono; font.pixelSize: 10; color: toolsTab.host.cTextDim }
                        }
                    }

                    Rectangle {
                        Layout.preferredHeight: 30; Layout.preferredWidth: 92
                        radius: toolsTab.host.rad8; color: toolsTab.host.cAccent
                        Text { anchors.centerIn: parent; text: "Audit Local"; textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: toolsTab.host.fMono; font.pixelSize: 10; font.bold: true; color: toolsTab.host.cOnAccent }
                        MouseArea { anchors.fill: parent; enabled: !toolsTab.auditBusy; cursorShape: Qt.PointingHandCursor; onClicked: toolsTab.runAudit(false) }
                    }

                    Rectangle {
                        Layout.preferredHeight: 30; Layout.preferredWidth: 112
                        radius: toolsTab.host.rad8; color: toolsTab.host.cElevated; border.width: 1; border.color: toolsTab.host.cBorder
                        Text { anchors.centerIn: parent; text: "Check HIBP (5ch)"; textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: toolsTab.host.fMono; font.pixelSize: 10; color: toolsTab.host.cText }
                        MouseArea { anchors.fill: parent; enabled: !toolsTab.auditBusy; cursorShape: Qt.PointingHandCursor; onClicked: toolsTab.runAudit(true) }
                    }
                }

                // Issues & HIBP Result
                ColumnLayout {
                    visible: toolsTab.auditScore >= 0
                    Layout.fillWidth: true
                    spacing: 4

                    Text {
                        visible: toolsTab.auditHibpChecked
                        text: toolsTab.auditHibpCount === 0
                              ? "✓ HIBP k-Anonymity: 0 known breaches found (only 5-char SHA-1 prefix sent)"
                              : ("⚠ HIBP BREACH: Seen " + toolsTab.auditHibpCount + " times in data leaks!")
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        font.family: toolsTab.host.fMono
                        font.pixelSize: 10
                        font.bold: true
                        color: toolsTab.auditHibpCount === 0 ? toolsTab.host.cSuccess : toolsTab.host.cDanger
                    }

                    Text {
                        visible: toolsTab.auditIssues.length === 0
                        text: "✓ No local pattern weaknesses detected (no repeats, runs, keyboard rows or dates)."
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        font.family: toolsTab.host.fMono
                        font.pixelSize: 10
                        color: toolsTab.host.cSuccess
                    }

                    Repeater {
                        model: toolsTab.auditIssues
                        delegate: Text {
                            id: issT
                            required property string modelData
                            text: "• " + modelData
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: toolsTab.host.fMono
                            font.pixelSize: 10
                            color: toolsTab.host.cDanger
                        }
                    }
                }
            }
        }

        // 4. RAM-ONLY SESSION HISTORY (max 15 keys, auto-clears in 5m)
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: ramCol.implicitHeight + 20
            radius: toolsTab.host.rad12
            color: toolsTab.host.cCard
            border.width: 1
            border.color: toolsTab.host.cBorder

            ColumnLayout {
                id: ramCol
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 10 }
                spacing: 6

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        text: "RAM SESSION HISTORY (" + toolsTab.host.ramHistory.length + "/15 · AUTO-WIPES IN 5M)"
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        font.family: toolsTab.host.fMono
                        font.pixelSize: 10
                        font.bold: true
                        color: toolsTab.host.cAccentFg
                    }
                    Item { Layout.fillWidth: true }
                    Rectangle {
                        Layout.preferredHeight: 22
                        Layout.preferredWidth: 82
                        radius: toolsTab.host.rad6
                        color: toolsTab.host.cDangerTint
                        border.width: 1; border.color: toolsTab.host.cDanger
                        Text { anchors.centerIn: parent; text: "Wipe RAM"; textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: toolsTab.host.fMono; font.pixelSize: 9; font.bold: true; color: toolsTab.host.isDark ? toolsTab.host.cDanger : "#B91C1C" }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { toolsTab.host.ramHistory = []; toolsTab.host.setStatus("RAM history wiped", false); } }
                    }
                }

                Text {
                    visible: toolsTab.host.ramHistory.length === 0
                    text: "No keys generated in this session yet (never written to disk)."
                    textFormat: Text.PlainText
                    renderType: Text.QtRendering
                    font.family: toolsTab.host.fMono
                    font.pixelSize: 10
                    color: toolsTab.host.cTextDim
                }

                Repeater {
                    model: toolsTab.host.ramHistory
                    delegate: Rectangle {
                        id: hRow
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.preferredHeight: 30
                        radius: toolsTab.host.rad6
                        color: toolsTab.host.cElevated
                        border.width: 1
                        border.color: toolsTab.host.cBorder

                        RowLayout {
                            anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
                            spacing: 8
                            Text {
                                text: String(hRow.modelData.time || "")
                                textFormat: Text.PlainText
                                renderType: Text.QtRendering
                                font.family: toolsTab.host.fMono
                                font.pixelSize: 9
                                color: toolsTab.host.cTextDim
                            }
                            Text {
                                Layout.fillWidth: true
                                text: {
                                    const v = String(hRow.modelData.value || "");
                                    return v.length > 10 ? (v.slice(0, 4) + "••••••••" + v.slice(-4)) : "••••••••";
                                }
                                textFormat: Text.PlainText
                                renderType: Text.QtRendering
                                font.family: toolsTab.host.fMono
                                font.pixelSize: 10
                                color: toolsTab.host.cText
                                elide: Text.ElideMiddle
                            }
                            Text {
                                text: String(hRow.modelData.mode || "") + " · " + String(hRow.modelData.bits || 0) + "b"
                                textFormat: Text.PlainText
                                renderType: Text.QtRendering
                                font.family: toolsTab.host.fMono
                                font.pixelSize: 9
                                color: toolsTab.host.cTextDim
                            }
                            Text {
                                text: "COPY"
                                textFormat: Text.PlainText
                                renderType: Text.QtRendering
                                font.family: toolsTab.host.fMono
                                font.pixelSize: 9
                                font.bold: true
                                color: toolsTab.host.cAccentFg
                            }
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: toolsTab.host.copySecretSafe(String(hRow.modelData.value || ""), "History key")
                        }
                    }
                }
            }
        }
    }
}
