pragma ComponentBehavior: Bound
// =========================================================================
// [UI] DEVX CLIPBOARD — TOP TRANSPORT BAR, SEARCH & FILTER CHIPS
// =========================================================================
import QtQuick
import QtQuick.Layouts
import "../../../../theme"

Rectangle {
    id: transportBar
    required property var host
    property alias searchInput: searchInput
    readonly property var eqWeights: [0.45, 0.85, 0.62, 1.0, 0.74, 0.92, 0.55, 0.88, 0.66, 0.48]

    Layout.fillWidth: true
    Layout.preferredHeight: 46
    radius: host.rad16
    color: host.cPanelBg94
    border.width: 1
    border.color: host.cBorder

    RowLayout {
        anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
        spacing: 10

        // СЛЕВА: MAIN и PIN
        Item {
            Layout.preferredWidth: leftTabRow.implicitWidth
            Layout.preferredHeight: 32

            Rectangle {
                readonly property Item targetItem: leftTabRepeater.count > 0
                                                   ? leftTabRepeater.itemAt(Math.min(1, Math.max(0, transportBar.host.activeTab)))
                                                   : null
                visible: transportBar.host.activeTab <= 1 && targetItem !== null
                x: targetItem ? Math.round(targetItem.x) : 0
                y: 0
                width: targetItem ? Math.round(targetItem.width) : 0
                height: 32
                radius: transportBar.host.rad12
                color: transportBar.host.cAccent

                Behavior on x {
                    enabled: transportBar.host.fxHeavy && transportBar.host.activeTab <= 1
                    SpringAnimation { spring: 4.8; damping: 0.36; epsilon: 0.2 }
                }
                Behavior on width {
                    enabled: transportBar.host.fxHeavy && transportBar.host.activeTab <= 1
                    SpringAnimation { spring: 4.8; damping: 0.36; epsilon: 0.2 }
                }
            }

            Row {
                id: leftTabRow
                spacing: 4
                Repeater {
                    id: leftTabRepeater
                    model: transportBar.host.leftTabs
                    Item {
                        id: lChip
                        required property int modelData
                        readonly property int tabIdx: modelData
                        readonly property bool active: transportBar.host.activeTab === tabIdx
                        width: Math.round(lChipTxt.implicitWidth + 18)
                        height: 32
                        scale: lChipM.pressed ? 0.95 : 1.0

                        Rectangle {
                            anchors.fill: parent
                            radius: transportBar.host.rad12
                            color: lChip.active
                                   ? (transportBar.host.fxHeavy ? "transparent" : transportBar.host.cAccent)
                                   : (lChipM.containsMouse ? transportBar.host.cHover08 : "transparent")
                            border.width: lChip.active ? 0 : 1
                            border.color: lChip.active ? "transparent" : (lChipM.containsMouse ? transportBar.host.cAccent : transportBar.host.cBorder60)
                        }

                        Text {
                            id: lChipTxt
                            anchors.fill: parent
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            text: transportBar.host.tabNames[lChip.tabIdx].toUpperCase() + " · " + transportBar.host.pad2(transportBar.host.poolCounts[lChip.tabIdx])
                            textFormat: Text.PlainText
                            font.family: transportBar.host.fontMono
                            font.pixelSize: transportBar.host.fs10
                            font.bold: true
                            color: lChip.active ? transportBar.host.cOnAccent : (lChipM.containsMouse ? transportBar.host.cText : transportBar.host.cSubtext)
                        }

                        MouseArea {
                            id: lChipM
                            anchors.fill: parent
                            hoverEnabled: transportBar.host.hoverFx
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                transportBar.host.activeTab = lChip.tabIdx;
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
            radius: transportBar.host.rad12
            color: transportBar.host.cBase82
            border.width: 1
            border.color: searchInput.activeFocus ? transportBar.host.cAccent70 : transportBar.host.cBorder

            RowLayout {
                anchors { fill: parent; leftMargin: 12; rightMargin: 10 }
                spacing: 10

                Text {
                    text: "\uf002"
                    textFormat: Text.PlainText
                    font.family: transportBar.host.fontMono
                    font.pixelSize: transportBar.host.fs13
                    color: searchInput.activeFocus ? transportBar.host.cAccent : transportBar.host.cSubtext
                }

                TextInput {
                    id: searchInput
                    Layout.fillWidth: true
                    focus: true
                    font.family: transportBar.host.fontMono
                    font.pixelSize: transportBar.host.fs13
                    color: transportBar.host.cText
                    clip: true
                    onTextEdited: transportBar.host.searchQuery = text

                    Connections {
                        target: transportBar.host
                        function onSearchQueryChanged() {
                            if (searchInput.text !== transportBar.host.searchQuery) {
                                searchInput.text = transportBar.host.searchQuery;
                            }
                        }
                    }

                    Text {
                        anchors.fill: parent
                        verticalAlignment: Text.AlignVCenter
                        text: "Search pool or #pin #img #ocr #url..."
                        textFormat: Text.PlainText
                        font.family: transportBar.host.fontMono
                        font.pixelSize: transportBar.host.fs12
                        color: transportBar.host.cSubtext
                        opacity: 0.75
                        visible: searchInput.text === ""
                    }

                    Keys.onPressed: function(event) {
                        if (event.key === Qt.Key_Escape) {
                            transportBar.host.triggerHotkeyFlash("esc close");
                            if (transportBar.host.searchQuery !== "") {
                                transportBar.host.searchQuery = "";
                                transportBar.host.triggerEqPulse();
                            } else {
                                Qt.quit();
                            }
                            event.accepted = true;
                        } else if ((event.modifiers & Qt.AltModifier) && event.key === Qt.Key_V) {
                            transportBar.host.triggerHotkeyFlash("alt+v mode");
                            transportBar.host.cycleViewMode();
                            event.accepted = true;
                        } else if ((event.modifiers & Qt.AltModifier) && event.key === Qt.Key_T) {
                            transportBar.host.triggerHotkeyFlash("alt+t/m ocr");
                            transportBar.host.runOcr("text");
                            event.accepted = true;
                        } else if ((event.modifiers & Qt.AltModifier) && event.key === Qt.Key_M) {
                            transportBar.host.triggerHotkeyFlash("alt+t/m ocr");
                            transportBar.host.runOcr("latex");
                            event.accepted = true;
                        } else if ((event.modifiers & Qt.AltModifier) && event.key === Qt.Key_P) {
                            transportBar.host.triggerHotkeyFlash("alt+p pin");
                            if (transportBar.host.curItem) transportBar.host.togglePinItem(transportBar.host.curItem);
                            event.accepted = true;
                        } else if (event.key === Qt.Key_Delete) {
                            transportBar.host.triggerHotkeyFlash("del ripple");
                            if (transportBar.host.curItem) transportBar.host.deleteHistoryItem(transportBar.host.curItem);
                            event.accepted = true;
                        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                            const forceImg = Boolean(event.modifiers & Qt.ControlModifier);
                            transportBar.host.triggerHotkeyFlash(forceImg ? "ctrl+↵ png" : "↵ copy");
                            transportBar.host.activateCurrentItem(forceImg);
                            event.accepted = true;
                        } else if (event.key === Qt.Key_Tab) {
                            transportBar.host.triggerHotkeyFlash("tab filter");
                            transportBar.host.activeTab = (transportBar.host.activeTab + 1) % transportBar.host.tabNames.length;
                            event.accepted = true;
                        } else if (event.key === Qt.Key_Backtab) {
                            transportBar.host.triggerHotkeyFlash("tab filter");
                            transportBar.host.activeTab = (transportBar.host.activeTab + transportBar.host.tabNames.length - 1) % transportBar.host.tabNames.length;
                            event.accepted = true;
                        } else if (event.key === Qt.Key_Home && (searchInput.text === "" || (event.modifiers & Qt.ControlModifier))) {
                            transportBar.host.triggerHotkeyFlash("home/end");
                            transportBar.host.jumpToBoundary(false);
                            event.accepted = true;
                        } else if (event.key === Qt.Key_End && (searchInput.text === "" || (event.modifiers & Qt.ControlModifier))) {
                            transportBar.host.triggerHotkeyFlash("home/end");
                            transportBar.host.jumpToBoundary(true);
                            event.accepted = true;
                        } else if (event.key === Qt.Key_Left) {
                            if (searchInput.text === "" || searchInput.cursorPosition === 0 || (event.modifiers & Qt.ControlModifier)) {
                                transportBar.host.triggerHotkeyFlash("←→ scrub");
                                transportBar.host.moveSelection(-1);
                                event.accepted = true;
                            }
                        } else if (event.key === Qt.Key_Right) {
                            if (searchInput.text === "" || searchInput.cursorPosition === searchInput.length || (event.modifiers & Qt.ControlModifier)) {
                                transportBar.host.triggerHotkeyFlash("←→ scrub");
                                transportBar.host.moveSelection(1);
                                event.accepted = true;
                            }
                        } else if (event.key === Qt.Key_Up) {
                            transportBar.host.triggerHotkeyFlash("←→ scrub");
                            transportBar.host.moveSelection(transportBar.host.viewMode === "mediabin" ? -2 : -1);
                            event.accepted = true;
                        } else if (event.key === Qt.Key_Down) {
                            transportBar.host.triggerHotkeyFlash("←→ scrub");
                            transportBar.host.moveSelection(transportBar.host.viewMode === "mediabin" ? 2 : 1);
                            event.accepted = true;
                        }
                    }
                }

                // Кнопка сброса поиска \uf00d
                Rectangle {
                    visible: transportBar.host.searchQuery !== ""
                    Layout.preferredWidth: 20
                    Layout.preferredHeight: 20
                    radius: transportBar.host.rad7
                    color: clrSearchM.containsMouse ? transportBar.host.cAccent25 : transportBar.host.cHover08

                    Text {
                        anchors.fill: parent
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        text: "\uf00d"
                        textFormat: Text.PlainText
                        font.family: transportBar.host.fontMono
                        font.pixelSize: transportBar.host.fs10
                        color: clrSearchM.containsMouse ? transportBar.host.cAccent : transportBar.host.cSubtext
                    }

                    MouseArea {
                        id: clrSearchM
                        anchors.fill: parent
                        hoverEnabled: transportBar.host.hoverFx
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            transportBar.host.searchQuery = "";
                            searchInput.forceActiveFocus();
                        }
                    }
                }

                Rectangle {
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: 16
                    color: transportBar.host.cBorder
                }

                // 10-полосный мини-эквалайзер (10 узлов вместо 20, общий eqWeights)
                Row {
                    Layout.alignment: Qt.AlignVCenter
                    Layout.preferredHeight: 18
                    spacing: 2

                    Repeater {
                        model: 10
                        Rectangle {
                            required property int index
                            anchors.bottom: parent.bottom
                            width: 2.5
                            height: transportBar.host.fxHeavy
                                    ? Math.round(3 + transportBar.host.eqEnergy * 15 * transportBar.eqWeights[(index + transportBar.host.eqSeed) % 10])
                                    : 3
                            radius: 1.25
                            color: (transportBar.host.fxHeavy && transportBar.host.eqEnergy > 0.1 && (index === 3 || index === 5))
                                   ? transportBar.host.cCyan
                                   : transportBar.host.cAccent
                        }
                    }
                }

                // Живой счётчик таймкода TC 00:00:XX:XX
                Rectangle {
                    Layout.preferredWidth: Math.round(tcBadgeTxt.implicitWidth + 12)
                    Layout.preferredHeight: 22
                    radius: transportBar.host.rad7
                    color: transportBar.host.cAccent14
                    border.width: 1
                    border.color: transportBar.host.cAccent40

                    Text {
                        id: tcBadgeTxt
                        anchors.fill: parent
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        text: transportBar.host.liveTimecode
                        textFormat: Text.PlainText
                        font.family: transportBar.host.fontMono
                        font.pixelSize: transportBar.host.fs10
                        font.bold: true
                        color: transportBar.host.cAccent
                    }
                }
            }
        }

        // СПРАВА: TEXT, IMG, OCR
        Item {
            Layout.preferredWidth: rightTabRow.implicitWidth
            Layout.preferredHeight: 32

            Rectangle {
                readonly property Item targetItem: rightTabRepeater.count > 0
                                                   ? rightTabRepeater.itemAt(Math.min(2, Math.max(0, transportBar.host.activeTab - 2)))
                                                   : null
                visible: transportBar.host.activeTab >= 2 && targetItem !== null
                x: targetItem ? Math.round(targetItem.x) : 0
                y: 0
                width: targetItem ? Math.round(targetItem.width) : 0
                height: 32
                radius: transportBar.host.rad12
                color: transportBar.host.cAccent

                Behavior on x {
                    enabled: transportBar.host.fxHeavy && transportBar.host.activeTab >= 2
                    SpringAnimation { spring: 4.8; damping: 0.36; epsilon: 0.2 }
                }
                Behavior on width {
                    enabled: transportBar.host.fxHeavy && transportBar.host.activeTab >= 2
                    SpringAnimation { spring: 4.8; damping: 0.36; epsilon: 0.2 }
                }
            }

            Row {
                id: rightTabRow
                spacing: 4
                Repeater {
                    id: rightTabRepeater
                    model: transportBar.host.rightTabs
                    Item {
                        id: rChip
                        required property int modelData
                        readonly property int tabIdx: modelData
                        readonly property bool active: transportBar.host.activeTab === tabIdx
                        width: Math.round(rChipTxt.implicitWidth + 16)
                        height: 32
                        scale: rChipM.pressed ? 0.95 : 1.0

                        Rectangle {
                            anchors.fill: parent
                            radius: transportBar.host.rad12
                            color: rChip.active
                                   ? (transportBar.host.fxHeavy ? "transparent" : transportBar.host.cAccent)
                                   : (rChipM.containsMouse ? transportBar.host.cHover08 : "transparent")
                            border.width: rChip.active ? 0 : 1
                            border.color: rChip.active ? "transparent" : (rChipM.containsMouse ? transportBar.host.cAccent : transportBar.host.cBorder60)
                        }

                        Text {
                            id: rChipTxt
                            anchors.fill: parent
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            text: transportBar.host.tabNames[rChip.tabIdx].toUpperCase() + " · " + transportBar.host.pad2(transportBar.host.poolCounts[rChip.tabIdx])
                            textFormat: Text.PlainText
                            font.family: transportBar.host.fontMono
                            font.pixelSize: transportBar.host.fs10
                            font.bold: true
                            color: rChip.active ? transportBar.host.cOnAccent : (rChipM.containsMouse ? transportBar.host.cText : transportBar.host.cSubtext)
                        }

                        MouseArea {
                            id: rChipM
                            anchors.fill: parent
                            hoverEnabled: transportBar.host.hoverFx
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                transportBar.host.activeTab = rChip.tabIdx;
                                searchInput.forceActiveFocus();
                            }
                        }
                    }
                }
            }
        }

        // Персональный стиль Clipboard (инлайн без внешнего импорта ../Shared для standalone quickshell -p)
        Rectangle {
            Layout.alignment: Qt.AlignVCenter
            Layout.preferredWidth: 28
            Layout.preferredHeight: 28
            radius: transportBar.host.rad10
            color: clipStyleM.pressed
                   ? transportBar.host.cAccent24
                   : (clipStyleM.containsMouse ? transportBar.host.cAccent16 : transportBar.host.cHover08)
            border.width: 1
            border.color: clipStyleM.containsMouse ? transportBar.host.cAccent : transportBar.host.cBorder60
            scale: clipStyleM.pressed ? 0.92 : 1.0

            Text {
                anchors.centerIn: parent
                text: "\uf1fc"
                textFormat: Text.PlainText
                font.family: transportBar.host.fontMono
                font.pixelSize: 12
                color: clipStyleM.containsMouse ? transportBar.host.cAccent : transportBar.host.cSubtext
            }
            MouseArea {
                id: clipStyleM
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: Theme.openComponentStyle("clipboard", "Clipboard")
            }
        }

        // Кнопка закрытия деки \uf00d
        Rectangle {
            Layout.preferredWidth: 32
            Layout.preferredHeight: 32
            radius: transportBar.host.rad12
            color: closeDeckM.containsMouse ? transportBar.host.cDanger22 : transportBar.host.cBase72
            border.width: 1
            border.color: closeDeckM.containsMouse ? transportBar.host.cDanger : transportBar.host.cBorder

            Text {
                anchors.fill: parent
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                text: "\uf00d"
                textFormat: Text.PlainText
                font.family: transportBar.host.fontMono
                font.pixelSize: transportBar.host.fs12
                color: closeDeckM.containsMouse ? transportBar.host.cDanger : transportBar.host.cSubtext
            }

            MouseArea {
                id: closeDeckM
                anchors.fill: parent
                hoverEnabled: transportBar.host.hoverFx
                cursorShape: Qt.PointingHandCursor
                onClicked: Qt.quit()
            }
        }
    }
}
