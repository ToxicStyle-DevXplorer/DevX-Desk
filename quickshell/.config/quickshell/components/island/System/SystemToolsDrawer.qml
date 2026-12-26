pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../../theme"

Rectangle {
    id: toolsRoot
    required property var sysRoot
    readonly property var sty: sysRoot.sty

    radius: toolsRoot.sty.rad(4)
    color: toolsRoot.sty.card
    border.width: 1
    border.color: toolsRoot.sty.border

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
                textFormat: Text.PlainText
                font.family: toolsRoot.sty.fontMono
                font.pixelSize: 10
                color: toolsRoot.sysRoot.fanBoostActive ? toolsRoot.sty.info : toolsRoot.sty.textDim

                RotationAnimator on rotation {
                    from: 0
                    to: 360
                    duration: toolsRoot.sysRoot.fanBoostActive ? 450 : 1600
                    loops: Animation.Infinite
                    running: toolsRoot.sysRoot.isCurrentTab && toolsRoot.sysRoot.activeDrawer === "tools"
                             && (toolsRoot.sysRoot.fanRpm > 0 || toolsRoot.sysRoot.fanBoostActive)
                             && toolsRoot.sty.allowAnims
                }
            }

            Text {
                text: toolsRoot.sysRoot.fanRpm > 0 ? (toolsRoot.sysRoot.fanRpm + " RPM") : "FAN AUTO"
                textFormat: Text.PlainText
                font.family: toolsRoot.sty.fontMono
                font.pixelSize: 9
                font.bold: true
                color: toolsRoot.sysRoot.fanBoostActive ? toolsRoot.sty.info : toolsRoot.sty.text
            }

            Text {
                text: "· iGPU " + (toolsRoot.sysRoot.igpuTemp >= 0 ? (toolsRoot.sysRoot.igpuTemp + "°") : "--")
                      + " · NVMe " + (toolsRoot.sysRoot.nvmeTemp >= 0 ? (toolsRoot.sysRoot.nvmeTemp + "°") : "--")
                textFormat: Text.PlainText
                font.family: toolsRoot.sty.fontMono
                font.pixelSize: 8
                color: toolsRoot.sty.textDim
            }

            Item { Layout.fillWidth: true }

            Rectangle {
                radius: 3
                Layout.preferredWidth: fanBtnTxt.implicitWidth + 10
                Layout.preferredHeight: 18
                color: toolsRoot.sysRoot.fanBoostActive ? toolsRoot.sty.info : (fanHover.hovered ? Qt.alpha(toolsRoot.sty.info, 0.22) : toolsRoot.sty.trackBg)
                border.width: 1
                border.color: toolsRoot.sysRoot.fanBoostActive ? toolsRoot.sty.info : toolsRoot.sty.border
                Behavior on color { enabled: toolsRoot.sty.allowAnims; ColorAnimation { duration: toolsRoot.sysRoot.animFast } }

                Text {
                    id: fanBtnTxt
                    anchors.centerIn: parent
                    text: toolsRoot.sysRoot.fanBoostActive ? ("MAX " + toolsRoot.sysRoot.fanBoostLeftSec + "s") : "FAN MAX 2M"
                    textFormat: Text.PlainText
                    font.family: toolsRoot.sty.fontMono
                    font.pixelSize: 8
                    font.bold: true
                    color: toolsRoot.sysRoot.fanBoostActive ? toolsRoot.sty.onAccent : toolsRoot.sty.info
                }
                HoverHandler { id: fanHover; enabled: toolsRoot.sysRoot.isCurrentTab }
                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: false
                    cursorShape: Qt.PointingHandCursor
                    onClicked: toolsRoot.sysRoot.triggerFanBoost()
                }
            }
        }

        // Строка 2: Утилиты (TRIM, SPECS, BTOP/HTOP/NVTOP/LOGS)
        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Text {
                text: "ZOMB " + toolsRoot.sysRoot.zombieCount + " · UPD " + toolsRoot.sysRoot.pkgUpdatesCount
                textFormat: Text.PlainText
                font.family: toolsRoot.sty.fontMono
                font.pixelSize: 8
                color: toolsRoot.sysRoot.zombieCount > 0 ? toolsRoot.sty.warningSolid : toolsRoot.sty.textDim
            }

            Item { Layout.fillWidth: true }

            Rectangle {
                radius: 3
                Layout.preferredWidth: trimBtnTxt.implicitWidth + 10
                Layout.preferredHeight: 18
                color: trimHover.hovered ? toolsRoot.sty.accent : toolsRoot.sty.trackBg
                border.width: 1
                border.color: trimHover.hovered ? toolsRoot.sty.accent : toolsRoot.sty.border
                Behavior on color { enabled: toolsRoot.sty.allowAnims; ColorAnimation { duration: toolsRoot.sysRoot.animFast } }

                Text {
                    id: trimBtnTxt
                    anchors.centerIn: parent
                    text: "TRIM RAM"
                    textFormat: Text.PlainText
                    font.family: toolsRoot.sty.fontMono
                    font.pixelSize: 8
                    font.bold: true
                    color: trimHover.hovered ? toolsRoot.sty.onAccent : toolsRoot.sty.text
                }
                HoverHandler { id: trimHover; enabled: toolsRoot.sysRoot.isCurrentTab }
                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: false
                    cursorShape: Qt.PointingHandCursor
                    onClicked: toolsRoot.sysRoot.trimRamCaches()
                }
            }

            Rectangle {
                radius: 3
                Layout.preferredWidth: specsBtnTxt.implicitWidth + 10
                Layout.preferredHeight: 18
                color: specsHover.hovered ? toolsRoot.sty.successSolid : toolsRoot.sty.trackBg
                border.width: 1
                border.color: specsHover.hovered ? toolsRoot.sty.successSolid : toolsRoot.sty.border
                Behavior on color { enabled: toolsRoot.sty.allowAnims; ColorAnimation { duration: toolsRoot.sysRoot.animFast } }

                Text {
                    id: specsBtnTxt
                    anchors.centerIn: parent
                    text: "SPECS"
                    textFormat: Text.PlainText
                    font.family: toolsRoot.sty.fontMono
                    font.pixelSize: 8
                    font.bold: true
                    color: specsHover.hovered ? toolsRoot.sty.onAccent : toolsRoot.sty.text
                }
                HoverHandler { id: specsHover; enabled: toolsRoot.sysRoot.isCurrentTab }
                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: false
                    cursorShape: Qt.PointingHandCursor
                    onClicked: toolsRoot.sysRoot.copyFastfetchSummary()
                }
            }

            Rectangle {
                radius: 3
                Layout.preferredWidth: toolBtnTxt.implicitWidth + 10
                Layout.preferredHeight: 18
                color: toolHover.hovered ? toolsRoot.sty.accent : Qt.alpha(toolsRoot.sty.accent, 0.16)
                border.width: 1
                border.color: toolsRoot.sty.accent
                Behavior on color { enabled: toolsRoot.sty.allowAnims; ColorAnimation { duration: toolsRoot.sysRoot.animFast } }

                Text {
                    id: toolBtnTxt
                    anchors.centerIn: parent
                    text: toolsRoot.sysRoot.monitorTools[toolsRoot.sysRoot.monitorToolIdx]
                    textFormat: Text.PlainText
                    font.family: toolsRoot.sty.fontMono
                    font.pixelSize: 8
                    font.bold: true
                    color: toolHover.hovered ? toolsRoot.sty.onAccent : toolsRoot.sty.accent
                }
                HoverHandler { id: toolHover; enabled: toolsRoot.sysRoot.isCurrentTab }
                WheelHandler {
                    onWheel: (event) => {
                        let dir = event.angleDelta.y > 0 ? -1 : 1;
                        toolsRoot.sysRoot.monitorToolIdx = (toolsRoot.sysRoot.monitorToolIdx + dir + toolsRoot.sysRoot.monitorTools.length) % toolsRoot.sysRoot.monitorTools.length;
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: false
                    cursorShape: Qt.PointingHandCursor
                    onClicked: toolsRoot.sysRoot.launchMonitorTool()
                }
            }
        }
    }
}
