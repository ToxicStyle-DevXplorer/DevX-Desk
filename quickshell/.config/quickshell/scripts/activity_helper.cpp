// DevX ActivityPulse — Autonomous C++20 Activity, Battery & Wellbeing Daemon + SQLite Reporter
// Compile: g++ -O3 -march=native -flto -std=c++20 -Wall -Wextra -s activity_helper.cpp -lsqlite3 -o activity_helper

#include <algorithm>
#include <array>
#include <atomic>
#include <cctype>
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
#include <iomanip>
#include <iostream>
#include <map>
#include <nlohmann/json.hpp>
#include <poll.h>
#include <pwd.h>
#include <set>
#include <sqlite3.h>
#include <sstream>
#include <string>
#include <string_view>
#include <sys/file.h>
#include <sys/socket.h>
#include <sys/stat.h>
#include <sys/types.h>
#include <sys/un.h>
#include <sys/wait.h>
#include <unistd.h>
#include <vector>

namespace fs = std::filesystem;
using json = nlohmann::json;
using SteadyClock = std::chrono::steady_clock;

namespace {

volatile std::sig_atomic_t g_stop_requested = 0;

void handle_signal(int) {
    g_stop_requested = 1;
}

// ---------------------------------------------------------------------------
// Utility helpers
// ---------------------------------------------------------------------------
inline std::string_view trim_sv(std::string_view sv) {
    while (!sv.empty() && (sv.front() == ' ' || sv.front() == '\t' || sv.front() == '\r' || sv.front() == '\n'))
        sv.remove_prefix(1);
    while (!sv.empty() && (sv.back() == ' ' || sv.back() == '\t' || sv.back() == '\r' || sv.back() == '\n'))
        sv.remove_suffix(1);
    return sv;
}

inline std::string to_lower_ascii(std::string_view sv) {
    std::string out;
    out.reserve(sv.size());
    for (unsigned char c : sv) out.push_back(static_cast<char>(std::tolower(c)));
    return out;
}

inline bool icontains(std::string_view hay, std::string_view needle) {
    if (needle.empty()) return true;
    if (hay.size() < needle.size()) return false;
    for (size_t i = 0; i + needle.size() <= hay.size(); ++i) {
        size_t j = 0;
        for (; j < needle.size(); ++j) {
            if (std::tolower(static_cast<unsigned char>(hay[i + j])) !=
                std::tolower(static_cast<unsigned char>(needle[j]))) break;
        }
        if (j == needle.size()) return true;
    }
    return false;
}

inline std::string get_home() {
    if (const char* h = std::getenv("HOME"); h && *h) return std::string(h);
    if (struct passwd* pw = getpwuid(getuid()); pw && pw->pw_dir) return std::string(pw->pw_dir);
    return "/tmp";
}

inline std::string runtime_dir() {
    if (const char* xdg = std::getenv("XDG_RUNTIME_DIR"); xdg && *xdg) return std::string(xdg);
    return "/run/user/" + std::to_string(getuid());
}

inline std::string db_dir() {
    return get_home() + "/.local/share/devx-activity";
}

inline std::string db_path() {
    return db_dir() + "/activity.db";
}

inline std::string lock_path() {
    return runtime_dir() + "/devx-activity.lock";
}

inline bool which_exists(std::string_view cmd) {
    if (cmd.empty()) return false;
    if (cmd.find('/') != std::string_view::npos) return ::access(std::string(cmd).c_str(), X_OK) == 0;
    const char* pe = std::getenv("PATH");
    if (!pe) return false;
    std::string_view paths(pe);
    std::string cand;
    cand.reserve(256);
    while (!paths.empty()) {
        size_t pos = paths.find(':');
        std::string_view dir = (pos == std::string_view::npos) ? paths : paths.substr(0, pos);
        cand.clear();
        cand.append(dir.empty() ? "." : dir);
        if (cand.back() != '/') cand.push_back('/');
        cand.append(cmd);
        if (::access(cand.c_str(), X_OK) == 0) return true;
        if (pos == std::string_view::npos) break;
        paths.remove_prefix(pos + 1);
    }
    return false;
}

inline bool is_process_running(std::string_view comm_prefix) {
    std::error_code ec;
    for (const auto& entry : fs::directory_iterator("/proc", ec)) {
        if (ec) break;
        const std::string fname = entry.path().filename().string();
        if (fname.empty() || !std::isdigit(static_cast<unsigned char>(fname[0]))) continue;
        std::ifstream cf(entry.path() / "comm");
        std::string comm;
        if (std::getline(cf, comm)) {
            if (trim_sv(comm).starts_with(comm_prefix)) return true;
        }
    }
    return false;
}

// Detects both hyprlock and DevX-Desk's Quickshell lock.qml screen lock
inline bool is_lockscreen_running() {
    std::error_code ec;
    for (const auto& entry : fs::directory_iterator("/proc", ec)) {
        if (ec) break;
        const std::string fname = entry.path().filename().string();
        if (fname.empty() || !std::isdigit(static_cast<unsigned char>(fname[0]))) continue;
        std::ifstream cf(entry.path() / "comm");
        std::string comm;
        if (!std::getline(cf, comm)) continue;
        std::string_view cv = trim_sv(comm);
        if (cv.starts_with("hyprlock")) return true;
        if (cv.starts_with("quickshell") || cv.starts_with("noctalia-qs")) {
            std::ifstream cmdf(entry.path() / "cmdline", std::ios::binary);
            std::string cmdline((std::istreambuf_iterator<char>(cmdf)), std::istreambuf_iterator<char>());
            if (cmdline.find("lock.qml") != std::string::npos) return true;
        }
    }
    return false;
}

inline bool is_lock_active() {
    int fd = ::open(lock_path().c_str(), O_RDONLY | O_CLOEXEC);
    if (fd < 0) return false;
    bool locked = (::flock(fd, LOCK_EX | LOCK_NB) != 0 && (errno == EWOULDBLOCK || errno == EAGAIN));
    if (!locked) ::flock(fd, LOCK_UN);
    ::close(fd);
    return locked;
}

inline void spawn_detached(const std::vector<std::string>& args, std::string_view stdin_data = {}) {
    if (args.empty()) return;
    int in_pipe[2] = {-1, -1};
    if (!stdin_data.empty() && ::pipe2(in_pipe, O_CLOEXEC) != 0) return;

    pid_t p1 = ::fork();
    if (p1 < 0) {
        if (in_pipe[0] >= 0) { ::close(in_pipe[0]); ::close(in_pipe[1]); }
        return;
    }
    if (p1 == 0) {
        ::setsid();
        pid_t p2 = ::fork();
        if (p2 < 0) ::_exit(1);
        if (p2 > 0) ::_exit(0);

        int devnull = ::open("/dev/null", O_RDWR);
        if (in_pipe[0] >= 0) {
            ::dup2(in_pipe[0], STDIN_FILENO);
            ::close(in_pipe[0]);
            ::close(in_pipe[1]);
        } else if (devnull >= 0) {
            ::dup2(devnull, STDIN_FILENO);
        }
        if (devnull >= 0) {
            ::dup2(devnull, STDOUT_FILENO);
            ::dup2(devnull, STDERR_FILENO);
            if (devnull > 2) ::close(devnull);
        }
        std::vector<char*> cargv;
        cargv.reserve(args.size() + 1);
        for (const auto& a : args) cargv.push_back(const_cast<char*>(a.c_str()));
        cargv.push_back(nullptr);
        ::execvp(cargv[0], cargv.data());
        ::_exit(127);
    }
    if (in_pipe[0] >= 0) ::close(in_pipe[0]);
    if (in_pipe[1] >= 0) {
        const char* p = stdin_data.data();
        size_t left = stdin_data.size();
        while (left > 0) {
            ssize_t n = ::write(in_pipe[1], p, left);
            if (n < 0) { if (errno == EINTR) continue; break; }
            p += n;
            left -= static_cast<size_t>(n);
        }
        ::close(in_pipe[1]);
    }
    int st = 0;
    while (::waitpid(p1, &st, 0) < 0 && errno == EINTR) {}
}

inline void notify_gentle(const std::string& title, const std::string& body) {
    if (!which_exists("notify-send")) return;
    spawn_detached({"notify-send", "-a", "ActivityPulse", "-u", "low", title, body});
}

inline std::string day_string(std::time_t t) {
    std::tm lt {};
    localtime_r(&t, &lt);
    char buf[16];
    std::strftime(buf, sizeof(buf), "%Y-%m-%d", &lt);
    return std::string(buf);
}

inline std::time_t start_of_day(std::time_t t) {
    std::tm lt {};
    localtime_r(&t, &lt);
    lt.tm_hour = 0;
    lt.tm_min = 0;
    lt.tm_sec = 0;
    return std::mktime(&lt);
}

inline std::string fmt_duration(int64_t sec) {
    if (sec < 60) return std::to_string(sec) + "s";
    int64_t mins = sec / 60;
    int64_t hrs = mins / 60;
    mins %= 60;
    if (hrs > 0) return std::to_string(hrs) + "h " + std::to_string(mins) + "m";
    return std::to_string(mins) + "m";
}

// ---------------------------------------------------------------------------
// Native Battery Sysfs Reader (0 process spawns!)
// ---------------------------------------------------------------------------
struct BatteryInfo {
    bool present = false;
    int capacity = 100;
    std::string status = "Unknown";
    bool on_battery = false;
    double watts_now = 0.0;
    double energy_now_wh = 0.0;
    double energy_full_wh = 0.0;
    double energy_design_wh = 0.0;
    double health_pct = 100.0;
    int cycles = 0;
};

inline bool read_sysfs_i64(const fs::path& p, int64_t& out) {
    std::ifstream f(p);
    if (!f) return false;
    return static_cast<bool>(f >> out);
}

inline std::string read_sysfs_str(const fs::path& p) {
    std::ifstream f(p);
    std::string s;
    if (std::getline(f, s)) return std::string(trim_sv(s));
    return {};
}

BatteryInfo read_battery_sysfs() {
    BatteryInfo bi;
    std::error_code ec;
    fs::path bat_dir;
    for (const auto& e : fs::directory_iterator("/sys/class/power_supply", ec)) {
        if (ec) break;
        std::string name = e.path().filename().string();
        if (name.rfind("BAT", 0) == 0) {
            bat_dir = e.path();
            break;
        }
    }
    if (bat_dir.empty()) return bi;

    bi.present = true;
    int64_t cap = 0;
    if (read_sysfs_i64(bat_dir / "capacity", cap)) bi.capacity = static_cast<int>(std::clamp<int64_t>(cap, 0, 100));
    bi.status = read_sysfs_str(bat_dir / "status");
    bi.on_battery = (bi.status == "Discharging");

    int64_t cyc = 0;
    if (read_sysfs_i64(bat_dir / "cycle_count", cyc) && cyc >= 0) bi.cycles = static_cast<int>(cyc);

    int64_t volt_uv = 0;
    read_sysfs_i64(bat_dir / "voltage_now", volt_uv);
    double volt_v = (volt_uv > 0) ? (static_cast<double>(volt_uv) / 1e6) : 11.4;

    int64_t pwr_uw = 0;
    int64_t cur_ua = 0;
    if (read_sysfs_i64(bat_dir / "power_now", pwr_uw) && pwr_uw > 0) {
        bi.watts_now = static_cast<double>(pwr_uw) / 1e6;
    } else if (read_sysfs_i64(bat_dir / "current_now", cur_ua) && cur_ua > 0) {
        bi.watts_now = (static_cast<double>(cur_ua) / 1e6) * volt_v;
    }

    int64_t en_now = 0, en_full = 0, en_des = 0;
    if (read_sysfs_i64(bat_dir / "energy_now", en_now)) bi.energy_now_wh = static_cast<double>(en_now) / 1e6;
    if (read_sysfs_i64(bat_dir / "energy_full", en_full)) bi.energy_full_wh = static_cast<double>(en_full) / 1e6;
    if (read_sysfs_i64(bat_dir / "energy_full_design", en_des)) bi.energy_design_wh = static_cast<double>(en_des) / 1e6;

    if (bi.energy_full_wh <= 0.0) {
        int64_t ch_now = 0, ch_full = 0, ch_des = 0;
        if (read_sysfs_i64(bat_dir / "charge_now", ch_now)) bi.energy_now_wh = (static_cast<double>(ch_now) / 1e6) * volt_v;
        if (read_sysfs_i64(bat_dir / "charge_full", ch_full)) bi.energy_full_wh = (static_cast<double>(ch_full) / 1e6) * volt_v;
        if (read_sysfs_i64(bat_dir / "charge_full_design", ch_des)) bi.energy_design_wh = (static_cast<double>(ch_des) / 1e6) * volt_v;
    }

    if (bi.energy_design_wh > 0.0 && bi.energy_full_wh > 0.0) {
        bi.health_pct = std::min(100.0, std::round((bi.energy_full_wh / bi.energy_design_wh) * 1000.0) / 10.0);
    }
    return bi;
}

// ---------------------------------------------------------------------------
// Hyprland direct UNIX socket helpers (activewindow & monitors DPMS)
// ---------------------------------------------------------------------------
std::string hypr_request(std::string_view cmd) {
    const char* sig = std::getenv("HYPRLAND_INSTANCE_SIGNATURE");
    if (!sig || !*sig) return {};
    std::string sp = runtime_dir() + "/hypr/" + sig + "/.socket.sock";
    int fd = ::socket(AF_UNIX, SOCK_STREAM | SOCK_CLOEXEC, 0);
    if (fd < 0) return {};

    struct sockaddr_un addr {};
    addr.sun_family = AF_UNIX;
    if (sp.size() >= sizeof(addr.sun_path)) { ::close(fd); return {}; }
    std::strncpy(addr.sun_path, sp.c_str(), sizeof(addr.sun_path) - 1);

    struct timeval tv {0, 250000};
    ::setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &tv, sizeof(tv));
    ::setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &tv, sizeof(tv));

    if (::connect(fd, reinterpret_cast<struct sockaddr*>(&addr), sizeof(addr)) != 0) {
        ::close(fd);
        return {};
    }
    ssize_t wn = ::write(fd, cmd.data(), cmd.size());
    if (wn <= 0) { ::close(fd); return {}; }

    std::string out;
    out.reserve(2048);
    char buf[2048];
    for (;;) {
        ssize_t n = ::read(fd, buf, sizeof(buf));
        if (n > 0) out.append(buf, static_cast<size_t>(n));
        else break;
    }
    ::close(fd);
    return out;
}

