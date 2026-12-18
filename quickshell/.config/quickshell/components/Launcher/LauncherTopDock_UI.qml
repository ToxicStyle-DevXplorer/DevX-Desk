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
    property var mainScopeRef: null
    property alias searchInput: searchInput
                anchors.top: parent.top
                anchors.topMargin: Math.round(22 * host.densK)
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: 28
                anchors.rightMargin: 28
                height: 56
                radius: host.r(20)
                color: Qt.alpha(host.cBgCard, host.glassCardAlpha)
                border.width: 1
                border.color: Qt.alpha(host.cBorder, 0.9)
                z: 200

                // Three-Point Curtain Slam (y: -36 -> 0) + Warp Cut Exit (y: -30)
                opacity: (mainScopeRef.curtainOpen ? 1.0 : 0.0) * (1.0 - host.exitProgress)
                transform: Translate {
                    y: (mainScopeRef.curtainOpen ? 0 : -36) - Math.round(30 * host.exitProgress)
                    Behavior on y {
                        enabled: host.fxHeavy && !host.exiting
                        NumberAnimation { duration: 260; easing.type: Easing.OutExpo }
                    }
                }
                Behavior on opacity {
                    enabled: host.fxHeavy && !host.exiting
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
                                readonly property Item targetItem: leftTabRepeater.count > 0 ? leftTabRepeater.itemAt(Math.min(1, Math.max(0, host.activeTab))) : null
                                visible: !host.isCharmTab && targetItem !== null
                                x: targetItem ? Math.round(targetItem.x) : 0
                                y: 0
                                width: targetItem ? Math.round(targetItem.width) : 0
                                height: 32
                                radius: host.r(14)
                                color: host.cAccent

                                Behavior on x {
                                    enabled: host.fxHeavy && !host.isCharmTab
                                    SpringAnimation { spring: 4.8; damping: 0.36; epsilon: 0.2 }
                                }
                                Behavior on width {
                                    enabled: host.fxHeavy && !host.isCharmTab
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
                                        width: Math.round(leftChipLbl.implicitWidth + 18)
                                        height: 32
                                        scale: leftChipM.pressed ? 0.94 : ((host.hoverFx && leftChipM.containsMouse && !active) ? 1.03 : 1.0)
                                        Behavior on scale {
                                            NumberAnimation {
                                                duration: leftChipM.pressed ? 60 : host.dur(140)
                                                easing.type: leftChipM.pressed ? Easing.OutQuad : host.easeEmph
                                                easing.overshoot: host.overshoot
                                            }
                                        }

                                        Rectangle {
                                            anchors.fill: parent
                                            radius: host.r(14)
                                            color: parent.active
                                                   ? (host.fxHeavy ? "transparent" : host.cAccent)
                                                   : (leftChipM.containsMouse ? host.glass(host.cText, 0.08) : "transparent")
                                            border.width: parent.active ? 0 : 1
                                            border.color: parent.active ? "transparent" : (leftChipM.containsMouse ? host.cAccent : Qt.alpha(host.cBorder, 0.55))
                                            Behavior on color { ColorAnimation { duration: host.dur(140) } }
                                            Behavior on border.color { ColorAnimation { duration: host.dur(140) } }
                                        }

                                        Text {
                                            id: leftChipLbl
                                            anchors.centerIn: parent
                                            text: host.tabNames[parent.tabIdx].toUpperCase()
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: host.fs(10)
                                            font.bold: true
                                            color: parent.active ? host.onAccent : (leftChipM.containsMouse ? host.cText : host.cSubtext)
                                            Behavior on color { ColorAnimation { duration: host.dur(140) } }
                                        }

                                        MouseArea {
                                            id: leftChipM
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                host.selectTab(parent.tabIdx);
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
                            radius: host.r(10)
                            color: Qt.alpha(host.cBgBase, 0.72)
                            border.width: 1
                            border.color: Qt.alpha(host.cAccent, 0.45)

                            Text {
                                id: countBadgeTxt
                                anchors.centerIn: parent
                                text: "[" + host.pad3(host.activeCount) + "]"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: host.fs(10)
                                font.bold: true
                                color: host.cAccent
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
                        radius: host.r(13)
                        color: Qt.alpha(host.cBgBase, 0.72)
                        border.width: 1
                        border.color: searchInput.activeFocus ? Qt.alpha(host.cAccent, 0.65) : Qt.alpha(host.cBorder, 0.7)
                        clip: true

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 10
                            spacing: 8

                            Text {
                                text: host.isCharmTab ? "\uf005" : "\uf002"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: host.fs(14)
                                color: host.cAccent
                            }

                            TextInput {
                                id: searchInput
                                Layout.fillWidth: true
                                focus: true
                                text: host.searchQuery
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: host.fs(14)
                                color: host.cText
                                clip: true
                                onTextChanged: host.searchQuery = text

                                Text {
                                    anchors.fill: parent
                                    verticalAlignment: Text.AlignVCenter
                                    text: host.isCharmTab ? "Search charms (ru/en)..." : "Search applications..."
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: host.fs(14)
                                    color: host.cSubtext
                                    visible: searchInput.text === ""
                                }

                                Keys.onPressed: {
                                    if (event.key === Qt.Key_Escape) {
                                        host.triggerHotkeyFlash("esc close");
                                        if (host.searchQuery !== "") {
                                            host.searchQuery = "";
                                            host.triggerKeyPulse(true);
                                        } else {
                                            Qt.quit();
                                        }
                                        event.accepted = true;
                                    } else if ((event.modifiers & Qt.AltModifier) && event.key === Qt.Key_V) {
                                        host.triggerHotkeyFlash("alt+v view");
                                        if (!host.isCharmTab) host.cycleAppViewMode();
                                        event.accepted = true;
                                    } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                        host.triggerHotkeyFlash(host.isCharmTab ? "↵ copy" : "↵ launch");
                                        if (host.isCharmTab) {
                                            if (host.curCharm) host.copyCharm(host.curCharm);
                                        } else {
                                            if (host.curApp) host.launchApp(host.curApp);
                                        }
                                        event.accepted = true;
                                    } else if (event.key === Qt.Key_Tab) {
                                        host.triggerHotkeyFlash("tab section");
                                        host.selectTab((host.activeTab + 1) % host.tabNames.length);
                                        event.accepted = true;
                                    } else if (event.key === Qt.Key_Backtab) {
                                        host.triggerHotkeyFlash("tab section");
                                        host.selectTab((host.activeTab + host.tabNames.length - 1) % host.tabNames.length);
                                        event.accepted = true;
                                    } else if (event.key === Qt.Key_Up) {
                                        host.triggerHotkeyFlash(host.isCharmTab ? "←↑↓→ select" : "↑↓ select");
                                        if (host.isCharmTab) host.moveCharmSelection(-host.charmCols);
                                        else if (host.appViewMode === "cards") host.moveAppSelection(-3);
                                        else host.moveAppSelection(-1);
                                        event.accepted = true;
                                    } else if (event.key === Qt.Key_Down) {
                                        host.triggerHotkeyFlash(host.isCharmTab ? "←↑↓→ select" : "↑↓ select");
                                        if (host.isCharmTab) host.moveCharmSelection(host.charmCols);
                                        else if (host.appViewMode === "cards") host.moveAppSelection(3);
                                        else host.moveAppSelection(1);
                                        event.accepted = true;
                                    } else if (event.key === Qt.Key_Left) {
                                        if (host.isCharmTab) {
                                            host.triggerHotkeyFlash("←↑↓→ select");
                                            host.moveCharmSelection(-1);
                                            event.accepted = true;
                                        } else if (host.appViewMode === "cards" || host.appViewMode === "flow") {
                                            host.triggerHotkeyFlash("↑↓ select");
                                            host.moveAppSelection(-1);
                                            event.accepted = true;
                                        }
                                    } else if (event.key === Qt.Key_Right) {
                                        if (host.isCharmTab) {
                                            host.triggerHotkeyFlash("←↑↓→ select");
                                            host.moveCharmSelection(1);
                                            event.accepted = true;
                                        } else if (host.appViewMode === "cards" || host.appViewMode === "flow") {
                                            host.triggerHotkeyFlash("↑↓ select");
                                            host.moveAppSelection(1);
                                            event.accepted = true;
                                        }
                                    }
                                }
                            }

                            // Кнопка очистки поиска \uf00d
                            Rectangle {
                                visible: host.searchQuery !== ""
                                width: 22
                                height: 22
                                radius: host.r(8)
                                color: clearSearchM.containsMouse ? Qt.alpha(host.cAccent, 0.22) : Qt.alpha(host.cText, 0.08)
                                scale: clearSearchM.pressed ? 0.90 : 1.0
                                Behavior on color { ColorAnimation { duration: 120 } }

                                Text {
                                    anchors.centerIn: parent
                                    text: "\uf00d"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: host.fs(11)
                                    color: clearSearchM.containsMouse ? host.cAccent : host.cSubtext
                                }

                                MouseArea {
                                    id: clearSearchM
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        host.searchQuery = "";
                                        host.triggerKeyPulse(true);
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
                                color: host.cAccent
                                Behavior on width { NumberAnimation { duration: host.dur(220); easing.type: Easing.OutExpo } }
                            }

                            Rectangle {
                                visible: host.fxHeavy && host.keyPulseProgress > 0.001 && host.keyPulseProgress < 0.999
                                height: 2
                                width: Math.round(parent.width * 0.28)
                                x: Math.round(-width + (parent.width + width) * host.keyPulseProgress)
                                color: host.isDark ? "#ffffff" : host.cAccent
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
                            readonly property Item targetItem: rightTabRepeater.count > 0 ? rightTabRepeater.itemAt(Math.min(2, Math.max(0, host.activeTab - 2))) : null
                            visible: host.isCharmTab && targetItem !== null
                            x: targetItem ? Math.round(targetItem.x) : 0
                            y: 0
                            width: targetItem ? Math.round(targetItem.width) : 0
                            height: 32
                            radius: host.r(14)
                            color: host.cAccent

                            Behavior on x {
                                enabled: host.fxHeavy && host.isCharmTab
                                SpringAnimation { spring: 4.8; damping: 0.36; epsilon: 0.2 }
                            }
                            Behavior on width {
                                enabled: host.fxHeavy && host.isCharmTab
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
                                    width: Math.round(rightChipLbl.implicitWidth + 16)
                                    height: 32
                                    scale: rightChipM.pressed ? 0.94 : ((host.hoverFx && rightChipM.containsMouse && !active) ? 1.03 : 1.0)
                                    Behavior on scale {
                                        NumberAnimation {
                                            duration: rightChipM.pressed ? 60 : host.dur(140)
                                            easing.type: rightChipM.pressed ? Easing.OutQuad : host.easeEmph
                                            easing.overshoot: host.overshoot
                                        }
                                    }

                                    Rectangle {
                                        anchors.fill: parent
                                        radius: host.r(14)
                                        color: parent.active
                                               ? (host.fxHeavy ? "transparent" : host.cAccent)
                                               : (rightChipM.containsMouse ? host.glass(host.cText, 0.08) : "transparent")
                                        border.width: parent.active ? 0 : 1
                                        border.color: parent.active ? "transparent" : (rightChipM.containsMouse ? host.cAccent : Qt.alpha(host.cBorder, 0.55))
                                        Behavior on color { ColorAnimation { duration: host.dur(140) } }
                                        Behavior on border.color { ColorAnimation { duration: host.dur(140) } }
                                    }

                                    Text {
                                        id: rightChipLbl
                                        anchors.centerIn: parent
                                        text: host.tabNames[parent.tabIdx].toUpperCase()
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: host.fs(10)
                                        font.bold: true
                                        color: parent.active ? host.onAccent : (rightChipM.containsMouse ? host.cText : host.cSubtext)
                                        Behavior on color { ColorAnimation { duration: host.dur(140) } }
                                    }

                                    MouseArea {
                                        id: rightChipM
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            host.selectTab(parent.tabIdx);
                                            searchInput.forceActiveFocus();
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

