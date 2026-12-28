pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../../../../theme"
import "../../../../components/Shared"

RowLayout {
    id: topBarRow
    property alias searchInput: searchInput
    required property var wall
    Layout.fillWidth: true
    spacing: 8

    Rectangle {
        id: titlePill
        Layout.preferredWidth: titlePillRow.implicitWidth + 24
        Layout.minimumWidth: titlePillRow.implicitWidth + 24
        Layout.preferredHeight: 30
        radius: topBarRow.wall.rad15
        color: topBarRow.wall.cAccent

        Row {
            id: titlePillRow
            anchors.centerIn: parent
            spacing: 8

            Text {
                text: "󰸉 WALLPAPERS"
                textFormat: Text.PlainText
                font.family: Theme.fontMono
                font.pixelSize: topBarRow.wall.fs10
                font.bold: true
                color: topBarRow.wall.onAccent
            }

            Text {
                text: (topBarRow.wall.isScanning && topBarRow.wall.allWallpapers.length === 0)
                      ? "..."
                      : (topBarRow.wall.wallpapers.length + "/" + topBarRow.wall.allWallpapers.length)
                textFormat: Text.PlainText
                font.family: Theme.fontMono
                font.pixelSize: topBarRow.wall.fs10
                font.bold: true
                color: topBarRow.wall.onAccent
            }
        }
    }

    Rectangle {
        id: filterPill
        readonly property int naturalWidth: allBtn.width + 8 + dotsRow.implicitWidth + 16
        readonly property int maxAllowedWidth: Math.max(
            110,
            topBarRow.width - titlePill.width - favPill.width - searchPill.width - rndPill.width - closePill.width - 92
        )

        Layout.preferredWidth: Math.min(naturalWidth, maxAllowedWidth)
        Layout.minimumWidth: Math.min(naturalWidth, 110)
        Layout.preferredHeight: 30
        radius: topBarRow.wall.rad15
        color: topBarRow.wall.cCard85
        border.width: 1
        border.color: topBarRow.wall.selectedClusterHex !== "" ? topBarRow.wall.cAccent : topBarRow.wall.cBorder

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
                radius: topBarRow.wall.rad10
                color: topBarRow.wall.selectedClusterHex === "" ? topBarRow.wall.cAccent : topBarRow.wall.cElev90

                Text {
                    id: allTxt
                    anchors.centerIn: parent
                    text: "ALL"
                    textFormat: Text.PlainText
                    font.family: Theme.fontMono
                    font.pixelSize: topBarRow.wall.fs9
                    font.bold: true
                    color: topBarRow.wall.selectedClusterHex === "" ? topBarRow.wall.onAccent : topBarRow.wall.cSubtext
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: false
                    cursorShape: Qt.PointingHandCursor
                    onClicked: topBarRow.wall.selectedClusterHex = ""
                }
            }

            Flickable {
                id: clusterFlick
                Layout.fillWidth: true
                Layout.preferredHeight: 22
                contentWidth: dotsRow.implicitWidth
                contentHeight: 22
                clip: true
                pixelAligned: true
                interactive: contentWidth > width
                boundsBehavior: Flickable.StopAtBounds

                WheelHandler {
                    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                    onWheel: (event) => {
                        if (clusterFlick.contentWidth <= clusterFlick.width) return;
                        const delta = event.angleDelta.y !== 0 ? event.angleDelta.y : event.angleDelta.x;
                        const nextX = clusterFlick.contentX - delta * 0.4;
                        clusterFlick.contentX = Math.max(0, Math.min(clusterFlick.contentWidth - clusterFlick.width, nextX));
                    }
                }

                Row {
                    id: dotsRow
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6

                    Repeater {
                        model: topBarRow.wall.filterClusters

                        delegate: Rectangle {
                            id: cDot
                            required property var modelData
                            readonly property bool active: topBarRow.wall.selectedClusterHex === modelData.hex

                            width: 16
                            height: 16
                            anchors.verticalCenter: parent.verticalCenter
                            radius: topBarRow.wall.rad8
                            color: modelData.hex
                            border.width: active ? 2 : 1
                            border.color: active ? "#FFFFFF" : Qt.rgba(1, 1, 1, 0.25)
                            scale: active ? 1.15 : (cDotMouse.containsMouse ? 1.10 : 1.0)

                            Behavior on scale {
                                enabled: !topBarRow.wall.perfMode && !topBarRow.wall.reduceMotion && topBarRow.wall.durMul > 0
                                NumberAnimation { duration: topBarRow.wall.dur(110) }
                            }

                            MouseArea {
                                id: cDotMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: topBarRow.wall.selectedClusterHex = cDot.active ? "" : cDot.modelData.hex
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
        radius: topBarRow.wall.rad15
        color: topBarRow.wall.onlyFavorites ? Qt.alpha("#FACC15", 0.20) : topBarRow.wall.cCard85
        border.width: 1
        border.color: topBarRow.wall.onlyFavorites ? "#FACC15" : topBarRow.wall.cBorder

        Text {
            anchors.centerIn: parent
            text: "★"
            textFormat: Text.PlainText
            font.family: Theme.fontMono
            font.pixelSize: topBarRow.wall.fs12
            color: topBarRow.wall.onlyFavorites ? "#FACC15" : topBarRow.wall.cSubtext
        }

        MouseArea {
            anchors.fill: parent
            hoverEnabled: false
            cursorShape: Qt.PointingHandCursor
            onClicked: topBarRow.wall.onlyFavorites = !topBarRow.wall.onlyFavorites
        }
    }

    Item { Layout.fillWidth: true }

    Rectangle {
        id: searchPill
        Layout.preferredWidth: (topBarRow.wall.searchOpen || topBarRow.wall.searchQuery !== "") ? 175 : (searchIconTxt.implicitWidth + 18)
        Layout.minimumWidth: (topBarRow.wall.searchOpen || topBarRow.wall.searchQuery !== "") ? 175 : (searchIconTxt.implicitWidth + 18)
        Layout.preferredHeight: 30
        radius: topBarRow.wall.rad15
        color: topBarRow.wall.cCard85
        border.width: 1
        border.color: searchInput.activeFocus ? topBarRow.wall.cAccent : topBarRow.wall.cBorder

        Behavior on Layout.preferredWidth {
            enabled: !topBarRow.wall.perfMode && !topBarRow.wall.reduceMotion && topBarRow.wall.durMul > 0
            NumberAnimation { duration: topBarRow.wall.dur(150) }
        }

        Text {
            id: searchIconTxt
            anchors.centerIn: parent
            visible: !topBarRow.wall.searchOpen && topBarRow.wall.searchQuery === ""
            text: "󰍉 SEARCH"
            textFormat: Text.PlainText
            font.family: Theme.fontMono
            font.pixelSize: topBarRow.wall.fs9
            font.bold: true
            color: topBarRow.wall.cSubtext
        }

        MouseArea {
            anchors.fill: parent
            hoverEnabled: false
            visible: !topBarRow.wall.searchOpen && topBarRow.wall.searchQuery === ""
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                topBarRow.wall.searchOpen = true;
                searchInput.forceActiveFocus();
            }
        }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 8
            spacing: 6
            visible: topBarRow.wall.searchOpen || topBarRow.wall.searchQuery !== ""

            Text {
                text: "󰍉"
                textFormat: Text.PlainText
                font.family: Theme.fontMono
                font.pixelSize: topBarRow.wall.fs10
                color: topBarRow.wall.cAccent
            }

            // Починенный двусторонний биндинг без разрыва при вводе первого символа
            TextInput {
                id: searchInput
                Layout.fillWidth: true
                font.family: Theme.fontMono
                font.pixelSize: topBarRow.wall.fs10
                color: topBarRow.wall.cText
                clip: true
                selectByMouse: true
                Component.onCompleted: text = topBarRow.wall.searchQuery
                onTextEdited: topBarRow.wall.searchQuery = text
                Keys.onEscapePressed: topBarRow.wall.closeSearchOrPicker()
                Keys.onReturnPressed: {
                    topBarRow.wall.keyScope.forceActiveFocus();
                    topBarRow.wall.applyWallpaper(topBarRow.wall.activeItem);
                }
                Connections {
                    target: topBarRow.wall
                    function onSearchQueryChanged(): void {
                        if (searchInput.text !== topBarRow.wall.searchQuery) {
                            searchInput.text = topBarRow.wall.searchQuery;
                        }
                    }
                }
            }
        }
    }

    Rectangle {
        id: rndPill
        Layout.preferredWidth: rndTxt.implicitWidth + 18
        Layout.minimumWidth: rndTxt.implicitWidth + 18
        Layout.preferredHeight: 30
        radius: topBarRow.wall.rad15
        color: rndMouse.containsMouse ? topBarRow.wall.cElev90 : topBarRow.wall.cCard85
        border.width: 1
        border.color: rndMouse.containsMouse ? topBarRow.wall.cAccent : topBarRow.wall.cBorder

        Text {
            id: rndTxt
            anchors.centerIn: parent
            text: "󰒟 RANDOM"
            textFormat: Text.PlainText
            font.family: Theme.fontMono
            font.pixelSize: topBarRow.wall.fs9
            font.bold: true
            color: topBarRow.wall.cText
        }

        MouseArea {
            id: rndMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: topBarRow.wall.applyRandomWallpaper()
        }
    }

    StyleTriggerBtn_UI {
        Layout.alignment: Qt.AlignVCenter
        moduleId: "devx-wallpaper-picker"
        moduleTitle: "Wallpapers"
        btnSize: 28
    }

    Rectangle {
        id: closePill
        Layout.preferredWidth: 30
        Layout.minimumWidth: 30
        Layout.preferredHeight: 30
        radius: topBarRow.wall.rad15
        color: closeMouse.containsMouse ? "#33F43F5E" : topBarRow.wall.cCard85
        border.width: 1
        border.color: closeMouse.containsMouse ? "#F43F5E" : topBarRow.wall.cBorder

        Text {
            anchors.centerIn: parent
            text: "✕"
            textFormat: Text.PlainText
            font.family: Theme.fontMono
            font.pixelSize: topBarRow.wall.fs11
            font.bold: true
            color: closeMouse.containsMouse ? "#F43F5E" : topBarRow.wall.cSubtext
        }

        MouseArea {
            id: closeMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: topBarRow.wall.closePicker()
        }
    }
}
