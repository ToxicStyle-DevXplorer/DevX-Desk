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
    radius: 18
    color: Theme.bgCard
    border.width: 1
    border.color: Theme.borderDefault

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
                radius: 14
                color: Theme.bgBase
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
                radius: 12.5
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
                radius: 6
                color: "#CC070A0F"
                border.width: 1
                border.color: Theme.borderActive
                z: 5

                Text {
                    id: heroMetaTxt
                    anchors.centerIn: parent
                    text: wall.activeItem
                          ? ((wall.activeItem.w || 0) + "×" + (wall.activeItem.h || 0)
                             + (wall.activeItem.isVideo ? " • VIDEO" : ""))
                          : ""
                    font.family: Theme.fontMono
                    font.pixelSize: 9
                    font.bold: true
                    color: Theme.textPrimary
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
                radius: 8
                color: "#CC070A0F"
                border.width: 1
                border.color: wall.isActiveFavorite ? "#FACC15" : Theme.borderActive
                z: 11

                Text {
                    anchors.centerIn: parent
                    text: wall.isActiveFavorite ? "★" : "☆"
                    font.family: Theme.fontMono
                    font.pixelSize: 12
                    color: wall.isActiveFavorite ? "#FACC15" : Theme.textSecondary
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: wall.toggleFavorite(wall.activeItem)
                }
            }

            Rectangle {
                anchors.fill: parent
                radius: 14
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
                font.pixelSize: 12
                font.bold: true
                color: Theme.textPrimary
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
                font.pixelSize: 9
                font.bold: true
                color: wall.confirmDelete ? "#F43F5E" : wall.previewAccent
                elide: Text.ElideRight
            }
        }

        // Микро-палитра: клик по любому кружку сразу применяет цвет во всей системе
        Rectangle {
            Layout.fillWidth: true
            height: 48
            radius: 12
            color: Theme.bgBase
            border.width: 1
            border.color: Theme.borderDefault

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                spacing: 8

                Rectangle {
                    Layout.preferredWidth: autoBtnTxt.implicitWidth + 16
                    Layout.preferredHeight: 26
                    radius: 8
                    color: wall.selectedAccentHex === "" ? Theme.accentPrimary : Theme.bgElevated
                    border.width: 1
                    border.color: wall.selectedAccentHex === "" ? Theme.accentPrimary : Theme.borderDefault

                    Text {
                        id: autoBtnTxt
                        anchors.centerIn: parent
                        text: "AUTO"
                        font.family: Theme.fontMono
                        font.pixelSize: 9
                        font.bold: true
                        color: wall.selectedAccentHex === "" ? Theme.bgBase : Theme.textSecondary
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
                            radius: 12
                            color: hexStr
                            border.width: isChosen ? 2.5 : 1
                            border.color: isChosen ? "#FFFFFF" : Qt.rgba(1, 1, 1, 0.35)
                            scale: isChosen ? 1.15 : (heroSwMouse.containsMouse ? 1.08 : 1.0)

                            Behavior on scale { NumberAnimation { duration: 100 } }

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
                radius: 10
                color: schMa.containsMouse ? Theme.bgElevated : Theme.bgBase
                border.width: 1
                border.color: schMa.containsMouse ? Theme.accentPrimary : Theme.borderDefault

                Text {
                    anchors.centerIn: parent
                    text: "󰏘 " + wall.matugenSchemes[wall.effectiveSchemeIndex].label
                    font.family: Theme.fontMono
                    font.pixelSize: 9
                    font.bold: true
                    color: Theme.textPrimary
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
                radius: 10
                color: wall.matugenMode === "light" ? Qt.alpha(Theme.accentPrimary, 0.18) : Theme.bgBase
                border.width: 1
                border.color: wall.matugenMode === "light" ? Theme.accentPrimary : Theme.borderDefault

                Text {
                    anchors.centerIn: parent
                    text: wall.matugenMode === "dark" ? "󰖔 DARK" : "󰖨 LIGHT"
                    font.family: Theme.fontMono
                    font.pixelSize: 9
                    font.bold: true
                    color: Theme.textPrimary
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
                radius: 10
                color: trMa.containsMouse ? Theme.bgElevated : Theme.bgBase
                border.width: 1
                border.color: Theme.borderDefault

                Text {
                    anchors.centerIn: parent
                    text: "󰿣 " + wall.currentTransition.toUpperCase()
                    font.family: Theme.fontMono
                    font.pixelSize: 9
                    color: Theme.textSecondary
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
                radius: 10
                color: wall.targetWorkspace > 0 ? Qt.alpha(Theme.accentPrimary, 0.16) : Theme.bgBase
                border.width: 1
                border.color: wall.targetWorkspace > 0 ? Theme.accentPrimary : Theme.borderDefault

                Text {
                    anchors.centerIn: parent
                    text: wall.targetWorkspace === 0 ? "WS: ALL" : ("WS: 0" + wall.targetWorkspace)
                    font.family: Theme.fontMono
                    font.pixelSize: 9
                    font.bold: true
                    color: wall.targetWorkspace > 0 ? Theme.accentPrimary : Theme.textSecondary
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
                radius: 11
                color: wall.confirmDelete
                       ? "#F43F5E"
                       : (delMa.containsMouse ? "#33F43F5E" : Theme.bgBase)
                border.width: 1
                border.color: (wall.confirmDelete || delMa.containsMouse) ? "#F43F5E" : Theme.borderDefault
                opacity: wall.activeItem ? 1.0 : 0.45

                Behavior on Layout.preferredWidth { NumberAnimation { duration: 120 } }

                Text {
                    anchors.centerIn: parent
                    text: wall.confirmDelete ? "CONFIRM?" : "󰆴 DEL [X]"
                    font.family: Theme.fontMono
                    font.pixelSize: 9
                    font.bold: true
                    color: wall.confirmDelete
                           ? "#FFFFFF"
                           : (delMa.containsMouse ? "#F43F5E" : Theme.textSecondary)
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
                radius: 11
                color: fitMa.containsMouse ? Theme.bgElevated : Theme.bgBase
                border.width: 1
                border.color: fitMa.containsMouse ? Theme.accentPrimary : Theme.borderDefault
                opacity: wall.activeItem && !wall.activeItem.isVideo ? 1.0 : 0.45

                Text {
                    anchors.centerIn: parent
                    text: wall.isCropping ? "CROP..." : "󰆞 FIT [C]"
                    font.family: Theme.fontMono
                    font.pixelSize: 9
                    font.bold: true
                    color: Theme.textPrimary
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
                radius: 11
                color: applyMa.containsMouse ? Qt.lighter(Theme.accentPrimary, 1.1) : Theme.accentPrimary
                opacity: wall.activeItem ? 1.0 : 0.45

                Text {
                    anchors.centerIn: parent
                    text: "APPLY"
                    font.family: Theme.fontMono
                    font.pixelSize: 10
                    font.bold: true
                    color: Theme.bgBase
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