struct ActiveWin {
    std::string app;
    std::string title;
    bool fullscreen = false;
};

ActiveWin query_active_window() {
    ActiveWin w;
    std::string raw = hypr_request("j/activewindow");
    if (raw.empty()) return w;
    try {
        auto j = json::parse(raw);
        if (j.is_object()) {
            w.app = j.value("class", std::string{});
            w.title = j.value("title", std::string{});
            int fs_val = j.value("fullscreen", 0);
            w.fullscreen = (fs_val != 0);
        }
    } catch (...) {}
    return w;
}

bool are_all_monitors_dpms_off() {
    std::string raw = hypr_request("j/monitors");
    if (raw.empty()) return false;
    try {
        auto arr = json::parse(raw);
        if (!arr.is_array() || arr.empty()) return false;
        for (const auto& m : arr) {
            if (m.value("dpmsStatus", true)) return false;
        }
        return true;
    } catch (...) {}
    return false;
}

// ---------------------------------------------------------------------------
// SQLite database wrapper
// ---------------------------------------------------------------------------
struct DbHandle {
    sqlite3* db = nullptr;
    ~DbHandle() { if (db) sqlite3_close(db); }
};

bool open_db(DbHandle& h) {
    std::error_code ec;
    fs::create_directories(db_dir(), ec);
    if (sqlite3_open(db_path().c_str(), &h.db) != SQLITE_OK) return false;

    static constexpr const char* kInitSql =
        "PRAGMA journal_mode=WAL;"
        "PRAGMA synchronous=NORMAL;"
        "PRAGMA busy_timeout=3000;"
        "PRAGMA temp_store=MEMORY;"
        "CREATE TABLE IF NOT EXISTS sessions ("
        "  id INTEGER PRIMARY KEY AUTOINCREMENT,"
        "  start_ts INTEGER NOT NULL,"
        "  end_ts INTEGER NOT NULL,"
        "  dur_sec INTEGER NOT NULL,"
        "  app TEXT NOT NULL,"
        "  title TEXT NOT NULL,"
        "  category TEXT NOT NULL,"
        "  on_battery INTEGER NOT NULL DEFAULT 0,"
        "  mwh_used REAL NOT NULL DEFAULT 0,"
        "  bat_pct_delta REAL NOT NULL DEFAULT 0,"
        "  avg_watts REAL NOT NULL DEFAULT 0"
        ");"
        "CREATE INDEX IF NOT EXISTS idx_sessions_start ON sessions(start_ts);"
        "CREATE TABLE IF NOT EXISTS battery_samples ("
        "  ts INTEGER PRIMARY KEY,"
        "  capacity INTEGER NOT NULL,"
        "  watts REAL NOT NULL,"
        "  on_battery INTEGER NOT NULL,"
        "  app TEXT NOT NULL"
        ");"
        "CREATE TABLE IF NOT EXISTS daily_rollup ("
        "  day TEXT NOT NULL,"
        "  app TEXT NOT NULL,"
        "  category TEXT NOT NULL,"
        "  dur_sec INTEGER NOT NULL,"
        "  on_battery_sec INTEGER NOT NULL,"
        "  mwh_used REAL NOT NULL,"
        "  bat_pct_delta REAL NOT NULL,"
        "  PRIMARY KEY(day, app, category)"
        ");"
        "CREATE TABLE IF NOT EXISTS mood_logs ("
        "  ts INTEGER PRIMARY KEY,"
        "  day TEXT NOT NULL,"
        "  mood INTEGER NOT NULL,"
        "  note TEXT NOT NULL"
        ");"
        "CREATE TABLE IF NOT EXISTS kv_config ("
        "  key TEXT PRIMARY KEY,"
        "  val TEXT NOT NULL"
        ");";

    char* errmsg = nullptr;
    int rc = sqlite3_exec(h.db, kInitSql, nullptr, nullptr, &errmsg);
    if (errmsg) sqlite3_free(errmsg);
    return rc == SQLITE_OK;
}

