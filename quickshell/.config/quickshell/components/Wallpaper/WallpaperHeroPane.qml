import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "../../theme"
import "../../services"

Rectangle {
    required property var wall
    Layout.preferredWidth: 380
    Layout.fillHeight: true
    radius: wall.r(18)
    color: wall.glass(wall.cBgCard, 0.85)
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
                radius: wall.r(14)
                color: wall.onAccent
            }

            Item {
                id: heroSource
                anchors.fill: parent
                anchors.margins: 1.5
                visible: false

                Image {
                    anchors.fill: parent
                    source: wall.heroPrevThumb
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: true
                    visible: wall.heroTransitionProgress < 1.0 && wall.heroPrevThumb !== ""
                    opacity: 1.0 - wall.heroTransitionProgress
                }

                Item {
                    anchors.fill: parent
                    opacity: wall.heroTransitionProgress
                    scale: 0.96 + 0.04 * wall.heroTransitionProgress

                    Image {
                        anchors.fill: parent
                        source: wall.heroCurrThumb
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        cache: true
                    }

                    Loader {
                        anchors.fill: parent
                        active: wall.heroCurrIsAnim && wall.heroCurrAnimPath !== ""
                        sourceComponent: AnimatedImage {
                            source: wall.heroCurrAnimPath
                            fillMode: Image.PreserveAspectCrop
                            playing: true
                            cache: false
                        }
                    }
                }
            }

            Rectangle {
                id: heroMask
                anchors.fill: heroSource
                radius: wall.r(12.5)
                visible: false
                layer.enabled: true
            }

            MultiEffect {
                anchors.fill: heroSource
                source: heroSource
                maskEnabled: true
                maskSource: heroMask
                maskThresholdMin: 0.5
                maskSpreadAtMin: 1.0
            }

            Rectangle {
                visible: wall.activeItem !== null
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.margins: 10
                height: 20
                width: heroMetaTxt.implicitWidth + 12
                radius: wall.r(6)
                color: "#CC070A0F"
                border.width: 1
                border.color: wall.cBorderActive
                z: 5

                Text {
                    id: heroMetaTxt
                    anchors.centerIn: parent
                    text: wall.activeItem
                          ? ((wall.activeItem.w || 0) + "×" + (wall.activeItem.h || 0)
                             + (wall.activeItem.isVideo ? " • VIDEO" : ""))
                          : ""
                    font.family: Theme.fontMono
                    font.pixelSize: wall.fs(9)
                    font.bold: true
                    color: wall.cText
                }
            }

            // Кнопка избранного ★ прямо в углу превью
            Rectangle {
                visible: wall.activeItem !== null
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 10
                width: 24
                height: 24
                radius: wall.r(8)
                color: "#CC070A0F"
                border.width: 1
                border.color: wall.isActiveFavorite ? "#FACC15" : wall.cBorderActive
                z: 11

                Text {
                    anchors.centerIn: parent
                    text: wall.isActiveFavorite ? "★" : "☆"
                    font.family: Theme.fontMono
                    font.pixelSize: wall.fs(12)
                    color: wall.isActiveFavorite ? "#FACC15" : wall.cSubtext
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: wall.toggleFavorite(wall.activeItem)
                }
            }

            Rectangle {
                anchors.fill: parent
                radius: wall.r(14)
                color: "transparent"
                border.width: 1.5
                border.color: wall.confirmDelete ? "#F43F5E" : wall.previewAccent
                z: 10
            }
        }

        // Имя файла и текущий активный акцент / статус
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2

            Text {
                Layout.fillWidth: true
                text: wall.activeItem
                      ? (wall.activeItem.path || "").split("/").pop()
                      : "NO WALLPAPER"
                font.family: Theme.fontMono
                font.pixelSize: wall.fs(12)
                font.bold: true
                color: wall.cText
                elide: Text.ElideMiddle
            }

            Text {
                Layout.fillWidth: true
                text: wall.confirmDelete
                      ? "PRESS DEL/X AGAIN TO TRASH FILE (ESC TO CANCEL)"
                      : (wall.statusFlashText !== ""
                         ? wall.statusFlashText
                         : (wall.selectedAccentHex === ""
                            ? ("AUTO ACCENT // " + wall.previewAccent)
                            : ("SYSTEM ACCENT // " + wall.selectedAccentHex)))
                font.family: Theme.fontMono
                font.pixelSize: wall.fs(9)
                font.bold: true
                color: wall.confirmDelete ? "#F43F5E" : wall.previewAccent
                elide: Text.ElideRight
            }
        }

        // Микро-палитра: клик по любому кружку сразу применяет цвет во всей системе
        Rectangle {
            Layout.fillWidth: true
            height: 48
            radius: wall.r(12)
            color: wall.onAccent
            border.width: 1
            border.color: wall.cBorder

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                spacing: 8

                Rectangle {
                    Layout.preferredWidth: autoBtnTxt.implicitWidth + 16
                    Layout.preferredHeight: 26
                    radius: wall.r(8)
                    color: wall.selectedAccentHex === "" ? wall.cAccent : wall.glass(wall.cBgElevated, 0.9)
                    border.width: 1
                    border.color: wall.selectedAccentHex === "" ? wall.cAccent : wall.cBorder

                    Text {
                        id: autoBtnTxt
                        anchors.centerIn: parent
                        text: "AUTO"
                        font.family: Theme.fontMono
                        font.pixelSize: wall.fs(9)
                        font.bold: true
                        color: wall.selectedAccentHex === "" ? wall.onAccent : wall.cSubtext
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: wall.applySystemPalette("")
                    }
                }

                Item { Layout.fillWidth: true }

                Row {
                    spacing: 8
                    Layout.alignment: Qt.AlignVCenter

                    Repeater {
                        model: wall.activePalette

                        delegate: Rectangle {
                            required property var modelData
                            readonly property string hexStr: String(modelData)
                            readonly property bool isChosen: wall.selectedAccentHex === hexStr

                            width: 24
                            height: 24
                            radius: wall.r(12)
                            color: hexStr
                            border.width: isChosen ? 2.5 : 1
                            border.color: isChosen ? "#FFFFFF" : Qt.rgba(1, 1, 1, 0.35)
                            scale: isChosen ? 1.15 : (heroSwMouse.containsMouse ? 1.08 : 1.0)

                            Behavior on scale { NumberAnimation { duration: wall.dur(100) } }

                            MouseArea {
                                id: heroSwMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: wall.applySystemPalette(isChosen ? "" : hexStr)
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
                height: 32
                radius: wall.r(10)
                color: schMa.containsMouse ? wall.glass(wall.cBgElevated, 0.9) : wall.cBgBase
                border.width: 1
                border.color: schMa.containsMouse ? wall.cAccent : wall.cBorder

                Text {
                    anchors.centerIn: parent
                    text: "󰏘 " + wall.matugenSchemes[wall.effectiveSchemeIndex].label
                    font.family: Theme.fontMono
                    font.pixelSize: wall.fs(9)
                    font.bold: true
                    color: wall.cText
                }

                MouseArea {
                    id: schMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        wall.userOverrodeScheme = true;
                        wall.schemeIndex = (wall.effectiveSchemeIndex + 1) % wall.matugenSchemes.length;
                        wall.applySystemPalette(wall.selectedAccentHex);
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                height: 32
                radius: wall.r(10)
                color: wall.matugenMode === "light" ? Qt.alpha(wall.cAccent, 0.18) : wall.cBgBase
                border.width: 1
                border.color: wall.matugenMode === "light" ? wall.cAccent : wall.cBorder

                Text {
                    anchors.centerIn: parent
                    text: wall.matugenMode === "dark" ? "󰖔 DARK" : "󰖨 LIGHT"
                    font.family: Theme.fontMono
                    font.pixelSize: wall.fs(9)
                    font.bold: true
                    color: wall.cText
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        wall.matugenMode = (wall.matugenMode === "dark") ? "light" : "dark";
                        wall.applySystemPalette(wall.selectedAccentHex);
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                height: 32
                radius: wall.r(10)
                color: trMa.containsMouse ? wall.glass(wall.cBgElevated, 0.9) : wall.cBgBase
                border.width: 1
                border.color: wall.cBorder

                Text {
                    anchors.centerIn: parent
                    text: "󰿣 " + wall.currentTransition.toUpperCase()
                    font.family: Theme.fontMono
                    font.pixelSize: wall.fs(9)
                    color: wall.cSubtext
                }

                MouseArea {
                    id: trMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: wall.transitionIndex = (wall.transitionIndex + 1) % wall.transitionEffects.length
                }
            }

            Rectangle {
                Layout.fillWidth: true
                height: 32
                radius: wall.r(10)
                color: wall.targetWorkspace > 0 ? Qt.alpha(wall.cAccent, 0.16) : wall.cBgBase
                border.width: 1
                border.color: wall.targetWorkspace > 0 ? wall.cAccent : wall.cBorder

                Text {
                    anchors.centerIn: parent
                    text: wall.targetWorkspace === 0 ? "WS: ALL" : ("WS: 0" + wall.targetWorkspace)
                    font.family: Theme.fontMono
                    font.pixelSize: wall.fs(9)
                    font.bold: true
                    color: wall.targetWorkspace > 0 ? wall.cAccent : wall.cSubtext
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onClicked: (m) => {
                        if (m.button === Qt.RightButton) {
                            if (wall.targetWorkspace > 0) {
                                wall.unbindWorkspace(String(wall.targetWorkspace));
                            }
                            wall.targetWorkspace = 0;
                        } else {
                            wall.targetWorkspace = (wall.targetWorkspace + 1) % 10;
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
                Layout.preferredWidth: wall.confirmDelete ? 88 : 74
                height: 38
                radius: wall.r(11)
                color: wall.confirmDelete
                       ? "#F43F5E"
                       : (delMa.containsMouse ? "#33F43F5E" : wall.cBgBase)
                border.width: 1
                border.color: (wall.confirmDelete || delMa.containsMouse) ? "#F43F5E" : wall.cBorder
                opacity: wall.activeItem ? 1.0 : 0.45

                Behavior on Layout.preferredWidth { NumberAnimation { duration: wall.dur(120) } }

                Text {
                    anchors.centerIn: parent
                    text: wall.confirmDelete ? "CONFIRM?" : "󰆴 DEL [X]"
                    font.family: Theme.fontMono
                    font.pixelSize: wall.fs(9)
                    font.bold: true
                    color: wall.confirmDelete
                           ? "#FFFFFF"
                           : (delMa.containsMouse ? "#F43F5E" : wall.cSubtext)
                }

                MouseArea {
                    id: delMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: wall.requestDeleteWallpaper(wall.activeItem)
                }
            }

            Rectangle {
                Layout.preferredWidth: 86
                height: 38
                radius: wall.r(11)
                color: fitMa.containsMouse ? wall.glass(wall.cBgElevated, 0.9) : wall.cBgBase
                border.width: 1
                border.color: fitMa.containsMouse ? wall.cAccent : wall.cBorder
                opacity: wall.activeItem && !wall.activeItem.isVideo ? 1.0 : 0.45

                Text {
                    anchors.centerIn: parent
                    text: wall.isCropping ? "CROP..." : "󰆞 FIT [C]"
                    font.family: Theme.fontMono
                    font.pixelSize: wall.fs(9)
                    font.bold: true
                    color: wall.cText
                }

                MouseArea {
                    id: fitMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: wall.cropToMonitor(wall.activeItem)
                }
            }

            Rectangle {
                Layout.fillWidth: true
                height: 38
                radius: wall.r(11)
                color: applyMa.containsMouse ? Qt.lighter(wall.cAccent, 1.1) : wall.cAccent
                opacity: wall.activeItem ? 1.0 : 0.45

                Text {
                    anchors.centerIn: parent
                    text: "APPLY"
                    font.family: Theme.fontMono
                    font.pixelSize: wall.fs(10)
                    font.bold: true
                    color: wall.onAccent
                }

                MouseArea {
                    id: applyMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: wall.applyWallpaper(wall.activeItem)
                }
            }
        }
    }
}
