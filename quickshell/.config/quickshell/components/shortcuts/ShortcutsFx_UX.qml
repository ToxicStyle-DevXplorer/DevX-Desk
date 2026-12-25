pragma ComponentBehavior: Bound

// =========================================================================
// [UX] SHORTCUTS DOCK FX — Manga-Edit Launch Animations & Panel Fracture
// Supports 4 launch modes: kinetic_bounce, katana_slash, shatter_pulse, glitch_zoom
// 0% CPU & 0 overlay nodes when idle: all visual layers are lazy Loaders, GPU-transformed.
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

    readonly property color impactFillColor: Qt.alpha(accent, 0.34)
    readonly property color impactBorderColor: Qt.alpha(isDark ? "#FFFFFF" : accent, 0.85)
    readonly property color slashAccent72: Qt.alpha(accent, 0.72)
    readonly property color slashCyan72: Qt.alpha(editCyan, 0.72)

    // Static shard / speedline geometry models (0 allocations per trigger)
    readonly property var shatterShards: [
        { sx: -1, sy: -1, rot: -45, colKind: 0 },
        { sx:  1, sy: -1, rot:  45, colKind: 1 },
        { sx: -1, sy:  1, rot:  45, colKind: 2 },
        { sx:  1, sy:  1, rot: -45, colKind: 0 }
    ]
    readonly property var glitchLines: [0.22, 0.52, 0.78]

    // Exposed transform outputs bound by ShortcutsItem_UI
    property real launchScaleX: 1.0
    property real launchScaleY: 1.0
    property real launchOffsetX: 0.0
    property real launchOffsetY: 0.0
    property real slashProg: -1.0
    property real shatterProg: -1.0
    property real glitchProg: 0.0
    property real impactFlash: 0.0

    function _d(ms: int): int {
        let mul = Math.max(0.35, Theme.uiDurMul > 0 ? Theme.uiDurMul : 1.0);
        return Math.max(16, Math.round(ms * mul));
    }

    function trigger(mode: string): void {
        if (!dock || dock.dockAnimStatic || !dock.animOk || Theme.uiDurMul <= 0.01) {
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

    function stopAll(): void {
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

    Component.onDestruction: stopAll()

    // ---------------------------------------------------------------------
    // 1. KINETIC BOUNCE (Пружинный подскок)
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

    // --- Visual Overlay 1: Accent Impact Flash (lazy Loader + GPU opacity, 0 Qt.alpha per frame) ---
    Loader {
        active: fxLayer.impactFlash > 0.01
        anchors.fill: parent
        sourceComponent: Rectangle {
            anchors.fill: parent
            radius: fxLayer.tileRadius
            color: fxLayer.impactFillColor
            border.width: 1.5
            border.color: fxLayer.impactBorderColor
            opacity: fxLayer.impactFlash
        }
    }

    // --- Visual Overlay 2: Katana Slash 45° Diagonal Beam (lazy Loader + GPU Translate) ---
    Loader {
        active: fxLayer.slashProg >= 0.0
        anchors.fill: parent
        sourceComponent: Item {
            anchors.fill: parent
            clip: true

            Rectangle {
                id: slashBeam
                readonly property real travel: parent.width + parent.height
                x: -parent.width * 0.6
                y: -parent.height * 0.5
                width: 14
                height: parent.height * 2.2
                rotation: 45
                opacity: Math.sin(Math.min(1.0, Math.max(0.0, fxLayer.slashProg)) * Math.PI)
                transform: Translate {
                    x: fxLayer.slashProg * slashBeam.travel * 1.15
                }
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: "transparent" }
                    GradientStop { position: 0.28; color: fxLayer.slashAccent72 }
                    GradientStop { position: 0.50; color: "#FFFFFF" }
                    GradientStop { position: 0.72; color: fxLayer.slashCyan72 }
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
    }

    // --- Visual Overlay 3: Shatter Pulse (lazy Loader + GPU scale & Translate) ---
    Loader {
        active: fxLayer.shatterProg >= 0.0
        anchors.fill: parent
        sourceComponent: Item {
            anchors.fill: parent
            readonly property real p: Math.max(0.0, fxLayer.shatterProg)
            readonly property real fade: Math.max(0.0, 1.0 - p)

            Rectangle {
                anchors.centerIn: parent
                width: parent.width
                height: parent.height
                radius: Math.max(2, fxLayer.tileRadius - 3)
                color: "transparent"
                border.width: 2
                border.color: fxLayer.accent
                scale: 1.0 + parent.p * 0.62
                opacity: parent.fade * 0.92
            }

            // 4 angular corner fracture shards flying outward at 45° via GPU Translate
            Repeater {
                model: fxLayer.shatterShards
                delegate: Rectangle {
                    id: shardRect
                    required property var modelData
                    readonly property real dist: 6 + fxLayer.shatterProg * 15
                    width: 9
                    height: 2
                    radius: 0.5
                    rotation: modelData.rot
                    color: modelData.colKind === 1 ? fxLayer.editCyan : (modelData.colKind === 2 ? fxLayer.editPink : fxLayer.accent)
                    opacity: Math.max(0.0, 1.0 - fxLayer.shatterProg) * 0.95
                    x: modelData.sx < 0 ? 0 : fxLayer.width - width
                    y: modelData.sy < 0 ? 0 : fxLayer.height - height
                    transform: Translate {
                        x: shardRect.modelData.sx * shardRect.dist
                        y: shardRect.modelData.sy * shardRect.dist
                    }
                }
            }
        }
    }

    // --- Visual Overlay 4: Glitch Zoom (lazy Loader + GPU Translate) ---
    Loader {
        active: fxLayer.glitchProg > 0.02
        anchors.fill: parent
        sourceComponent: Item {
            anchors.fill: parent
            readonly property real g: fxLayer.glitchProg

            Rectangle {
                anchors.fill: parent
                radius: fxLayer.tileRadius
                color: "transparent"
                border.width: 2
                border.color: fxLayer.editCyan
                opacity: parent.g * 0.82
                transform: Translate {
                    x: -fxLayer.glitchProg * 5.5
                    y: -fxLayer.glitchProg * 1.5
                }
            }
            Rectangle {
                anchors.fill: parent
                radius: fxLayer.tileRadius
                color: "transparent"
                border.width: 2
                border.color: fxLayer.editPink
                opacity: parent.g * 0.82
                transform: Translate {
                    x: fxLayer.glitchProg * 5.5
                    y: fxLayer.glitchProg * 1.5
                }
            }
            // Horizontal manga speedlines via GPU Translate
            Repeater {
                model: fxLayer.glitchLines
                delegate: Rectangle {
                    id: speedLine
                    required property real modelData
                    required property int index
                    width: fxLayer.width * (0.45 + (index % 2) * 0.25)
                    height: 1.5
                    x: index % 2 === 0 ? -8 : fxLayer.width - width + 8
                    y: fxLayer.height * modelData
                    color: index === 1 ? "#FFFFFF" : fxLayer.accent
                    opacity: fxLayer.glitchProg * 0.85
                    transform: Translate {
                        x: (speedLine.index % 2 === 0 ? -1 : 1) * fxLayer.glitchProg * 6
                    }
                }
            }
        }
    }
}
