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
    readonly property real focalLength: 1400
    readonly property real overlap: 1.5
    readonly property int segments: 24
    readonly property int sheetIndex: direction > 0 ? currentPage : targetPage
    readonly property int baseIndex: direction > 0 ? targetPage : currentPage
    readonly property real phase: direction > 0 ? progress : 1 - progress
    readonly property real lift: Math.sin(Math.PI * phase)
    readonly property bool busy: preparing || isFlipping
    signal landed(int page)
    signal recoil
    signal focusRequested
    clip: true

    function clamp(page) {
        return Math.max(0, Math.min(3, Math.round(page)));
    }
    function resetFlipState() {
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
    onOpenedChanged: if (!opened)
        resetFlipState()
    onMotionChanged: if (!motion && busy) {
        const goal = destination;
        resetFlipState();
        goToPage(goal);
    }
    function stepPage(delta) {
        if (!delta || !opened)
            return;
        const origin = busy || next.running ? destination : currentPage;
        goToPage(origin + Math.sign(delta));
    }
    function goToPage(page) {
        if (!opened)
            return;
        destination = clamp(page);
        cascade = Math.abs(destination - currentPage) > 1;
        if (!busy)
            advance();
    }
    function advance() {
        next.stop();
        if (!opened || busy || currentPage === destination)
            return;
        if (!dragging)
            inertia.clear();
        direction = Math.sign(destination - currentPage);
        targetPage = currentPage + direction;
        commit = true;
        progress = 0;
        if (!motion) {
            finish();
            return;
        }
        preparing = true;
        capture.restart();
    }
    function finish() {
        if (commit)
            currentPage = targetPage;
        else
            recoil();
        isFlipping = false;
        preparing = false;
        dragging = false;
        progress = 0;
        landed(currentPage);
        if (currentPage !== destination)
            next.restart();
        else
            cascade = false;
    }
    function settle(accept) {
        commit = accept;
        if (!accept)
            destination = currentPage;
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
            if (!engine.dragging)
                engine.settle(engine.commit);
        }
    }
    NumberAnimation {
        id: turn
        target: engine
        property: "progress"
        onFinished: engine.finish()
    }

    // Integrate the local tangent along the sheet. Each strip begins at
    // the previous endpoint, including its depth, before perspective division.
    readonly property var mesh: {
        if (!isFlipping)
            return [];
        let result = [];
        const span = width / segments;
        let x = 0, z = 0;
        const p = Math.min(1, Math.max(0, phase));
        const wave = Math.sin(p * Math.PI);
        const depthScale = Math.min(1, 0.64 * focalLength / Math.max(1, width));
        for (let i = 0; i < segments; i++) {
            const u = (i + 0.5) / segments;
            const angle = Math.PI * p + wave * (1.24 * (u - 0.5) + 0.12 * Math.sin(Math.PI * (u - p)));
            const c = Math.cos(angle);
            const s = Math.sin(angle) * depthScale;
            const center = height / 2;
            const f = focalLength;
            const w = 1 - z / f;
            const matrix = Qt.matrix4x4(c, 0, 0, x, -center * s / f, 1, 0, -center * z / f, 0, 0, 1, 0, -s / f, 0, 0, w);
            result.push({
                m: matrix,
                back: c < 0,
                light: Math.pow(Math.sin(angle), 10),
                nextX: x + span * c,
                nextZ: z + span * s,
                depth: z
            });
            x += span * c;
            z += span * s;
        }
        return result;
    }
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
                    sourceComponent: leaf.modelData
                }
            }
        }
    }
    // Cache both faces only while turning. A hidden source continues to
    // supply the scene graph without accepting clicks through the sheet.
    ShaderEffectSource {
        id: base
        anchors.fill: parent
        visible: engine.isFlipping
        sourceItem: engine.isFlipping ? leaves.itemAt(engine.baseIndex) : null
        hideSource: true
        live: false
        onSourceItemChanged: if (sourceItem)
            scheduleUpdate()
    }
    // Determine the silhouette from projected endpoints. The last point
    // alone is insufficient when the free edge curves back over the paper.
    readonly property real silhouette: {
        if (!isFlipping)
            return 0;
        let farthest = 0;
        for (const vertex of mesh) {
            const denominator = Math.max(0.3, 1 - vertex.nextZ / focalLength);
            farthest = Math.max(farthest, vertex.nextX / denominator);
        }
        return Math.min(width, farthest);
    }
    readonly property real shadowSpread: Math.min(width * 0.18, Math.max(12, 120 * lift))
    readonly property real shadowOpacity: Math.max(0, Math.min(0.28, lift * 0.26))
    readonly property real edgePosition: Math.min(width, silhouette + shadowSpread * 0.25)
    Item {
        id: castShadow
        anchors.fill: parent
        visible: engine.isFlipping
        opacity: engine.shadowOpacity
        Rectangle {
            x: 0
            width: Math.max(0, engine.edgePosition - engine.shadowSpread)
            height: parent.height
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop {
                    position: 0
                    color: Qt.alpha("black", 0.7)
                }
                GradientStop {
                    position: 0.55
                    color: Qt.alpha("black", 0.45)
                }
                GradientStop {
                    position: 1
                    color: Qt.alpha("black", 0.85)
                }
            }
        }
        Rectangle {
            x: Math.max(0, engine.edgePosition - engine.shadowSpread)
            width: engine.shadowSpread * 1.8
            height: parent.height
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop {
                    position: 0
                    color: Qt.alpha("black", 0.85)
                }
                GradientStop {
                    position: 0.28
                    color: Qt.alpha("black", 0.72)
                }
                GradientStop {
                    position: 0.63
                    color: Qt.alpha("black", 0.24)
                }
                GradientStop {
                    position: 1
                    color: Qt.alpha("black", 0)
                }
            }
        }
    }
    Item {
        id: archive
        anchors.fill: parent
        visible: false
        Rectangle {
            anchors.fill: parent
            color: engine.chipBg
        }
        Repeater {
            model: engine.isFlipping ? Math.ceil(engine.width / 32) : 0
            Rectangle {
                required property int index
                x: index * 32
                width: 1
                height: archive.height
                color: Qt.alpha(engine.ink, 0.06)
            }
        }
        Repeater {
            model: engine.isFlipping ? Math.ceil(engine.height / 32) : 0
            Rectangle {
                required property int index
                y: index * 32
                height: 1
                width: archive.width
                color: Qt.alpha(engine.ink, 0.06)
            }
        }
        // Printing on the reverse is mirrored before projection so that
        // it becomes readable as the normal turns away from the viewer.
        Item {
            id: imprint
            anchors.fill: parent
            transform: Scale {
                origin.x: imprint.width / 2
                xScale: -1
            }
            Rectangle {
                anchors.fill: parent
                anchors.margins: 20
                color: "transparent"
                border.color: Qt.alpha(engine.ink, 0.1)
                radius: 4
            }
            Text {
                anchors.centerIn: parent
                text: "DEVX  //  ARCHIVE"
                font.pixelSize: Math.max(14, archive.width / 16)
                font.bold: true
                font.letterSpacing: 3
                color: Qt.alpha(engine.ink, 0.12)
                rotation: -15
            }
            Text {
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.margins: 32
                text: "VOL. 01    /    DEVX SYSTEM"
                font.pixelSize: 12
                font.letterSpacing: 2
                color: Qt.alpha(engine.ink, 0.3)
            }
            Text {
                anchors.bottom: parent.bottom
                anchors.right: parent.right
                anchors.margins: 32
                text: "ISSUE 01     •     FOLIO 0" + (engine.sheetIndex + 1)
                font.pixelSize: 12
                font.letterSpacing: 2
                color: Qt.alpha(engine.ink, 0.3)
            }
            Repeater {
                model: engine.isFlipping ? 4 : 0
                delegate: Item {
                    required property int index
                    x: index % 2 === 0 ? 20 : imprint.width - 20
                    y: index < 2 ? 20 : imprint.height - 20
                    Rectangle {
                        anchors.centerIn: parent
                        width: 12
                        height: 1
                        color: Qt.alpha(engine.ink, 0.22)
                    }
                    Rectangle {
                        anchors.centerIn: parent
                        width: 1
                        height: 12
                        color: Qt.alpha(engine.ink, 0.22)
                    }
                }
            }
        }
    }
    Item {
        id: leftPageStack
        anchors.fill: parent
        Repeater {
            model: engine.isFlipping ? engine.segments : 0
            delegate: Item {
                id: strip
                required property int index
                readonly property real span: engine.width / engine.segments
                readonly property var node: engine.mesh[index] || null
                width: span + engine.overlap
                height: engine.height
                z: node ? node.depth : 0
                transform: Matrix4x4 {
                    matrix: strip.node ? strip.node.m : Qt.matrix4x4(1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1)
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
                    opacity: engine.lift * (1 - strip.index / 24) * 0.15
                }
                Rectangle {
                    visible: strip.index === 23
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
            GradientStop {
                position: 0
                color: engine.ink
            }
            GradientStop {
                position: 1
                color: "transparent"
            }
        }
    }
    WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: event => {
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
    // Sample recent motion in logical pixels. A pause before release
    // should cancel momentum even if the last movement was very fast.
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

        function clear() {
            samples = [];
            speed = 0;
            distance = 0;
            lastMove = 0;
        }
        function begin(origin, position) {
            clear();
            anchor = origin;
            sign = position < origin ? 1 : -1;
            span = Math.max(1, engine.width);
            record(position);
        }
        function record(position) {
            const now = Date.now();
            const offset = (anchor - position) * sign;
            distance = Math.max(0, Math.min(1, offset / span));
            if (samples.length && now < lastMove)
                samples = [];
            lastMove = now;
            while (samples.length && now - samples[0].time > sampleWindow)
                samples.shift();
            const tail = samples[samples.length - 1];
            if (tail && tail.time === now)
                tail.offset = offset;
            else
                samples.push({
                    time: now,
                    offset: offset
                });
            speed = velocity();
        }
        // Fit a line through the last few samples to suppress jitter
        // from event coalescing on high refresh rate touchpads.
        function velocity() {
            if (samples.length < 2)
                return 0;
            const t0 = samples[0].time;
            if (lastMove - t0 < minimumInterval)
                return 0;
            let sumT = 0;
            let sumX = 0;
            let sumTT = 0;
            let sumTX = 0;
            const count = samples.length;
            for (let i = 0; i < count; i++) {
                const t = samples[i].time - t0;
                const x = samples[i].offset;
                sumT += t;
                sumX += x;
                sumTX += t * x;
                sumTT += t * t;
            }
            const denom = count * sumTT - sumT * sumT;
            if (denom <= 0)
                return 0;
            return 1000 * (count * sumTX - sumT * sumX) / denom;
        }
        function releaseSpeed() {
            const age = Date.now() - lastMove;
            if (age < 0 || age > maximumAge)
                return 0;
            return speed * Math.exp(-age / 100);
        }
        function shouldCommit() {
            if (distance >= midpoint)
                return true;
            if (distance < minimumFlick)
                return false;
            return releaseSpeed() > flickThreshold;
        }
        function duration(remaining) {
            const base = engine.cascade ? 190 : engine.turnDuration;
            const travel = Math.abs(remaining);
            const velocity = releaseSpeed() * Math.sign(remaining);
            if (velocity <= 0)
                return Math.max(85, base * travel);
            const estimate = travel * span * 1000 / velocity;
            return Math.max(85, Math.min(base * travel, estimate));
        }
    }

    function beginGesture(origin, position) {
        if (!opened || busy || next.running)
            return false;
        inertia.begin(origin, position);
        if (clamp(currentPage + inertia.sign) === currentPage)
            return false;
        if (motion) {
            dragging = true;
            goToPage(currentPage + inertia.sign);
            progress = inertia.distance;
        }
        return true;
    }
    function moveGesture(position) {
        inertia.record(position);
        if (dragging)
            progress = inertia.distance;
    }
    function releaseGesture(cancelled) {
        const accept = !cancelled && inertia.shouldCommit();
        if (!motion) {
            if (accept)
                stepPage(inertia.sign);
        } else if (dragging) {
            dragging = false;
            commit = accept;
            if (!accept)
                destination = currentPage;
            if (isFlipping)
                settle(accept);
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
            if (active && ownsTurn)
                engine.moveGesture(centroid.position.x);
        }
    }

    // The stack gains one exposed paper edge per completed chapter.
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
                Rectangle {
                    anchors.fill: parent
                    color: engine.chipBg
                }
                Rectangle {
                    anchors.right: parent.right
                    height: parent.height
                    width: 1
                    color: Qt.alpha(engine.ink, 0.12)
                }
                Rectangle {
                    anchors.left: parent.left
                    height: parent.height
                    width: 0.75
                    color: Qt.alpha("white", 0.16)
                }
            }
        }
    }
    // Corner hints track proximity without taking the pointer from child controls.
    HoverHandler {
        id: proximity
        enabled: engine.opened && !engine.busy
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad | PointerDevice.Stylus
    }

    Repeater {
        model: [-1, 1]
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
        readonly property color edgeColor: Qt.alpha(engine.ink, 0.18)
        visible: available && engine.opened && !engine.busy
        width: 56
        height: 56
        x: isRight ? engine.width - width : 0
        y: engine.height - height

        Behavior on rise {
            enabled: engine.motion
            SpringAnimation {
                spring: 4.2
                damping: 0.33
                epsilon: 0.003
            }
        }

        Item {
            anchors.fill: parent
            transform: Scale {
                origin.x: fold.width / 2
                xScale: fold.isRight ? 1 : -1
            }
            Shape {
                anchors.fill: parent
                ShapePath {
                    strokeWidth: -1
                    fillColor: fold.shadowColor
                    startX: fold.edge - fold.extent
                    startY: fold.foldBottom
                    PathQuad {
                        controlX: fold.tipX - 8
                        controlY: fold.tipY - 7
                        x: fold.edge
                        y: fold.foldBottom - fold.extent
                    }
                    PathLine {
                        x: fold.edge
                        y: fold.foldBottom
                    }
                    PathLine {
                        x: fold.edge - fold.extent
                        y: fold.foldBottom
                    }
                }
                ShapePath {
                    strokeColor: fold.edgeColor
                    strokeWidth: 0.8
                    startX: fold.edge - fold.extent
                    startY: fold.foldBottom
                    fillGradient: LinearGradient {
                        x1: fold.tipX
                        y1: fold.tipY
                        x2: fold.edge
                        y2: fold.foldBottom
                        GradientStop {
                            position: 0
                            color: Qt.lighter(engine.chipBg, 1.22)
                        }
                        GradientStop {
                            position: 0.43
                            color: engine.chipBg
                        }
                        GradientStop {
                            position: 1
                            color: Qt.darker(engine.chipBg, 1.24)
                        }
                    }
                    PathQuad {
                        controlX: fold.edge - fold.extent + fold.inset
                        controlY: fold.foldBottom - fold.extent * 0.4
                        x: fold.tipX
                        y: fold.tipY
                    }
                    PathQuad {
                        controlX: fold.edge - fold.extent * 0.45
                        controlY: fold.foldBottom - fold.extent + fold.inset
                        x: fold.edge
                        y: fold.foldBottom - fold.extent
                    }
                    PathQuad {
                        controlX: fold.edge - fold.extent * 0.4
                        controlY: fold.foldBottom - fold.extent * 0.38
                        x: fold.edge - fold.extent
                        y: fold.foldBottom
                    }
                }
                ShapePath {
                    strokeWidth: 1
                    strokeColor: Qt.alpha("white", 0.4)
                    fillColor: "transparent"
                    startX: fold.edge - fold.extent + 2
                    startY: fold.foldBottom - 2
                    PathQuad {
                        controlX: fold.edge - fold.extent * 0.4
                        controlY: fold.foldBottom - fold.extent * 0.38 - 1
                        x: fold.edge - 2
                        y: fold.foldBottom - fold.extent + 2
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
            border.color: Qt.alpha(engine.accent, 0.42)
            Text {
                id: cue
                anchors.centerIn: parent
                text: fold.isRight ? "NEXT → 0" + (engine.currentPage + 2) : "← PREV 0" + engine.currentPage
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
