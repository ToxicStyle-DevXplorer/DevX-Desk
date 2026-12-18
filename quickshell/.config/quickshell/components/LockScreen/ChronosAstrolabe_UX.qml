// =========================================================================
// [UX] CHRONOS ASTROLABE 3D — Standalone 360° HiDPI 3-Axis Crystal Armillary
// - 3 nested orthogonal gyroscopic gimbal rings (Meridian, Ecliptic, Horizon)
// - Live 3D floating analog clock hands on the inner gimbal dial
// - Dynamic password satellites: each typed char spawns a faceted 3D crystal
//   prism orbiting the gimbals + 3D constellation laser sightlines
// - Full 360° spherical orbit camera (drag: yaw/pitch, wheel: zoom, RMB/dblclick: reset)
// - HiDPI Canvas (Screen.devicePixelRatio) + True Painter's Algorithm Z-sort pool
// - 5 states: idle | typing | checking (coplanar alignment) | error (gimbal shatter)
//   | success (concentric solar eclipse lock + twin shockwaves)
// - Works plugged into LockScreen (lock: lock) OR standalone (themeHost: host)
// =========================================================================
import QtQuick
import QtQuick.Window

Item {
    id: astro
    anchors.fill: parent

    property var lock: null
    property var themeHost: null
    property bool allowOrbit: true
    property bool autoOrbit: true

    property int demoPetalCount: 8
    property string demoState: "typing" // "idle" | "typing" | "checking" | "error" | "success"

    readonly property bool hasLock: lock !== null && lock !== undefined
    readonly property var palSrc: hasLock ? lock : themeHost
    readonly property bool isDark: palSrc ? !!palSrc.isDark : true
    readonly property bool animEnabled: hasLock ? (!lock.perfMode && !lock.reduceMotion && lock.durMul > 0)
                                                : (themeHost ? (!themeHost.perfMode && !themeHost.reduceMotion && themeHost.durMul > 0) : true)
    readonly property int passLen: Math.max(0, Math.min(28, hasLock ? lock.auth.buffer.length : demoPetalCount))
    readonly property bool leaving: hasLock ? !!lock.auth.leaving : false
    readonly property real bass: (hasLock && lock.mediaActive) ? (lock.bassEnergy || 0) : 0
    readonly property date nowDate: hasLock ? lock.now : new Date()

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
        return palSrc ? palSrc.accent : "#F59E0B";
    }
    readonly property color colInk:  palSrc ? palSrc.cText : "#F8FAFC"
    readonly property color colSpec: isDark ? "#FFFFFF" : (palSrc ? palSrc.cText : "#0F172A")
    readonly property color colDim:  palSrc ? palSrc.cTextDim : "#64748B"

    // --- 360° Orbit Camera ---
    property real camYaw: 0.35
    property real camPitch: 0.32
    property real targetYaw: 0.35
    property real targetPitch: 0.32
    property real velYaw: 0.0
    property real velPitch: 0.0
    property real zoomScale: 1.0
    property real zoomTarget: 1.0
    property bool dragging: false
    property real lastDragX: 0.0
    property real lastDragY: 0.0

    // --- 3-Axis Gyroscopic Gimbal Angles ---
    property real outerSpin: 0.0        // Outer Meridian ring (rotates around Y)
    property real midTilt: 0.68         // Middle Ecliptic tilt (collapses to 0 on eclipse)
    property real midSpin: 0.4          // Middle Ecliptic precession
    property real innerTilt: -0.78      // Inner Horizon tilt (collapses to 0 on eclipse)
    property real innerSpin: -0.6       // Inner Horizon counter-spin

    property real levitatePhase: 0.0
    property real levitateY: 0.0
    property real corePulse: 0.0
    property real shatterAmount: 0.0    // Gimbal shatter recoil on error
    property real successFlash: 0.0
    property real successWave2: 0.0
    property real shakeX: 0.0
    property int prevPassLen: 0

    // Pre-allocated satellite slots (up to 28 crystal moons)
    property var satAlpha: [0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]
    property var satScale: [0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]
    property var dust: []
    property var drawPool: []
    property var drawZ: []
    property var drawOrder: []
    property var _satPts: []
    property var _qStack: new Array(64).fill(0)
    readonly property int _tzOffsetMs: -(new Date().getTimezoneOffset()) * 60000

    function resetCamera() {
        velYaw = 0.0; velPitch = 0.0;
        targetYaw = 0.35; targetPitch = 0.32;
        zoomTarget = 1.0; autoOrbit = true;
        astroCanvas.requestPaint();
    }

    function triggerError() {
        shatterAmount = 1.0;
        corePulse = 1.0;
        if (animEnabled) errorShakeAnim.restart();
        astroCanvas.requestPaint();
    }

    function triggerSuccess() {
        successFlash = 1.0;
        successWave2 = 1.0;
        astroCanvas.requestPaint();
    }

    Component.onCompleted: {
        prevPassLen = passLen;
        for (let i = 0; i < 28; i++) {
            satAlpha[i] = i < passLen ? 1.0 : 0.0;
            satScale[i] = i < passLen ? 1.0 : 0.0;
        }
        const arr = [];
        for (let i = 0; i < 32; i++) {
            const theta = (i / 32) * Math.PI * 2 + (i % 7) * 0.33;
            const phi = (((i * 41) % 100) / 100.0 - 0.5) * Math.PI * 0.85;
            const rad = 1.15 + ((i * 23) % 100) / 100.0 * 0.55;
            arr.push({ th: theta, ph: phi, r: rad, baseR: rad, spd: 0.14 + (i % 5) * 0.06, sz: 1.1 + (i % 3) * 0.65 });
        }
        dust = arr;
        astroCanvas.requestPaint();
    }

    onPassLenChanged: {
        if (passLen > prevPassLen) corePulse = 1.0;
        else if (passLen < prevPassLen) corePulse = 0.45;
        prevPassLen = passLen;
        if (!animEnabled) {
            for (let i = 0; i < 28; i++) {
                satAlpha[i] = i < passLen ? 1.0 : 0.0;
                satScale[i] = i < passLen ? 1.0 : 0.0;
            }
            astroCanvas.requestPaint();
        }
    }

    onDemoStateChanged: {
        if (!hasLock) {
            if (demoState === "error") triggerError();
            else if (demoState === "success") triggerSuccess();
            else astroCanvas.requestPaint();
        }
    }

    SequentialAnimation {
        id: errorShakeAnim
        NumberAnimation { target: astro; property: "shakeX"; to: -18; duration: 46; easing.type: Easing.OutQuad }
        NumberAnimation { target: astro; property: "shakeX"; to: 16;  duration: 54; easing.type: Easing.InOutQuad }
        NumberAnimation { target: astro; property: "shakeX"; to: -10; duration: 48; easing.type: Easing.InOutQuad }
        NumberAnimation { target: astro; property: "shakeX"; to: 6;   duration: 46; easing.type: Easing.InOutQuad }
        NumberAnimation { target: astro; property: "shakeX"; to: 0;   duration: 52; easing.type: Easing.OutQuad }
    }

    Connections {
        target: astro.hasLock ? astro.lock.auth : null
        ignoreUnknownSignals: true
        function onFailChanged() { if (astro.hasLock && astro.lock.auth.fail) astro.triggerError(); }
        function onLeavingChanged() { if (astro.hasLock && astro.lock.auth.leaving) astro.triggerSuccess(); }
    }

    Connections {
        target: astro.palSrc
        ignoreUnknownSignals: true
        function onAccentChanged() { astroCanvas.requestPaint(); }
        function onIsDarkChanged() { astroCanvas.requestPaint(); }
    }

    Timer {
        id: frameTimer
        interval: 16
        repeat: true
        running: astro.visible && astro.animEnabled
        onTriggered: {
            const dt = 0.016;
            const st = astro.lockState;
            const len = astro.passLen;

            astro.levitatePhase += dt * (st === "checking" ? 2.4 : 1.15);
            astro.levitateY = Math.sin(astro.levitatePhase) * (st === "success" ? 1.5 : 7.0);

            if (!astro.dragging) {
                if (Math.abs(astro.velYaw) > 0.0002 || Math.abs(astro.velPitch) > 0.0002) {
                    astro.targetYaw += astro.velYaw;
                    astro.targetPitch += astro.velPitch;
                    astro.velYaw *= 0.92;
                    astro.velPitch *= 0.92;
                } else if (astro.autoOrbit) {
                    astro.targetYaw += dt * 0.12;
                }
            }
            astro.camYaw += (astro.targetYaw - astro.camYaw) * 0.18;
            astro.camPitch += (astro.targetPitch - astro.camPitch) * 0.18;
            astro.zoomScale += (astro.zoomTarget - astro.zoomScale) * 0.16;

            // Gyroscopic precession speeds & ring tilts by state
            let oSpd = 0.24, mSpd = -0.34, iSpd = 0.46;
            let wantMidTilt = 0.68, wantInTilt = -0.82;

            if (st === "typing") {
                const b = Math.min(1.8, len * 0.12);
                oSpd = 0.30 + b * 0.7;
                mSpd = -(0.42 + b * 1.0);
                iSpd = 0.56 + b * 1.25;
                wantMidTilt = 0.62 - Math.min(0.22, len * 0.014);
                wantInTilt = -0.78 + Math.min(0.24, len * 0.015);
            } else if (st === "checking") {
                oSpd = 2.1; mSpd = -2.85; iSpd = 3.6;
                wantMidTilt = 0.22; wantInTilt = -0.22;
            } else if (st === "error") {
                oSpd = -1.2 * astro.shatterAmount;
                mSpd = 1.9 * astro.shatterAmount;
                iSpd = -2.4 * astro.shatterAmount;
                wantMidTilt = 1.18; wantInTilt = -1.25;
            } else if (st === "success") {
                // Concentric solar eclipse alignment: all 3 gimbals lock flat together!
                oSpd = 0.14; mSpd = 0.14; iSpd = 0.14;
                wantMidTilt = 0.0; wantInTilt = 0.0;
                astro.successFlash = Math.max(0.0, astro.successFlash - dt * 1.2);
                astro.successWave2 = Math.max(0.0, astro.successWave2 - dt * 0.85);
            }

            astro.outerSpin += oSpd * dt;
            astro.midSpin += mSpd * dt;
            astro.innerSpin += iSpd * dt;
            astro.midTilt += (wantMidTilt - astro.midTilt) * 0.10;
            astro.innerTilt += (wantInTilt - astro.innerTilt) * 0.10;

            astro.corePulse = Math.max(0.0, astro.corePulse - dt * 3.0);
            astro.shatterAmount = Math.max(0.0, astro.shatterAmount - dt * 2.4);

            // Smooth satellite spawn / despawn
            const sa = astro.satAlpha, ss = astro.satScale;
            for (let i = 0; i < 28; i++) {
                const want = i < len ? 1.0 : 0.0;
                sa[i] += (want - sa[i]) * (want > 0.5 ? 0.18 : 0.24);
                ss[i] += (want - ss[i]) * (want > 0.5 ? 0.15 : 0.24);
                if (sa[i] < 0.004) sa[i] = 0.0;
                if (ss[i] < 0.004) ss[i] = 0.0;
            }

            // Update celestial dust stars
            const dArr = astro.dust;
            for (let i = 0; i < dArr.length; i++) {
                const p = dArr[i];
                p.th += p.spd * dt * (st === "checking" ? 4.0 : 1.0);
                const wantR = st === "checking" ? 0.35 : (st === "error" ? p.baseR * 1.65 : p.baseR);
                p.r += (wantR - p.r) * 0.08;
            }

            astroCanvas.requestPaint();
        }
    }

    MouseArea {
        anchors.fill: parent
        enabled: astro.allowOrbit
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: astro.dragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor

        onPressed: function(mouse) {
            if (mouse.button === Qt.RightButton) { astro.resetCamera(); return; }
            astro.dragging = true; astro.autoOrbit = false;
            astro.velYaw = 0; astro.velPitch = 0;
            astro.lastDragX = mouse.x; astro.lastDragY = mouse.y;
        }
        onPositionChanged: function(mouse) {
            if (!astro.dragging) return;
            const dx = mouse.x - astro.lastDragX;
            const dy = mouse.y - astro.lastDragY;
            astro.lastDragX = mouse.x; astro.lastDragY = mouse.y;
            const upSign = Math.cos(astro.camPitch) >= 0 ? 1.0 : -1.0;
            const dYaw = dx * 0.008 * upSign;
            const dPitch = dy * 0.008;
            astro.targetYaw += dYaw; astro.targetPitch += dPitch;
            astro.velYaw = dYaw * 0.85; astro.velPitch = dPitch * 0.85;
            if (!frameTimer.running) astroCanvas.requestPaint();
        }
        onReleased: astro.dragging = false
        onDoubleClicked: astro.resetCamera()
        onWheel: function(wheel) {
            const d = wheel.angleDelta.y > 0 ? 0.12 : -0.12;
            astro.zoomTarget = Math.max(0.55, Math.min(2.4, astro.zoomTarget + d));
            if (!frameTimer.running) astroCanvas.requestPaint();
        }
    }

    Canvas {
        id: astroCanvas
        readonly property real dpr: Math.max(1.0, Math.min(3.0, Screen.devicePixelRatio || 1.0))

        x: 0; y: 0
        width: Math.max(1, Math.round(astro.width * dpr))
        height: Math.max(1, Math.round(astro.height * dpr))
        scale: (1.0 / dpr) * (astro.leaving ? 1.15 : 1.0)
        transformOrigin: Item.TopLeft
        antialiasing: true
        renderTarget: Canvas.Image
        renderStrategy: Canvas.Cooperative
        opacity: astro.leaving ? 0.0 : 1.0
        Behavior on opacity { NumberAnimation { duration: 400; easing.type: Easing.InOutCubic } }

        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onDprChanged: requestPaint()

        onPaint: {
            const ctx = getContext("2d");
            const W = astro.width, H = astro.height;
            if (W <= 2 || H <= 2) return;

            ctx.setTransform(1, 0, 0, 1, 0, 0);
            ctx.clearRect(0, 0, width, height);
            ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
            ctx.lineJoin = "round";
            ctx.lineCap = "round";

            const cx = W * 0.5 + astro.shakeX;
            const cy = H * 0.5 + astro.levitateY;
            const R = Math.min(W, H) * 0.34 * astro.zoomScale;
            const focal = R * 3.5;

            const ac = astro.colAccent, fg = astro.colInk, sp = astro.colSpec, dm = astro.colDim;
            const st = astro.lockState;
            const bassBoost = astro.bass;
            const sh = astro.shatterAmount;

            const acR = Math.round(ac.r * 255), acG = Math.round(ac.g * 255), acB = Math.round(ac.b * 255);
            const fgR = Math.round(fg.r * 255), fgG = Math.round(fg.g * 255), fgB = Math.round(fg.b * 255);
            const spR = Math.round(sp.r * 255), spG = Math.round(sp.g * 255), spB = Math.round(sp.b * 255);
            const dmR = Math.round(dm.r * 255), dmG = Math.round(dm.g * 255), dmB = Math.round(dm.b * 255);

            const cosY = Math.cos(astro.camYaw), sinY = Math.sin(astro.camYaw);
            const cosP = Math.cos(astro.camPitch), sinP = Math.sin(astro.camPitch);
            const lx = -0.42, ly = 0.64, lz = 0.64;

            function clamp01(v) { return v < 0 ? 0 : (v > 1 ? 1 : v); }
            function rgba(r, g, b, a) { return "rgba(" + r + "," + g + "," + b + "," + clamp01(a).toFixed(3) + ")"; }
            function mixRgba(r1, g1, b1, r2, g2, b2, t, a) {
                const k = clamp01(t);
                return "rgba(" + Math.round(r1 + (r2 - r1) * k) + "," + Math.round(g1 + (g2 - g1) * k) + "," + Math.round(b1 + (b2 - b1) * k) + "," + clamp01(a).toFixed(3) + ")";
            }
            function depthFade(z) { return 0.32 + 0.68 * clamp01((z + R * 1.4) / (R * 2.6)); }
            function rotX(x, y, z) { return x * cosY + z * sinY; }
            function rotY(x, y, z) { return y * cosP - (-x * sinY + z * cosY) * sinP; }
            function rotZ(x, y, z) { return y * sinP + (-x * sinY + z * cosY) * cosP; }
            function persp(zCam) { return focal / Math.max(focal * 0.28, focal - zCam); }

            // Zero-allocation gimbal point registers (eliminates ~39,000 temporary [x,y,z] arrays/sec!)
            let _gx = 0, _gy = 0, _gz = 0;
            function calcGimbalPt(x0, y0, z0, ct, stx, cy0, sy0, cz, sz) {
                const x1 = x0 * cz - y0 * sz, y1 = x0 * sz + y0 * cz;
                const y2 = y1 * ct - z0 * stx, z2 = y1 * stx + z0 * ct;
                _gx = x1 * cy0 + z2 * sy0;
                _gy = y2;
                _gz = -x1 * sy0 + z2 * cy0;
            }

            const pool = astro.drawPool;
            const zBuf = astro.drawZ;
            const order = astro.drawOrder;
            let qLen = 0;
            function alloc(zVal) {
                if (qLen >= pool.length) pool.push({});
                const s = pool[qLen];
                zBuf[qLen] = zVal;
                order[qLen] = qLen;
                qLen++;
                return s;
            }
            const dispPx = st === "error" ? (1.5 * (0.4 + sh)) : (st === "checking" ? 0.9 : 0.0);

            function pushFacet(ax, ay, az, bx, by, bz, cx0, cy0, cz0, r1, g1, b1, baseAlpha, bias) {
                const rx1 = rotX(ax, ay, az), ry1 = rotY(ax, ay, az), rz1 = rotZ(ax, ay, az);
                const rx2 = rotX(bx, by, bz), ry2 = rotY(bx, by, bz), rz2 = rotZ(bx, by, bz);
                const rx3 = rotX(cx0, cy0, cz0), ry3 = rotY(cx0, cy0, cz0), rz3 = rotZ(cx0, cy0, cz0);
                const ux = rx2 - rx1, uy = ry2 - ry1, uz = rz2 - rz1;
                const vx = rx3 - rx1, vy = ry3 - ry1, vz = rz3 - rz1;
                let nx = uy * vz - uz * vy, ny = uz * vx - ux * vz, nz = ux * vy - uy * vx;
                const nl = Math.sqrt(nx * nx + ny * ny + nz * nz) || 0.0001;
                nx /= nl; ny /= nl; nz /= nl;
                const ndl = Math.abs(nx * lx + ny * ly + nz * lz);
                const sp2 = ndl * ndl;
                const spec = sp2 * sp2 * sp2 * ndl;
                const omz = Math.max(0, 1 - Math.abs(nz));
                const fres = omz * omz;
                const zAvg = (rz1 + rz2 + rz3) * 0.333333;
                const s1 = persp(rz1), s2 = persp(rz2), s3 = persp(rz3);
                const df = depthFade(zAvg);
                const sl = alloc(zAvg + (bias || 0));
                sl.type = 0;
                sl.x1 = cx + rx1 * s1; sl.y1 = cy - ry1 * s1;
                sl.x2 = cx + rx2 * s2; sl.y2 = cy - ry2 * s2;
                sl.x3 = cx + rx3 * s3; sl.y3 = cy - ry3 * s3;
                sl.fill = mixRgba(r1, g1, b1, spR, spG, spB, spec * 0.72 + fres * 0.32,
                                  (baseAlpha * (0.48 + ndl * 0.72 + fres * 0.65) + spec * 0.28) * df);
            }

            function pushLine(ax, ay, az, bx, by, bz, r, g, b, alpha, lw, bias, prism) {
                const rx1 = rotX(ax, ay, az), ry1 = rotY(ax, ay, az), rz1 = rotZ(ax, ay, az);
                const rx2 = rotX(bx, by, bz), ry2 = rotY(bx, by, bz), rz2 = rotZ(bx, by, bz);
                const zAvg = (rz1 + rz2) * 0.5;
                const s1 = persp(rz1), s2 = persp(rz2);
                const df = depthFade(zAvg);
                const sl = alloc(zAvg + (bias || 0));
                sl.type = 1;
                sl.x1 = cx + rx1 * s1; sl.y1 = cy - ry1 * s1;
                sl.x2 = cx + rx2 * s2; sl.y2 = cy - ry2 * s2;
                sl.stroke = rgba(r, g, b, alpha * df);
                sl.lw = Math.max(0.55, lw * ((s1 + s2) * 0.5));
                sl.prism = (prism && dispPx > 0.05) ? dispPx * df : 0.0;
            }

            function pushNode(px, py, pz, r, g, b, alpha, rad, haloAlpha, bias) {
                const rx = rotX(px, py, pz), ry = rotY(px, py, pz), rz = rotZ(px, py, pz);
                const s = persp(rz), df = depthFade(rz);
                const sl = alloc(rz + (bias || 0));
                sl.type = 2;
                sl.x1 = cx + rx * s; sl.y1 = cy - ry * s;
                sl.rad = Math.max(1.0, rad * s);
                sl.fill = rgba(r, g, b, alpha * df);
                sl.halo = haloAlpha > 0 ? rgba(r, g, b, haloAlpha * df) : "";
            }

            // Helper: draw a sculpted 3D double-rail glass gimbal ring with precomputed trig & zero temporary arrays
            function drawGimbal(radius, bandW, tiltX, spinY, spinZ, rCol, gCol, bCol, alpha, tickCount) {
                const segs = 48;
                const rOut = radius + bandW * 0.5;
                const rIn = radius - bandW * 0.5;
                const ct = Math.cos(tiltX), stx = Math.sin(tiltX);
                const cy0 = Math.cos(spinY), sy0 = Math.sin(spinY);
                const cz = Math.cos(spinZ), sz = Math.sin(spinZ);

                for (let s = 0; s < segs; s++) {
                    const a1 = (s / segs) * Math.PI * 2, a2 = ((s + 1) / segs) * Math.PI * 2;
                    const ca1 = Math.cos(a1), sa1 = Math.sin(a1);
                    const ca2 = Math.cos(a2), sa2 = Math.sin(a2);

                    calcGimbalPt(ca1 * rOut, sa1 * rOut, 0, ct, stx, cy0, sy0, cz, sz);
                    const o1x = _gx, o1y = _gy, o1z = _gz;
                    calcGimbalPt(ca2 * rOut, sa2 * rOut, 0, ct, stx, cy0, sy0, cz, sz);
                    const o2x = _gx, o2y = _gy, o2z = _gz;
                    calcGimbalPt(ca1 * rIn, sa1 * rIn, 0, ct, stx, cy0, sy0, cz, sz);
                    const i1x = _gx, i1y = _gy, i1z = _gz;
                    calcGimbalPt(ca2 * rIn, sa2 * rIn, 0, ct, stx, cy0, sy0, cz, sz);
                    const i2x = _gx, i2y = _gy, i2z = _gz;

                    if (s % 2 === 0) {
                        pushFacet(o1x, o1y, o1z, o2x, o2y, o2z, i1x, i1y, i1z, rCol, gCol, bCol, alpha * 0.22, 0);
                        pushFacet(o2x, o2y, o2z, i2x, i2y, i2z, i1x, i1y, i1z, rCol, gCol, bCol, alpha * 0.18, 0);
                    }
                    pushLine(o1x, o1y, o1z, o2x, o2y, o2z, rCol, gCol, bCol, alpha, 1.35, 0.4, true);
                    pushLine(i1x, i1y, i1z, i2x, i2y, i2z, spR, spG, spB, alpha * 0.65, 0.85, 0.3, false);
                }
                const lodTicks = astro.zoomScale > 1.2 ? tickCount * 2 : tickCount;
                for (let t = 0; t < lodTicks; t++) {
                    const a = (t / lodTicks) * Math.PI * 2;
                    const ca = Math.cos(a), sa = Math.sin(a);
                    const major = (t % (lodTicks / 4) === 0);
                    const rA = rIn - (major ? bandW * 0.8 : 0);
                    const rB = rOut + (major ? bandW * 0.5 : 0);
                    calcGimbalPt(ca * rA, sa * rA, 0, ct, stx, cy0, sy0, cz, sz);
                    const pax = _gx, pay = _gy, paz = _gz;
                    calcGimbalPt(ca * rB, sa * rB, 0, ct, stx, cy0, sy0, cz, sz);
                    pushLine(pax, pay, paz, _gx, _gy, _gz,
                             major ? spR : rCol, major ? spG : gCol, major ? spB : bCol,
                             major ? alpha * 0.95 : alpha * 0.38, major ? 1.25 : 0.7, 0.6, false);
                }
            }

            // --- 1. Three Nested Gyroscopic Gimbal Rings ---
            const pulse = 1.0 + astro.corePulse * 0.04 + bassBoost * 0.035;
            const rOuter = R * 1.00 * pulse;
            const rMid   = R * 0.78 * pulse;
            const rInner = R * 0.56 * pulse;

            drawGimbal(rOuter, R * 0.048, 0.0,            astro.outerSpin, 0.0,             acR, acG, acB, st === "checking" ? 0.95 : 0.72, 24);
            drawGimbal(rMid,   R * 0.040, astro.midTilt,  astro.midSpin,   astro.midSpin * 0.4, fgR, fgG, fgB, st === "checking" ? 0.90 : 0.64, 16);
            drawGimbal(rInner, R * 0.034, astro.innerTilt, astro.innerSpin, -astro.innerSpin * 0.6, acR, acG, acB, st === "checking" ? 0.96 : 0.78, 12);

            // --- 2. Live 3D Floating Analog Clock Hands (zero Date allocation via Date.now()!) ---
            const localMs = (Date.now() + astro._tzOffsetMs) % 43200000;
            const secFrac = (localMs % 60000) / 60000.0;
            const minFrac = (localMs % 3600000) / 3600000.0;
            const hrFrac  = localMs / 43200000.0;
            const secA = -secFrac * Math.PI * 2 + Math.PI * 0.5;
            const minA = -minFrac * Math.PI * 2 + Math.PI * 0.5;
            const hrA  = -hrFrac  * Math.PI * 2 + Math.PI * 0.5;

            const ict = Math.cos(astro.innerTilt), istx = Math.sin(astro.innerTilt);
            const icy = Math.cos(astro.innerSpin), isy = Math.sin(astro.innerSpin);
            calcGimbalPt(Math.cos(hrA)  * rInner * 0.52, Math.sin(hrA)  * rInner * 0.52, 0, ict, istx, icy, isy, 1, 0);
            pushLine(0, 0, 0, _gx, _gy, _gz, fgR, fgG, fgB, 0.92, 2.2, 1.4, false);
            calcGimbalPt(Math.cos(minA) * rInner * 0.76, Math.sin(minA) * rInner * 0.76, 0, ict, istx, icy, isy, 1, 0);
            pushLine(0, 0, 0, _gx, _gy, _gz, spR, spG, spB, 0.88, 1.5, 1.4, false);
            calcGimbalPt(Math.cos(secA) * rInner * 0.88, Math.sin(secA) * rInner * 0.88, 0, ict, istx, icy, isy, 1, 0);
            pushLine(0, 0, 0, _gx, _gy, _gz, acR, acG, acB, 0.95, 1.0, 1.5, false);
            pushNode(_gx, _gy, _gz, acR, acG, acB, 0.95, 2.4, 0.3, 1.6);

            // --- 3. Dynamic Password Crystal Satellites + 3D Constellation Sightlines ---
            const satPts = astro._satPts;
            let satCnt = 0;
            for (let i = 0; i < 28; i++) {
                const a = astro.satAlpha[i], sc = astro.satScale[i];
                if (a <= 0.01 || sc <= 0.01) continue;
                const track = i % 3;
                const fracKick = sh * R * (0.28 + (i % 5) * 0.06);
                const rad = (track === 0 ? rOuter : (track === 1 ? rMid : rInner)) + fracKick;
                const tX = track === 0 ? 0.0 : (track === 1 ? astro.midTilt : astro.innerTilt);
                const sY = track === 0 ? astro.outerSpin : (track === 1 ? astro.midSpin : astro.innerSpin);
                const sZ = track === 0 ? 0.0 : (track === 1 ? astro.midSpin * 0.4 : -astro.innerSpin * 0.6);
                const slotAng = (Math.floor(i / 3) / Math.max(1, Math.ceil(astro.passLen / 3))) * Math.PI * 2 + track * 1.05;

                calcGimbalPt(Math.cos(slotAng) * rad, Math.sin(slotAng) * rad, 0,
                             Math.cos(tX), Math.sin(tX), Math.cos(sY), Math.sin(sY), Math.cos(sZ), Math.sin(sZ));
                const px = _gx, py = _gy, pz = _gz;
                const b4 = satCnt * 4;
                satPts[b4] = px; satPts[b4 + 1] = py; satPts[b4 + 2] = pz; satPts[b4 + 3] = a;
                satCnt++;

                const dSz = R * 0.055 * sc;
                pushFacet(px, py + dSz, pz, px + dSz * 0.7, py, pz, px, py, pz + dSz * 0.7, acR, acG, acB, 0.48 * a, 1.0);
                pushFacet(px, py - dSz, pz, px, py, pz + dSz * 0.7, px + dSz * 0.7, py, pz, fgR, fgG, fgB, 0.42 * a, 1.0);
                pushNode(px, py, pz, spR, spG, spB, 0.96 * a, 3.0 * sc, 0.32 * a, 1.6);

                if (st === "checking") {
                    pushLine(px, py, pz, 0, 0, 0, acR, acG, acB, 0.42 * a, 0.9, 0.5, true);
                }
            }

            if (satCnt >= 2) {
                for (let i = 0; i < satCnt; i++) {
                    const i1 = i * 4, i2 = ((i + 1) % satCnt) * 4;
                    pushLine(satPts[i1], satPts[i1+1], satPts[i1+2], satPts[i2], satPts[i2+1], satPts[i2+2],
                             acR, acG, acB, 0.48 * Math.min(satPts[i1+3], satPts[i2+3]), 0.95, 0.3, st === "checking");
                    if (satCnt >= 5) {
                        const i3 = ((i + 2) % satCnt) * 4;
                        pushLine(satPts[i1], satPts[i1+1], satPts[i1+2], satPts[i3], satPts[i3+1], satPts[i3+2],
                                 fgR, fgG, fgB, 0.22 * Math.min(satPts[i1+3], satPts[i3+3]), 0.65, 0.1, false);
                    }
                }
            }

            // --- 4. Central Solar Crystal Core (8-Facet Octahedron + Halo) ---
            const cR = R * (0.14 + astro.corePulse * 0.045 + bassBoost * 0.04) * (st === "success" ? 1.38 : 1.0);
            const cH = cR * 1.35;
            const cSpin = astro.outerSpin * 1.5;
            const eq = [];
            for (let k = 0; k < 4; k++) {
                const a = cSpin + k * Math.PI * 0.5;
                eq.push([Math.cos(a) * cR, 0, Math.sin(a) * cR]);
            }
            const coreA = 0.32 + astro.corePulse * 0.35 + astro.successFlash * 0.48;
            for (let k = 0; k < 4; k++) {
                const p1 = eq[k], p2 = eq[(k + 1) % 4];
                pushFacet(0, +cH, 0, p1[0], p1[1], p1[2], p2[0], p2[1], p2[2], acR, acG, acB, coreA, 0.8);
                pushFacet(0, -cH, 0, p2[0], p2[1], p2[2], p1[0], p1[1], p1[2], fgR, fgG, fgB, coreA * 0.86, 0.8);
                pushLine(0, +cH, 0, p1[0], p1[1], p1[2], spR, spG, spB, 0.92, 1.2, 1.6, false);
                pushLine(0, -cH, 0, p1[0], p1[1], p1[2], acR, acG, acB, 0.85, 1.1, 1.6, false);
                pushLine(p1[0], p1[1], p1[2], p2[0], p2[1], p2[2], spR, spG, spB, 0.78, 0.95, 1.6, false);
            }
            pushNode(0, 0, 0, spR, spG, spB, 0.96, Math.max(2.8, cR * 0.28), 0.42 + astro.corePulse * 0.32, 1.8);

            // --- 5. Celestial Starfield Dust ---
            const dArr = astro.dust;
            for (let i = 0; i < dArr.length; i++) {
                const p = dArr[i];
                const rr = p.r * R;
                const px = Math.cos(p.ph) * Math.cos(p.th) * rr;
                const py = Math.sin(p.ph) * rr;
                const pz = Math.cos(p.ph) * Math.sin(p.th) * rr;
                pushNode(px, py, pz, i % 2 === 0 ? spR : acR, i % 2 === 0 ? spG : acG, i % 2 === 0 ? spB : acB,
                         0.44, p.sz * Math.min(1.25, astro.zoomScale), i % 4 === 0 ? 0.14 : 0.0, -2.0);
            }

            // --- 6. Twin Eclipse Shockwave Rings on Success ---
            if (astro.successFlash > 0.02 || astro.successWave2 > 0.02) {
                const wSegs = 40;
                if (astro.successFlash > 0.02) {
                    const wr = R * (1.45 - astro.successFlash * 0.45);
                    for (let s = 0; s < wSegs; s++) {
                        const a1 = (s / wSegs) * Math.PI * 2, a2 = ((s + 1) / wSegs) * Math.PI * 2;
                        pushLine(Math.cos(a1) * wr, Math.sin(a1) * wr, 0, Math.cos(a2) * wr, Math.sin(a2) * wr, 0,
                                 acR, acG, acB, astro.successFlash * 0.92, 2.2 * astro.successFlash, 2.2, false);
                    }
                }
                if (astro.successWave2 > 0.02) {
                    const wr2 = R * (1.72 - astro.successWave2 * 0.62);
                    for (let s = 0; s < wSegs; s++) {
                        const a1 = (s / wSegs) * Math.PI * 2, a2 = ((s + 1) / wSegs) * Math.PI * 2;
                        pushLine(Math.cos(a1) * wr2, 0, Math.sin(a1) * wr2, Math.cos(a2) * wr2, 0, Math.sin(a2) * wr2,
                                 spR, spG, spB, astro.successWave2 * 0.68, 1.4 * astro.successWave2, 2.2, false);
                    }
                }
            }

            // --- 7. Zero-Closure Iterative QuickSort + InsertionSort on flat zBuf + Crisp HiDPI Raster ---
            if (qLen > 1) {
                const stk = astro._qStack;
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

            for (let i = 0; i < qLen; i++) {
                const it = pool[order[i]];
                if (it.type === 0) {
                    ctx.beginPath();
                    ctx.moveTo(it.x1, it.y1); ctx.lineTo(it.x2, it.y2); ctx.lineTo(it.x3, it.y3);
                    ctx.closePath(); ctx.fillStyle = it.fill; ctx.fill();
                } else if (it.type === 1) {
                    if (it.prism > 0.05) {
                        const dx = it.prism;
                        ctx.lineWidth = it.lw * 0.85;
                        ctx.beginPath(); ctx.moveTo(it.x1 - dx, it.y1); ctx.lineTo(it.x2 - dx, it.y2);
                        ctx.strokeStyle = "rgba(5,217,232,0.42)"; ctx.stroke();
                        ctx.beginPath(); ctx.moveTo(it.x1 + dx, it.y1); ctx.lineTo(it.x2 + dx, it.y2);
                        ctx.strokeStyle = "rgba(255,42,109,0.42)"; ctx.stroke();
                    }
                    ctx.beginPath(); ctx.moveTo(it.x1, it.y1); ctx.lineTo(it.x2, it.y2);
                    ctx.lineWidth = it.lw; ctx.strokeStyle = it.stroke; ctx.stroke();
                } else {
                    if (it.halo !== "") {
                        ctx.beginPath(); ctx.arc(it.x1, it.y1, it.rad * 2.4, 0, Math.PI * 2);
                        ctx.fillStyle = it.halo; ctx.fill();
                    }
                    ctx.beginPath(); ctx.arc(it.x1, it.y1, it.rad, 0, Math.PI * 2);
                    ctx.fillStyle = it.fill; ctx.fill();
                }
            }
        }
    }
}
