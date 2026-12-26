import QtQuick
import QtQuick.Layouts
import "../Shared"

RowLayout {
    id: topBarRoot
    required property var host
    required property var keyFocusTarget
    readonly property alias searchInput: searchInput

    Layout.fillWidth: true
    spacing: 8

    component TopIconPill: Rectangle {
        id: pill
        property string iconText: ""
        property bool activeState: false
        property bool enabledState: true
        property bool isAccentHover: true
        signal clicked()

        width: 38; height: 38; radius: topBarRoot.host.r19
        opacity: enabledState ? 1.0 : 0.42
        color: activeState ? topBarRoot.host.accent
             : ((enabledState && pillM.containsMouse) ? topBarRoot.host.cAccent16 : topBarRoot.host.cSurf65)
        border.width: 1
        border.color: (activeState || (enabledState && pillM.containsMouse)) ? topBarRoot.host.accent : topBarRoot.host.cText08
        scale: (enabledState && pillM.pressed) ? 0.92 : ((topBarRoot.host.hoverFx && enabledState && pillM.containsMouse) ? 1.05 : 1.0)
        Behavior on color { enabled: !topBarRoot.host.perfMode; ColorAnimation { duration: topBarRoot.host.dur(140) } }
        Behavior on border.color { enabled: !topBarRoot.host.perfMode; ColorAnimation { duration: topBarRoot.host.dur(140) } }
        Behavior on scale { enabled: !topBarRoot.host.perfMode; NumberAnimation { duration: topBarRoot.host.dur(140); easing.type: topBarRoot.host.easeEmph; easing.overshoot: topBarRoot.host.overshoot } }

        Text {
            anchors.centerIn: parent
            text: pill.iconText
            textFormat: Text.PlainText
            color: pill.activeState ? topBarRoot.host.cOnAccent
                 : ((pill.enabledState && pillM.containsMouse) ? topBarRoot.host.accent : topBarRoot.host.cText)
            font.family: topBarRoot.host.fontMono
            font.pixelSize: topBarRoot.host.fs13
        }
        MouseArea {
            id: pillM
            anchors.fill: parent
            enabled: pill.enabledState
            hoverEnabled: true
            cursorShape: pill.enabledState ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: pill.clicked()
        }
    }

    WindowControls_UI {
        showWindowControls: topBarRoot.host.showWindowControls
        windowClass: "devx-filemanager"
        windowTitle: "File Manager"
        styleModuleId: "file-manager"
        styleModuleTitle: "File Manager"
        isMaximized: topBarRoot.host.winMaximized
        onMinimizeRequested: topBarRoot.host.open = false
        onMaximizeToggled: topBarRoot.host.toggleWinMaximize()
        onCloseRequested: topBarRoot.host.open = false
    }

    TopIconPill {
        iconText: "\uf060"
        enabledState: topBarRoot.host.canGoBack
        onClicked: topBarRoot.host.goBack()
    }

    TopIconPill {
        iconText: "\uf061"
        enabledState: topBarRoot.host.canGoForward
        onClicked: topBarRoot.host.goForward()
    }

    TopIconPill {
        iconText: "\uf062"
        enabledState: topBarRoot.host.parentPath !== ""
        onClicked: topBarRoot.host.loadDirectory(topBarRoot.host.parentPath, true, -1, "push")
    }

    // Вкладки-тома (VOL.01 / VOL.02 / ...) + кнопка «+»
    Rectangle {
        Layout.preferredWidth: Math.min(340, Math.max(132, tabsRow.implicitWidth + 16))
        height: 38
        radius: topBarRoot.host.r19
        color: topBarRoot.host.cSurf58
        border.width: 1
        border.color: topBarRoot.host.cText08
        clip: true

        Flickable {
            id: tabsFlick
            anchors.fill: parent
            anchors.leftMargin: 6
            anchors.rightMargin: 6
            contentWidth: tabsRow.implicitWidth
            contentHeight: height
            clip: true
            flickableDirection: Flickable.HorizontalFlick
            boundsBehavior: Flickable.StopAtBounds
            pixelAligned: true
            interactive: contentWidth > width

            WheelHandler {
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                onWheel: (wheel) => {
                    if (tabsFlick.contentWidth <= tabsFlick.width) return
                    const delta = wheel.angleDelta.y !== 0 ? wheel.angleDelta.y : wheel.angleDelta.x
                    tabsFlick.contentX = Math.max(0, Math.min(tabsFlick.contentWidth - tabsFlick.width, tabsFlick.contentX - delta * 0.5))
                    wheel.accepted = true
                }
            }

            Row {
                id: tabsRow
                anchors.verticalCenter: parent.verticalCenter
                spacing: 5

                Repeater {
                    model: topBarRoot.host.tabs
                    delegate: Rectangle {
                        id: tabPill
                        required property int index
                        required property var modelData
                        readonly property bool isCurrent: index === topBarRoot.host.activeTabIndex
                        readonly property string volNum: topBarRoot.host.pad2(index + 1)
                        readonly property string tabLabel: {
                            const p = (modelData && modelData.path) ? modelData.path : ""
                            if (p === "" || p === topBarRoot.host.homeDir) return "~"
                            if (p === "/") return "/"
                            const parts = p.split("/").filter(s => s.length > 0)
                            return parts.length > 0 ? parts[parts.length - 1] : p
                        }

                        height: 28
                        width: Math.min(138, tabInner.implicitWidth + 16)
                        radius: topBarRoot.host.r14
                        color: isCurrent ? topBarRoot.host.accent
                             : (tabM.containsMouse ? topBarRoot.host.cAccent16 : topBarRoot.host.cText06)
                        border.width: isCurrent ? 0 : 1
                        border.color: tabM.containsMouse ? topBarRoot.host.accent : topBarRoot.host.cText08
                        scale: tabM.pressed ? 0.94 : ((topBarRoot.host.hoverFx && tabM.containsMouse && !isCurrent) ? 1.03 : 1.0)
                        Behavior on color { enabled: !topBarRoot.host.perfMode; ColorAnimation { duration: topBarRoot.host.dur(140) } }
                        Behavior on scale { enabled: !topBarRoot.host.perfMode; NumberAnimation { duration: topBarRoot.host.dur(130); easing.type: topBarRoot.host.easeEmph } }

                        Row {
                            id: tabInner
                            anchors.centerIn: parent
                            spacing: 5

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "V" + tabPill.volNum
                                textFormat: Text.PlainText
                                color: tabPill.isCurrent ? topBarRoot.host.cOnAccent : topBarRoot.host.accent
                                font.family: topBarRoot.host.fontMono
                                font.pixelSize: topBarRoot.host.fs9
                                font.bold: true
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                width: Math.min(implicitWidth, 62)
                                elide: Text.ElideRight
                                text: tabPill.tabLabel
                                textFormat: Text.PlainText
                                color: tabPill.isCurrent ? topBarRoot.host.cOnAccent : topBarRoot.host.cText
                                font.family: topBarRoot.host.fontUi
                                font.pixelSize: topBarRoot.host.fs11
                                font.weight: tabPill.isCurrent ? Font.Bold : Font.Medium
                            }
                            Rectangle {
                                visible: topBarRoot.host.tabs.length > 1
                                anchors.verticalCenter: parent.verticalCenter
                                width: 16; height: 16; radius: 8
                                color: closeTabM.containsMouse
                                       ? (tabPill.isCurrent ? Qt.rgba(0, 0, 0, 0.22) : topBarRoot.host.cDanger22)
                                       : "transparent"
                                Text {
                                    anchors.centerIn: parent
                                    text: "\uf00d"
                                    textFormat: Text.PlainText
                                    color: closeTabM.containsMouse
                                           ? (tabPill.isCurrent ? topBarRoot.host.cOnAccent : topBarRoot.host.cDanger)
                                           : (tabPill.isCurrent ? topBarRoot.host.cOnAccent : topBarRoot.host.cTextDim)
                                    font.family: topBarRoot.host.fontMono
                                    font.pixelSize: topBarRoot.host.fs8
                                }
                                MouseArea {
                                    id: closeTabM
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: (mouse) => {
                                        mouse.accepted = true
                                        topBarRoot.host.closeTab(tabPill.index)
                                    }
                                }
                            }
                        }

                        MouseArea {
                            id: tabM
                            anchors.fill: parent
                            z: -1
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                            cursorShape: Qt.PointingHandCursor
                            onClicked: (mouse) => {
                                if (mouse.button === Qt.MiddleButton) topBarRoot.host.closeTab(tabPill.index)
                                else topBarRoot.host.switchToTab(tabPill.index)
                            }
                        }
                    }
                }

                Rectangle {
                    width: 28; height: 28; radius: topBarRoot.host.r14
                    color: addTabM.containsMouse ? topBarRoot.host.cAccent18 : topBarRoot.host.cText06
                    border.width: 1
                    border.color: addTabM.containsMouse ? topBarRoot.host.accent : topBarRoot.host.cText08
                    scale: addTabM.pressed ? 0.90 : ((topBarRoot.host.hoverFx && addTabM.containsMouse) ? 1.05 : 1.0)
                    Behavior on color { enabled: !topBarRoot.host.perfMode; ColorAnimation { duration: topBarRoot.host.dur(140) } }
                    Behavior on scale { enabled: !topBarRoot.host.perfMode; NumberAnimation { duration: topBarRoot.host.dur(130); easing.type: topBarRoot.host.easeEmph } }

                    Text {
                        anchors.centerIn: parent
                        text: "\uf067"
                        textFormat: Text.PlainText
                        color: addTabM.containsMouse ? topBarRoot.host.accent : topBarRoot.host.cText
                        font.family: topBarRoot.host.fontMono
                        font.pixelSize: topBarRoot.host.fs10
                    }
                    MouseArea {
                        id: addTabM
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: topBarRoot.host.newTab()
                    }
                }
            }
        }
    }

    // Хлебные крошки пути
    Rectangle {
        Layout.fillWidth: true
        height: 38
        radius: topBarRoot.host.r19
        color: topBarRoot.host.cSurf58
        border.width: 1
        border.color: topBarRoot.host.cText08
        clip: true

        Flickable {
            id: crumbsFlick
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            contentWidth: crumbsRow.implicitWidth
            contentHeight: height
            clip: true
            flickableDirection: Flickable.HorizontalFlick
            boundsBehavior: Flickable.StopAtBounds
            pixelAligned: true
            interactive: contentWidth > width
            onContentWidthChanged: {
                if (contentWidth > width) contentX = contentWidth - width
            }

            Row {
                id: crumbsRow
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4

                Repeater {
                    model: topBarRoot.host.pathSegs
                    delegate: Row {
                        id: crumbItem
                        required property int index
                        required property var modelData
                        spacing: 4
                        readonly property bool isLast: index === topBarRoot.host.pathSegs.length - 1

                        Text {
                            visible: crumbItem.index > 0
                            anchors.verticalCenter: parent.verticalCenter
                            text: "\uf105"
                            textFormat: Text.PlainText
                            color: topBarRoot.host.cTextDim
                            font.family: topBarRoot.host.fontMono
                            font.pixelSize: topBarRoot.host.fs10
                            opacity: 0.65
                        }
                        Rectangle {
                            height: 26
                            width: crumbLbl.implicitWidth + 16
                            radius: topBarRoot.host.r12
                            color: crumbItem.isLast ? topBarRoot.host.cAccent18
                                 : (crumbM.containsMouse ? topBarRoot.host.cText10 : "transparent")
                            Behavior on color { enabled: !topBarRoot.host.perfMode; ColorAnimation { duration: topBarRoot.host.dur(130) } }

                            Text {
                                id: crumbLbl
                                anchors.centerIn: parent
                                text: crumbItem.modelData.label
                                textFormat: Text.PlainText
                                color: crumbItem.isLast ? topBarRoot.host.accent : topBarRoot.host.cText
                                font.family: topBarRoot.host.fontUi
                                font.pixelSize: topBarRoot.host.fs12
                                font.weight: crumbItem.isLast ? Font.Bold : Font.Medium
                            }
                            MouseArea {
                                id: crumbM
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (!crumbItem.isLast) {
                                        topBarRoot.host.searchQuery = ""
                                        topBarRoot.host.loadDirectory(crumbItem.modelData.path, true, -1, "push")
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // Поиск / фильтр (55ms debounce на больших папках)
    Timer {
        id: searchDebounceTimer
        interval: 55
        repeat: false
        onTriggered: topBarRoot.host.applyFilter()
    }

    Rectangle {
        Layout.preferredWidth: 185
        height: 38
        radius: topBarRoot.host.r19
        color: topBarRoot.host.cSurf65
        border.width: searchInput.activeFocus ? 2 : 1
        border.color: searchInput.activeFocus ? topBarRoot.host.accent : topBarRoot.host.cText08
        Behavior on border.color { enabled: !topBarRoot.host.perfMode; ColorAnimation { duration: topBarRoot.host.dur(140) } }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: 10
            spacing: 6

            Text {
                text: "\uf002"
                textFormat: Text.PlainText
                color: searchInput.activeFocus ? topBarRoot.host.accent : topBarRoot.host.cTextDim
                font.family: topBarRoot.host.fontMono
                font.pixelSize: topBarRoot.host.fs11
            }

            TextInput {
                id: searchInput
                Layout.fillWidth: true
                text: topBarRoot.host.searchQuery
                color: topBarRoot.host.cText
                font.family: topBarRoot.host.fontUi
                font.pixelSize: topBarRoot.host.fs12
                selectionColor: topBarRoot.host.accent
                selectedTextColor: topBarRoot.host.cOnAccent
                selectByMouse: true
                clip: true

                onActiveFocusChanged: {
                    if (activeFocus) topBarRoot.host.triggerTerritoryExpansion("TERRITORY // SEARCH", "領域展開!")
                }
                onTextChanged: {
                    if (topBarRoot.host._restoringTab) return
                    if (topBarRoot.host.searchQuery !== text) {
                        topBarRoot.host.searchQuery = text
                        if (topBarRoot.host.allItems.length > 80) searchDebounceTimer.restart()
                        else { searchDebounceTimer.stop(); topBarRoot.host.applyFilter() }
                    }
                }
                Keys.onPressed: (event) => {
                    if (topBarRoot.host.handleNavAndTabShortcut(event)) return

                    if (event.key === Qt.Key_F2) {
                        topBarRoot.host.startAction("rename"); event.accepted = true
                    } else if (event.key === Qt.Key_Down) {
                        if (topBarRoot.host.selectedIndex < topBarRoot.host.filteredItems.length - 1) {
                            topBarRoot.host.selectedIndex++
                            topBarRoot.host.schedulePreview()
                        }
                        event.accepted = true
                    } else if (event.key === Qt.Key_Up) {
                        if (topBarRoot.host.selectedIndex > 0) {
                            topBarRoot.host.selectedIndex--
                            topBarRoot.host.schedulePreview()
                        }
                        event.accepted = true
                    } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                        if (topBarRoot.host.actionMode === "trash") topBarRoot.host.commitAction()
                        else topBarRoot.host.activateItem(topBarRoot.host.selectedItem)
                        event.accepted = true
                    } else if (event.key === Qt.Key_Escape) {
                        if (topBarRoot.host.actionMode !== "") {
                            topBarRoot.host.actionMode = ""
                        } else if (topBarRoot.host.searchQuery !== "") {
                            topBarRoot.host.searchQuery = ""
                            searchDebounceTimer.stop()
                            topBarRoot.host.applyFilter()
                        }
                        if (topBarRoot.keyFocusTarget) topBarRoot.keyFocusTarget.forceActiveFocus()
                        event.accepted = true
                    }
                }

                Text {
                    visible: searchInput.text === "" && !searchInput.activeFocus
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Filter (/)"
                    textFormat: Text.PlainText
                    color: topBarRoot.host.cTextDim
                    opacity: 0.7
                    font.family: topBarRoot.host.fontUi
                    font.pixelSize: topBarRoot.host.fs12
                }
            }

            Rectangle {
                visible: topBarRoot.host.searchQuery !== ""
                width: 20; height: 20; radius: 10
                color: clrSearchM.containsMouse ? topBarRoot.host.cAccent25 : topBarRoot.host.cText08
                Text {
                    anchors.centerIn: parent
                    text: "\uf00d"
                    textFormat: Text.PlainText
                    font.family: topBarRoot.host.fontMono
                    font.pixelSize: topBarRoot.host.fs9
                    color: clrSearchM.containsMouse ? topBarRoot.host.accent : topBarRoot.host.cTextDim
                }
                MouseArea {
                    id: clrSearchM
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        topBarRoot.host.searchQuery = ""
                        searchDebounceTimer.stop()
                        topBarRoot.host.applyFilter()
                        if (topBarRoot.keyFocusTarget) topBarRoot.keyFocusTarget.forceActiveFocus()
                    }
                }
            }
        }
    }

    // Сортировка
    Rectangle {
        width: 72; height: 38; radius: topBarRoot.host.r19
        color: sortMouse.containsMouse ? topBarRoot.host.cAccent16 : topBarRoot.host.cSurf65
        border.width: 1
        border.color: sortMouse.containsMouse ? topBarRoot.host.accent : topBarRoot.host.cText08
        scale: sortMouse.pressed ? 0.94 : ((topBarRoot.host.hoverFx && sortMouse.containsMouse) ? 1.04 : 1.0)
        Behavior on color { enabled: !topBarRoot.host.perfMode; ColorAnimation { duration: topBarRoot.host.dur(140) } }
        Behavior on border.color { enabled: !topBarRoot.host.perfMode; ColorAnimation { duration: topBarRoot.host.dur(140) } }
        Behavior on scale { enabled: !topBarRoot.host.perfMode; NumberAnimation { duration: topBarRoot.host.dur(140); easing.type: topBarRoot.host.easeEmph; easing.overshoot: topBarRoot.host.overshoot } }

        Text {
            anchors.centerIn: parent
            text: topBarRoot.host.sortBy.toUpperCase()
            textFormat: Text.PlainText
            color: sortMouse.containsMouse ? topBarRoot.host.accent : topBarRoot.host.cText
            font.family: topBarRoot.host.fontUi
            font.pixelSize: topBarRoot.host.fs11
            font.bold: true
        }
        MouseArea {
            id: sortMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                topBarRoot.host.sortBy = topBarRoot.host.sortBy === "name" ? "mtime" : (topBarRoot.host.sortBy === "mtime" ? "size" : "name")
                topBarRoot.host.triggerSfx("シュッ!", false)
                topBarRoot.host.loadDirectory(topBarRoot.host.currentPath, false, 1, "none")
            }
        }
    }

    // Скрытые файлы
    TopIconPill {
        iconText: topBarRoot.host.showHidden ? "\uf06e" : "\uf070"
        activeState: topBarRoot.host.showHidden
        onClicked: {
            topBarRoot.host.showHidden = !topBarRoot.host.showHidden
            topBarRoot.host.loadDirectory(topBarRoot.host.currentPath, false, 1, "none")
        }
    }

    // Grid / List
    TopIconPill {
        iconText: topBarRoot.host.gridView ? "\uf03a" : "\uf009"
        onClicked: {
            topBarRoot.host.gridView = !topBarRoot.host.gridView
            topBarRoot.host.triggerReveal(1)
            topBarRoot.host.triggerSfx("バサッ!", false)
        }
    }

    // Yazi
    Rectangle {
        height: 38; width: yaziRow.implicitWidth + 24; radius: topBarRoot.host.r19
        color: yaziMouse.containsMouse ? topBarRoot.host.cAccent18 : topBarRoot.host.cSurf65
        border.width: 1
        border.color: yaziMouse.containsMouse ? topBarRoot.host.accent : topBarRoot.host.cText08
        scale: yaziMouse.pressed ? 0.94 : ((topBarRoot.host.hoverFx && yaziMouse.containsMouse) ? 1.04 : 1.0)
        Behavior on color { enabled: !topBarRoot.host.perfMode; ColorAnimation { duration: topBarRoot.host.dur(140) } }
        Behavior on border.color { enabled: !topBarRoot.host.perfMode; ColorAnimation { duration: topBarRoot.host.dur(140) } }
        Behavior on scale { enabled: !topBarRoot.host.perfMode; NumberAnimation { duration: topBarRoot.host.dur(140); easing.type: topBarRoot.host.easeEmph; easing.overshoot: topBarRoot.host.overshoot } }

        Row {
            id: yaziRow
            anchors.centerIn: parent
            spacing: 6
            Text { anchors.verticalCenter: parent.verticalCenter; text: "\uf120"; textFormat: Text.PlainText; color: topBarRoot.host.accent; font.family: topBarRoot.host.fontMono; font.pixelSize: topBarRoot.host.fs12 }
            Text { anchors.verticalCenter: parent.verticalCenter; text: "Yazi"; textFormat: Text.PlainText; color: topBarRoot.host.cText; font.family: topBarRoot.host.fontUi; font.pixelSize: topBarRoot.host.fs12; font.weight: Font.Medium }
        }
        MouseArea {
            id: yaziMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: topBarRoot.host.launchExternalWithPortal(["kitty", "-e", "yazi", topBarRoot.host.currentPath], "ドン!!")
        }
    }

    // Thunar
    Rectangle {
        height: 38; width: thunarRow.implicitWidth + 24; radius: topBarRoot.host.r19
        color: thunarMouse.containsMouse ? topBarRoot.host.cAccent18 : topBarRoot.host.cSurf65
        border.width: 1
        border.color: thunarMouse.containsMouse ? topBarRoot.host.accent : topBarRoot.host.cText08
        scale: thunarMouse.pressed ? 0.94 : ((topBarRoot.host.hoverFx && thunarMouse.containsMouse) ? 1.04 : 1.0)
        Behavior on color { enabled: !topBarRoot.host.perfMode; ColorAnimation { duration: topBarRoot.host.dur(140) } }
        Behavior on border.color { enabled: !topBarRoot.host.perfMode; ColorAnimation { duration: topBarRoot.host.dur(140) } }
        Behavior on scale { enabled: !topBarRoot.host.perfMode; NumberAnimation { duration: topBarRoot.host.dur(140); easing.type: topBarRoot.host.easeEmph; easing.overshoot: topBarRoot.host.overshoot } }

        Row {
            id: thunarRow
            anchors.centerIn: parent
            spacing: 6
            Text { anchors.verticalCenter: parent.verticalCenter; text: "\uf07c"; textFormat: Text.PlainText; color: topBarRoot.host.accent; font.family: topBarRoot.host.fontMono; font.pixelSize: topBarRoot.host.fs12 }
            Text { anchors.verticalCenter: parent.verticalCenter; text: "Thunar"; textFormat: Text.PlainText; color: topBarRoot.host.cText; font.family: topBarRoot.host.fontUi; font.pixelSize: topBarRoot.host.fs12; font.weight: Font.Medium }
        }
        MouseArea {
            id: thunarMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: topBarRoot.host.launchExternalWithPortal(["thunar", topBarRoot.host.currentPath], "シュッ!")
        }
    }
}
