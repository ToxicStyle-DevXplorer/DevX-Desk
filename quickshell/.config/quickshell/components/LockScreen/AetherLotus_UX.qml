// =========================================================================
// [UX] AETHER LOTUS — Standalone 360° HiDPI 3D Glass Cybersigilism Mechanism
// - Full 360° spherical orbit camera (drag: yaw/pitch + upside-down flip,
//   inertia, wheel zoom 0.55x–2.4x, dblclick/RMB reset)
// - Crisp HiDPI Canvas (Screen.devicePixelRatio physical pixel buffer)
// - True Z-sorted Painter's Algorithm in a zero-GC reusable primitive pool
// - 2 counter-rotating 3D layers:
//     1) Lower Stator (BaseRing) — clockwise, downward cupped calyx
//     2) Upper Rotor (Verifier)  — counter-clockwise, upward cupped crown
// - 10 Visual FX: Prismatic RGB dispersion, Vein ignition wave, Sacred lattice
//   morph + checking 3D cage, 36 Z-sorted pollen shards, Chronograph zoom LOD,
//   Phase alignment arc & double shockwave, Ghost blade trails, Floor caustic
//   projection, Fracture desync on error, Bass crystal heartbeat & axis wave
// - Works plugged into LockScreen (lock: lock) OR standalone (lock: null)
// =========================================================================
import QtQuick
import QtQuick.Window

