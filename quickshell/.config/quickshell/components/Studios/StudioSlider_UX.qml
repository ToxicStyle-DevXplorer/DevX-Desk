pragma ComponentBehavior: Bound
import QtQuick
import "../../theme"

// =========================================================================
// [UX] DEVX STUDIO SLIDER — GPU Translate Thumb + iOS Spring Tactile Feel
// Supports drag, click-to-seek, and mouse wheel stepping. Strictly Theme colors.
// =========================================================================
Item {
    id: sl

    property real from: 0
    property real to: 9
    property real stepSize: 1
    property real value: 6
    signal moved(real newValue)

    readonly property bool allowAnim: !Theme.uiPerfMode && !Theme.uiReduceMotion && Theme.uiAllowAnims
    readonly property real normVal: (to > from) ? Math.max(0, Math.min(1, (value - from) / (to - from))) : 0
    readonly property real thumbSize: 16
    readonly property real usableW: Math.max(1, width - thumbSize)

    implicitWidth: 150
    implicitHeight: 26

    function _applyPos(px) {
        if (to <= from) return;
        const frac = Math.max(0, Math.min(1, (px - thumbSize * 0.5) / usableW));
        let raw = from + frac * (to - from);
        if (stepSize > 0) raw = Math.round((raw - from) / stepSize) * stepSize + from;
        const clamped = Math.max(from, Math.min(to, raw));
        if (Math.abs(clamped - value) > 1e-6) {
            value = clamped;
            moved(clamped);
        }
    }

    // Track
    Rectangle {
        id: track
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        height: 5
        radius: 3
        color: Qt.alpha(Theme.uiText, 0.14)

        Rectangle {
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: Math.round(sl.thumbSize * 0.5 + sl.normVal * sl.usableW)
            radius: 3
            color: Theme.uiAccent
        }
    }

    // Spring Thumb (GPU Translate + Scale)
    Rectangle {
        id: thumb
        width: sl.thumbSize
        height: sl.thumbSize
        radius: sl.thumbSize * 0.5
        anchors.verticalCenter: parent.verticalCenter
        color: Theme.uiAccent
        border.width: 2
        border.color: Theme.uiBg
        scale: slM.pressed ? 1.24 : (slM.containsMouse ? 1.12 : 1.0)

        transform: Translate {
            x: Math.round(sl.normVal * sl.usableW)
        }

        Behavior on scale {
            enabled: sl.allowAnim
            NumberAnimation {
                duration: slM.pressed ? 100 : 210
                easing.type: Easing.OutBack
                easing.overshoot: 1.35
            }
        }
    }

    MouseArea {
        id: slM
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onPressed: (mouse) => sl._applyPos(mouse.x)
        onPositionChanged: (mouse) => { if (pressed) sl._applyPos(mouse.x); }
        onWheel: (wheel) => {
            const st = sl.stepSize > 0 ? sl.stepSize : ((sl.to - sl.from) / 10.0);
            const delta = wheel.angleDelta.y > 0 ? st : -st;
            const nxt = Math.max(sl.from, Math.min(sl.to, sl.value + delta));
            if (Math.abs(nxt - sl.value) > 1e-6) {
                sl.value = nxt;
                sl.moved(nxt);
            }
            wheel.accepted = true;
        }
    }
}
