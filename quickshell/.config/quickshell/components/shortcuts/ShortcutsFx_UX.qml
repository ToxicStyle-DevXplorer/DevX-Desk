// =========================================================================
// [UX] SHORTCUTS DOCK FX — Manga-Edit Launch Animations & Panel Fracture
// Supports 4 launch modes: kinetic_bounce, katana_slash, shatter_pulse, glitch_zoom
// 0% CPU when idle: all animations are one-shot and respect perfMode / reduceMotion / Static filter.
// =========================================================================
import QtQuick
import "../../theme"

Item {
    id: fxLayer
    anchors.fill: parent
    z: 30

    required property var dock
    property color accent: Theme.uiAccent
    property color editCyan: "#05D9E8"
    property color editPink: "#FF2A6D"
    property bool isDark: Theme.uiIsDark
    property real tileRadius: 10

    // Exposed transform outputs bound by ShortcutsItem_UI
    property real launchScaleX: 1.0
    property real launchScaleY: 1.0
    property real launchOffsetX: 0.0
    property real launchOffsetY: 0.0
    property real slashProg: -1.0
    property real shatterProg: -1.0
    property real glitchProg: 0.0
    property real impactFlash: 0.0

    function _d(ms) {
        let mul = Math.max(0.35, Theme.uiDurMul > 0 ? Theme.uiDurMul : 1.0);
        return Math.max(16, Math.round(ms * mul));
    }

    function trigger(mode) {
        if (!dock || dock.dockAnimStatic || Theme.uiPerfMode || Theme.uiReduceMotion || Theme.uiDurMul <= 0.01) {
            return;
        }
        stopAll();
        if (mode === "kinetic_bounce") {
            bounceAnim.restart();
        } else if (mode === "katana_slash") {
            katanaAnim.restart();
        } else if (mode === "shatter_pulse") {
            shatterAnim.restart();
        } else if (mode === "glitch_zoom") {
            glitchAnim.restart();
        }
    }

    function stopAll() {
        bounceAnim.stop();
        katanaAnim.stop();
        shatterAnim.stop();
        glitchAnim.stop();
        launchScaleX = 1.0;
        launchScaleY = 1.0;
        launchOffsetX = 0.0;
        launchOffsetY = 0.0;
        slashProg = -1.0;
        shatterProg = -1.0;
        glitchProg = 0.0;
        impactFlash = 0.0;
    }

    // ---------------------------------------------------------------------
    // 1. KINETIC BOUNCE (Пружинный подскок)
    //    Squash impact frame -> energetic upward jump -> elastic damped landing
    // ---------------------------------------------------------------------
    SequentialAnimation {
        id: bounceAnim
        ParallelAnimation {
            NumberAnimation { target: fxLayer; property: "launchScaleX"; to: 1.18; duration: 48; easing.type: Easing.OutQuad }
            NumberAnimation { target: fxLayer; property: "launchScaleY"; to: 0.78; duration: 48; easing.type: Easing.OutQuad }
            NumberAnimation { target: fxLayer; property: "launchOffsetY"; to: 3; duration: 48; easing.type: Easing.OutQuad }
            NumberAnimation { target: fxLayer; property: "impactFlash"; from: 0.0; to: 0.85; duration: 48; easing.type: Easing.OutQuad }
        }
        ParallelAnimation {
            NumberAnimation { target: fxLayer; property: "launchScaleX"; to: 0.94; duration: fxLayer._d(120); easing.type: Easing.OutExpo }
            NumberAnimation { target: fxLayer; property: "launchScaleY"; to: 1.14; duration: fxLayer._d(120); easing.type: Easing.OutExpo }
            NumberAnimation { target: fxLayer; property: "launchOffsetY"; to: -18; duration: fxLayer._d(135); easing.type: Easing.OutCubic }
            NumberAnimation { target: fxLayer; property: "impactFlash"; to: 0.0; duration: fxLayer._d(180); easing.type: Easing.OutQuad }
        }
        ParallelAnimation {
            NumberAnimation { target: fxLayer; property: "launchScaleX"; to: 1.0; duration: fxLayer._d(240); easing.type: Easing.OutBack; easing.overshoot: 1.5 }
            NumberAnimation { target: fxLayer; property: "launchScaleY"; to: 1.0; duration: fxLayer._d(240); easing.type: Easing.OutBack; easing.overshoot: 1.5 }
            NumberAnimation { target: fxLayer; property: "launchOffsetY"; to: 0; duration: fxLayer._d(280); easing.type: Easing.OutBounce }
        }
    }

    // ---------------------------------------------------------------------
    // 2. KATANA SLASH (Диагональный срез 45° + вспышка + отдача)
    // ---------------------------------------------------------------------
    ParallelAnimation {
        id: katanaAnim
        SequentialAnimation {
            NumberAnimation { target: fxLayer; property: "slashProg"; from: 0.0; to: 1.0; duration: fxLayer._d(210); easing.type: Easing.OutExpo }
            ScriptAction { script: fxLayer.slashProg = -1.0 }
        }
        SequentialAnimation {
            ParallelAnimation {
                NumberAnimation { target: fxLayer; property: "impactFlash"; from: 0.0; to: 1.0; duration: 40; easing.type: Easing.OutQuad }
                NumberAnimation { target: fxLayer; property: "launchOffsetX"; to: 3.5; duration: 45; easing.type: Easing.OutQuad }
                NumberAnimation { target: fxLayer; property: "launchOffsetY"; to: -3.5; duration: 45; easing.type: Easing.OutQuad }
                NumberAnimation { target: fxLayer; property: "launchScaleX"; to: 1.08; duration: 45; easing.type: Easing.OutQuad }
                NumberAnimation { target: fxLayer; property: "launchScaleY"; to: 1.08; duration: 45; easing.type: Easing.OutQuad }
            }
            ParallelAnimation {
                NumberAnimation { target: fxLayer; property: "impactFlash"; to: 0.0; duration: fxLayer._d(210); easing.type: Easing.OutCubic }
                NumberAnimation { target: fxLayer; property: "launchOffsetX"; to: 0.0; duration: fxLayer._d(190); easing.type: Easing.OutBack; easing.overshoot: 1.4 }
                NumberAnimation { target: fxLayer; property: "launchOffsetY"; to: 0.0; duration: fxLayer._d(190); easing.type: Easing.OutBack; easing.overshoot: 1.4 }
                NumberAnimation { target: fxLayer; property: "launchScaleX"; to: 1.0; duration: fxLayer._d(190); easing.type: Easing.OutCubic }
                NumberAnimation { target: fxLayer; property: "launchScaleY"; to: 1.0; duration: fxLayer._d(190); easing.type: Easing.OutCubic }
            }
        }
    }

    // ---------------------------------------------------------------------
    // 3. SHATTER PULSE (SHATTER // KINETIC FRACTURE — импульс-контур + угловые трещины)
    // ---------------------------------------------------------------------
    ParallelAnimation {
        id: shatterAnim
        SequentialAnimation {
            NumberAnimation { target: fxLayer; property: "shatterProg"; from: 0.0; to: 1.0; duration: fxLayer._d(290); easing.type: Easing.OutExpo }
            ScriptAction { script: fxLayer.shatterProg = -1.0 }
        }
        SequentialAnimation {
            ParallelAnimation {
                NumberAnimation { target: fxLayer; property: "launchScaleX"; to: 0.88; duration: 42; easing.type: Easing.OutQuad }
                NumberAnimation { target: fxLayer; property: "launchScaleY"; to: 0.88; duration: 42; easing.type: Easing.OutQuad }
                NumberAnimation { target: fxLayer; property: "impactFlash"; from: 0.0; to: 1.0; duration: 42 }
            }
            ParallelAnimation {
                NumberAnimation { target: fxLayer; property: "launchScaleX"; to: 1.13; duration: fxLayer._d(95); easing.type: Easing.OutExpo }
                NumberAnimation { target: fxLayer; property: "launchScaleY"; to: 1.13; duration: fxLayer._d(95); easing.type: Easing.OutExpo }
                NumberAnimation { target: fxLayer; property: "impactFlash"; to: 0.0; duration: fxLayer._d(230); easing.type: Easing.OutQuad }
            }
            ParallelAnimation {
                NumberAnimation { target: fxLayer; property: "launchScaleX"; to: 1.0; duration: fxLayer._d(160); easing.type: Easing.OutBack; easing.overshoot: 1.2 }
                NumberAnimation { target: fxLayer; property: "launchScaleY"; to: 1.0; duration: fxLayer._d(160); easing.type: Easing.OutBack; easing.overshoot: 1.2 }
            }
        }
    }

    // ---------------------------------------------------------------------
    // 4. GLITCH ZOOM (Рывок со спидлайнами + RGB-глитч)
    // ---------------------------------------------------------------------
    ParallelAnimation {
        id: glitchAnim
        SequentialAnimation {
            NumberAnimation { target: fxLayer; property: "glitchProg"; from: 0.0; to: 1.0; duration: 42; easing.type: Easing.OutQuad }
            NumberAnimation { target: fxLayer; property: "glitchProg"; to: 0.35; duration: 36; easing.type: Easing.Linear }
            NumberAnimation { target: fxLayer; property: "glitchProg"; to: 0.88; duration: 34; easing.type: Easing.Linear }
            NumberAnimation { target: fxLayer; property: "glitchProg"; to: 0.0; duration: fxLayer._d(140); easing.type: Easing.OutExpo }
        }
        SequentialAnimation {
            ParallelAnimation {
                NumberAnimation { target: fxLayer; property: "launchScaleX"; to: 1.24; duration: 54; easing.type: Easing.OutExpo }
                NumberAnimation { target: fxLayer; property: "launchScaleY"; to: 1.24; duration: 54; easing.type: Easing.OutExpo }
                NumberAnimation { target: fxLayer; property: "launchOffsetY"; to: -6; duration: 54; easing.type: Easing.OutExpo }
                NumberAnimation { target: fxLayer; property: "impactFlash"; from: 0.0; to: 0.9; duration: 48 }
            }
            ParallelAnimation {
                NumberAnimation { target: fxLayer; property: "launchScaleX"; to: 1.0; duration: fxLayer._d(185); easing.type: Easing.OutBack; easing.overshoot: 1.1 }
                NumberAnimation { target: fxLayer; property: "launchScaleY"; to: 1.0; duration: fxLayer._d(185); easing.type: Easing.OutBack; easing.overshoot: 1.1 }
                NumberAnimation { target: fxLayer; property: "launchOffsetY"; to: 0; duration: fxLayer._d(185); easing.type: Easing.OutCubic }
                NumberAnimation { target: fxLayer; property: "impactFlash"; to: 0.0; duration: fxLayer._d(170); easing.type: Easing.OutQuad }
            }
        }
    }

    // --- Visual Overlay 1: Accent Impact Flash ---
    Rectangle {
        visible: fxLayer.impactFlash > 0.01
        anchors.fill: parent
        radius: fxLayer.tileRadius
        color: Qt.alpha(fxLayer.accent, fxLayer.impactFlash * 0.34)
        border.width: 1.5
        border.color: Qt.alpha(fxLayer.isDark ? "#FFFFFF" : fxLayer.accent, fxLayer.impactFlash * 0.85)
    }

    // --- Visual Overlay 2: Katana Slash 45° Diagonal Beam ---
    Item {
        visible: fxLayer.slashProg >= 0.0
        anchors.fill: parent
        clip: true

        Rectangle {
            readonly property real travel: parent.width + parent.height
            x: -parent.width * 0.6 + fxLayer.slashProg * (travel * 1.15)
            y: -parent.height * 0.5
            width: 14
            height: parent.height * 2.2
            rotation: 45
            opacity: Math.sin(Math.min(1.0, fxLayer.slashProg) * Math.PI)
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: "transparent" }
                GradientStop { position: 0.28; color: Qt.alpha(fxLayer.accent, 0.72) }
                GradientStop { position: 0.50; color: "#FFFFFF" }
                GradientStop { position: 0.72; color: Qt.alpha(fxLayer.editCyan, 0.72) }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }

        // Sharp hairline cut trace
        Rectangle {
            width: parent.width * 1.45
            height: 2
            anchors.centerIn: parent
            rotation: -45
            color: fxLayer.accent
            opacity: (1.0 - Math.max(0.0, fxLayer.slashProg)) * 0.92
        }
    }

    // --- Visual Overlay 3: Shatter Pulse (Geometric Impulse Ring + 4 Corner Fractures) ---
    Item {
        visible: fxLayer.shatterProg >= 0.0
        anchors.centerIn: parent
        width: parent.width
        height: parent.height
        readonly property real p: Math.max(0.0, fxLayer.shatterProg)
        readonly property real fade: Math.max(0.0, 1.0 - p)

        Rectangle {
            anchors.centerIn: parent
            width: parent.width * (1.0 + parent.p * 0.62)
            height: parent.height * (1.0 + parent.p * 0.62)
            radius: Math.max(2, fxLayer.tileRadius - 3)
            color: "transparent"
            border.width: Math.max(1, 2.5 * parent.fade)
            border.color: fxLayer.accent
            opacity: parent.fade * 0.92
        }

        // 4 angular corner fracture shards flying outward at 45°
        Repeater {
            model: [
                { sx: -1, sy: -1, rot: -45, col: fxLayer.accent },
                { sx:  1, sy: -1, rot:  45, col: fxLayer.editCyan },
                { sx: -1, sy:  1, rot:  45, col: fxLayer.editPink },
                { sx:  1, sy:  1, rot: -45, col: fxLayer.accent }
            ]
            delegate: Rectangle {
                required property var modelData
                readonly property real dist: 6 + fxLayer.shatterProg * 15
                width: 9
                height: 2
                radius: 0.5
                rotation: modelData.rot
                color: modelData.col
                opacity: Math.max(0.0, 1.0 - fxLayer.shatterProg) * 0.95
                x: (modelData.sx < 0 ? 0 : fxLayer.width - width) + modelData.sx * dist
                y: (modelData.sy < 0 ? 0 : fxLayer.height - height) + modelData.sy * dist
            }
        }
    }

    // --- Visual Overlay 4: Glitch Zoom (RGB Chromatic Split + Speedlines) ---
    Item {
        visible: fxLayer.glitchProg > 0.02
        anchors.fill: parent
        readonly property real g: fxLayer.glitchProg

        Rectangle {
            x: -parent.g * 5.5
            y: -parent.g * 1.5
            width: parent.width
            height: parent.height
            radius: fxLayer.tileRadius
            color: "transparent"
            border.width: 2
            border.color: fxLayer.editCyan
            opacity: parent.g * 0.82
        }
        Rectangle {
            x: parent.g * 5.5
            y: parent.g * 1.5
            width: parent.width
            height: parent.height
            radius: fxLayer.tileRadius
            color: "transparent"
            border.width: 2
            border.color: fxLayer.editPink
            opacity: parent.g * 0.82
        }
        // Horizontal manga speedlines
        Repeater {
            model: [0.22, 0.52, 0.78]
            delegate: Rectangle {
                required property real modelData
                required property int index
                width: fxLayer.width * (0.45 + (index % 2) * 0.25)
                height: 1.5
                x: (index % 2 === 0 ? -8 : fxLayer.width - width + 8) + (index % 2 === 0 ? -1 : 1) * fxLayer.glitchProg * 6
                y: fxLayer.height * modelData
                color: index === 1 ? "#FFFFFF" : fxLayer.accent
                opacity: fxLayer.glitchProg * 0.85
            }
        }
    }
}
