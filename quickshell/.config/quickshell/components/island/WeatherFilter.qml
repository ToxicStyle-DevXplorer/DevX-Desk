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

    // --- Динамическая высота: 118 базовый -> 166 с 12-часовым графиком ---
    property bool showHourlyChart: false
    readonly property real expandedHeight: showHourlyChart ? 166 : 118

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

    // --- Почасовые массивы (12ч) и 3-дневный прогноз ---
    property var hourlyPoints: [
        { hr: "12:00", temp: 12, rain: 5 },
        { hr: "15:00", temp: 15, rain: 10 },
        { hr: "18:00", temp: 11, rain: 15 },
        { hr: "21:00", temp: 8,  rain: 10 }
    ]
    property var rainBars8: [5, 5, 10, 10, 15, 15, 10, 5]
    property var forecast3Days: [
        { day: "WED", hi: 14, lo: 4, icon: "󰖙" },
        { day: "THU", hi: 11, lo: 2, icon: "󰖕" },
        { day: "FRI", hi: 9,  lo: 1, icon: "󰖗" }
    ]

    // --- Вычисляемые индикаторы здоровья и комфорта ---
    readonly property color aqiColor: aqiUs <= 50 ? "#22C55E" : (aqiUs <= 100 ? "#F59E0B" : "#F43F5E")
    readonly property bool dustSmogAlert: aqiUs > 110 || pm25 > 45 || pm10 > 85
    readonly property bool goodToVentilate: !dustSmogAlert && tempNow >= 8 && tempNow <= 27 && rainChanceNow < 35

    // --- Расчёт фазы луны и % освещённости по синодическому циклу ---
    readonly property var moonPhase: {
        let now = new Date();
        let lp = 2551443;
        let newMoon = new Date(1970, 0, 7, 20, 35, 0);
        let phase = ((now.getTime() - newMoon.getTime()) / 1000) % lp;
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

    function onMiddleAction() {
        refreshAllWeather();
    }

    function refreshAllWeather() {
        if (isRefreshing) return;
        isRefreshing = true;
        SystemState.refreshWeather();
        weatherFetchProc.provider = root.currentProvider;
        weatherFetchProc.running = true;
    }

    function cycleProvider() {
        providerIdx = (providerIdx + 1) % providers.length;
        SystemState.showHwOsd("󰖕", "WEATHER SOURCE", currentProvider.toUpperCase(), false);
        refreshAllWeather();
    }

    // =========================================================================
    // ЗАГРУЗКА ДАННЫХ (OPEN-METEO / ECMWF-HIRES / WTTR.IN + AQI + KP + КЭШ)
    // =========================================================================
    Process {
        id: weatherFetchProc
        property string provider: "Open-Meteo"
        command: ["python3", "-c",
            "import sys, os, json, urllib.request\n" +
            "from datetime import datetime\n" +
            "lat, lon, prov = sys.argv[1], sys.argv[2], sys.argv[3]\n" +
            "cache_path = os.path.expanduser('~/.cache/devx-weather.json')\n" +
            "def deg_arrow(d):\n" +
            "    dirs = ['↓','↙','←','↖','↑','↗','→','↘']\n" +
            "    return dirs[int((float(d) + 22.5) // 45) % 8]\n" +
            "def wmo_info(c):\n" +
            "    c = int(c)\n" +
            "    if c == 0: return ('Clear', '󰖙')\n" +
            "    if c in (1,2,3): return ('Cloudy', '󰖕')\n" +
            "    if c in (45,48): return ('Fog', '󰖑')\n" +
            "    if c in (51,53,55,61,63,65,80,81,82): return ('Rain', '󰖗')\n" +
            "    if c in (71,73,75,77,85,86): return ('Snow', '󰖘')\n" +
            "    if c in (95,96,99): return ('Storm', '󰖓')\n" +
            "    return ('Fair', '󰖕')\n" +
            "def fetch_open_meteo(model_param=''):\n" +
            "    w_url = (f'https://api.open-meteo.com/v1/forecast?latitude={lat}&longitude={lon}'\n" +
            "             '&current=temperature_2m,relative_humidity_2m,apparent_temperature,is_day,precipitation,weather_code,surface_pressure,wind_speed_10m,wind_direction_10m,wind_gusts_10m'\n" +
            "             '&hourly=temperature_2m,precipitation_probability,dew_point_2m,surface_pressure,uv_index'\n" +
            "             '&daily=weather_code,temperature_2m_max,temperature_2m_min,sunrise,sunset,daylight_duration'\n" +
            "             f'&past_days=1&forecast_days=4&timezone=auto{model_param}')\n" +
            "    with urllib.request.urlopen(w_url, timeout=6) as r:\n" +
            "        w = json.loads(r.read().decode())\n" +
            "    aq_url = f'https://air-quality-api.open-meteo.com/v1/air-quality?latitude={lat}&longitude={lon}&current=us_aqi,pm10,pm2_5'\n" +
            "    with urllib.request.urlopen(aq_url, timeout=6) as r:\n" +
            "        aq = json.loads(r.read().decode())\n" +
            "    kp_val = 2.0\n" +
            "    try:\n" +
            "        with urllib.request.urlopen('https://services.swpc.noaa.gov/products/noaa-planetary-k-index.json', timeout=4) as r:\n" +
            "            kp_rows = json.loads(r.read().decode())\n" +
            "            if len(kp_rows) > 1: kp_val = float(kp_rows[-1][1])\n" +
            "    except Exception:\n" +
            "        pass\n" +
            "    cur, hr, dy = w['current'], w['hourly'], w['daily']\n" +
            "    now_iso = cur['time'][:13] + ':00'\n" +
            "    idx = hr['time'].index(now_iso) if now_iso in hr['time'] else 24\n" +
            "    temp_now = round(cur['temperature_2m'])\n" +
            "    temp_yest = round(hr['temperature_2m'][max(0, idx - 24)])\n" +
            "    delta = temp_now - temp_yest\n" +
            "    p_now = cur['surface_pressure']\n" +
            "    p_3h = hr['surface_pressure'][max(0, idx - 3)]\n" +
            "    p_mm = round(p_now * 0.750062)\n" +
            "    p_tr = '↗' if (p_now - p_3h) > 1.2 else ('↘' if (p_now - p_3h) < -1.2 else '→')\n" +
            "    pts = []\n" +
            "    for step in (0, 3, 6, 9, 12):\n" +
            "        k = min(len(hr['time'])-1, idx + step)\n" +
            "        pts.append({'hr': hr['time'][k][-5:], 'temp': round(hr['temperature_2m'][k]), 'rain': int(hr['precipitation_probability'][k] or 0)})\n" +
            "    rbars = [int(hr['precipitation_probability'][min(len(hr['time'])-1, idx + s)] or 0) for s in range(8)]\n" +
            "    days_out = []\n" +
            "    wd_names = ['MON','TUE','WED','THU','FRI','SAT','SUN']\n" +
            "    for d_i in range(1, 4):\n" +
            "        dt_obj = datetime.strptime(dy['time'][d_i], '%Y-%m-%d')\n" +
            "        _, ic = wmo_info(dy['weather_code'][d_i])\n" +
            "        days_out.append({'day': wd_names[dt_obj.weekday()], 'hi': round(dy['temperature_2m_max'][d_i]), 'lo': round(dy['temperature_2m_min'][d_i]), 'icon': ic})\n" +
            "    sr_str, ss_str = dy['sunrise'][1][-5:], dy['sunset'][1][-5:]\n" +
            "    dl_today, dl_yest = dy['daylight_duration'][1], dy['daylight_duration'][0]\n" +
            "    dl_diff_m = round((dl_today - dl_yest) / 60)\n" +
            "    dl_h, dl_m = int(dl_today // 3600), int((dl_today % 3600) // 60)\n" +
            "    dl_len = f'{dl_h}h {dl_m:02d}m ({dl_diff_m:+d}m today)'\n" +
            "    sr_dt = datetime.strptime(dy['sunrise'][1], '%Y-%m-%dT%H:%M')\n" +
            "    ss_dt = datetime.strptime(dy['sunset'][1], '%Y-%m-%dT%H:%M')\n" +
            "    now_dt = datetime.strptime(cur['time'], '%Y-%m-%dT%H:%M')\n" +
            "    if now_dt < sr_dt:\n" +
            "        prog, sun_cd = 0.0, f'Sunrise at {sr_str}'\n" +
            "    elif now_dt > ss_dt:\n" +
            "        prog, sun_cd = 1.0, f'Sunrise at {dy[\"sunrise\"][2][-5:]}'\n" +
            "    else:\n" +
            "        prog = (now_dt - sr_dt).total_seconds() / max(1, (ss_dt - sr_dt).total_seconds())\n" +
            "        rem_m = int((ss_dt - now_dt).total_seconds() // 60)\n" +
            "        sun_cd = f'Sunset in {rem_m//60}h {rem_m%60:02d}m'\n" +
            "    cname, _ = wmo_info(cur['weather_code'])\n" +
            "    return {\n" +
            "        'offline': False, 'updated': datetime.now().strftime('%H:%M'),\n" +
            "        'temp': temp_now, 'cond': cname, 'code': cur['weather_code'], 'isDay': cur['is_day'] == 1,\n" +
            "        'rain': int(hr['precipitation_probability'][idx] or 0), 'delta': delta,\n" +
            "        'hum': int(cur['relative_humidity_2m']), 'dew': round(hr['dew_point_2m'][idx]),\n" +
            "        'press': p_mm, 'pressTrend': p_tr, 'uv': round(hr['uv_index'][idx] or 0),\n" +
            "        'wind': round(cur['wind_speed_10m'] / 3.6, 1), 'gusts': round(cur['wind_gusts_10m'] / 3.6),\n" +
            "        'windArrow': deg_arrow(cur['wind_direction_10m']),\n" +
            "        'aqi': int(aq['current'].get('us_aqi') or 35),\n" +
            "        'pm25': round(aq['current'].get('pm2_5') or 8.0, 1),\n" +
            "        'pm10': round(aq['current'].get('pm10') or 15.0, 1),\n" +
            "        'kp': round(kp_val, 1),\n" +
            "        'sunrise': sr_str, 'sunset': ss_str, 'sunCd': sun_cd, 'dlProg': round(prog, 3), 'dlLen': dl_len,\n" +
            "        'hourly': pts, 'rainBars': rbars, 'days3': days_out\n" +
            "    }\n" +
            "def fetch_wttr():\n" +
            "    req = urllib.request.Request(f'https://wttr.in/{lat},{lon}?format=j1', headers={'User-Agent': 'curl/8.0'})\n" +
            "    with urllib.request.urlopen(req, timeout=6) as r:\n" +
            "        j = json.loads(r.read().decode())\n" +
            "    cc = j['current_condition'][0]\n" +
            "    w_days = j['weather'][:3]\n" +
            "    wd_names = ['MON','TUE','WED','THU','FRI','SAT','SUN']\n" +
            "    days_out = []\n" +
            "    for d in w_days:\n" +
            "        dt_obj = datetime.strptime(d['date'], '%Y-%m-%d')\n" +
            "        days_out.append({'day': wd_names[dt_obj.weekday()], 'hi': int(d['maxtempC']), 'lo': int(d['mintempC']), 'icon': '󰖕'})\n" +
            "    pts = []\n" +
            "    rbars = []\n" +
            "    for h in w_days[0]['hourly'][:5]:\n" +
            "        hh = int(h['time']) // 100\n" +
            "        pts.append({'hr': f'{hh:02d}:00', 'temp': int(h['tempC']), 'rain': int(h.get('chanceofrain', 0))})\n" +
            "    for h in w_days[0]['hourly'][:8]:\n" +
            "        rbars.append(int(h.get('chanceofrain', 0)))\n" +
            "    desc = cc['weatherDesc'][0]['value'].split()[0]\n" +
            "    t_now = int(cc['temp_C'])\n" +
            "    hum = int(cc['humidity'])\n" +
            "    dew = round(t_now - ((100 - hum) / 5.0))\n" +
            "    hr_now = datetime.now().hour\n" +
            "    return {\n" +
            "        'offline': False, 'updated': datetime.now().strftime('%H:%M'),\n" +
            "        'temp': t_now, 'cond': desc, 'code': 1, 'isDay': 6 <= hr_now < 19,\n" +
            "        'rain': rbars[0] if rbars else 0, 'delta': 0,\n" +
            "        'hum': hum, 'dew': dew,\n" +
            "        'press': round(float(cc['pressure']) * 0.750062), 'pressTrend': '→', 'uv': int(cc.get('uvIndex', 2)),\n" +
            "        'wind': round(float(cc['windspeedKmph']) / 3.6, 1), 'gusts': round(float(cc['windspeedKmph']) / 3.0),\n" +
            "        'windArrow': deg_arrow(cc.get('winddirDegree', 0)),\n" +
            "        'aqi': 35, 'pm25': 8.0, 'pm10': 15.0, 'kp': 2.0,\n" +
            "        'sunrise': w_days[0]['astronomy'][0]['sunrise'][:5], 'sunset': w_days[0]['astronomy'][0]['sunset'][:5],\n" +
            "        'sunCd': 'wttr.in live', 'dlProg': 0.5, 'dlLen': 'wttr.in source',\n" +
            "        'hourly': pts, 'rainBars': rbars, 'days3': days_out\n" +
            "    }\n" +
            "try:\n" +
            "    if prov == 'wttr.in':\n" +
            "        try:\n" +
            "            out = fetch_wttr()\n" +
            "        except Exception:\n" +
            "            out = fetch_open_meteo()\n" +
            "    elif prov == 'ECMWF-HiRes':\n" +
            "        out = fetch_open_meteo('&models=ecmwf_ifs025')\n" +
            "    else:\n" +
            "        try:\n" +
            "            out = fetch_open_meteo()\n" +
            "        except Exception:\n" +
            "            out = fetch_wttr()\n" +
            "    open(cache_path, 'w').write(json.dumps(out))\n" +
            "    print(json.dumps(out))\n" +
            "except Exception:\n" +
            "    if os.path.exists(cache_path):\n" +
            "        d = json.loads(open(cache_path).read())\n" +
            "        d['offline'] = True\n" +
            "        print(json.dumps(d))\n" +
            "    else:\n" +
            "        print(json.dumps({'offline': True}))\n",
            String(root.lat), String(root.lon), weatherFetchProc.provider
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                root.isRefreshing = false;
                try {
                    let d = JSON.parse(text);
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
                    if (d.dlProg !== undefined) root.daylightProgress = d.dlProg;
                    if (d.dlLen) root.daylightLengthText = d.dlLen;
                    if (Array.isArray(d.hourly) && d.hourly.length > 0) root.hourlyPoints = d.hourly;
                    if (Array.isArray(d.rainBars) && d.rainBars.length > 0) root.rainBars8 = d.rainBars;
                    if (Array.isArray(d.days3) && d.days3.length > 0) root.forecast3Days = d.days3;
                } catch (e) {}
            }
        }
    }

    // Обновление каждые 20 минут
    Timer {
        interval: 1200000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refreshAllWeather()
    }

    // =========================================================================
    // КОМПАКТНЫЙ ВИД («СУХО / ЗОНТ» + AQI БЕЙДЖ + ФАЗА ЛУНЫ НОЧЬЮ)
    // =========================================================================
    property Component compactView: Row {
        spacing: 6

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
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 4
            spacing: 5

            // =================================================================
            // РЯД 1: АНИМИРОВАННАЯ ИКОНКА + ТЕМПЕРАТУРА + ДЕЛЬТА + AQI + 3 ДНЯ
            // =================================================================
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Item {
                    Layout.preferredWidth: 38
                    Layout.preferredHeight: 38

                    Rectangle {
                        anchors.fill: parent
                        radius: 10
                        color: Theme.bgElevated
                        border.width: 1
                        border.color: root.dustSmogAlert ? "#F43F5E" : Theme.borderDefault

                        Text {
                            id: animWeatherGlyph
                            anchors.centerIn: parent
                            text: root.isNightTime ? root.moonPhase.icon : (root.weatherCode === 0 ? "󰖙" : (root.rainChanceNow >= 40 ? "󰖗" : "󰖕"))
                            font.family: Theme.fontMono
                            font.pixelSize: 20
                            color: root.isNightTime ? "#93C5FD" : (root.weatherCode === 0 ? "#FBBF24" : Theme.accentPrimary)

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
                                model: root.rainBars8
                                delegate: Rectangle {
                                    anchors.bottom: parent.bottom
                                    width: 2.5
                                    height: Math.max(2, 12 * (modelData / 100.0))
                                    radius: 1
                                    color: modelData >= 30 ? "#38BDF8" : Theme.matrixOff
                                }
                            }
                        }
                    }
                }

                Row {
                    spacing: 4
                    Repeater {
                        model: root.forecast3Days
                        delegate: Rectangle {
                            width: 34
                            height: 40
                            radius: 6
                            color: Theme.bgElevated
                            border.width: 1
                            border.color: Theme.borderDefault

                            Column {
                                anchors.centerIn: parent
                                spacing: 1
                                Text { anchors.horizontalCenter: parent.horizontalCenter; text: modelData.day; font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true; color: Theme.textSecondary }
                                Text { anchors.horizontalCenter: parent.horizontalCenter; text: modelData.icon; font.family: Theme.fontMono; font.pixelSize: 10; color: Theme.accentPrimary }
                                Text { anchors.horizontalCenter: parent.horizontalCenter; text: modelData.hi + "°"; font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true; color: Theme.textPrimary }
                            }
                        }
                    }
                }

                Rectangle {
                    Layout.preferredWidth: 28
                    Layout.preferredHeight: 40
                    radius: 7
                    color: Theme.bgElevated
                    border.width: 1
                    border.color: Theme.borderDefault

                    Text {
                        id: refreshGlyph
                        anchors.centerIn: parent
                        text: "󰑐"
                        font.family: Theme.fontMono
                        font.pixelSize: 13
                        color: Theme.accentPrimary

                        RotationAnimator on rotation {
                            running: root.isRefreshing
                            from: 0; to: 360; duration: 800; loops: Animation.Infinite
                        }
                    }

                    MouseArea {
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
                    Layout.fillWidth: true; Layout.preferredHeight: 19; radius: 5
                    color: Theme.bgElevated; border.width: 1; border.color: Theme.borderDefault
                    Text {
                        anchors.centerIn: parent
                        text: "󰖎 " + root.humidity + "% • DEW " + root.dewPoint + "°"
                        font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true; color: Theme.textPrimary
                    }
                }

                Rectangle {
                    Layout.fillWidth: true; Layout.preferredHeight: 19; radius: 5
                    color: Theme.bgElevated; border.width: 1; border.color: Theme.borderDefault
                    Text {
                        anchors.centerIn: parent
                        text: root.pressureMmHg + "mmHg " + root.pressureTrend
                        font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true; color: Theme.textPrimary
                    }
                }

                Rectangle {
                    Layout.fillWidth: true; Layout.preferredHeight: 19; radius: 5
                    color: Theme.bgElevated; border.width: 1; border.color: root.windGusts >= 12 ? "#F59E0B" : Theme.borderDefault
                    Text {
                        anchors.centerIn: parent
                        text: "󰖝 " + root.windSpeed + "m/s " + root.windArrow
                        font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true; color: Theme.textPrimary
                    }
                }

                Rectangle {
                    Layout.preferredWidth: 56; Layout.preferredHeight: 19; radius: 5
                    color: Theme.bgElevated; border.width: 1; border.color: (!root.isNightTime && root.uvIndex >= 6) ? "#F59E0B" : Theme.borderDefault
                    Text {
                        anchors.centerIn: parent
                        text: root.isNightTime ? (root.moonPhase.icon + " " + root.moonPhase.illum) : ("UV " + root.uvIndex)
                        font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true
                        color: (!root.isNightTime && root.uvIndex >= 6) ? "#FCD34D" : Theme.accentPrimary
                    }
                }

                Rectangle {
                    Layout.preferredWidth: 44; Layout.preferredHeight: 19; radius: 5
                    color: Theme.bgElevated; border.width: 1; border.color: root.kpIndex >= 5 ? "#F43F5E" : Theme.borderDefault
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
                spacing: 6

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
                        Layout.preferredHeight: 6

                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width
                            height: 2
                            radius: 1
                            color: Theme.bgElevated

                            Rectangle {
                                width: parent.width * root.daylightProgress
                                height: parent.height
                                radius: 1
                                color: "#FBBF24"
                            }
                        }

                        Rectangle {
                            x: Math.max(0, Math.min(parent.width - width, parent.width * root.daylightProgress - width / 2))
                            anchors.verticalCenter: parent.verticalCenter
                            width: 6
                            height: 6
                            radius: 3
                            color: "#FBBF24"
                            border.width: 1
                            border.color: Theme.bgBase
                        }
                    }
                }

                Rectangle {
                    Layout.preferredHeight: 18
                    Layout.preferredWidth: chartBtnTxt.implicitWidth + 10
                    radius: 5
                    color: root.showHourlyChart ? Theme.accentPrimary : Theme.bgElevated
                    border.width: 1
                    border.color: Theme.accentPrimary

                    Text {
                        id: chartBtnTxt
                        anchors.centerIn: parent
                        text: root.showHourlyChart ? "HIDE 12H" : "12H CURVE"
                        font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true
                        color: root.showHourlyChart ? Theme.bgBase : Theme.accentPrimary
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.showHourlyChart = !root.showHourlyChart
                    }
                }
            }

            // =================================================================
            // ВЫДВИЖНОЙ БЛОК: ПОЧАСОВОЙ СПАРКЛАЙН НА 12 ЧАСОВ С ОПОРНЫМИ ТОЧКАМИ
            // =================================================================
            Rectangle {
                visible: root.showHourlyChart
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: 7
                color: Theme.bgElevated
                border.width: 1
                border.color: Theme.borderDefault

                Canvas {
                    id: hourlyCurveCanvas
                    anchors.fill: parent
                    anchors.margins: 6
                    property var pts: root.hourlyPoints
                    onPtsChanged: if (visible) requestPaint()
                    onVisibleChanged: if (visible) requestPaint()

                    onPaint: {
                        let ctx = getContext("2d");
                        ctx.clearRect(0, 0, width, height);
                        if (!pts || pts.length < 2) return;

                        let minT = 999, maxT = -999;
                        for (let i = 0; i < pts.length; i++) {
                            if (pts[i].temp < minT) minT = pts[i].temp;
                            if (pts[i].temp > maxT) maxT = pts[i].temp;
                        }
                        let span = Math.max(2, maxT - minT);

                        let padX = 22;
                        let usableW = width - padX * 2;
                        let coords = [];

                        for (let j = 0; j < pts.length; j++) {
                            let x = padX + (j / (pts.length - 1)) * usableW;
                            let norm = (pts[j].temp - minT) / span;
                            let y = (height - 12) - norm * (height - 22);
                            coords.push({ x: x, y: y, hr: pts[j].hr, temp: pts[j].temp });
                        }

                        ctx.strokeStyle = Theme.accentPrimary;
                        ctx.lineWidth = 2;
                        ctx.beginPath();
                        for (let k = 0; k < coords.length; k++) {
                            if (k === 0) ctx.moveTo(coords[k].x, coords[k].y);
                            else ctx.lineTo(coords[k].x, coords[k].y);
                        }
                        ctx.stroke();

                        ctx.font = "bold 8px monospace";
                        ctx.textAlign = "center";
                        for (let m = 0; m < coords.length; m++) {
                            let c = coords[m];
                            ctx.fillStyle = Theme.accentPrimary;
                            ctx.beginPath();
                            ctx.arc(c.x, c.y, 2.5, 0, Math.PI * 2);
                            ctx.fill();

                            ctx.fillStyle = Theme.textPrimary;
                            ctx.fillText(c.temp + "°", c.x, Math.max(8, c.y - 5));

                            ctx.fillStyle = Theme.textSecondary;
                            ctx.fillText(c.hr, c.x, height - 1);
                        }
                    }
                }
            }
        }
    }
}