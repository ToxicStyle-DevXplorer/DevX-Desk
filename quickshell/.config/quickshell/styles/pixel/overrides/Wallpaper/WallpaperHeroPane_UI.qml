pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import "../../../../theme"

Rectangle {
    id: heroPane
    required property var wall
    Layout.preferredWidth: 380
    Layout.fillHeight: true
    radius: wall.rad18
    color: wall.cCard85
    border.width: 1
    border.color: wall.cBorder

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 14
        spacing: 12

        // Крупное превью с плавным переходом между статичными и живыми обоями
        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: 220

            Rectangle {
                anchors.fill: parent
                radius: heroPane.wall.rad14
                color: heroPane.wall.onAccent
            }

            Item {
                id: heroSource
                anchors.fill: parent
                anchors.margins: 1.5
                visible: false
                layer.enabled: heroPane.wall.visible
                layer.smooth: true

                Image {
                    anchors.fill: parent
                    source: heroPane.wall.heroPrevThumb
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: true
                    visible: heroPane.wall.heroTransitionProgress < 1.0 && heroPane.wall.heroPrevThumb !== ""
                    opacity: 1.0 - heroPane.wall.heroTransitionProgress
                }

                Item {
                    anchors.fill: parent
                    opacity: heroPane.wall.heroTransitionProgress
                    scale: 0.96 + 0.04 * heroPane.wall.heroTransitionProgress

                    Image {
                        anchors.fill: parent
                        source: heroPane.wall.heroCurrThumb
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        cache: true
                    }

                    Loader {
                        anchors.fill: parent
                        active: heroPane.wall.visible && !heroPane.wall.peekMode && heroPane.wall.heroCurrIsAnim && heroPane.wall.heroCurrAnimPath !== ""
                        sourceComponent: Component {
                            AnimatedImage {
                                source: heroPane.wall.heroCurrAnimPath
                                fillMode: Image.PreserveAspectCrop
                                playing: heroPane.wall.visible && !heroPane.wall.peekMode
                                cache: false
                            }
                        }
                    }
                }
            }

            Rectangle {
                id: heroMask
                anchors.fill: heroSource
                radius: heroPane.wall.r(12.5)
                visible: false
                layer.enabled: heroPane.wall.visible
                layer.smooth: true
            }

            MultiEffect {
                anchors.fill: heroSource
                visible: heroPane.wall.visible && heroSource.layer.enabled && heroMask.layer.enabled
                source: heroSource.layer.enabled ? heroSource : null
                maskEnabled: heroPane.wall.visible && heroMask.layer.enabled
                maskSource: heroMask.layer.enabled ? heroMask : null
                maskThresholdMin: 0.5
                maskSpreadAtMin: 1.0
            }

            Rectangle {
                visible: heroPane.wall.activeItem !== null
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.margins: 10
                height: 20
                width: heroMetaTxt.implicitWidth + 12
                radius: heroPane.wall.r(6)
                color: "#CC070A0F"
                border.width: 1
                border.color: heroPane.wall.cBorderActive
                z: 5

                Text {
                    id: heroMetaTxt
                    anchors.centerIn: parent
                    text: heroPane.wall.activeItem
                          ? ((heroPane.wall.activeItem.w || 0) + "×" + (heroPane.wall.activeItem.h || 0)
                             + (heroPane.wall.activeItem.isVideo ? " • VIDEO" : ""))
                          : ""
                    textFormat: Text.PlainText
                    font.family: Theme.fontMono
                    font.pixelSize: heroPane.wall.fs9
                    font.bold: true
                    color: heroPane.wall.cText
                }
            }

            // Кнопка избранного ★ прямо в углу превью
            Rectangle {
                visible: heroPane.wall.activeItem !== null
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 10
                width: 24
                height: 24
                radius: heroPane.wall.rad8
                color: "#CC070A0F"
                border.width: 1
                border.color: heroPane.wall.isActiveFavorite ? "#FACC15" : heroPane.wall.cBorderActive
                z: 11

                Text {
                    anchors.centerIn: parent
                    text: heroPane.wall.isActiveFavorite ? "★" : "☆"
                    textFormat: Text.PlainText
                    font.family: Theme.fontMono
                    font.pixelSize: heroPane.wall.fs12
                    color: heroPane.wall.isActiveFavorite ? "#FACC15" : heroPane.wall.cSubtext
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: false
                    cursorShape: Qt.PointingHandCursor
                    onClicked: heroPane.wall.toggleFavorite(heroPane.wall.activeItem)
                }
            }

            Rectangle {
                anchors.fill: parent
                radius: heroPane.wall.rad14
                color: "transparent"
                border.width: 1.5
                border.color: heroPane.wall.confirmDelete ? "#F43F5E" : heroPane.wall.previewAccent
                z: 10
            }
        }

        // Имя файла и текущий активный акцент / статус
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2

            Text {
                Layout.fillWidth: true
                text: heroPane.wall.activeItem
                      ? (heroPane.wall.activeItem._fileName || (heroPane.wall.activeItem.path || "").split("/").pop())
                      : "NO WALLPAPER"
                textFormat: Text.PlainText
                font.family: Theme.fontMono
                font.pixelSize: heroPane.wall.fs12
                font.bold: true
                color: heroPane.wall.cText
                elide: Text.ElideMiddle
            }

            Text {
                Layout.fillWidth: true
                text: heroPane.wall.confirmDelete
                      ? "PRESS DEL/X AGAIN TO TRASH FILE (ESC TO CANCEL)"
                      : (heroPane.wall.statusFlashText !== ""
                         ? heroPane.wall.statusFlashText
                         : (heroPane.wall.selectedAccentHex === ""
                            ? ("AUTO ACCENT // " + heroPane.wall.previewAccent)
                            : ("SYSTEM ACCENT // " + heroPane.wall.selectedAccentHex)))
                textFormat: Text.PlainText
                font.family: Theme.fontMono
                font.pixelSize: heroPane.wall.fs9
                font.bold: true
                color: heroPane.wall.confirmDelete ? "#F43F5E" : heroPane.wall.previewAccent
                elide: Text.ElideRight
            }
        }

        // Микро-палитра (статичная модель 6, 0 пересозданий)
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 48
            radius: heroPane.wall.r(12)
            color: heroPane.wall.onAccent
            border.width: 1
            border.color: heroPane.wall.cBorder

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                spacing: 8

                Rectangle {
                    Layout.preferredWidth: autoBtnTxt.implicitWidth + 16
                    Layout.preferredHeight: 26
                    radius: heroPane.wall.rad8
                    color: heroPane.wall.selectedAccentHex === "" ? heroPane.wall.cAccent : heroPane.wall.cElev90
                    border.width: 1
                    border.color: heroPane.wall.selectedAccentHex === "" ? heroPane.wall.cAccent : heroPane.wall.cBorder

                    Text {
                        id: autoBtnTxt
                        anchors.centerIn: parent
                        text: "AUTO"
                        textFormat: Text.PlainText
                        font.family: Theme.fontMono
                        font.pixelSize: heroPane.wall.fs9
                        font.bold: true
                        color: heroPane.wall.selectedAccentHex === "" ? heroPane.wall.onAccent : heroPane.wall.cSubtext
                    }

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: false
                        cursorShape: Qt.PointingHandCursor
                        onClicked: heroPane.wall.applySystemPalette("")
                    }
                }

                Item { Layout.fillWidth: true }

                Row {
                    spacing: 8
                    Layout.alignment: Qt.AlignVCenter

                    Repeater {
                        model: 6

                        delegate: Rectangle {
                            id: heroSw
                            required property int index
                            readonly property bool hasCol: index < heroPane.wall.activePalette.length
                            readonly property string hexStr: hasCol ? String(heroPane.wall.activePalette[index]) : "#000000"
                            readonly property bool isChosen: hasCol && heroPane.wall.selectedAccentHex === hexStr

                            visible: hasCol
                            width: 24
                            height: 24
                            radius: heroPane.wall.r(12)
                            color: hexStr
                            border.width: isChosen ? 2.5 : 1
                            border.color: isChosen ? "#FFFFFF" : heroPane.wall.cWhite35
                            scale: isChosen ? 1.15 : (heroSwMouse.containsMouse ? 1.08 : 1.0)

                            Behavior on scale {
                                enabled: !heroPane.wall.perfMode && !heroPane.wall.reduceMotion && heroPane.wall.durMul > 0
                                NumberAnimation { duration: heroPane.wall.dur(100) }
                            }

                            MouseArea {
                                id: heroSwMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: heroPane.wall.applySystemPalette(heroSw.isChosen ? "" : heroSw.hexStr)
                            }
                        }
                    }
                }
            }
        }

        // Сетка параметров: Схема Matugen, Тема Dark/Light, Переход, Воркспейс
        GridLayout {
            Layout.fillWidth: true
            columns: 2
            columnSpacing: 8
            rowSpacing: 8

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 32
                radius: heroPane.wall.rad10
                color: schMa.containsMouse ? heroPane.wall.cElev90 : heroPane.wall.cBgBase
                border.width: 1
                border.color: schMa.containsMouse ? heroPane.wall.cAccent : heroPane.wall.cBorder

                Text {
                    anchors.centerIn: parent
                    text: "󰏘 " + heroPane.wall.matugenSchemes[heroPane.wall.effectiveSchemeIndex].label
                    textFormat: Text.PlainText
                    font.family: Theme.fontMono
                    font.pixelSize: heroPane.wall.fs9
                    font.bold: true
                    color: heroPane.wall.cText
                }

                MouseArea {
                    id: schMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        heroPane.wall.userOverrodeScheme = true;
                        heroPane.wall.schemeIndex = (heroPane.wall.effectiveSchemeIndex + 1) % heroPane.wall.matugenSchemes.length;
                        heroPane.wall.applySystemPalette(heroPane.wall.selectedAccentHex);
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 32
                radius: heroPane.wall.rad10
                color: heroPane.wall.matugenMode === "light" ? heroPane.wall.cAccent16 : heroPane.wall.cBgBase
                border.width: 1
                border.color: heroPane.wall.matugenMode === "light" ? heroPane.wall.cAccent : heroPane.wall.cBorder

                Text {
                    anchors.centerIn: parent
                    text: heroPane.wall.matugenMode === "dark" ? "󰖔 DARK" : "󰖨 LIGHT"
                    textFormat: Text.PlainText
                    font.family: Theme.fontMono
                    font.pixelSize: heroPane.wall.fs9
                    font.bold: true
                    color: heroPane.wall.cText
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: false
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        heroPane.wall.matugenMode = (heroPane.wall.matugenMode === "dark") ? "light" : "dark";
                        heroPane.wall.applySystemPalette(heroPane.wall.selectedAccentHex);
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 32
                radius: heroPane.wall.rad10
                color: trMa.containsMouse ? heroPane.wall.cElev90 : heroPane.wall.cBgBase
                border.width: 1
                border.color: heroPane.wall.cBorder

                Text {
                    anchors.centerIn: parent
                    text: "󰿣 " + heroPane.wall.currentTransition.toUpperCase()
                    textFormat: Text.PlainText
                    font.family: Theme.fontMono
                    font.pixelSize: heroPane.wall.fs9
                    color: heroPane.wall.cSubtext
                }

                MouseArea {
                    id: trMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: heroPane.wall.transitionIndex = (heroPane.wall.transitionIndex + 1) % heroPane.wall.transitionEffects.length
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 32
                radius: heroPane.wall.rad10
                color: heroPane.wall.targetWorkspace > 0 ? heroPane.wall.cAccent16 : heroPane.wall.cBgBase
                border.width: 1
                border.color: heroPane.wall.targetWorkspace > 0 ? heroPane.wall.cAccent : heroPane.wall.cBorder

                Text {
                    anchors.centerIn: parent
                    text: heroPane.wall.targetWorkspace === 0 ? "WS: ALL" : ("WS: 0" + heroPane.wall.targetWorkspace)
                    textFormat: Text.PlainText
                    font.family: Theme.fontMono
                    font.pixelSize: heroPane.wall.fs9
                    font.bold: true
                    color: heroPane.wall.targetWorkspace > 0 ? heroPane.wall.cAccent : heroPane.wall.cSubtext
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: false
                    cursorShape: Qt.PointingHandCursor
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onClicked: (m) => {
                        if (m.button === Qt.RightButton) {
                            if (heroPane.wall.targetWorkspace > 0) {
                                heroPane.wall.unbindWorkspace(String(heroPane.wall.targetWorkspace));
                            }
                            heroPane.wall.targetWorkspace = 0;
                        } else {
                            heroPane.wall.targetWorkspace = (heroPane.wall.targetWorkspace + 1) % 10;
                        }
                    }
                }
            }
        }

        Item { Layout.fillHeight: true }

        // Кнопки действия: DEL [X], FIT [C] и APPLY
        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Rectangle {
                Layout.preferredWidth: heroPane.wall.confirmDelete ? 88 : 74
                Layout.preferredHeight: 38
                radius: heroPane.wall.rad11
                color: heroPane.wall.confirmDelete
                       ? "#F43F5E"
                       : (delMa.containsMouse ? "#33F43F5E" : heroPane.wall.cBgBase)
                border.width: 1
                border.color: (heroPane.wall.confirmDelete || delMa.containsMouse) ? "#F43F5E" : heroPane.wall.cBorder
                opacity: heroPane.wall.activeItem ? 1.0 : 0.45

                Text {
                    anchors.centerIn: parent
                    text: heroPane.wall.confirmDelete ? "CONFIRM?" : "󰆴 DEL [X]"
                    textFormat: Text.PlainText
                    font.family: Theme.fontMono
                    font.pixelSize: heroPane.wall.fs9
                    font.bold: true
                    color: heroPane.wall.confirmDelete
                           ? "#FFFFFF"
                           : (delMa.containsMouse ? "#F43F5E" : heroPane.wall.cSubtext)
                }

                MouseArea {
                    id: delMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: heroPane.wall.requestDeleteWallpaper(heroPane.wall.activeItem)
                }
            }

            Rectangle {
                Layout.preferredWidth: 86
                Layout.preferredHeight: 38
                radius: heroPane.wall.rad11
                color: fitMa.containsMouse ? heroPane.wall.cElev90 : heroPane.wall.cBgBase
                border.width: 1
                border.color: fitMa.containsMouse ? heroPane.wall.cAccent : heroPane.wall.cBorder
                opacity: heroPane.wall.activeItem && !heroPane.wall.activeItem.isVideo ? 1.0 : 0.45

                Text {
                    anchors.centerIn: parent
                    text: heroPane.wall.isCropping ? "CROP..." : "󰆞 FIT [C]"
                    textFormat: Text.PlainText
                    font.family: Theme.fontMono
                    font.pixelSize: heroPane.wall.fs9
                    font.bold: true
                    color: heroPane.wall.cText
                }

                MouseArea {
                    id: fitMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: heroPane.wall.cropToMonitor(heroPane.wall.activeItem)
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 38
                radius: heroPane.wall.rad11
                color: applyMa.containsMouse ? heroPane.wall.cAccentLight : heroPane.wall.cAccent
                opacity: heroPane.wall.activeItem ? 1.0 : 0.45

                Text {
                    anchors.centerIn: parent
                    text: "APPLY"
                    textFormat: Text.PlainText
                    font.family: Theme.fontMono
                    font.pixelSize: heroPane.wall.fs10
                    font.bold: true
                    color: heroPane.wall.onAccent
                }

                MouseArea {
                    id: applyMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: heroPane.wall.applyWallpaper(heroPane.wall.activeItem)
                }
            }
        }
    }
}