json default_config() {
    return {
        {"eye2020Enabled", true},
        {"eye2020Min", 20},
        {"stretchEnabled", true},
        {"stretchMin", 50},
        {"fatigueEnabled", true},
        {"fatigueMin", 150},
        {"windDownEnabled", true},
        {"windDownHour", 23},
        {"windDownMin", 30},
        {"dndActive", false},
        {"incognitoUntil", 0},
        {"obsidianVault", ""},
        {"ignoreList", json::array({"keepassxc", "quickshell", "polkit"})},
        {"limits", json::array({
            {{"target", "Media"}, {"limitMin", 90}}
        })},
        {"customRules", json::array()}
    };
}

json load_config(sqlite3* db) {
    json cfg = default_config();
    sqlite3_stmt* st = nullptr;
    if (sqlite3_prepare_v2(db, "SELECT val FROM kv_config WHERE key='config'", -1, &st, nullptr) == SQLITE_OK) {
        if (sqlite3_step(st) == SQLITE_ROW) {
            const unsigned char* txt = sqlite3_column_text(st, 0);
            if (txt) {
                try {
                    auto saved = json::parse(reinterpret_cast<const char*>(txt));
                    if (saved.is_object()) {
                        for (auto it = saved.begin(); it != saved.end(); ++it) {
                            cfg[it.key()] = it.value();
                        }
                    }
                } catch (...) {}
            }
        }
        sqlite3_finalize(st);
    }
    return cfg;
}

bool save_config(sqlite3* db, const json& cfg) {
    sqlite3_stmt* st = nullptr;
    if (sqlite3_prepare_v2(db, "INSERT OR REPLACE INTO kv_config(key, val) VALUES('config', ?)", -1, &st, nullptr) != SQLITE_OK) {
        return false;
    }
    std::string dump = cfg.dump();
    sqlite3_bind_text(st, 1, dump.c_str(), static_cast<int>(dump.size()), SQLITE_TRANSIENT);
    int rc = sqlite3_step(st);
    sqlite3_finalize(st);
    return rc == SQLITE_DONE;
}

// ---------------------------------------------------------------------------
// Smart App + Title Categorizer
// ---------------------------------------------------------------------------
std::string classify_window(std::string_view app, std::string_view title, const json& cfg) {
    // 1. User custom rules first: [{"match":"figma","category":"Dev/Code"}]
    if (cfg.contains("customRules") && cfg["customRules"].is_array()) {
        for (const auto& r : cfg["customRules"]) {
            if (!r.is_object()) continue;
            std::string m = r.value("match", std::string{});
            std::string c = r.value("category", std::string{});
            if (!m.empty() && !c.empty() && (icontains(app, m) || icontains(title, m))) {
                return c;
            }
        }
    }

    // 2. Title-aware browser classification
    bool is_browser = icontains(app, "firefox") || icontains(app, "zen") || icontains(app, "chrom") ||
                      icontains(app, "brave") || icontains(app, "vivaldi") || icontains(app, "opera") ||
                      icontains(app, "librewolf") || icontains(app, "qutebrowser");
    if (is_browser) {
        if (icontains(title, "youtube") || icontains(title, "twitch") || icontains(title, "netflix") ||
            icontains(title, "anime") || icontains(title, "vk video") || icontains(title, "rutube") ||
            icontains(title, "spotify") || icontains(title, "soundcloud")) {
            return "Media";
        }
        if (icontains(title, "github") || icontains(title, "gitlab") || icontains(title, "stackoverflow") ||
            icontains(title, "mdn") || icontains(title, "archwiki") || icontains(title, "localhost") ||
            icontains(title, "documentation") || icontains(title, "qt doc") || icontains(title, "cppreference")) {
            return "Dev/Code";
        }
        if (icontains(title, "arxiv") || icontains(title, "wikipedia") || icontains(title, "notion") ||
            icontains(title, "coursera") || icontains(title, "stepik") || icontains(title, "moodle") ||
            icontains(title, "overleaf") || icontains(title, ".pdf")) {
            return "Study/Notes";
        }
        if (icontains(title, "telegram") || icontains(title, "discord") || icontains(title, "slack") ||
            icontains(title, "whatsapp") || icontains(title, "mail") || icontains(title, "gmail")) {
            return "Comms";
        }
        return "Browser";
    }

    // 3. App-class classification
    if (icontains(app, "code") || icontains(app, "antigravity") || icontains(app, "cursor") ||
        icontains(app, "zed") || icontains(app, "neovide") || icontains(app, "jetbrains") ||
        icontains(app, "clion") || icontains(app, "pycharm") || icontains(app, "idea") ||
        icontains(app, "qtcreator") || icontains(app, "android-studio") || icontains(app, "godot") ||
        icontains(app, "blender") || icontains(app, "wireshark") || icontains(app, "insomnia") ||
        icontains(app, "postman") || icontains(app, "kicad")) {
        return "Dev/Code";
    }
    if (icontains(app, "obsidian") || icontains(app, "anki") || icontains(app, "zathura") ||
        icontains(app, "okular") || icontains(app, "evince") || icontains(app, "libreoffice") ||
        icontains(app, "logseq") || icontains(app, "xournal")) {
        return "Study/Notes";
    }
    if (icontains(app, "kitty") || icontains(app, "alacritty") || icontains(app, "foot") ||
        icontains(app, "wezterm") || icontains(app, "ghostty") || icontains(app, "konsole") ||
        icontains(app, "tmux")) {
        if (icontains(title, "nvim") || icontains(title, "vim") || icontains(title, "cargo") ||
            icontains(title, "git") || icontains(title, "gcc") || icontains(title, "cmake") ||
            icontains(title, "python")) {
            return "Dev/Code";
        }
        return "Terminal";
    }
    if (icontains(app, "mpv") || icontains(app, "vlc") || icontains(app, "spotify") ||
        icontains(app, "steam") || icontains(app, "gamescope") || icontains(app, "lutris") ||
        icontains(app, "obs") || icontains(app, "kdenlive") || icontains(app, "jellyfin")) {
        return "Media";
    }
    if (icontains(app, "telegram") || icontains(app, "discord") || icontains(app, "vesktop") ||
        icontains(app, "ayugram") || icontains(app, "element") || icontains(app, "slack") ||
        icontains(app, "thunderbird") || icontains(app, "signal")) {
        return "Comms";
    }
    return "System";
}

bool is_ignored_app(std::string_view app, const json& cfg) {
    if (app.empty()) return true;
    if (cfg.contains("ignoreList") && cfg["ignoreList"].is_array()) {
        for (const auto& it : cfg["ignoreList"]) {
            if (it.is_string() && icontains(app, it.get<std::string>())) return true;
        }
    }
    return false;
}

// ---------------------------------------------------------------------------
// 1. --daemon (Hyprland event socket2 + 5s sysfs battery + 30s WAL batch commit)
// ---------------------------------------------------------------------------
struct PendingSession {
    std::time_t start_ts = 0;
    std::time_t end_ts = 0;
    int64_t dur_sec = 0;
    std::string app;
    std::string title;
    std::string category;
    bool on_battery = false;
    double mwh_used = 0.0;
    double bat_pct_delta = 0.0;
    double watts_sum = 0.0;
    int watts_count = 0;
};

struct PendingSample {
    std::time_t ts = 0;
    int capacity = 100;
    double watts = 0.0;
    bool on_battery = false;
    std::string app;
};

void flush_batches(sqlite3* db, std::vector<PendingSession>& sess_buf, std::vector<PendingSample>& samp_buf) {
    if (sess_buf.empty() && samp_buf.empty()) return;
    char* errmsg = nullptr;
    if (sqlite3_exec(db, "BEGIN IMMEDIATE;", nullptr, nullptr, &errmsg) != SQLITE_OK) {
        if (errmsg) sqlite3_free(errmsg);
        return;
    }

    if (!sess_buf.empty()) {
        sqlite3_stmt* st = nullptr;
        if (sqlite3_prepare_v2(db,
            "INSERT INTO sessions(start_ts,end_ts,dur_sec,app,title,category,on_battery,mwh_used,bat_pct_delta,avg_watts) "
            "VALUES(?,?,?,?,?,?,?,?,?,?)", -1, &st, nullptr) == SQLITE_OK) {
            for (const auto& s : sess_buf) {
                double avg_w = (s.watts_count > 0) ? (s.watts_sum / s.watts_count) : 0.0;
                sqlite3_bind_int64(st, 1, static_cast<sqlite3_int64>(s.start_ts));
                sqlite3_bind_int64(st, 2, static_cast<sqlite3_int64>(s.end_ts));
                sqlite3_bind_int64(st, 3, static_cast<sqlite3_int64>(s.dur_sec));
                sqlite3_bind_text(st, 4, s.app.c_str(), static_cast<int>(s.app.size()), SQLITE_TRANSIENT);
                sqlite3_bind_text(st, 5, s.title.c_str(), static_cast<int>(s.title.size()), SQLITE_TRANSIENT);
                sqlite3_bind_text(st, 6, s.category.c_str(), static_cast<int>(s.category.size()), SQLITE_TRANSIENT);
                sqlite3_bind_int(st, 7, s.on_battery ? 1 : 0);
                sqlite3_bind_double(st, 8, s.mwh_used);
                sqlite3_bind_double(st, 9, s.bat_pct_delta);
                sqlite3_bind_double(st, 10, avg_w);
                sqlite3_step(st);
                sqlite3_reset(st);
            }
            sqlite3_finalize(st);
        }
        sess_buf.clear();
    }

    if (!samp_buf.empty()) {
        sqlite3_stmt* st = nullptr;
        if (sqlite3_prepare_v2(db,
            "INSERT OR REPLACE INTO battery_samples(ts,capacity,watts,on_battery,app) VALUES(?,?,?,?,?)",
            -1, &st, nullptr) == SQLITE_OK) {
            for (const auto& b : samp_buf) {
                sqlite3_bind_int64(st, 1, static_cast<sqlite3_int64>(b.ts));
                sqlite3_bind_int(st, 2, b.capacity);
                sqlite3_bind_double(st, 3, b.watts);
                sqlite3_bind_int(st, 4, b.on_battery ? 1 : 0);
                sqlite3_bind_text(st, 5, b.app.c_str(), static_cast<int>(b.app.size()), SQLITE_TRANSIENT);
                sqlite3_step(st);
                sqlite3_reset(st);
            }
            sqlite3_finalize(st);
        }
        samp_buf.clear();
    }

    if (sqlite3_exec(db, "COMMIT;", nullptr, nullptr, &errmsg) != SQLITE_OK) {
        if (errmsg) sqlite3_free(errmsg);
        sqlite3_exec(db, "ROLLBACK;", nullptr, nullptr, nullptr);
    }
}

