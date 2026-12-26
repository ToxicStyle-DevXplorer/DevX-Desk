pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../theme"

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
    radius: host.rad20
    color: host.cCardBg
    border.width: 1
    border.color: host.cBorder90
    z: 200

    readonly property bool curtainOpen: mainScopeRef ? mainScopeRef.curtainOpen : true

    opacity: (curtainOpen ? 1.0 : 0.0) * (1.0 - host.exitProgress)
    transform: Translate {
        y: (topBar.curtainOpen ? 0 : -36) - Math.round(30 * topBar.host.exitProgress)
        Behavior on y { enabled: topBar.host.fxHeavy && !topBar.host.exiting; NumberAnimation { duration: 260; easing.type: Easing.OutExpo } }
    }
    Behavior on opacity { enabled: topBar.host.fxHeavy && !topBar.host.exiting; NumberAnimation { duration: 220; easing.type: Easing.OutExpo } }

    MouseArea { anchors.fill: parent; hoverEnabled: false }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 10
        anchors.rightMargin: 10
        spacing: 10

        // ЛЕВАЯ ЗОНА: APPS / CLI + БЕЙДЖ-СЧЁТЧИК [049]
        Row {
            Layout.alignment: Qt.AlignVCenter
            spacing: 8

            Item {
                id: leftTabGroup
                width: leftTabRow.implicitWidth
                height: 32

                Rectangle {
                    id: leftSlidingPill
                    readonly property Item targetItem: leftTabRepeater.count > 0 ? leftTabRepeater.itemAt(Math.min(1, Math.max(0, topBar.host.activeTab))) : null
                    visible: !topBar.host.isCharmTab && targetItem !== null
                    x: targetItem ? Math.round(targetItem.x) : 0
                    y: 0
                    width: targetItem ? Math.round(targetItem.width) : 0
                    height: 32
                    radius: topBar.host.rad14
                    color: topBar.host.cAccent

                    Behavior on x { enabled: topBar.host.fxHeavy && !topBar.host.isCharmTab; SpringAnimation { spring: 4.8; damping: 0.36; epsilon: 0.2 } }
                    Behavior on width { enabled: topBar.host.fxHeavy && !topBar.host.isCharmTab; SpringAnimation { spring: 4.8; damping: 0.36; epsilon: 0.2 } }
                }

                Row {
                    id: leftTabRow
                    spacing: 4
                    Repeater {
                        id: leftTabRepeater
                        model: topBar.host.leftTabs
                        Item {
                            id: leftChip
                            required property int modelData
                            readonly property int tabIdx: modelData
                            readonly property bool active: topBar.host.activeTab === tabIdx
                            width: Math.round(leftChipLbl.implicitWidth + 18)
                            height: 32
                            scale: leftChipM.pressed ? 0.94 : ((topBar.host.hoverFx && leftChipM.containsMouse && !active) ? 1.03 : 1.0)
                            Behavior on scale {
                                enabled: topBar.host.fxHeavy
                                NumberAnimation {
                                    duration: leftChipM.pressed ? 60 : topBar.host.dur(140)
                                    easing.type: leftChipM.pressed ? Easing.OutQuad : topBar.host.easeEmph
                                    easing.overshoot: topBar.host.overshoot
                                }
                            }

                            Rectangle {
                                anchors.fill: parent
                                radius: topBar.host.rad14
                                color: leftChip.active
                                       ? (topBar.host.fxHeavy ? "transparent" : topBar.host.cAccent)
                                       : (leftChipM.containsMouse ? topBar.host.cText08 : "transparent")
                                border.width: leftChip.active ? 0 : 1
                                border.color: leftChip.active ? "transparent" : (leftChipM.containsMouse ? topBar.host.cAccent : topBar.host.cBorder55)
                                Behavior on color { enabled: topBar.host.fxHeavy; ColorAnimation { duration: topBar.host.dur(140) } }
                                Behavior on border.color { enabled: topBar.host.fxHeavy; ColorAnimation { duration: topBar.host.dur(140) } }
                            }

                            Text {
                                id: leftChipLbl
                                anchors.fill: parent
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                                text: topBar.host.tabNames[leftChip.tabIdx].toUpperCase()
                                textFormat: Text.PlainText
                                font.family: topBar.host.fontMono
                                font.pixelSize: topBar.host.fs10
                                font.bold: true
                                color: leftChip.active ? topBar.host.cOnAccent : (leftChipM.containsMouse ? topBar.host.cText : topBar.host.cSubtext)
                                Behavior on color { enabled: topBar.host.fxHeavy; ColorAnimation { duration: topBar.host.dur(140) } }
                            }

                            MouseArea {
                                id: leftChipM
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    topBar.host.selectTab(leftChip.tabIdx);
                                    searchInput.forceActiveFocus();
                                }
                            }
                        }
                    }
                }
            }

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: Math.round(countBadgeTxt.implicitWidth + 14)
                height: 26
                radius: topBar.host.rad10
                color: topBar.host.cBase72
                border.width: 1
                border.color: topBar.host.cAccent45

                Text {
                    id: countBadgeTxt
                    anchors.fill: parent
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    text: "[" + topBar.host.pad3(topBar.host.activeCount) + "]"
                    textFormat: Text.PlainText
                    font.family: topBar.host.fontMono
                    font.pixelSize: topBar.host.fs10
                    font.bold: true
                    color: topBar.host.cAccent
                }
            }
        }

        // ЦЕНТРАЛЬНАЯ ЗОНА: УГЛУБЛЁННОЕ ПОЛЕ ПОИСКА
        Rectangle {
            id: searchWell
            Layout.fillWidth: true
            Layout.preferredHeight: 38
            radius: topBar.host.rad13
            color: topBar.host.cBase72
            border.width: 1
            border.color: searchInput.activeFocus ? topBar.host.cAccent65 : topBar.host.cBorder70
            clip: true

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 10
                spacing: 8

                Text {
                    text: topBar.host.isCharmTab ? "\uf005" : "\uf002"
                    textFormat: Text.PlainText
                    font.family: topBar.host.fontMono
                    font.pixelSize: topBar.host.fs14
                    color: topBar.host.cAccent
                }

                TextInput {
                    id: searchInput
                    Layout.fillWidth: true
                    focus: true
                    selectByMouse: true
                    font.family: topBar.host.fontMono
                    font.pixelSize: topBar.host.fs14
                    color: topBar.host.cText
                    selectionColor: topBar.host.cAccent
                    selectedTextColor: topBar.host.cOnAccent
                    clip: true

                    onTextEdited: topBar.host.searchQuery = text

                    Connections {
                        target: topBar.host
                        function onSearchQueryChanged() {
                            if (searchInput.text !== topBar.host.searchQuery) {
                                searchInput.text = topBar.host.searchQuery;
                            }
                        }
                    }

                    Text {
                        anchors.fill: parent
                        verticalAlignment: Text.AlignVCenter
                        text: topBar.host.isCharmTab ? "Search charms (ru/en)..." : "Search applications..."
                        textFormat: Text.PlainText
                        font.family: topBar.host.fontMono
                        font.pixelSize: topBar.host.fs14
                        color: topBar.host.cSubtext
                        visible: searchInput.text === ""
                    }

                    Keys.onPressed: (event) => {
                        if (event.key === Qt.Key_Escape) {
                            topBar.host.triggerHotkeyFlash("esc close");
                            if (topBar.host.searchQuery !== "") {
                                topBar.host.searchQuery = "";
                                topBar.host.triggerKeyPulse(true);
                            } else {
                                Qt.quit();
                            }
                            event.accepted = true;
                        } else if ((event.modifiers & Qt.AltModifier) && event.key === Qt.Key_V) {
                            topBar.host.triggerHotkeyFlash("alt+v view");
                            if (!topBar.host.isCharmTab) topBar.host.cycleAppViewMode();
                            event.accepted = true;
                        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                            topBar.host.triggerHotkeyFlash(topBar.host.isCharmTab ? "↵ copy" : "↵ launch");
                            if (topBar.host.isCharmTab) {
                                if (topBar.host.curCharm) topBar.host.copyCharm(topBar.host.curCharm);
                            } else {
                                if (topBar.host.curApp) topBar.host.launchApp(topBar.host.curApp);
                            }
                            event.accepted = true;
                        } else if (event.key === Qt.Key_Tab) {
                            topBar.host.triggerHotkeyFlash("tab section");
                            topBar.host.selectTab((topBar.host.activeTab + 1) % topBar.host.tabNames.length);
                            event.accepted = true;
                        } else if (event.key === Qt.Key_Backtab) {
                            topBar.host.triggerHotkeyFlash("tab section");
                            topBar.host.selectTab((topBar.host.activeTab + topBar.host.tabNames.length - 1) % topBar.host.tabNames.length);
                            event.accepted = true;
                        } else if (event.key === Qt.Key_Up) {
                            topBar.host.triggerHotkeyFlash(topBar.host.isCharmTab ? "←↑↓→ select" : "↑↓ select");
                            if (topBar.host.isCharmTab) topBar.host.moveCharmSelection(-topBar.host.charmCols);
                            else if (topBar.host.appViewMode === "cards") topBar.host.moveAppSelection(-3);
                            else topBar.host.moveAppSelection(-1);
                            event.accepted = true;
                        } else if (event.key === Qt.Key_Down) {
                            topBar.host.triggerHotkeyFlash(topBar.host.isCharmTab ? "←↑↓→ select" : "↑↓ select");
                            if (topBar.host.isCharmTab) topBar.host.moveCharmSelection(topBar.host.charmCols);
                            else if (topBar.host.appViewMode === "cards") topBar.host.moveAppSelection(3);
                            else topBar.host.moveAppSelection(1);
                            event.accepted = true;
                        } else if (event.key === Qt.Key_Left) {
                            if (topBar.host.isCharmTab) {
                                topBar.host.triggerHotkeyFlash("←↑↓→ select");
                                topBar.host.moveCharmSelection(-1);
                                event.accepted = true;
                            } else if (topBar.host.appViewMode === "cards" || topBar.host.appViewMode === "flow") {
                                topBar.host.triggerHotkeyFlash("↑↓ select");
                                topBar.host.moveAppSelection(-1);
                                event.accepted = true;
                            }
                        } else if (event.key === Qt.Key_Right) {
                            if (topBar.host.isCharmTab) {
                                topBar.host.triggerHotkeyFlash("←↑↓→ select");
                                topBar.host.moveCharmSelection(1);
                                event.accepted = true;
                            } else if (topBar.host.appViewMode === "cards" || topBar.host.appViewMode === "flow") {
                                topBar.host.triggerHotkeyFlash("↑↓ select");
                                topBar.host.moveAppSelection(1);
                                event.accepted = true;
                            }
                        }
                    }
                }

                Rectangle {
                    visible: topBar.host.searchQuery !== ""
                    Layout.preferredWidth: 22
                    Layout.preferredHeight: 22
                    radius: topBar.host.rad8
                    color: clearSearchM.containsMouse ? topBar.host.cAccent22 : topBar.host.cText08Alpha
                    scale: clearSearchM.pressed ? 0.90 : 1.0
                    Behavior on color { enabled: topBar.host.fxHeavy; ColorAnimation { duration: 120 } }

                    Text {
                        anchors.fill: parent
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        text: "\uf00d"
                        textFormat: Text.PlainText
                        font.family: topBar.host.fontMono
                        font.pixelSize: topBar.host.fs11
                        color: clearSearchM.containsMouse ? topBar.host.cAccent : topBar.host.cSubtext
                    }

                    MouseArea {
                        id: clearSearchM
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            topBar.host.searchQuery = "";
                            topBar.host.triggerKeyPulse(true);
                            searchInput.forceActiveFocus();
                        }
                    }
                }
            }

            // Нижняя яркая полоса фокуса cAccent + GPU-лазер
            Item {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: 2

                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    height: 2
                    width: Math.round(searchInput.activeFocus ? parent.width : parent.width * 0.22)
                    color: topBar.host.cAccent
                    Behavior on width { enabled: topBar.host.fxHeavy; NumberAnimation { duration: topBar.host.dur(220); easing.type: Easing.OutExpo } }
                }

                Rectangle {
                    id: keyLaser
                    visible: topBar.host.fxHeavy && topBar.host.keyPulseProgress > 0.001 && topBar.host.keyPulseProgress < 0.999
                    height: 2
                    width: Math.round(parent.width * 0.28)
                    color: topBar.host.isDark ? "#ffffff" : topBar.host.cAccent
                    opacity: 0.85
                    transform: Translate {
                        x: Math.round(-keyLaser.width + (searchWell.width + keyLaser.width) * topBar.host.keyPulseProgress)
                    }
                }
            }
        }

        // ПРАВАЯ ЗОНА: KAOMOJI / EMOJI / SYMBOLS
        Item {
            id: rightTabGroup
            Layout.preferredWidth: rightTabRow.implicitWidth
            Layout.preferredHeight: 32

            Rectangle {
                id: rightSlidingPill
                readonly property Item targetItem: rightTabRepeater.count > 0 ? rightTabRepeater.itemAt(Math.min(2, Math.max(0, topBar.host.activeTab - 2))) : null
                visible: topBar.host.isCharmTab && targetItem !== null
                x: targetItem ? Math.round(targetItem.x) : 0
                y: 0
                width: targetItem ? Math.round(targetItem.width) : 0
                height: 32
                radius: topBar.host.rad14
                color: topBar.host.cAccent

                Behavior on x { enabled: topBar.host.fxHeavy && topBar.host.isCharmTab; SpringAnimation { spring: 4.8; damping: 0.36; epsilon: 0.2 } }
                Behavior on width { enabled: topBar.host.fxHeavy && topBar.host.isCharmTab; SpringAnimation { spring: 4.8; damping: 0.36; epsilon: 0.2 } }
            }

            Row {
                id: rightTabRow
                spacing: 4
                Repeater {
                    id: rightTabRepeater
                    model: topBar.host.rightTabs
                    Item {
                        id: rightChip
                        required property int modelData
                        readonly property int tabIdx: modelData
                        readonly property bool active: topBar.host.activeTab === tabIdx
                        width: Math.round(rightChipLbl.implicitWidth + 16)
                        height: 32
                        scale: rightChipM.pressed ? 0.94 : ((topBar.host.hoverFx && rightChipM.containsMouse && !active) ? 1.03 : 1.0)
                        Behavior on scale {
                            enabled: topBar.host.fxHeavy
                            NumberAnimation {
                                duration: rightChipM.pressed ? 60 : topBar.host.dur(140)
                                easing.type: rightChipM.pressed ? Easing.OutQuad : topBar.host.easeEmph
                                easing.overshoot: topBar.host.overshoot
                            }
                        }

                        Rectangle {
                            anchors.fill: parent
                            radius: topBar.host.rad14
                            color: rightChip.active
                                   ? (topBar.host.fxHeavy ? "transparent" : topBar.host.cAccent)
                                   : (rightChipM.containsMouse ? topBar.host.cText08 : "transparent")
                            border.width: rightChip.active ? 0 : 1
                            border.color: rightChip.active ? "transparent" : (rightChipM.containsMouse ? topBar.host.cAccent : topBar.host.cBorder55)
                            Behavior on color { enabled: topBar.host.fxHeavy; ColorAnimation { duration: topBar.host.dur(140) } }
                            Behavior on border.color { enabled: topBar.host.fxHeavy; ColorAnimation { duration: topBar.host.dur(140) } }
                        }

                        Text {
                            id: rightChipLbl
                            anchors.fill: parent
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            text: topBar.host.tabNames[rightChip.tabIdx].toUpperCase()
                            textFormat: Text.PlainText
                            font.family: topBar.host.fontMono
                            font.pixelSize: topBar.host.fs10
                            font.bold: true
                            color: rightChip.active ? topBar.host.cOnAccent : (rightChipM.containsMouse ? topBar.host.cText : topBar.host.cSubtext)
                            Behavior on color { enabled: topBar.host.fxHeavy; ColorAnimation { duration: topBar.host.dur(140) } }
                        }

                        MouseArea {
                            id: rightChipM
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                topBar.host.selectTab(rightChip.tabIdx);
                                searchInput.forceActiveFocus();
                            }
                        }
                    }
                }
            }
        }

        // Персональный стиль Launcher (инлайн без внешнего импорта ../Shared для standalone quickshell -p)
        Rectangle {
            Layout.alignment: Qt.AlignVCenter
            Layout.preferredWidth: 28
            Layout.preferredHeight: 28
            radius: topBar.host.rad10
            color: launchStyleM.pressed
                   ? topBar.host.cAccent22
                   : (launchStyleM.containsMouse ? topBar.host.cAccent16 : topBar.host.cText08)
            border.width: 1
            border.color: launchStyleM.containsMouse ? topBar.host.cAccent : topBar.host.cBorder55
            scale: launchStyleM.pressed ? 0.92 : 1.0

            Text {
                anchors.centerIn: parent
                text: "\uf1fc"
                textFormat: Text.PlainText
                font.family: topBar.host.fontMono
                font.pixelSize: 12
                color: launchStyleM.containsMouse ? topBar.host.cAccent : topBar.host.cSubtext
            }
            MouseArea {
                id: launchStyleM
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: Theme.openComponentStyle("launcher", "Launcher")
            }
        }
    }
}
