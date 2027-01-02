pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../../theme"
import "../Shared"

Item {
    id: topBar
    property alias searchInput: searchInput
    required property var wall
    readonly property string viewModeStr: (wall && wall.viewMode) ? String(wall.viewMode) : "versus"
    readonly property bool isVersus: viewModeStr === "versus"
    readonly property int barH: (wall && wall.topBarH > 0) ? wall.topBarH : 56
    readonly property color accentCol: (wall && wall.selectedAccent !== undefined)
                                       ? wall.selectedAccent
                                       : ((wall && wall.cAccent !== undefined) ? wall.cAccent : "#f0b64d")
    readonly property color contrastCol: (wall && wall.selectedContrast !== undefined) ? wall.selectedContrast : "#09090b"
    readonly property color borderDimCol: (wall && wall.cBorderDim !== undefined) ? wall.cBorderDim : "#27272a"
    readonly property var catList: (wall && Array.isArray(wall.categories) && wall.categories.length > 0) ? wall.categories : ["ALL"]
    readonly property string activeCatStr: (wall && wall.activeCategory) ? String(wall.activeCategory) : "ALL"
    readonly property string activeMonStr: (wall && wall.activeMonitor) ? String(wall.activeMonitor) : "ALL"
    readonly property int edgePad: Math.round(Math.max(16, Math.min(28, width * 0.015)))

    function fmt2(n: int): string {
        return (wall && typeof wall.pad2 === "function") ? wall.pad2(n) : (n < 10 ? ("0" + n) : String(n));
    }

    Layout.fillWidth: true
    Layout.preferredHeight: isVersus ? barH : 34
    implicitHeight: isVersus ? barH : 34

    // Subtle matte backdrop + bottom border in fullscreen versus mode
    Rectangle {
        visible: topBar.isVersus
        anchors.fill: parent
        color: "#e609090b"

        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: 2
            color: topBar.borderDimCol
        }
    }

    // Left: WALLPAPERS // XX OF YY + view mode switch
    Row {
        id: leftGroup
        anchors.left: parent.left
        anchors.leftMargin: topBar.isVersus ? topBar.edgePad : 0
        anchors.verticalCenter: parent.verticalCenter
        spacing: 8

        Rectangle {
            width: Math.round(counterTxt.implicitWidth + 24)
            height: Math.round(topBar.isVersus ? Math.max(30, topBar.height * 0.56) : 30)
            color: topBar.isVersus ? "#121216" : topBar.wall.cAccent
            border.width: topBar.isVersus ? 1.5 : 0
            border.color: "#e4e4e7"
            radius: topBar.isVersus ? 0 : topBar.wall.rad15

            Text {
                id: counterTxt
                anchors.centerIn: parent
                text: "WALLPAPERS // "
                      + topBar.fmt2(topBar.wall.wallpapers.length > 0 ? topBar.wall.currentIndex + 1 : 0)
                      + " OF "
                      + topBar.fmt2(topBar.wall.wallpapers.length)
                textFormat: Text.PlainText
                renderType: Text.QtRendering
                font.family: Theme.fontMono
                font.pixelSize: topBar.wall.fs11
                font.weight: Font.Bold
                font.letterSpacing: topBar.isVersus ? 1.0 : 0.4
                color: topBar.isVersus ? "#fafafa" : topBar.wall.onAccent
            }
        }

        // Compact view switcher: VERSUS / CD / GRID
        Rectangle {
            width: Math.round(modeTxt.implicitWidth + 16)
            height: Math.round(topBar.isVersus ? Math.max(30, topBar.height * 0.56) : 30)
            color: modeMouse.containsMouse ? "#27272a" : "#121216"
            border.width: 1.5
            border.color: modeMouse.containsMouse ? topBar.accentCol : "#52525b"
            radius: topBar.isVersus ? 0 : topBar.wall.rad10

            Text {
                id: modeTxt
                anchors.centerIn: parent
                text: topBar.viewModeStr.toUpperCase() + " [V]"
                textFormat: Text.PlainText
                renderType: Text.QtRendering
                font.family: Theme.fontMono
                font.pixelSize: topBar.wall.fs10
                font.weight: Font.Bold
                color: topBar.accentCol
            }

            MouseArea {
                id: modeMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: if (typeof topBar.wall.cycleViewMode === "function") topBar.wall.cycleViewMode()
            }
        }
    }

    // Center: Skewed parallelogram category tabs (anchored cleanly between side groups)
    Item {
        visible: topBar.isVersus
        anchors.left: leftGroup.right
        anchors.right: rightGroup.left
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.leftMargin: topBar.edgePad
        anchors.rightMargin: topBar.edgePad
        clip: true

        Flickable {
            id: centerTabsFlick
            anchors.verticalCenter: parent.verticalCenter
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(parent.width, centerTabs.implicitWidth + 16)
            height: parent.height
            contentWidth: centerTabs.implicitWidth + 16
            contentHeight: height
            clip: true
            interactive: contentWidth > width
            boundsBehavior: Flickable.StopAtBounds

            Row {
                id: centerTabs
                anchors.verticalCenter: parent.verticalCenter
                x: 8
                spacing: 10

        Repeater {
            model: topBar.catList

            Item {
                id: catTab
                required property string modelData
                readonly property bool isAct: topBar.activeCatStr === modelData
                width: Math.round(catTxt.implicitWidth + 28)
                height: Math.round(Math.max(30, topBar.height * 0.54))

                Rectangle {
                    visible: catTab.isAct
                    width: parent.width
                    height: parent.height
                    x: 4
                    y: 4
                    color: "#000000"
                    transform: Matrix4x4 {
                        matrix: Qt.matrix4x4(1, -0.18, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1)
                    }
                }

                Rectangle {
                    anchors.fill: parent
                    color: catTab.isAct
                           ? "#f4f4f5"
                           : (catM.containsMouse ? "#27272a" : "#121216")
                    border.width: catTab.isAct ? 2 : 1
                    border.color: catTab.isAct ? "#09090b" : "#52525b"
                    transform: Matrix4x4 {
                        matrix: Qt.matrix4x4(1, -0.18, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1)
                    }
                }

                Text {
                    id: catTxt
                    anchors.centerIn: parent
                    text: catTab.modelData
                    textFormat: Text.PlainText
                    renderType: Text.QtRendering
                    font.family: Theme.fontMono
                    font.pixelSize: topBar.wall.fs11
                    font.weight: Font.Bold
                    font.letterSpacing: 1.0
                    color: catTab.isAct ? "#09090b" : "#e4e4e7"
                }

                MouseArea {
                    id: catM
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: topBar.wall.setCategory(catTab.modelData)
                }
            }
        }
        }
    }
    }

    // Fallback category row for compact CD / GRID mode
    Row {
        anchors.left: leftGroup.right
        anchors.leftMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        spacing: 6
        visible: !topBar.isVersus

        Repeater {
            model: topBar.catList

            Rectangle {
                id: compactCat
                required property string modelData
                readonly property bool isAct: topBar.activeCatStr === modelData
                width: Math.round(compactCatTxt.implicitWidth + 14)
                height: 26
                radius: topBar.wall.rad8
                color: isAct ? topBar.wall.cAccent : topBar.wall.cCard85
                border.width: 1
                border.color: isAct ? topBar.wall.cAccent : topBar.wall.cBorder

                Text {
                    id: compactCatTxt
                    anchors.centerIn: parent
                    text: compactCat.modelData
                    textFormat: Text.PlainText
                    renderType: Text.QtRendering
                    font.family: Theme.fontMono
                    font.pixelSize: topBar.wall.fs9
                    font.bold: true
                    color: compactCat.isAct ? topBar.wall.onAccent : topBar.wall.cSubtext
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: topBar.wall.setCategory(compactCat.modelData)
                }
            }
        }
    }

    // Right: search toggle, DISP monitor switcher, StyleTriggerBtn_UI, [×] close
    Row {
        id: rightGroup
        anchors.right: parent.right
        anchors.rightMargin: topBar.isVersus ? topBar.edgePad : 0
        anchors.verticalCenter: parent.verticalCenter
        spacing: 8

        // Compact search toggle / input
        Rectangle {
            width: (topBar.wall.searchOpen || topBar.wall.searchQuery !== "") ? 164 : Math.round(searchIconTxt.implicitWidth + 18)
            height: Math.round(topBar.isVersus ? Math.max(30, topBar.height * 0.56) : 30)
            color: "#121216"
            border.width: 1.5
            border.color: searchInput.activeFocus ? topBar.accentCol : "#52525b"
            radius: topBar.isVersus ? 0 : topBar.wall.rad10

            Text {
                id: searchIconTxt
                anchors.centerIn: parent
                visible: !topBar.wall.searchOpen && topBar.wall.searchQuery === ""
                text: "󰍉 /"
                textFormat: Text.PlainText
                renderType: Text.QtRendering
                font.family: Theme.fontMono
                font.pixelSize: topBar.wall.fs10
                font.bold: true
                color: "#d4d4d8"
            }

            MouseArea {
                anchors.fill: parent
                visible: !topBar.wall.searchOpen && topBar.wall.searchQuery === ""
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    topBar.wall.searchOpen = true;
                    searchInput.forceActiveFocus();
                }
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 8
                anchors.rightMargin: 8
                spacing: 5
                visible: topBar.wall.searchOpen || topBar.wall.searchQuery !== ""

                Text {
                    text: "󰍉"
                    textFormat: Text.PlainText
                    renderType: Text.QtRendering
                    font.family: Theme.fontMono
                    font.pixelSize: topBar.wall.fs10
                    color: topBar.accentCol
                }

                TextInput {
                    id: searchInput
                    Layout.fillWidth: true
                    font.family: Theme.fontMono
                    font.pixelSize: topBar.wall.fs10
                    color: "#fafafa"
                    selectionColor: topBar.accentCol
                    selectedTextColor: topBar.contrastCol
                    clip: true
                    selectByMouse: true
                    activeFocusOnTab: false
                    Component.onCompleted: text = topBar.wall.searchQuery
                    onTextEdited: topBar.wall.searchQuery = text
                    Keys.onEscapePressed: topBar.wall.closeSearchOrPicker()
                    Keys.onReturnPressed: {
                        topBar.wall.keyScope.forceActiveFocus();
                        topBar.wall.triggerApply(topBar.wall.activeItem);
                    }
                    Connections {
                        target: topBar.wall
                        function onSearchQueryChanged(): void {
                            if (searchInput.text !== topBar.wall.searchQuery) {
                                searchInput.text = topBar.wall.searchQuery;
                            }
                        }
                    }
                }
            }
        }

        // DISP monitor switcher
        Rectangle {
            width: Math.round(dispTxt.implicitWidth + 20)
            height: Math.round(topBar.isVersus ? Math.max(30, topBar.height * 0.56) : 30)
            color: dispM.containsMouse ? "#27272a" : "#121216"
            border.width: 1.5
            border.color: dispM.containsMouse ? "#fafafa" : "#52525b"
            radius: topBar.isVersus ? 0 : topBar.wall.rad10

            Text {
                id: dispTxt
                anchors.centerIn: parent
                text: "DISP: " + topBar.activeMonStr
                textFormat: Text.PlainText
                renderType: Text.QtRendering
                font.family: Theme.fontMono
                font.pixelSize: topBar.wall.fs10
                font.weight: Font.Bold
                color: "#fafafa"
            }

            MouseArea {
                id: dispM
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: topBar.wall.cycleMonitor()
            }
        }

        StyleTriggerBtn_UI {
            anchors.verticalCenter: parent.verticalCenter
            moduleId: "devx-wallpaper-picker"
            moduleTitle: "Wallpapers"
            btnSize: Math.round(topBar.isVersus ? Math.max(28, topBar.height * 0.52) : 28)
        }

        // Square [×] close button
        Rectangle {
            width: Math.round(topBar.isVersus ? Math.max(30, topBar.height * 0.56) : 30)
            height: width
            color: closeMouse.containsMouse ? "#dc2626" : "#121216"
            border.width: 1.5
            border.color: closeMouse.containsMouse ? "#fafafa" : "#52525b"
            radius: topBar.isVersus ? 0 : topBar.wall.rad10

            Text {
                anchors.centerIn: parent
                text: "×"
                textFormat: Text.PlainText
                renderType: Text.QtRendering
                font.family: Theme.fontMono
                font.pixelSize: Math.round(Math.max(16, topBar.wall.fs12 + 4))
                font.weight: Font.Bold
                color: "#fafafa"
            }

            MouseArea {
                id: closeMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: topBar.wall.requestClose()
            }
        }
    }
}
