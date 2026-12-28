pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../../../components/Shared"

RowLayout {
    id: topBarRoot
    required property var host
    property alias searchInput: searchInput

    Layout.fillWidth: true
    Layout.leftMargin: 4
    Layout.rightMargin: 2
    spacing: 10

    ColumnLayout {
        spacing: 1
        RowLayout {
            spacing: 8
            Rectangle {
                Layout.preferredWidth: 24; Layout.preferredHeight: 24; radius: 12
                color: topBarRoot.host.cYamanote
                border.width: 2
                border.color: topBarRoot.host.cWhite35
                Text {
                    anchors.fill: parent
                    horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                    text: "JY"
                    textFormat: Text.PlainText
                    font.family: topBarRoot.host.fontMono; font.pixelSize: 9; font.bold: true
                    color: "#101114"
                }
            }
            Text {
                text: "YAMANOTE // OVERVIEW"
                textFormat: Text.PlainText
                color: topBarRoot.host.cText
                font.family: topBarRoot.host.fontUi
                font.pixelSize: topBarRoot.host.fsTitle
                font.bold: true
            }
        }
        Text {
            text: topBarRoot.host.filteredClients.length + (topBarRoot.host.filteredClients.length === 1 ? " train" : " trains") + " · JY-0" + topBarRoot.host.activeWsId + " · " + topBarRoot.host.sty.name
            textFormat: Text.PlainText
            color: topBarRoot.host.cTextDim
            font.family: topBarRoot.host.fontMono
            font.pixelSize: topBarRoot.host.fs10
        }
    }

    // Поиск (исправлен цикл двустороннего биндинга через onTextEdited + Connections)
    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: Math.round(38 * topBarRoot.host.densK)
        radius: topBarRoot.host.rad19
        color: topBarRoot.host.cSearchBg
        border.width: searchInput.activeFocus ? 1.5 : 1
        border.color: searchInput.activeFocus ? topBarRoot.host.cYamanote : topBarRoot.host.cSearchBorder

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: 10
            spacing: 8

            Text {
                text: "\uf002"
                textFormat: Text.PlainText
                font.family: topBarRoot.host.fontMono
                font.pixelSize: topBarRoot.host.fs12
                color: searchInput.activeFocus ? topBarRoot.host.cYamanote : topBarRoot.host.cTextDim
            }

            TextInput {
                id: searchInput
                Layout.fillWidth: true
                focus: true
                font.family: topBarRoot.host.fontUi
                font.pixelSize: topBarRoot.host.fs12
                color: topBarRoot.host.cText
                selectionColor: topBarRoot.host.cYamanote
                selectedTextColor: "#101114"
                clip: true
                selectByMouse: true
                onTextEdited: topBarRoot.host.searchQuery = text

                Connections {
                    target: topBarRoot.host
                    function onSearchQueryChanged() {
                        if (searchInput.text !== topBarRoot.host.searchQuery) {
                            searchInput.text = topBarRoot.host.searchQuery
                        }
                    }
                }

                Text {
                    anchors.fill: parent
                    verticalAlignment: Text.AlignVCenter
                    text: "Search windows, @ws, #line (#dev, #web), :float..."
                    textFormat: Text.PlainText
                    font.family: topBarRoot.host.fontUi
                    font.pixelSize: topBarRoot.host.fs11
                    color: topBarRoot.host.cTextDim
                    visible: searchInput.text === ""
                }

                Keys.onEscapePressed: {
                    if (topBarRoot.host.draggedAddress !== "") topBarRoot.host.resetDragState()
                    else if (topBarRoot.host.searchQuery !== "") topBarRoot.host.searchQuery = ""
                    else topBarRoot.host.closeOverview()
                }
                Keys.onReturnPressed: (event) => {
                    if (topBarRoot.host.currentSelectedClient) topBarRoot.host.focusClient(topBarRoot.host.currentSelectedClient)
                    event.accepted = true
                }
                Keys.onEnterPressed: (event) => {
                    if (topBarRoot.host.currentSelectedClient) topBarRoot.host.focusClient(topBarRoot.host.currentSelectedClient)
                    event.accepted = true
                }
                Keys.onDownPressed: {
                    if (topBarRoot.host.filteredClients.length > 0) topBarRoot.host.selectedWindowIdx = (topBarRoot.host.selectedWindowIdx + 1) % topBarRoot.host.filteredClients.length
                }
                Keys.onUpPressed: {
                    if (topBarRoot.host.filteredClients.length > 0) topBarRoot.host.selectedWindowIdx = (topBarRoot.host.selectedWindowIdx - 1 + topBarRoot.host.filteredClients.length) % topBarRoot.host.filteredClients.length
                }
                Keys.onRightPressed: (event) => {
                    if (searchInput.text === "" && topBarRoot.host.filteredClients.length > 0) {
                        topBarRoot.host.selectedWindowIdx = (topBarRoot.host.selectedWindowIdx + 1) % topBarRoot.host.filteredClients.length
                        event.accepted = true
                    }
                }
                Keys.onLeftPressed: (event) => {
                    if (searchInput.text === "" && topBarRoot.host.filteredClients.length > 0) {
                        topBarRoot.host.selectedWindowIdx = (topBarRoot.host.selectedWindowIdx - 1 + topBarRoot.host.filteredClients.length) % topBarRoot.host.filteredClients.length
                        event.accepted = true
                    }
                }
                Keys.onTabPressed: {
                    if (topBarRoot.host.filteredClients.length > 0) topBarRoot.host.selectedWindowIdx = (topBarRoot.host.selectedWindowIdx + 1) % topBarRoot.host.filteredClients.length
                }
                Keys.onPressed: (event) => {
                    topBarRoot.host.ctrlPressedDuringDrag = !!(event.modifiers & Qt.ControlModifier)
                    topBarRoot.host.shiftPressedDuringDrag = !!(event.modifiers & Qt.ShiftModifier)

                    if (topBarRoot.host.draggedAddress !== "" && (event.key === Qt.Key_Space || event.key === Qt.Key_T) && !event.isAutoRepeat) {
                        topBarRoot.host.pinCurrentWaypoint()
                        event.accepted = true
                        return
                    }
                    if (event.key >= Qt.Key_1 && event.key <= Qt.Key_9 && ((event.modifiers & Qt.AltModifier) || searchInput.text === "")) {
                        topBarRoot.host.switchWorkspace(event.key - Qt.Key_0)
                        event.accepted = true
                    } else if (event.key >= Qt.Key_F1 && event.key <= Qt.Key_F9) {
                        topBarRoot.host.switchWorkspace(event.key - Qt.Key_F1 + 1)
                        event.accepted = true
                    } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_J && topBarRoot.host.filteredClients.length > 0) {
                        topBarRoot.host.selectedWindowIdx = (topBarRoot.host.selectedWindowIdx + 1) % topBarRoot.host.filteredClients.length
                        event.accepted = true
                    } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_K && topBarRoot.host.filteredClients.length > 0) {
                        topBarRoot.host.selectedWindowIdx = (topBarRoot.host.selectedWindowIdx - 1 + topBarRoot.host.filteredClients.length) % topBarRoot.host.filteredClients.length
                        event.accepted = true
                    } else if ((event.modifiers & Qt.ControlModifier) && (event.modifiers & Qt.ShiftModifier) && event.key === Qt.Key_W && topBarRoot.host.currentSelectedClient) {
                        topBarRoot.host.forceKillWindow(topBarRoot.host.currentSelectedClient.pid, topBarRoot.host.currentSelectedClient.address)
                        event.accepted = true
                    } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_W && topBarRoot.host.currentSelectedClient) {
                        topBarRoot.host.closeWindow(topBarRoot.host.currentSelectedClient.address)
                        event.accepted = true
                    }
                }
                Keys.onReleased: (event) => {
                    topBarRoot.host.ctrlPressedDuringDrag = !!(event.modifiers & Qt.ControlModifier)
                    topBarRoot.host.shiftPressedDuringDrag = !!(event.modifiers & Qt.ShiftModifier)
                }
            }

            Rectangle {
                visible: topBarRoot.host.searchQuery !== ""
                Layout.preferredWidth: 20; Layout.preferredHeight: 20; radius: 10
                color: clrM.containsMouse ? topBarRoot.host.cText14 : topBarRoot.host.cText06
                Text {
                    anchors.fill: parent
                    horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                    text: "\uf00d"; textFormat: Text.PlainText
                    font.family: topBarRoot.host.fontMono; font.pixelSize: 10
                    color: topBarRoot.host.cTextDim
                }
                MouseArea {
                    id: clrM
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: topBarRoot.host.searchQuery = ""
                }
            }
        }
    }

    // Блок быстрого запуска (статическая модель host.quickLaunchDefs)
    Rectangle {
        Layout.preferredHeight: 36
        Layout.preferredWidth: quickLaunchRow.implicitWidth + 12
        radius: topBarRoot.host.rad18
        color: topBarRoot.host.cTopPillBg
        border.width: 1
        border.color: topBarRoot.host.cTopPillBorder

        Row {
            id: quickLaunchRow
            anchors.centerIn: parent
            spacing: 4

            Repeater {
                model: topBarRoot.host.quickLaunchDefs
                delegate: Rectangle {
                    id: qlBtn
                    required property var modelData
                    width: qlTxt.implicitWidth + 14
                    height: 26
                    radius: 13
                    color: qlMa.containsMouse ? Qt.alpha(qlBtn.modelData.col, 0.24) : topBarRoot.host.cBg65
                    border.width: 1
                    border.color: qlMa.containsMouse ? qlBtn.modelData.col : topBarRoot.host.cText12
                    scale: qlMa.pressed ? 0.94 : 1.0
                    Behavior on scale { enabled: topBarRoot.host.fxHeavy; NumberAnimation { duration: topBarRoot.host.dur(120) } }

                    Text {
                        id: qlTxt
                        anchors.fill: parent
                        horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                        text: qlBtn.modelData.label
                        textFormat: Text.PlainText
                        font.family: topBarRoot.host.fontMono
                        font.pixelSize: 10; font.bold: true
                        color: qlMa.containsMouse ? qlBtn.modelData.col : topBarRoot.host.cText
                    }

                    MouseArea {
                        id: qlMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: topBarRoot.host.dispatchAppOnWorkspace(topBarRoot.host.activeWsId, qlBtn.modelData.bins)
                    }
                }
            }
        }
    }

    // Переключатель TRANSIT HOLD
    Rectangle {
        id: transitHoldBtn
        Layout.preferredHeight: 36
        Layout.preferredWidth: trHoldRow.implicitWidth + 18
        radius: topBarRoot.host.rad18
        color: topBarRoot.host.transitHoldMode ? topBarRoot.host.cYamanote26 : (trHoldMa.containsMouse ? topBarRoot.host.cText10 : topBarRoot.host.cTopPillBg)
        border.width: topBarRoot.host.transitHoldMode ? 1.5 : 1
        border.color: topBarRoot.host.transitHoldMode ? topBarRoot.host.cYamanote : topBarRoot.host.cText12
        scale: trHoldMa.pressed ? 0.95 : 1.0
        Behavior on scale { enabled: topBarRoot.host.fxHeavy; NumberAnimation { duration: topBarRoot.host.dur(140) } }

        Row {
            id: trHoldRow
            anchors.centerIn: parent
            spacing: 6
            Rectangle {
                width: 7; height: 7; radius: 3.5
                anchors.verticalCenter: parent.verticalCenter
                color: topBarRoot.host.transitHoldMode ? topBarRoot.host.cYamanote : topBarRoot.host.cTextDim
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "TRANSIT"
                textFormat: Text.PlainText
                font.family: topBarRoot.host.fontMono; font.pixelSize: 10; font.bold: true
                color: topBarRoot.host.transitHoldMode ? topBarRoot.host.cYamanote : topBarRoot.host.cText
            }
        }

        MouseArea {
            id: trHoldMa
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: topBarRoot.host.transitHoldMode = !topBarRoot.host.transitHoldMode
        }
    }

    // Слайдер прозрачности (15%..100%)
    Rectangle {
        id: opacityPill
        Layout.preferredHeight: 36
        Layout.preferredWidth: 146
        radius: topBarRoot.host.rad18
        color: topBarRoot.host.cTopPillBg
        border.width: 1
        border.color: topBarRoot.host.userOpacityOverride >= 0 ? topBarRoot.host.cYamanote : topBarRoot.host.cTopPillBorder

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 9
            anchors.rightMargin: 9
            spacing: 5

            Rectangle {
                Layout.preferredWidth: 20; Layout.preferredHeight: 20; radius: 10
                color: opIconMa.containsMouse ? topBarRoot.host.cYamanote25 : topBarRoot.host.cText08Alpha
                Text {
                    anchors.fill: parent
                    horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                    text: "\uf06e"; textFormat: Text.PlainText
                    font.family: topBarRoot.host.fontMono; font.pixelSize: 9
                    color: topBarRoot.host.userOpacityOverride >= 0 ? topBarRoot.host.cYamanote : topBarRoot.host.cText
                }
                MouseArea {
                    id: opIconMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: topBarRoot.host.cycleOpacityPreset()
                }
            }

            Item {
                id: opTrack
                Layout.fillWidth: true
                Layout.preferredHeight: 20
                readonly property real normAlpha: (topBarRoot.host.effectivePanelAlpha - 0.15) / 0.85

                function updateFromX(mx: real): void {
                    const ratio = Math.max(0, Math.min(1, mx / Math.max(1, width)))
                    topBarRoot.host.userOpacityOverride = Math.round((0.15 + ratio * 0.85) * 100) / 100
                }

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width; height: 4; radius: 2
                    color: topBarRoot.host.cText16Alpha
                    Rectangle {
                        height: 4; radius: 2
                        width: Math.max(4, Math.round(parent.width * opTrack.normAlpha))
                        color: topBarRoot.host.cYamanote
                    }
                }

                Rectangle {
                    width: 10; height: 10; radius: 5
                    anchors.verticalCenter: parent.verticalCenter
                    x: Math.max(0, Math.min(parent.width - width, Math.round((parent.width - width) * opTrack.normAlpha)))
                    color: "#ffffff"
                    border.width: 2
                    border.color: topBarRoot.host.cYamanote
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: false
                    preventStealing: true
                    cursorShape: Qt.PointingHandCursor
                    onPressed: (mouse) => opTrack.updateFromX(mouse.x)
                    onPositionChanged: (mouse) => { if (pressed) opTrack.updateFromX(mouse.x) }
                }
            }

            Text {
                text: Math.round(topBarRoot.host.effectivePanelAlpha * 100) + "%"
                textFormat: Text.PlainText
                font.family: topBarRoot.host.fontMono; font.pixelSize: 10; font.bold: true
                color: topBarRoot.host.userOpacityOverride >= 0 ? topBarRoot.host.cYamanote : topBarRoot.host.cTextDim
                Layout.preferredWidth: 30
                horizontalAlignment: Text.AlignRight
            }
        }

        WheelHandler {
            onWheel: (event) => {
                const base = topBarRoot.host.userOpacityOverride >= 0 ? topBarRoot.host.userOpacityOverride : topBarRoot.host.panelAlpha
                const delta = event.angleDelta.y > 0 ? 0.05 : -0.05
                topBarRoot.host.userOpacityOverride = Math.max(0.15, Math.min(1.0, Math.round((base + delta) * 100) / 100))
            }
        }
    }

    // Кнопка Style
    Rectangle {
        Layout.preferredHeight: 36
        Layout.preferredWidth: stBtnRow.implicitWidth + 18
        radius: topBarRoot.host.rad18
        color: stBtnM.containsMouse ? topBarRoot.host.cAccent24 : topBarRoot.host.cTopPillBg
        border.width: 1
        border.color: stBtnM.containsMouse ? topBarRoot.host.accent : topBarRoot.host.cTopPillBorder
        scale: stBtnM.pressed ? 0.95 : ((stBtnM.containsMouse && topBarRoot.host.hoverFx) ? 1.03 : 1.0)
        Behavior on scale { enabled: topBarRoot.host.fxHeavy; NumberAnimation { duration: topBarRoot.host.dur(180); easing.type: topBarRoot.host.easeEmph; easing.overshoot: topBarRoot.host.overshoot } }

        Row {
            id: stBtnRow
            anchors.centerIn: parent
            spacing: 5
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "\uf1fc"; textFormat: Text.PlainText
                font.family: topBarRoot.host.fontMono; font.pixelSize: 11
                color: topBarRoot.host.accent
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "Style"; textFormat: Text.PlainText
                font.family: topBarRoot.host.fontUi; font.pixelSize: topBarRoot.host.fs11; font.bold: true
                color: topBarRoot.host.cText
            }
        }

        MouseArea {
            id: stBtnM
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: topBarRoot.host.openAppearanceSettings()
        }
    }

    StyleTriggerBtn_UI {
        Layout.alignment: Qt.AlignVCenter
        moduleId: "overview"
        moduleTitle: "Overview"
        btnSize: 28
    }

    // Кнопка закрытия
    Rectangle {
        Layout.preferredWidth: 36
        Layout.preferredHeight: 36
        radius: topBarRoot.host.rad18
        color: closeMa.containsMouse ? topBarRoot.host.cDanger24 : topBarRoot.host.cTopPillBg
        border.width: 1
        border.color: closeMa.containsMouse ? topBarRoot.host.cDanger : topBarRoot.host.cTopPillBorder
        scale: closeMa.pressed ? 0.94 : 1.0
        Behavior on scale { enabled: topBarRoot.host.fxHeavy; NumberAnimation { duration: topBarRoot.host.dur(160); easing.type: topBarRoot.host.easeEmph } }

        Text {
            anchors.fill: parent
            horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
            text: "\uf00d"; textFormat: Text.PlainText
            font.family: topBarRoot.host.fontMono; font.pixelSize: topBarRoot.host.fs13
            color: closeMa.containsMouse ? topBarRoot.host.cDanger : topBarRoot.host.cText
        }

        MouseArea {
            id: closeMa
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: topBarRoot.host.closeOverview()
        }
    }
}
