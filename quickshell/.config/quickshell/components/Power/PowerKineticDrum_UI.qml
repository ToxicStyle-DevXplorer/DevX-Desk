import QtQuick

Item {
    id: drumRoot
    required property var power

    readonly property int currentIndex: drumView.currentIndex
    readonly property int heroPx: Math.round(Math.max(52, Math.min(92, (width - 310) * 0.25, height * 0.135)))
    readonly property real halfH: Math.round(Math.min(height * 0.44, heroPx * 2.55))
    readonly property real cy: height * 0.5
    readonly property int tickLen: width < 600 ? 14 : 24
    readonly property int bracketH: Math.round(heroPx * 0.72)

    readonly property bool isShutdownActive: power.selectedAction.id === "poweroff"
    readonly property bool isConfirmingCurrent: power.isConfirming && power.confirmActionId === power.selectedAction.id
    readonly property color bracketColor: isConfirmingCurrent
                                          ? power.kCrimson
                                          : Qt.alpha(power.kInk, 0.40)

    function moveToIndex(idx) {
        if (idx < 0 || idx >= power.actions.length) return;
        if (drumView.currentIndex !== idx) drumView.currentIndex = idx;
    }

    function increment() {
        drumView.incrementCurrentIndex();
    }

    function decrement() {
        drumView.decrementCurrentIndex();
    }

    clip: true

    // Debounce timer so trackpad/mouse wheel steps cleanly one slot per notch
    property bool wheelLocked: false
    Timer {
        id: wheelLockTimer
        interval: 95
        repeat: false
        onTriggered: drumRoot.wheelLocked = false
    }

    WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: (event) => {
            event.accepted = true;
            if (drumRoot.wheelLocked) return;
            if (event.angleDelta.y === 0) return;
            drumRoot.wheelLocked = true;
            wheelLockTimer.restart();
            if (event.angleDelta.y < 0) drumView.incrementCurrentIndex();
            else drumView.decrementCurrentIndex();
        }
    }

    // Circular wrapping PathView (strict 01..06 order)
    PathView {
        id: drumView
        anchors.fill: parent
        model: drumRoot.power.actions
        pathItemCount: 6
        preferredHighlightBegin: 0.5
        preferredHighlightEnd: 0.5
        highlightRangeMode: PathView.StrictlyEnforceRange
        highlightMoveDuration: drumRoot.power.animMs
        snapMode: PathView.SnapToItem
        dragMargin: 40
        interactive: true
        clip: true

        onCurrentIndexChanged: drumRoot.power.selectIndex(drumView.currentIndex)

        path: Path {
            startX: drumView.width * 0.5
            startY: drumRoot.cy - drumRoot.halfH

            PathAttribute { name: "itemScale"; value: 0.36 }
            PathAttribute { name: "itemOpacity"; value: 0.12 }
            PathAttribute { name: "itemDist"; value: 3.0 }
            PathAttribute { name: "itemZ"; value: 1 }

            PathLine { x: drumView.width * 0.5; y: drumRoot.cy - drumRoot.halfH * 0.72 }
            PathPercent { value: 0.1667 }
            PathAttribute { name: "itemScale"; value: 0.45 }
            PathAttribute { name: "itemOpacity"; value: 0.20 }
            PathAttribute { name: "itemDist"; value: 2.0 }
            PathAttribute { name: "itemZ"; value: 4 }

            PathLine { x: drumView.width * 0.5; y: drumRoot.cy - drumRoot.halfH * 0.38 }
            PathPercent { value: 0.3333 }
            PathAttribute { name: "itemScale"; value: 0.65 }
            PathAttribute { name: "itemOpacity"; value: 0.42 }
            PathAttribute { name: "itemDist"; value: 1.0 }
            PathAttribute { name: "itemZ"; value: 10 }

            PathLine { x: drumView.width * 0.5; y: drumRoot.cy }
            PathPercent { value: 0.5 }
            PathAttribute { name: "itemScale"; value: 1.0 }
            PathAttribute { name: "itemOpacity"; value: 1.0 }
            PathAttribute { name: "itemDist"; value: 0.0 }
            PathAttribute { name: "itemZ"; value: 20 }

            PathLine { x: drumView.width * 0.5; y: drumRoot.cy + drumRoot.halfH * 0.38 }
            PathPercent { value: 0.6667 }
            PathAttribute { name: "itemScale"; value: 0.65 }
            PathAttribute { name: "itemOpacity"; value: 0.42 }
            PathAttribute { name: "itemDist"; value: 1.0 }
            PathAttribute { name: "itemZ"; value: 10 }

            PathLine { x: drumView.width * 0.5; y: drumRoot.cy + drumRoot.halfH * 0.72 }
            PathPercent { value: 0.8333 }
            PathAttribute { name: "itemScale"; value: 0.45 }
            PathAttribute { name: "itemOpacity"; value: 0.20 }
            PathAttribute { name: "itemDist"; value: 2.0 }
            PathAttribute { name: "itemZ"; value: 4 }

            PathLine { x: drumView.width * 0.5; y: drumRoot.cy + drumRoot.halfH }
            PathPercent { value: 1.0 }
            PathAttribute { name: "itemScale"; value: 0.36 }
            PathAttribute { name: "itemOpacity"; value: 0.12 }
            PathAttribute { name: "itemDist"; value: 3.0 }
            PathAttribute { name: "itemZ"; value: 1 }
        }

        delegate: Item {
            id: wordSlot
            required property var modelData
            required property int index

            readonly property real pScale: PathView.itemScale !== undefined ? PathView.itemScale : 1.0
            readonly property real pOpacity: PathView.itemOpacity !== undefined ? PathView.itemOpacity : 1.0
            readonly property real pDist: PathView.itemDist !== undefined ? PathView.itemDist : 0.0
            readonly property int pZ: PathView.itemZ !== undefined ? Math.round(PathView.itemZ) : 1

            width: wordTxt.implicitWidth + 16
            height: drumRoot.heroPx + 12
            scale: pScale
            opacity: pOpacity
            z: pZ
            transformOrigin: Item.Center

            Text {
                id: wordTxt
                anchors.centerIn: parent
                text: wordSlot.modelData.title
                font.family: drumRoot.power.fontDrum
                font.pixelSize: drumRoot.heroPx
                font.weight: Font.Bold
                font.letterSpacing: Math.round(drumRoot.heroPx * 0.02)
                color: wordSlot.pDist < 0.45
                       ? (wordSlot.modelData.id === "poweroff" ? drumRoot.power.kCrimson : drumRoot.power.kInk)
                       : drumRoot.power.kMuted
                Behavior on color {
                    ColorAnimation { duration: drumRoot.power.animMs; easing.type: Easing.OutCubic }
                }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (drumView.currentIndex === wordSlot.index) {
                        drumRoot.power.triggerAction(wordSlot.modelData);
                    } else {
                        drumView.currentIndex = wordSlot.index;
                    }
                }
            }
        }
    }

    // Static razor-sharp horizontal reticle framing the centered word
    Item {
        id: reticle
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.round(drumRoot.cy - height * 0.5)
        width: Math.min(parent.width, Math.round(drumRoot.heroPx * 8.4))
        height: drumRoot.bracketH
        z: 30

        // Left side: index counter + horizontal hairline + sharp '[' bracket
        Row {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            spacing: 10

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: drumRoot.power.selectedAction.num + " / 06"
                font.family: drumRoot.power.fontMono
                font.pixelSize: 11
                font.weight: Font.Medium
                font.letterSpacing: 1
                color: drumRoot.power.kMuted
            }

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: drumRoot.tickLen
                height: 1
                color: drumRoot.power.kOutline
            }

            // Sharp 0px '[' bracket
            Item {
                width: 8
                height: drumRoot.bracketH
                anchors.verticalCenter: parent.verticalCenter

                Rectangle {
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    width: 1
                    color: drumRoot.bracketColor
                    Behavior on color { ColorAnimation { duration: drumRoot.power.animMs; easing.type: Easing.OutCubic } }
                }
                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    height: 1
                    color: drumRoot.bracketColor
                    Behavior on color { ColorAnimation { duration: drumRoot.power.animMs; easing.type: Easing.OutCubic } }
                }
                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    height: 1
                    color: drumRoot.bracketColor
                    Behavior on color { ColorAnimation { duration: drumRoot.power.animMs; easing.type: Easing.OutCubic } }
                }
            }
        }

        // Right side: sharp ']' bracket + horizontal hairline + interactive prompt & guard track
        Row {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: 10

            // Sharp 0px ']' bracket
            Item {
                width: 8
                height: drumRoot.bracketH
                anchors.verticalCenter: parent.verticalCenter

                Rectangle {
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    width: 1
                    color: drumRoot.bracketColor
                    Behavior on color { ColorAnimation { duration: drumRoot.power.animMs; easing.type: Easing.OutCubic } }
                }
                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    height: 1
                    color: drumRoot.bracketColor
                    Behavior on color { ColorAnimation { duration: drumRoot.power.animMs; easing.type: Easing.OutCubic } }
                }
                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    height: 1
                    color: drumRoot.bracketColor
                    Behavior on color { ColorAnimation { duration: drumRoot.power.animMs; easing.type: Easing.OutCubic } }
                }
            }

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: drumRoot.tickLen
                height: 1
                color: drumRoot.power.kOutline
            }

            Item {
                id: promptWrap
                width: 112
                height: 30
                anchors.verticalCenter: parent.verticalCenter

                Column {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width
                    spacing: 5

                    Text {
                        width: parent.width
                        horizontalAlignment: Text.AlignRight
                        text: {
                            if (drumRoot.isConfirmingCurrent) {
                                return "[↵] CONFIRM · " + (drumRoot.power.confirmRemainingMs / 1000).toFixed(1) + "S";
                            }
                            if (drumRoot.power.selectedAction.destructive && drumRoot.power.requireConfirm) {
                                return "[↵] GUARD · " + drumRoot.power.confirmSec + "S";
                            }
                            return "[↵] EXECUTE";
                        }
                        font.family: drumRoot.power.fontMono
                        font.pixelSize: 11
                        font.weight: Font.Medium
                        font.letterSpacing: 1
                        color: (drumRoot.isConfirmingCurrent || (drumRoot.isShutdownActive && drumRoot.power.requireConfirm))
                               ? drumRoot.power.kCrimson
                               : (promptMa.containsMouse ? drumRoot.power.kInk : drumRoot.power.kMuted)
                        Behavior on color { ColorAnimation { duration: drumRoot.power.animMs; easing.type: Easing.OutCubic } }
                    }

                    // Razor-sharp 2px guard progress track — shown ONLY when user initiated confirmation
                    Rectangle {
                        visible: drumRoot.isConfirmingCurrent
                        width: parent.width
                        height: 2
                        radius: 0
                        color: Qt.alpha(drumRoot.power.kCrimson, 0.25)

                        Rectangle {
                            height: parent.height
                            width: parent.width * drumRoot.power.confirmProgress
                            radius: 0
                            color: drumRoot.power.kCrimson
                        }
                    }
                }

                MouseArea {
                    id: promptMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: drumRoot.power.triggerAction(drumRoot.power.selectedAction)
                }
            }
        }
    }
}
