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
    readonly property var root: host
    property alias searchInput: searchInput
                        id: transportBar
                        Layout.fillWidth: true
                        Layout.preferredHeight: 46
                        radius: root.r(16)
                        color: Qt.alpha(root.cBgCard, 0.94)
                        border.width: 1
                        border.color: root.cBorder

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
                                                                       ? leftTabRepeater.itemAt(Math.min(1, Math.max(0, root.activeTab)))
                                                                       : null
                                    visible: root.activeTab <= 1 && targetItem !== null
                                    x: targetItem ? Math.round(targetItem.x) : 0
                                    y: 0
                                    width: targetItem ? Math.round(targetItem.width) : 0
                                    height: 32
                                    radius: root.r(12)
                                    color: root.cAccent

                                    Behavior on x {
                                        enabled: root.fxHeavy && root.activeTab <= 1
                                        SpringAnimation { spring: 4.8; damping: 0.36; epsilon: 0.2 }
                                    }
                                    Behavior on width {
                                        enabled: root.fxHeavy && root.activeTab <= 1
                                        SpringAnimation { spring: 4.8; damping: 0.36; epsilon: 0.2 }
                                    }
                                }

                                Row {
                                    id: leftTabRow
                                    spacing: 4
                                    Repeater {
                                        id: leftTabRepeater
                                        model: root.leftTabs
                                        Item {
                                            required property int modelData
                                            readonly property int tabIdx: modelData
                                            readonly property bool active: root.activeTab === tabIdx
                                            width: Math.round(lChipTxt.implicitWidth + 18)
                                            height: 32
                                            scale: lChipM.pressed ? 0.95 : 1.0

                                            Rectangle {
                                                anchors.fill: parent
                                                radius: root.r(12)
                                                color: parent.active
                                                       ? (root.fxHeavy ? "transparent" : root.cAccent)
                                                       : (lChipM.containsMouse ? Qt.alpha(root.cText, 0.08) : "transparent")
                                                border.width: parent.active ? 0 : 1
                                                border.color: parent.active ? "transparent" : (lChipM.containsMouse ? root.cAccent : Qt.alpha(root.cBorder, 0.6))
                                            }

                                            Text {
                                                id: lChipTxt
                                                anchors.centerIn: parent
                                                text: root.tabNames[parent.tabIdx].toUpperCase() + " · " + root.pad2(root.poolCounts[parent.tabIdx])
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: root.fs(10)
                                                font.bold: true
                                                color: parent.active ? root.onAccent : (lChipM.containsMouse ? root.cText : root.cSubtext)
                                            }

                                            MouseArea {
                                                id: lChipM
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    root.activeTab = parent.tabIdx;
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
                                radius: root.r(12)
                                color: Qt.alpha(root.cBgBase, 0.82)
                                border.width: 1
                                border.color: searchInput.activeFocus ? Qt.alpha(root.cAccent, 0.7) : root.cBorder

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 12
                                    anchors.rightMargin: 10
                                    spacing: 10

                                    Text {
                                        text: "\uf002"
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: root.fs(13)
                                        color: searchInput.activeFocus ? root.cAccent : root.cSubtext
                                    }

                                    TextInput {
                                        id: searchInput
                                        Layout.fillWidth: true
                                        focus: true
                                        text: root.searchQuery
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: root.fs(13)
                                        color: root.cText
                                        clip: true
                                        onTextChanged: root.searchQuery = text

                                        Text {
                                            anchors.fill: parent
                                            verticalAlignment: Text.AlignVCenter
                                            text: "Search pool or #pin #img #ocr #url..."
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: root.fs(12)
                                            color: root.cSubtext
                                            opacity: 0.75
                                            visible: searchInput.text === ""
                                        }

                                        Keys.onPressed: {
                                            if (event.key === Qt.Key_Escape) {
                                                root.triggerHotkeyFlash("esc close");
                                                if (root.searchQuery !== "") {
                                                    root.searchQuery = "";
                                                    root.triggerEqPulse();
                                                } else {
                                                    Qt.quit();
                                                }
                                                event.accepted = true;
                                            } else if ((event.modifiers & Qt.AltModifier) && event.key === Qt.Key_V) {
                                                root.triggerHotkeyFlash("alt+v mode");
                                                root.cycleViewMode();
                                                event.accepted = true;
                                            } else if ((event.modifiers & Qt.AltModifier) && event.key === Qt.Key_T) {
                                                root.triggerHotkeyFlash("alt+t/m ocr");
                                                root.runOcr("text");
                                                event.accepted = true;
                                            } else if ((event.modifiers & Qt.AltModifier) && event.key === Qt.Key_M) {
                                                root.triggerHotkeyFlash("alt+t/m ocr");
                                                root.runOcr("latex");
                                                event.accepted = true;
                                            } else if ((event.modifiers & Qt.AltModifier) && event.key === Qt.Key_P) {
                                                root.triggerHotkeyFlash("alt+p pin");
                                                if (root.curItem) root.togglePinItem(root.curItem);
                                                event.accepted = true;
                                            } else if (event.key === Qt.Key_Delete) {
                                                root.triggerHotkeyFlash("del ripple");
                                                if (root.curItem) root.deleteHistoryItem(root.curItem);
                                                event.accepted = true;
                                            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                                const forceImg = Boolean(event.modifiers & Qt.ControlModifier);
                                                root.triggerHotkeyFlash(forceImg ? "ctrl+↵ png" : "↵ copy");
                                                root.activateCurrentItem(forceImg);
                                                event.accepted = true;
                                            } else if (event.key === Qt.Key_Tab) {
                                                root.triggerHotkeyFlash("tab filter");
                                                root.activeTab = (root.activeTab + 1) % root.tabNames.length;
                                                event.accepted = true;
                                            } else if (event.key === Qt.Key_Backtab) {
                                                root.triggerHotkeyFlash("tab filter");
                                                root.activeTab = (root.activeTab + root.tabNames.length - 1) % root.tabNames.length;
                                                event.accepted = true;
                                            } else if (event.key === Qt.Key_Home && (searchInput.text === "" || (event.modifiers & Qt.ControlModifier))) {
                                                root.triggerHotkeyFlash("home/end");
                                                root.jumpToBoundary(false);
                                                event.accepted = true;
                                            } else if (event.key === Qt.Key_End && (searchInput.text === "" || (event.modifiers & Qt.ControlModifier))) {
                                                root.triggerHotkeyFlash("home/end");
                                                root.jumpToBoundary(true);
                                                event.accepted = true;
                                            } else if (event.key === Qt.Key_Left) {
                                                if (searchInput.text === "" || searchInput.cursorPosition === 0 || (event.modifiers & Qt.ControlModifier)) {
                                                    root.triggerHotkeyFlash("←→ scrub");
                                                    root.moveSelection(-1);
                                                    event.accepted = true;
                                                }
                                            } else if (event.key === Qt.Key_Right) {
                                                if (searchInput.text === "" || searchInput.cursorPosition === searchInput.length || (event.modifiers & Qt.ControlModifier)) {
                                                    root.triggerHotkeyFlash("←→ scrub");
                                                    root.moveSelection(1);
                                                    event.accepted = true;
                                                }
                                            } else if (event.key === Qt.Key_Up) {
                                                root.triggerHotkeyFlash("←→ scrub");
                                                root.moveSelection(root.viewMode === "mediabin" ? -2 : -1);
                                                event.accepted = true;
                                            } else if (event.key === Qt.Key_Down) {
                                                root.triggerHotkeyFlash("←→ scrub");
                                                root.moveSelection(root.viewMode === "mediabin" ? 2 : 1);
                                                event.accepted = true;
                                            }
                                        }
                                    }

                                    // Кнопка сброса поиска \uf00d
                                    Rectangle {
                                        visible: root.searchQuery !== ""
                                        width: 20
                                        height: 20
                                        radius: root.r(7)
                                        color: clrSearchM.containsMouse ? Qt.alpha(root.cAccent, 0.25) : Qt.alpha(root.cText, 0.08)

                                        Text {
                                            anchors.centerIn: parent
                                            text: "\uf00d"
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: root.fs(10)
                                            color: clrSearchM.containsMouse ? root.cAccent : root.cSubtext
                                        }

                                        MouseArea {
                                            id: clrSearchM
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                root.searchQuery = "";
                                                searchInput.forceActiveFocus();
                                            }
                                        }
                                    }

                                    // Разделитель перед эквалайзером
                                    Rectangle {
                                        width: 1
                                        height: 16
                                        color: root.cBorder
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
                                                readonly property real wVal: weights[(index + root.eqSeed) % 10]
                                                readonly property real barH: root.fxHeavy
                                                                           ? Math.round(3 + root.eqEnergy * 15 * wVal)
                                                                           : 3

                                                Rectangle {
                                                    anchors.bottom: parent.bottom
                                                    width: 2.5
                                                    height: parent.barH
                                                    radius: 1.25
                                                    color: (root.fxHeavy && root.eqEnergy > 0.1 && (parent.index === 3 || parent.index === 5))
                                                           ? root.cCyan
                                                           : root.cAccent
                                                }
                                            }
                                        }
                                    }

                                    // Живой счётчик таймкода TC 00:00:XX:XX
                                    Rectangle {
                                        width: Math.round(tcBadgeTxt.implicitWidth + 12)
                                        height: 22
                                        radius: root.r(7)
                                        color: Qt.alpha(root.cAccent, 0.14)
                                        border.width: 1
                                        border.color: Qt.alpha(root.cAccent, 0.4)

                                        Text {
                                            id: tcBadgeTxt
                                            anchors.centerIn: parent
                                            text: root.liveTimecode
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: root.fs(10)
                                            font.bold: true
                                            color: root.cAccent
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
                                                                       ? rightTabRepeater.itemAt(Math.min(2, Math.max(0, root.activeTab - 2)))
                                                                       : null
                                    visible: root.activeTab >= 2 && targetItem !== null
                                    x: targetItem ? Math.round(targetItem.x) : 0
                                    y: 0
                                    width: targetItem ? Math.round(targetItem.width) : 0
                                    height: 32
                                    radius: root.r(12)
                                    color: root.cAccent

                                    Behavior on x {
                                        enabled: root.fxHeavy && root.activeTab >= 2
                                        SpringAnimation { spring: 4.8; damping: 0.36; epsilon: 0.2 }
                                    }
                                    Behavior on width {
                                        enabled: root.fxHeavy && root.activeTab >= 2
                                        SpringAnimation { spring: 4.8; damping: 0.36; epsilon: 0.2 }
                                    }
                                }

                                Row {
                                    id: rightTabRow
                                    spacing: 4
                                    Repeater {
                                        id: rightTabRepeater
                                        model: root.rightTabs
                                        Item {
                                            required property int modelData
                                            readonly property int tabIdx: modelData
                                            readonly property bool active: root.activeTab === tabIdx
                                            width: Math.round(rChipTxt.implicitWidth + 16)
                                            height: 32
                                            scale: rChipM.pressed ? 0.95 : 1.0

                                            Rectangle {
                                                anchors.fill: parent
                                                radius: root.r(12)
                                                color: parent.active
                                                       ? (root.fxHeavy ? "transparent" : root.cAccent)
                                                       : (rChipM.containsMouse ? Qt.alpha(root.cText, 0.08) : "transparent")
                                                border.width: parent.active ? 0 : 1
                                                border.color: parent.active ? "transparent" : (rChipM.containsMouse ? root.cAccent : Qt.alpha(root.cBorder, 0.6))
                                            }

                                            Text {
                                                id: rChipTxt
                                                anchors.centerIn: parent
                                                text: root.tabNames[parent.tabIdx].toUpperCase() + " · " + root.pad2(root.poolCounts[parent.tabIdx])
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: root.fs(10)
                                                font.bold: true
                                                color: parent.active ? root.onAccent : (rChipM.containsMouse ? root.cText : root.cSubtext)
                                            }

                                            MouseArea {
                                                id: rChipM
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    root.activeTab = parent.tabIdx;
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
                                radius: root.r(12)
                                color: closeDeckM.containsMouse ? Qt.alpha(root.cDanger, 0.22) : Qt.alpha(root.cBgBase, 0.72)
                                border.width: 1
                                border.color: closeDeckM.containsMouse ? root.cDanger : root.cBorder

                                Text {
                                    anchors.centerIn: parent
                                    text: "\uf00d"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: root.fs(12)
                                    color: closeDeckM.containsMouse ? root.cDanger : root.cSubtext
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