void compress_old_sessions(sqlite3* db) {
    std::time_t cutoff = std::time(nullptr) - 30 * 86400;
    const std::string sql =
        "BEGIN IMMEDIATE;"
        "INSERT INTO daily_rollup(day,app,category,dur_sec,on_battery_sec,mwh_used,bat_pct_delta) "
        "SELECT date(start_ts,'unixepoch','localtime'), app, category, "
        "       SUM(dur_sec), SUM(CASE WHEN on_battery=1 THEN dur_sec ELSE 0 END), "
        "       SUM(mwh_used), SUM(bat_pct_delta) "
        "FROM sessions WHERE start_ts < " + std::to_string(cutoff) + " "
        "GROUP BY 1,2,3 "
        "ON CONFLICT(day,app,category) DO UPDATE SET "
        "  dur_sec=dur_sec+excluded.dur_sec,"
        "  on_battery_sec=on_battery_sec+excluded.on_battery_sec,"
        "  mwh_used=mwh_used+excluded.mwh_used,"
        "  bat_pct_delta=bat_pct_delta+excluded.bat_pct_delta;"
        "DELETE FROM sessions WHERE start_ts < " + std::to_string(cutoff) + ";"
        "DELETE FROM battery_samples WHERE ts < " + std::to_string(std::time(nullptr) - 7 * 86400) + ";"
        "COMMIT;";
    sqlite3_exec(db, sql.c_str(), nullptr, nullptr, nullptr);
}

int connect_hypr_socket2() {
    const char* sig = std::getenv("HYPRLAND_INSTANCE_SIGNATURE");
    if (!sig || !*sig) return -1;
    std::string sp = runtime_dir() + "/hypr/" + sig + "/.socket2.sock";
    int fd = ::socket(AF_UNIX, SOCK_STREAM | SOCK_CLOEXEC | SOCK_NONBLOCK, 0);
    if (fd < 0) return -1;
    struct sockaddr_un addr {};
    addr.sun_family = AF_UNIX;
    if (sp.size() >= sizeof(addr.sun_path)) { ::close(fd); return -1; }
    std::strncpy(addr.sun_path, sp.c_str(), sizeof(addr.sun_path) - 1);
    if (::connect(fd, reinterpret_cast<struct sockaddr*>(&addr), sizeof(addr)) != 0 && errno != EINPROGRESS) {
        ::close(fd);
        return -1;
    }
    return fd;
}

int cmd_daemon() {
    int lfd = ::open(lock_path().c_str(), O_RDWR | O_CREAT | O_CLOEXEC, 0600);
    if (lfd < 0) return 1;
    if (::flock(lfd, LOCK_EX | LOCK_NB) != 0) {
        ::close(lfd);
        return 0; // Another daemon instance already running
    }

    std::signal(SIGTERM, handle_signal);
    std::signal(SIGINT, handle_signal);

    DbHandle dbh;
    if (!open_db(dbh)) {
        ::close(lfd);
        return 1;
    }

    compress_old_sessions(dbh.db);
    json cfg = load_config(dbh.db);

    int sfd = connect_hypr_socket2();
    ActiveWin cur_win = query_active_window();
    std::time_t now = std::time(nullptr);

    PendingSession active;
    bool has_active = false;
    auto start_new_session = [&](std::time_t t) {
        if (!cur_win.app.empty() && !is_ignored_app(cur_win.app, cfg)) {
            active = PendingSession{};
            active.start_ts = t;
            active.end_ts = t;
            active.app = cur_win.app;
            active.title = cur_win.title.substr(0, 160);
            active.category = classify_window(cur_win.app, cur_win.title, cfg);
            has_active = true;
        } else {
            has_active = false;
        }
    };
    start_new_session(now);

    std::vector<PendingSession> sess_buf;
    std::vector<PendingSample> samp_buf;
    sess_buf.reserve(32);

    auto finish_active = [&](std::time_t t) {
        if (has_active && active.dur_sec >= 2) {
            active.end_ts = t;
            sess_buf.push_back(active);
        }
        has_active = false;
    };

    std::string sock_buf;
    sock_buf.reserve(4096);

    auto last_tick = SteadyClock::now();
    auto last_flush = SteadyClock::now();
    auto last_cfg_reload = SteadyClock::now();
    auto last_sample = SteadyClock::now() - std::chrono::minutes(10);
    auto last_event_time = SteadyClock::now();

    // Wellbeing counters (reset on pause/break)
    int64_t continuous_active_sec = 0;
    int64_t eye_accum_sec = 0;
    int64_t stretch_accum_sec = 0;
    bool fatigue_notified = false;
    std::string winddown_notified_day;
    std::set<std::string> limit_notified_today;
    std::string current_day = day_string(now);

    while (!g_stop_requested) {
        struct pollfd pfd { sfd, POLLIN, 0 };
        int nfds = (sfd >= 0) ? 1 : 0;
        int pr = ::poll(nfds ? &pfd : nullptr, static_cast<nfds_t>(nfds), 5000);

        if (pr > 0 && sfd >= 0) {
            if (pfd.revents & (POLLHUP | POLLERR)) {
                ::close(sfd);
                sfd = -1;
            } else if (pfd.revents & POLLIN) {
                char buf[2048];
                for (;;) {
                    ssize_t n = ::read(sfd, buf, sizeof(buf));
                    if (n > 0) {
                        sock_buf.append(buf, static_cast<size_t>(n));
                    } else if (n == 0) {
                        ::close(sfd);
                        sfd = -1;
                        break;
                    } else {
                        if (errno == EAGAIN || errno == EWOULDBLOCK) break;
                        ::close(sfd);
                        sfd = -1;
                        break;
                    }
                }

                size_t nl = 0;
                while ((nl = sock_buf.find('\n')) != std::string::npos) {
                    std::string line = sock_buf.substr(0, nl);
                    sock_buf.erase(0, nl + 1);
                    if (line.rfind("activewindow>>", 0) == 0) {
                        last_event_time = SteadyClock::now();
                        std::string_view rest = std::string_view(line).substr(14);
                        size_t comma = rest.find(',');
                        std::string new_app = std::string(comma == std::string_view::npos ? rest : rest.substr(0, comma));
                        std::string new_title = (comma == std::string_view::npos) ? std::string{} : std::string(rest.substr(comma + 1));
                        if (new_app != cur_win.app || new_title != cur_win.title) {
                            std::time_t t = std::time(nullptr);
                            finish_active(t);
                            cur_win.app = std::move(new_app);
                            cur_win.title = std::move(new_title);
                            start_new_session(t);
                        }
                    } else if (line.rfind("fullscreen>>", 0) == 0) {
                        cur_win.fullscreen = (line.size() > 12 && line[12] == '1');
                        last_event_time = SteadyClock::now();
                    } else if (line.rfind("workspacev2>>", 0) == 0) {
                        last_event_time = SteadyClock::now();
                    }
                }
            }
        }

        auto mono_now = SteadyClock::now();
        int64_t raw_dt = std::chrono::duration_cast<std::chrono::seconds>(mono_now - last_tick).count();
        if (raw_dt >= 5) {
            last_tick = mono_now;
            // Guard against suspend/resume or stalled tick dumping hours into one window
            int64_t dt_sec = std::min<int64_t>(raw_dt, 15);
            now = std::time(nullptr);

            if (sfd < 0) sfd = connect_hypr_socket2();

            // Reload config every 15s (picks up privacy/wellbeing changes from UI)
            if (std::chrono::duration_cast<std::chrono::seconds>(mono_now - last_cfg_reload).count() >= 15) {
                cfg = load_config(dbh.db);
                last_cfg_reload = mono_now;
            }

            std::string today = day_string(now);
            if (today != current_day) {
                current_day = today;
                limit_notified_today.clear();
                compress_old_sessions(dbh.db);
            }

            // Check pause conditions: Privacy / Lockscreen (lock.qml / hyprlock) / DPMS off / idle / suspend jump
            bool privacy_on = (cfg.value("incognitoUntil", int64_t(0)) > now);
            bool locked = is_lockscreen_running() || are_all_monitors_dpms_off();
            int64_t idle_sec = std::chrono::duration_cast<std::chrono::seconds>(mono_now - last_event_time).count();
            bool is_media_active = has_active && (active.category == "Media");
            bool idle_paused = (idle_sec > 180 && !is_media_active && !cur_win.fullscreen);
            bool suspend_jump = (raw_dt > 60);

            BatteryInfo bi = read_battery_sysfs();

            if (privacy_on || locked || idle_paused || suspend_jump) {
                finish_active(now);
                if (locked || suspend_jump || idle_sec > 300) {
                    continuous_active_sec = 0;
                    eye_accum_sec = 0;
                    stretch_accum_sec = 0;
                    fatigue_notified = false;
                }
            } else {
                if (!has_active && !cur_win.app.empty() && !is_ignored_app(cur_win.app, cfg)) {
                    start_new_session(now);
                }
                if (has_active) {
                    active.dur_sec += dt_sec;
                    active.end_ts = now;
                    active.on_battery = bi.on_battery;
                    if (bi.present && bi.watts_now > 0.05) {
                        double mwh = bi.watts_now * (static_cast<double>(dt_sec) / 3600.0) * 1000.0;
                        active.mwh_used += mwh;
                        if (bi.on_battery && bi.energy_full_wh > 0.1) {
                            active.bat_pct_delta += (mwh / (bi.energy_full_wh * 1000.0)) * 100.0;
                        }
                        active.watts_sum += bi.watts_now;
                        active.watts_count += 1;
                    }
                    // Split very long continuous sessions every 10 min so timeline & hourly charts stay exact
                    if (active.dur_sec >= 600) {
                        finish_active(now);
                        start_new_session(now);
                    }
                }

                // Sample battery every 5 min for 24h chart
                if (bi.present && std::chrono::duration_cast<std::chrono::seconds>(mono_now - last_sample).count() >= 300) {
                    samp_buf.push_back({now, bi.capacity, bi.watts_now, bi.on_battery, cur_win.app});
                    last_sample = mono_now;
                }

                // Wellbeing gentle notifications (suppressed in fullscreen video/games and Focus DND)
                continuous_active_sec += dt_sec;
                eye_accum_sec += dt_sec;
                stretch_accum_sec += dt_sec;

                bool dnd_on = cfg.value("dndActive", false);
                if (!cur_win.fullscreen && !dnd_on) {
                    int eye_lim = std::max(10, cfg.value("eye2020Min", 20)) * 60;
                    if (cfg.value("eye2020Enabled", true) && eye_accum_sec >= eye_lim) {
                        eye_accum_sec = 0;
                        notify_gentle("20-20-20 Eye Care", "Look 6m away for 20 seconds to relax your eyes.");
                    }

                    int str_lim = std::max(20, cfg.value("stretchMin", 50)) * 60;
                    if (cfg.value("stretchEnabled", true) && stretch_accum_sec >= str_lim) {
                        stretch_accum_sec = 0;
                        notify_gentle("Posture & Water Break", "50 min focused! Stand up, stretch & drink water.");
                    }

                    int fat_lim = std::max(60, cfg.value("fatigueMin", 150)) * 60;
                    if (cfg.value("fatigueEnabled", true) && !fatigue_notified && continuous_active_sec >= fat_lim) {
                        fatigue_notified = true;
                        notify_gentle("Fatigue Alert", "Over 2.5h without a break — try a 60s Box Breathing pause in ActivityPulse.");
                    }

                    if (cfg.value("windDownEnabled", true) && winddown_notified_day != today) {
                        std::tm lt {};
                        localtime_r(&now, &lt);
                        int wh = cfg.value("windDownHour", 23);
                        int wm = cfg.value("windDownMin", 30);
                        if (lt.tm_hour > wh || (lt.tm_hour == wh && lt.tm_min >= wm)) {
                            winddown_notified_day = today;
                            notify_gentle("Wind-Down Time", "Late evening — enable warm screen filter & wrap up for sleep.");
                        }
                    }

                    // Daily distraction limits check (once per target per day)
                    if (has_active && cfg.contains("limits") && cfg["limits"].is_array()) {
                        std::time_t sod = start_of_day(now);
                        for (const auto& lim : cfg["limits"]) {
                            if (!lim.is_object()) continue;
                            std::string target = lim.value("target", std::string{});
                            int lim_min = std::max(5, lim.value("limitMin", 60));
                            if (target.empty() || limit_notified_today.count(target)) continue;
                            if (active.category != target && !icontains(active.app, target)) continue;
                            int64_t used_sec = active.dur_sec;
                            sqlite3_stmt* lst = nullptr;
                            if (sqlite3_prepare_v2(dbh.db,
                                "SELECT COALESCE(SUM(dur_sec),0) FROM sessions WHERE start_ts >= ? AND (category = ? OR lower(app) LIKE '%' || lower(?) || '%')",
                                -1, &lst, nullptr) == SQLITE_OK) {
                                sqlite3_bind_int64(lst, 1, static_cast<sqlite3_int64>(sod));
                                sqlite3_bind_text(lst, 2, target.c_str(), static_cast<int>(target.size()), SQLITE_TRANSIENT);
                                sqlite3_bind_text(lst, 3, target.c_str(), static_cast<int>(target.size()), SQLITE_TRANSIENT);
                                if (sqlite3_step(lst) == SQLITE_ROW) used_sec += sqlite3_column_int64(lst, 0);
                                sqlite3_finalize(lst);
                            }
                            if (used_sec >= static_cast<int64_t>(lim_min) * 60) {
                                limit_notified_today.insert(target);
                                notify_gentle("Daily Limit Reached", target + " reached " + std::to_string(lim_min) + "m today.");
                            }
                        }
                    }
                }
            }

            // Batch COMMIT every 30s (minimizes SSD wakeups!)
            if (std::chrono::duration_cast<std::chrono::seconds>(mono_now - last_flush).count() >= 30) {
                if (has_active && active.dur_sec >= 15) {
                    finish_active(now);
                    start_new_session(now);
                }
                flush_batches(dbh.db, sess_buf, samp_buf);
                last_flush = mono_now;
            }
        }
    }

    finish_active(std::time(nullptr));
    flush_batches(dbh.db, sess_buf, samp_buf);
    if (sfd >= 0) ::close(sfd);
    ::flock(lfd, LOCK_UN);
    ::close(lfd);
    return 0;
}