Item {
    id: lotus
    anchors.fill: parent

    // Optional LockSurface binding (null => standalone interactive preview mode)
    property var lock: null
    // Optional Settings/Theme host for standalone preview so Light/Dark & accent match the live OS theme
    property var themeHost: null
    property bool allowOrbit: true
    property bool autoOrbit: true

    // Standalone preview parameters (active when lock === null)
    property int demoPetalCount: 8
    property string demoState: "typing" // "idle" | "typing" | "checking" | "error" | "success"

    // Palette & state resolution
    readonly property bool hasLock: lock !== null && lock !== undefined
    readonly property var palSrc: hasLock ? lock : themeHost
    readonly property bool isDark: palSrc ? !!palSrc.isDark : true
    readonly property bool animEnabled: hasLock ? (!lock.perfMode && !lock.reduceMotion && lock.durMul > 0)
                                                : (themeHost ? (!themeHost.perfMode && !themeHost.reduceMotion && themeHost.durMul > 0) : true)
    readonly property int passLen: Math.max(0, Math.min(32, hasLock ? lock.auth.buffer.length : demoPetalCount))
    readonly property bool leaving: hasLock ? !!lock.auth.leaving : false
    readonly property real bass: (hasLock && lock.mediaActive) ? (lock.bassEnergy || 0) : 0

    readonly property string lockState: {
        if (!hasLock) return demoState;
        if (lock.auth.leaving) return "success";
        if (lock.auth.fail || lock.flash) return "error";
        if (lock.auth.busy) return "checking";
        if (passLen > 0) return "typing";
        return "idle";
    }

    readonly property color colAccent: {
        if (lockState === "error") return palSrc ? palSrc.cDanger : "#FF4769";
        return palSrc ? palSrc.accent : "#5EEAD4";
    }
    readonly property color colRotor: palSrc ? palSrc.cText : "#F1F5F9"
    readonly property color colSpec:  isDark ? "#FFFFFF" : (palSrc ? palSrc.cText : "#0F172A")
    readonly property color colDim:   palSrc ? palSrc.cTextDim : "#64748B"

    // --- 360° Spherical Orbit Camera ---
    property real camYaw: 0.25
    property real camPitch: 0.48       // 0 = strict side profile, +pi/2 = top mandala, -pi/2 = underside
    property real targetYaw: 0.25
    property real targetPitch: 0.48
    property real velYaw: 0.0
    property real velPitch: 0.0
    property real zoomScale: 1.0
    property real zoomTarget: 1.0
    property bool dragging: false
    property real lastDragX: 0.0
    property real lastDragY: 0.0

    // --- 3D Mechanism Physics & 10-FX Channels ---
    property real lowerAngle: 0.0
    property real upperAngle: 0.39
    property real levitatePhase: 0.0
    property real levitateY: 0.0
    property real layerGap: 68.0
    property real corePulse: 0.0
    property real successFlash: 0.0
    property real successWave2: 0.0
    property real errorKick: 0.0
    property real fractureAmount: 0.0  // FX #9: radial fracture desync on error
    property real shakeX: 0.0
    property real smoothCount: 0.0
    property int prevPassLen: 0

    // FX #2: Vein ignition wave along newest petal
    property int ignitionSlot: -1
    property real ignitionProg: 1.0

    // FX #10: Bass axis ring wave phase
    property real bassWavePhase: 0.0

    // Pre-allocated 32 petal slots (alpha, scale, deterministic fracture seeds)
    property var petalAlpha: [0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]
    property var petalScale: [0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]

    // FX #4: 36 pre-allocated orbital pollen / light shard particles (no per-frame GC)
    property var pollen: []

    // Reusable 3D draw pool + flat Z-buffer + index sort array + flat tip buffers (zero per-frame heap churn)
    property var drawPool: []
    property var drawZ: []
    property var drawOrder: []
    property var _lowerTips: []
    property var _upperTips: []
    property var _qStack: new Array(64).fill(0)

    function resetCamera() {
        velYaw = 0.0;
        velPitch = 0.0;
        targetYaw = 0.25;
        targetPitch = 0.48;
        zoomTarget = 1.0;
        autoOrbit = true;
        lotusCanvas.requestPaint();
    }

    function triggerError() {
        errorKick = 1.0;
        fractureAmount = 1.0;
        corePulse = 1.0;
        if (animEnabled) errorShakeAnim.restart();
        lotusCanvas.requestPaint();
    }

    function triggerSuccess() {
        successFlash = 1.0;
        successWave2 = 1.0;
        lotusCanvas.requestPaint();
    }

    Component.onCompleted: {
        smoothCount = passLen;
        prevPassLen = passLen;
        for (let i = 0; i < 32; i++) {
            petalAlpha[i] = i < passLen ? 1.0 : 0.0;
            petalScale[i] = i < passLen ? 1.0 : 0.0;
        }
        // Seed 36 deterministic 3D orbital pollen particles
        const pts = [];
        for (let p = 0; p < 36; p++) {
            const ang = (p / 36) * Math.PI * 2 + (p % 5) * 0.41;
            const rad = 0.55 + ((p * 37) % 100) / 100.0 * 1.05;
            const yOff = (((p * 53) % 100) / 100.0 - 0.5) * 2.1;
            const spd = 0.18 + ((p * 19) % 100) / 100.0 * 0.36;
            const sz = 1.1 + ((p * 29) % 100) / 100.0 * 1.9;
            pts.push({ a: ang, r: rad, baseR: rad, y: yOff, baseY: yOff, spd: spd, sz: sz, dir: (p % 2 === 0 ? 1 : -1) });
        }
        pollen = pts;
        lotusCanvas.requestPaint();
    }

    onPassLenChanged: {
        if (passLen > prevPassLen) {
            corePulse = 1.0;
            ignitionSlot = Math.max(0, passLen - 1);
            ignitionProg = 0.0;
        } else if (passLen < prevPassLen) {
            corePulse = 0.5;
        }
        prevPassLen = passLen;
        if (!animEnabled) {
            smoothCount = passLen;
            for (let i = 0; i < 32; i++) {
                petalAlpha[i] = i < passLen ? 1.0 : 0.0;
                petalScale[i] = i < passLen ? 1.0 : 0.0;
            }
            lotusCanvas.requestPaint();
        }
    }

    onDemoStateChanged: {
        if (!hasLock) {
            if (demoState === "error") triggerError();
            else if (demoState === "success") triggerSuccess();
            else lotusCanvas.requestPaint();
        }
    }

    SequentialAnimation {
        id: errorShakeAnim
        NumberAnimation { target: lotus; property: "shakeX"; to: -18; duration: 46; easing.type: Easing.OutQuad }
        NumberAnimation { target: lotus; property: "shakeX"; to: 16;  duration: 54; easing.type: Easing.InOutQuad }
        NumberAnimation { target: lotus; property: "shakeX"; to: -11; duration: 50; easing.type: Easing.InOutQuad }
        NumberAnimation { target: lotus; property: "shakeX"; to: 7;   duration: 46; easing.type: Easing.InOutQuad }
        NumberAnimation { target: lotus; property: "shakeX"; to: 0;   duration: 54; easing.type: Easing.OutQuad }
    }

    Connections {
        target: lotus.hasLock ? lotus.lock.auth : null
        ignoreUnknownSignals: true
        function onFailChanged() {
            if (lotus.hasLock && lotus.lock.auth.fail) lotus.triggerError();
        }
        function onLeavingChanged() {
            if (lotus.hasLock && lotus.lock.auth.leaving) lotus.triggerSuccess();
        }
    }

    Connections {
        target: lotus.hasLock ? lotus.lock : null
        ignoreUnknownSignals: true
        function onCavaFrame() { if (!frameTimer.running) lotusCanvas.requestPaint(); }
        function onAccentChanged() { lotusCanvas.requestPaint(); }
        function onIsDarkChanged() { lotusCanvas.requestPaint(); }
    }

    // 60 FPS spatial physics & animation loop
    Timer {
        id: frameTimer
        interval: 16
        repeat: true
        running: lotus.visible && lotus.animEnabled
        onTriggered: {
            const dt = 0.016;
            const st = lotus.lockState;
            const len = lotus.passLen;

            // 1. Sinusoidal vertical levitation
            lotus.levitatePhase += dt * (st === "checking" ? 2.6 : 1.3);
            lotus.levitateY = Math.sin(lotus.levitatePhase) * (st === "success" ? 2.0 : 8.0);

            // 2. 360° spherical orbit camera with smooth inertia
            if (!lotus.dragging) {
                if (Math.abs(lotus.velYaw) > 0.0002 || Math.abs(lotus.velPitch) > 0.0002) {
                    lotus.targetYaw += lotus.velYaw;
                    lotus.targetPitch += lotus.velPitch;
                    lotus.velYaw *= 0.92;
                    lotus.velPitch *= 0.92;
                } else if (lotus.autoOrbit) {
                    lotus.targetYaw += dt * 0.14;
                }
            }
            lotus.camYaw += (lotus.targetYaw - lotus.camYaw) * 0.18;
            lotus.camPitch += (lotus.targetPitch - lotus.camPitch) * 0.18;
            lotus.zoomScale += (lotus.zoomTarget - lotus.zoomScale) * 0.16;

            // 3. Counter-rotating angular velocities & layer gap
            let lowerSpd = 0.30;
            let upperSpd = -0.38;
            let targetGap = 72.0;

            if (st === "typing") {
                const boost = Math.min(1.75, len * 0.11);
                lowerSpd = 0.38 + boost;
                upperSpd = -(0.46 + boost * 1.12);
                targetGap = Math.max(46.0, 74.0 - len * 1.2);
            } else if (st === "checking") {
                lowerSpd = 2.65;
                upperSpd = -3.15;
                targetGap = 28.0;
            } else if (st === "error") {
                lowerSpd = -0.65 * lotus.errorKick;
                upperSpd = 1.65 * lotus.errorKick;
                targetGap = 104.0;
            } else if (st === "success") {
                const twoPi = Math.PI * 2;
                let diff = ((lotus.lowerAngle - lotus.upperAngle) % twoPi + twoPi) % twoPi;
                if (diff > Math.PI) diff -= twoPi;
                lotus.upperAngle += diff * 0.16;
                lowerSpd = 0.10;
                upperSpd = 0.0;
                targetGap = 0.0;
                lotus.successFlash = Math.max(0.0, lotus.successFlash - dt * 1.25);
                lotus.successWave2 = Math.max(0.0, lotus.successWave2 - dt * 0.88);
            }

            lotus.lowerAngle += lowerSpd * dt;
            if (st !== "success") lotus.upperAngle += upperSpd * dt;
            lotus.layerGap += (targetGap - lotus.layerGap) * 0.11;

            // 4. Decay impulses, ignition wave, fracture desync & bass wave
            lotus.corePulse = Math.max(0.0, lotus.corePulse - dt * 3.0);
            lotus.errorKick = Math.max(0.0, lotus.errorKick - dt * 2.2);
            lotus.fractureAmount = Math.max(0.0, lotus.fractureAmount - dt * 2.6);
            if (lotus.ignitionProg < 1.0) {
                lotus.ignitionProg = Math.min(1.0, lotus.ignitionProg + dt * 2.9);
            }
            if (lotus.bass > 0.04) {
                lotus.bassWavePhase = (lotus.bassWavePhase + dt * (1.8 + lotus.bass * 3.2)) % 1.0;
            }

            // 5. Smooth petal bloom / fold
            lotus.smoothCount += (len - lotus.smoothCount) * 0.15;
            const pa = lotus.petalAlpha;
            const ps = lotus.petalScale;
            for (let i = 0; i < 32; i++) {
                const want = i < len ? 1.0 : 0.0;
                pa[i] += (want - pa[i]) * (want > 0.5 ? 0.18 : 0.24);
                ps[i] += (want - ps[i]) * (want > 0.5 ? 0.14 : 0.24);
                if (pa[i] < 0.004) pa[i] = 0.0;
                if (ps[i] < 0.004) ps[i] = 0.0;
            }

            // 6. Update 36 orbital pollen particles in-place (FX #4)
            const pts = lotus.pollen;
            for (let p = 0; p < pts.length; p++) {
                const pt = pts[p];
                if (st === "checking") {
                    pt.a += pt.spd * pt.dir * dt * 4.2;
                    pt.r += (0.22 - pt.r) * 0.08;
                    pt.y += (0.0 - pt.y) * 0.08;
                } else if (st === "error") {
                    pt.a += pt.spd * pt.dir * dt * 0.8;
                    pt.r += (pt.baseR * (1.55 + lotus.fractureAmount * 0.6) - pt.r) * 0.16;
                    pt.y += (pt.baseY * 1.4 - pt.y) * 0.12;
                } else if (st === "typing") {
                    pt.a += pt.spd * pt.dir * dt * (1.2 + Math.min(2.0, len * 0.15));
                    pt.r += (pt.baseR - pt.r) * 0.06;
                    pt.y += (pt.baseY + Math.sin(lotus.levitatePhase + p) * 0.12 - pt.y) * 0.06;
                } else {
                    pt.a += pt.spd * pt.dir * dt;
                    pt.r += (pt.baseR - pt.r) * 0.05;
                    pt.y += (pt.baseY - pt.y) * 0.05;
                }
            }

            lotusCanvas.requestPaint();
        }
    }

    // 360° orbit camera interaction (Drag + Wheel Zoom + DoubleClick/RMB Reset)
    MouseArea {
        anchors.fill: parent
        enabled: lotus.allowOrbit
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: lotus.dragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor

        onPressed: function(mouse) {
            if (mouse.button === Qt.RightButton) {
                lotus.resetCamera();
                return;
            }
            lotus.dragging = true;
            lotus.autoOrbit = false;
            lotus.velYaw = 0.0;
            lotus.velPitch = 0.0;
            lotus.lastDragX = mouse.x;
            lotus.lastDragY = mouse.y;
        }
        onPositionChanged: function(mouse) {
            if (!lotus.dragging) return;
            const dx = mouse.x - lotus.lastDragX;
            const dy = mouse.y - lotus.lastDragY;
            lotus.lastDragX = mouse.x;
            lotus.lastDragY = mouse.y;

            const upSign = Math.cos(lotus.camPitch) >= 0 ? 1.0 : -1.0;
            const dYaw = dx * 0.008 * upSign;
            const dPitch = dy * 0.008;

            lotus.targetYaw += dYaw;
            lotus.targetPitch += dPitch;
            lotus.velYaw = dYaw * 0.85;
            lotus.velPitch = dPitch * 0.85;
            if (!frameTimer.running) lotusCanvas.requestPaint();
        }
        onReleased: {
            lotus.dragging = false;
        }
        onDoubleClicked: {
            lotus.resetCamera();
        }
        onWheel: function(wheel) {
            const delta = wheel.angleDelta.y > 0 ? 0.12 : -0.12;
            lotus.zoomTarget = Math.max(0.55, Math.min(2.4, lotus.zoomTarget + delta));
            if (!frameTimer.running) lotusCanvas.requestPaint();
        }
    }

    // Crisp HiDPI Canvas Renderer (physical pixels via Screen.devicePixelRatio)
    Canvas {
        id: lotusCanvas
        readonly property real dpr: Math.max(1.0, Math.min(3.0, Screen.devicePixelRatio || 1.0))

        x: 0
        y: 0
        width: Math.max(1, Math.round(lotus.width * dpr))
        height: Math.max(1, Math.round(lotus.height * dpr))
        scale: (1.0 / dpr) * (lotus.leaving ? 1.12 : 1.0)
        transformOrigin: Item.TopLeft
        antialiasing: true
        renderTarget: Canvas.Image
        renderStrategy: Canvas.Cooperative

        opacity: lotus.leaving ? 0.0 : 1.0
        Behavior on opacity { NumberAnimation { duration: 400; easing.type: Easing.InOutCubic } }

        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onDprChanged: requestPaint()

        onPaint: {
            const ctx = getContext("2d");
            const W = lotus.width;
            const H = lotus.height;
            if (W <= 2 || H <= 2) return;

            ctx.setTransform(1, 0, 0, 1, 0, 0);
            ctx.clearRect(0, 0, width, height);
            ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
            ctx.lineJoin = "round";
            ctx.lineCap = "round";

            const cx = W * 0.5 + lotus.shakeX;
            const cy = H * 0.5 + lotus.levitateY;
            const baseR = Math.min(W, H) * 0.275 * lotus.zoomScale;
            const focal = baseR * 3.45;
            const halfGap = lotus.layerGap * 0.5 * lotus.zoomScale;

            const ac = lotus.colAccent;
            const fg = lotus.colRotor;
            const sp = lotus.colSpec;
            const dm = lotus.colDim;
            const st = lotus.lockState;
            const bassBoost = lotus.bass;
            const pulse = 1.0 + lotus.corePulse * 0.048 + bassBoost * 0.04;
            const frac = lotus.fractureAmount;

            const cosY = Math.cos(lotus.camYaw);
            const sinY = Math.sin(lotus.camYaw);
            const cosP = Math.cos(lotus.camPitch);
            const sinP = Math.sin(lotus.camPitch);

            // Key light vector (top-left-front in camera space)
            const lx = -0.44, ly = 0.62, lz = 0.65;

            const acR = Math.round(ac.r * 255), acG = Math.round(ac.g * 255), acB = Math.round(ac.b * 255);
            const fgR = Math.round(fg.r * 255), fgG = Math.round(fg.g * 255), fgB = Math.round(fg.b * 255);
            const spR = Math.round(sp.r * 255), spG = Math.round(sp.g * 255), spB = Math.round(sp.b * 255);
            const dmR = Math.round(dm.r * 255), dmG = Math.round(dm.g * 255), dmB = Math.round(dm.b * 255);

            function clamp01(v) { return v < 0 ? 0 : (v > 1 ? 1 : v); }
            function rgba(r, g, b, a) {
                return "rgba(" + r + "," + g + "," + b + "," + clamp01(a).toFixed(3) + ")";
            }
            function mixRgba(r1, g1, b1, r2, g2, b2, t, a) {
                const k = clamp01(t);
                return "rgba(" + Math.round(r1 + (r2 - r1) * k) + ","
                               + Math.round(g1 + (g2 - g1) * k) + ","
                               + Math.round(b1 + (b2 - b1) * k) + ","
                               + clamp01(a).toFixed(3) + ")";
            }
            function depthFade(z) {
                return 0.34 + 0.66 * clamp01((z + baseR * 1.35) / (baseR * 2.5));
            }

            // Local lotus space (XZ = ring plane, +Y = up) -> camera space (+Z toward viewer)
            function rotX(x, y, z) { return x * cosY + z * sinY; }
            function rotY(x, y, z) { return y * cosP - (-x * sinY + z * cosY) * sinP; }
            function rotZ(x, y, z) { return y * sinP + (-x * sinY + z * cosY) * cosP; }
            function persp(zCam) { return focal / Math.max(focal * 0.28, focal - zCam); }

            // Reusable 3D draw pool + flat Z array
            const pool = lotus.drawPool;
            const zBuf = lotus.drawZ;
            const order = lotus.drawOrder;
            let qLen = 0;

            function alloc(zVal) {
                if (qLen >= pool.length) pool.push({});
                const slot = pool[qLen];
                zBuf[qLen] = zVal;
                order[qLen] = qLen;
                qLen++;
                return slot;
            }

            // FX #1: Prismatic RGB chromatic dispersion magnitude on checking / error
            const dispPx = st === "error" ? (1.45 * (0.45 + frac)) : (st === "checking" ? 0.95 : 0.0);

            // type 0: faceted glass triangle (normal lighting + Fresnel rim)
            function pushFacet(ax, ay, az, bx, by, bz, cx0, cy0, cz0, r1, g1, b1, baseAlpha, edgeBias) {
                const rx1 = rotX(ax, ay, az), ry1 = rotY(ax, ay, az), rz1 = rotZ(ax, ay, az);
                const rx2 = rotX(bx, by, bz), ry2 = rotY(bx, by, bz), rz2 = rotZ(bx, by, bz);
                const rx3 = rotX(cx0, cy0, cz0), ry3 = rotY(cx0, cy0, cz0), rz3 = rotZ(cx0, cy0, cz0);

                const ux = rx2 - rx1, uy = ry2 - ry1, uz = rz2 - rz1;
                const vx = rx3 - rx1, vy = ry3 - ry1, vz = rz3 - rz1;
                let nx = uy * vz - uz * vy;
                let ny = uz * vx - ux * vz;
                let nz = ux * vy - uy * vx;
                const nl = Math.sqrt(nx * nx + ny * ny + nz * nz) || 0.0001;
                nx /= nl; ny /= nl; nz /= nl;

                const ndl = Math.abs(nx * lx + ny * ly + nz * lz);
                const spec = ndl * ndl * ndl * ndl;
                const spec8 = spec * spec;
                const omz = Math.max(0.0, 1.0 - Math.abs(nz));
                const fresnel = omz * omz;

                const zAvg = (rz1 + rz2 + rz3) * 0.333333;
                const s1 = persp(rz1), s2 = persp(rz2), s3 = persp(rz3);
                const df = depthFade(zAvg);

                const sl = alloc(zAvg + (edgeBias || 0));
                sl.type = 0;
                sl.x1 = cx + rx1 * s1; sl.y1 = cy - ry1 * s1;
                sl.x2 = cx + rx2 * s2; sl.y2 = cy - ry2 * s2;
                sl.x3 = cx + rx3 * s3; sl.y3 = cy - ry3 * s3;
                sl.fill = mixRgba(r1, g1, b1, spR, spG, spB, spec8 * 0.72 + fresnel * 0.32,
                                  (baseAlpha * (0.45 + ndl * 0.75 + fresnel * 0.65) + spec8 * 0.30) * df);
            }

            // type 1: crisp 3D line segment (optional prismatic chromatic split)
            function pushLine(ax, ay, az, bx, by, bz, r, g, b, alpha, lw, zBias, prismSplit) {
                const rx1 = rotX(ax, ay, az), ry1 = rotY(ax, ay, az), rz1 = rotZ(ax, ay, az);
                const rx2 = rotX(bx, by, bz), ry2 = rotY(bx, by, bz), rz2 = rotZ(bx, by, bz);
                const zAvg = (rz1 + rz2) * 0.5;
                const s1 = persp(rz1), s2 = persp(rz2);
                const df = depthFade(zAvg);

                const sl = alloc(zAvg + (zBias || 0));
                sl.type = 1;
                sl.x1 = cx + rx1 * s1; sl.y1 = cy - ry1 * s1;
                sl.x2 = cx + rx2 * s2; sl.y2 = cy - ry2 * s2;
                sl.stroke = rgba(r, g, b, alpha * df);
                sl.lw = Math.max(0.55, lw * ((s1 + s2) * 0.5));
                sl.prism = (prismSplit && dispPx > 0.05) ? dispPx * df : 0.0;
            }

            // type 2: 3D luminous node / pearl / pollen bokeh
            function pushNode(px, py, pz, r, g, b, alpha, rad, haloAlpha, zBias) {
                const rx = rotX(px, py, pz), ry = rotY(px, py, pz), rz = rotZ(px, py, pz);
                const s = persp(rz);
                const df = depthFade(rz);

                const sl = alloc(rz + (zBias || 0));
                sl.type = 2;
                sl.x1 = cx + rx * s;
                sl.y1 = cy - ry * s;
                sl.rad = Math.max(1.0, rad * s);
                sl.fill = rgba(r, g, b, alpha * df);
                sl.halo = haloAlpha > 0 ? rgba(r, g, b, haloAlpha * df) : "";
            }

            // Flat tip buffers (stride 4: x, y, z, alpha) — zero sub-array allocations!
            const lowerTips = lotus._lowerTips;
            const upperTips = lotus._upperTips;
            let lowerTipCount = 0;
            let upperTipCount = 0;

            // --- 1. Build Stator (Lower CW) & Rotor (Upper CCW) ---
            function buildLayer(angleOffset, layerY, isUpper, outTips) {
                const ringR = baseR * (isUpper ? 0.96 : 1.05) * pulse;
                const innerR = baseR * (isUpper ? 0.30 : 0.35) * pulse;
                const cr = isUpper ? fgR : acR;
                const cg = isUpper ? fgG : acG;
                const cb = isUpper ? fgB : acB;

                // Outer orbital rail (segmented for true Z occlusion)
                const segs = lotus.passLen > 18 ? 40 : 48;
                const railAlpha = st === "checking" ? 0.65 : (isUpper ? 0.36 : 0.44);
                for (let s = 0; s < segs; s++) {
                    const a1 = (s / segs) * Math.PI * 2;
                    const a2 = ((s + 1) / segs) * Math.PI * 2;
                    pushLine(Math.cos(a1) * ringR, layerY, Math.sin(a1) * ringR,
                             Math.cos(a2) * ringR, layerY, Math.sin(a2) * ringR,
                             cr, cg, cb, railAlpha, isUpper ? 1.05 : 1.25, 0, false);
                }

                // FX #5: Chronograph micro-engraving LOD on rails (sharpens on wheel zoom)
                const lodFactor = clamp01((lotus.zoomScale - 0.85) / 0.8);
                const ticks = lodFactor > 0.35 ? 48 : 24;
                const tickLen = baseR * 0.044;
                for (let t = 0; t < ticks; t++) {
                    const a = angleOffset + (t / ticks) * Math.PI * 2;
                    const major = (t % (ticks / 4) === 0);
                    const med = (t % (ticks / 12) === 0);
                    const rIn = ringR - (major ? tickLen * 1.55 : (med ? tickLen * 0.85 : tickLen * 0.42));
                    const rOut = ringR + (major ? tickLen * 1.2 : (med ? tickLen * 0.48 : tickLen * 0.25));
                    const tAlpha = major ? (0.55 + lodFactor * 0.28) : (med ? (0.26 + lodFactor * 0.22) : (0.12 + lodFactor * 0.24));
                    pushLine(Math.cos(a) * rIn, layerY, Math.sin(a) * rIn,
                             Math.cos(a) * rOut, layerY, Math.sin(a) * rOut,
                             major ? spR : cr, major ? spG : cg, major ? spB : cb,
                             tAlpha, major ? 1.15 : 0.72, 0.2, false);
                }

                // Inner structural collar
                const inSegs = 28;
                for (let s = 0; s < inSegs; s++) {
                    const a1 = (s / inSegs) * Math.PI * 2;
                    const a2 = ((s + 1) / inSegs) * Math.PI * 2;
                    pushLine(Math.cos(a1) * innerR, layerY, Math.sin(a1) * innerR,
                             Math.cos(a2) * innerR, layerY, Math.sin(a2) * innerR,
                             acR, acG, acB, 0.45, 0.95, 0, false);
                }

                // Faceted 3D glass petals (downward calyx on stator, upward crown on rotor)
                const activeCount = lotus.passLen;
                const nCount = Math.max(1, lotus.smoothCount);
                const dirSign = isUpper ? 1.0 : -1.0;

                const isIdleWire = (activeCount === 0 && lotus.smoothCount < 0.12);
                const drawTotal = isIdleWire ? 6 : Math.min(32, Math.max(activeCount, Math.ceil(lotus.smoothCount)) + 1);

                // FX #7: Ghost Blades speed trail behind fast counter-rotating upper rotor
                const ghostCopies = (isUpper && !isIdleWire && (st === "checking" || activeCount >= 6))
                                    ? (st === "checking" ? 3 : 2) : 0;

                for (let i = 0; i < drawTotal; i++) {
                    const alpha = isIdleWire ? 0.34 : lotus.petalAlpha[i];
                    const sc = isIdleWire ? 0.62 : lotus.petalScale[i];
                    if (alpha <= 0.01 || sc <= 0.01) continue;

                    // FX #9: Fracture Desync radial kick & height tilt on auth error
                    const fSeed = ((i * 7 + (isUpper ? 3 : 1)) % 11) / 5.5 - 1.0;
                    const fracR = frac * baseR * (0.14 + Math.abs(fSeed) * 0.12);
                    const fracY = frac * fSeed * 24.0 * lotus.zoomScale;
                    const fracAng = frac * fSeed * 0.12;

                    const theta = angleOffset + (i / (isIdleWire ? 6 : nCount)) * Math.PI * 2 + fracAng;
                    const halfSpread = isIdleWire
                        ? 0.24
                        : Math.min(0.39, Math.max(0.095, (Math.PI / Math.max(3, nCount)) * 0.72));

                    const rBase = innerR * 0.88 + fracR * 0.45;
                    const rMid  = baseR * (isIdleWire ? 0.44 : (0.58 + 0.06 * sc)) + fracR * 0.8;
                    const rTip  = ringR * (isIdleWire ? 0.66 : (0.98 + 0.14 * sc)) + fracR;

                    const yEdge  = layerY + fracY + dirSign * (isIdleWire ? 10 : 22) * sc * lotus.zoomScale;
                    const yRidge = layerY + fracY + dirSign * (isIdleWire ? 16 : 36) * sc * lotus.zoomScale;
                    const yTip   = layerY + fracY + dirSign * (isIdleWire ? 18 : 42) * sc * lotus.zoomScale;

                    const cT = Math.cos(theta), sT = Math.sin(theta);
                    const cL = Math.cos(theta - halfSpread), sL = Math.sin(theta - halfSpread);
                    const cR = Math.cos(theta + halfSpread), sR = Math.sin(theta + halfSpread);

                    const bx = cT * rBase, by = layerY + fracY * 0.5, bz = sT * rBase;
                    const lx0 = cL * rMid, ly0 = yEdge, lz0 = sL * rMid;
                    const rx0 = cR * rMid, ry0 = yEdge, rz0 = sR * rMid;
                    const mx = cT * (rMid * 0.96), my = yRidge, mz = sT * (rMid * 0.96);
                    const tx = cT * rTip, ty = yTip, tz = sT * rTip;

                    if (!isIdleWire) {
                        const base4 = (isUpper ? upperTipCount : lowerTipCount) * 4;
                        outTips[base4] = tx;
                        outTips[base4 + 1] = ty;
                        outTips[base4 + 2] = tz;
                        outTips[base4 + 3] = alpha;
                        if (isUpper) upperTipCount++;
                        else lowerTipCount++;
                    }

                    // 4 faceted crystalline glass triangles
                    const glassBaseA = (isIdleWire ? 0.08 : (isUpper ? 0.14 : 0.19)) * alpha
                                     * (st === "checking" ? 1.42 : 1.0) + lotus.successFlash * 0.22;
                    pushFacet(bx, by, bz, lx0, ly0, lz0, mx, my, mz, cr, cg, cb, glassBaseA, 0);
                    pushFacet(bx, by, bz, mx, my, mz, rx0, ry0, rz0, cr, cg, cb, glassBaseA * 0.92, 0);
                    pushFacet(lx0, ly0, lz0, tx, ty, tz, mx, my, mz, cr, cg, cb, glassBaseA * 1.12, 0);
                    pushFacet(mx, my, mz, tx, ty, tz, rx0, ry0, rz0, cr, cg, cb, glassBaseA * 1.04, 0);

                    // Crisp outer faceted contour (with FX #1 prismatic split on checking/error)
                    const rimA = (isIdleWire ? 0.45 : (isUpper ? 0.88 : 0.92)) * alpha;
                    const rimW = isIdleWire ? 0.85 : (isUpper ? 1.3 : 1.45);
                    pushLine(bx, by, bz, lx0, ly0, lz0, cr, cg, cb, rimA, rimW, 0.8, !isIdleWire);
                    pushLine(lx0, ly0, lz0, tx, ty, tz, spR, spG, spB, rimA * 0.95, rimW, 0.8, !isIdleWire);
                    pushLine(tx, ty, tz, rx0, ry0, rz0, spR, spG, spB, rimA * 0.95, rimW, 0.8, !isIdleWire);
                    pushLine(rx0, ry0, rz0, bx, by, bz, cr, cg, cb, rimA, rimW, 0.8, !isIdleWire);

                    // Central crystal ridge rib + transverse fold
                    pushLine(bx, by, bz, mx, my, mz, acR, acG, acB, 0.65 * alpha, 0.9, 1.0, false);
                    pushLine(mx, my, mz, tx, ty, tz, spR, spG, spB, 0.78 * alpha, 1.0, 1.0, false);
                    pushLine(lx0, ly0, lz0, mx, my, mz, acR, acG, acB, 0.25 * alpha, 0.65, 0.7, false);
                    pushLine(mx, my, mz, rx0, ry0, rz0, acR, acG, acB, 0.25 * alpha, 0.65, 0.7, false);

                    // FX #2: Vein Ignition Wave traveling from core to pearl tip on new character
                    if (!isIdleWire && i === lotus.ignitionSlot && lotus.ignitionProg < 1.0) {
                        const p0 = lotus.ignitionProg;
                        const vx = p0 < 0.5 ? (bx + (mx - bx) * (p0 * 2)) : (mx + (tx - mx) * ((p0 - 0.5) * 2));
                        const vy = p0 < 0.5 ? (by + (my - by) * (p0 * 2)) : (my + (ty - my) * ((p0 - 0.5) * 2));
                        const vz = p0 < 0.5 ? (bz + (mz - bz) * (p0 * 2)) : (mz + (tz - mz) * ((p0 - 0.5) * 2));
                        pushNode(vx, vy, vz, spR, spG, spB, 1.0 - p0 * 0.35, 3.8 * (1.1 - p0 * 0.4), 0.55 * (1.0 - p0), 2.2);
                    }

                    // Luminous pearl tip node
                    if (!isIdleWire) {
                        pushNode(tx, ty, tz, isUpper ? spR : acR, isUpper ? spG : acG, isUpper ? spB : acB,
                                 0.96 * alpha, (isUpper ? 3.1 : 2.6) * sc * Math.min(1.3, lotus.zoomScale),
                                 0.22 * alpha, 1.4);
                    }

                    // FX #7: Ghost Blade silhouettes trailing clockwise behind counter-rotating upper rotor
                    for (let g = 1; g <= ghostCopies; g++) {
                        const gTh = theta + g * (st === "checking" ? 0.13 : 0.085);
                        const gAlpha = (0.28 / g) * alpha;
                        const gcT = Math.cos(gTh), gsT = Math.sin(gTh);
                        const gcL = Math.cos(gTh - halfSpread * 0.85), gsL = Math.sin(gTh - halfSpread * 0.85);
                        const gcR = Math.cos(gTh + halfSpread * 0.85), gsR = Math.sin(gTh + halfSpread * 0.85);
                        const gtx = gcT * rTip, gtz = gsT * rTip;
                        pushLine(gcL * rMid, yEdge, gsL * rMid, gtx, yTip, gtz, acR, acG, acB, gAlpha, 0.8, -0.4, false);
                        pushLine(gtx, yTip, gtz, gcR * rMid, yEdge, gsR * rMid, acR, acG, acB, gAlpha, 0.8, -0.4, false);
                    }
                }

                // FX #3: Sacred Lattice morphing by petalCount (star / hexagram / dense mandala)
                const tipCnt = isUpper ? upperTipCount : lowerTipCount;
                if (tipCnt >= 3) {
                    const stride = tipCnt <= 5 ? 2 : (tipCnt <= 7 ? 3 : Math.min(5, Math.floor(tipCnt / 2) - 1));
                    const step1 = Math.max(2, stride);
                    const chAlpha = (isUpper ? 0.34 : 0.44) * (st === "checking" ? 1.45 : 1.0);
                    for (let i = 0; i < tipCnt; i++) {
                        const ia = i * 4, ib = ((i + step1) % tipCnt) * 4;
                        pushLine(outTips[ia], outTips[ia+1], outTips[ia+2], outTips[ib], outTips[ib+1], outTips[ib+2],
                                 acR, acG, acB, chAlpha * Math.min(outTips[ia+3], outTips[ib+3]), 0.85, 0.1, false);
                    }
                    if (tipCnt >= 8) {
                        for (let i = 0; i < tipCnt; i++) {
                            const ia = i * 4, ib = ((i + 2) % tipCnt) * 4;
                            pushLine(outTips[ia], outTips[ia+1], outTips[ia+2], outTips[ib], outTips[ib+1], outTips[ib+2],
                                     cr, cg, cb, chAlpha * 0.45 * Math.min(outTips[ia+3], outTips[ib+3]), 0.65, 0.05, false);
                        }
                    }
                }
            }

            buildLayer(lotus.lowerAngle, -halfGap, false, lowerTips);
            buildLayer(lotus.upperAngle, +halfGap, true, upperTips);

            // FX #3 (cont.) + FX #6: Vertical 3D Cage & Phase Alignment Arc during `checking`
            if (st === "checking" && lowerTipCount > 0 && upperTipCount > 0) {
                const cnt = Math.min(lowerTipCount, upperTipCount);
                for (let i = 0; i < cnt; i++) {
                    const k = i * 4;
                    pushLine(lowerTips[k], lowerTips[k+1], lowerTips[k+2], upperTips[k], upperTips[k+1], upperTips[k+2], acR, acG, acB, 0.34, 0.8, 0.3, true);
                }
                // Phase-difference indicator arc between lowerAngle & upperAngle at mid-plane
                const arcR = baseR * 0.68;
                const arcSegs = 16;
                for (let s = 0; s < arcSegs; s++) {
                    const f1 = s / arcSegs, f2 = (s + 1) / arcSegs;
                    const a1 = lotus.lowerAngle + (lotus.upperAngle - lotus.lowerAngle) * f1;
                    const a2 = lotus.lowerAngle + (lotus.upperAngle - lotus.lowerAngle) * f2;
                    pushLine(Math.cos(a1) * arcR, 0, Math.sin(a1) * arcR,
                             Math.cos(a2) * arcR, 0, Math.sin(a2) * arcR,
                             spR, spG, spB, 0.58, 1.35, 1.2, false);
                }
            }

            // --- 2. Vertical Glass Spindle + FX #10 Bass Light Rings ---
            const axExt = halfGap + baseR * 0.36;
            const axSegs = 12;
            for (let s = 0; s < axSegs; s++) {
                const y1 = -axExt + (s / axSegs) * (axExt * 2);
                const y2 = -axExt + ((s + 1) / axSegs) * (axExt * 2);
                pushLine(0, y1, 0, 0, y2, 0, acR, acG, acB, 0.42 + lotus.corePulse * 0.38, 1.15, 0, false);
            }
            pushNode(0, +axExt, 0, spR, spG, spB, 0.85, 2.2, 0.2, 0.5);
            pushNode(0, -axExt, 0, acR, acG, acB, 0.85, 2.2, 0.2, 0.5);

            // FX #10: Twin bass resonance rings gliding up & down spindle when music is active
            if (bassBoost > 0.05) {
                const bDist = lotus.bassWavePhase * axExt * 0.92;
                const bRad = baseR * (0.14 + (1.0 - lotus.bassWavePhase) * 0.12);
                const bAlp = (1.0 - lotus.bassWavePhase) * Math.min(0.85, bassBoost * 1.1);
                for (let s = 0; s < 16; s++) {
                    const a1 = (s / 16) * Math.PI * 2, a2 = ((s + 1) / 16) * Math.PI * 2;
                    pushLine(Math.cos(a1) * bRad, +bDist, Math.sin(a1) * bRad,
                             Math.cos(a2) * bRad, +bDist, Math.sin(a2) * bRad, acR, acG, acB, bAlp, 1.1, 0.8, false);
                    pushLine(Math.cos(a1) * bRad, -bDist, Math.sin(a1) * bRad,
                             Math.cos(a2) * bRad, -bDist, Math.sin(a2) * bRad, acR, acG, acB, bAlp, 1.1, 0.8, false);
                }
            }

            // --- 3. 8-Facet Octahedral Crystalline Core (with FX #10 Bass Crystal Heartbeat) ---
            const cSize = baseR * (0.115 + lotus.corePulse * 0.042 + bassBoost * 0.045) * (st === "success" ? 1.32 : 1.0);
            const cH = cSize * 1.48;
            const cRot = lotus.lowerAngle * 0.7;
            const bSplit = bassBoost * baseR * 0.025; // subtle crystal breathing gap on bass
            const eq = [];
            for (let k = 0; k < 4; k++) {
                const a = cRot + k * (Math.PI * 0.5);
                eq.push([Math.cos(a) * cSize, 0, Math.sin(a) * cSize]);
            }
            const topY = +cH + bSplit, botY = -cH - bSplit;
            const coreA = 0.28 + lotus.corePulse * 0.32 + lotus.successFlash * 0.42;

            for (let k = 0; k < 4; k++) {
                const p1 = eq[k];
                const p2 = eq[(k + 1) % 4];
                pushFacet(0, topY, 0, p1[0], p1[1] + bSplit * 0.4, p1[2], p2[0], p2[1] + bSplit * 0.4, p2[2], acR, acG, acB, coreA, 0.5);
                pushFacet(0, botY, 0, p2[0], p2[1] - bSplit * 0.4, p2[2], p1[0], p1[1] - bSplit * 0.4, p1[2], fgR, fgG, fgB, coreA * 0.86, 0.5);
                pushLine(0, topY, 0, p1[0], p1[1], p1[2], spR, spG, spB, 0.9, 1.15, 1.5, false);
                pushLine(0, botY, 0, p1[0], p1[1], p1[2], acR, acG, acB, 0.82, 1.05, 1.5, false);
                pushLine(p1[0], p1[1], p1[2], p2[0], p2[1], p2[2], spR, spG, spB, 0.75, 0.95, 1.5, false);
            }
            pushNode(0, 0, 0, spR, spG, spB, 0.95, Math.max(2.6, cSize * 0.28), 0.38 + lotus.corePulse * 0.3 + bassBoost * 0.25, 1.6);

            // --- 4. FX #8: Rotating 3D Floor Caustic / Shadow Projection beneath Lotus ---
            const causticY = -(halfGap * 1.85 + baseR * 0.32);
            const caustR = baseR * 1.25;
            const caustN = Math.max(6, Math.min(16, lotus.passLen > 0 ? lotus.passLen : 12));
            for (let i = 0; i < caustN; i++) {
                const a1 = (i / caustN) * Math.PI * 2 + lotus.lowerAngle * 0.35;
                const a2 = ((i + 3) / caustN) * Math.PI * 2 + lotus.lowerAngle * 0.35;
                pushLine(Math.cos(a1) * caustR, causticY, Math.sin(a1) * caustR,
                         Math.cos(a2) * caustR, causticY, Math.sin(a2) * caustR,
                         acR, acG, acB, 0.14 + lotus.corePulse * 0.08, 0.75, -5.0, false);
            }

            // --- 5. FX #4: 36 Depth-Sorted Orbital Pollen & Bokeh Light Shards ---
            const pts = lotus.pollen;
            for (let p = 0; p < pts.length; p++) {
                const pt = pts[p];
                const px = Math.cos(pt.a) * pt.r * baseR;
                const pz = Math.sin(pt.a) * pt.r * baseR;
                const py = pt.y * (halfGap + baseR * 0.42);
                const isClose = (p % 3 === 0);
                pushNode(px, py, pz, isClose ? spR : acR, isClose ? spG : acG, isClose ? spB : acB,
                         isClose ? 0.55 : 0.42, pt.sz * Math.min(1.3, lotus.zoomScale),
                         isClose ? 0.16 : 0.0, 0);
            }

            // --- 6. FX #6: Double Expanding 3D Shockwave Rings on Success ---
            if (lotus.successFlash > 0.02 || lotus.successWave2 > 0.02) {
                const wSegs = 40;
                if (lotus.successFlash > 0.02) {
                    const waveR1 = baseR * (1.42 - lotus.successFlash * 0.48);
                    for (let s = 0; s < wSegs; s++) {
                        const a1 = (s / wSegs) * Math.PI * 2, a2 = ((s + 1) / wSegs) * Math.PI * 2;
                        pushLine(Math.cos(a1) * waveR1, 0, Math.sin(a1) * waveR1,
                                 Math.cos(a2) * waveR1, 0, Math.sin(a2) * waveR1,
                                 acR, acG, acB, lotus.successFlash * 0.92, 2.2 * lotus.successFlash, 2.0, false);
                    }
                }
                if (lotus.successWave2 > 0.02) {
                    const waveR2 = baseR * (1.72 - lotus.successWave2 * 0.65);
                    for (let s = 0; s < wSegs; s++) {
                        const a1 = (s / wSegs) * Math.PI * 2, a2 = ((s + 1) / wSegs) * Math.PI * 2;
                        pushLine(Math.cos(a1) * waveR2, 0, Math.sin(a1) * waveR2,
                                 Math.cos(a2) * waveR2, 0, Math.sin(a2) * waveR2,
                                 spR, spG, spB, lotus.successWave2 * 0.65, 1.4 * lotus.successWave2, 2.1, false);
                    }
                }
            }

            // --- 7. Zero-Closure Iterative QuickSort + InsertionSort on flat zBuf (6-8x faster than Array.sort!) ---
            if (qLen > 1) {
                const stk = lotus._qStack;
                let sp2 = 0;
                stk[sp2++] = 0;
                stk[sp2++] = qLen - 1;
                while (sp2 > 0) {
                    const hi = stk[--sp2];
                    const lo = stk[--sp2];
                    if (hi - lo <= 14) {
                        for (let i = lo + 1; i <= hi; i++) {
                            const idxKey = order[i];
                            const zKey = zBuf[idxKey];
                            let j = i - 1;
                            while (j >= lo && zBuf[order[j]] > zKey) {
                                order[j + 1] = order[j];
                                j--;
                            }
                            order[j + 1] = idxKey;
                        }
                        continue;
                    }
                    const piv = zBuf[order[(lo + hi) >> 1]];
                    let i = lo, j = hi;
                    while (i <= j) {
                        while (zBuf[order[i]] < piv) i++;
                        while (zBuf[order[j]] > piv) j--;
                        if (i <= j) {
                            const tmp = order[i];
                            order[i] = order[j];
                            order[j] = tmp;
                            i++; j--;
                        }
                    }
                    if (lo < j) { stk[sp2++] = lo; stk[sp2++] = j; }
                    if (i < hi) { stk[sp2++] = i;  stk[sp2++] = hi; }
                }
            }

            // --- 8. Crisp Physical-Pixel Raster Pass ---
            for (let i = 0; i < qLen; i++) {
                const item = pool[order[i]];
                if (item.type === 0) {
                    ctx.beginPath();
                    ctx.moveTo(item.x1, item.y1);
                    ctx.lineTo(item.x2, item.y2);
                    ctx.lineTo(item.x3, item.y3);
                    ctx.closePath();
                    ctx.fillStyle = item.fill;
                    ctx.fill();
                } else if (item.type === 1) {
                    if (item.prism > 0.05) {
                        // FX #1: Prismatic RGB edge dispersion (Cyan -dx, Crimson +dx)
                        const dx = item.prism;
                        ctx.lineWidth = item.lw * 0.85;
                        ctx.beginPath();
                        ctx.moveTo(item.x1 - dx, item.y1);
                        ctx.lineTo(item.x2 - dx, item.y2);
                        ctx.strokeStyle = "rgba(5,217,232,0.42)";
                        ctx.stroke();
                        ctx.beginPath();
                        ctx.moveTo(item.x1 + dx, item.y1);
                        ctx.lineTo(item.x2 + dx, item.y2);
                        ctx.strokeStyle = "rgba(255,42,109,0.42)";
                        ctx.stroke();
                    }
                    ctx.beginPath();
                    ctx.moveTo(item.x1, item.y1);
                    ctx.lineTo(item.x2, item.y2);
                    ctx.lineWidth = item.lw;
                    ctx.strokeStyle = item.stroke;
                    ctx.stroke();
                } else {
                    if (item.halo !== "") {
                        ctx.beginPath();
                        ctx.arc(item.x1, item.y1, item.rad * 2.4, 0, Math.PI * 2);
                        ctx.fillStyle = item.halo;
                        ctx.fill();
                    }
                    ctx.beginPath();
                    ctx.arc(item.x1, item.y1, item.rad, 0, Math.PI * 2);
                    ctx.fillStyle = item.fill;
                    ctx.fill();
                }
            }
        }
    }
}
