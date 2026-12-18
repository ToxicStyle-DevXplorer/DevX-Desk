import QtQuick
import QtQuick.Layouts
import QtQuick.Effects

// =========================================================================
// DEVX MUSIC PLAYER — MINIMAL Y2K CD DECK STAGE (WallpaperPicker Choreography)
// - Spinning CD peeking from Minimal Jewel Case (2x SSAA ring mask + holo sheen)
// - 3-Phase Disc Insert Ritual on track play/switch
// - 180° Scratch Kick + Lateral Tray Swap + Artwork Crossfade
// - 5-Slot Orbital Mini-Disc Track Strip with smooth glide
// =========================================================================
Item {
    id: deck
    required property var mp

    // Shared rotation, scratch, drop & orbit physics
    property real masterAngle: 0.0
    property real vinylOmega: 0.0
    property real scratchOffsetAngle: 0.0
    property real discPulseScale: 1.0
    property real discTrayShift: 0.0
    property real discInsertOffset: 0.0
    property real discInsertOpacity: 1.0
    property real previewFlashOpacity: 0.0
    property real caseGlowBoost: 0.0
    property bool isDropping: false

    // Artwork crossfade state
    property string displayedArtSource: ""
    property string outgoingArtSource: ""
    property real switchProgress: 1.0
    property int switchDir: 1
    property real orbitFlowOffset: 0.0

    property real pointerNormX: 0.5
    property real pointerNormY: 0.5

    // Pending track queued for midpoint of 3-phase disc drop
    property var _pendingDropTrack: null
    property int _pendingDropDir: 1

    readonly property bool animEnabled: !mp.perfMode && !mp.reduceMotion && mp.durMul > 0
    readonly property var trk: mp.currentTrack
    readonly property string targetArtSource: (trk && trk.coverPath && trk.coverPath !== "")
                                              ? ("file://" + trk.coverPath) : ""

    readonly property var trackList: (mp.filteredTracks && mp.filteredTracks.length > 0)
                                     ? mp.filteredTracks
                                     : (mp.allTracks || [])

    readonly property int playingListIndex: {
        const list = trackList
        const curP = mp.currentTrackPath
        if (!curP || list.length === 0) return Math.max(0, mp.selectedIndex)
        for (let i = 0; i < list.length; i++) {
            if (list[i] && list[i].path === curP) return i
        }
        return Math.max(0, Math.min(list.length - 1, mp.selectedIndex))
    }

    function wrapIndex(idx, total) {
        if (total <= 0) return -1
        return ((idx % total) + total) % total
    }

    function syncArtwork(immediate) {
        if (immediate || displayedArtSource === targetArtSource) {
            switchAnim.stop()
            displayedArtSource = targetArtSource
            outgoingArtSource = ""
            switchProgress = 1.0
            return
        }
        outgoingArtSource = displayedArtSource
        displayedArtSource = targetArtSource
        if (!animEnabled) {
            outgoingArtSource = ""
            switchProgress = 1.0
        } else {
            switchAnim.restart()
        }
    }

    // Plays WallpaperPicker's signature 180° scratch + pulse + tray swap + orbit glide
    function triggerSwitchPhysics(dir) {
        deck.switchDir = dir >= 0 ? 1 : -1
        if (!animEnabled) return

        scratchKickAnim.stop()
        scratchKickAnim.from = deck.scratchOffsetAngle
        scratchKickAnim.to = deck.scratchOffsetAngle + (deck.switchDir * 180)
        scratchKickAnim.start()

        pulseKickAnim.restart()
        traySwapAnim.restart()

        orbitGlideAnim.stop()
        orbitGlideAnim.from = deck.switchDir * 78
        orbitGlideAnim.to = 0
        orbitGlideAnim.start()
    }

    // Plays WallpaperPicker's signature 3-phase Disc Drop / Insert ritual!
    function triggerDiscDrop(trackObj, dir) {
        if (!trackObj || !trackObj.path) {
            mp.playPause()
            return
        }
        if (isDropping) return
        if (!animEnabled) {
            mp.commitPlayTrack(trackObj, dir || 1)
            return
        }
        isDropping = true
        _pendingDropTrack = trackObj
        _pendingDropDir = dir || 1
        dropAnim.restart()
    }

    Component.onCompleted: syncArtwork(true)
    onTargetArtSourceChanged: syncArtwork(false)

    // Smooth inertia CD rotation (ramps up on Play, coasts down on Pause)
    Timer {
        interval: mp.perfMode ? 36 : 18
        repeat: true
        running: mp.open && !mp.reduceMotion && mp.durMul > 0 && !deck.isDropping && !discScratchMa.pressed && (mp.playing || deck.vinylOmega > 0.03)
        onTriggered: {
            const targetOmega = mp.playing ? (1.85 * mp.playbackSpeed) : 0.0
            const k = mp.playing ? 0.09 : 0.05
            deck.vinylOmega += (targetOmega - deck.vinylOmega) * k
            if (!mp.playing && deck.vinylOmega < 0.025) deck.vinylOmega = 0.0
            deck.masterAngle = (deck.masterAngle + deck.vinylOmega) % 360
        }
    }

    NumberAnimation {
        id: switchAnim
        target: deck; property: "switchProgress"
        from: 0.0; to: 1.0; duration: mp.dur(280); easing.type: Easing.OutCubic
        onFinished: deck.outgoingArtSource = ""
    }

    NumberAnimation {
        id: orbitGlideAnim
        target: deck; property: "orbitFlowOffset"
        duration: mp.dur(270); easing.type: Easing.OutExpo
    }

    SequentialAnimation {
        id: traySwapAnim
        NumberAnimation { target: deck; property: "discTrayShift"; to: -deck.switchDir * 16; duration: mp.dur(85); easing.type: Easing.OutQuad }
        NumberAnimation { target: deck; property: "discTrayShift"; to: 0.0; duration: mp.dur(220); easing.type: Easing.OutBack; easing.overshoot: 1.35 }
    }

    NumberAnimation {
        id: scratchKickAnim
        target: deck; property: "scratchOffsetAngle"
        duration: mp.dur(440); easing.type: Easing.OutExpo
    }

    NumberAnimation {
        id: scratchInertiaAnim
        target: deck; property: "scratchOffsetAngle"
        duration: mp.dur(500); easing.type: Easing.OutCubic
    }

    SequentialAnimation {
        id: pulseKickAnim
        NumberAnimation { target: deck; property: "discPulseScale"; to: 1.035; duration: mp.dur(90); easing.type: Easing.OutQuad }
        NumberAnimation { target: deck; property: "discPulseScale"; to: 1.00; duration: mp.dur(220); easing.type: Easing.OutCubic }
    }

    // 3-Phase Disc Insert Ritual (exact choreography inspired by WallpaperCdDeck_UX.qml)
    SequentialAnimation {
        id: dropAnim

        // Phase 1: Disc slides into the Jewel Case + subtle light flash
        ParallelAnimation {
            NumberAnimation {
                target: deck; property: "discInsertOffset"
                from: 0.0; to: 1.0; duration: mp.dur(210); easing.type: Easing.InOutCubic
            }
            SequentialAnimation {
                PauseAnimation { duration: mp.dur(60) }
                NumberAnimation {
                    target: deck; property: "discInsertOpacity"
                    from: 1.0; to: 0.0; duration: mp.dur(140); easing.type: Easing.OutQuad
                }
            }
            SequentialAnimation {
                PauseAnimation { duration: mp.dur(115) }
                ParallelAnimation {
                    SequentialAnimation {
                        NumberAnimation { target: deck; property: "previewFlashOpacity"; to: 0.24; duration: mp.dur(60); easing.type: Easing.OutQuad }
                        NumberAnimation { target: deck; property: "previewFlashOpacity"; to: 0.0; duration: mp.dur(140); easing.type: Easing.OutCubic }
                    }
                    SequentialAnimation {
                        NumberAnimation { target: deck; property: "caseGlowBoost"; to: 1.0; duration: mp.dur(75) }
                        NumberAnimation { target: deck; property: "caseGlowBoost"; to: 0.0; duration: mp.dur(190) }
                    }
                }
            }
        }

        // Midpoint: start playback of the new track!
        ScriptAction {
            script: {
                if (deck._pendingDropTrack) {
                    mp.commitPlayTrack(deck._pendingDropTrack, deck._pendingDropDir)
                    deck._pendingDropTrack = null
                }
            }
        }

        PauseAnimation { duration: mp.dur(70) }

        // Phase 3: New disc emerges back out spinning
        ParallelAnimation {
            NumberAnimation {
                target: deck; property: "discInsertOffset"
                to: 0.0; duration: mp.dur(230); easing.type: Easing.OutCubic
            }
            NumberAnimation {
                target: deck; property: "discInsertOpacity"
                to: 1.0; duration: mp.dur(170); easing.type: Easing.OutQuad
            }
        }

        ScriptAction {
            script: {
                deck.isDropping = false
                deck.previewFlashOpacity = 0.0
                deck.caseGlowBoost = 0.0
            }
        }
    }

    HoverHandler {
        enabled: mp.open && !mp.perfMode
        onPointChanged: {
            deck.pointerNormX = Math.max(0.0, Math.min(1.0, point.position.x / Math.max(1, deck.width)))
            deck.pointerNormY = Math.max(0.0, Math.min(1.0, point.position.y / Math.max(1, deck.height)))
        }
    }

    WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        property real wheelAcc: 0
        onWheel: (event) => {
            if (deck.trackList.length <= 1 || deck.isDropping) return
            const d = Math.abs(event.angleDelta.x) > Math.abs(event.angleDelta.y) ? event.angleDelta.x : event.angleDelta.y
            wheelAcc += d
            if (Math.abs(wheelAcc) >= 60) {
                if (wheelAcc < 0) mp.nextTrack()
                else mp.prevTrack()
                wheelAcc = 0
            }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 22

        // =============================================================
        // 1. HERO CD + MINIMAL JEWEL CASE UNIT
        // =============================================================
        Item {
            id: heroArea
            Layout.fillWidth: true
            Layout.fillHeight: true

            readonly property int unitSize: Math.max(220, Math.min(370, Math.floor(height * 0.72), Math.floor(width * 0.56)))
            readonly property int discSize: Math.floor((unitSize * 0.92) / 2) * 2
            readonly property real totalSpan: unitSize + discSize * 0.44
            readonly property real groupLeft: Math.round((width - totalSpan) * 0.5)

            // A. SPINNING HOLOGRAPHIC CD (Peeking out on the left of the Jewel Case)
            Item {
                id: cdDiscUnit
                width: heroArea.discSize
                height: heroArea.discSize
                anchors.verticalCenter: parent.verticalCenter
                x: heroArea.groupLeft + deck.discTrayShift + (deck.discInsertOffset * width * 0.48)
                scale: deck.discPulseScale * (1.0 + (mp.fxHeavy ? mp.beatPump * 0.018 : 0)) * (1.0 - 0.06 * deck.discInsertOffset)
                opacity: deck.discInsertOpacity
                visible: opacity > 0.01
                z: 4

                // Outer polycarbonate rim
                Rectangle {
                    anchors.fill: parent; anchors.margins: -2; radius: width * 0.5; antialiasing: true
                    color: "transparent"; border.width: 2; border.color: Qt.alpha(mp.cText, mp.isDark ? 0.24 : 0.18)
                }
                Rectangle {
                    anchors.fill: parent; anchors.margins: -4; radius: width * 0.5; antialiasing: true
                    color: "transparent"; border.width: 1.5; border.color: Qt.alpha(mp.accent, 0.55 + 0.35 * deck.caseGlowBoost)
                }

                // Source rotating artwork for 2x SSAA ring mask
                Item {
                    id: discRotatingArt
                    width: cdDiscUnit.width
                    height: cdDiscUnit.height
                    visible: false
                    layer.enabled: true
                    layer.smooth: true

                    Item {
                        anchors.fill: parent
                        rotation: mp.reduceMotion ? 12 : (deck.masterAngle + deck.scratchOffsetAngle)

                        // Minimal dark/tinted disc base (fallback when no cover)
                        Rectangle {
                            anchors.fill: parent
                            color: mp.isDark ? "#13151c" : "#222530"
                            Rectangle {
                                anchors.centerIn: parent
                                width: parent.width * 0.72; height: width; radius: width * 0.5
                                color: "transparent"; border.width: 1.5; border.color: Qt.alpha(mp.accent, 0.35)
                            }
                            Text {
                                anchors.centerIn: parent
                                anchors.verticalCenterOffset: -parent.height * 0.24
                                text: deck.trk ? (deck.trk.codec || "AUDIO") : "DEVX"
                                color: Qt.alpha(mp.accent, 0.75)
                                font.family: mp.fontMono; font.pixelSize: 16; font.bold: true
                            }
                        }

                        // Outgoing artwork during track switch
                        Image {
                            anchors.fill: parent
                            visible: deck.switchProgress < 1.0 && deck.outgoingArtSource !== ""
                            source: deck.outgoingArtSource
                            fillMode: Image.PreserveAspectCrop; asynchronous: true; cache: true; smooth: true
                            sourceSize: Qt.size(720, 720)
                            opacity: 1.0 - deck.switchProgress
                            scale: 1.0 - 0.05 * deck.switchProgress
                        }

                        // Active track artwork
                        Image {
                            anchors.fill: parent
                            visible: deck.displayedArtSource !== ""
                            source: deck.displayedArtSource
                            fillMode: Image.PreserveAspectCrop; asynchronous: true; cache: true; smooth: true
                            sourceSize: Qt.size(720, 720)
                            opacity: deck.switchProgress
                            scale: 0.95 + 0.05 * deck.switchProgress
                        }
                    }
                }

                // 2x supersampled CD ring mask (exact WallpaperPicker technique)
                Item {
                    id: cdRingMask
                    width: cdDiscUnit.width
                    height: cdDiscUnit.height
                    visible: false
                    layer.enabled: true
                    layer.smooth: true
                    layer.textureSize: Qt.size(Math.max(128, width * 2), Math.max(128, height * 2))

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

                // Subtle iridescent holographic sheen
                Rectangle {
                    anchors.fill: parent; radius: width * 0.5; antialiasing: true
                    visible: !mp.perfMode
                    opacity: mp.isDark ? 0.24 : 0.18
                    rotation: (deck.pointerNormX - 0.5) * 90 + (deck.masterAngle * 0.22) + (deck.scratchOffsetAngle * 0.3)
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.00; color: "transparent" }
                        GradientStop { position: 0.28; color: "#5500F0FF" }
                        GradientStop { position: 0.46; color: "#55FF2A6D" }
                        GradientStop { position: 0.58; color: "#44FFE600" }
                        GradientStop { position: 0.74; color: "#4400FF88" }
                        GradientStop { position: 1.00; color: "transparent" }
                    }
                }

                // Center transparent Hub Ring + Spindle
                Rectangle {
                    anchors.centerIn: parent
                    width: Math.round(parent.width * 0.28); height: width; radius: width * 0.5; antialiasing: true
                    color: Qt.rgba(1, 1, 1, 0.12)
                    border.width: 1.5; border.color: Qt.rgba(1, 1, 1, 0.42)

                    Rectangle {
                        anchors.centerIn: parent
                        width: Math.round(parent.width * 0.48); height: width; radius: width * 0.5; antialiasing: true
                        color: mp.cBg
                        border.width: 1.5; border.color: Qt.alpha(mp.accent, 0.75)
                    }
                }

                // Interactive DJ scratch drag on CD
                MouseArea {
                    id: discScratchMa
                    anchors.fill: parent
                    cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                    property real lastX: 0
                    property real vel: 0
                    onPressed: (m) => { lastX = m.x; vel = 0; scratchInertiaAnim.stop() }
                    onPositionChanged: (m) => {
                        if (!pressed) return
                        const dx = m.x - lastX
                        lastX = m.x
                        vel = dx * 1.4
                        deck.scratchOffsetAngle += dx * 0.85
                    }
                    onReleased: {
                        if (Math.abs(vel) > 1.5 && deck.animEnabled) {
                            scratchInertiaAnim.from = deck.scratchOffsetAngle
                            scratchInertiaAnim.to = deck.scratchOffsetAngle + vel * 9
                            scratchInertiaAnim.start()
                        }
                    }
                }
            }

            // B. MINIMAL JEWEL CASE (Front Album Square — Click to Play/Pause)
            Rectangle {
                id: jewelCaseBox
                width: heroArea.unitSize
                height: heroArea.unitSize
                anchors.verticalCenter: parent.verticalCenter
                x: heroArea.groupLeft + heroArea.discSize * 0.44
                radius: mp.r(22)
                color: mp.glass(mp.cSurface, mp.isDark ? 0.92 : 0.96)
                border.width: 1.5
                border.color: deck.caseGlowBoost > 0.05 ? mp.accent : Qt.alpha(mp.cText, mp.isDark ? 0.18 : 0.14)
                scale: 1.0 + (mp.fxHeavy ? mp.beatPump * 0.014 : 0) + (caseMa.pressed ? -0.018 : (mp.hoverFx && caseMa.containsMouse ? 0.012 : 0))
                Behavior on scale { enabled: deck.animEnabled; NumberAnimation { duration: mp.dur(160); easing.type: Easing.OutCubic } }
                z: 8
                clip: true

                // Subtle left acrylic spine
                Rectangle {
                    anchors.left: parent.left; anchors.top: parent.top; anchors.bottom: parent.bottom
                    width: 14
                    color: Qt.alpha(mp.cText, mp.isDark ? 0.07 : 0.05)
                    z: 6
                    Rectangle {
                        anchors.right: parent.right; anchors.top: parent.top; anchors.bottom: parent.bottom
                        width: 1; color: Qt.alpha(mp.cText, 0.12)
                    }
                }

                // Rounded album cover stack (identical rounded Jewel Case silhouette for FLAC & AAC)
                Item {
                    id: caseArtSrc
                    anchors.fill: parent
                    visible: false
                    layer.enabled: true
                    layer.smooth: true

                    // Outgoing artwork crossfade
                    Image {
                        anchors.fill: parent
                        visible: deck.switchProgress < 1.0 && deck.outgoingArtSource !== ""
                        source: deck.outgoingArtSource
                        fillMode: Image.PreserveAspectCrop; asynchronous: true; cache: true; smooth: true
                        sourceSize: Qt.size(720, 720)
                        opacity: 1.0 - deck.switchProgress
                    }

                    // Current album cover
                    Image {
                        anchors.fill: parent
                        visible: deck.displayedArtSource !== ""
                        source: deck.displayedArtSource
                        fillMode: Image.PreserveAspectCrop; asynchronous: true; cache: true; smooth: true
                        sourceSize: Qt.size(720, 720)
                        opacity: deck.switchProgress
                    }
                }
                Rectangle {
                    id: caseArtMask
                    anchors.fill: parent
                    radius: jewelCaseBox.radius
                    visible: false
                    layer.enabled: true
                    layer.smooth: true
                }
                MultiEffect {
                    anchors.fill: parent
                    visible: deck.displayedArtSource !== "" || (deck.switchProgress < 1.0 && deck.outgoingArtSource !== "")
                    source: caseArtSrc
                    maskEnabled: true
                    maskSource: caseArtMask
                }

                // Clean minimal emblem when no cover image exists
                Column {
                    anchors.centerIn: parent
                    spacing: 10
                    visible: deck.displayedArtSource === ""
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "\uf001"
                        font.family: mp.fontMono; font.pixelSize: 58
                        color: Qt.alpha(mp.accent, 0.72)
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: deck.trk ? (deck.trk.codec || "AUDIO") : "DEVX DECK"
                        color: mp.cTextDim
                        font.family: mp.fontMono; font.pixelSize: mp.fs(11); font.bold: true; font.letterSpacing: 3
                    }
                }

                // Subtle glass sheen responding to pointer
                Rectangle {
                    visible: !mp.perfMode
                    anchors.fill: parent
                    opacity: mp.isDark ? 0.14 : 0.22
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: "transparent" }
                        GradientStop { position: Math.max(0.15, Math.min(0.85, deck.pointerNormX)); color: "#44FFFFFF" }
                        GradientStop { position: 1.0; color: "transparent" }
                    }
                }

                // Insert ritual flash overlay
                Rectangle {
                    anchors.fill: parent
                    visible: deck.previewFlashOpacity > 0.01
                    color: Qt.alpha(mp.accent, deck.previewFlashOpacity)
                    z: 10
                }

                // Subtle Play/Pause hover overlay
                Rectangle {
                    anchors.centerIn: parent
                    width: 64; height: 64; radius: 32
                    color: Qt.alpha(mp.cBg, 0.78)
                    border.width: 1.5; border.color: mp.accent
                    opacity: caseMa.containsMouse ? 1.0 : 0.0
                    scale: caseMa.containsMouse ? 1.0 : 0.86
                    Behavior on opacity { NumberAnimation { duration: mp.dur(140) } }
                    Behavior on scale { enabled: deck.animEnabled; NumberAnimation { duration: mp.dur(160); easing.type: Easing.OutBack } }
                    z: 12
                    Text {
                        anchors.centerIn: parent
                        text: mp.playing ? "❚❚" : "▶"
                        color: mp.accent
                        font.pixelSize: 22; font.bold: true
                    }
                }

                MouseArea {
                    id: caseMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: mp.playPause()
                }
            }
        }

        // =============================================================
        // 2. ORBITAL MINI-DISC TRACK CAROUSEL (-2, -1, ACTIVE, +1, +2)
        // =============================================================
        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: 92
            clip: true
            visible: deck.trackList.length > 1

            Row {
                anchors.centerIn: parent
                spacing: 18
                transform: Translate { x: deck.orbitFlowOffset }

                Repeater {
                    model: [-2, -1, 0, 1, 2]
                    delegate: Item {
                        id: miniSlot
                        required property int modelData
                        readonly property int rel: modelData
                        readonly property int idx: deck.wrapIndex(deck.playingListIndex + rel, deck.trackList.length)
                        readonly property var slotTrk: (idx >= 0 && idx < deck.trackList.length) ? deck.trackList[idx] : null
                        readonly property bool isCenter: rel === 0
                        readonly property int sz: isCenter ? 68 : (Math.abs(rel) === 1 ? 54 : 42)

                        width: sz
                        height: 84
                        opacity: isCenter ? 1.0 : (Math.abs(rel) === 1 ? 0.72 : 0.38)
                        Behavior on opacity { NumberAnimation { duration: mp.dur(160) } }

                        Column {
                            anchors.centerIn: parent
                            spacing: 6

                            Rectangle {
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: miniSlot.sz; height: miniSlot.sz; radius: width * 0.5
                                color: mp.glass(mp.cSurface, 0.88)
                                border.width: miniSlot.isCenter ? 2 : 1
                                border.color: miniSlot.isCenter ? mp.accent : Qt.alpha(mp.cText, 0.20)
                                scale: miniMa.containsMouse ? 1.08 : 1.0
                                Behavior on scale { enabled: deck.animEnabled; NumberAnimation { duration: mp.dur(140); easing.type: Easing.OutBack } }

                                // Mini disc art (circular via MultiEffect or clean center ring)
                                Item {
                                    id: miniArtSrc
                                    anchors.fill: parent; anchors.margins: 2
                                    visible: false
                                    layer.enabled: true
                                    layer.smooth: true
                                    Rectangle {
                                        anchors.fill: parent; color: mp.isDark ? "#181a24" : "#d8dce6"
                                        Image {
                                            anchors.fill: parent
                                            source: (miniSlot.slotTrk && miniSlot.slotTrk.coverPath) ? ("file://" + miniSlot.slotTrk.coverPath) : ""
                                            fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize: Qt.size(140, 140)
                                            visible: source != "" && status === Image.Ready
                                        }
                                        Text {
                                            visible: !miniSlot.slotTrk || !miniSlot.slotTrk.coverPath
                                            anchors.centerIn: parent; text: "♪"; color: mp.accent; font.pixelSize: miniSlot.isCenter ? 20 : 14
                                        }
                                    }
                                }
                                Rectangle {
                                    id: miniMask
                                    anchors.fill: miniArtSrc; radius: width * 0.5; visible: false
                                    layer.enabled: true; layer.smooth: true
                                }
                                MultiEffect {
                                    anchors.fill: miniArtSrc
                                    source: miniArtSrc
                                    maskEnabled: true
                                    maskSource: miniMask
                                }

                                // Spindle dot
                                Rectangle {
                                    anchors.centerIn: parent
                                    width: Math.round(parent.width * 0.24); height: width; radius: width * 0.5
                                    color: mp.cBg; border.width: 1; border.color: Qt.alpha(mp.accent, 0.7)
                                }
                            }

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: miniSlot.isCenter ? 104 : 64
                                horizontalAlignment: Text.AlignHCenter
                                text: miniSlot.slotTrk ? miniSlot.slotTrk.title : ""
                                color: miniSlot.isCenter ? mp.accent : mp.cTextDim
                                font.family: mp.fontUi
                                font.pixelSize: mp.fs(miniSlot.isCenter ? 10 : 8)
                                font.bold: miniSlot.isCenter
                                elide: Text.ElideRight
                            }
                        }

                        MouseArea {
                            id: miniMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (!miniSlot.slotTrk) return
                                if (miniSlot.isCenter) mp.playPause()
                                else deck.triggerDiscDrop(miniSlot.slotTrk, miniSlot.rel > 0 ? 1 : -1)
                            }
                        }
                    }
                }
            }
        }
    }
}
