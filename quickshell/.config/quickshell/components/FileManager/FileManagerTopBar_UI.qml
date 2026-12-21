// =========================================================================

// [UI] DEVX FILE MANAGER — TOP NAVIGATION, BREADCRUMBS, VOLUME TABS & SEARCH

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

    id: topBarRoot

    required property var host

    property var keyFocusTarget: null

    property alias searchInput: searchInput

    Layout.fillWidth: true

    spacing: 8



    // Левые кнопки управления окном (красная / жёлтая / зелёная)

    WindowControls_UI {

        Layout.leftMargin: 4

        Layout.rightMargin: 4

        Layout.alignment: Qt.AlignVCenter

        showWindowControls: host.showWindowControls

        windowClass: "devx-filemanager"

        windowTitle: "DevX File Manager"

        isMaximized: host.winMaximized

        onCloseRequested: host.open = false

        onMinimizeRequested: host.open = false

        onMaximizeToggled: host.toggleWinMaximize()

    }



    // Кнопка Назад (<) по истории

    Rectangle {

        width: 32; height: 38; radius: host.r(16)

        color: (host.canGoBack && backMouse.containsMouse) ? host.glass(host.accent, 0.16) : host.glass(host.cSurface, 0.65)

        border.width: 1

        border.color: (host.canGoBack && backMouse.containsMouse) ? host.accent : host.glass(host.cText, 0.08)

        scale: (host.canGoBack && backMouse.pressed) ? 0.92 : ((host.hoverFx && host.canGoBack && backMouse.containsMouse) ? 1.05 : 1.0)

        Behavior on color { ColorAnimation { duration: host.dur(140) } }

        Behavior on border.color { ColorAnimation { duration: host.dur(140) } }

        Behavior on scale { NumberAnimation { duration: host.dur(140); easing.type: host.easeEmph; easing.overshoot: host.overshoot } }



        Text {

            anchors.centerIn: parent

            text: "<"

            color: host.canGoBack ? (backMouse.containsMouse ? host.accent : host.cText) : host.cTextDim

            opacity: host.canGoBack ? 1.0 : 0.38

            font.family: "JetBrainsMono Nerd Font"

            font.pixelSize: host.fs(13)

            font.bold: true

        }

        MouseArea {

            id: backMouse

            anchors.fill: parent

            hoverEnabled: true

            cursorShape: host.canGoBack ? Qt.PointingHandCursor : Qt.ArrowCursor

            onClicked: if (host.canGoBack) host.goBack()

        }

    }



    // Кнопка Вперёд (>) по истории

    Rectangle {

        width: 32; height: 38; radius: host.r(16)

        color: (host.canGoForward && fwdMouse.containsMouse) ? host.glass(host.accent, 0.16) : host.glass(host.cSurface, 0.65)

        border.width: 1

        border.color: (host.canGoForward && fwdMouse.containsMouse) ? host.accent : host.glass(host.cText, 0.08)

        scale: (host.canGoForward && fwdMouse.pressed) ? 0.92 : ((host.hoverFx && host.canGoForward && fwdMouse.containsMouse) ? 1.05 : 1.0)

        Behavior on color { ColorAnimation { duration: host.dur(140) } }

        Behavior on border.color { ColorAnimation { duration: host.dur(140) } }

        Behavior on scale { NumberAnimation { duration: host.dur(140); easing.type: host.easeEmph; easing.overshoot: host.overshoot } }



        Text {

            anchors.centerIn: parent

            text: ">"

            color: host.canGoForward ? (fwdMouse.containsMouse ? host.accent : host.cText) : host.cTextDim

            opacity: host.canGoForward ? 1.0 : 0.38

            font.family: "JetBrainsMono Nerd Font"

            font.pixelSize: host.fs(13)

            font.bold: true

        }

        MouseArea {

            id: fwdMouse

            anchors.fill: parent

            hoverEnabled: true

            cursorShape: host.canGoForward ? Qt.PointingHandCursor : Qt.ArrowCursor

            onClicked: if (host.canGoForward) host.goForward()

        }

    }



    // Кнопка Вверх

    Rectangle {

        width: 38; height: 38; radius: host.r(19)

        color: (host.parentPath !== "" && upMouse.containsMouse) ? host.glass(host.accent, 0.16) : host.glass(host.cSurface, 0.65)

        border.width: 1

        border.color: (host.parentPath !== "" && upMouse.containsMouse) ? host.accent : host.glass(host.cText, 0.08)

        scale: (host.parentPath !== "" && upMouse.pressed) ? 0.92 : ((host.hoverFx && upMouse.containsMouse && host.parentPath !== "") ? 1.05 : 1.0)

        Behavior on color { ColorAnimation { duration: host.dur(140) } }

        Behavior on border.color { ColorAnimation { duration: host.dur(140) } }

        Behavior on scale { NumberAnimation { duration: host.dur(140); easing.type: host.easeEmph; easing.overshoot: host.overshoot } }



        Text {

            anchors.centerIn: parent

            text: "\uf062"

            color: host.parentPath !== "" ? host.cText : host.cTextDim

            opacity: host.parentPath !== "" ? 1.0 : 0.45

            font.family: "JetBrainsMono Nerd Font"

            font.pixelSize: host.fs(13)

        }

        MouseArea {

            id: upMouse

            anchors.fill: parent

            hoverEnabled: true

            cursorShape: host.parentPath !== "" ? Qt.PointingHandCursor : Qt.ArrowCursor

            onClicked: if (host.parentPath !== "") host.loadDirectory(host.parentPath, true, -1, "push")

        }

    }



    // Интерактивные хлебные крошки пути + полоска вкладок-томов VOL.01, VOL.02… + кнопка "+"

    Rectangle {

        Layout.fillWidth: true

        height: 38

        radius: host.r(19)

        color: host.glass(host.cSurface, 0.65)

        border.width: 1

        border.color: host.glass(host.cText, 0.08)

        clip: true



        RowLayout {

            anchors.fill: parent

            anchors.leftMargin: 10

            anchors.rightMargin: 8

            spacing: 6



            Row {

                Layout.fillWidth: true

                spacing: 2

                clip: true



                Repeater {

                    model: host.pathSegs

                    delegate: Row {

                        required property var modelData

                        required property int index

                        spacing: 2



                        Text {

                            visible: index > 0

                            anchors.verticalCenter: parent.verticalCenter

                            text: "›"

                            color: host.cTextDim

                            font.family: host.fontUi

                            font.pixelSize: host.fs(13)

                        }



                        Rectangle {

                            height: 26

                            width: segText.implicitWidth + 16

                            radius: host.r(13)

                            anchors.verticalCenter: parent.verticalCenter

                            color: segMouse.containsMouse ? host.glass(host.accent, 0.18)

                                 : (modelData.path === host.currentPath ? host.glass(host.accent, 0.14) : "transparent")

                            scale: segMouse.pressed ? 0.94 : ((host.hoverFx && segMouse.containsMouse) ? 1.03 : 1.0)

                            Behavior on color { ColorAnimation { duration: host.dur(130) } }

                            Behavior on scale { NumberAnimation { duration: host.dur(130); easing.type: host.easeEmph; easing.overshoot: host.overshoot } }



                            Text {

                                id: segText

                                anchors.centerIn: parent

                                width: parent.width - 8

                                horizontalAlignment: Text.AlignHCenter

                                elide: Text.ElideRight

                                text: modelData.label

                                color: (segMouse.containsMouse || modelData.path === host.currentPath) ? host.accent : host.cText

                                font.family: "JetBrainsMono Nerd Font"

                                font.pixelSize: host.fs(12)

                                font.bold: modelData.path === host.currentPath

                                Behavior on color { ColorAnimation { duration: host.dur(130) } }

                            }



                            MouseArea {

                                id: segMouse

                                anchors.fill: parent

                                hoverEnabled: true

                                cursorShape: Qt.PointingHandCursor

                                onClicked: {

                                    host.searchQuery = ""

                                    host.loadDirectory(modelData.path, true, -1, "push")

                                }

                            }

                        }

                    }

                }

            }



            // Горизонтальная полоска вкладок-томов (VOL.01, VOL.02…)

            Flickable {

                id: tabsFlick

                Layout.preferredWidth: Math.min(250, tabsRow.implicitWidth)

                Layout.maximumWidth: 250

                Layout.alignment: Qt.AlignVCenter

                height: 24

                contentWidth: tabsRow.implicitWidth

                contentHeight: height

                flickableDirection: Flickable.HorizontalFlick

                boundsBehavior: Flickable.StopAtBounds

                clip: true



                Connections {

                    target: host

                    function onActiveTabIndexChanged() {

                        Qt.callLater(function() {

                            const item = tabsRepeater.itemAt(host.activeTabIndex)

                            if (!item) return

                            const left = item.x

                            const right = item.x + item.width

                            if (left < tabsFlick.contentX) {

                                tabsFlick.contentX = Math.max(0, left)

                            } else if (right > tabsFlick.contentX + tabsFlick.width) {

                                tabsFlick.contentX = Math.max(0, right - tabsFlick.width)

                            }

                        })

                    }

                }



                Row {

                    id: tabsRow

                    height: parent.height

                    spacing: 4



                    Repeater {

                        id: tabsRepeater

                        model: host.tabs

                        delegate: Rectangle {

                            id: tabPill

                            required property var modelData

                            required property int index

                            readonly property bool isActive: index === host.activeTabIndex

                            readonly property string volTag: "VOL." + host.pad2(index + 1)

                            readonly property bool showClose: isActive && host.tabs.length > 1



                            height: 22

                            anchors.verticalCenter: parent.verticalCenter

                            width: tabInnerRow.implicitWidth + 12

                            radius: host.r(10)

                            color: isActive

                                   ? host.glass(host.accent, 0.16)

                                   : (tabMouse.containsMouse ? host.glass(host.accent, 0.12) : host.glass(host.cText, 0.06))

                            border.width: 1

                            border.color: isActive

                                          ? host.accent

                                          : (tabMouse.containsMouse ? host.glass(host.accent, 0.45) : host.glass(host.cText, 0.14))

                            scale: tabMouse.pressed ? 0.95 : 1.0

                            Behavior on color { ColorAnimation { duration: host.dur(120) } }

                            Behavior on border.color { ColorAnimation { duration: host.dur(120) } }

                            Behavior on scale { NumberAnimation { duration: host.dur(120) } }



                            MouseArea {

                                id: tabMouse

                                anchors.fill: parent

                                acceptedButtons: Qt.LeftButton | Qt.MiddleButton

                                hoverEnabled: true

                                cursorShape: Qt.PointingHandCursor

                                onClicked: (mouse) => {

                                    if (mouse.button === Qt.MiddleButton) {

                                        host.closeTab(tabPill.index)

                                    } else {

                                        host.switchToTab(tabPill.index)

                                    }

                                }

                            }



                            Row {

                                id: tabInnerRow

                                anchors.centerIn: parent

                                spacing: 5



                                Text {

                                    anchors.verticalCenter: parent.verticalCenter

                                    text: tabPill.isActive

                                          ? (tabPill.volTag + " // P." + host.pad2(Math.max(0, host.selectedIndex + 1)) + "/" + host.pad2(host.filteredItems.length))

                                          : tabPill.volTag

                                    font.family: "JetBrainsMono Nerd Font"

                                    font.pixelSize: host.fs(9)

                                    font.bold: true

                                    color: tabPill.isActive ? host.accent : (tabMouse.containsMouse ? host.cText : host.cTextDim)

                                }



                                Rectangle {

                                    visible: tabPill.showClose

                                    anchors.verticalCenter: parent.verticalCenter

                                    width: 14

                                    height: 14

                                    radius: 7

                                    color: closeTabMouse.containsMouse ? host.glass(host.cDanger, 0.25) : "transparent"



                                    Text {

                                        anchors.centerIn: parent

                                        text: "×"

                                        font.family: "JetBrainsMono Nerd Font"

                                        font.pixelSize: host.fs(10)

                                        font.bold: true

                                        color: closeTabMouse.containsMouse ? host.cDanger : host.accent

                                    }



                                    MouseArea {

                                        id: closeTabMouse

                                        anchors.fill: parent

                                        hoverEnabled: true

                                        cursorShape: Qt.PointingHandCursor

                                        onClicked: host.closeTab(tabPill.index)

                                    }

                                }

                            }

                        }

                    }

                }

            }



            // Кнопка новой вкладки (+)

            Rectangle {

                Layout.alignment: Qt.AlignVCenter

                width: 22

                height: 22

                radius: host.r(10)

                color: newTabMouse.containsMouse ? host.glass(host.accent, 0.20) : host.glass(host.cText, 0.06)

                border.width: 1

                border.color: newTabMouse.containsMouse ? host.accent : host.glass(host.cText, 0.14)

                scale: newTabMouse.pressed ? 0.92 : ((host.hoverFx && newTabMouse.containsMouse) ? 1.06 : 1.0)

                Behavior on color { ColorAnimation { duration: host.dur(120) } }

                Behavior on border.color { ColorAnimation { duration: host.dur(120) } }

                Behavior on scale { NumberAnimation { duration: host.dur(120) } }



                Text {

                    anchors.centerIn: parent

                    text: "+"

                    font.family: "JetBrainsMono Nerd Font"

                    font.pixelSize: host.fs(11)

                    font.bold: true

                    color: newTabMouse.containsMouse ? host.accent : host.cTextDim

                }



                MouseArea {

                    id: newTabMouse

                    anchors.fill: parent

                    hoverEnabled: true

                    cursorShape: Qt.PointingHandCursor

                    onClicked: host.newTab()

                }

            }

        }

    }



    // Поиск / фильтр (триггер Territory Grid Expansion при activeFocus)

    Rectangle {

        id: searchCapsule

        Layout.preferredWidth: (searchInput.activeFocus || host.searchQuery !== "") ? 245 : 195

        height: 38

        radius: host.r(19)

        color: host.glass(host.cSurface, 0.72)

        border.width: searchInput.activeFocus ? 2 : 1

        border.color: searchInput.activeFocus ? host.accent : host.glass(host.cText, 0.08)

        Behavior on Layout.preferredWidth { NumberAnimation { duration: host.dur(210); easing.type: host.easeStd } }

        Behavior on border.color { ColorAnimation { duration: host.dur(150) } }



        RowLayout {

            anchors.fill: parent

            anchors.leftMargin: 12

            anchors.rightMargin: 10

            spacing: 6



            Text {

                text: "\uf002"

                color: searchInput.activeFocus ? host.accent : host.cTextDim

                font.family: "JetBrainsMono Nerd Font"

                font.pixelSize: host.fs(12)

            }

            TextInput {

                id: searchInput

                Layout.fillWidth: true

                color: host.cText

                font.family: host.fontUi

                font.pixelSize: host.fs(12)

                clip: true



                Component.onCompleted: {

                    if (text !== host.searchQuery) text = host.searchQuery

                }



                Connections {

                    target: host

                    function onSearchQueryChanged() {

                        if (searchInput.text !== host.searchQuery) {

                            searchInput.text = host.searchQuery

                        }

                    }

                }



                onActiveFocusChanged: {

                    if (activeFocus) {

                        host.triggerTerritoryExpansion("TERRITORY // SEARCH", "領域展開!")

                    }

                }

                onTextChanged: {

                    if (host._restoringTab) return

                    if (host.searchQuery !== text) {

                        host.searchQuery = text

                        host.applyFilter()

                    }

                }

                Keys.onPressed: (event) => {

                    if (host.handleNavAndTabShortcut(event)) return



                    if (event.key === Qt.Key_Delete) {

                        host.startAction("trash")

                        event.accepted = true

                    } else if (event.key === Qt.Key_F2) {

                        host.startAction("rename")

                        event.accepted = true

                    } else if (event.key === Qt.Key_Down) {

                        if (host.selectedIndex < host.filteredItems.length - 1) {

                            host.selectedIndex++

                            host.schedulePreview()

                        }

                        event.accepted = true

                    } else if (event.key === Qt.Key_Up) {

                        if (host.selectedIndex > 0) {

                            host.selectedIndex--

                            host.schedulePreview()

                        }

                        event.accepted = true

                    } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {

                        if (host.actionMode === "trash") host.commitAction()

                        else host.activateItem(host.selectedItem)

                        event.accepted = true

                    } else if (event.key === Qt.Key_Escape) {

                        if (host.actionMode !== "") {

                            host.actionMode = ""

                        } else if (host.searchQuery !== "") {

                            host.searchQuery = ""

                            host.applyFilter()

                        }

                        topBarRoot.keyFocusTarget.forceActiveFocus()

                        event.accepted = true

                    }

                }



                Text {

                    visible: searchInput.text === "" && !searchInput.activeFocus

                    anchors.verticalCenter: parent.verticalCenter

                    text: "Filter (/)"

                    color: host.cTextDim

                    opacity: 0.7

                    font.family: host.fontUi

                    font.pixelSize: host.fs(12)

                }

            }



            Rectangle {

                visible: host.searchQuery !== ""

                width: 20; height: 20; radius: 10

                color: clrSearchM.containsMouse ? host.glass(host.accent, 0.25) : host.glass(host.cText, 0.08)

                Text {

                    anchors.centerIn: parent

                    text: "\uf00d"

                    font.family: "JetBrainsMono Nerd Font"

                    font.pixelSize: host.fs(9)

                    color: clrSearchM.containsMouse ? host.accent : host.cTextDim

                }

                MouseArea {

                    id: clrSearchM

                    anchors.fill: parent

                    hoverEnabled: true

                    cursorShape: Qt.PointingHandCursor

                    onClicked: {

                        host.searchQuery = ""

                        host.applyFilter()

                        topBarRoot.keyFocusTarget.forceActiveFocus()

                    }

                }

            }

        }

    }



    // Сортировка

    Rectangle {

        width: 72; height: 38; radius: host.r(19)

        color: sortMouse.containsMouse ? host.glass(host.accent, 0.16) : host.glass(host.cSurface, 0.65)

        border.width: 1

        border.color: sortMouse.containsMouse ? host.accent : host.glass(host.cText, 0.08)

        scale: sortMouse.pressed ? 0.94 : ((host.hoverFx && sortMouse.containsMouse) ? 1.04 : 1.0)

        Behavior on color { ColorAnimation { duration: host.dur(140) } }

        Behavior on border.color { ColorAnimation { duration: host.dur(140) } }

        Behavior on scale { NumberAnimation { duration: host.dur(140); easing.type: host.easeEmph; easing.overshoot: host.overshoot } }



        Text {

            anchors.centerIn: parent

            text: host.sortBy.toUpperCase()

            color: sortMouse.containsMouse ? host.accent : host.cText

            font.family: host.fontUi

            font.pixelSize: host.fs(11)

            font.bold: true

        }

        MouseArea {

            id: sortMouse

            anchors.fill: parent

            hoverEnabled: true

            cursorShape: Qt.PointingHandCursor

            onClicked: {

                host.sortBy = host.sortBy === "name" ? "mtime" : (host.sortBy === "mtime" ? "size" : "name")

                host.triggerSfx("シュッ!", false)

                host.loadDirectory(host.currentPath, false, 1, "none")

            }

        }

    }



    // Скрытые файлы (триггер Territory Grid Expansion + строб hidden-файлов)

    Rectangle {

        width: 38; height: 38; radius: host.r(19)

        color: host.showHidden ? host.accent : (hidMouse.containsMouse ? host.glass(host.accent, 0.16) : host.glass(host.cSurface, 0.65))

        border.width: 1

        border.color: host.showHidden ? host.accent : (hidMouse.containsMouse ? host.accent : host.glass(host.cText, 0.08))

        scale: hidMouse.pressed ? 0.92 : ((host.hoverFx && hidMouse.containsMouse) ? 1.05 : 1.0)

        Behavior on color { ColorAnimation { duration: host.dur(150) } }

        Behavior on border.color { ColorAnimation { duration: host.dur(140) } }

        Behavior on scale { NumberAnimation { duration: host.dur(140); easing.type: host.easeEmph; easing.overshoot: host.overshoot } }



        Text {

            anchors.centerIn: parent

            text: host.showHidden ? "\uf06e" : "\uf070"

            color: host.showHidden ? host.onAccent : host.cText

            font.family: "JetBrainsMono Nerd Font"

            font.pixelSize: host.fs(13)

        }

        MouseArea {

            id: hidMouse

            anchors.fill: parent

            hoverEnabled: true

            cursorShape: Qt.PointingHandCursor

            onClicked: {

                host.showHidden = !host.showHidden

                host.loadDirectory(host.currentPath, false, 1, "none")

            }

        }

    }



    // Grid / List

    Rectangle {

        width: 38; height: 38; radius: host.r(19)

        color: viewMouse.containsMouse ? host.glass(host.accent, 0.16) : host.glass(host.cSurface, 0.65)

        border.width: 1

        border.color: viewMouse.containsMouse ? host.accent : host.glass(host.cText, 0.08)

        scale: viewMouse.pressed ? 0.92 : ((host.hoverFx && viewMouse.containsMouse) ? 1.05 : 1.0)

        Behavior on color { ColorAnimation { duration: host.dur(140) } }

        Behavior on border.color { ColorAnimation { duration: host.dur(140) } }

        Behavior on scale { NumberAnimation { duration: host.dur(140); easing.type: host.easeEmph; easing.overshoot: host.overshoot } }



        Text {

            anchors.centerIn: parent

            text: host.gridView ? "\uf03a" : "\uf009"

            color: viewMouse.containsMouse ? host.accent : host.cText

            font.family: "JetBrainsMono Nerd Font"

            font.pixelSize: host.fs(13)

        }

        MouseArea {

            id: viewMouse

            anchors.fill: parent

            hoverEnabled: true

            cursorShape: Qt.PointingHandCursor

            onClicked: {

                host.gridView = !host.gridView

                host.triggerReveal(1)

                host.triggerSfx("バサッ!", false)

            }

        }

    }



    // Открыть в Yazi (Kitty) с портальным зумом

    Rectangle {

        height: 38; width: yaziRow.implicitWidth + 24; radius: host.r(19)

        color: yaziMouse.containsMouse ? host.glass(host.accent, 0.18) : host.glass(host.cSurface, 0.65)

        border.width: 1

        border.color: yaziMouse.containsMouse ? host.accent : host.glass(host.cText, 0.08)

        scale: yaziMouse.pressed ? 0.94 : ((host.hoverFx && yaziMouse.containsMouse) ? 1.04 : 1.0)

        Behavior on color { ColorAnimation { duration: host.dur(140) } }

        Behavior on border.color { ColorAnimation { duration: host.dur(140) } }

        Behavior on scale { NumberAnimation { duration: host.dur(140); easing.type: host.easeEmph; easing.overshoot: host.overshoot } }



        Row {

            id: yaziRow

            anchors.centerIn: parent

            spacing: 6

            Text { anchors.verticalCenter: parent.verticalCenter; text: "\uf120"; color: host.accent; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: host.fs(12) }

            Text { anchors.verticalCenter: parent.verticalCenter; text: "Yazi"; color: host.cText; font.family: host.fontUi; font.pixelSize: host.fs(12); font.weight: Font.Medium }

        }

        MouseArea {

            id: yaziMouse

            anchors.fill: parent

            hoverEnabled: true

            cursorShape: Qt.PointingHandCursor

            onClicked: host.launchExternalWithPortal(["kitty", "-e", "yazi", host.currentPath], "ドン!!")

        }

    }



    // Открыть в Thunar с портальным зумом

    Rectangle {

        height: 38; width: thunarRow.implicitWidth + 24; radius: host.r(19)

        color: thunarMouse.containsMouse ? host.glass(host.accent, 0.18) : host.glass(host.cSurface, 0.65)

        border.width: 1

        border.color: thunarMouse.containsMouse ? host.accent : host.glass(host.cText, 0.08)

        scale: thunarMouse.pressed ? 0.94 : ((host.hoverFx && thunarMouse.containsMouse) ? 1.04 : 1.0)

        Behavior on color { ColorAnimation { duration: host.dur(140) } }

        Behavior on border.color { ColorAnimation { duration: host.dur(140) } }

        Behavior on scale { NumberAnimation { duration: host.dur(140); easing.type: host.easeEmph; easing.overshoot: host.overshoot } }



        Row {

            id: thunarRow

            anchors.centerIn: parent

            spacing: 6

            Text { anchors.verticalCenter: parent.verticalCenter; text: "\uf07c"; color: host.accent; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: host.fs(12) }

            Text { anchors.verticalCenter: parent.verticalCenter; text: "Thunar"; color: host.cText; font.family: host.fontUi; font.pixelSize: host.fs(12); font.weight: Font.Medium }

        }

        MouseArea {

            id: thunarMouse

            anchors.fill: parent

            hoverEnabled: true

            cursorShape: Qt.PointingHandCursor

            onClicked: host.launchExternalWithPortal(["thunar", host.currentPath], "シュッ!")

        }

    }

}