// ---------------------------------------------------------------------------
// 2. --report <today|7d|30d> & --summary
// ---------------------------------------------------------------------------
struct AppAgg {
    std::string app;
    std::string category;
    int64_t sec = 0;
    int64_t on_bat_sec = 0;
    double mwh = 0.0;
    double bat_pct = 0.0;
    double watts_weighted = 0.0;
    int64_t watts_sec = 0;
};

json build_report(sqlite3* db, std::string_view period) {
    std::time_t now = std::time(nullptr);
    std::time_t today_start = start_of_day(now);
    int days = (period == "30d") ? 30 : (period == "7d" ? 7 : 1);
    std::time_t range_start = today_start - static_cast<std::time_t>(days - 1) * 86400;
    std::time_t prev_start = range_start - static_cast<std::time_t>(days) * 86400;
    std::time_t prev_end = range_start;

    json cfg = load_config(db);
    BatteryInfo bi = read_battery_sysfs();

    int64_t total_sec = 0;
    int64_t on_bat_sec = 0;
    int64_t on_ac_sec = 0;
    int64_t prev_total_sec = 0;
    int64_t deep_work_sec = 0;
    int64_t best_streak_sec = 0;
    int64_t cur_streak_sec = 0;
    std::string last_app;
    std::time_t last_end = 0;
    int context_switches = 0;

    std::map<std::string, AppAgg> app_map;
    std::map<std::string, int64_t> cat_map;
    struct HourSlot {
        int64_t total = 0, dev = 0, study = 0, browser = 0, media = 0, other = 0;
    };
    std::array<HourSlot, 24> hourly {};
    json timeline = json::array();
    json deep_sessions = json::array();

    // Query raw sessions in [range_start, now]
    {
        sqlite3_stmt* st = nullptr;
        if (sqlite3_prepare_v2(db,
            "SELECT start_ts,end_ts,dur_sec,app,title,category,on_battery,mwh_used,bat_pct_delta,avg_watts "
            "FROM sessions WHERE start_ts >= ? ORDER BY start_ts ASC", -1, &st, nullptr) == SQLITE_OK) {
            sqlite3_bind_int64(st, 1, static_cast<sqlite3_int64>(range_start));
            while (sqlite3_step(st) == SQLITE_ROW) {
                std::time_t s_ts = sqlite3_column_int64(st, 0);
                std::time_t e_ts = sqlite3_column_int64(st, 1);
                int64_t dur = sqlite3_column_int64(st, 2);
                const char* app_c = reinterpret_cast<const char*>(sqlite3_column_text(st, 3));
                const char* tit_c = reinterpret_cast<const char*>(sqlite3_column_text(st, 4));
                const char* cat_c = reinterpret_cast<const char*>(sqlite3_column_text(st, 5));
                bool on_bat = sqlite3_column_int(st, 6) != 0;
                double mwh = sqlite3_column_double(st, 7);
                double bpct = sqlite3_column_double(st, 8);
                double aw = sqlite3_column_double(st, 9);

                std::string app = app_c ? app_c : "Unknown";
                std::string title = tit_c ? tit_c : "";
                std::string cat = cat_c ? cat_c : "System";

                total_sec += dur;
                if (on_bat) on_bat_sec += dur;
                else on_ac_sec += dur;

                cat_map[cat] += dur;
                auto& ag = app_map[app];
                ag.app = app;
                if (ag.category.empty()) ag.category = cat;
                ag.sec += dur;
                if (on_bat) ag.on_bat_sec += dur;
                ag.mwh += mwh;
                ag.bat_pct += bpct;
                if (aw > 0.05) {
                    ag.watts_weighted += aw * static_cast<double>(dur);
                    ag.watts_sec += dur;
                }

                // Context switches & Deep Work streaks (>= 25m in Dev/Study/Terminal)
                bool is_focus_cat = (cat == "Dev/Code" || cat == "Study/Notes" || cat == "Terminal");
                if (!last_app.empty() && app != last_app && (s_ts - last_end) < 120) {
                    context_switches += 1;
                }
                if (is_focus_cat) {
                    if (last_end > 0 && (s_ts - last_end) <= 180) cur_streak_sec += dur;
                    else cur_streak_sec = dur;
                    if (cur_streak_sec > best_streak_sec) best_streak_sec = cur_streak_sec;
                } else if (dur >= 120) {
                    if (cur_streak_sec >= 1500) {
                        deep_work_sec += cur_streak_sec;
                        deep_sessions.push_back({
                            {"endTs", last_end},
                            {"durSec", cur_streak_sec},
                            {"app", last_app}
                        });
                    }
                    cur_streak_sec = 0;
                }
                last_app = app;
                last_end = e_ts;

                // Hourly bucket
                std::tm lt {};
                localtime_r(&s_ts, &lt);
                int h = std::clamp(lt.tm_hour, 0, 23);
                hourly[static_cast<size_t>(h)].total += dur;
                if (cat == "Dev/Code" || cat == "Terminal") hourly[static_cast<size_t>(h)].dev += dur;
                else if (cat == "Study/Notes") hourly[static_cast<size_t>(h)].study += dur;
                else if (cat == "Browser") hourly[static_cast<size_t>(h)].browser += dur;
                else if (cat == "Media") hourly[static_cast<size_t>(h)].media += dur;
                else hourly[static_cast<size_t>(h)].other += dur;

                // Today's timeline blocks
                if (s_ts >= today_start && timeline.size() < 240) {
                    int s_sod = static_cast<int>(std::clamp<int64_t>(s_ts - today_start, 0, 86399));
                    int e_sod = static_cast<int>(std::clamp<int64_t>(e_ts - today_start, s_sod + 1, 86400));
                    timeline.push_back({
                        {"startSec", s_sod},
                        {"endSec", e_sod},
                        {"durSec", dur},
                        {"app", app},
                        {"title", title},
                        {"category", cat},
                        {"avgWatts", std::round(aw * 10.0) / 10.0},
                        {"deepWork", is_focus_cat && dur >= 600}
                    });
                }
            }
            sqlite3_finalize(st);
        }
    }
    if (cur_streak_sec >= 1500) {
        deep_work_sec += cur_streak_sec;
        deep_sessions.push_back({{"endTs", last_end}, {"durSec", cur_streak_sec}, {"app", last_app}});
    }

    // Merge previous period total for delta comparison
    {
        sqlite3_stmt* st = nullptr;
        if (sqlite3_prepare_v2(db, "SELECT COALESCE(SUM(dur_sec),0) FROM sessions WHERE start_ts >= ? AND start_ts < ?", -1, &st, nullptr) == SQLITE_OK) {
            sqlite3_bind_int64(st, 1, static_cast<sqlite3_int64>(prev_start));
            sqlite3_bind_int64(st, 2, static_cast<sqlite3_int64>(prev_end));
            if (sqlite3_step(st) == SQLITE_ROW) prev_total_sec = sqlite3_column_int64(st, 0);
            sqlite3_finalize(st);
        }
    }

    // Focus Score (0..100)
    int64_t prod_sec = cat_map["Dev/Code"] + cat_map["Study/Notes"] + cat_map["Terminal"];
    int64_t dist_sec = cat_map["Media"];
    double prod_ratio = (total_sec > 0) ? (static_cast<double>(prod_sec) / static_cast<double>(total_sec)) : 0.0;
    double dist_ratio = (total_sec > 0) ? (static_cast<double>(dist_sec) / static_cast<double>(total_sec)) : 0.0;
    double hours_active = std::max(0.25, static_cast<double>(total_sec) / 3600.0);
    double sw_per_hr = std::round((static_cast<double>(context_switches) / hours_active) * 10.0) / 10.0;

    int focus_score = 0;
    if (total_sec > 0) {
        double raw_score = 45.0 + prod_ratio * 48.0 - dist_ratio * 28.0
                         + std::min(15.0, (static_cast<double>(deep_work_sec) / 3600.0) * 6.0)
                         - std::max(0.0, (sw_per_hr - 18.0) * 0.45);
        focus_score = std::clamp(static_cast<int>(std::round(raw_score)), 0, 100);
    }

    // Top apps sorted by time
    std::vector<AppAgg> sorted_apps;
    sorted_apps.reserve(app_map.size());
    for (auto& kv : app_map) sorted_apps.push_back(kv.second);
    std::sort(sorted_apps.begin(), sorted_apps.end(), [](const AppAgg& a, const AppAgg& b) { return a.sec > b.sec; });

    json top_apps = json::array();
    for (size_t i = 0; i < sorted_apps.size() && i < 20; ++i) {
        const auto& a = sorted_apps[i];
        double pct = (total_sec > 0) ? std::round((static_cast<double>(a.sec) / total_sec) * 1000.0) / 10.0 : 0.0;
        double avg_w = (a.watts_sec > 0) ? (a.watts_weighted / a.watts_sec) : (bi.watts_now > 0.5 ? bi.watts_now : 12.0);
        int est_life_min = (bi.energy_full_wh > 1.0 && avg_w > 1.0)
            ? static_cast<int>(std::round((bi.energy_full_wh / avg_w) * 60.0))
            : 0;
        top_apps.push_back({
            {"app", a.app},
            {"category", a.category},
            {"sec", a.sec},
            {"pct", pct},
            {"avgWatts", std::round(avg_w * 10.0) / 10.0},
            {"mwhUsed", std::round(a.mwh * 10.0) / 10.0},
            {"batPctDrain", std::round(a.bat_pct * 10.0) / 10.0},
            {"estBatteryLifeMin", est_life_min}
        });
    }

    // Categories summary
    json cats_arr = json::array();
    for (const auto& kv : cat_map) {
        double pct = (total_sec > 0) ? std::round((static_cast<double>(kv.second) / total_sec) * 1000.0) / 10.0 : 0.0;
        cats_arr.push_back({{"name", kv.first}, {"sec", kv.second}, {"pct", pct}});
    }

    // Hourly 24 array
    json hourly_arr = json::array();
    for (int h = 0; h < 24; ++h) {
        const auto& hs = hourly[static_cast<size_t>(h)];
        std::string top_c = "System";
        int64_t best_v = hs.other;
        if (hs.dev > best_v) { best_v = hs.dev; top_c = "Dev/Code"; }
        if (hs.study > best_v) { best_v = hs.study; top_c = "Study/Notes"; }
        if (hs.browser > best_v) { best_v = hs.browser; top_c = "Browser"; }
        if (hs.media > best_v) { best_v = hs.media; top_c = "Media"; }
        hourly_arr.push_back({
            {"hour", h},
            {"totalSec", hs.total},
            {"devSec", hs.dev},
            {"studySec", hs.study},
            {"browserSec", hs.browser},
            {"mediaSec", hs.media},
            {"otherSec", hs.other},
            {"topCategory", top_c}
        });
    }

    // 24h Battery curve
    json bat_curve = json::array();
    {
        std::array<double, 24> cap_sum {}, w_sum {};
        std::array<int, 24> cnt {};
        sqlite3_stmt* st = nullptr;
        if (sqlite3_prepare_v2(db, "SELECT ts,capacity,watts FROM battery_samples WHERE ts >= ?", -1, &st, nullptr) == SQLITE_OK) {
            sqlite3_bind_int64(st, 1, static_cast<sqlite3_int64>(now - 86400));
            while (sqlite3_step(st) == SQLITE_ROW) {
                std::time_t ts = sqlite3_column_int64(st, 0);
                std::tm lt {};
                localtime_r(&ts, &lt);
                int h = std::clamp(lt.tm_hour, 0, 23);
                cap_sum[static_cast<size_t>(h)] += sqlite3_column_int(st, 1);
                w_sum[static_cast<size_t>(h)] += sqlite3_column_double(st, 2);
                cnt[static_cast<size_t>(h)] += 1;
            }
            sqlite3_finalize(st);
        }
        // Always inject live current hour point so chart is populated immediately
        std::tm cur_tm {};
        localtime_r(&now, &cur_tm);
        int cur_h = std::clamp(cur_tm.tm_hour, 0, 23);
        if (bi.present && cnt[static_cast<size_t>(cur_h)] == 0) {
            cap_sum[static_cast<size_t>(cur_h)] = bi.capacity;
            w_sum[static_cast<size_t>(cur_h)] = bi.watts_now;
            cnt[static_cast<size_t>(cur_h)] = 1;
        }
        for (int h = 0; h < 24; ++h) {
            size_t idx = static_cast<size_t>(h);
            bat_curve.push_back({
                {"hour", h},
                {"hasData", cnt[idx] > 0},
                {"capacity", cnt[idx] > 0 ? std::round(cap_sum[idx] / cnt[idx]) : -1},
                {"watts", cnt[idx] > 0 ? std::round((w_sum[idx] / cnt[idx]) * 10.0) / 10.0 : 0.0}
            });
        }
    }

    // Limits status (today's usage vs limitMin)
    json limits_status = json::array();
    if (cfg.contains("limits") && cfg["limits"].is_array()) {
        for (const auto& lim : cfg["limits"]) {
            if (!lim.is_object()) continue;
            std::string target = lim.value("target", std::string{});
            int lim_min = std::max(5, lim.value("limitMin", 60));
            int64_t used_sec = 0;
            if (cat_map.count(target)) used_sec += cat_map[target];
            for (const auto& a : sorted_apps) {
                if (icontains(a.app, target)) used_sec += a.sec;
            }
            limits_status.push_back({
                {"target", target},
                {"limitMin", lim_min},
                {"usedMin", static_cast<int>(used_sec / 60)},
                {"pct", std::min(100, static_cast<int>((used_sec * 100) / (lim_min * 60)))}
            });
        }
    }

    // Mood logs (today + recent 7)
    json recent_moods = json::array();
    json today_mood = nullptr;
    std::string today_str = day_string(now);
    {
        sqlite3_stmt* st = nullptr;
        if (sqlite3_prepare_v2(db, "SELECT ts,day,mood,note FROM mood_logs ORDER BY ts DESC LIMIT 7", -1, &st, nullptr) == SQLITE_OK) {
            while (sqlite3_step(st) == SQLITE_ROW) {
                const char* d_c = reinterpret_cast<const char*>(sqlite3_column_text(st, 1));
                const char* n_c = reinterpret_cast<const char*>(sqlite3_column_text(st, 3));
                json m = {
                    {"ts", sqlite3_column_int64(st, 0)},
                    {"day", d_c ? d_c : ""},
                    {"mood", sqlite3_column_int(st, 2)},
                    {"note", n_c ? n_c : ""}
                };
                if (today_mood.is_null() && m["day"] == today_str) today_mood = m;
                recent_moods.push_back(std::move(m));
            }
            sqlite3_finalize(st);
        }
    }

    // Full 12-month GitHub-style calendar heatmap (53 weeks x 7 days, Jan..Dec, 2h -> 10h+ intensity)
    json daily_heatmap = json::array();
    int active_days_yr = 0;
    int cur_day_streak = 0;
    int best_day_streak = 0;
    int64_t total_sec_yr = 0;
    int total_cols = 53;
    {
        std::map<std::string, int64_t> day_totals;

        std::tm today_tm {};
        localtime_r(&today_start, &today_tm);

        // Start on Monday of the week containing Jan 1 of current year (full 12 months Jan..Dec)
        std::tm jan1_tm {};
        jan1_tm.tm_year = today_tm.tm_year;
        jan1_tm.tm_mon = 0;
        jan1_tm.tm_mday = 1;
        jan1_tm.tm_isdst = -1;
        std::time_t jan1_ts = std::mktime(&jan1_tm);
        localtime_r(&jan1_ts, &jan1_tm);
        int jan1_dow = (jan1_tm.tm_wday + 6) % 7; // Mon=0..Sun=6
        std::time_t grid_start = jan1_ts - static_cast<std::time_t>(jan1_dow) * 86400;

        // End on Sunday of the week containing Dec 31 of current year
        std::tm dec31_tm {};
        dec31_tm.tm_year = today_tm.tm_year;
        dec31_tm.tm_mon = 11;
        dec31_tm.tm_mday = 31;
        dec31_tm.tm_isdst = -1;
        std::time_t dec31_ts = std::mktime(&dec31_tm);
        localtime_r(&dec31_ts, &dec31_tm);
        int dec31_dow = (dec31_tm.tm_wday + 6) % 7;
        std::time_t grid_end = dec31_ts + static_cast<std::time_t>(6 - dec31_dow) * 86400;

        int total_days = static_cast<int>((grid_end - grid_start) / 86400) + 1;
        total_days = std::clamp(total_days, 364, 378);
        total_cols = total_days / 7;

        sqlite3_stmt* st = nullptr;
        if (sqlite3_prepare_v2(db,
            "SELECT date(start_ts,'unixepoch','localtime'), COALESCE(SUM(dur_sec),0) "
            "FROM sessions WHERE start_ts >= ? GROUP BY 1", -1, &st, nullptr) == SQLITE_OK) {
            sqlite3_bind_int64(st, 1, static_cast<sqlite3_int64>(grid_start));
            while (sqlite3_step(st) == SQLITE_ROW) {
                const char* dc = reinterpret_cast<const char*>(sqlite3_column_text(st, 0));
                if (dc) day_totals[dc] += sqlite3_column_int64(st, 1);
            }
            sqlite3_finalize(st);
        }
        if (sqlite3_prepare_v2(db,
            "SELECT day, COALESCE(SUM(dur_sec),0) FROM daily_rollup WHERE day >= ? GROUP BY 1",
            -1, &st, nullptr) == SQLITE_OK) {
            std::string cut_day = day_string(grid_start);
            sqlite3_bind_text(st, 1, cut_day.c_str(), static_cast<int>(cut_day.size()), SQLITE_TRANSIENT);
            while (sqlite3_step(st) == SQLITE_ROW) {
                const char* dc = reinterpret_cast<const char*>(sqlite3_column_text(st, 0));
                if (dc) day_totals[dc] += sqlite3_column_int64(st, 1);
            }
            sqlite3_finalize(st);
        }

        static constexpr const char* kMonths[12] = {
            "Jan","Feb","Mar","Apr","May","Jun","Jul","Aug","Sep","Oct","Nov","Dec"
        };

        int run_streak = 0;
        for (int i = 0; i < total_days; ++i) {
            std::time_t dt = grid_start + static_cast<std::time_t>(i) * 86400;
            std::tm tm_d {};
            localtime_r(&dt, &tm_d);
            bool in_year = (tm_d.tm_year == today_tm.tm_year);
            bool is_future = (dt > today_start);
            bool is_today = (dt == today_start);
            std::string dstr = day_string(dt);
            int64_t sec = (!in_year || is_future) ? 0 : (day_totals.count(dstr) ? day_totals[dstr] : 0);

            // GitHub-style intensity tuned to laptop screen time:
            //   0: < 30m (empty)
            //   1: 30m .. 2.5h (~2h -> subtle tint)
            //   2: 2.5h .. 5.5h (medium)
            //   3: 5.5h .. 10h  (strong)
            //   4: >= 10h       (full saturated color!)
            int lvl = 0;
            if (sec >= 36000) lvl = 4;      // >= 10h
            else if (sec >= 19800) lvl = 3; // >= 5.5h
            else if (sec >= 9000) lvl = 2;  // >= 2.5h
            else if (sec >= 1800) lvl = 1;  // >= 30m (~2h bucket)

            if (in_year && !is_future) {
                total_sec_yr += sec;
                if (sec >= 1800) {
                    ++active_days_yr;
                    ++run_streak;
                    if (run_streak > best_day_streak) best_day_streak = run_streak;
                } else {
                    run_streak = 0;
                }
                if (is_today) cur_day_streak = run_streak;
            }

            daily_heatmap.push_back({
                {"day", dstr},
                {"sec", sec},
                {"level", lvl},
                {"future", is_future},
                {"inYear", in_year},
                {"today", is_today},
                {"month", kMonths[std::clamp(tm_d.tm_mon, 0, 11)]},
                {"dom", tm_d.tm_mday},
                {"dow", i % 7},
                {"col", i / 7}
            });
        }
    }

    int64_t inc_until = cfg.value("incognitoUntil", int64_t(0));
    int64_t priv_rem = (inc_until > now) ? (inc_until - now) : 0;
    double delta_pct = (prev_total_sec > 60)
        ? std::round(((static_cast<double>(total_sec - prev_total_sec) / prev_total_sec) * 100.0))
        : 0.0;

    return {
        {"ok", true},
        {"period", std::string(period)},
        {"daemonRunning", is_lock_active()},
        {"privacyRemainingSec", priv_rem},
        {"totalSec", total_sec},
        {"prevTotalSec", prev_total_sec},
        {"deltaPct", delta_pct},
        {"onBatterySec", on_bat_sec},
        {"onAcSec", on_ac_sec},
        {"focusScore", focus_score},
        {"deepWorkSec", deep_work_sec},
        {"bestStreakSec", best_streak_sec},
        {"contextSwitchesPerHour", sw_per_hr},
        {"topApps", top_apps},
        {"categories", cats_arr},
        {"hourly", hourly_arr},
        {"batteryCurve", bat_curve},
        {"timeline", timeline},
        {"dailyHeatmap", daily_heatmap},
        {"heatmapStats", {
            {"activeDays", active_days_yr},
            {"currentStreakDays", cur_day_streak},
            {"longestStreakDays", best_day_streak},
            {"totalHours", std::round((static_cast<double>(total_sec_yr) / 3600.0) * 10.0) / 10.0},
            {"cols", total_cols}
        }},
        {"deepSessions", deep_sessions},
        {"limitsStatus", limits_status},
        {"todayMood", today_mood},
        {"recentMoods", recent_moods},
        {"config", cfg},
        {"battery", {
            {"present", bi.present},
            {"capacity", bi.capacity},
            {"status", bi.status},
            {"onBattery", bi.on_battery},
            {"wattsNow", std::round(bi.watts_now * 10.0) / 10.0},
            {"healthPct", bi.health_pct},
            {"cycles", bi.cycles},
            {"energyFullWh", std::round(bi.energy_full_wh * 10.0) / 10.0},
            {"energyNowWh", std::round(bi.energy_now_wh * 10.0) / 10.0}
        }}
    };
}

