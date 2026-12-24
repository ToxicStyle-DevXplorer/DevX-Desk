import QtQuick
import Quickshell
import Quickshell.Wayland
import "../../theme"

PanelWindow {
    id: rulerWin

    property bool active: false
    signal rulerClosed()
    signal measured(int w, int h, int dx, int dy, real angle)

    property bool dragging: false
    property real x0: 0
    property real y0: 0
    property real x1: 0
    property real y1: 0
    property real mx: 0
    property real my: 0

    readonly property int dx: Math.round(x1 - x0)
    readonly property int dy: Math.round(y1 - y0)
    readonly property int rw: Math.abs(dx)
    readonly property int rh: Math.abs(dy)
    readonly property real dist: Math.sqrt(dx * dx + dy * dy)
    readonly property real angle: Math.atan2(dy, dx) * 180.0 / Math.PI
    readonly property bool hasSelection: rw > 0 || rh > 0

    visible: active
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }

    // Deliberately NOT listed in quickshell-blur so pixel edges stay razor sharp
    WlrLayershell.namespace: "devx-screen-ruler"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: active ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.exclusionMode: ExclusionMode.Ignore

    function closeRuler() {
        dragging = false;
        rulerClosed();
    }

    function commitMeasurement() {
        if (hasSelection) {
            measured(rw, rh, dx, dy, angle);
        }
        closeRuler();
    }

    Item {
        anchors.fill: parent
        focus: rulerWin.active
        Keys.onEscapePressed: rulerWin.closeRuler()
        Keys.onReturnPressed: rulerWin.commitMeasurement()
        Keys.onEnterPressed: rulerWin.commitMeasurement()

        // Slight tint to make pixel lines crisp over light & dark windows
        Rectangle {
            anchors.fill: parent
            color: Qt.rgba(0, 0, 0, 0.14)
        }

        // Full-screen crosshair guides
        Rectangle {
            x: 0; y: Math.round(rulerWin.my)
            width: parent.width; height: 1
            color: Qt.alpha(Theme.uiAccent, 0.45)
        }
        Rectangle {
            x: Math.round(rulerWin.mx); y: 0
            width: 1; height: parent.height
            color: Qt.alpha(Theme.uiAccent, 0.45)
        }

        // Selection box + diagonal vector
        Canvas {
            id: rulerCanvas
            anchors.fill: parent
            onPaint: {
                const ctx = getContext("2d");
                ctx.clearRect(0, 0, width, height);
                if (!rulerWin.hasSelection) return;
                const rx = Math.min(rulerWin.x0, rulerWin.x1);
                const ry = Math.min(rulerWin.y0, rulerWin.y1);
                const rw = Math.abs(rulerWin.x1 - rulerWin.x0);
                const rh = Math.abs(rulerWin.y1 - rulerWin.y0);

                ctx.fillStyle = Qt.alpha(Theme.uiAccent, 0.16);
                ctx.fillRect(rx, ry, rw, rh);

                ctx.strokeStyle = Theme.uiAccent;
                ctx.lineWidth = 1.5;
                ctx.strokeRect(rx + 0.5, ry + 0.5, rw, rh);

                ctx.beginPath();
                ctx.setLineDash([5, 4]);
                ctx.moveTo(rulerWin.x0, rulerWin.y0);
                ctx.lineTo(rulerWin.x1, rulerWin.y1);
                ctx.stroke();
                ctx.setLineDash([]);
            }
        }

        // Readout HUD chip
        Rectangle {
            x: Math.max(12, Math.min(parent.width - width - 12, Math.round(rulerWin.mx + 18)))
            y: Math.max(12, Math.min(parent.height - height - 12, Math.round(rulerWin.my + 18)))
            width: hudTxt.implicitWidth + 20
            height: 30
            radius: 6
            color: Qt.alpha("#111216", 0.90)
            border.width: 1
            border.color: Theme.uiAccent

            Text {
                id: hudTxt
                anchors.centerIn: parent
                text: rulerWin.hasSelection
                      ? (rulerWin.rw + " × " + rulerWin.rh + " px  |  dx " + rulerWin.dx + "  dy " + rulerWin.dy + "  |  " + rulerWin.dist.toFixed(1) + " px  " + rulerWin.angle.toFixed(1) + "°")
                      : ("(" + Math.round(rulerWin.mx) + ", " + Math.round(rulerWin.my) + ") · Drag to measure · Esc/RMB close")
                font.family: Theme.uiFontMono
                font.pixelSize: 11
                font.bold: true
                color: "#F3F3F6"
            }
        }

        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.CrossCursor
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onPressed: (mouse) => {
                if (mouse.button === Qt.RightButton) {
                    rulerWin.closeRuler();
                    return;
                }
                rulerWin.dragging = true;
                rulerWin.x0 = mouse.x;
                rulerWin.y0 = mouse.y;
                rulerWin.x1 = mouse.x;
                rulerWin.y1 = mouse.y;
                rulerCanvas.requestPaint();
            }
            onPositionChanged: (mouse) => {
                rulerWin.mx = mouse.x;
                rulerWin.my = mouse.y;
                if (rulerWin.dragging) {
                    rulerWin.x1 = mouse.x;
                    rulerWin.y1 = mouse.y;
                    rulerCanvas.requestPaint();
                }
            }
            onReleased: (mouse) => {
                if (mouse.button === Qt.LeftButton && rulerWin.dragging) {
                    rulerWin.dragging = false;
                    rulerWin.x1 = mouse.x;
                    rulerWin.y1 = mouse.y;
                    rulerCanvas.requestPaint();
                    if (rulerWin.hasSelection) {
                        rulerWin.measured(rulerWin.rw, rulerWin.rh, rulerWin.dx, rulerWin.dy, rulerWin.angle);
                    }
                }
            }
        }
    }
}
