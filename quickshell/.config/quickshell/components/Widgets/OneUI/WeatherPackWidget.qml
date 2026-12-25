pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import QtQuick.Effects
import Quickshell.Io
import "../../../theme"

Item {
    id: root
    property string variant: "w_location"
    property string styleMode: "auto"
    property real surfaceOpacity: 1.0
    property bool previewMode: false

    readonly property bool is1x1: variant === "w_moon_1x1"
    readonly property bool is2x1: variant === "w_oval" || variant === "w_sunrise" || variant === "w_sunset" || variant === "w_moonrise" || variant === "w_moonset"
    readonly property bool is4x2: variant === "w_long" || variant === "w_large" || variant === "w_large_detail" || variant === "w_moon_dual"
    readonly property bool needsAstro: variant === "w_sun_dual" || variant === "w_moon_dual" || variant === "w_sunrise" || variant === "w_sunset" || variant === "w_moon_2x2" || variant === "w_moon_1x1" || variant === "w_moonrise" || variant === "w_moonset"
    readonly property bool needsClock: variant === "w_location" || variant === "w_long" || variant === "w_large"

    implicitWidth: is1x1 ? 86 : (is4x2 ? 372 : 180)
    implicitHeight: (is1x1 || is2x1) ? 86 : 180
    width: implicitWidth
    height: implicitHeight

    function isBright(c) { return (0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b) > 0.56 }
    readonly property color sysCard: Qt.rgba(Theme.uiCard.r, Theme.uiCard.g, Theme.uiCard.b, 1.0)
    readonly property color sysText: Qt.rgba(Theme.uiText.r, Theme.uiText.g, Theme.uiText.b, 1.0)
    readonly property color _sysAccRaw: Qt.rgba(Theme.uiAccent.r, Theme.uiAccent.g, Theme.uiAccent.b, 1.0)
    readonly property bool useDark: styleMode === "dark" || (styleMode === "auto" && !isBright(sysCard))
    readonly property color sysAcc: (!useDark && _sysAccRaw.hslLightness > 0.48)
        ? Qt.hsla(_sysAccRaw.hslHue, Math.min(1, _sysAccRaw.hslSaturation * 1.08), 0.40, 1.0)
        : _sysAccRaw
    readonly property color _bgCardRaw: styleMode === "auto" ? sysCard : (useDark ? "#1c1f26" : "#f7f8fa")
    readonly property color bgCard: root.surfaceOpacity <= 0.01 ? "transparent" : Qt.rgba(_bgCardRaw.r, _bgCardRaw.g, _bgCardRaw.b, root.surfaceOpacity)
    readonly property color fgPrimary: styleMode === "auto" ? sysText : (useDark ? "#f4f6fa" : "#15171c")
    readonly property color fgMuted: Qt.rgba(fgPrimary.r, fgPrimary.g, fgPrimary.b, 0.58)
    readonly property color barTrack: styleMode === "auto" ? Qt.rgba(fgPrimary.r, fgPrimary.g, fgPrimary.b, 0.12) : (useDark ? "#2d323e" : "#e2e5ea")
    readonly property color _blueTopRaw: styleMode === "auto" ? Qt.darker(sysAcc, 2.2) : "#0f275c"
    readonly property color blueTop: root.surfaceOpacity <= 0.01 ? "transparent" : Qt.rgba(_blueTopRaw.r, _blueTopRaw.g, _blueTopRaw.b, root.surfaceOpacity)
    readonly property color _blueBotRaw: styleMode === "auto" ? Qt.darker(sysAcc, 1.35) : "#1c4899"
    readonly property color blueBot: root.surfaceOpacity <= 0.01 ? "transparent" : Qt.rgba(_blueBotRaw.r, _blueBotRaw.g, _blueBotRaw.b, root.surfaceOpacity)
    readonly property color humAcc: styleMode === "auto" ? sysAcc : "#10b981"

    readonly property string helperPath: Quickshell.env("HOME") + "/.config/quickshell/scripts/widgets_helper"

    property int temp: 24
    property int feelsLike: 26
    property string cond: "Clear"
    property string city: "Tashkent"
    property int aqi: 58
    property int uv: 2
    property int humidity: 25
    property int dewPoint: 2
    property string visibilityKm: "4.00 km"
    property int windSpeed: 2
    property int windDir: 0
    property string sunrise: "6:30"
    property string sunset: "7:00"
    property string moonUrl: "file://" + Quickshell.env("HOME") + "/.cache/quickshell/astro/moon.jpg"
    property string sunUrl: "file://" + Quickshell.env("HOME") + "/.cache/quickshell/astro/sun.jpg"
    property string moonrise12: "7:20 AM"
    property string moonset12: "7:20 PM"
    property string moonrise24: "7:20"
    property string moonset24: "19:20"
    property string moonPhaseName: "Full Moon"
    property real moonAge: 14.7
    property string timeStr: Qt.formatTime(new Date(), "hh:mm")
    property string dateStr: Qt.formatDate(new Date(), "ddd, d MMMM")
    property var forecastDays: [
        { day: "Mon", hi: 25, lo: 12, code: 0 },
        { day: "Tue", hi: 24, lo: 10, code: 2 },
        { day: "Wed", hi: 23, lo: 12, code: 0 },
        { day: "Thu", hi: 22, lo: 14, code: 61 }
    ]

    Timer {
        interval: 15000
        running: !root.previewMode && root.needsClock
        repeat: true
        onTriggered: {
            var d = new Date()
            root.timeStr = Qt.formatTime(d, "hh:mm")
            root.dateStr = Qt.formatDate(d, "ddd, d MMMM")
        }
    }

    Process {
        id: weatherProc
        command: [root.helperPath, "--weather"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var o = JSON.parse((this.text || "").trim())
                    if (o.temp !== undefined) {
                        root.city = o.city || root.city
                        root.temp = o.temp
                        root.feelsLike = o.feels !== undefined ? o.feels : o.temp
                        root.cond = o.cond || root.cond
                        root.humidity = o.hum !== undefined ? o.hum : root.humidity
                        root.dewPoint = o.dew !== undefined ? o.dew : root.dewPoint
                        root.visibilityKm = o.vis || root.visibilityKm
                        root.windSpeed = o.wind !== undefined ? o.wind : root.windSpeed
                        root.windDir = o.wdir !== undefined ? o.wdir : root.windDir
                        root.uv = o.uv !== undefined ? o.uv : root.uv
                        root.aqi = o.aqi !== undefined ? o.aqi : root.aqi
                        root.sunrise = o.sr || root.sunrise
                        root.sunset = o.ss || root.sunset
                        if (o.fc && o.fc.length > 0) root.forecastDays = o.fc
                    }
                } catch (e) {}
            }
        }
    }

    Process {
        id: moonProc
        command: ["python3", Quickshell.env("HOME") + "/.config/quickshell/scripts/astro_fetch.py"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var o = JSON.parse((this.text || "").trim())
                    if (o.moonImg) root.moonUrl = o.moonImg
                    if (o.sunImg) root.sunUrl = o.sunImg
                    if (o.phaseName) root.moonPhaseName = o.phaseName
                    if (o.ageDays !== undefined) root.moonAge = o.ageDays
                    if (o.moonrise12) root.moonrise12 = o.moonrise12
                    if (o.moonset12) root.moonset12 = o.moonset12
                    if (o.moonrise24) root.moonrise24 = o.moonrise24
                    if (o.moonset24) root.moonset24 = o.moonset24
                } catch (e) {}
            }
        }
    }

    Timer {
        interval: 900000
        running: !root.previewMode
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!weatherProc.running) weatherProc.running = true
            if (root.needsAstro && !moonProc.running) moonProc.running = true
        }
    }

    component CrescentIcon: Canvas {
        property real iconSize: 38
        property color moonColor: "#bfdbfe"
        width: iconSize; height: iconSize
        renderStrategy: Canvas.Cooperative
        layer.enabled: true
        onPaint: {
            var ctx = getContext("2d"); ctx.clearRect(0, 0, width, height)
            var r = width * 0.42, cx = width * 0.5, cy = height * 0.5
            ctx.fillStyle = moonColor
            ctx.beginPath(); ctx.arc(cx, cy, r, 0, Math.PI * 2); ctx.fill()
            ctx.globalCompositeOperation = "destination-out"
            ctx.beginPath(); ctx.arc(cx + r * 0.45, cy - r * 0.25, r * 0.85, 0, Math.PI * 2); ctx.fill()
            ctx.globalCompositeOperation = "source-over"
        }
    }

    component FullMoonCanvas: Item {
        id: fmc
        property real moonSize: 112
        width: moonSize; height: moonSize
        readonly property bool ready: moonImg.status === Image.Ready
        Canvas {
            anchors.fill: parent
            visible: !fmc.ready
            renderStrategy: Canvas.Cooperative
            layer.enabled: true
            property real age: root.moonAge
            onAgeChanged: requestPaint()
            onPaint: {
                var ctx = getContext("2d"); ctx.clearRect(0, 0, width, height)
                var cx = width * 0.5, cy = height * 0.5, r = width * 0.46
                var g = ctx.createRadialGradient(cx - r * 0.25, cy - r * 0.25, r * 0.1, cx, cy, r)
                g.addColorStop(0, "#f1f5f9"); g.addColorStop(0.65, "#cbd5e1"); g.addColorStop(1, "#94a3b8")
                ctx.fillStyle = g
                ctx.beginPath(); ctx.arc(cx, cy, r, 0, Math.PI * 2); ctx.fill()
                var craters = [[0.35, 0.38, 0.12], [0.62, 0.32, 0.08], [0.55, 0.62, 0.14], [0.32, 0.68, 0.07], [0.70, 0.52, 0.09], [0.48, 0.45, 0.06]]
                ctx.fillStyle = "rgba(100,116,139,0.22)"
                for (var i = 0; i < craters.length; i++) {
                    ctx.beginPath()
                    ctx.arc(craters[i][0] * width, craters[i][1] * height, craters[i][2] * width, 0, Math.PI * 2)
                    ctx.fill()
                }
            }
        }
        Image {
            id: moonImg
            anchors.fill: parent
            source: root.moonUrl
            fillMode: Image.PreserveAspectCrop
            sourceSize: Qt.size(Math.max(96, Math.round(fmc.moonSize * 2)), Math.max(96, Math.round(fmc.moonSize * 2)))
            cache: true
            asynchronous: true
            visible: false
            layer.enabled: fmc.ready
            layer.smooth: true
        }
        Rectangle {
            id: moonMask
            anchors.fill: parent
            radius: width / 2
            visible: false
            layer.enabled: fmc.ready
        }
        Rectangle {
            anchors.fill: parent; radius: width / 2
            color: "#0d111a"; border.width: 1; border.color: Qt.rgba(0.82, 0.88, 1.0, 0.22)
            visible: fmc.ready
        }
        MultiEffect {
            anchors.fill: parent
            source: moonImg.layer.enabled ? moonImg : null
            brightness: 0.24
            contrast: 0.12
            maskEnabled: moonMask.layer.enabled
            maskSource: moonMask.layer.enabled ? moonMask : null
            visible: fmc.ready
        }
    }

    component NasaSunCanvas: Item {
        id: nsc
        property real sunSize: 34
        property color fallbackColor: "#eab308"
        width: sunSize; height: sunSize
        readonly property bool ready: sunImg.status === Image.Ready
        Rectangle {
            anchors.centerIn: parent
            width: parent.width * 1.12; height: parent.height * 1.12
            radius: width / 2
            color: "transparent"
            border.width: 2
            border.color: Qt.rgba(1.0, 0.58, 0.12, 0.38)
            visible: nsc.ready
        }
        Rectangle {
            anchors.fill: parent; radius: width / 2
            color: nsc.fallbackColor
            visible: !nsc.ready
        }
        Image {
            id: sunImg; anchors.fill: parent
            source: root.sunUrl
            fillMode: Image.PreserveAspectCrop
            sourceSize: Qt.size(Math.max(64, Math.round(nsc.sunSize * 2)), Math.max(64, Math.round(nsc.sunSize * 2)))
            cache: true
            asynchronous: true
            visible: false
            layer.enabled: nsc.ready
            layer.smooth: true
        }
        Rectangle {
            id: sunMask; anchors.fill: parent; radius: width / 2; visible: false; layer.enabled: nsc.ready
        }
        MultiEffect {
            anchors.fill: parent
            source: sunImg.layer.enabled ? sunImg : null
            maskEnabled: sunMask.layer.enabled
            maskSource: sunMask.layer.enabled ? sunMask : null
            visible: nsc.ready
        }
    }

    Loader {
        anchors.fill: parent
        sourceComponent: {
            switch (root.variant) {
            case "w_location": return compLocation
            case "w_forecast": return compForecast
            case "w_aqi":
            case "w_uv": return compAqiUv
            case "w_humidity":
            case "w_visibility": return compHumVis
            case "w_long": return compLong
            case "w_large": return compLarge
            case "w_oval": return compOval
            case "w_large_detail": return compLargeDetail
            case "w_wind": return compWind
            case "w_sun_dual": return compSunDual
            case "w_moon_dual": return compMoonDual
            case "w_sunrise":
            case "w_sunset": return compSunSingle
            case "w_moon_2x2":
            case "w_moon_1x1": return compMoonOnly
            case "w_moonrise":
            case "w_moonset": return compMoonSingle
            default: return compLocation
            }
        }
    }

    // 1. WEATHER LOCATION (2x2)
    Component {
        id: compLocation
        Rectangle {
            radius: 26
            gradient: Gradient { GradientStop { position: 0.0; color: root.blueTop } GradientStop { position: 1.0; color: root.blueBot } }
            Text { x: 16; y: 14; textFormat: Text.PlainText; text: root.temp + "°"; color: "#ffffff"; font.pixelSize: 28; font.weight: Font.Bold }
            Text { x: 16; y: 46; textFormat: Text.PlainText; text: root.cond; color: Qt.rgba(1, 1, 1, 0.75); font.pixelSize: 11 }
            CrescentIcon { anchors.top: parent.top; anchors.right: parent.right; anchors.margins: 14; iconSize: 42 }
            Text { anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.rightMargin: 16; anchors.bottomMargin: 40; textFormat: Text.PlainText; text: root.dateStr; color: Qt.rgba(1, 1, 1, 0.75); font.pixelSize: 10 }
            Text { anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.rightMargin: 16; anchors.bottomMargin: 14; textFormat: Text.PlainText; text: root.timeStr; color: "#ffffff"; font.pixelSize: 22; font.weight: Font.Bold }
        }
    }

    // 2. WEATHER FORECAST (2x2)
    Component {
        id: compForecast
        Rectangle {
            radius: 26
            gradient: Gradient { GradientStop { position: 0.0; color: root.blueTop } GradientStop { position: 1.0; color: root.blueBot } }
            CrescentIcon { anchors.top: parent.top; anchors.right: parent.right; anchors.margins: 14; iconSize: 46 }
            Text { x: 16; y: 88; textFormat: Text.PlainText; text: root.temp + "°"; color: "#ffffff"; font.pixelSize: 26; font.weight: Font.Bold }
            Text { x: 16; y: 120; textFormat: Text.PlainText; text: root.cond + ", Feels like " + root.feelsLike + "°"; color: Qt.rgba(1, 1, 1, 0.8); font.pixelSize: 10 }
            Text { x: 16; y: 144; textFormat: Text.PlainText; text: root.city; color: Qt.rgba(1, 1, 1, 0.68); font.pixelSize: 11; font.weight: Font.Medium }
        }
    }

    // 3. AIR QUALITY & 4. UV INDEX (2x2)
    Component {
        id: compAqiUv
        Rectangle {
            id: aqiCard
            radius: 26; color: root.bgCard
            border.color: Qt.rgba(root.fgPrimary.r, root.fgPrimary.g, root.fgPrimary.b, 0.08); border.width: 1
            readonly property bool isAqi: root.variant === "w_aqi"
            readonly property real pct: isAqi ? Math.min(1.0, root.aqi / 300.0) : Math.min(1.0, root.uv / 11.0)
            Text { x: 16; y: 16; textFormat: Text.PlainText; text: aqiCard.isAqi ? "Air Quality" : "UV index"; color: root.fgPrimary; font.pixelSize: 17; font.weight: Font.Bold }
            Text { x: 16; y: 82; textFormat: Text.PlainText; text: aqiCard.isAqi ? ("" + root.aqi) : (root.uv < 10 ? "0" + root.uv : "" + root.uv); color: root.fgPrimary; font.pixelSize: 18; font.weight: Font.Bold }
            Text { x: 16; y: 106; textFormat: Text.PlainText; text: aqiCard.isAqi ? (root.aqi < 50 ? "Good" : (root.aqi < 100 ? "Moderate" : "High")) : (root.uv < 3 ? "Low Level" : (root.uv < 6 ? "Moderate" : "High")); color: root.fgMuted; font.pixelSize: 11 }
            Rectangle {
                x: 16; y: 132; width: 148; height: 26; radius: 13
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: "#22c55e" }
                    GradientStop { position: 0.35; color: "#eab308" }
                    GradientStop { position: 0.7; color: "#ef4444" }
                    GradientStop { position: 1.0; color: "#db2777" }
                }
                Rectangle {
                    y: 3; x: Math.max(3, Math.min(parent.width - 23, aqiCard.pct * (parent.width - 26)))
                    width: 20; height: 20; radius: 10; color: "transparent"; border.color: "#ffffff"; border.width: 3
                }
            }
        }
    }

    // 5. HUMIDITY & 6. VISIBILITY (2x2)
    Component {
        id: compHumVis
        Rectangle {
            id: hvCard
            radius: 26; color: root.bgCard
            border.color: Qt.rgba(root.fgPrimary.r, root.fgPrimary.g, root.fgPrimary.b, 0.08); border.width: 1
            readonly property bool isHum: root.variant === "w_humidity"
            Text { x: 16; y: 16; textFormat: Text.PlainText; text: hvCard.isHum ? "Humidity" : "Visibility"; color: root.humAcc; font.pixelSize: 17; font.weight: Font.Bold }
            Text { x: 16; y: hvCard.isHum ? 82 : 114; textFormat: Text.PlainText; text: hvCard.isHum ? (root.humidity + "%") : root.visibilityKm; color: root.fgPrimary; font.pixelSize: 18; font.weight: Font.Bold }
            Text { x: 16; y: hvCard.isHum ? 106 : 138; textFormat: Text.PlainText; text: hvCard.isHum ? (root.dewPoint + "° Dew Point") : "Moderate right now"; color: root.fgMuted; font.pixelSize: 11 }
            Rectangle {
                visible: hvCard.isHum; x: 16; y: 132; width: 148; height: 26; radius: 13; color: root.barTrack
                Rectangle { width: Math.max(26, parent.width * (root.humidity / 100.0)); height: 26; radius: 13; color: root.humAcc }
            }
        }
    }

    // 7. WEATHER LONG (4x2)
    Component {
        id: compLong
        Item {
            Rectangle {
                anchors.centerIn: parent; width: 356; height: 88; radius: 44
                gradient: Gradient { GradientStop { position: 0.0; color: root.blueTop } GradientStop { position: 1.0; color: root.blueBot } }
                CrescentIcon { x: 24; anchors.verticalCenter: parent.verticalCenter; iconSize: 38 }
                Column {
                    x: 74; anchors.verticalCenter: parent.verticalCenter; spacing: 2
                    Text { textFormat: Text.PlainText; text: root.temp + "°"; color: "#ffffff"; font.pixelSize: 22; font.weight: Font.Bold }
                    Text { textFormat: Text.PlainText; text: root.cond + " / " + root.city; color: Qt.rgba(1, 1, 1, 0.75); font.pixelSize: 12 }
                }
                Text { anchors.right: parent.right; anchors.rightMargin: 28; anchors.verticalCenter: parent.verticalCenter; textFormat: Text.PlainText; text: root.timeStr; color: "#ffffff"; font.pixelSize: 22; font.weight: Font.Bold }
            }
        }
    }

    // 8. WEATHER LARGE (4x2)
    Component {
        id: compLarge
        Rectangle {
            radius: 26
            gradient: Gradient { GradientStop { position: 0.0; color: root.blueTop } GradientStop { position: 1.0; color: root.blueBot } }
            Text { x: 20; y: 16; textFormat: Text.PlainText; text: root.temp + "°"; color: "#ffffff"; font.pixelSize: 28; font.weight: Font.Bold }
            Text { x: 20; y: 50; textFormat: Text.PlainText; text: root.city; color: Qt.rgba(1, 1, 1, 0.72); font.pixelSize: 12 }
            CrescentIcon { anchors.top: parent.top; anchors.right: parent.right; anchors.margins: 20; iconSize: 48 }
            Text { x: 20; anchors.bottom: parent.bottom; anchors.bottomMargin: 18; textFormat: Text.PlainText; text: root.cond + ", Feels like " + root.feelsLike + "°"; color: Qt.rgba(1, 1, 1, 0.82); font.pixelSize: 12 }
            Text { anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.rightMargin: 20; anchors.bottomMargin: 44; textFormat: Text.PlainText; text: root.dateStr; color: Qt.rgba(1, 1, 1, 0.75); font.pixelSize: 11 }
            Text { anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.rightMargin: 20; anchors.bottomMargin: 16; textFormat: Text.PlainText; text: root.timeStr; color: "#ffffff"; font.pixelSize: 24; font.weight: Font.Bold }
        }
    }

    // 9. WEATHER OVAL (2x1)
    Component {
        id: compOval
        Rectangle {
            radius: 43
            gradient: Gradient { GradientStop { position: 0.0; color: root.blueTop } GradientStop { position: 1.0; color: root.blueBot } }
            CrescentIcon { x: 22; anchors.verticalCenter: parent.verticalCenter; iconSize: 38 }
            Column {
                x: 72; anchors.verticalCenter: parent.verticalCenter; spacing: 1
                Text { textFormat: Text.PlainText; text: root.temp + "°"; color: "#ffffff"; font.pixelSize: 22; font.weight: Font.Bold }
                Text { textFormat: Text.PlainText; text: root.city; color: Qt.rgba(1, 1, 1, 0.75); font.pixelSize: 12 }
            }
        }
    }

    // 10. WEATHER LARGE DETAIL (4x2)
    Component {
        id: compLargeDetail
        Rectangle {
            radius: 26
            gradient: Gradient { GradientStop { position: 0.0; color: root.blueTop } GradientStop { position: 1.0; color: root.blueBot } }
            CrescentIcon { x: 100; y: 18; iconSize: 48 }
            Text { x: 18; y: 84; textFormat: Text.PlainText; text: root.temp + "°"; color: "#ffffff"; font.pixelSize: 28; font.weight: Font.Bold }
            Text { x: 18; y: 118; textFormat: Text.PlainText; text: root.cond + ", Feels like " + root.feelsLike + "°"; color: Qt.rgba(1, 1, 1, 0.82); font.pixelSize: 11 }
            Text { x: 18; y: 146; textFormat: Text.PlainText; text: root.city; color: Qt.rgba(1, 1, 1, 0.7); font.pixelSize: 11 }
            Column {
                x: 186; y: 18; width: 166; spacing: 11
                Repeater {
                    model: root.forecastDays
                    delegate: Item {
                        required property var modelData
                        required property int index
                        width: 166; height: 28
                        Text { anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter; textFormat: Text.PlainText; text: parent.modelData.day; color: Qt.rgba(1, 1, 1, 0.85); font.pixelSize: 12 }
                        Rectangle {
                            anchors.centerIn: parent; width: 14; height: 14; radius: 7
                            color: parent.modelData.code > 50 ? "#60a5fa" : (parent.modelData.code > 1 ? "#e2e8f0" : "#fbbf24")
                        }
                        Text { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; textFormat: Text.PlainText; text: parent.modelData.hi + "°  " + parent.modelData.lo + "°"; color: "#ffffff"; font.pixelSize: 12; font.weight: Font.Medium }
                        Rectangle { visible: parent.index < 3; anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Qt.rgba(1, 1, 1, 0.12) }
                    }
                }
            }
        }
    }

    // 11. WIND SPEED (2x2)
    Component {
        id: compWind
        Rectangle {
            radius: 26; color: root.bgCard
            border.color: Qt.rgba(root.fgPrimary.r, root.fgPrimary.g, root.fgPrimary.b, 0.08); border.width: 1
            Text { x: 16; y: 14; textFormat: Text.PlainText; text: "Wind"; color: root.fgPrimary; font.pixelSize: 17; font.weight: Font.Bold }
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter; y: 46; width: 118; height: 118; radius: 59; color: root.barTrack
                Text { anchors.top: parent.top; anchors.topMargin: 6; anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: "N"; color: "#ef4444"; font.pixelSize: 11; font.bold: true }
                Text { anchors.bottom: parent.bottom; anchors.bottomMargin: 6; anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: "S"; color: root.fgPrimary; font.pixelSize: 10; font.bold: true }
                Text { anchors.left: parent.left; anchors.leftMargin: 8; anchors.verticalCenter: parent.verticalCenter; textFormat: Text.PlainText; text: "W"; color: root.fgPrimary; font.pixelSize: 10; font.bold: true }
                Text { anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter; textFormat: Text.PlainText; text: "E"; color: root.fgPrimary; font.pixelSize: 10; font.bold: true }
                Column {
                    anchors.centerIn: parent; spacing: 0
                    Text { anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: String(root.windSpeed); color: root.fgPrimary; font.pixelSize: 18; font.weight: Font.Bold }
                    Text { anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: "km/h"; color: root.fgMuted; font.pixelSize: 10 }
                }
            }
        }
    }

    // 12. SUNSET / SUNRISE DUAL (2x2)
    Component {
        id: compSunDual
        Rectangle {
            radius: 26; color: root.bgCard
            border.color: Qt.rgba(root.fgPrimary.r, root.fgPrimary.g, root.fgPrimary.b, 0.08); border.width: 1
            Rectangle { x: 89.5; y: 20; width: 1; height: 140; color: Qt.rgba(root.fgPrimary.r, root.fgPrimary.g, root.fgPrimary.b, 0.12) }
            Column {
                x: 0; y: 24; width: 89; spacing: 18
                Text { anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: root.sunrise; color: root.fgPrimary; font.pixelSize: 15; font.weight: Font.Bold }
                NasaSunCanvas { anchors.horizontalCenter: parent.horizontalCenter; sunSize: 36; fallbackColor: "#eab308" }
                Text { anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: "Sunrise"; color: root.fgMuted; font.pixelSize: 11 }
            }
            Column {
                x: 91; y: 24; width: 89; spacing: 18
                Text { anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: root.sunset; color: root.fgPrimary; font.pixelSize: 15; font.weight: Font.Bold }
                NasaSunCanvas { anchors.horizontalCenter: parent.horizontalCenter; sunSize: 36; fallbackColor: "#f43f5e" }
                Text { anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: "Sunset"; color: root.fgMuted; font.pixelSize: 11 }
            }
        }
    }

    // 13. MOONSET / MOONRISE DUAL (4x2)
    Component {
        id: compMoonDual
        Rectangle {
            radius: 26
            gradient: Gradient { GradientStop { position: 0.0; color: root.blueTop } GradientStop { position: 1.0; color: root.blueBot } }
            FullMoonCanvas { x: 24; anchors.verticalCenter: parent.verticalCenter; moonSize: 128 }
            Rectangle { x: 178; y: 22; width: 1; height: 136; color: Qt.rgba(1, 1, 1, 0.18) }
            Column {
                x: 204; anchors.verticalCenter: parent.verticalCenter; spacing: 4
                Text { textFormat: Text.PlainText; text: root.moonrise12; color: "#ffffff"; font.pixelSize: 16; font.weight: Font.Bold }
                Text { textFormat: Text.PlainText; text: "Moonrise"; color: Qt.rgba(1, 1, 1, 0.68); font.pixelSize: 11 }
                Item { width: 1; height: 6 }
                Text { textFormat: Text.PlainText; text: root.moonPhaseName; color: "#ffffff"; font.pixelSize: 18; font.weight: Font.Bold }
                Item { width: 1; height: 6 }
                Text { textFormat: Text.PlainText; text: "Moonset"; color: Qt.rgba(1, 1, 1, 0.68); font.pixelSize: 11 }
                Text { textFormat: Text.PlainText; text: root.moonset12; color: "#ffffff"; font.pixelSize: 16; font.weight: Font.Bold }
            }
        }
    }

    // 14 & 15. SUNRISE / SUNSET (2x1)
    Component {
        id: compSunSingle
        Rectangle {
            id: sunCard
            radius: 43; color: root.bgCard
            border.color: Qt.rgba(root.fgPrimary.r, root.fgPrimary.g, root.fgPrimary.b, 0.08); border.width: 1
            readonly property bool isRise: root.variant === "w_sunrise"
            NasaSunCanvas { x: 18; anchors.verticalCenter: parent.verticalCenter; sunSize: 46; fallbackColor: sunCard.isRise ? "#eab308" : "#f43f5e" }
            Column {
                x: 78; anchors.verticalCenter: parent.verticalCenter; spacing: 1
                Text { textFormat: Text.PlainText; text: sunCard.isRise ? root.sunrise : root.sunset; color: root.fgPrimary; font.pixelSize: 18; font.weight: Font.Bold }
                Text { textFormat: Text.PlainText; text: sunCard.isRise ? "Sunrise" : "Sunset"; color: root.fgMuted; font.pixelSize: 11 }
            }
        }
    }

    // 16 & 17. MOONPHASE 2x2 & 1x1
    Component {
        id: compMoonOnly
        Rectangle {
            radius: root.is1x1 ? 22 : 26; color: root.bgCard
            border.color: Qt.rgba(root.fgPrimary.r, root.fgPrimary.g, root.fgPrimary.b, 0.08); border.width: 1
            FullMoonCanvas { anchors.centerIn: parent; moonSize: root.is1x1 ? 62 : 136 }
        }
    }

    // 18 & 19. MOONRISE / MOONSET (2x1)
    Component {
        id: compMoonSingle
        Rectangle {
            id: moonCard
            radius: 43
            readonly property bool isRise: root.variant === "w_moonrise"
            gradient: Gradient {
                GradientStop { position: 0.0; color: moonCard.isRise ? root.blueTop : "#4b6296" }
                GradientStop { position: 1.0; color: moonCard.isRise ? root.blueBot : "#7389b8" }
            }
            FullMoonCanvas { x: 18; anchors.verticalCenter: parent.verticalCenter; moonSize: 44 }
            Column {
                x: 72; anchors.verticalCenter: parent.verticalCenter; spacing: 1
                Text { textFormat: Text.PlainText; text: moonCard.isRise ? root.moonrise24 : root.moonset24; color: "#ffffff"; font.pixelSize: 18; font.weight: Font.Bold }
                Text { textFormat: Text.PlainText; text: moonCard.isRise ? "Moonrise" : "Moonset"; color: Qt.rgba(1, 1, 1, 0.75); font.pixelSize: 11 }
            }
        }
    }
}