int cmd_summary(sqlite3* db) {
    auto rep = build_report(db, "today");
    std::string top_app;
    if (rep["topApps"].is_array() && !rep["topApps"].empty()) {
        top_app = rep["topApps"][0].value("app", std::string{});
    }
    json out = {
        {"ok", true},
        {"daemonRunning", rep["daemonRunning"]},
        {"privacyActive", rep["privacyRemainingSec"].get<int64_t>() > 0},
        {"totalSec", rep["totalSec"]},
        {"focusScore", rep["focusScore"]},
        {"deepWorkSec", rep["deepWorkSec"]},
        {"topApp", top_app},
        {"wattsNow", rep["battery"]["wattsNow"]},
        {"capacity", rep["battery"]["capacity"]},
        {"status", rep["battery"]["status"]}
    };
    std::cout << out.dump() << '\n';
    return 0;
}

// ---------------------------------------------------------------------------
// 3. Config, Mood, Privacy & Markdown / Obsidian Export
// ---------------------------------------------------------------------------
int cmd_set_config_stdin(sqlite3* db) {
    std::string input((std::istreambuf_iterator<char>(std::cin)), std::istreambuf_iterator<char>());
    json cur = load_config(db);
    try {
        auto patch = json::parse(input);
        if (patch.is_object()) {
            for (auto it = patch.begin(); it != patch.end(); ++it) cur[it.key()] = it.value();
        }
    } catch (...) {
        std::cout << json({{"ok", false}, {"error", "Invalid JSON config"}}).dump() << '\n';
        return 1;
    }
    bool ok = save_config(db, cur);
    std::cout << json({{"ok", ok}, {"config", cur}}).dump() << '\n';
    return ok ? 0 : 1;
}

