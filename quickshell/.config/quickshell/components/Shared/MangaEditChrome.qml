import QtQuick

// Единый декоративный слой в стиле "TikTok Edit × Manga" для всех окон DevX-Desk.
// Встраивается внутрь корневого Rectangle окна (с clip: true).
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

    function _d(ms) {
        return Math.max(1, Math.round(ms * Math.max(0.25, durMul)));
    }

    function triggerImpact() {
        if (perfMode || !fxEnabled) return;
        chromaAnim.restart();
        glowAnim.restart();
        sweepAnim.restart();
    }

    function triggerChromaOnly() {
        if (perfMode || !fxEnabled) return;
        chromaAnim.restart();
    }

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
            GradientStop { position: 0.0;  color: Qt.alpha(chrome.accent, chrome.isDark ? 0.07 : 0.04) }
            GradientStop { position: 0.48; color: "transparent" }
            GradientStop { position: 0.84; color: Qt.alpha(chrome.editCyan, chrome.isDark ? 0.04 : 0.02) }
            GradientStop { position: 1.0;  color: Qt.alpha(chrome.editPink, chrome.isDark ? 0.06 : 0.03) }
        }
    }

    // 2. Манга-полутоновый (Halftone Screentone) уголок — чистый GPU без Canvas
    Grid {
        visible: chrome.showHalftone && !chrome.perfMode
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.rightMargin: 12
        anchors.bottomMargin: 10
        columns: 6
        rowSpacing: 5
        columnSpacing: 5
        opacity: chrome.isDark ? (0.14 + chrome.impactGlow * 0.22) : (0.10 + chrome.impactGlow * 0.15)
        z: 1

        Repeater {
            model: 18
            delegate: Rectangle {
                required property int index
                readonly property int r: Math.floor(index / 6)
                readonly property int c: index % 6
                readonly property bool showDot: (r + c) >= 4
                width: showDot ? (1.5 + (r + c - 4) * 0.35) : 0
                height: width
                radius: width * 0.5
                color: (c % 2 === 0) ? chrome.accent : chrome.editCyan
                opacity: showDot ? 0.9 : 0.0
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

    // 4. Призматический внутренний контур + RGB Chromatic Split на ударе
    Rectangle {
        anchors.fill: parent
        anchors.margins: 1
        radius: Math.max(0, chrome.radius - 1)
        color: "transparent"
        border.width: 1
        border.color: Qt.alpha(chrome.accent, 0.22 + chrome.impactGlow * 0.42)
        z: 81
    }

    Rectangle {
        visible: !chrome.perfMode && chrome.chromaSplit > 0.02
        x: -chrome.chromaSplit * 4.0
        y: -chrome.chromaSplit * 1.0
        width: parent.width
        height: parent.height
        radius: chrome.radius
        color: "transparent"
        border.width: 2
        border.color: chrome.editPink
        opacity: chrome.chromaSplit * 0.78
        z: 85
    }

    Rectangle {
        visible: !chrome.perfMode && chrome.chromaSplit > 0.02
        x: chrome.chromaSplit * 4.0
        y: chrome.chromaSplit * 1.0
        width: parent.width
        height: parent.height
        radius: chrome.radius
        color: "transparent"
        border.width: 2
        border.color: chrome.editCyan
        opacity: chrome.chromaSplit * 0.78
        z: 85
    }

    // 5. Монтажные угловые видоискатели (TikTok Edit Crop-Brackets)
    Item {
        visible: chrome.showBrackets && !chrome.perfMode
        anchors.fill: parent
        anchors.margins: 7
        z: 82
        readonly property real brOp: 0.38 + chrome.impactGlow * 0.62

        Rectangle { x: 0; y: 0; width: 11; height: 1.5; color: "#ffffff"; opacity: parent.brOp }
        Rectangle { x: 0; y: 0; width: 1.5; height: 11; color: chrome.accent; opacity: parent.brOp }

        Rectangle { anchors.right: parent.right; y: 0; width: 11; height: 1.5; color: chrome.editCyan; opacity: parent.brOp }
        Rectangle { anchors.right: parent.right; y: 0; width: 1.5; height: 11; color: "#ffffff"; opacity: parent.brOp }

        Rectangle { x: 0; anchors.bottom: parent.bottom; width: 11; height: 1.5; color: chrome.editPink; opacity: parent.brOp }
        Rectangle { x: 0; anchors.bottom: parent.bottom; width: 1.5; height: 11; color: "#ffffff"; opacity: parent.brOp }

        Rectangle { anchors.right: parent.right; anchors.bottom: parent.bottom; width: 11; height: 1.5; color: chrome.accent; opacity: parent.brOp }
        Rectangle { anchors.right: parent.right; anchors.bottom: parent.bottom; width: 1.5; height: 11; color: "#ffffff"; opacity: parent.brOp }
    }

    // 6. Тонкий манга/эдит штамп модуля в правом нижнем углу
    Text {
        visible: chrome.tagText !== "" && !chrome.perfMode
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.rightMargin: 22
        anchors.bottomMargin: 5
        text: chrome.tagText
        font.family: "JetBrainsMono Nerd Font"
        font.pixelSize: 8
        font.bold: true
        font.letterSpacing: 1.4
        color: chrome.isDark ? "#ffffff" : "#111116"
        opacity: 0.24 + chrome.impactGlow * 0.45
        z: 83
    }

    // 7. Диагональный Katana-Edit RGB световой срез
    Rectangle {
        visible: !chrome.perfMode && chrome.sweepProg >= 0.0
        x: -160 + chrome.sweepProg * (parent.width + 320)
        y: -80
        width: 72
        height: parent.height + 160
        rotation: 22
        z: 88
        opacity: (1.0 - chrome.sweepProg) * 0.85
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0;  color: "transparent" }
            GradientStop { position: 0.34; color: Qt.alpha(chrome.editCyan, 0.34) }
            GradientStop { position: 0.50; color: Qt.rgba(1, 1, 1, 0.55) }
            GradientStop { position: 0.66; color: Qt.alpha(chrome.editPink, 0.34) }
            GradientStop { position: 1.0;  color: "transparent" }
        }
    }
}
