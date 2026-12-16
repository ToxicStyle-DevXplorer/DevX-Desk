import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../../theme"
import "../../services"

Rectangle {
    id: weatherCard
    required property var cc
    readonly property real t: cc.shardT(0.11)

    Layout.fillWidth: true
    Layout.preferredHeight: 96
    radius: cc.uiRadInner
    color: cc.uiCard
    border.width: 1
    border.color: (weatherHover.hovered || fractureFlash > 0.1) ? cc.uiAccent : cc.uiBorderDefault
    clip: true
    antialiasing: true

    readonly property string cond: (SystemState.weatherCond || "").toUpperCase()
    readonly property bool isRain: cond === "RAIN" || cond === "STORM" || SystemState.rainStatus === "RAINING NOW"
    readonly property bool isCloudy: cond === "CLOUDY"
    readonly property bool isFog: cond === "FOG"
    readonly property bool isClear: cond === "CLEAR"
    readonly property bool isSnow: cond === "SNOW"
    readonly property bool fxActive: SystemState.controlCenterOpen && cc.openProg > 0.90 && visible && !cc.perfMode

    property real fractureFlash: 0.0
    property real sweepProgress: -1.0

    opacity: t
    scale: 0.96 + 0.04 * t
    transform: Translate { x: (1.0 - weatherCard.t) * -10 }
    Behavior on border.color { ColorAnimation { duration: cc.uiDur(140) } }

    Connections {
        target: cc
        function onClipboardResonance(sourceId) {
            if (sourceId === "weather" && cc.uiFxEnabled) fractureAnim.restart();
        }
    }

    SequentialAnimation {
        id: fractureAnim
        NumberAnimation { target: weatherCard; property: "fractureFlash"; to: 1.0; duration: 55; easing.type: Easing.OutQuad }
        NumberAnimation { target: weatherCard; property: "fractureFlash"; to: 0.0; duration: 170; easing.type: Easing.InQuad }
    }

    NumberAnimation {
        id: rerenderSweepAnim
        target: weatherCard
        property: "sweepProgress"
        from: 0.0
        to: 1.0
        duration: cc.uiDur(320)
        easing.type: Easing.OutExpo
        onStopped: weatherCard.sweepProgress = -1.0
    }

    HoverHandler { id: weatherHover }

    Rectangle {
        anchors.fill: parent
        anchors.margins: 1
        radius: Math.max(0, cc.uiRadInner - 1)
        color: "transparent"
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, (cc.uiIsDark ? 0.06 : 0.25) + weatherCard.fractureFlash * 0.25)
        z: 1
    }
    Rectangle {
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.leftMargin: 8
        width: 56
        height: 1
        z: 3
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.35) }
            GradientStop { position: 1.0; color: "transparent" }
        }
    }

    Item {
        anchors.fill: parent
        visible: !cc.perfMode
        z: 3
        readonly property real fOp: Math.min(1.0, (weatherHover.hovered ? 0.85 : 0.26) + weatherCard.fractureFlash * 0.74)
        Rectangle { x: 3; y: 7; width: 10; height: 1; rotation: -45; color: cc.uiAccent; opacity: parent.fOp }
        Rectangle { anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.rightMargin: 3; anchors.bottomMargin: 7; width: 10; height: 1; rotation: -45; color: cc.uiAccent; opacity: parent.fOp }
    }

    Rectangle {
        visible: weatherCard.sweepProgress >= 0.0
        x: -60 + weatherCard.sweepProgress * (parent.width + 120)
        y: -20
        width: 34
        height: parent.height + 40
        rotation: 24
        z: 10
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: "transparent" }
            GradientStop { position: 0.5; color: Qt.rgba(1, 1, 1, 0.35) }
            GradientStop { position: 1.0; color: "transparent" }
        }
    }

    // Кристаллические погодные частицы (5 состояний) + edit-подсветка
    Rectangle {
        visible: !cc.perfMode
        anchors.fill: parent
        radius: parent.radius
        z: 0
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: "transparent" }
            GradientStop { position: 0.65; color: Qt.alpha(cc.uiAccent, cc.uiIsDark ? 0.08 : 0.05) }
            GradientStop { position: 1.0; color: Qt.alpha("#05d9e8", cc.uiIsDark ? 0.14 : 0.07) }
        }
    }

    Item {
        anchors.fill: parent
        z: 0

        Item {
            visible: weatherCard.isClear
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.rightMargin: 16
            anchors.topMargin: 16
            width: 36
            height: 36

            Rectangle {
                anchors.centerIn: parent
                width: 26
                height: 26
                rotation: 45
                radius: 3
                color: Qt.alpha(cc.uiAccent, 0.14)
                border.width: 1
                border.color: Qt.alpha(cc.uiAccent, 0.45)

                SequentialAnimation on scale {
                    running: weatherCard.isClear && weatherCard.fxActive
                    loops: Animation.Infinite
                    NumberAnimation { to: 1.22; duration: 1500; easing.type: Easing.InOutSine }
                    NumberAnimation { to: 0.94; duration: 1500; easing.type: Easing.InOutSine }
                }
            }

            Item {
                anchors.centerIn: parent
                width: 32
                height: 32

                RotationAnimator on rotation {
                    from: 0; to: 360; duration: 16000
                    loops: Animation.Infinite
                    running: weatherCard.isClear && weatherCard.fxActive
                }

                Repeater {
                    model: 4
                    delegate: Rectangle {
                        anchors.centerIn: parent
                        width: 28
                        height: 1.5
                        rotation: index * 45
                        color: cc.uiAccent
                        opacity: 0.45
                    }
                }

                Rectangle {
                    anchors.centerIn: parent
                    width: 10
                    height: 10
                    rotation: 45
                    color: cc.uiAccent
                    border.width: 1
                    border.color: "#ffffff"
                    opacity: 0.85
                }
            }
        }

        Item {
            visible: weatherCard.isCloudy
            anchors.fill: parent

            Rectangle {
                y: 16
                width: 34
                height: 12
                radius: 2
                rotation: -6
                color: Qt.alpha(cc.uiTextDim, 0.16)
                border.width: 1
                border.color: Qt.alpha(cc.uiTextDim, 0.30)
                SequentialAnimation on x {
                    running: weatherCard.isCloudy && weatherCard.fxActive
                    loops: Animation.Infinite
                    NumberAnimation { from: 112; to: 180; duration: 6400; easing.type: Easing.InOutSine }
                    NumberAnimation { from: 180; to: 112; duration: 6400; easing.type: Easing.InOutSine }
                }
            }

            Rectangle {
                y: 36
                width: 24
                height: 9
                radius: 2
                rotation: 8
                color: Qt.alpha(cc.uiAccent, 0.14)
                border.width: 1
                border.color: Qt.alpha(cc.uiAccent, 0.35)
                SequentialAnimation on x {
                    running: weatherCard.isCloudy && weatherCard.fxActive
                    loops: Animation.Infinite
                    NumberAnimation { from: 176; to: 124; duration: 5200; easing.type: Easing.InOutSine }
                    NumberAnimation { from: 124; to: 176; duration: 5200; easing.type: Easing.InOutSine }
                }
            }
        }

        Column {
            visible: weatherCard.isFog
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.rightMargin: 10
            spacing: 7
            opacity: 0.36

            Repeater {
                model: 4
                delegate: Rectangle {
                    width: 68 - index * 8
                    height: 2.5
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: "transparent" }
                        GradientStop { position: 0.5; color: cc.uiTextDim }
                        GradientStop { position: 1.0; color: cc.uiAccent }
                    }
                    SequentialAnimation on x {
                        running: weatherCard.isFog && weatherCard.fxActive
                        loops: Animation.Infinite
                        NumberAnimation { to: (index % 2 === 0 ? 12 : -12); duration: 2400 + index * 300; easing.type: Easing.InOutSine }
                        NumberAnimation { to: 0; duration: 2400 + index * 300; easing.type: Easing.InOutSine }
                    }
                }
            }
        }

        Item {
            visible: weatherCard.isRain
            anchors.fill: parent

            Repeater {
                model: 12
                delegate: Item {
                    x: 18 + (index * 17) % 195
                    width: 2
                    height: 11
                    rotation: 18

                    Rectangle {
                        anchors.fill: parent
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: "transparent" }
                            GradientStop { position: 0.7; color: cc.uiAccent }
                            GradientStop { position: 1.0; color: "#ffffff" }
                        }
                        opacity: 0.65
                    }

                    SequentialAnimation on y {
                        running: weatherCard.isRain && weatherCard.fxActive
                        loops: Animation.Infinite
                        PauseAnimation { duration: (index * 130) % 700 }
                        NumberAnimation { from: -14; to: 104; duration: 640 + (index % 4) * 85 }
                    }
                }
            }
        }

        Item {
            visible: weatherCard.isSnow
            anchors.fill: parent

            Repeater {
                model: 10
                delegate: Rectangle {
                    x: 20 + (index * 19) % 190
                    width: 4
                    height: 4
                    rotation: 45
                    color: "#ffffff"
                    border.width: 0.8
                    border.color: cc.uiAccent
                    opacity: 0.58

                    SequentialAnimation on y {
                        running: weatherCard.isSnow && weatherCard.fxActive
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
        z: 4

        RowLayout {
            Layout.fillWidth: true

            Text {
                text: "󰍎 " + SystemState.weatherCity
                font.family: cc.uiFontMono
                font.pixelSize: cc.uiFs(10)
                font.bold: true
                color: cc.uiText

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        const summary = SystemState.weatherCity + ": " + SystemState.weatherTemp + ", " +
                                        SystemState.weatherCond + " (" + SystemState.weatherHighLow + "), Rain " +
                                        SystemState.rainChance + "%, Wind " + SystemState.weatherWind;
                        cc.copyText(summary, "WEATHER", "weather");
                    }
                }
            }

            Item { Layout.fillWidth: true }

            Text {
                id: weatherRefreshIcon
                text: "󰑐"
                font.family: cc.uiFontMono
                font.pixelSize: cc.uiFs(11)
                color: refreshWeatherMouse.containsMouse ? cc.uiAccent : cc.uiTextDim
                scale: refreshWeatherMouse.pressed ? 0.90 : 1.0
                Behavior on scale { NumberAnimation { duration: 90 } }

                RotationAnimation {
                    id: weatherSpinAnim
                    target: weatherRefreshIcon
                    from: 0
                    to: 360
                    duration: cc.uiDur(420)
                    easing.type: Easing.OutCubic
                }

                MouseArea {
                    id: refreshWeatherMouse
                    anchors.fill: parent
                    anchors.margins: -3
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (cc.uiFxEnabled) {
                            weatherSpinAnim.restart();
                            rerenderSweepAnim.restart();
                        }
                        SystemState.refreshWeather();
                    }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true

            Item {
                Layout.preferredWidth: tempRowInner.implicitWidth
                Layout.preferredHeight: tempRowInner.implicitHeight

                Row {
                    id: tempRowInner
                    spacing: 6

                    Text {
                        text: (SystemState.rainChance >= 40 ? "󰖗 " : "󰖕 ") + SystemState.weatherTemp
                        font.family: cc.uiFontMono
                        font.pixelSize: cc.uiFs(19)
                        font.bold: true
                        color: cc.uiText
                    }

                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 1
                        Text {
                            text: SystemState.weatherCond
                            font.family: cc.uiFontMono
                            font.pixelSize: cc.uiFs(9)
                            color: cc.uiTextDim
                        }
                        Text {
                            text: SystemState.weatherHighLow
                            font.family: cc.uiFontMono
                            font.pixelSize: cc.uiFs(9)
                            color: cc.uiTextDim
                        }
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        const summary = SystemState.weatherCity + ": " + SystemState.weatherTemp + ", " +
                                        SystemState.weatherCond + " (" + SystemState.weatherHighLow + "), Rain " +
                                        SystemState.rainChance + "%, Wind " + SystemState.weatherWind;
                        cc.copyText(summary, "WEATHER", "weather");
                    }
                }
            }

            Item { Layout.fillWidth: true }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Rectangle {
                Layout.preferredHeight: 19
                Layout.preferredWidth: rainBadgeTxt.implicitWidth + 12
                radius: cc.uiRad(6)
                color: SystemState.rainChance >= 40
                       ? cc.uiAccent
                       : Qt.alpha(cc.uiAccent, 0.14)
                border.width: 1
                border.color: cc.uiAccent
                clip: true

                Rectangle {
                    x: parent.width - 14
                    y: -4
                    width: 7
                    height: parent.height + 8
                    rotation: 24
                    color: Qt.rgba(1, 1, 1, SystemState.rainChance >= 40 ? 0.28 : 0.14)
                }

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 1
                    radius: Math.max(2, parent.radius - 1)
                    color: "transparent"
                    border.width: 0.75
                    border.color: Qt.rgba(1, 1, 1, 0.28)
                }

                Text {
                    id: rainBadgeTxt
                    anchors.centerIn: parent
                    text: "󰖌 " + SystemState.rainChance + "% " + SystemState.rainStatus
                    font.family: cc.uiFontMono
                    font.pixelSize: cc.uiFs(8)
                    font.bold: true
                    color: SystemState.rainChance >= 40 ? cc.uiOnAccent : cc.uiAccent
                }
            }

            Text {
                text: "󰖝 " + SystemState.weatherWind
                font.family: cc.uiFontMono
                font.pixelSize: cc.uiFs(9)
                color: cc.uiTextDim
            }
        }
    }
}