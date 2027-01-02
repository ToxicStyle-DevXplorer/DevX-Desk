pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../../../theme"
import "../../../services"

Item {
    id: root
    property var sty: Theme.resolveStyle("island")
    property alias forecast3DaysModel: forecast3DaysModel
    property string filterId: "weather"
    property string icon: isNightTime ? moonPhase.icon : "󰖕"
    property string label: "WEATHER"
    property bool expanded: false
    property bool isCurrentTab: false
    property bool isCompactTab: false
    property bool hasActiveInput: false
    readonly property bool hasActiveDrawer: showHourlyChart
    signal requestCollapse()
    signal requestBurst(string burstIcon, string burstText, color burstColor, int durationMs, string actionCmd)

    // --- Единая сетка отступов и таймингов ---
    readonly property int gridGap: 6
    readonly property int animFast: root.sty.dur(150)
    readonly property int animSmooth: root.sty.dur(280)

    // --- Динамическая высота: 88 компактный -> 140 с 12-часовым графиком ---
    property bool showHourlyChart: false
    readonly property real expandedHeight: showHourlyChart ? 140 : 88

    onExpandedChanged: {
        if (expanded) {
            root._astroTick = Date.now();
        } else if (showHourlyChart) {
            showHourlyChart = false;
        }
    }

    property bool _destroyed: false
    property var _activeXhrs: []

    Component.onDestruction: {
        _destroyed = true;
        weatherRefreshTimer.stop();
        astroTickTimer.stop();
        const pending = _activeXhrs.slice();
        _activeXhrs = [];
        for (let i = 0; i < pending.length; i++) {
            const x = pending[i];
            if (!x) continue;
            try {
                x.onreadystatechange = null;
                x.ontimeout = null;
                x.onerror = null;
                x.abort();
            } catch (e) {}
        }
    }

    // --- Настройки координат и провайдера ---
    property real lat: 41.2995
    property real lon: 69.2401
    property string cityName: SystemState.weatherCity || "Tashkent"
    readonly property var providers: ["Open-Meteo", "wttr.in", "ECMWF-HiRes"]
    property int providerIdx: 0
    readonly property string currentProvider: providers[providerIdx]

    // --- Состояние загрузки и оффлайн-кэша ---
    property bool isRefreshing: false
    property bool isOfflineCache: false
    property string lastUpdateStr: "--:--"
    property int _fetchGeneration: 0
    property double _astroTick: Date.now()
    property real logoSpinAngle: 0

    Behavior on logoSpinAngle {
        enabled: root.sty.allowAnims
        NumberAnimation { duration: 520; easing.type: Easing.OutBack; easing.overshoot: 1.15 }
    }

    // --- Основные погодные метрики ---
    property int tempNow: 12
    property string condText: SystemState.weatherCond || "Clear"
    property int weatherCode: 0
    property int rainChanceNow: Number(SystemState.rainChance) || 0
    property int yesterdayDelta: 0
    property int humidity: 45
    property int dewPoint: 1
    property int pressureMmHg: 724
    property string pressureTrend: "→"
    property int uvIndex: 3
    property real windSpeed: 3.2
    property int windGusts: 6
    property string windArrow: "↗"

    // --- Качество воздуха и геомагнитный фон ---
    property int aqiUs: 42
    property real pm25: 10.5
    property real pm10: 22.0
    property real kpIndex: 2.3

    // --- Астрономия и световой день ---
    property string sunriseTime: "07:28"
    property string sunsetTime: "17:02"
    property string sunCountdownText: "Sunset in 6h 40m"
    property real daylightProgress: 0.45
    property string daylightLengthText: "9h 34m"
    property bool isNightTime: false

    // --- Почасовые данные (12ч) и 3-дневный прогноз ---
    property var hourlyPoints: [
        { hr: "12:00", temp: 12, rain: 5 },
        { hr: "15:00", temp: 15, rain: 10 },
        { hr: "18:00", temp: 11, rain: 15 },
        { hr: "21:00", temp: 8,  rain: 10 }
    ]

    ListModel {
        id: forecast3DaysModel
        ListElement { day: "WED"; hi: 14; lo: 4; icon: "󰖙" }
        ListElement { day: "THU"; hi: 11; lo: 2; icon: "󰖕" }
        ListElement { day: "FRI"; hi: 9;  lo: 1; icon: "󰖗" }
    }

    // --- Вычисляемые индикаторы (контраст светлой и тёмной темы) ---
    readonly property color aqiColor: aqiUs <= 50 ? root.sty.success : (aqiUs <= 100 ? root.sty.warning : root.sty.danger)
    readonly property bool dustSmogAlert: aqiUs > 110 || pm25 > 45 || pm10 > 85
    readonly property bool showAirAlert: dustSmogAlert || aqiUs > 80

    readonly property var _dirArrows: ["↓", "↙", "←", "↖", "↑", "↗", "→", "↘"]
    readonly property var _wdNames: ["SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT"]

    // --- Расчёт фазы луны ---
    readonly property var moonPhase: {
        let nowMs = root._astroTick;
        let lp = 2551443;
        let newMoonMs = Date.UTC(1970, 0, 7, 20, 35, 0);
        let phase = ((nowMs - newMoonMs) / 1000) % lp;
        if (phase < 0) phase += lp;
        let ratio = phase / lp;
        let illum = Math.round((1 - Math.cos(ratio * 2 * Math.PI)) / 2 * 100);
        let glyph = "󰽤";
        if (ratio < 0.06 || ratio > 0.94) glyph = "󰽤";
        else if (ratio < 0.22) glyph = "󰽧";
        else if (ratio < 0.28) glyph = "󰽡";
        else if (ratio < 0.47) glyph = "󰽨";
        else if (ratio < 0.53) glyph = "󰽢";
        else if (ratio < 0.72) glyph = "󰽦";
        else if (ratio < 0.78) glyph = "󰽣";
        else glyph = "󰽥";
        return { icon: glyph, illum: illum + "%" };
    }

    FileView {
        id: weatherCacheFile
        path: Quickshell.env("HOME") + "/.cache/devx-weather.json"
        blockLoading: false
        onLoaded: {
            let raw = text();
            if (!raw) return;
            try {
                let d = JSON.parse(raw);
                if (root.lastUpdateStr === "--:--") {
                    d.offline = true;
                    root.applyWeatherPayload(d);
                }
            } catch (e) {}
        }
    }

    function degArrow(d): string {
        return _dirArrows[Math.floor(((Number(d) || 0) + 22.5) / 45) % 8];
    }

    function wmoInfo(c) {
        const code = Number(c) || 0;
        if (code === 0) return { cond: "Clear", icon: "󰖙" };
        if (code === 1 || code === 2 || code === 3) return { cond: "Cloudy", icon: "󰖕" };
        if (code === 45 || code === 48) return { cond: "Fog", icon: "󰖑" };
        if (code === 51 || code === 53 || code === 55 || code === 61 || code === 63 || code === 65 || code === 80 || code === 81 || code === 82) return { cond: "Rain", icon: "󰖗" };
        if (code === 71 || code === 73 || code === 75 || code === 77 || code === 85 || code === 86) return { cond: "Snow", icon: "󰖘" };
        if (code === 95 || code === 96 || code === 99) return { cond: "Storm", icon: "󰖓" };
        return { cond: "Fair", icon: "󰖕" };
    }

    function pad2(n: int): string {
        return (n < 10 ? "0" : "") + n;
    }

    function formatNowHHMM(): string {
        let d = new Date();
        return pad2(d.getHours()) + ":" + pad2(d.getMinutes());
    }

    function weekdayShort(isoDate: string): string {
        let p = String(isoDate || "").split("-");
        if (p.length !== 3) return "---";
        let dt = new Date(Number(p[0]), Number(p[1]) - 1, Number(p[2]));
        return _wdNames[dt.getDay()] || "---";
    }

    function parseIsoLocalMs(isoStr: string): real {
        let parts = String(isoStr || "").split("T");
        if (parts.length !== 2) return 0;
        let d = parts[0].split("-");
        let t = parts[1].split(":");
        if (d.length !== 3 || t.length < 2) return 0;
        return new Date(Number(d[0]), Number(d[1]) - 1, Number(d[2]), Number(t[0]), Number(t[1]), 0).getTime();
    }

    function applyWeatherPayload(d): void {
        if (!d) return;
        root._astroTick = Date.now();
        root.isOfflineCache = !!d.offline;
        if (d.updated) root.lastUpdateStr = d.updated;
        if (d.temp !== undefined) root.tempNow = d.temp;
        if (d.cond) root.condText = d.cond;
        if (d.code !== undefined) root.weatherCode = d.code;
        if (d.isDay !== undefined) root.isNightTime = !d.isDay;
        if (d.rain !== undefined) root.rainChanceNow = d.rain;
        if (d.delta !== undefined) root.yesterdayDelta = d.delta;
        if (d.hum !== undefined) root.humidity = d.hum;
        if (d.dew !== undefined) root.dewPoint = d.dew;
        if (d.press !== undefined) root.pressureMmHg = d.press;
        if (d.pressTrend) root.pressureTrend = d.pressTrend;
        if (d.uv !== undefined) root.uvIndex = d.uv;
        if (d.wind !== undefined) root.windSpeed = d.wind;
        if (d.gusts !== undefined) root.windGusts = d.gusts;
        if (d.windArrow) root.windArrow = d.windArrow;
        if (d.aqi !== undefined) root.aqiUs = d.aqi;
        if (d.pm25 !== undefined) root.pm25 = d.pm25;
        if (d.pm10 !== undefined) root.pm10 = d.pm10;
        if (d.kp !== undefined) root.kpIndex = d.kp;
        if (d.sunrise) root.sunriseTime = d.sunrise;
        if (d.sunset) root.sunsetTime = d.sunset;
        if (d.sunCd) root.sunCountdownText = d.sunCd;
        if (d.dlProg !== undefined) root.daylightProgress = Math.max(0, Math.min(1, Number(d.dlProg) || 0));
        if (d.dlLen) root.daylightLengthText = d.dlLen;

        if (Array.isArray(d.hourly) && d.hourly.length > 0) {
            root.hourlyPoints = d.hourly;
        }

        if (Array.isArray(d.days3) && d.days3.length > 0) {
            let dCount = Math.min(forecast3DaysModel.count, d.days3.length);
            for (let j = 0; j < dCount; j++) {
                let item = d.days3[j];
                forecast3DaysModel.set(j, {
                    day: String(item.day || "---"),
                    hi: Number(item.hi) || 0,
                    lo: Number(item.lo) || 0,
                    icon: String(item.icon || "󰖕")
                });
            }
        }
    }

    function _releaseXhr(xhr): void {
        if (!root || _destroyed || !Array.isArray(_activeXhrs)) return;
        const idx = _activeXhrs.indexOf(xhr);
        if (idx >= 0) _activeXhrs.splice(idx, 1);
    }

    function xhrGetJson(url: string, timeoutMs: int, onDone): void {
        if (!root || _destroyed) return;
        let xhr = new XMLHttpRequest();
        let settled = false;
        _activeXhrs.push(xhr);
        xhr.timeout = timeoutMs;
        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE || settled) return;
            settled = true;
            if (!root || root._destroyed) return;
            root._releaseXhr(xhr);
            if (xhr.status >= 200 && xhr.status < 300) {
                try {
                    onDone(null, JSON.parse(xhr.responseText));
                } catch (e) {
                    onDone(e, null);
                }
            } else {
                onDone(new Error("HTTP " + xhr.status), null);
            }
        };
        xhr.ontimeout = function() {
            if (settled) return;
            settled = true;
            if (!root || root._destroyed) return;
            root._releaseXhr(xhr);
            onDone(new Error("Timeout"), null);
        };
        xhr.onerror = function() {
            if (settled) return;
            settled = true;
            if (!root || root._destroyed) return;
            root._releaseXhr(xhr);
            onDone(new Error("Network error"), null);
        };
        xhr.open("GET", url, true);
        xhr.send();
    }

    function fetchOpenMeteoBundle(modelParam: string, cb): void {
        let wUrl = "https://api.open-meteo.com/v1/forecast?latitude=" + root.lat + "&longitude=" + root.lon
            + "&current=temperature_2m,relative_humidity_2m,apparent_temperature,is_day,precipitation,weather_code,surface_pressure,wind_speed_10m,wind_direction_10m,wind_gusts_10m"
            + "&hourly=temperature_2m,precipitation_probability,dew_point_2m,surface_pressure,uv_index"
            + "&daily=weather_code,temperature_2m_max,temperature_2m_min,sunrise,sunset,daylight_duration"
            + "&past_days=1&forecast_days=4&timezone=auto" + modelParam;

        let aqUrl = "https://air-quality-api.open-meteo.com/v1/air-quality?latitude=" + root.lat + "&longitude=" + root.lon
            + "&current=us_aqi,pm10,pm2_5";

        let kpUrl = "https://services.swpc.noaa.gov/products/noaa-planetary-k-index.json";

        let pending = 3;
        let wRes = null, aqRes = null, kpRes = null;

        function checkDone() {
            pending--;
            if (pending > 0) return;
            if (!wRes || !wRes.current || !wRes.hourly || !wRes.daily) {
                cb(new Error("Open-Meteo invalid payload"), null);
                return;
            }
            try {
                let cur = wRes.current;
                let hr = wRes.hourly;
                let dy = wRes.daily;

                let nowIso = cur.time.slice(0, 13) + ":00";
                let idx = hr.time.indexOf(nowIso);
                if (idx < 0) idx = Math.min(24, hr.time.length - 1);

                let tempNow = Math.round(cur.temperature_2m);
                let tempYest = Math.round(hr.temperature_2m[Math.max(0, idx - 24)]);
                let delta = tempNow - tempYest;

                let pNow = cur.surface_pressure;
                let p3h = hr.surface_pressure[Math.max(0, idx - 3)];
                let pMm = Math.round(pNow * 0.750062);
                let pTr = (pNow - p3h) > 1.2 ? "↗" : ((pNow - p3h) < -1.2 ? "↘" : "→");

                let pts = [];
                const steps = [0, 3, 6, 9, 12];
                for (let s = 0; s < steps.length; s++) {
                    let k = Math.min(hr.time.length - 1, idx + steps[s]);
                    pts.push({
                        hr: hr.time[k].slice(-5),
                        temp: Math.round(hr.temperature_2m[k]),
                        rain: Math.round(hr.precipitation_probability[k] || 0)
                    });
                }

                let daysOut = [];
                for (let dIdx = 1; dIdx <= 3 && dIdx < dy.time.length; dIdx++) {
                    let info = wmoInfo(dy.weather_code[dIdx]);
                    daysOut.push({
                        day: weekdayShort(dy.time[dIdx]),
                        hi: Math.round(dy.temperature_2m_max[dIdx]),
                        lo: Math.round(dy.temperature_2m_min[dIdx]),
                        icon: info.icon
                    });
                }

                let todayDayIdx = dy.sunrise.length > 1 ? 1 : 0;
                let srStr = dy.sunrise[todayDayIdx].slice(-5);
                let ssStr = dy.sunset[todayDayIdx].slice(-5);
                let dlToday = Number(dy.daylight_duration[todayDayIdx]) || 36000;
                let dlH = Math.floor(dlToday / 3600);
                let dlM = Math.floor((dlToday % 3600) / 60);
                let dlLen = dlH + "h " + pad2(dlM) + "m";

                let srMs = parseIsoLocalMs(dy.sunrise[todayDayIdx]);
                let ssMs = parseIsoLocalMs(dy.sunset[todayDayIdx]);
                let nowMs = parseIsoLocalMs(cur.time);
                let prog = 0.5;
                let sunCd = "";

                if (nowMs < srMs) {
                    prog = 0.0;
                    sunCd = "Sunrise " + srStr;
                } else if (nowMs > ssMs) {
                    prog = 1.0;
                    let nextSr = (dy.sunrise.length > todayDayIdx + 1) ? dy.sunrise[todayDayIdx + 1].slice(-5) : srStr;
                    sunCd = "Sunrise " + nextSr;
                } else {
                    prog = (nowMs - srMs) / Math.max(1000, ssMs - srMs);
                    let remM = Math.floor((ssMs - nowMs) / 60000);
                    sunCd = "Sunset in " + Math.floor(remM / 60) + "h " + pad2(remM % 60) + "m";
                }

                let kpVal = 2.0;
                if (Array.isArray(kpRes) && kpRes.length > 1) {
                    let lastRow = kpRes[kpRes.length - 1];
                    if (Array.isArray(lastRow) && lastRow.length > 1) {
                        let parsedKp = parseFloat(lastRow[1]);
                        if (!isNaN(parsedKp)) kpVal = parsedKp;
                    }
                }

                let aqCur = (aqRes && aqRes.current) ? aqRes.current : {};
                let curInfo = wmoInfo(cur.weather_code);

                cb(null, {
                    offline: false,
                    updated: formatNowHHMM(),
                    temp: tempNow,
                    cond: curInfo.cond,
                    code: Number(cur.weather_code) || 0,
                    isDay: Number(cur.is_day) === 1,
                    rain: Math.round(hr.precipitation_probability[idx] || 0),
                    delta: delta,
                    hum: Math.round(cur.relative_humidity_2m),
                    dew: Math.round(hr.dew_point_2m[idx]),
                    press: pMm,
                    pressTrend: pTr,
                    uv: Math.round(hr.uv_index[idx] || 0),
                    wind: Math.round((cur.wind_speed_10m / 3.6) * 10) / 10,
                    gusts: Math.round(cur.wind_gusts_10m / 3.6),
                    windArrow: degArrow(cur.wind_direction_10m),
                    aqi: Math.round(aqCur.us_aqi || 35),
                    pm25: Math.round((aqCur.pm2_5 || 8.0) * 10) / 10,
                    pm10: Math.round((aqCur.pm10 || 15.0) * 10) / 10,
                    kp: Math.round(kpVal * 10) / 10,
                    sunrise: srStr,
                    sunset: ssStr,
                    sunCd: sunCd,
                    dlProg: Math.round(prog * 1000) / 1000,
                    dlLen: dlLen,
                    hourly: pts,
                    days3: daysOut
                });
            } catch (e) {
                cb(e, null);
            }
        }

        xhrGetJson(wUrl, 6000, function(err, data) { if (!err) wRes = data; checkDone(); });
        xhrGetJson(aqUrl, 6000, function(err, data) { if (!err) aqRes = data; checkDone(); });
        xhrGetJson(kpUrl, 4000, function(err, data) { if (!err) kpRes = data; checkDone(); });
    }

    function fetchWttrBundle(cb): void {
        let url = "https://wttr.in/" + root.lat + "," + root.lon + "?format=j1";
        xhrGetJson(url, 6000, function(err, j) {
            if (err || !j || !j.current_condition || !j.weather) {
                cb(err || new Error("wttr invalid"), null);
                return;
            }
            try {
                let cc = j.current_condition[0];
                let wDays = j.weather.slice(0, 3);
                let daysOut = [];
                for (let i = 0; i < wDays.length; i++) {
                    daysOut.push({
                        day: weekdayShort(wDays[i].date),
                        hi: parseInt(wDays[i].maxtempC, 10),
                        lo: parseInt(wDays[i].mintempC, 10),
                        icon: "󰖕"
                    });
                }

                let hourly0 = wDays[0].hourly || [];
                let pts = [];
                for (let p = 0; p < Math.min(5, hourly0.length); p++) {
                    let hh = Math.floor(parseInt(hourly0[p].time, 10) / 100);
                    pts.push({
                        hr: pad2(hh) + ":00",
                        temp: parseInt(hourly0[p].tempC, 10),
                        rain: parseInt(hourly0[p].chanceofrain || "0", 10)
                    });
                }

                let desc = (cc.weatherDesc && cc.weatherDesc[0] && cc.weatherDesc[0].value)
                    ? cc.weatherDesc[0].value.split(" ")[0] : "Fair";
                let tNow = parseInt(cc.temp_C, 10);
                let hum = parseInt(cc.humidity, 10);
                let dew = Math.round(tNow - ((100 - hum) / 5.0));
                let hrNow = new Date().getHours();
                let astro = (wDays[0].astronomy && wDays[0].astronomy[0]) ? wDays[0].astronomy[0] : {};

                cb(null, {
                    offline: false,
                    updated: formatNowHHMM(),
                    temp: tNow,
                    cond: desc,
                    code: 1,
                    isDay: hrNow >= 6 && hrNow < 19,
                    rain: pts.length > 0 ? pts[0].rain : 0,
                    delta: 0,
                    hum: hum,
                    dew: dew,
                    press: Math.round(parseFloat(cc.pressure) * 0.750062),
                    pressTrend: "→",
                    uv: parseInt(cc.uvIndex || "2", 10),
                    wind: Math.round((parseFloat(cc.windspeedKmph) / 3.6) * 10) / 10,
                    gusts: Math.round(parseFloat(cc.windspeedKmph) / 3.0),
                    windArrow: degArrow(cc.winddirDegree || 0),
                    aqi: 35,
                    pm25: 8.0,
                    pm10: 15.0,
                    kp: 2.0,
                    sunrise: (astro.sunrise || "07:00").slice(0, 5),
                    sunset: (astro.sunset || "18:00").slice(0, 5),
                    sunCd: "wttr.in",
                    dlProg: 0.5,
                    dlLen: "wttr.in",
                    hourly: pts,
                    days3: daysOut
                });
            } catch (e) {
                cb(e, null);
            }
        });
    }

    function onMiddleAction(): void {
        refreshAllWeather();
    }

    function refreshAllWeather(): void {
        if (isRefreshing) return;
        isRefreshing = true;
        logoSpinAngle += 360;
        const gen = ++_fetchGeneration;
        const prov = root.currentProvider;

        function finish(err, payload) {
            if (!root || root._destroyed || gen !== root._fetchGeneration) return;
            root.isRefreshing = false;
            if (!err && payload) {
                root.applyWeatherPayload(payload);
                weatherCacheFile.setText(JSON.stringify(payload));
            } else {
                root.isOfflineCache = true;
                weatherCacheFile.reload();
            }
        }

        if (prov === "wttr.in") {
            root.fetchWttrBundle(function(err, data) {
                if (!root || root._destroyed) return;
                if (!err && data) finish(null, data);
                else root.fetchOpenMeteoBundle("", finish);
            });
        } else if (prov === "ECMWF-HiRes") {
            fetchOpenMeteoBundle("&models=ecmwf_ifs025", finish);
        } else {
            fetchOpenMeteoBundle("", function(err, data) {
                if (!root || root._destroyed) return;
                if (!err && data) finish(null, data);
                else root.fetchWttrBundle(finish);
            });
        }
    }

    function cycleProvider(): void {
        providerIdx = (providerIdx + 1) % providers.length;
        root.requestBurst("󰖕", currentProvider.toUpperCase(), root.sty.accent, 2000, "");
        SystemState.showHwOsd("󰖕", "WEATHER SOURCE", currentProvider.toUpperCase(), false);
        isRefreshing = false;
        refreshAllWeather();
    }

    Timer {
        id: weatherRefreshTimer
        interval: 1200000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refreshAllWeather()
    }

    Timer {
        id: astroTickTimer
        interval: 60000
        running: root.isCurrentTab
        repeat: true
        onTriggered: root._astroTick = Date.now()
    }

    // =========================================================================
    // КОМПАКТНЫЙ ВИД
    // =========================================================================
    property Component compactView: Row {
        spacing: 5

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: root.tempNow + "°"
            textFormat: Text.PlainText
            font.family: root.sty.fontMono
            font.pixelSize: 10
            font.bold: true
            color: root.sty.text
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: root.rainChanceNow >= 20
                  ? ("󰖗 " + root.rainChanceNow + "%")
                  : root.condText
            textFormat: Text.PlainText
            font.family: root.sty.fontMono
            font.pixelSize: 9
            font.bold: root.rainChanceNow >= 20
            color: root.rainChanceNow >= 20 ? root.sty.info : root.sty.textDim
        }

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.dustSmogAlert
            width: 5
            height: 5
            radius: 2.5
            color: root.sty.dangerSolid
        }
    }

    // =========================================================================
    // РАСКРЫТЫЙ ВИД
    // =========================================================================
    property Component expandedView: Item {
        implicitHeight: mainCol.implicitHeight + (root.gridGap * 2)
        focus: root.isCurrentTab
        Keys.onPressed: (event) => {
            if (event.key === Qt.Key_R) {
                root.refreshAllWeather();
                event.accepted = true;
            }
        }
        Keys.onLeftPressed: root.cycleProvider()
        Keys.onRightPressed: root.cycleProvider()

        ColumnLayout {
            id: mainCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: root.gridGap
            spacing: root.gridGap

            WeatherTopRow {
                weatherRoot: root
            }

            // РЯД 2: 3 ОСНОВНЫЕ ТЕЛЕМЕТРИЧЕСКИЕ КАПСУЛЫ
            RowLayout {
                Layout.fillWidth: true
                spacing: root.gridGap

                Rectangle {
                    Layout.fillWidth: true; Layout.preferredHeight: 22; radius: root.sty.rad(6)
                    color: root.sty.card; border.width: 1; border.color: root.sty.border
                    Text {
                        anchors.fill: parent
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        text: "󰖎 " + root.humidity + "%"
                        textFormat: Text.PlainText
                        font.family: root.sty.fontMono; font.pixelSize: 8; font.bold: true; color: root.sty.text
                    }
                }

                Rectangle {
                    Layout.fillWidth: true; Layout.preferredHeight: 22; radius: root.sty.rad(6)
                    color: root.sty.card; border.width: 1
                    border.color: root.windGusts >= 12 ? root.sty.warningSolid : root.sty.border
                    Behavior on border.color { enabled: root.sty.allowAnims; ColorAnimation { duration: root.animSmooth } }
                    Text {
                        anchors.fill: parent
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        text: "󰖝 " + root.windSpeed + "m/s " + root.windArrow
                        textFormat: Text.PlainText
                        font.family: root.sty.fontMono; font.pixelSize: 8; font.bold: true; color: root.sty.text
                    }
                }

                Rectangle {
                    Layout.fillWidth: true; Layout.preferredHeight: 22; radius: root.sty.rad(6)
                    color: root.sty.card; border.width: 1; border.color: root.sty.border
                    Text {
                        anchors.fill: parent
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        text: root.pressureMmHg + "mm " + root.pressureTrend
                        textFormat: Text.PlainText
                        font.family: root.sty.fontMono; font.pixelSize: 8; font.bold: true; color: root.sty.textDim
                    }
                }
            }

            // ЛЕНИВЫЙ 12Ч ДРОВЕР С ГРАФИКОМ
            Loader {
                Layout.fillWidth: true
                Layout.preferredHeight: active ? 46 : 0
                active: root.isCurrentTab && root.showHourlyChart
                visible: active
                sourceComponent: hourlyDrawerComp
            }

            Component {
                id: hourlyDrawerComp
                WeatherHourlyDrawer {
                    weatherRoot: root
                }
            }
        }
    }
}
