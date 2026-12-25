pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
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

    readonly property string helperPath: Quickshell.env("HOME") + "/.config/quickshell/scripts/widgets_helper"
    readonly property bool darkTheme: styleMode === "dark" ? true : (styleMode === "light" ? false : ((Theme.uiBg.r * 0.299 + Theme.uiBg.g * 0.587 + Theme.uiBg.b * 0.114) < 0.5))
    readonly property color _bgBase: darkTheme ? "#1c1c1e" : "#f2f2f5"
    readonly property color bgCard: surfaceOpacity <= 0.01 ? "transparent" : Qt.rgba(_bgBase.r, _bgBase.g, _bgBase.b, Math.max(0, Math.min(1, surfaceOpacity)))
    readonly property color pillBg: darkTheme ? "#2c2c32" : "#e2e2e6"
    readonly property color fgPrimary: darkTheme ? "#f2f2f7" : "#2c2c30"
    readonly property color fgDim: darkTheme ? "#98989f" : "#636366"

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
    property string dateLabel: Qt.formatDate(new Date(), "ddd, MMM d")
    readonly property var forecastLabels: ["Sun", "Mon", "Tue"]

    readonly property real moonPhaseNorm: {
        const nowSec = Date.now() * 0.001;
        const epochSec = 947182440.0;
        const synodic = 29.530588853 * 86400.0;
        return (((nowSec - epochSec) % synodic) + synodic) % synodic / synodic;
    }
    readonly property string moonPhaseName: {
        const p = moonPhaseNorm;
        if (p < 0.03 || p > 0.97) return "New moon";
        if (p < 0.22) return "Waxing crescent";
        if (p < 0.28) return "First quarter";
        if (p < 0.47) return "Waxing gibbous";
        if (p < 0.53) return "Full moon";
        if (p < 0.72) return "Waning gibbous";
        if (p < 0.78) return "Last quarter";
        return "Waning crescent";
    }

    function _fmtClockMin(totalMin: real): string {
        const m = ((Math.round(totalMin) % 1440) + 1440) % 1440;
        const hh = Math.floor(m / 60);
        const mm = m % 60;
        return (hh < 10 ? "0" : "") + hh + ":" + (mm < 10 ? "0" : "") + mm;
    }
    readonly property string moonrise24: _fmtClockMin(360 + moonPhaseNorm * 1440)
    readonly property string moonset24: _fmtClockMin(1080 + moonPhaseNorm * 1440)

    Timer {
        id: wxTimer
        interval: 900000
        running: !root.previewMode
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            root.dateLabel = Qt.formatDate(new Date(), "ddd, MMM d");
            if (!wxProc.running) wxProc.running = true;
        }
    }

    Process {
        id: wxProc
        command: [root.helperPath, "--weather"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const j = JSON.parse((this.text || "").trim() || "{}");
                    if (j.temp === undefined) return;
                    if (j.city) root.city = j.city;
                    root.tempC = Math.round(j.temp);
                    if (j.feels !== undefined) root.feelsC = Math.round(j.feels);
                    if (j.hi !== undefined) root.hiC = Math.round(j.hi);
                    if (j.lo !== undefined) root.loC = Math.round(j.lo);
                    if (j.cond) root.condText = j.cond;
                    if (j.hum !== undefined) root.humidityPct = Math.round(j.hum);
                    if (j.pressure !== undefined) root.pressureHpa = Math.round(j.pressure);
                    if (j.wind !== undefined) root.windKmh = Math.round(j.wind);
                    if (j.uv !== undefined) root.uvIdx = Math.round(j.uv);
                    if (j.aqi !== undefined) root.aqiVal = Math.round(j.aqi);
                    if (j.sr) root.sunriseStr = j.sr;
                    if (j.ss) root.sunsetStr = j.ss;
                } catch (e) {}
            }
        }
    }

    Component.onDestruction: {
        wxTimer.stop();
        if (wxProc.running) wxProc.running = false;
    }

    component ScallopShape: Canvas {
        property color fillCol: root.bgCard
        property int lobes: 10
        property real amp: 0.06
        renderStrategy: Canvas.Cooperative
        layer.enabled: true
        onFillColChanged: requestPaint()
        onPaint: {
            if (width <= 0 || height <= 0) return;
            const ctx = getContext("2d");
            ctx.reset();
            const cx = width * 0.5, cy = height * 0.5, r = Math.min(width, height) * 0.45;
            ctx.beginPath();
            for (let i = 0; i <= 120; i++) {
                const a = (i / 120) * 6.2831853;
                const rad = r * (1.0 + amp * Math.cos(lobes * a));
                const px = cx + rad * Math.cos(a), py = cy + rad * Math.sin(a);
                if (i === 0) ctx.moveTo(px, py); else ctx.lineTo(px, py);
            }
            ctx.closePath(); ctx.fillStyle = fillCol; ctx.fill();
        }
    }

    component SunCloudIcon: Canvas {
        property bool sunOnly: false
        renderStrategy: Canvas.Cooperative
        layer.enabled: true
        onSunOnlyChanged: requestPaint()
        onPaint: {
            if (width <= 0 || height <= 0) return;
            const ctx = getContext("2d");
            ctx.reset();
            const cx = width * 0.5, cy = height * 0.5, r = Math.min(width, height) * 0.36;
            const sx = sunOnly ? cx : cx + r * 0.18, sy = sunOnly ? cy : cy - r * 0.14;
            const sr = sunOnly ? r * 1.15 : r * 0.72;
            ctx.beginPath();
            for (let i = 0; i <= 90; i++) {
                const a = (i / 90) * 6.2831853;
                const rad = sr * (1.0 + 0.08 * Math.cos(8 * a));
                const px = sx + rad * Math.cos(a), py = sy + rad * Math.sin(a);
                if (i === 0) ctx.moveTo(px, py); else ctx.lineTo(px, py);
            }
            ctx.closePath();
            const g = ctx.createLinearGradient(sx - sr, sy - sr, sx + sr, sy + sr);
            g.addColorStop(0, "#fbbf24"); g.addColorStop(1, "#ea580c");
            ctx.fillStyle = g; ctx.fill();
            if (!sunOnly) {
                ctx.fillStyle = "#f5f5f4";
                ctx.beginPath();
                ctx.arc(cx - r * 0.18, cy + r * 0.24, r * 0.46, 0, 6.2831853);
                ctx.arc(cx + r * 0.22, cy + r * 0.28, r * 0.38, 0, 6.2831853);
                ctx.arc(cx + r * 0.02, cy + r * 0.08, r * 0.42, 0, 6.2831853);
                ctx.fill();
            }
        }
    }

    component NasaMoonCanvas: Canvas {
        property real phase: root.moonPhaseNorm
        renderStrategy: Canvas.Cooperative
        layer.enabled: true
        onPhaseChanged: requestPaint()
        onPaint: {
            if (width <= 0 || height <= 0) return;
            const ctx = getContext("2d");
            ctx.reset();
            const cx = width * 0.5, cy = height * 0.5, r = Math.min(width, height) * 0.42;
            ctx.beginPath();
            for (let i = 0; i <= 100; i++) {
                const a = (i / 100) * 6.2831853;
                const rad = r * 1.14 * (1.0 + 0.05 * Math.cos(14 * a));
                const px = cx + rad * Math.cos(a), py = cy + rad * Math.sin(a);
                if (i === 0) ctx.moveTo(px, py); else ctx.lineTo(px, py);
            }
            ctx.closePath(); ctx.fillStyle = root.darkTheme ? "#2c2c32" : "#ffffff"; ctx.fill();
            ctx.beginPath(); ctx.arc(cx, cy, r, 0, 6.2831853); ctx.fillStyle = "#4a4a50"; ctx.fill();
            ctx.save();
            ctx.beginPath(); ctx.arc(cx, cy, r, 0, 6.2831853); ctx.clip();
            ctx.fillStyle = "#d1d1d6";
            ctx.beginPath();
            const p = phase;
            const dir = p <= 0.5 ? 1 : -1;
            const k = Math.cos(p * 6.2831853);
            ctx.arc(cx, cy, r, -1.5707963, 1.5707963, dir < 0);
            ctx.ellipse(cx - r * Math.abs(k), cy - r, r * Math.abs(k) * 2, r * 2, 0, 1.5707963, -1.5707963, (k * dir) < 0);
            ctx.fill();
            ctx.fillStyle = Qt.rgba(0, 0, 0, 0.12);
            ctx.beginPath(); ctx.arc(cx - r * 0.25, cy - r * 0.2, r * 0.14, 0, 6.2831853); ctx.fill();
            ctx.beginPath(); ctx.arc(cx + r * 0.28, cy + r * 0.15, r * 0.18, 0, 6.2831853); ctx.fill();
            ctx.beginPath(); ctx.arc(cx - r * 0.1, cy + r * 0.42, r * 0.10, 0, 6.2831853); ctx.fill();
            ctx.restore();
        }
    }

    readonly property Component activeVariantComp: {
        switch (variant) {
            case "m3_w_simple":     return simpleComp;
            case "m3_w_flower":     return flowerComp;
            case "m3_w_today":      return todayComp;
            case "m3_w_visibility":
            case "m3_w_pressure":
            case "m3_w_wind":       return metricScallopComp;
            case "m3_w_sun":        return sunComp;
            case "m3_w_humidity":
            case "m3_w_aqi":        return humAqiComp;
            case "m3_w_shape":
            case "m3_w_circle":
            case "m3_w_condition":  return shapeCircleComp;
            case "m3_w_3day":       return threeDayComp;
            case "m3_w_uv":         return uvComp;
            case "m3_w_moonphase":
            case "m3_w_moon_icon":  return moonComp;
            case "m3_w_oval":
            case "m3_w_moonrise":
            case "m3_w_moonset":    return ovalComp;
            case "m3_w_details_4x2":return details4x2Comp;
            case "m3_w_pill_4x2":   return pill4x2Comp;
            default:                return detailedComp;
        }
    }

    Loader {
        anchors.fill: parent
        sourceComponent: root.activeVariantComp
    }

    Component {
        id: detailedComp
        Rectangle {
            radius: 28; color: root.bgCard
            SunCloudIcon { anchors.top: parent.top; anchors.right: parent.right; anchors.margins: 14; width: 48; height: 48 }
            Column {
                anchors.fill: parent; anchors.margins: 14; spacing: 2
                Text { text: root.city; textFormat: Text.PlainText; color: root.fgPrimary; font.pixelSize: 11 }
                Text { text: root.tempC + "°"; textFormat: Text.PlainText; color: root.fgPrimary; font.pixelSize: 28; font.bold: true }
                Item { width: 1; height: 4 }
                Text { text: root.condText; textFormat: Text.PlainText; color: root.fgDim; font.pixelSize: 10 }
                Text { text: "Precipitation: " + root.precipPct + "%"; textFormat: Text.PlainText; color: root.fgDim; font.pixelSize: 10 }
                Text { text: "Humidity: " + root.humidityPct + "%"; textFormat: Text.PlainText; color: root.fgDim; font.pixelSize: 10 }
                Text { text: "Wind: " + root.windKmh + " km/h"; textFormat: Text.PlainText; color: root.fgDim; font.pixelSize: 10 }
            }
        }
    }

    Component {
        id: simpleComp
        Rectangle {
            radius: 28; color: root.bgCard
            SunCloudIcon { anchors.top: parent.top; anchors.left: parent.left; anchors.margins: 14; width: 42; height: 42 }
            Column {
                anchors.top: parent.top; anchors.right: parent.right; anchors.margins: 14; spacing: 1
                Text { anchors.right: parent.right; text: root.city; textFormat: Text.PlainText; color: root.fgPrimary; font.pixelSize: 11 }
                Text { anchors.right: parent.right; text: root.condText; textFormat: Text.PlainText; color: root.fgDim; font.pixelSize: 10 }
            }
            Column {
                anchors.left: parent.left; anchors.bottom: parent.bottom; anchors.margins: 14; spacing: 2
                Text { text: root.tempC + "°"; textFormat: Text.PlainText; color: root.fgPrimary; font.pixelSize: 30; font.bold: true }
                Text { text: root.loC + "°  " + root.hiC + "°"; textFormat: Text.PlainText; color: root.fgDim; font.pixelSize: 11 }
            }
        }
    }

    Component {
        id: flowerComp
        Item {
            ScallopShape { anchors.fill: parent; lobes: 10; amp: 0.06; fillCol: root.bgCard }
            Column {
                anchors.centerIn: parent; spacing: 4
                SunCloudIcon { anchors.horizontalCenter: parent.horizontalCenter; width: 48; height: 48 }
                Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.tempC + "° " + root.city; textFormat: Text.PlainText; color: root.fgPrimary; font.pixelSize: 11; font.bold: true }
                Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.loC + "°  " + root.hiC + "°"; textFormat: Text.PlainText; color: root.fgDim; font.pixelSize: 10 }
            }
        }
    }

    Component {
        id: todayComp
        Rectangle {
            radius: 90; color: root.bgCard
            Rectangle {
                anchors.top: parent.top; anchors.right: parent.right; anchors.margins: 12; width: 54; height: 46; radius: 14; color: root.pillBg
                Text { anchors.centerIn: parent; text: root.tempC + "°"; textFormat: Text.PlainText; color: root.fgPrimary; font.pixelSize: 18; font.bold: true }
            }
            Column {
                anchors.centerIn: parent; spacing: 1
                Text { text: "Today"; textFormat: Text.PlainText; color: root.fgDim; font.pixelSize: 10 }
                Text { text: root.city; textFormat: Text.PlainText; color: root.fgPrimary; font.pixelSize: 15; font.bold: true }
                Text { anchors.right: parent.right; text: root.condText; textFormat: Text.PlainText; color: root.fgDim; font.pixelSize: 10 }
            }
            Rectangle {
                anchors.bottom: parent.bottom; anchors.left: parent.left; anchors.margins: 12; width: 46; height: 42; radius: 14; color: root.pillBg
                SunCloudIcon { anchors.centerIn: parent; width: 30; height: 30 }
            }
        }
    }

    Component {
        id: metricScallopComp
        Item {
            ScallopShape { anchors.fill: parent; lobes: 14; amp: 0.05; fillCol: root.bgCard }
            Column {
                anchors.centerIn: parent; spacing: 6
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: root.variant === "m3_w_visibility" ? "Visibility" : (root.variant === "m3_w_pressure" ? "Pressure" : "Wind")
                    textFormat: Text.PlainText; color: root.fgPrimary; font.pixelSize: 11; font.bold: true
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: root.variant === "m3_w_visibility" ? (root.visKm + " km") : (root.variant === "m3_w_pressure" ? String(root.pressureHpa) : (root.windKmh + " km/h"))
                    textFormat: Text.PlainText; color: root.fgPrimary; font.pixelSize: 22; font.bold: true
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: root.variant === "m3_w_pressure" ? "hPa" : (root.variant === "m3_w_wind" ? ("From " + root.windDir) : "Clear")
                    textFormat: Text.PlainText; color: root.fgDim; font.pixelSize: 10
                }
            }
        }
    }

    Component {
        id: sunComp
        Rectangle {
            radius: 28; color: root.bgCard
            Column {
                anchors.centerIn: parent; width: parent.width - 28; spacing: 8
                Row {
                    spacing: 10
                    SunCloudIcon { width: 34; height: 34; sunOnly: true }
                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        Text { text: "Sunrise"; textFormat: Text.PlainText; color: root.fgPrimary; font.pixelSize: 12; font.bold: true }
                        Text { text: root.sunriseStr; textFormat: Text.PlainText; color: root.fgDim; font.pixelSize: 10 }
                    }
                }
                Rectangle { width: parent.width; height: 2; radius: 1; color: root.pillBg }
                Row {
                    anchors.right: parent.right; spacing: 10
                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        Text { anchors.right: parent.right; text: "Sunset"; textFormat: Text.PlainText; color: root.fgPrimary; font.pixelSize: 12; font.bold: true }
                        Text { anchors.right: parent.right; text: root.sunsetStr; textFormat: Text.PlainText; color: root.fgDim; font.pixelSize: 10 }
                    }
                    SunCloudIcon { width: 34; height: 34; sunOnly: true }
                }
            }
        }
    }

    Component {
        id: humAqiComp
        Rectangle {
            radius: 28; color: root.bgCard; clip: true
            Rectangle {
                visible: root.variant === "m3_w_humidity"
                anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                height: parent.height * Math.max(0.2, root.humidityPct * 0.01)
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
                Text { text: root.variant === "m3_w_humidity" ? (root.humidityPct + "%") : String(root.aqiVal); textFormat: Text.PlainText; color: root.fgPrimary; font.pixelSize: 26; font.bold: true }
                Text { text: root.variant === "m3_w_humidity" ? "HUMIDITY" : "AIR QUALITY"; textFormat: Text.PlainText; color: root.fgDim; font.pixelSize: 10; font.bold: true }
            }
        }
    }

    Component {
        id: shapeCircleComp
        Rectangle {
            radius: root.variant === "m3_w_circle" ? 90 : 34; color: root.bgCard
            Column {
                anchors.centerIn: parent; spacing: 4
                SunCloudIcon { anchors.horizontalCenter: parent.horizontalCenter; width: 64; height: 64 }
                Text { visible: root.variant !== "m3_w_condition"; anchors.horizontalCenter: parent.horizontalCenter; text: root.tempC + "° " + root.city; textFormat: Text.PlainText; color: root.fgPrimary; font.pixelSize: 12; font.bold: true }
            }
        }
    }

    Component {
        id: threeDayComp
        Rectangle {
            radius: 28; color: root.bgCard
            Column {
                anchors.fill: parent; anchors.margins: 14; spacing: 6
                RowLayout {
                    width: parent.width
                    Column {
                        Text { text: root.city; textFormat: Text.PlainText; color: root.fgPrimary; font.pixelSize: 11 }
                        Text { text: root.tempC + "°"; textFormat: Text.PlainText; color: root.fgPrimary; font.pixelSize: 24; font.bold: true }
                    }
                    Item { Layout.fillWidth: true }
                    SunCloudIcon { Layout.preferredWidth: 38; Layout.preferredHeight: 38 }
                }
                Repeater {
                    model: root.forecastLabels
                    delegate: RowLayout {
                        id: fcDel1
                        required property string modelData
                        width: parent.width
                        Text { text: fcDel1.modelData; textFormat: Text.PlainText; color: root.fgDim; font.pixelSize: 10; Layout.fillWidth: true }
                        Text { text: root.loC + "°  " + root.hiC + "°"; textFormat: Text.PlainText; color: root.fgPrimary; font.pixelSize: 10; font.bold: true }
                    }
                }
            }
        }
    }

    Component {
        id: uvComp
        Item {
            ScallopShape { anchors.fill: parent; lobes: 10; amp: 0.06; fillCol: root.bgCard }
            Column {
                anchors.centerIn: parent; spacing: 4
                Text { anchors.horizontalCenter: parent.horizontalCenter; text: "UV index"; textFormat: Text.PlainText; color: root.fgPrimary; font.pixelSize: 11; font.bold: true }
                Text { anchors.horizontalCenter: parent.horizontalCenter; text: String(root.uvIdx); textFormat: Text.PlainText; color: root.fgPrimary; font.pixelSize: 28; font.bold: true }
                Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.uvIdx <= 2 ? "Low" : (root.uvIdx <= 5 ? "Moderate" : "High"); textFormat: Text.PlainText; color: root.fgDim; font.pixelSize: 11 }
            }
        }
    }

    Component {
        id: moonComp
        Rectangle {
            radius: 28; color: root.bgCard
            NasaMoonCanvas {
                anchors.centerIn: parent; anchors.verticalCenterOffset: root.variant === "m3_w_moonphase" ? -12 : 0
                width: root.variant === "m3_w_moonphase" ? 96 : 126
                height: width
            }
            Text {
                visible: root.variant === "m3_w_moonphase"
                anchors.bottom: parent.bottom; anchors.horizontalCenter: parent.horizontalCenter; anchors.bottomMargin: 14
                text: root.moonPhaseName; textFormat: Text.PlainText; color: root.fgPrimary; font.pixelSize: 12; font.bold: true
            }
        }
    }

    Component {
        id: ovalComp
        Rectangle {
            radius: 42; color: root.bgCard
            Row {
                anchors.centerIn: parent; spacing: 14
                SunCloudIcon { visible: root.variant === "m3_w_oval"; width: 40; height: 40; sunOnly: true }
                NasaMoonCanvas { visible: root.variant !== "m3_w_oval"; width: 42; height: 42 }
                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    Text {
                        text: root.variant === "m3_w_oval" ? (root.tempC + "°") : (root.variant === "m3_w_moonrise" ? root.moonrise24 : root.moonset24)
                        textFormat: Text.PlainText; color: root.fgPrimary; font.pixelSize: root.variant === "m3_w_oval" ? 24 : 15; font.bold: true
                    }
                    Text {
                        visible: root.variant !== "m3_w_oval"
                        text: root.variant === "m3_w_moonrise" ? "Moonrise" : "Moonset"
                        textFormat: Text.PlainText; color: root.fgDim; font.pixelSize: 11
                    }
                }
            }
        }
    }

    Component {
        id: details4x2Comp
        Rectangle {
            radius: 28; color: root.bgCard
            RowLayout {
                anchors.fill: parent; anchors.margins: 16; spacing: 14
                Column {
                    Layout.preferredWidth: 150; spacing: 6
                    RowLayout {
                        width: parent.width
                        Column {
                            Text { text: root.city; textFormat: Text.PlainText; color: root.fgPrimary; font.pixelSize: 12 }
                            Text { text: root.tempC + "°"; textFormat: Text.PlainText; color: root.fgPrimary; font.pixelSize: 28; font.bold: true }
                        }
                        Item { Layout.fillWidth: true }
                        SunCloudIcon { Layout.preferredWidth: 46; Layout.preferredHeight: 46 }
                    }
                    Repeater {
                        model: root.forecastLabels
                        delegate: RowLayout {
                            id: fcDel2
                            required property string modelData
                            width: parent.width
                            Text { text: fcDel2.modelData; textFormat: Text.PlainText; color: root.fgDim; font.pixelSize: 11; Layout.fillWidth: true }
                            Text { text: root.loC + "°  " + root.hiC + "°"; textFormat: Text.PlainText; color: root.fgPrimary; font.pixelSize: 11 }
                        }
                    }
                }
                Rectangle { Layout.preferredWidth: 2; Layout.fillHeight: true; color: root.pillBg }
                Column {
                    Layout.fillWidth: true; spacing: 4
                    Text { text: root.condText; textFormat: Text.PlainText; color: root.fgPrimary; font.pixelSize: 12; font.bold: true }
                    Text { text: "Feels like " + root.feelsC + "°"; textFormat: Text.PlainText; color: root.fgDim; font.pixelSize: 11 }
                    Text { text: "High: " + root.hiC + "° | Low: " + root.loC + "°"; textFormat: Text.PlainText; color: root.fgDim; font.pixelSize: 11 }
                    Text { text: "Precipitation: " + root.precipPct + "%"; textFormat: Text.PlainText; color: root.fgDim; font.pixelSize: 11 }
                    Text { text: "Humidity: " + root.humidityPct + "%"; textFormat: Text.PlainText; color: root.fgDim; font.pixelSize: 11 }
                    Text { text: "Wind: " + root.windKmh + " km/h"; textFormat: Text.PlainText; color: root.fgDim; font.pixelSize: 11 }
                }
            }
        }
    }

    Component {
        id: pill4x2Comp
        Rectangle {
            radius: 90; color: root.bgCard
            Row {
                anchors.centerIn: parent; spacing: 28
                SunCloudIcon { width: 96; height: 96; sunOnly: true; anchors.verticalCenter: parent.verticalCenter }
                Column {
                    anchors.verticalCenter: parent.verticalCenter; spacing: 2
                    Text { text: root.dateLabel; textFormat: Text.PlainText; color: root.fgDim; font.pixelSize: 13 }
                    Text { text: root.tempC + "°"; textFormat: Text.PlainText; color: root.fgPrimary; font.pixelSize: 44; font.bold: true }
                    Text { text: "H " + root.hiC + "°   L " + root.loC + "°"; textFormat: Text.PlainText; color: root.fgDim; font.pixelSize: 12 }
                }
            }
        }
    }
}
