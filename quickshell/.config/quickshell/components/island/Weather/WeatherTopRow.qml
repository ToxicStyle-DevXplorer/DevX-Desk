pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import "../../../theme"

RowLayout {
    id: weatherTop
    required property var weatherRoot
    readonly property var sty: weatherRoot.sty
    Layout.fillWidth: true
    spacing: 8

    // Интерактивное орбитальное лого: ЛКМ = рефреш, ПКМ/колесо = источник
    Item {
        id: weatherLogoEmblem
        Layout.preferredWidth: 44
        Layout.preferredHeight: 44
        scale: reactorMouse.pressed ? 0.90 : (reactorHover.hovered ? 1.05 : 1.0)
        Behavior on scale { enabled: weatherTop.sty.allowAnims; NumberAnimation { duration: weatherTop.weatherRoot.animFast; easing.type: Easing.OutBack } }

        readonly property color reactorAccent: weatherTop.weatherRoot.dustSmogAlert
                                             ? weatherTop.sty.dangerSolid
                                             : (weatherTop.weatherRoot.isNightTime ? weatherTop.sty.info : (weatherTop.weatherRoot.weatherCode === 0 ? weatherTop.sty.warning : weatherTop.sty.accent))

        // Внешняя орбита с 6 маркерами
        Item {
            anchors.fill: parent
            RotationAnimator on rotation {
                running: weatherTop.weatherRoot.isCurrentTab && weatherTop.sty.allowAnims
                from: 0; to: 360
                duration: weatherTop.weatherRoot.isRefreshing ? 1800 : 18000
                loops: Animation.Infinite
            }

            Repeater {
                model: 6
                delegate: Item {
                    required property int index
                    anchors.fill: parent
                    rotation: index * 60
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.top: parent.top
                        anchors.topMargin: 1.5
                        width: 2.6
                        height: 1.5
                        radius: 0.75
                        scale: (reactorHover.hovered || weatherTop.weatherRoot.isRefreshing) ? 1.2 : 0.8
                        color: (reactorHover.hovered || weatherTop.weatherRoot.isRefreshing) ? weatherLogoEmblem.reactorAccent : weatherTop.sty.matrixOff
                        Behavior on scale { enabled: weatherTop.sty.allowAnims; NumberAnimation { duration: 220; easing.type: Easing.OutQuint } }
                        Behavior on color { enabled: weatherTop.sty.allowAnims; ColorAnimation { duration: weatherTop.weatherRoot.animFast } }
                    }
                }
            }
        }

        // Внутренняя встречная орбита
        Item {
            anchors.fill: parent
            anchors.margins: 4
            RotationAnimator on rotation {
                running: weatherTop.weatherRoot.isCurrentTab && weatherTop.sty.allowAnims
                from: 360; to: 0
                duration: weatherTop.weatherRoot.isRefreshing ? 1300 : 13000
                loops: Animation.Infinite
            }

            Repeater {
                model: 4
                delegate: Item {
                    required property int index
                    anchors.fill: parent
                    rotation: index * 90 + 45
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.top: parent.top
                        width: 1.5
                        height: 1.5
                        radius: 0.75
                        color: weatherTop.sty.textDim
                        opacity: 0.55
                    }
                }
            }
        }

        // Векторная дуга прогресса светового дня
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            antialiasing: true

            ShapePath {
                strokeWidth: 2.0
                strokeColor: weatherTop.sty.matrixOff
                fillColor: "transparent"
                PathAngleArc { centerX: 22; centerY: 22; radiusX: 17; radiusY: 17; startAngle: -90; sweepAngle: 360 }
            }

            ShapePath {
                strokeWidth: 2.0
                strokeColor: weatherLogoEmblem.reactorAccent
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                PathAngleArc {
                    centerX: 22; centerY: 22; radiusX: 17; radiusY: 17
                    startAngle: -90; sweepAngle: Math.max(10, weatherTop.weatherRoot.daylightProgress * 360)
                }
            }
        }

        // Центральная капсула с вращающимся при рефреше глифом погоды
        Rectangle {
            width: 28
            height: 28
            radius: 14
            anchors.centerIn: parent
            color: weatherTop.sty.card
            border.width: 1
            border.color: (reactorHover.hovered || weatherTop.weatherRoot.isRefreshing) ? weatherLogoEmblem.reactorAccent : weatherTop.sty.border
            Behavior on border.color { enabled: weatherTop.sty.allowAnims; ColorAnimation { duration: weatherTop.weatherRoot.animFast } }

            Text {
                anchors.fill: parent
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                rotation: weatherTop.weatherRoot.logoSpinAngle
                text: weatherTop.weatherRoot.isNightTime ? weatherTop.weatherRoot.moonPhase.icon : (weatherTop.weatherRoot.weatherCode === 0 ? "󰖙" : (weatherTop.weatherRoot.rainChanceNow >= 40 ? "󰖗" : "󰖕"))
                textFormat: Text.PlainText
                font.family: weatherTop.sty.fontMono
                font.pixelSize: 15
                color: weatherLogoEmblem.reactorAccent
                Behavior on color { enabled: weatherTop.sty.allowAnims; ColorAnimation { duration: weatherTop.weatherRoot.animSmooth } }

                RotationAnimator on rotation {
                    running: weatherTop.weatherRoot.isRefreshing && weatherTop.weatherRoot.isCurrentTab && weatherTop.sty.allowAnims
                    from: 0; to: 360; duration: 750; loops: Animation.Infinite
                }
            }
        }

        HoverHandler { id: reactorHover; enabled: weatherTop.weatherRoot.isCurrentTab }
        WheelHandler {
            enabled: weatherTop.weatherRoot.isCurrentTab
            onWheel: weatherTop.weatherRoot.cycleProvider()
        }
        MouseArea {
            id: reactorMouse
            anchors.fill: parent
            hoverEnabled: false
            cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: (mouse) => {
                if (mouse.button === Qt.RightButton) weatherTop.weatherRoot.cycleProvider();
                else weatherTop.weatherRoot.refreshAllWeather();
            }
        }
    }

    // Основные данные: город + температура + чип 12H графика
    ColumnLayout {
        id: weatherMetaBox
        Layout.fillWidth: true
        spacing: 2

        property real slideOffset: 0
        property real slideAlpha: 1.0

        Connections {
            target: weatherTop.weatherRoot
            function onTempNowChanged(): void {
                if (weatherTop.sty.allowAnims) weatherUpdateAnim.restart();
                else { weatherMetaBox.slideOffset = 0; weatherMetaBox.slideAlpha = 1.0; }
            }
        }

        ParallelAnimation {
            id: weatherUpdateAnim
            NumberAnimation { target: weatherMetaBox; property: "slideOffset"; from: 6; to: 0; duration: 240; easing.type: Easing.OutExpo }
            NumberAnimation { target: weatherMetaBox; property: "slideAlpha"; from: 0.25; to: 1.0; duration: 200; easing.type: Easing.OutCubic }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 5

            Text {
                text: weatherTop.weatherRoot.cityName.toUpperCase()
                textFormat: Text.PlainText
                font.family: weatherTop.sty.fontMono; font.pixelSize: 9; font.bold: true
                color: weatherTop.sty.textDim
                elide: Text.ElideRight
            }

            Rectangle {
                visible: weatherTop.weatherRoot.showAirAlert
                Layout.preferredHeight: 14
                Layout.preferredWidth: aqiLbl.implicitWidth + 6
                radius: weatherTop.sty.rad(4)
                color: Qt.alpha(weatherTop.weatherRoot.aqiColor, 0.16)
                border.width: 1
                border.color: weatherTop.weatherRoot.aqiColor
                Text {
                    id: aqiLbl
                    anchors.centerIn: parent
                    text: "AQI " + weatherTop.weatherRoot.aqiUs
                    textFormat: Text.PlainText
                    font.family: weatherTop.sty.fontMono; font.pixelSize: 7; font.bold: true
                    color: weatherTop.weatherRoot.aqiColor
                }
            }

            Text {
                visible: weatherTop.weatherRoot.isOfflineCache
                text: "󰖪"
                textFormat: Text.PlainText
                font.family: weatherTop.sty.fontMono; font.pixelSize: 8
                color: weatherTop.sty.warning
            }

            Item { Layout.fillWidth: true }
        }

        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: 22
            opacity: weatherMetaBox.slideAlpha
            transform: Translate { x: weatherMetaBox.slideOffset }

            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: weatherTop.weatherRoot.tempNow + "°C"
                    textFormat: Text.PlainText
                    font.family: weatherTop.sty.fontMono
                    font.pixelSize: 18
                    font.bold: true
                    color: weatherTop.sty.text
                }

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    height: 17
                    width: condChipTxt.implicitWidth + 10
                    radius: weatherTop.sty.rad(5)
                    color: weatherTop.weatherRoot.showHourlyChart
                           ? weatherTop.sty.accent
                           : (condHover.hovered ? Qt.alpha(weatherTop.sty.accent, 0.14) : weatherTop.sty.card)
                    border.width: 1
                    border.color: (weatherTop.weatherRoot.showHourlyChart || condHover.hovered) ? weatherTop.sty.accent : weatherTop.sty.border
                    scale: condMa.pressed ? 0.94 : 1.0

                    Behavior on color { enabled: weatherTop.sty.allowAnims; ColorAnimation { duration: weatherTop.weatherRoot.animFast } }
                    Behavior on border.color { enabled: weatherTop.sty.allowAnims; ColorAnimation { duration: weatherTop.weatherRoot.animFast } }
                    Behavior on scale { enabled: weatherTop.sty.allowAnims; NumberAnimation { duration: weatherTop.weatherRoot.animFast; easing.type: Easing.OutQuint } }

                    Text {
                        id: condChipTxt
                        anchors.centerIn: parent
                        text: (weatherTop.weatherRoot.rainChanceNow >= 20 ? (weatherTop.weatherRoot.condText + " " + weatherTop.weatherRoot.rainChanceNow + "%") : weatherTop.weatherRoot.condText)
                              + (weatherTop.weatherRoot.showHourlyChart ? " ▴" : " ▾")
                        textFormat: Text.PlainText
                        font.family: weatherTop.sty.fontMono; font.pixelSize: 7; font.bold: true
                        color: weatherTop.weatherRoot.showHourlyChart ? weatherTop.sty.onAccent : weatherTop.sty.textDim
                        Behavior on color { enabled: weatherTop.sty.allowAnims; ColorAnimation { duration: weatherTop.weatherRoot.animFast } }
                    }

                    HoverHandler { id: condHover; enabled: weatherTop.weatherRoot.isCurrentTab }
                    MouseArea {
                        id: condMa
                        anchors.fill: parent
                        hoverEnabled: false
                        cursorShape: Qt.PointingHandCursor
                        onClicked: weatherTop.weatherRoot.showHourlyChart = !weatherTop.weatherRoot.showHourlyChart
                    }
                }
            }
        }
    }

    // 3-дневный прогноз
    Row {
        spacing: 4
        Repeater {
            model: weatherTop.weatherRoot.forecast3DaysModel
            delegate: Rectangle {
                id: dayCard
                required property string day
                required property int hi
                required property string icon
                width: 34
                height: 44
                radius: weatherTop.sty.rad(7)
                color: dayHover.hovered ? Qt.alpha(weatherTop.sty.accent, 0.10) : weatherTop.sty.card
                border.width: 1
                border.color: dayHover.hovered ? weatherTop.sty.accent : weatherTop.sty.border

                Behavior on color { enabled: weatherTop.sty.allowAnims; ColorAnimation { duration: weatherTop.weatherRoot.animFast } }
                Behavior on border.color { enabled: weatherTop.sty.allowAnims; ColorAnimation { duration: weatherTop.weatherRoot.animFast } }

                Column {
                    anchors.centerIn: parent
                    spacing: 1
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: dayCard.day; textFormat: Text.PlainText; font.family: weatherTop.sty.fontMono; font.pixelSize: 7; font.bold: true; color: weatherTop.sty.textDim }
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: dayCard.icon; textFormat: Text.PlainText; font.family: weatherTop.sty.fontMono; font.pixelSize: 10; color: weatherTop.sty.accent }
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: dayCard.hi + "°"; textFormat: Text.PlainText; font.family: weatherTop.sty.fontMono; font.pixelSize: 8; font.bold: true; color: weatherTop.sty.text }
                }

                HoverHandler { id: dayHover; enabled: weatherTop.weatherRoot.isCurrentTab }
            }
        }
    }
}
