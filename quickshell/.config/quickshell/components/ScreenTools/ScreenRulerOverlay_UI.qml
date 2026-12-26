pragma ComponentBehavior: Bound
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
    property bool _emittedOnRelease: false
    property real x0: 0
    property real y0: 0
    property real x1: 0
    property real y1: 0
    property real mx: 0
    property real my: 0

    readonly property color cAccent: Theme.uiAccent
    readonly property color cGuide: Qt.alpha(Theme.uiAccent, 0.45)
    readonly property color cSelFill: Qt.alpha(Theme.uiAccent, 0.16)
    readonly property color cHudBg: Qt.alpha("#111216", 0.90)

    readonly property real dpr: Math.max(1.0, Screen.devicePixelRatio || 1.0)
    readonly property int rx: Math.round(Math.min(x0, x1))
    readonly property int ry: Math.round(Math.min(y0, y1))
    readonly property int dx: Math.round(x1 - x0)
    readonly property int dy: Math.round(y1 - y0)
    readonly property int rw: Math.abs(dx)
    readonly property int rh: Math.abs(dy)
    readonly property int pxDx: Math.round((x1 - x0) * dpr)
    readonly property int pxDy: Math.round((y1 - y0) * dpr)
    readonly property int pxW: Math.abs(pxDx)
    readonly property int pxH: Math.abs(pxDy)
    readonly property real dist: Math.sqrt(pxDx * pxDx + pxDy * pxDy)
    readonly property real angle: Math.atan2(pxDy, pxDx) * 180.0 / Math.PI
    readonly property bool hasSelection: rw > 0 || rh > 0

    visible: active
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }

    // Deliberately NOT listed in quickshell-blur so pixel edges stay razor sharp
    WlrLayershell.namespace: "devx-screen-ruler"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: active ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.exclusionMode: ExclusionMode.Ignore

    onActiveChanged: {
        if (active) {
            dragging = false;
            _emittedOnRelease = false;
            x0 = 0; y0 = 0; x1 = 0; y1 = 0;
            Qt.callLater(() => { if (rulerWin.active) rulerKeyItem.forceActiveFocus(); });
        }
    }

    function closeRuler(): void {
        dragging = false;
        rulerClosed();
    }

    function commitMeasurement(): void {
        if (hasSelection && !_emittedOnRelease) {
            measured(pxW, pxH, pxDx, pxDy, angle);
        }
        closeRuler();
    }

    function applyPoint(px: real, py: real, shiftHeld: bool): void {
        if (shiftHeld) {
            let adx = Math.abs(px - x0);
            let ady = Math.abs(py - y0);
            if (adx > ady * 2.0) {
                x1 = px;
                y1 = y0;
            } else if (ady > adx * 2.0) {
                x1 = x0;
                y1 = py;
            } else {
                let d = Math.max(adx, ady);
                x1 = x0 + (px >= x0 ? d : -d);
                y1 = y0 + (py >= y0 ? d : -d);
            }
        } else {
            x1 = px;
            y1 = py;
        }
    }

    Item {
        id: rulerKeyItem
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

        // Full-screen GPU crosshair guides (Translate -> 0 layout/geometry recalc)
        Rectangle {
            x: 0; y: 0
            width: rulerKeyItem.width; height: 1
            color: rulerWin.cGuide
            transform: Translate { y: Math.round(rulerWin.my) }
        }
        Rectangle {
            x: 0; y: 0
            width: 1; height: rulerKeyItem.height
            color: rulerWin.cGuide
            transform: Translate { x: Math.round(rulerWin.mx) }
        }

        // Pure GPU selection box (fill + crisp border)
        Rectangle {
            visible: rulerWin.hasSelection
            x: rulerWin.rx
            y: rulerWin.ry
            width: Math.max(1, rulerWin.rw)
            height: Math.max(1, rulerWin.rh)
            color: rulerWin.cSelFill
            border.width: 1.5
            border.color: rulerWin.cAccent
        }

        // Bounded Canvas ONLY for the dashed diagonal vector (sized to selection, not fullscreen!)
        Canvas {
            id: diagCanvas
            visible: rulerWin.hasSelection && rulerWin.rw > 2 && rulerWin.rh > 2
            x: rulerWin.rx
            y: rulerWin.ry
            width: Math.max(4, rulerWin.rw)
            height: Math.max(4, rulerWin.rh)
            onPaint: {
                const ctx = getContext("2d");
                ctx.clearRect(0, 0, width, height);
                if (!rulerWin.hasSelection) return;
                ctx.strokeStyle = rulerWin.cAccent;
                ctx.lineWidth = 1.5;
                ctx.beginPath();
                ctx.setLineDash([5, 4]);
                ctx.moveTo(rulerWin.x0 - rulerWin.rx, rulerWin.y0 - rulerWin.ry);
                ctx.lineTo(rulerWin.x1 - rulerWin.rx, rulerWin.y1 - rulerWin.ry);
                ctx.stroke();
                ctx.setLineDash([]);
            }
        }

        // GPU Readout HUD chip (Translate -> 144 FPS)
        Rectangle {
            id: hudChip
            x: 0; y: 0
            width: hudTxt.implicitWidth + 20
            height: 30
            radius: 6
            color: rulerWin.cHudBg
            border.width: 1
            border.color: rulerWin.cAccent

            transform: Translate {
                x: Math.max(12, Math.min(rulerKeyItem.width - hudChip.width - 12, Math.round(rulerWin.mx + 18)))
                y: Math.max(12, Math.min(rulerKeyItem.height - hudChip.height - 12, Math.round(rulerWin.my + 18)))
            }

            Text {
                id: hudTxt
                anchors.centerIn: parent
                textFormat: Text.PlainText
                text: rulerWin.hasSelection
                      ? (rulerWin.pxW + " × " + rulerWin.pxH + " px" + (rulerWin.dpr > 1.01 ? (" (" + rulerWin.rw + "×" + rulerWin.rh + " dp)") : "") + "  |  dx " + rulerWin.pxDx + "  dy " + rulerWin.pxDy + "  |  " + rulerWin.dist.toFixed(1) + " px  " + rulerWin.angle.toFixed(1) + "°")
                      : ("(" + Math.round(rulerWin.mx * rulerWin.dpr) + ", " + Math.round(rulerWin.my * rulerWin.dpr) + ") · Drag (Shift snap) · Esc/RMB close")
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
                rulerWin._emittedOnRelease = false;
                rulerWin.x0 = mouse.x;
                rulerWin.y0 = mouse.y;
                rulerWin.x1 = mouse.x;
                rulerWin.y1 = mouse.y;
                if (diagCanvas.visible) diagCanvas.requestPaint();
            }
            onPositionChanged: (mouse) => {
                rulerWin.mx = mouse.x;
                rulerWin.my = mouse.y;
                if (rulerWin.dragging) {
                    rulerWin.applyPoint(mouse.x, mouse.y, (mouse.modifiers & Qt.ShiftModifier) !== 0);
                    if (diagCanvas.visible) diagCanvas.requestPaint();
                }
            }
            onReleased: (mouse) => {
                if (mouse.button === Qt.LeftButton && rulerWin.dragging) {
                    rulerWin.dragging = false;
                    rulerWin.applyPoint(mouse.x, mouse.y, (mouse.modifiers & Qt.ShiftModifier) !== 0);
                    if (diagCanvas.visible) diagCanvas.requestPaint();
                    if (rulerWin.hasSelection) {
                        rulerWin._emittedOnRelease = true;
                        rulerWin.measured(rulerWin.pxW, rulerWin.pxH, rulerWin.pxDx, rulerWin.pxDy, rulerWin.angle);
                    }
                }
            }
        }
    }
}
