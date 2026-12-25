pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes

Item {
    id: engine
    required property var pages
    required property bool motion
    required property bool opened
    required property color chipBg
    required property color ink
    required property color accent
    property int turnDuration: 420
    property int currentPage: 0
    property int destination: 0
    property int targetPage: 0
    property int direction: 1
    property bool cascade: false
    property bool preparing: false
    property bool isFlipping: false
    property bool dragging: false
    property bool commit: true
    property real progress: 0
    property var _visitedPages: ({ 0: true })

    readonly property real focalLength: 1400
    readonly property real overlap: 1.5
    readonly property int segments: motion ? 20 : 0
    readonly property int sheetIndex: direction > 0 ? currentPage : targetPage
    readonly property int baseIndex: direction > 0 ? targetPage : currentPage
    readonly property real phase: direction > 0 ? progress : 1 - progress
    readonly property real lift: Math.sin(Math.PI * phase)
    readonly property bool busy: preparing || isFlipping

    readonly property matrix4x4 identityMat: Qt.matrix4x4(1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1)
    readonly property var foldDirs: [-1, 1]
    readonly property color cInk06: Qt.alpha(ink, 0.06)
    readonly property color cInk10: Qt.alpha(ink, 0.10)
    readonly property color cInk12: Qt.alpha(ink, 0.12)
    readonly property color cInk18: Qt.alpha(ink, 0.18)
    readonly property color cInk22: Qt.alpha(ink, 0.22)
    readonly property color cInk30: Qt.alpha(ink, 0.30)
    readonly property color cWhite16: Qt.alpha("white", 0.16)
    readonly property color cWhite40: Qt.alpha("white", 0.40)
    readonly property color cAccent42: Qt.alpha(accent, 0.42)
    readonly property color cChipLight: Qt.lighter(chipBg, 1.22)
    readonly property color cChipDark: Qt.darker(chipBg, 1.24)

    signal landed(int page)
    signal recoil
    signal focusRequested
    clip: true

    function markVisited(idx: int): void {
        if (!_visitedPages[idx]) {
            const nextMap = Object.assign({}, _visitedPages);
            nextMap[idx] = true;
            _visitedPages = nextMap;
        }
    }

    function clamp(page: real): int {
        return Math.max(0, Math.min(3, Math.round(page)));
    }
    function resetFlipState(): void {
        turn.stop();
        swipe.ownsTurn = false;
        inertia.clear();
        capture.stop();
        next.stop();
        preparing = false;
        isFlipping = false;
        dragging = false;
        progress = 0;
        cascade = false;
        destination = currentPage;
        targetPage = currentPage;
    }

    onOpenedChanged: if (!opened) resetFlipState()
    onMotionChanged: if (!motion && busy) {
        const goal = destination;
        resetFlipState();
        goToPage(goal);
    }

    Component.onDestruction: {
        next.stop();
        capture.stop();
        debounce.stop();
        turn.stop();
    }

    function stepPage(delta: real): void {
        if (!delta || !opened) return;
        const origin = busy || next.running ? destination : currentPage;
        goToPage(origin + Math.sign(delta));
    }
    function goToPage(page: real): void {
        if (!opened) return;
        destination = clamp(page);
        cascade = Math.abs(destination - currentPage) > 1;
        if (!busy) advance();
    }
    function advance(): void {
        next.stop();
        if (!opened || busy || currentPage === destination) return;
        if (!dragging) inertia.clear();
        direction = Math.sign(destination - currentPage);
        targetPage = currentPage + direction;
        markVisited(targetPage);
        commit = true;
        progress = 0;
        if (!motion) {
            finish();
            return;
        }
        preparing = true;
        capture.restart();
    }
    function finish(): void {
        if (commit) {
            currentPage = targetPage;
            markVisited(currentPage);
        } else {
            recoil();
        }
        isFlipping = false;
        preparing = false;
        dragging = false;
        progress = 0;
        landed(currentPage);
        if (currentPage !== destination) next.restart();
        else cascade = false;
    }
    function settle(accept: bool): void {
        commit = accept;
        if (!accept) destination = currentPage;
        turn.to = accept ? 1 : 0;
        turn.duration = inertia.duration(turn.to - progress);
        turn.easing.type = accept ? Easing.InOutCubic : Easing.OutBack;
        turn.easing.overshoot = 0.65;
        turn.restart();
    }

    Timer {
        id: next
        interval: 16
        onTriggered: engine.advance()
    }
    Timer {
        id: capture
        interval: 32
        onTriggered: {
            engine.preparing = false;
            engine.isFlipping = true;
            if (!engine.dragging) engine.settle(engine.commit);
        }
    }
    NumberAnimation {
        id: turn
        target: engine
        property: "progress"
        onFinished: engine.finish()
    }

    // Integrate the local tangent along the sheet (hoisted invF/center/span + fast pow10)
    readonly property var mesh: {
        const segs = segments;
        if (!isFlipping || segs <= 0) return [];
        const result = new Array(segs);
        const span = width / segs;
        const center = height * 0.5;
        const invF = 1.0 / focalLength;
        const negCenterInvF = -center * invF;
        let x = 0, z = 0;
        const p = Math.min(1, Math.max(0, phase));
        const wave = Math.sin(p * Math.PI);
        const depthScale = Math.min(1, 0.64 * focalLength / Math.max(1, width));
        const invSegs = 1.0 / segs;
        for (let i = 0; i < segs; i++) {
            const u = (i + 0.5) * invSegs;
            const angle = Math.PI * p + wave * (1.24 * (u - 0.5) + 0.12 * Math.sin(Math.PI * (u - p)));
            const c = Math.cos(angle);
            const rawSin = Math.sin(angle);
            const s = rawSin * depthScale;
            const s2 = rawSin * rawSin;
            const s4 = s2 * s2;
            const w = 1 - z * invF;
            const nextX = x + span * c;
            const nextZ = z + span * s;
            result[i] = {
                m: Qt.matrix4x4(c, 0, 0, x, negCenterInvF * s, 1, 0, negCenterInvF * z, 0, 0, 1, 0, -s * invF, 0, 0, w),
                back: c < 0,
                light: s4 * s4 * s2,
                nextX: nextX,
                nextZ: nextZ,
                depth: z
            };
            x = nextX;
            z = nextZ;
        }
        return result;
    }

    // Ленивая инстанциация страниц (грузим текущую, целевую и уже посещённые)
    Item {
        id: livePageContainer
        anchors.fill: parent
        Repeater {
            id: leaves
            model: engine.pages
            delegate: Item {
                id: leaf
                required property int index
                required property var modelData
                anchors.fill: parent
                visible: index === engine.currentPage || (engine.busy && index === engine.targetPage)
                z: index === engine.currentPage ? 1 : 0
                enabled: !engine.busy && index === engine.currentPage
                Loader {
                    anchors.fill: parent
                    active: leaf.index === engine.currentPage
                            || (engine.busy && leaf.index === engine.targetPage)
                            || Boolean(engine._visitedPages[leaf.index])
                    sourceComponent: leaf.modelData
                }
            }
        }
    }

    ShaderEffectSource {
        id: base
        anchors.fill: parent
        visible: engine.isFlipping
        sourceItem: engine.isFlipping ? leaves.itemAt(engine.baseIndex) : null
        hideSource: true
        live: false
        onSourceItemChanged: if (sourceItem) scheduleUpdate()
    }

    readonly property real silhouette: {
        if (!isFlipping) return 0;
        const m = mesh;
        const invF = 1.0 / focalLength;
        let farthest = 0;
        for (let i = 0; i < m.length; i++) {
            const v = m[i];
            const denom = Math.max(0.3, 1 - v.nextZ * invF);
            farthest = Math.max(farthest, v.nextX / denom);
        }
        return Math.min(width, farthest);
    }
    readonly property real shadowSpread: Math.min(width * 0.18, Math.max(12, 120 * lift))
    readonly property real shadowOpacity: Math.max(0, Math.min(0.28, lift * 0.26))
    readonly property real edgePosition: Math.min(width, silhouette + shadowSpread * 0.25)

    // Ленивая тень перелистывания (0 узлов в покое)
    Loader {
        anchors.fill: parent
        active: engine.isFlipping
        sourceComponent: Component {
            Item {
                opacity: engine.shadowOpacity
                Rectangle {
                    x: 0
                    width: Math.max(0, engine.edgePosition - engine.shadowSpread)
                    height: parent.height
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0; color: "#b3000000" }
                        GradientStop { position: 0.55; color: "#73000000" }
                        GradientStop { position: 1; color: "#d9000000" }
                    }
                }
                Rectangle {
                    x: Math.max(0, engine.edgePosition - engine.shadowSpread)
                    width: engine.shadowSpread * 1.8
                    height: parent.height
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0; color: "#d9000000" }
                        GradientStop { position: 0.28; color: "#b8000000" }
                        GradientStop { position: 0.63; color: "#3d000000" }
                        GradientStop { position: 1; color: "#00000000" }
                    }
                }
            }
        }
    }

    // Обратная сторона листа (один GPU-кэшированный Canvas вместо ~60 Repeater-линий)
    Item {
        id: archive
        anchors.fill: parent
        visible: false
        Rectangle {
            anchors.fill: parent
            color: engine.chipBg
        }
        Loader {
            anchors.fill: parent
            active: engine.isFlipping || engine.preparing
            sourceComponent: Component {
                Canvas {
                    id: archiveGridCanvas
                    renderStrategy: Canvas.Cooperative
                    layer.enabled: true
                    onPaint: {
                        if (width <= 0 || height <= 0) return;
                        const ctx = getContext("2d");
                        ctx.reset();
                        ctx.strokeStyle = engine.cInk06;
                        ctx.lineWidth = 1;
                        ctx.beginPath();
                        for (let gx = 0; gx < width; gx += 32) {
                            ctx.moveTo(gx, 0);
                            ctx.lineTo(gx, height);
                        }
                        for (let gy = 0; gy < height; gy += 32) {
                            ctx.moveTo(0, gy);
                            ctx.lineTo(width, gy);
                        }
                        ctx.stroke();
                    }
                    Connections {
                        target: engine
                        function onInkChanged(): void { archiveGridCanvas.requestPaint(); }
                    }
                }
            }
        }
        Item {
            id: imprint
            anchors.fill: parent
            transform: Scale {
                origin.x: imprint.width * 0.5
                xScale: -1
            }
            Rectangle {
                anchors.fill: parent
                anchors.margins: 20
                color: "transparent"
                border.color: engine.cInk10
                radius: 4
            }
            Text {
                anchors.centerIn: parent
                text: "DEVX  //  ARCHIVE"
                textFormat: Text.PlainText
                font.pixelSize: Math.max(14, Math.round(archive.width / 16))
                font.bold: true
                font.letterSpacing: 3
                color: engine.cInk12
                rotation: -15
            }
            Text {
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.margins: 32
                text: "VOL. 01    /    DEVX SYSTEM"
                textFormat: Text.PlainText
                font.pixelSize: 12
                font.letterSpacing: 2
                color: engine.cInk30
            }
            Text {
                anchors.bottom: parent.bottom
                anchors.right: parent.right
                anchors.margins: 32
                text: "ISSUE 01     •     FOLIO 0" + (engine.sheetIndex + 1)
                textFormat: Text.PlainText
                font.pixelSize: 12
                font.letterSpacing: 2
                color: engine.cInk30
            }
            Repeater {
                model: engine.isFlipping ? 4 : 0
                delegate: Item {
                    required property int index
                    x: index % 2 === 0 ? 20 : imprint.width - 20
                    y: index < 2 ? 20 : imprint.height - 20
                    Rectangle { anchors.centerIn: parent; width: 12; height: 1; color: engine.cInk22 }
                    Rectangle { anchors.centerIn: parent; width: 1; height: 12; color: engine.cInk22 }
                }
            }
        }
    }

    Item {
        id: leftPageStack
        anchors.fill: parent
        Repeater {
            model: engine.isFlipping ? Math.max(0, engine.segments) : 0
            delegate: Item {
                id: strip
                required property int index
                readonly property real span: engine.segments > 0 ? engine.width / engine.segments : 0
                readonly property var node: engine.mesh[index] || null
                width: span + engine.overlap
                height: engine.height
                z: node ? node.depth : 0
                transform: Matrix4x4 {
                    matrix: strip.node ? strip.node.m : engine.identityMat
                }
                ShaderEffectSource {
                    anchors.fill: parent
                    visible: strip.node ? strip.node.back : false
                    sourceItem: archive
                    sourceRect: Qt.rect(strip.index * strip.span, 0, width, height)
                    live: false
                }
                ShaderEffectSource {
                    anchors.fill: parent
                    sourceItem: leaves.itemAt(engine.sheetIndex)
                    hideSource: true
                    live: false
                    smooth: true
                    sourceRect: Qt.rect(strip.index * strip.span, 0, width, height)
                    opacity: strip.node && strip.node.back ? 0.05 : 1
                }
                Rectangle {
                    anchors.fill: parent
                    color: "white"
                    opacity: strip.node ? strip.node.light * 0.28 : 0
                }
                Rectangle {
                    anchors.fill: parent
                    color: engine.ink
                    opacity: engine.segments > 0 ? engine.lift * (1 - strip.index / engine.segments) * 0.15 : 0
                }
                Rectangle {
                    visible: strip.index === engine.segments - 1
                    anchors.right: parent.right
                    width: 2
                    height: parent.height
                    color: "#ccffffff"
                }
            }
        }
    }

    Rectangle {
        visible: engine.isFlipping
        width: 32
        height: parent.height
        opacity: engine.lift * 0.25
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: engine.ink }
            GradientStop { position: 1; color: "transparent" }
        }
    }

    WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: (event) => {
            if (!debounce.running && event.angleDelta.y) {
                engine.stepPage(event.angleDelta.y < 0 ? 1 : -1);
                debounce.start();
            }
        }
    }
    Timer {
        id: debounce
        interval: 260
    }

    QtObject {
        id: inertia
        readonly property int sampleWindow: 110
        readonly property int maximumAge: 95
        readonly property int minimumInterval: 6
        readonly property real flickThreshold: 480
        readonly property real minimumFlick: 0.15
        readonly property real midpoint: 0.5
        property var samples: []
        property real distance: 0
        property real speed: 0
        property int sign: 1
        property real span: 1
        property real anchor: 0
        property double lastMove: 0

        function clear(): void {
            samples = [];
            speed = 0;
            distance = 0;
            lastMove = 0;
        }
        function begin(origin: real, position: real): void {
            clear();
            anchor = origin;
            sign = position < origin ? 1 : -1;
            span = Math.max(1, engine.width);
            record(position);
        }
        function record(position: real): void {
            const now = Date.now();
            const offset = (anchor - position) * sign;
            distance = Math.max(0, Math.min(1, offset / span));
            if (samples.length && now < lastMove) samples = [];
            lastMove = now;
            while (samples.length && (now - samples[0].time > sampleWindow || samples.length >= 16))
                samples.shift();
            const tail = samples[samples.length - 1];
            if (tail && tail.time === now) tail.offset = offset;
            else samples.push({ time: now, offset: offset });
            speed = velocity();
        }
        function velocity(): real {
            const count = samples.length;
            if (count < 2) return 0;
            const t0 = samples[0].time;
            if (lastMove - t0 < minimumInterval) return 0;
            let sumT = 0, sumX = 0, sumTT = 0, sumTX = 0;
            for (let i = 0; i < count; i++) {
                const t = samples[i].time - t0;
                const x = samples[i].offset;
                sumT += t;
                sumX += x;
                sumTX += t * x;
                sumTT += t * t;
            }
            const denom = count * sumTT - sumT * sumT;
            if (denom <= 0) return 0;
            return 1000 * (count * sumTX - sumT * sumX) / denom;
        }
        function releaseSpeed(): real {
            const age = Date.now() - lastMove;
            if (age < 0 || age > maximumAge) return 0;
            return speed * Math.exp(-age * 0.01);
        }
        function shouldCommit(): bool {
            if (distance >= midpoint) return true;
            if (distance < minimumFlick) return false;
            return releaseSpeed() > flickThreshold;
        }
        function duration(remaining: real): int {
            const base = engine.cascade ? 190 : engine.turnDuration;
            const travel = Math.abs(remaining);
            const vel = releaseSpeed() * Math.sign(remaining);
            if (vel <= 0) return Math.round(Math.max(85, base * travel));
            const estimate = travel * span * 1000 / vel;
            return Math.round(Math.max(85, Math.min(base * travel, estimate)));
        }
    }

    function beginGesture(origin: real, position: real): bool {
        if (!opened || busy || next.running) return false;
        inertia.begin(origin, position);
        if (clamp(currentPage + inertia.sign) === currentPage) return false;
        if (motion) {
            dragging = true;
            goToPage(currentPage + inertia.sign);
            progress = inertia.distance;
        }
        return true;
    }
    function moveGesture(position: real): void {
        inertia.record(position);
        if (dragging) progress = inertia.distance;
    }
    function releaseGesture(cancelled: bool): void {
        const accept = !cancelled && inertia.shouldCommit();
        if (!motion) {
            if (accept) stepPage(inertia.sign);
        } else if (dragging) {
            dragging = false;
            commit = accept;
            if (!accept) destination = currentPage;
            if (isFlipping) settle(accept);
        }
        focusRequested();
    }

    DragHandler {
        id: swipe
        target: null
        enabled: engine.opened
        yAxis.enabled: false
        dragThreshold: 12
        property bool ownsTurn: false
        onActiveChanged: {
            if (active) {
                ownsTurn = engine.beginGesture(centroid.pressPosition.x, centroid.position.x);
            } else if (ownsTurn) {
                ownsTurn = false;
                engine.releaseGesture(false);
            }
        }
        onCanceled: {
            if (ownsTurn) {
                ownsTurn = false;
                engine.releaseGesture(true);
            }
        }
        onActiveTranslationChanged: {
            if (active && ownsTurn) engine.moveGesture(centroid.position.x);
        }
    }

    Item {
        id: bindingEdges
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: Math.min(12, engine.width * 0.015)
        readonly property real count: engine.currentPage + (engine.isFlipping ? engine.progress * engine.direction : 0)
        Repeater {
            model: 3
            delegate: Item {
                id: edgeLayer
                required property int index
                width: bindingEdges.width / 3
                height: bindingEdges.height - 6 * index
                x: width * index
                y: index * 3
                opacity: Math.max(0, Math.min(1, bindingEdges.count - index))
                visible: opacity > 0.001
                Rectangle { anchors.fill: parent; color: engine.chipBg }
                Rectangle { anchors.right: parent.right; height: parent.height; width: 1; color: engine.cInk12 }
                Rectangle { anchors.left: parent.left; height: parent.height; width: 0.75; color: engine.cWhite16 }
            }
        }
    }

    HoverHandler {
        id: proximity
        enabled: engine.opened && !engine.busy
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad | PointerDevice.Stylus
    }

    Repeater {
        model: engine.foldDirs
        delegate: Item {
            id: fold
            required property int modelData
            readonly property int step: modelData
            readonly property bool isRight: step > 0
            readonly property real dx: isRight ? engine.width - proximity.point.position.x : proximity.point.position.x
            readonly property real dy: engine.height - proximity.point.position.y
            readonly property real distance: Math.hypot(dx, dy)
            readonly property bool available: engine.clamp(engine.currentPage + step) !== engine.currentPage
            readonly property real proximityFactor: proximity.hovered ? Math.max(0, 1 - distance / 112) : 0
            readonly property real amount: engine.motion ? Math.sqrt(proximityFactor) : (proximityFactor > 0.6 ? 1 : 0)
            property real rise: amount
            readonly property real extent: Math.max(9, 12 + rise * 32)
            readonly property real edge: width
            readonly property real foldBottom: height
            readonly property real inset: rise * 3
            readonly property real tipX: edge - extent * 0.78
            readonly property real tipY: foldBottom - extent * 0.82
            readonly property color shadowColor: Qt.alpha(engine.ink, 0.07 + Math.max(0, rise) * 0.16)
            visible: available && engine.opened && !engine.busy
            width: 56
            height: 56
            x: isRight ? engine.width - width : 0
            y: engine.height - height

            Behavior on rise {
                enabled: engine.motion
                SpringAnimation { spring: 4.2; damping: 0.33; epsilon: 0.003 }
            }

            // Ленивый Shape уголка (активен только когда уголок доступен и видим)
            Loader {
                anchors.fill: parent
                active: fold.visible
                sourceComponent: Component {
                    Item {
                        transform: Scale {
                            origin.x: fold.width * 0.5
                            xScale: fold.isRight ? 1 : -1
                        }
                        Shape {
                            anchors.fill: parent
                            ShapePath {
                                strokeWidth: -1
                                fillColor: fold.shadowColor
                                startX: fold.edge - fold.extent
                                startY: fold.foldBottom
                                PathQuad { controlX: fold.tipX - 8; controlY: fold.tipY - 7; x: fold.edge; y: fold.foldBottom - fold.extent }
                                PathLine { x: fold.edge; y: fold.foldBottom }
                                PathLine { x: fold.edge - fold.extent; y: fold.foldBottom }
                            }
                            ShapePath {
                                strokeColor: engine.cInk18
                                strokeWidth: 0.8
                                startX: fold.edge - fold.extent
                                startY: fold.foldBottom
                                fillGradient: LinearGradient {
                                    x1: fold.tipX; y1: fold.tipY; x2: fold.edge; y2: fold.foldBottom
                                    GradientStop { position: 0; color: engine.cChipLight }
                                    GradientStop { position: 0.43; color: engine.chipBg }
                                    GradientStop { position: 1; color: engine.cChipDark }
                                }
                                PathQuad { controlX: fold.edge - fold.extent + fold.inset; controlY: fold.foldBottom - fold.extent * 0.4; x: fold.tipX; y: fold.tipY }
                                PathQuad { controlX: fold.edge - fold.extent * 0.45; controlY: fold.foldBottom - fold.extent + fold.inset; x: fold.edge; y: fold.foldBottom - fold.extent }
                                PathQuad { controlX: fold.edge - fold.extent * 0.4; controlY: fold.foldBottom - fold.extent * 0.38; x: fold.edge - fold.extent; y: fold.foldBottom }
                            }
                            ShapePath {
                                strokeWidth: 1
                                strokeColor: engine.cWhite40
                                fillColor: "transparent"
                                startX: fold.edge - fold.extent + 2
                                startY: fold.foldBottom - 2
                                PathQuad { controlX: fold.edge - fold.extent * 0.4; controlY: fold.foldBottom - fold.extent * 0.38 - 1; x: fold.edge - 2; y: fold.foldBottom - fold.extent + 2 }
                            }
                        }
                    }
                }
            }

            Rectangle {
                visible: opacity > 0.01
                opacity: Math.min(1, Math.max(0, fold.rise * 2 - 0.5))
                x: fold.isRight ? -width + 14 : fold.width - 14
                y: fold.height - height - 6
                height: 22
                width: cue.implicitWidth + 16
                radius: 5
                color: engine.chipBg
                border.color: engine.cAccent42
                Text {
                    id: cue
                    anchors.centerIn: parent
                    text: fold.isRight ? "NEXT → 0" + (engine.currentPage + 2) : "← PREV 0" + engine.currentPage
                    textFormat: Text.PlainText
                    font.pixelSize: 10
                    font.bold: true
                    color: engine.ink
                }
            }

            Item {
                anchors.bottom: parent.bottom
                x: fold.isRight ? fold.width - width : 0
                width: Math.max(15, fold.extent * 0.75)
                height: width
                TapHandler {
                    onTapped: {
                        engine.focusRequested();
                        engine.stepPage(fold.step);
                    }
                }
            }
        }
    }
}
