pragma ComponentBehavior: Bound

import QtQuick

Canvas {
    id: g
    required property var samples
    required property bool activePage
    required property color accent
    required property color ink
    property int revision: 0
    property bool network: false
    property int probe: cursor.containsMouse && samples.length > 0
                        ? Math.max(0, Math.min(samples.length - 1, Math.round(cursor.mouseX / Math.max(width, 1) * (samples.length - 1))))
                        : -1
    property real ceiling: 100

    renderStrategy: Canvas.Cooperative

    readonly property color cGrid: Qt.alpha(ink, 0.12)
    readonly property color cFillTop: Qt.alpha(accent, 0.4)
    readonly property color cFillBot: Qt.alpha(accent, 0.03)
    readonly property color cLabelText: ink.hslLightness > 0.5 ? "black" : "white"

    function value(i: int, tx: bool): real {
        if (i < 0 || i >= samples.length) return 0;
        const s = samples[i];
        return Number(network ? (s ? s[tx ? "tx" : "rx"] : 0) : s) || 0;
    }

    function refresh(): void {
        if (visible && activePage)
            requestPaint();
    }

    onSamplesChanged: refresh()
    onRevisionChanged: refresh()
    onAccentChanged: refresh()
    onInkChanged: refresh()
    onActivePageChanged: refresh()
    onVisibleChanged: refresh()
    onWidthChanged: refresh()
    onHeightChanged: refresh()

    onPaint: {
        if (!activePage || !visible || width <= 0 || height <= 0)
            return;
        const c = getContext("2d");
        c.reset();

        // Единый путь для всей сетки (1 stroke вместо 9)
        c.strokeStyle = cGrid;
        c.lineWidth = 1;
        c.beginPath();
        const stepX = width * 0.125;
        const stepY = height * 0.125;
        for (let i = 0; i <= 8; i++) {
            const gx = i * stepX;
            const gy = i * stepY;
            c.moveTo(gx, 0);
            c.lineTo(gx, height);
            c.moveTo(0, gy);
            c.lineTo(width, gy);
        }
        c.stroke();

        const len = samples.length;
        if (!len)
            return;

        let high = network ? 1 : 100;
        if (network) {
            for (let i = 0; i < len; i++) {
                const s = samples[i];
                if (s) high = Math.max(high, Number(s.rx) || 0, Number(s.tx) || 0);
            }
        } else {
            for (let i = 0; i < len; i++) {
                high = Math.max(high, Number(samples[i]) || 0);
            }
        }
        ceiling = high;

        const invHigh = 1.0 / high;
        const spanY = height - 4;
        const count = Math.max(2, len);
        const invDenom = width / Math.max(1, len - 1);
        const seriesCount = network ? 2 : 1;

        for (let j = 0; j < seriesCount; j++) {
            const isTx = j === 1;
            c.beginPath();
            for (let i = 0; i < count; i++) {
                const px = i * invDenom;
                const py = height - 2 - value(Math.min(i, len - 1), isTx) * invHigh * spanY;
                if (i) c.lineTo(px, py);
                else c.moveTo(px, py);
            }
            c.strokeStyle = isTx ? ink : accent;
            c.setLineDash(isTx ? [5, 4] : []);
            c.lineWidth = 2.4;
            c.stroke();
            if (!isTx) {
                const fill = c.createLinearGradient(0, 0, 0, height);
                fill.addColorStop(0, cFillTop);
                fill.addColorStop(1, cFillBot);
                c.lineTo(width, height);
                c.lineTo(0, height);
                c.closePath();
                c.fillStyle = fill;
                c.fill();
            }
        }
    }

    MouseArea {
        id: cursor
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.NoButton
    }

    // Ленивый оверлей-пробник на GPU Translate
    Loader {
        active: g.probe >= 0 && g.probe < g.samples.length
        height: g.height
        sourceComponent: Component {
            Item {
                id: probeItem
                readonly property real probeX: g.probe * g.width / Math.max(1, g.samples.length - 1)
                readonly property real probeVal: g.value(g.probe, false)
                readonly property real probeTxVal: g.network ? g.value(g.probe, true) : 0
                height: g.height
                transform: Translate { x: probeItem.probeX }

                Rectangle {
                    height: probeItem.height
                    width: 1
                    color: g.accent
                }
                Rectangle {
                    width: 9
                    height: 9
                    radius: 5
                    color: g.accent
                    transform: Translate {
                        x: -4
                        y: g.height - 6 - probeItem.probeVal / g.ceiling * (g.height - 4)
                    }
                }
                Rectangle {
                    width: label.implicitWidth + 14
                    height: 22
                    radius: 5
                    color: g.ink
                    transform: Translate {
                        x: Math.min(g.width - (label.implicitWidth + 14) - probeItem.probeX, Math.max(-probeItem.probeX, 5))
                    }
                    Text {
                        id: label
                        anchors.centerIn: parent
                        textFormat: Text.PlainText
                        color: g.cLabelText
                        font.pixelSize: 11
                        text: g.network
                              ? ("↓ " + probeItem.probeVal.toFixed(2) + "  ↑ " + probeItem.probeTxVal.toFixed(2) + " KiB/s")
                              : (probeItem.probeVal.toFixed(1) + "%")
                    }
                }
            }
        }
    }
}
