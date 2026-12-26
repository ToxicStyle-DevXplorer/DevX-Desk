pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell.Wayland

Item {
    id: dragGhost
    required property var host

    visible: host.visible && host.draggedAddress !== "" && host.draggedClientData !== null
    readonly property var ghostToplevel: host.draggedClientData ? (host.waylandByAddr[host.draggedClientData._addrClean] || null) : null
    readonly property color ghostAccent: (host.draggedClientData && host.draggedClientData._accent !== "")
        ? host.draggedClientData._accent : host.cYamanote
    readonly property bool hasPreview: !host.perfMode && ghostToplevel !== null

    width: Math.max(120, Math.round(host.dragGhostW))
    height: Math.max(hasPreview ? 76 : 56, Math.round(host.dragGhostH))
    z: 500

    readonly property bool wobbleActive: visible && host.fxHeavy
    readonly property real targetSkewX: wobbleActive ? Math.max(-0.22, Math.min(0.22, -host.dragVelX * 0.010)) : 0.0
    readonly property real targetSkewY: wobbleActive ? Math.max(-0.22, Math.min(0.22, -host.dragVelY * 0.010)) : 0.0
    property real animSkewX: targetSkewX
    property real animSkewY: targetSkewY
    Behavior on animSkewX { enabled: dragGhost.host.fxHeavy; SpringAnimation { spring: 3.5; damping: 0.26 } }
    Behavior on animSkewY { enabled: dragGhost.host.fxHeavy; SpringAnimation { spring: 3.5; damping: 0.26 } }

    readonly property real velMag: wobbleActive ? Math.hypot(host.dragVelX, host.dragVelY) : 0.0
    readonly property real axisBias: (velMag > 0.4) ? ((Math.abs(host.dragVelX) - Math.abs(host.dragVelY)) / velMag) : 0.0
    readonly property real stretchAmt: wobbleActive ? Math.min(0.15, velMag * 0.006) : 0.0
    readonly property real targetScaleX: wobbleActive ? (1.0 + axisBias * stretchAmt) : 1.0
    readonly property real targetScaleY: wobbleActive ? (1.0 - axisBias * stretchAmt * 0.70) : 1.0
    property real animScaleX: targetScaleX
    property real animScaleY: targetScaleY
    Behavior on animScaleX { enabled: dragGhost.host.fxHeavy; SpringAnimation { spring: 3.5; damping: 0.26 } }
    Behavior on animScaleY { enabled: dragGhost.host.fxHeavy; SpringAnimation { spring: 3.5; damping: 0.26 } }

    transform: [
        Translate {
            x: Math.round(dragGhost.host.dragCursorX - dragGhost.width / 2)
            y: Math.round(dragGhost.host.dragCursorY - dragGhost.height / 2)
        },
        Matrix4x4 {
            matrix: Qt.matrix4x4(
                1, dragGhost.animSkewX, 0, -dragGhost.animSkewX * dragGhost.height * 0.5,
                dragGhost.animSkewY, 1, 0, -dragGhost.animSkewY * dragGhost.width * 0.5,
                0, 0, 1, 0,
                0, 0, 0, 1
            )
        },
        Scale {
            origin.x: dragGhost.width / 2
            origin.y: dragGhost.height / 2
            xScale: 1.04 * dragGhost.animScaleX
            yScale: 1.04 * dragGhost.animScaleY
        }
    ]

    // Запаздывающий эластичный контур (Jelly Edge Frame, GPU Translate + кэш velMag)
    Rectangle {
        id: jellyFrame
        visible: dragGhost.visible && dragGhost.host.fxHeavy
        readonly property real lagX: dragGhost.visible ? Math.max(-18, Math.min(18, -dragGhost.host.dragVelX * 0.5)) : 0
        readonly property real lagY: dragGhost.visible ? Math.max(-18, Math.min(18, -dragGhost.host.dragVelY * 0.5)) : 0
        readonly property real morphR: dragGhost.host.rad16 + (dragGhost.visible ? Math.min(12, dragGhost.velMag * 0.32) : 0)

        x: -4
        y: -4
        width: dragGhost.width + 8
        height: dragGhost.height + 8
        radius: morphR
        color: Qt.alpha(dragGhost.ghostAccent, 0.16)
        border.width: 2
        border.color: Qt.alpha(dragGhost.ghostAccent, 0.85)
        z: -1

        transform: Translate {
            x: jellyFrame.lagX
            y: jellyFrame.lagY
            Behavior on x { enabled: dragGhost.host.fxHeavy; SpringAnimation { spring: 3.5; damping: 0.26 } }
            Behavior on y { enabled: dragGhost.host.fxHeavy; SpringAnimation { spring: 3.5; damping: 0.26 } }
        }
        Behavior on radius { enabled: dragGhost.host.fxHeavy; SpringAnimation { spring: 3.5; damping: 0.26 } }
    }

    Rectangle {
        anchors.fill: parent
        radius: dragGhost.host.rad14
        color: dragGhost.host.cBg95
        border.width: 2
        border.color: dragGhost.host.hoveredTargetAddr !== "" ? "#00F5D4" : dragGhost.ghostAccent

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 8
            spacing: 6

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Rectangle {
                    Layout.preferredWidth: 28; Layout.preferredHeight: 28; radius: 14
                    color: dragGhost.ghostAccent
                    Text {
                        anchors.fill: parent
                        horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                        text: dragGhost.host.draggedClientData ? dragGhost.host.draggedClientData._glyph : ""
                        textFormat: Text.PlainText
                        font.family: dragGhost.host.fontMono; font.pixelSize: 12; color: "#101114"
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1
                    Text {
                        Layout.fillWidth: true
                        text: dragGhost.host.draggedClientData ? (dragGhost.host.draggedClientData.title || dragGhost.host.draggedClientData.class) : ""
                        textFormat: Text.PlainText
                        font.family: dragGhost.host.fontUi; font.pixelSize: dragGhost.host.fs11; font.bold: true
                        color: dragGhost.host.cText
                        elide: Text.ElideRight
                    }
                    Text {
                        Layout.fillWidth: true
                        text: dragGhost.host.hoveredTargetAddr !== ""
                            ? (dragGhost.host.ctrlPressedDuringDrag ? "SPLIT WITH TARGET WINDOW" : "EXPAND OVER TARGET WINDOW")
                            : (dragGhost.host.hoveredWsId > 0
                                ? ("ROUTE -> JY-0" + dragGhost.host.hoveredWsId + " (" + dragGhost.host.transitWaypoints.length + " HOPS)")
                                : "DROP ON STATION OR WINDOW")
                        textFormat: Text.PlainText
                        font.family: dragGhost.host.fontMono; font.pixelSize: 8; font.bold: true
                        color: dragGhost.host.hoveredTargetAddr !== "" ? "#00F5D4" : dragGhost.host.cYamanote
                        elide: Text.ElideRight
                    }
                }
            }

            Rectangle {
                visible: dragGhost.hasPreview
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: dragGhost.host.rad8
                color: "#0b0d11"
                clip: true

                ScreencopyView {
                    anchors.fill: parent
                    captureSource: dragGhost.visible ? dragGhost.ghostToplevel : null
                    live: false
                    paintCursor: false
                    constraintSize: Qt.size(Math.max(100, dragGhost.width - 16), Math.max(52, dragGhost.height - 52))
                }
            }
        }
    }
}
