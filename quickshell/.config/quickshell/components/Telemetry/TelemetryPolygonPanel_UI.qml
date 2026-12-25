pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes

Item {
    id: p
    required property var bookRef
    required property string title
    property int kind: 0
    property int order: 0
    property bool hot: false
    property bool animate: bookRef.motion && visible && !bookRef.turning
    property real arrival: 1
    property real pulse: 0
    property real pad: Math.min(18, width * 0.055, height * 0.08)
    property color ink: bookRef.ink
    property color accent: bookRef.tint
    default property alias body: slot.data

    readonly property color cInk08: Qt.alpha(ink, 0.08)
    readonly property color cInk16: Qt.alpha(ink, 0.16)
    readonly property color cInk22: Qt.alpha(ink, 0.22)
    readonly property color cAccent14: Qt.alpha(accent, 0.14)
    readonly property color cAccent42: Qt.alpha(accent, 0.42)

    property var outline: {
        const w = width, h = height, d = pad;
        if (w <= 0 || h <= 0) return [];
        switch (kind) {
        case 0:
            return [Qt.point(d, 0), Qt.point(w - d, 0), Qt.point(w, h * 0.5), Qt.point(w - d, h), Qt.point(d, h), Qt.point(0, h * 0.5), Qt.point(d, 0)];
        case 1:
            return [Qt.point(0, 0), Qt.point(w, 0), Qt.point(w - d, h), Qt.point(0, h), Qt.point(0, 0)];
        case 2:
            return [Qt.point(d, 0), Qt.point(w, 0), Qt.point(w, h), Qt.point(0, h), Qt.point(d, 0)];
        case 3:
            return [Qt.point(d, 0), Qt.point(w, 0), Qt.point(w - d, h), Qt.point(0, h), Qt.point(d, 0)];
        case 4:
            return [Qt.point(0, 0), Qt.point(w, d), Qt.point(w, h), Qt.point(0, h - d), Qt.point(0, 0)];
        default:
            return [Qt.point(0, d), Qt.point(w, 0), Qt.point(w, h - d), Qt.point(0, h), Qt.point(0, d)];
        }
    }

    property var shadowOutline: {
        const src = outline;
        const n = src.length;
        if (n === 0) return [];
        const out = new Array(n);
        for (let i = 0; i < n; i++) out[i] = Qt.point(src[i].x, src[i].y + 3);
        return out;
    }

    function enter(): void {
        intro.stop();
        arrival = 1;
        if (animate) {
            arrival = 0;
            intro.restart();
        }
    }

    onAnimateChanged: if (!animate) {
        intro.stop();
        arrival = 1;
    }

    Component.onDestruction: intro.stop()

    SequentialAnimation {
        id: intro
        PauseAnimation {
            duration: p.order * 35
        }
        NumberAnimation {
            target: p
            property: "arrival"
            to: 1
            duration: 330
            easing.type: Easing.OutBack
        }
    }

    SequentialAnimation on pulse {
        running: p.animate && p.hot
        loops: Animation.Infinite
        NumberAnimation {
            to: 1
            duration: 650
        }
        NumberAnimation {
            to: 0
            duration: 650
        }
    }

    HoverHandler {
        id: over
        enabled: p.animate
    }

    transform: Translate {
        x: p.animate && over.hovered && p.width > 0 ? (over.point.position.x / p.width - 0.5) * 3 : 0
        y: (1 - p.arrival) * 18
    }

    // Единый Shape (тень + полигон за один draw call, исправлен двойной сдвиг y:3 + Translate y:3)
    Shape {
        anchors.fill: parent
        ShapePath {
            strokeWidth: -1
            fillColor: p.cInk08
            PathPolyline {
                path: p.shadowOutline
            }
        }
        ShapePath {
            strokeWidth: over.hovered ? 1.5 : 1.1
            strokeColor: p.hot && p.animate ? Qt.alpha(p.accent, 0.38 + 0.42 * p.pulse) : (over.hovered ? p.cInk22 : p.cInk16)
            fillColor: p.bookRef.frame
            PathPolyline {
                path: p.outline
            }
        }
    }

    // Точечный растр через ленивый Loader с GPU-кэшем (отключён в perfMode)
    Loader {
        anchors.fill: parent
        anchors.margins: p.pad
        active: !p.bookRef.dash.perfMode
        sourceComponent: Component {
            Canvas {
                id: dots
                opacity: 0.075
                renderStrategy: Canvas.Cooperative
                layer.enabled: true
                onPaint: {
                    if (width <= 0 || height <= 0) return;
                    const ctx = getContext("2d");
                    ctx.reset();
                    ctx.fillStyle = p.ink;
                    const maxY = Math.min(height, 55);
                    for (let i = 0; i < width; i += 7)
                        for (let j = 0; j < maxY; j += 7)
                            ctx.fillRect(i, j, 2, 2);
                }
                Connections {
                    target: p
                    function onInkChanged(): void {
                        dots.requestPaint();
                    }
                }
            }
        }
    }

    // Один общий opacity для всех 10 линий перегрева
    Item {
        anchors.fill: parent
        visible: p.hot && p.animate
        opacity: 0.12 + p.pulse * 0.13
        Repeater {
            model: p.hot && p.animate ? 10 : 0
            Rectangle {
                required property int index
                x: p.pad
                y: p.height * 0.35 + index * 4
                width: p.width * (0.05 + (index % 3) * 0.02)
                height: 1
                rotation: -15
                color: p.accent
            }
        }
    }

    Rectangle {
        x: p.pad + 3
        y: p.kind >= 4 ? p.pad : 6
        width: Math.min(p.width - 2 * x, tag.implicitWidth + 16)
        height: 20
        radius: 6
        color: p.cAccent14
        border.color: p.cAccent42
        Text {
            id: tag
            anchors.centerIn: parent
            width: parent.width - 10
            text: p.title
            textFormat: Text.PlainText
            color: p.ink
            font.bold: true
            font.pixelSize: p.bookRef.small
            elide: Text.ElideRight
        }
    }

    Item {
        id: slot
        anchors.fill: parent
        anchors.leftMargin: p.pad + 5
        anchors.rightMargin: p.pad + 5
        anchors.topMargin: (p.kind >= 4 ? p.pad : 6) + 24
        anchors.bottomMargin: p.kind >= 4 ? p.pad : 7
    }
}
