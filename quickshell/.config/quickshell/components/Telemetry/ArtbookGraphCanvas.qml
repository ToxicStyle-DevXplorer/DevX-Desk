import QtQuick

Canvas {
    id: g
    required property var samples
    required property bool activePage
    required property color accent
    required property color ink
    property bool network: false
    property int probe: cursor.containsMouse ? Math.round(cursor.mouseX / Math.max(width, 1) * (samples.length - 1)) : -1
    property real ceiling: 100
    function value(i, tx) {
        return Number(network ? samples[i][tx ? "tx" : "rx"] : samples[i]) || 0;
    }
    function refresh() {
        if (visible && activePage)
            requestPaint();
    }
    onSamplesChanged: refresh()
    onAccentChanged: refresh()
    onInkChanged: refresh()
    onActivePageChanged: refresh()
    onVisibleChanged: refresh()
    onWidthChanged: refresh()
    onHeightChanged: refresh()
    onPaint: {
        if (!activePage || !visible)
            return;
        let c = getContext("2d");
        c.reset();
        c.strokeStyle = Qt.alpha(ink, 0.12);
        c.lineWidth = 1;
        for (let i = 0; i <= 8; i++) {
            c.beginPath();
            c.moveTo(i * width / 8, 0);
            c.lineTo(i * width / 8, height);
            c.moveTo(0, i * height / 8);
            c.lineTo(width, i * height / 8);
            c.stroke();
        }
        if (!samples.length)
            return;
        let high = network ? 1 : 100;
        for (let i = 0; i < samples.length; i++)
            high = Math.max(high, value(i, false), value(i, true));
        ceiling = high;
        for (let j = 0; j < (network ? 2 : 1); j++) {
            c.beginPath();
            for (let i = 0; i < Math.max(2, samples.length); i++) {
                let x = i * width / Math.max(1, samples.length - 1);
                let y = height - 2 - value(Math.min(i, samples.length - 1), j) / high * (height - 4);
                if (i)
                    c.lineTo(x, y);
                else
                    c.moveTo(x, y);
            }
            c.strokeStyle = j ? ink : accent;
            c.setLineDash(j ? [5, 4] : []);
            c.lineWidth = 2.4;
            c.stroke();
            if (!j) {
                let fill = c.createLinearGradient(0, 0, 0, height);
                fill.addColorStop(0, Qt.alpha(accent, 0.4));
                fill.addColorStop(1, Qt.alpha(accent, 0.03));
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
    Item {
        visible: g.probe >= 0 && g.probe < g.samples.length
        x: g.probe * g.width / Math.max(1, g.samples.length - 1)
        height: g.height
        Rectangle {
            height: parent.height
            width: 1
            color: g.accent
        }
        Rectangle {
            width: 9
            height: 9
            radius: 5
            color: g.accent
            x: -4
            y: parent.visible ? g.height - 6 - g.value(g.probe, false) / g.ceiling * (g.height - 4) : 0
        }
        Rectangle {
            width: label.width + 14
            height: 22
            radius: 5
            color: g.ink
            x: Math.min(g.width - width - parent.x, Math.max(-parent.x, 5))
            Text {
                id: label
                anchors.centerIn: parent
                color: g.ink.hslLightness > 0.5 ? "black" : "white"
                font.pixelSize: 11
                text: parent.parent.visible ? (g.network ? "↓ " + g.value(g.probe, false).toFixed(2) + "  ↑ " + g.value(g.probe, true).toFixed(2) + " KiB/s" : g.value(g.probe, false).toFixed(1) + "%") : ""
            }
        }
    }
}
