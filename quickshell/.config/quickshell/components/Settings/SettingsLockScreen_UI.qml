// =========================================================================
// [UI] DEVX SETTINGS — TAB 7: LOCK SCREEN STUDIO (10 LOCK CONCEPTS)
// Dedicated LockScreen tab with authentic live animated preview for ALL 10
// styles (including interactive 360° AetherLotus_UX & ChronosAstrolabe_UX),
// full Light/Dark theme adaptation, 5-state simulator & 10-style gallery
// =========================================================================
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import "../../theme"
import "../../services"
import "../LockScreen"

Flickable {
    id: lockFlick
    required property var host
    anchors.fill: parent
    anchors.rightMargin: -12
    contentHeight: lockCol.implicitHeight + 20
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    ScrollBar.vertical: SScrollBar { ui: host }

    readonly property var lockStyles: [
        { id: "aether",    name: "Aether Lotus (3D)",    sub: "360° HiDPI Glass Flower · Faceted Petals · 10 FX",     file: "LockAetherLotus_UI.qml",      badge: "09", tag3d: true },
        { id: "chrono",    name: "Chronos Astrolabe (3D)", sub: "360° 3-Axis Crystal Armillary · 3D Clock · Satellites", file: "LockChronosAstrolabe_UI.qml", badge: "10", tag3d: true },
        { id: "phonk",     name: "Phonk Tunnel",         sub: "3D Beat Tilt · Tunnel · Cava + Lyrics",                 file: "LockPhonkTunnel_UI.qml",      badge: "01", tag3d: false },
        { id: "vinyl",     name: "Vinyl Lyric Deck",     sub: "Spinning Platter · Radial Cava · Studio Lyrics",        file: "LockVinylDeck_UI.qml",        badge: "02", tag3d: false },
        { id: "editorial", name: "Editorial Poster",     sub: "Manga Cover · Mirrored Cava · Dialogue Lyrics",         file: "LockEditorialPoster_UI.qml",  badge: "03", tag3d: false },
        { id: "prism",     name: "Prism HUD",            sub: "Dual-Ring Radar · Telemetry Wings · Console",           file: "LockPrismHud_UI.qml",         badge: "04", tag3d: false },
        { id: "bios",      name: "Minimal BIOS Matrix",  sub: "Clean btop TUI · POST Cascade · Block Cava",            file: "LockBiosMatrix_UI.qml",       badge: "05", tag3d: false },
        { id: "fighter",   name: "Ace Combat HUD",       sub: "Collimator Pitch Ladder · Target Lock · Comms",         file: "LockFighterHud_UI.qml",       badge: "06", tag3d: false },
        { id: "synth",     name: "Synthwave Horizon",    sub: "55/45 Sun & 3D Grid · Hyperjump · VHS OSD",             file: "LockSynthHorizon_UI.qml",     badge: "07", tag3d: false },
        { id: "vault",     name: "Biometric Vault",      sub: "3-Ring Bolt Lock · +15° Dial · Blast Doors",            file: "LockCyberVault_UI.qml",       badge: "08", tag3d: false }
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

    // Drives smooth live preview animation for all 8 non-3D lock styles
    Timer {
        interval: 28
        repeat: true
        running: lockFlick.visible && host.open && !lockFlick.is3dStyle && !host.perfMode && host.durMul > 0
        onTriggered: {
            lockFlick.previewPhase += (lockFlick.previewState === "checking" ? 0.09 : 0.032);
            stylePreviewCanvas.requestPaint();
        }
    }

    onPreviewCharsChanged: if (!is3dStyle) stylePreviewCanvas.requestPaint()
    onPreviewStateChanged: if (!is3dStyle) stylePreviewCanvas.requestPaint()

    Connections {
        target: lockFlick.host
        function onLockStyleChanged() { stylePreviewCanvas.requestPaint(); }
        function onAccentChanged() { stylePreviewCanvas.requestPaint(); }
        function onIsDarkChanged() { stylePreviewCanvas.requestPaint(); }
    }

    ColumnLayout {
        id: lockCol
        width: lockFlick.width - 28
        spacing: 12

        // =================================================================
        // 1. LIVE INTERACTIVE PREVIEW STAGE (SWITCHES FOR ALL 10 STYLES!)
        // =================================================================
        SettingsKit_UI.SCard {
            ui: host
            title: "Active Lock Screen: " + lockFlick.activeStyleObj.name
            subtitle: lockFlick.activeStyleObj.sub + "  ·  " + lockFlick.activeStyleObj.file
            icon: "\uf023"
            stamp: lockFlick.is3dStyle ? "[ FRAME // 360° 3D STUDIO ]" : "[ FRAME // LIVE PREVIEW ]"

            RowLayout {
                Layout.fillWidth: true
                spacing: 14

                // Live Preview Stage Box
                Rectangle {
                    id: stageBox
                    Layout.preferredWidth: 320
                    Layout.preferredHeight: 204
                    radius: host.r(16)
                    color: host.isDark ? "#05060a" : host.glass(host.cBg, 0.96)
                    border.width: 1.5
                    border.color: lockFlick.previewState === "error" ? host.cDanger : host.accent
                    clip: true

                    // A) Live 360° Aether Lotus preview (only active when style === "aether")
                    AetherLotus_UX {
                        id: previewLotus
                        anchors.fill: parent
                        visible: lockFlick.visible && host.open && host.lockStyle === "aether"
                        lock: null
                        themeHost: lockFlick.host
                        allowOrbit: true
                        autoOrbit: true
                        demoPetalCount: lockFlick.previewChars
                        demoState: lockFlick.previewState
                    }

                    // B) Live 360° Chronos Astrolabe preview (only active when style === "chrono")
                    ChronosAstrolabe_UX {
                        id: previewChrono
                        anchors.fill: parent
                        visible: lockFlick.visible && host.open && host.lockStyle === "chrono"
                        lock: null
                        themeHost: lockFlick.host
                        allowOrbit: true
                        autoOrbit: true
                        demoPetalCount: lockFlick.previewChars
                        demoState: lockFlick.previewState
                    }

                    // C) Authentic live animated preview for ALL other 8 lockscreen styles!
                    Canvas {
                        id: stylePreviewCanvas
                        anchors.fill: parent
                        visible: !lockFlick.is3dStyle
                        onPaint: {
                            const ctx = getContext("2d");
                            const W = width, H = height;
                            if (W <= 2 || H <= 2) return;
                            ctx.clearRect(0, 0, W, H);

                            const sid = host.lockStyle;
                            const st = lockFlick.previewState;
                            const n = lockFlick.previewChars;
                            const ph = lockFlick.previewPhase;
                            const ac = st === "error" ? host.cDanger : host.accent;
                            const fg = host.cText;
                            const dm = host.cTextDim;
                            const sf = host.cSurface;
                            const isDark = host.isDark;

                            function rgba(c, a) {
                                return "rgba(" + Math.round(c.r*255) + "," + Math.round(c.g*255) + "," + Math.round(c.b*255) + "," + Math.max(0, Math.min(1, a)).toFixed(3) + ")";
                            }

                            const shake = st === "error" ? Math.sin(ph * 18) * 4 : 0;

                            if (sid === "phonk") {
                                // 3D perspective tunnel + bold time + mirrored CAVA
                                for (let i = 0; i < 6; i++) {
                                    const t = ((i / 6) + (ph * 0.14)) % 1.0;
                                    const rw = W * (0.14 + t * 0.92), rh = H * (0.14 + t * 0.92);
                                    ctx.strokeStyle = rgba(ac, (1 - t) * 0.55);
                                    ctx.lineWidth = 1.4;
                                    ctx.strokeRect(W*0.5 - rw*0.5 + shake, H*0.5 - rh*0.5, rw, rh);
                                }
                                // CAVA bars
                                for (let b = 0; b < 18; b++) {
                                    const bh = 8 + Math.abs(Math.sin(ph * 2.2 + b * 0.6)) * 28;
                                    ctx.fillStyle = rgba(ac, 0.72);
                                    ctx.fillRect(W*0.5 - 90 + b*10, H - 30 - bh, 6, bh);
                                }
                                ctx.fillStyle = rgba(fg, 0.95);
                                ctx.font = "bold 34px 'JetBrainsMono Nerd Font'";
                                ctx.textAlign = "center";
                                ctx.fillText("20:07", W*0.5 + shake, H*0.44);
                                // Password bar
                                ctx.fillStyle = rgba(ac, 0.22);
                                ctx.fillRect(W*0.5 - 64 + shake, H*0.54, 128, 18);
                                ctx.strokeStyle = rgba(ac, 0.9); ctx.strokeRect(W*0.5 - 64 + shake, H*0.54, 128, 18);
                                for (let k = 0; k < Math.min(12, n); k++) {
                                    ctx.fillStyle = rgba(ac, 0.95);
                                    ctx.beginPath(); ctx.arc(W*0.5 - 50 + k*9 + shake, H*0.54 + 9, 2.5, 0, Math.PI*2); ctx.fill();
                                }
                            } else if (sid === "vinyl") {
                                // Spinning vinyl platter + radial CAVA + studio lyrics right
                                const vx = W * 0.30, vy = H * 0.52, vr = 56;
                                ctx.fillStyle = isDark ? "rgba(18,18,22,0.95)" : "rgba(30,32,38,0.88)";
                                ctx.beginPath(); ctx.arc(vx, vy, vr, 0, Math.PI*2); ctx.fill();
                                ctx.strokeStyle = rgba(ac, 0.75); ctx.lineWidth = 1.5;
                                for (let g = 18; g < vr; g += 9) {
                                    ctx.beginPath(); ctx.arc(vx, vy, g, ph + g, ph + g + 1.8); ctx.stroke();
                                }
                                ctx.fillStyle = rgba(ac, 0.9);
                                ctx.beginPath(); ctx.arc(vx, vy, 16, 0, Math.PI*2); ctx.fill();
                                // Tonearm
                                ctx.strokeStyle = rgba(fg, 0.85); ctx.lineWidth = 2;
                                ctx.beginPath(); ctx.moveTo(vx + 46, vy - 50); ctx.lineTo(vx + 24, vy + 4); ctx.stroke();
                                // Right clock & lyrics
                                ctx.fillStyle = rgba(fg, 0.94); ctx.font = "bold 26px 'JetBrainsMono Nerd Font'"; ctx.textAlign = "left";
                                ctx.fillText("20:07", W*0.56 + shake, H*0.36);
                                ctx.fillStyle = rgba(ac, 0.85); ctx.font = "11px sans-serif";
                                ctx.fillText("♪ Synced studio lyrics", W*0.56, H*0.52);
                                ctx.fillStyle = rgba(dm, 0.65);
                                ctx.fillText("• ".repeat(Math.min(10, n)) || "PASSCODE", W*0.56 + shake, H*0.70);
                            } else if (sid === "editorial") {
                                // Manga cover poster spread
                                ctx.strokeStyle = rgba(fg, 0.8); ctx.lineWidth = 2;
                                ctx.strokeRect(14, 14, W - 28, H - 28);
                                ctx.fillStyle = rgba(ac, 0.16);
                                ctx.fillRect(14, 14, W * 0.42, H - 28);
                                ctx.fillStyle = rgba(fg, 0.95); ctx.font = "bold 40px sans-serif"; ctx.textAlign = "left";
                                ctx.fillText("20", 26, 74); ctx.fillText("07", 26, 118);
                                ctx.fillStyle = rgba(ac, 0.9); ctx.font = "bold 10px 'JetBrainsMono Nerd Font'";
                                ctx.fillText("VOL.09 // ISSUE", 26, H - 28);
                                // Dialogue box right
                                ctx.fillStyle = rgba(sf, 0.9); ctx.fillRect(W*0.48 + shake, 34, W*0.44, 54);
                                ctx.strokeStyle = rgba(ac, 0.85); ctx.lineWidth = 1.5; ctx.strokeRect(W*0.48 + shake, 34, W*0.44, 54);
                                ctx.fillStyle = rgba(fg, 0.9); ctx.font = "10px 'JetBrainsMono Nerd Font'";
                                ctx.fillText("PASS [" + n + "]", W*0.52 + shake, 64);
                                // Mirrored CAVA bottom right
                                for (let b = 0; b < 12; b++) {
                                    const bh = 5 + Math.abs(Math.cos(ph * 2 + b * 0.7)) * 18;
                                    ctx.fillStyle = rgba(ac, 0.75);
                                    ctx.fillRect(W*0.50 + b*11, H - 30 - bh, 6, bh);
                                }
                            } else if (sid === "prism") {
                                // Dual-ring radar + side telemetry wings
                                const cx = W*0.5 + shake, cy = H*0.5;
                                ctx.strokeStyle = rgba(ac, 0.65); ctx.lineWidth = 1.5;
                                ctx.beginPath(); ctx.arc(cx, cy, 52, ph, ph + Math.PI * 1.4); ctx.stroke();
                                ctx.strokeStyle = rgba(fg, 0.55);
                                ctx.beginPath(); ctx.arc(cx, cy, 38, -ph * 1.2, -ph * 1.2 + Math.PI * 1.2); ctx.stroke();
                                // Side wings
                                ctx.strokeStyle = rgba(dm, 0.45); ctx.lineWidth = 1;
                                ctx.strokeRect(14, 34, 66, H - 68);
                                ctx.strokeRect(W - 80, 34, 66, H - 68);
                                ctx.fillStyle = rgba(fg, 0.95); ctx.font = "bold 20px 'JetBrainsMono Nerd Font'"; ctx.textAlign = "center";
                                ctx.fillText("20:07", cx, cy + 7);
                                ctx.fillStyle = rgba(ac, 0.9); ctx.font = "9px 'JetBrainsMono Nerd Font'";
                                ctx.fillText("AUTH [" + n + "]", cx, H - 20);
                            } else if (sid === "bios") {
                                // Clean btop TUI framed windows
                                ctx.strokeStyle = rgba(dm, 0.55); ctx.lineWidth = 1;
                                ctx.strokeRect(12, 12, W - 24, 52);
                                ctx.strokeRect(12, 72, W - 24, 72);
                                ctx.strokeRect(12, 152, W - 24, 38);
                                ctx.fillStyle = rgba(ac, 0.92); ctx.font = "bold 10px 'JetBrainsMono Nerd Font'"; ctx.textAlign = "left";
                                ctx.fillText("┌─ SYS OK · AUDIO OK · PAM READY ─┐", 20, 28);
                                ctx.fillStyle = rgba(fg, 0.92); ctx.font = "bold 18px 'JetBrainsMono Nerd Font'";
                                ctx.fillText("20:07:42  //  ARCH", 20, 52);
                                // Block CAVA
                                for (let b = 0; b < 20; b++) {
                                    const bh = 6 + Math.abs(Math.sin(ph * 2.5 + b * 0.5)) * 32;
                                    ctx.fillStyle = rgba(ac, 0.72);
                                    ctx.fillRect(22 + b * 13, 134 - bh, 8, bh);
                                }
                                ctx.fillStyle = rgba(st === "error" ? host.cDanger : fg, 0.95); ctx.font = "10px 'JetBrainsMono Nerd Font'";
                                ctx.fillText("user@arch:~$ auth " + "█".repeat(Math.min(10, n)) + "_", 20 + shake, 175);
                            } else if (sid === "fighter") {
                                // Ace Combat Collimator HUD + Pitch Ladder + Target Lock
                                const cx = W*0.5 + shake, cy = H*0.5;
                                const tilt = Math.sin(ph) * 0.08;
                                ctx.save(); ctx.translate(cx, cy); ctx.rotate(tilt);
                                ctx.strokeStyle = rgba(ac, 0.55); ctx.lineWidth = 1.2;
                                for (let y = -48; y <= 48; y += 24) {
                                    ctx.beginPath(); ctx.moveTo(-42, y); ctx.lineTo(-14, y); ctx.moveTo(14, y); ctx.lineTo(42, y); ctx.stroke();
                                }
                                ctx.restore();
                                // Compressing target lock box based on n
                                const boxR = Math.max(20, 56 - n * 3);
                                ctx.strokeStyle = rgba(ac, 0.92); ctx.lineWidth = 1.6;
                                ctx.strokeRect(cx - boxR, cy - boxR*0.65, boxR*2, boxR*1.3);
                                ctx.fillStyle = rgba(fg, 0.95); ctx.font = "bold 18px 'JetBrainsMono Nerd Font'"; ctx.textAlign = "center";
                                ctx.fillText("20:07", cx, cy + 6);
                                ctx.fillStyle = rgba(ac, 0.9); ctx.font = "9px 'JetBrainsMono Nerd Font'";
                                ctx.fillText(n > 0 ? "TARGET LOCKED [" + n + "]" : "SEARCHING...", cx, H - 18);
                            } else if (sid === "synth") {
                                // 55/45 Synthwave Sun + 3D Scrolling Horizon Grid
                                const hy = H * 0.55;
                                // Sun
                                const sr = 38;
                                ctx.fillStyle = rgba(ac, 0.85);
                                ctx.beginPath(); ctx.arc(W*0.5, hy - 8, sr, Math.PI, Math.PI * 2); ctx.fill();
                                // Horizontal sun slices
                                ctx.fillStyle = isDark ? "#05060a" : rgba(host.cBg, 0.96);
                                for (let y = hy - 26; y < hy - 4; y += 6) ctx.fillRect(W*0.5 - sr, y, sr*2, 2);
                                // Horizon line + 3D perspective grid
                                ctx.strokeStyle = rgba(ac, 0.85); ctx.lineWidth = 1.5;
                                ctx.beginPath(); ctx.moveTo(0, hy); ctx.lineTo(W, hy); ctx.stroke();
                                for (let i = -5; i <= 5; i++) {
                                    ctx.strokeStyle = rgba(ac, 0.35); ctx.lineWidth = 1;
                                    ctx.beginPath(); ctx.moveTo(W*0.5 + i*14, hy); ctx.lineTo(W*0.5 + i*62, H); ctx.stroke();
                                }
                                for (let r = 0; r < 5; r++) {
                                    const t = ((r / 5) + (ph * 0.25)) % 1.0;
                                    const gy = hy + t * t * (H - hy);
                                    ctx.strokeStyle = rgba(ac, 0.45 * t);
                                    ctx.beginPath(); ctx.moveTo(0, gy); ctx.lineTo(W, gy); ctx.stroke();
                                }
                                // Hyperjump chevrons for password chars
                                ctx.fillStyle = rgba(fg, 0.95); ctx.font = "bold 20px 'JetBrainsMono Nerd Font'"; ctx.textAlign = "center";
                                ctx.fillText("20:07", W*0.5 + shake, 36);
                                ctx.fillStyle = rgba(ac, 0.95); ctx.font = "bold 10px 'JetBrainsMono Nerd Font'";
                                ctx.fillText("»".repeat(Math.min(12, n)) || "STBY", W*0.5 + shake, hy + 16);
                            } else if (sid === "vault") {
                                // Biometric Vault: 3 concentric bolt rings + blast door seam
                                const cx = W*0.5 + shake, cy = H*0.52;
                                const openOff = st === "success" ? 36 : 0;
                                ctx.strokeStyle = rgba(dm, 0.4); ctx.lineWidth = 2;
                                ctx.beginPath(); ctx.moveTo(W*0.5 - openOff, 0); ctx.lineTo(W*0.5 - openOff, H); ctx.stroke();
                                ctx.beginPath(); ctx.moveTo(W*0.5 + openOff, 0); ctx.lineTo(W*0.5 + openOff, H); ctx.stroke();
                                const boltAng = (n * 15 * Math.PI / 180) + (st === "checking" ? ph * 2.5 : 0);
                                ctx.strokeStyle = rgba(ac, 0.78); ctx.lineWidth = 4;
                                for (let k = 0; k < 6; k++) {
                                    const a = boltAng + k * (Math.PI / 3);
                                    ctx.beginPath(); ctx.arc(cx, cy, 48, a, a + 0.65); ctx.stroke();
                                }
                                ctx.strokeStyle = rgba(fg, 0.6); ctx.lineWidth = 1.5;
                                ctx.beginPath(); ctx.arc(cx, cy, 62, 0, Math.PI*2); ctx.stroke();
                                ctx.beginPath(); ctx.arc(cx, cy, 32, 0, Math.PI*2); ctx.stroke();
                                ctx.fillStyle = rgba(fg, 0.95); ctx.font = "bold 16px 'JetBrainsMono Nerd Font'"; ctx.textAlign = "center";
                                ctx.fillText("20:07", cx, cy + 5);
                            }
                        }
                    }

                    // Top-left interactive hint
                    Rectangle {
                        anchors.top: parent.top; anchors.left: parent.left; anchors.margins: 8
                        height: 18; width: hintT.implicitWidth + 12; radius: 9
                        color: Qt.alpha(host.cBg, 0.78)
                        border.width: 1; border.color: Qt.alpha(host.cText, 0.16)
                        Text {
                            id: hintT; anchors.centerIn: parent
                            text: lockFlick.is3dStyle ? "DRAG 360° · ZOOM · RMB RESET" : "LIVE THEME PREVIEW"
                            color: host.cTextDim; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 8
                        }
                    }

                    // Bottom-right active style badge
                    Rectangle {
                        anchors.bottom: parent.bottom; anchors.right: parent.right; anchors.margins: 8
                        height: 20; width: stTag.implicitWidth + 14; radius: 10
                        color: Qt.alpha(host.accent, 0.22)
                        border.width: 1; border.color: host.accent
                        Text {
                            id: stTag; anchors.centerIn: parent
                            text: lockFlick.activeStyleObj.badge + " · " + lockFlick.activeStyleObj.id.toUpperCase()
                            color: host.cText; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 9; font.bold: true
                        }
                    }
                }

                // Inspector Controls (Works for ALL 10 Styles!)
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    SettingsKit_UI.SText {
                        ui: host
                        text: lockFlick.is3dStyle ? "Interactive 360° 3D Inspector" : "Interactive Lock Preview Simulator"
                        size: 13; font.bold: true
                        Layout.fillWidth: true
                    }
                    SettingsKit_UI.SText {
                        ui: host; dim: true; size: 11
                        text: "Simulated passcode: " + lockFlick.previewChars + " chars  ·  State: " + lockFlick.previewState.toUpperCase()
                              + (lockFlick.is3dStyle ? "  (drag & scroll on the 3D viewport!)" : "")
                        wrapMode: Text.WordWrap
                        Layout.fillWidth: true
                    }

                    SettingsKit_UI.SSlider {
                        ui: host
                        Layout.fillWidth: true
                        from: 0; to: 16; stepSize: 1
                        value: lockFlick.previewChars
                        onMoved: lockFlick.previewChars = Math.round(value)
                    }

                    // 5-State Simulator Chips
                    Flow {
                        Layout.fillWidth: true
                        spacing: 6
                        Repeater {
                            model: [
                                { id: "idle",     lbl: "Idle" },
                                { id: "typing",   lbl: "Typing" },
                                { id: "checking", lbl: "Checking" },
                                { id: "error",    lbl: "Error" },
                                { id: "success",  lbl: "Success" }
                            ]
                            delegate: SettingsKit_UI.SChip {
                                required property var modelData
                                ui: host
                                text: modelData.lbl
                                selected: lockFlick.previewState === modelData.id
                                onClicked: {
                                    lockFlick.previewState = modelData.id;
                                    if (host.lockStyle === "aether") {
                                        if (modelData.id === "error") previewLotus.triggerError();
                                        else if (modelData.id === "success") previewLotus.triggerSuccess();
                                    } else if (host.lockStyle === "chrono") {
                                        if (modelData.id === "error") previewChrono.triggerError();
                                        else if (modelData.id === "success") previewChrono.triggerSuccess();
                                    }
                                }
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        SettingsKit_UI.SButton {
                            ui: host
                            primary: true
                            icon: "\uf023"
                            text: "Test Lock Screen Now"
                            onClicked: Quickshell.execDetached(["quickshell", "-p", Quickshell.shellPath("lock.qml")])
                        }
                        SettingsKit_UI.SButton {
                            ui: host
                            primary: false
                            icon: "\uf1fc"
                            text: "Appearance"
                            onClicked: host.switchTab(4)
                        }
                    }
                }
            }
        }

        // =================================================================
        // 2. FULL 10-STYLE LOCK SCREEN GALLERY (WITH CUSTOM MINI EMBLEMS)
        // =================================================================
        SettingsKit_UI.SCard {
            ui: host
            title: "Lock Screen Concepts (10 Styles)"
            subtitle: "Every style adapts automatically to your active OS theme, Light/Dark mode, dynamic colors, and motion profile"
            icon: "\uf009"
            stamp: "[ GALLERY // 01–10 ]"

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
                        readonly property bool isSel: host.lockStyle === modelData.id

                        Layout.fillWidth: true
                        Layout.preferredHeight: 108
                        radius: host.r(18)
                        color: isSel ? host.glass(host.accent, 0.14) : host.glass(host.cBg, 0.62)
                        border.width: isSel ? 2 : 1
                        border.color: isSel ? host.accent : (lsM.containsMouse ? host.glass(host.cText, 0.24) : host.glass(host.cText, 0.10))
                        scale: lsM.pressed ? 0.97 : (host.hoverFx && lsM.containsMouse ? 1.015 : 1.0)
                        Behavior on scale { NumberAnimation { duration: host.dur(140); easing.type: host.easeEmph; easing.overshoot: host.overshoot } }
                        Behavior on border.color { ColorAnimation { duration: host.dur(140) } }

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: 12
                            spacing: 12

                            // Authentic miniature emblem per lock style
                            Rectangle {
                                Layout.preferredWidth: 84
                                Layout.fillHeight: true
                                radius: host.r(12)
                                color: host.isDark ? "#0b0d14" : Qt.alpha(host.cSurface, 0.96)
                                border.width: 1
                                border.color: isSel ? host.accent : Qt.alpha(host.cText, 0.14)
                                clip: true

                                Item {
                                    anchors.fill: parent

                                    // 09: Aether Lotus (dual tilted crystal rings + top-left HUD)
                                    Item {
                                        anchors.fill: parent; visible: lsTile.modelData.id === "aether"
                                        Rectangle { anchors.top: parent.top; anchors.left: parent.left; anchors.margins: 6; width: 22; height: 7; radius: 3; color: Qt.alpha(host.accent, 0.45) }
                                        Rectangle { anchors.centerIn: parent; anchors.verticalCenterOffset: 8; width: 44; height: 18; radius: 9; color: Qt.alpha(host.accent, 0.18); border.width: 1.4; border.color: host.accent; rotation: -10 }
                                        Rectangle { anchors.centerIn: parent; anchors.verticalCenterOffset: -8; width: 40; height: 16; radius: 8; color: "transparent"; border.width: 1.2; border.color: host.cText; rotation: 10 }
                                    }

                                    // 10: Chronos Astrolabe (3 nested orthogonal gyroscopic rings + core)
                                    Item {
                                        anchors.fill: parent; visible: lsTile.modelData.id === "chrono"
                                        Rectangle { anchors.centerIn: parent; width: 48; height: 48; radius: 24; color: "transparent"; border.width: 1.4; border.color: host.accent }
                                        Rectangle { anchors.centerIn: parent; width: 44; height: 22; radius: 11; color: "transparent"; border.width: 1.2; border.color: host.cText; rotation: 32 }
                                        Rectangle { anchors.centerIn: parent; width: 38; height: 18; radius: 9; color: "transparent"; border.width: 1.1; border.color: host.accent; rotation: -38 }
                                        Rectangle { anchors.centerIn: parent; width: 8; height: 8; radius: 4; color: host.accent }
                                    }

                                    // 01: Phonk Tunnel (nested tunnel frames)
                                    Item {
                                        anchors.fill: parent; visible: lsTile.modelData.id === "phonk"
                                        Rectangle { anchors.centerIn: parent; width: 58; height: 46; color: "transparent"; border.width: 1.2; border.color: Qt.alpha(host.accent, 0.45) }
                                        Rectangle { anchors.centerIn: parent; width: 38; height: 30; color: "transparent"; border.width: 1.4; border.color: host.accent }
                                        Text { anchors.centerIn: parent; text: "20:07"; color: host.cText; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 9; font.bold: true }
                                    }

                                    // 02: Vinyl Deck (vinyl disc + label + tonearm)
                                    Item {
                                        anchors.fill: parent; visible: lsTile.modelData.id === "vinyl"
                                        Rectangle { anchors.centerIn: parent; width: 46; height: 46; radius: 23; color: "#181a20"; border.width: 1.4; border.color: host.accent }
                                        Rectangle { anchors.centerIn: parent; width: 16; height: 16; radius: 8; color: host.accent }
                                        Rectangle { anchors.centerIn: parent; width: 4; height: 4; radius: 2; color: host.cBg }
                                    }

                                    // 03: Editorial Poster (split magazine page)
                                    Item {
                                        anchors.fill: parent; visible: lsTile.modelData.id === "editorial"
                                        Rectangle { anchors.left: parent.left; anchors.top: parent.top; anchors.bottom: parent.bottom; width: parent.width * 0.45; color: Qt.alpha(host.accent, 0.22) }
                                        Text { anchors.left: parent.left; anchors.leftMargin: 6; anchors.verticalCenter: parent.verticalCenter; text: "20\n07"; color: host.cText; font.pixelSize: 13; font.bold: true; lineHeight: 0.9 }
                                        Rectangle { anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter; width: 28; height: 22; color: "transparent"; border.width: 1.2; border.color: host.accent }
                                    }

                                    // 04: Prism HUD (radar + wings)
                                    Item {
                                        anchors.fill: parent; visible: lsTile.modelData.id === "prism"
                                        Rectangle { anchors.left: parent.left; anchors.leftMargin: 6; anchors.verticalCenter: parent.verticalCenter; width: 10; height: 36; color: Qt.alpha(host.cText, 0.14) }
                                        Rectangle { anchors.right: parent.right; anchors.rightMargin: 6; anchors.verticalCenter: parent.verticalCenter; width: 10; height: 36; color: Qt.alpha(host.cText, 0.14) }
                                        Rectangle { anchors.centerIn: parent; width: 34; height: 34; radius: 17; color: "transparent"; border.width: 1.5; border.color: host.accent }
                                    }

                                    // 05: BIOS Matrix (TUI frame)
                                    Item {
                                        anchors.fill: parent; visible: lsTile.modelData.id === "bios"
                                        Rectangle { anchors.fill: parent; anchors.margins: 7; color: "transparent"; border.width: 1; border.color: Qt.alpha(host.accent, 0.6) }
                                        Text { anchors.centerIn: parent; text: "SYS OK\n> _"; color: host.accent; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 9; font.bold: true }
                                    }

                                    // 06: Ace Combat Fighter HUD (collimator reticle)
                                    Item {
                                        anchors.fill: parent; visible: lsTile.modelData.id === "fighter"
                                        Rectangle { anchors.centerIn: parent; width: 32; height: 24; color: "transparent"; border.width: 1.4; border.color: host.accent }
                                        Rectangle { anchors.centerIn: parent; width: 52; height: 1; color: Qt.alpha(host.accent, 0.5) }
                                        Rectangle { anchors.centerIn: parent; width: 1; height: 38; color: Qt.alpha(host.accent, 0.5) }
                                    }

                                    // 07: Synthwave Horizon (sun + horizon)
                                    Item {
                                        anchors.fill: parent; visible: lsTile.modelData.id === "synth"
                                        Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: 18; width: 30; height: 30; radius: 15; color: Qt.alpha(host.accent, 0.85) }
                                        Rectangle { anchors.left: parent.left; anchors.right: parent.right; y: 36; height: parent.height - 36; color: host.isDark ? "#0b0d14" : host.cSurface }
                                        Rectangle { anchors.left: parent.left; anchors.right: parent.right; y: 36; height: 1.5; color: host.accent }
                                    }

                                    // 08: Biometric Vault (3-ring lock)
                                    Item {
                                        anchors.fill: parent; visible: lsTile.modelData.id === "vault"
                                        Rectangle { anchors.centerIn: parent; width: 46; height: 46; radius: 23; color: "transparent"; border.width: 2; border.color: host.accent }
                                        Rectangle { anchors.centerIn: parent; width: 28; height: 28; radius: 14; color: "transparent"; border.width: 1.5; border.color: host.cText }
                                        Rectangle { anchors.centerIn: parent; width: 1; height: parent.height; color: Qt.alpha(host.cTextDim, 0.4) }
                                    }
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 4

                                RowLayout {
                                    Layout.fillWidth: true; spacing: 6
                                    SettingsKit_UI.SText { ui: host; text: lsTile.modelData.name; size: 13; font.bold: true; Layout.fillWidth: true }
                                    Rectangle {
                                        visible: lsTile.modelData.tag3d || isSel
                                        height: 18; width: bdgT.implicitWidth + 10; radius: 9
                                        color: isSel ? host.accent : Qt.alpha(host.accent, 0.18)
                                        Text {
                                            id: bdgT; anchors.centerIn: parent
                                            text: isSel ? "ACTIVE" : "3D"
                                            color: isSel ? host.onAccent : host.accent
                                            font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 8; font.bold: true
                                        }
                                    }
                                }

                                SettingsKit_UI.SText {
                                    ui: host; dim: true; size: 10
                                    text: lsTile.modelData.sub
                                    wrapMode: Text.WordWrap; maximumLineCount: 2; Layout.fillWidth: true
                                }

                                Text {
                                    text: lsTile.modelData.file
                                    color: isSel ? host.accent : host.cTextDim
                                    opacity: isSel ? 0.95 : 0.65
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
                                host.lockStyle = lsTile.modelData.id;
                                host.notify("Lock Screen: " + lsTile.modelData.name);
                            }
                        }
                    }
                }
            }
        }
    }
}
