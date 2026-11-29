import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../theme"
import "../services"

PanelWindow {
    id: wallWindow

    visible: SystemState.wallpaperPickerOpen
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    WlrLayershell.exclusionMode: ExclusionMode.Ignore

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "#99000000"

    property var wallpapers: []
    property int currentIndex: 0

    onCurrentIndexChanged: {
        grid.positionViewAtIndex(currentIndex, GridView.Contain);
    }

    onVisibleChanged: {
        if (visible) {
            scanProc.command = [
                "sh", "-c",
                "find \"$1\" -maxdepth 2 -type f \\( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' \\) 2>/dev/null | sort",
                "sh", SystemState.cfgWallpaperDir
            ];
            scanProc.running = true;
            keyScope.forceActiveFocus();
        }
    }

    Process {
        id: scanProc
        stdout: StdioCollector {
            onStreamFinished: {
                let list = text.trim().split("\n").filter(s => s.length > 0);
                wallWindow.wallpapers = list;
                if (wallWindow.currentIndex >= list.length) wallWindow.currentIndex = 0;
                grid.positionViewAtIndex(wallWindow.currentIndex, GridView.Contain);
            }
        }
    }

    function applyWallpaper(path) {
        if (!path) return;
        let script = Quickshell.env("HOME") + "/.local/bin/devx-wall";
        Quickshell.execDetached([script, path]);
        SystemState.wallpaperPickerOpen = false;
    }

    function applyRandomWallpaper() {
        if (wallpapers.length === 0) return;
        let idx = Math.floor(Math.random() * wallpapers.length);
        if (wallpapers.length > 1 && idx === currentIndex) {
            idx = (idx + 1) % wallpapers.length;
        }
        currentIndex = idx;
        applyWallpaper(wallpapers[idx]);
    }

    MouseArea {
        anchors.fill: parent
        onClicked: SystemState.wallpaperPickerOpen = false
    }

    Rectangle {
        id: modalBox
        anchors.centerIn: parent
        width: Math.min(parent.width - 80, 860)
        height: Math.min(parent.height - 120, 520)
        radius: Theme.radiusOuter
        color: Theme.bgBase
        border.width: 1
        border.color: Theme.borderActive

        MouseArea { anchors.fill: parent }

        FocusScope {
            id: keyScope
            anchors.fill: parent
            focus: true

            Keys.onEscapePressed: SystemState.wallpaperPickerOpen = false
            Keys.onReturnPressed: wallWindow.applyWallpaper(wallWindow.wallpapers[wallWindow.currentIndex])
            Keys.onLeftPressed: if (wallWindow.currentIndex > 0) wallWindow.currentIndex--
            Keys.onRightPressed: if (wallWindow.currentIndex < wallWindow.wallpapers.length - 1) wallWindow.currentIndex++
            Keys.onUpPressed: if (wallWindow.currentIndex >= 3) wallWindow.currentIndex -= 3
            Keys.onDownPressed: if (wallWindow.currentIndex + 3 < wallWindow.wallpapers.length) wallWindow.currentIndex += 3
            Keys.onPressed: (event) => {
                if (event.key === Qt.Key_R) {
                    wallWindow.applyRandomWallpaper();
                    event.accepted = true;
                }
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 20
                spacing: 14

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Text {
                        text: "WALLPAPER SELECTOR // MATUGEN SYNC"
                        font.family: Theme.fontMono
                        font.pixelSize: 12
                        font.bold: true
                        color: Theme.accentPrimary
                    }

                    Item { Layout.fillWidth: true }

                    Rectangle {
                        height: 22
                        width: rndTxt.implicitWidth + 14
                        radius: 6
                        color: rndMouse.containsMouse ? Theme.accentPrimary : Theme.bgCard
                        border.width: 1
                        border.color: Theme.accentPrimary

                        Text {
                            id: rndTxt
                            anchors.centerIn: parent
                            text: "󰒟 RANDOM [R]"
                            font.family: Theme.fontMono
                            font.pixelSize: 9
                            font.bold: true
                            color: rndMouse.containsMouse ? Theme.bgBase : Theme.accentPrimary
                        }

                        MouseArea {
                            id: rndMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: wallWindow.applyRandomWallpaper()
                        }
                    }

                    Text {
                        text: "[←↑↓→] NAVIGATE   [ENTER] APPLY   [ESC] CLOSE"
                        font.family: Theme.fontMono
                        font.pixelSize: 10
                        color: Theme.textSecondary
                    }
                }

                GridView {
                    id: grid
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    cellWidth: Math.floor(width / 3)
                    cellHeight: 145
                    model: wallWindow.wallpapers
                    currentIndex: wallWindow.currentIndex

                    delegate: Item {
                        width: grid.cellWidth
                        height: grid.cellHeight

                        property bool isSelected: index === wallWindow.currentIndex
                        property string fileName: modelData.split("/").pop()

                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: 6
                            radius: Theme.radiusInner
                            color: Theme.bgCard
                            border.width: isSelected ? 2 : 1
                            border.color: isSelected ? Theme.accentPrimary : Theme.borderDefault

                            Image {
                                anchors.fill: parent
                                anchors.margins: 3
                                source: "file://" + modelData
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                sourceSize.width: 400
                                sourceSize.height: 250
                            }

                            Rectangle {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                anchors.margins: 3
                                height: 24
                                color: "#CC000000"

                                Text {
                                    anchors.centerIn: parent
                                    width: parent.width - 12
                                    horizontalAlignment: Text.AlignHCenter
                                    text: fileName
                                    font.family: Theme.fontMono
                                    font.pixelSize: 10
                                    font.bold: isSelected
                                    color: isSelected ? Theme.accentPrimary : Theme.textPrimary
                                    elide: Text.ElideMiddle
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                hoverEnabled: true
                                onEntered: wallWindow.currentIndex = index
                                onClicked: wallWindow.applyWallpaper(modelData)
                            }
                        }
                    }
                }
            }
        }
    }
}
