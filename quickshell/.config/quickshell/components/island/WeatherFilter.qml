import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../../theme"
import "../../services"

Item {
    id: root
    property string filterId: "weather"
    property string icon: isNightTime ? moonPhase.icon : "󰖕"
    property string label: "WEATHER"
    property bool expanded: false
    signal requestCollapse()
    signal requestBurst(string burstIcon, string burstText, color burstColor, int durationMs, string actionCmd)

    // --- Единая сетка отступов и таймингов ---
    readonly property int gridGap: 6
    readonly property int animFast: 150
    readonly property int animSmooth: 280

    // --- Динамическая высота: 118 базовый -> 168 с 12-часовым графиком ---
    property bool showHourlyChart: false
    readonly property real expandedHeight: showHourlyChart ? 168 : 118

    onExpandedChanged: {
        if (expanded) {
            root._astroTick = Date.now();
        } else if (showHourlyChart) {
            showHourlyChart = false;
        }
    }

    // --- Настройки координат и провайдера (по умолчанию Ташкент) ---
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
    property string daylightLengthText: "9h 34m (-1m today)"
    property bool isNightTime: false

    // --- Почасовые данные (12ч) и 3-дневный прогноз ---
    property var hourlyPoints: [
        { hr: "12:00", temp: 12, rain: 5 },
        { hr: "15:00", temp: 15, rain: 10 },
        { hr: "18:00", temp: 11, rain: 15 },
        { hr: "21:00", temp: 8,  rain: 10 }
    ]

    ListModel {
        id: rainBarsModel
        ListElement { prob: 5 }
        ListElement { prob: 5 }
        ListElement { prob: 10 }
        ListElement { prob: 10 }
        ListElement { prob: 15 }
        ListElement { prob: 15 }
        ListElement { prob: 10 }
        ListElement { prob: 5 }
    }

    ListModel {
        id: forecast3DaysModel
        ListElement { day: "WED"; hi: 14; lo: 4; icon: "󰖙" }
        ListElement { day: "THU"; hi: 11; lo: 2; icon: "󰖕" }
        ListElement { day: "FRI"; hi: 9;  lo: 1; icon: "󰖗" }
    }

    // --- Вычисляемые индикаторы здоровья и комфорта ---
    readonly property color aqiColor: aqiUs <= 50 ? "#22C55E" : (aqiUs <= 100 ? "#F59E0B" : "#F43F5E")
    readonly property bool dustSmogAlert: aqiUs > 110 || pm25 > 45 || pm10 > 85
    readonly property bool goodToVentilate: !dustSmogAlert && tempNow >= 8 && tempNow <= 27 && rainChanceNow < 35

    // --- Расчёт фазы луны и % освещённости по синодическому циклу ---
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

    // =========================================================================
    // НАТИВНЫЙ ОФФЛАЙН-КЭШ БЕЗ СПАВНА ПРОЦЕССОВ
    // =========================================================================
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

    // =========================================================================
    // УТИЛИТЫ ПАРСИНГА И ПРИМЕНЕНИЯ ДАННЫХ
    // =========================================================================
    function degArrow(d) {
        const dirs = ["↓", "↙", "←", "↖", "↑", "↗", "→", "↘"];
        return dirs[Math.floor(((Number(d) || 0) + 22.5) / 45) % 8];
    }

    function wmoInfo(c) {
        const code = Number(c) || 0;
        if (code === 0) return { cond: "Clear", icon: "󰖙" };
        if (code === 1 || code === 2 || code === 3) return { cond: "Cloudy", icon: "󰖕" };
        if (code === 45 || code === 48) return { cond: "Fog", icon: "󰖑" };
        if ([51, 53, 55, 61, 63, 65, 80, 81, 82].indexOf(code) !== -1) return { cond: "Rain", icon: "󰖗" };
        if ([71, 73, 75, 77, 85, 86].indexOf(code) !== -1) return { cond: "Snow", icon: "󰖘" };
        if ([95, 96, 99].indexOf(code) !== -1) return { cond: "Storm", icon: "󰖓" };
        return { cond: "Fair", icon: "󰖕" };
    }

    function pad2(n) {
        return (n < 10 ? "0" : "") + n;
    }

    function formatNowHHMM() {
        let d = new Date();
        return pad2(d.getHours()) + ":" + pad2(d.getMinutes());
    }

    function weekdayShort(isoDate) {
        const wdNames = ["SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT"];
        let p = String(isoDate || "").split("-");
        if (p.length !== 3) return "---";
        let dt = new Date(Number(p[0]), Number(p[1]) - 1, Number(p[2]));
        return wdNames[dt.getDay()] || "---";
    }

    function parseIsoLocalMs(isoStr) {
        let parts = String(isoStr || "").split("T");
        if (parts.length !== 2) return 0;
        let d = parts[0].split("-");
        let t = parts[1].split(":");
        if (d.length !== 3 || t.length < 2) return 0;
        return new Date(Number(d[0]), Number(d[1]) - 1, Number(d[2]), Number(t[0]), Number(t[1]), 0).getTime();
    }

    function applyWeatherPayload(d) {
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

        if (Array.isArray(d.rainBars) && d.rainBars.length > 0) {
            let count = Math.min(rainBarsModel.count, d.rainBars.length);
            for (let i = 0; i < count; i++) {
                rainBarsModel.setProperty(i, "prob", Number(d.rainBars[i]) || 0);
            }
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

    function xhrGetJson(url, timeoutMs, onDone) {
        let xhr = new XMLHttpRequest();
        let settled = false;
        xhr.timeout = timeoutMs;
        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE || settled) return;
            settled = true;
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
            onDone(new Error("Timeout"), null);
        };
        xhr.onerror = function() {
            if (settled) return;
            settled = true;
            onDone(new Error("Network error"), null);
        };
        xhr.open("GET", url, true);
        xhr.send();
    }

    function fetchOpenMeteoBundle(modelParam, cb) {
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

                let rbars = [];
                for (let b = 0; b < 8; b++) {
                    let bk = Math.min(hr.time.length - 1, idx + b);
                    rbars.push(Math.round(hr.precipitation_probability[bk] || 0));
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
                let dlYest = todayDayIdx > 0 ? (Number(dy.daylight_duration[0]) || dlToday) : dlToday;
                let dlDiffM = Math.round((dlToday - dlYest) / 60);
                let dlH = Math.floor(dlToday / 3600);
                let dlM = Math.floor((dlToday % 3600) / 60);
                let dlLen = dlH + "h " + pad2(dlM) + "m (" + (dlDiffM >= 0 ? "+" : "") + dlDiffM + "m today)";

                let srMs = parseIsoLocalMs(dy.sunrise[todayDayIdx]);
                let ssMs = parseIsoLocalMs(dy.sunset[todayDayIdx]);
                let nowMs = parseIsoLocalMs(cur.time);
                let prog = 0.5;
                let sunCd = "";

                if (nowMs < srMs) {
                    prog = 0.0;
                    sunCd = "Sunrise at " + srStr;
                } else if (nowMs > ssMs) {
                    prog = 1.0;
                    let nextSr = (dy.sunrise.length > todayDayIdx + 1) ? dy.sunrise[todayDayIdx + 1].slice(-5) : srStr;
                    sunCd = "Sunrise at " + nextSr;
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
                    rainBars: rbars,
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

    function fetchWttrBundle(cb) {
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

                let rbars = [];
                for (let b = 0; b < Math.min(8, hourly0.length); b++) {
                    rbars.push(parseInt(hourly0[b].chanceofrain || "0", 10));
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
                    rain: rbars.length > 0 ? rbars[0] : 0,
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
                    sunCd: "wttr.in live",
                    dlProg: 0.5,
                    dlLen: "wttr.in source",
                    hourly: pts,
                    rainBars: rbars,
                    days3: daysOut
                });
            } catch (e) {
                cb(e, null);
            }
        });
    }

    function onMiddleAction() {
        refreshAllWeather();
    }

    function refreshAllWeather() {
        if (isRefreshing) return;
        isRefreshing = true;
        const gen = ++_fetchGeneration;
        const prov = root.currentProvider;

        function finish(err, payload) {
            if (gen !== root._fetchGeneration) return;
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
            fetchWttrBundle(function(err, data) {
                if (!err && data) finish(null, data);
                else fetchOpenMeteoBundle("", finish);
            });
        } else if (prov === "ECMWF-HiRes") {
            fetchOpenMeteoBundle("&models=ecmwf_ifs025", finish);
        } else {
            fetchOpenMeteoBundle("", function(err, data) {
                if (!err && data) finish(null, data);
                else fetchWttrBundle(finish);
            });
        }
    }

    function cycleProvider() {
        providerIdx = (providerIdx + 1) % providers.length;
        root.requestBurst("󰖕", currentProvider.toUpperCase(), Theme.accentPrimary, 2000, "");
        SystemState.showHwOsd("󰖕", "WEATHER SOURCE", currentProvider.toUpperCase(), false);
        isRefreshing = false;
        refreshAllWeather();
    }

    // Обновление каждые 20 минут
    Timer {
        interval: 1200000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refreshAllWeather()
    }

    // Обновление астрономического тика раз в минуту при раскрытом острове
    Timer {
        interval: 60000
        running: root.expanded
        repeat: true
        onTriggered: root._astroTick = Date.now()
    }

    // =========================================================================
    // КОМПАКТНЫЙ ВИД («СУХО / ЗОНТ» + AQI БЕЙДЖ + ФАЗА ЛУНЫ НОЧЬЮ)
    // =========================================================================
    property Component compactView: Row {
        spacing: root.gridGap

        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.isOfflineCache
            text: "󰖪 " + root.lastUpdateStr
            font.family: Theme.fontMono
            font.pixelSize: 9
            color: Theme.textSecondary
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: root.rainChanceNow >= 15
                  ? (root.tempNow + "°C · " + root.condText + " · 󰖗 " + root.rainChanceNow + "%")
                  : (root.tempNow + "°C · " + root.condText)
            font.family: Theme.fontMono
            font.pixelSize: 10
            font.bold: true
            color: Theme.textPrimary
        }

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            height: 14
            width: cmpAqiTxt.implicitWidth + 6
            radius: 4
            color: Qt.rgba(root.aqiColor.r, root.aqiColor.g, root.aqiColor.b, 0.2)
            border.width: 1
            border.color: root.aqiColor
            Behavior on border.color { ColorAnimation { duration: root.animSmooth } }

            Text {
                id: cmpAqiTxt
                anchors.centerIn: parent
                text: "AQI " + root.aqiUs
                font.family: Theme.fontMono
                font.pixelSize: 7
                font.bold: true
                color: root.aqiColor
            }
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.isNightTime
            text: root.moonPhase.icon
            font.family: Theme.fontMono
            font.pixelSize: 11
            color: "#93C5FD"
        }
    }

    // =========================================================================
    // РАСКРЫТЫЙ ВИД (ПОЛНАЯ МЕТЕОСТАНЦИЯ + AQI + АСТРОНОМИЯ + 12Ч ГРАФИК)
    // =========================================================================
    property Component expandedView: Item {
        implicitHeight: mainCol.implicitHeight + (root.gridGap * 2)

        ColumnLayout {
            id: mainCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: root.gridGap
            spacing: root.gridGap

            // =================================================================
            // РЯД 1: АНИМИРОВАННАЯ ИКОНКА + ТЕМПЕРАТУРА + ДЕЛЬТА + AQI + 3 ДНЯ
            // =================================================================
            RowLayout {
                Layout.fillWidth: true
                spacing: root.gridGap

                Item {
                    Layout.preferredWidth: 38
                    Layout.preferredHeight: 38

                    Rectangle {
                        anchors.fill: parent
                        radius: 9
                        color: Theme.bgElevated
                        border.width: 1
                        border.color: root.dustSmogAlert ? "#F43F5E" : Theme.borderDefault
                        Behavior on border.color { ColorAnimation { duration: root.animSmooth } }

                        Text {
                            id: animWeatherGlyph
                            anchors.centerIn: parent
                            text: root.isNightTime ? root.moonPhase.icon : (root.weatherCode === 0 ? "󰖙" : (root.rainChanceNow >= 40 ? "󰖗" : "󰖕"))
                            font.family: Theme.fontMono
                            font.pixelSize: 20
                            color: root.isNightTime ? "#93C5FD" : (root.weatherCode === 0 ? "#FBBF24" : Theme.accentPrimary)
                            Behavior on color { ColorAnimation { duration: root.animSmooth } }

                            RotationAnimator on rotation {
                                running: !root.isNightTime && root.weatherCode === 0 && root.expanded
                                from: 0; to: 360; duration: 24000; loops: Animation.Infinite
                            }

                            SequentialAnimation on anchors.verticalCenterOffset {
                                running: (root.isNightTime || root.weatherCode !== 0) && root.expanded
                                loops: Animation.Infinite
                                NumberAnimation { from: -1.5; to: 1.5; duration: 1800; easing.type: Easing.InOutSine }
                                NumberAnimation { from: 1.5; to: -1.5; duration: 1800; easing.type: Easing.InOutSine }
                            }
                        }
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2

                    RowLayout {
                        spacing: 5

                        Text {
                            text: root.cityName.toUpperCase()
                            font.family: Theme.fontMono; font.pixelSize: 9; font.bold: true
                            color: Theme.textSecondary
                        }

                        Rectangle {
                            height: 15
                            width: aqiLbl.implicitWidth + 8
                            radius: 4
                            color: Qt.rgba(root.aqiColor.r, root.aqiColor.g, root.aqiColor.b, 0.2)
                            border.width: 1
                            border.color: root.aqiColor
                            Text {
                                id: aqiLbl
                                anchors.centerIn: parent
                                text: "AQI " + root.aqiUs
                                font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true
                                color: root.aqiColor
                            }
                        }

                        Rectangle {
                            visible: root.dustSmogAlert || root.goodToVentilate
                            height: 15
                            width: ventLbl.implicitWidth + 8
                            radius: 4
                            color: root.dustSmogAlert ? Qt.rgba(0.96, 0.25, 0.37, 0.22) : Qt.rgba(0.13, 0.77, 0.37, 0.18)
                            border.width: 1
                            border.color: root.dustSmogAlert ? "#F43F5E" : "#22C55E"
                            Text {
                                id: ventLbl
                                anchors.centerIn: parent
                                text: root.dustSmogAlert ? "󰌪 MASK / CLOSE" : "󰌪 VENTILATE"
                                font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true
                                color: root.dustSmogAlert ? "#FCA5A5" : "#4ADE80"
                            }
                        }

                        Text {
                            visible: root.isOfflineCache
                            text: "󰖪 " + root.lastUpdateStr
                            font.family: Theme.fontMono; font.pixelSize: 7
                            color: "#F59E0B"
                        }
                    }

                    RowLayout {
                        spacing: 6

                        Text {
                            text: root.tempNow + "°C"
                            font.family: Theme.fontMono; font.pixelSize: 16; font.bold: true
                            color: Theme.textPrimary
                        }

                        Text {
                            text: (root.yesterdayDelta >= 0 ? "+" : "") + root.yesterdayDelta + "° vs yest"
                            font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true
                            color: root.yesterdayDelta > 0 ? "#F59E0B" : (root.yesterdayDelta < 0 ? "#38BDF8" : Theme.textSecondary)
                        }

                        Row {
                            spacing: 2
                            height: 12
                            Repeater {
                                model: rainBarsModel
                                delegate: Rectangle {
                                    anchors.bottom: parent.bottom
                                    width: 2
                                    height: Math.max(2, 12 * (model.prob / 100.0))
                                    radius: 1
                                    color: model.prob >= 30 ? "#38BDF8" : Theme.matrixOff
                                    Behavior on height { NumberAnimation { duration: 240; easing.type: Easing.OutQuint } }
                                    Behavior on color { ColorAnimation { duration: root.animFast } }
                                }
                            }
                        }
                    }
                }

                // 3-дневный прогноз с подсветкой при наведении
                Row {
                    spacing: 4
                    Repeater {
                        model: forecast3DaysModel
                        delegate: Rectangle {
                            width: 34
                            height: 40
                            radius: 7
                            color: dayHover.hovered ? Qt.alpha(Theme.accentPrimary, 0.1) : Theme.bgElevated
                            border.width: 1
                            border.color: dayHover.hovered ? Theme.accentPrimary : Theme.borderDefault

                            Behavior on color { ColorAnimation { duration: root.animFast } }
                            Behavior on border.color { ColorAnimation { duration: root.animFast } }

                            Column {
                                anchors.centerIn: parent
                                spacing: 1
                                Text { anchors.horizontalCenter: parent.horizontalCenter; text: model.day; font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true; color: Theme.textSecondary }
                                Text { anchors.horizontalCenter: parent.horizontalCenter; text: model.icon; font.family: Theme.fontMono; font.pixelSize: 10; color: Theme.accentPrimary }
                                Text { anchors.horizontalCenter: parent.horizontalCenter; text: model.hi + "°"; font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true; color: Theme.textPrimary }
                            }

                            HoverHandler { id: dayHover }
                        }
                    }
                }

                // Кнопка обновления (клик = обновить, удержание = сменить источник)
                Rectangle {
                    Layout.preferredWidth: 28
                    Layout.preferredHeight: 40
                    radius: 7
                    color: refHover.hovered ? Qt.alpha(Theme.accentPrimary, 0.12) : Theme.bgElevated
                    border.width: 1
                    border.color: refHover.hovered ? Theme.accentPrimary : Theme.borderDefault
                    scale: refMa.pressed ? 0.92 : 1.0

                    Behavior on color { ColorAnimation { duration: root.animFast } }
                    Behavior on border.color { ColorAnimation { duration: root.animFast } }
                    Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Easing.OutQuint } }

                    Text {
                        id: refreshGlyph
                        anchors.centerIn: parent
                        text: "󰑐"
                        font.family: Theme.fontMono
                        font.pixelSize: 13
                        color: Theme.accentPrimary

                        RotationAnimator on rotation {
                            running: root.isRefreshing && root.expanded
                            from: 0; to: 360; duration: 800; loops: Animation.Infinite
                        }
                    }

                    HoverHandler { id: refHover }
                    MouseArea {
                        id: refMa
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.refreshAllWeather()
                        onPressAndHold: root.cycleProvider()
                    }
                }
            }

            // =================================================================
            // РЯД 2: ВЛАЖНОСТЬ + ДАВЛЕНИЕ + ВЕТЕР + UV / ЛУНА + KP-INDEX
            // =================================================================
            RowLayout {
                Layout.fillWidth: true
                spacing: 4

                Rectangle {
                    Layout.fillWidth: true; Layout.preferredHeight: 20; radius: 6
                    color: Theme.bgElevated; border.width: 1; border.color: Theme.borderDefault
                    Text {
                        anchors.centerIn: parent
                        text: "󰖎 " + root.humidity + "% • DEW " + root.dewPoint + "°"
                        font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true; color: Theme.textPrimary
                    }
                }

                Rectangle {
                    Layout.fillWidth: true; Layout.preferredHeight: 20; radius: 6
                    color: Theme.bgElevated; border.width: 1; border.color: Theme.borderDefault
                    Text {
                        anchors.centerIn: parent
                        text: root.pressureMmHg + "mmHg " + root.pressureTrend
                        font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true; color: Theme.textPrimary
                    }
                }

                Rectangle {
                    Layout.fillWidth: true; Layout.preferredHeight: 20; radius: 6
                    color: Theme.bgElevated; border.width: 1; border.color: root.windGusts >= 12 ? "#F59E0B" : Theme.borderDefault
                    Behavior on border.color { ColorAnimation { duration: root.animSmooth } }
                    Text {
                        anchors.centerIn: parent
                        text: "󰖝 " + root.windSpeed + "m/s " + root.windArrow
                        font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true; color: Theme.textPrimary
                    }
                }

                Rectangle {
                    Layout.preferredWidth: 56; Layout.preferredHeight: 20; radius: 6
                    color: Theme.bgElevated; border.width: 1; border.color: (!root.isNightTime && root.uvIndex >= 6) ? "#F59E0B" : Theme.borderDefault
                    Behavior on border.color { ColorAnimation { duration: root.animSmooth } }
                    Text {
                        anchors.centerIn: parent
                        text: root.isNightTime ? (root.moonPhase.icon + " " + root.moonPhase.illum) : ("UV " + root.uvIndex)
                        font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true
                        color: (!root.isNightTime && root.uvIndex >= 6) ? "#FCD34D" : Theme.accentPrimary
                    }
                }

                Rectangle {
                    Layout.preferredWidth: 44; Layout.preferredHeight: 20; radius: 6
                    color: Theme.bgElevated; border.width: 1; border.color: root.kpIndex >= 5 ? "#F43F5E" : Theme.borderDefault
                    Behavior on border.color { ColorAnimation { duration: root.animSmooth } }
                    Text {
                        anchors.centerIn: parent
                        text: "Kp " + root.kpIndex
                        font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true
                        color: root.kpIndex >= 5 ? "#FCA5A5" : Theme.textSecondary
                    }
                }
            }

            // =================================================================
            // РЯД 3: ПОЛОСА СВЕТОВОГО ДНЯ (DAYLIGHT ARC) + КНОПКА 12Ч ГРАФИКА
            // =================================================================
            RowLayout {
                Layout.fillWidth: true
                spacing: root.gridGap

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2

                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            text: "󰖜 " + root.sunriseTime + " • " + root.sunCountdownText
                            font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true; color: Theme.textPrimary
                        }
                        Item { Layout.fillWidth: true }
                        Text {
                            text: root.daylightLengthText + " • 󰖛 " + root.sunsetTime
                            font.family: Theme.fontMono; font.pixelSize: 7; color: Theme.textSecondary
                        }
                    }

                    Item {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 8

                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width
                            height: 2.5
                            radius: 1.25
                            color: Theme.bgElevated

                            Rectangle {
                                width: parent.width * root.daylightProgress
                                height: parent.height
                                radius: 1.25
                                gradient: Gradient {
                                    orientation: Gradient.Horizontal
                                    GradientStop { position: 0.0; color: "#F59E0B" }
                                    GradientStop { position: 1.0; color: "#FBBF24" }
                                }
                                Behavior on width { NumberAnimation { duration: 400; easing.type: Easing.OutQuint } }
                            }
                        }

                        // Внешнее мягкое гало солнца
                        Rectangle {
                            x: Math.max(0, Math.min(parent.width - width, parent.width * root.daylightProgress - width / 2))
                            anchors.verticalCenter: parent.verticalCenter
                            width: 11
                            height: 11
                            radius: 5.5
                            color: Qt.rgba(0.98, 0.75, 0.14, 0.25)
                            Behavior on x { NumberAnimation { duration: 400; easing.type: Easing.OutQuint } }
                        }

                        // Ядро индикатора солнца
                        Rectangle {
                            x: Math.max(2, Math.min(parent.width - width - 2, parent.width * root.daylightProgress - width / 2))
                            anchors.verticalCenter: parent.verticalCenter
                            width: 6
                            height: 6
                            radius: 3
                            color: "#FBBF24"
                            border.width: 1
                            border.color: Theme.bgBase
                            Behavior on x { NumberAnimation { duration: 400; easing.type: Easing.OutQuint } }
                        }
                    }
                }

                Rectangle {
                    Layout.preferredHeight: 20
                    Layout.preferredWidth: chartBtnTxt.implicitWidth + 10
                    radius: 6
                    color: root.showHourlyChart ? Theme.accentPrimary : (chartHover.hovered ? Qt.alpha(Theme.accentPrimary, 0.12) : Theme.bgElevated)
                    border.width: 1
                    border.color: Theme.accentPrimary
                    scale: chartMa.pressed ? 0.92 : 1.0

                    Behavior on color { ColorAnimation { duration: root.animFast } }
                    Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Easing.OutQuint } }

                    Text {
                        id: chartBtnTxt
                        anchors.centerIn: parent
                        text: root.showHourlyChart ? "HIDE 12H" : "12H CURVE"
                        font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true
                        color: root.showHourlyChart ? Theme.bgBase : Theme.accentPrimary
                        Behavior on color { ColorAnimation { duration: root.animFast } }
                    }

                    HoverHandler { id: chartHover }
                    MouseArea {
                        id: chartMa
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.showHourlyChart = !root.showHourlyChart
                    }
                }
            }

            // =================================================================
            // ВЫДВИЖНОЙ БЛОК: СГЛАЖЕННЫЙ ПОЧАСОВОЙ СПАРКЛАЙН НА 12 ЧАСОВ
            // =================================================================
            Rectangle {
                id: hourlyDrawerBox
                Layout.fillWidth: true
                Layout.preferredHeight: root.showHourlyChart ? 42 : 0
                visible: opacity > 0.01
                opacity: root.showHourlyChart ? 1.0 : 0.0
                radius: 8
                color: Theme.bgElevated
                border.width: 1
                border.color: Theme.accentPrimary
                clip: true

                Behavior on Layout.preferredHeight { NumberAnimation { duration: root.animSmooth; easing.type: Easing.OutQuint } }
                Behavior on opacity { NumberAnimation { duration: root.animFast; easing.type: Easing.OutCubic } }

                Canvas {
                    id: hourlyCurveCanvas
                    anchors.fill: parent
                    anchors.margins: 4
                    antialiasing: true
                    property var pts: root.hourlyPoints
                    onPtsChanged: if (hourlyDrawerBox.visible && root.expanded) requestPaint()
                    onVisibleChanged: if (hourlyDrawerBox.visible && root.expanded) requestPaint()
                    onWidthChanged: if (hourlyDrawerBox.visible && root.expanded) requestPaint()

                    onPaint: {
                        let ctx = getContext("2d");
                        ctx.clearRect(0, 0, width, height);
                        if (!pts || pts.length < 2 || width <= 10 || height <= 10) return;

                        let minT = 999, maxT = -999;
                        for (let i = 0; i < pts.length; i++) {
                            if (pts[i].temp < minT) minT = pts[i].temp;
                            if (pts[i].temp > maxT) maxT = pts[i].temp;
                        }
                        let span = Math.max(2, maxT - minT);

                        let padX = 24;
                        let usableW = width - padX * 2;
                        let coords = [];

                        for (let j = 0; j < pts.length; j++) {
                            let x = padX + (j / (pts.length - 1)) * usableW;
                            let norm = (pts[j].temp - minT) / span;
                            let y = (height - 11) - norm * (height - 20);
                            coords.push({ x: x, y: y, hr: pts[j].hr, temp: pts[j].temp, rain: pts[j].rain || 0 });
                        }

                        // Полупрозрачная градиентная заливка под кривой
                        let grad = ctx.createLinearGradient(0, 0, 0, height - 10);
                        grad.addColorStop(0, Qt.rgba(Theme.accentPrimary.r, Theme.accentPrimary.g, Theme.accentPrimary.b, 0.28));
                        grad.addColorStop(1, Qt.rgba(Theme.accentPrimary.r, Theme.accentPrimary.g, Theme.accentPrimary.b, 0.0));
                        ctx.fillStyle = grad;
                        ctx.beginPath();
                        ctx.moveTo(coords[0].x, height - 10);
                        ctx.lineTo(coords[0].x, coords[0].y);
                        for (let f = 1; f < coords.length; f++) {
                            let cx = (coords[f - 1].x + coords[f].x) * 0.5;
                            ctx.bezierCurveTo(cx, coords[f - 1].y, cx, coords[f].y, coords[f].x, coords[f].y);
                        }
                        ctx.lineTo(coords[coords.length - 1].x, height - 10);
                        ctx.closePath();
                        ctx.fill();

                        // Сглаженная кубическая кривая Безье
                        ctx.strokeStyle = Theme.accentPrimary;
                        ctx.lineWidth = 1.7;
                        ctx.beginPath();
                        ctx.moveTo(coords[0].x, coords[0].y);
                        for (let k = 1; k < coords.length; k++) {
                            let cx = (coords[k - 1].x + coords[k].x) * 0.5;
                            ctx.bezierCurveTo(cx, coords[k - 1].y, cx, coords[k].y, coords[k].x, coords[k].y);
                        }
                        ctx.stroke();

                        ctx.font = "bold 7px monospace";
                        ctx.textAlign = "center";
                        for (let m = 0; m < coords.length; m++) {
                            let c = coords[m];

                            // Мягкое гало опорной точки
                            ctx.fillStyle = Qt.rgba(Theme.accentPrimary.r, Theme.accentPrimary.g, Theme.accentPrimary.b, 0.25);
                            ctx.beginPath();
                            ctx.arc(c.x, c.y, 4.2, 0, Math.PI * 2);
                            ctx.fill();

                            // Ядро опорной точки
                            ctx.fillStyle = Theme.accentPrimary;
                            ctx.beginPath();
                            ctx.arc(c.x, c.y, 2.0, 0, Math.PI * 2);
                            ctx.fill();

                            ctx.fillStyle = Theme.textPrimary;
                            ctx.fillText(c.temp + "°", c.x, Math.max(7, c.y - 5));

                            ctx.fillStyle = c.rain >= 30 ? "#38BDF8" : Theme.textSecondary;
                            ctx.fillText(c.rain >= 20 ? (c.hr + "·" + c.rain + "%") : c.hr, c.x, height - 1);
                        }
                    }
                }
            }
        }
    }
}