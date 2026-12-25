pragma ComponentBehavior: Bound
// =========================================================================
// [UX] DEVX FASTFETCH — TERMINAL SPLIT-STAGE PREVIEW & INTERACTIVE LOGO GRID
// =========================================================================
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls

RowLayout {
    id: stageRoot
    required property var host
    property alias stageStaticImg: stageStaticImg
    property alias stageAnimImg: stageAnimImg
    property alias logoGrid: logoGrid

    Layout.fillWidth: true
    Layout.fillHeight: true
    spacing: 12

    readonly property var ffKeys: ["OS", "Kernel", "WM", "Shell", "CPU", "Logo", "Dims"]

    // 1. ЛЕВАЯ КОЛОНКА: Адаптивная сетка логотипов
    Rectangle {
        Layout.fillWidth: true
        Layout.fillHeight: true
        radius: stageRoot.host.rad20
        color: stageRoot.host.cGridBg
        border.width: 1
        border.color: stageRoot.host.cGridBorder

        // Пустое состояние сетки (ленивый Loader)
        Loader {
            anchors.centerIn: parent
            active: stageRoot.host.filteredLogos.length === 0
            visible: active
            sourceComponent: Component {
                Column {
                    spacing: 10
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "\uf115"
                        textFormat: Text.PlainText
                        font.family: stageRoot.host.fontMono
                        font.pixelSize: 34
                        color: stageRoot.host.cTextDim
                        opacity: 0.55
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: stageRoot.host.searchQuery !== "" ? "No matching logos" : "No logos in fastfetch/logos"
                        textFormat: Text.PlainText
                        font.family: stageRoot.host.fontUi
                        font.pixelSize: stageRoot.host.fs13
                        color: stageRoot.host.cTextDim
                    }
                }
            }
        }

        GridView {
            id: logoGrid
            anchors.fill: parent
            anchors.margins: 8
            clip: true
            reuseItems: true
            cacheBuffer: 340
            pixelAligned: true
            boundsBehavior: Flickable.StopAtBounds
            interactive: contentHeight > height

            readonly property int cols: Math.max(2, Math.floor(width / 156))
            cellWidth: Math.floor(width / cols)
            cellHeight: 168
            model: stageRoot.host.filteredLogos
            currentIndex: stageRoot.host.selectedIdx

            onCurrentIndexChanged: if (currentIndex >= 0) positionViewAtIndex(currentIndex, GridView.Contain)

            // Пружинная плавающая подложка выделения
            highlightFollowsCurrentItem: false
            highlight: Item {
                id: gridSpringHighlight
                width: logoGrid.cellWidth
                height: logoGrid.cellHeight
                visible: stageRoot.host.clipPreviewItem === null && stageRoot.host.selectedIdx >= 0 && logoGrid.currentItem !== null
                x: logoGrid.currentItem ? logoGrid.currentItem.x : 0
                y: logoGrid.currentItem ? logoGrid.currentItem.y : 0

                Behavior on x {
                    enabled: stageRoot.host.animActive
                    SpringAnimation { spring: 5.4; damping: 0.34; mass: 0.52 }
                }
                Behavior on y {
                    enabled: stageRoot.host.animActive
                    SpringAnimation { spring: 5.4; damping: 0.34; mass: 0.52 }
                }

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 5
                    radius: stageRoot.host.rad18
                    color: stageRoot.host.cHighlightBg
                    border.width: 1.5
                    border.color: stageRoot.host.accent
                }
            }

            ScrollBar.vertical: ScrollBar {
                width: 4
                policy: ScrollBar.AsNeeded
                contentItem: Rectangle {
                    radius: 2
                    color: stageRoot.host.cAccent45
                }
            }

            delegate: Item {
                id: cardSlot
                required property var modelData
                required property int index
                readonly property bool isSel: stageRoot.host.clipPreviewItem === null && index === stageRoot.host.selectedIdx
                readonly property bool isAnim: Boolean(modelData.isAnim)
                readonly property string fileUrl: modelData._fileUrl || ("file://" + modelData.path.replace(/#/g, "%23"))

                width: logoGrid.cellWidth
                height: logoGrid.cellHeight

                Component {
                    id: staticThumbComp
                    Image {
                        source: cardSlot.fileUrl
                        fillMode: Image.PreserveAspectFit
                        asynchronous: true
                        cache: true
                        sourceSize: Qt.size(220, 220)
                    }
                }

                Component {
                    id: animThumbComp
                    AnimatedImage {
                        source: cardSlot.fileUrl
                        fillMode: Image.PreserveAspectFit
                        playing: cardSlot.isAnim && !stageRoot.host.perfMode && cardSlot.visible && (cardSlot.isSel || cardMa.containsMouse)
                        asynchronous: true
                        cache: true
                    }
                }

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 5
                    radius: stageRoot.host.rad18
                    color: cardSlot.isSel ? "transparent" : (cardMa.containsMouse ? stageRoot.host.cCardHover : stageRoot.host.cCardBg)
                    border.width: cardSlot.isSel ? 0 : 1
                    border.color: stageRoot.host.cText06
                    scale: cardMa.pressed ? 0.95 : ((stageRoot.host.hoverFx && cardSlot.isSel) ? 1.02 : 1.0)
                    Behavior on color { enabled: stageRoot.host.animActive; ColorAnimation { duration: stageRoot.host.dur(130) } }
                    Behavior on scale { enabled: stageRoot.host.animActive; NumberAnimation { duration: stageRoot.host.dur(150); easing.type: stageRoot.host.easeEmph; easing.overshoot: stageRoot.host.overshoot } }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 8
                        spacing: 6

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: stageRoot.host.rad12
                            color: stageRoot.host.cThumbBg

                            // Single Loader: instantiates Image OR AnimatedImage (never both!)
                            Loader {
                                anchors.fill: parent
                                anchors.margins: 6
                                sourceComponent: cardSlot.isAnim ? animThumbComp : staticThumbComp
                            }

                            // Бейдж GIF / IMG
                            Rectangle {
                                anchors.top: parent.top
                                anchors.right: parent.right
                                anchors.margins: 6
                                width: Math.round(typeLbl.implicitWidth + 10)
                                height: 18
                                radius: stageRoot.host.rad8
                                color: cardSlot.isAnim ? stageRoot.host.accent : stageRoot.host.cBadgeImgBg

                                Text {
                                    id: typeLbl
                                    anchors.fill: parent
                                    horizontalAlignment: Text.AlignHCenter
                                    verticalAlignment: Text.AlignVCenter
                                    text: cardSlot.isAnim ? "GIF" : "IMG"
                                    textFormat: Text.PlainText
                                    font.family: stageRoot.host.fontMono
                                    font.pixelSize: stageRoot.host.fs8
                                    font.bold: true
                                    color: cardSlot.isAnim ? stageRoot.host.cOnAccent : stageRoot.host.cText
                                }
                            }

                            // Индекс быстрого доступа (Alt+1..9)
                            Rectangle {
                                visible: cardSlot.index < 9
                                anchors.top: parent.top
                                anchors.left: parent.left
                                anchors.margins: 6
                                width: 18
                                height: 18
                                radius: stageRoot.host.rad6
                                color: stageRoot.host.cBadgeIdxBg
                                Text {
                                    anchors.fill: parent
                                    horizontalAlignment: Text.AlignHCenter
                                    verticalAlignment: Text.AlignVCenter
                                    text: String(cardSlot.index + 1)
                                    textFormat: Text.PlainText
                                    font.family: stageRoot.host.fontMono
                                    font.pixelSize: stageRoot.host.fs8
                                    color: stageRoot.host.cTextDim
                                }
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            text: cardSlot.modelData.name
                            textFormat: Text.PlainText
                            font.family: stageRoot.host.fontUi
                            font.pixelSize: stageRoot.host.fs11
                            font.bold: cardSlot.isSel
                            color: cardSlot.isSel ? stageRoot.host.accent : stageRoot.host.cText
                            elide: Text.ElideRight
                        }
                    }

                    MouseArea {
                        id: cardMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: stageRoot.host.selectedIdx = cardSlot.index
                        onClicked: stageRoot.host.applyLogo(cardSlot.modelData)
                    }
                }
            }
        }
    }

    // 2. ПРАВАЯ КОЛОНКА (~415px): ЖИВОЙ МАКЕТ ТЕРМИНАЛА FASTFETCH
    Rectangle {
        id: terminalStage
        Layout.preferredWidth: 415
        Layout.fillHeight: true
        radius: stageRoot.host.rad20
        color: stageRoot.host.termBgMode === "dark" ? "#0b0d12"
             : (stageRoot.host.termBgMode === "light" ? "#f4f5f8" : stageRoot.host.cTermBgMatugen)
        border.width: 1
        border.color: stageRoot.host.cTermBorder

        readonly property color tText: stageRoot.host.termBgMode === "light" ? "#16181d" : stageRoot.host.sysText
        readonly property color tDim: stageRoot.host.termBgMode === "light" ? "#5c6270" : stageRoot.host.sysSubtext
        readonly property color tText07: stageRoot.host.glass(tText, 0.07)
        readonly property color tText08: stageRoot.host.glass(tText, 0.08)
        readonly property color tText10: Qt.alpha(tText, 0.10)
        readonly property color tText16: Qt.alpha(tText, 0.16)
        readonly property var bgOpts: [
            { id: "matugen", label: "Theme" },
            { id: "dark",    label: "OLED" },
            { id: "light",   label: "Light" }
        ]
        readonly property var clipActions: [
            { label: "Copy Img",  act: "img" },
            { label: "Copy Path", act: "path" },
            { label: "Copy URI",  act: "uri" },
            { label: "Copy CLI",  act: "cli" }
        ]

        Behavior on color { enabled: stageRoot.host.animActive; ColorAnimation { duration: stageRoot.host.dur(180) } }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 14
            spacing: 10

            // Шапка окна терминала
            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Row {
                    spacing: 6
                    Rectangle { width: 10; height: 10; radius: 5; color: "#ff5f56" }
                    Rectangle { width: 10; height: 10; radius: 5; color: "#ffbd2e" }
                    Rectangle { width: 10; height: 10; radius: 5; color: "#27c93f" }
                }

                Text {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    text: "kitty — fastfetch"
                    textFormat: Text.PlainText
                    font.family: stageRoot.host.fontMono
                    font.pixelSize: stageRoot.host.fs10
                    color: terminalStage.tDim
                    elide: Text.ElideRight
                }

                // Индикатор режима static <-> anim
                Rectangle {
                    Layout.preferredWidth: Math.round(modeBadgeTxt.implicitWidth + 14)
                    Layout.preferredHeight: 22
                    radius: stageRoot.host.rad11
                    scale: stageRoot.host.modeBadgePulse
                    color: stageRoot.host.willSwitchMode ? stageRoot.host.cGold22 : stageRoot.host.cAccent18
                    border.width: 1
                    border.color: stageRoot.host.willSwitchMode ? stageRoot.host.cGold : stageRoot.host.cAccent45

                    Text {
                        id: modeBadgeTxt
                        anchors.fill: parent
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        text: stageRoot.host.willSwitchMode
                              ? (stageRoot.host.currentMode + " → " + stageRoot.host.activeTargetMode)
                              : ("MODE: " + stageRoot.host.activeTargetMode.toUpperCase())
                        textFormat: Text.PlainText
                        font.family: stageRoot.host.fontMono
                        font.pixelSize: stageRoot.host.fs9
                        font.bold: true
                        color: stageRoot.host.willSwitchMode ? stageRoot.host.cGold : stageRoot.host.accent
                    }
                }
            }

            // Панель настроек сцены
            RowLayout {
                Layout.fillWidth: true
                spacing: 5

                Repeater {
                    model: terminalStage.bgOpts
                    delegate: Rectangle {
                        id: bgOpt
                        required property var modelData
                        readonly property bool active: stageRoot.host.termBgMode === modelData.id
                        Layout.preferredWidth: Math.round(bgOptTxt.implicitWidth + 14)
                        Layout.preferredHeight: 22
                        radius: stageRoot.host.rad8
                        color: active ? stageRoot.host.accent : terminalStage.tText08
                        Text {
                            id: bgOptTxt
                            anchors.fill: parent
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            text: bgOpt.modelData.label
                            textFormat: Text.PlainText
                            font.family: stageRoot.host.fontMono
                            font.pixelSize: stageRoot.host.fs9
                            font.bold: bgOpt.active
                            color: bgOpt.active ? stageRoot.host.cOnAccent : terminalStage.tDim
                        }
                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: false
                            cursorShape: Qt.PointingHandCursor
                            onClicked: stageRoot.host.termBgMode = bgOpt.modelData.id
                        }
                    }
                }

                Item { Layout.fillWidth: true }

                // Fit / Crop / Pixel
                Rectangle {
                    Layout.preferredWidth: Math.round(fitLbl.implicitWidth + 14)
                    Layout.preferredHeight: 22
                    radius: stageRoot.host.rad8
                    color: terminalStage.tText08
                    Text {
                        id: fitLbl
                        anchors.fill: parent
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        text: stageRoot.host.logoFitMode.toUpperCase()
                        textFormat: Text.PlainText
                        font.family: stageRoot.host.fontMono
                        font.pixelSize: stageRoot.host.fs9
                        font.bold: true
                        color: stageRoot.host.accent
                    }
                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: false
                        cursorShape: Qt.PointingHandCursor
                        onClicked: stageRoot.host.logoFitMode = stageRoot.host.logoFitMode === "fit" ? "crop" : (stageRoot.host.logoFitMode === "crop" ? "pixel" : "fit")
                    }
                }

                // Шахматка прозрачности
                Rectangle {
                    Layout.preferredWidth: 24
                    Layout.preferredHeight: 22
                    radius: stageRoot.host.rad8
                    color: stageRoot.host.showCheckerboard ? stageRoot.host.cAccent22 : terminalStage.tText08
                    Text {
                        anchors.fill: parent
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        text: "\uf00a"
                        textFormat: Text.PlainText
                        font.family: stageRoot.host.fontMono
                        font.pixelSize: stageRoot.host.fs9
                        color: stageRoot.host.showCheckerboard ? stageRoot.host.accent : terminalStage.tDim
                    }
                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: false
                        cursorShape: Qt.PointingHandCursor
                        onClicked: stageRoot.host.showCheckerboard = !stageRoot.host.showCheckerboard
                    }
                }
            }

            // СЦЕНА РЕНДЕРА FASTFETCH
            Rectangle {
                id: fetchStageFrame
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: stageRoot.host.rad14
                color: stageRoot.host.termBgMode === "light" ? stageRoot.host.cStageInnerLight : stageRoot.host.cStageInnerDark
                border.width: 1
                border.color: terminalStage.tText08
                clip: stageRoot.host.fxHeavy && stageRoot.host.applyScanY >= 0.0

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 12

                    // Слот логотипа в терминале
                    Rectangle {
                        id: logoStageBox
                        Layout.preferredWidth: 156
                        Layout.fillHeight: true
                        radius: stageRoot.host.rad12
                        color: "transparent"
                        clip: stageRoot.host.logoFitMode === "crop"

                        // Шахматная сетка альфа-канала (ленивый Loader + GPU layer cache)
                        Loader {
                            anchors.fill: parent
                            active: stageRoot.host.showCheckerboard && !stageRoot.host.perfMode
                            sourceComponent: Component {
                                Canvas {
                                    id: checkerCanvas
                                    opacity: 0.09
                                    layer.enabled: true
                                    renderStrategy: Canvas.Cooperative
                                    onPaint: {
                                        const ctx = getContext("2d");
                                        ctx.clearRect(0, 0, width, height);
                                        const sz = 10;
                                        const c = terminalStage.tText;
                                        ctx.fillStyle = Qt.rgba(c.r, c.g, c.b, 1).toString();
                                        for (let y = 0; y < height; y += sz) {
                                            for (let x = ((y / sz) % 2) * sz; x < width; x += sz * 2) {
                                                ctx.fillRect(x, y, sz, sz);
                                            }
                                        }
                                    }
                                    Connections {
                                        target: stageRoot.host
                                        function onTermBgModeChanged() { checkerCanvas.requestPaint(); }
                                    }
                                }
                            }
                        }

                        Item {
                            id: stageImgHost
                            anchors.fill: parent
                            anchors.margins: 6
                            scale: stageRoot.host.fxHeavy ? stageRoot.host.stageScale : 1.0
                            transform: Translate { x: stageRoot.host.fxHeavy ? stageRoot.host.stageSlideX : 0 }

                            readonly property string activeUrl: stageRoot.host.activeItem
                                ? (stageRoot.host.activeItem._fileUrl || ("file://" + stageRoot.host.activeItem.path.replace(/#/g, "%23")))
                                : ""

                            Image {
                                id: stageStaticImg
                                anchors.fill: parent
                                visible: stageRoot.host.activeItem !== null && !stageRoot.host.activeItem.isAnim
                                source: (stageRoot.host.activeItem && !stageRoot.host.activeItem.isAnim) ? stageImgHost.activeUrl : ""
                                fillMode: stageRoot.host.logoFitMode === "crop" ? Image.PreserveAspectCrop : Image.PreserveAspectFit
                                smooth: stageRoot.host.logoFitMode !== "pixel"
                                sourceSize: Qt.size(320, 320)
                                asynchronous: true
                                cache: true
                            }

                            AnimatedImage {
                                id: stageAnimImg
                                anchors.fill: parent
                                visible: stageRoot.host.activeItem !== null && stageRoot.host.activeItem.isAnim
                                source: (stageRoot.host.activeItem && stageRoot.host.activeItem.isAnim) ? stageImgHost.activeUrl : ""
                                fillMode: stageRoot.host.logoFitMode === "crop" ? Image.PreserveAspectCrop : Image.PreserveAspectFit
                                smooth: stageRoot.host.logoFitMode !== "pixel"
                                playing: stageRoot.host.activeItem !== null && stageRoot.host.activeItem.isAnim
                                asynchronous: true
                                cache: true
                            }
                        }
                    }

                    // Имитация вывода строк Fastfetch (статическая модель — 0 пересозданий при навигации!)
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: 5

                        Text {
                            Layout.fillWidth: true
                            text: stageRoot.host.sysUserHost
                            textFormat: Text.PlainText
                            font.family: stageRoot.host.fontMono
                            font.pixelSize: stageRoot.host.fs11
                            font.bold: true
                            color: stageRoot.host.accent
                            elide: Text.ElideRight
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 1
                            color: terminalStage.tText16
                        }

                        Repeater {
                            model: stageRoot.ffKeys

                            delegate: RowLayout {
                                id: ffRow
                                required property string modelData
                                required property int index
                                Layout.fillWidth: true
                                spacing: 6

                                Text {
                                    Layout.preferredWidth: 46
                                    text: ffRow.modelData + ":"
                                    textFormat: Text.PlainText
                                    font.family: stageRoot.host.fontMono
                                    font.pixelSize: stageRoot.host.fs9
                                    font.bold: true
                                    color: stageRoot.host.accent
                                }
                                Text {
                                    Layout.fillWidth: true
                                    text: ffRow.index === 0 ? stageRoot.host.sysOs
                                        : (ffRow.index === 1 ? stageRoot.host.sysKernel
                                        : (ffRow.index === 2 ? stageRoot.host.sysWm
                                        : (ffRow.index === 3 ? stageRoot.host.sysShell
                                        : (ffRow.index === 4 ? stageRoot.host.sysCpu
                                        : (ffRow.index === 5 ? (stageRoot.host.activeItem ? stageRoot.host.activeItem.name : "—")
                                        : stageRoot.host.activeDimsText)))))
                                    textFormat: Text.PlainText
                                    font.family: stageRoot.host.fontMono
                                    font.pixelSize: stageRoot.host.fs9
                                    color: terminalStage.tText
                                    elide: Text.ElideRight
                                }
                            }
                        }

                        Item { Layout.fillHeight: true }

                        // Кликабельная палитра цветов Fastfetch (статическая модель: 6 свотчей)
                        Row {
                            spacing: 5
                            Repeater {
                                model: 6
                                delegate: Rectangle {
                                    id: swBox
                                    required property int index
                                    readonly property color swColor: index === 0 ? stageRoot.host.accent
                                                                   : (index === 1 ? stageRoot.host.sysAccent2
                                                                   : (index === 2 ? stageRoot.host.sysAccent3
                                                                   : (index === 3 ? stageRoot.host.sysAccent4
                                                                   : (index === 4 ? stageRoot.host.sysAccent5 : terminalStage.tText))))
                                    width: 22
                                    height: 14
                                    radius: stageRoot.host.rad4
                                    color: swColor
                                    scale: swatchMa.pressed ? 0.88 : (swatchMa.containsMouse ? 1.12 : 1.0)
                                    Behavior on scale { enabled: stageRoot.host.animActive; NumberAnimation { duration: stageRoot.host.dur(110) } }

                                    MouseArea {
                                        id: swatchMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: stageRoot.host.copyHexColor(swBox.swColor.toString().toUpperCase())
                                    }
                                }
                            }
                        }
                    }
                }

                // Лазерная линия сканирования (GPU Translate)
                Rectangle {
                    visible: stageRoot.host.fxHeavy && stageRoot.host.applyScanY >= 0.0 && stageRoot.host.applyScanY <= 1.0
                    width: parent.width
                    height: 3
                    y: 0
                    color: stageRoot.host.accent
                    transform: Translate { y: Math.round(fetchStageFrame.height * stageRoot.host.applyScanY) }

                    Rectangle {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.top
                        height: 28
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: "transparent" }
                            GradientStop { position: 1.0; color: stageRoot.host.cAccentScan35 }
                        }
                    }
                }
            }

            // Быстрая панель буфера обмена (Copy Img / Path / URI / CLI)
            GridLayout {
                Layout.fillWidth: true
                columns: 4
                columnSpacing: 5
                rowSpacing: 5

                Repeater {
                    model: terminalStage.clipActions
                    delegate: Rectangle {
                        id: cpBtn
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.preferredHeight: 28
                        radius: stageRoot.host.rad9
                        color: cpBtnMa.containsMouse ? stageRoot.host.cAccent20 : terminalStage.tText07
                        border.width: 1
                        border.color: cpBtnMa.containsMouse ? stageRoot.host.accent : terminalStage.tText10
                        scale: cpBtnMa.pressed ? 0.94 : 1.0
                        Behavior on color { enabled: stageRoot.host.animActive; ColorAnimation { duration: stageRoot.host.dur(120) } }
                        Behavior on scale { enabled: stageRoot.host.animActive; NumberAnimation { duration: stageRoot.host.dur(110) } }

                        Text {
                            anchors.fill: parent
                            anchors.leftMargin: 3
                            anchors.rightMargin: 3
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            elide: Text.ElideRight
                            text: cpBtn.modelData.label
                            textFormat: Text.PlainText
                            font.family: stageRoot.host.fontUi
                            font.pixelSize: stageRoot.host.fs10
                            font.weight: Font.Medium
                            color: cpBtnMa.containsMouse ? stageRoot.host.accent : terminalStage.tText
                        }

                        MouseArea {
                            id: cpBtnMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                const act = cpBtn.modelData.act;
                                if (act === "img") stageRoot.host.copyImageBinary();
                                else if (act === "path") stageRoot.host.copyPath(false);
                                else if (act === "uri") stageRoot.host.copyFileUri();
                                else if (act === "cli") stageRoot.host.copyFastfetchCmd();
                            }
                        }
                    }
                }
            }

            // Главная кнопка применения логотипа (Apply Logo ↵)
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 38
                radius: stageRoot.host.rad14
                color: applyBtnMa.containsMouse ? stageRoot.host.cAccentLight : stageRoot.host.accent
                scale: applyBtnMa.pressed ? 0.96 : 1.0
                Behavior on color { enabled: stageRoot.host.animActive; ColorAnimation { duration: stageRoot.host.dur(130) } }
                Behavior on scale { enabled: stageRoot.host.animActive; NumberAnimation { duration: stageRoot.host.dur(110) } }

                Row {
                    anchors.centerIn: parent
                    spacing: 8
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "\uf00c"
                        textFormat: Text.PlainText
                        font.family: stageRoot.host.fontMono
                        font.pixelSize: stageRoot.host.fs12
                        color: stageRoot.host.cOnAccent
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: stageRoot.host.clipPreviewItem !== null ? "Save & Apply Logo ↵" : "Apply Logo ↵"
                        textFormat: Text.PlainText
                        font.family: stageRoot.host.fontUi
                        font.pixelSize: stageRoot.host.fs12
                        font.bold: true
                        color: stageRoot.host.cOnAccent
                    }
                }

                MouseArea {
                    id: applyBtnMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: if (stageRoot.host.activeItem) stageRoot.host.applyLogo(stageRoot.host.activeItem)
                }
            }
        }
    }
}
