pragma ComponentBehavior: Bound
// =========================================================================
// [UX] DEVX CLIPBOARD — MULTI-TRACK MAGNETIC NLE TIMELINE & RAZOR PLAYHEAD
// =========================================================================
import QtQuick
import QtQuick.Layouts

Rectangle {
    id: timelineRoot
    required property var host
    property var searchInput: null
    property alias listRef: timelineList

    readonly property var subtypeColors: ({ "code": "#38BDF8", "url": "#34D399" })

    radius: host.rad20
    color: host.cPanelBg92
    border.width: 1
    border.color: host.cBorder

    RowLayout {
        anchors.fill: parent
        spacing: 0

        // ---------------------------------------------------------
        // СЛЕВА (width: 96px): INTERACTIVE TRACK CONTROL HEADERS
        // ---------------------------------------------------------
        Rectangle {
            Layout.preferredWidth: 96
            Layout.fillHeight: true
            color: timelineRoot.host.cBase72

            ColumnLayout {
                anchors.fill: parent
                spacing: 0

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 26
                    color: timelineRoot.host.cPanelBg95

                    Text {
                        anchors.fill: parent
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        text: "24 FPS"
                        textFormat: Text.PlainText
                        font.family: timelineRoot.host.fontMono
                        font.pixelSize: timelineRoot.host.fs9
                        font.bold: true
                        color: timelineRoot.host.cSubtext
                    }

                    Rectangle {
                        anchors.bottom: parent.bottom
                        width: parent.width
                        height: 1
                        color: timelineRoot.host.cBorder
                    }
                }

                // ДОРОЖКА V1 // IMG
                Item {
                    id: v1Track
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    readonly property bool v1Filtered: timelineRoot.host.activeTab === 3

                    Rectangle {
                        anchors.fill: parent
                        color: v1Track.v1Filtered ? timelineRoot.host.cSec22 : (v1HdrM.containsMouse ? timelineRoot.host.cHover06 : "transparent")
                    }

                    Rectangle {
                        anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
                        width: 4
                        color: timelineRoot.host.cSecondary
                    }

                    Column {
                        anchors.centerIn: parent
                        spacing: 3
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "V1 // IMG"
                            textFormat: Text.PlainText
                            font.family: timelineRoot.host.fontMono
                            font.pixelSize: timelineRoot.host.fs10
                            font.bold: true
                            color: v1Track.v1Filtered ? timelineRoot.host.cSecondary : timelineRoot.host.cText
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: timelineRoot.host.pad2(timelineRoot.host.poolCounts[3]) + " CLIPS"
                            textFormat: Text.PlainText
                            font.family: timelineRoot.host.fontMono
                            font.pixelSize: timelineRoot.host.fs8
                            color: timelineRoot.host.cSubtext
                        }
                    }

                    Rectangle {
                        anchors.bottom: parent.bottom
                        width: parent.width
                        height: 1
                        color: timelineRoot.host.cBorder
                    }

                    MouseArea {
                        id: v1HdrM
                        anchors.fill: parent
                        hoverEnabled: timelineRoot.host.hoverFx
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            timelineRoot.host.activeTab = (timelineRoot.host.activeTab === 3) ? 0 : 3;
                            if (timelineRoot.searchInput) timelineRoot.searchInput.forceActiveFocus();
                        }
                    }
                }

                // ДОРОЖКА T1 // TXT
                Item {
                    id: t1Track
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    readonly property bool t1Filtered: timelineRoot.host.activeTab === 2

                    Rectangle {
                        anchors.fill: parent
                        color: t1Track.t1Filtered ? timelineRoot.host.cAccent22 : (t1HdrM.containsMouse ? timelineRoot.host.cHover06 : "transparent")
                    }

                    Rectangle {
                        anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
                        width: 4
                        color: timelineRoot.host.cAccent
                    }

                    Column {
                        anchors.centerIn: parent
                        spacing: 3
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "T1 // TXT"
                            textFormat: Text.PlainText
                            font.family: timelineRoot.host.fontMono
                            font.pixelSize: timelineRoot.host.fs10
                            font.bold: true
                            color: t1Track.t1Filtered ? timelineRoot.host.cAccent : timelineRoot.host.cText
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: timelineRoot.host.pad2(timelineRoot.host.poolCounts[2]) + " CLIPS"
                            textFormat: Text.PlainText
                            font.family: timelineRoot.host.fontMono
                            font.pixelSize: timelineRoot.host.fs8
                            color: timelineRoot.host.cSubtext
                        }
                    }

                    MouseArea {
                        id: t1HdrM
                        anchors.fill: parent
                        hoverEnabled: timelineRoot.host.hoverFx
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            timelineRoot.host.activeTab = (timelineRoot.host.activeTab === 2) ? 0 : 2;
                            if (timelineRoot.searchInput) timelineRoot.searchInput.forceActiveFocus();
                        }
                    }
                }
            }

            Rectangle {
                anchors.right: parent.right
                width: 1
                height: parent.height
                color: timelineRoot.host.cBorder
            }
        }

        // ---------------------------------------------------------
        // СПРАВА: ЛИНЕЙКА ТАЙМКОДА + МОНТАЖНАЯ ЛЕНТА + PLAYHEAD
        // ---------------------------------------------------------
        Item {
            id: timelineTrackViewport
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true

            readonly property int baseClipWidth: Math.round(182 * timelineRoot.host.clipZoom)
            readonly property int clipGap: 6
            readonly property int clipPitch: baseClipWidth + clipGap

            // 1. ЛИНЕЙКА ТАЙМКОДА (1 Canvas + GPU Translate вместо 90+ Rectangle!)
            Rectangle {
                id: timecodeRuler
                anchors { top: parent.top; left: parent.left; right: parent.right }
                height: 26
                color: timelineRoot.host.cBase88
                z: 10

                Canvas {
                    id: rulerCanvas
                    y: 0
                    width: timelineTrackViewport.width + 240
                    height: 26
                    transform: Translate { x: Math.round(-(timelineList.contentX % 120)) - 120 }
                    onWidthChanged: requestPaint()
                    Component.onCompleted: requestPaint()
                    onPaint: {
                        const ctx = getContext("2d");
                        ctx.clearRect(0, 0, width, height);
                        const majorCol = timelineRoot.host.cText35.toString();
                        const minorCol = timelineRoot.host.cText16.toString();
                        for (let x = 0; x < width; x += 120) {
                            ctx.fillStyle = majorCol;
                            ctx.fillRect(x, height - 11, 1, 11);
                            ctx.fillStyle = minorCol;
                            for (let k = 1; k <= 5; k++) {
                                ctx.fillRect(x + k * 20, height - 5, 1, 5);
                            }
                        }
                    }
                    Connections {
                        target: timelineRoot.host
                        function onIsDarkChanged() { rulerCanvas.requestPaint(); }
                    }
                }

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width
                    height: 1
                    color: timelineRoot.host.cGold25
                    visible: timelineRoot.host.poolCounts[1] > 0
                }

                Rectangle {
                    anchors.bottom: parent.bottom
                    width: parent.width
                    height: 1
                    color: timelineRoot.host.cBorder
                }
            }

            // Разделитель между дорожками V1 и T1
            Rectangle {
                anchors { left: parent.left; right: parent.right }
                y: 26 + Math.round((parent.height - 26) / 2)
                height: 1
                color: timelineRoot.host.cBorder65
                z: 2
            }

            // 2. ГОРИЗОНТАЛЬНАЯ МОНТАЖНАЯ ЛЕНТА КЛИПОВ
            ListView {
                id: timelineList
                anchors.fill: parent
                orientation: ListView.Horizontal
                model: timelineRoot.host.filteredItems
                currentIndex: timelineRoot.host.selectedIndex
                reuseItems: true
                cacheBuffer: 420
                pixelAligned: true
                scale: (timelineRoot.host.fxHeavy && timelineRoot.host.velocityStretch > 0.005)
                       ? (1.0 + timelineRoot.host.velocityStretch * 0.025)
                       : 1.0
                onCurrentIndexChanged: {
                    if (timelineRoot.host.viewMode === "timeline" && currentIndex >= 0 && timelineRoot.host.selectedIndex !== currentIndex) {
                        timelineRoot.host.selectedIndex = currentIndex;
                    }
                }

                preferredHighlightBegin: Math.max(0, Math.round((width - timelineTrackViewport.clipPitch) / 2))
                preferredHighlightEnd: Math.max(0, Math.round((width + timelineTrackViewport.clipPitch) / 2))
                highlightRangeMode: ListView.StrictlyEnforceRange
                highlightMoveDuration: timelineRoot.host.dur(220)
                boundsBehavior: Flickable.DragAndOvershootBounds
                z: 5

                WheelHandler {
                    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                    property real accum: 0
                    property int lastSign: 0
                    onWheel: function(event) {
                        const delta = Math.abs(event.angleDelta.x) > Math.abs(event.angleDelta.y)
                                    ? event.angleDelta.x : event.angleDelta.y;
                        if (event.modifiers & Qt.ControlModifier) {
                            timelineRoot.host.adjustClipZoom(delta > 0 ? 0.15 : -0.15);
                            event.accepted = true;
                            return;
                        }
                        const sign = delta > 0 ? 1 : (delta < 0 ? -1 : 0);
                        if (sign !== 0 && sign !== lastSign) {
                            accum = 0;
                            lastSign = sign;
                        }
                        timelineRoot.host.addVelocityImpulse(Math.min(1.0, Math.abs(delta) / 140.0));
                        accum += delta;
                        while (accum >= 75) {
                            timelineList.decrementCurrentIndex();
                            accum -= 75;
                        }
                        while (accum <= -75) {
                            timelineList.incrementCurrentIndex();
                            accum += 75;
                        }
                        event.accepted = true;
                    }
                }

                delegate: Item {
                    id: clipSlot
                    required property var modelData
                    required property int index

                    readonly property bool isSel: index === timelineRoot.host.selectedIndex
                    readonly property bool isImg: modelData.type === "image"
                    readonly property bool isPinned: Boolean(modelData.pinned)
                    readonly property bool isKeyframe: timelineRoot.host.keyframeDropId === modelData.id
                    readonly property bool isDeleting: timelineRoot.host.deletingItemId === modelData.id
                    readonly property real collapseK: isDeleting ? (1.0 - timelineRoot.host.deleteCollapseProgress) : 1.0

                    width: Math.round(timelineTrackViewport.clipPitch * collapseK)
                    height: timelineList.height
                    opacity: collapseK

                    // Золотой ромб ключевого кадра ◆ на линейке
                    Item {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 6 + (clipSlot.isKeyframe ? timelineRoot.host.keyframeDropY : 0)
                        width: 14
                        height: 14
                        visible: clipSlot.isPinned
                        scale: clipSlot.isKeyframe ? timelineRoot.host.keyframeDropScale : 1.0
                        z: 20

                        Rectangle {
                            anchors.centerIn: parent
                            width: 9
                            height: 9
                            rotation: 45
                            color: timelineRoot.host.cGold
                            border.width: 1
                            border.color: "#ffffff"
                        }
                    }

                    // ДВЕ ДОРОЖКИ ВНУТРИ СЛОТА (Loader инстанцирует ТОЛЬКО активную дорожку V1 или T1!)
                    ColumnLayout {
                        anchors {
                            top: parent.top; topMargin: 26
                            bottom: parent.bottom
                            left: parent.left
                            right: parent.right; rightMargin: timelineTrackViewport.clipGap
                        }
                        spacing: 0

                        // ДОРОЖКА V1 (VISUAL)
                        Item {
                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            Rectangle {
                                anchors.fill: parent
                                anchors.margins: 5
                                radius: timelineRoot.host.rad8
                                color: timelineRoot.host.cText02
                                visible: !clipSlot.isImg
                            }

                            Loader {
                                anchors.fill: parent
                                anchors.margins: 4
                                active: clipSlot.isImg
                                sourceComponent: Component {
                                    Rectangle {
                                        radius: timelineRoot.host.rad10
                                        color: clipSlot.isSel ? timelineRoot.host.cElev98 : timelineRoot.host.cBase88
                                        border.width: clipSlot.isSel ? 2 : 1
                                        border.color: clipSlot.isSel ? timelineRoot.host.cAccent : timelineRoot.host.cSec55

                                        Rectangle {
                                            anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
                                            width: 4
                                            radius: 2
                                            color: timelineRoot.host.cSecondary
                                        }

                                        RowLayout {
                                            anchors { fill: parent; leftMargin: 8; rightMargin: 6; topMargin: 5; bottomMargin: 5 }
                                            spacing: 7

                                            Rectangle {
                                                Layout.preferredWidth: Math.min(68, Math.round(parent.height * 1.4))
                                                Layout.fillHeight: true
                                                radius: timelineRoot.host.rad6
                                                color: timelineRoot.host.cBgCard
                                                clip: true

                                                Image {
                                                    anchors.fill: parent
                                                    source: clipSlot.modelData.imagePath ? ("file://" + clipSlot.modelData.imagePath) : ""
                                                    sourceSize: Qt.size(160, 100)
                                                    fillMode: Image.PreserveAspectCrop
                                                    asynchronous: true
                                                    cache: true
                                                    mipmap: false
                                                }
                                            }

                                            ColumnLayout {
                                                Layout.fillWidth: true
                                                spacing: 2

                                                Text {
                                                    Layout.fillWidth: true
                                                    text: clipSlot.modelData.width > 0
                                                          ? (clipSlot.modelData.width + "x" + clipSlot.modelData.height)
                                                          : "PNG"
                                                    textFormat: Text.PlainText
                                                    font.family: timelineRoot.host.fontMono
                                                    font.pixelSize: timelineRoot.host.fs10
                                                    font.bold: true
                                                    color: clipSlot.isSel ? timelineRoot.host.cText : timelineRoot.host.cSubtext
                                                    elide: Text.ElideRight
                                                }

                                                Rectangle {
                                                    id: v1TagBox
                                                    readonly property bool hasTex: (clipSlot.modelData.ocrLatex || "") !== ""
                                                    readonly property bool hasOcr: (clipSlot.modelData.ocrText || "") !== ""
                                                    visible: hasTex || hasOcr
                                                    Layout.preferredWidth: Math.round(v1OcrTag.implicitWidth + 8)
                                                    Layout.preferredHeight: 15
                                                    radius: timelineRoot.host.rad4
                                                    color: timelineRoot.host.cAccent22

                                                    Text {
                                                        id: v1OcrTag
                                                        anchors.fill: parent
                                                        horizontalAlignment: Text.AlignHCenter
                                                        verticalAlignment: Text.AlignVCenter
                                                        text: v1TagBox.hasTex ? "TeX" : "OCR"
                                                        textFormat: Text.PlainText
                                                        font.family: timelineRoot.host.fontMono
                                                        font.pixelSize: timelineRoot.host.fs8
                                                        font.bold: true
                                                        color: timelineRoot.host.cAccent
                                                    }
                                                }
                                            }
                                        }

                                        Rectangle {
                                            anchors { top: parent.top; right: parent.right; margins: 4 }
                                            width: 7
                                            height: 7
                                            rotation: 45
                                            color: timelineRoot.host.cGold
                                            visible: clipSlot.isPinned
                                        }
                                    }
                                }
                            }
                        }

                        // ДОРОЖКА T1 (TEXT: ПРЕДВЫЧИСЛЕННАЯ 16-ПОЛОСНАЯ ВОЛНА + ЦВЕТНОЙ ТОРЕЦ)
                        Item {
                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            Rectangle {
                                anchors.fill: parent
                                anchors.margins: 5
                                radius: timelineRoot.host.rad8
                                color: timelineRoot.host.cText02
                                visible: clipSlot.isImg
                            }

                            Loader {
                                anchors.fill: parent
                                anchors.margins: 4
                                active: !clipSlot.isImg
                                sourceComponent: Component {
                                    Rectangle {
                                        id: t1Card
                                        readonly property string subLower: clipSlot.modelData._subLower || "txt"
                                        readonly property color edgeColor: timelineRoot.subtypeColors[subLower]
                                            || ((subLower.indexOf("ocr") !== -1 || subLower.indexOf("latex") !== -1) ? "#F472B6" : timelineRoot.host.cAccent)

                                        radius: timelineRoot.host.rad10
                                        color: clipSlot.isSel ? timelineRoot.host.cElev98 : timelineRoot.host.cBase88
                                        border.width: clipSlot.isSel ? 2 : 1
                                        border.color: clipSlot.isSel ? timelineRoot.host.cAccent : timelineRoot.host.cBorder

                                        Rectangle {
                                            anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
                                            width: 4
                                            radius: 2
                                            color: t1Card.edgeColor
                                        }

                                        // Предвычисленная 16-полосная аудиоволна (16 Rectangle вместо 48 узлов + 0 charCodeAt)
                                        Row {
                                            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: 8; rightMargin: 6; bottomMargin: 4 }
                                            height: 20
                                            spacing: 2
                                            opacity: clipSlot.isSel ? 0.52 : 0.28

                                            Repeater {
                                                model: clipSlot.modelData._wave || []
                                                Rectangle {
                                                    required property int modelData
                                                    anchors.bottom: parent.bottom
                                                    width: Math.max(2, Math.floor((parent.width - 30) / 16))
                                                    height: modelData
                                                    radius: 1
                                                    color: clipSlot.isSel ? timelineRoot.host.cAccent : t1Card.edgeColor
                                                }
                                            }
                                        }

                                        ColumnLayout {
                                            anchors { fill: parent; leftMargin: 9; rightMargin: 8; topMargin: 5; bottomMargin: 5 }
                                            spacing: 2

                                            RowLayout {
                                                Layout.fillWidth: true
                                                spacing: 4

                                                Text {
                                                    text: clipSlot.modelData._subUpper || "TXT"
                                                    textFormat: Text.PlainText
                                                    font.family: timelineRoot.host.fontMono
                                                    font.pixelSize: timelineRoot.host.fs8
                                                    font.bold: true
                                                    color: t1Card.edgeColor
                                                }

                                                Item { Layout.fillWidth: true }

                                                Text {
                                                    text: clipSlot.modelData.timestamp || ""
                                                    textFormat: Text.PlainText
                                                    font.family: timelineRoot.host.fontMono
                                                    font.pixelSize: timelineRoot.host.fs8
                                                    color: timelineRoot.host.cSubtext
                                                }
                                            }

                                            Text {
                                                Layout.fillWidth: true
                                                text: clipSlot.modelData._preview || ""
                                                textFormat: Text.PlainText
                                                font.family: timelineRoot.host.fontMono
                                                font.pixelSize: timelineRoot.host.fs10
                                                font.bold: clipSlot.isSel
                                                color: clipSlot.isSel ? timelineRoot.host.cText : timelineRoot.host.cSubtext
                                                elide: Text.ElideRight
                                            }

                                            Item { Layout.fillHeight: true }
                                        }

                                        Rectangle {
                                            anchors { top: parent.top; right: parent.right; margins: 4 }
                                            width: 7
                                            height: 7
                                            rotation: 45
                                            color: timelineRoot.host.cGold
                                            visible: clipSlot.isPinned
                                        }
                                    }
                                }
                            }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: false
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (clipSlot.isSel) {
                                timelineRoot.host.activateCurrentItem(false);
                            } else {
                                timelineList.currentIndex = clipSlot.index;
                                if (timelineRoot.searchInput) timelineRoot.searchInput.forceActiveFocus();
                            }
                        }
                    }
                }
            }

            // 3. НЕПОДВИЖНЫЙ ЦЕНТРАЛЬНЫЙ ПЛЕЙХЕД (PURE GPU SCENEGRAPH — ZERO CANVAS!)
            Item {
                id: centerPlayhead
                x: Math.round(parent.width / 2) - 8
                y: 0
                width: 16
                height: parent.height
                z: 50

                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 12
                    width: 10
                    height: parent.height - 12
                    color: timelineRoot.host.cAccent
                    opacity: 0.18 + Math.max(0, (timelineRoot.host.snapPulse - 1.0) * 0.45)
                }

                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 0
                    width: 4
                    height: parent.height
                    color: timelineRoot.host.cCyan
                    opacity: timelineRoot.host.fxHeavy ? (1.0 - timelineRoot.host.razorSliceProgress) * 0.85 : 0.0
                    visible: timelineRoot.host.fxHeavy && timelineRoot.host.razorSliceProgress > 0.001 && timelineRoot.host.razorSliceProgress < 0.999
                }

                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 12
                    width: 2
                    height: parent.height - 12
                    color: timelineRoot.host.cAccent
                }

                // Pure GPU pentagonal playhead cap (▼)
                Item {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 2
                    width: 12
                    height: 13
                    scale: timelineRoot.host.fxHeavy ? timelineRoot.host.snapPulse : 1.0

                    Rectangle {
                        width: 12
                        height: 7
                        color: timelineRoot.host.cAccent
                    }
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 3
                        width: 8.5
                        height: 8.5
                        rotation: 45
                        color: timelineRoot.host.cAccent
                        antialiasing: true
                    }
                }
            }

            Text {
                anchors.centerIn: parent
                visible: timelineRoot.host.filteredItems.length === 0
                text: timelineRoot.host.allItems.length === 0
                      ? "Clipboard history is empty — copy text or take a screenshot"
                      : "No clips match current filter"
                textFormat: Text.PlainText
                font.family: timelineRoot.host.fontMono
                font.pixelSize: timelineRoot.host.fs12
                color: timelineRoot.host.cSubtext
                z: 30
            }
        }
    }
}
