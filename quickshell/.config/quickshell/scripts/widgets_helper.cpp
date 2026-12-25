#include <algorithm>
#include <cerrno>
#include <chrono>
#include <cmath>
#include <csignal>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <ctime>
#include <fcntl.h>
#include <filesystem>
#include <fstream>
#include <iostream>
#include <nlohmann/json.hpp>
#include <poll.h>
#include <pwd.h>
#include <sstream>
#include <string>
#include <string_view>
#include <sys/file.h>
#include <sys/socket.h>
#include <sys/stat.h>
#include <sys/statvfs.h>
#include <sys/types.h>
#include <sys/un.h>
#include <sys/wait.h>
#include <unistd.h>
#include <unordered_map>
#include <unordered_set>
#include <vector>

namespace fs = std::filesystem;
using json = nlohmann::json;

namespace {

std::string trim(std::string_view sv) {
    size_t s = 0;
    while (s < sv.size() && (sv[s] == ' ' || sv[s] == '\t' || sv[s] == '\r' || sv[s] == '\n')) ++s;
    size_t e = sv.size();
    while (e > s && (sv[e - 1] == ' ' || sv[e - 1] == '\t' || sv[e - 1] == '\r' || sv[e - 1] == '\n')) --e;
    return std::string(sv.substr(s, e - s));
}

std::string to_lower(std::string_view sv) {
    std::string out(sv);
    std::transform(out.begin(), out.end(), out.begin(), [](unsigned char c) { return static_cast<char>(std::tolower(c)); });
    return out;
}

std::string get_home() {
    if (const char* h = std::getenv("HOME"); h && *h) return std::string(h);
    if (struct passwd* pw = getpwuid(getuid()); pw && pw->pw_dir) return std::string(pw->pw_dir);
    return "/tmp";
}

std::string read_file_raw(const fs::path& p) {
    std::ifstream f(p);
    if (!f) return {};
    return std::string((std::istreambuf_iterator<char>(f)), std::istreambuf_iterator<char>());
}

std::string read_file_trimmed(const fs::path& p) {
    return trim(read_file_raw(p));
}

bool which_exists(std::string_view exe) {
    if (exe.empty()) return false;
    if (exe.find('/') != std::string_view::npos) {
        std::string s(exe);
        return ::access(s.c_str(), X_OK) == 0;
    }
    const char* path_env = std::getenv("PATH");
    if (!path_env) return false;
    std::string_view paths(path_env);
    std::string cand;
    size_t pos = 0;
    while (pos <= paths.size()) {
        size_t next = paths.find(':', pos);
        std::string_view dir = (next == std::string_view::npos) ? paths.substr(pos) : paths.substr(pos, next - pos);
        if (!dir.empty()) {
            cand.assign(dir);
            if (cand.back() != '/') cand.push_back('/');
            cand.append(exe);
            if (::access(cand.c_str(), X_OK) == 0) return true;
        }
        if (next == std::string_view::npos) break;
        pos = next + 1;
    }
    return false;
}

struct CmdResult {
    int exit_code = -1;
    std::string out;
};

CmdResult run_cmd(const std::vector<std::string>& args, int timeout_ms) {
    CmdResult res;
    if (args.empty()) return res;
    int pipefd[2] = {-1, -1};
    if (::pipe2(pipefd, O_CLOEXEC) != 0) return res;

    pid_t pid = ::fork();
    if (pid < 0) {
        ::close(pipefd[0]);
        ::close(pipefd[1]);
        return res;
    }
    if (pid == 0) {
        ::setpgid(0, 0);
        int dn = ::open("/dev/null", O_RDWR);
        if (dn >= 0) {
            ::dup2(dn, STDIN_FILENO);
            ::dup2(dn, STDERR_FILENO);
            if (dn > 2) ::close(dn);
        }
        ::dup2(pipefd[1], STDOUT_FILENO);
        ::close(pipefd[0]);
        ::close(pipefd[1]);
        std::vector<char*> argv;
        argv.reserve(args.size() + 1);
        for (const auto& a : args) argv.push_back(const_cast<char*>(a.c_str()));
        argv.push_back(nullptr);
        ::execvp(argv[0], argv.data());
        _exit(127);
    }

    ::close(pipefd[1]);
    ::fcntl(pipefd[0], F_SETFL, O_NONBLOCK);
    auto start_tp = std::chrono::steady_clock::now();
    bool timed_out = false;
    char buf[4096];

    while (true) {
        auto elapsed = std::chrono::duration_cast<std::chrono::milliseconds>(
            std::chrono::steady_clock::now() - start_tp).count();
        int remain = timeout_ms - static_cast<int>(elapsed);
        if (remain <= 0) { timed_out = true; break; }
        struct pollfd pfd { pipefd[0], POLLIN, 0 };
        int pr = ::poll(&pfd, 1, remain);
        if (pr > 0) {
            ssize_t n = ::read(pipefd[0], buf, sizeof(buf));
            if (n > 0) res.out.append(buf, static_cast<size_t>(n));
            else if (n == 0) break;
            else if (errno != EAGAIN && errno != EINTR) break;
        } else if (pr == 0) {
            timed_out = true;
            break;
        } else if (errno != EINTR) {
            break;
        }
    }
    ::close(pipefd[0]);

    if (timed_out) {
        ::kill(-pid, SIGKILL);
        ::kill(pid, SIGKILL);
    }
    int st = 0;
    while (::waitpid(pid, &st, 0) < 0 && errno == EINTR) {}
    if (!timed_out && WIFEXITED(st)) res.exit_code = WEXITSTATUS(st);
    return res;
}

struct FileLock {
    int fd = -1;
    explicit FileLock(const fs::path& target) {
        std::error_code ec;
        if (target.has_parent_path()) fs::create_directories(target.parent_path(), ec);
        std::string lp = target.string() + ".lock";
        fd = ::open(lp.c_str(), O_CREAT | O_RDWR | O_CLOEXEC, 0600);
        if (fd >= 0) ::flock(fd, LOCK_EX);
    }
    ~FileLock() {
        if (fd >= 0) {
            ::flock(fd, LOCK_UN);
            ::close(fd);
        }
    }
};

bool atomic_write_raw(const fs::path& target, std::string_view payload) {
    std::error_code ec;
    if (target.has_parent_path()) fs::create_directories(target.parent_path(), ec);
    fs::path tmp = target;
    tmp += ".tmp." + std::to_string(getpid());

    int fd = ::open(tmp.c_str(), O_WRONLY | O_CREAT | O_TRUNC | O_CLOEXEC, 0600);
    if (fd < 0) return false;
    const char* p = payload.data();
    size_t left = payload.size();
    while (left > 0) {
        ssize_t n = ::write(fd, p, left);
        if (n < 0) {
            if (errno == EINTR) continue;
            ::close(fd);
            ::unlink(tmp.c_str());
            return false;
        }
        p += n;
        left -= static_cast<size_t>(n);
    }
    ::close(fd);
    fs::rename(tmp, target, ec);
    if (ec) {
        ::unlink(tmp.c_str());
        return false;
    }
    return true;
}

bool atomic_write_json(const fs::path& target, const json& data, int indent = 2) {
    std::string payload = (indent >= 0 ? data.dump(indent) : data.dump()) + "\n";
    return atomic_write_raw(target, payload);
}

std::string query_hypr_socket(std::string_view cmd) {
    const char* sig = std::getenv("HYPRLAND_INSTANCE_SIGNATURE");
    if (!sig || !*sig) return {};
    std::vector<std::string> cands;
    if (const char* xdg = std::getenv("XDG_RUNTIME_DIR"); xdg && *xdg) {
        cands.push_back(std::string(xdg) + "/hypr/" + sig + "/.socket.sock");
    }
    cands.push_back(std::string("/tmp/hypr/") + sig + "/.socket.sock");

    for (const auto& sp : cands) {
        if (sp.size() >= sizeof(sockaddr_un::sun_path)) continue;
        int fd = ::socket(AF_UNIX, SOCK_STREAM | SOCK_CLOEXEC, 0);
        if (fd < 0) continue;
        struct sockaddr_un addr {};
        addr.sun_family = AF_UNIX;
        std::strncpy(addr.sun_path, sp.c_str(), sizeof(addr.sun_path) - 1);
        if (::connect(fd, reinterpret_cast<struct sockaddr*>(&addr), sizeof(addr)) == 0) {
            if (::send(fd, cmd.data(), cmd.size(), MSG_NOSIGNAL) > 0) {
                std::string out;
                out.reserve(4096);
                char buf[4096];
                struct pollfd pf { fd, POLLIN, 0 };
                while (::poll(&pf, 1, 250) > 0) {
                    ssize_t n = ::read(fd, buf, sizeof(buf));
                    if (n > 0) out.append(buf, static_cast<size_t>(n));
                    else break;
                }
                ::close(fd);
                return out;
            }
        }
        ::close(fd);
    }
    return {};
}

fs::path config_path() { return fs::path(get_home()) / ".config/quickshell/widgets.json"; }
fs::path screentime_path() { return fs::path(get_home()) / ".config/quickshell/screentime.json"; }
fs::path reminders_path() { return fs::path(get_home()) / ".config/quickshell/reminders.json"; }

json default_widgets() {
    return json::array({
        {
            {"id", "w_battery_1"}, {"type", "battery"}, {"size", "2x2"},
            {"x", 48}, {"y", 48}, {"styleMode", "auto"}, {"opacity", 0.92}, {"imagePath", ""}
        }
    });
}

json default_reminders() {
    return json::array({
        {{"id", "r1"}, {"title", "Домашняя работа"}, {"time", "Сегодня, 18:00"}, {"done", false}},
        {{"id", "r2"}, {"title", "Тренировка"}, {"time", "Завтра, 14:00"}, {"done", false}},
        {{"id", "r3"}, {"title", "Купить билеты"}, {"time", "Завтра, 19:00"}, {"done", false}}
    });
}

json load_config() {
    std::ifstream f(config_path());
    if (f) {
        auto data = json::parse(f, nullptr, false);
        if (data.is_object()) {
            if (data.contains("widgets") && data["widgets"].is_array()) {
                return {{"editMode", data.value("editMode", false)}, {"widgets", data["widgets"]}};
            }
            if (data.contains("batteryCircles") && data["batteryCircles"].is_object()) {
                const auto& bc = data["batteryCircles"];
                json w = {
                    {"id", "w_battery_1"}, {"type", "battery"},
                    {"size", bc.value("size", "2x2")}, {"x", bc.value("x", 48)}, {"y", bc.value("y", 48)},
                    {"styleMode", bc.value("styleMode", "auto")}, {"opacity", bc.value("opacity", 0.92)}, {"imagePath", ""}
                };
                return {{"editMode", bc.value("editMode", false)}, {"widgets", bc.value("enabled", true) ? json::array({w}) : json::array()}};
            }
        }
    }
    return {{"editMode", false}, {"widgets", default_widgets()}};
}

json load_reminders() {
    std::ifstream f(reminders_path());
    if (f) {
        auto data = json::parse(f, nullptr, false);
        if (data.is_array()) return data;
    }
    return default_reminders();
}

bool contains_any(std::string_view s, std::initializer_list<std::string_view> keys) {
    for (auto k : keys) if (s.find(k) != std::string_view::npos) return true;
    return false;
}

std::string guess_type(const std::string& name, const std::string& kind = "", const std::string& icon = "") {
    std::string s = to_lower(name + " " + kind + " " + icon);
    if (contains_any(s, {"bud", "airpod", "tws", "freebud", "galaxy buds", "earbud"})) return "buds";
    if (contains_any(s, {"headphone", "headset", "audio-head", "wh-", "xm4", "xm5", "qc", "jbl", "sony", "bose"})) return "headphones";
    if (contains_any(s, {"mouse", "input-mouse", "mx master", "viper", "g pro", "deathadder", "basilisk", "lift", "pebble"})) return "mouse";
    if (contains_any(s, {"keyboard", "input-keyboard", "keychron", "kbd", "mx keys"})) return "keyboard";
    if (contains_any(s, {"watch", "wear", "garmin"})) return "watch";
    if (contains_any(s, {"band", "fit", "mi band", "ring"})) return "band";
    if (contains_any(s, {"phone", "pixel", "galaxy s", "galaxy a", "iphone", "oneplus", "xiaomi", "android"})) return "phone";
    if (contains_any(s, {"gamepad", "controller", "dualsense", "xbox", "input-gaming"})) return "gamepad";
    if (contains_any(s, {"bat", "laptop", "notebook", "battery"})) return "laptop";
    return "device";
}

json get_devices_native() {
    json devices = json::array();
    std::unordered_set<std::string> seen;

    std::error_code ec;
    fs::path ps_dir("/sys/class/power_supply");
    if (fs::is_directory(ps_dir, ec)) {
        std::vector<fs::path> entries;
        for (const auto& e : fs::directory_iterator(ps_dir, ec)) entries.push_back(e.path());
        std::sort(entries.begin(), entries.end());

        for (const auto& p : entries) {
            std::string cap_s = read_file_trimmed(p / "capacity");
            if (cap_s.empty()) continue;
            int pct = 0;
            try { pct = std::clamp(std::stoi(cap_s), 0, 100); } catch (...) { continue; }
            std::string st = to_lower(read_file_trimmed(p / "status"));
            std::string model = read_file_trimmed(p / "model_name");
            if (model.empty()) model = p.filename().string();
            std::string dtype = guess_type(model, read_file_trimmed(p / "type"), p.filename().string());
            std::string key = to_lower(model) + ":" + std::to_string(pct);
            if (!seen.insert(key).second) continue;
            devices.push_back({
                {"name", model},
                {"percentage", pct},
                {"charging", st == "charging" || st == "full" || st == "fully-charged"},
                {"type", dtype}
            });
        }
    }
    return devices;
}

json update_and_get_screentime() {
    std::time_t now_t = std::time(nullptr);
    std::tm lt {};
    localtime_r(&now_t, &lt);
    char day_buf[16];
    std::strftime(day_buf, sizeof(day_buf), "%Y-%m-%d", &lt);
    std::string today(day_buf);
    double now_sec = static_cast<double>(now_t);

    fs::path st_path = screentime_path();
    FileLock lk(st_path);

    json data = {{"date", today}, {"last_ts", now_sec}, {"apps", json::object()}};
    {
        std::ifstream f(st_path);
        if (f) {
            auto old = json::parse(f, nullptr, false);
            if (old.is_object() && old.value("date", "") == today && old.contains("apps") && old["apps"].is_object()) {
                data = old;
            }
        }
    }

    double dt = std::clamp(now_sec - data.value("last_ts", now_sec), 0.0, 30.0);
    data["last_ts"] = now_sec;

    std::string aw_raw = query_hypr_socket("j/activewindow");
    if (!aw_raw.empty()) {
        auto aw = json::parse(aw_raw, nullptr, false);
        if (aw.is_object()) {
            std::string app = aw.value("class", "");
            if (app.empty()) app = aw.value("initialClass", "");
            if (!app.empty()) {
                auto dot = app.rfind('.');
                std::string clean = (dot != std::string::npos) ? app.substr(dot + 1) : app;
                if (!clean.empty()) {
                    clean[0] = static_cast<char>(std::toupper(static_cast<unsigned char>(clean[0])));
                    data["apps"][clean] = data["apps"].value(clean, 0.0) + dt;
                }
            }
        }
    }

    atomic_write_json(st_path, data, -1);

    double total_sec = 0.0;
    std::vector<std::pair<std::string, double>> sorted_apps;
    for (auto& [k, v] : data["apps"].items()) {
        double sec = v.is_number() ? v.get<double>() : 0.0;
        total_sec += sec;
        sorted_apps.emplace_back(k, sec);
    }
    std::sort(sorted_apps.begin(), sorted_apps.end(), [](const auto& a, const auto& b) { return a.second > b.second; });

    static constexpr const char* colors[3] = {"#3b82f6", "#06b6d4", "#4ade80"};
    json top = json::array();
    int top_sum = 0;
    for (size_t i = 0; i < sorted_apps.size() && i < 3; ++i) {
        int s_int = static_cast<int>(sorted_apps[i].second);
        top_sum += s_int;
        top.push_back({{"name", sorted_apps[i].first}, {"seconds", s_int}, {"color", colors[i]}});
    }
    int other_sec = std::max(0, static_cast<int>(total_sec) - top_sum);
    return {{"totalSeconds", static_cast<int>(total_sec)}, {"apps", top}, {"otherSeconds", other_sec}};
}

json get_sys_stats() {
    double mem_used_gb = 0.0, mem_total_gb = 16.0;
    {
        std::ifstream f("/proc/meminfo");
        std::string line;
        long long total_kb = 0, avail_kb = 0;
        while (std::getline(f, line)) {
            if (line.rfind("MemTotal:", 0) == 0) total_kb = std::atoll(line.c_str() + 9);
            else if (line.rfind("MemAvailable:", 0) == 0) avail_kb = std::atoll(line.c_str() + 13);
            if (total_kb > 0 && avail_kb > 0) break;
        }
        if (total_kb > 0) {
            mem_total_gb = std::round((total_kb / 1048576.0) * 10.0) / 10.0;
            mem_used_gb = std::round(((total_kb - avail_kb) / 1048576.0) * 10.0) / 10.0;
        }
    }
    double disk_used_gb = 0.0, disk_total_gb = 256.0;
    struct statvfs st {};
    if (::statvfs("/", &st) == 0 && st.f_blocks > 0) {
        double tot = static_cast<double>(st.f_blocks) * static_cast<double>(st.f_frsize);
        double avail = static_cast<double>(st.f_bfree) * static_cast<double>(st.f_frsize);
        disk_total_gb = std::round((tot / 1073741824.0) * 10.0) / 10.0;
        disk_used_gb = std::round(((tot - avail) / 1073741824.0) * 10.0) / 10.0;
    }

    int bat_pct = -1;
    bool is_charging = false;
    std::string bat_volt = "3.8V";
    std::string bat_cap = "5000mAh";
    std::string bat_health = "Good";

    std::error_code ec;
    fs::path ps_dir("/sys/class/power_supply");
    if (fs::is_directory(ps_dir, ec)) {
        for (const auto& e : fs::directory_iterator(ps_dir, ec)) {
            std::string nm = e.path().filename().string();
            if (nm.rfind("BAT", 0) != 0) continue;
            std::string cap_s = read_file_trimmed(e.path() / "capacity");
            if (!cap_s.empty()) bat_pct = std::clamp(std::atoi(cap_s.c_str()), 0, 100);
            std::string st_s = to_lower(read_file_trimmed(e.path() / "status"));
            is_charging = (st_s == "charging" || st_s == "full");
            std::string v_s = read_file_trimmed(e.path() / "voltage_now");
            if (!v_s.empty()) {
                double v = std::atof(v_s.c_str()) / 1e6;
                if (v > 0.1) {
                    char vb[32];
                    std::snprintf(vb, sizeof(vb), "%.1fV", v);
                    bat_volt = vb;
                }
            }
            std::string ef_s = read_file_trimmed(e.path() / "charge_full");
            std::string ed_s = read_file_trimmed(e.path() / "charge_full_design");
            if (ef_s.empty()) ef_s = read_file_trimmed(e.path() / "energy_full");
            if (ed_s.empty()) ed_s = read_file_trimmed(e.path() / "energy_full_design");
            double ef = std::atof(ef_s.c_str());
            double ed = std::atof(ed_s.c_str());
            if (ef > 0) {
                char cb[32];
                if (fs::exists(e.path() / "charge_full", ec)) {
                    std::snprintf(cb, sizeof(cb), "%dmAh", static_cast<int>(std::llround(ef / 1000.0)));
                } else {
                    std::snprintf(cb, sizeof(cb), "%.1fWh", ef / 1e6);
                }
                bat_cap = cb;
            }
            if (ef > 0 && ed > 0) {
                int hp = static_cast<int>(std::llround((ef * 100.0) / ed));
                bat_health = hp >= 80 ? "Good" : (hp >= 60 ? "Fair" : "Weak");
            }
            break;
        }
    }

    char hbuf[128] = {0};
    std::string dev_name = (::gethostname(hbuf, sizeof(hbuf) - 1) == 0 && hbuf[0]) ? std::string(hbuf) : "DevX";

    return {
        {"memUsed", mem_used_gb},
        {"memTotal", mem_total_gb},
        {"memPct", static_cast<int>(std::llround((mem_used_gb / std::max(0.1, mem_total_gb)) * 100.0))},
        {"diskUsed", disk_used_gb},
        {"diskTotal", disk_total_gb},
        {"diskPct", static_cast<int>(std::llround((disk_used_gb / std::max(0.1, disk_total_gb)) * 100.0))},
        {"batPct", bat_pct},
        {"isCharging", is_charging},
        {"batVolt", bat_volt},
        {"batCap", bat_cap},
        {"batHealth", bat_health},
        {"devName", dev_name}
    };
}

// ============================================================================
// --list-images (< 1 ms)
// ============================================================================
json list_images() {
    static const std::unordered_set<std::string_view> kExts = {".png", ".jpg", ".jpeg", ".webp", ".gif", ".bmp"};
    struct ImgItem { std::time_t mtime; std::string name; std::string path; std::string folder; };
    std::vector<ImgItem> all;
    std::string home = get_home();
    std::error_code ec;

    for (const char* folder : {"Downloads", "Pictures", "Изображения", "Загрузки"}) {
        fs::path dir = fs::path(home) / folder;
        if (!fs::is_directory(dir, ec)) continue;
        for (const auto& entry : fs::directory_iterator(dir, ec)) {
            if (!entry.is_regular_file(ec)) continue;
            std::string ext = to_lower(entry.path().extension().string());
            if (!kExts.count(ext)) continue;
            struct stat st {};
            std::string full = entry.path().string();
            std::time_t mt = (::stat(full.c_str(), &st) == 0) ? st.st_mtime : 0;
            all.push_back({mt, entry.path().filename().string(), std::move(full), folder});
        }
    }
    std::sort(all.begin(), all.end(), [](const ImgItem& a, const ImgItem& b) { return a.mtime > b.mtime; });
    json out = json::array();
    size_t lim = std::min<size_t>(40, all.size());
    for (size_t i = 0; i < lim; ++i) {
        out.push_back({{"name", all[i].name}, {"path", all[i].path}, {"folder", all[i].folder}});
    }
    return {{"images", out}};
}

// ============================================================================
// --weather (shared 15-min cache /tmp/devx_widgets_weather.json)
// ============================================================================
std::string weather_code_label(int wc) {
    switch (wc) {
        case 0: return "Clear";
        case 1: return "Mainly Clear";
        case 2: return "Partly Cloudy";
        case 3: return "Overcast";
        case 45: case 48: return "Fog";
        case 51: case 53: case 55: return "Drizzle";
        case 61: case 63: case 65: case 80: case 81: case 82: return "Rain";
        case 71: case 73: case 75: return "Snow";
        case 95: case 96: case 99: return "Storm";
        default: return wc <= 3 ? "Cloudy" : (wc >= 51 ? "Rain" : "Clear");
    }
}

std::string weekday_from_iso(const std::string& iso) {
    static constexpr const char* kDays[7] = {"Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"};
    int y = 0, m = 0, d = 0;
    if (std::sscanf(iso.c_str(), "%d-%d-%d", &y, &m, &d) != 3) return "Mon";
    std::tm tm {};
    tm.tm_year = y - 1900;
    tm.tm_mon = m - 1;
    tm.tm_mday = d;
    std::mktime(&tm);
    return kDays[std::clamp(tm.tm_wday, 0, 6)];
}

json cmd_weather() {
    const fs::path cache_p("/tmp/devx_widgets_weather.json");
    std::string stale_cache;
    {
        struct stat st {};
        if (::stat(cache_p.c_str(), &st) == 0) {
            stale_cache = read_file_raw(cache_p);
            if (!stale_cache.empty() && (std::time(nullptr) - st.st_mtime) < 900) {
                auto cached = json::parse(stale_cache, nullptr, false);
                if (cached.is_object() && cached.contains("temp")) return cached;
            }
        }
    }

    if (!which_exists("curl")) {
        auto old = json::parse(stale_cache, nullptr, false);
        return old.is_object() ? old : json::object();
    }

    double lat = 41.2995, lon = 69.2401;
    std::string city = "Tashkent";
    fs::path settings_p = fs::path(get_home()) / ".config/quickshell/config/settings.json";
    std::error_code ec;
    if (fs::exists(settings_p, ec)) {
        auto s = json::parse(read_file_raw(settings_p), nullptr, false);
        if (s.is_object()) {
            lat = s.value("latitude", lat);
            lon = s.value("longitude", lon);
            city = s.value("city", city);
        }
    } else {
        auto gres = run_cmd({"curl", "-fsS", "--max-time", "3", "http://ip-api.com/json/?fields=lat,lon,city"}, 3500);
        if (gres.exit_code == 0) {
            auto g = json::parse(gres.out, nullptr, false);
            if (g.is_object()) {
                lat = g.value("lat", lat);
                lon = g.value("lon", lon);
                city = g.value("city", city);
            }
        }
    }

    char url_w[512];
    std::snprintf(url_w, sizeof(url_w),
        "https://api.open-meteo.com/v1/forecast?latitude=%.4f&longitude=%.4f"
        "&current=temperature_2m,relative_humidity_2m,apparent_temperature,pressure_msl,weather_code,wind_speed_10m,wind_direction_10m,visibility,dew_point_2m"
        "&daily=weather_code,temperature_2m_max,temperature_2m_min,sunrise,sunset,uv_index_max&timezone=auto",
        lat, lon);

    auto wres = run_cmd({"curl", "-fsS", "--max-time", "4", url_w}, 4500);
    auto wj = json::parse(wres.out, nullptr, false);
    if (wres.exit_code != 0 || !wj.is_object() || !wj.contains("current")) {
        auto old = json::parse(stale_cache, nullptr, false);
        return old.is_object() ? old : json::object();
    }

    int aqi = 42;
    char url_a[256];
    std::snprintf(url_a, sizeof(url_a),
        "https://air-quality-api.open-meteo.com/v1/air-quality?latitude=%.4f&longitude=%.4f&current=us_aqi",
        lat, lon);
    auto ares = run_cmd({"curl", "-fsS", "--max-time", "3", url_a}, 3500);
    if (ares.exit_code == 0) {
        auto aj = json::parse(ares.out, nullptr, false);
        if (aj.is_object() && aj.contains("current") && aj["current"].is_object()) {
            aqi = static_cast<int>(std::llround(aj["current"].value("us_aqi", 42.0)));
        }
    }

    const auto& cur = wj["current"];
    const auto& daily = wj.contains("daily") ? wj["daily"] : json::object();
    int wc = static_cast<int>(cur.value("weather_code", 0));

    json fc = json::array();
    int hi = static_cast<int>(std::llround(cur.value("temperature_2m", 20.0)));
    int lo = hi - 6;
    int uv = 0;
    std::string sr = "06:30", ss = "19:00";

    if (daily.is_object() && daily.contains("time") && daily["time"].is_array()) {
        size_t n = std::min<size_t>(4, daily["time"].size());
        for (size_t i = 0; i < n; ++i) {
            int dhi = (daily.contains("temperature_2m_max") && i < daily["temperature_2m_max"].size())
                      ? static_cast<int>(std::llround(daily["temperature_2m_max"][i].get<double>())) : hi;
            int dlo = (daily.contains("temperature_2m_min") && i < daily["temperature_2m_min"].size())
                      ? static_cast<int>(std::llround(daily["temperature_2m_min"][i].get<double>())) : lo;
            int dwc = (daily.contains("weather_code") && i < daily["weather_code"].size())
                      ? daily["weather_code"][i].get<int>() : 0;
            if (i == 0) { hi = dhi; lo = dlo; }
            fc.push_back({{"day", weekday_from_iso(daily["time"][i].get<std::string>())}, {"hi", dhi}, {"lo", dlo}, {"code", dwc}});
        }
        if (daily.contains("uv_index_max") && !daily["uv_index_max"].empty() && daily["uv_index_max"][0].is_number()) {
            uv = static_cast<int>(std::llround(daily["uv_index_max"][0].get<double>()));
        }
        auto extract_hhmm = [](const json& arr, const std::string& def) -> std::string {
            if (!arr.is_array() || arr.empty() || !arr[0].is_string()) return def;
            std::string s = arr[0].get<std::string>();
            auto tpos = s.find('T');
            return (tpos != std::string::npos) ? s.substr(tpos + 1) : def;
        };
        if (daily.contains("sunrise")) sr = extract_hhmm(daily["sunrise"], sr);
        if (daily.contains("sunset")) ss = extract_hhmm(daily["sunset"], ss);
    }

    char vis_buf[32];
    std::snprintf(vis_buf, sizeof(vis_buf), "%.2f km", cur.value("visibility", 4000.0) / 1000.0);

    json out = {
        {"city", city},
        {"temp", static_cast<int>(std::llround(cur.value("temperature_2m", 20.0)))},
        {"feels", static_cast<int>(std::llround(cur.value("apparent_temperature", 20.0)))},
        {"hi", hi},
        {"lo", lo},
        {"cond", weather_code_label(wc)},
        {"code", wc},
        {"hum", static_cast<int>(std::llround(cur.value("relative_humidity_2m", 30.0)))},
        {"dew", static_cast<int>(std::llround(cur.value("dew_point_2m", 5.0)))},
        {"pressure", static_cast<int>(std::llround(cur.value("pressure_msl", 1010.0)))},
        {"vis", std::string(vis_buf)},
        {"wind", static_cast<int>(std::llround(cur.value("wind_speed_10m", 5.0)))},
        {"wdir", static_cast<int>(std::llround(cur.value("wind_direction_10m", 0.0)))},
        {"uv", uv},
        {"aqi", aqi},
        {"sr", sr},
        {"ss", ss},
        {"fc", fc}
    };
    atomic_write_json(cache_p, out, -1);
    return out;
}

// ============================================================================
// --music (direct playerctl execvp, 0 sh -c)
// ============================================================================
json cmd_music() {
    json empty = {
        {"playing", false}, {"title", "No Music Playing"}, {"artist", "Tap to Play"},
        {"posSec", 0.0}, {"lenSec", 0.0}, {"artUrl", ""}, {"trackUrl", ""}, {"active", false}
    };
    if (!which_exists("playerctl")) return empty;
    auto res = run_cmd({
        "playerctl", "metadata", "--format",
        "{{status}}||{{title}}||{{artist}}||{{position}}||{{mpris:length}}||{{mpris:artUrl}}||{{xesam:url}}"
    }, 1500);
    std::string raw = trim(res.out);
    if (res.exit_code != 0 || raw.empty()) return empty;

    std::vector<std::string> parts;
    size_t pos = 0;
    while (true) {
        size_t sep = raw.find("||", pos);
        if (sep == std::string::npos) {
            parts.push_back(raw.substr(pos));
            break;
        }
        parts.push_back(raw.substr(pos, sep - pos));
        pos = sep + 2;
    }
    auto getp = [&](size_t idx) -> std::string { return idx < parts.size() ? trim(parts[idx]) : std::string(); };
    bool playing = to_lower(getp(0)) == "playing";
    std::string title = getp(1);
    if (title.empty()) title = "Music";
    std::string artist = getp(2);
    if (artist.empty()) artist = playing ? "Playing" : "Paused";
    double pos_us = std::atof(getp(3).c_str());
    double len_us = std::atof(getp(4).c_str());
    return {
        {"active", true},
        {"playing", playing},
        {"title", title},
        {"artist", artist},
        {"posSec", std::max(0.0, pos_us / 1e6)},
        {"lenSec", std::max(0.0, len_us / 1e6)},
        {"artUrl", getp(5)},
        {"trackUrl", getp(6)}
    };
}

// ============================================================================
// --lyrics <trackUrl> <title> <artist> (native sidecar .lrc + FLAC tag + cache)
// ============================================================================
std::string url_decode(std::string_view sv) {
    std::string out;
    out.reserve(sv.size());
    auto hexv = [](char c) -> int {
        if (c >= '0' && c <= '9') return c - '0';
        if (c >= 'a' && c <= 'f') return c - 'a' + 10;
        if (c >= 'A' && c <= 'F') return c - 'A' + 10;
        return -1;
    };
    for (size_t i = 0; i < sv.size(); ++i) {
        if (sv[i] == '%' && i + 2 < sv.size()) {
            int hi = hexv(sv[i + 1]), lo = hexv(sv[i + 2]);
            if (hi >= 0 && lo >= 0) {
                out.push_back(static_cast<char>((hi << 4) | lo));
                i += 2;
                continue;
            }
        }
        out.push_back(sv[i]);
    }
    return out;
}

std::string read_flac_lyrics(const fs::path& p) {
    std::ifstream f(p, std::ios::binary);
    if (!f) return {};
    char magic[4];
    if (!f.read(magic, 4) || std::memcmp(magic, "fLaC", 4) != 0) return {};
    while (true) {
        uint8_t hdr[4];
        if (!f.read(reinterpret_cast<char*>(hdr), 4)) break;
        bool is_last = (hdr[0] & 0x80) != 0;
        uint8_t btype = hdr[0] & 0x7F;
        uint32_t blen = (uint32_t(hdr[1]) << 16) | (uint32_t(hdr[2]) << 8) | uint32_t(hdr[3]);
        if (btype == 4 && blen < 4 * 1024 * 1024) {
            std::vector<uint8_t> data(blen);
            if (!f.read(reinterpret_cast<char*>(data.data()), blen)) break;
            auto rd32 = [&](size_t off) -> uint32_t {
                return uint32_t(data[off]) | (uint32_t(data[off + 1]) << 8) |
                       (uint32_t(data[off + 2]) << 16) | (uint32_t(data[off + 3]) << 24);
            };
            size_t pos = 0;
            if (pos + 4 > data.size()) break;
            uint32_t vlen = rd32(pos); pos += 4 + vlen;
            if (pos + 4 > data.size()) break;
            uint32_t count = rd32(pos); pos += 4;
            for (uint32_t i = 0; i < count && pos + 4 <= data.size(); ++i) {
                uint32_t clen = rd32(pos); pos += 4;
                if (pos + clen > data.size()) break;
                std::string_view comment(reinterpret_cast<const char*>(data.data() + pos), clen);
                pos += clen;
                auto eq = comment.find('=');
                if (eq != std::string_view::npos) {
                    std::string k = to_lower(trim(comment.substr(0, eq)));
                    if (k == "lyrics" || k == "unsyncedlyrics" || k == "syncedlyrics") {
                        return std::string(comment.substr(eq + 1));
                    }
                }
            }
            break;
        } else {
            f.seekg(blen, std::ios::cur);
        }
        if (is_last) break;
    }
    return {};
}

json parse_lrc_lines(std::string_view text) {
    struct Line { double t; std::string s; };
    std::vector<Line> synced, plain;

    size_t pos = 0;
    while (pos < text.size()) {
        size_t nl = text.find('\n', pos);
        std::string_view raw = (nl == std::string::npos) ? text.substr(pos) : text.substr(pos, nl - pos);
        pos = (nl == std::string::npos) ? text.size() : nl + 1;
        if (!raw.empty() && raw.back() == '\r') raw.remove_suffix(1);

        std::vector<double> times;
        std::string clean;
        size_t i = 0;
        while (i < raw.size()) {
            if (raw[i] == '[') {
                size_t close = raw.find(']', i + 1);
                if (close != std::string_view::npos) {
                    std::string_view tag = raw.substr(i + 1, close - i - 1);
                    auto colon = tag.find(':');
                    if (colon != std::string_view::npos && colon > 0) {
                        bool ok = true;
                        for (size_t k = 0; k < colon; ++k) if (tag[k] < '0' || tag[k] > '9') { ok = false; break; }
                        if (ok) {
                            int mins = std::atoi(std::string(tag.substr(0, colon)).c_str());
                            double secs = std::atof(std::string(tag.substr(colon + 1)).c_str());
                            times.push_back(mins * 60.0 + secs);
                            i = close + 1;
                            continue;
                        }
                    }
                }
            }
            clean.push_back(raw[i++]);
        }
        std::string ctrim = trim(clean);
        if (!times.empty()) {
            if (!ctrim.empty()) {
                for (double t : times) synced.push_back({t, ctrim});
            }
        } else if (!ctrim.empty()) {
            plain.push_back({-1.0, ctrim});
        }
    }

    json arr = json::array();
    if (!synced.empty()) {
        std::sort(synced.begin(), synced.end(), [](const Line& a, const Line& b) { return a.t < b.t; });
        for (const auto& l : synced) arr.push_back({{"timeSec", l.t}, {"text", l.s}});
        return {{"synced", true}, {"lines", arr}};
    }
    for (const auto& l : plain) arr.push_back({{"timeSec", -1}, {"text", l.s}});
    return {{"synced", false}, {"lines", arr}};
}

json cmd_lyrics(int argc, char** argv) {
    std::string url = argc > 2 ? argv[2] : "";
    std::string title = argc > 3 ? argv[3] : "";
    std::string raw_lyrics;

    std::error_code ec;
    if (url.rfind("file://", 0) == 0) {
        fs::path fp(url_decode(std::string_view(url).substr(7)));
        fs::path lrc = fp;
        lrc.replace_extension(".lrc");
        if (fs::is_regular_file(lrc, ec)) raw_lyrics = read_file_raw(lrc);
        if (raw_lyrics.empty() && fs::is_regular_file(fp, ec) && to_lower(fp.extension().string()) == ".flac") {
            raw_lyrics = read_flac_lyrics(fp);
        }
    }

    if (trim(raw_lyrics).empty() && title.size() >= 2) {
        fs::path mdir = fs::path(get_home()) / "Music";
        if (fs::is_directory(mdir, ec)) {
            std::string q = to_lower(title);
            auto par = q.find('(');
            if (par != std::string::npos) q = trim(std::string_view(q).substr(0, par));
            if (q.size() >= 2) {
                for (const auto& e : fs::recursive_directory_iterator(mdir, fs::directory_options::skip_permission_denied, ec)) {
                    if (!e.is_regular_file(ec)) continue;
                    std::string ext = to_lower(e.path().extension().string());
                    if (ext != ".lrc" && ext != ".flac") continue;
                    if (to_lower(e.path().stem().string()).find(q) != std::string::npos) {
                        raw_lyrics = (ext == ".lrc") ? read_file_raw(e.path()) : read_flac_lyrics(e.path());
                        if (!trim(raw_lyrics).empty()) break;
                    }
                }
            }
        }
    }

    if (trim(raw_lyrics).empty()) return {{"synced", false}, {"lines", json::array()}};
    return parse_lrc_lines(raw_lyrics);
}

// ============================================================================
// --github [username] (shared 15-min cache /tmp/devx_gh_<user>.json)
// ============================================================================
json cmd_github(int argc, char** argv) {
    std::string user = (argc > 2) ? trim(argv[2]) : std::string();
    if (user.empty()) {
        user = read_file_trimmed(fs::path(get_home()) / ".config/quickshell/github_user.txt");
    }
    if (user.empty() && which_exists("git")) {
        auto gr = run_cmd({"git", "config", "--global", "user.name"}, 1000);
        if (gr.exit_code == 0) user = trim(gr.out);
    }
    if (user.empty()) return json::object();

    // Sanitize username for cache filename
    std::string safe_u;
    for (char c : user) {
        if ((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9') || c == '-' || c == '_')
            safe_u.push_back(c);
    }
    if (safe_u.empty()) return json::object();

    fs::path cache_p("/tmp/devx_gh_" + safe_u + ".json");
    std::string stale;
    {
        struct stat st {};
        if (::stat(cache_p.c_str(), &st) == 0) {
            stale = read_file_raw(cache_p);
            if (!stale.empty() && (std::time(nullptr) - st.st_mtime) < 900) {
                auto cj = json::parse(stale, nullptr, false);
                if (cj.is_object() && cj.contains("user")) return cj;
            }
        }
    }

    if (!which_exists("curl")) {
        auto old = json::parse(stale, nullptr, false);
        return old.is_object() ? old : json::object();
    }

    json out = {
        {"user", safe_u}, {"total", 0}, {"year", 0}, {"curStreak", 0}, {"maxStreak", 0},
        {"stars", 0}, {"forks", 0}, {"repos", 0},
        {"langs", json::array()}, {"pinned", json::array()}, {"cells", json::array()}
    };

    bool any_ok = false;
    auto rres = run_cmd({
        "curl", "-fsS", "--max-time", "4", "-H", "User-Agent: DevX-Desk",
        "https://api.github.com/users/" + safe_u + "/repos?sort=updated&per_page=30"
    }, 4500);
    if (rres.exit_code == 0) {
        auto repos = json::parse(rres.out, nullptr, false);
        if (repos.is_array()) {
            any_ok = true;
            out["repos"] = repos.size();
            int stars = 0, forks = 0;
            std::unordered_map<std::string, int> lmap;
            struct RepoInfo { int stars; std::string pushed; std::string name; std::string lang; };
            std::vector<RepoInfo> rlist;
            for (const auto& r : repos) {
                if (!r.is_object()) continue;
                int st = r.value("stargazers_count", 0);
                stars += st;
                forks += r.value("forks_count", 0);
                std::string lg;
                if (r.contains("language") && r["language"].is_string()) {
                    lg = r["language"].get<std::string>();
                    if (!lg.empty()) lmap[lg]++;
                }
                rlist.push_back({st, r.value("pushed_at", ""), r.value("name", ""), lg.empty() ? "Code" : lg});
            }
            out["stars"] = stars;
            out["forks"] = forks;
            int totl = 0;
            std::vector<std::pair<std::string, int>> lv(lmap.begin(), lmap.end());
            for (const auto& kv : lv) totl += kv.second;
            std::sort(lv.begin(), lv.end(), [](const auto& a, const auto& b) { return a.second > b.second; });
            for (size_t i = 0; i < std::min<size_t>(2, lv.size()); ++i) {
                out["langs"].push_back({{"name", lv[i].first}, {"pct", static_cast<int>(std::llround(lv[i].second * 100.0 / std::max(1, totl)))}});
            }
            std::sort(rlist.begin(), rlist.end(), [](const RepoInfo& a, const RepoInfo& b) {
                if (a.stars != b.stars) return a.stars > b.stars;
                return a.pushed > b.pushed;
            });
            for (size_t i = 0; i < std::min<size_t>(4, rlist.size()); ++i) {
                out["pinned"].push_back({{"name", rlist[i].name}, {"lang", rlist[i].lang}, {"stars", rlist[i].stars}});
            }
        }
    }

    auto cres = run_cmd({
        "curl", "-fsS", "--max-time", "4",
        "https://github-contributions-api.jogruber.de/v4/" + safe_u + "?y=last"
    }, 4500);
    if (cres.exit_code == 0) {
        auto cj = json::parse(cres.out, nullptr, false);
        if (cj.is_object() && cj.contains("contributions") && cj["contributions"].is_array()) {
            any_ok = true;
            const auto& contribs = cj["contributions"];
            int total = 0, cur = 0, mx = 0;
            size_t start_i = contribs.size() > 182 ? (contribs.size() - 182) : 0;
            for (size_t i = 0; i < contribs.size(); ++i) {
                int cnt = contribs[i].value("count", 0);
                total += cnt;
                if (cnt > 0) { ++cur; mx = std::max(mx, cur); } else cur = 0;
                if (i >= start_i) out["cells"].push_back(contribs[i].value("level", 0));
            }
            out["year"] = total;
            out["total"] = total;
            out["curStreak"] = cur;
            out["maxStreak"] = mx;
        }
    }

    if (!any_ok) {
        auto old = json::parse(stale, nullptr, false);
        return old.is_object() ? old : json::object();
    }
    atomic_write_json(cache_p, out, -1);
    return out;
}

json cmd_cpu_gpu() {
    auto read_cpu = []() -> std::pair<long long, long long> {
        std::ifstream f("/proc/stat");
        std::string cpu;
        long long v[8] = {0};
        if (f >> cpu >> v[0] >> v[1] >> v[2] >> v[3] >> v[4] >> v[5] >> v[6]) {
            long long total = v[0] + v[1] + v[2] + v[3] + v[4] + v[5] + v[6];
            return {v[3] + v[4], total};
        }
        return {0, 1};
    };
    auto [i1, t1] = read_cpu();
    ::usleep(120000);
    auto [i2, t2] = read_cpu();
    long long dt = std::max<long long>(1, t2 - t1);
    int cpu = static_cast<int>(std::llround(100.0 * (1.0 - double(i2 - i1) / double(dt))));
    cpu = std::clamp(cpu, 0, 100);

    int gpu = 0;
    bool gpu_ok = false;
    std::error_code ec;
    for (const auto& entry : fs::directory_iterator("/sys/class/drm", ec)) {
        std::string nm = entry.path().filename().string();
        if (nm.rfind("card", 0) != 0 || nm.find('-') != std::string::npos) continue;
        fs::path busy = entry.path() / "device" / "gpu_busy_percent";
        std::string s = read_file_trimmed(busy);
        if (!s.empty()) {
            gpu = std::clamp(std::atoi(s.c_str()), 0, 100);
            gpu_ok = true;
            break;
        }
    }
    if (!gpu_ok && which_exists("nvidia-smi")) {
        auto nr = run_cmd({"nvidia-smi", "--query-gpu=utilization.gpu", "--format=csv,noheader,nounits"}, 1000);
        if (nr.exit_code == 0) {
            std::string s = trim(nr.out);
            if (!s.empty()) gpu = std::clamp(std::atoi(s.c_str()), 0, 100);
        }
    }
    return {{"cpu", cpu}, {"gpu", gpu}};
}

json read_json_payload(int argc, char** argv, int idx, bool force_stdin) {
    std::string raw;
    if (!force_stdin && idx + 1 < argc && std::string_view(argv[idx + 1]) != "-") {
        raw = argv[idx + 1];
    } else {
        if (!std::getline(std::cin, raw)) raw.clear();
    }
    auto j = json::parse(trim(raw), nullptr, false);
    return j.is_discarded() ? json() : j;
}

} // namespace

int main(int argc, char** argv) {
    std::ios::sync_with_stdio(false);
    std::cin.tie(nullptr);
    std::signal(SIGPIPE, SIG_IGN);

    for (int i = 1; i < argc; ++i) {
        std::string_view arg(argv[i]);
        if (arg == "--get-config") {
            std::cout << load_config().dump() << '\n';
            return 0;
        }
        if (arg == "--save-config" || arg == "--save-config-stdin") {
            json payload = read_json_payload(argc, argv, i, arg == "--save-config-stdin");
            if (!payload.is_object()) {
                std::cout << "{\"ok\":false}\n";
                return 1;
            }
            FileLock lk(config_path());
            json cfg = load_config();
            if (payload.contains("editMode") && payload["editMode"].is_boolean()) cfg["editMode"] = payload["editMode"].get<bool>();
            if (payload.contains("widgets") && payload["widgets"].is_array()) cfg["widgets"] = payload["widgets"];
            atomic_write_json(config_path(), cfg, 2);
            std::cout << json({{"ok", true}, {"config", cfg}}).dump() << '\n';
            return 0;
        }
        if (arg == "--add-widget" || arg == "--add-widget-stdin") {
            json w = read_json_payload(argc, argv, i, arg == "--add-widget-stdin");
            if (!w.is_object()) {
                std::cout << "{\"ok\":false}\n";
                return 1;
            }
            FileLock lk(config_path());
            json cfg = load_config();
            bool dup = false;
            if (w.value("type", "") == "custom_json" && !w.value("specPath", "").empty()) {
                for (const auto& x : cfg["widgets"]) {
                    if (x.value("type", "") == "custom_json" && x.value("specPath", "") == w.value("specPath", "")) {
                        dup = true;
                        break;
                    }
                }
            }
            if (!dup) {
                int offset = static_cast<int>(cfg["widgets"].size() % 5) * 28;
                auto ms = std::chrono::duration_cast<std::chrono::milliseconds>(
                    std::chrono::system_clock::now().time_since_epoch()).count();
                if (!w.contains("id")) w["id"] = "w_" + std::to_string(ms);
                if (!w.contains("x")) w["x"] = 60 + offset;
                if (!w.contains("y")) w["y"] = 60 + offset;
                if (!w.contains("styleMode")) w["styleMode"] = "auto";
                if (!w.contains("opacity")) w["opacity"] = 0.92;
                if (!w.contains("scale")) w["scale"] = 1.0;
                if (!w.contains("imagePath")) w["imagePath"] = "";
                cfg["widgets"].push_back(w);
                atomic_write_json(config_path(), cfg, 2);
            }
            std::cout << json({{"ok", true}, {"config", cfg}}).dump() << '\n';
            return 0;
        }
        if (arg == "--get-reminders") {
            std::cout << json({{"reminders", load_reminders()}}).dump() << '\n';
            return 0;
        }
        if (arg == "--save-reminders" || arg == "--save-reminders-stdin") {
            json items = read_json_payload(argc, argv, i, arg == "--save-reminders-stdin");
            if (!items.is_array()) {
                std::cout << "{\"ok\":false}\n";
                return 1;
            }
            FileLock lk(reminders_path());
            atomic_write_json(reminders_path(), items, 2);
            std::cout << json({{"ok", true}, {"reminders", items}}).dump() << '\n';
            return 0;
        }
        if (arg == "--list-images") {
            std::cout << list_images().dump() << '\n';
            return 0;
        }
        if (arg == "--weather") {
            std::cout << cmd_weather().dump() << '\n';
            return 0;
        }
        if (arg == "--music") {
            std::cout << cmd_music().dump() << '\n';
            return 0;
        }
        if (arg == "--lyrics") {
            std::cout << cmd_lyrics(argc, argv).dump() << '\n';
            return 0;
        }
        if (arg == "--github") {
            std::cout << cmd_github(argc, argv).dump() << '\n';
            return 0;
        }
        if (arg == "--cpu-gpu") {
            std::cout << cmd_cpu_gpu().dump() << '\n';
            return 0;
        }
    }

    std::cout << json({
        {"devices", get_devices_native()},
        {"screentime", update_and_get_screentime()},
        {"sys", get_sys_stats()}
    }).dump() << '\n';
    return 0;
}
