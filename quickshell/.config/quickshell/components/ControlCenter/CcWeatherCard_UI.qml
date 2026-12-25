pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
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
    clip: fxActive || sweepProgress >= 0.0
    antialiasing: true

    readonly property string cond: (SystemState.weatherCond || "").toUpperCase()
    readonly property bool isRain: cond === "RAIN" || cond === "STORM" || SystemState.rainStatus === "RAINING NOW"
    readonly property bool isCloudy: cond === "CLOUDY"
    readonly property bool isFog: cond === "FOG"
    readonly property bool isClear: cond === "CLEAR"
    readonly property bool isSnow: cond === "SNOW"
    readonly property bool highRain: SystemState.rainChance >= 40
    readonly property bool fxActive: SystemState.controlCenterOpen && cc.openProg > 0.90 && visible && !cc.perfMode

    property real fractureFlash: 0.0
    property real sweepProgress: -1.0

    opacity: t
    scale: 0.96 + 0.04 * t
    transform: Translate { x: (1.0 - weatherCard.t) * -10 }
    Behavior on border.color { enabled: !weatherCard.cc.perfMode; ColorAnimation { duration: weatherCard.cc.uiDur(140) } }

    function copyWeatherSummary(): void {
        const summary = SystemState.weatherCity + ": " + SystemState.weatherTemp + ", " +
                        SystemState.weatherCond + " (" + SystemState.weatherHighLow + "), Rain " +
                        SystemState.rainChance + "%, Wind " + SystemState.weatherWind;
        cc.copyText(summary, "WEATHER", "weather");
    }

    Connections {
        target: weatherCard.cc
        function onClipboardResonance(sourceId) {
            if (sourceId === "weather" && weatherCard.cc.uiFxEnabled) fractureAnim.restart();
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
        duration: weatherCard.cc.uiDur(320)
        easing.type: Easing.OutExpo
        onStopped: weatherCard.sweepProgress = -1.0
    }

    HoverHandler { id: weatherHover }

    Rectangle {
        anchors.fill: parent
        anchors.margins: 1
        radius: Math.max(0, weatherCard.cc.uiRadInner - 1)
        color: "transparent"
        border.width: 1
        border.color: weatherCard.fractureFlash > 0.01
                      ? Qt.rgba(1, 1, 1, (weatherCard.cc.uiIsDark ? 0.06 : 0.25) + weatherCard.fractureFlash * 0.25)
                      : (weatherCard.cc.uiIsDark ? weatherCard.cc.cWhite06 : weatherCard.cc.cWhite25)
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
            GradientStop { position: 0.0; color: weatherCard.cc.cWhite35 }
            GradientStop { position: 1.0; color: "transparent" }
        }
    }

    Item {
        id: weatherFractures
        anchors.fill: parent
        visible: !weatherCard.cc.perfMode
        z: 3
        readonly property real fOp: Math.min(1.0, (weatherHover.hovered ? 0.85 : 0.26) + weatherCard.fractureFlash * 0.74)
        Rectangle { x: 3; y: 7; width: 10; height: 1; rotation: -45; color: weatherCard.cc.uiAccent; opacity: weatherFractures.fOp }
        Rectangle { anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.rightMargin: 3; anchors.bottomMargin: 7; width: 10; height: 1; rotation: -45; color: weatherCard.cc.uiAccent; opacity: weatherFractures.fOp }
    }

    // GPU Translate sweep
    Rectangle {
        visible: weatherCard.sweepProgress >= 0.0
        x: 0
        y: -20
        width: 34
        height: parent.height + 40
        rotation: 24
        z: 10
        transform: Translate { x: -60 + weatherCard.sweepProgress * (weatherCard.width + 120) }
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: "transparent" }
            GradientStop { position: 0.5; color: weatherCard.cc.cWhite35 }
            GradientStop { position: 1.0; color: "transparent" }
        }
    }

    // Edit-подсветка
    Rectangle {
        visible: !weatherCard.cc.perfMode
        anchors.fill: parent
        radius: parent.radius
        z: 0
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: "transparent" }
            GradientStop { position: 0.65; color: weatherCard.cc.cWeatherAccentGrad }
            GradientStop { position: 1.0; color: weatherCard.cc.cWeatherCyanGrad }
        }
    }

    // Single lazy Loader for the active weather scene (only 1 scene instantiated at a time!)
    Loader {
        id: weatherFxLoader
        anchors.fill: parent
        z: 0
        active: weatherCard.fxActive
        sourceComponent: weatherCard.isRain ? rainFxComp
                       : (weatherCard.isSnow ? snowFxComp
                       : (weatherCard.isClear ? clearFxComp
                       : (weatherCard.isCloudy ? cloudyFxComp
                       : (weatherCard.isFog ? fogFxComp : null))))
    }

    Component {
        id: clearFxComp
        Item {
            Item {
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
                    color: weatherCard.cc.cAccent14
                    border.width: 1
                    border.color: weatherCard.cc.cAccent45

                    SequentialAnimation on scale {
                        running: weatherCard.fxActive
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
                        running: weatherCard.fxActive
                    }

                    Repeater {
                        model: 4
                        delegate: Rectangle {
                            required property int index
                            anchors.centerIn: parent
                            width: 28
                            height: 1.5
                            rotation: index * 45
                            color: weatherCard.cc.uiAccent
                            opacity: 0.45
                        }
                    }

                    Rectangle {
                        anchors.centerIn: parent
                        width: 10
                        height: 10
                        rotation: 45
                        color: weatherCard.cc.uiAccent
                        border.width: 1
                        border.color: "#ffffff"
                        opacity: 0.85
                    }
                }
            }
        }
    }

    Component {
        id: cloudyFxComp
        Item {
            Rectangle {
                x: 0; y: 16
                width: 34; height: 12
                radius: 2; rotation: -6
                color: weatherCard.cc.cDim16
                border.width: 1
                border.color: weatherCard.cc.cDim30
                transform: Translate {
                    id: cloudTr1
                    x: 112
                    SequentialAnimation on x {
                        running: weatherCard.fxActive
                        loops: Animation.Infinite
                        NumberAnimation { from: 112; to: 180; duration: 6400; easing.type: Easing.InOutSine }
                        NumberAnimation { from: 180; to: 112; duration: 6400; easing.type: Easing.InOutSine }
                    }
                }
            }

            Rectangle {
                x: 0; y: 36
                width: 24; height: 9
                radius: 2; rotation: 8
                color: weatherCard.cc.cAccent14
                border.width: 1
                border.color: weatherCard.cc.cAccent35
                transform: Translate {
                    id: cloudTr2
                    x: 176
                    SequentialAnimation on x {
                        running: weatherCard.fxActive
                        loops: Animation.Infinite
                        NumberAnimation { from: 176; to: 124; duration: 5200; easing.type: Easing.InOutSine }
                        NumberAnimation { from: 124; to: 176; duration: 5200; easing.type: Easing.InOutSine }
                    }
                }
            }
        }
    }

    Component {
        id: fogFxComp
        Item {
            Column {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.rightMargin: 10
                spacing: 7
                opacity: 0.36

                Repeater {
                    model: 4
                    delegate: Rectangle {
                        id: fogBar
                        required property int index
                        width: 68 - index * 8
                        height: 2.5
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0.0; color: "transparent" }
                            GradientStop { position: 0.5; color: weatherCard.cc.uiTextDim }
                            GradientStop { position: 1.0; color: weatherCard.cc.uiAccent }
                        }
                        transform: Translate {
                            SequentialAnimation on x {
                                running: weatherCard.fxActive
                                loops: Animation.Infinite
                                NumberAnimation { to: (fogBar.index % 2 === 0 ? 12 : -12); duration: 2400 + fogBar.index * 300; easing.type: Easing.InOutSine }
                                NumberAnimation { to: 0; duration: 2400 + fogBar.index * 300; easing.type: Easing.InOutSine }
                            }
                        }
                    }
                }
            }
        }
    }

    Component {
        id: rainFxComp
        Item {
            Repeater {
                model: 12
                delegate: Rectangle {
                    id: rainDrop
                    required property int index
                    x: 18 + (index * 17) % 195
                    y: 0
                    width: 2
                    height: 11
                    rotation: 18
                    opacity: 0.65
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: "transparent" }
                        GradientStop { position: 0.7; color: weatherCard.cc.uiAccent }
                        GradientStop { position: 1.0; color: "#ffffff" }
                    }
                    transform: Translate {
                        y: -14
                        SequentialAnimation on y {
                            running: weatherCard.fxActive
                            loops: Animation.Infinite
                            PauseAnimation { duration: (rainDrop.index * 130) % 700 }
                            NumberAnimation { from: -14; to: 104; duration: 640 + (rainDrop.index % 4) * 85 }
                        }
                    }
                }
            }
        }
    }

    Component {
        id: snowFxComp
        Item {
            Repeater {
                model: 10
                delegate: Rectangle {
                    id: snowFlake
                    required property int index
                    x: 20 + (index * 19) % 190
                    y: 0
                    width: 4
                    height: 4
                    rotation: 45
                    color: "#ffffff"
                    border.width: 0.8
                    border.color: weatherCard.cc.uiAccent
                    opacity: 0.58
                    transform: Translate {
                        y: -8
                        SequentialAnimation on y {
                            running: weatherCard.fxActive
                            loops: Animation.Infinite
                            PauseAnimation { duration: (snowFlake.index * 210) % 1200 }
                            NumberAnimation { from: -8; to: 100; duration: 2200 + (snowFlake.index % 3) * 400 }
                        }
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
                textFormat: Text.PlainText
                font.family: weatherCard.cc.uiFontMono
                font.pixelSize: weatherCard.cc.fs10
                font.bold: true
                color: weatherCard.cc.uiText

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: false
                    cursorShape: Qt.PointingHandCursor
                    onClicked: weatherCard.copyWeatherSummary()
                }
            }

            Item { Layout.fillWidth: true }

            Text {
                id: weatherRefreshIcon
                text: "󰑐"
                textFormat: Text.PlainText
                font.family: weatherCard.cc.uiFontMono
                font.pixelSize: weatherCard.cc.fs11
                color: refreshWeatherMouse.containsMouse ? weatherCard.cc.uiAccent : weatherCard.cc.uiTextDim
                scale: refreshWeatherMouse.pressed ? 0.90 : 1.0
                Behavior on scale { enabled: !weatherCard.cc.perfMode; NumberAnimation { duration: 90 } }

                RotationAnimation {
                    id: weatherSpinAnim
                    target: weatherRefreshIcon
                    from: 0
                    to: 360
                    duration: weatherCard.cc.uiDur(420)
                    easing.type: Easing.OutCubic
                }

                MouseArea {
                    id: refreshWeatherMouse
                    anchors.fill: parent
                    anchors.margins: -3
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (weatherCard.cc.uiFxEnabled) {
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
                        text: (weatherCard.highRain ? "󰖗 " : "󰖕 ") + SystemState.weatherTemp
                        textFormat: Text.PlainText
                        font.family: weatherCard.cc.uiFontMono
                        font.pixelSize: weatherCard.cc.fs19
                        font.bold: true
                        color: weatherCard.cc.uiText
                    }

                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 1
                        Text {
                            text: SystemState.weatherCond
                            textFormat: Text.PlainText
                            font.family: weatherCard.cc.uiFontMono
                            font.pixelSize: weatherCard.cc.fs9
                            color: weatherCard.cc.uiTextDim
                        }
                        Text {
                            text: SystemState.weatherHighLow
                            textFormat: Text.PlainText
                            font.family: weatherCard.cc.uiFontMono
                            font.pixelSize: weatherCard.cc.fs9
                            color: weatherCard.cc.uiTextDim
                        }
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: false
                    cursorShape: Qt.PointingHandCursor
                    onClicked: weatherCard.copyWeatherSummary()
                }
            }

            Item { Layout.fillWidth: true }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Rectangle {
                Layout.preferredHeight: 19
                Layout.preferredWidth: Math.round(rainBadgeTxt.implicitWidth + 12)
                radius: weatherCard.cc.rad6
                color: weatherCard.highRain ? weatherCard.cc.uiAccent : weatherCard.cc.cAccent14
                border.width: 1
                border.color: weatherCard.cc.uiAccent

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 1
                    radius: Math.max(2, parent.radius - 1)
                    color: "transparent"
                    border.width: 0.75
                    border.color: weatherCard.cc.cWhite28
                }

                Text {
                    id: rainBadgeTxt
                    anchors.fill: parent
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    text: "󰖌 " + SystemState.rainChance + "% " + SystemState.rainStatus
                    textFormat: Text.PlainText
                    font.family: weatherCard.cc.uiFontMono
                    font.pixelSize: weatherCard.cc.fs8
                    font.bold: true
                    color: weatherCard.highRain ? weatherCard.cc.uiOnAccent : weatherCard.cc.uiAccent
                }
            }

            Text {
                text: "󰖝 " + SystemState.weatherWind
                textFormat: Text.PlainText
                font.family: weatherCard.cc.uiFontMono
                font.pixelSize: weatherCard.cc.fs9
                color: weatherCard.cc.uiTextDim
            }
        }
    }
}
