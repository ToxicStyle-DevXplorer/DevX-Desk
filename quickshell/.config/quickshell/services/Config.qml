pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: config

    readonly property string configPath: Quickshell.env("HOME") + "/.config/quickshell/island.json"

    // --- 1. DEVX (репозитории, отслеживаемые локальные порты, туннель) ---
    property var devRepos: [
        Quickshell.env("HOME") + "/.config/quickshell"
    ]
    property var devWatchPorts: ["3000", "3001", "4200", "5173", "5432", "6379", "8000", "8080", "8888"]
    property int devTunnelPort: 3000

    // --- 2. WEATHER (координаты, название города, провайдер по умолчанию) ---
    property real weatherLat: 41.2995
    property real weatherLon: 69.2401
    property string weatherCity: "Tashkent"
    property int weatherDefaultProvider: 0 // 0: Open-Meteo, 1: wttr.in, 2: ECMWF-HiRes

    // --- 3. NETWORK (прокси, DNS, VPN, captive portal, hotspot) ---
    property string httpProxyHost: "127.0.0.1"
    property int httpProxyPort: 2080
    property string socksProxyHost: "127.0.0.1"
    property int socksProxyPort: 1080
    property string fallbackCountry: "US"
    property string portalCheckUrl: "http://nmcheck.gnome.org/check_network_status.txt"
    readonly property string secretHelperPath: Quickshell.env("HOME") + "/.config/quickshell/scripts/secret_helper"
    property string hotspotSsid: "DevX-Hotspot"
    property string hotspotDefaultPass: ""
    property bool hotspotKeyringLocked: false
    property string _pendingHotspotPass: ""
    property var enterpriseSsidKeywords: ["eduroam", "enterprise"]

    // --- 4. SYSTEM (пороги батареи и утилит) ---
    property int batteryConservationThreshold: 75
    property int batteryLowAlertPercent: 25

    property bool loaded: false

    function defaultPayload() {
        return {
            devx: {
                repos: [
                    Quickshell.env("HOME") + "/.config/quickshell"
                ],
                watchPorts: ["3000", "3001", "4200", "5173", "5432", "6379", "8000", "8080", "8888"],
                tunnelPort: 3000
            },
            weather: {
                lat: 41.2995,
                lon: 69.2401,
                city: "Tashkent",
                defaultProvider: 0
            },
            network: {
                httpProxyHost: "127.0.0.1",
                httpProxyPort: 2080,
                socksProxyHost: "127.0.0.1",
                socksProxyPort: 1080,
                fallbackCountry: "US",
                portalCheckUrl: "http://nmcheck.gnome.org/check_network_status.txt",
                hotspotSsid: "DevX-Hotspot",
                hotspotDefaultPass: "",
                enterpriseSsidKeywords: ["eduroam", "enterprise"]
            },
            system: {
                batteryConservationThreshold: 75,
                batteryLowAlertPercent: 25
            }
        };
    }

    function applyJson(rawText) {
        try {
            let d = JSON.parse(rawText);
            if (!d || typeof d !== "object") return;

            if (d.devx) {
                if (Array.isArray(d.devx.repos) && d.devx.repos.length > 0) {
                    config.devRepos = d.devx.repos.map(p => String(p).replace(/^~(?=\/|$)/, Quickshell.env("HOME")));
                }
                if (Array.isArray(d.devx.watchPorts) && d.devx.watchPorts.length > 0) {
                    config.devWatchPorts = d.devx.watchPorts.map(p => String(p));
                }
                if (typeof d.devx.tunnelPort === "number") {
                    config.devTunnelPort = Math.max(1, Math.min(65535, Math.floor(d.devx.tunnelPort)));
                }
            }

            if (d.weather) {
                if (typeof d.weather.lat === "number") config.weatherLat = d.weather.lat;
                if (typeof d.weather.lon === "number") config.weatherLon = d.weather.lon;
                if (typeof d.weather.city === "string" && d.weather.city.length > 0) config.weatherCity = d.weather.city;
                if (typeof d.weather.defaultProvider === "number") {
                    config.weatherDefaultProvider = Math.max(0, Math.min(2, Math.floor(d.weather.defaultProvider)));
                }
            }

            if (d.network) {
                if (typeof d.network.httpProxyHost === "string") config.httpProxyHost = d.network.httpProxyHost;
                if (typeof d.network.httpProxyPort === "number") config.httpProxyPort = d.network.httpProxyPort;
                if (typeof d.network.socksProxyHost === "string") config.socksProxyHost = d.network.socksProxyHost;
                if (typeof d.network.socksProxyPort === "number") config.socksProxyPort = d.network.socksProxyPort;
                if (typeof d.network.fallbackCountry === "string") config.fallbackCountry = d.network.fallbackCountry;
                if (typeof d.network.portalCheckUrl === "string") config.portalCheckUrl = d.network.portalCheckUrl;
                if (typeof d.network.hotspotSsid === "string") config.hotspotSsid = d.network.hotspotSsid;
                if (typeof d.network.hotspotDefaultPass === "string") config.hotspotDefaultPass = d.network.hotspotDefaultPass;
                if (Array.isArray(d.network.enterpriseSsidKeywords)) {
                    config.enterpriseSsidKeywords = d.network.enterpriseSsidKeywords.map(k => String(k).toLowerCase());
                }
            }

            if (d.system) {
                if (typeof d.system.batteryConservationThreshold === "number") {
                    config.batteryConservationThreshold = Math.max(50, Math.min(100, Math.floor(d.system.batteryConservationThreshold)));
                }
                if (typeof d.system.batteryLowAlertPercent === "number") {
                    config.batteryLowAlertPercent = Math.max(5, Math.min(50, Math.floor(d.system.batteryLowAlertPercent)));
                }
            }
        } catch (e) {
            console.warn("Config.qml parse error:", e);
        }
    }

    function loadHotspotPassFromKeyring() {
        if (!hotspotKeyringGetProc.running) {
            hotspotKeyringGetProc.command = [config.secretHelperPath, "--get", "devx-network", "hotspot-pass"];
            hotspotKeyringGetProc.running = true;
        }
    }

    function saveHotspotPassToKeyring(pass) {
        const clean = String(pass || "").trim();
        if (clean === "") return;
        config.hotspotDefaultPass = clean;
        config._pendingHotspotPass = clean + "\n";
        if (hotspotKeyringSetProc.running) hotspotKeyringSetProc.running = false;
        hotspotKeyringSetProc.command = [config.secretHelperPath, "--set-stdin", "devx-network", "hotspot-pass"];
        hotspotKeyringSetProc.stdinEnabled = true;
        hotspotKeyringSetProc.running = true;
    }

    Process {
        id: hotspotKeyringGetProc
        stdout: StdioCollector {
            onStreamFinished: {
                const raw = (text || "").trim();
                if (!raw || raw.startsWith("{")) {
                    config.hotspotKeyringLocked = true;
                    return;
                }
                config.hotspotDefaultPass = raw;
                config.hotspotKeyringLocked = false;
            }
        }
    }

    Process {
        id: hotspotKeyringSetProc
        stdinEnabled: true
        onStarted: {
            if (config._pendingHotspotPass !== "") {
                write(config._pendingHotspotPass);
                config._pendingHotspotPass = "";
            }
            stdinEnabled = false;
        }
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const r = JSON.parse((text || "").trim() || "{}");
                    config.hotspotKeyringLocked = !r.ok;
                } catch (e) {}
            }
        }
    }

    function writeDefaultConfig() {
        configFile.setText(JSON.stringify(defaultPayload(), null, 2) + "\n");
    }

    FileView {
        id: configFile
        path: config.configPath
        blockLoading: false
        watchChanges: true

        onFileChanged: reload()

        onLoaded: {
            config.applyJson(text());
            config.loaded = true;
            if (config.hotspotDefaultPass === "" || config.hotspotDefaultPass === "devx2026") {
                config.hotspotDefaultPass = "";
                config.loadHotspotPassFromKeyring();
            }
        }

        onLoadFailed: {
            config.writeDefaultConfig();
            config.loaded = true;
            config.loadHotspotPassFromKeyring();
        }
    }
}