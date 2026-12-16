import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import "../../../theme"
import "../../../services"
import ".."

Rectangle {
    required property var sysRoot
    visible: sysRoot.activeDrawer === "tools"
    enabled: sysRoot.activeDrawer === "tools"
    Layout.fillWidth: true
    Layout.preferredHeight: 56
    radius: Theme.uiRad(4)
    color: Qt.rgba(0.03, 0.05, 0.08, 0.55)
    border.width: 1
    border.color: Theme.uiBorder

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 6
        spacing: 4

        // Строка 1: Охлаждение и температуры iGPU / NVMe
        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Text {
                text: "󰈐"
                font.family: Theme.uiFontMono
                font.pixelSize: 10
                color: sysRoot.fanBoostActive ? "#38BDF8" : Theme.uiTextDim

                RotationAnimator on rotation {
                    from: 0
                    to: 360
                    duration: sysRoot.fanBoostActive ? 450 : 1600
                    loops: Animation.Infinite
                    running: (sysRoot.isCurrentTab && sysRoot.activeDrawer === "tools" && (sysRoot.fanRpm > 0 || sysRoot.fanBoostActive)) && Theme.uiAllowAnims
                }
            }

            Text {
                text: sysRoot.fanRpm > 0 ? (sysRoot.fanRpm + " RPM") : "FAN AUTO"
                font.family: Theme.uiFontMono
                font.pixelSize: 9
                font.bold: true
                color: sysRoot.fanBoostActive ? "#38BDF8" : Theme.uiText
            }

            Text {
                text: "· iGPU " + (sysRoot.igpuTemp >= 0 ? (sysRoot.igpuTemp + "°") : "--")
                      + " · NVMe " + (sysRoot.nvmeTemp >= 0 ? (sysRoot.nvmeTemp + "°") : "--")
                font.family: Theme.uiFontMono
                font.pixelSize: 8
                color: Theme.uiTextDim
            }

            Item { Layout.fillWidth: true }

            Rectangle {
                radius: 3
                implicitWidth: fanBtnTxt.implicitWidth + 10
                implicitHeight: 18
                color: sysRoot.fanBoostActive ? "#38BDF8" : (fanHover.hovered ? Qt.rgba(0.22, 0.74, 0.97, 0.22) : Theme.uiCard)
                border.width: 1
                border.color: sysRoot.fanBoostActive ? "#38BDF8" : Theme.uiBorder
                Behavior on color { ColorAnimation { duration: sysRoot.animFast } }

                Text {
                    id: fanBtnTxt
                    anchors.centerIn: parent
                    text: sysRoot.fanBoostActive ? ("MAX " + sysRoot.fanBoostLeftSec + "s") : "FAN MAX 2M"
                    font.family: Theme.uiFontMono
                    font.pixelSize: 8
                    font.bold: true
                    color: sysRoot.fanBoostActive ? Theme.uiOnAccent : "#38BDF8"
                }
                HoverHandler { id: fanHover }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: sysRoot.triggerFanBoost()
                }
            }
        }

        // Строка 2: Утилиты (TRIM, SPECS, BTOP/HTOP/NVTOP/LOGS)
        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Text {
                text: "ZOMB " + sysRoot.zombieCount + " · UPD " + sysRoot.pkgUpdatesCount
                font.family: Theme.uiFontMono
                font.pixelSize: 8
                color: sysRoot.zombieCount > 0 ? "#F59E0B" : Theme.uiTextDim
            }

            Item { Layout.fillWidth: true }

            Rectangle {
                radius: 3
                implicitWidth: trimBtnTxt.implicitWidth + 10
                implicitHeight: 18
                color: trimHover.hovered ? Theme.uiAccent : Theme.uiCard
                border.width: 1
                border.color: trimHover.hovered ? Theme.uiAccent : Theme.uiBorder
                Behavior on color { ColorAnimation { duration: sysRoot.animFast } }

                Text {
                    id: trimBtnTxt
                    anchors.centerIn: parent
                    text: "TRIM RAM"
                    font.family: Theme.uiFontMono
                    font.pixelSize: 8
                    font.bold: true
                    color: trimHover.hovered ? Theme.uiOnAccent : Theme.uiText
                }
                HoverHandler { id: trimHover }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: sysRoot.trimRamCaches()
                }
            }

            Rectangle {
                radius: 3
                implicitWidth: specsBtnTxt.implicitWidth + 10
                implicitHeight: 18
                color: specsHover.hovered ? "#22C55E" : Theme.uiCard
                border.width: 1
                border.color: specsHover.hovered ? "#22C55E" : Theme.uiBorder
                Behavior on color { ColorAnimation { duration: sysRoot.animFast } }

                Text {
                    id: specsBtnTxt
                    anchors.centerIn: parent
                    text: "SPECS"
                    font.family: Theme.uiFontMono
                    font.pixelSize: 8
                    font.bold: true
                    color: specsHover.hovered ? Theme.uiOnAccent : Theme.uiText
                }
                HoverHandler { id: specsHover }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: sysRoot.copyFastfetchSummary()
                }
            }

            Rectangle {
                radius: 3
                implicitWidth: toolBtnTxt.implicitWidth + 10
                implicitHeight: 18
                color: toolHover.hovered ? Theme.uiAccent : Qt.rgba(Theme.uiAccent.r, Theme.uiAccent.g, Theme.uiAccent.b, 0.16)
                border.width: 1
                border.color: Theme.uiAccent
                Behavior on color { ColorAnimation { duration: sysRoot.animFast } }

                Text {
                    id: toolBtnTxt
                    anchors.centerIn: parent
                    text: sysRoot.monitorTools[sysRoot.monitorToolIdx]
                    font.family: Theme.uiFontMono
                    font.pixelSize: 8
                    font.bold: true
                    color: toolHover.hovered ? Theme.uiOnAccent : Theme.uiAccent
                }
                HoverHandler { id: toolHover }
                WheelHandler {
                    onWheel: (event) => {
                        let dir = event.angleDelta.y > 0 ? -1 : 1;
                        sysRoot.monitorToolIdx = (sysRoot.monitorToolIdx + dir + sysRoot.monitorTools.length) % sysRoot.monitorTools.length;
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: sysRoot.launchMonitorTool()
                }
            }
        }
    }
}
