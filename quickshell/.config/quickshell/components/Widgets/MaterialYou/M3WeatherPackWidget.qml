import QtQuick
import QtQuick.Layouts
import Quickshell
import QtQuick.Effects
import Quickshell.Io
import "../../../theme"

Item {
    id: root
    property string variant: "m3_w_detailed"
    property string styleMode: "auto"
    property real surfaceOpacity: 1.0
    property bool previewMode: false

    readonly property bool isWide: variant === "m3_w_details_4x2" || variant === "m3_w_pill_4x2"
    readonly property bool isOval: variant === "m3_w_oval" || variant === "m3_w_moonrise" || variant === "m3_w_moonset"
    implicitWidth: isWide ? 372 : 180
    implicitHeight: isOval ? 84 : 180

    readonly property bool darkTheme: styleMode === "dark" ? true : (styleMode === "light" ? false : ((Theme.bgBase.r * 0.299 + Theme.bgBase.g * 0.587 + Theme.bgBase.b * 0.114) < 0.5))
    readonly property color _bgBase: darkTheme ? "#1c1c1e" : "#f2f2f5"
    readonly property color bgCard: surfaceOpacity <= 0.01 ? "transparent" : Qt.rgba(_bgBase.r, _bgBase.g, _bgBase.b, Math.max(0, Math.min(1, surfaceOpacity)))
    readonly property color pillBg: darkTheme ? "#2c2c32" : "#e2e2e6"
    readonly property color fgPrimary: darkTheme ? "#f2f2f7" : "#2c2c30"
    readonly property color fgDim: darkTheme ? "#98989f" : "#636366"

    // Живые данные погоды (Open-Meteo для Ташкента по умолчанию, если не задано иное)
    property string city: "Tashkent"
    property int tempC: 23
    property int feelsC: 26
    property int hiC: 28
    property int loC: 18
    property string condText: "Sunny"
    property int precipPct: 0
    property int humidityPct: 17
    property int windKmh: 18
    property string windDir: "W"
    property int visKm: 16
    property int pressureHpa: 1006
    property int uvIdx: 0
    property int aqiVal: 59
    property string sunriseStr: "6:30 AM"
    property string sunsetStr: "7:00 PM"

    // NASA-эпоха лунного цикла: 2000-01-06 18:14 UTC, синодический месяц 29.530588853 сут.
    readonly property real moonPhaseNorm: {
        var nowSec = Date.now() / 1000.0
        var epochSec = 947182440.0
        var synodic = 29.530588853 * 86400.0
        return (((nowSec - epochSec) % synodic) + synodic) % synodic / synodic
    }
    readonly property string moonPhaseName: {
        var p = moonPhaseNorm
        if (p < 0.03 || p > 0.97) return "New moon"
        if (p < 0.22) return "Waxing crescent"
        if (p < 0.28) return "First quarter"
        if (p < 0.47) return "Waxing gibbous"
        if (p < 0.53) return "Full moon"
        if (p < 0.72) return "Waning gibbous"
        if (p < 0.78) return "Last quarter"
        return "Waning crescent"
    }

    Timer {
        interval: 900000; running: !root.previewMode; repeat: true; triggeredOnStart: true
        onTriggered: { wxProc.running = false; wxProc.running = true }
    }
    Process {
        id: wxProc
        command: ["python3", "-c", "import json,os,urllib.request\nlat,lon,city=41.2995,69.2401,'Local'\ncfg=os.path.expanduser('~/.config/quickshell/config/settings.json')\nif os.path.exists(cfg):\n    try:\n        s=json.load(open(cfg))\n        lat=s.get('latitude',lat); lon=s.get('longitude',lon); city=s.get('city',city)\n    except: pass\nelse:\n    try:\n        g=json.loads(urllib.request.urlopen('http://ip-api.com/json/?fields=lat,lon,city',timeout=3).read())\n        lat,lon,city=g.get('lat',lat),g.get('lon',lon),g.get('city',city)\n    except: pass\ntry:\n    u=f'https://api.open-meteo.com/v1/forecast?latitude={lat}&longitude={lon}&current=temperature_2m,relative_humidity_2m,apparent_temperature,pressure_msl,wind_speed_10m,weather_code&daily=temperature_2m_max,temperature_2m_min,uv_index_max&timezone=auto'\n    d=json.loads(urllib.request.urlopen(u,timeout=4).read())\n    d['_city']=city\n    print(json.dumps(d))\nexcept: print('{}')"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var j = JSON.parse(this.text || "{}")
                    if (j._city) root.city = j._city
                    if (j.current) {
                        root.tempC = Math.round(j.current.temperature_2m)
                        root.feelsC = Math.round(j.current.apparent_temperature)
                        root.humidityPct = Math.round(j.current.relative_humidity_2m)
                        root.pressureHpa = Math.round(j.current.pressure_msl)
                        root.windKmh = Math.round(j.current.wind_speed_10m)
                        var wc = j.current.weather_code || 0
                        root.condText = wc === 0 ? "Sunny" : (wc <= 3 ? "Cloudy" : (wc >= 51 ? "Rain" : "Clear"))
                    }
                    if (j.daily && j.daily.temperature_2m_max) {
                        root.hiC = Math.round(j.daily.temperature_2m_max[0])
                        root.loC = Math.round(j.daily.temperature_2m_min[0])
                        if (j.daily.uv_index_max) root.uvIdx = Math.round(j.daily.uv_index_max[0])
                    }
                } catch (e) {}
            }
        }
    }


    component NasaMoonArt: Item {
        id: nmRoot
        property bool showGlow: true
        Rectangle {
            id: nmMask
            anchors.fill: parent
            radius: width / 2
            color: "#181B22"
            visible: false
        }
        Rectangle {
            anchors.fill: parent
            radius: width / 2
            color: "#10141C"
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.14)
        }
        Image {
            id: nmImg
            anchors.fill: parent
            source: root.astroData.moonImg || ""
            fillMode: Image.PreserveAspectCrop
            smooth: true
            cache: false
            visible: false
        }
        MultiEffect {
            anchors.fill: parent
            source: nmImg
            maskEnabled: true
            maskSource: nmMask
            brightness: 0.24
            contrast: 0.08
            visible: nmImg.status === Image.Ready
        }
        // Fallback если сеть отключена
        Canvas {
            anchors.fill: parent
            visible: nmImg.status !== Image.Ready
            onPaint: {
                const ctx = getContext("2d")
                ctx.reset()
                const cx = width / 2, cy = height / 2, r = Math.min(cx, cy) - 1
                ctx.fillStyle = "#20242E"
                ctx.beginPath(); ctx.arc(cx, cy, r, 0, Math.PI * 2); ctx.fill()
                ctx.fillStyle = "#D8DCE6"
                ctx.beginPath(); ctx.arc(cx, cy, r, -Math.PI/2, Math.PI/2); ctx.fill()
            }
        }
    }

    component NasaSunArt: Item {
        id: nsRoot
        Rectangle {
            id: nsMask
            anchors.fill: parent
            radius: width / 2
            visible: false
        }
        Rectangle {
            anchors.centerIn: parent
            width: parent.width * 1.08
            height: parent.height * 1.08
            radius: width / 2
            color: "transparent"
            border.width: 2
            border.color: Qt.rgba(1.0, 0.58, 0.12, 0.35)
        }
        Image {
            id: nsImg
            anchors.fill: parent
            source: root.astroData.sunImg || ""
            fillMode: Image.PreserveAspectCrop
            smooth: true
            cache: false
            visible: false
        }
        MultiEffect {
            anchors.fill: parent
            source: nsImg
            maskEnabled: true
            maskSource: nsMask
            visible: nsImg.status === Image.Ready
        }
    }

    component ScallopShape: Canvas {
        id: ss
        property color fillCol: root.bgCard
        property int lobes: 10
        property real amp: 0.06
        onFillColChanged: requestPaint()
        onPaint: {
            var ctx = getContext("2d")
            ctx.reset()
            var cx = width / 2, cy = height / 2, r = Math.min(width, height) * 0.45
            ctx.beginPath()
            for (var i = 0; i <= 140; i++) {
                var a = (i / 140) * Math.PI * 2
                var rad = r * (1.0 + amp * Math.cos(lobes * a))
                var px = cx + rad * Math.cos(a), py = cy + rad * Math.sin(a)
                if (i === 0) ctx.moveTo(px, py); else ctx.lineTo(px, py)
            }
            ctx.closePath(); ctx.fillStyle = fillCol; ctx.fill()
        }
    }

    component SunCloudIcon: Canvas {
        property bool sunOnly: false
        onSunOnlyChanged: requestPaint()
        onPaint: {
            var ctx = getContext("2d")
            ctx.reset()
            var cx = width / 2, cy = height / 2, r = Math.min(width, height) * 0.36
            // Sun scalloped
            var sx = sunOnly ? cx : cx + r * 0.18, sy = sunOnly ? cy : cy - r * 0.14
            var sr = sunOnly ? r * 1.15 : r * 0.72
            ctx.beginPath()
            for (var i = 0; i <= 100; i++) {
                var a = (i / 100) * Math.PI * 2
                var rad = sr * (1.0 + 0.08 * Math.cos(8 * a))
                var px = sx + rad * Math.cos(a), py = sy + rad * Math.sin(a)
                if (i === 0) ctx.moveTo(px, py); else ctx.lineTo(px, py)
            }
            ctx.closePath()
            var g = ctx.createLinearGradient(sx - sr, sy - sr, sx + sr, sy + sr)
            g.addColorStop(0, "#fbbf24"); g.addColorStop(1, "#ea580c")
            ctx.fillStyle = g; ctx.fill()
            if (!sunOnly) {
                ctx.fillStyle = "#f5f5f4"
                ctx.beginPath()
                ctx.arc(cx - r * 0.18, cy + r * 0.24, r * 0.46, 0, Math.PI * 2)
                ctx.arc(cx + r * 0.22, cy + r * 0.28, r * 0.38, 0, Math.PI * 2)
                ctx.arc(cx + r * 0.02, cy + r * 0.08, r * 0.42, 0, Math.PI * 2)
                ctx.fill()
            }
        }
    }

    component NasaMoonCanvas: Canvas {
        property real phase: root.moonPhaseNorm
        onPhaseChanged: requestPaint()
        onPaint: {
            var ctx = getContext("2d")
            ctx.reset()
            var cx = width / 2, cy = height / 2, r = Math.min(width, height) * 0.42
            // Внешнее зубчатое кольцо
            ctx.beginPath()
            for (var i = 0; i <= 120; i++) {
                var a = (i / 120) * Math.PI * 2
                var rad = r * 1.14 * (1.0 + 0.05 * Math.cos(14 * a))
                var px = cx + rad * Math.cos(a), py = cy + rad * Math.sin(a)
                if (i === 0) ctx.moveTo(px, py); else ctx.lineTo(px, py)
            }
            ctx.closePath(); ctx.fillStyle = root.darkTheme ? "#2c2c32" : "#ffffff"; ctx.fill()
            // Тёмный диск Луны
            ctx.beginPath(); ctx.arc(cx, cy, r, 0, Math.PI * 2); ctx.fillStyle = "#4a4a50"; ctx.fill()
            // Освещённая часть по фазе
            ctx.save()
            ctx.beginPath(); ctx.arc(cx, cy, r, 0, Math.PI * 2); ctx.clip()
            ctx.fillStyle = "#d1d1d6"
            ctx.beginPath()
            var p = phase
            var dir = p <= 0.5 ? 1 : -1
            var k = Math.cos(p * Math.PI * 2)
            ctx.arc(cx, cy, r, -Math.PI / 2, Math.PI / 2, dir < 0)
            ctx.ellipse(cx - r * Math.abs(k), cy - r, r * Math.abs(k) * 2, r * 2, 0, Math.PI / 2, -Math.PI / 2, (k * dir) < 0)
            ctx.fill()
            // Кратеры NASA-style
            ctx.fillStyle = Qt.rgba(0, 0, 0, 0.12)
            ctx.beginPath(); ctx.arc(cx - r * 0.25, cy - r * 0.2, r * 0.14, 0, Math.PI * 2); ctx.fill()
            ctx.beginPath(); ctx.arc(cx + r * 0.28, cy + r * 0.15, r * 0.18, 0, Math.PI * 2); ctx.fill()
            ctx.beginPath(); ctx.arc(cx - r * 0.1, cy + r * 0.42, r * 0.10, 0, Math.PI * 2); ctx.fill()
            ctx.restore()
        }
    }

    // 1. Weather Detailed (2x2)
    Rectangle {
        visible: root.variant === "m3_w_detailed"
        anchors.fill: parent; radius: 28; color: root.bgCard
        SunCloudIcon { anchors.top: parent.top; anchors.right: parent.right; anchors.margins: 14; width: 48; height: 48 }
        Column {
            anchors.fill: parent; anchors.margins: 14; spacing: 2
            Text { text: root.city; color: root.fgPrimary; font.pixelSize: 11 }
            Text { text: root.tempC + "°"; color: root.fgPrimary; font.pixelSize: 28; font.bold: true }
            Item { width: 1; height: 4 }
            Text { text: root.condText; color: root.fgDim; font.pixelSize: 10 }
            Text { text: "Precipitation: " + root.precipPct + "%"; color: root.fgDim; font.pixelSize: 10 }
            Text { text: "Humidity: " + root.humidityPct + "%"; color: root.fgDim; font.pixelSize: 10 }
            Text { text: "Wind: " + root.windKmh + " km/h"; color: root.fgDim; font.pixelSize: 10 }
        }
    }

    // 2. Weather Simple (2x2)
    Rectangle {
        visible: root.variant === "m3_w_simple"
        anchors.fill: parent; radius: 28; color: root.bgCard
        SunCloudIcon { anchors.top: parent.top; anchors.left: parent.left; anchors.margins: 14; width: 42; height: 42 }
        Column {
            anchors.top: parent.top; anchors.right: parent.right; anchors.margins: 14; spacing: 1
            Text { anchors.right: parent.right; text: root.city; color: root.fgPrimary; font.pixelSize: 11 }
            Text { anchors.right: parent.right; text: root.condText; color: root.fgDim; font.pixelSize: 10 }
        }
        Column {
            anchors.left: parent.left; anchors.bottom: parent.bottom; anchors.margins: 14; spacing: 2
            Text { text: root.tempC + "°"; color: root.fgPrimary; font.pixelSize: 30; font.bold: true }
            Text { text: root.loC + "°  " + root.hiC + "°"; color: root.fgDim; font.pixelSize: 11 }
        }
    }

    // 3. Weather Flower (2x2)
    Item {
        visible: root.variant === "m3_w_flower"
        anchors.fill: parent
        ScallopShape { anchors.fill: parent; lobes: 10; amp: 0.06; fillCol: root.bgCard }
        Column {
            anchors.centerIn: parent; spacing: 4
            SunCloudIcon { anchors.horizontalCenter: parent.horizontalCenter; width: 48; height: 48 }
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.tempC + "° " + root.city; color: root.fgPrimary; font.pixelSize: 11; font.bold: true }
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.loC + "°  " + root.hiC + "°"; color: root.fgDim; font.pixelSize: 10 }
        }
    }

    // 4. Weather Today (2x2)
    Rectangle {
        visible: root.variant === "m3_w_today"
        anchors.fill: parent; radius: 90; color: root.bgCard
        Rectangle {
            anchors.top: parent.top; anchors.right: parent.right; anchors.margins: 12; width: 54; height: 46; radius: 14; color: root.pillBg
            Text { anchors.centerIn: parent; text: root.tempC + "°"; color: root.fgPrimary; font.pixelSize: 18; font.bold: true }
        }
        Column {
            anchors.centerIn: parent; spacing: 1
            Text { text: "Today"; color: root.fgDim; font.pixelSize: 10 }
            Text { text: root.city; color: root.fgPrimary; font.pixelSize: 15; font.bold: true }
            Text { anchors.right: parent.right; text: root.condText; color: root.fgDim; font.pixelSize: 10 }
        }
        Rectangle {
            anchors.bottom: parent.bottom; anchors.left: parent.left; anchors.margins: 12; width: 46; height: 42; radius: 14; color: root.pillBg
            SunCloudIcon { anchors.centerIn: parent; width: 30; height: 30 }
        }
    }

    // 5. Visibility / Pressure / Wind (Scallop 2x2)
    Item {
        visible: root.variant === "m3_w_visibility" || root.variant === "m3_w_pressure" || root.variant === "m3_w_wind"
        anchors.fill: parent
        ScallopShape { anchors.fill: parent; lobes: 14; amp: 0.05; fillCol: root.bgCard }
        Column {
            anchors.centerIn: parent; spacing: 6
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.variant === "m3_w_visibility" ? "Visibility" : (root.variant === "m3_w_pressure" ? "Pressure" : "Wind")
                color: root.fgPrimary; font.pixelSize: 11; font.bold: true
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.variant === "m3_w_visibility" ? (root.visKm + " km") : (root.variant === "m3_w_pressure" ? String(root.pressureHpa) : (root.windKmh + " km/h"))
                color: root.fgPrimary; font.pixelSize: 22; font.bold: true
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.variant === "m3_w_pressure" ? "hPa" : (root.variant === "m3_w_wind" ? ("From " + root.windDir) : "Clear")
                color: root.fgDim; font.pixelSize: 10
            }
        }
    }

    // 6. Sunset/SunRise (2x2)
    Rectangle {
        visible: root.variant === "m3_w_sun"
        anchors.fill: parent; radius: 28; color: root.bgCard
        Column {
            anchors.centerIn: parent; width: parent.width - 28; spacing: 8
            Row {
                spacing: 10
                SunCloudIcon { width: 34; height: 34; sunOnly: true }
                Column { anchors.verticalCenter: parent.verticalCenter; Text { text: "Sunrise"; color: root.fgPrimary; font.pixelSize: 12; font.bold: true } Text { text: root.sunriseStr; color: root.fgDim; font.pixelSize: 10 } }
            }
            Rectangle { width: parent.width; height: 2; radius: 1; color: root.pillBg }
            Row {
                anchors.right: parent.right; spacing: 10
                Column { anchors.verticalCenter: parent.verticalCenter; Text { anchors.right: parent.right; text: "Sunset"; color: root.fgPrimary; font.pixelSize: 12; font.bold: true } Text { anchors.right: parent.right; text: root.sunsetStr; color: root.fgDim; font.pixelSize: 10 } }
                SunCloudIcon { width: 34; height: 34; sunOnly: true }
            }
        }
    }

    // 7. Humidity / Air Quality (2x2)
    Rectangle {
        visible: root.variant === "m3_w_humidity" || root.variant === "m3_w_aqi"
        anchors.fill: parent; radius: 28; color: root.bgCard; clip: true
        Rectangle {
            visible: root.variant === "m3_w_humidity"
            anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
            height: parent.height * Math.max(0.2, root.humidityPct / 100.0)
            color: root.pillBg
        }
        Rectangle {
            visible: root.variant === "m3_w_aqi"
            anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right; anchors.margins: 16
            height: 44; radius: 14; color: root.pillBg
            Rectangle { anchors.left: parent.left; anchors.top: parent.top; anchors.bottom: parent.bottom; width: parent.width * 0.42; radius: 14; color: root.fgDim }
        }
        Column {
            anchors.left: parent.left; anchors.bottom: parent.bottom; anchors.margins: 16; spacing: 2
            Text { text: root.variant === "m3_w_humidity" ? (root.humidityPct + "%") : String(root.aqiVal); color: root.fgPrimary; font.pixelSize: 26; font.bold: true }
            Text { text: root.variant === "m3_w_humidity" ? "HUMIDITY" : "AIR QUALITY"; color: root.fgDim; font.pixelSize: 10; font.bold: true }
        }
    }

    // 8. Weather Shape / Circle / Condition (2x2)
    Rectangle {
        visible: root.variant === "m3_w_shape" || root.variant === "m3_w_circle" || root.variant === "m3_w_condition"
        anchors.fill: parent; radius: root.variant === "m3_w_circle" ? 90 : 34; color: root.bgCard
        Column {
            anchors.centerIn: parent; spacing: 4
            SunCloudIcon { anchors.horizontalCenter: parent.horizontalCenter; width: 64; height: 64 }
            Text { visible: root.variant !== "m3_w_condition"; anchors.horizontalCenter: parent.horizontalCenter; text: root.tempC + "° " + root.city; color: root.fgPrimary; font.pixelSize: 12; font.bold: true }
        }
    }

    // 9. Weather 3-Day (2x2)
    Rectangle {
        visible: root.variant === "m3_w_3day"
        anchors.fill: parent; radius: 28; color: root.bgCard
        Column {
            anchors.fill: parent; anchors.margins: 14; spacing: 6
            RowLayout {
                width: parent.width
                Column { Text { text: root.city; color: root.fgPrimary; font.pixelSize: 11 } Text { text: root.tempC + "°"; color: root.fgPrimary; font.pixelSize: 24; font.bold: true } }
                Item { Layout.fillWidth: true }
                SunCloudIcon { Layout.preferredWidth: 38; Layout.preferredHeight: 38 }
            }
            Repeater {
                model: ["Sun", "Mon", "Tue"]
                delegate: RowLayout {
                    width: parent.width
                    Text { text: modelData; color: root.fgDim; font.pixelSize: 10; Layout.fillWidth: true }
                    Text { text: root.loC + "°  " + root.hiC + "°"; color: root.fgPrimary; font.pixelSize: 10; font.bold: true }
                }
            }
        }
    }

    // 10. UV Index (2x2)
    Item {
        visible: root.variant === "m3_w_uv"
        anchors.fill: parent
        ScallopShape { anchors.fill: parent; lobes: 10; amp: 0.06; fillCol: root.bgCard }
        Column {
            anchors.centerIn: parent; spacing: 4
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: "UV index"; color: root.fgPrimary; font.pixelSize: 11; font.bold: true }
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: String(root.uvIdx); color: root.fgPrimary; font.pixelSize: 28; font.bold: true }
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.uvIdx <= 2 ? "Low" : (root.uvIdx <= 5 ? "Moderate" : "High"); color: root.fgDim; font.pixelSize: 11 }
        }
    }

    // 11. Moonphase / Moon Phase (NASA) (2x2)
    Rectangle {
        visible: root.variant === "m3_w_moonphase" || root.variant === "m3_w_moon_icon"
        anchors.fill: parent; radius: 28; color: root.bgCard
        NasaMoonCanvas {
            anchors.centerIn: parent; anchors.verticalCenterOffset: root.variant === "m3_w_moonphase" ? -12 : 0
            width: root.variant === "m3_w_moonphase" ? 96 : 126
            height: width
        }
        Text {
            visible: root.variant === "m3_w_moonphase"
            anchors.bottom: parent.bottom; anchors.horizontalCenter: parent.horizontalCenter; anchors.bottomMargin: 14
            text: root.moonPhaseName; color: root.fgPrimary; font.pixelSize: 12; font.bold: true
        }
    }

    // 12. Weather Oval / Moonrise / Moonset (2x1)
    Rectangle {
        visible: root.variant === "m3_w_oval" || root.variant === "m3_w_moonrise" || root.variant === "m3_w_moonset"
        anchors.fill: parent; radius: 42; color: root.bgCard
        Row {
            anchors.centerIn: parent; spacing: 14
            SunCloudIcon { visible: root.variant === "m3_w_oval"; width: 40; height: 40; sunOnly: true }
            NasaMoonCanvas { visible: root.variant !== "m3_w_oval"; width: 42; height: 42 }
            Column {
                anchors.verticalCenter: parent.verticalCenter
                Text {
                    text: root.variant === "m3_w_oval" ? (root.tempC + "°") : (root.variant === "m3_w_moonrise" ? root.astroData.moonrise24 : "3:40")
                    color: root.fgPrimary; font.pixelSize: root.variant === "m3_w_oval" ? 24 : 15; font.bold: true
                }
                Text {
                    visible: root.variant !== "m3_w_oval"
                    text: root.variant === "m3_w_moonrise" ? "Moonrise" : "Moonset"
                    color: root.fgDim; font.pixelSize: 11
                }
            }
        }
    }

    // 13. Weather Details (4x2)
    Rectangle {
        visible: root.variant === "m3_w_details_4x2"
        anchors.fill: parent; radius: 28; color: root.bgCard
        RowLayout {
            anchors.fill: parent; anchors.margins: 16; spacing: 14
            Column {
                Layout.preferredWidth: 150; spacing: 6
                RowLayout {
                    width: parent.width
                    Column { Text { text: root.city; color: root.fgPrimary; font.pixelSize: 12 } Text { text: root.tempC + "°"; color: root.fgPrimary; font.pixelSize: 28; font.bold: true } }
                    Item { Layout.fillWidth: true }
                    SunCloudIcon { Layout.preferredWidth: 46; Layout.preferredHeight: 46 }
                }
                Repeater {
                    model: ["Sun", "Mon", "Tue"]
                    delegate: RowLayout {
                        width: parent.width
                        Text { text: modelData; color: root.fgDim; font.pixelSize: 11; Layout.fillWidth: true }
                        Text { text: root.loC + "°  " + root.hiC + "°"; color: root.fgPrimary; font.pixelSize: 11 }
                    }
                }
            }
            Rectangle { Layout.preferredWidth: 2; Layout.fillHeight: true; color: root.pillBg }
            Column {
                Layout.fillWidth: true; spacing: 4
                Text { text: root.condText; color: root.fgPrimary; font.pixelSize: 12; font.bold: true }
                Text { text: "Feels like " + root.feelsC + "°"; color: root.fgDim; font.pixelSize: 11 }
                Text { text: "High: " + root.hiC + "° | Low: " + root.loC + "°"; color: root.fgDim; font.pixelSize: 11 }
                Text { text: "Precipitation: " + root.precipPct + "%"; color: root.fgDim; font.pixelSize: 11 }
                Text { text: "Humidity: " + root.humidityPct + "%"; color: root.fgDim; font.pixelSize: 11 }
                Text { text: "Wind: " + root.windKmh + " km/h"; color: root.fgDim; font.pixelSize: 11 }
            }
        }
    }

    // 14. Weather Pill (4x2)
    Rectangle {
        visible: root.variant === "m3_w_pill_4x2"
        anchors.fill: parent; radius: 90; color: root.bgCard
        Row {
            anchors.centerIn: parent; spacing: 28
            SunCloudIcon { width: 96; height: 96; sunOnly: true; anchors.verticalCenter: parent.verticalCenter }
            Column {
                anchors.verticalCenter: parent.verticalCenter; spacing: 2
                Text { text: Qt.formatDate(new Date(), "ddd, MMM d"); color: root.fgDim; font.pixelSize: 13 }
                Text { text: root.tempC + "°"; color: root.fgPrimary; font.pixelSize: 44; font.bold: true }
                Text { text: "H " + root.hiC + "°   L " + root.loC + "°"; color: root.fgDim; font.pixelSize: 12 }
            }
        }
    }
}
