// =========================================================================
// [UI] DEVX LAUNCHER — FLOATING TOP COMMAND & SEARCH DOCK
// =========================================================================
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import "../../theme"
import "../../services"
import "../Shared"
import "charms.js" as Charms

            Rectangle {
                id: topBar
    required property var host
    readonly property var root: host
    property var mainScopeRef: null
    readonly property var mainScope: mainScopeRef
    property alias searchInput: searchInput
                anchors.top: parent.top
                anchors.topMargin: Math.round(22 * root.densK)
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: 28
                anchors.rightMargin: 28
                height: 56
                radius: root.r(20)
                color: Qt.alpha(root.cBgCard, root.glassCardAlpha)
                border.width: 1
                border.color: Qt.alpha(root.cBorder, 0.9)
                z: 200

                // Three-Point Curtain Slam (y: -36 -> 0) + Warp Cut Exit (y: -30)
                opacity: (mainScope.curtainOpen ? 1.0 : 0.0) * (1.0 - root.exitProgress)
                transform: Translate {
                    y: (mainScope.curtainOpen ? 0 : -36) - Math.round(30 * root.exitProgress)
                    Behavior on y {
                        enabled: root.fxHeavy && !root.exiting
                        NumberAnimation { duration: 260; easing.type: Easing.OutExpo }
                    }
                }
                Behavior on opacity {
                    enabled: root.fxHeavy && !root.exiting
                    NumberAnimation { duration: 220; easing.type: Easing.OutExpo }
                }

                // Поглощаем клики внутри дока
                MouseArea { anchors.fill: parent }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    spacing: 10

                    // ---------------------------------------------------------
                    // ЛЕВАЯ ЗОНА: APPS / CLI + БЕЙДЖ-СЧЁТЧИК [049]
                    // ---------------------------------------------------------
                    Row {
                        Layout.alignment: Qt.AlignVCenter
                        spacing: 8

                        Item {
                            id: leftTabGroup
                            width: leftTabRow.implicitWidth
                            height: 32

                            Rectangle {
                                id: leftSlidingPill
                                readonly property Item targetItem: leftTabRepeater.count > 0 ? leftTabRepeater.itemAt(Math.min(1, Math.max(0, root.activeTab))) : null
                                visible: !root.isCharmTab && targetItem !== null
                                x: targetItem ? Math.round(targetItem.x) : 0
                                y: 0
                                width: targetItem ? Math.round(targetItem.width) : 0
                                height: 32
                                radius: root.r(14)
                                color: root.cAccent

                                Behavior on x {
                                    enabled: root.fxHeavy && !root.isCharmTab
                                    SpringAnimation { spring: 4.8; damping: 0.36; epsilon: 0.2 }
                                }
                                Behavior on width {
                                    enabled: root.fxHeavy && !root.isCharmTab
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
                                        width: Math.round(leftChipLbl.implicitWidth + 18)
                                        height: 32
                                        scale: leftChipM.pressed ? 0.94 : ((root.hoverFx && leftChipM.containsMouse && !active) ? 1.03 : 1.0)
                                        Behavior on scale {
                                            NumberAnimation {
                                                duration: leftChipM.pressed ? 60 : root.dur(140)
                                                easing.type: leftChipM.pressed ? Easing.OutQuad : root.easeEmph
                                                easing.overshoot: root.overshoot
                                            }
                                        }

                                        Rectangle {
                                            anchors.fill: parent
                                            radius: root.r(14)
                                            color: parent.active
                                                   ? (root.fxHeavy ? "transparent" : root.cAccent)
                                                   : (leftChipM.containsMouse ? root.glass(root.cText, 0.08) : "transparent")
                                            border.width: parent.active ? 0 : 1
                                            border.color: parent.active ? "transparent" : (leftChipM.containsMouse ? root.cAccent : Qt.alpha(root.cBorder, 0.55))
                                            Behavior on color { ColorAnimation { duration: root.dur(140) } }
                                            Behavior on border.color { ColorAnimation { duration: root.dur(140) } }
                                        }

                                        Text {
                                            id: leftChipLbl
                                            anchors.centerIn: parent
                                            text: root.tabNames[parent.tabIdx].toUpperCase()
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: root.fs(10)
                                            font.bold: true
                                            color: parent.active ? root.onAccent : (leftChipM.containsMouse ? root.cText : root.cSubtext)
                                            Behavior on color { ColorAnimation { duration: root.dur(140) } }
                                        }

                                        MouseArea {
                                            id: leftChipM
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                root.selectTab(parent.tabIdx);
                                                searchInput.forceActiveFocus();
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // Бейдж-счётчик найденных элементов [049]
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.round(countBadgeTxt.implicitWidth + 14)
                            height: 26
                            radius: root.r(10)
                            color: Qt.alpha(root.cBgBase, 0.72)
                            border.width: 1
                            border.color: Qt.alpha(root.cAccent, 0.45)

                            Text {
                                id: countBadgeTxt
                                anchors.centerIn: parent
                                text: "[" + root.pad3(root.activeCount) + "]"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: root.fs(10)
                                font.bold: true
                                color: root.cAccent
                            }
                        }
                    }

                    // ---------------------------------------------------------
                    // ЦЕНТРАЛЬНАЯ ЗОНА: УГЛУБЛЁННОЕ ПОЛЕ ПОИСКА
                    // ---------------------------------------------------------
                    Rectangle {
                        id: searchWell
                        Layout.fillWidth: true
                        Layout.preferredHeight: 38
                        radius: root.r(13)
                        color: Qt.alpha(root.cBgBase, 0.72)
                        border.width: 1
                        border.color: searchInput.activeFocus ? Qt.alpha(root.cAccent, 0.65) : Qt.alpha(root.cBorder, 0.7)
                        clip: true

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 10
                            spacing: 8

                            Text {
                                text: root.isCharmTab ? "\uf005" : "\uf002"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: root.fs(14)
                                color: root.cAccent
                            }

                            TextInput {
                                id: searchInput
                                Layout.fillWidth: true
                                focus: true
                                text: root.searchQuery
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: root.fs(14)
                                color: root.cText
                                clip: true
                                onTextChanged: root.searchQuery = text

                                Text {
                                    anchors.fill: parent
                                    verticalAlignment: Text.AlignVCenter
                                    text: root.isCharmTab ? "Search charms (ru/en)..." : "Search applications..."
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: root.fs(14)
                                    color: root.cSubtext
                                    visible: searchInput.text === ""
                                }

                                Keys.onPressed: {
                                    if (event.key === Qt.Key_Escape) {
                                        root.triggerHotkeyFlash("esc close");
                                        if (root.searchQuery !== "") {
                                            root.searchQuery = "";
                                            root.triggerKeyPulse(true);
                                        } else {
                                            Qt.quit();
                                        }
                                        event.accepted = true;
                                    } else if ((event.modifiers & Qt.AltModifier) && event.key === Qt.Key_V) {
                                        root.triggerHotkeyFlash("alt+v view");
                                        if (!root.isCharmTab) root.cycleAppViewMode();
                                        event.accepted = true;
                                    } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                        root.triggerHotkeyFlash(root.isCharmTab ? "↵ copy" : "↵ launch");
                                        if (root.isCharmTab) {
                                            if (root.curCharm) root.copyCharm(root.curCharm);
                                        } else {
                                            if (root.curApp) root.launchApp(root.curApp);
                                        }
                                        event.accepted = true;
                                    } else if (event.key === Qt.Key_Tab) {
                                        root.triggerHotkeyFlash("tab section");
                                        root.selectTab((root.activeTab + 1) % root.tabNames.length);
                                        event.accepted = true;
                                    } else if (event.key === Qt.Key_Backtab) {
                                        root.triggerHotkeyFlash("tab section");
                                        root.selectTab((root.activeTab + root.tabNames.length - 1) % root.tabNames.length);
                                        event.accepted = true;
                                    } else if (event.key === Qt.Key_Up) {
                                        root.triggerHotkeyFlash(root.isCharmTab ? "←↑↓→ select" : "↑↓ select");
                                        if (root.isCharmTab) root.moveCharmSelection(-root.charmCols);
                                        else if (root.appViewMode === "cards") root.moveAppSelection(-3);
                                        else root.moveAppSelection(-1);
                                        event.accepted = true;
                                    } else if (event.key === Qt.Key_Down) {
                                        root.triggerHotkeyFlash(root.isCharmTab ? "←↑↓→ select" : "↑↓ select");
                                        if (root.isCharmTab) root.moveCharmSelection(root.charmCols);
                                        else if (root.appViewMode === "cards") root.moveAppSelection(3);
                                        else root.moveAppSelection(1);
                                        event.accepted = true;
                                    } else if (event.key === Qt.Key_Left) {
                                        if (root.isCharmTab) {
                                            root.triggerHotkeyFlash("←↑↓→ select");
                                            root.moveCharmSelection(-1);
                                            event.accepted = true;
                                        } else if (root.appViewMode === "cards" || root.appViewMode === "flow") {
                                            root.triggerHotkeyFlash("↑↓ select");
                                            root.moveAppSelection(-1);
                                            event.accepted = true;
                                        }
                                    } else if (event.key === Qt.Key_Right) {
                                        if (root.isCharmTab) {
                                            root.triggerHotkeyFlash("←↑↓→ select");
                                            root.moveCharmSelection(1);
                                            event.accepted = true;
                                        } else if (root.appViewMode === "cards" || root.appViewMode === "flow") {
                                            root.triggerHotkeyFlash("↑↓ select");
                                            root.moveAppSelection(1);
                                            event.accepted = true;
                                        }
                                    }
                                }
                            }

                            // Кнопка очистки поиска \uf00d
                            Rectangle {
                                visible: root.searchQuery !== ""
                                width: 22
                                height: 22
                                radius: root.r(8)
                                color: clearSearchM.containsMouse ? Qt.alpha(root.cAccent, 0.22) : Qt.alpha(root.cText, 0.08)
                                scale: clearSearchM.pressed ? 0.90 : 1.0
                                Behavior on color { ColorAnimation { duration: 120 } }

                                Text {
                                    anchors.centerIn: parent
                                    text: "\uf00d"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: root.fs(11)
                                    color: clearSearchM.containsMouse ? root.cAccent : root.cSubtext
                                }

                                MouseArea {
                                    id: clearSearchM
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.searchQuery = "";
                                        root.triggerKeyPulse(true);
                                        searchInput.forceActiveFocus();
                                    }
                                }
                            }
                        }

                        // Нижняя яркая полоса фокуса cAccent + лазерный импульс
                        Item {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            height: 2

                            Rectangle {
                                anchors.horizontalCenter: parent.horizontalCenter
                                height: 2
                                width: Math.round(searchInput.activeFocus ? parent.width : parent.width * 0.22)
                                color: root.cAccent
                                Behavior on width { NumberAnimation { duration: root.dur(220); easing.type: Easing.OutExpo } }
                            }

                            Rectangle {
                                visible: root.fxHeavy && root.keyPulseProgress > 0.001 && root.keyPulseProgress < 0.999
                                height: 2
                                width: Math.round(parent.width * 0.28)
                                x: Math.round(-width + (parent.width + width) * root.keyPulseProgress)
                                color: root.isDark ? "#ffffff" : root.cAccent
                                opacity: 0.85
                            }
                        }
                    }

                    // ---------------------------------------------------------
                    // ПРАВАЯ ЗОНА: KAOMOJI / EMOJI / SYMBOLS
                    // ---------------------------------------------------------
                    Item {
                        id: rightTabGroup
                        Layout.preferredWidth: rightTabRow.implicitWidth
                        Layout.preferredHeight: 32

                        Rectangle {
                            id: rightSlidingPill
                            readonly property Item targetItem: rightTabRepeater.count > 0 ? rightTabRepeater.itemAt(Math.min(2, Math.max(0, root.activeTab - 2))) : null
                            visible: root.isCharmTab && targetItem !== null
                            x: targetItem ? Math.round(targetItem.x) : 0
                            y: 0
                            width: targetItem ? Math.round(targetItem.width) : 0
                            height: 32
                            radius: root.r(14)
                            color: root.cAccent

                            Behavior on x {
                                enabled: root.fxHeavy && root.isCharmTab
                                SpringAnimation { spring: 4.8; damping: 0.36; epsilon: 0.2 }
                            }
                            Behavior on width {
                                enabled: root.fxHeavy && root.isCharmTab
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
                                    width: Math.round(rightChipLbl.implicitWidth + 16)
                                    height: 32
                                    scale: rightChipM.pressed ? 0.94 : ((root.hoverFx && rightChipM.containsMouse && !active) ? 1.03 : 1.0)
                                    Behavior on scale {
                                        NumberAnimation {
                                            duration: rightChipM.pressed ? 60 : root.dur(140)
                                            easing.type: rightChipM.pressed ? Easing.OutQuad : root.easeEmph
                                            easing.overshoot: root.overshoot
                                        }
                                    }

                                    Rectangle {
                                        anchors.fill: parent
                                        radius: root.r(14)
                                        color: parent.active
                                               ? (root.fxHeavy ? "transparent" : root.cAccent)
                                               : (rightChipM.containsMouse ? root.glass(root.cText, 0.08) : "transparent")
                                        border.width: parent.active ? 0 : 1
                                        border.color: parent.active ? "transparent" : (rightChipM.containsMouse ? root.cAccent : Qt.alpha(root.cBorder, 0.55))
                                        Behavior on color { ColorAnimation { duration: root.dur(140) } }
                                        Behavior on border.color { ColorAnimation { duration: root.dur(140) } }
                                    }

                                    Text {
                                        id: rightChipLbl
                                        anchors.centerIn: parent
                                        text: root.tabNames[parent.tabIdx].toUpperCase()
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: root.fs(10)
                                        font.bold: true
                                        color: parent.active ? root.onAccent : (rightChipM.containsMouse ? root.cText : root.cSubtext)
                                        Behavior on color { ColorAnimation { duration: root.dur(140) } }
                                    }

                                    MouseArea {
                                        id: rightChipM
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            root.selectTab(parent.tabIdx);
                                            searchInput.forceActiveFocus();
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

