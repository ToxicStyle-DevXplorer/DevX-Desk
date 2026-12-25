pragma ComponentBehavior: Bound
import QtQuick

Item {
    id: drumRoot

    required property var power

    function increment(): void {
        drumView.incrementCurrentIndex();
    }

    function decrement(): void {
        drumView.decrementCurrentIndex();
    }

    function moveToIndex(idx: int): void {
        if (idx >= 0 && idx < drumView.count && drumView.currentIndex !== idx) {
            drumView.currentIndex = idx;
        }
    }

    readonly property int centerY: Math.round(height * 0.50)
    readonly property int slotH: Math.round(Math.max(82, Math.min(118, height * 0.165)))
    readonly property int leftGutter: Math.round(Math.max(36, Math.min(92, width * 0.08)))
    readonly property int baseFontPx: Math.round(Math.max(54, Math.min(92, width * 0.115)))
    readonly property bool isDestructiveSel: !!(power.selectedAction && power.selectedAction.destructive)
    readonly property color reticleColor: isDestructiveSel ? power.cDanger : power.cAccent

    // Top-left DevX session badge (compact pill)
    Row {
        id: topLeftMeta
        anchors.left: parent.left
        anchors.leftMargin: drumRoot.leftGutter
        anchors.top: parent.top
        spacing: 8
        z: 15

        Rectangle {
            height: 24
            width: hostLabelTxt.implicitWidth + 16
            radius: drumRoot.power.rad8
            color: drumRoot.power.cTileBg
            border.width: 1
            border.color: drumRoot.power.cHairline

            Text {
                id: hostLabelTxt
                anchors.centerIn: parent
                text: drumRoot.power.userHostLabel
                textFormat: Text.PlainText
                font.family: drumRoot.power.fontMono
                font.pixelSize: 11
                font.weight: Font.Medium
                color: drumRoot.power.cText
            }
        }

        Rectangle {
            height: 24
            width: uptimeLabelTxt.implicitWidth + 16
            radius: drumRoot.power.rad8
            color: drumRoot.power.cTileBg
            border.width: 1
            border.color: drumRoot.power.cHairline

            Text {
                id: uptimeLabelTxt
                anchors.centerIn: parent
                text: drumRoot.power.uptimeLabel
                textFormat: Text.PlainText
                font.family: drumRoot.power.fontMono
                font.pixelSize: 11
                font.weight: Font.Medium
                color: drumRoot.power.cTextDim
            }
        }
    }

    // Center Focus Reticle ([  ] brackets & action meta)
    Item {
        id: focusReticle
        x: 0
        y: Math.round(drumRoot.centerY - drumRoot.slotH * 0.5)
        width: drumRoot.width
        height: drumRoot.slotH
        z: 20

        // Subtle DevX highlight band behind focused drum item
        Rectangle {
            x: drumRoot.leftGutter - 18
            width: Math.min(drumRoot.width - drumRoot.leftGutter + 10, 480)
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            anchors.topMargin: 6
            anchors.bottomMargin: 6
            radius: drumRoot.power.rad10
            color: drumRoot.isDestructiveSel ? drumRoot.power.cDanger16 : drumRoot.power.cAccent14
            border.width: 1
            border.color: Qt.alpha(drumRoot.reticleColor, 0.32)

            Behavior on color {
                enabled: drumRoot.power.animMs > 0
                ColorAnimation { duration: drumRoot.power.animMs; easing.type: Easing.OutCubic }
            }
        }

        // Left bracket [
        Item {
            x: drumRoot.leftGutter - 18
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            anchors.topMargin: 6
            anchors.bottomMargin: 6
            width: 12

            Rectangle {
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: 2
                radius: 1
                color: drumRoot.reticleColor
            }
            Rectangle {
                anchors.left: parent.left
                anchors.top: parent.top
                width: 10
                height: 2
                radius: 1
                color: drumRoot.reticleColor
            }
            Rectangle {
                anchors.left: parent.left
                anchors.bottom: parent.bottom
                width: 10
                height: 2
                radius: 1
                color: drumRoot.reticleColor
            }
        }

        // Subtle horizontal alignment guide
        Rectangle {
            anchors.left: parent.left
            anchors.leftMargin: drumRoot.leftGutter
            anchors.right: parent.right
            anchors.rightMargin: 12
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 6
            height: 1
            color: drumRoot.power.cHairline
        }

        // Index pill & action prompt aligned on right side of reticle
        Row {
            anchors.right: parent.right
            anchors.rightMargin: 16
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8

            Rectangle {
                height: 24
                width: idxPillTxt.implicitWidth + 14
                radius: drumRoot.power.rad6
                color: drumRoot.power.cTileBg
                border.width: 1
                border.color: drumRoot.power.cHairline
                anchors.verticalCenter: parent.verticalCenter

                Text {
                    id: idxPillTxt
                    anchors.centerIn: parent
                    text: (drumRoot.power.selectedAction ? drumRoot.power.selectedAction.num : "01") + " / 06"
                    textFormat: Text.PlainText
                    font.family: drumRoot.power.fontMono
                    font.pixelSize: 11
                    font.weight: Font.DemiBold
                    font.letterSpacing: 1
                    color: drumRoot.power.cTextDim
                }
            }

            Rectangle {
                height: 24
                width: promptPillTxt.implicitWidth + 16
                radius: drumRoot.power.rad6
                color: drumRoot.power.isConfirming
                       ? drumRoot.power.cDanger
                       : (drumRoot.isDestructiveSel ? drumRoot.power.cDanger16 : drumRoot.power.cAccent14)
                border.width: 1
                border.color: drumRoot.power.isConfirming
                              ? drumRoot.power.cDanger
                              : Qt.alpha(drumRoot.reticleColor, 0.45)
                anchors.verticalCenter: parent.verticalCenter

                Text {
                    id: promptPillTxt
                    anchors.centerIn: parent
                    text: drumRoot.power.isConfirming
                          ? ("↵ CONFIRM " + Math.ceil(drumRoot.power.confirmRemainingMs / 1000.0) + "S")
                          : (drumRoot.isDestructiveSel && drumRoot.power.requireConfirm ? "↵ GUARD" : "↵ EXECUTE")
                    textFormat: Text.PlainText
                    font.family: drumRoot.power.fontMono
                    font.pixelSize: 11
                    font.weight: Font.Bold
                    font.letterSpacing: 1
                    color: drumRoot.power.isConfirming
                           ? drumRoot.power.cOnAccent
                           : drumRoot.reticleColor
                }
            }
        }

        // Click Guard 2px progress line along bottom of reticle
        Rectangle {
            visible: drumRoot.power.isConfirming
            anchors.left: parent.left
            anchors.leftMargin: drumRoot.leftGutter - 18
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 6
            height: 2
            radius: 1
            width: Math.round(Math.max(0, Math.min(drumRoot.width - drumRoot.leftGutter + 10, 480) * drumRoot.power.confirmProgress))
            color: drumRoot.power.cDanger
        }
    }

    // Circular Vertical PathView Kinetic Drum (01..06)
    PathView {
        id: drumView
        anchors.fill: parent
        model: drumRoot.power.actions
        pathItemCount: 5
        preferredHighlightBegin: 0.5
        preferredHighlightEnd: 0.5
        highlightRangeMode: PathView.StrictlyEnforceRange
        highlightMoveDuration: drumRoot.power.animMs > 0 ? 150 : 0
        dragMargin: 120
        interactive: true
        flickDeceleration: 1800
        snapMode: PathView.SnapToItem

        Component.onCompleted: currentIndex = drumRoot.power.currentIndex

        onCurrentIndexChanged: {
            if (currentIndex >= 0 && currentIndex < drumRoot.power.actions.length) {
                drumRoot.power.selectIndex(currentIndex);
            }
        }

        Connections {
            target: drumRoot.power
            function onCurrentIndexChanged(): void {
                if (drumView.currentIndex !== drumRoot.power.currentIndex) {
                    drumView.currentIndex = drumRoot.power.currentIndex;
                }
            }
        }

        path: Path {
            startX: drumRoot.width * 0.5
            startY: drumRoot.centerY - drumRoot.slotH * 2.5

            PathAttribute { name: "itemOpacity"; value: 0.0 }
            PathAttribute { name: "itemScale"; value: 0.72 }

            PathLine {
                x: drumRoot.width * 0.5
                y: drumRoot.centerY - drumRoot.slotH * 1.15
            }
            PathAttribute { name: "itemOpacity"; value: 0.34 }
            PathAttribute { name: "itemScale"; value: 0.86 }

            PathLine {
                x: drumRoot.width * 0.5
                y: drumRoot.centerY
            }
            PathAttribute { name: "itemOpacity"; value: 1.0 }
            PathAttribute { name: "itemScale"; value: 1.0 }

            PathLine {
                x: drumRoot.width * 0.5
                y: drumRoot.centerY + drumRoot.slotH * 1.15
            }
            PathAttribute { name: "itemOpacity"; value: 0.34 }
            PathAttribute { name: "itemScale"; value: 0.86 }

            PathLine {
                x: drumRoot.width * 0.5
                y: drumRoot.centerY + drumRoot.slotH * 2.5
            }
            PathAttribute { name: "itemOpacity"; value: 0.0 }
            PathAttribute { name: "itemScale"; value: 0.72 }
        }

        delegate: Item {
            id: drumDel
            required property var modelData
            required property int index

            width: drumView.width
            height: drumRoot.slotH

            readonly property bool isCurrent: PathView.isCurrentItem
            readonly property bool isConfirmTarget: drumRoot.power.confirmActionId === modelData.id
            readonly property real pOpacity: PathView.itemOpacity !== undefined ? PathView.itemOpacity : 1.0
            readonly property real pScale: PathView.itemScale !== undefined ? PathView.itemScale : 1.0

            opacity: pOpacity
            z: isCurrent ? 10 : 1

            Row {
                anchors.left: parent.left
                anchors.leftMargin: drumRoot.leftGutter
                anchors.verticalCenter: parent.verticalCenter
                spacing: 16
                scale: drumDel.pScale
                transformOrigin: Item.Left

                // Monospace index 01..06
                Text {
                    text: drumDel.modelData.num
                    textFormat: Text.PlainText
                    font.family: drumRoot.power.fontMono
                    font.pixelSize: 13
                    font.weight: drumDel.isCurrent ? Font.Bold : Font.Medium
                    font.letterSpacing: 1
                    color: drumDel.isConfirmTarget
                           ? drumRoot.power.cDanger
                           : (drumDel.isCurrent
                              ? (drumDel.modelData.destructive ? drumRoot.power.cDanger : drumRoot.power.cAccent)
                              : drumRoot.power.cTextDim)
                    anchors.verticalCenter: parent.verticalCenter
                    width: 24
                }

                // Giant Condensed Kinetic Action Word
                Text {
                    text: drumDel.modelData.title
                    textFormat: Text.PlainText
                    font.family: drumRoot.power.fontDrum
                    font.pixelSize: drumRoot.baseFontPx
                    font.weight: drumDel.isCurrent ? Font.Black : Font.DemiBold
                    font.letterSpacing: 1.5
                    color: drumDel.isConfirmTarget
                           ? drumRoot.power.cDanger
                           : (drumDel.isCurrent
                              ? (drumDel.modelData.destructive ? drumRoot.power.cDanger : drumRoot.power.cText)
                              : drumRoot.power.cTextDim)
                    anchors.verticalCenter: parent.verticalCenter

                    Behavior on color {
                        enabled: drumRoot.power.animMs > 0
                        ColorAnimation { duration: drumRoot.power.animMs; easing.type: Easing.OutCubic }
                    }
                }

                // Compact hotkey badge on focused row
                Rectangle {
                    visible: drumDel.isCurrent
                    height: 22
                    width: hkTxt.implicitWidth + 12
                    radius: drumRoot.power.rad6
                    color: drumRoot.power.cTileBg
                    border.width: 1
                    border.color: drumRoot.power.cHairline
                    anchors.verticalCenter: parent.verticalCenter

                    Text {
                        id: hkTxt
                        anchors.centerIn: parent
                        text: drumDel.modelData.hotkey
                        textFormat: Text.PlainText
                        font.family: drumRoot.power.fontMono
                        font.pixelSize: 11
                        font.weight: Font.Bold
                        color: drumRoot.power.cTextDim
                    }
                }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (drumDel.isCurrent) {
                        drumRoot.power.triggerAction(drumDel.modelData);
                    } else {
                        drumView.currentIndex = drumDel.index;
                    }
                }
            }
        }
    }

    // Smooth mouse-wheel stepping anywhere over the drum
    WheelHandler {
        id: drumWheel
        property int accum: 0
        onWheel: (ev) => {
            accum += ev.angleDelta.y;
            if (accum >= 90) {
                drumView.decrementCurrentIndex();
                accum = 0;
            } else if (accum <= -90) {
                drumView.incrementCurrentIndex();
                accum = 0;
            }
        }
    }

    // Bottom-left quiet hotkey hint strip
    Row {
        anchors.left: parent.left
        anchors.leftMargin: drumRoot.leftGutter
        anchors.bottom: parent.bottom
        spacing: 12
        z: 15

        Text {
            text: "↑↓ SELECT · ↵ RUN · L/S/E/R/B/P · C COFFEE · 1-4 TABS · SPACE PEEK · ESC"
            textFormat: Text.PlainText
            font.family: drumRoot.power.fontMono
            font.pixelSize: 10
            font.weight: Font.Medium
            font.letterSpacing: 0.7
            color: drumRoot.power.cTextDim
        }
    }
}
