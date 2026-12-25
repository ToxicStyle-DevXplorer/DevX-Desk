#include <algorithm>
#include <cerrno>
#include <chrono>
#include <cmath>
#include <csignal>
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

std::string read_file_trimmed(const fs::path& p) {
    std::ifstream f(p);
    if (!f) return {};
    std::string raw((std::istreambuf_iterator<char>(f)), std::istreambuf_iterator<char>());
    return trim(raw);
}

struct FileLock {
    int fd = -1;
    explicit FileLock(const fs::path& target) {
        std::error_code ec;
        fs::create_directories(target.parent_path(), ec);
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

bool atomic_write_json(const fs::path& target, const json& data, int indent = 2) {
    std::error_code ec;
    fs::create_directories(target.parent_path(), ec);
    fs::path tmp = target;
    tmp += ".tmp." + std::to_string(getpid());
    std::string payload = (indent >= 0 ? data.dump(indent) : data.dump()) + "\n";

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
    ::fsync(fd);
    ::close(fd);
    fs::rename(tmp, target, ec);
    if (ec) {
        ::unlink(tmp.c_str());
        return false;
    }
    return true;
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

    // Fast native /sys/class/power_supply scan (0 forks!)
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
    return {
        {"memUsed", mem_used_gb},
        {"memTotal", mem_total_gb},
        {"memPct", static_cast<int>(std::llround((mem_used_gb / std::max(0.1, mem_total_gb)) * 100.0))},
        {"diskUsed", disk_used_gb},
        {"diskTotal", disk_total_gb},
        {"diskPct", static_cast<int>(std::llround((disk_used_gb / std::max(0.1, disk_total_gb)) * 100.0))}
    };
}

json read_json_payload(int argc, char** argv, int idx) {
    std::string raw;
    if (idx + 1 < argc && std::string_view(argv[idx + 1]) != "-") {
        raw = argv[idx + 1];
    } else {
        raw.assign((std::istreambuf_iterator<char>(std::cin)), std::istreambuf_iterator<char>());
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
            json payload = (arg == "--save-config-stdin")
                           ? json::parse(std::string((std::istreambuf_iterator<char>(std::cin)), std::istreambuf_iterator<char>()), nullptr, false)
                           : read_json_payload(argc, argv, i);
            if (!payload.is_object()) payload = json::object();
            FileLock lk(config_path());
            json cfg = load_config();
            if (payload.contains("editMode")) cfg["editMode"] = payload["editMode"].get<bool>();
            if (payload.contains("widgets") && payload["widgets"].is_array()) cfg["widgets"] = payload["widgets"];
            atomic_write_json(config_path(), cfg, 2);
            std::cout << json({{"ok", true}, {"config", cfg}}).dump() << '\n';
            return 0;
        }
        if (arg == "--add-widget" || arg == "--add-widget-stdin") {
            json w = (arg == "--add-widget-stdin")
                     ? json::parse(std::string((std::istreambuf_iterator<char>(std::cin)), std::istreambuf_iterator<char>()), nullptr, false)
                     : read_json_payload(argc, argv, i);
            if (!w.is_object()) w = json::object();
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
        if (arg == "--save-reminders") {
            json items = read_json_payload(argc, argv, i);
            if (!items.is_array()) items = json::array();
            FileLock lk(reminders_path());
            atomic_write_json(reminders_path(), items, 2);
            std::cout << json({{"ok", true}, {"reminders", items}}).dump() << '\n';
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