int cmd_log_mood_stdin(sqlite3* db) {
    std::string input((std::istreambuf_iterator<char>(std::cin)), std::istreambuf_iterator<char>());
    int mood = 3;
    std::string note;
    try {
        auto j = json::parse(input);
        mood = std::clamp(j.value("mood", 3), 1, 5);
        note = j.value("note", std::string{});
        if (note.size() > 280) note.resize(280);
    } catch (...) {
        std::cout << json({{"ok", false}, {"error", "Invalid mood JSON"}}).dump() << '\n';
        return 1;
    }
    std::time_t now = std::time(nullptr);
    std::string dstr = day_string(now);
    sqlite3_stmt* st = nullptr;
    if (sqlite3_prepare_v2(db, "INSERT OR REPLACE INTO mood_logs(ts,day,mood,note) VALUES(?,?,?,?)", -1, &st, nullptr) != SQLITE_OK) {
        std::cout << json({{"ok", false}, {"error", "SQLite prepare failed"}}).dump() << '\n';
        return 1;
    }
    sqlite3_bind_int64(st, 1, static_cast<sqlite3_int64>(now));
    sqlite3_bind_text(st, 2, dstr.c_str(), static_cast<int>(dstr.size()), SQLITE_TRANSIENT);
    sqlite3_bind_int(st, 3, mood);
    sqlite3_bind_text(st, 4, note.c_str(), static_cast<int>(note.size()), SQLITE_TRANSIENT);
    int rc = sqlite3_step(st);
    sqlite3_finalize(st);
    std::cout << json({{"ok", rc == SQLITE_DONE}, {"day", dstr}, {"mood", mood}}).dump() << '\n';
    return (rc == SQLITE_DONE) ? 0 : 1;
}

