// =========================================================================
// [UI] DEVX FASTFETCH — TOP CONTROL, SEARCH & FILTER BAR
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
    required property var host
    readonly property var root: host
    property var keyScopeRef: null
    readonly property var keyScope: keyScopeRef
    property alias searchBox: searchBox
                        Layout.fillWidth: true
                        spacing: 8

                        // Заголовок + счётчик
                        Rectangle {
                            Layout.preferredWidth: titleRow.implicitWidth + 24
                            Layout.preferredHeight: 38
                            radius: root.r(19)
                            color: root.glass(root.accent, 0.15)
                            border.width: 1
                            border.color: root.glass(root.accent, 0.35)

                            Row {
                                id: titleRow
                                anchors.centerIn: parent
                                spacing: 8

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "\uf120"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: root.fs(13)
                                    color: root.accent
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "Fastfetch Stage"
                                    font.family: root.fontUi
                                    font.pixelSize: root.fs(12)
                                    font.bold: true
                                    color: root.cText
                                }

                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: countTxt.implicitWidth + 12
                                    height: 20
                                    radius: root.r(10)
                                    color: root.accent
                                    Text {
                                        id: countTxt
                                        anchors.centerIn: parent
                                        text: root.filteredLogos.length
                                        font.family: root.fontUi
                                        font.pixelSize: root.fs(10)
                                        font.bold: true
                                        color: root.onAccent
                                    }
                                }
                            }
                        }

                        // Единая капсула вкладок All / Static / Animated со скользящим индикатором
                        Rectangle {
                            id: filterPill
                            readonly property var tabs: [
                                { id: "all",    label: "All",      icon: "" },
                                { id: "static", label: "Static",   icon: "\uf03e" },
                                { id: "anim",   label: "Animated", icon: "\uf03d" }
                            ]
                            readonly property int activeTabIndex: root.filterMode === "static" ? 1 : (root.filterMode === "anim" ? 2 : 0)

                            Layout.preferredWidth: tabsRow.implicitWidth + 8
                            Layout.preferredHeight: 38
                            radius: root.r(19)
                            color: root.glass(root.cSurface, 0.65)
                            border.width: 1
                            border.color: root.glass(root.cText, 0.08)

                            Rectangle {
                                id: slidingTabBg
                                y: 4
                                height: 30
                                radius: root.r(15)
                                color: root.accent
                                x: 4 + filterPill.activeTabIndex * 84
                                width: 82

                                Behavior on x {
                                    enabled: !root.perfMode && root.durMul > 0
                                    SpringAnimation { spring: 5.5; damping: 0.36; mass: 0.55 }
                                }
                            }

                            Row {
                                id: tabsRow
                                anchors.centerIn: parent
                                spacing: 2

                                Repeater {
                                    model: filterPill.tabs
                                    delegate: Item {
                                        required property var modelData
                                        required property int index
                                        readonly property bool active: root.filterMode === modelData.id
                                        width: 82
                                        height: 30

                                        Row {
                                            anchors.centerIn: parent
                                            spacing: 5
                                            Text {
                                                visible: modelData.icon !== ""
                                                anchors.verticalCenter: parent.verticalCenter
                                                text: modelData.icon
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: root.fs(10)
                                                color: active ? root.onAccent : root.cTextDim
                                            }
                                            Text {
                                                anchors.verticalCenter: parent.verticalCenter
                                                text: modelData.label
                                                font.family: root.fontUi
                                                font.pixelSize: root.fs(11)
                                                font.bold: active
                                                color: active ? root.onAccent : root.cText
                                            }
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                root.filterMode = modelData.id
                                                root.selectedIdx = 0
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // Поиск по коллекции
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 38
                            radius: root.r(19)
                            color: root.glass(root.cSurface, 0.72)
                            border.width: searchBox.activeFocus ? 1.5 : 1
                            border.color: searchBox.activeFocus ? root.accent : root.glass(root.cText, 0.08)
                            Behavior on border.color { ColorAnimation { duration: root.dur(140) } }

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 14
                                anchors.rightMargin: 10
                                spacing: 8

                                Text {
                                    text: "\uf002"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: root.fs(12)
                                    color: searchBox.activeFocus ? root.accent : root.cTextDim
                                }

                                TextInput {
                                    id: searchBox
                                    Layout.fillWidth: true
                                    focus: true
                                    text: root.searchQuery
                                    font.family: root.fontUi
                                    font.pixelSize: root.fs(12)
                                    color: root.cText
                                    clip: true
                                    onTextChanged: root.searchQuery = text

                                    Text {
                                        anchors.fill: parent
                                        verticalAlignment: Text.AlignVCenter
                                        text: "Filter logos (/)"
                                        font.family: root.fontUi
                                        font.pixelSize: root.fs(12)
                                        color: root.cTextDim
                                        opacity: 0.7
                                        visible: searchBox.text === ""
                                    }

                                    Keys.onPressed: (event) => {
                                        root.handleGlobalKey(event, true)
                                    }
                                    Keys.onReturnPressed: {
                                        if (root.activeItem) root.applyLogo(root.activeItem)
                                    }
                                    Keys.onEnterPressed: {
                                        if (root.activeItem) root.applyLogo(root.activeItem)
                                    }
                                    Keys.onRightPressed: {
                                        if (root.filteredLogos.length > 0) root.selectedIdx = Math.min(root.filteredLogos.length - 1, root.selectedIdx + 1)
                                    }
                                    Keys.onLeftPressed: {
                                        if (root.filteredLogos.length > 0) root.selectedIdx = Math.max(0, root.selectedIdx - 1)
                                    }
                                    Keys.onDownPressed: {
                                        if (root.filteredLogos.length > 0) {
                                            root.selectedIdx = Math.min(root.filteredLogos.length - 1, root.selectedIdx + logoGrid.cols)
                                        }
                                    }
                                    Keys.onUpPressed: {
                                        if (root.filteredLogos.length > 0) {
                                            root.selectedIdx = Math.max(0, root.selectedIdx - logoGrid.cols)
                                        }
                                    }
                                }

                                Rectangle {
                                    visible: root.searchQuery !== ""
                                    width: 20; height: 20; radius: 10
                                    color: clrM.containsMouse ? root.glass(root.accent, 0.25) : root.glass(root.cText, 0.08)
                                    Text {
                                        anchors.centerIn: parent
                                        text: "\uf00d"
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: root.fs(9)
                                        color: clrM.containsMouse ? root.accent : root.cTextDim
                                    }
                                    MouseArea {
                                        id: clrM
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: { searchBox.text = ""; root.searchQuery = "" }
                                    }
                                }
                            }
                        }

                        // Сортировка (NAME / NEWEST / SIZE)
                        Rectangle {
                            Layout.preferredWidth: 76
                            Layout.preferredHeight: 38
                            radius: root.r(19)
                            color: sortMa.containsMouse ? root.glass(root.accent, 0.16) : root.glass(root.cSurface, 0.65)
                            border.width: 1
                            border.color: sortMa.containsMouse ? root.accent : root.glass(root.cText, 0.08)
                            scale: sortMa.pressed ? 0.94 : 1.0
                            Behavior on color { ColorAnimation { duration: root.dur(140) } }
                            Behavior on scale { NumberAnimation { duration: root.dur(110) } }

                            Text {
                                anchors.centerIn: parent
                                text: root.sortMode.toUpperCase()
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: root.fs(10)
                                font.bold: true
                                color: sortMa.containsMouse ? root.accent : root.cText
                            }

                            MouseArea {
                                id: sortMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.sortMode = root.sortMode === "name" ? "newest" : (root.sortMode === "newest" ? "size" : "name")
                                    root.selectedIdx = 0
                                }
                            }
                        }

                        // Кнопка Paste из буфера обмена (Ctrl+V)
                        Rectangle {
                            Layout.preferredWidth: pasteTopRow.implicitWidth + 22
                            Layout.preferredHeight: 38
                            radius: root.r(19)
                            color: pasteTopMa.containsMouse ? root.glass(root.accent, 0.18) : root.glass(root.cSurface, 0.65)
                            border.width: 1
                            border.color: pasteTopMa.containsMouse ? root.accent : root.glass(root.cText, 0.08)
                            scale: pasteTopMa.pressed ? 0.94 : 1.0
                            Behavior on color { ColorAnimation { duration: root.dur(140) } }
                            Behavior on scale { NumberAnimation { duration: root.dur(110) } }

                            Row {
                                id: pasteTopRow
                                anchors.centerIn: parent
                                spacing: 6
                                Text { anchors.verticalCenter: parent.verticalCenter; text: "\uf0ea"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: root.fs(11); color: root.accent }
                                Text { anchors.verticalCenter: parent.verticalCenter; text: "Paste"; font.family: root.fontUi; font.pixelSize: root.fs(12); font.bold: true; color: root.cText }
                            }

                            MouseArea {
                                id: pasteTopMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.smartPasteIntoLogos()
                            }
                        }

                        // Открыть папку logos в файловом менеджере
                        Rectangle {
                            Layout.preferredWidth: 38
                            Layout.preferredHeight: 38
                            radius: root.r(19)
                            color: folderMa.containsMouse ? root.glass(root.accent, 0.18) : root.glass(root.cSurface, 0.65)
                            border.width: 1
                            border.color: folderMa.containsMouse ? root.accent : root.glass(root.cText, 0.08)
                            scale: folderMa.pressed ? 0.94 : 1.0
                            Behavior on color { ColorAnimation { duration: root.dur(140) } }
                            Behavior on scale { NumberAnimation { duration: root.dur(110) } }

                            Text {
                                anchors.centerIn: parent
                                text: "\uf07c"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: root.fs(12)
                                color: root.accent
                            }

                            MouseArea {
                                id: folderMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    Quickshell.execDetached(["xdg-open", root.logosDir])
                                    Qt.quit()
                                }
                            }
                        }

                        // Закрыть окно
                        Rectangle {
                            Layout.preferredWidth: 38
                            Layout.preferredHeight: 38
                            radius: root.r(19)
                            color: closeMa.containsMouse ? root.glass(root.cDanger, 0.22) : root.glass(root.cSurface, 0.65)
                            border.width: 1
                            border.color: closeMa.containsMouse ? root.cDanger : root.glass(root.cText, 0.08)
                            scale: closeMa.pressed ? 0.92 : 1.0
                            Behavior on color { ColorAnimation { duration: root.dur(140) } }
                            Behavior on scale { NumberAnimation { duration: root.dur(110) } }

                            Text {
                                anchors.centerIn: parent
                                text: "\uf00d"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: root.fs(13)
                                color: closeMa.containsMouse ? root.cDanger : root.cText
                            }

                            MouseArea {
                                id: closeMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: Qt.quit()
                            }
                        }
                    }

