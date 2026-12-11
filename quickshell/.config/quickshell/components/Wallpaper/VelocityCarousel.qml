import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import Quickshell.Hyprland

Item {
    id: root
    required property var wall

    Layout.fillWidth: true
    Layout.fillHeight: true

    // =========================================================================
    // VELOCITY WHIP-PAN ТЕЛЕМЕТРИЯ
    // =========================================================================
    property real lastOffset: 0.0
    property real rawVel: 0.0
    property real smoothVel: 0.0

    Timer {
        id: velDecayTimer
        interval: 16
        repeat: true
        running: wall.visible && Math.abs(root.smoothVel) > 0.002
        onTriggered: {
            root.smoothVel *= 0.84;
            if (Math.abs(root.smoothVel) <= 0.002) root.smoothVel = 0.0;
        }
    }

    function stepBy(delta) {
        let count = wall.wallpapers ? wall.wallpapers.length : 0;
        if (count <= 0) return;
        let next = (wall.currentIndex + delta) % count;
        if (next < 0) next += count;
        wall.currentIndex = next;
    }

    function cyclePalette(delta) {
        let pal = wall.activePalette || [];
        if (pal.length === 0) return;
        if (wall.selectedAccentHex === "") {
            wall.applySystemPalette(String(delta > 0 ? pal[0] : pal[pal.length - 1]));
            return;
        }
        let idx = pal.indexOf(wall.selectedAccentHex);
        if (idx === -1) {
            wall.applySystemPalette(String(pal[0]));
            return;
        }
        let next = idx + delta;
        if (next < 0 || next >= pal.length) {
            wall.applySystemPalette("");
        } else {
            wall.applySystemPalette(String(pal[next]));
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: Math.round(12 * (wall.densK || 1.0))

        // =====================================================================
        // 1. 3D COVERFLOW STAGE
        // =====================================================================
        Item {
            id: stage
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true

            readonly property real cardW: Math.min(width * 0.56, Math.max(320, height * 1.38))
            readonly property real cardH: Math.min(height * 0.86, cardW * 0.60)

            Column {
                anchors.centerIn: parent
                spacing: 8
                visible: !wall.wallpapers || wall.wallpapers.length === 0
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: wall.isScanning ? "SCANNING WALLPAPERS..." : "NO WALLPAPERS MATCH FILTER"
                    color: wall.cSubtext
                    font.family: wall.fontUi
                    font.pixelSize: wall.fs(13)
                    font.weight: Font.Bold
                    font.letterSpacing: 1.2
                }
            }

            PathView {
                id: coverflow
                anchors.fill: parent
                visible: wall.wallpapers && wall.wallpapers.length > 0
                model: wall.wallpapers
                currentIndex: wall.currentIndex
                pathItemCount: Math.max(1, Math.min(5, wall.wallpapers ? wall.wallpapers.length : 1))
                preferredHighlightBegin: 0.5
                preferredHighlightEnd: 0.5
                highlightRangeMode: PathView.StrictlyEnforceRange
                snapMode: PathView.SnapOneItem
                dragMargin: width
                highlightMoveDuration: wall.reduceMotion ? 0 : wall.dur(280)

                onCurrentIndexChanged: {
                    if (currentIndex >= 0 && currentIndex !== wall.currentIndex) {
                        wall.currentIndex = currentIndex;
                    }
                }

                onOffsetChanged: {
                    let count = wall.wallpapers ? wall.wallpapers.length : 0;
                    if (count <= 1) {
                        root.rawVel = 0;
                        root.smoothVel = 0;
                        return;
                    }
                    let d = offset - root.lastOffset;
                    if (d > count * 0.5) d -= count;
                    if (d < -count * 0.5) d += count;
                    root.lastOffset = offset;
                    root.rawVel = Math.max(-1.8, Math.min(1.8, d * 4.5));
                    if (!wall.reduceMotion) {
                        root.smoothVel = root.smoothVel * 0.55 + root.rawVel * 0.45;
                        if (!velDecayTimer.running) velDecayTimer.restart();
                    }
                }

                path: Path {
                    startX: stage.width * 0.04
                    startY: stage.height * 0.5

                    PathAttribute { name: "itemScale"; value: 0.62 }
                    PathAttribute { name: "itemZ"; value: 10 }
                    PathAttribute { name: "itemOpacity"; value: 0.42 }
                    PathAttribute { name: "itemAngle"; value: 36 }
                    PathAttribute { name: "itemBlur"; value: 1.0 }

                    PathLine {
                        x: stage.width * 0.5
                        y: stage.height * 0.5
                    }
                    PathAttribute { name: "itemScale"; value: 1.0 }
                    PathAttribute { name: "itemZ"; value: 100 }
                    PathAttribute { name: "itemOpacity"; value: 1.0 }
                    PathAttribute { name: "itemAngle"; value: 0 }
                    PathAttribute { name: "itemBlur"; value: 0.0 }

                    PathLine {
                        x: stage.width * 0.96
                        y: stage.height * 0.5
                    }
                    PathAttribute { name: "itemScale"; value: 0.62 }
                    PathAttribute { name: "itemZ"; value: 10 }
                    PathAttribute { name: "itemOpacity"; value: 0.42 }
                    PathAttribute { name: "itemAngle"; value: -36 }
                    PathAttribute { name: "itemBlur"; value: 1.0 }
                }

                delegate: Item {
                    id: cardDelegate
                    required property var modelData
                    required property int index

                    width: stage.cardW
                    height: stage.cardH

                    readonly property real pScale: PathView.itemScale !== undefined ? PathView.itemScale : 1.0
                    readonly property real pAngle: PathView.itemAngle !== undefined ? PathView.itemAngle : 0.0
                    readonly property real pBlur: PathView.itemBlur !== undefined ? PathView.itemBlur : 0.0
                    readonly property bool isCenter: PathView.isCurrentItem
                    readonly property bool isFav: Boolean(modelData && modelData.path && wall.favoritePaths[modelData.path])
                    readonly property string boundWs: modelData ? wall.workspaceForPath(modelData.path) : ""
                    readonly property var resInfo: modelData ? wall.resolutionMeta(modelData.w, modelData.h) : ({ tag: "", color: wall.cSubtext })
                    readonly property string fileName: modelData && modelData.path ? modelData.path.split("/").pop() : ""
                    readonly property string thumbSrc: (modelData && !modelData.broken && (modelData.thumbPath || !modelData.isVideo))
                                                       ? ("file://" + (modelData.thumbPath || modelData.path))
                                                       : ""
                    readonly property real whipTilt: wall.reduceMotion ? 0 : Math.max(-14, Math.min(14, root.smoothVel * 11.0))
                    readonly property real rgbShift: (!wall.perfMode && !wall.reduceMotion) ? Math.min(8.0, Math.abs(root.smoothVel) * 5.5) : 0.0

                    z: PathView.itemZ !== undefined ? PathView.itemZ : (isCenter ? 100 : 10)
                    opacity: PathView.itemOpacity !== undefined ? PathView.itemOpacity : 1.0
                    scale: pScale * (cardMouse.containsMouse && wall.hoverFx && !isCenter ? 1.04 : 1.0)

                    Behavior on scale {
                        enabled: !wall.reduceMotion
                        NumberAnimation { duration: wall.dur(160); easing.type: wall.easeStd }
                    }

                    transform: Rotation {
                        origin.x: cardDelegate.width * 0.5
                        origin.y: cardDelegate.height * 0.5
                        axis { x: 0; y: 1; z: 0 }
                        angle: cardDelegate.pAngle + cardDelegate.whipTilt
                    }

                    Rectangle {
                        anchors.fill: cardFrame
                        anchors.topMargin: 8
                        radius: wall.r(18)
                        color: "#55000000"
                        visible: !wall.perfMode
                    }

                    Rectangle {
                        anchors.fill: cardFrame
                        anchors.leftMargin: -cardDelegate.rgbShift
                        anchors.rightMargin: cardDelegate.rgbShift
                        radius: wall.r(18)
                        color: "transparent"
                        border.width: 2
                        border.color: "#55FF3366"
                        visible: cardDelegate.rgbShift > 0.6
                    }
                    Rectangle {
                        anchors.fill: cardFrame
                        anchors.leftMargin: cardDelegate.rgbShift
                        anchors.rightMargin: -cardDelegate.rgbShift
                        radius: wall.r(18)
                        color: "transparent"
                        border.width: 2
                        border.color: "#5500E5FF"
                        visible: cardDelegate.rgbShift > 0.6
                    }

                    Rectangle {
                        id: cardFrame
                        anchors.fill: parent
                        radius: wall.r(18)
                        color: wall.glass(wall.cBgCard, 0.92)
                        border.width: cardDelegate.isCenter ? 2 : 1
                        border.color: cardDelegate.isCenter ? wall.cAccent : wall.cBorder

                        Rectangle {
                            id: cardMask
                            anchors.fill: parent
                            anchors.margins: cardDelegate.isCenter ? 2 : 1
                            radius: Math.max(4, cardFrame.radius - 2)
                            visible: false
                            layer.enabled: true
                        }

                        Item {
                            id: mediaContainer
                            anchors.fill: parent
                            anchors.margins: cardDelegate.isCenter ? 2 : 1
                            visible: wall.perfMode

                            Image {
                                id: thumbImgPerf
                                anchors.fill: parent
                                source: cardDelegate.thumbSrc
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                cache: true
                                sourceSize.width: 960
                                sourceSize.height: 600
                            }
                        }

                        Item {
                            id: mediaSource
                            anchors.fill: parent
                            anchors.margins: cardDelegate.isCenter ? 2 : 1
                            visible: false

                            Image {
                                id: thumbImg
                                anchors.fill: parent
                                source: cardDelegate.thumbSrc
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                cache: true
                                sourceSize.width: 960
                                sourceSize.height: 600
                            }

                            AnimatedImage {
                                anchors.fill: parent
                                visible: cardDelegate.isCenter && Boolean(cardDelegate.modelData && cardDelegate.modelData.isAnimated && !cardDelegate.modelData.broken)
                                source: visible ? ("file://" + cardDelegate.modelData.path) : ""
                                fillMode: Image.PreserveAspectCrop
                                playing: visible && wall.visible
                                asynchronous: true
                            }
                        }

                        MultiEffect {
                            anchors.fill: mediaSource
                            visible: !wall.perfMode
                            source: mediaSource
                            maskEnabled: true
                            maskSource: cardMask
                            blurEnabled: !cardDelegate.isCenter && cardDelegate.pBlur > 0.05
                            blur: Math.min(0.45, cardDelegate.pBlur * 0.35)
                            blurMax: 16
                        }

                        Rectangle {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            anchors.margins: cardDelegate.isCenter ? 2 : 1
                            height: Math.round(54 * (wall.densK || 1.0))
                            radius: Math.max(4, cardFrame.radius - 2)
                            gradient: Gradient {
                                GradientStop { position: 0.0; color: "transparent" }
                                GradientStop { position: 1.0; color: "#CC06080E" }
                            }
                        }

                        Row {
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.margins: 10
                            spacing: 6

                            Rectangle {
                                visible: Boolean(cardDelegate.modelData && (cardDelegate.modelData.isVideo || cardDelegate.modelData.isAnimated))
                                height: 22
                                width: liveTxt.implicitWidth + 12
                                radius: wall.r(7)
                                color: "#B80A0D14"
                                border.width: 1
                                border.color: "#44FFFFFF"
                                Text {
                                    id: liveTxt
                                    anchors.centerIn: parent
                                    text: (cardDelegate.modelData && cardDelegate.modelData.isVideo) ? "VIDEO" : "ANIM"
                                    color: wall.cAccent
                                    font.family: wall.fontUi
                                    font.pixelSize: wall.fs(10)
                                    font.weight: Font.Bold
                                }
                            }

                            Rectangle {
                                visible: cardDelegate.resInfo.tag !== ""
                                height: 22
                                width: resTxt.implicitWidth + 12
                                radius: wall.r(7)
                                color: "#B80A0D14"
                                border.width: 1
                                border.color: "#33FFFFFF"
                                Text {
                                    id: resTxt
                                    anchors.centerIn: parent
                                    text: cardDelegate.resInfo.tag
                                    color: cardDelegate.resInfo.color
                                    font.family: wall.fontUi
                                    font.pixelSize: wall.fs(10)
                                    font.weight: Font.Bold
                                }
                            }

                            Rectangle {
                                visible: cardDelegate.boundWs !== ""
                                height: 22
                                width: wsTxt.implicitWidth + 12
                                radius: wall.r(7)
                                color: wall.cAccent
                                Text {
                                    id: wsTxt
                                    anchors.centerIn: parent
                                    text: "WS " + cardDelegate.boundWs
                                    color: wall.onAccent
                                    font.family: wall.fontUi
                                    font.pixelSize: wall.fs(10)
                                    font.weight: Font.Bold
                                }
                            }
                        }

                        Rectangle {
                            anchors.top: parent.top
                            anchors.right: parent.right
                            anchors.margins: 10
                            width: 28
                            height: 28
                            radius: wall.r(8)
                            color: cardDelegate.isFav ? wall.cAccent : "#B80A0D14"
                            border.width: 1
                            border.color: cardDelegate.isFav ? wall.cAccent : "#33FFFFFF"
                            visible: cardDelegate.isCenter || cardDelegate.isFav || cardMouse.containsMouse

                            Text {
                                anchors.centerIn: parent
                                text: "\u2605"
                                color: cardDelegate.isFav ? wall.onAccent : "#CBD5E1"
                                font.pixelSize: wall.fs(13)
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: (mouse) => {
                                    mouse.accepted = true;
                                    wall.toggleFavorite(cardDelegate.modelData);
                                }
                            }
                        }

                        RowLayout {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            anchors.margins: 12
                            spacing: 8
                            visible: cardDelegate.isCenter

                            Text {
                                Layout.fillWidth: true
                                text: cardDelegate.fileName
                                color: "#F8FAFC"
                                font.family: wall.fontUi
                                font.pixelSize: wall.fs(12)
                                font.weight: Font.DemiBold
                                elide: Text.ElideMiddle
                            }

                            Text {
                                visible: Boolean(cardDelegate.modelData && cardDelegate.modelData.w > 0)
                                text: (cardDelegate.modelData ? (cardDelegate.modelData.w + "x" + cardDelegate.modelData.h) : "")
                                color: "#CBD5E1"
                                font.family: wall.fontUi
                                font.pixelSize: wall.fs(10)
                                font.weight: Font.Medium
                            }
                        }
                    }

                    MouseArea {
                        id: cardMouse
                        anchors.fill: parent
                        anchors.topMargin: 44
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: (mouse) => {
                            if (cardDelegate.isCenter) {
                                let nx = Math.max(0.05, Math.min(0.95, mouse.x / Math.max(1, width))).toFixed(2);
                                let ny = Math.max(0.05, Math.min(0.95, 1.0 - (mouse.y / Math.max(1, height)))).toFixed(2);
                                wall.applyWallpaper(cardDelegate.modelData, nx + "," + ny);
                            } else {
                                wall.currentIndex = cardDelegate.index;
                            }
                        }
                    }
                }
            }

            WheelHandler {
                id: wheelHandler
                property real accum: 0.0
                onWheel: (event) => {
                    let delta = Math.abs(event.angleDelta.x) > Math.abs(event.angleDelta.y)
                                ? event.angleDelta.x
                                : event.angleDelta.y;
                    if (delta === 0) return;
                    accum += delta;
                    if (Math.abs(accum) >= 90) {
                        let steps = accum > 0 ? -1 : 1;
                        accum = 0;
                        root.stepBy(steps);
                    }
                }
            }
        }

        // =====================================================================
        // 2. BEAT-TIMELINE SCRUBBER
        // =====================================================================
        Rectangle {
            id: timelineBar
            Layout.fillWidth: true
            height: Math.round(34 * (wall.densK || 1.0))
            radius: wall.r(10)
            color: wall.glass(wall.cBgCard, 0.78)
            border.width: 1
            border.color: wall.cBorder
            visible: wall.wallpapers && wall.wallpapers.length > 0

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                spacing: 12

                Text {
                    text: {
                        let total = wall.wallpapers ? wall.wallpapers.length : 0;
                        let cur = total > 0 ? (wall.currentIndex + 1) : 0;
                        let pad = n => (n < 10 ? "0" + n : String(n));
                        return pad(cur) + " / " + pad(total);
                    }
                    color: wall.cAccent
                    font.family: wall.fontUi
                    font.pixelSize: wall.fs(11)
                    font.weight: Font.Bold
                }

                Item {
                    id: scrubTrack
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left
                        anchors.right: parent.right
                        height: 4
                        radius: 2
                        color: wall.glass(wall.cBgElevated, 0.9)

                        Rectangle {
                            anchors.left: parent.left
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            radius: 2
                            color: wall.cAccent
                            width: {
                                let total = wall.wallpapers ? wall.wallpapers.length : 1;
                                if (total <= 1) return parent.width;
                                return Math.max(8, parent.width * (wall.currentIndex / (total - 1)));
                            }
                            Behavior on width {
                                enabled: !wall.reduceMotion && !scrubMouse.pressed
                                NumberAnimation { duration: wall.dur(140); easing.type: wall.easeStd }
                            }
                        }
                    }

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 14
                        height: 14
                        radius: 7
                        color: wall.cAccent
                        border.width: 2
                        border.color: wall.onAccent
                        x: {
                            let total = wall.wallpapers ? wall.wallpapers.length : 1;
                            if (total <= 1) return (parent.width - width) * 0.5;
                            return Math.max(0, Math.min(parent.width - width, (parent.width - width) * (wall.currentIndex / (total - 1))));
                        }
                    }

                    MouseArea {
                        id: scrubMouse
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        function seekAt(mx) {
                            let total = wall.wallpapers ? wall.wallpapers.length : 0;
                            if (total <= 1) return;
                            let ratio = Math.max(0, Math.min(1, mx / Math.max(1, width)));
                            let idx = Math.round(ratio * (total - 1));
                            if (idx !== wall.currentIndex) wall.currentIndex = idx;
                        }
                        onPressed: (mouse) => seekAt(mouse.x)
                        onPositionChanged: (mouse) => { if (pressed) seekAt(mouse.x); }
                    }
                }

                Text {
                    visible: wall.statusFlashText !== ""
                    text: wall.statusFlashText
                    color: wall.cAccent
                    font.family: wall.fontUi
                    font.pixelSize: wall.fs(10)
                    font.weight: Font.Bold
                }
            }
        }

        // =====================================================================
        // 3. КОМПАКТНЫЙ НИЖНИЙ ДОК (MATUGEN + WS + FX + FIT/DEL + APPLY)
        // =====================================================================
        Rectangle {
            id: actionDock
            Layout.fillWidth: true
            height: Math.round(52 * (wall.densK || 1.0))
            radius: wall.r(14)
            color: wall.glass(wall.cBgCard, 0.88)
            border.width: 1
            border.color: wall.cBorder

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                spacing: 8

                Row {
                    spacing: 5
                    Layout.alignment: Qt.AlignVCenter

                    Rectangle {
                        height: 28
                        width: autoTxt.implicitWidth + 14
                        radius: wall.r(8)
                        color: wall.selectedAccentHex === "" ? wall.cAccent : wall.glass(wall.cBgElevated, 0.85)
                        border.width: 1
                        border.color: wall.selectedAccentHex === "" ? wall.cAccent : wall.cBorder
                        Text {
                            id: autoTxt
                            anchors.centerIn: parent
                            text: "AUTO"
                            color: wall.selectedAccentHex === "" ? wall.onAccent : wall.cSubtext
                            font.family: wall.fontUi
                            font.pixelSize: wall.fs(10)
                            font.weight: Font.Bold
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: wall.applySystemPalette("")
                        }
                    }

                    Repeater {
                        model: wall.activePalette ? wall.activePalette.slice(0, 6) : []
                        delegate: Rectangle {
                            required property var modelData
                            readonly property string hexVal: String(modelData)
                            readonly property bool isChosen: wall.selectedAccentHex === hexVal
                            width: 22
                            height: 22
                            anchors.verticalCenter: parent.verticalCenter
                            radius: 11
                            color: hexVal
                            border.width: isChosen ? 2 : 1
                            border.color: isChosen ? wall.cText : "#44FFFFFF"
                            scale: isChosen ? 1.15 : 1.0
                            Behavior on scale {
                                enabled: !wall.reduceMotion
                                NumberAnimation { duration: wall.dur(120); easing.type: wall.easeStd }
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: wall.applySystemPalette(hexVal)
                            }
                        }
                    }
                }

                Rectangle {
                    height: 28
                    width: schemeTxt.implicitWidth + 16
                    radius: wall.r(8)
                    color: wall.glass(wall.cBgElevated, 0.85)
                    border.width: 1
                    border.color: wall.cBorder
                    Text {
                        id: schemeTxt
                        anchors.centerIn: parent
                        text: wall.matugenSchemes[wall.effectiveSchemeIndex].label
                        color: wall.cText
                        font.family: wall.fontUi
                        font.pixelSize: wall.fs(10)
                        font.weight: Font.Bold
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            wall.userOverrodeScheme = true;
                            wall.schemeIndex = (wall.schemeIndex + 1) % wall.matugenSchemes.length;
                            if (wall.activeItem) wall.applySystemPalette(wall.selectedAccentHex);
                        }
                    }
                }

                Rectangle {
                    height: 28
                    width: modeTxt.implicitWidth + 14
                    radius: wall.r(8)
                    color: wall.glass(wall.cBgElevated, 0.85)
                    border.width: 1
                    border.color: wall.cBorder
                    Text {
                        id: modeTxt
                        anchors.centerIn: parent
                        text: wall.matugenMode === "dark" ? "DARK" : "LIGHT"
                        color: wall.cSubtext
                        font.family: wall.fontUi
                        font.pixelSize: wall.fs(10)
                        font.weight: Font.Bold
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            wall.matugenMode = (wall.matugenMode === "dark") ? "light" : "dark";
                            if (wall.activeItem) wall.applySystemPalette(wall.selectedAccentHex);
                        }
                    }
                }

                Item { Layout.fillWidth: true }

                Rectangle {
                    height: 28
                    width: wsTargetTxt.implicitWidth + 16
                    radius: wall.r(8)
                    color: wall.targetWorkspace > 0 ? wall.glass(wall.cAccent, 0.20) : wall.glass(wall.cBgElevated, 0.85)
                    border.width: 1
                    border.color: wall.targetWorkspace > 0 ? wall.cAccent : wall.cBorder
                    Text {
                        id: wsTargetTxt
                        anchors.centerIn: parent
                        text: wall.targetWorkspace > 0 ? ("WS 0" + wall.targetWorkspace) : "ALL WS"
                        color: wall.targetWorkspace > 0 ? wall.cAccent : wall.cText
                        font.family: wall.fontUi
                        font.pixelSize: wall.fs(10)
                        font.weight: Font.Bold
                    }
                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        cursorShape: Qt.PointingHandCursor
                        onClicked: (mouse) => {
                            if (mouse.button === Qt.RightButton) {
                                let bound = wall.activeItem ? wall.workspaceForPath(wall.activeItem.path) : "";
                                if (bound !== "") wall.unbindWorkspace(bound);
                            } else {
                                wall.targetWorkspace = (wall.targetWorkspace + 1) % 10;
                            }
                        }
                    }
                }

                Rectangle {
                    height: 28
                    width: fxTxt.implicitWidth + 16
                    radius: wall.r(8)
                    color: wall.glass(wall.cBgElevated, 0.85)
                    border.width: 1
                    border.color: wall.cBorder
                    Text {
                        id: fxTxt
                        anchors.centerIn: parent
                        text: "FX: " + wall.currentTransition.toUpperCase()
                        color: wall.cSubtext
                        font.family: wall.fontUi
                        font.pixelSize: wall.fs(10)
                        font.weight: Font.Bold
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: wall.transitionIndex = (wall.transitionIndex + 1) % wall.transitionEffects.length
                    }
                }

                Rectangle {
                    height: 28
                    width: fitTxt.implicitWidth + 14
                    radius: wall.r(8)
                    color: wall.glass(wall.cBgElevated, 0.85)
                    border.width: 1
                    border.color: wall.cBorder
                    visible: Boolean(wall.activeItem && !wall.activeItem.isVideo)
                    opacity: wall.isCropping ? 0.5 : 1.0
                    Text {
                        id: fitTxt
                        anchors.centerIn: parent
                        text: wall.isCropping ? "FIT..." : "FIT [C]"
                        color: wall.cText
                        font.family: wall.fontUi
                        font.pixelSize: wall.fs(10)
                        font.weight: Font.Bold
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: wall.cropToMonitor(wall.activeItem)
                    }
                }

                Rectangle {
                    readonly property bool isArmed: Boolean(wall.confirmDelete && wall.activeItem && wall.deleteTargetPath === wall.activeItem.path)
                    height: 28
                    width: delTxt.implicitWidth + 14
                    radius: wall.r(8)
                    color: isArmed ? "#DC2626" : wall.glass(wall.cBgElevated, 0.85)
                    border.width: 1
                    border.color: isArmed ? "#EF4444" : wall.cBorder
                    Text {
                        id: delTxt
                        anchors.centerIn: parent
                        text: parent.isArmed ? "CONFIRM [X]" : "\uf1f8"
                        color: parent.isArmed ? "#FFFFFF" : "#F87171"
                        font.family: wall.fontUi
                        font.pixelSize: wall.fs(11)
                        font.weight: Font.Bold
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: wall.requestDeleteWallpaper(wall.activeItem)
                    }
                }

                Rectangle {
                    height: 30
                    width: applyTxt.implicitWidth + 24
                    radius: wall.r(9)
                    color: wall.cAccent
                    Text {
                        id: applyTxt
                        anchors.centerIn: parent
                        text: "APPLY"
                        color: wall.onAccent
                        font.family: wall.fontUi
                        font.pixelSize: wall.fs(11)
                        font.weight: Font.Bold
                        font.letterSpacing: 0.6
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: wall.applyWallpaper(wall.activeItem, "0.50,0.50")
                    }
                }
            }
        }
    }
}
