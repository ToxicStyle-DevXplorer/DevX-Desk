import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "../../theme"
import "../../services"

RowLayout {
    property alias searchInput: searchInput
    required property var wall
    id: topBarRow
    Layout.fillWidth: true
    spacing: 8

    Rectangle {
        id: titlePill
        Layout.preferredWidth: titlePillRow.implicitWidth + 24
        Layout.minimumWidth: titlePillRow.implicitWidth + 24
        Layout.preferredHeight: 30
        radius: wall.r(15)
        color: wall.cAccent

        Row {
            id: titlePillRow
            anchors.centerIn: parent
            spacing: 8

            Text {
                text: "󰸉 WALLPAPERS"
                font.family: Theme.fontMono
                font.pixelSize: wall.fs(10)
                font.bold: true
                color: wall.onAccent
            }

            Text {
                text: (wall.isScanning && wall.allWallpapers.length === 0)
                      ? "..."
                      : (wall.wallpapers.length + "/" + wall.allWallpapers.length)
                font.family: Theme.fontMono
                font.pixelSize: wall.fs(10)
                font.bold: true
                color: wall.onAccent
            }
        }
    }

    Rectangle {
        id: filterPill
        readonly property int naturalWidth: allBtn.width + 8 + dotsRow.implicitWidth + 16
        readonly property int maxAllowedWidth: Math.max(
            110,
            topBarRow.width - titlePill.width - favPill.width - mediaPill.width - searchPill.width - rndPill.width - closePill.width - 56
        )

        Layout.preferredWidth: Math.min(naturalWidth, maxAllowedWidth)
        Layout.minimumWidth: Math.min(naturalWidth, 110)
        Layout.preferredHeight: 30
        radius: wall.r(15)
        color: wall.glass(wall.cBgCard, 0.85)
        border.width: 1
        border.color: wall.selectedClusterHex !== "" ? wall.cAccent : wall.cBorder

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 6
            anchors.rightMargin: 8
            spacing: 6

            Rectangle {
                id: allBtn
                Layout.preferredWidth: allTxt.implicitWidth + 12
                Layout.minimumWidth: allTxt.implicitWidth + 12
                Layout.preferredHeight: 20
                radius: wall.r(10)
                color: wall.selectedClusterHex === "" ? wall.cAccent : wall.glass(wall.cBgElevated, 0.9)

                Text {
                    id: allTxt
                    anchors.centerIn: parent
                    text: "ALL"
                    font.family: Theme.fontMono
                    font.pixelSize: wall.fs(9)
                    font.bold: true
                    color: wall.selectedClusterHex === "" ? wall.onAccent : wall.cSubtext
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: wall.selectedClusterHex = ""
                }
            }

            Flickable {
                id: clusterFlick
                Layout.fillWidth: true
                Layout.preferredHeight: 22
                contentWidth: dotsRow.implicitWidth
                contentHeight: 22
                clip: true
                interactive: contentWidth > width
                boundsBehavior: Flickable.StopAtBounds

                WheelHandler {
                    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                    onWheel: (event) => {
                        if (clusterFlick.contentWidth <= clusterFlick.width) return;
                        let delta = event.angleDelta.y !== 0 ? event.angleDelta.y : event.angleDelta.x;
                        let nextX = clusterFlick.contentX - delta * 0.4;
                        clusterFlick.contentX = Math.max(0, Math.min(clusterFlick.contentWidth - clusterFlick.width, nextX));
                    }
                }

                Row {
                    id: dotsRow
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6

                    Repeater {
                        model: wall.filterClusters

                        delegate: Rectangle {
                            required property var modelData
                            readonly property bool active: wall.selectedClusterHex === modelData.hex

                            width: 16
                            height: 16
                            anchors.verticalCenter: parent.verticalCenter
                            radius: wall.r(8)
                            color: modelData.hex
                            border.width: active ? 2 : 1
                            border.color: active ? "#FFFFFF" : Qt.rgba(1, 1, 1, 0.25)
                            scale: active ? 1.15 : (cDotMouse.containsMouse ? 1.10 : 1.0)

                            Behavior on scale { NumberAnimation { duration: wall.dur(110) } }

                            MouseArea {
                                id: cDotMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: wall.selectedClusterHex = active ? "" : modelData.hex
                            }
                        }
                    }
                }
            }
        }
    }

    // Фильтр избранного ★
    Rectangle {
        id: favPill
        Layout.preferredWidth: 30
        Layout.minimumWidth: 30
        Layout.preferredHeight: 30
        radius: wall.r(15)
        color: wall.onlyFavorites ? Qt.alpha("#FACC15", 0.20) : wall.glass(wall.cBgCard, 0.85)
        border.width: 1
        border.color: wall.onlyFavorites ? "#FACC15" : wall.cBorder

        Text {
            anchors.centerIn: parent
            text: "★"
            font.family: Theme.fontMono
            font.pixelSize: wall.fs(12)
            color: wall.onlyFavorites ? "#FACC15" : wall.cSubtext
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: wall.onlyFavorites = !wall.onlyFavorites
        }
    }

    // Фильтр типа медиа (ALL / STATIC / LIVE)
    Rectangle {
        id: mediaPill
        Layout.preferredWidth: mediaTypeTxt.implicitWidth + 18
        Layout.minimumWidth: mediaTypeTxt.implicitWidth + 18
        Layout.preferredHeight: 30
        radius: wall.r(15)
        color: wall.mediaFilter !== "all" ? Qt.alpha(wall.cAccent, 0.18) : wall.glass(wall.cBgCard, 0.85)
        border.width: 1
        border.color: wall.mediaFilter !== "all" ? wall.cAccent : wall.cBorder

        Text {
            id: mediaTypeTxt
            anchors.centerIn: parent
            text: wall.mediaFilter === "all" ? "TYPE" : wall.mediaFilter.toUpperCase()
            font.family: Theme.fontMono
            font.pixelSize: wall.fs(9)
            font.bold: true
            color: wall.mediaFilter !== "all" ? wall.cAccent : wall.cSubtext
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                if (wall.mediaFilter === "all") wall.mediaFilter = "static";
                else if (wall.mediaFilter === "static") wall.mediaFilter = "live";
                else wall.mediaFilter = "all";
            }
        }
    }

    Item { Layout.fillWidth: true }

    Rectangle {
        id: searchPill
        Layout.preferredWidth: (wall.searchOpen || wall.searchQuery !== "") ? 175 : (searchIconTxt.implicitWidth + 18)
        Layout.minimumWidth: (wall.searchOpen || wall.searchQuery !== "") ? 175 : (searchIconTxt.implicitWidth + 18)
        Layout.preferredHeight: 30
        radius: wall.r(15)
        color: wall.glass(wall.cBgCard, 0.85)
        border.width: 1
        border.color: searchInput.activeFocus ? wall.cAccent : wall.cBorder

        Behavior on Layout.preferredWidth { NumberAnimation { duration: wall.dur(150) } }

        Text {
            id: searchIconTxt
            anchors.centerIn: parent
            visible: !wall.searchOpen && wall.searchQuery === ""
            text: "󰍉 SEARCH"
            font.family: Theme.fontMono
            font.pixelSize: wall.fs(9)
            font.bold: true
            color: wall.cSubtext
        }

        MouseArea {
            anchors.fill: parent
            visible: !wall.searchOpen && wall.searchQuery === ""
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                wall.searchOpen = true;
                searchInput.forceActiveFocus();
            }
        }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 8
            spacing: 6
            visible: wall.searchOpen || wall.searchQuery !== ""

            Text {
                text: "󰍉"
                font.family: Theme.fontMono
                font.pixelSize: wall.fs(10)
                color: wall.cAccent
            }

            TextInput {
                id: searchInput
                Layout.fillWidth: true
                text: wall.searchQuery
                font.family: Theme.fontMono
                font.pixelSize: wall.fs(10)
                color: wall.cText
                clip: true
                selectByMouse: true
                onTextChanged: wall.searchQuery = text
                Keys.onEscapePressed: wall.closeSearchOrPicker()
                Keys.onReturnPressed: {
                    wall.keyScope.forceActiveFocus();
                    wall.applyWallpaper(wall.activeItem);
                }
            }
        }
    }

    Rectangle {
        id: rndPill
        Layout.preferredWidth: rndTxt.implicitWidth + 18
        Layout.minimumWidth: rndTxt.implicitWidth + 18
        Layout.preferredHeight: 30
        radius: wall.r(15)
        color: rndMouse.containsMouse ? wall.glass(wall.cBgElevated, 0.9) : wall.glass(wall.cBgCard, 0.85)
        border.width: 1
        border.color: rndMouse.containsMouse ? wall.cAccent : wall.cBorder

        Text {
            id: rndTxt
            anchors.centerIn: parent
            text: "󰒟 RANDOM"
            font.family: Theme.fontMono
            font.pixelSize: wall.fs(9)
            font.bold: true
            color: wall.cText
        }

        MouseArea {
            id: rndMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: wall.applyRandomWallpaper()
        }
    }

    Rectangle {
        id: closePill
        Layout.preferredWidth: 30
        Layout.minimumWidth: 30
        Layout.preferredHeight: 30
        radius: wall.r(15)
        color: closeMouse.containsMouse ? "#33F43F5E" : wall.glass(wall.cBgCard, 0.85)
        border.width: 1
        border.color: closeMouse.containsMouse ? "#F43F5E" : wall.cBorder

        Text {
            anchors.centerIn: parent
            text: "✕"
            font.family: Theme.fontMono
            font.pixelSize: wall.fs(11)
            font.bold: true
            color: closeMouse.containsMouse ? "#F43F5E" : wall.cSubtext
        }

        MouseArea {
            id: closeMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: SystemState.wallpaperPickerOpen = false
        }
    }
}
