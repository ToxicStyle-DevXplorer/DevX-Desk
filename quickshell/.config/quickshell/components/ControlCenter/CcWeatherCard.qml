import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../../theme"
import "../../services"

Rectangle {
    required property var cc
    id: weatherCard
    Layout.fillWidth: true
    Layout.preferredHeight: 96
    radius: Theme.radiusInner
    color: Theme.bgCard
    border.width: 1
    border.color: Theme.borderDefault
    clip: true

    readonly property string cond: (SystemState.weatherCond || "").toUpperCase()
    readonly property bool isRain: cond === "RAIN" || cond === "STORM" || SystemState.rainStatus === "RAINING NOW"
    readonly property bool isCloudy: cond === "CLOUDY"
    readonly property bool isFog: cond === "FOG"
    readonly property bool isClear: cond === "CLEAR"
    readonly property bool isSnow: cond === "SNOW"

    // Фоновый слой погодных эффектов
    Item {
        anchors.fill: parent
        z: 0

        // 1. ЯСНО (CLEAR): вращающееся неоновое солнышко с ореолом
        Item {
            visible: weatherCard.isClear
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.rightMargin: 18
            anchors.topMargin: 16
            width: 34
            height: 34

            Rectangle {
                anchors.centerIn: parent
                width: 32
                height: 32
                radius: 16
                color: Theme.accentPrimary
                opacity: 0.14
                SequentialAnimation on scale {
                    running: weatherCard.isClear && SystemState.controlCenterOpen
                    loops: Animation.Infinite
                    NumberAnimation { to: 1.25; duration: 1600; easing.type: Easing.InOutSine }
                    NumberAnimation { to: 0.95; duration: 1600; easing.type: Easing.InOutSine }
                }
            }

            Text {
                anchors.centerIn: parent
                text: "󰖙"
                font.family: Theme.fontMono
                font.pixelSize: 22
                color: Theme.accentPrimary
                opacity: 0.55
                RotationAnimator on rotation {
                    from: 0; to: 360; duration: 18000
                    loops: Animation.Infinite
                    running: weatherCard.isClear && SystemState.controlCenterOpen
                }
            }
        }

        // 2. ОБЛАЧНО (CLOUDY): плавно плывущие облака
        Item {
            visible: weatherCard.isCloudy
            anchors.fill: parent

            Text {
                y: 12
                text: "󰖐"
                font.family: Theme.fontMono
                font.pixelSize: 26
                color: Theme.textSecondary
                opacity: 0.22
                SequentialAnimation on x {
                    running: weatherCard.isCloudy && SystemState.controlCenterOpen
                    loops: Animation.Infinite
                    NumberAnimation { from: 110; to: 185; duration: 6500; easing.type: Easing.InOutSine }
                    NumberAnimation { from: 185; to: 110; duration: 6500; easing.type: Easing.InOutSine }
                }
            }
            Text {
                y: 34
                text: "󰖐"
                font.family: Theme.fontMono
                font.pixelSize: 18
                color: Theme.accentPrimary
                opacity: 0.18
                SequentialAnimation on x {
                    running: weatherCard.isCloudy && SystemState.controlCenterOpen
                    loops: Animation.Infinite
                    NumberAnimation { from: 175; to: 120; duration: 5200; easing.type: Easing.InOutSine }
                    NumberAnimation { from: 120; to: 175; duration: 5200; easing.type: Easing.InOutSine }
                }
            }
        }

        // 3. ТУМАН (FOG): дрейфующие полосы тумана
        Column {
            visible: weatherCard.isFog
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.rightMargin: 10
            spacing: 7
            opacity: 0.32

            Repeater {
                model: 4
                delegate: Rectangle {
                    width: 68 - index * 8
                    height: 3
                    radius: 1.5
                    color: Theme.textSecondary
                    SequentialAnimation on x {
                        running: weatherCard.isFog && SystemState.controlCenterOpen
                        loops: Animation.Infinite
                        NumberAnimation { to: (index % 2 === 0 ? 12 : -12); duration: 2400 + index * 300; easing.type: Easing.InOutSine }
                        NumberAnimation { to: 0; duration: 2400 + index * 300; easing.type: Easing.InOutSine }
                    }
                }
            }
        }

        // 4. ДОЖДЬ / ГРОЗА (RAIN / STORM): косые падающие капли
        Item {
            visible: weatherCard.isRain
            anchors.fill: parent

            Repeater {
                model: 12
                delegate: Rectangle {
                    readonly property real baseX: 18 + (index * 17) % 195
                    x: baseX
                    width: 1.6
                    height: 9
                    radius: 1
                    rotation: 16
                    color: Theme.accentPrimary
                    opacity: 0.45

                    SequentialAnimation on y {
                        running: weatherCard.isRain && SystemState.controlCenterOpen
                        loops: Animation.Infinite
                        PauseAnimation { duration: (index * 130) % 700 }
                        NumberAnimation { from: -12; to: 104; duration: 680 + (index % 4) * 90 }
                    }
                }
            }
        }

        // 5. СНЕГ (SNOW): плавно падающие снежинки
        Item {
            visible: weatherCard.isSnow
            anchors.fill: parent

            Repeater {
                model: 10
                delegate: Rectangle {
                    x: 20 + (index * 19) % 190
                    width: 3
                    height: 3
                    radius: 1.5
                    color: Theme.textPrimary
                    opacity: 0.45

                    SequentialAnimation on y {
                        running: weatherCard.isSnow && SystemState.controlCenterOpen
                        loops: Animation.Infinite
                        PauseAnimation { duration: (index * 210) % 1200 }
                        NumberAnimation { from: -8; to: 100; duration: 2200 + (index % 3) * 400 }
                    }
                }
            }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 11
        spacing: 4
        z: 2

        RowLayout {
            Layout.fillWidth: true
            Text {
                text: "󰍎 " + SystemState.weatherCity
                font.family: Theme.fontMono
                font.pixelSize: 10
                font.bold: true
                color: Theme.textPrimary
            }
            Item { Layout.fillWidth: true }
            Text {
                text: "󰑐"
                font.family: Theme.fontMono
                font.pixelSize: 11
                color: Theme.textSecondary
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: SystemState.refreshWeather()
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Text {
                text: (SystemState.rainChance >= 40 ? "󰖗 " : "󰖕 ") + SystemState.weatherTemp
                font.family: Theme.fontMono
                font.pixelSize: 20
                font.bold: true
                color: Theme.textPrimary
            }
            Column {
                spacing: 1
                Text {
                    text: SystemState.weatherCond
                    font.family: Theme.fontMono
                    font.pixelSize: 9
                    color: Theme.textSecondary
                }
                Text {
                    text: SystemState.weatherHighLow
                    font.family: Theme.fontMono
                    font.pixelSize: 9
                    color: Theme.textSecondary
                }
            }
            Item { Layout.fillWidth: true }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            // Неоновый бейдж вероятности дождя
            Rectangle {
                Layout.preferredHeight: 19
                Layout.preferredWidth: rainBadgeTxt.implicitWidth + 12
                radius: 6
                color: SystemState.rainChance >= 40
                       ? Theme.accentPrimary
                       : Qt.rgba(Theme.accentPrimary.r, Theme.accentPrimary.g, Theme.accentPrimary.b, 0.14)
                border.width: 1
                border.color: Theme.accentPrimary

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: -2
                    radius: 8
                    color: "transparent"
                    border.width: 1.5
                    border.color: Theme.accentPrimary
                    opacity: 0.32
                }

                Text {
                    id: rainBadgeTxt
                    anchors.centerIn: parent
                    text: "󰖌 " + SystemState.rainChance + "% " + SystemState.rainStatus
                    font.family: Theme.fontMono
                    font.pixelSize: 8
                    font.bold: true
                    color: SystemState.rainChance >= 40 ? Theme.bgBase : Theme.accentPrimary
                }
            }

            Text {
                text: "󰖝 " + SystemState.weatherWind
                font.family: Theme.fontMono
                font.pixelSize: 9
                color: Theme.textSecondary
            }
        }
    }
}