int cmd_privacy(sqlite3* db, int minutes) {
    json cfg = load_config(db);
    std::time_t now = std::time(nullptr);
    int64_t until = (minutes > 0) ? (now + static_cast<int64_t>(minutes) * 60) : 0;
    cfg["incognitoUntil"] = until;
    bool ok = save_config(db, cfg);
    std::cout << json({{"ok", ok}, {"privacyRemainingSec", until > now ? (until - now) : 0}}).dump() << '\n';
    return ok ? 0 : 1;
}

int cmd_export_md(sqlite3* db, std::string_view period, std::string vault_path) {
    auto rep = build_report(db, period);
    std::time_t now = std::time(nullptr);
    std::string dstr = day_string(now);

    if (vault_path.empty()) {
        vault_path = rep["config"].value("obsidianVault", std::string{});
    }

    std::ostringstream md;
    md << "---\n"
       << "date: " << dstr << "\n"
       << "period: " << period << "\n"
       << "focus_score: " << rep["focusScore"].get<int>() << "\n"
       << "screen_time_min: " << (rep["totalSec"].get<int64_t>() / 60) << "\n"
       << "tags: [activitypulse, wellbeing, devx]\n"
       << "---\n\n"
       << "# ActivityPulse Report — " << dstr << " (" << period << ")\n\n"
       << "- **Screen Time:** " << fmt_duration(rep["totalSec"].get<int64_t>())
       << " (Battery: " << fmt_duration(rep["onBatterySec"].get<int64_t>())
       << " / AC: " << fmt_duration(rep["onAcSec"].get<int64_t>()) << ")\n"
       << "- **Focus Score:** " << rep["focusScore"].get<int>() << "/100\n"
       << "- **Deep Work:** " << fmt_duration(rep["deepWorkSec"].get<int64_t>())
       << " · Best streak: " << fmt_duration(rep["bestStreakSec"].get<int64_t>()) << "\n"
       << "- **Context Switches:** " << rep["contextSwitchesPerHour"].get<double>() << "/hr\n"
       << "- **Battery Health:** " << rep["battery"]["healthPct"].get<double>() << "% ("
       << rep["battery"]["cycles"].get<int>() << " cycles, now " << rep["battery"]["wattsNow"].get<double>() << "W)\n\n"
       << "## Top Applications\n\n"
       << "| App | Category | Time | Share | Avg Power | Battery Drain |\n"
       << "|---|---|---:|---:|---:|---:|\n";

    for (const auto& a : rep["topApps"]) {
        md << "| " << a["app"].get<std::string>()
           << " | " << a["category"].get<std::string>()
           << " | " << fmt_duration(a["sec"].get<int64_t>())
           << " | " << a["pct"].get<double>() << "%"
           << " | " << a["avgWatts"].get<double>() << " W"
           << " | " << a["batPctDrain"].get<double>() << "% |\n";
    }

    if (!rep["todayMood"].is_null()) {
        md << "\n## Wellbeing Check-In\n\n"
           << "- **Mood:** " << rep["todayMood"]["mood"].get<int>() << "/5\n"
           << "- **Note:** " << rep["todayMood"]["note"].get<std::string>() << "\n";
    }

    std::string content = md.str();
    bool copied = false;
    if (which_exists("wl-copy")) {
        spawn_detached({"wl-copy"}, content);
        copied = true;
    }

    std::string saved_file;
    if (!vault_path.empty()) {
        std::error_code ec;
        fs::path out_dir = fs::path(vault_path) / "ActivityPulse";
        fs::create_directories(out_dir, ec);
        fs::path out_file = out_dir / (dstr + "-" + std::string(period) + ".md");
        fs::path tmp = out_file;
        tmp += ".tmp." + std::to_string(getpid());
        int fd = ::open(tmp.c_str(), O_WRONLY | O_CREAT | O_TRUNC | O_CLOEXEC, 0644);
        if (fd >= 0) {
            ssize_t ignored = ::write(fd, content.data(), content.size());
            (void)ignored;
            ::close(fd);
            fs::rename(tmp, out_file, ec);
            if (!ec) saved_file = out_file.string();
            else ::unlink(tmp.c_str());
        }
    }

    std::cout << json({
        {"ok", true},
        {"copied", copied},
        {"savedPath", saved_file}
    }).dump() << '\n';
    return 0;
}

} // namespace

int main(int argc, char** argv) {
    std::ios::sync_with_stdio(false);
    std::cin.tie(nullptr);
    std::signal(SIGPIPE, SIG_IGN);

    std::string_view cmd = (argc > 1) ? std::string_view(argv[1]) : std::string_view("--summary");

    if (cmd == "--daemon") {
        return cmd_daemon();
    }

    DbHandle dbh;
    if (!open_db(dbh)) {
        std::cout << json({{"ok", false}, {"error", "Failed to open SQLite database"}}).dump() << '\n';
        return 1;
    }

    if (cmd == "--summary") {
        return cmd_summary(dbh.db);
    }
    if (cmd == "--report") {
        std::string_view p = (argc >= 3) ? std::string_view(argv[2]) : std::string_view("today");
        std::cout << build_report(dbh.db, p).dump() << '\n';
        return 0;
    }
    if (cmd == "--set-config-stdin") {
        return cmd_set_config_stdin(dbh.db);
    }
    if (cmd == "--log-mood-stdin") {
        return cmd_log_mood_stdin(dbh.db);
    }
    if (cmd == "--privacy") {
        int mins = (argc >= 3) ? std::atoi(argv[2]) : 15;
        return cmd_privacy(dbh.db, mins);
    }
    if (cmd == "--export-md") {
        std::string_view p = (argc >= 3) ? std::string_view(argv[2]) : std::string_view("today");
        std::string vp = (argc >= 4) ? std::string(argv[3]) : std::string{};
        return cmd_export_md(dbh.db, p, vp);
    }

    std::cout << json({{"ok", false}, {"error", "Unknown command: " + std::string(cmd)}}).dump() << '\n';
    return 1;
}
