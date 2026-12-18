// =========================================================================
// [UX] DEVX CLIPBOARD — MULTI-TRACK MAGNETIC NLE TIMELINE & RAZOR PLAYHEAD
// =========================================================================
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import "../../theme"
import "../../services"
import "../Shared"

        Rectangle {
    required property var host
    readonly property var root: host
    property var searchInput: null
            property alias listRef: timelineList
            radius: root.r(20)
            color: Qt.alpha(root.cBgCard, 0.92)
            border.width: 1
            border.color: root.cBorder
            clip: true

            RowLayout {
                anchors.fill: parent
                spacing: 0

                // ---------------------------------------------------------
                // СЛЕВА (width: 96px): INTERACTIVE TRACK CONTROL HEADERS
                // ---------------------------------------------------------
                Rectangle {
                    Layout.preferredWidth: 96
                    Layout.fillHeight: true
                    color: Qt.alpha(root.cBgBase, 0.72)

                    ColumnLayout {
                        anchors.fill: parent
                        spacing: 0

                        // Угол линейки времени (26px)
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 26
                            color: Qt.alpha(root.cBgCard, 0.95)

                            Text {
                                anchors.centerIn: parent
                                text: "24 FPS"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: root.fs(9)
                                font.bold: true
                                color: root.cSubtext
                            }

                            Rectangle {
                                anchors.bottom: parent.bottom
                                width: parent.width
                                height: 1
                                color: root.cBorder
                            }
                        }

                        // ДОРОЖКА V1 // IMG (Клик переключает фильтр IMG / MAIN)
                        Item {
                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            readonly property bool v1Filtered: root.activeTab === 3

                            Rectangle {
                                anchors.fill: parent
                                color: parent.v1Filtered
                                       ? Qt.alpha(root.cSecondary, 0.22)
                                       : (v1HdrM.containsMouse ? Qt.alpha(root.cText, 0.06) : "transparent")
                            }

                            // Левый цветовой индикатор дорожки V1
                            Rectangle {
                                anchors.left: parent.left
                                anchors.top: parent.top
                                anchors.bottom: parent.bottom
                                width: 4
                                color: root.cSecondary
                            }

                            Column {
                                anchors.centerIn: parent
                                spacing: 3

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: "V1 // IMG"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: root.fs(10)
                                    font.bold: true
                                    color: parent.parent.v1Filtered ? root.cSecondary : root.cText
                                }

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: root.pad2(root.poolCounts[3]) + " CLIPS"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: root.fs(8)
                                    color: root.cSubtext
                                }
                            }

                            Rectangle {
                                anchors.bottom: parent.bottom
                                width: parent.width
                                height: 1
                                color: root.cBorder
                            }

                            MouseArea {
                                id: v1HdrM
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.activeTab = (root.activeTab === 3) ? 0 : 3;
                                    searchInput.forceActiveFocus();
                                }
                            }
                        }

                        // ДОРОЖКА T1 // TXT (Клик переключает фильтр TEXT / MAIN)
                        Item {
                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            readonly property bool t1Filtered: root.activeTab === 2

                            Rectangle {
                                anchors.fill: parent
                                color: parent.t1Filtered
                                       ? Qt.alpha(root.cAccent, 0.22)
                                       : (t1HdrM.containsMouse ? Qt.alpha(root.cText, 0.06) : "transparent")
                            }

                            // Левый цветовой индикатор дорожки T1
                            Rectangle {
                                anchors.left: parent.left
                                anchors.top: parent.top
                                anchors.bottom: parent.bottom
                                width: 4
                                color: root.cAccent
                            }

                            Column {
                                anchors.centerIn: parent
                                spacing: 3

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: "T1 // TXT"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: root.fs(10)
                                    font.bold: true
                                    color: parent.parent.t1Filtered ? root.cAccent : root.cText
                                }

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: root.pad2(root.poolCounts[2]) + " CLIPS"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: root.fs(8)
                                    color: root.cSubtext
                                }
                            }

                            MouseArea {
                                id: t1HdrM
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.activeTab = (root.activeTab === 2) ? 0 : 2;
                                    searchInput.forceActiveFocus();
                                }
                            }
                        }
                    }

                    // Вертикальный разделитель заголовков дорожек
                    Rectangle {
                        anchors.right: parent.right
                        width: 1
                        height: parent.height
                        color: root.cBorder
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

                    readonly property int baseClipWidth: Math.round(182 * root.clipZoom)
                    readonly property int clipGap: 6
                    readonly property int clipPitch: baseClipWidth + clipGap

                    // 1. ЛИНЕЙКА ТАЙМКОДА (TIMECODE RULER, height: 26px)
                    Rectangle {
                        id: timecodeRuler
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        height: 26
                        color: Qt.alpha(root.cBgBase, 0.88)
                        z: 10

                        // Кадровые и секундные риски, привязанные к смещению ленты
                        Row {
                            id: rulerTickStrip
                            readonly property real offsetMod: timelineList.contentX % 120
                            x: Math.round(-offsetMod) - 120
                            height: parent.height
                            spacing: 0

                            Repeater {
                                model: Math.ceil(timelineTrackViewport.width / 120) + 4
                                Item {
                                    required property int index
                                    width: 120
                                    height: 26

                                    // Секундная риска
                                    Rectangle {
                                        x: 0
                                        anchors.bottom: parent.bottom
                                        width: 1
                                        height: 11
                                        color: Qt.alpha(root.cText, 0.35)
                                    }

                                    // Мелкие кадровые деления
                                    Repeater {
                                        model: 5
                                        Rectangle {
                                            required property int index
                                            x: (index + 1) * 20
                                            anchors.bottom: parent.bottom
                                            width: 1
                                            height: 5
                                            color: Qt.alpha(root.cText, 0.16)
                                        }
                                    }
                                }
                            }
                        }

                        // Тонкая золотая линия интерполяции ключевых кадров на линейке
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width
                            height: 1
                            color: Qt.alpha(root.cGold, 0.25)
                            visible: root.poolCounts[1] > 0
                        }

                        Rectangle {
                            anchors.bottom: parent.bottom
                            width: parent.width
                            height: 1
                            color: root.cBorder
                        }
                    }

                    // Разделитель между дорожками V1 и T1
                    Rectangle {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        y: 26 + Math.round((parent.height - 26) / 2)
                        height: 1
                        color: Qt.alpha(root.cBorder, 0.65)
                        z: 2
                    }

                    // 2. ГОРИЗОНТАЛЬНАЯ МОНТАЖНАЯ ЛЕНТА КЛИПОВ
                    ListView {
                        id: timelineList
                        anchors.fill: parent
                        orientation: ListView.Horizontal
                        model: root.filteredItems
                        currentIndex: root.selectedIndex
                        onCurrentIndexChanged: {
                            if (root.viewMode === "timeline" && currentIndex >= 0 && root.selectedIndex !== currentIndex) {
                                root.selectedIndex = currentIndex;
                            }
                        }

                        preferredHighlightBegin: Math.max(0, Math.round((width - timelineTrackViewport.clipPitch) / 2))
                        preferredHighlightEnd: Math.max(0, Math.round((width + timelineTrackViewport.clipPitch) / 2))
                        highlightRangeMode: ListView.StrictlyEnforceRange
                        highlightMoveDuration: root.dur(220)
                        boundsBehavior: Flickable.DragAndOvershootBounds
                        z: 5

                        WheelHandler {
                            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                            property real accum: 0
                            onWheel: function(event) {
                                const delta = Math.abs(event.angleDelta.x) > Math.abs(event.angleDelta.y)
                                            ? event.angleDelta.x : event.angleDelta.y;
                                if (event.modifiers & Qt.ControlModifier) {
                                    root.adjustClipZoom(delta > 0 ? 0.15 : -0.15);
                                    event.accepted = true;
                                    return;
                                }
                                root.addVelocityImpulse(Math.min(1.0, Math.abs(delta) / 140.0));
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

                            readonly property bool isSel: index === root.selectedIndex
                            readonly property bool isImg: modelData.type === "image"
                            readonly property bool isPinned: Boolean(modelData.pinned)
                            readonly property bool isDeleting: root.deletingItemId === modelData.id
                            readonly property real collapseK: isDeleting ? (1.0 - root.deleteCollapseProgress) : 1.0

                            width: Math.round(timelineTrackViewport.clipPitch * collapseK)
                            height: timelineList.height
                            opacity: collapseK

                            // Velocity Time-Remap Stretch при быстрой прокрутке
                            scale: root.fxHeavy ? (1.0 + root.velocityStretch * 0.04) : 1.0

                            // Золотой ромб ключевого кадра ◆ на линейке таймкода (сверху)
                            Item {
                                anchors.horizontalCenter: parent.horizontalCenter
                                y: 6 + (root.keyframeDropId === clipSlot.modelData.id ? root.keyframeDropY : 0)
                                width: 14
                                height: 14
                                visible: clipSlot.isPinned
                                scale: root.keyframeDropId === clipSlot.modelData.id ? root.keyframeDropScale : 1.0
                                z: 20

                                Rectangle {
                                    anchors.centerIn: parent
                                    width: 9
                                    height: 9
                                    rotation: 45
                                    color: root.cGold
                                    border.width: 1
                                    border.color: "#ffffff"
                                }
                            }

                            // ДВЕ ДОРОЖКИ ВНУТРИ СЛОТА (V1 сверху, T1 снизу)
                            ColumnLayout {
                                anchors.top: parent.top
                                anchors.topMargin: 26
                                anchors.bottom: parent.bottom
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.rightMargin: timelineTrackViewport.clipGap
                                spacing: 0

                                // -----------------------------------------
                                // ДОРОЖКА V1 (VISUAL: СКРИНШОТЫ + OCR/TeX)
                                // -----------------------------------------
                                Item {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true

                                    // Пустая направляющая дорожки, если клип текстовый
                                    Rectangle {
                                        anchors.fill: parent
                                        anchors.margins: 5
                                        radius: root.r(8)
                                        color: Qt.alpha(root.cText, 0.02)
                                        visible: !clipSlot.isImg
                                    }

                                    // Активный клип V1 (Изображение)
                                    Rectangle {
                                        anchors.fill: parent
                                        anchors.margins: 4
                                        visible: clipSlot.isImg
                                        radius: root.r(10)
                                        color: clipSlot.isSel ? Qt.alpha(root.cBgElevated, 0.98) : Qt.alpha(root.cBgBase, 0.88)
                                        border.width: clipSlot.isSel ? 2 : 1
                                        border.color: clipSlot.isSel ? root.cAccent : Qt.alpha(root.cSecondary, 0.55)
                                        clip: true

                                        // Левый цветной торец V1
                                        Rectangle {
                                            anchors.left: parent.left
                                            anchors.top: parent.top
                                            anchors.bottom: parent.bottom
                                            width: 4
                                            color: root.cSecondary
                                        }

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 8
                                            anchors.rightMargin: 6
                                            anchors.topMargin: 5
                                            anchors.bottomMargin: 5
                                            spacing: 7

                                            // Киноплёночная миниатюра скриншота
                                            Rectangle {
                                                Layout.preferredWidth: Math.min(68, Math.round(parent.height * 1.4))
                                                Layout.fillHeight: true
                                                radius: root.r(6)
                                                color: root.cBgCard
                                                clip: true

                                                Image {
                                                    anchors.fill: parent
                                                    source: (clipSlot.isImg && clipSlot.modelData.imagePath)
                                                            ? ("file://" + clipSlot.modelData.imagePath) : ""
                                                    sourceSize: Qt.size(160, 100)
                                                    fillMode: Image.PreserveAspectCrop
                                                    asynchronous: true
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
                                                    font.family: "JetBrainsMono Nerd Font"
                                                    font.pixelSize: root.fs(10)
                                                    font.bold: true
                                                    color: clipSlot.isSel ? root.cText : root.cSubtext
                                                    elide: Text.ElideRight
                                                }

                                                // Ярлык OCR или TeX, если текст уже распознан
                                                Rectangle {
                                                    readonly property bool hasTex: (clipSlot.modelData.ocrLatex || "") !== ""
                                                    readonly property bool hasOcr: (clipSlot.modelData.ocrText || "") !== ""
                                                    visible: hasTex || hasOcr
                                                    width: Math.round(v1OcrTag.implicitWidth + 8)
                                                    height: 15
                                                    radius: root.r(4)
                                                    color: Qt.alpha(root.cAccent, 0.22)

                                                    Text {
                                                        id: v1OcrTag
                                                        anchors.centerIn: parent
                                                        text: parent.hasTex ? "TeX" : "OCR"
                                                        font.family: "JetBrainsMono Nerd Font"
                                                        font.pixelSize: root.fs(8)
                                                        font.bold: true
                                                        color: root.cAccent
                                                    }
                                                }
                                            }
                                        }

                                        // Угловой золотой ромб ◆ у закреплённого клипа
                                        Rectangle {
                                            anchors.top: parent.top
                                            anchors.right: parent.right
                                            anchors.margins: 4
                                            width: 7
                                            height: 7
                                            rotation: 45
                                            color: root.cGold
                                            visible: clipSlot.isPinned
                                        }
                                    }
                                }

                                // -----------------------------------------
                                // ДОРОЖКА T1 (TEXT: АУДИОВОЛНА + ЦВЕТНОЙ ТОРЕЦ)
                                // -----------------------------------------
                                Item {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true

                                    // Пустая направляющая дорожки, если клип — изображение
                                    Rectangle {
                                        anchors.fill: parent
                                        anchors.margins: 5
                                        radius: root.r(8)
                                        color: Qt.alpha(root.cText, 0.02)
                                        visible: clipSlot.isImg
                                    }

                                    // Активный клип T1 (Текст / Код / URL / OCR)
                                    Rectangle {
                                        anchors.fill: parent
                                        anchors.margins: 4
                                        visible: !clipSlot.isImg
                                        radius: root.r(10)
                                        color: clipSlot.isSel ? Qt.alpha(root.cBgElevated, 0.98) : Qt.alpha(root.cBgBase, 0.88)
                                        border.width: clipSlot.isSel ? 2 : 1
                                        border.color: clipSlot.isSel ? root.cAccent : root.cBorder
                                        clip: true

                                        readonly property string subType: (clipSlot.modelData.subtype || "txt").toLowerCase()
                                        readonly property color edgeColor: {
                                            if (subType === "code") return "#38BDF8";
                                            if (subType === "url") return "#34D399";
                                            if (subType.indexOf("ocr") !== -1 || subType.indexOf("latex") !== -1) return "#F472B6";
                                            return root.cAccent;
                                        }

                                        // Цветной левый торец подтипа (CODE / URL / LATEX / TXT)
                                        Rectangle {
                                            anchors.left: parent.left
                                            anchors.top: parent.top
                                            anchors.bottom: parent.bottom
                                            width: 4
                                            color: parent.edgeColor
                                        }

                                        // Процедурная аудиоволна внутри текстового клипа (детерминированная по тексту)
                                        Row {
                                            anchors.left: parent.left
                                            anchors.right: parent.right
                                            anchors.bottom: parent.bottom
                                            anchors.leftMargin: 8
                                            anchors.rightMargin: 6
                                            anchors.bottomMargin: 4
                                            height: 20
                                            spacing: 2
                                            opacity: clipSlot.isSel ? 0.52 : 0.28

                                            Repeater {
                                                model: 24
                                                Item {
                                                    required property int index
                                                    width: Math.max(2, Math.floor((parent.width - 46) / 24))
                                                    height: 20

                                                    readonly property string txtStr: clipSlot.modelData.content || "clip"
                                                    readonly property int codeVal: txtStr.charCodeAt(index % Math.max(1, txtStr.length)) || 65
                                                    readonly property real normAmp: (((codeVal * 37 + index * 19 + txtStr.length * 7) % 100) / 100.0)

                                                    Rectangle {
                                                        anchors.bottom: parent.bottom
                                                        width: parent.width
                                                        height: Math.max(3, Math.round(3 + parent.normAmp * 16))
                                                        radius: 1
                                                        color: clipSlot.isSel ? root.cAccent : parent.parent.parent.edgeColor
                                                    }
                                                }
                                            }
                                        }

                                        // Текстовый заголовок клипа и тег
                                        ColumnLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 9
                                            anchors.rightMargin: 8
                                            anchors.topMargin: 5
                                            anchors.bottomMargin: 5
                                            spacing: 2

                                            RowLayout {
                                                Layout.fillWidth: true
                                                spacing: 4

                                                Text {
                                                    text: parent.parent.parent.subType.toUpperCase().replace("OCR_", "")
                                                    font.family: "JetBrainsMono Nerd Font"
                                                    font.pixelSize: root.fs(8)
                                                    font.bold: true
                                                    color: parent.parent.parent.edgeColor
                                                }

                                                Item { Layout.fillWidth: true }

                                                Text {
                                                    text: clipSlot.modelData.timestamp || ""
                                                    font.family: "JetBrainsMono Nerd Font"
                                                    font.pixelSize: root.fs(8)
                                                    color: root.cSubtext
                                                }
                                            }

                                            Text {
                                                Layout.fillWidth: true
                                                text: (clipSlot.modelData.content || "").replace(/\s+/g, " ")
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: root.fs(10)
                                                font.bold: clipSlot.isSel
                                                color: clipSlot.isSel ? root.cText : root.cSubtext
                                                elide: Text.ElideRight
                                            }

                                            Item { Layout.fillHeight: true }
                                        }

                                        // Угловой золотой ромб ◆ у закреплённого клипа
                                        Rectangle {
                                            anchors.top: parent.top
                                            anchors.right: parent.right
                                            anchors.margins: 4
                                            width: 7
                                            height: 7
                                            rotation: 45
                                            color: root.cGold
                                            visible: clipSlot.isPinned
                                        }
                                    }
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (clipSlot.isSel) {
                                        root.activateCurrentItem(false);
                                    } else {
                                        timelineList.currentIndex = clipSlot.index;
                                        searchInput.forceActiveFocus();
                                    }
                                }
                            }
                        }
                    }

                    // 3. НЕПОДВИЖНЫЙ ЦЕНТРАЛЬНЫЙ ПЛЕЙХЕД («RAZOR BLADE») С МАГНИТНЫМ ЩЕЛЧКОМ
                    Item {
                        id: centerPlayhead
                        x: Math.round(parent.width / 2) - 8
                        y: 0
                        width: 16
                        height: parent.height
                        z: 50

                        // Световой ореол плейхеда
                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: 12
                            width: 10
                            height: parent.height - 12
                            color: Qt.alpha(root.cAccent, 0.18 + Math.max(0, (root.snapPulse - 1.0) * 0.45))
                        }

                        // Прострел Razor Slice при смене фильтров
                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: 0
                            width: 4
                            height: parent.height
                            color: root.cCyan
                            opacity: root.fxHeavy ? (1.0 - root.razorSliceProgress) * 0.85 : 0.0
                            visible: root.fxHeavy && root.razorSliceProgress > 0.001 && root.razorSliceProgress < 0.999
                        }

                        // Вертикальная акцентная линия 2px
                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: 12
                            width: 2
                            height: parent.height - 12
                            color: root.cAccent
                        }

                        // Пятиугольная шапка плейхеда (▼) с пружинным щелчком snapPulse
                        Canvas {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: 2
                            width: 14
                            height: 13
                            scale: root.fxHeavy ? root.snapPulse : 1.0
                            onPaint: {
                                const ctx = getContext("2d");
                                ctx.clearRect(0, 0, width, height);
                                const ac = root.cAccent;
                                ctx.fillStyle = Qt.rgba(ac.r, ac.g, ac.b, 1.0).toString();
                                ctx.beginPath();
                                ctx.moveTo(1, 0);
                                ctx.lineTo(13, 0);
                                ctx.lineTo(13, 7);
                                ctx.lineTo(7, 13);
                                ctx.lineTo(1, 7);
                                ctx.closePath();
                                ctx.fill();
                            }

                            Connections {
                                target: root
                                function onCAccentChanged() { parent.requestPaint(); }
                            }
                        }
                    }

                    // Пустое состояние таймлайна
                    Text {
                        anchors.centerIn: parent
                        visible: root.filteredItems.length === 0
                        text: root.allItems.length === 0
                              ? "Clipboard history is empty — copy text or take a screenshot"
                              : "No clips match current filter"
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: root.fs(12)
                        color: root.cSubtext
                        z: 30
                    }
                }
            }
        }

