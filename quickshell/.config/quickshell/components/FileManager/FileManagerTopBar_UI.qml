// =========================================================================
// [UI] DEVX FILE MANAGER — TOP NAVIGATION, BREADCRUMBS & SEARCH BAR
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
    readonly property var root: host
    property var keyFocusTarget: null
    property alias searchInput: searchInput
                    Layout.fillWidth: true
                    spacing: 8

                    // Кнопка Назад / Вверх
                    Rectangle {
                        width: 38; height: 38; radius: root.r(19)
                        color: upMouse.containsMouse ? root.glass(root.accent, 0.16) : root.glass(root.cSurface, 0.65)
                        border.width: 1
                        border.color: upMouse.containsMouse ? root.accent : root.glass(root.cText, 0.08)
                        scale: upMouse.pressed ? 0.92 : ((root.hoverFx && upMouse.containsMouse && root.parentPath !== "") ? 1.05 : 1.0)
                        Behavior on color { ColorAnimation { duration: root.dur(140) } }
                        Behavior on border.color { ColorAnimation { duration: root.dur(140) } }
                        Behavior on scale { NumberAnimation { duration: root.dur(140); easing.type: root.easeEmph; easing.overshoot: root.overshoot } }

                        Text {
                            anchors.centerIn: parent
                            text: "\uf062"
                            color: root.parentPath !== "" ? root.cText : root.cTextDim
                            opacity: root.parentPath !== "" ? 1.0 : 0.45
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: root.fs(13)
                        }
                        MouseArea {
                            id: upMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: root.parentPath !== "" ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: if (root.parentPath !== "") root.loadDirectory(root.parentPath, true, -1)
                        }
                    }

                    // Интерактивные хлебные крошки пути + колонтитул манги VOL.01 // P.XX
                    Rectangle {
                        Layout.fillWidth: true
                        height: 38
                        radius: root.r(19)
                        color: root.glass(root.cSurface, 0.65)
                        border.width: 1
                        border.color: root.glass(root.cText, 0.08)
                        clip: true

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            spacing: 6

                            Row {
                                Layout.fillWidth: true
                                spacing: 2
                                clip: true

                                Repeater {
                                    model: root.pathSegs
                                    delegate: Row {
                                        required property var modelData
                                        required property int index
                                        spacing: 2

                                        Text {
                                            visible: index > 0
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: "›"
                                            color: root.cTextDim
                                            font.family: root.fontUi
                                            font.pixelSize: root.fs(13)
                                        }

                                        Rectangle {
                                            height: 26
                                            width: segText.implicitWidth + 16
                                            radius: root.r(13)
                                            anchors.verticalCenter: parent.verticalCenter
                                            color: segMouse.containsMouse ? root.glass(root.accent, 0.18)
                                                 : (modelData.path === root.currentPath ? root.glass(root.accent, 0.14) : "transparent")
                                            scale: segMouse.pressed ? 0.94 : ((root.hoverFx && segMouse.containsMouse) ? 1.03 : 1.0)
                                            Behavior on color { ColorAnimation { duration: root.dur(130) } }
                                            Behavior on scale { NumberAnimation { duration: root.dur(130); easing.type: root.easeEmph; easing.overshoot: root.overshoot } }

                                            Text {
                                                id: segText
                                                anchors.centerIn: parent
                                                width: parent.width - 8
                                                horizontalAlignment: Text.AlignHCenter
                                                elide: Text.ElideRight
                                                text: modelData.label
                                                color: (segMouse.containsMouse || modelData.path === root.currentPath) ? root.accent : root.cText
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: root.fs(12)
                                                font.bold: modelData.path === root.currentPath
                                                Behavior on color { ColorAnimation { duration: root.dur(130) } }
                                            }

                                            MouseArea {
                                                id: segMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    root.searchQuery = ""
                                                    root.loadDirectory(modelData.path, true, -1)
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            Rectangle {
                                width: mangaVolTxt.implicitWidth + 14
                                height: 22
                                radius: root.r(10)
                                color: root.glass(root.accent, 0.12)
                                border.width: 1
                                border.color: root.glass(root.accent, 0.35)

                                Text {
                                    id: mangaVolTxt
                                    anchors.centerIn: parent
                                    text: "VOL.01 // P." + root.pad2(Math.max(0, root.selectedIndex + 1)) + "/" + root.pad2(root.filteredItems.length)
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: root.fs(9)
                                    font.bold: true
                                    color: root.accent
                                }
                            }
                        }
                    }

                    // Поиск / фильтр (триггер Territory Grid Expansion при activeFocus)
                    Rectangle {
                        id: searchCapsule
                        Layout.preferredWidth: (searchInput.activeFocus || root.searchQuery !== "") ? 245 : 195
                        height: 38
                        radius: root.r(19)
                        color: root.glass(root.cSurface, 0.72)
                        border.width: searchInput.activeFocus ? 2 : 1
                        border.color: searchInput.activeFocus ? root.accent : root.glass(root.cText, 0.08)
                        Behavior on Layout.preferredWidth { NumberAnimation { duration: root.dur(210); easing.type: root.easeStd } }
                        Behavior on border.color { ColorAnimation { duration: root.dur(150) } }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 10
                            spacing: 6

                            Text {
                                text: "\uf002"
                                color: searchInput.activeFocus ? root.accent : root.cTextDim
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: root.fs(12)
                            }
                            TextInput {
                                id: searchInput
                                Layout.fillWidth: true
                                color: root.cText
                                font.family: root.fontUi
                                font.pixelSize: root.fs(12)
                                clip: true
                                text: root.searchQuery
                                onActiveFocusChanged: {
                                    if (activeFocus) {
                                        root.triggerTerritoryExpansion("TERRITORY // SEARCH", "領域展開!")
                                    }
                                }
                                onTextChanged: {
                                    root.searchQuery = text
                                    root.applyFilter()
                                }
                                Keys.onPressed: (event) => {
                                    if (event.key === Qt.Key_Delete) {
                                        root.startAction("trash")
                                        event.accepted = true
                                    } else if (event.key === Qt.Key_F2) {
                                        root.startAction("rename")
                                        event.accepted = true
                                    } else if (event.key === Qt.Key_Down) {
                                        if (root.selectedIndex < root.filteredItems.length - 1) {
                                            root.selectedIndex++
                                            root.schedulePreview()
                                        }
                                        event.accepted = true
                                    } else if (event.key === Qt.Key_Up) {
                                        if (root.selectedIndex > 0) {
                                            root.selectedIndex--
                                            root.schedulePreview()
                                        }
                                        event.accepted = true
                                    } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                        if (root.actionMode === "trash") root.commitAction()
                                        else root.activateItem(root.selectedItem)
                                        event.accepted = true
                                    } else if (event.key === Qt.Key_Escape) {
                                        if (root.actionMode !== "") {
                                            root.actionMode = ""
                                        } else if (root.searchQuery !== "") {
                                            searchInput.text = ""
                                            root.searchQuery = ""
                                            root.applyFilter()
                                        }
                                        topBarRoot.keyFocusTarget.forceActiveFocus()
                                        event.accepted = true
                                    }
                                }

                                Text {
                                    visible: searchInput.text === "" && !searchInput.activeFocus
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "Filter (/)"
                                    color: root.cTextDim
                                    opacity: 0.7
                                    font.family: root.fontUi
                                    font.pixelSize: root.fs(12)
                                }
                            }

                            Rectangle {
                                visible: root.searchQuery !== ""
                                width: 20; height: 20; radius: 10
                                color: clrSearchM.containsMouse ? root.glass(root.accent, 0.25) : root.glass(root.cText, 0.08)
                                Text {
                                    anchors.centerIn: parent
                                    text: "\uf00d"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: root.fs(9)
                                    color: clrSearchM.containsMouse ? root.accent : root.cTextDim
                                }
                                MouseArea {
                                    id: clrSearchM
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        searchInput.text = ""
                                        root.searchQuery = ""
                                        root.applyFilter()
                                        topBarRoot.keyFocusTarget.forceActiveFocus()
                                    }
                                }
                            }
                        }
                    }

                    // Сортировка
                    Rectangle {
                        width: 72; height: 38; radius: root.r(19)
                        color: sortMouse.containsMouse ? root.glass(root.accent, 0.16) : root.glass(root.cSurface, 0.65)
                        border.width: 1
                        border.color: sortMouse.containsMouse ? root.accent : root.glass(root.cText, 0.08)
                        scale: sortMouse.pressed ? 0.94 : ((root.hoverFx && sortMouse.containsMouse) ? 1.04 : 1.0)
                        Behavior on color { ColorAnimation { duration: root.dur(140) } }
                        Behavior on border.color { ColorAnimation { duration: root.dur(140) } }
                        Behavior on scale { NumberAnimation { duration: root.dur(140); easing.type: root.easeEmph; easing.overshoot: root.overshoot } }

                        Text {
                            anchors.centerIn: parent
                            text: root.sortBy.toUpperCase()
                            color: sortMouse.containsMouse ? root.accent : root.cText
                            font.family: root.fontUi
                            font.pixelSize: root.fs(11)
                            font.bold: true
                        }
                        MouseArea {
                            id: sortMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.sortBy = root.sortBy === "name" ? "mtime" : (root.sortBy === "mtime" ? "size" : "name")
                                root.triggerSfx("シュッ!", false)
                                root.loadDirectory(root.currentPath, false)
                            }
                        }
                    }

                    // Скрытые файлы (триггер Territory Grid Expansion + строб hidden-файлов)
                    Rectangle {
                        width: 38; height: 38; radius: root.r(19)
                        color: root.showHidden ? root.accent : (hidMouse.containsMouse ? root.glass(root.accent, 0.16) : root.glass(root.cSurface, 0.65))
                        border.width: 1
                        border.color: root.showHidden ? root.accent : (hidMouse.containsMouse ? root.accent : root.glass(root.cText, 0.08))
                        scale: hidMouse.pressed ? 0.92 : ((root.hoverFx && hidMouse.containsMouse) ? 1.05 : 1.0)
                        Behavior on color { ColorAnimation { duration: root.dur(150) } }
                        Behavior on border.color { ColorAnimation { duration: root.dur(140) } }
                        Behavior on scale { NumberAnimation { duration: root.dur(140); easing.type: root.easeEmph; easing.overshoot: root.overshoot } }

                        Text {
                            anchors.centerIn: parent
                            text: root.showHidden ? "\uf06e" : "\uf070"
                            color: root.showHidden ? root.onAccent : root.cText
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: root.fs(13)
                        }
                        MouseArea {
                            id: hidMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.showHidden = !root.showHidden
                                root.loadDirectory(root.currentPath, false)
                            }
                        }
                    }

                    // Grid / List
                    Rectangle {
                        width: 38; height: 38; radius: root.r(19)
                        color: viewMouse.containsMouse ? root.glass(root.accent, 0.16) : root.glass(root.cSurface, 0.65)
                        border.width: 1
                        border.color: viewMouse.containsMouse ? root.accent : root.glass(root.cText, 0.08)
                        scale: viewMouse.pressed ? 0.92 : ((root.hoverFx && viewMouse.containsMouse) ? 1.05 : 1.0)
                        Behavior on color { ColorAnimation { duration: root.dur(140) } }
                        Behavior on border.color { ColorAnimation { duration: root.dur(140) } }
                        Behavior on scale { NumberAnimation { duration: root.dur(140); easing.type: root.easeEmph; easing.overshoot: root.overshoot } }

                        Text {
                            anchors.centerIn: parent
                            text: root.gridView ? "\uf03a" : "\uf009"
                            color: viewMouse.containsMouse ? root.accent : root.cText
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: root.fs(13)
                        }
                        MouseArea {
                            id: viewMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.gridView = !root.gridView
                                root.triggerReveal(1)
                                root.triggerSfx("バサッ!", false)
                            }
                        }
                    }

                    // Открыть в Yazi (Kitty) с портальным зумом
                    Rectangle {
                        height: 38; width: yaziRow.implicitWidth + 24; radius: root.r(19)
                        color: yaziMouse.containsMouse ? root.glass(root.accent, 0.18) : root.glass(root.cSurface, 0.65)
                        border.width: 1
                        border.color: yaziMouse.containsMouse ? root.accent : root.glass(root.cText, 0.08)
                        scale: yaziMouse.pressed ? 0.94 : ((root.hoverFx && yaziMouse.containsMouse) ? 1.04 : 1.0)
                        Behavior on color { ColorAnimation { duration: root.dur(140) } }
                        Behavior on border.color { ColorAnimation { duration: root.dur(140) } }
                        Behavior on scale { NumberAnimation { duration: root.dur(140); easing.type: root.easeEmph; easing.overshoot: root.overshoot } }

                        Row {
                            id: yaziRow
                            anchors.centerIn: parent
                            spacing: 6
                            Text { anchors.verticalCenter: parent.verticalCenter; text: "\uf120"; color: root.accent; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: root.fs(12) }
                            Text { anchors.verticalCenter: parent.verticalCenter; text: "Yazi"; color: root.cText; font.family: root.fontUi; font.pixelSize: root.fs(12); font.weight: Font.Medium }
                        }
                        MouseArea {
                            id: yaziMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.launchExternalWithPortal(["kitty", "-e", "yazi", root.currentPath], "ドン!!")
                        }
                    }

                    // Открыть в Thunar с портальным зумом
                    Rectangle {
                        height: 38; width: thunarRow.implicitWidth + 24; radius: root.r(19)
                        color: thunarMouse.containsMouse ? root.glass(root.accent, 0.18) : root.glass(root.cSurface, 0.65)
                        border.width: 1
                        border.color: thunarMouse.containsMouse ? root.accent : root.glass(root.cText, 0.08)
                        scale: thunarMouse.pressed ? 0.94 : ((root.hoverFx && thunarMouse.containsMouse) ? 1.04 : 1.0)
                        Behavior on color { ColorAnimation { duration: root.dur(140) } }
                        Behavior on border.color { ColorAnimation { duration: root.dur(140) } }
                        Behavior on scale { NumberAnimation { duration: root.dur(140); easing.type: root.easeEmph; easing.overshoot: root.overshoot } }

                        Row {
                            id: thunarRow
                            anchors.centerIn: parent
                            spacing: 6
                            Text { anchors.verticalCenter: parent.verticalCenter; text: "\uf07c"; color: root.accent; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: root.fs(12) }
                            Text { anchors.verticalCenter: parent.verticalCenter; text: "Thunar"; color: root.cText; font.family: root.fontUi; font.pixelSize: root.fs(12); font.weight: Font.Medium }
                        }
                        MouseArea {
                            id: thunarMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.launchExternalWithPortal(["thunar", root.currentPath], "シュッ!")
                        }
                    }

                    // Кнопка закрытия окна
                    Rectangle {
                        width: 38; height: 38; radius: root.r(19)
                        color: closeMouse.containsMouse ? root.glass(root.cDanger, 0.22) : root.glass(root.cSurface, 0.65)
                        border.width: 1
                        border.color: closeMouse.containsMouse ? root.cDanger : root.glass(root.cText, 0.08)
                        scale: closeMouse.pressed ? 0.92 : ((root.hoverFx && closeMouse.containsMouse) ? 1.05 : 1.0)
                        Behavior on color { ColorAnimation { duration: root.dur(140) } }
                        Behavior on border.color { ColorAnimation { duration: root.dur(140) } }
                        Behavior on scale { NumberAnimation { duration: root.dur(140); easing.type: root.easeEmph; easing.overshoot: root.overshoot } }

                        Text {
                            anchors.centerIn: parent
                            text: "\uf00d"
                            color: closeMouse.containsMouse ? root.cDanger : root.cText
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: root.fs(13)
                        }
                        MouseArea {
                            id: closeMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.open = false
                        }
                    }
                }

