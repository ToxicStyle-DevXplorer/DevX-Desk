// =========================================================================
// [UI] DEVX SETTINGS — TAB 7: LOCK SCREEN STUDIO (10 LOCK CONCEPTS)
// Lazy 3D/2D preview stage + lazy 1-of-10 gallery emblems (90% fewer nodes)
// =========================================================================
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import "../../theme"
import "../LockScreen"

Flickable {
    id: lockFlick
    required property var host

    readonly property bool animOn: !host.perfMode && host.durMul > 0
    readonly property var lockStyles: Theme.availableLockStyles

    readonly property var simStates: [
        { "id": "idle",     "lbl": "Idle"     },
        { "id": "typing",   "lbl": "Typing"   },
        { "id": "checking", "lbl": "Checking" },
        { "id": "error",    "lbl": "Error"    },
        { "id": "success",  "lbl": "Success"  }
    ]

    readonly property var activeStyleObj: {
        for (let i = 0; i < lockStyles.length; i++) {
            if (lockStyles[i].id === host.lockStyle) return lockStyles[i];
        }
        return lockStyles[0];
    }

    readonly property bool is3dStyle: host.lockStyle === "aether" || host.lockStyle === "chrono"
    property int previewChars: 8
    property string previewState: "typing"
    property real previewPhase: 0.0

    function repaint2d(): void {
        if (!is3dStyle && stagePreviewLoader.item && stagePreviewLoader.item.requestPaint) {
            stagePreviewLoader.item.requestPaint();
        }
    }

    function emblemFor(id: string): Component {
        switch (id) {
        case "aether":    return embAether;
        case "chrono":    return embChrono;
        case "phonk":     return embPhonk;
        case "vinyl":     return embVinyl;
        case "editorial": return embEditorial;
        case "prism":     return embPrism;
        case "bios":      return embBios;
        case "fighter":   return embFighter;
        case "synth":     return embSynth;
        case "vault":     return embVault;
        default:          return embPack;
        }
    }

    anchors.fill: parent
    anchors.rightMargin: -12
    contentHeight: lockCol.implicitHeight + 20
    clip: true
    pixelAligned: true
    interactive: contentHeight > height
    boundsBehavior: Flickable.StopAtBounds
    ScrollBar.vertical: SScrollBar { ui: lockFlick.host }

    Timer {
        interval: 28
        repeat: true
        running: lockFlick.visible && lockFlick.host.open && !lockFlick.is3dStyle && !lockFlick.host.perfMode && lockFlick.host.durMul > 0
        onTriggered: {
            lockFlick.previewPhase += (lockFlick.previewState === "checking" ? 0.09 : 0.032);
            lockFlick.repaint2d();
        }
    }

    onPreviewCharsChanged: repaint2d()
    onPreviewStateChanged: repaint2d()

    Connections {
        target: lockFlick.host
        function onLockStyleChanged(): void { lockFlick.repaint2d(); }
        function onAccentChanged(): void { lockFlick.repaint2d(); }
        function onIsDarkChanged(): void { lockFlick.repaint2d(); }
    }

    // Lazy preview stage components (only 1 instantiated at a time!)
    Component {
        id: aetherStageComp
        AetherLotus_UX {
            anchors.fill: parent
            lock: null
            themeHost: lockFlick.host
            allowOrbit: true
            autoOrbit: true
            demoPetalCount: lockFlick.previewChars
            demoState: lockFlick.previewState
        }
    }

    Component {
        id: chronoStageComp
        ChronosAstrolabe_UX {
            anchors.fill: parent
            lock: null
            themeHost: lockFlick.host
            allowOrbit: true
            autoOrbit: true
            demoPetalCount: lockFlick.previewChars
            demoState: lockFlick.previewState
        }
    }

    Component {
        id: canvas2dStageComp
        Canvas {
            anchors.fill: parent
            renderStrategy: Canvas.Cooperative
            Component.onCompleted: requestPaint()
            onPaint: {
                const ctx = getContext("2d");
                const W = width, H = height;
                if (W <= 2 || H <= 2) return;
                ctx.clearRect(0, 0, W, H);

                const sid = lockFlick.host.lockStyle;
                const st = lockFlick.previewState;
                const n = lockFlick.previewChars;
                const ph = lockFlick.previewPhase;
                const ac = st === "error" ? lockFlick.host.cDanger : lockFlick.host.accent;
                const fg = lockFlick.host.cText;
                const dm = lockFlick.host.cTextDim;
                const sf = lockFlick.host.cSurface;
                const isDark = lockFlick.host.isDark;

                function rgba(c, a) {
                    return "rgba(" + Math.round(c.r * 255) + "," + Math.round(c.g * 255) + "," + Math.round(c.b * 255) + "," + Math.max(0, Math.min(1, a)).toFixed(3) + ")";
                }

                // Precompute loop-invariant colors once per frame
                const colAc95 = rgba(ac, 0.95), colAc90 = rgba(ac, 0.90), colAc85 = rgba(ac, 0.85);
                const colAc75 = rgba(ac, 0.75), colAc72 = rgba(ac, 0.72), colAc55 = rgba(ac, 0.55);
                const colAc35 = rgba(ac, 0.35), colAc22 = rgba(ac, 0.22), colAc16 = rgba(ac, 0.16);
                const colFg95 = rgba(fg, 0.95), colFg85 = rgba(fg, 0.85), colFg60 = rgba(fg, 0.60);
                const colDm55 = rgba(dm, 0.55), colDm45 = rgba(dm, 0.45), colSf90 = rgba(sf, 0.90);
                const shake = st === "error" ? Math.sin(ph * 18) * 4 : 0;
                const twoPi = Math.PI * 2;

                if (sid === "phonk") {
                    ctx.lineWidth = 1.4;
                    for (let i = 0; i < 6; i++) {
                        const t = ((i / 6) + (ph * 0.14)) % 1.0;
                        const rw = W * (0.14 + t * 0.92), rh = H * (0.14 + t * 0.92);
                        ctx.strokeStyle = rgba(ac, (1 - t) * 0.55);
                        ctx.strokeRect(W * 0.5 - rw * 0.5 + shake, H * 0.5 - rh * 0.5, rw, rh);
                    }
                    ctx.fillStyle = colAc72;
                    for (let b = 0; b < 18; b++) {
                        const bh = 8 + Math.abs(Math.sin(ph * 2.2 + b * 0.6)) * 28;
                        ctx.fillRect(W * 0.5 - 90 + b * 10, H - 30 - bh, 6, bh);
                    }
                    ctx.fillStyle = colFg95;
                    ctx.font = "bold 34px 'JetBrainsMono Nerd Font'";
                    ctx.textAlign = "center";
                    ctx.fillText("20:07", W * 0.5 + shake, H * 0.44);
                    ctx.fillStyle = colAc22;
                    ctx.fillRect(W * 0.5 - 64 + shake, H * 0.54, 128, 18);
                    ctx.strokeStyle = colAc90;
                    ctx.strokeRect(W * 0.5 - 64 + shake, H * 0.54, 128, 18);
                    ctx.fillStyle = colAc95;
                    for (let k = 0; k < Math.min(12, n); k++) {
                        ctx.beginPath(); ctx.arc(W * 0.5 - 50 + k * 9 + shake, H * 0.54 + 9, 2.5, 0, twoPi); ctx.fill();
                    }
                } else if (sid === "vinyl") {
                    const vx = W * 0.30, vy = H * 0.52, vr = 56;
                    ctx.fillStyle = isDark ? "rgba(18,18,22,0.95)" : "rgba(30,32,38,0.88)";
                    ctx.beginPath(); ctx.arc(vx, vy, vr, 0, twoPi); ctx.fill();
                    ctx.strokeStyle = colAc75; ctx.lineWidth = 1.5;
                    for (let g = 18; g < vr; g += 9) {
                        ctx.beginPath(); ctx.arc(vx, vy, g, ph + g, ph + g + 1.8); ctx.stroke();
                    }
                    ctx.fillStyle = colAc90;
                    ctx.beginPath(); ctx.arc(vx, vy, 16, 0, twoPi); ctx.fill();
                    ctx.strokeStyle = colFg85; ctx.lineWidth = 2;
                    ctx.beginPath(); ctx.moveTo(vx + 46, vy - 50); ctx.lineTo(vx + 24, vy + 4); ctx.stroke();
                    ctx.fillStyle = colFg95; ctx.font = "bold 26px 'JetBrainsMono Nerd Font'"; ctx.textAlign = "left";
                    ctx.fillText("20:07", W * 0.56 + shake, H * 0.36);
                    ctx.fillStyle = colAc85; ctx.font = "11px sans-serif";
                    ctx.fillText("♪ Synced studio lyrics", W * 0.56, H * 0.52);
                    ctx.fillStyle = colDm55;
                    ctx.fillText("• ".repeat(Math.min(10, n)) || "PASSCODE", W * 0.56 + shake, H * 0.70);
                } else if (sid === "editorial") {
                    ctx.strokeStyle = colFg85; ctx.lineWidth = 2;
                    ctx.strokeRect(14, 14, W - 28, H - 28);
                    ctx.fillStyle = colAc16;
                    ctx.fillRect(14, 14, W * 0.42, H - 28);
                    ctx.fillStyle = colFg95; ctx.font = "bold 40px sans-serif"; ctx.textAlign = "left";
                    ctx.fillText("20", 26, 74); ctx.fillText("07", 26, 118);
                    ctx.fillStyle = colAc90; ctx.font = "bold 10px 'JetBrainsMono Nerd Font'";
                    ctx.fillText("VOL.09 // ISSUE", 26, H - 28);
                    ctx.fillStyle = colSf90; ctx.fillRect(W * 0.48 + shake, 34, W * 0.44, 54);
                    ctx.strokeStyle = colAc85; ctx.lineWidth = 1.5; ctx.strokeRect(W * 0.48 + shake, 34, W * 0.44, 54);
                    ctx.fillStyle = colFg95; ctx.font = "10px 'JetBrainsMono Nerd Font'";
                    ctx.fillText("PASS [" + n + "]", W * 0.52 + shake, 64);
                    ctx.fillStyle = colAc75;
                    for (let b = 0; b < 12; b++) {
                        const bh = 5 + Math.abs(Math.cos(ph * 2 + b * 0.7)) * 18;
                        ctx.fillRect(W * 0.50 + b * 11, H - 30 - bh, 6, bh);
                    }
                } else if (sid === "prism") {
                    const cx = W * 0.5 + shake, cy = H * 0.5;
                    ctx.strokeStyle = colAc75; ctx.lineWidth = 1.5;
                    ctx.beginPath(); ctx.arc(cx, cy, 52, ph, ph + Math.PI * 1.4); ctx.stroke();
                    ctx.strokeStyle = colFg60;
                    ctx.beginPath(); ctx.arc(cx, cy, 38, -ph * 1.2, -ph * 1.2 + Math.PI * 1.2); ctx.stroke();
                    ctx.strokeStyle = colDm45; ctx.lineWidth = 1;
                    ctx.strokeRect(14, 34, 66, H - 68);
                    ctx.strokeRect(W - 80, 34, 66, H - 68);
                    ctx.fillStyle = colFg95; ctx.font = "bold 20px 'JetBrainsMono Nerd Font'"; ctx.textAlign = "center";
                    ctx.fillText("20:07", cx, cy + 7);
                    ctx.fillStyle = colAc90; ctx.font = "9px 'JetBrainsMono Nerd Font'";
                    ctx.fillText("AUTH [" + n + "]", cx, H - 20);
                } else if (sid === "bios") {
                    ctx.strokeStyle = colDm55; ctx.lineWidth = 1;
                    ctx.strokeRect(12, 12, W - 24, 52);
                    ctx.strokeRect(12, 72, W - 24, 72);
                    ctx.strokeRect(12, 152, W - 24, 38);
                    ctx.fillStyle = colAc90; ctx.font = "bold 10px 'JetBrainsMono Nerd Font'"; ctx.textAlign = "left";
                    ctx.fillText("┌─ SYS OK · AUDIO OK · PAM READY ─┐", 20, 28);
                    ctx.fillStyle = colFg95; ctx.font = "bold 18px 'JetBrainsMono Nerd Font'";
                    ctx.fillText("20:07:42  //  ARCH", 20, 52);
                    ctx.fillStyle = colAc72;
                    for (let b = 0; b < 20; b++) {
                        const bh = 6 + Math.abs(Math.sin(ph * 2.5 + b * 0.5)) * 32;
                        ctx.fillRect(22 + b * 13, 134 - bh, 8, bh);
                    }
                    ctx.fillStyle = st === "error" ? colAc95 : colFg95; ctx.font = "10px 'JetBrainsMono Nerd Font'";
                    ctx.fillText("user@arch:~$ auth " + "█".repeat(Math.min(10, n)) + "_", 20 + shake, 175);
                } else if (sid === "fighter") {
                    const cx = W * 0.5 + shake, cy = H * 0.5;
                    ctx.save(); ctx.translate(cx, cy); ctx.rotate(Math.sin(ph) * 0.08);
                    ctx.strokeStyle = colAc55; ctx.lineWidth = 1.2;
                    ctx.beginPath();
                    for (let y = -48; y <= 48; y += 24) {
                        ctx.moveTo(-42, y); ctx.lineTo(-14, y); ctx.moveTo(14, y); ctx.lineTo(42, y);
                    }
                    ctx.stroke();
                    ctx.restore();
                    const boxR = Math.max(20, 56 - n * 3);
                    ctx.strokeStyle = colAc90; ctx.lineWidth = 1.6;
                    ctx.strokeRect(cx - boxR, cy - boxR * 0.65, boxR * 2, boxR * 1.3);
                    ctx.fillStyle = colFg95; ctx.font = "bold 18px 'JetBrainsMono Nerd Font'"; ctx.textAlign = "center";
                    ctx.fillText("20:07", cx, cy + 6);
                    ctx.fillStyle = colAc90; ctx.font = "9px 'JetBrainsMono Nerd Font'";
                    ctx.fillText(n > 0 ? "TARGET LOCKED [" + n + "]" : "SEARCHING...", cx, H - 18);
                } else if (sid === "synth") {
                    const hy = H * 0.55, sr = 38;
                    ctx.fillStyle = colAc85;
                    ctx.beginPath(); ctx.arc(W * 0.5, hy - 8, sr, Math.PI, twoPi); ctx.fill();
                    ctx.fillStyle = isDark ? "#05060a" : rgba(lockFlick.host.cBg, 0.96);
                    for (let y = hy - 26; y < hy - 4; y += 6) ctx.fillRect(W * 0.5 - sr, y, sr * 2, 2);
                    ctx.strokeStyle = colAc85; ctx.lineWidth = 1.5;
                    ctx.beginPath(); ctx.moveTo(0, hy); ctx.lineTo(W, hy); ctx.stroke();
                    ctx.strokeStyle = colAc35; ctx.lineWidth = 1;
                    ctx.beginPath();
                    for (let i = -5; i <= 5; i++) {
                        ctx.moveTo(W * 0.5 + i * 14, hy); ctx.lineTo(W * 0.5 + i * 62, H);
                    }
                    ctx.stroke();
                    for (let r = 0; r < 5; r++) {
                        const t = ((r / 5) + (ph * 0.25)) % 1.0;
                        const gy = hy + t * t * (H - hy);
                        ctx.strokeStyle = rgba(ac, 0.45 * t);
                        ctx.beginPath(); ctx.moveTo(0, gy); ctx.lineTo(W, gy); ctx.stroke();
                    }
                    ctx.fillStyle = colFg95; ctx.font = "bold 20px 'JetBrainsMono Nerd Font'"; ctx.textAlign = "center";
                    ctx.fillText("20:07", W * 0.5 + shake, 36);
                    ctx.fillStyle = colAc95; ctx.font = "bold 10px 'JetBrainsMono Nerd Font'";
                    ctx.fillText("»".repeat(Math.min(12, n)) || "STBY", W * 0.5 + shake, hy + 16);
                } else if (sid === "vault") {
                    const cx = W * 0.5 + shake, cy = H * 0.52;
                    const openOff = st === "success" ? 36 : 0;
                    ctx.strokeStyle = colDm45; ctx.lineWidth = 2;
                    ctx.beginPath();
                    ctx.moveTo(W * 0.5 - openOff, 0); ctx.lineTo(W * 0.5 - openOff, H);
                    ctx.moveTo(W * 0.5 + openOff, 0); ctx.lineTo(W * 0.5 + openOff, H);
                    ctx.stroke();
                    const boltAng = (n * 15 * Math.PI / 180) + (st === "checking" ? ph * 2.5 : 0);
                    ctx.strokeStyle = colAc75; ctx.lineWidth = 4;
                    for (let k = 0; k < 6; k++) {
                        const a = boltAng + k * (Math.PI / 3);
                        ctx.beginPath(); ctx.arc(cx, cy, 48, a, a + 0.65); ctx.stroke();
                    }
                    ctx.strokeStyle = colFg60; ctx.lineWidth = 1.5;
                    ctx.beginPath(); ctx.arc(cx, cy, 62, 0, twoPi); ctx.stroke();
                    ctx.beginPath(); ctx.arc(cx, cy, 32, 0, twoPi); ctx.stroke();
                    ctx.fillStyle = colFg95; ctx.font = "bold 16px 'JetBrainsMono Nerd Font'"; ctx.textAlign = "center";
                    ctx.fillText("20:07", cx, cy + 5);
                } else {
                    // Style Pack exclusive / custom lockscreen preview (Pixel CRT Terminal aesthetic)
                    ctx.strokeStyle = colAc90; ctx.lineWidth = 2;
                    ctx.strokeRect(14 + shake, 14, W - 28, H - 28);
                    ctx.fillStyle = colAc22;
                    ctx.fillRect(14 + shake, 14, W - 28, 22);
                    ctx.fillStyle = colFg95; ctx.font = "bold 10px 'JetBrainsMono Nerd Font'"; ctx.textAlign = "left";
                    ctx.fillText("PIXEL OS // " + String(sid).toUpperCase(), 22 + shake, 29);
                    ctx.fillStyle = colFg95; ctx.font = "bold 38px 'JetBrainsMono Nerd Font'"; ctx.textAlign = "center";
                    ctx.fillText("20:07", W * 0.5 + shake, H * 0.52);
                    ctx.strokeStyle = colAc85; ctx.lineWidth = 1.5;
                    ctx.strokeRect(W * 0.5 - 86 + shake, H * 0.64, 172, 24);
                    ctx.fillStyle = colAc95;
                    for (let k = 0; k < Math.min(14, n); k++) {
                        ctx.fillRect(W * 0.5 - 78 + k * 11 + shake, H * 0.64 + 6, 7, 12);
                    }
                    ctx.fillStyle = colDm55; ctx.font = "9px 'JetBrainsMono Nerd Font'";
                    ctx.fillText(st.toUpperCase() + " · STYLE PACK", W * 0.5 + shake, H - 22);
                }
            }
        }
    }

    // 10 Lightweight Emblem Components (only 1 instantiated per gallery tile!)
    Component {
        id: embAether
        Item {
            anchors.fill: parent
            Rectangle { anchors.top: parent.top; anchors.left: parent.left; anchors.margins: 6; width: 22; height: 7; radius: 3; color: Qt.alpha(lockFlick.host.accent, 0.45) }
            Rectangle { anchors.centerIn: parent; anchors.verticalCenterOffset: 8; width: 44; height: 18; radius: 9; color: Qt.alpha(lockFlick.host.accent, 0.18); border.width: 1.4; border.color: lockFlick.host.accent; rotation: -10 }
            Rectangle { anchors.centerIn: parent; anchors.verticalCenterOffset: -8; width: 40; height: 16; radius: 8; color: "transparent"; border.width: 1.2; border.color: lockFlick.host.cText; rotation: 10 }
        }
    }
    Component {
        id: embChrono
        Item {
            anchors.fill: parent
            Rectangle { anchors.centerIn: parent; width: 48; height: 48; radius: 24; color: "transparent"; border.width: 1.4; border.color: lockFlick.host.accent }
            Rectangle { anchors.centerIn: parent; width: 44; height: 22; radius: 11; color: "transparent"; border.width: 1.2; border.color: lockFlick.host.cText; rotation: 32 }
            Rectangle { anchors.centerIn: parent; width: 38; height: 18; radius: 9; color: "transparent"; border.width: 1.1; border.color: lockFlick.host.accent; rotation: -38 }
            Rectangle { anchors.centerIn: parent; width: 8; height: 8; radius: 4; color: lockFlick.host.accent }
        }
    }
    Component {
        id: embPhonk
        Item {
            anchors.fill: parent
            Rectangle { anchors.centerIn: parent; width: 58; height: 46; color: "transparent"; border.width: 1.2; border.color: Qt.alpha(lockFlick.host.accent, 0.45) }
            Rectangle { anchors.centerIn: parent; width: 38; height: 30; color: "transparent"; border.width: 1.4; border.color: lockFlick.host.accent }
            Text { anchors.centerIn: parent; text: "20:07"; textFormat: Text.PlainText; color: lockFlick.host.cText; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 9; font.bold: true }
        }
    }
    Component {
        id: embVinyl
        Item {
            anchors.fill: parent
            Rectangle { anchors.centerIn: parent; width: 46; height: 46; radius: 23; color: "#181a20"; border.width: 1.4; border.color: lockFlick.host.accent }
            Rectangle { anchors.centerIn: parent; width: 16; height: 16; radius: 8; color: lockFlick.host.accent }
            Rectangle { anchors.centerIn: parent; width: 4; height: 4; radius: 2; color: lockFlick.host.cBg }
        }
    }
    Component {
        id: embEditorial
        Item {
            anchors.fill: parent
            Rectangle { anchors.left: parent.left; anchors.top: parent.top; anchors.bottom: parent.bottom; width: parent.width * 0.45; color: Qt.alpha(lockFlick.host.accent, 0.22) }
            Text { anchors.left: parent.left; anchors.leftMargin: 6; anchors.verticalCenter: parent.verticalCenter; text: "20\n07"; textFormat: Text.PlainText; color: lockFlick.host.cText; font.pixelSize: 13; font.bold: true; lineHeight: 0.9 }
            Rectangle { anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter; width: 28; height: 22; color: "transparent"; border.width: 1.2; border.color: lockFlick.host.accent }
        }
    }
    Component {
        id: embPrism
        Item {
            anchors.fill: parent
            Rectangle { anchors.left: parent.left; anchors.leftMargin: 6; anchors.verticalCenter: parent.verticalCenter; width: 10; height: 36; color: Qt.alpha(lockFlick.host.cText, 0.14) }
            Rectangle { anchors.right: parent.right; anchors.rightMargin: 6; anchors.verticalCenter: parent.verticalCenter; width: 10; height: 36; color: Qt.alpha(lockFlick.host.cText, 0.14) }
            Rectangle { anchors.centerIn: parent; width: 34; height: 34; radius: 17; color: "transparent"; border.width: 1.5; border.color: lockFlick.host.accent }
        }
    }
    Component {
        id: embBios
        Item {
            anchors.fill: parent
            Rectangle { anchors.fill: parent; anchors.margins: 7; color: "transparent"; border.width: 1; border.color: Qt.alpha(lockFlick.host.accent, 0.6) }
            Text { anchors.centerIn: parent; text: "SYS OK\n> _"; textFormat: Text.PlainText; color: lockFlick.host.accent; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 9; font.bold: true }
        }
    }
    Component {
        id: embFighter
        Item {
            anchors.fill: parent
            Rectangle { anchors.centerIn: parent; width: 32; height: 24; color: "transparent"; border.width: 1.4; border.color: lockFlick.host.accent }
            Rectangle { anchors.centerIn: parent; width: 52; height: 1; color: Qt.alpha(lockFlick.host.accent, 0.5) }
            Rectangle { anchors.centerIn: parent; width: 1; height: 38; color: Qt.alpha(lockFlick.host.accent, 0.5) }
        }
    }
    Component {
        id: embSynth
        Item {
            anchors.fill: parent
            Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: 18; width: 30; height: 30; radius: 15; color: Qt.alpha(lockFlick.host.accent, 0.85) }
            Rectangle { anchors.left: parent.left; anchors.right: parent.right; y: 36; height: parent.height - 36; color: lockFlick.host.isDark ? "#0b0d14" : lockFlick.host.cSurface }
            Rectangle { anchors.left: parent.left; anchors.right: parent.right; y: 36; height: 1.5; color: lockFlick.host.accent }
        }
    }
    Component {
        id: embVault
        Item {
            anchors.fill: parent
            Rectangle { anchors.centerIn: parent; width: 46; height: 46; radius: 23; color: "transparent"; border.width: 2; border.color: lockFlick.host.accent }
            Rectangle { anchors.centerIn: parent; width: 28; height: 28; radius: 14; color: "transparent"; border.width: 1.5; border.color: lockFlick.host.cText }
            Rectangle { anchors.centerIn: parent; width: 1; height: parent.height; color: Qt.alpha(lockFlick.host.cTextDim, 0.4) }
        }
    }
    Component {
        id: embPack
        Item {
            anchors.fill: parent
            Rectangle { anchors.fill: parent; anchors.margins: 8; color: "transparent"; border.width: 2; border.color: lockFlick.host.accent }
            Rectangle { anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right; anchors.margins: 8; height: 10; color: Qt.alpha(lockFlick.host.accent, 0.28) }
            Text { anchors.centerIn: parent; anchors.verticalCenterOffset: 4; text: "20:07\n[███_]"; textFormat: Text.PlainText; horizontalAlignment: Text.AlignHCenter; color: lockFlick.host.cText; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 9; font.bold: true }
        }
    }

    ColumnLayout {
        id: lockCol
        width: lockFlick.width - 28
        spacing: 12

        // 1. LIVE INTERACTIVE PREVIEW STAGE
        SettingsKit_UI.SCard {
            ui: lockFlick.host
            title: "Active Lock Screen: " + lockFlick.activeStyleObj.name
            subtitle: lockFlick.activeStyleObj.sub + "  ·  " + lockFlick.activeStyleObj.file
            icon: "\uf023"
            stamp: lockFlick.is3dStyle ? "[ FRAME // 360° 3D STUDIO ]" : "[ FRAME // LIVE PREVIEW ]"

            RowLayout {
                Layout.fillWidth: true
                spacing: 14

                Rectangle {
                    id: stageBox
                    Layout.preferredWidth: 320
                    Layout.preferredHeight: 204
                    radius: lockFlick.host.r(16)
                    color: lockFlick.host.isDark ? "#05060a" : lockFlick.host.glass(lockFlick.host.cBg, 0.96)
                    border.width: 1.5
                    border.color: lockFlick.previewState === "error" ? lockFlick.host.cDanger : lockFlick.host.accent
                    clip: true

                    // Single lazy Loader (only active preview style is instantiated!)
                    Loader {
                        id: stagePreviewLoader
                        anchors.fill: parent
                        active: lockFlick.visible && lockFlick.host.open
                        sourceComponent: lockFlick.host.lockStyle === "aether" ? aetherStageComp
                                       : (lockFlick.host.lockStyle === "chrono" ? chronoStageComp : canvas2dStageComp)
                    }

                    Rectangle {
                        anchors.top: parent.top; anchors.left: parent.left; anchors.margins: 8
                        height: 18; width: hintT.implicitWidth + 12; radius: 9
                        color: Qt.alpha(lockFlick.host.cBg, 0.78)
                        border.width: 1; border.color: Qt.alpha(lockFlick.host.cText, 0.16)
                        Text {
                            id: hintT; anchors.centerIn: parent
                            text: lockFlick.is3dStyle ? "DRAG 360° · ZOOM · RMB RESET" : "LIVE THEME PREVIEW"
                            textFormat: Text.PlainText
                            color: lockFlick.host.cTextDim; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 8
                        }
                    }

                    Rectangle {
                        anchors.bottom: parent.bottom; anchors.right: parent.right; anchors.margins: 8
                        height: 20; width: stTag.implicitWidth + 14; radius: 10
                        color: Qt.alpha(lockFlick.host.accent, 0.22)
                        border.width: 1; border.color: lockFlick.host.accent
                        Text {
                            id: stTag; anchors.centerIn: parent
                            text: lockFlick.activeStyleObj.badge + " · " + lockFlick.activeStyleObj.id.toUpperCase()
                            textFormat: Text.PlainText
                            color: lockFlick.host.cText; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 9; font.bold: true
                        }
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    SettingsKit_UI.SText {
                        ui: lockFlick.host
                        text: lockFlick.is3dStyle ? "Interactive 360° 3D Inspector" : "Interactive Lock Preview Simulator"
                        size: 13; font.bold: true
                        Layout.fillWidth: true
                    }
                    SettingsKit_UI.SText {
                        ui: lockFlick.host; dim: true; size: 11
                        text: "Simulated passcode: " + lockFlick.previewChars + " chars  ·  State: " + lockFlick.previewState.toUpperCase()
                              + (lockFlick.is3dStyle ? "  (drag & scroll on the 3D viewport!)" : "")
                        wrapMode: Text.WordWrap
                        Layout.fillWidth: true
                    }

                    SettingsKit_UI.SSlider {
                        ui: lockFlick.host
                        Layout.fillWidth: true
                        from: 0; to: 16; stepSize: 1
                        value: lockFlick.previewChars
                        onMoved: (v) => lockFlick.previewChars = Math.round(v)
                    }

                    Flow {
                        Layout.fillWidth: true; spacing: 6
                        Repeater {
                            model: lockFlick.simStates
                            delegate: SettingsKit_UI.SChip {
                                required property var modelData
                                ui: lockFlick.host
                                text: modelData.lbl
                                selected: lockFlick.previewState === modelData.id
                                onClicked: {
                                    lockFlick.previewState = modelData.id;
                                    const it = stagePreviewLoader.item;
                                    if (it && lockFlick.is3dStyle) {
                                        if (modelData.id === "error" && it.triggerError) it.triggerError();
                                        else if (modelData.id === "success" && it.triggerSuccess) it.triggerSuccess();
                                    }
                                }
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true; spacing: 8
                        SettingsKit_UI.SButton {
                            ui: lockFlick.host; primary: true; icon: "\uf023"; text: "Test Lock Screen Now"
                            onClicked: Quickshell.execDetached(["quickshell", "-p", Quickshell.shellPath("lock.qml")])
                        }
                        SettingsKit_UI.SButton {
                            ui: lockFlick.host; primary: false; icon: "\uf1fc"; text: "Visual Style"
                            onClicked: Theme.openComponentStyle("lock-screen", "Lock Screen")
                        }
                        SettingsKit_UI.SButton {
                            ui: lockFlick.host; primary: false; icon: "\uf1fc"; text: "Appearance"
                            onClicked: lockFlick.host.switchTab(4)
                        }
                    }
                }
            }
        }

        // 2. FULL LOCK SCREEN GALLERY (10 BUILT-IN + STYLE PACK EXCLUSIVES)
        SettingsKit_UI.SCard {
            ui: lockFlick.host
            title: "Lock Screen Concepts (" + lockFlick.lockStyles.length + " Styles)"
            subtitle: "Every style adapts automatically to your active OS theme, Light/Dark mode, dynamic colors, and motion profile"
            icon: "\uf009"
            stamp: "[ GALLERY // 01–" + (lockFlick.lockStyles.length < 10 ? "0" : "") + lockFlick.lockStyles.length + " ]"

            GridLayout {
                Layout.fillWidth: true
                columns: 2
                columnSpacing: 10
                rowSpacing: 10

                Repeater {
                    model: lockFlick.lockStyles
                    delegate: Rectangle {
                        id: lsTile
                        required property var modelData
                        readonly property bool isSel: lockFlick.host.lockStyle === modelData.id

                        Layout.fillWidth: true
                        Layout.preferredHeight: 108
                        radius: lockFlick.host.r(18)
                        color: isSel ? lockFlick.host.glass(lockFlick.host.accent, 0.14) : lockFlick.host.glass(lockFlick.host.cBg, 0.62)
                        border.width: isSel ? 2 : 1
                        border.color: isSel ? lockFlick.host.accent
                                    : (lsM.containsMouse ? lockFlick.host.glass(lockFlick.host.cText, 0.24) : lockFlick.host.glass(lockFlick.host.cText, 0.10))
                        scale: lsM.pressed ? 0.97 : (lockFlick.host.hoverFx && lsM.containsMouse ? 1.015 : 1.0)
                        Behavior on scale { enabled: lockFlick.animOn; NumberAnimation { duration: lockFlick.host.dur(140); easing.type: lockFlick.host.easeEmph; easing.overshoot: lockFlick.host.overshoot } }
                        Behavior on border.color { enabled: lockFlick.animOn; ColorAnimation { duration: lockFlick.host.dur(140) } }

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: 12
                            spacing: 12

                            Rectangle {
                                Layout.preferredWidth: 84
                                Layout.fillHeight: true
                                radius: lockFlick.host.r(12)
                                color: lockFlick.host.isDark ? "#0b0d14" : Qt.alpha(lockFlick.host.cSurface, 0.96)
                                border.width: 1
                                border.color: lsTile.isSel ? lockFlick.host.accent : Qt.alpha(lockFlick.host.cText, 0.14)
                                clip: true

                                Loader {
                                    anchors.fill: parent
                                    sourceComponent: lockFlick.emblemFor(lsTile.modelData.id)
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 4

                                RowLayout {
                                    Layout.fillWidth: true; spacing: 6
                                    SettingsKit_UI.SText { ui: lockFlick.host; text: lsTile.modelData.name; size: 13; font.bold: true; Layout.fillWidth: true }
                                    Rectangle {
                                        visible: Boolean(lsTile.modelData.onlyForStyle)
                                        Layout.preferredHeight: 18; Layout.preferredWidth: exclT.implicitWidth + 10; radius: 4
                                        color: Qt.alpha(lockFlick.host.accent, 0.18)
                                        border.width: 1; border.color: lockFlick.host.accent
                                        Text {
                                            id: exclT; anchors.centerIn: parent
                                            text: "STYLE EXCLUSIVE"
                                            textFormat: Text.PlainText
                                            color: lockFlick.host.accent
                                            font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 8; font.bold: true
                                        }
                                    }
                                    Rectangle {
                                        visible: lsTile.modelData.tag3d || lsTile.isSel
                                        Layout.preferredHeight: 18; Layout.preferredWidth: bdgT.implicitWidth + 10; radius: 9
                                        color: lsTile.isSel ? lockFlick.host.accent : Qt.alpha(lockFlick.host.accent, 0.18)
                                        Text {
                                            id: bdgT; anchors.centerIn: parent
                                            text: lsTile.isSel ? "ACTIVE" : "3D"
                                            textFormat: Text.PlainText
                                            color: lsTile.isSel ? lockFlick.host.onAccent : lockFlick.host.accent
                                            font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 8; font.bold: true
                                        }
                                    }
                                }

                                SettingsKit_UI.SText {
                                    ui: lockFlick.host; dim: true; size: 10
                                    text: lsTile.modelData.sub
                                    wrapMode: Text.WordWrap; maximumLineCount: 2; Layout.fillWidth: true
                                }

                                Text {
                                    text: lsTile.modelData.file
                                    textFormat: Text.PlainText
                                    color: lsTile.isSel ? lockFlick.host.accent : lockFlick.host.cTextDim
                                    opacity: lsTile.isSel ? 0.95 : 0.65
                                    font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 9
                                }
                            }
                        }

                        MouseArea {
                            id: lsM
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                lockFlick.host.lockStyle = lsTile.modelData.id;
                                if (!lsTile.modelData.onlyForStyle) lockFlick.host.baseLockStyle = lsTile.modelData.id;
                                lockFlick.host.notify("Lock Screen: " + lsTile.modelData.name);
                            }
                        }
                    }
                }
            }
        }
    }
}
