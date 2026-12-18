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
    property var keyScopeRef: null
    property alias searchBox: searchBox
                        Layout.fillWidth: true
                        spacing: 8

                        // Заголовок + счётчик
                        Rectangle {
                            Layout.preferredWidth: titleRow.implicitWidth + 24
                            Layout.preferredHeight: 38
                            radius: host.r(19)
                            color: host.glass(host.accent, 0.15)
                            border.width: 1
                            border.color: host.glass(host.accent, 0.35)

                            Row {
                                id: titleRow
                                anchors.centerIn: parent
                                spacing: 8

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "\uf120"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: host.fs(13)
                                    color: host.accent
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "Fastfetch Stage"
                                    font.family: host.fontUi
                                    font.pixelSize: host.fs(12)
                                    font.bold: true
                                    color: host.cText
                                }

                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: countTxt.implicitWidth + 12
                                    height: 20
                                    radius: host.r(10)
                                    color: host.accent
                                    Text {
                                        id: countTxt
                                        anchors.centerIn: parent
                                        text: host.filteredLogos.length
                                        font.family: host.fontUi
                                        font.pixelSize: host.fs(10)
                                        font.bold: true
                                        color: host.onAccent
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
                            readonly property int activeTabIndex: host.filterMode === "static" ? 1 : (host.filterMode === "anim" ? 2 : 0)

                            Layout.preferredWidth: tabsRow.implicitWidth + 8
                            Layout.preferredHeight: 38
                            radius: host.r(19)
                            color: host.glass(host.cSurface, 0.65)
                            border.width: 1
                            border.color: host.glass(host.cText, 0.08)

                            Rectangle {
                                id: slidingTabBg
                                y: 4
                                height: 30
                                radius: host.r(15)
                                color: host.accent
                                x: 4 + filterPill.activeTabIndex * 84
                                width: 82

                                Behavior on x {
                                    enabled: !host.perfMode && host.durMul > 0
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
                                        readonly property bool active: host.filterMode === modelData.id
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
                                                font.pixelSize: host.fs(10)
                                                color: active ? host.onAccent : host.cTextDim
                                            }
                                            Text {
                                                anchors.verticalCenter: parent.verticalCenter
                                                text: modelData.label
                                                font.family: host.fontUi
                                                font.pixelSize: host.fs(11)
                                                font.bold: active
                                                color: active ? host.onAccent : host.cText
                                            }
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                host.filterMode = modelData.id
                                                host.selectedIdx = 0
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
                            radius: host.r(19)
                            color: host.glass(host.cSurface, 0.72)
                            border.width: searchBox.activeFocus ? 1.5 : 1
                            border.color: searchBox.activeFocus ? host.accent : host.glass(host.cText, 0.08)
                            Behavior on border.color { ColorAnimation { duration: host.dur(140) } }

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 14
                                anchors.rightMargin: 10
                                spacing: 8

                                Text {
                                    text: "\uf002"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: host.fs(12)
                                    color: searchBox.activeFocus ? host.accent : host.cTextDim
                                }

                                TextInput {
                                    id: searchBox
                                    Layout.fillWidth: true
                                    focus: true
                                    text: host.searchQuery
                                    font.family: host.fontUi
                                    font.pixelSize: host.fs(12)
                                    color: host.cText
                                    clip: true
                                    onTextChanged: host.searchQuery = text

                                    Text {
                                        anchors.fill: parent
                                        verticalAlignment: Text.AlignVCenter
                                        text: "Filter logos (/)"
                                        font.family: host.fontUi
                                        font.pixelSize: host.fs(12)
                                        color: host.cTextDim
                                        opacity: 0.7
                                        visible: searchBox.text === ""
                                    }

                                    Keys.onPressed: (event) => {
                                        host.handleGlobalKey(event, true)
                                    }
                                    Keys.onReturnPressed: {
                                        if (host.activeItem) host.applyLogo(host.activeItem)
                                    }
                                    Keys.onEnterPressed: {
                                        if (host.activeItem) host.applyLogo(host.activeItem)
                                    }
                                    Keys.onRightPressed: {
                                        if (host.filteredLogos.length > 0) host.selectedIdx = Math.min(host.filteredLogos.length - 1, host.selectedIdx + 1)
                                    }
                                    Keys.onLeftPressed: {
                                        if (host.filteredLogos.length > 0) host.selectedIdx = Math.max(0, host.selectedIdx - 1)
                                    }
                                    Keys.onDownPressed: {
                                        if (host.filteredLogos.length > 0) {
                                            host.selectedIdx = Math.min(host.filteredLogos.length - 1, host.selectedIdx + logoGrid.cols)
                                        }
                                    }
                                    Keys.onUpPressed: {
                                        if (host.filteredLogos.length > 0) {
                                            host.selectedIdx = Math.max(0, host.selectedIdx - logoGrid.cols)
                                        }
                                    }
                                }

                                Rectangle {
                                    visible: host.searchQuery !== ""
                                    width: 20; height: 20; radius: 10
                                    color: clrM.containsMouse ? host.glass(host.accent, 0.25) : host.glass(host.cText, 0.08)
                                    Text {
                                        anchors.centerIn: parent
                                        text: "\uf00d"
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: host.fs(9)
                                        color: clrM.containsMouse ? host.accent : host.cTextDim
                                    }
                                    MouseArea {
                                        id: clrM
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: { searchBox.text = ""; host.searchQuery = "" }
                                    }
                                }
                            }
                        }

                        // Сортировка (NAME / NEWEST / SIZE)
                        Rectangle {
                            Layout.preferredWidth: 76
                            Layout.preferredHeight: 38
                            radius: host.r(19)
                            color: sortMa.containsMouse ? host.glass(host.accent, 0.16) : host.glass(host.cSurface, 0.65)
                            border.width: 1
                            border.color: sortMa.containsMouse ? host.accent : host.glass(host.cText, 0.08)
                            scale: sortMa.pressed ? 0.94 : 1.0
                            Behavior on color { ColorAnimation { duration: host.dur(140) } }
                            Behavior on scale { NumberAnimation { duration: host.dur(110) } }

                            Text {
                                anchors.centerIn: parent
                                text: host.sortMode.toUpperCase()
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: host.fs(10)
                                font.bold: true
                                color: sortMa.containsMouse ? host.accent : host.cText
                            }

                            MouseArea {
                                id: sortMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    host.sortMode = host.sortMode === "name" ? "newest" : (host.sortMode === "newest" ? "size" : "name")
                                    host.selectedIdx = 0
                                }
                            }
                        }

                        // Кнопка Paste из буфера обмена (Ctrl+V)
                        Rectangle {
                            Layout.preferredWidth: pasteTopRow.implicitWidth + 22
                            Layout.preferredHeight: 38
                            radius: host.r(19)
                            color: pasteTopMa.containsMouse ? host.glass(host.accent, 0.18) : host.glass(host.cSurface, 0.65)
                            border.width: 1
                            border.color: pasteTopMa.containsMouse ? host.accent : host.glass(host.cText, 0.08)
                            scale: pasteTopMa.pressed ? 0.94 : 1.0
                            Behavior on color { ColorAnimation { duration: host.dur(140) } }
                            Behavior on scale { NumberAnimation { duration: host.dur(110) } }

                            Row {
                                id: pasteTopRow
                                anchors.centerIn: parent
                                spacing: 6
                                Text { anchors.verticalCenter: parent.verticalCenter; text: "\uf0ea"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: host.fs(11); color: host.accent }
                                Text { anchors.verticalCenter: parent.verticalCenter; text: "Paste"; font.family: host.fontUi; font.pixelSize: host.fs(12); font.bold: true; color: host.cText }
                            }

                            MouseArea {
                                id: pasteTopMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: host.smartPasteIntoLogos()
                            }
                        }

                        // Открыть папку logos в файловом менеджере
                        Rectangle {
                            Layout.preferredWidth: 38
                            Layout.preferredHeight: 38
                            radius: host.r(19)
                            color: folderMa.containsMouse ? host.glass(host.accent, 0.18) : host.glass(host.cSurface, 0.65)
                            border.width: 1
                            border.color: folderMa.containsMouse ? host.accent : host.glass(host.cText, 0.08)
                            scale: folderMa.pressed ? 0.94 : 1.0
                            Behavior on color { ColorAnimation { duration: host.dur(140) } }
                            Behavior on scale { NumberAnimation { duration: host.dur(110) } }

                            Text {
                                anchors.centerIn: parent
                                text: "\uf07c"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: host.fs(12)
                                color: host.accent
                            }

                            MouseArea {
                                id: folderMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    Quickshell.execDetached(["xdg-open", host.logosDir])
                                    Qt.quit()
                                }
                            }
                        }

                        // Закрыть окно
                        Rectangle {
                            Layout.preferredWidth: 38
                            Layout.preferredHeight: 38
                            radius: host.r(19)
                            color: closeMa.containsMouse ? host.glass(host.cDanger, 0.22) : host.glass(host.cSurface, 0.65)
                            border.width: 1
                            border.color: closeMa.containsMouse ? host.cDanger : host.glass(host.cText, 0.08)
                            scale: closeMa.pressed ? 0.92 : 1.0
                            Behavior on color { ColorAnimation { duration: host.dur(140) } }
                            Behavior on scale { NumberAnimation { duration: host.dur(110) } }

                            Text {
                                anchors.centerIn: parent
                                text: "\uf00d"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: host.fs(13)
                                color: closeMa.containsMouse ? host.cDanger : host.cText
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

