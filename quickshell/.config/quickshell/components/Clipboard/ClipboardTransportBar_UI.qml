// =========================================================================
// [UI] DEVX CLIPBOARD — TOP TRANSPORT BAR, SEARCH & FILTER CHIPS
// =========================================================================
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import "../../theme"
import "../../services"
import "../Shared"

                    Rectangle {
    required property var host
    property alias searchInput: searchInput
                        id: transportBar
                        Layout.fillWidth: true
                        Layout.preferredHeight: 46
                        radius: host.r(16)
                        color: Qt.alpha(host.cBgCard, 0.94)
                        border.width: 1
                        border.color: host.cBorder

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 8
                            anchors.rightMargin: 8
                            spacing: 10

                            // СЛЕВА: MAIN и PIN со скользящей пружинной подложкой + счётчики
                            Item {
                                Layout.preferredWidth: leftTabRow.implicitWidth
                                Layout.preferredHeight: 32

                                Rectangle {
                                    readonly property Item targetItem: leftTabRepeater.count > 0
                                                                       ? leftTabRepeater.itemAt(Math.min(1, Math.max(0, host.activeTab)))
                                                                       : null
                                    visible: host.activeTab <= 1 && targetItem !== null
                                    x: targetItem ? Math.round(targetItem.x) : 0
                                    y: 0
                                    width: targetItem ? Math.round(targetItem.width) : 0
                                    height: 32
                                    radius: host.r(12)
                                    color: host.cAccent

                                    Behavior on x {
                                        enabled: host.fxHeavy && host.activeTab <= 1
                                        SpringAnimation { spring: 4.8; damping: 0.36; epsilon: 0.2 }
                                    }
                                    Behavior on width {
                                        enabled: host.fxHeavy && host.activeTab <= 1
                                        SpringAnimation { spring: 4.8; damping: 0.36; epsilon: 0.2 }
                                    }
                                }

                                Row {
                                    id: leftTabRow
                                    spacing: 4
                                    Repeater {
                                        id: leftTabRepeater
                                        model: host.leftTabs
                                        Item {
                                            required property int modelData
                                            readonly property int tabIdx: modelData
                                            readonly property bool active: host.activeTab === tabIdx
                                            width: Math.round(lChipTxt.implicitWidth + 18)
                                            height: 32
                                            scale: lChipM.pressed ? 0.95 : 1.0

                                            Rectangle {
                                                anchors.fill: parent
                                                radius: host.r(12)
                                                color: parent.active
                                                       ? (host.fxHeavy ? "transparent" : host.cAccent)
                                                       : (lChipM.containsMouse ? Qt.alpha(host.cText, 0.08) : "transparent")
                                                border.width: parent.active ? 0 : 1
                                                border.color: parent.active ? "transparent" : (lChipM.containsMouse ? host.cAccent : Qt.alpha(host.cBorder, 0.6))
                                            }

                                            Text {
                                                id: lChipTxt
                                                anchors.centerIn: parent
                                                text: host.tabNames[parent.tabIdx].toUpperCase() + " · " + host.pad2(host.poolCounts[parent.tabIdx])
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: host.fs(10)
                                                font.bold: true
                                                color: parent.active ? host.onAccent : (lChipM.containsMouse ? host.cText : host.cSubtext)
                                            }

                                            MouseArea {
                                                id: lChipM
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    host.activeTab = parent.tabIdx;
                                                    searchInput.forceActiveFocus();
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            // ПО ЦЕНТРУ: КАПСУЛА ПОИСКА + 10-ПОЛОСНЫЙ ЭКВАЛАЙЗЕР + ТАЙМКОД
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 34
                                radius: host.r(12)
                                color: Qt.alpha(host.cBgBase, 0.82)
                                border.width: 1
                                border.color: searchInput.activeFocus ? Qt.alpha(host.cAccent, 0.7) : host.cBorder

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 12
                                    anchors.rightMargin: 10
                                    spacing: 10

                                    Text {
                                        text: "\uf002"
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: host.fs(13)
                                        color: searchInput.activeFocus ? host.cAccent : host.cSubtext
                                    }

                                    TextInput {
                                        id: searchInput
                                        Layout.fillWidth: true
                                        focus: true
                                        text: host.searchQuery
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: host.fs(13)
                                        color: host.cText
                                        clip: true
                                        onTextChanged: host.searchQuery = text

                                        Text {
                                            anchors.fill: parent
                                            verticalAlignment: Text.AlignVCenter
                                            text: "Search pool or #pin #img #ocr #url..."
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: host.fs(12)
                                            color: host.cSubtext
                                            opacity: 0.75
                                            visible: searchInput.text === ""
                                        }

                                        Keys.onPressed: {
                                            if (event.key === Qt.Key_Escape) {
                                                host.triggerHotkeyFlash("esc close");
                                                if (host.searchQuery !== "") {
                                                    host.searchQuery = "";
                                                    host.triggerEqPulse();
                                                } else {
                                                    Qt.quit();
                                                }
                                                event.accepted = true;
                                            } else if ((event.modifiers & Qt.AltModifier) && event.key === Qt.Key_V) {
                                                host.triggerHotkeyFlash("alt+v mode");
                                                host.cycleViewMode();
                                                event.accepted = true;
                                            } else if ((event.modifiers & Qt.AltModifier) && event.key === Qt.Key_T) {
                                                host.triggerHotkeyFlash("alt+t/m ocr");
                                                host.runOcr("text");
                                                event.accepted = true;
                                            } else if ((event.modifiers & Qt.AltModifier) && event.key === Qt.Key_M) {
                                                host.triggerHotkeyFlash("alt+t/m ocr");
                                                host.runOcr("latex");
                                                event.accepted = true;
                                            } else if ((event.modifiers & Qt.AltModifier) && event.key === Qt.Key_P) {
                                                host.triggerHotkeyFlash("alt+p pin");
                                                if (host.curItem) host.togglePinItem(host.curItem);
                                                event.accepted = true;
                                            } else if (event.key === Qt.Key_Delete) {
                                                host.triggerHotkeyFlash("del ripple");
                                                if (host.curItem) host.deleteHistoryItem(host.curItem);
                                                event.accepted = true;
                                            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                                const forceImg = Boolean(event.modifiers & Qt.ControlModifier);
                                                host.triggerHotkeyFlash(forceImg ? "ctrl+↵ png" : "↵ copy");
                                                host.activateCurrentItem(forceImg);
                                                event.accepted = true;
                                            } else if (event.key === Qt.Key_Tab) {
                                                host.triggerHotkeyFlash("tab filter");
                                                host.activeTab = (host.activeTab + 1) % host.tabNames.length;
                                                event.accepted = true;
                                            } else if (event.key === Qt.Key_Backtab) {
                                                host.triggerHotkeyFlash("tab filter");
                                                host.activeTab = (host.activeTab + host.tabNames.length - 1) % host.tabNames.length;
                                                event.accepted = true;
                                            } else if (event.key === Qt.Key_Home && (searchInput.text === "" || (event.modifiers & Qt.ControlModifier))) {
                                                host.triggerHotkeyFlash("home/end");
                                                host.jumpToBoundary(false);
                                                event.accepted = true;
                                            } else if (event.key === Qt.Key_End && (searchInput.text === "" || (event.modifiers & Qt.ControlModifier))) {
                                                host.triggerHotkeyFlash("home/end");
                                                host.jumpToBoundary(true);
                                                event.accepted = true;
                                            } else if (event.key === Qt.Key_Left) {
                                                if (searchInput.text === "" || searchInput.cursorPosition === 0 || (event.modifiers & Qt.ControlModifier)) {
                                                    host.triggerHotkeyFlash("←→ scrub");
                                                    host.moveSelection(-1);
                                                    event.accepted = true;
                                                }
                                            } else if (event.key === Qt.Key_Right) {
                                                if (searchInput.text === "" || searchInput.cursorPosition === searchInput.length || (event.modifiers & Qt.ControlModifier)) {
                                                    host.triggerHotkeyFlash("←→ scrub");
                                                    host.moveSelection(1);
                                                    event.accepted = true;
                                                }
                                            } else if (event.key === Qt.Key_Up) {
                                                host.triggerHotkeyFlash("←→ scrub");
                                                host.moveSelection(host.viewMode === "mediabin" ? -2 : -1);
                                                event.accepted = true;
                                            } else if (event.key === Qt.Key_Down) {
                                                host.triggerHotkeyFlash("←→ scrub");
                                                host.moveSelection(host.viewMode === "mediabin" ? 2 : 1);
                                                event.accepted = true;
                                            }
                                        }
                                    }

                                    // Кнопка сброса поиска \uf00d
                                    Rectangle {
                                        visible: host.searchQuery !== ""
                                        width: 20
                                        height: 20
                                        radius: host.r(7)
                                        color: clrSearchM.containsMouse ? Qt.alpha(host.cAccent, 0.25) : Qt.alpha(host.cText, 0.08)

                                        Text {
                                            anchors.centerIn: parent
                                            text: "\uf00d"
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: host.fs(10)
                                            color: clrSearchM.containsMouse ? host.cAccent : host.cSubtext
                                        }

                                        MouseArea {
                                            id: clrSearchM
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                host.searchQuery = "";
                                                searchInput.forceActiveFocus();
                                            }
                                        }
                                    }

                                    // Разделитель перед эквалайзером
                                    Rectangle {
                                        width: 1
                                        height: 16
                                        color: host.cBorder
                                    }

                                    // Живой 10-полосный мини-эквалайзер
                                    Row {
                                        Layout.alignment: Qt.AlignVCenter
                                        height: 18
                                        spacing: 2

                                        Repeater {
                                            model: 10
                                            Item {
                                                required property int index
                                                width: 2.5
                                                height: 18

                                                readonly property var weights: [0.45, 0.85, 0.62, 1.0, 0.74, 0.92, 0.55, 0.88, 0.66, 0.48]
                                                readonly property real wVal: weights[(index + host.eqSeed) % 10]
                                                readonly property real barH: host.fxHeavy
                                                                           ? Math.round(3 + host.eqEnergy * 15 * wVal)
                                                                           : 3

                                                Rectangle {
                                                    anchors.bottom: parent.bottom
                                                    width: 2.5
                                                    height: parent.barH
                                                    radius: 1.25
                                                    color: (host.fxHeavy && host.eqEnergy > 0.1 && (parent.index === 3 || parent.index === 5))
                                                           ? host.cCyan
                                                           : host.cAccent
                                                }
                                            }
                                        }
                                    }

                                    // Живой счётчик таймкода TC 00:00:XX:XX
                                    Rectangle {
                                        width: Math.round(tcBadgeTxt.implicitWidth + 12)
                                        height: 22
                                        radius: host.r(7)
                                        color: Qt.alpha(host.cAccent, 0.14)
                                        border.width: 1
                                        border.color: Qt.alpha(host.cAccent, 0.4)

                                        Text {
                                            id: tcBadgeTxt
                                            anchors.centerIn: parent
                                            text: host.liveTimecode
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: host.fs(10)
                                            font.bold: true
                                            color: host.cAccent
                                        }
                                    }
                                }
                            }

                            // СПРАВА: TEXT, IMG, OCR со скользящей подложкой + кнопка закрытия
                            Item {
                                Layout.preferredWidth: rightTabRow.implicitWidth
                                Layout.preferredHeight: 32

                                Rectangle {
                                    readonly property Item targetItem: rightTabRepeater.count > 0
                                                                       ? rightTabRepeater.itemAt(Math.min(2, Math.max(0, host.activeTab - 2)))
                                                                       : null
                                    visible: host.activeTab >= 2 && targetItem !== null
                                    x: targetItem ? Math.round(targetItem.x) : 0
                                    y: 0
                                    width: targetItem ? Math.round(targetItem.width) : 0
                                    height: 32
                                    radius: host.r(12)
                                    color: host.cAccent

                                    Behavior on x {
                                        enabled: host.fxHeavy && host.activeTab >= 2
                                        SpringAnimation { spring: 4.8; damping: 0.36; epsilon: 0.2 }
                                    }
                                    Behavior on width {
                                        enabled: host.fxHeavy && host.activeTab >= 2
                                        SpringAnimation { spring: 4.8; damping: 0.36; epsilon: 0.2 }
                                    }
                                }

                                Row {
                                    id: rightTabRow
                                    spacing: 4
                                    Repeater {
                                        id: rightTabRepeater
                                        model: host.rightTabs
                                        Item {
                                            required property int modelData
                                            readonly property int tabIdx: modelData
                                            readonly property bool active: host.activeTab === tabIdx
                                            width: Math.round(rChipTxt.implicitWidth + 16)
                                            height: 32
                                            scale: rChipM.pressed ? 0.95 : 1.0

                                            Rectangle {
                                                anchors.fill: parent
                                                radius: host.r(12)
                                                color: parent.active
                                                       ? (host.fxHeavy ? "transparent" : host.cAccent)
                                                       : (rChipM.containsMouse ? Qt.alpha(host.cText, 0.08) : "transparent")
                                                border.width: parent.active ? 0 : 1
                                                border.color: parent.active ? "transparent" : (rChipM.containsMouse ? host.cAccent : Qt.alpha(host.cBorder, 0.6))
                                            }

                                            Text {
                                                id: rChipTxt
                                                anchors.centerIn: parent
                                                text: host.tabNames[parent.tabIdx].toUpperCase() + " · " + host.pad2(host.poolCounts[parent.tabIdx])
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: host.fs(10)
                                                font.bold: true
                                                color: parent.active ? host.onAccent : (rChipM.containsMouse ? host.cText : host.cSubtext)
                                            }

                                            MouseArea {
                                                id: rChipM
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    host.activeTab = parent.tabIdx;
                                                    searchInput.forceActiveFocus();
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            // Кнопка закрытия деки \uf00d
                            Rectangle {
                                Layout.preferredWidth: 32
                                Layout.preferredHeight: 32
                                radius: host.r(12)
                                color: closeDeckM.containsMouse ? Qt.alpha(host.cDanger, 0.22) : Qt.alpha(host.cBgBase, 0.72)
                                border.width: 1
                                border.color: closeDeckM.containsMouse ? host.cDanger : host.cBorder

                                Text {
                                    anchors.centerIn: parent
                                    text: "\uf00d"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: host.fs(12)
                                    color: closeDeckM.containsMouse ? host.cDanger : host.cSubtext
                                }

                                MouseArea {
                                    id: closeDeckM
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: Qt.quit()
                                }
                            }
                        }
                    }

