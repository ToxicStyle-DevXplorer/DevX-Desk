pragma ComponentBehavior: Bound
import QtQuick

// Единый декоративный слой в стиле "TikTok Edit × Manga" для всех окон DevX-Desk.
// Встраивается внутрь корневого Rectangle окна.
// 0% CPU в покое: все анимации одноразовые, автоматически отключаются в perfMode.
Item {
    id: chrome
    anchors.fill: parent

    property color accent: "#cba6f7"
    property color editPink: "#ff2a6d"
    property color editCyan: "#05d9e8"
    property real radius: 24
    property bool isDark: true
    property bool perfMode: false
    property bool fxEnabled: true
    property real durMul: 1.0
    property string tagText: ""
    property bool showHalftone: true
    property bool showBrackets: true
    property bool showBeams: true
    property bool showAmbient: true

    property real chromaSplit: 0.0
    property real impactGlow: 0.0
    property real sweepProg: -1.0

    // Cached FX colors (0 Qt.alpha/Qt.rgba allocations during animations)
    readonly property color cAmbientAccent: Qt.alpha(accent, isDark ? 0.07 : 0.04)
    readonly property color cAmbientCyan: Qt.alpha(editCyan, isDark ? 0.04 : 0.02)
    readonly property color cAmbientPink: Qt.alpha(editPink, isDark ? 0.06 : 0.03)
    readonly property color cSweepCyan: Qt.alpha(editCyan, 0.34)
    readonly property color cSweepPink: Qt.alpha(editPink, 0.34)
    readonly property color cSweepWhite: Qt.rgba(1, 1, 1, 0.55)

    // Precomputed 9 visible halftone dots (replaces 18-item Grid with 9 zero-size dots)
    readonly property var halftoneDots: [
        { "x": 32, "y": 0,  "sz": 1.50, "acc": true  },
        { "x": 40, "y": 0,  "sz": 1.85, "acc": false },
        { "x": 24, "y": 8,  "sz": 1.50, "acc": false },
        { "x": 32, "y": 8,  "sz": 1.85, "acc": true  },
        { "x": 40, "y": 8,  "sz": 2.20, "acc": false },
        { "x": 16, "y": 16, "sz": 1.50, "acc": true  },
        { "x": 24, "y": 16, "sz": 1.85, "acc": false },
        { "x": 32, "y": 16, "sz": 2.20, "acc": true  },
        { "x": 40, "y": 16, "sz": 2.55, "acc": false }
    ]

    function _d(ms: int): int {
        return Math.max(1, Math.round(ms * Math.max(0.25, durMul)));
    }

    function _resetFx(): void {
        chromaAnim.stop();
        glowAnim.stop();
        sweepAnim.stop();
        chromaSplit = 0.0;
        impactGlow = 0.0;
        sweepProg = -1.0;
    }

    function triggerImpact(): void {
        if (perfMode || !fxEnabled) return;
        chromaAnim.restart();
        glowAnim.restart();
        sweepAnim.restart();
    }

    function triggerChromaOnly(): void {
        if (perfMode || !fxEnabled) return;
        chromaAnim.restart();
    }

    onPerfModeChanged: if (perfMode) _resetFx()
    onVisibleChanged: if (!visible) _resetFx()
    Component.onDestruction: _resetFx()

    SequentialAnimation {
        id: chromaAnim
        NumberAnimation { target: chrome; property: "chromaSplit"; from: 0.0; to: 1.0; duration: 48; easing.type: Easing.OutQuad }
        NumberAnimation { target: chrome; property: "chromaSplit"; to: 0.0; duration: chrome._d(185); easing.type: Easing.OutExpo }
    }

    SequentialAnimation {
        id: glowAnim
        NumberAnimation { target: chrome; property: "impactGlow"; from: 0.0; to: 1.0; duration: 60; easing.type: Easing.OutQuad }
        NumberAnimation { target: chrome; property: "impactGlow"; to: 0.0; duration: chrome._d(340); easing.type: Easing.OutCubic }
    }

    NumberAnimation {
        id: sweepAnim
        target: chrome
        property: "sweepProg"
        from: 0.0
        to: 1.0
        duration: chrome._d(340)
        easing.type: Easing.OutExpo
        onStopped: chrome.sweepProg = -1.0
    }

    // 1. Двухтоновый Edit Ambient Bloom (подложка)
    Rectangle {
        visible: chrome.showAmbient && !chrome.perfMode
        anchors.fill: parent
        radius: chrome.radius
        z: 0
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0;  color: chrome.cAmbientAccent }
            GradientStop { position: 0.48; color: "transparent" }
            GradientStop { position: 0.84; color: chrome.cAmbientCyan }
            GradientStop { position: 1.0;  color: chrome.cAmbientPink }
        }
    }

    // 2. Ленивый манга-полутоновый (Halftone Screentone) уголок — ровно 9 точек (0 узлов в perfMode)
    Loader {
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.rightMargin: 12
        anchors.bottomMargin: 10
        width: 44
        height: 20
        z: 1
        active: chrome.showHalftone && !chrome.perfMode
        sourceComponent: Item {
            anchors.fill: parent
            opacity: chrome.isDark ? (0.14 + chrome.impactGlow * 0.22) : (0.10 + chrome.impactGlow * 0.15)
            Repeater {
                model: chrome.halftoneDots
                delegate: Rectangle {
                    required property var modelData
                    x: modelData.x
                    y: modelData.y
                    width: modelData.sz
                    height: modelData.sz
                    radius: modelData.sz * 0.5
                    color: modelData.acc ? chrome.accent : chrome.editCyan
                    opacity: 0.9
                }
            }
        }
    }

    // 3. Верхний и нижний RGB-edit световые лучи
    Rectangle {
        visible: chrome.showBeams
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: 2
        z: 80
        opacity: 0.72 + chrome.impactGlow * 0.28
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0;  color: "transparent" }
            GradientStop { position: 0.18; color: chrome.editPink }
            GradientStop { position: 0.50; color: chrome.accent }
            GradientStop { position: 0.82; color: chrome.editCyan }
            GradientStop { position: 1.0;  color: "transparent" }
        }
    }

    Rectangle {
        visible: chrome.showBeams
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        height: 1.5
        z: 80
        opacity: 0.45 + chrome.impactGlow * 0.42
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0;  color: "transparent" }
            GradientStop { position: 0.30; color: chrome.accent }
            GradientStop { position: 0.70; color: "#ffffff" }
            GradientStop { position: 1.0;  color: "transparent" }
        }
    }

    // 4. Призматический внутренний контур (статичный цвет + GPU opacity) + RGB Chromatic Split (GPU Translate)
    Rectangle {
        anchors.fill: parent
        anchors.margins: 1
        radius: Math.max(0, chrome.radius - 1)
        color: "transparent"
        border.width: 1
        border.color: chrome.accent
        opacity: 0.22 + chrome.impactGlow * 0.42
        z: 81
    }

    Rectangle {
        visible: !chrome.perfMode && chrome.chromaSplit > 0.02
        x: 0; y: 0
        width: chrome.width
        height: chrome.height
        radius: chrome.radius
        color: "transparent"
        border.width: 2
        border.color: chrome.editPink
        opacity: chrome.chromaSplit * 0.78
        z: 85
        transform: Translate {
            x: -chrome.chromaSplit * 4.0
            y: -chrome.chromaSplit
        }
    }

    Rectangle {
        visible: !chrome.perfMode && chrome.chromaSplit > 0.02
        x: 0; y: 0
        width: chrome.width
        height: chrome.height
        radius: chrome.radius
        color: "transparent"
        border.width: 2
        border.color: chrome.editCyan
        opacity: chrome.chromaSplit * 0.78
        z: 85
        transform: Translate {
            x: chrome.chromaSplit * 4.0
            y: chrome.chromaSplit
        }
    }

    // 5. Ленивые монтажные угловые видоискатели (единый opacity на родителе вместо 8 дочерних!)
    Loader {
        anchors.fill: parent
        anchors.margins: 7
        z: 82
        active: chrome.showBrackets && !chrome.perfMode
        sourceComponent: Item {
            anchors.fill: parent
            opacity: 0.38 + chrome.impactGlow * 0.62

            Rectangle { x: 0; y: 0; width: 11; height: 1.5; color: "#ffffff" }
            Rectangle { x: 0; y: 0; width: 1.5; height: 11; color: chrome.accent }

            Rectangle { anchors.right: parent.right; y: 0; width: 11; height: 1.5; color: chrome.editCyan }
            Rectangle { anchors.right: parent.right; y: 0; width: 1.5; height: 11; color: "#ffffff" }

            Rectangle { x: 0; anchors.bottom: parent.bottom; width: 11; height: 1.5; color: chrome.editPink }
            Rectangle { x: 0; anchors.bottom: parent.bottom; width: 1.5; height: 11; color: "#ffffff" }

            Rectangle { anchors.right: parent.right; anchors.bottom: parent.bottom; width: 11; height: 1.5; color: chrome.accent }
            Rectangle { anchors.right: parent.right; anchors.bottom: parent.bottom; width: 1.5; height: 11; color: "#ffffff" }
        }
    }

    // 6. Тонкий манга/эдит штамп модуля в правом нижнем углу
    Text {
        visible: chrome.tagText !== "" && !chrome.perfMode
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.rightMargin: 22
        anchors.bottomMargin: 5
        text: chrome.tagText
        textFormat: Text.PlainText
        font.family: "JetBrainsMono Nerd Font"
        font.pixelSize: 8
        font.bold: true
        font.letterSpacing: 1.4
        color: chrome.isDark ? "#ffffff" : "#111116"
        opacity: 0.24 + chrome.impactGlow * 0.45
        z: 83
    }

    // 7. Диагональный Katana-Edit RGB световой срез (GPU Translate)
    Rectangle {
        visible: !chrome.perfMode && chrome.sweepProg >= 0.0
        x: 0
        y: -80
        width: 72
        height: chrome.height + 160
        rotation: 22
        z: 88
        opacity: (1.0 - chrome.sweepProg) * 0.85
        transform: Translate {
            x: -160 + chrome.sweepProg * (chrome.width + 320)
        }
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0;  color: "transparent" }
            GradientStop { position: 0.34; color: chrome.cSweepCyan }
            GradientStop { position: 0.50; color: chrome.cSweepWhite }
            GradientStop { position: 0.66; color: chrome.cSweepPink }
            GradientStop { position: 1.0;  color: "transparent" }
        }
    }
}
