import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import "../../../theme"
import "../../../services"
import ".."

RowLayout {
    required property var weatherRoot
    Layout.fillWidth: true
    spacing: 8

    // Интерактивное орбитальное лого: ЛКМ = рефреш, ПКМ/колесо = источник
    Item {
        id: weatherLogoEmblem
        Layout.preferredWidth: 44
        Layout.preferredHeight: 44
        scale: reactorMouse.pressed ? 0.90 : (reactorMouse.containsMouse ? 1.05 : 1.0)
        Behavior on scale { NumberAnimation { duration: weatherRoot.animFast; easing.type: Easing.OutBack } }

        readonly property color reactorAccent: weatherRoot.dustSmogAlert
                                             ? "#F43F5E"
                                             : (weatherRoot.isNightTime ? "#93C5FD" : (weatherRoot.weatherCode === 0 ? "#FBBF24" : Theme.uiAccent))

        // Внешняя орбита с 6 маркерами
        Item {
            anchors.fill: parent
            RotationAnimator on rotation {
                running: (weatherRoot.isCurrentTab) && Theme.uiAllowAnims
                from: 0; to: 360
                duration: weatherRoot.isRefreshing ? 1800 : 18000
                loops: Animation.Infinite
            }

            Repeater {
                model: 6
                delegate: Item {
                    anchors.fill: parent
                    rotation: index * 60
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.top: parent.top
                        anchors.topMargin: 1.5
                        width: (reactorMouse.containsMouse || weatherRoot.isRefreshing) ? 3.2 : 2.0
                        height: 1.5
                        radius: 0.75
                        color: (reactorMouse.containsMouse || weatherRoot.isRefreshing) ? weatherLogoEmblem.reactorAccent : Theme.uiMatrixOff
                        Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutQuint } }
                        Behavior on color { ColorAnimation { duration: weatherRoot.animFast } }
                    }
                }
            }
        }

        // Внутренняя встречная орбита
        Item {
            anchors.fill: parent
            anchors.margins: 4
            RotationAnimator on rotation {
                running: (weatherRoot.isCurrentTab) && Theme.uiAllowAnims
                from: 360; to: 0
                duration: weatherRoot.isRefreshing ? 1300 : 13000
                loops: Animation.Infinite
            }

            Repeater {
                model: 4
                delegate: Item {
                    anchors.fill: parent
                    rotation: index * 90 + 45
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.top: parent.top
                        width: 1.5
                        height: 1.5
                        radius: 0.75
                        color: Theme.uiTextDim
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
                strokeColor: Theme.uiMatrixOff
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
                    startAngle: -90; sweepAngle: Math.max(10, weatherRoot.daylightProgress * 360)
                }
            }
        }

        // Центральная капсула с вращающимся при рефреше глифом погоды
        Rectangle {
            width: 28
            height: 28
            radius: 14
            anchors.centerIn: parent
            color: Theme.uiCard
            border.width: 1
            border.color: (reactorMouse.containsMouse || weatherRoot.isRefreshing) ? weatherLogoEmblem.reactorAccent : Theme.uiBorder
            Behavior on border.color { ColorAnimation { duration: weatherRoot.animFast } }

            Text {
                anchors.centerIn: parent
                rotation: weatherRoot.logoSpinAngle
                text: weatherRoot.isNightTime ? weatherRoot.moonPhase.icon : (weatherRoot.weatherCode === 0 ? "󰖙" : (weatherRoot.rainChanceNow >= 40 ? "󰖗" : "󰖕"))
                font.family: Theme.uiFontMono
                font.pixelSize: 15
                color: weatherLogoEmblem.reactorAccent
                Behavior on color { ColorAnimation { duration: weatherRoot.animSmooth } }

                RotationAnimator on rotation {
                    running: (weatherRoot.isRefreshing && weatherRoot.isCurrentTab) && Theme.uiAllowAnims
                    from: 0; to: 360; duration: 750; loops: Animation.Infinite
                }
            }
        }

        WheelHandler {
            onWheel: weatherRoot.cycleProvider()
        }

        MouseArea {
            id: reactorMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: (mouse) => {
                if (mouse.button === Qt.RightButton) weatherRoot.cycleProvider();
                else weatherRoot.refreshAllWeather();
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
            target: weatherRoot
            function onTempNowChanged() {
                weatherUpdateAnim.restart();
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
                text: weatherRoot.cityName.toUpperCase()
                font.family: Theme.uiFontMono; font.pixelSize: 9; font.bold: true
                color: Theme.uiTextDim
                elide: Text.ElideRight
            }

            // Бейдж воздуха показывается только при повышенном AQI (> 80)
            Rectangle {
                visible: weatherRoot.showAirAlert
                height: 14
                width: aqiLbl.implicitWidth + 6
                radius: Theme.uiRad(4)
                color: Qt.rgba(weatherRoot.aqiColor.r, weatherRoot.aqiColor.g, weatherRoot.aqiColor.b, 0.16)
                border.width: 1
                border.color: weatherRoot.aqiColor
                Text {
                    id: aqiLbl
                    anchors.centerIn: parent
                    text: "AQI " + weatherRoot.aqiUs
                    font.family: Theme.uiFontMono; font.pixelSize: 7; font.bold: true
                    color: weatherRoot.aqiColor
                }
            }

            Text {
                visible: weatherRoot.isOfflineCache
                text: "󰖪"
                font.family: Theme.uiFontMono; font.pixelSize: 8
                color: "#F59E0B"
            }

            Item { Layout.fillWidth: true }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            opacity: weatherMetaBox.slideAlpha
            transform: Translate { x: weatherMetaBox.slideOffset }

            Text {
                text: weatherRoot.tempNow + "°C"
                font.family: Theme.uiFontMono
                font.pixelSize: 18
                font.bold: true
                color: Theme.uiText
            }

            // Интерактивный чип состояния: клик раскрывает 12H спарклайн и астрономию
            Rectangle {
                height: 17
                width: condChipTxt.implicitWidth + 10
                radius: Theme.uiRad(5)
                color: weatherRoot.showHourlyChart
                       ? Theme.uiAccent
                       : (condHover.hovered ? Qt.alpha(Theme.uiAccent, 0.14) : Theme.uiCard)
                border.width: 1
                border.color: (weatherRoot.showHourlyChart || condHover.hovered) ? Theme.uiAccent : Theme.uiBorder
                scale: condMa.pressed ? 0.94 : 1.0

                Behavior on color { ColorAnimation { duration: weatherRoot.animFast } }
                Behavior on border.color { ColorAnimation { duration: weatherRoot.animFast } }
                Behavior on scale { NumberAnimation { duration: weatherRoot.animFast; easing.type: Easing.OutQuint } }

                Text {
                    id: condChipTxt
                    anchors.centerIn: parent
                    text: (weatherRoot.rainChanceNow >= 20 ? (weatherRoot.condText + " " + weatherRoot.rainChanceNow + "%") : weatherRoot.condText)
                          + (weatherRoot.showHourlyChart ? " ▴" : " ▾")
                    font.family: Theme.uiFontMono; font.pixelSize: 7; font.bold: true
                    color: weatherRoot.showHourlyChart ? Theme.uiOnAccent : Theme.uiTextDim
                    Behavior on color { ColorAnimation { duration: weatherRoot.animFast } }
                }

                HoverHandler { id: condHover }
                MouseArea {
                    id: condMa
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: weatherRoot.showHourlyChart = !weatherRoot.showHourlyChart
                }
            }

            Item { Layout.fillWidth: true }
        }
    }

    // 3-дневный прогноз
    Row {
        spacing: 4
        Repeater {
            model: weatherRoot.forecast3DaysModel
            delegate: Rectangle {
                width: 34
                height: 44
                radius: Theme.uiRad(7)
                color: dayHover.hovered ? Qt.alpha(Theme.uiAccent, 0.10) : Theme.uiCard
                border.width: 1
                border.color: dayHover.hovered ? Theme.uiAccent : Theme.uiBorder

                Behavior on color { ColorAnimation { duration: weatherRoot.animFast } }
                Behavior on border.color { ColorAnimation { duration: weatherRoot.animFast } }

                Column {
                    anchors.centerIn: parent
                    spacing: 1
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: model.day; font.family: Theme.uiFontMono; font.pixelSize: 7; font.bold: true; color: Theme.uiTextDim }
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: model.icon; font.family: Theme.uiFontMono; font.pixelSize: 10; color: Theme.uiAccent }
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: model.hi + "°"; font.family: Theme.uiFontMono; font.pixelSize: 8; font.bold: true; color: Theme.uiText }
                }

                HoverHandler { id: dayHover }
            }
        }
    }
}
