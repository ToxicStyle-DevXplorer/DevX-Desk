// =========================================================================
// [UI] DEVX SETTINGS — TAB 3: WIDGETS GALLERY & DESKTOP MANAGER
// Visual gallery for OneUI & Material You desktop widget packs + config
// =========================================================================
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "../Widgets"
import "../Widgets/OneUI"
import "../Widgets/MaterialYou"

                        Item {
    id: widgetsTabRoot
    required property var host

                            anchors.fill: parent



                            // УРОВЕНЬ 1: Список папок стилей

                            ColumnLayout {

                                visible: host.widgetFolder === ""

                                anchors.fill: parent

                                spacing: 14



                                Rectangle {

                                    Layout.fillWidth: true

                                    height: 54

                                    radius: host.r(20)

                                    color: host.cardColor

                                    border.width: host.isManga ? 1 : 0; border.color: host.inkBorder

                                    RowLayout {

                                        anchors.fill: parent; anchors.leftMargin: 18; anchors.rightMargin: 18

                                        Text { text: "Widget Packs"; color: host.cText; font.family: host.fontUi; font.pixelSize: host.fs(14); font.bold: true }

                                        Item { Layout.fillWidth: true }

                                        Text { text: "~/.config/quickshell/components/Widgets"; color: host.cTextDim; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: host.fs(11) }

                                    }

                                }



                                GridLayout {

                                    Layout.fillWidth: true

                                    columns: 2

                                    columnSpacing: 14

                                    rowSpacing: 14



                                    Repeater {

                                        model: host.widgetPacks

                                        delegate: Rectangle {

                                            required property var modelData

                                            Layout.fillWidth: true

                                            height: 116

                                            radius: host.r(20)

                                            color: packM.containsMouse ? host.glass(host.accent, 0.12) : (host.cardColor)

                                            border.width: 1

                                            border.color: packM.containsMouse ? host.inkBorderActive : (host.isManga ? host.inkBorder : host.glass(host.cText, 0.06))

                                            Behavior on color { ColorAnimation { duration: host.dur(150) } }

                                            Behavior on border.color { ColorAnimation { duration: host.dur(150) } }



                                            RowLayout {

                                                anchors.fill: parent

                                                anchors.margins: 20

                                                spacing: 16



                                                Rectangle {

                                                    width: 56; height: 56; radius: host.r(16)

                                                    color: Qt.alpha(modelData.accent, 0.16)

                                                    border.width: host.isManga ? 1 : 0; border.color: host.inkBorder

                                                    Text {

                                                        anchors.centerIn: parent

                                                        text: modelData.icon

                                                        color: modelData.accent

                                                        font.family: "JetBrainsMono Nerd Font"

                                                        font.pixelSize: host.fs(22)

                                                    }

                                                }



                                                ColumnLayout {

                                                    Layout.fillWidth: true

                                                    spacing: 3

                                                    Text { text: modelData.name; color: host.cText; font.family: host.fontUi; font.pixelSize: host.fs(16); font.bold: true }

                                                    Text { text: modelData.subtitle; color: host.cTextDim; font.family: host.fontUi; font.pixelSize: host.fs(12) }

                                                }



                                                Text {

                                                    text: "\uf054"

                                                    color: host.cTextDim

                                                    font.family: "JetBrainsMono Nerd Font"

                                                    font.pixelSize: host.fs(13)

                                                }

                                            }



                                            MouseArea {

                                                id: packM

                                                anchors.fill: parent

                                                hoverEnabled: true

                                                cursorShape: Qt.PointingHandCursor

                                                onClicked: host.widgetFolder = modelData.id

                                            }

                                        }

                                    }

                                }



                                Item { Layout.fillHeight: true }

                            }



                            // УРОВЕНЬ 2: Внутри папки "Galaxy OneStyle"

                            Loader {
                                anchors.fill: parent
                                active: host.widgetFolder === "galaxy"
                                visible: active
                                sourceComponent: Component {
                            ColumnLayout {

                                

                                anchors.fill: parent

                                spacing: 12



                                Rectangle {

                                    Layout.fillWidth: true

                                    Layout.preferredHeight: 50

                                    radius: host.r(18)

                                    color: host.cardColor

                                    border.width: 1

                                    border.color: host.isManga ? host.inkBorder : host.glass(host.cText, 0.06)



                                    RowLayout {

                                        anchors.fill: parent

                                        anchors.leftMargin: 10

                                        anchors.rightMargin: 10

                                        spacing: 8



                                        Rectangle {

                                            height: 32; width: backR.implicitWidth + 18; radius: host.r(14); color: host.glass(host.cBg, 0.7)

                                            RowLayout {

                                                id: backR; anchors.centerIn: parent; spacing: 6

                                                Text { text: "\uf053"; color: host.cText; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: host.fs(10) }

                                                Text { text: "Packs"; color: host.cText; font.family: host.fontUi; font.pixelSize: host.fs(12); font.bold: true }

                                            }

                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: host.widgetFolder = "" }

                                        }



                                        Flickable {

                                            id: galNavFlick

                                            Layout.fillWidth: true

                                            Layout.preferredHeight: 32

                                            contentWidth: galNavRow.implicitWidth

                                            contentHeight: 32

                                            clip: true

                                            pixelAligned: true
                                    boundsBehavior: Flickable.StopAtBounds

                                            flickableDirection: Flickable.HorizontalFlick



                                            WheelHandler {

                                                onWheel: (e) => {

                                                    const maxX = Math.max(0, galNavFlick.contentWidth - galNavFlick.width)

                                                    const delta = e.angleDelta.y !== 0 ? e.angleDelta.y : e.angleDelta.x

                                                    galNavFlick.contentX = Math.max(0, Math.min(maxX, galNavFlick.contentX - delta * 0.6))

                                                }

                                            }



                                            Row {

                                                id: galNavRow

                                                spacing: 6

                                                Repeater {

                                                    model: [

                                                        { id: "battery", label: "Battery" },

                                                        { id: "photo", label: "Images" },

                                                        { id: "screentime", label: "Screen Time" },

                                                        { id: "calendar", label: "Calendar" },

                                                        { id: "today", label: "Today" },

                                                        { id: "reminders", label: "Reminders" },

                                                        { id: "activity", label: "Activity" },

                                                        { id: "analog", label: "Clock" },

                                                        { id: "dualclock", label: "Dual Clock" },

                                                        { id: "games", label: "Games" },

                                                        { id: "music", label: "Music" },

                                                        { id: "Weather", label: "Weather" },

                                                        { id: "Calculator", label: "Calculator" },

                                                        { id: "Telemetry", label: "Telemetry" },

                                                        { id: "GitHub", label: "GitHub" },

                                                        { id: "Skills", label: "Skills" }

                                                    ]

                                                    delegate: Rectangle {

                                                        required property var modelData

                                                        height: 32; width: tLbl.implicitWidth + 22; radius: host.r(14)

                                                        readonly property bool act: host.widgetSubType === modelData.id

                                                        color: act ? host.accent : host.glass(host.cBg, 0.5)

                                                        Behavior on color { ColorAnimation { duration: host.dur(140) } }

                                                        Text { id: tLbl; anchors.centerIn: parent; text: modelData.label; color: act ? host.onAccent : host.cText; font.family: host.fontUi; font.pixelSize: host.fs(11); font.bold: act }

                                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: host.widgetSubType = modelData.id }

                                                    }

                                                }

                                            }

                                        }



                                        Rectangle {

                                            height: 32; width: cntLbl.implicitWidth + 20; radius: host.r(14)

                                            color: host.glass(host.accent, 0.14)

                                            Text { id: cntLbl; anchors.centerIn: parent; text: "On desktop: " + host.activeWidgets.length; color: host.accent; font.family: host.fontUi; font.pixelSize: host.fs(11); font.bold: true }

                                        }

                                    }

                                }



                                Flickable {

                                    Layout.fillWidth: true; Layout.fillHeight: true; Layout.rightMargin: -12

                                    contentHeight: galCol.implicitHeight + 12; clip: true

                                    pixelAligned: true
                                    boundsBehavior: Flickable.StopAtBounds

                                    ScrollBar.vertical: SScrollBar { ui: host }



                                    ColumnLayout {

                                        id: galCol; width: parent.width - 28; spacing: 12



                                        // BATTERY

                                        Loader {
                                            Layout.fillWidth: true
                                            active: host.widgetSubType === "battery"
                                            visible: active
                                            sourceComponent: Component {
                                        ColumnLayout {

                                            

                                            Layout.fillWidth: true; spacing: 12

                                            GridLayout {

                                                Layout.fillWidth: true; columns: 2; columnSpacing: 12; rowSpacing: 12

                                                WCard {

                                                    ui: host; label: "Battery Circles 2x1"; cardHeight: 204

                                                    onClicked: host.addWidgetToDesktop("battery", "2x1")

                                                    BatteryCirclesWidget { anchors.centerIn: parent; devices: host.widgetDevices; sizeMode: "2x1"; styleMode: host.wStyle; surfaceOpacity: host.wOpacity; cellSize: 52; cellGap: 10 }

                                                }

                                                WCard {

                                                    ui: host; label: "Battery Circles 2x2"; cardHeight: 204

                                                    onClicked: host.addWidgetToDesktop("battery", "2x2")

                                                    BatteryCirclesWidget { anchors.centerIn: parent; devices: host.widgetDevices; sizeMode: "2x2"; styleMode: host.wStyle; surfaceOpacity: host.wOpacity; cellSize: 52; cellGap: 10 }

                                                }

                                                Repeater {

                                                    model: [

                                                        { v: "dev_info", name: "Device Info 2x2", sc: 0.78 },

                                                        { v: "bat_prog", name: "Battery Progress 2x2", sc: 0.78 },

                                                        { v: "bat_cells", name: "Battery Cells 2x2", sc: 0.78 },

                                                        { v: "bat_matrix", name: "Battery Matrix 2x2", sc: 0.78 },

                                                        { v: "bat_bar", name: "Battery Bar 2x1", sc: 0.85 },

                                                        { v: "bat_oval", name: "Battery Oval 2x1", sc: 0.85 },

                                                        { v: "bat_oval2", name: "Battery Oval 2 (2x1)", sc: 0.85 },

                                                        { v: "bat_oval3", name: "Battery Oval 3 (2x1)", sc: 0.85 },

                                                        { v: "bat_oval4", name: "Battery Oval 4 (2x1)", sc: 0.85 },

                                                        { v: "bat_horiz", name: "Battery Horizontal", sc: 0.85 },

                                                        { v: "bat_vert", name: "Battery Vertical", sc: 0.78 }

                                                    ]

                                                    delegate: WCard {

                                                        required property var modelData

                                                        ui: host; label: modelData.name; cardHeight: 204

                                                        onClicked: host.addWidgetToDesktop("batpack", modelData.v)

                                                        BatteryPackWidget { anchors.centerIn: parent; variant: modelData.v; styleMode: host.wStyle; surfaceOpacity: host.wOpacity; devices: host.widgetDevices; scale: modelData.sc }

                                                    }

                                                }

                                            }

                                            WCard {

                                                ui: host; label: "Battery Circles 4x1"; cardHeight: 156

                                                onClicked: host.addWidgetToDesktop("battery", "4x1")

                                                BatteryCirclesWidget { anchors.centerIn: parent; devices: host.widgetDevices; sizeMode: "4x1"; styleMode: host.wStyle; surfaceOpacity: host.wOpacity; cellSize: 52; cellGap: 12 }

                                            }

                                            WCard {

                                                ui: host; label: "Battery Circles 4x2"; cardHeight: 196

                                                onClicked: host.addWidgetToDesktop("battery", "4x2")

                                                BatteryCirclesWidget { anchors.centerIn: parent; devices: host.widgetDevices; sizeMode: "4x2"; styleMode: host.wStyle; surfaceOpacity: host.wOpacity; cellSize: 52; cellGap: 12 }

                                            }

                                            Repeater {

                                                model: [

                                                    { v: "dev_info_wide_c", name: "Device Info Wide (Circles) 4x2" },

                                                    { v: "dev_info_wide_b", name: "Device Info Wide (Bars) 4x2" },

                                                    { v: "bat_info_bar", name: "Battery Info Bar 4x1" },

                                                    { v: "bat_dev_name", name: "Battery With Device Name 4x2" }

                                                ]

                                                delegate: WCard {

                                                    required property var modelData

                                                    ui: host; label: modelData.name; cardHeight: 196

                                                    onClicked: host.addWidgetToDesktop("batpack", modelData.v)

                                                    BatteryPackWidget { anchors.centerIn: parent; variant: modelData.v; styleMode: host.wStyle; surfaceOpacity: host.wOpacity; devices: host.widgetDevices; scale: 0.82 }

                                                }

                                            }

                                        }
                                            }
                                        }



                                        // PHOTO

                                        Loader {
                                            Layout.fillWidth: true
                                            active: host.widgetSubType === "photo"
                                            visible: active
                                            sourceComponent: Component {
                                        ColumnLayout {

                                            

                                            Layout.fillWidth: true; spacing: 12

                                            GridLayout {

                                                Layout.fillWidth: true; columns: 2; columnSpacing: 12; rowSpacing: 12

                                                WCard {

                                                    ui: host; label: "Photo 2x1"; cardHeight: 204

                                                    onClicked: host.addWidgetToDesktop("photo", "2x1")

                                                    PhotoWidget { anchors.centerIn: parent; sizeMode: "2x1"; styleMode: host.wStyle; surfaceOpacity: host.wOpacity; previewMode: true; scale: 0.85 }

                                                }

                                                WCard {

                                                    ui: host; label: "Photo 2x2 (Square)"; cardHeight: 204

                                                    onClicked: host.addWidgetToDesktop("photo", "2x2")

                                                    PhotoWidget { anchors.centerIn: parent; sizeMode: "2x2"; styleMode: host.wStyle; surfaceOpacity: host.wOpacity; previewMode: true; scale: 0.78 }

                                                }

                                            }

                                            WCard {

                                                ui: host; label: "Photo 4x2"; cardHeight: 204

                                                onClicked: host.addWidgetToDesktop("photo", "4x2")

                                                PhotoWidget { anchors.centerIn: parent; sizeMode: "4x2"; styleMode: host.wStyle; surfaceOpacity: host.wOpacity; previewMode: true; scale: 0.82 }

                                            }

                                        }
                                            }
                                        }



                                        // SCREEN TIME

                                        Loader {
                                            Layout.fillWidth: true
                                            active: host.widgetSubType === "screentime"
                                            visible: active
                                            sourceComponent: Component {
                                        ColumnLayout {

                                            

                                            Layout.fillWidth: true; spacing: 12

                                            GridLayout {

                                                Layout.fillWidth: true; columns: 2; columnSpacing: 12; rowSpacing: 12

                                                WCard {

                                                    ui: host; label: "Screen Time 2x1"; cardHeight: 204

                                                    onClicked: host.addWidgetToDesktop("screentime", "2x1")

                                                    ScreenTimeWidget { anchors.centerIn: parent; sizeMode: "2x1"; styleMode: host.wStyle; surfaceOpacity: host.wOpacity; scale: 0.85 }

                                                }

                                                WCard {

                                                    ui: host; label: "Screen Time 2x2"; cardHeight: 204

                                                    onClicked: host.addWidgetToDesktop("screentime", "2x2")

                                                    ScreenTimeWidget { anchors.centerIn: parent; sizeMode: "2x2"; styleMode: host.wStyle; surfaceOpacity: host.wOpacity; scale: 0.78 }

                                                }

                                                Repeater {

                                                    model: [

                                                        { v: "st_bar", lbl: "Screen Time Bar 2x2", sc: 0.78 },

                                                        { v: "st_ring", lbl: "Screen Time Ring 2x2", sc: 0.78 },

                                                        { v: "st_oval", lbl: "Screen Time Oval 2x1", sc: 0.85 },

                                                        { v: "st_oval_2", lbl: "Screen Time Oval 2 (2x1)", sc: 0.85 }

                                                    ]

                                                    delegate: WCard {

                                                        required property var modelData

                                                        ui: host; label: modelData.lbl; cardHeight: 204

                                                        onClicked: host.addWidgetToDesktop("stpack", modelData.v)

                                                        ScreenTimePackWidget { anchors.centerIn: parent; variant: modelData.v; styleMode: host.wStyle; surfaceOpacity: host.wOpacity; scale: modelData.sc }

                                                    }

                                                }

                                            }

                                            WCard {

                                                ui: host; label: "Screen Time 4x1"; cardHeight: 156

                                                onClicked: host.addWidgetToDesktop("screentime", "4x1")

                                                ScreenTimeWidget { anchors.centerIn: parent; sizeMode: "4x1"; styleMode: host.wStyle; surfaceOpacity: host.wOpacity; scale: 0.85 }

                                            }

                                            WCard {

                                                ui: host; label: "Screen Time 4x2"; cardHeight: 204

                                                onClicked: host.addWidgetToDesktop("screentime", "4x2")

                                                ScreenTimeWidget { anchors.centerIn: parent; sizeMode: "4x2"; styleMode: host.wStyle; surfaceOpacity: host.wOpacity; scale: 0.82 }

                                            }

                                        }
                                            }
                                        }



                                        // GAMES

                                        Loader {
                                            Layout.fillWidth: true
                                            active: host.widgetSubType === "games"
                                            visible: active
                                            sourceComponent: Component {
                                        ColumnLayout {

                                             Layout.fillWidth: true; spacing: 12

                                            GridLayout {

                                                Layout.fillWidth: true; columns: 2; columnSpacing: 12; rowSpacing: 12

                                                Repeater {

                                                    model: [

                                                        { v: "ttt_ai", lbl: "Tic Tac Toe (AI) 2x2", sc: 0.78 },

                                                        { v: "ttt_2p", lbl: "Tic Tac Toe (2P) 2x2", sc: 0.78 },

                                                        { v: "dino", lbl: "Dino Game 2x2", sc: 0.78 },

                                                        { v: "truth_dare", lbl: "Truth & Dare 2x2", sc: 0.78 },

                                                        { v: "dice_2x2", lbl: "Dice 2x2", sc: 0.78 },

                                                        { v: "dice_1x1", lbl: "Dice Small 1x1", sc: 1.0 }

                                                    ]

                                                    delegate: WCard {

                                                        required property var modelData

                                                        ui: host; label: modelData.lbl; cardHeight: 204

                                                        onClicked: host.addWidgetToDesktop("gamespack", modelData.v)

                                                        GamesPackWidget { anchors.centerIn: parent; variant: modelData.v; styleMode: host.wStyle; surfaceOpacity: host.wOpacity; scale: modelData.sc }

                                                    }

                                                }

                                            }

                                        }
                                            }
                                        }



                                        // MUSIC

                                        Loader {
                                            Layout.fillWidth: true
                                            active: host.widgetSubType === "music"
                                            visible: active
                                            sourceComponent: Component {
                                        ColumnLayout {

                                             Layout.fillWidth: true; spacing: 12

                                            GridLayout {

                                                Layout.fillWidth: true; columns: 2; columnSpacing: 12; rowSpacing: 12

                                                Repeater {

                                                    model: [

                                                        { v: "music_player", lbl: "Music Player 2x2" },

                                                        { v: "music_compact", lbl: "Music Compact 2x2" },

                                                        { v: "music_simple", lbl: "Music Simple 2x2" },

                                                        { v: "music_disk", lbl: "Music Disk 2x2" }

                                                    ]

                                                    delegate: WCard {

                                                        required property var modelData

                                                        ui: host; label: modelData.lbl; cardHeight: 204

                                                        onClicked: host.addWidgetToDesktop("musicpack", modelData.v)

                                                        MusicPackWidget { anchors.centerIn: parent; variant: modelData.v; styleMode: host.wStyle; surfaceOpacity: host.wOpacity; previewMode: true; scale: 0.78 }

                                                    }

                                                }

                                            }

                                            Repeater {

                                                model: [

                                                    { v: "music_large_2", lbl: "Music Large 2 (4x2)" },

                                                    { v: "music_bar_2", lbl: "Music Bar 2 (4x2)" },

                                                    { v: "music_large", lbl: "Music Large 4x2" },

                                                    { v: "music_bar", lbl: "Music Bar 4x2" }

                                                ]

                                                delegate: WCard {

                                                    required property var modelData

                                                    ui: host; label: modelData.lbl; cardHeight: 196

                                                    onClicked: host.addWidgetToDesktop("musicpack", modelData.v)

                                                    MusicPackWidget { anchors.centerIn: parent; variant: modelData.v; styleMode: host.wStyle; surfaceOpacity: host.wOpacity; previewMode: true; scale: 0.82 }

                                                }

                                            }

                                        }
                                            }
                                        }



                                        // WEATHER PACK

                                        Loader {
                                            Layout.fillWidth: true
                                            active: host.widgetSubType === "Weather"
                                            visible: active
                                            sourceComponent: Component {
                                        ColumnLayout {

                                             Layout.fillWidth: true; spacing: 12

                                            GridLayout {

                                                Layout.fillWidth: true; columns: 2; columnSpacing: 12; rowSpacing: 12

                                                Repeater {

                                                    model: [

                                                        { v: "w_location", lbl: "Weather Location 2x2", sc: 0.78 },

                                                        { v: "w_forecast", lbl: "Weather Forecast 2x2", sc: 0.78 },

                                                        { v: "w_aqi", lbl: "Air Quality 2x2", sc: 0.78 },

                                                        { v: "w_uv", lbl: "UV Index 2x2", sc: 0.78 },

                                                        { v: "w_humidity", lbl: "Humidity 2x2", sc: 0.78 },

                                                        { v: "w_visibility", lbl: "Visibility 2x2", sc: 0.78 },

                                                        { v: "w_wind", lbl: "Wind Speed 2x2", sc: 0.78 },

                                                        { v: "w_sun_dual", lbl: "Sunset/SunRise 2x2", sc: 0.78 },

                                                        { v: "w_moon_2x2", lbl: "Moonphase 2x2", sc: 0.78 },

                                                        { v: "w_moon_1x1", lbl: "Moonphase 1x1", sc: 0.95 },

                                                        { v: "w_oval", lbl: "Weather Oval 2x1", sc: 0.9 },

                                                        { v: "w_sunrise", lbl: "SunRise 2x1", sc: 0.9 },

                                                        { v: "w_sunset", lbl: "Sunset 2x1", sc: 0.9 },

                                                        { v: "w_moonrise", lbl: "Moonrise 2x1", sc: 0.9 },

                                                        { v: "w_moonset", lbl: "Moonset 2x1", sc: 0.9 }

                                                    ]

                                                    delegate: WCard {

                                                        required property var modelData

                                                        ui: host; label: modelData.lbl; cardHeight: 204

                                                        onClicked: host.addWidgetToDesktop("weatherpack", modelData.v)

                                                        WeatherPackWidget { anchors.centerIn: parent; variant: modelData.v; styleMode: host.wStyle; surfaceOpacity: host.wOpacity; previewMode: true; scale: modelData.sc }

                                                    }

                                                }

                                            }

                                            Repeater {

                                                model: [

                                                    { v: "w_long", lbl: "Weather Long 4x2" },

                                                    { v: "w_large", lbl: "Weather Large 4x2" },

                                                    { v: "w_large_detail", lbl: "Weather Large Detail 4x2" },

                                                    { v: "w_moon_dual", lbl: "Moonset/MoonRise 4x2" }

                                                ]

                                                delegate: WCard {

                                                    required property var modelData

                                                    ui: host; label: modelData.lbl; cardHeight: 196

                                                    onClicked: host.addWidgetToDesktop("weatherpack", modelData.v)

                                                    WeatherPackWidget { anchors.centerIn: parent; variant: modelData.v; styleMode: host.wStyle; surfaceOpacity: host.wOpacity; previewMode: true; scale: 0.82 }

                                                }

                                            }

                                        }
                                            }
                                        }



                                        // CALCULATOR PACK

                                        Loader {
                                            Layout.fillWidth: true
                                            active: host.widgetSubType === "Calculator"
                                            visible: active
                                            sourceComponent: Component {
                                        ColumnLayout {

                                             Layout.fillWidth: true; spacing: 12

                                            WCard {

                                                ui: host; label: "Calculator 1 (3x2)"; cardHeight: 276

                                                onClicked: host.addWidgetToDesktop("calcpack", "calc_1")

                                                CalculatorPackWidget { anchors.centerIn: parent; variant: "calc_1"; styleMode: host.wStyle; surfaceOpacity: host.wOpacity; previewMode: true; scale: 0.68 }

                                            }

                                            WCard {

                                                ui: host; label: "Calculator 2 (4x2)"; cardHeight: 196

                                                onClicked: host.addWidgetToDesktop("calcpack", "calc_2")

                                                CalculatorPackWidget { anchors.centerIn: parent; variant: "calc_2"; styleMode: host.wStyle; surfaceOpacity: host.wOpacity; previewMode: true; scale: 0.82 }

                                            }

                                        }
                                            }
                                        }



                                        // TELEMETRY & COUNTERS PACK

                                        Loader {
                                            Layout.fillWidth: true
                                            active: host.widgetSubType === "Telemetry"
                                            visible: active
                                            sourceComponent: Component {
                                        ColumnLayout {

                                             Layout.fillWidth: true; spacing: 12

                                            GridLayout {

                                                Layout.fillWidth: true; columns: 2; columnSpacing: 12; rowSpacing: 12

                                                Repeater {

                                                    model: [

                                                        { v: "tel_mem_1x1", lbl: "Memory Small 1x1", sc: 0.95 },

                                                        { v: "tel_disk_1x1", lbl: "Storage Small 1x1", sc: 0.95 },

                                                        { v: "tel_mem_2x1", lbl: "Memory 1 (2x1)", sc: 0.9 },

                                                        { v: "tel_disk_2x1", lbl: "Storage 1 (2x1)", sc: 0.9 },

                                                        { v: "tel_dual_2x1", lbl: "Memory/Storage 2x1", sc: 0.9 },

                                                        { v: "tel_cpu_1x1", lbl: "CPU Small 1x1", sc: 0.95 },

                                                        { v: "tel_gpu_1x1", lbl: "GPU Small 1x1", sc: 0.95 },

                                                        { v: "tel_cpu_2x1", lbl: "CPU 1 (2x1)", sc: 0.9 },

                                                        { v: "tel_gpu_2x1", lbl: "GPU 1 (2x1)", sc: 0.9 },

                                                        { v: "cnt_square", lbl: "Tap Counter Square 2x2", sc: 0.78 },

                                                        { v: "cnt_oval_2", lbl: "Tap Counter Oval 2 (2x1)", sc: 0.9 },

                                                        { v: "cnt_vert", lbl: "Tap Counter Vertical 1x2", sc: 0.78 },

                                                        { v: "cnt_oval", lbl: "Tap Counter Oval 2x1", sc: 0.9 },

                                                        { v: "cnt_dark", lbl: "Tap Counter 2x2", sc: 0.78 },

                                                        { v: "age_tracker", lbl: "Age Tracker 2x2", sc: 0.78 }

                                                    ]

                                                    delegate: WCard {

                                                        required property var modelData

                                                        ui: host; label: modelData.lbl; cardHeight: 204

                                                        onClicked: host.addWidgetToDesktop("telpack", modelData.v)

                                                        TelemetryPackWidget { anchors.centerIn: parent; variant: modelData.v; styleMode: host.wStyle; surfaceOpacity: host.wOpacity; previewMode: true; scale: modelData.sc }

                                                    }

                                                }

                                            }

                                        }
                                            }
                                        }



                                        // GITHUB PACK

                                        Loader {
                                            Layout.fillWidth: true
                                            active: host.widgetSubType === "GitHub"
                                            visible: active
                                            sourceComponent: Component {
                                        ColumnLayout {

                                             Layout.fillWidth: true; spacing: 12

                                            Rectangle {

                                                Layout.fillWidth: true; Layout.preferredHeight: 54; radius: host.r(18); color: host.glass(host.cSurface, 0.62)

                                                border.width: 1; border.color: host.glass(host.cText, 0.06)

                                                RowLayout {

                                                    anchors.fill: parent; anchors.margins: 10; spacing: 10

                                                    Text { text: "GitHub"; color: host.cText; font.family: host.fontUi; font.pixelSize: host.fs(12); font.bold: true }

                                                    Rectangle {

                                                        Layout.fillWidth: true; Layout.fillHeight: true; radius: host.r(12); color: host.glass(host.cBg, 0.7)

                                                        TextInput {

                                                            id: ghIn; anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12

                                                            verticalAlignment: TextInput.AlignVCenter; color: host.cText; font.family: host.fontUi; font.pixelSize: host.fs(12); clip: true

                                                            selectByMouse: true; onTextChanged: host.ghUserInput = text; onAccepted: { var u = text.trim(); if (u !== "") { host.saveGithubUser(u); host.ghUserInput = u; } }

                                                            Text { visible: ghIn.text === ""; anchors.verticalCenter: parent.verticalCenter; text: "Enter GitHub username..."; color: host.cTextDim; opacity: 0.6; font.pixelSize: host.fs(12) }

                                                        }

                                                    }

                                                    SettingsKit_UI.SButton {

                                                        ui: host; implicitHeight: 34; text: "Connect"

                                                        onClicked: {

                                                            var u = ghIn.text.trim()

                                                            if (u !== "") {

                                                                host.saveGithubUser(u)

                                                                host.ghUserInput = u

                                                            }

                                                        }

                                                    }

                                                }

                                            }

                                            Repeater {

                                                model: [

                                                    { v: "gh_overview", lbl: "GitHub Overview 4x2" },

                                                    { v: "gh_heatmap", lbl: "GitHub Contributions 4x2" },

                                                    { v: "gh_streak", lbl: "GitHub Streak 4x2" },

                                                    { v: "gh_pinned", lbl: "GitHub Pinned Repos 4x2" }

                                                ]

                                                delegate: WCard {

                                                    required property var modelData

                                                    ui: host; label: modelData.lbl; cardHeight: 196

                                                    onClicked: host.addWidgetToDesktop("githubpack", modelData.v)

                                                    GitHubPackWidget { anchors.centerIn: parent; variant: modelData.v; styleMode: host.wStyle; surfaceOpacity: host.wOpacity; previewMode: host.ghUserInput === ""; usernameOverride: host.ghUserInput; scale: 0.82 }

                                                }

                                            }

                                        }
                                            }
                                        }



                                        // SKILLS PACK

                                        Loader {
                                            Layout.fillWidth: true
                                            active: host.widgetSubType === "Skills"
                                            visible: active
                                            sourceComponent: Component {
                                        ColumnLayout {

                                             Layout.fillWidth: true; spacing: 12

                                            GridLayout {

                                                Layout.fillWidth: true; columns: 4; columnSpacing: 12; rowSpacing: 12

                                                Repeater {

                                                    model: [

                                                        { v: "sk_cpp", lbl: "C++" }, { v: "sk_python", lbl: "Python" }, { v: "sk_js", lbl: "JS" }, { v: "sk_html", lbl: "HTML5" },

                                                        { v: "sk_css", lbl: "CSS3" }, { v: "sk_tailwind", lbl: "Tailwind" }, { v: "sk_sqlite", lbl: "SQLite" }, { v: "sk_godot", lbl: "Godot" },

                                                        { v: "sk_arch", lbl: "Arch" }, { v: "sk_linux", lbl: "Linux" }, { v: "sk_nvim", lbl: "Neovim" }, { v: "sk_git", lbl: "Git" },

                                                        { v: "sk_obsidian", lbl: "Obsidian" }, { v: "sk_ts", lbl: "TypeScript" }, { v: "sk_rust", lbl: "Rust" }, { v: "sk_go", lbl: "Go" },

                                                        { v: "sk_c", lbl: "C" }, { v: "sk_qt", lbl: "Qt/QML" }, { v: "sk_bash", lbl: "Bash" }, { v: "sk_react", lbl: "React" },

                                                        { v: "sk_next", lbl: "Next.js" }, { v: "sk_vue", lbl: "Vue" }, { v: "sk_node", lbl: "Node.js" }, { v: "sk_docker", lbl: "Docker" },

                                                        { v: "sk_k8s", lbl: "K8s" }, { v: "sk_pg", lbl: "Postgres" }, { v: "sk_redis", lbl: "Redis" }, { v: "sk_hypr", lbl: "Hyprland" },

                                                        { v: "sk_wayland", lbl: "Wayland" }, { v: "sk_cmake", lbl: "CMake" }, { v: "sk_llvm", lbl: "LLVM" }, { v: "sk_verilog", lbl: "Verilog" },

                                                        { v: "sk_matlab", lbl: "MATLAB" }, { v: "sk_pytorch", lbl: "PyTorch" }, { v: "sk_tf", lbl: "TF" }, { v: "sk_vite", lbl: "Vite" },

                                                        { v: "sk_svelte", lbl: "Svelte" }, { v: "sk_graphql", lbl: "GraphQL" }, { v: "sk_nginx", lbl: "Nginx" }, { v: "sk_figma", lbl: "Figma" },

                                                        { v: "sk_blender", lbl: "Blender" }, { v: "sk_vscode", lbl: "VSCode" }, { v: "sk_gh", lbl: "GitHub" }

                                                    ]

                                                    delegate: WCard {

                                                        required property var modelData

                                                        ui: host; label: modelData.lbl; cardHeight: 138

                                                        onClicked: host.addWidgetToDesktop("skillspack", modelData.v)

                                                        SkillsPackWidget { anchors.centerIn: parent; variant: modelData.v; styleMode: host.wStyle; surfaceOpacity: host.wOpacity; previewMode: true; scale: 0.9 }

                                                    }

                                                }

                                            }

                                        }
                                            }
                                        }



                                        // CALENDAR

                                        Loader {
                                            Layout.fillWidth: true
                                            active: host.widgetSubType === "calendar"
                                            visible: active
                                            sourceComponent: Component {
                                        ColumnLayout {

                                            

                                            Layout.fillWidth: true; spacing: 12

                                            GridLayout {

                                                Layout.fillWidth: true; columns: 2; columnSpacing: 12; rowSpacing: 12

                                                Repeater {

                                                    model: [

                                                        { id: "month_2x2", name: "Month 2x2", wtype: "month", wsize: "2x2", sc: 0.78 },

                                                        { id: "date_big", name: "Date Big 2x2", wtype: "calpack", wsize: "date_big", sc: 0.78 },

                                                        { id: "date_time_box", name: "Date Time Box 2x2", wtype: "calpack", wsize: "date_time_box", sc: 0.78 },

                                                        { id: "date_time_block", name: "Date Time Block 2x2", wtype: "calpack", wsize: "date_time_block", sc: 0.78 },

                                                        { id: "date_dot_2", name: "Date Dot Matrix 2x2", wtype: "calpack", wsize: "date_dot_2", sc: 0.78 },

                                                        { id: "day_stack", name: "Day Stack 2x2", wtype: "calpack", wsize: "day_stack", sc: 0.78 },

                                                        { id: "cal_day", name: "Calendar Day 2x2", wtype: "calpack", wsize: "cal_day", sc: 0.78 },

                                                        { id: "date_slash", name: "Date Slash 2x2", wtype: "calpack", wsize: "date_slash", sc: 0.78 },

                                                        { id: "flip_date", name: "Flip Date 2x2", wtype: "calpack", wsize: "flip_date", sc: 0.78 },

                                                        { id: "day_prog", name: "Day Progress 2x2", wtype: "calpack", wsize: "day_prog", sc: 0.78 },

                                                        { id: "month_prog", name: "Month Progress 2x2", wtype: "calpack", wsize: "month_prog", sc: 0.78 },

                                                        { id: "year_prog", name: "Year Progress 2x2", wtype: "calpack", wsize: "year_prog", sc: 0.78 },

                                                        { id: "cal_mini", name: "Calendar Mini 1x1", wtype: "calpack", wsize: "cal_mini", sc: 1.0 },

                                                        { id: "day_oval", name: "Day Oval 2x1", wtype: "calpack", wsize: "day_oval", sc: 0.85 },

                                                        { id: "date_oval", name: "Date Oval 2x1", wtype: "calpack", wsize: "date_oval", sc: 0.85 },

                                                        { id: "date_oval_2", name: "Date Oval 2 (2x1)", wtype: "calpack", wsize: "date_oval_2", sc: 0.85 }

                                                    ]

                                                    delegate: WCard {

                                                        required property var modelData

                                                        ui: host; label: modelData.name; cardHeight: 204

                                                        onClicked: host.addWidgetToDesktop(modelData.wtype, modelData.wsize)

                                                        MonthCalendarWidget { visible: modelData.wtype === "month"; anchors.centerIn: parent; sizeMode: "2x2"; styleMode: host.wStyle; surfaceOpacity: host.wOpacity; scale: modelData.sc }

                                                        CalendarPackWidget { visible: modelData.wtype === "calpack"; anchors.centerIn: parent; variant: modelData.wsize; styleMode: host.wStyle; surfaceOpacity: host.wOpacity; scale: modelData.sc }

                                                    }

                                                }

                                            }

                                            Repeater {

                                                model: [

                                                    { id: "two_cal", name: "Two Calendars 4x2", wtype: "month", wsize: "4x2" },

                                                    { id: "five_days", name: "5 Days Calendar 4x2", wtype: "calpack", wsize: "five_days" },

                                                    { id: "cal_month", name: "Calendar Month 4x2", wtype: "calpack", wsize: "cal_month" },

                                                    { id: "event_cal", name: "Event Calendar 4x2", wtype: "calpack", wsize: "event_cal" },

                                                    { id: "cal_large", name: "Calendar Large 4x2", wtype: "calpack", wsize: "cal_large" },

                                                    { id: "cal_bar", name: "Calendar Bar 4x2", wtype: "calpack", wsize: "cal_bar" },

                                                    { id: "cal_bar_2", name: "Calendar Bar 2 (4x2)", wtype: "calpack", wsize: "cal_bar_2" }

                                                ]

                                                delegate: WCard {

                                                    required property var modelData

                                                    ui: host; label: modelData.name; cardHeight: 196

                                                    onClicked: host.addWidgetToDesktop(modelData.wtype, modelData.wsize)

                                                    MonthCalendarWidget { visible: modelData.wtype === "month"; anchors.centerIn: parent; sizeMode: "4x2"; styleMode: host.wStyle; surfaceOpacity: host.wOpacity; scale: 0.82 }

                                                    CalendarPackWidget { visible: modelData.wtype === "calpack"; anchors.centerIn: parent; variant: modelData.wsize; styleMode: host.wStyle; surfaceOpacity: host.wOpacity; scale: 0.82 }

                                                }

                                            }

                                        }
                                            }
                                        }



                                        // TODAY

                                        Loader {
                                            Layout.fillWidth: true
                                            active: host.widgetSubType === "today"
                                            visible: active
                                            sourceComponent: Component {
                                        ColumnLayout {

                                            

                                            Layout.fillWidth: true; spacing: 12

                                            GridLayout {

                                                Layout.fillWidth: true; columns: 2; columnSpacing: 12; rowSpacing: 12

                                                WCard {

                                                    ui: host; label: "Today 2x1"; cardHeight: 204

                                                    onClicked: host.addWidgetToDesktop("today", "2x1")

                                                    TodayCalendarWidget { anchors.centerIn: parent; sizeMode: "2x1"; styleMode: host.wStyle; surfaceOpacity: host.wOpacity; scale: 0.85 }

                                                }

                                                WCard {

                                                    ui: host; label: "Today 2x2"; cardHeight: 204

                                                    onClicked: host.addWidgetToDesktop("today", "2x2")

                                                    TodayCalendarWidget { anchors.centerIn: parent; sizeMode: "2x2"; styleMode: host.wStyle; surfaceOpacity: host.wOpacity; scale: 0.78 }

                                                }

                                            }

                                            WCard {

                                                ui: host; label: "Today 4x2"; cardHeight: 204

                                                onClicked: host.addWidgetToDesktop("today", "4x2")

                                                TodayCalendarWidget { anchors.centerIn: parent; sizeMode: "4x2"; styleMode: host.wStyle; surfaceOpacity: host.wOpacity; scale: 0.82 }

                                            }

                                        }
                                            }
                                        }



                                        // REMINDERS

                                        Loader {
                                            Layout.fillWidth: true
                                            active: host.widgetSubType === "reminders"
                                            visible: active
                                            sourceComponent: Component {
                                        ColumnLayout {

                                            

                                            Layout.fillWidth: true; spacing: 12

                                            GridLayout {

                                                Layout.fillWidth: true; columns: 2; columnSpacing: 12; rowSpacing: 12

                                                WCard {

                                                    ui: host; label: "Reminders 2x1"; cardHeight: 204

                                                    onClicked: host.addWidgetToDesktop("reminders", "2x1")

                                                    RemindersWidget { anchors.centerIn: parent; sizeMode: "2x1"; styleMode: host.wStyle; surfaceOpacity: host.wOpacity; scale: 0.85 }

                                                }

                                                WCard {

                                                    ui: host; label: "Reminders 2x2"; cardHeight: 204

                                                    onClicked: host.addWidgetToDesktop("reminders", "2x2")

                                                    RemindersWidget { anchors.centerIn: parent; sizeMode: "2x2"; styleMode: host.wStyle; surfaceOpacity: host.wOpacity; scale: 0.78 }

                                                }

                                            }

                                            WCard {

                                                ui: host; label: "Reminders 4x2"; cardHeight: 204

                                                onClicked: host.addWidgetToDesktop("reminders", "4x2")

                                                RemindersWidget { anchors.centerIn: parent; sizeMode: "4x2"; styleMode: host.wStyle; surfaceOpacity: host.wOpacity; scale: 0.82 }

                                            }

                                        }
                                            }
                                        }



                                        // ACTIVITY

                                        Loader {
                                            Layout.fillWidth: true
                                            active: host.widgetSubType === "activity"
                                            visible: active
                                            sourceComponent: Component {
                                        ColumnLayout {

                                            

                                            Layout.fillWidth: true; spacing: 12

                                            GridLayout {

                                                Layout.fillWidth: true; columns: 2; columnSpacing: 12; rowSpacing: 12

                                                WCard {

                                                    ui: host; label: "Activity 2x1"; cardHeight: 204

                                                    onClicked: host.addWidgetToDesktop("activity", "2x1")

                                                    ActivityWidget { anchors.centerIn: parent; sizeMode: "2x1"; styleMode: host.wStyle; surfaceOpacity: host.wOpacity; scale: 0.85 }

                                                }

                                                WCard {

                                                    ui: host; label: "Activity 2x2"; cardHeight: 204

                                                    onClicked: host.addWidgetToDesktop("activity", "2x2")

                                                    ActivityWidget { anchors.centerIn: parent; sizeMode: "2x2"; styleMode: host.wStyle; surfaceOpacity: host.wOpacity; scale: 0.78 }

                                                }

                                            }

                                            WCard {

                                                ui: host; label: "Activity 4x2"; cardHeight: 204

                                                onClicked: host.addWidgetToDesktop("activity", "4x2")

                                                ActivityWidget { anchors.centerIn: parent; sizeMode: "4x2"; styleMode: host.wStyle; surfaceOpacity: host.wOpacity; scale: 0.82 }

                                            }

                                        }
                                            }
                                        }



                                        // ANALOG CLOCK

                                        Loader {
                                            Layout.fillWidth: true
                                            active: host.widgetSubType === "analog"
                                            visible: active
                                            sourceComponent: Component {
                                        ColumnLayout {

                                            

                                            Layout.fillWidth: true; spacing: 12

                                            GridLayout {

                                                Layout.fillWidth: true; columns: 2; columnSpacing: 12; rowSpacing: 12

                                                WCard {

                                                    ui: host; label: "Analog Clock 2x1"; cardHeight: 204

                                                    onClicked: host.addWidgetToDesktop("analog", "2x1")

                                                    AnalogClockWidget { anchors.centerIn: parent; sizeMode: "2x1"; styleMode: host.wStyle; surfaceOpacity: host.wOpacity; scale: 0.85 }

                                                }

                                                WCard {

                                                    ui: host; label: "Analog Clock 2x2"; cardHeight: 204

                                                    onClicked: host.addWidgetToDesktop("analog", "2x2")

                                                    AnalogClockWidget { anchors.centerIn: parent; sizeMode: "2x2"; styleMode: host.wStyle; surfaceOpacity: host.wOpacity; scale: 0.78 }

                                                }

                                                Repeater {

                                                    model: [

                                                        { v: "analog_day", name: "Analog Day 2x2", sc: 0.78 },

                                                        { v: "analog_clean", name: "Analog Clean 2x2", sc: 0.78 },

                                                        { v: "analog_dots", name: "Analog Dots 2x2", sc: 0.78 },

                                                        { v: "week_days", name: "Week Days 2x2", sc: 0.78 },

                                                        { v: "analog_rays", name: "Analog Rays 2x2", sc: 0.78 },

                                                        { v: "analog_big_nums", name: "Analog Big Nums 2x2", sc: 0.78 },

                                                        { v: "analog_conc", name: "Matrix BCD 2x2", sc: 0.78 },

                                                        { v: "hybrid_oval", name: "Hybrid Clock Oval 2x1", sc: 0.85 }

                                                    ]

                                                    delegate: WCard {

                                                        required property var modelData

                                                        ui: host; label: modelData.name; cardHeight: 204

                                                        onClicked: host.addWidgetToDesktop("clockpack", modelData.v)

                                                        ClockPackWidget { anchors.centerIn: parent; variant: modelData.v; styleMode: host.wStyle; surfaceOpacity: host.wOpacity; devices: host.widgetDevices; scale: modelData.sc }

                                                    }

                                                }

                                            }

                                            Repeater {

                                                model: [

                                                    { v: "analog_with_day", name: "Analog Clock With Day 4x2" },

                                                    { v: "hybrid_large", name: "Hybrid Clock Large 4x2" }

                                                ]

                                                delegate: WCard {

                                                    required property var modelData

                                                    ui: host; label: modelData.name; cardHeight: 196

                                                    onClicked: host.addWidgetToDesktop("clockpack", modelData.v)

                                                    ClockPackWidget { anchors.centerIn: parent; variant: modelData.v; styleMode: host.wStyle; surfaceOpacity: host.wOpacity; devices: host.widgetDevices; scale: 0.82 }

                                                }

                                            }

                                        }
                                            }
                                        }



                                        // DUAL & DIGITAL CLOCK

                                        Loader {
                                            Layout.fillWidth: true
                                            active: host.widgetSubType === "dualclock"
                                            visible: active
                                            sourceComponent: Component {
                                        ColumnLayout {

                                             Layout.fillWidth: true; spacing: 12

                                            GridLayout {

                                                Layout.fillWidth: true; columns: 2; columnSpacing: 12; rowSpacing: 12

                                                Repeater {

                                                    model: [

                                                        { st: "digital_red", sz: "2x2", lbl: "Digital Red 2x2" },

                                                        { st: "digital_boxed", sz: "2x2", lbl: "Digital Boxed 2x2" },

                                                        { st: "digital_3d", sz: "2x2", lbl: "Digital 3D 2x2" },

                                                        { st: "clock_calendar", sz: "2x2", lbl: "Clock Calendar 2x2" },

                                                        { st: "time_stack", sz: "2x2", lbl: "Time Stack 2x2" },

                                                        { st: "digital_geo", sz: "2x2", lbl: "Digital Geo 2x2" },

                                                        { st: "digital_tall", sz: "2x2", lbl: "Digital Tall 2x2" },

                                                        { st: "digital_block", sz: "2x2", lbl: "Digital Block 2x2" },

                                                        { st: "clock_mini", sz: "1x1", lbl: "Clock Mini 1x1" },

                                                        { st: "clock_vert", sz: "1x2", lbl: "Clock Vertical 1x2" },

                                                        { st: "time_ampm", sz: "2x1", lbl: "Time AM/PM 2x1" },

                                                        { st: "time_horiz", sz: "2x1", lbl: "Time Horizontal 2x1" },

                                                        { st: "its_time", sz: "2x1", lbl: "It's Time 2x1" },

                                                        { st: "time_pill", sz: "2x1", lbl: "Time Pill 2x1" },

                                                        { st: "digital_sketch", sz: "2x2", lbl: "Digital Sketch 2x2" },

                                                        { st: "digital_solid", sz: "2x2", lbl: "Digital Solid 2x2" },

                                                        { st: "digital_nested", sz: "2x2", lbl: "Digital Nested 2x2" },

                                                        { st: "digital_outline", sz: "2x2", lbl: "Digital Outline 2x2" },

                                                        { st: "digital_serif", sz: "2x2", lbl: "Digital Serif 2x2" }

                                                    ]

                                                    delegate: WCard {

                                                        required property var modelData

                                                        ui: host; label: modelData.lbl; cardHeight: 204

                                                        onClicked: host.addWidgetToDesktop("digitalpack", modelData.sz, modelData.st)

                                                        DigitalClockPackWidget { anchors.centerIn: parent; sizeMode: modelData.sz; variant: modelData.st; styleMode: host.wStyle; surfaceOpacity: host.wOpacity; scale: 0.82 }

                                                    }

                                                }

                                                WCard {

                                                    ui: host; label: "Dual Clock 2x1"; cardHeight: 204

                                                    onClicked: host.addWidgetToDesktop("dualclock", "2x1")

                                                    DualClockWidget { anchors.centerIn: parent; sizeMode: "2x1"; styleMode: host.wStyle; surfaceOpacity: host.wOpacity; scale: 0.85 }

                                                }

                                                WCard {

                                                    ui: host; label: "Dual Clock 2x2"; cardHeight: 204

                                                    onClicked: host.addWidgetToDesktop("dualclock", "2x2")

                                                    DualClockWidget { anchors.centerIn: parent; sizeMode: "2x2"; styleMode: host.wStyle; surfaceOpacity: host.wOpacity; scale: 0.78 }

                                                }

                                            }

                                            Repeater {

                                                model: [

                                                    { st: "digital_large", sz: "4x2", lbl: "Digital Large 4x2" },

                                                    { st: "digital_stencil", sz: "4x2", lbl: "Digital Stencil 4x2" },

                                                    { st: "digital_thin", sz: "4x2", lbl: "Digital Thin 4x2" },

                                                    { st: "clock_mixed", sz: "4x2", lbl: "Clock Mixed 4x2" },

                                                    { st: "clock_bold", sz: "4x2", lbl: "Clock Bold 4x2" }

                                                ]

                                                delegate: WCard {

                                                    required property var modelData

                                                    ui: host; label: modelData.lbl; cardHeight: 196

                                                    onClicked: host.addWidgetToDesktop("digitalpack", modelData.sz, modelData.st)

                                                    DigitalClockPackWidget { anchors.centerIn: parent; sizeMode: modelData.sz; variant: modelData.st; styleMode: host.wStyle; surfaceOpacity: host.wOpacity; scale: 0.80 }

                                                }

                                            }

                                            WCard {

                                                ui: host; label: "Dual Analog 4x2"; cardHeight: 196

                                                onClicked: host.addWidgetToDesktop("dualanalog", "4x2")

                                                DualAnalogWidget { anchors.centerIn: parent; styleMode: host.wStyle; surfaceOpacity: host.wOpacity; scale: 0.82 }

                                            }

                                            WCard {

                                                ui: host; label: "Dual Clock 4x1"; cardHeight: 156

                                                onClicked: host.addWidgetToDesktop("dualclock", "4x1")

                                                DualClockWidget { anchors.centerIn: parent; sizeMode: "4x1"; styleMode: host.wStyle; surfaceOpacity: host.wOpacity; scale: 0.85 }

                                            }

                                            WCard {

                                                ui: host; label: "Dual Clock 4x2"; cardHeight: 196

                                                onClicked: host.addWidgetToDesktop("dualclock", "4x2")

                                                DualClockWidget { anchors.centerIn: parent; sizeMode: "4x2"; styleMode: host.wStyle; surfaceOpacity: host.wOpacity; scale: 0.82 }

                                            }

                                        }
                                            }
                                        }

                                    }

                                }



                                WDock { ui: host }

                            }
                                }
                            }



                            // УРОВЕНЬ 2: Внутри папки "Material You 3"

                            Loader {
                                anchors.fill: parent
                                active: host.widgetFolder === "material3"
                                visible: active
                                sourceComponent: Component {
                            ColumnLayout {

                                

                                anchors.fill: parent

                                spacing: 12



                                Rectangle {

                                    Layout.fillWidth: true

                                    Layout.preferredHeight: 50

                                    radius: host.r(18)

                                    color: host.cardColor

                                    border.width: 1

                                    border.color: host.isManga ? host.inkBorder : host.glass(host.cText, 0.06)



                                    RowLayout {

                                        anchors.fill: parent

                                        anchors.leftMargin: 10

                                        anchors.rightMargin: 10

                                        spacing: 8



                                        Rectangle {

                                            height: 32; width: m3BackR.implicitWidth + 18; radius: host.r(14); color: host.glass(host.cBg, 0.7)

                                            RowLayout {

                                                id: m3BackR; anchors.centerIn: parent; spacing: 6

                                                Text { text: "\uf053"; color: host.cText; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: host.fs(10) }

                                                Text { text: "Packs"; color: host.cText; font.family: host.fontUi; font.pixelSize: host.fs(12); font.bold: true }

                                            }

                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: host.widgetFolder = "" }

                                        }



                                        Flickable {

                                            id: m3NavFlick

                                            Layout.fillWidth: true

                                            Layout.preferredHeight: 32

                                            contentWidth: m3NavRow.implicitWidth

                                            contentHeight: 32

                                            clip: true

                                            pixelAligned: true
                                    boundsBehavior: Flickable.StopAtBounds

                                            flickableDirection: Flickable.HorizontalFlick



                                            WheelHandler {

                                                onWheel: (e) => {

                                                    const maxX = Math.max(0, m3NavFlick.contentWidth - m3NavFlick.width)

                                                    const delta = e.angleDelta.y !== 0 ? e.angleDelta.y : e.angleDelta.x

                                                    m3NavFlick.contentX = Math.max(0, Math.min(maxX, m3NavFlick.contentX - delta * 0.6))

                                                }

                                            }



                                            Row {

                                                id: m3NavRow

                                                spacing: 6

                                                Repeater {

                                                    model: [

                                                        { id: "all", label: "All" },

                                                        { id: "battery", label: "Battery" },

                                                        { id: "clock", label: "Clock & Calendar" },

                                                        { id: "music", label: "Music" },

                                                        { id: "screentime", label: "Screen Time" },

                                                        { id: "weather", label: "Weather & Moon" },

                                                        { id: "shapes", label: "Shapes (Photo)" }

                                                    ]

                                                    delegate: Rectangle {

                                                        required property var modelData

                                                        height: 32; width: m3TabLbl.implicitWidth + 22; radius: host.r(14)

                                                        readonly property bool act: host.m3SubType === modelData.id

                                                        color: act ? host.accent : host.glass(host.cBg, 0.5)

                                                        Behavior on color { ColorAnimation { duration: host.dur(140) } }

                                                        Text { id: m3TabLbl; anchors.centerIn: parent; text: modelData.label; color: act ? host.onAccent : host.cText; font.family: host.fontUi; font.pixelSize: host.fs(11); font.bold: act }

                                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: host.m3SubType = modelData.id }

                                                    }

                                                }

                                            }

                                        }



                                        Rectangle {

                                            height: 32; width: m3CntLbl.implicitWidth + 20; radius: host.r(14); color: host.glass(host.accent, 0.14)

                                            Text { id: m3CntLbl; anchors.centerIn: parent; text: "On desktop: " + host.activeWidgets.length; color: host.accent; font.family: host.fontUi; font.pixelSize: host.fs(11); font.bold: true }

                                        }

                                    }

                                }



                                Flickable {

                                    Layout.fillWidth: true; Layout.fillHeight: true; Layout.rightMargin: -12

                                    contentHeight: m3Col.implicitHeight + 12; clip: true

                                    pixelAligned: true
                                    boundsBehavior: Flickable.StopAtBounds

                                    ScrollBar.vertical: SScrollBar { ui: host }



                                    ColumnLayout {

                                        id: m3Col; width: parent.width - 28; spacing: 14



                                        // Material You 3: Battery Pack

                                        Loader {
                                            Layout.fillWidth: true
                                            active: host.m3SubType === "all" || host.m3SubType === "battery"
                                            visible: active
                                            asynchronous: host.m3SubType === "all"
                                            sourceComponent: Component {
                                        ColumnLayout {

                                            

                                            Layout.fillWidth: true; spacing: 12

                                            Text { text: "Battery"; color: host.cText; font.family: host.fontUi; font.pixelSize: host.fs(15); font.bold: true }

                                            GridLayout {

                                                Layout.fillWidth: true; columns: 2; columnSpacing: 12; rowSpacing: 12

                                                Repeater {

                                                    model: [

                                                        { v: "m3_bat_progress", lbl: "Battery Progress 2x2", sc: 0.78 },

                                                        { v: "m3_bat_ring", lbl: "Battery Ring 2x2", sc: 0.78 },

                                                        { v: "m3_bat_bar", lbl: "Battery Bar 2x2", sc: 0.78 },

                                                        { v: "m3_bat_info", lbl: "Battery Info 2x2", sc: 0.78 },

                                                        { v: "m3_dev_info", lbl: "Device Info 2x2", sc: 0.78 },

                                                        { v: "m3_bat_icons", lbl: "Battery Icons 2x2", sc: 0.78 },

                                                        { v: "m3_bat_bolt_mini", lbl: "Battery Bolt Mini 1x1", sc: 0.95 },

                                                        { v: "m3_bat_phone_mini", lbl: "Battery Phone Mini 1x1", sc: 0.95 },

                                                        { v: "m3_bat_matrix", lbl: "Battery Matrix 2x2", sc: 0.78 },

                                                        { v: "m3_bat_dots", lbl: "Battery Dots 2x2", sc: 0.78 },

                                                        { v: "m3_bat_data_2x2", lbl: "Battery Data 2x2", sc: 0.78 },

                                                        { v: "m3_bat_clock_2x2", lbl: "Battery Clock 2x2", sc: 0.78 },

                                                        { v: "m3_bat_data_2x1", lbl: "Battery Data 2x1", sc: 0.9 },

                                                        { v: "m3_bat_clock_1x2", lbl: "Battery Clock 1x2", sc: 0.78 },

                                                        { v: "m3_bat_prog_bar_2x1", lbl: "Battery Progress Bar 2x1", sc: 0.9 },

                                                        { v: "m3_bat_level_bar", lbl: "Battery Level Bar 2x1", sc: 0.9 },

                                                        { v: "m3_bat_earbuds", lbl: "Battery Audio 2x1", sc: 0.9 },

                                                        { v: "m3_bat_oval", lbl: "Battery Oval 2x1", sc: 0.9 },

                                                        { v: "m3_bat_oval_2", lbl: "Battery Oval Dual 2x1", sc: 0.9 }

                                                    ]

                                                    delegate: WCard {

                                                        required property var modelData

                                                        ui: host; label: modelData.lbl; cardHeight: 192

                                                        onClicked: host.addWidgetToDesktop("m3batpack", modelData.v)

                                                        M3BatteryPackWidget { anchors.centerIn: parent; variant: modelData.v; styleMode: host.wStyle; surfaceOpacity: host.wOpacity; previewMode: true; scale: modelData.sc }

                                                    }

                                                }

                                            }

                                            WCard {

                                                ui: host; label: "Device Info Large 4x2"; cardHeight: 196

                                                onClicked: host.addWidgetToDesktop("m3batpack", "m3_dev_info_large")

                                                M3BatteryPackWidget { anchors.centerIn: parent; variant: "m3_dev_info_large"; styleMode: host.wStyle; surfaceOpacity: host.wOpacity; previewMode: true; scale: 0.82 }

                                            }

                                        }
                                            }
                                        }



                                        // Material You 3: Calendars & Clock

                                        Loader {
                                            Layout.fillWidth: true
                                            active: host.m3SubType === "all" || host.m3SubType === "clock"
                                            visible: active
                                            asynchronous: host.m3SubType === "all"
                                            sourceComponent: Component {
                                        ColumnLayout {

                                            

                                            Layout.fillWidth: true; spacing: 12

                                            Text { text: "Calendars & Clock"; color: host.cText; font.family: host.fontUi; font.pixelSize: host.fs(15); font.bold: true }

                                            GridLayout {

                                                Layout.fillWidth: true; columns: 2; columnSpacing: 12; rowSpacing: 12

                                                Repeater {

                                                    model: [

                                                        { v: "m3_three_date", lbl: "Three Date 2x2", sc: 0.78 },

                                                        { v: "m3_date_script", lbl: "Date Script 2x2", sc: 0.78 },

                                                        { v: "m3_time_date_block", lbl: "Time Date Block 2x2", sc: 0.78 },

                                                        { v: "m3_month_grid", lbl: "Month Grid 2x2", sc: 0.78 },

                                                        { v: "m3_time_date_pills", lbl: "Time Date Pills 2x2", sc: 0.78 },

                                                        { v: "m3_time_and_date", lbl: "Time & Date 2x2", sc: 0.78 },

                                                        { v: "m3_date_greeting", lbl: "Date Greeting 2x2", sc: 0.78 },

                                                        { v: "m3_time_date_card", lbl: "Time Date Card 2x2", sc: 0.78 },

                                                        { v: "m3_time_date_badge", lbl: "Time Date Badge 2x2", sc: 0.78 },

                                                        { v: "m3_week_row", lbl: "Week Row 2x2", sc: 0.78 },

                                                        { v: "m3_day_face", lbl: "Day Face 2x2", sc: 0.78 },

                                                        { v: "m3_month_day", lbl: "Month Day 2x2", sc: 0.78 },

                                                        { v: "m3_big_day", lbl: "Big Day 2x2", sc: 0.78 },

                                                        { v: "m3_date_time_big", lbl: "Date Time Big 2x2", sc: 0.78 }

                                                    ]

                                                    delegate: WCard {

                                                        required property var modelData

                                                        ui: host; label: modelData.lbl; cardHeight: 192

                                                        onClicked: host.addWidgetToDesktop("m3calpack", modelData.v)

                                                        M3CalendarPackWidget { anchors.centerIn: parent; variant: modelData.v; styleMode: host.wStyle; surfaceOpacity: host.wOpacity; previewMode: true; scale: modelData.sc }

                                                    }

                                                }

                                            }

                                        }
                                            }
                                        }



                                        // Material You 3: Music

                                        Loader {
                                            Layout.fillWidth: true
                                            active: host.m3SubType === "all" || host.m3SubType === "music"
                                            visible: active
                                            asynchronous: host.m3SubType === "all"
                                            sourceComponent: Component {
                                        ColumnLayout {

                                            

                                            Layout.fillWidth: true; spacing: 12

                                            Text { text: "Music"; color: host.cText; font.family: host.fontUi; font.pixelSize: host.fs(15); font.bold: true }

                                            GridLayout {

                                                Layout.fillWidth: true; columns: 2; columnSpacing: 12; rowSpacing: 12

                                                Repeater {

                                                    model: [

                                                        { v: "m3_music_compact", lbl: "Music Compact 2x2", sc: 0.78 },

                                                        { v: "m3_music_mascot", lbl: "Music Mascot 2x2", sc: 0.78 },

                                                        { v: "m3_music_simple", lbl: "Music Simple 2x2", sc: 0.78 },

                                                        { v: "m3_music_art", lbl: "Music Art 2x2", sc: 0.78 },

                                                        { v: "m3_music_player", lbl: "Music Player 2x2", sc: 0.78 },

                                                        { v: "m3_music_lyrics", lbl: "Lyrics 2x2", sc: 0.78 },

                                                        { v: "m3_music_oval", lbl: "Music Oval 2x1", sc: 0.9 }

                                                    ]

                                                    delegate: WCard {

                                                        required property var modelData

                                                        ui: host; label: modelData.lbl; cardHeight: 192

                                                        onClicked: host.addWidgetToDesktop("m3musicpack", modelData.v)

                                                        M3MusicPackWidget { anchors.centerIn: parent; variant: modelData.v; styleMode: host.wStyle; surfaceOpacity: host.wOpacity; previewMode: true; scale: modelData.sc }

                                                    }

                                                }

                                            }

                                            Repeater {

                                                model: [

                                                    { v: "m3_music_large", lbl: "Music Large 4x2" },

                                                    { v: "m3_music_bar", lbl: "Music Bar 4x2" },

                                                    { v: "m3_music_lyrics_2", lbl: "Lyrics 2 (4x2)" }

                                                ]

                                                delegate: WCard {

                                                    required property var modelData

                                                    ui: host; label: modelData.lbl; cardHeight: 196

                                                    onClicked: host.addWidgetToDesktop("m3musicpack", modelData.v)

                                                    M3MusicPackWidget { anchors.centerIn: parent; variant: modelData.v; styleMode: host.wStyle; surfaceOpacity: host.wOpacity; previewMode: true; scale: 0.82 }

                                                }

                                            }

                                        }
                                            }
                                        }



                                        // Material You 3: Screen Time

                                        Loader {
                                            Layout.fillWidth: true
                                            active: host.m3SubType === "all" || host.m3SubType === "screentime"
                                            visible: active
                                            asynchronous: host.m3SubType === "all"
                                            sourceComponent: Component {
                                        ColumnLayout {

                                            

                                            Layout.fillWidth: true; spacing: 12

                                            Text { text: "Screen Time"; color: host.cText; font.family: host.fontUi; font.pixelSize: host.fs(15); font.bold: true }

                                            GridLayout {

                                                Layout.fillWidth: true; columns: 2; columnSpacing: 12; rowSpacing: 12

                                                Repeater {

                                                    model: [

                                                        { v: "m3_st_bar", lbl: "Screen Time Bar 2x2", sc: 0.78 },

                                                        { v: "m3_st_ring", lbl: "Screen Time Ring 2x2", sc: 0.78 },

                                                        { v: "m3_st_mini", lbl: "Screen Time Mini 1x1", sc: 0.95 },

                                                        { v: "m3_st_face", lbl: "Screen Time Face 2x2", sc: 0.78 }

                                                    ]

                                                    delegate: WCard {

                                                        required property var modelData

                                                        ui: host; label: modelData.lbl; cardHeight: 192

                                                        onClicked: host.addWidgetToDesktop("m3stpack", modelData.v)

                                                        M3ScreenTimePackWidget { anchors.centerIn: parent; variant: modelData.v; styleMode: host.wStyle; surfaceOpacity: host.wOpacity; previewMode: true; scale: modelData.sc }

                                                    }

                                                }

                                            }

                                        }
                                            }
                                        }



                                        // Material You 3: Weather & NASA Moon

                                        Loader {
                                            Layout.fillWidth: true
                                            active: host.m3SubType === "all" || host.m3SubType === "weather"
                                            visible: active
                                            asynchronous: host.m3SubType === "all"
                                            sourceComponent: Component {
                                        ColumnLayout {

                                            

                                            Layout.fillWidth: true; spacing: 12

                                            Text { text: "Weather & NASA Moon"; color: host.cText; font.family: host.fontUi; font.pixelSize: host.fs(15); font.bold: true }

                                            GridLayout {

                                                Layout.fillWidth: true; columns: 2; columnSpacing: 12; rowSpacing: 12

                                                Repeater {

                                                    model: [

                                                        { v: "m3_w_detailed", lbl: "Weather Detailed 2x2", sc: 0.78 },

                                                        { v: "m3_w_simple", lbl: "Weather Simple 2x2", sc: 0.78 },

                                                        { v: "m3_w_flower", lbl: "Weather Flower 2x2", sc: 0.78 },

                                                        { v: "m3_w_today", lbl: "Weather Today 2x2", sc: 0.78 },

                                                        { v: "m3_w_visibility", lbl: "Visibility 2x2", sc: 0.78 },

                                                        { v: "m3_w_pressure", lbl: "Pressure 2x2", sc: 0.78 },

                                                        { v: "m3_w_wind", lbl: "Wind Speed 2x2", sc: 0.78 },

                                                        { v: "m3_w_sun", lbl: "Sunset/SunRise 2x2", sc: 0.78 },

                                                        { v: "m3_w_humidity", lbl: "Humidity 2x2", sc: 0.78 },

                                                        { v: "m3_w_shape", lbl: "Weather Shape 2x2", sc: 0.78 },

                                                        { v: "m3_w_3day", lbl: "Weather 3-Day 2x2", sc: 0.78 },

                                                        { v: "m3_w_condition", lbl: "Weather Condition 2x2", sc: 0.78 },

                                                        { v: "m3_w_circle", lbl: "Weather Circle 2x2", sc: 0.78 },

                                                        { v: "m3_w_aqi", lbl: "Air Quality 2x2", sc: 0.78 },

                                                        { v: "m3_w_uv", lbl: "UV Index 2x2", sc: 0.78 },

                                                        { v: "m3_w_moonphase", lbl: "Moonphase (NASA) 2x2", sc: 0.78 },

                                                        { v: "m3_w_moon_icon", lbl: "Moon Phase (NASA) 2x2", sc: 0.78 },

                                                        { v: "m3_w_oval", lbl: "Weather Oval 2x1", sc: 0.9 },

                                                        { v: "m3_w_moonrise", lbl: "Moonrise 2x1", sc: 0.9 },

                                                        { v: "m3_w_moonset", lbl: "Moonset 2x1", sc: 0.9 }

                                                    ]

                                                    delegate: WCard {

                                                        required property var modelData

                                                        ui: host; label: modelData.lbl; cardHeight: 192

                                                        onClicked: host.addWidgetToDesktop("m3weatherpack", modelData.v)

                                                        M3WeatherPackWidget { anchors.centerIn: parent; variant: modelData.v; styleMode: host.wStyle; surfaceOpacity: host.wOpacity; previewMode: true; scale: modelData.sc }

                                                    }

                                                }

                                            }

                                            Repeater {

                                                model: [

                                                    { v: "m3_w_details_4x2", lbl: "Weather Details 4x2" },

                                                    { v: "m3_w_pill_4x2", lbl: "Weather Pill 4x2" }

                                                ]

                                                delegate: WCard {

                                                    required property var modelData

                                                    ui: host; label: modelData.lbl; cardHeight: 196

                                                    onClicked: host.addWidgetToDesktop("m3weatherpack", modelData.v)

                                                    M3WeatherPackWidget { anchors.centerIn: parent; variant: modelData.v; styleMode: host.wStyle; surfaceOpacity: host.wOpacity; previewMode: true; scale: 0.82 }

                                                }

                                            }

                                        }
                                            }
                                        }



                                        // Material You 3: Shapes

                                        Loader {
                                            Layout.fillWidth: true
                                            active: host.m3SubType === "all" || host.m3SubType === "shapes"
                                            visible: active
                                            asynchronous: host.m3SubType === "all"
                                            sourceComponent: Component {
                                        ColumnLayout {

                                            

                                            Layout.fillWidth: true; spacing: 12

                                            Text { text: "Shapes"; color: host.cText; font.family: host.fontUi; font.pixelSize: host.fs(15); font.bold: true }

                                            GridLayout {

                                                Layout.fillWidth: true; columns: 2; columnSpacing: 12; rowSpacing: 12

                                                Repeater {

                                                    model: [

                                                        { v: "m3_shape_hexagon", lbl: "Hexagon 2x2" },

                                                        { v: "m3_shape_puff", lbl: "Puff 2x2" },

                                                        { v: "m3_shape_flower", lbl: "Flower 2x2" },

                                                        { v: "m3_shape_wavy_circle", lbl: "Wavy Circle 2x2" },

                                                        { v: "m3_shape_quatrefoil", lbl: "Quatrefoil 2x2" },

                                                        { v: "m3_shape_leaf", lbl: "Leaf 2x2" },

                                                        { v: "m3_shape_polygon", lbl: "Polygon 2x2" },

                                                        { v: "m3_shape_heart", lbl: "Heart 2x2" },

                                                        { v: "m3_shape_hourglass", lbl: "Hourglass 2x2" },

                                                        { v: "m3_shape_wave", lbl: "Wave 2x2" },

                                                        { v: "m3_shape_daisy", lbl: "Daisy 2x2" },

                                                        { v: "m3_shape_clover", lbl: "Clover 2x2" },

                                                        { v: "m3_shape_squircle", lbl: "Squircle 2x2" },

                                                        { v: "m3_shape_blossom", lbl: "Blossom 2x2" },

                                                        { v: "m3_shape_cloud", lbl: "Cloud 2x2" },

                                                        { v: "m3_shape_four_petal", lbl: "Four Petal 2x2" },

                                                        { v: "m3_shape_star", lbl: "Star 2x2" },

                                                        { v: "m3_shape_pentagon", lbl: "Pentagon 2x2" },

                                                        { v: "m3_shape_pinched_square", lbl: "Pinched Square 2x2" },

                                                        { v: "m3_shape_gear", lbl: "Gear 2x2" },

                                                        { v: "m3_shape_four_star", lbl: "Four Star 2x2" },

                                                        { v: "m3_shape_soft_square", lbl: "Soft Square 2x2" },

                                                        { v: "m3_shape_circle", lbl: "Circle 2x2" },

                                                        { v: "m3_shape_rounded_square", lbl: "Rounded Square 2x2" },

                                                        { v: "m3_shape_cushion", lbl: "Cushion 2x2" },

                                                        { v: "m3_shape_blob", lbl: "Blob 2x2" },

                                                        { v: "m3_shape_diamond", lbl: "Diamond 2x2" },

                                                        { v: "m3_shape_slanted_rect", lbl: "Slanted Rectangle 2x2" }

                                                    ]

                                                    delegate: WCard {

                                                        required property var modelData

                                                        ui: host; label: modelData.lbl; cardHeight: 192

                                                        onClicked: host.addWidgetToDesktop("m3shapespack", modelData.v)

                                                        M3ShapesPackWidget { anchors.centerIn: parent; variant: modelData.v; styleMode: host.wStyle; surfaceOpacity: host.wOpacity; previewMode: true; scale: 0.78 }

                                                    }

                                                }

                                            }

                                        }
                                            }
                                        }

                                    }

                                }



                                WDock { ui: host }

                            }
                                }
                            }

                        }
