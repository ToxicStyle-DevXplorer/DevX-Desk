pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import "../../../../theme"

Item {
    id: deck
    required property var wall

    // =========================================================================
    // 1. ЕДИНЫЕ ЧАСЫ ВРАЩЕНИЯ (SHARED CLOCK), ПЕРЕКЛЮЧЕНИЕ И ФИЗИКА ДИСКА
    // =========================================================================
    property real masterAngle: 0.0
    property real scratchOffsetAngle: 0.0
    property real discPulseScale: 1.0
    property real discTrayShift: 0.0
    property real discInsertOffset: 0.0
    property real discInsertOpacity: 1.0
    property real previewFlashOpacity: 0.0
    property real caseGlowBoost: 0.0
    property bool isDropping: false
    property bool cleanPreview: false
    property int prevIndex: 0

    // Состояние кроссфейда и орбитального скролла при смене обоев
    property string displayedArtSource: ""
    property string outgoingArtSource: ""
    property string displayedHiResSource: ""
    property string outgoingHiResSource: ""
    property real switchProgress: 1.0
    property int switchDir: 1
    property int pendingStepDir: 0
    property real orbitFlowOffset: 0.0

    property real pointerNormX: 0.5
    property real pointerNormY: 0.5

    readonly property var item: wall.activeItem
    readonly property string fileName: item ? (item._fileName || (item.path || "").split("/").pop()) : "NO_DISC_INSERTED"
    readonly property string cleanName: item ? (item._cleanName || fileName.replace(/\.[^/.]+$/, "").replace(/[_\-]+/g, " ").toUpperCase()) : "NO_DISC_INSERTED"
    readonly property var resInfo: item ? wall.resolutionMeta(item.w, item.h) : ({ tag: "", color: wall.cSubtext })
    readonly property string boundWs: item ? wall.workspaceForPath(item.path) : ""
    readonly property bool isFav: Boolean(item && item.path && wall.favoritePaths[item.path])
    readonly property bool isBroken: Boolean(item && item.broken)
    readonly property bool isLiveMedia: Boolean(item && (item.isVideo || item.isAnimated))
    readonly property bool animOk: !wall.perfMode && !wall.reduceMotion && wall.durMul > 0

    readonly property string targetArtSource: (item && !isBroken && (item._fileUrl || item.thumbPath || item.path))
                                              ? (item._fileUrl || ("file://" + (item.thumbPath || item.path))) : ""
    readonly property string targetHiResSource: (item && !isBroken && (item.path || item.thumbPath))
                                                ? ("file://" + ((item.isVideo && item.thumbPath) ? item.thumbPath : (item.path || item.thumbPath))) : ""

    function luma(col: color): real {
        return 0.299 * col.r + 0.587 * col.g + 0.114 * col.b;
    }

    function contrastOn(col: color): color {
        return luma(col) > 0.56 ? "#090D16" : "#FFFFFF";
    }

    function wrapIndex(idx: int, total: int): int {
        if (total <= 0) return -1;
        return ((idx % total) + total) % total;
    }

    function syncActiveArtwork(immediate: bool): void {
        if (immediate || displayedArtSource === "" || displayedArtSource === targetArtSource) {
            switchAnim.stop();
            displayedArtSource = targetArtSource;
            displayedHiResSource = targetHiResSource;
            outgoingArtSource = "";
            outgoingHiResSource = "";
            switchProgress = 1.0;
            return;
        }
        outgoingArtSource = displayedArtSource;
        outgoingHiResSource = displayedHiResSource;
        displayedArtSource = targetArtSource;
        displayedHiResSource = targetHiResSource;

        if (!animOk) {
            outgoingArtSource = "";
            outgoingHiResSource = "";
            switchProgress = 1.0;
        } else {
            switchAnim.restart();
        }
    }

    function stepWallpaper(delta: int): void {
        const total = wall.wallpapers.length;
        if (total <= 1 || deck.isDropping) return;
        deck.pendingStepDir = delta >= 0 ? 1 : -1;
        wall.currentIndex = wrapIndex(wall.currentIndex + delta, total);
    }

    readonly property bool isMonoScheme: {
        const lbl = (wall.matugenSchemes && wall.matugenSchemes[wall.effectiveSchemeIndex])
                    ? String(wall.matugenSchemes[wall.effectiveSchemeIndex].label).toUpperCase()
                    : "";
        return lbl.indexOf("MONO") !== -1;
    }

    readonly property color uiAccent: {
        const bgL = luma(wall.cBgCard);
        const accL = luma(wall.previewAccent);
        const diff = Math.abs(bgL - accL);
        if (isMonoScheme || diff < 0.24) {
            return bgL > 0.5 ? "#141820" : "#F1F5F9";
        }
        return wall.previewAccent;
    }
    readonly property color uiAccentFg: contrastOn(uiAccent)
    readonly property color uiAccentLight: Qt.lighter(uiAccent, 1.15)
    readonly property color uiAccent72: Qt.alpha(uiAccent, 0.72)
    readonly property color uiAccent22: Qt.alpha(uiAccent, 0.22)
    readonly property color uiAccent20: Qt.alpha(uiAccent, 0.20)
    readonly property color uiAccent14: Qt.alpha(uiAccent, 0.14)

    Component.onCompleted: {
        prevIndex = wall.currentIndex;
        syncActiveArtwork(true);
    }

    Component.onDestruction: {
        switchAnim.stop();
        orbitGlideAnim.stop();
        traySwapAnim.stop();
        scratchKickAnim.stop();
        scratchInertiaAnim.stop();
        pulseKickAnim.stop();
        dropAnim.stop();
    }

    onTargetArtSourceChanged: syncActiveArtwork(false)
    onTargetHiResSourceChanged: {
        if (displayedHiResSource === "" || switchProgress >= 1.0) {
            displayedHiResSource = targetHiResSource;
        }
    }

    NumberAnimation {
        id: switchAnim
        target: deck
        property: "switchProgress"
        from: 0.0
        to: 1.0
        duration: deck.wall.dur(280)
        easing.type: Easing.OutCubic
        onFinished: {
            deck.outgoingArtSource = "";
            deck.outgoingHiResSource = "";
        }
    }

    NumberAnimation on masterAngle {
        from: 0
        to: 360
        duration: 3600
        loops: Animation.Infinite
        running: deck.wall.visible && !deck.wall.peekMode && !deck.wall.perfMode && !deck.wall.reduceMotion && !discScratchMa.pressed && !deck.isDropping
    }

    Connections {
        target: deck.wall
        function onVisibleChanged(): void {
            if (deck.wall.visible) {
                dropAnim.stop();
                deck.isDropping = false;
                deck.discInsertOffset = 0.0;
                deck.discInsertOpacity = 1.0;
                deck.previewFlashOpacity = 0.0;
                deck.caseGlowBoost = 0.0;
                deck.prevIndex = deck.wall.currentIndex;
                deck.syncActiveArtwork(true);
            }
        }
        function onCurrentIndexChanged(): void {
            if (deck.wall.isRestoringWallIndex) {
                deck.prevIndex = deck.wall.currentIndex;
                deck.syncActiveArtwork(true);
                return;
            }
            if (deck.isDropping) return;
            const total = deck.wall.wallpapers.length;
            let dir = 1;
            if (deck.pendingStepDir !== 0) {
                dir = deck.pendingStepDir;
                deck.pendingStepDir = 0;
            } else if (total > 1) {
                const diff = deck.wall.currentIndex - deck.prevIndex;
                if (diff > total * 0.5) dir = -1;
                else if (diff < -total * 0.5) dir = 1;
                else dir = diff >= 0 ? 1 : -1;
            }
            deck.prevIndex = deck.wall.currentIndex;
            deck.switchDir = dir;

            if (!deck.animOk) return;

            scratchKickAnim.stop();
            scratchKickAnim.from = deck.scratchOffsetAngle;
            scratchKickAnim.to = deck.scratchOffsetAngle + (dir * 180);
            scratchKickAnim.start();

            pulseKickAnim.restart();
            traySwapAnim.restart();

            orbitGlideAnim.stop();
            orbitGlideAnim.from = dir * 76;
            orbitGlideAnim.to = 0;
            orbitGlideAnim.start();
        }
    }

    NumberAnimation {
        id: orbitGlideAnim
        target: deck
        property: "orbitFlowOffset"
        duration: deck.wall.dur(260)
        easing.type: Easing.OutExpo
    }

    SequentialAnimation {
        id: traySwapAnim
        NumberAnimation {
            target: deck; property: "discTrayShift"
            to: -deck.switchDir * 14; duration: deck.wall.dur(85); easing.type: Easing.OutQuad
        }
        NumberAnimation {
            target: deck; property: "discTrayShift"
            to: 0.0; duration: deck.wall.dur(210); easing.type: Easing.OutBack
        }
    }

    NumberAnimation {
        id: scratchKickAnim
        target: deck
        property: "scratchOffsetAngle"
        duration: deck.wall.dur(440)
        easing.type: Easing.OutExpo
    }

    NumberAnimation {
        id: scratchInertiaAnim
        target: deck
        property: "scratchOffsetAngle"
        duration: deck.wall.dur(520)
        easing.type: Easing.OutCubic
    }

    SequentialAnimation {
        id: pulseKickAnim
        NumberAnimation { target: deck; property: "discPulseScale"; to: 1.03; duration: deck.wall.dur(90); easing.type: Easing.OutQuad }
        NumberAnimation { target: deck; property: "discPulseScale"; to: 1.00; duration: deck.wall.dur(220); easing.type: Easing.OutCubic }
    }

    function triggerDiscDrop(normPos: string): void {
        if (!item || isDropping) return;
        const chosenItem = item;
        if (wall.reduceMotion || wall.durMul <= 0) {
            wall.applyWallpaper(chosenItem, normPos || "0.50,0.50");
            return;
        }
        isDropping = true;
        dropAnim.targetItem = chosenItem;
        dropAnim.targetPos = normPos || "0.50,0.50";
        dropAnim.restart();
    }

    // Чистый 3-фазный ритуал вставки диска
    SequentialAnimation {
        id: dropAnim
        property var targetItem: null
        property string targetPos: "0.50,0.50"

        ParallelAnimation {
            NumberAnimation {
                target: deck; property: "discInsertOffset"
                from: 0.0; to: 1.0; duration: deck.wall.dur(230); easing.type: Easing.InOutCubic
            }
            SequentialAnimation {
                PauseAnimation { duration: deck.wall.dur(70) }
                NumberAnimation {
                    target: deck; property: "discInsertOpacity"
                    from: 1.0; to: 0.0; duration: deck.wall.dur(150); easing.type: Easing.OutQuad
                }
            }
            SequentialAnimation {
                PauseAnimation { duration: deck.wall.dur(130) }
                ParallelAnimation {
                    SequentialAnimation {
                        NumberAnimation { target: deck; property: "previewFlashOpacity"; to: 0.28; duration: deck.wall.dur(65); easing.type: Easing.OutQuad }
                        NumberAnimation { target: deck; property: "previewFlashOpacity"; to: 0.0; duration: deck.wall.dur(135); easing.type: Easing.OutCubic }
                    }
                    SequentialAnimation {
                        NumberAnimation { target: deck; property: "caseGlowBoost"; to: 1.0; duration: deck.wall.dur(80) }
                        NumberAnimation { target: deck; property: "caseGlowBoost"; to: 0.0; duration: deck.wall.dur(180) }
                    }
                }
            }
        }
        ScriptAction {
            script: deck.wall.applyWallpaper(dropAnim.targetItem || deck.item, dropAnim.targetPos)
        }
        PauseAnimation { duration: deck.wall.dur(140) }
        ParallelAnimation {
            NumberAnimation {
                target: deck; property: "discInsertOffset"
                to: 0.0; duration: deck.wall.dur(220); easing.type: Easing.OutCubic
            }
            NumberAnimation {
                target: deck; property: "discInsertOpacity"
                to: 1.0; duration: deck.wall.dur(180); easing.type: Easing.OutQuad
            }
        }
        ScriptAction {
            script: {
                deck.isDropping = false;
                deck.previewFlashOpacity = 0.0;
                deck.caseGlowBoost = 0.0;
            }
        }
    }

    HoverHandler {
        enabled: deck.wall.visible && !deck.wall.perfMode
        onPointChanged: {
            deck.pointerNormX = Math.max(0.0, Math.min(1.0, point.position.x / Math.max(1, deck.width)));
            deck.pointerNormY = Math.max(0.0, Math.min(1.0, point.position.y / Math.max(1, deck.height)));
        }
    }

    WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        property real wheelAcc: 0
        onWheel: (event) => {
            event.accepted = true;
            if (deck.wall.wallpapers.length <= 1 || deck.isDropping) return;
            const d = Math.abs(event.angleDelta.x) > Math.abs(event.angleDelta.y)
                      ? event.angleDelta.x : event.angleDelta.y;
            wheelAcc += d;
            if (Math.abs(wheelAcc) >= 55) {
                deck.stepWallpaper(wheelAcc < 0 ? 1 : -1);
                wheelAcc = 0;
            }
        }
    }

    // =========================================================================
    // 2. ОСНОВНАЯ СЦЕНА: [CD/BLU-RAY] + [JEWEL CASE] + [REVOLVER ORBIT]
    // =========================================================================
    Item {
        id: sceneRoot
        anchors.fill: parent
        anchors.margins: 12
        visible: deck.wall.wallpapers.length > 0

        // А. ГОЛОГРАФИЧЕСКИЙ CD / BLU-RAY ДИСК (GPU Translate + layer.enabled на source)
        Item {
            id: cdDiscUnit
            readonly property int discSize: Math.max(120, Math.floor(Math.min(sceneRoot.height * 0.85, sceneRoot.width * 0.42) * 0.5) * 2)
            width: discSize
            height: discSize
            anchors.verticalCenter: parent.verticalCenter
            x: Math.max(10, jewelCaseBox.x - discSize * 0.48)
            scale: deck.discPulseScale * (1.0 - 0.06 * deck.discInsertOffset)
            opacity: deck.discInsertOpacity
            visible: opacity > 0.01
            z: 5

            transform: Translate {
                x: deck.discTrayShift + (deck.discInsertOffset * cdDiscUnit.discSize * 0.44)
            }

            Rectangle {
                anchors.fill: parent
                anchors.margins: -2
                radius: width * 0.5
                antialiasing: true
                color: "transparent"
                border.width: 2
                border.color: Qt.rgba(1, 1, 1, 0.34)
            }
            Rectangle {
                anchors.fill: parent
                anchors.margins: -3
                radius: width * 0.5
                antialiasing: true
                color: "transparent"
                border.width: 1.5
                border.color: deck.uiAccent72
            }

            // Источник для MultiEffect (layer.enabled: wall.visible — 0 предупреждений ShaderEffect!)
            Item {
                id: discRotatingArt
                width: cdDiscUnit.discSize
                height: cdDiscUnit.discSize
                visible: false
                layer.enabled: deck.wall.visible
                layer.smooth: true

                Item {
                    id: discSpinContainer
                    anchors.fill: parent
                    rotation: deck.wall.reduceMotion ? 14 : (deck.masterAngle + deck.scratchOffsetAngle)

                    Image {
                        anchors.fill: parent
                        visible: deck.switchProgress < 1.0 && deck.outgoingArtSource !== ""
                        source: deck.outgoingArtSource
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        cache: true
                        smooth: true
                        sourceSize: Qt.size(512, 512)
                        opacity: 1.0 - deck.switchProgress
                        scale: 1.0 - 0.05 * deck.switchProgress
                    }

                    Image {
                        id: discBaseImg
                        anchors.fill: parent
                        source: deck.displayedArtSource
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        cache: true
                        smooth: true
                        sourceSize: Qt.size(512, 512)
                        opacity: deck.switchProgress
                        scale: 0.95 + 0.05 * deck.switchProgress
                    }

                    Image {
                        id: discHiResImg
                        anchors.fill: parent
                        visible: status === Image.Ready && deck.displayedHiResSource !== "" && deck.displayedHiResSource !== deck.displayedArtSource
                        source: (deck.item && !deck.item.isAnimated) ? deck.displayedHiResSource : ""
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        cache: true
                        smooth: true
                        sourceSize: Qt.size(768, 768)
                        opacity: deck.switchProgress
                        scale: 0.95 + 0.05 * deck.switchProgress
                    }

                    Loader {
                        anchors.fill: parent
                        active: deck.wall.visible && !deck.wall.peekMode && Boolean(deck.item && deck.item.isAnimated) && !deck.isBroken
                        sourceComponent: Component {
                            AnimatedImage {
                                source: deck.item ? ("file://" + deck.item.path) : ""
                                fillMode: Image.PreserveAspectCrop
                                smooth: true
                                playing: deck.wall.visible && !deck.wall.peekMode
                                cache: false
                                opacity: deck.switchProgress
                            }
                        }
                    }
                }
            }

            Item {
                id: cdRingMask
                width: cdDiscUnit.discSize
                height: cdDiscUnit.discSize
                visible: false
                layer.enabled: deck.wall.visible
                layer.smooth: true
                layer.textureSize: Qt.size(cdDiscUnit.discSize * 2, cdDiscUnit.discSize * 2)

                Rectangle {
                    anchors.fill: parent
                    radius: width * 0.5
                    antialiasing: true
                    color: "transparent"
                    border.width: Math.round(cdRingMask.width * 0.36)
                    border.color: "#FFFFFF"
                }
            }

            MultiEffect {
                anchors.fill: discRotatingArt
                visible: deck.wall.visible && discRotatingArt.layer.enabled && cdRingMask.layer.enabled
                source: discRotatingArt.layer.enabled ? discRotatingArt : null
                maskEnabled: deck.wall.visible && cdRingMask.layer.enabled
                maskSource: cdRingMask.layer.enabled ? cdRingMask : null
                maskThresholdMin: 0.45
                maskSpreadAtMin: 0.04
            }

            // Радужный голографический блик поверх рабочей поверхности диска
            Rectangle {
                anchors.fill: parent
                radius: width * 0.5
                antialiasing: true
                visible: !deck.wall.perfMode
                opacity: 0.28
                rotation: (deck.pointerNormX - 0.5) * 90 + (deck.masterAngle * 0.25) + (deck.scratchOffsetAngle * 0.3)
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.00; color: "transparent" }
                    GradientStop { position: 0.26; color: "#5500F0FF" }
                    GradientStop { position: 0.44; color: "#66FF00AA" }
                    GradientStop { position: 0.56; color: "#66FFE600" }
                    GradientStop { position: 0.74; color: "#5500FF88" }
                    GradientStop { position: 1.00; color: "transparent" }
                }
            }

            // Прозрачный Hub Ring + металлический шпиндель
            Rectangle {
                id: hubRing
                anchors.centerIn: parent
                width: Math.round(cdDiscUnit.width * 0.29)
                height: width
                radius: width * 0.5
                antialiasing: true
                color: deck.wall.cWhite14
                border.width: 1.5
                border.color: Qt.rgba(1, 1, 1, 0.48)

                Repeater {
                    model: deck.wall.perfMode ? 0 : 12
                    delegate: Item {
                        required property int index
                        anchors.fill: parent
                        rotation: index * 30
                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.top: parent.top
                            anchors.topMargin: 3
                            width: 1
                            height: 5
                            antialiasing: true
                            color: Qt.rgba(1, 1, 1, 0.45)
                        }
                    }
                }

                Rectangle {
                    id: clampHub
                    anchors.centerIn: parent
                    width: Math.round(hubRing.width * 0.52)
                    height: width
                    radius: width * 0.5
                    antialiasing: true
                    color: "#090C12"
                    border.width: 2
                    border.color: deck.uiAccent

                    Repeater {
                        model: 3
                        delegate: Item {
                            required property int index
                            anchors.fill: parent
                            rotation: index * 120 + (deck.wall.reduceMotion ? 0 : deck.masterAngle)
                            Rectangle {
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.top: parent.top
                                anchors.topMargin: 2
                                width: 4
                                height: 6
                                radius: 1.5
                                antialiasing: true
                                color: "#CBD5E1"
                            }
                        }
                    }

                    Rectangle {
                        anchors.centerIn: parent
                        width: 6
                        height: 6
                        radius: 3
                        antialiasing: true
                        color: deck.uiAccent
                    }
                }
            }

            MouseArea {
                id: discScratchMa
                anchors.fill: parent
                hoverEnabled: false
                enabled: !deck.isDropping
                cursorShape: Qt.OpenHandCursor
                property real lastAngle: 0
                property real angVel: 0

                function pointerAngle(mx: real, my: real): real {
                    return Math.atan2(my - height * 0.5, mx - width * 0.5) * 57.2957795;
                }

                onPressed: (m) => {
                    scratchInertiaAnim.stop();
                    cursorShape = Qt.ClosedHandCursor;
                    lastAngle = pointerAngle(m.x, m.y);
                    angVel = 0;
                }
                onPositionChanged: (m) => {
                    if (pressed) {
                        const cur = pointerAngle(m.x, m.y);
                        let delta = cur - lastAngle;
                        if (delta > 180) delta -= 360;
                        if (delta < -180) delta += 360;
                        angVel = angVel * 0.4 + delta * 0.6;
                        lastAngle = cur;
                        deck.scratchOffsetAngle += delta;
                    }
                }
                onReleased: {
                    cursorShape = Qt.OpenHandCursor;
                    if (!deck.wall.reduceMotion && Math.abs(angVel) > 1.0) {
                        scratchInertiaAnim.from = deck.scratchOffsetAngle;
                        scratchInertiaAnim.to = deck.scratchOffsetAngle + Math.max(-240, Math.min(240, angVel * 9.0));
                        scratchInertiaAnim.start();
                    }
                }
                onDoubleClicked: deck.triggerDiscDrop("0.50,0.50")
            }
        }

        // Б. СТЕКЛЯННЫЙ ФУТЛЯР "JEWEL CASE"
        Rectangle {
            id: jewelCaseBox
            readonly property real boxW: Math.min(sceneRoot.width * 0.52, 660)
            readonly property real boxH: Math.min(sceneRoot.height * 0.94, 520)
            width: boxW
            height: boxH
            anchors.centerIn: parent
            anchors.horizontalCenterOffset: 24
            radius: deck.wall.rad16
            color: deck.wall.cCard92
            border.width: deck.caseGlowBoost > 0.05 ? 2.5 : 1.5
            border.color: deck.wall.confirmDelete ? "#F43F5E" : deck.uiAccent
            z: 15

            RowLayout {
                anchors.fill: parent
                spacing: 0

                // Корешок футляра — 1 GPU-кэшированный Canvas вместо ~80 Rectangle
                Rectangle {
                    id: spineStrip
                    Layout.preferredWidth: 26
                    Layout.fillHeight: true
                    color: Qt.rgba(1, 1, 1, 0.05)

                    Canvas {
                        id: spineCanvas
                        anchors.fill: parent
                        anchors.topMargin: 12
                        anchors.bottomMargin: 12
                        renderStrategy: Canvas.Cooperative
                        layer.enabled: true

                        onPaint: {
                            if (width <= 0 || height <= 0) return;
                            const ctx = getContext("2d");
                            ctx.clearRect(0, 0, width, height);
                            const count = Math.max(0, Math.floor(height / 6));
                            const startY = (height - count * 6) * 0.5;
                            const rx = (width - 14) * 0.5;
                            const normCol = "rgba(255, 255, 255, 0.22)";
                            for (let i = 0; i < count; i++) {
                                ctx.fillStyle = (i % 4 === 0) ? deck.uiAccent : normCol;
                                ctx.fillRect(rx, startY + i * 6, 14, 2);
                            }
                        }
                        onHeightChanged: requestPaint()
                        Connections {
                            target: deck
                            function onUiAccentChanged(): void { spineCanvas.requestPaint(); }
                        }
                    }

                    Rectangle {
                        anchors.right: parent.right
                        width: 1.5
                        height: parent.height
                        color: Qt.rgba(1, 1, 1, 0.18)
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.margins: 14
                    spacing: 10

                    // Верхняя строка: номер трека, разрешение, WS, режим просмотра, избранное
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Rectangle {
                            Layout.preferredHeight: 22
                            Layout.preferredWidth: trkTxt.implicitWidth + 14
                            Layout.minimumWidth: trkTxt.implicitWidth + 14
                            radius: 4
                            color: deck.uiAccent
                            Text {
                                id: trkTxt
                                anchors.centerIn: parent
                                text: "TRACK " + String(deck.wall.currentIndex + 1).padStart(2, "0") + "/" + String(deck.wall.wallpapers.length).padStart(2, "0")
                                textFormat: Text.PlainText
                                font.family: Theme.fontMono
                                font.pixelSize: deck.wall.fs9
                                font.weight: Font.Black
                                color: deck.uiAccentFg
                            }
                        }

                        Text {
                            text: (deck.resInfo.tag !== "" ? deck.resInfo.tag : "PCM")
                                  + (deck.item && deck.item.w ? (" // " + deck.item.w + "\u00d7" + deck.item.h) : "")
                            textFormat: Text.PlainText
                            font.family: Theme.fontMono
                            font.pixelSize: deck.wall.fs9
                            font.bold: true
                            color: deck.wall.cSubtext
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            elide: Text.ElideRight
                        }

                        Rectangle {
                            visible: deck.boundWs !== ""
                            Layout.preferredHeight: 22
                            Layout.preferredWidth: wsJcTxt.implicitWidth + 12
                            Layout.minimumWidth: wsJcTxt.implicitWidth + 12
                            radius: 4
                            color: wsJcMa.containsMouse ? "#F43F5E" : deck.uiAccent22
                            border.width: 1
                            border.color: deck.uiAccent
                            Text {
                                id: wsJcTxt
                                anchors.centerIn: parent
                                text: wsJcMa.containsMouse ? ("\u2715 WS0" + deck.boundWs) : ("WS0" + deck.boundWs)
                                textFormat: Text.PlainText
                                font.family: Theme.fontMono
                                font.pixelSize: deck.wall.fs9
                                font.bold: true
                                color: wsJcMa.containsMouse ? "#FFFFFF" : deck.uiAccent
                            }
                            MouseArea {
                                id: wsJcMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: deck.wall.unbindWorkspace(deck.boundWs)
                            }
                        }

                        Rectangle {
                            Layout.preferredHeight: 24
                            Layout.preferredWidth: peekBtnTxt.implicitWidth + 12
                            Layout.minimumWidth: peekBtnTxt.implicitWidth + 12
                            radius: 6
                            color: deck.cleanPreview ? deck.uiAccent : deck.wall.cWhite08
                            border.width: 1
                            border.color: deck.cleanPreview ? deck.uiAccent : deck.wall.cWhite22
                            Text {
                                id: peekBtnTxt
                                anchors.centerIn: parent
                                text: deck.cleanPreview ? "\uf06e FULL" : "\uf06e VIEW"
                                textFormat: Text.PlainText
                                font.family: Theme.fontMono
                                font.pixelSize: deck.wall.fs8
                                font.bold: true
                                color: deck.cleanPreview ? deck.uiAccentFg : deck.wall.cText
                            }
                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: false
                                cursorShape: Qt.PointingHandCursor
                                onClicked: deck.cleanPreview = !deck.cleanPreview
                            }
                        }

                        Rectangle {
                            Layout.preferredWidth: 24
                            Layout.preferredHeight: 24
                            radius: 6
                            color: deck.wall.cWhite08
                            border.width: 1
                            border.color: deck.isFav ? "#FACC15" : deck.wall.cWhite22
                            Text {
                                anchors.centerIn: parent
                                text: deck.isFav ? "\u2605" : "\u2606"
                                textFormat: Text.PlainText
                                font.pixelSize: 12
                                color: deck.isFav ? "#FACC15" : deck.wall.cText
                            }
                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: false
                                cursorShape: Qt.PointingHandCursor
                                onClicked: deck.wall.toggleFavorite(deck.item)
                            }
                        }
                    }

                    // Окно обложки внутри Jewel Case
                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        Item {
                            id: casePreviewContent
                            anchors.fill: parent
                            visible: false
                            layer.enabled: deck.wall.visible
                            layer.smooth: true

                            Rectangle {
                                anchors.fill: parent
                                color: "#090C12"
                            }

                            Image {
                                anchors.fill: parent
                                visible: deck.switchProgress < 1.0 && deck.outgoingArtSource !== ""
                                source: deck.outgoingArtSource
                                fillMode: deck.cleanPreview ? Image.PreserveAspectFit : Image.PreserveAspectCrop
                                asynchronous: true
                                cache: true
                                smooth: true
                                sourceSize: Qt.size(768, 768)
                                opacity: 1.0 - deck.switchProgress
                                scale: 1.0 - 0.04 * deck.switchProgress
                                transform: Translate { x: -deck.switchDir * 22 * deck.switchProgress }
                            }

                            Image {
                                anchors.fill: parent
                                source: deck.cleanPreview ? deck.displayedHiResSource : deck.displayedArtSource
                                fillMode: deck.cleanPreview ? Image.PreserveAspectFit : Image.PreserveAspectCrop
                                asynchronous: true
                                cache: true
                                smooth: true
                                sourceSize: Qt.size(768, 768)
                                opacity: deck.switchProgress
                                scale: 1.03 - 0.03 * deck.switchProgress
                                transform: Translate { x: deck.switchDir * 26 * (1.0 - deck.switchProgress) }
                            }

                            Loader {
                                anchors.fill: parent
                                active: deck.wall.visible && !deck.wall.peekMode && Boolean(deck.item && deck.item.isAnimated) && !deck.isBroken
                                sourceComponent: Component {
                                    AnimatedImage {
                                        source: deck.item ? ("file://" + deck.item.path) : ""
                                        fillMode: deck.cleanPreview ? Image.PreserveAspectFit : Image.PreserveAspectCrop
                                        smooth: true
                                        playing: deck.wall.visible && !deck.wall.peekMode
                                        cache: false
                                        opacity: deck.switchProgress
                                    }
                                }
                            }

                            // Ленивые сканлайны с GPU-кэшем (отключены в perfMode и cleanPreview)
                            Loader {
                                anchors.fill: parent
                                active: !deck.wall.perfMode && !deck.cleanPreview
                                sourceComponent: Component {
                                    Canvas {
                                        renderStrategy: Canvas.Cooperative
                                        layer.enabled: true
                                        opacity: 0.08
                                        onPaint: {
                                            if (width <= 0 || height <= 0) return;
                                            const ctx = getContext("2d");
                                            ctx.clearRect(0, 0, width, height);
                                            ctx.fillStyle = "#000000";
                                            for (let y = 0; y < height; y += 4) ctx.fillRect(0, y, width, 1);
                                        }
                                        onWidthChanged: requestPaint()
                                        onHeightChanged: requestPaint()
                                    }
                                }
                            }

                            // Стеклянный блик на GPU Translate (без Behavior on x/y)
                            Rectangle {
                                width: casePreviewContent.width * 1.6
                                height: casePreviewContent.height * 0.34
                                x: -casePreviewContent.width * 0.3
                                y: casePreviewContent.height * 0.2
                                rotation: -24
                                visible: !deck.wall.perfMode && !deck.cleanPreview
                                opacity: 0.11
                                transform: Translate {
                                    x: (deck.pointerNormX - 0.5) * 140
                                    y: (deck.pointerNormY - 0.5) * 90
                                    Behavior on x { enabled: deck.animOk; NumberAnimation { duration: 140; easing.type: Easing.OutQuad } }
                                    Behavior on y { enabled: deck.animOk; NumberAnimation { duration: 140; easing.type: Easing.OutQuad } }
                                }
                                gradient: Gradient {
                                    GradientStop { position: 0.0; color: "transparent" }
                                    GradientStop { position: 0.5; color: "#FFFFFF" }
                                    GradientStop { position: 1.0; color: "transparent" }
                                }
                            }

                            Rectangle {
                                anchors.fill: parent
                                color: "#FFFFFF"
                                opacity: Math.max(
                                    deck.previewFlashOpacity,
                                    deck.switchProgress < 1.0 ? Math.sin(deck.switchProgress * Math.PI) * 0.10 : 0.0
                                )
                                visible: opacity > 0.005
                            }
                        }

                        Rectangle {
                            id: caseMask
                            anchors.fill: casePreviewContent
                            radius: deck.wall.rad10
                            visible: false
                            layer.enabled: deck.wall.visible
                            layer.smooth: true
                        }

                        MultiEffect {
                            anchors.fill: casePreviewContent
                            visible: deck.wall.visible && casePreviewContent.layer.enabled && caseMask.layer.enabled
                            source: casePreviewContent.layer.enabled ? casePreviewContent : null
                            maskEnabled: deck.wall.visible && caseMask.layer.enabled
                            maskSource: caseMask.layer.enabled ? caseMask : null
                            maskThresholdMin: 0.5
                            maskSpreadAtMin: 0.05
                        }

                        Rectangle {
                            visible: deck.isLiveMedia
                            anchors.left: parent.left
                            anchors.top: parent.top
                            anchors.margins: 10
                            height: 22
                            width: liveBadgeRow.implicitWidth + 14
                            radius: 5
                            color: Qt.rgba(0.04, 0.06, 0.10, 0.86)
                            border.width: 1
                            border.color: deck.uiAccent
                            z: 5

                            Row {
                                id: liveBadgeRow
                                anchors.centerIn: parent
                                spacing: 5

                                Rectangle {
                                    width: 6
                                    height: 6
                                    radius: 3
                                    anchors.verticalCenter: parent.verticalCenter
                                    color: deck.item && deck.item.isVideo ? "#F43F5E" : "#10B981"

                                    SequentialAnimation on opacity {
                                        running: deck.isLiveMedia && deck.wall.visible && !deck.wall.perfMode && !deck.wall.reduceMotion
                                        loops: Animation.Infinite
                                        NumberAnimation { to: 0.25; duration: 650 }
                                        NumberAnimation { to: 1.0; duration: 650 }
                                    }
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: (deck.item && deck.item.isVideo) ? "\u25b6 LIVE VIDEO" : "\u25c8 GIF LOOP"
                                    textFormat: Text.PlainText
                                    font.family: Theme.fontMono
                                    font.pixelSize: deck.wall.fs8
                                    font.weight: Font.Black
                                    color: "#FFFFFF"
                                }
                            }
                        }

                        Rectangle {
                            anchors.fill: parent
                            radius: deck.wall.rad10
                            color: "transparent"
                            border.width: 1
                            border.color: deck.wall.cWhite22
                        }

                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: false
                            cursorShape: Qt.PointingHandCursor
                            onClicked: (mouse) => {
                                const winPt = mapToItem(null, mouse.x, mouse.y);
                                const nx = Math.max(0.0, Math.min(1.0, winPt.x / Math.max(1, deck.wall.width))).toFixed(2);
                                const ny = Math.max(0.0, Math.min(1.0, winPt.y / Math.max(1, deck.wall.height))).toFixed(2);
                                deck.triggerDiscDrop(nx + "," + ny);
                            }
                        }
                    }

                    // Название файла, статичная палитра (0 пересозданий) и штрихкод
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10

                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            spacing: 4

                            Text {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                text: deck.cleanName
                                textFormat: Text.PlainText
                                font.family: Theme.fontMono
                                font.pixelSize: deck.cleanName.length > 26 ? deck.wall.fs10 : deck.wall.fs12
                                font.weight: Font.Black
                                color: deck.wall.cText
                                elide: Text.ElideRight
                            }

                            Row {
                                spacing: 6
                                Repeater {
                                    model: 5
                                    delegate: Rectangle {
                                        id: swChip
                                        required property int index
                                        readonly property bool hasCol: index < deck.wall.activePalette.length
                                        readonly property string hexStr: hasCol ? String(deck.wall.activePalette[index]) : "#000000"
                                        readonly property bool isChosen: hasCol && deck.wall.selectedAccentHex === hexStr

                                        visible: hasCol
                                        width: isChosen ? 28 : 18
                                        height: 18
                                        radius: 4
                                        color: hexStr
                                        border.width: isChosen ? 2 : 1
                                        border.color: isChosen ? "#FFFFFF" : deck.wall.cWhite35

                                        Behavior on width {
                                            enabled: deck.animOk
                                            NumberAnimation { duration: deck.wall.dur(140); easing.type: Easing.OutBack }
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            hoverEnabled: false
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: deck.wall.applySystemPalette(swChip.isChosen ? "" : swChip.hexStr)
                                        }
                                    }
                                }
                            }
                        }

                        Column {
                            spacing: 2
                            Loader {
                                active: !deck.wall.perfMode
                                height: 24
                                sourceComponent: Component {
                                    Row {
                                        spacing: 1.5
                                        height: 24
                                        Repeater {
                                            model: 18
                                            delegate: Rectangle {
                                                required property int index
                                                readonly property int charCode: deck.fileName.length > 0
                                                    ? deck.fileName.charCodeAt(index % deck.fileName.length)
                                                    : (index * 7 + 3)
                                                width: (charCode % 3 === 0) ? 3 : ((charCode % 2 === 0) ? 2 : 1)
                                                height: 24
                                                color: deck.wall.cText
                                                opacity: 0.78
                                            }
                                        }
                                    }
                                }
                            }
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: String(deck.wall.selectedAccentHex !== "" ? deck.wall.selectedAccentHex : deck.uiAccent).toUpperCase()
                                textFormat: Text.PlainText
                                font.family: Theme.fontMono
                                font.pixelSize: 7
                                color: deck.wall.cSubtext
                            }
                        }
                    }

                    // Нижняя панель управления
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        Rectangle {
                            id: modeBtn
                            readonly property real targetW: modeBtnTxt.implicitWidth + 18
                            Layout.preferredHeight: 30
                            Layout.preferredWidth: targetW
                            Layout.minimumWidth: targetW
                            radius: deck.wall.rad7
                            color: deck.isMonoScheme ? deck.uiAccent14 : deck.wall.cBgBase
                            border.width: 1
                            border.color: deck.isMonoScheme ? deck.uiAccent : deck.wall.cBorder

                            Text {
                                id: modeBtnTxt
                                anchors.centerIn: parent
                                text: deck.wall.matugenSchemes[deck.wall.effectiveSchemeIndex].label + " \u2022 " + deck.wall.matugenMode.toUpperCase()
                                textFormat: Text.PlainText
                                font.family: Theme.fontMono
                                font.pixelSize: deck.wall.fs8
                                font.bold: true
                                color: deck.isMonoScheme ? deck.uiAccent : deck.wall.cText
                            }
                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: false
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    deck.wall.userOverrodeScheme = true;
                                    deck.wall.schemeIndex = (deck.wall.effectiveSchemeIndex + 1) % deck.wall.matugenSchemes.length;
                                    deck.wall.applySystemPalette(deck.wall.selectedAccentHex);
                                }
                            }
                        }

                        Rectangle {
                            readonly property real targetW: wsDeckTxt.implicitWidth + 16
                            Layout.preferredHeight: 30
                            Layout.preferredWidth: targetW
                            Layout.minimumWidth: targetW
                            radius: deck.wall.rad7
                            color: deck.wall.targetWorkspace > 0 ? deck.uiAccent20 : deck.wall.cBgBase
                            border.width: 1
                            border.color: deck.wall.targetWorkspace > 0 ? deck.uiAccent : deck.wall.cBorder
                            Text {
                                id: wsDeckTxt
                                anchors.centerIn: parent
                                text: deck.wall.targetWorkspace === 0 ? "WS:ALL" : ("WS:0" + deck.wall.targetWorkspace)
                                textFormat: Text.PlainText
                                font.family: Theme.fontMono
                                font.pixelSize: deck.wall.fs8
                                font.bold: true
                                color: deck.wall.targetWorkspace > 0 ? deck.uiAccent : deck.wall.cSubtext
                            }
                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: false
                                cursorShape: Qt.PointingHandCursor
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                onClicked: (m) => {
                                    if (m.button === Qt.RightButton) {
                                        if (deck.wall.targetWorkspace > 0) deck.wall.unbindWorkspace(String(deck.wall.targetWorkspace));
                                        deck.wall.targetWorkspace = 0;
                                    } else {
                                        deck.wall.targetWorkspace = (deck.wall.targetWorkspace + 1) % 10;
                                    }
                                }
                            }
                        }

                        Rectangle {
                            Layout.preferredHeight: 30
                            Layout.preferredWidth: 34
                            Layout.minimumWidth: 34
                            radius: deck.wall.rad7
                            color: deck.wall.cBgBase
                            border.width: 1
                            border.color: deck.wall.cBorder
                            opacity: (deck.item && !deck.item.isVideo) ? 1.0 : 0.4
                            Text {
                                anchors.centerIn: parent
                                text: "\uf065"
                                textFormat: Text.PlainText
                                font.family: Theme.fontMono
                                font.pixelSize: deck.wall.fs11
                                color: deck.wall.cText
                            }
                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: false
                                cursorShape: Qt.PointingHandCursor
                                onClicked: deck.wall.cropToMonitor(deck.item)
                            }
                        }

                        Rectangle {
                            readonly property real targetW: deck.wall.confirmDelete ? 56 : 34
                            Layout.preferredHeight: 30
                            Layout.preferredWidth: targetW
                            Layout.minimumWidth: targetW
                            radius: deck.wall.rad7
                            color: deck.wall.confirmDelete ? "#F43F5E" : deck.wall.cBgBase
                            border.width: 1
                            border.color: deck.wall.confirmDelete ? "#F43F5E" : deck.wall.cBorder
                            Text {
                                anchors.centerIn: parent
                                text: deck.wall.confirmDelete ? "DEL?" : "\uf1f8"
                                textFormat: Text.PlainText
                                font.family: Theme.fontMono
                                font.pixelSize: deck.wall.fs9
                                font.bold: true
                                color: deck.wall.confirmDelete ? "#FFFFFF" : "#F43F5E"
                            }
                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: false
                                cursorShape: Qt.PointingHandCursor
                                onClicked: deck.wall.requestDeleteWallpaper(deck.item)
                            }
                        }

                        Item { Layout.fillWidth: true }

                        Rectangle {
                            readonly property real targetW: insTxt.implicitWidth + 22
                            Layout.preferredHeight: 30
                            Layout.preferredWidth: targetW
                            Layout.minimumWidth: targetW
                            radius: deck.wall.rad7
                            color: insMa.containsMouse ? deck.uiAccentLight : deck.uiAccent
                            border.width: 1
                            border.color: deck.uiAccent
                            Text {
                                id: insTxt
                                anchors.centerIn: parent
                                text: "INSERT DISC [\u21b5]"
                                textFormat: Text.PlainText
                                font.family: Theme.fontMono
                                font.pixelSize: deck.wall.fs9
                                font.weight: Font.Black
                                color: deck.uiAccentFg
                            }
                            MouseArea {
                                id: insMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: deck.triggerDiscDrop("0.50,0.50")
                            }
                        }
                    }
                }
            }
        }

        // В. БЕСКОНЕЧНАЯ РЕВОЛЬВЕРНАЯ ОРБИТА МИНИ-ДИСКОВ СПРАВА (1 общая FBO-маска вместо 5!)
        Item {
            id: revolverOrbit
            anchors.right: parent.right
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            width: 150
            height: parent.height * 0.92
            z: 10

            // Единая круглая FBO-маска для всех 5 мини-дисков (экономия 4× VRAM)
            Rectangle {
                id: miniSharedMask
                width: 148
                height: 148
                radius: 74
                antialiasing: true
                visible: false
                layer.enabled: deck.wall.visible && !deck.wall.perfMode
                layer.smooth: true
            }

            WheelHandler {
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                property real orbitWheelAcc: 0
                onWheel: (event) => {
                    event.accepted = true;
                    if (deck.wall.wallpapers.length <= 1 || deck.isDropping) return;
                    const d = Math.abs(event.angleDelta.y) >= Math.abs(event.angleDelta.x)
                              ? event.angleDelta.y : event.angleDelta.x;
                    orbitWheelAcc += d;
                    if (Math.abs(orbitWheelAcc) >= 38) {
                        deck.stepWallpaper(orbitWheelAcc < 0 ? 1 : -1);
                        orbitWheelAcc = 0;
                    }
                }
            }

            Repeater {
                model: 5
                delegate: Item {
                    id: miniDiscSlot
                    required property int index
                    readonly property int totalItems: deck.wall.wallpapers.length
                    readonly property int relOffset: index - 2
                    readonly property int wallIdx: deck.wrapIndex(deck.wall.currentIndex + relOffset, totalItems)
                    readonly property bool hasItem: totalItems > 0 && wallIdx >= 0
                    readonly property var mItem: hasItem ? deck.wall.wallpapers[wallIdx] : null
                    readonly property bool mIsLive: Boolean(mItem && (mItem.isVideo || mItem.isAnimated))
                    readonly property bool isCurrent: relOffset === 0
                    readonly property var mPal: (mItem && mItem.palette) ? mItem.palette : []
                    readonly property color ringCol: mPal.length > 0 ? String(mPal[0]) : deck.wall.cBorderActive

                    readonly property real effectiveOffset: relOffset + (deck.orbitFlowOffset / 76.0)
                    readonly property real normY: effectiveOffset / 2.2
                    readonly property real arcCurveX: Math.pow(Math.abs(normY), 1.7) * 48
                    readonly property int discDiameter: isCurrent ? 74 : (Math.abs(relOffset) === 1 ? 58 : 44)

                    width: discDiameter
                    height: discDiameter
                    x: 24
                    y: (revolverOrbit.height * 0.5) + (relOffset * 76) - (discDiameter * 0.5)
                    visible: hasItem
                    opacity: isCurrent ? 1.0 : (Math.abs(relOffset) === 1 ? 0.85 : 0.55)

                    // GPU Translate для орбиты и hover-сдвига
                    transform: Translate {
                        x: miniDiscSlot.arcCurveX + (miniDiscMa.containsMouse && !miniDiscSlot.isCurrent ? -10 : 0)
                        y: deck.orbitFlowOffset
                        Behavior on x {
                            enabled: deck.animOk
                            NumberAnimation { duration: deck.wall.dur(200); easing.type: Easing.OutBack }
                        }
                    }

                    Item {
                        id: miniArt
                        width: miniDiscSlot.discDiameter
                        height: miniDiscSlot.discDiameter
                        visible: deck.wall.perfMode
                        clip: deck.wall.perfMode
                        layer.enabled: deck.wall.visible && !deck.wall.perfMode
                        layer.smooth: true

                        Image {
                            anchors.fill: parent
                            rotation: deck.wall.reduceMotion ? 0 : (deck.masterAngle * (miniDiscSlot.isCurrent ? 0.8 : 0.35))
                            source: (miniDiscSlot.mItem && !miniDiscSlot.mItem.broken)
                                    ? (miniDiscSlot.mItem._fileUrl || ("file://" + (miniDiscSlot.mItem.thumbPath || miniDiscSlot.mItem.path))) : ""
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            cache: true
                            smooth: true
                            sourceSize: Qt.size(128, 128)
                        }
                    }

                    Loader {
                        anchors.fill: miniArt
                        active: deck.wall.visible && !deck.wall.perfMode && miniArt.layer.enabled && miniSharedMask.layer.enabled
                        sourceComponent: Component {
                            MultiEffect {
                                source: miniArt.layer.enabled ? miniArt : null
                                maskEnabled: miniSharedMask.layer.enabled
                                maskSource: miniSharedMask.layer.enabled ? miniSharedMask : null
                                maskThresholdMin: 0.45
                                maskSpreadAtMin: 0.04
                            }
                        }
                    }

                    Rectangle {
                        anchors.fill: parent
                        radius: width * 0.5
                        antialiasing: true
                        color: "transparent"
                        border.width: miniDiscSlot.isCurrent ? 2.5 : 1.5
                        border.color: miniDiscSlot.isCurrent ? deck.uiAccent : miniDiscSlot.ringCol
                    }

                    Rectangle {
                        anchors.centerIn: parent
                        width: Math.round(miniDiscSlot.width * 0.26)
                        height: width
                        radius: width * 0.5
                        antialiasing: true
                        color: "#05070B"
                        border.width: 1.5
                        border.color: miniDiscSlot.isCurrent ? deck.uiAccent : Qt.rgba(1, 1, 1, 0.45)
                    }

                    Rectangle {
                        visible: miniDiscSlot.mIsLive
                        width: miniDiscSlot.isCurrent ? 18 : 14
                        height: width
                        radius: width * 0.5
                        antialiasing: true
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.rightMargin: -2
                        anchors.bottomMargin: -2
                        color: (miniDiscSlot.mItem && miniDiscSlot.mItem.isVideo) ? "#F43F5E" : "#10B981"
                        border.width: 1.5
                        border.color: "#05070B"

                        Text {
                            anchors.centerIn: parent
                            text: "\u25b6"
                            textFormat: Text.PlainText
                            font.pixelSize: miniDiscSlot.isCurrent ? 8 : 6
                            color: "#FFFFFF"
                        }
                    }

                    Text {
                        anchors.right: parent.left
                        anchors.rightMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        text: String(miniDiscSlot.wallIdx + 1).padStart(2, "0")
                        textFormat: Text.PlainText
                        font.family: Theme.fontMono
                        font.pixelSize: deck.wall.fs(miniDiscSlot.isCurrent ? 10 : 8)
                        font.bold: miniDiscSlot.isCurrent
                        color: miniDiscSlot.isCurrent ? deck.uiAccent : deck.wall.cSubtext
                    }

                    MouseArea {
                        id: miniDiscMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (deck.isDropping) return;
                            if (miniDiscSlot.isCurrent) {
                                deck.triggerDiscDrop("0.50,0.50");
                            } else {
                                deck.pendingStepDir = miniDiscSlot.relOffset >= 0 ? 1 : -1;
                                deck.wall.currentIndex = miniDiscSlot.wallIdx;
                                deck.wall.keyScope.forceActiveFocus();
                            }
                        }
                    }
                }
            }
        }
    }
}
