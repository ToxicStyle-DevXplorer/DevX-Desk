pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes

Item {
    id: c
    required property var host
    required property var dataItem
    required property int idx
    readonly property string kind: dataItem?.universe || "youtube"
    readonly property bool yt: kind === "youtube"
    readonly property bool jp: kind === "manga"
    readonly property bool kr: kind === "manhwa"
    readonly property bool ani: kind === "anime"
    readonly property bool active: host.currentIndex === idx
    readonly property color tone: yt ? host.paints[idx % 4] : jp ? "#E60012" : kr ? "#3B82F6" : "#FF4D6D"
    readonly property bool hot: over.hovered || active
    readonly property color ink: jp && !host.isDark ? "#18151a" : "#fffaf4"
    readonly property var sfxWords: ["ドン!", "キラッ!", "バァン!"]
    readonly property bool wide: host.layoutMode === "row" || host.layoutMode === "magazine"
    property real entrance: 1
    readonly property real amount: (host.cardProgressRev >= 0 && dataItem) ? (dataItem.progress || 0) : 0
    readonly property string lengthText: (host.cardProgressRev >= 0 && dataItem) ? (dataItem.duration || "") : ""
    Component.onCompleted: if (host.motion) {
        entrance = 0;
        rise.start();
    }
    Component.onDestruction: {
        rise.stop();
        shine.stop();
        burst.stop();
    }
    SequentialAnimation {
        id: rise
        PauseAnimation {
            duration: Math.min(12, c.idx) * 25
        }
        NumberAnimation {
            target: c
            property: "entrance"
            to: 1
            duration: 280
            easing.type: Easing.OutCubic
        }
    }
    opacity: host.motion ? entrance : 1
    transform: Translate {
        y: c.host.motion ? (1 - c.entrance) * 18 : 0
    }
    HoverHandler {
        id: over
        enabled: c.visible
        cursorShape: Qt.PointingHandCursor
        onHoveredChanged: if (hovered)
            c.sfx()
    }
    function sfx() {
        if (jp && host.motion)
            burst.restart();
        if (kr && host.motion)
            shine.restart();
    }
    TapHandler {
        onTapped: {
            c.host.currentIndex = c.idx;
            c.host.showPreview = true;
            c.host.focusPanel();
            c.sfx();
        }
        onDoubleTapped: {
            if (c.jp || c.kr)
                c.host.expanded = true;
            else
                c.host.playInline(c.dataItem);
        }
    }
    scale: over.hovered && host.motion ? 1.02 : 1
    Behavior on scale {
        enabled: c.host.motion
        NumberAnimation {
            duration: 210
            easing.type: Easing.OutBack
        }
    }
    Rectangle {
        id: shadow
        visible: !c.host.perfMode
        property real offset: c.yt ? (over.hovered ? 7 : 4) : c.ani ? -2 : 3
        Behavior on offset {
            enabled: c.host.motion
            NumberAnimation {
                duration: 200
                easing.type: Easing.OutBack
            }
        }
        transform: Translate {
            x: shadow.offset
            y: shadow.offset
        }
        width: c.width + (c.ani ? 4 : 0)
        height: c.height + (c.ani ? 4 : 0)
        radius: c.ani ? 16 : 1
        color: c.ani ? "#ffb703" : c.kr ? "#a855f7" : "#08080a"
        opacity: c.yt ? 1 : c.hot ? 0.75 : 0.2
    }
    Rectangle {
        id: body
        anchors.fill: parent
        radius: c.ani ? 14 : 1
        color: c.jp ? (c.host.isDark ? "#19191c" : "#fffbf1") : c.kr ? "#10172a" : c.ani ? "#211624" : "#1c1e22"
        border.width: c.hot ? 2 : 1
        border.color: c.hot ? c.tone : Qt.alpha(c.ink, 0.17)
        Item {
            id: art
            x: c.ani ? 7 : 4
            y: x
            width: c.wide ? parent.width * 0.41 : parent.width - 2 * x
            height: c.wide ? parent.height - 2 * y : parent.height - 64 - y
            clip: true
            Rectangle {
                anchors.fill: parent
                color: Qt.alpha(c.tone, 0.16)
            }
            Text {
                anchors.centerIn: parent
                text: c.kind.toUpperCase()
                textFormat: Text.PlainText
                font.bold: true
                color: Qt.alpha(c.ink, 0.4)
            }
            Image {
                id: cover
                anchors.fill: parent
                source: c.dataItem?.thumbnail || ""
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: true
                sourceSize: Qt.size(480, 300)
            }
            Loader {
                active: !!c.dataItem?.thumbAlt && (c.host.layoutMode === "split" || c.host.layoutMode === "magazine")
                anchors.right: parent.right
                height: parent.height
                width: parent.width * 0.45
                sourceComponent: Image {
                    anchors.fill: parent
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: true
                    sourceSize: Qt.size(320, 300)
                    source: c.dataItem?.thumbAlt || ""
                }
            }
            Rectangle {
                anchors.fill: parent
                gradient: Gradient {
                    GradientStop {
                        position: 0.58
                        color: "transparent"
                    }
                    GradientStop {
                        position: 1
                        color: "#75000000"
                    }
                }
            }
            Rectangle {
                id: shineRect
                visible: shine.running
                width: art.width * 0.22
                height: art.height * 1.7
                y: -art.height * 0.35
                rotation: 27
                color: "#55c4eaff"
                property real shineX: -art.width
                transform: Translate {
                    x: shineRect.shineX
                }
                NumberAnimation on shineX {
                    id: shine
                    running: false
                    from: -art.width
                    to: 2 * art.width
                    duration: 530
                }
            }
            Loader {
                active: c.jp || c.kr
                anchors.fill: parent
                sourceComponent: Shape {
                    anchors.fill: parent
                    ShapePath {
                        strokeWidth: -1
                        fillColor: c.host.bg
                        PathPolyline {
                            path: [Qt.point(art.width - 25, 0), Qt.point(art.width, 0), Qt.point(art.width, c.jp ? 40 : 25), Qt.point(art.width - 25, 0)]
                        }
                    }
                }
            }
        }
        Rectangle {
            visible: c.yt && badge.visible
            x: badge.x + 4
            y: badge.y + 4
            width: badge.width
            height: badge.height
            color: "#08090e"
            rotation: badge.rotation
        }
        Rectangle {
            id: badge
            x: 10
            y: 10
            height: c.ani ? 26 : 20
            radius: c.ani ? 10 : 2
            width: Math.min(art.width - 12, tag.implicitWidth + 14)
            color: c.tone
            rotation: c.yt ? (c.idx % 2 ? 2.2 : -2.2) : 0
            Text {
                id: tag
                anchors.centerIn: parent
                width: parent.width - 8
                elide: Text.ElideRight
                textFormat: Text.PlainText
                horizontalAlignment: Text.AlignHCenter
                text: c.kr ? (c.amount >= 0.99 ? "DONE" : ((c.dataItem?.unread || 0) > 0 ? (c.dataItem.unread + " NEW") : (c.dataItem?.badge || "WEBTOON"))) : (c.dataItem?.badge || c.kind)
                color: c.host.onColor(c.tone)
                font.bold: true
                font.pixelSize: 10
            }
        }
        Rectangle {
            visible: c.yt && durationTag.visible
            x: durationTag.x + 4
            y: durationTag.y + 4
            width: durationTag.width
            height: durationTag.height
            color: "#08090e"
            rotation: durationTag.rotation
        }
        Rectangle {
            id: durationTag
            visible: !!c.lengthText && !c.ani && !c.kr
            x: art.x + art.width - width - 6
            y: art.y + art.height - height - 6
            width: durationText.implicitWidth + 10
            height: 18
            color: c.yt ? c.host.paints[(c.idx + 2) % 4] : "#ffd60a"
            Text {
                id: durationText
                anchors.centerIn: parent
                text: c.lengthText
                textFormat: Text.PlainText
                color: c.host.onColor(parent.color)
                font.bold: true
                font.pixelSize: 10
            }
        }
        Column {
            x: c.wide ? art.width + 18 : 10
            width: body.width - x - 9
            y: c.wide ? body.height / 2 - 23 : body.height - 57
            spacing: 5
            Text {
                width: parent.width
                text: c.dataItem?.title || ""
                textFormat: Text.PlainText
                color: c.ink
                font.bold: true
                font.pixelSize: Math.min(17, c.host.fs(14))
                elide: Text.ElideRight
                font.family: c.jp ? "serif" : c.host.fontUi
            }
            Rectangle {
                visible: c.yt && channelTag.visible
                x: channelTag.x + 4
                y: channelTag.y + 4
                width: channelTag.width
                height: channelTag.height
                color: "#08090e"
                rotation: channelTag.rotation
            }
            Rectangle {
                id: channelTag
                width: Math.min(parent.width, channel.implicitWidth + 10)
                height: 18
                color: c.yt ? c.host.paints[(c.idx + 1) % 4] : "transparent"
                rotation: c.yt ? (c.idx % 2 ? 2.2 : -2.2) : 0
                Text {
                    id: channel
                    anchors.centerIn: parent
                    width: parent.width - 6
                    text: c.kr ? c.lengthText + "  LVL " + Math.round(100 * c.amount) + "%" : c.dataItem?.channel || ""
                    textFormat: Text.PlainText
                    font.pixelSize: 11
                    font.bold: true
                    elide: Text.ElideRight
                    color: c.yt ? c.host.onColor(parent.color) : c.kr ? "#56e9bd" : c.ani ? "#ffb703" : c.ink
                }
            }
        }
        Rectangle {
            x: 6
            y: body.height - 6
            height: 3
            width: (body.width - 12) * c.amount
            color: c.kr ? "#10b981" : c.ani ? "#ffb703" : c.tone
        }
        Loader {
            active: c.jp && c.hot && !c.host.perfMode
            anchors.right: art.right
            anchors.bottom: art.bottom
            width: 55
            height: 52
            sourceComponent: Item {
                anchors.fill: parent
                Rectangle {
                    width: 48
                    height: 46
                    radius: 22
                    color: "#332438"
                    border.color: "white"
                    border.width: 2
                }
                Repeater {
                    model: 2
                    Rectangle {
                        required property int index
                        x: index ? 36 : -2
                        y: 1
                        width: 15
                        height: 15
                        radius: 8
                        color: "#ff577a"
                        border.color: "#332438"
                    }
                }
                Rectangle {
                    x: 6
                    y: 13
                    width: 37
                    height: 29
                    radius: 16
                    color: "#ffd9bd"
                    Repeater {
                        model: 2
                        Rectangle {
                            required property int index
                            x: index ? 25 : 8
                            y: 8
                            width: 5
                            height: 9
                            radius: 3
                            color: "#322437"
                        }
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 11
                        text: "ω"
                        textFormat: Text.PlainText
                        color: "#64303c"
                        font.bold: true
                    }
                }
                Rectangle {
                    x: -36
                    y: -15
                    width: 61
                    height: 22
                    radius: 10
                    color: "#fffaf1"
                    border.color: "#17141b"
                    rotation: -9
                    Text {
                        anchors.centerIn: parent
                        text: "読もう!"
                        textFormat: Text.PlainText
                        color: "#15131a"
                        font.bold: true
                        font.pixelSize: 11
                    }
                }
            }
        }
        Text {
            anchors.centerIn: art
            rotation: -14
            text: c.sfxWords[c.idx % 3]
            textFormat: Text.PlainText
            color: "#ffd60a"
            style: Text.Outline
            styleColor: "black"
            font.pixelSize: 27
            font.bold: true
            visible: burst.running
            SequentialAnimation on scale {
                id: burst
                running: false
                NumberAnimation {
                    from: 0.1
                    to: 1
                    duration: 260
                    easing.type: Easing.OutBack
                }
                PauseAnimation {
                    duration: 440
                }
            }
        }
    }
}
