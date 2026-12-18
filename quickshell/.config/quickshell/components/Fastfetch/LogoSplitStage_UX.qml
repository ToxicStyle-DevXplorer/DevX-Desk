// =========================================================================
// [UX] DEVX FASTFETCH — TERMINAL SPLIT-STAGE PREVIEW & INTERACTIVE LOGO GRID
// =========================================================================
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import "../../theme"
import "../../services"
import "../Shared"

                    RowLayout {
    required property var host
    readonly property var root: host
    property alias stageStaticImg: stageStaticImg
    property alias stageAnimImg: stageAnimImg
    property alias logoGrid: logoGrid
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: 12

                        // 1. ЛЕВАЯ КОЛОНКА: Адаптивная сетка логотипов
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: root.r(20)
                            color: root.glass(root.cSurface, 0.44)
                            border.width: 1
                            border.color: root.glass(root.cText, 0.08)
                            clip: true

                            Column {
                                anchors.centerIn: parent
                                visible: root.filteredLogos.length === 0
                                spacing: 10
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: "\uf115"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 34
                                    color: root.cTextDim
                                    opacity: 0.55
                                }
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: root.searchQuery !== "" ? "No matching logos" : "No logos in fastfetch/logos"
                                    font.family: root.fontUi
                                    font.pixelSize: root.fs(13)
                                    color: root.cTextDim
                                }
                            }

                            GridView {
                                id: logoGrid
                                anchors.fill: parent
                                anchors.margins: 8
                                clip: true
                                readonly property int cols: Math.max(2, Math.floor(width / 156))
                                cellWidth: Math.floor(width / cols)
                                cellHeight: 168
                                model: root.filteredLogos
                                currentIndex: root.selectedIdx

                                onCurrentIndexChanged: if (currentIndex >= 0) positionViewAtIndex(currentIndex, GridView.Contain)

                                // Пружинная плавающая подложка выделения
                                highlightFollowsCurrentItem: false
                                highlight: Item {
                                    id: gridSpringHighlight
                                    width: logoGrid.cellWidth
                                    height: logoGrid.cellHeight
                                    visible: root.clipPreviewItem === null && root.selectedIdx >= 0 && logoGrid.currentItem !== null
                                    x: logoGrid.currentItem ? logoGrid.currentItem.x : 0
                                    y: logoGrid.currentItem ? logoGrid.currentItem.y : 0

                                    Behavior on x {
                                        enabled: !root.perfMode && root.durMul > 0
                                        SpringAnimation { spring: 5.4; damping: 0.34; mass: 0.52 }
                                    }
                                    Behavior on y {
                                        enabled: !root.perfMode && root.durMul > 0
                                        SpringAnimation { spring: 5.4; damping: 0.34; mass: 0.52 }
                                    }

                                    Rectangle {
                                        anchors.fill: parent
                                        anchors.margins: 5
                                        radius: root.r(18)
                                        color: root.glass(root.accent, 0.16)
                                        border.width: 1.5
                                        border.color: root.accent
                                    }
                                }

                                ScrollBar.vertical: ScrollBar {
                                    width: 4
                                    policy: ScrollBar.AsNeeded
                                    contentItem: Rectangle {
                                        radius: 2
                                        color: root.glass(root.accent, 0.45)
                                    }
                                }

                                delegate: Item {
                                    id: cardSlot
                                    required property var modelData
                                    required property int index
                                    readonly property bool isSel: root.clipPreviewItem === null && index === root.selectedIdx
                                    readonly property string fileUrl: "file://" + modelData.path.replace(/#/g, "%23")

                                    width: logoGrid.cellWidth
                                    height: logoGrid.cellHeight

                                    Rectangle {
                                        anchors.fill: parent
                                        anchors.margins: 5
                                        radius: root.r(18)
                                        color: isSel ? "transparent" : (cardMa.containsMouse ? root.glass(root.cText, 0.06) : root.glass(root.cSurface, 0.55))
                                        border.width: isSel ? 0 : 1
                                        border.color: root.glass(root.cText, 0.06)
                                        scale: cardMa.pressed ? 0.95 : ((root.hoverFx && isSel) ? 1.02 : 1.0)
                                        Behavior on color { ColorAnimation { duration: root.dur(130) } }
                                        Behavior on scale { NumberAnimation { duration: root.dur(150); easing.type: root.easeEmph; easing.overshoot: root.overshoot } }

                                        ColumnLayout {
                                            anchors.fill: parent
                                            anchors.margins: 8
                                            spacing: 6

                                            Rectangle {
                                                Layout.fillWidth: true
                                                Layout.fillHeight: true
                                                radius: root.r(12)
                                                color: root.glass(root.cBg, 0.62)
                                                clip: true

                                                Image {
                                                    anchors.fill: parent
                                                    anchors.margins: 6
                                                    visible: !cardSlot.modelData.isAnim
                                                    source: cardSlot.modelData.isAnim ? "" : cardSlot.fileUrl
                                                    fillMode: Image.PreserveAspectFit
                                                    asynchronous: true
                                                    sourceSize: Qt.size(220, 220)
                                                }

                                                // GIF проигрывается только в фокусе или под курсором (экономия CPU)
                                                AnimatedImage {
                                                    anchors.fill: parent
                                                    anchors.margins: 6
                                                    visible: cardSlot.modelData.isAnim
                                                    source: cardSlot.modelData.isAnim ? cardSlot.fileUrl : ""
                                                    fillMode: Image.PreserveAspectFit
                                                    playing: cardSlot.modelData.isAnim && cardSlot.visible && (cardSlot.isSel || cardMa.containsMouse)
                                                    asynchronous: true
                                                }

                                                // Бейдж GIF / IMG
                                                Rectangle {
                                                    anchors.top: parent.top
                                                    anchors.right: parent.right
                                                    anchors.margins: 6
                                                    width: typeLbl.implicitWidth + 10
                                                    height: 18
                                                    radius: root.r(8)
                                                    color: cardSlot.modelData.isAnim ? root.accent : root.glass(root.cBg, 0.82)

                                                    Text {
                                                        id: typeLbl
                                                        anchors.centerIn: parent
                                                        text: cardSlot.modelData.isAnim ? "GIF" : "IMG"
                                                        font.family: "JetBrainsMono Nerd Font"
                                                        font.pixelSize: root.fs(8)
                                                        font.bold: true
                                                        color: cardSlot.modelData.isAnim ? root.onAccent : root.cText
                                                    }
                                                }

                                                // Индекс быстрого доступа (Alt+1..9)
                                                Rectangle {
                                                    visible: index < 9
                                                    anchors.top: parent.top
                                                    anchors.left: parent.left
                                                    anchors.margins: 6
                                                    width: 18
                                                    height: 18
                                                    radius: root.r(6)
                                                    color: root.glass(root.cBg, 0.72)
                                                    Text {
                                                        anchors.centerIn: parent
                                                        text: (index + 1)
                                                        font.family: "JetBrainsMono Nerd Font"
                                                        font.pixelSize: root.fs(8)
                                                        color: root.cTextDim
                                                    }
                                                }
                                            }

                                            Text {
                                                Layout.fillWidth: true
                                                horizontalAlignment: Text.AlignHCenter
                                                text: cardSlot.modelData.name
                                                font.family: root.fontUi
                                                font.pixelSize: root.fs(11)
                                                font.bold: isSel
                                                color: isSel ? root.accent : root.cText
                                                elide: Text.ElideRight
                                            }
                                        }

                                        MouseArea {
                                            id: cardMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onEntered: root.selectedIdx = index
                                            onClicked: root.applyLogo(cardSlot.modelData)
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
                            radius: root.r(20)
                            color: root.termBgMode === "dark" ? "#0b0d12"
                                 : (root.termBgMode === "light" ? "#f4f5f8" : Qt.alpha(root.sysBgBase, 0.94))
                            border.width: 1
                            border.color: root.glass(root.accent, 0.32)
                            clip: true

                            readonly property color tText: root.termBgMode === "light" ? "#16181d" : root.sysText
                            readonly property color tDim: root.termBgMode === "light" ? "#5c6270" : root.sysSubtext

                            Behavior on color { ColorAnimation { duration: root.dur(180) } }

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 14
                                spacing: 10

                                // Шапка окна терминала (Traffic lights + заголовок + индикатор смены режима)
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
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: root.fs(10)
                                        color: terminalStage.tDim
                                        elide: Text.ElideRight
                                    }

                                    // Индикатор режима static <-> anim
                                    Rectangle {
                                        Layout.preferredWidth: modeBadgeTxt.implicitWidth + 14
                                        Layout.preferredHeight: 22
                                        radius: root.r(11)
                                        scale: root.modeBadgePulse
                                        color: root.willSwitchMode ? root.glass(root.cGold, 0.22) : root.glass(root.accent, 0.18)
                                        border.width: 1
                                        border.color: root.willSwitchMode ? root.cGold : root.glass(root.accent, 0.45)

                                        Text {
                                            id: modeBadgeTxt
                                            anchors.centerIn: parent
                                            text: root.willSwitchMode
                                                  ? (root.currentMode + " → " + root.activeTargetMode)
                                                  : ("MODE: " + root.activeTargetMode.toUpperCase())
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: root.fs(9)
                                            font.bold: true
                                            color: root.willSwitchMode ? root.cGold : root.accent
                                        }
                                    }
                                }

                                // Панель настроек сцены (Фон терминала + Масштаб + Шахматка альфа-канала)
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 5

                                    Repeater {
                                        model: [
                                            { id: "matugen", label: "Theme" },
                                            { id: "dark",    label: "OLED" },
                                            { id: "light",   label: "Light" }
                                        ]
                                        delegate: Rectangle {
                                            required property var modelData
                                            readonly property bool active: root.termBgMode === modelData.id
                                            Layout.preferredWidth: bgOptTxt.implicitWidth + 14
                                            Layout.preferredHeight: 22
                                            radius: root.r(8)
                                            color: active ? root.accent : root.glass(terminalStage.tText, 0.08)
                                            Text {
                                                id: bgOptTxt
                                                anchors.centerIn: parent
                                                text: modelData.label
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: root.fs(9)
                                                font.bold: active
                                                color: active ? root.onAccent : terminalStage.tDim
                                            }
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: root.termBgMode = modelData.id
                                            }
                                        }
                                    }

                                    Item { Layout.fillWidth: true }

                                    // Fit / Crop / Pixel
                                    Rectangle {
                                        Layout.preferredWidth: fitLbl.implicitWidth + 14
                                        Layout.preferredHeight: 22
                                        radius: root.r(8)
                                        color: root.glass(terminalStage.tText, 0.08)
                                        Text {
                                            id: fitLbl
                                            anchors.centerIn: parent
                                            text: root.logoFitMode.toUpperCase()
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: root.fs(9)
                                            font.bold: true
                                            color: root.accent
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.logoFitMode = root.logoFitMode === "fit" ? "crop" : (root.logoFitMode === "crop" ? "pixel" : "fit")
                                        }
                                    }

                                    // Шахматка прозрачности
                                    Rectangle {
                                        Layout.preferredWidth: 24
                                        Layout.preferredHeight: 22
                                        radius: root.r(8)
                                        color: root.showCheckerboard ? root.glass(root.accent, 0.22) : root.glass(terminalStage.tText, 0.08)
                                        Text {
                                            anchors.centerIn: parent
                                            text: "\uf00a"
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: root.fs(9)
                                            color: root.showCheckerboard ? root.accent : terminalStage.tDim
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.showCheckerboard = !root.showCheckerboard
                                        }
                                    }
                                }

                                // СЦЕНА РЕНДЕРА FASTFETCH (Логотип слева + системные строки справа)
                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    radius: root.r(14)
                                    color: root.termBgMode === "light" ? Qt.rgba(0, 0, 0, 0.04) : Qt.rgba(1, 1, 1, 0.03)
                                    border.width: 1
                                    border.color: Qt.alpha(terminalStage.tText, 0.08)
                                    clip: true

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.margins: 12
                                        spacing: 12

                                        // Слот логотипа в терминале со сдвигом x: 18 -> 0
                                        Rectangle {
                                            id: logoStageBox
                                            Layout.preferredWidth: 156
                                            Layout.fillHeight: true
                                            radius: root.r(12)
                                            color: "transparent"
                                            clip: true

                                            // Шахматная сетка альфа-канала
                                            Canvas {
                                                anchors.fill: parent
                                                visible: root.showCheckerboard && !root.perfMode
                                                opacity: 0.09
                                                onPaint: {
                                                    const ctx = getContext("2d")
                                                    ctx.clearRect(0, 0, width, height)
                                                    const sz = 10
                                                    const c = terminalStage.tText
                                                    ctx.fillStyle = Qt.rgba(c.r, c.g, c.b, 1).toString()
                                                    for (let y = 0; y < height; y += sz) {
                                                        for (let x = ((y / sz) % 2) * sz; x < width; x += sz * 2) {
                                                            ctx.fillRect(x, y, sz, sz)
                                                        }
                                                    }
                                                }
                                                Connections {
                                                    target: root
                                                    function onTermBgModeChanged() { parent.requestPaint() }
                                                }
                                            }

                                            Item {
                                                anchors.fill: parent
                                                anchors.margins: 6
                                                scale: root.fxHeavy ? root.stageScale : 1.0
                                                transform: Translate { x: root.fxHeavy ? root.stageSlideX : 0 }

                                                readonly property string activeUrl: root.activeItem
                                                    ? ("file://" + root.activeItem.path.replace(/#/g, "%23"))
                                                    : ""

                                                Image {
                                                    id: stageStaticImg
                                                    anchors.fill: parent
                                                    visible: root.activeItem !== null && !root.activeItem.isAnim
                                                    source: (root.activeItem && !root.activeItem.isAnim) ? parent.activeUrl : ""
                                                    fillMode: root.logoFitMode === "crop" ? Image.PreserveAspectCrop : Image.PreserveAspectFit
                                                    smooth: root.logoFitMode !== "pixel"
                                                    asynchronous: true
                                                }

                                                AnimatedImage {
                                                    id: stageAnimImg
                                                    anchors.fill: parent
                                                    visible: root.activeItem !== null && root.activeItem.isAnim
                                                    source: (root.activeItem && root.activeItem.isAnim) ? parent.activeUrl : ""
                                                    fillMode: root.logoFitMode === "crop" ? Image.PreserveAspectCrop : Image.PreserveAspectFit
                                                    smooth: root.logoFitMode !== "pixel"
                                                    playing: root.activeItem !== null && root.activeItem.isAnim
                                                    asynchronous: true
                                                }
                                            }
                                        }

                                        // Имитация вывода строк Fastfetch с реальной телеметрией
                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            Layout.fillHeight: true
                                            spacing: 5

                                            Text {
                                                Layout.fillWidth: true
                                                text: root.sysUserHost
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: root.fs(11)
                                                font.bold: true
                                                color: root.accent
                                                elide: Text.ElideRight
                                            }

                                            Rectangle {
                                                Layout.fillWidth: true
                                                height: 1
                                                color: Qt.alpha(terminalStage.tText, 0.16)
                                            }

                                            Repeater {
                                                model: [
                                                    { k: "OS",     v: root.sysOs },
                                                    { k: "Kernel", v: root.sysKernel },
                                                    { k: "WM",     v: root.sysWm },
                                                    { k: "Shell",  v: root.sysShell },
                                                    { k: "CPU",    v: root.sysCpu },
                                                    { k: "Logo",   v: root.activeItem ? root.activeItem.name : "—" },
                                                    { k: "Dims",   v: root.activeDimsText }
                                                ]

                                                delegate: RowLayout {
                                                    required property var modelData
                                                    Layout.fillWidth: true
                                                    spacing: 6

                                                    Text {
                                                        Layout.preferredWidth: 46
                                                        text: modelData.k + ":"
                                                        font.family: "JetBrainsMono Nerd Font"
                                                        font.pixelSize: root.fs(9)
                                                        font.bold: true
                                                        color: root.accent
                                                    }
                                                    Text {
                                                        Layout.fillWidth: true
                                                        text: modelData.v
                                                        font.family: "JetBrainsMono Nerd Font"
                                                        font.pixelSize: root.fs(9)
                                                        color: terminalStage.tText
                                                        elide: Text.ElideRight
                                                    }
                                                }
                                            }

                                            Item { Layout.fillHeight: true }

                                            // Кликабельная палитра цветов Fastfetch (Matugen colors.json)
                                            Row {
                                                spacing: 5
                                                Repeater {
                                                    model: [
                                                        root.accent,
                                                        root.sysAccent2,
                                                        root.sysAccent3,
                                                        root.sysAccent4,
                                                        root.sysAccent5,
                                                        terminalStage.tText
                                                    ]
                                                    delegate: Rectangle {
                                                        required property color modelData
                                                        width: 22
                                                        height: 14
                                                        radius: root.r(4)
                                                        color: modelData
                                                        scale: swatchMa.pressed ? 0.88 : (swatchMa.containsMouse ? 1.12 : 1.0)
                                                        Behavior on scale { NumberAnimation { duration: root.dur(110) } }

                                                        MouseArea {
                                                            id: swatchMa
                                                            anchors.fill: parent
                                                            hoverEnabled: true
                                                            cursorShape: Qt.PointingHandCursor
                                                            onClicked: root.copyHexColor(modelData.toString().toUpperCase())
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }

                                    // Лазерная линия сканирования при применении логотипа (applyLogo)
                                    Rectangle {
                                        visible: root.fxHeavy && root.applyScanY >= 0.0 && root.applyScanY <= 1.0
                                        width: parent.width
                                        height: 3
                                        y: root.applyScanY * parent.height
                                        color: root.accent

                                        Rectangle {
                                            anchors.left: parent.left
                                            anchors.right: parent.right
                                            anchors.bottom: parent.top
                                            height: 28
                                            gradient: Gradient {
                                                GradientStop { position: 0.0; color: "transparent" }
                                                GradientStop { position: 1.0; color: Qt.alpha(root.accent, 0.35) }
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
                                        model: [
                                            { label: "Copy Img",  act: "img" },
                                            { label: "Copy Path", act: "path" },
                                            { label: "Copy URI",  act: "uri" },
                                            { label: "Copy CLI",  act: "cli" }
                                        ]
                                        delegate: Rectangle {
                                            required property var modelData
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: 28
                                            radius: root.r(9)
                                            color: cpBtnMa.containsMouse ? root.glass(root.accent, 0.20) : root.glass(terminalStage.tText, 0.07)
                                            border.width: 1
                                            border.color: cpBtnMa.containsMouse ? root.accent : Qt.alpha(terminalStage.tText, 0.10)
                                            scale: cpBtnMa.pressed ? 0.94 : 1.0
                                            Behavior on color { ColorAnimation { duration: root.dur(120) } }
                                            Behavior on scale { NumberAnimation { duration: root.dur(110) } }

                                            Text {
                                                anchors.centerIn: parent
                                                width: parent.width - 6
                                                horizontalAlignment: Text.AlignHCenter
                                                elide: Text.ElideRight
                                                text: modelData.label
                                                font.family: root.fontUi
                                                font.pixelSize: root.fs(10)
                                                font.weight: Font.Medium
                                                color: cpBtnMa.containsMouse ? root.accent : terminalStage.tText
                                            }

                                            MouseArea {
                                                id: cpBtnMa
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    if (modelData.act === "img") root.copyImageBinary()
                                                    else if (modelData.act === "path") root.copyPath(false)
                                                    else if (modelData.act === "uri") root.copyFileUri()
                                                    else if (modelData.act === "cli") root.copyFastfetchCmd()
                                                }
                                            }
                                        }
                                    }
                                }

                                // Главная кнопка применения логотипа (Apply Logo ↵)
                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 38
                                    radius: root.r(14)
                                    color: applyBtnMa.containsMouse ? Qt.lighter(root.accent, 1.08) : root.accent
                                    scale: applyBtnMa.pressed ? 0.96 : 1.0
                                    Behavior on color { ColorAnimation { duration: root.dur(130) } }
                                    Behavior on scale { NumberAnimation { duration: root.dur(110) } }

                                    Row {
                                        anchors.centerIn: parent
                                        spacing: 8
                                        Text {
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: "\uf00c"
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: root.fs(12)
                                            color: root.onAccent
                                        }
                                        Text {
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: root.clipPreviewItem !== null ? "Save & Apply Logo ↵" : "Apply Logo ↵"
                                            font.family: root.fontUi
                                            font.pixelSize: root.fs(12)
                                            font.bold: true
                                            color: root.onAccent
                                        }
                                    }

                                    MouseArea {
                                        id: applyBtnMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: if (root.activeItem) root.applyLogo(root.activeItem)
                                    }
                                }
                            }
                        }
                    }

