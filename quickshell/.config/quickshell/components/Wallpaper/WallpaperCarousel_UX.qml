pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Effects

Item {
    id: root
    required property var wall

    Layout.fillWidth: true
    Layout.fillHeight: true

    property real lastOffset: 0.0
    property real rawVel: 0.0
    property real smoothVel: 0.0

    readonly property bool animOk: !wall.perfMode && !wall.reduceMotion && wall.durMul > 0

    // Нативный VSync FrameAnimation вместо 16ms Timer
    FrameAnimation {
        id: velDecayAnim
        running: root.wall.visible && Math.abs(root.smoothVel) > 0.002
        onTriggered: {
            const dt = Math.min(0.05, Math.max(0.004, frameTime));
            root.smoothVel *= Math.pow(0.84, dt * 60.0);
            if (Math.abs(root.smoothVel) <= 0.002) root.smoothVel = 0.0;
        }
    }

    function stepBy(delta: int): void {
        const count = wall.wallpapers ? wall.wallpapers.length : 0;
        if (count <= 0) return;
        let next = (wall.currentIndex + delta) % count;
        if (next < 0) next += count;
        wall.currentIndex = next;
    }

    function cyclePalette(delta: int): void {
        wall.cyclePalette(delta);
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: Math.round(10 * (root.wall.densK || 1.0))

        // 1. 3D COVERFLOW STAGE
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
                visible: !root.wall.wallpapers || root.wall.wallpapers.length === 0
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: root.wall.isScanning ? "SCANNING WALLPAPERS..." : "NO WALLPAPERS MATCH FILTER"
                    textFormat: Text.PlainText
                    color: root.wall.cSubtext
                    font.family: root.wall.fontUi
                    font.pixelSize: root.wall.fs(13)
                    font.weight: Font.Bold
                    font.letterSpacing: 1.2
                }
            }

            PathView {
                id: coverflow
                anchors.fill: parent
                visible: root.wall.wallpapers && root.wall.wallpapers.length > 0
                model: root.wall.wallpapers
                currentIndex: root.wall.currentIndex
                pathItemCount: Math.max(1, Math.min(5, root.wall.wallpapers ? root.wall.wallpapers.length : 1))
                preferredHighlightBegin: 0.5
                preferredHighlightEnd: 0.5
                highlightRangeMode: PathView.StrictlyEnforceRange
                snapMode: PathView.SnapOneItem
                dragMargin: width
                highlightMoveDuration: root.wall.reduceMotion ? 0 : root.wall.dur(280)

                onCurrentIndexChanged: {
                    if (currentIndex >= 0 && currentIndex !== root.wall.currentIndex) {
                        root.wall.currentIndex = currentIndex;
                    }
                }

                onOffsetChanged: {
                    const count = root.wall.wallpapers ? root.wall.wallpapers.length : 0;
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
                    if (!root.wall.reduceMotion) {
                        root.smoothVel = root.smoothVel * 0.55 + root.rawVel * 0.45;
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

                    PathLine { x: stage.width * 0.5; y: stage.height * 0.5 }
                    PathAttribute { name: "itemScale"; value: 1.0 }
                    PathAttribute { name: "itemZ"; value: 100 }
                    PathAttribute { name: "itemOpacity"; value: 1.0 }
                    PathAttribute { name: "itemAngle"; value: 0 }
                    PathAttribute { name: "itemBlur"; value: 0.0 }

                    PathLine { x: stage.width * 0.96; y: stage.height * 0.5 }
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
                    readonly property bool isFav: Boolean(modelData && modelData.path && root.wall.favoritePaths[modelData.path])
                    readonly property string boundWs: modelData ? root.wall.workspaceForPath(modelData.path) : ""
                    readonly property var resInfo: modelData ? root.wall.resolutionMeta(modelData.w, modelData.h) : ({ tag: "", color: root.wall.cSubtext })
                    readonly property string fileName: modelData ? (modelData._fileName || "") : ""
                    readonly property string thumbSrc: (modelData && !modelData.broken)
                                                       ? (modelData._fileUrl || ((modelData.thumbPath || !modelData.isVideo) ? ("file://" + (modelData.thumbPath || modelData.path)) : ""))
                                                       : ""
                    readonly property real whipTilt: root.wall.reduceMotion ? 0 : Math.max(-14, Math.min(14, root.smoothVel * 11.0))
                    readonly property real rgbShift: (!root.wall.perfMode && !root.wall.reduceMotion) ? Math.min(8.0, Math.abs(root.smoothVel) * 5.5) : 0.0

                    z: PathView.itemZ !== undefined ? PathView.itemZ : (isCenter ? 100 : 10)
                    opacity: PathView.itemOpacity !== undefined ? PathView.itemOpacity : 1.0
                    scale: pScale * (cardMouse.containsMouse && root.wall.hoverFx && !isCenter ? 1.04 : 1.0)

                    Behavior on scale {
                        enabled: root.animOk
                        NumberAnimation { duration: root.wall.dur(160); easing.type: root.wall.easeStd }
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
                        radius: root.wall.rad18
                        color: "#55000000"
                        visible: !root.wall.perfMode
                    }

                    // Ленивые RGB-рамки на GPU Translate
                    Loader {
                        anchors.fill: cardFrame
                        active: cardDelegate.rgbShift > 0.6
                        sourceComponent: Component {
                            Item {
                                Rectangle {
                                    anchors.fill: parent
                                    radius: root.wall.rad18
                                    color: "transparent"
                                    border.width: 2
                                    border.color: "#55FF3366"
                                    transform: Translate { x: -cardDelegate.rgbShift }
                                }
                                Rectangle {
                                    anchors.fill: parent
                                    radius: root.wall.rad18
                                    color: "transparent"
                                    border.width: 2
                                    border.color: "#5500E5FF"
                                    transform: Translate { x: cardDelegate.rgbShift }
                                }
                            }
                        }
                    }

                    Rectangle {
                        id: cardFrame
                        anchors.fill: parent
                        radius: root.wall.rad18
                        color: root.wall.cCard92
                        border.width: cardDelegate.isCenter ? 2 : 1
                        border.color: cardDelegate.isCenter ? root.wall.previewAccent : root.wall.cBorder

                        Rectangle {
                            id: cardMask
                            anchors.fill: parent
                            anchors.margins: cardDelegate.isCenter ? 2 : 1
                            radius: Math.max(4, cardFrame.radius - 2)
                            visible: false
                            layer.enabled: root.wall.visible && !root.wall.perfMode
                            layer.smooth: true
                        }

                        // Единый mediaSource (без дубля 960x600 Image!)
                        Item {
                            id: mediaSource
                            anchors.fill: parent
                            anchors.margins: cardDelegate.isCenter ? 2 : 1
                            visible: root.wall.perfMode
                            clip: root.wall.perfMode
                            layer.enabled: root.wall.visible && !root.wall.perfMode
                            layer.smooth: true

                            Image {
                                anchors.fill: parent
                                source: cardDelegate.thumbSrc
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                cache: true
                                sourceSize: Qt.size(720, 450)
                            }

                            Loader {
                                anchors.fill: parent
                                active: root.wall.visible && !root.wall.peekMode && cardDelegate.isCenter
                                        && Boolean(cardDelegate.modelData && cardDelegate.modelData.isAnimated && !cardDelegate.modelData.broken)
                                sourceComponent: Component {
                                    AnimatedImage {
                                        source: "file://" + cardDelegate.modelData.path
                                        fillMode: Image.PreserveAspectCrop
                                        playing: root.wall.visible && !root.wall.peekMode
                                        asynchronous: true
                                    }
                                }
                            }
                        }

                        Loader {
                            anchors.fill: mediaSource
                            active: root.wall.visible && !root.wall.perfMode && mediaSource.layer.enabled && cardMask.layer.enabled
                            sourceComponent: Component {
                                MultiEffect {
                                    source: mediaSource.layer.enabled ? mediaSource : null
                                    maskEnabled: cardMask.layer.enabled
                                    maskSource: cardMask.layer.enabled ? cardMask : null
                                    blurEnabled: !cardDelegate.isCenter && cardDelegate.pBlur > 0.05
                                    blur: Math.min(0.45, cardDelegate.pBlur * 0.35)
                                    blurMax: 16
                                }
                            }
                        }

                        Rectangle {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            anchors.margins: cardDelegate.isCenter ? 2 : 1
                            height: Math.round(54 * (root.wall.densK || 1.0))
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
                                radius: root.wall.rad7
                                color: "#B80A0D14"
                                border.width: 1
                                border.color: "#44FFFFFF"
                                Text {
                                    id: liveTxt
                                    anchors.centerIn: parent
                                    text: (cardDelegate.modelData && cardDelegate.modelData.isVideo) ? "VIDEO" : "ANIM"
                                    textFormat: Text.PlainText
                                    color: root.wall.previewAccent
                                    font.family: root.wall.fontUi
                                    font.pixelSize: root.wall.fs10
                                    font.weight: Font.Bold
                                }
                            }

                            Rectangle {
                                visible: cardDelegate.resInfo.tag !== ""
                                height: 22
                                width: resTxt.implicitWidth + 12
                                radius: root.wall.rad7
                                color: "#B80A0D14"
                                border.width: 1
                                border.color: "#33FFFFFF"
                                Text {
                                    id: resTxt
                                    anchors.centerIn: parent
                                    text: cardDelegate.resInfo.tag
                                    textFormat: Text.PlainText
                                    color: cardDelegate.resInfo.color
                                    font.family: root.wall.fontUi
                                    font.pixelSize: root.wall.fs10
                                    font.weight: Font.Bold
                                }
                            }

                            Rectangle {
                                visible: cardDelegate.boundWs !== ""
                                height: 22
                                width: wsTxt.implicitWidth + 12
                                radius: root.wall.rad7
                                color: root.wall.previewAccent
                                Text {
                                    id: wsTxt
                                    anchors.centerIn: parent
                                    text: "WS " + cardDelegate.boundWs
                                    textFormat: Text.PlainText
                                    color: root.wall.onAccent
                                    font.family: root.wall.fontUi
                                    font.pixelSize: root.wall.fs10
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
                            radius: root.wall.rad8
                            color: cardDelegate.isFav ? root.wall.previewAccent : "#B80A0D14"
                            border.width: 1
                            border.color: cardDelegate.isFav ? root.wall.previewAccent : "#33FFFFFF"
                            visible: cardDelegate.isCenter || cardDelegate.isFav || cardMouse.containsMouse

                            Text {
                                anchors.centerIn: parent
                                text: "\u2605"
                                textFormat: Text.PlainText
                                color: cardDelegate.isFav ? root.wall.onAccent : "#CBD5E1"
                                font.pixelSize: root.wall.fs(13)
                            }

                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: false
                                cursorShape: Qt.PointingHandCursor
                                onClicked: (mouse) => {
                                    mouse.accepted = true;
                                    root.wall.toggleFavorite(cardDelegate.modelData);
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
                                textFormat: Text.PlainText
                                color: "#F8FAFC"
                                font.family: root.wall.fontUi
                                font.pixelSize: root.wall.fs12
                                font.weight: Font.DemiBold
                                elide: Text.ElideMiddle
                            }

                            Text {
                                visible: Boolean(cardDelegate.modelData && cardDelegate.modelData.w > 0)
                                text: (cardDelegate.modelData ? (cardDelegate.modelData.w + "x" + cardDelegate.modelData.h) : "")
                                textFormat: Text.PlainText
                                color: "#CBD5E1"
                                font.family: root.wall.fontUi
                                font.pixelSize: root.wall.fs10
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
                                const nx = Math.max(0.05, Math.min(0.95, mouse.x / Math.max(1, width))).toFixed(2);
                                const ny = Math.max(0.05, Math.min(0.95, 1.0 - (mouse.y / Math.max(1, height)))).toFixed(2);
                                root.wall.applyWallpaper(cardDelegate.modelData, nx + "," + ny);
                            } else {
                                root.wall.currentIndex = cardDelegate.index;
                            }
                        }
                    }
                }
            }

            WheelHandler {
                id: wheelHandler
                property real accum: 0.0
                onWheel: (event) => {
                    const delta = Math.abs(event.angleDelta.x) > Math.abs(event.angleDelta.y)
                                  ? event.angleDelta.x : event.angleDelta.y;
                    if (delta === 0) return;
                    accum += delta;
                    if (Math.abs(accum) >= 90) {
                        const steps = accum > 0 ? -1 : 1;
                        accum = 0;
                        root.stepBy(steps);
                    }
                }
            }
        }

        // 2. ПЛАВАЮЩИЕ КАПСУЛЫ ПАЛИТРЫ И ДЕЙСТВИЙ
        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            Rectangle {
                Layout.preferredHeight: Math.round(40 * (root.wall.densK || 1.0))
                Layout.preferredWidth: paletteCapsuleRow.implicitWidth + 20
                radius: root.wall.r(20)
                color: root.wall.cCard85
                border.width: 1
                border.color: root.wall.cBorder

                Row {
                    id: paletteCapsuleRow
                    anchors.centerIn: parent
                    spacing: 6

                    Rectangle {
                        height: 24
                        width: autoTxt.implicitWidth + 14
                        radius: 12
                        color: root.wall.selectedAccentHex === "" ? root.wall.previewAccent : root.wall.cElev85
                        Text {
                            id: autoTxt
                            anchors.centerIn: parent
                            text: "AUTO"
                            textFormat: Text.PlainText
                            color: root.wall.selectedAccentHex === "" ? root.wall.onAccent : root.wall.cSubtext
                            font.family: root.wall.fontUi
                            font.pixelSize: root.wall.fs9
                            font.weight: Font.Bold
                        }
                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: false
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.wall.applySystemPalette("")
                        }
                    }

                    // Статичная модель 6 (0 пересозданий при листании)
                    Repeater {
                        model: 6
                        delegate: Rectangle {
                            id: capSw
                            required property int index
                            readonly property bool hasCol: index < root.wall.activePalette.length
                            readonly property string hexVal: hasCol ? String(root.wall.activePalette[index]) : "#000000"
                            readonly property bool isChosen: hasCol && root.wall.selectedAccentHex === hexVal
                            visible: hasCol
                            width: 18
                            height: 18
                            anchors.verticalCenter: parent.verticalCenter
                            radius: 9
                            color: hexVal
                            border.width: isChosen ? 2 : 1
                            border.color: isChosen ? root.wall.cText : "#44FFFFFF"
                            scale: isChosen ? 1.2 : 1.0
                            Behavior on scale {
                                enabled: root.animOk
                                NumberAnimation { duration: root.wall.dur(120); easing.type: root.wall.easeStd }
                            }
                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: false
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.wall.applySystemPalette(capSw.hexVal)
                            }
                        }
                    }

                    Rectangle {
                        width: 1; height: 16; anchors.verticalCenter: parent.verticalCenter
                        color: root.wall.cBorder
                    }

                    Rectangle {
                        height: 24
                        width: schemeTxt.implicitWidth + 14
                        radius: 12
                        color: root.wall.cElev85
                        Text {
                            id: schemeTxt
                            anchors.centerIn: parent
                            text: root.wall.matugenSchemes[root.wall.effectiveSchemeIndex].label
                            textFormat: Text.PlainText
                            color: root.wall.cText
                            font.family: root.wall.fontUi
                            font.pixelSize: root.wall.fs9
                            font.weight: Font.Bold
                        }
                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: false
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.wall.userOverrodeScheme = true;
                                root.wall.schemeIndex = (root.wall.schemeIndex + 1) % root.wall.matugenSchemes.length;
                                if (root.wall.activeItem) root.wall.applySystemPalette(root.wall.selectedAccentHex);
                            }
                        }
                    }

                    Rectangle {
                        height: 24
                        width: modeTxt.implicitWidth + 12
                        radius: 12
                        color: root.wall.cElev85
                        Text {
                            id: modeTxt
                            anchors.centerIn: parent
                            text: root.wall.matugenMode === "dark" ? "DARK" : "LIGHT"
                            textFormat: Text.PlainText
                            color: root.wall.cSubtext
                            font.family: root.wall.fontUi
                            font.pixelSize: root.wall.fs9
                            font.weight: Font.Bold
                        }
                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: false
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.wall.matugenMode = (root.wall.matugenMode === "dark") ? "light" : "dark";
                                if (root.wall.activeItem) root.wall.applySystemPalette(root.wall.selectedAccentHex);
                            }
                        }
                    }
                }
            }

            Item { Layout.fillWidth: true }

            Rectangle {
                Layout.preferredHeight: Math.round(40 * (root.wall.densK || 1.0))
                Layout.preferredWidth: actionCapsuleRow.implicitWidth + 20
                radius: root.wall.r(20)
                color: root.wall.cCard85
                border.width: 1
                border.color: root.wall.cBorder

                Row {
                    id: actionCapsuleRow
                    anchors.centerIn: parent
                    spacing: 6

                    Rectangle {
                        height: 24
                        width: wsTargetTxt.implicitWidth + 14
                        radius: 12
                        color: root.wall.targetWorkspace > 0 ? root.wall.glass(root.wall.previewAccent, 0.22) : root.wall.cElev85
                        Text {
                            id: wsTargetTxt
                            anchors.centerIn: parent
                            text: root.wall.targetWorkspace > 0 ? ("WS 0" + root.wall.targetWorkspace) : "ALL WS"
                            textFormat: Text.PlainText
                            color: root.wall.targetWorkspace > 0 ? root.wall.previewAccent : root.wall.cText
                            font.family: root.wall.fontUi
                            font.pixelSize: root.wall.fs9
                            font.weight: Font.Bold
                        }
                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: false
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            cursorShape: Qt.PointingHandCursor
                            onClicked: (mouse) => {
                                if (mouse.button === Qt.RightButton) {
                                    const bound = root.wall.activeItem ? root.wall.workspaceForPath(root.wall.activeItem.path) : "";
                                    if (bound !== "") root.wall.unbindWorkspace(bound);
                                } else {
                                    root.wall.targetWorkspace = (root.wall.targetWorkspace + 1) % 10;
                                }
                            }
                        }
                    }

                    Rectangle {
                        height: 24
                        width: fxTxt.implicitWidth + 14
                        radius: 12
                        color: root.wall.cElev85
                        Text {
                            id: fxTxt
                            anchors.centerIn: parent
                            text: "FX: " + root.wall.currentTransition.toUpperCase()
                            textFormat: Text.PlainText
                            color: root.wall.cSubtext
                            font.family: root.wall.fontUi
                            font.pixelSize: root.wall.fs9
                            font.weight: Font.Bold
                        }
                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: false
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.wall.transitionIndex = (root.wall.transitionIndex + 1) % root.wall.transitionEffects.length
                        }
                    }

                    Rectangle {
                        height: 24
                        width: fitTxt.implicitWidth + 12
                        radius: 12
                        color: root.wall.cElev85
                        visible: Boolean(root.wall.activeItem && !root.wall.activeItem.isVideo)
                        opacity: root.wall.isCropping ? 0.5 : 1.0
                        Text {
                            id: fitTxt
                            anchors.centerIn: parent
                            text: root.wall.isCropping ? "FIT..." : "FIT [C]"
                            textFormat: Text.PlainText
                            color: root.wall.cText
                            font.family: root.wall.fontUi
                            font.pixelSize: root.wall.fs9
                            font.weight: Font.Bold
                        }
                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: false
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.wall.cropToMonitor(root.wall.activeItem)
                        }
                    }

                    Rectangle {
                        id: delCap
                        readonly property bool isArmed: Boolean(root.wall.confirmDelete && root.wall.activeItem && root.wall.deleteTargetPath === root.wall.activeItem.path)
                        height: 24
                        width: delTxt.implicitWidth + 12
                        radius: 12
                        color: isArmed ? "#DC2626" : root.wall.cElev85
                        Text {
                            id: delTxt
                            anchors.centerIn: parent
                            text: delCap.isArmed ? "CONFIRM [X]" : "\uf1f8"
                            textFormat: Text.PlainText
                            color: delCap.isArmed ? "#FFFFFF" : "#F87171"
                            font.family: root.wall.fontUi
                            font.pixelSize: root.wall.fs10
                            font.weight: Font.Bold
                        }
                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: false
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.wall.requestDeleteWallpaper(root.wall.activeItem)
                        }
                    }

                    Rectangle {
                        height: 26
                        width: applyTxt.implicitWidth + 22
                        radius: 13
                        color: root.wall.previewAccent
                        Text {
                            id: applyTxt
                            anchors.centerIn: parent
                            text: "APPLY"
                            textFormat: Text.PlainText
                            color: root.wall.onAccent
                            font.family: root.wall.fontUi
                            font.pixelSize: root.wall.fs10
                            font.weight: Font.Bold
                            font.letterSpacing: 0.6
                        }
                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: false
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.wall.applyWallpaper(root.wall.activeItem, "0.50,0.50")
                        }
                    }
                }
            }
        }

        // 3. BEAT-CUT TIMELINE SCRUBBER С РИТМ-МЕТКАМИ
        Rectangle {
            id: timelineBar
            Layout.fillWidth: true
            Layout.preferredHeight: Math.round(32 * (root.wall.densK || 1.0))
            radius: root.wall.rad16
            color: root.wall.cCard85
            border.width: 1
            border.color: root.wall.cBorder
            visible: root.wall.wallpapers && root.wall.wallpapers.length > 0

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 14
                anchors.rightMargin: 14
                spacing: 12

                Text {
                    text: {
                        const total = root.wall.wallpapers ? root.wall.wallpapers.length : 0;
                        const cur = total > 0 ? (root.wall.currentIndex + 1) : 0;
                        return (cur < 10 ? "0" + cur : String(cur)) + " / " + (total < 10 ? "0" + total : String(total));
                    }
                    textFormat: Text.PlainText
                    color: root.wall.previewAccent
                    font.family: root.wall.fontUi
                    font.pixelSize: root.wall.fs10
                    font.weight: Font.Bold
                }

                Item {
                    id: scrubTrack
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    readonly property real curPos: (root.wall.wallpapers && root.wall.wallpapers.length > 1)
                                                   ? (root.wall.currentIndex / (root.wall.wallpapers.length - 1))
                                                   : 0.0
                    readonly property color tickDimCol: root.wall.glass(root.wall.cSubtext, 0.35)

                    Row {
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left
                        anchors.right: parent.right
                        spacing: Math.max(2, (width - 72) / 35)
                        clip: true
                        Repeater {
                            model: 36
                            delegate: Rectangle {
                                required property int index
                                readonly property real normPos: index / 35.0
                                width: 2
                                height: (index % 5 === 0) ? 14 : 7
                                anchors.verticalCenter: parent.verticalCenter
                                radius: 1
                                color: normPos <= scrubTrack.curPos ? root.wall.previewAccent : scrubTrack.tickDimCol
                            }
                        }
                    }

                    Rectangle {
                        id: scrubHandle
                        anchors.verticalCenter: parent.verticalCenter
                        width: 6
                        height: 18
                        radius: 3
                        color: root.wall.previewAccent
                        border.width: 1
                        border.color: root.wall.onAccent
                        transform: Translate {
                            x: (root.wall.wallpapers && root.wall.wallpapers.length > 1)
                               ? Math.max(0, Math.min(scrubTrack.width - scrubHandle.width, (scrubTrack.width - scrubHandle.width) * scrubTrack.curPos))
                               : (scrubTrack.width - scrubHandle.width) * 0.5
                        }
                    }

                    MouseArea {
                        id: scrubMouse
                        anchors.fill: parent
                        hoverEnabled: false
                        cursorShape: Qt.PointingHandCursor
                        function seekAt(mx: real): void {
                            const total = root.wall.wallpapers ? root.wall.wallpapers.length : 0;
                            if (total <= 1) return;
                            const ratio = Math.max(0, Math.min(1, mx / Math.max(1, width)));
                            const idx = Math.round(ratio * (total - 1));
                            if (idx !== root.wall.currentIndex) root.wall.currentIndex = idx;
                        }
                        onPressed: (mouse) => seekAt(mouse.x)
                        onPositionChanged: (mouse) => { if (pressed) seekAt(mouse.x); }
                    }
                }
            }
        }
    }
}
