pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../theme"
import "../../services"
import "../Shared"

Rectangle {
    id: panelRoot

    required property var power

    implicitHeight: Math.round(panelCol.implicitHeight + 36)
    color: power.cPanelBg
    radius: power.radOuter
    border.width: 1
    border.color: power.isGraceActive ? power.cDanger : power.cBorder

    readonly property var tabMeta: [
        { "idx": 0, "key": "1", "label": "Triggers" },
        { "idx": 1, "key": "2", "label": "Display"  },
        { "idx": 2, "key": "3", "label": "Timer"    },
        { "idx": 3, "key": "4", "label": "☕ Coffee" }
    ]

    function tabHasActive(idx: int): bool {
        if (idx === 0) return power.watcherArmed;
        if (idx === 1) return !power.idleEnabled;
        if (idx === 2) return power.timerRunning;
        return power.keepAwake;
    }

    // Lazy Manga-Edit chrome (only loaded in manga theme when open)
    Loader {
        anchors.fill: parent
        active: panelRoot.power.isOpen && Theme.uiIsManga && !Theme.uiPerfMode
        sourceComponent: MangaEditChrome_UI {
            accent: panelRoot.power.cAccent
            radius: panelRoot.radius
            isDark: panelRoot.power.isDark
            perfMode: Theme.uiPerfMode
            fxEnabled: Theme.uiFxEnabled
            durMul: Theme.uiDurMul
            tagText: "DEVX // POWER"
        }
    }

    ColumnLayout {
        id: panelCol
        anchors.fill: parent
        anchors.margins: 18
        spacing: 12

        // =====================================================================
        // HEADER: DevX Panel Title + Live Clock
        // =====================================================================
        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            ColumnLayout {
                spacing: 2

                Text {
                    text: "POWER & AUTOMATION"
                    textFormat: Text.PlainText
                    font.family: panelRoot.power.fontMono
                    font.pixelSize: 11
                    font.weight: Font.Bold
                    font.letterSpacing: 1.4
                    color: panelRoot.power.cAccent
                }

                Text {
                    text: panelRoot.power.clockDateStr + " · " + panelRoot.power.kernelLabel
                    textFormat: Text.PlainText
                    font.family: panelRoot.power.fontSans
                    font.pixelSize: 11
                    color: panelRoot.power.cTextDim
                }
            }

            Item { Layout.fillWidth: true }

            Text {
                text: panelRoot.power.clockTimeStr
                textFormat: Text.PlainText
                font.family: panelRoot.power.fontMono
                font.pixelSize: 22
                font.weight: Font.Bold
                color: panelRoot.power.cText
            }
        }

        // =====================================================================
        // TAB BAR: 1 Triggers | 2 Display | 3 Timer | 4 ☕ Coffee
        // =====================================================================
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 36
            radius: panelRoot.power.rad10
            color: panelRoot.power.cTileBg
            border.width: 1
            border.color: panelRoot.power.cHairline

            RowLayout {
                anchors.fill: parent
                anchors.margins: 3
                spacing: 4

                Repeater {
                    model: panelRoot.tabMeta

                    delegate: Rectangle {
                        id: tabBtn
                        required property var modelData
                        readonly property bool sel: panelRoot.power.centerTab === modelData.idx
                        readonly property bool hasAct: panelRoot.tabHasActive(modelData.idx)

                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: panelRoot.power.rad8
                        color: sel
                               ? (modelData.idx === 3 && hasAct ? panelRoot.power.cWarning16 : panelRoot.power.cAccent14)
                               : (tabMa.containsMouse ? panelRoot.power.cHoverTint : "transparent")
                        border.width: sel ? 1 : 0
                        border.color: (modelData.idx === 3 && hasAct)
                                      ? Qt.alpha(panelRoot.power.cWarning, 0.55)
                                      : Qt.alpha(panelRoot.power.cAccent, 0.45)

                        Row {
                            anchors.centerIn: parent
                            spacing: 5

                            Text {
                                text: tabBtn.modelData.label
                                textFormat: Text.PlainText
                                font.family: panelRoot.power.fontSans
                                font.pixelSize: 12
                                font.weight: tabBtn.sel ? Font.DemiBold : Font.Medium
                                color: tabBtn.sel
                                       ? ((tabBtn.modelData.idx === 3 && tabBtn.hasAct)
                                          ? panelRoot.power.cWarning
                                          : panelRoot.power.cAccent)
                                       : panelRoot.power.cTextDim
                            }

                            Rectangle {
                                visible: tabBtn.hasAct
                                width: 6
                                height: 6
                                radius: 3
                                color: tabBtn.modelData.idx === 3
                                       ? panelRoot.power.cWarning
                                       : panelRoot.power.cDanger
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            id: tabMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: panelRoot.power.switchCenterTab(tabBtn.modelData.idx)
                        }
                    }
                }
            }
        }

        // =====================================================================
        // CONTENT AREA (Lazy Loaders for all 4 tabs)
        // =====================================================================
        Flickable {
            id: tabFlick
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.preferredHeight: Math.round(Math.max(250, activeTabHeight))
            contentWidth: width
            contentHeight: tabHost.implicitHeight
            clip: true
            pixelAligned: true
            interactive: contentHeight > height
            boundsBehavior: Flickable.StopAtBounds

            readonly property real activeTabHeight: {
                if (panelRoot.power.centerTab === 0 && watcherLoader.item) return watcherLoader.item.implicitHeight;
                if (panelRoot.power.centerTab === 1 && displayLoader.item) return displayLoader.item.implicitHeight;
                if (panelRoot.power.centerTab === 2 && timerLoader.item) return timerLoader.item.implicitHeight;
                if (panelRoot.power.centerTab === 3 && coffeeLoader.item) return coffeeLoader.item.implicitHeight;
                return 300;
            }

            Item {
                id: tabHost
                width: tabFlick.width
                implicitHeight: Math.round(tabFlick.activeTabHeight)
                opacity: panelRoot.power.tabReveal

                Loader {
                    id: watcherLoader
                    anchors.left: parent.left
                    anchors.right: parent.right
                    active: panelRoot.power.isOpen && panelRoot.power.centerTab === 0
                    visible: active
                    sourceComponent: PowerWatcherView_UX { power: panelRoot.power }
                }

                Loader {
                    id: displayLoader
                    anchors.left: parent.left
                    anchors.right: parent.right
                    active: panelRoot.power.isOpen && panelRoot.power.centerTab === 1
                    visible: active
                    sourceComponent: PowerDisplayView_UX { power: panelRoot.power }
                }

                Loader {
                    id: timerLoader
                    anchors.left: parent.left
                    anchors.right: parent.right
                    active: panelRoot.power.isOpen && panelRoot.power.centerTab === 2
                    visible: active
                    sourceComponent: PowerTimerView_UX { power: panelRoot.power }
                }

                Loader {
                    id: coffeeLoader
                    anchors.left: parent.left
                    anchors.right: parent.right
                    active: panelRoot.power.isOpen && panelRoot.power.centerTab === 3
                    visible: active
                    sourceComponent: PowerCoffeeView_UX { power: panelRoot.power }
                }
            }
        }

        // =====================================================================
        // FOOTER: Quick Policy Summary + CPU / Eco / Guard / Coffee Pills
        // =====================================================================
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            color: panelRoot.power.cHairline
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 8

            // Compact live status strip (clickable jumps)
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Text {
                    text: "IDLE " + (panelRoot.power.idleEnabled
                          ? (panelRoot.power.fmtDur(panelRoot.power.effScreenOff) + "/" + panelRoot.power.fmtDur(panelRoot.power.lockSec))
                          : "OFF")
                    textFormat: Text.PlainText
                    font.family: panelRoot.power.fontMono
                    font.pixelSize: 10
                    font.weight: Font.Medium
                    color: panelRoot.power.cTextDim

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: panelRoot.power.switchCenterTab(1)
                    }
                }

                Text {
                    text: "·"
                    textFormat: Text.PlainText
                    font.family: panelRoot.power.fontMono
                    font.pixelSize: 10
                    color: panelRoot.power.cTextDim
                }

                Text {
                    text: panelRoot.power.keepAwake
                          ? ("☕ " + (panelRoot.power.keepAwakeUntil > 0
                                      ? panelRoot.power.fmtLeft(panelRoot.power.keepAwakeUntil - panelRoot.power.nowMs)
                                      : "∞"))
                          : "☕ OFF"
                    textFormat: Text.PlainText
                    font.family: panelRoot.power.fontMono
                    font.pixelSize: 10
                    font.weight: panelRoot.power.keepAwake ? Font.Bold : Font.Medium
                    color: panelRoot.power.keepAwake ? panelRoot.power.cWarning : panelRoot.power.cTextDim

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: panelRoot.power.switchCenterTab(3)
                    }
                }

                Item { Layout.fillWidth: true }

                Text {
                    text: panelRoot.power.timerRunning
                          ? ("TMR " + panelRoot.power.formatDuration(panelRoot.power.timerRemainingSec))
                          : (panelRoot.power.watcherArmed ? "TRIG ARMED" : "READY")
                    textFormat: Text.PlainText
                    font.family: panelRoot.power.fontMono
                    font.pixelSize: 10
                    font.weight: (panelRoot.power.timerRunning || panelRoot.power.watcherArmed) ? Font.Bold : Font.Medium
                    color: (panelRoot.power.timerRunning || panelRoot.power.watcherArmed)
                           ? panelRoot.power.cDanger
                           : panelRoot.power.cTextDim

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: panelRoot.power.switchCenterTab(panelRoot.power.timerRunning ? 2 : 0)
                    }
                }
            }

            // Quick Toggle Chips Row: CPU Profile | Hypr Eco | Click Guard | Coffee Quick
            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                // CPU Profile
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 28
                    radius: panelRoot.power.rad8
                    color: cpuMa.containsMouse ? panelRoot.power.cHoverTint : panelRoot.power.cTileBg
                    border.width: 1
                    border.color: SystemState.powerProfile === "performance"
                                  ? Qt.alpha(panelRoot.power.cDanger, 0.5)
                                  : (SystemState.powerProfile === "power-saver"
                                     ? Qt.alpha(panelRoot.power.cSuccess, 0.5)
                                     : panelRoot.power.cHairline)

                    Text {
                        anchors.centerIn: parent
                        text: "CPU " + (SystemState.powerProfile === "power-saver" ? "ECO"
                                      : (SystemState.powerProfile === "performance" ? "TURBO" : "BAL"))
                        textFormat: Text.PlainText
                        font.family: panelRoot.power.fontMono
                        font.pixelSize: 10
                        font.weight: Font.Bold
                        color: SystemState.powerProfile === "performance" ? panelRoot.power.cDanger
                             : (SystemState.powerProfile === "power-saver" ? panelRoot.power.cSuccess : panelRoot.power.cText)
                    }

                    MouseArea {
                        id: cpuMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: panelRoot.power.cyclePowerProfile()
                    }
                }

                // Hypr Eco
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 28
                    radius: panelRoot.power.rad8
                    color: panelRoot.power.hyprEcoMode
                           ? panelRoot.power.cSuccess16
                           : (ecoMa.containsMouse ? panelRoot.power.cHoverTint : panelRoot.power.cTileBg)
                    border.width: 1
                    border.color: panelRoot.power.hyprEcoMode
                                  ? Qt.alpha(panelRoot.power.cSuccess, 0.55)
                                  : panelRoot.power.cHairline

                    Text {
                        anchors.centerIn: parent
                        text: panelRoot.power.hyprEcoMode ? "ECO ON" : "ECO OFF"
                        textFormat: Text.PlainText
                        font.family: panelRoot.power.fontMono
                        font.pixelSize: 10
                        font.weight: Font.Bold
                        color: panelRoot.power.hyprEcoMode ? panelRoot.power.cSuccess : panelRoot.power.cTextDim
                    }

                    MouseArea {
                        id: ecoMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: panelRoot.power.toggleHyprEcoMode()
                    }
                }

                // Click Guard
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 28
                    radius: panelRoot.power.rad8
                    color: panelRoot.power.requireConfirm
                           ? panelRoot.power.cAccent14
                           : (guardMa.containsMouse ? panelRoot.power.cHoverTint : panelRoot.power.cTileBg)
                    border.width: 1
                    border.color: panelRoot.power.requireConfirm
                                  ? Qt.alpha(panelRoot.power.cAccent, 0.45)
                                  : panelRoot.power.cHairline

                    Text {
                        anchors.centerIn: parent
                        text: panelRoot.power.requireConfirm ? "GUARD ON" : "GUARD OFF"
                        textFormat: Text.PlainText
                        font.family: panelRoot.power.fontMono
                        font.pixelSize: 10
                        font.weight: Font.Bold
                        color: panelRoot.power.requireConfirm ? panelRoot.power.cAccent : panelRoot.power.cTextDim
                    }

                    MouseArea {
                        id: guardMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            panelRoot.power.confirmSec = panelRoot.power.confirmSec > 0 ? 0 : 4;
                            panelRoot.power.requireConfirm = panelRoot.power.confirmSec > 0;
                            panelRoot.power.savePowerCfg();
                            panelRoot.power.flashStatus(panelRoot.power.requireConfirm ? "Click Guard on" : "Click Guard off");
                        }
                    }
                }

                // Quick Coffee Toggle
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 28
                    radius: panelRoot.power.rad8
                    color: panelRoot.power.keepAwake
                           ? panelRoot.power.cWarning16
                           : (cofQuickMa.containsMouse ? panelRoot.power.cHoverTint : panelRoot.power.cTileBg)
                    border.width: 1
                    border.color: panelRoot.power.keepAwake
                                  ? Qt.alpha(panelRoot.power.cWarning, 0.55)
                                  : panelRoot.power.cHairline

                    Text {
                        anchors.centerIn: parent
                        text: panelRoot.power.keepAwake ? "☕ AWAKE" : "☕ COFFEE"
                        textFormat: Text.PlainText
                        font.family: panelRoot.power.fontMono
                        font.pixelSize: 10
                        font.weight: Font.Bold
                        color: panelRoot.power.keepAwake ? panelRoot.power.cWarning : panelRoot.power.cTextDim
                    }

                    MouseArea {
                        id: cofQuickMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: panelRoot.power.toggleCoffeeQuick()
                    }
                }
            }
        }
    }
}
