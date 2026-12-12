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
    property var outline: {
        let w = width, h = height, d = pad;
        function pt(x, y) {
            return Qt.point(x, y);
        }
        switch (kind) {
        case 0:
            return [pt(d, 0), pt(w - d, 0), pt(w, h / 2), pt(w - d, h), pt(d, h), pt(0, h / 2), pt(d, 0)];
        case 1:
            return [pt(0, 0), pt(w, 0), pt(w - d, h), pt(0, h), pt(0, 0)];
        case 2:
            return [pt(d, 0), pt(w, 0), pt(w, h), pt(0, h), pt(d, 0)];
        case 3:
            return [pt(d, 0), pt(w, 0), pt(w - d, h), pt(0, h), pt(d, 0)];
        case 4:
            return [pt(0, 0), pt(w, d), pt(w, h), pt(0, h - d), pt(0, 0)];
        default:
            return [pt(0, d), pt(w, 0), pt(w, h - d), pt(0, h), pt(0, d)];
        }
    }
    function enter() {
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
    }
    transform: Translate {
        x: p.animate && over.hovered ? (over.point.position.x / p.width - 0.5) * 3 : 0
        y: (1 - p.arrival) * 18
    }
    Shape {
        anchors.fill: parent
        y: 3
        transform: Translate {
            y: 3
        }
        ShapePath {
            strokeWidth: -1
            fillColor: Qt.alpha(p.ink, 0.08)
            PathPolyline {
                path: p.outline
            }
        }
    }
    Shape {
        anchors.fill: parent
        ShapePath {
            strokeWidth: over.hovered ? 1.5 : 1.1
            strokeColor: p.hot && p.animate ? Qt.alpha(p.accent, 0.38 + 0.42 * p.pulse) : Qt.alpha(p.ink, over.hovered ? 0.22 : 0.16)
            fillColor: p.bookRef.frame
            PathPolyline {
                path: p.outline
            }
        }
    }
    Canvas {
        id: dots
        anchors.fill: parent
        anchors.margins: p.pad
        opacity: 0.075
        onPaint: {
            let ctx = getContext("2d");
            ctx.reset();
            ctx.fillStyle = p.ink;
            for (let i = 0; i < width; i += 7)
                for (let j = 0; j < Math.min(height, 55); j += 7)
                    ctx.fillRect(i, j, 2, 2);
        }
        Connections {
            target: p
            function onInkChanged() {
                dots.requestPaint();
            }
        }
    }
    Repeater {
        model: p.hot && p.animate ? 10 : 0
        Rectangle {
            required property int index
            x: p.pad
            y: p.height * 0.35 + index * 4
            width: p.width * (0.05 + index % 3 * 0.02)
            height: 1
            rotation: -15
            color: p.accent
            opacity: 0.12 + p.pulse * 0.13
        }
    }
    Rectangle {
        x: p.pad + 3
        y: p.kind >= 4 ? p.pad : 6
        width: Math.min(p.width - 2 * x, tag.implicitWidth + 16)
        height: 20
        radius: 6
        color: Qt.alpha(p.accent, 0.14)
        border.color: Qt.alpha(p.accent, 0.42)
        Text {
            id: tag
            anchors.centerIn: parent
            width: parent.width - 10
            text: p.title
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
