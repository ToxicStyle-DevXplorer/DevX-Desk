import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import "../../theme"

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
    readonly property string fileName: item ? (item.path || "").split("/").pop() : "NO_DISC_INSERTED"
    readonly property string cleanName: fileName.replace(/\.[^/.]+$/, "").replace(/[_\-]+/g, " ").toUpperCase()
    readonly property var resInfo: item ? wall.resolutionMeta(item.w, item.h) : ({ tag: "", color: wall.cSubtext })
    readonly property string boundWs: item ? wall.workspaceForPath(item.path) : ""
    readonly property bool isFav: Boolean(item && item.path && wall.favoritePaths[item.path])
    readonly property bool isBroken: Boolean(item && item.broken)
    readonly property bool isLiveMedia: Boolean(item && (item.isVideo || item.isAnimated))

    // Быстрое превью (мгновенный отклик) + оригинал высокого разрешения (для чёткого диска и режима FULL)
    readonly property string targetArtSource: (item && !isBroken && (item.thumbPath || item.path))
                                              ? ("file://" + (item.thumbPath || item.path)) : ""
    readonly property string targetHiResSource: (item && !isBroken && (item.path || item.thumbPath))
                                                ? ("file://" + ((item.isVideo && item.thumbPath) ? item.thumbPath : (item.path || item.thumbPath))) : ""

    function luma(col) {
        let c = Qt.lighter(col, 1.0);
        return 0.299 * c.r + 0.587 * c.g + 0.114 * c.b;
    }

    function contrastOn(col) {
        return luma(col) > 0.56 ? "#090D16" : "#FFFFFF";
    }

    function wrapIndex(idx, total) {
        if (total <= 0) return -1;
        return ((idx % total) + total) % total;
    }

    function syncActiveArtwork(immediate) {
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

        if (wall.perfMode || wall.reduceMotion || (wall.durMul !== undefined && wall.durMul <= 0)) {
            outgoingArtSource = "";
            outgoingHiResSource = "";
            switchProgress = 1.0;
        } else {
            switchAnim.restart();
        }
    }

    function stepWallpaper(delta) {
        let total = wall.wallpapers.length;
        if (total <= 1 || deck.isDropping) return;
        deck.pendingStepDir = delta >= 0 ? 1 : -1;
        wall.currentIndex = wrapIndex(wall.currentIndex + delta, total);
    }

    readonly property bool isMonoScheme: {
        let lbl = (wall.matugenSchemes && wall.matugenSchemes[wall.effectiveSchemeIndex])
                  ? String(wall.matugenSchemes[wall.effectiveSchemeIndex].label).toUpperCase()
                  : "";
        return lbl.indexOf("MONO") !== -1;
    }

    readonly property color uiAccent: {
        let bgL = luma(wall.cBgCard);
        let accL = luma(wall.previewAccent);
        let diff = Math.abs(bgL - accL);
        if (isMonoScheme || diff < 0.24) {
            return bgL > 0.5 ? "#141820" : "#F1F5F9";
        }
        return wall.previewAccent;
    }

    Component.onCompleted: {
        prevIndex = wall.currentIndex;
        syncActiveArtwork(true);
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
        duration: wall.dur(280)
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
        running: wall.visible && !wall.perfMode && !wall.reduceMotion && !discScratchMa.pressed && !deck.isDropping
    }

    Connections {
        target: wall
        function onVisibleChanged() {
            if (wall.visible) {
                dropAnim.stop();
                deck.isDropping = false;
                deck.discInsertOffset = 0.0;
                deck.discInsertOpacity = 1.0;
                deck.previewFlashOpacity = 0.0;
                deck.caseGlowBoost = 0.0;
                deck.prevIndex = wall.currentIndex;
                deck.syncActiveArtwork(true);
            }
        }
        function onCurrentIndexChanged() {
            if (wall.isRestoringWallIndex) {
                deck.prevIndex = wall.currentIndex;
                deck.syncActiveArtwork(true);
                return;
            }
            if (deck.isDropping) return;
            let total = wall.wallpapers.length;
            let dir = 1;
            if (deck.pendingStepDir !== 0) {
                dir = deck.pendingStepDir;
                deck.pendingStepDir = 0;
            } else if (total > 1) {
                let diff = wall.currentIndex - deck.prevIndex;
                if (diff > total * 0.5) dir = -1;
                else if (diff < -total * 0.5) dir = 1;
                else dir = diff >= 0 ? 1 : -1;
            }
            deck.prevIndex = wall.currentIndex;
            deck.switchDir = dir;

            if (wall.perfMode || wall.reduceMotion || (wall.durMul !== undefined && wall.durMul <= 0)) return;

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
        duration: wall.dur(260)
        easing.type: Easing.OutExpo
    }

    SequentialAnimation {
        id: traySwapAnim
        NumberAnimation {
            target: deck; property: "discTrayShift"
            to: -deck.switchDir * 14; duration: wall.dur(85); easing.type: Easing.OutQuad
        }
        NumberAnimation {
            target: deck; property: "discTrayShift"
            to: 0.0; duration: wall.dur(210); easing.type: Easing.OutBack
        }
    }

    NumberAnimation {
        id: scratchKickAnim
        target: deck
        property: "scratchOffsetAngle"
        duration: wall.dur(440)
        easing.type: Easing.OutExpo
    }

    NumberAnimation {
        id: scratchInertiaAnim
        target: deck
        property: "scratchOffsetAngle"
        duration: wall.dur(520)
        easing.type: Easing.OutCubic
    }

    SequentialAnimation {
        id: pulseKickAnim
        NumberAnimation { target: deck; property: "discPulseScale"; to: 1.03; duration: wall.dur(90); easing.type: Easing.OutQuad }
        NumberAnimation { target: deck; property: "discPulseScale"; to: 1.00; duration: wall.dur(220); easing.type: Easing.OutCubic }
    }

    function triggerDiscDrop(normPos) {
        if (!item || isDropping) return;
        if (wall.reduceMotion || (wall.durMul !== undefined && wall.durMul <= 0)) {
            wall.applyWallpaper(item, normPos || "0.50,0.50");
            return;
        }
        isDropping = true;
        dropAnim.targetPos = normPos || "0.50,0.50";
        dropAnim.restart();
    }

    // Чистый 3-фазный ритуал вставки диска
    SequentialAnimation {
        id: dropAnim
        property string targetPos: "0.50,0.50"

        ParallelAnimation {
            NumberAnimation {
                target: deck; property: "discInsertOffset"
                from: 0.0; to: 1.0; duration: wall.dur(230); easing.type: Easing.InOutCubic
            }
            SequentialAnimation {
                PauseAnimation { duration: wall.dur(70) }
                NumberAnimation {
                    target: deck; property: "discInsertOpacity"
                    from: 1.0; to: 0.0; duration: wall.dur(150); easing.type: Easing.OutQuad
                }
            }
            SequentialAnimation {
                PauseAnimation { duration: wall.dur(130) }
                ParallelAnimation {
                    SequentialAnimation {
                        NumberAnimation { target: deck; property: "previewFlashOpacity"; to: 0.28; duration: wall.dur(65); easing.type: Easing.OutQuad }
                        NumberAnimation { target: deck; property: "previewFlashOpacity"; to: 0.0; duration: wall.dur(135); easing.type: Easing.OutCubic }
                    }
                    SequentialAnimation {
                        NumberAnimation { target: deck; property: "caseGlowBoost"; to: 1.0; duration: wall.dur(80) }
                        NumberAnimation { target: deck; property: "caseGlowBoost"; to: 0.0; duration: wall.dur(180) }
                    }
                }
            }
        }
        ScriptAction {
            script: wall.applyWallpaper(deck.item, dropAnim.targetPos)
        }
        PauseAnimation { duration: wall.dur(140) }
        ParallelAnimation {
            NumberAnimation {
                target: deck; property: "discInsertOffset"
                to: 0.0; duration: wall.dur(220); easing.type: Easing.OutCubic
            }
            NumberAnimation {
                target: deck; property: "discInsertOpacity"
                to: 1.0; duration: wall.dur(180); easing.type: Easing.OutQuad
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
        enabled: wall.visible && !wall.perfMode
        onPointChanged: {
            deck.pointerNormX = Math.max(0.0, Math.min(1.0, point.position.x / Math.max(1, deck.width)));
            deck.pointerNormY = Math.max(0.0, Math.min(1.0, point.position.y / Math.max(1, deck.height)));
        }
    }

    WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        property real wheelAcc: 0
        onWheel: (event) => {
            if (wall.wallpapers.length <= 1 || deck.isDropping) return;
            let d = Math.abs(event.angleDelta.x) > Math.abs(event.angleDelta.y)
                    ? event.angleDelta.x
                    : event.angleDelta.y;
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
        anchors.fill: parent
        anchors.margins: 12
        visible: wall.wallpapers.length > 0

        // А. ГОЛОГРАФИЧЕСКИЙ CD / BLU-RAY ДИСК (СИНХРОННАЯ ОБЛОЖКА + 2X SSAA МАСКА)
        Item {
            id: cdDiscUnit
            readonly property int discSize: Math.max(120, Math.floor(Math.min(parent.height * 0.85, parent.width * 0.42) / 2) * 2)
            width: discSize
            height: discSize
            anchors.verticalCenter: parent.verticalCenter
            x: Math.max(10, jewelCaseBox.x - discSize * 0.48) + deck.discTrayShift + (deck.discInsertOffset * discSize * 0.44)
            scale: deck.discPulseScale * (1.0 - 0.06 * deck.discInsertOffset)
            opacity: deck.discInsertOpacity
            visible: opacity > 0.01
            z: 5

            // Внешний поликарбонатный кант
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
                border.color: Qt.alpha(deck.uiAccent, 0.72)
            }

            // Источник для MultiEffect без layer.enabled: true и без вращения внешнего прямоугольника
            Item {
                id: discRotatingArt
                width: cdDiscUnit.discSize
                height: cdDiscUnit.discSize
                visible: false

                Item {
                    id: discSpinContainer
                    anchors.fill: parent
                    rotation: wall.reduceMotion ? 14 : (deck.masterAngle + deck.scratchOffsetAngle)

                    // Уходящая обложка при смене трека
                    Image {
                        anchors.fill: parent
                        visible: deck.switchProgress < 1.0 && deck.outgoingArtSource !== ""
                        source: deck.outgoingArtSource
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        cache: true
                        smooth: true
                        sourceSize: Qt.size(800, 800)
                        opacity: 1.0 - deck.switchProgress
                        scale: 1.0 - 0.05 * deck.switchProgress
                    }

                    // Базовый слой: мгновенно показывает выбранные обои (thumbPath)
                    Image {
                        id: discBaseImg
                        anchors.fill: parent
                        source: deck.displayedArtSource
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        cache: true
                        smooth: true
                        sourceSize: Qt.size(800, 800)
                        opacity: deck.switchProgress
                        scale: 0.95 + 0.05 * deck.switchProgress
                    }

                    // Слой высокого разрешения: накладывается поверх, как только декодируется оригинал
                    Image {
                        id: discHiResImg
                        anchors.fill: parent
                        visible: status === Image.Ready && deck.displayedHiResSource !== "" && deck.displayedHiResSource !== deck.displayedArtSource
                        source: (deck.item && !deck.item.isAnimated) ? deck.displayedHiResSource : ""
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        cache: true
                        smooth: true
                        sourceSize: Qt.size(1024, 1024)
                        opacity: deck.switchProgress
                        scale: 0.95 + 0.05 * deck.switchProgress
                    }

                    // Живая анимация на диске для GIF / анимированных WebP
                    Loader {
                        anchors.fill: parent
                        active: wall.visible && !wall.peekMode && Boolean(deck.item && deck.item.isAnimated) && !deck.isBroken
                        sourceComponent: AnimatedImage {
                            source: "file://" + deck.item.path
                            fillMode: Image.PreserveAspectCrop
                            smooth: true
                            playing: true
                            cache: false
                            opacity: deck.switchProgress
                        }
                    }
                }
            }

            // Маска кольца с 2x суперсэмплингом (без layer.samples: 4, который даёт пустой FBO на Wayland)
            Item {
                id: cdRingMask
                width: cdDiscUnit.discSize
                height: cdDiscUnit.discSize
                visible: false
                layer.enabled: true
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
                source: discRotatingArt
                maskEnabled: true
                maskSource: cdRingMask
                maskThresholdMin: 0.45
                maskSpreadAtMin: 0.04
            }

            // Радужный голографический блик поверх рабочей поверхности диска
            Rectangle {
                anchors.fill: parent
                radius: width * 0.5
                antialiasing: true
                visible: !wall.perfMode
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
                width: Math.round(parent.width * 0.29)
                height: width
                radius: width * 0.5
                antialiasing: true
                color: Qt.rgba(1, 1, 1, 0.14)
                border.width: 1.5
                border.color: Qt.rgba(1, 1, 1, 0.48)

                Repeater {
                    model: 12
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
                    width: Math.round(parent.width * 0.52)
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
                            rotation: index * 120 + (wall.reduceMotion ? 0 : deck.masterAngle)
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
                enabled: !deck.isDropping
                cursorShape: Qt.OpenHandCursor
                property real lastAngle: 0
                property real angVel: 0

                function pointerAngle(mx, my) {
                    return Math.atan2(my - height * 0.5, mx - width * 0.5) * 180 / Math.PI;
                }

                onPressed: (m) => {
                    scratchInertiaAnim.stop();
                    cursorShape = Qt.ClosedHandCursor;
                    lastAngle = pointerAngle(m.x, m.y);
                    angVel = 0;
                }
                onPositionChanged: (m) => {
                    if (pressed) {
                        let cur = pointerAngle(m.x, m.y);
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
                    if (!wall.reduceMotion && Math.abs(angVel) > 1.0) {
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
            readonly property real boxW: Math.min(parent.width * 0.52, 660)
            readonly property real boxH: Math.min(parent.height * 0.94, 520)
            width: boxW
            height: boxH
            anchors.centerIn: parent
            anchors.horizontalCenterOffset: 24
            radius: wall.r(16)
            color: wall.glass(wall.cBgCard, 0.92)
            border.width: deck.caseGlowBoost > 0.05 ? 2.5 : 1.5
            border.color: wall.confirmDelete ? "#F43F5E" : deck.uiAccent
            z: 15

            RowLayout {
                anchors.fill: parent
                spacing: 0

                // Корешок футляра
                Rectangle {
                    Layout.preferredWidth: 26
                    Layout.fillHeight: true
                    color: Qt.rgba(1, 1, 1, 0.05)

                    Column {
                        anchors.centerIn: parent
                        spacing: 4
                        Repeater {
                            model: Math.max(0, Math.floor((jewelCaseBox.height - 24) / 6))
                            delegate: Rectangle {
                                width: 14
                                height: 2
                                radius: 1
                                color: index % 4 === 0 ? deck.uiAccent : Qt.rgba(1, 1, 1, 0.22)
                            }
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
                                text: "TRACK " + String(wall.currentIndex + 1).padStart(2, "0") + "/" + String(wall.wallpapers.length).padStart(2, "0")
                                font.family: Theme.fontMono
                                font.pixelSize: wall.fs(9)
                                font.weight: Font.Black
                                color: deck.contrastOn(deck.uiAccent)
                            }
                        }

                        Text {
                            text: (deck.resInfo.tag !== "" ? deck.resInfo.tag : "PCM")
                                  + (deck.item && deck.item.w ? (" // " + deck.item.w + "\u00d7" + deck.item.h) : "")
                            font.family: Theme.fontMono
                            font.pixelSize: wall.fs(9)
                            font.bold: true
                            color: wall.cSubtext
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
                            color: wsJcMa.containsMouse ? "#F43F5E" : Qt.alpha(deck.uiAccent, 0.22)
                            border.width: 1
                            border.color: deck.uiAccent
                            Text {
                                id: wsJcTxt
                                anchors.centerIn: parent
                                text: wsJcMa.containsMouse ? ("\u2715 WS0" + deck.boundWs) : ("WS0" + deck.boundWs)
                                font.family: Theme.fontMono
                                font.pixelSize: wall.fs(9)
                                font.bold: true
                                color: wsJcMa.containsMouse ? "#FFFFFF" : deck.uiAccent
                            }
                            MouseArea {
                                id: wsJcMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: wall.unbindWorkspace(deck.boundWs)
                            }
                        }

                        Rectangle {
                            Layout.preferredHeight: 24
                            Layout.preferredWidth: peekBtnTxt.implicitWidth + 12
                            Layout.minimumWidth: peekBtnTxt.implicitWidth + 12
                            radius: 6
                            color: deck.cleanPreview ? deck.uiAccent : Qt.rgba(1, 1, 1, 0.08)
                            border.width: 1
                            border.color: deck.cleanPreview ? deck.uiAccent : Qt.rgba(1, 1, 1, 0.22)
                            Text {
                                id: peekBtnTxt
                                anchors.centerIn: parent
                                text: deck.cleanPreview ? "\uf06e FULL" : "\uf06e VIEW"
                                font.family: Theme.fontMono
                                font.pixelSize: wall.fs(8)
                                font.bold: true
                                color: deck.cleanPreview ? deck.contrastOn(deck.uiAccent) : wall.cText
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: deck.cleanPreview = !deck.cleanPreview
                            }
                        }

                        Rectangle {
                            Layout.preferredWidth: 24
                            Layout.preferredHeight: 24
                            radius: 6
                            color: Qt.rgba(1, 1, 1, 0.08)
                            border.width: 1
                            border.color: deck.isFav ? "#FACC15" : Qt.rgba(1, 1, 1, 0.22)
                            Text {
                                anchors.centerIn: parent
                                text: deck.isFav ? "\u2605" : "\u2606"
                                font.pixelSize: 12
                                color: deck.isFav ? "#FACC15" : wall.cText
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: wall.toggleFavorite(deck.item)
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

                            Rectangle {
                                anchors.fill: parent
                                color: "#090C12"
                            }

                            Image {
                                width: parent.width
                                height: parent.height
                                x: -deck.switchDir * 22 * deck.switchProgress
                                visible: deck.switchProgress < 1.0 && deck.outgoingArtSource !== ""
                                source: deck.outgoingArtSource
                                fillMode: deck.cleanPreview ? Image.PreserveAspectFit : Image.PreserveAspectCrop
                                asynchronous: true
                                cache: true
                                smooth: true
                                sourceSize: Qt.size(960, 960)
                                opacity: 1.0 - deck.switchProgress
                                scale: 1.0 - 0.04 * deck.switchProgress
                            }

                            Image {
                                width: parent.width
                                height: parent.height
                                x: deck.switchDir * 26 * (1.0 - deck.switchProgress)
                                source: deck.cleanPreview ? deck.displayedHiResSource : deck.displayedArtSource
                                fillMode: deck.cleanPreview ? Image.PreserveAspectFit : Image.PreserveAspectCrop
                                asynchronous: true
                                cache: true
                                smooth: true
                                sourceSize: Qt.size(960, 960)
                                opacity: deck.switchProgress
                                scale: 1.03 - 0.03 * deck.switchProgress
                            }

                            Loader {
                                anchors.fill: parent
                                active: wall.visible && !wall.peekMode && Boolean(deck.item && deck.item.isAnimated) && !deck.isBroken
                                sourceComponent: AnimatedImage {
                                    source: "file://" + deck.item.path
                                    fillMode: deck.cleanPreview ? Image.PreserveAspectFit : Image.PreserveAspectCrop
                                    smooth: true
                                    playing: true
                                    cache: false
                                    opacity: deck.switchProgress
                                }
                            }

                            Canvas {
                                anchors.fill: parent
                                renderTarget: Canvas.FramebufferObject
                                visible: !wall.perfMode && !deck.cleanPreview
                                opacity: 0.08
                                onPaint: {
                                    let ctx = getContext("2d");
                                    ctx.clearRect(0, 0, width, height);
                                    ctx.fillStyle = "#000000";
                                    for (let y = 0; y < height; y += 4) {
                                        ctx.fillRect(0, y, width, 1);
                                    }
                                }
                                onWidthChanged: requestPaint()
                                onHeightChanged: requestPaint()
                            }

                            Rectangle {
                                width: parent.width * 1.6
                                height: parent.height * 0.34
                                x: -parent.width * 0.3 + (deck.pointerNormX - 0.5) * 140
                                y: parent.height * 0.2 + (deck.pointerNormY - 0.5) * 90
                                rotation: -24
                                visible: !wall.perfMode && !deck.cleanPreview
                                opacity: 0.11
                                Behavior on x { NumberAnimation { duration: 140; easing.type: Easing.OutQuad } }
                                Behavior on y { NumberAnimation { duration: 140; easing.type: Easing.OutQuad } }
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
                            radius: wall.r(10)
                            visible: false
                            layer.enabled: true
                            layer.smooth: true
                        }

                        MultiEffect {
                            anchors.fill: casePreviewContent
                            source: casePreviewContent
                            maskEnabled: true
                            maskSource: caseMask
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
                                        running: deck.isLiveMedia && wall.visible && !wall.reduceMotion
                                        loops: Animation.Infinite
                                        NumberAnimation { to: 0.25; duration: 650 }
                                        NumberAnimation { to: 1.0; duration: 650 }
                                    }
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: (deck.item && deck.item.isVideo) ? "\u25b6 LIVE VIDEO" : "\u25c8 GIF LOOP"
                                    font.family: Theme.fontMono
                                    font.pixelSize: wall.fs(8)
                                    font.weight: Font.Black
                                    color: "#FFFFFF"
                                }
                            }
                        }

                        Rectangle {
                            anchors.fill: parent
                            radius: wall.r(10)
                            color: "transparent"
                            border.width: 1
                            border.color: Qt.rgba(1, 1, 1, 0.22)
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: (mouse) => {
                                let winPt = mapToItem(null, mouse.x, mouse.y);
                                let nx = Math.max(0.0, Math.min(1.0, winPt.x / Math.max(1, wall.width))).toFixed(2);
                                let ny = Math.max(0.0, Math.min(1.0, winPt.y / Math.max(1, wall.height))).toFixed(2);
                                deck.triggerDiscDrop(nx + "," + ny);
                            }
                        }
                    }

                    // Название файла, палитра и штрихкод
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
                                font.family: Theme.fontMono
                                font.pixelSize: deck.cleanName.length > 26 ? wall.fs(10) : wall.fs(12)
                                font.weight: Font.Black
                                color: wall.cText
                                elide: Text.ElideRight
                            }

                            Row {
                                spacing: 6
                                Repeater {
                                    model: wall.activePalette ? wall.activePalette.slice(0, 5) : []
                                    delegate: Rectangle {
                                        required property var modelData
                                        readonly property string hexStr: String(modelData)
                                        readonly property bool isChosen: wall.selectedAccentHex === hexStr

                                        width: isChosen ? 28 : 18
                                        height: 18
                                        radius: 4
                                        color: hexStr
                                        border.width: isChosen ? 2 : 1
                                        border.color: isChosen ? "#FFFFFF" : Qt.rgba(1, 1, 1, 0.35)

                                        Behavior on width { NumberAnimation { duration: wall.dur(140); easing.type: Easing.OutBack } }

                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: wall.applySystemPalette(isChosen ? "" : hexStr)
                                        }
                                    }
                                }
                            }
                        }

                        Column {
                            spacing: 2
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
                                        color: wall.cText
                                        opacity: 0.78
                                    }
                                }
                            }
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: String(wall.selectedAccentHex !== "" ? wall.selectedAccentHex : deck.uiAccent).toUpperCase()
                                font.family: Theme.fontMono
                                font.pixelSize: 7
                                color: wall.cSubtext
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
                            radius: wall.r(7)
                            color: deck.isMonoScheme ? Qt.alpha(deck.uiAccent, 0.14) : wall.cBgBase
                            border.width: 1
                            border.color: deck.isMonoScheme ? deck.uiAccent : wall.cBorder

                            Behavior on Layout.preferredWidth {
                                NumberAnimation { duration: wall.dur(160); easing.type: Easing.OutCubic }
                            }

                            Text {
                                id: modeBtnTxt
                                anchors.centerIn: parent
                                text: wall.matugenSchemes[wall.effectiveSchemeIndex].label + " \u2022 " + wall.matugenMode.toUpperCase()
                                font.family: Theme.fontMono
                                font.pixelSize: wall.fs(8)
                                font.bold: true
                                color: deck.isMonoScheme ? deck.uiAccent : wall.cText
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    wall.userOverrodeScheme = true;
                                    wall.schemeIndex = (wall.effectiveSchemeIndex + 1) % wall.matugenSchemes.length;
                                    wall.applySystemPalette(wall.selectedAccentHex);
                                }
                            }
                        }

                        Rectangle {
                            readonly property real targetW: wsDeckTxt.implicitWidth + 16
                            Layout.preferredHeight: 30
                            Layout.preferredWidth: targetW
                            Layout.minimumWidth: targetW
                            radius: wall.r(7)
                            color: wall.targetWorkspace > 0 ? Qt.alpha(deck.uiAccent, 0.2) : wall.cBgBase
                            border.width: 1
                            border.color: wall.targetWorkspace > 0 ? deck.uiAccent : wall.cBorder
                            Text {
                                id: wsDeckTxt
                                anchors.centerIn: parent
                                text: wall.targetWorkspace === 0 ? "WS:ALL" : ("WS:0" + wall.targetWorkspace)
                                font.family: Theme.fontMono
                                font.pixelSize: wall.fs(8)
                                font.bold: true
                                color: wall.targetWorkspace > 0 ? deck.uiAccent : wall.cSubtext
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                onClicked: (m) => {
                                    if (m.button === Qt.RightButton) {
                                        if (wall.targetWorkspace > 0) wall.unbindWorkspace(String(wall.targetWorkspace));
                                        wall.targetWorkspace = 0;
                                    } else {
                                        wall.targetWorkspace = (wall.targetWorkspace + 1) % 10;
                                    }
                                }
                            }
                        }

                        Rectangle {
                            Layout.preferredHeight: 30
                            Layout.preferredWidth: 34
                            Layout.minimumWidth: 34
                            radius: wall.r(7)
                            color: wall.cBgBase
                            border.width: 1
                            border.color: wall.cBorder
                            opacity: (deck.item && !deck.item.isVideo) ? 1.0 : 0.4
                            Text {
                                anchors.centerIn: parent
                                text: "\uf065"
                                font.family: Theme.fontMono
                                font.pixelSize: wall.fs(11)
                                color: wall.cText
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: wall.cropToMonitor(deck.item)
                            }
                        }

                        Rectangle {
                            readonly property real targetW: wall.confirmDelete ? 56 : 34
                            Layout.preferredHeight: 30
                            Layout.preferredWidth: targetW
                            Layout.minimumWidth: targetW
                            radius: wall.r(7)
                            color: wall.confirmDelete ? "#F43F5E" : wall.cBgBase
                            border.width: 1
                            border.color: wall.confirmDelete ? "#F43F5E" : wall.cBorder
                            Text {
                                anchors.centerIn: parent
                                text: wall.confirmDelete ? "DEL?" : "\uf1f8"
                                font.family: Theme.fontMono
                                font.pixelSize: wall.fs(9)
                                font.bold: true
                                color: wall.confirmDelete ? "#FFFFFF" : "#F43F5E"
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: wall.requestDeleteWallpaper(deck.item)
                            }
                        }

                        Item { Layout.fillWidth: true }

                        Rectangle {
                            readonly property real targetW: insTxt.implicitWidth + 22
                            Layout.preferredHeight: 30
                            Layout.preferredWidth: targetW
                            Layout.minimumWidth: targetW
                            radius: wall.r(7)
                            color: insMa.containsMouse ? Qt.lighter(deck.uiAccent, 1.15) : deck.uiAccent
                            border.width: 1
                            border.color: deck.uiAccent
                            Text {
                                id: insTxt
                                anchors.centerIn: parent
                                text: "INSERT DISC [\u21b5]"
                                font.family: Theme.fontMono
                                font.pixelSize: wall.fs(9)
                                font.weight: Font.Black
                                color: deck.contrastOn(deck.uiAccent)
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

        // В. БЕСКОНЕЧНАЯ РЕВОЛЬВЕРНАЯ ОРБИТА МИНИ-ДИСКОВ СПРАВА + ИНДИКАТОР LIVE
        Item {
            id: revolverOrbit
            anchors.right: parent.right
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            width: 150
            height: parent.height * 0.92
            z: 10

            WheelHandler {
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                property real orbitWheelAcc: 0
                onWheel: (event) => {
                    if (wall.wallpapers.length <= 1 || deck.isDropping) return;
                    let d = Math.abs(event.angleDelta.y) >= Math.abs(event.angleDelta.x)
                            ? event.angleDelta.y
                            : event.angleDelta.x;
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
                    readonly property int totalItems: wall.wallpapers.length
                    readonly property int relOffset: index - 2
                    readonly property int wallIdx: deck.wrapIndex(wall.currentIndex + relOffset, totalItems)
                    readonly property bool hasItem: totalItems > 0 && wallIdx >= 0
                    readonly property var mItem: hasItem ? wall.wallpapers[wallIdx] : null
                    readonly property bool mIsLive: Boolean(mItem && (mItem.isVideo || mItem.isAnimated))
                    readonly property bool isCurrent: relOffset === 0
                    readonly property var mPal: (mItem && mItem.palette) ? mItem.palette : []
                    readonly property color ringCol: mPal.length > 0 ? String(mPal[0]) : wall.cBorderActive

                    readonly property real effectiveOffset: relOffset + (deck.orbitFlowOffset / 76.0)
                    readonly property real normY: effectiveOffset / 2.2
                    readonly property real arcCurveX: Math.pow(Math.abs(normY), 1.7) * 48
                    readonly property int discDiameter: isCurrent ? 74 : (Math.abs(relOffset) === 1 ? 58 : 44)

                    width: discDiameter
                    height: discDiameter
                    x: 24 + arcCurveX + (miniDiscMa.containsMouse && !isCurrent ? -10 : 0)
                    y: (revolverOrbit.height * 0.5) + (relOffset * 76) + deck.orbitFlowOffset - (discDiameter * 0.5)
                    visible: hasItem
                    opacity: isCurrent ? 1.0 : (Math.abs(relOffset) === 1 ? 0.85 : 0.55)

                    Behavior on x { NumberAnimation { duration: wall.dur(200); easing.type: Easing.OutBack } }
                    Behavior on width { NumberAnimation { duration: wall.dur(220) } }

                    Item {
                        id: miniArt
                        width: miniDiscSlot.discDiameter
                        height: miniDiscSlot.discDiameter
                        visible: false

                        Image {
                            anchors.fill: parent
                            rotation: wall.reduceMotion ? 0 : (deck.masterAngle * (miniDiscSlot.isCurrent ? 0.8 : 0.35))
                            source: (miniDiscSlot.mItem && !miniDiscSlot.mItem.broken && (miniDiscSlot.mItem.thumbPath || miniDiscSlot.mItem.path))
                                    ? ("file://" + (miniDiscSlot.mItem.thumbPath || miniDiscSlot.mItem.path)) : ""
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            cache: true
                            smooth: true
                            sourceSize: Qt.size(160, 160)
                        }
                    }

                    Rectangle {
                        id: miniMask
                        width: miniDiscSlot.discDiameter
                        height: miniDiscSlot.discDiameter
                        radius: width * 0.5
                        antialiasing: true
                        visible: false
                        layer.enabled: true
                        layer.smooth: true
                        layer.textureSize: Qt.size(miniDiscSlot.discDiameter * 2, miniDiscSlot.discDiameter * 2)
                    }

                    MultiEffect {
                        anchors.fill: miniArt
                        source: miniArt
                        maskEnabled: true
                        maskSource: miniMask
                        maskThresholdMin: 0.45
                        maskSpreadAtMin: 0.04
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
                        width: Math.round(parent.width * 0.26)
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
                            font.pixelSize: miniDiscSlot.isCurrent ? 8 : 6
                            color: "#FFFFFF"
                        }
                    }

                    Text {
                        anchors.right: parent.left
                        anchors.rightMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        text: String(miniDiscSlot.wallIdx + 1).padStart(2, "0")
                        font.family: Theme.fontMono
                        font.pixelSize: wall.fs(miniDiscSlot.isCurrent ? 10 : 8)
                        font.bold: miniDiscSlot.isCurrent
                        color: miniDiscSlot.isCurrent ? deck.uiAccent : wall.cSubtext
                    }

                    MouseArea {
                        id: miniDiscMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (miniDiscSlot.isCurrent) {
                                deck.triggerDiscDrop("0.50,0.50");
                            } else {
                                deck.pendingStepDir = miniDiscSlot.relOffset >= 0 ? 1 : -1;
                                wall.currentIndex = miniDiscSlot.wallIdx;
                                wall.keyScope.forceActiveFocus();
                            }
                        }
                    }
                }
            }
        }
    }
}
