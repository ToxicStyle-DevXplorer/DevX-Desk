#include <algorithm>
#include <cerrno>
#include <chrono>
#include <cmath>
#include <csignal>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <fcntl.h>
#include <filesystem>
#include <fstream>
#include <iostream>
#include <nlohmann/json.hpp>
#include <poll.h>
#include <pwd.h>
#include <regex>
#include <sstream>
#include <string>
#include <string_view>
#include <sys/socket.h>
#include <sys/types.h>
#include <sys/un.h>
#include <sys/wait.h>
#include <thread>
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

std::string capitalize_first(std::string s) {
    if (!s.empty()) s[0] = static_cast<char>(std::toupper(static_cast<unsigned char>(s[0])));
    return s;
}

std::string get_home() {
    if (const char* h = std::getenv("HOME"); h && *h) return std::string(h);
    if (struct passwd* pw = getpwuid(getuid()); pw && pw->pw_dir) return std::string(pw->pw_dir);
    return "/tmp";
}

fs::path hypr_lua_path() {
    std::error_code ec;
    fs::path p = fs::path(get_home()) / ".config" / "hypr" / "hyprland.lua";
    fs::path can = fs::weakly_canonical(p, ec);
    return ec ? p : can;
}

std::string read_file_raw(const fs::path& p) {
    std::ifstream f(p, std::ios::in | std::ios::binary);
    if (!f) return {};
    return std::string((std::istreambuf_iterator<char>(f)), std::istreambuf_iterator<char>());
}

bool atomic_write_file(const fs::path& raw_path, std::string_view data) {
    std::error_code ec;
    fs::path target = fs::weakly_canonical(raw_path, ec);
    if (ec || target.empty()) target = raw_path;
    if (target.has_parent_path()) fs::create_directories(target.parent_path(), ec);

    fs::path tmp = target;
    tmp += ".tmp." + std::to_string(getpid());

    int fd = ::open(tmp.c_str(), O_WRONLY | O_CREAT | O_TRUNC | O_CLOEXEC, 0644);
    if (fd < 0) return false;
    const char* p = data.data();
    size_t left = data.size();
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

bool which_exists(std::string_view exe) {
    if (exe.empty()) return false;
    const char* path_env = std::getenv("PATH");
    if (!path_env) return false;
    std::string_view psv(path_env);
    size_t st = 0;
    std::string full;
    full.reserve(128);
    while (st <= psv.size()) {
        size_t col = psv.find(':', st);
        std::string_view dir = (col == std::string_view::npos) ? psv.substr(st) : psv.substr(st, col - st);
        if (!dir.empty()) {
            full.assign(dir);
            if (full.back() != '/') full.push_back('/');
            full.append(exe);
            if (::access(full.c_str(), X_OK) == 0) return true;
        }
        if (col == std::string_view::npos) break;
        st = col + 1;
    }
    return false;
}

struct CmdResult {
    int exit_code = -1;
    std::string out;
    std::string err;
};

CmdResult run_cmd(const std::vector<std::string>& args, int timeout_ms = 5000) {
    CmdResult res;
    if (args.empty()) return res;
    int op[2], ep[2];
    if (::pipe2(op, O_CLOEXEC) != 0) return res;
    if (::pipe2(ep, O_CLOEXEC) != 0) { ::close(op[0]); ::close(op[1]); return res; }

    pid_t pid = ::fork();
    if (pid < 0) {
        ::close(op[0]); ::close(op[1]); ::close(ep[0]); ::close(ep[1]);
        return res;
    }
    if (pid == 0) {
        ::setpgid(0, 0);
        int dn = ::open("/dev/null", O_RDONLY);
        if (dn >= 0) { ::dup2(dn, STDIN_FILENO); if (dn > 2) ::close(dn); }
        ::dup2(op[1], STDOUT_FILENO);
        ::dup2(ep[1], STDERR_FILENO);
        ::close(op[0]); ::close(op[1]); ::close(ep[0]); ::close(ep[1]);
        ::setenv("LC_ALL", "C", 1);
        std::vector<char*> argv;
        argv.reserve(args.size() + 1);
        for (const auto& a : args) argv.push_back(const_cast<char*>(a.c_str()));
        argv.push_back(nullptr);
        ::execvp(argv[0], argv.data());
        ::_exit(127);
    }
    ::close(op[1]); ::close(ep[1]);
    auto set_nb = [](int fd) { int fl = ::fcntl(fd, F_GETFL, 0); if (fl >= 0) ::fcntl(fd, F_SETFL, fl | O_NONBLOCK); };
    set_nb(op[0]); set_nb(ep[0]);

    res.out.reserve(8192);
    bool o_open = true, e_open = true, timed_out = false;
    auto deadline = std::chrono::steady_clock::now() + std::chrono::milliseconds(timeout_ms);
    char buf[4096];

    while (o_open || e_open) {
        auto now = std::chrono::steady_clock::now();
        int rem = static_cast<int>(std::chrono::duration_cast<std::chrono::milliseconds>(deadline - now).count());
        if (rem <= 0) { timed_out = true; break; }
        struct pollfd pfds[2];
        int nfds = 0, io = -1, ie = -1;
        if (o_open) { io = nfds; pfds[nfds++] = { op[0], POLLIN, 0 }; }
        if (e_open) { ie = nfds; pfds[nfds++] = { ep[0], POLLIN, 0 }; }
        int pr = ::poll(pfds, static_cast<nfds_t>(nfds), rem);
        if (pr < 0) { if (errno == EINTR) continue; break; }
        if (pr == 0) { timed_out = true; break; }
        if (io >= 0 && (pfds[io].revents & (POLLIN | POLLHUP | POLLERR))) {
            ssize_t n = ::read(op[0], buf, sizeof(buf));
            if (n > 0) res.out.append(buf, static_cast<size_t>(n));
            else if (n == 0 || (errno != EAGAIN && errno != EWOULDBLOCK && errno != EINTR)) o_open = false;
        }
        if (ie >= 0 && (pfds[ie].revents & (POLLIN | POLLHUP | POLLERR))) {
            ssize_t n = ::read(ep[0], buf, sizeof(buf));
            if (n > 0) res.err.append(buf, static_cast<size_t>(n));
            else if (n == 0 || (errno != EAGAIN && errno != EWOULDBLOCK && errno != EINTR)) e_open = false;
        }
    }
    ::close(op[0]); ::close(ep[0]);
    if (timed_out) ::kill(-pid, SIGKILL);
    int st = 0;
    while (::waitpid(pid, &st, 0) < 0 && errno == EINTR) {}
    if (!timed_out && WIFEXITED(st)) res.exit_code = WEXITSTATUS(st);
    return res;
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
                out.reserve(16384);
                char buf[8192];
                struct pollfd pf { fd, POLLIN, 0 };
                while (::poll(&pf, 1, 300) > 0) {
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

std::string format_hz(double hz_val) {
    if (std::abs(hz_val - std::round(hz_val)) < 0.05) {
        return std::to_string(static_cast<int>(std::llround(hz_val)));
    }
    char buf[32];
    std::snprintf(buf, sizeof(buf), "%.2f", hz_val);
    std::string s(buf);
    while (!s.empty() && s.back() == '0') s.pop_back();
    if (!s.empty() && s.back() == '.') s.pop_back();
    return s;
}

std::string format_scale(double sc) {
    char buf[32];
    std::snprintf(buf, sizeof(buf), "%.2f", sc);
    std::string s(buf);
    while (!s.empty() && s.back() == '0') s.pop_back();
    if (!s.empty() && s.back() == '.') s.pop_back();
    return s.empty() ? "1" : s;
}

bool parse_mode_str(std::string_view sv, json& out) {
    std::string s = trim(sv);
    int w = 0, h = 0;
    double hz = 0.0;
    if (std::sscanf(s.c_str(), "%dx%d@%lf", &w, &h, &hz) != 3 || w <= 0 || h <= 0 || hz <= 0) {
        return false;
    }
    std::string hz_clean = format_hz(hz);
    std::string raw = std::to_string(w) + "x" + std::to_string(h) + "@" + hz_clean;
    out = {
        {"raw", raw},
        {"res", std::to_string(w) + "x" + std::to_string(h)},
        {"width", w},
        {"height", h},
        {"hz", hz_clean},
        {"hzNum", hz},
        {"label", std::to_string(w) + " × " + std::to_string(h) + " @ " + hz_clean + " Hz"},
        {"pixels", static_cast<long long>(w) * static_cast<long long>(h)}
    };
    return true;
}

json get_monitors() {
    std::string out = query_hypr_socket("j/monitors");
    if (out.empty()) {
        auto r = run_cmd({"hyprctl", "monitors", "-j"}, 3000);
        if (r.exit_code == 0) out = std::move(r.out);
    }

    json monitors = json::array();
    auto data = json::parse(out, nullptr, false);
    if (data.is_array()) {
        for (const auto& mon : data) {
            std::string name = mon.value("name", "eDP-1");
            int w = mon.value("width", 1920);
            int h = mon.value("height", 1080);
            double hz_num = mon.value("refreshRate", 60.0);
            std::string hz_clean = format_hz(hz_num);
            double scale = std::round(mon.value("scale", 1.0) * 100.0) / 100.0;
            int x = mon.value("x", 0);
            int y = mon.value("y", 0);
            std::string current_mode = std::to_string(w) + "x" + std::to_string(h) + "@" + hz_clean;

            std::unordered_set<std::string> seen_raw;
            std::vector<json> modes;
            if (mon.contains("availableModes") && mon["availableModes"].is_array()) {
                for (const auto& ms : mon["availableModes"]) {
                    if (!ms.is_string()) continue;
                    json parsed;
                    if (parse_mode_str(ms.get<std::string>(), parsed)) {
                        std::string rk = parsed["raw"].get<std::string>();
                        if (seen_raw.insert(rk).second) modes.push_back(std::move(parsed));
                    }
                }
            }
            if (!seen_raw.count(current_mode)) {
                modes.push_back({
                    {"raw", current_mode},
                    {"res", std::to_string(w) + "x" + std::to_string(h)},
                    {"width", w}, {"height", h}, {"hz", hz_clean}, {"hzNum", hz_num},
                    {"label", std::to_string(w) + " × " + std::to_string(h) + " @ " + hz_clean + " Hz"},
                    {"pixels", static_cast<long long>(w) * static_cast<long long>(h)}
                });
            }
            std::sort(modes.begin(), modes.end(), [](const json& a, const json& b) {
                long long pa = a["pixels"].get<long long>(), pb = b["pixels"].get<long long>();
                if (pa != pb) return pa > pb;
                return a["hzNum"].get<double>() > b["hzNum"].get<double>();
            });

            std::string desc = mon.value("description", "");
            if (desc.empty()) desc = mon.value("model", "");
            if (desc.empty()) desc = name;

            monitors.push_back({
                {"name", name}, {"description", desc}, {"width", w}, {"height", h},
                {"hz", hz_clean}, {"currentMode", current_mode}, {"scale", scale},
                {"position", std::to_string(x) + "x" + std::to_string(y)},
                {"focused", mon.value("focused", false)},
                {"modes", modes}
            });
        }
    }

    if (monitors.empty()) {
        json m1, m2, m3, m4;
        parse_mode_str("1920x1200@60", m1);
        parse_mode_str("1920x1080@60", m2);
        parse_mode_str("1680x1050@60", m3);
        parse_mode_str("1280x800@60", m4);
        monitors.push_back({
            {"name", "eDP-1"}, {"description", "Primary Display"},
            {"width", 1920}, {"height", 1200}, {"hz", "60"},
            {"currentMode", "1920x1200@60"}, {"scale", 1.0},
            {"position", "0x0"}, {"focused", true},
            {"modes", json::array({m1, m2, m3, m4})}
        });
    }
    return monitors;
}

bool dir_has_any_entry(const fs::path& p) {
    std::error_code ec;
    if (!fs::is_directory(p, ec)) return false;
    auto it = fs::directory_iterator(p, ec);
    return !ec && it != fs::directory_iterator();
}

void parse_ini_section(const fs::path& path, std::string_view section, std::unordered_map<std::string, std::string>& kv) {
    std::ifstream f(path);
    if (!f) return;
    std::string line;
    bool in_sec = false;
    std::string target = "[" + std::string(section) + "]";
    while (std::getline(f, line)) {
        std::string s = trim(line);
        if (s.empty() || s[0] == '#' || s[0] == ';') continue;
        if (s.front() == '[') {
            if (in_sec) break;
            in_sec = (s == target);
            continue;
        }
        if (in_sec) {
            auto eq = s.find('=');
            if (eq != std::string::npos) {
                std::string k = trim(std::string_view(s.data(), eq));
                std::string v = trim(std::string_view(s.data() + eq + 1, s.size() - eq - 1));
                if (!kv.count(k)) kv[k] = std::move(v);
            }
        }
    }
}

json get_cursors(const std::string& hypr_txt) {
    std::string home = get_home();
    std::string theme;
    std::string size_str;

    if (const char* v = std::getenv("HYPRCURSOR_THEME"); v && *v) theme = v;
    else if (const char* v2 = std::getenv("XCURSOR_THEME"); v2 && *v2) theme = v2;
    if (const char* v = std::getenv("HYPRCURSOR_SIZE"); v && *v) size_str = v;
    else if (const char* v2 = std::getenv("XCURSOR_SIZE"); v2 && *v2) size_str = v2;

    if (!hypr_txt.empty()) {
        std::smatch m;
        static const std::regex re_th(R"RE(hl\.env\(\s*"(?:HYPRCURSOR_THEME|XCURSOR_THEME)"\s*,\s*"([^"]+)"\s*\))RE");
        static const std::regex re_sz(R"RE(hl\.env\(\s*"(?:HYPRCURSOR_SIZE|XCURSOR_SIZE)"\s*,\s*"(\d+)"\s*\))RE");
        if (std::regex_search(hypr_txt, m, re_th)) theme = m[1].str();
        if (std::regex_search(hypr_txt, m, re_sz)) size_str = m[1].str();
    }

    if (theme.empty() || size_str.empty()) {
        std::unordered_map<std::string, std::string> kv;
        parse_ini_section(fs::path(home) / ".config/gtk-3.0/settings.ini", "Settings", kv);
        if (theme.empty() && kv.count("gtk-cursor-theme-name")) theme = kv["gtk-cursor-theme-name"];
        if (size_str.empty() && kv.count("gtk-cursor-theme-size")) size_str = kv["gtk-cursor-theme-size"];
    }

    int cur_size = 24;
    if (!size_str.empty()) {
        try { cur_size = std::stoi(size_str); } catch (...) {}
    }

    std::vector<fs::path> search_dirs = {
        "/usr/share/icons",
        "/usr/local/share/icons",
        fs::path(home) / ".local/share/icons",
        fs::path(home) / ".icons"
    };

    std::unordered_map<std::string, json> themes_map;
    std::error_code ec;
    for (const auto& base : search_dirs) {
        if (!fs::is_directory(base, ec)) continue;
        for (const auto& entry : fs::directory_iterator(base, ec)) {
            if (!entry.is_directory(ec)) continue;
            fs::path p = entry.path();
            bool has_x = dir_has_any_entry(p / "cursors");
            bool has_h = dir_has_any_entry(p / "hyprcursors");
            if (!has_x && !has_h) continue;

            std::string tid = p.filename().string();
            std::string dname = tid;
            std::string comment;
            if (fs::exists(p / "index.theme", ec)) {
                std::unordered_map<std::string, std::string> kv;
                parse_ini_section(p / "index.theme", "Icon Theme", kv);
                if (kv.count("Name") && !kv["Name"].empty()) dname = kv["Name"];
                if (kv.count("Comment")) comment = kv["Comment"];
            }
            themes_map[tid] = {
                {"id", tid}, {"name", dname}, {"comment", comment},
                {"path", p.string()}, {"hasHyprcursor", has_h}, {"hasXcursor", has_x}
            };
        }
    }

    std::vector<json> themes;
    themes.reserve(themes_map.size());
    for (auto& [_, v] : themes_map) themes.push_back(std::move(v));
    std::sort(themes.begin(), themes.end(), [](const json& a, const json& b) {
        return to_lower(a["name"].get<std::string>()) < to_lower(b["name"].get<std::string>());
    });

    return {
        {"currentTheme", theme.empty() ? "default" : theme},
        {"currentSize", cur_size},
        {"themes", themes}
    };
}

std::string strip_lua_comment(std::string_view line) {
    char in_q = 0;
    bool esc = false;
    for (size_t i = 0; i < line.size(); ++i) {
        char c = line[i];
        if (esc) { esc = false; continue; }
        if (c == '\\' && in_q) { esc = true; continue; }
        if (in_q) { if (c == in_q) in_q = 0; continue; }
        if (c == '"' || c == '\'') { in_q = c; continue; }
        if (c == '-' && i + 1 < line.size() && line[i + 1] == '-') {
            return trim(line.substr(0, i));
        }
    }
    return trim(line);
}

std::vector<std::string> split_top_level_args(std::string_view s) {
    std::vector<std::string> args;
    std::string buf;
    int dp = 0, db = 0;
    char in_q = 0;
    bool esc = false;
    for (char ch : s) {
        if (esc) { buf.push_back(ch); esc = false; continue; }
        if (ch == '\\') { buf.push_back(ch); esc = true; continue; }
        if (in_q) { buf.push_back(ch); if (ch == in_q) in_q = 0; continue; }
        if (ch == '"' || ch == '\'') { in_q = ch; buf.push_back(ch); continue; }
        if (ch == '(') ++dp;
        else if (ch == ')') --dp;
        else if (ch == '{') ++db;
        else if (ch == '}') --db;
        else if (ch == ',' && dp == 0 && db == 0) {
            args.push_back(trim(buf));
            buf.clear();
            continue;
        }
        buf.push_back(ch);
    }
    if (!buf.empty()) args.push_back(trim(buf));
    return args;
}

std::pair<std::string, std::string> humanize_action(std::string_view raw_act, const std::unordered_map<std::string, std::string>& vars_map) {
    std::string act = trim(raw_act);
    if (act.rfind("hl.dsp.exec_cmd(", 0) == 0 && act.back() == ')') {
        std::string inner = trim(std::string_view(act).substr(16, act.size() - 17));
        std::string cmd;
        if (auto it = vars_map.find(inner); it != vars_map.end()) cmd = it->second;
        else if (inner.size() >= 2 && ((inner.front() == '"' && inner.back() == '"') || (inner.front() == '\'' && inner.back() == '\'')))
            cmd = inner.substr(1, inner.size() - 2);
        else cmd = inner;

        auto has = [&](std::string_view sub) { return cmd.find(sub) != std::string::npos; };
        if (has("devx-screenshot.sh")) return {"Interactive Screenshot", cmd};
        if (has("grim") && has("Screenshots")) return {"Fullscreen Screenshot", cmd};
        if (has("AppLauncher.qml")) return {"App Launcher", cmd};
        if (has("ClipboardHistory.qml")) return {"Clipboard History", cmd};
        if (has("filemanager toggle")) return {"DevX File Manager", cmd};
        if (has("settings toggle")) return {"DevX Settings", cmd};
        if (has("toggleWall")) return {"Wallpaper Picker", cmd};
        if (has("toggleCc")) return {"Control Center", cmd};
        if (has("toggleBar")) return {"Toggle Top Bar", cmd};
        if (has("toggleDash")) return {"Toggle Dashboard", cmd};
        if (has("togglePower")) return {"Power Menu", cmd};
        if (has("devx lock")) return {"Lock Screen", cmd};
        if (has("toggleOverview")) return {"Workspace Overview", cmd};
        if (has("island toggle")) return {"Toggle Dynamic Island", cmd};
        if (auto pos = cmd.find("island open "); pos != std::string::npos) {
            std::string tab;
            for (size_t i = pos + 12; i < cmd.size() && std::isalnum(static_cast<unsigned char>(cmd[i])); ++i) tab.push_back(cmd[i]);
            if (!tab.empty()) return {"Island: " + capitalize_first(tab), cmd};
        }
        if (has("island next")) return {"Island: Next Tab", cmd};
        if (has("island prev")) return {"Island: Previous Tab", cmd};
        if (has("island action")) return {"Island: Quick Action", cmd};
        if (has("dropshelf addClipboard")) return {"DropShelf: Add from Clipboard", cmd};
        if (has("dropshelf toggle")) return {"DropShelf: Toggle Shelf", cmd};
        if (has("dropshelf open")) return {"DropShelf: Open Shelf", cmd};
        if (has("network toggle")) return {"Network Manager", cmd};
        if (has("audiomixer toggle")) return {"Audio Mixer", cmd};
        if (has("screentools toggle")) return {"Screen Tools", cmd};
        if (has("devports toggle")) return {"Dev Ports & Docker", cmd};
        if (has("hardwarelab toggle")) return {"Hardware Lab", cmd};
        if (has("agentdrawer toggle")) return {"Agent Drawer", cmd};
        if (has("devicebridge toggle")) return {"Device Bridge", cmd};
        if (has("ffpick")) return {"Fastfetch Logo Picker", cmd};
        if (has("wpctl set-volume") && has("+")) return {"Volume Up (+5%)", cmd};
        if (has("wpctl set-volume") && has("-")) return {"Volume Down (-5%)", cmd};
        if (has("wpctl set-mute") && has("SINK")) return {"Mute Audio", cmd};
        if (has("wpctl set-mute") && has("SOURCE")) return {"Mute Microphone", cmd};
        if (has("brightnessctl") && has("+")) return {"Brightness Up (+5%)", cmd};
        if (has("brightnessctl") && has("-")) return {"Brightness Down (-5%)", cmd};
        if (has("playerctl next")) return {"Media: Next Track", cmd};
        if (has("playerctl previous")) return {"Media: Previous Track", cmd};
        if (has("playerctl play-pause")) return {"Media: Play / Pause", cmd};
        return {"Run: " + cmd, cmd};
    }

    if (act.find("window.close") != std::string::npos) return {"Close Active Window", act};
    if (act.find("window.pseudo") != std::string::npos) return {"Toggle Pseudo Tile", act};
    if (act.find("togglesplit") != std::string::npos) return {"Toggle Split Direction", act};
    if (act.find("window.float") != std::string::npos) return {"Toggle Floating Window", act};
    if (act.find("window.drag") != std::string::npos) return {"Drag Window (Mouse)", act};
    if (act.find("window.resize") != std::string::npos) return {"Resize Window (Mouse)", act};

    std::smatch m;
    static const std::regex re_foc(R"RE(focus\(\{\s*direction\s*=\s*"(\w+)")RE");
    if (std::regex_search(act, m, re_foc)) return {"Focus Window (" + capitalize_first(m[1].str()) + ")", act};
    static const std::regex re_ws(R"RE(focus\(\{\s*workspace\s*=\s*"([^"]+)")RE");
    if (std::regex_search(act, m, re_ws)) return {"Switch Workspace (" + m[1].str() + ")", act};

    return {act, act};
}

json get_keybinds(const std::string& hypr_txt) {
    if (hypr_txt.empty()) return {{"mainMod", "SUPER"}, {"binds", json::array()}};

    std::vector<std::string> lines;
    {
        std::istringstream iss(hypr_txt);
        std::string ln;
        while (std::getline(iss, ln)) lines.push_back(std::move(ln));
    }

    std::unordered_map<std::string, std::string> vars_map;
    std::string main_mod = "SUPER";
    static const std::regex re_var(R"RE(^local\s+(\w+)\s*=\s*"([^"]*)")RE");
    for (const auto& line : lines) {
        std::string code = strip_lua_comment(line);
        std::smatch m;
        if (std::regex_search(code, m, re_var)) {
            vars_map[m[1].str()] = m[2].str();
            if (m[1].str() == "mainMod") main_mod = m[2].str();
        }
    }

    json binds = json::array();
    bool in_for = false;
    for (size_t i = 0; i < lines.size(); ++i) {
        std::string stripped = trim(lines[i]);
        if (stripped.rfind("--", 0) == 0) continue;
        std::string code = strip_lua_comment(lines[i]);
        if (code.rfind("for ", 0) == 0 && code.size() >= 3 && code.substr(code.size() - 2) == "do") {
            in_for = true;
            continue;
        }
        if (in_for && code == "end") {
            in_for = false;
            continue;
        }
        if (code.rfind("hl.bind(", 0) != 0 || code.back() != ')') continue;

        auto args = split_top_level_args(std::string_view(code).substr(8, code.size() - 9));
        if (args.size() < 2) continue;

        std::string raw_combo = args[0];
        std::string raw_action = args[1];

        // Expand mainMod .. "..."
        std::string combo_clean;
        size_t pos = 0;
        while (pos <= raw_combo.size()) {
            size_t dd = raw_combo.find("..", pos);
            std::string part = trim((dd == std::string::npos) ? std::string_view(raw_combo).substr(pos) : std::string_view(raw_combo).substr(pos, dd - pos));
            if (part == "mainMod") part = main_mod;
            else if (part.size() >= 2 && ((part.front() == '"' && part.back() == '"') || (part.front() == '\'' && part.back() == '\'')))
                part = part.substr(1, part.size() - 2);
            combo_clean += part;
            if (dd == std::string::npos) break;
            pos = dd + 2;
        }
        // Normalize spaces around '+'
        std::string norm;
        for (size_t k = 0; k < combo_clean.size(); ++k) {
            if (combo_clean[k] == '+') {
                while (!norm.empty() && norm.back() == ' ') norm.pop_back();
                norm += " + ";
                while (k + 1 < combo_clean.size() && combo_clean[k + 1] == ' ') ++k;
            } else {
                norm.push_back(combo_clean[k]);
            }
        }
        combo_clean = trim(norm);

        auto [title, cmd_preview] = humanize_action(raw_action, vars_map);
        bool is_mouse = to_lower(combo_clean).find("mouse") != std::string::npos;

        binds.push_back({
            {"line", static_cast<int>(i + 1)},
            {"combo", combo_clean},
            {"rawCombo", raw_combo},
            {"title", title},
            {"command", cmd_preview},
            {"editable", (!in_for) && (!is_mouse)},
            {"isMouse", is_mouse}
        });
    }

    return {{"mainMod", main_mod}, {"binds", binds}};
}

json cmd_set_display(const std::string& monitor, const std::string& mode, double scale) {
    static const std::regex re_mon(R"(^[A-Za-z0-9._-]+$)");
    static const std::regex re_mode(R"(^\d+x\d+@[0-9.]+$)");
    if (!std::regex_match(monitor, re_mon)) return {{"ok", false}, {"error", "Invalid monitor name"}};
    if (!std::regex_match(mode, re_mode)) return {{"ok", false}, {"error", "Invalid mode format"}};

    std::string scale_str = format_scale(scale);
    std::string pos = "0x0";
    for (const auto& m : get_monitors()) {
        if (m.value("name", "") == monitor) { pos = m.value("position", "0x0"); break; }
    }

    auto r = run_cmd({"hyprctl", "keyword", "monitor", monitor + "," + mode + "," + pos + "," + scale_str});
    if (r.exit_code != 0) return {{"ok", false}, {"error", "hyprctl failed: " + trim(r.err)}};

    fs::path hpath = hypr_lua_path();
    std::string txt = read_file_raw(hpath);
    if (!txt.empty()) {
        std::string esc_mon = std::regex_replace(monitor, std::regex(R"([.^$|()\\[*+?{}])"), R"(\$&)");
        std::regex pat(R"((hl\.monitor\(\{\s*[^}]*?output\s*=\s*")" + esc_mon + R"("[^}]*?\}\)))");
        std::smatch m;
        if (std::regex_search(txt, m, pat)) {
            std::string blk = m[1].str();
            blk = std::regex_replace(blk, std::regex(R"RE((mode\s*=\s*)"[^"]*")RE"), "$1\"" + mode + "\"");
            blk = std::regex_replace(blk, std::regex(R"RE((scale\s*=\s*)"[^"]*")RE"), "$1\"" + scale_str + "\"");
            txt = txt.substr(0, static_cast<size_t>(m.position())) + blk + txt.substr(static_cast<size_t>(m.position() + m.length()));
        } else {
            std::string new_blk =
                "hl.monitor({\n"
                "    output   = \"" + monitor + "\",\n"
                "    mode     = \"" + mode + "\",\n"
                "    position = \"auto\",\n"
                "    scale    = \"" + scale_str + "\",\n"
                "})\n\n";
            txt = std::regex_replace(txt, std::regex(R"((hl\.monitor\(\{\s*output\s*=\s*""))"), new_blk + "$1", std::regex_constants::format_first_only);
        }
        txt = std::regex_replace(txt, std::regex(R"(QT_SCALE_FACTOR=[0-9.]+)"), "QT_SCALE_FACTOR=" + scale_str);
        atomic_write_file(hpath, txt);
    }
    return {{"ok", true}, {"error", nullptr}};
}

json cmd_set_cursor(const std::string& theme, int size_in) {
    static const std::regex re_th(R"(^[A-Za-z0-9._ -]+$)");
    if (!std::regex_match(theme, re_th)) return {{"ok", false}, {"error", "Invalid cursor theme"}};
    int size = std::clamp(size_in, 12, 96);
    std::string sz_s = std::to_string(size);

    run_cmd({"hyprctl", "setcursor", theme, sz_s});
    if (which_exists("gsettings")) {
        run_cmd({"gsettings", "set", "org.gnome.desktop.interface", "cursor-theme", theme});
        run_cmd({"gsettings", "set", "org.gnome.desktop.interface", "cursor-size", sz_s});
    }

    std::string home = get_home();
    atomic_write_file(fs::path(home) / ".icons/default/index.theme",
                      "[Icon Theme]\nName=Default\nComment=Default Cursor Theme\nInherits=" + theme + "\n");

    // Update ~/.config/gtk-3.0/settings.ini
    fs::path gtk3 = fs::path(home) / ".config/gtk-3.0/settings.ini";
    std::string gtxt = read_file_raw(gtk3);
    if (gtxt.empty()) {
        gtxt = "[Settings]\ngtk-cursor-theme-name=" + theme + "\ngtk-cursor-theme-size=" + sz_s + "\n";
    } else {
        if (gtxt.find("gtk-cursor-theme-name") != std::string::npos)
            gtxt = std::regex_replace(gtxt, std::regex(R"(gtk-cursor-theme-name\s*=\s*[^\n]*)"), "gtk-cursor-theme-name=" + theme);
        else gtxt += "\ngtk-cursor-theme-name=" + theme + "\n";
        if (gtxt.find("gtk-cursor-theme-size") != std::string::npos)
            gtxt = std::regex_replace(gtxt, std::regex(R"(gtk-cursor-theme-size\s*=\s*[^\n]*)"), "gtk-cursor-theme-size=" + sz_s);
        else gtxt += "gtk-cursor-theme-size=" + sz_s + "\n";
    }
    atomic_write_file(gtk3, gtxt);

    fs::path hpath = hypr_lua_path();
    std::string txt = read_file_raw(hpath);
    if (!txt.empty()) {
        std::vector<std::pair<std::string, std::string>> pairs = {
            {"XCURSOR_THEME", theme}, {"HYPRCURSOR_THEME", theme},
            {"XCURSOR_SIZE", sz_s}, {"HYPRCURSOR_SIZE", sz_s}
        };
        for (const auto& [k, v] : pairs) {
            std::regex pat(R"(hl\.env\(\s*")" + k + R"("\s*,\s*"[^"]*"\s*\))");
            if (std::regex_search(txt, pat)) {
                txt = std::regex_replace(txt, pat, "hl.env(\"" + k + "\", \"" + v + "\")");
            }
        }
        atomic_write_file(hpath, txt);
    }
    return {{"ok", true}, {"error", nullptr}};
}

json cmd_set_keybind(int line_num, const std::string& combo_in) {
    fs::path hpath = hypr_lua_path();
    std::string orig_txt = read_file_raw(hpath);
    if (orig_txt.empty()) return {{"ok", false}, {"error", "hyprland.lua not found"}};

    std::string combo = std::regex_replace(trim(combo_in), std::regex(R"(\s*\+\s*)"), " + ");
    if (combo.empty() || !std::regex_match(combo, std::regex(R"(^[A-Za-z0-9_+ :.-]+$)"))) {
        return {{"ok", false}, {"error", "Invalid key combination"}};
    }

    std::vector<std::string> lines;
    {
        std::istringstream iss(orig_txt);
        std::string ln;
        while (std::getline(iss, ln)) lines.push_back(std::move(ln));
    }
    if (line_num < 1 || line_num > static_cast<int>(lines.size())) {
        return {{"ok", false}, {"error", "Line out of range"}};
    }

    std::string target = lines[static_cast<size_t>(line_num - 1)];
    size_t ind_len = 0;
    while (ind_len < target.size() && (target[ind_len] == ' ' || target[ind_len] == '\t')) ++ind_len;
    std::string indent = target.substr(0, ind_len);

    std::string code = strip_lua_comment(target);
    std::string comment;
    // Preserve trailing comment if present outside quotes
    {
        char in_q = 0; bool esc = false;
        for (size_t i = 0; i < target.size(); ++i) {
            char c = target[i];
            if (esc) { esc = false; continue; }
            if (c == '\\' && in_q) { esc = true; continue; }
            if (in_q) { if (c == in_q) in_q = 0; continue; }
            if (c == '"' || c == '\'') { in_q = c; continue; }
            if (c == '-' && i + 1 < target.size() && target[i + 1] == '-') {
                comment = " " + target.substr(i);
                break;
            }
        }
    }

    if (code.rfind("hl.bind(", 0) != 0 || code.back() != ')') {
        return {{"ok", false}, {"error", "Target line is not hl.bind"}};
    }
    auto args = split_top_level_args(std::string_view(code).substr(8, code.size() - 9));
    if (args.size() < 2) return {{"ok", false}, {"error", "Malformed hl.bind"}};

    std::string main_mod = "SUPER";
    std::smatch mm;
    if (std::regex_search(orig_txt, mm, std::regex(R"RE(local\s+mainMod\s*=\s*"([^"]+)")RE"))) main_mod = mm[1].str();

    if (combo == main_mod) args[0] = "mainMod";
    else if (combo.rfind(main_mod + " + ", 0) == 0) args[0] = "mainMod .. \" + " + combo.substr(main_mod.size() + 3) + "\"";
    else args[0] = "\"" + combo + "\"";

    std::string joined;
    for (size_t i = 0; i < args.size(); ++i) {
        if (i > 0) joined += ", ";
        joined += args[i];
    }
    lines[static_cast<size_t>(line_num - 1)] = indent + "hl.bind(" + joined + ")" + comment;

    std::string out_txt;
    out_txt.reserve(orig_txt.size() + 64);
    for (const auto& l : lines) { out_txt += l; out_txt.push_back('\n'); }
    atomic_write_file(hpath, out_txt);

    auto r = run_cmd({"hyprctl", "reload"}, 5000);
    std::string combined = to_lower(r.out + r.err);
    if (r.exit_code != 0 || combined.find("error") != std::string::npos) {
        atomic_write_file(hpath, orig_txt);
        run_cmd({"hyprctl", "reload"}, 5000);
        return {{"ok", false}, {"error", "Hyprland rejected keybind: " + trim(r.out + " " + r.err)}};
    }
    return {{"ok", true}, {"error", nullptr}};
}

int cmd_hw() {
    unsigned int cores = std::thread::hardware_concurrency();
    if (cores == 0) cores = 4;
    long long mem_mb = 4096;
    std::ifstream f("/proc/meminfo");
    std::string line;
    while (std::getline(f, line)) {
        if (line.rfind("MemTotal:", 0) == 0) {
            long long kb = std::atoll(line.c_str() + 9);
            if (kb > 0) mem_mb = kb / 1024;
            break;
        }
    }
    std::cout << cores << ' ' << mem_mb << '\n';
    return 0;
}

int cmd_save_gh(const std::string& user_in) {
    std::string u = trim(user_in);
    if (!u.empty() && !std::regex_match(u, std::regex(R"(^[A-Za-z0-9](?:[A-Za-z0-9-]{0,37}[A-Za-z0-9])?$)"))) {
        std::cout << "{\"ok\":false,\"error\":\"Invalid GitHub username\"}\n";
        return 2;
    }
    fs::path target = fs::path(get_home()) / ".config/quickshell/github_user.txt";
    bool ok = atomic_write_file(target, u);
    std::error_code ec;
    for (const auto& e : fs::directory_iterator("/tmp", ec)) {
        std::string fn = e.path().filename().string();
        if (fn.rfind("devx_gh_", 0) == 0 && fn.size() > 5 && fn.substr(fn.size() - 5) == ".json") {
            fs::remove(e.path(), ec);
        }
    }
    std::cout << json({{"ok", ok}, {"user", u}}).dump() << '\n';
    return ok ? 0 : 1;
}

std::string strip_field_codes(std::string_view raw) {
    std::string out;
    out.reserve(raw.size());
    for (size_t i = 0; i < raw.size(); ++i) {
        if (raw[i] == '%' && i + 1 < raw.size() && std::isalpha(static_cast<unsigned char>(raw[i + 1]))) {
            if (!out.empty() && out.back() == ' ') out.pop_back();
            ++i;
            continue;
        }
        out.push_back(raw[i]);
    }
    return trim(out);
}

int cmd_scan_apps() {
    std::string home = get_home();
    std::vector<fs::path> raw_dirs;
    const char* xdg_home = std::getenv("XDG_DATA_HOME");
    raw_dirs.push_back((xdg_home && *xdg_home ? fs::path(xdg_home) : fs::path(home) / ".local/share") / "applications");

    const char* xdg_dirs_env = std::getenv("XDG_DATA_DIRS");
    std::string_view xdg_sv = (xdg_dirs_env && *xdg_dirs_env) ? std::string_view(xdg_dirs_env) : std::string_view("/usr/local/share:/usr/share");
    size_t st = 0;
    while (st <= xdg_sv.size()) {
        size_t col = xdg_sv.find(':', st);
        std::string_view p = (col == std::string_view::npos) ? xdg_sv.substr(st) : xdg_sv.substr(st, col - st);
        if (!p.empty()) raw_dirs.push_back(fs::path(p) / "applications");
        if (col == std::string_view::npos) break;
        st = col + 1;
    }
    raw_dirs.push_back(fs::path(home) / ".local/share/flatpak/exports/share/applications");
    raw_dirs.push_back("/var/lib/flatpak/exports/share/applications");

    std::error_code ec;
    std::vector<fs::path> dirs;
    std::unordered_set<std::string> seen_dirs;
    std::string mtime_sig;
    for (const auto& d : raw_dirs) {
        if (!fs::is_directory(d, ec)) continue;
        fs::path can = fs::canonical(d, ec);
        std::string rp = ec ? d.string() : can.string();
        if (seen_dirs.insert(rp).second) {
            dirs.push_back(can.empty() ? d : can);
            auto ft = fs::last_write_time(d, ec);
            mtime_sig += rp + "=" + std::to_string(ft.time_since_epoch().count()) + ";";
        }
    }

    fs::path cache_path = fs::path(home) / ".cache/devx-settings-apps.json";
    {
        std::ifstream cf(cache_path);
        if (cf) {
            auto cj = json::parse(cf, nullptr, false);
            if (cj.is_object() && cj.value("sig", "") == mtime_sig && cj.contains("apps") && cj["apps"].is_array()) {
                std::cout << cj["apps"].dump() << '\n';
                return 0;
            }
        }
    }

    std::unordered_map<std::string, json> seen;
    for (const auto& d : dirs) {
        for (const auto& entry : fs::recursive_directory_iterator(d, fs::directory_options::skip_permission_denied, ec)) {
            if (!entry.is_regular_file(ec) || entry.path().extension() != ".desktop") continue;
            std::string did = entry.path().stem().string();
            std::string did_l = to_lower(did);
            if (seen.count(did_l)) continue;

            std::unordered_map<std::string, std::string> de;
            parse_ini_section(entry.path(), "Desktop Entry", de);
            if (de["Type"] != "Application") continue;
            if (to_lower(de["NoDisplay"]) == "true" || to_lower(de["Hidden"]) == "true") continue;
            if (de["Name"].empty() || de["Exec"].empty()) continue;

            std::string kw = de["Keywords"] + " " + de["Keywords[ru]"] + " " + de["Categories"];
            std::replace(kw.begin(), kw.end(), ';', ' ');

            seen[did_l] = {
                {"id", did},
                {"name", de["Name"]},
                {"nameRu", de["Name[ru]"]},
                {"genericName", de["GenericName"]},
                {"genericNameRu", de["GenericName[ru]"]},
                {"comment", de["Comment"]},
                {"commentRu", de["Comment[ru]"]},
                {"keywords", trim(kw)},
                {"icon", de["Icon"]},
                {"execString", strip_field_codes(de["Exec"])},
                {"command", json::array()},
                {"workingDirectory", de["Path"]},
                {"startupClass", de["StartupWMClass"]},
                {"runInTerminal", to_lower(de["Terminal"]) == "true"}
            };
        }
    }

    std::vector<json> apps;
    apps.reserve(seen.size());
    for (auto& [_, v] : seen) apps.push_back(std::move(v));
    std::sort(apps.begin(), apps.end(), [](const json& a, const json& b) {
        return to_lower(a["name"].get<std::string>()) < to_lower(b["name"].get<std::string>());
    });

    json out_arr = apps;
    atomic_write_file(cache_path, json({{"sig", mtime_sig}, {"apps", out_arr}}).dump());
    std::cout << out_arr.dump() << '\n';
    return 0;
}

bool is_valid_style_id(std::string_view s) {
    if (s.empty() || s.size() > 48) return false;
    auto is_alnum = [](char c) { return (c >= 'a' && c <= 'z') || (c >= '0' && c <= '9'); };
    if (!is_alnum(s.front())) return false;
    for (char c : s) {
        if (!is_alnum(c) && c != '_' && c != '-') return false;
    }
    return true;
}

bool is_valid_slot_name(std::string_view s) {
    if (s.empty() || s.size() > 64) return false;
    for (char c : s) {
        bool ok = (c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z') || (c >= '0' && c <= '9') || c == '_' || c == '-';
        if (!ok) return false;
    }
    return true;
}

std::string safe_resolve_qml_url(const fs::path& pack_dir, const fs::path& pack_can, std::string_view rel_raw) {
    std::string rel = trim(rel_raw);
    if (rel.empty() || rel.front() == '/' || rel.find("..") != std::string::npos || rel.find('\\') != std::string::npos) {
        return {};
    }
    fs::path rel_p(rel);
    if (rel_p.is_absolute() || rel_p.extension() != ".qml") return {};
    for (const auto& part : rel_p) {
        if (part == "..") return {};
    }
    std::error_code ec;
    fs::path candidate = pack_can / rel_p;
    if (!fs::is_regular_file(candidate, ec)) return {};
    fs::path can = fs::canonical(candidate, ec);
    if (ec) return {};
    std::string pack_str = pack_can.string();
    std::string can_str = can.string();
    if (pack_str.empty() || pack_str.back() != '/') pack_str.push_back('/');
    if (can_str.rfind(pack_str, 0) != 0) return {};
    // Возвращаем логический путь через pack_dir (~/.config/quickshell/styles/<id>/...),
    // чтобы QML-движок не плодил дубли синглтонов SystemState/Theme при симлинках!
    std::string rel_can = can_str.substr(pack_str.size());
    return "file://" + (pack_dir / rel_can).lexically_normal().string();
}

bool load_single_style_pack(const fs::path& pack_dir, json& out_pack) {
    std::error_code ec;
    if (!fs::is_directory(pack_dir, ec)) return false;
    std::string dir_name = pack_dir.filename().string();
    if (dir_name.empty() || dir_name.front() == '_' || dir_name.front() == '.') return false;

    fs::path pack_can = fs::canonical(pack_dir, ec);
    if (ec) return false;
    fs::path manifest = pack_can / "style.json";
    if (!fs::is_regular_file(manifest, ec)) return false;

    std::string raw = read_file_raw(manifest);
    if (raw.empty()) return false;
    auto j = json::parse(raw, nullptr, false);
    if (!j.is_object()) return false;

    std::string id = j.value("id", dir_name);
    if (!is_valid_style_id(id)) {
        if (!is_valid_style_id(dir_name)) return false;
        id = dir_name;
    }

    json pack = j;
    pack["id"] = id;
    pack["isPack"] = true;
    pack["packDir"] = pack_can.string();
    if (!pack.contains("name") || !pack["name"].is_string() || pack["name"].get<std::string>().empty()) {
        pack["name"] = capitalize_first(id);
    }
    if (!pack.contains("sub") || !pack["sub"].is_string()) {
        pack["sub"] = "Custom Style Pack";
    }
    if (!pack.contains("extends") || !pack["extends"].is_string()) {
        pack["extends"] = "";
    }

    // Resolve isolation mode ("strict" | "inherit" | "" for inherited via extends)
    std::string isolation_mode;
    if (j.contains("isolation") && j["isolation"].is_string()) {
        std::string iso = to_lower(trim(j["isolation"].get<std::string>()));
        if (iso == "strict" || iso == "inherit") isolation_mode = std::move(iso);
    }
    pack["isolation"] = isolation_mode;

    // Resolve overrides: when style.json declares explicit "overrides" or isolation == "strict",
    // style.json is the sole source of truth. Auto-discovery only runs for inherit/unspecified packs
    // without an explicit "overrides" object.
    json resolved_overrides = json::object();
    const bool has_explicit_overrides = j.contains("overrides") && j["overrides"].is_object();
    if (!has_explicit_overrides && isolation_mode != "strict") {
        fs::path ov_dir = pack_can / "overrides";
        if (fs::is_directory(ov_dir, ec)) {
            for (const auto& ov_e : fs::directory_iterator(ov_dir, fs::directory_options::skip_permission_denied, ec)) {
                if (ov_e.is_regular_file(ec) && ov_e.path().extension() == ".qml") {
                    std::string slot = ov_e.path().stem().string();
                    if (!is_valid_slot_name(slot)) continue;
                    std::string url = safe_resolve_qml_url(pack_dir, pack_can, "overrides/" + ov_e.path().filename().string());
                    if (!url.empty()) resolved_overrides[slot] = url;
                } else if (ov_e.is_directory(ec)) {
                    std::string slot = ov_e.path().filename().string();
                    if (!is_valid_slot_name(slot)) continue;
                    std::string url = safe_resolve_qml_url(pack_dir, pack_can, "overrides/" + slot + "/" + slot + ".qml");
                    if (!url.empty()) resolved_overrides[slot] = url;
                }
            }
        }
    }
    if (has_explicit_overrides) {
        for (auto it = j["overrides"].begin(); it != j["overrides"].end(); ++it) {
            if (!is_valid_slot_name(it.key()) || !it.value().is_string()) continue;
            std::string url = safe_resolve_qml_url(pack_dir, pack_can, it.value().get<std::string>());
            if (!url.empty()) resolved_overrides[it.key()] = url;
        }
    }
    pack["overrides"] = std::move(resolved_overrides);

    // Resolve enabledSlots[] (whitelist used when isolation == "strict")
    json resolved_enabled = json::array();
    std::unordered_set<std::string> seen_enabled;
    if (j.contains("enabledSlots") && j["enabledSlots"].is_array()) {
        for (const auto& item : j["enabledSlots"]) {
            if (!item.is_string()) continue;
            std::string slot = trim(item.get<std::string>());
            if (!is_valid_slot_name(slot)) continue;
            if (seen_enabled.insert(slot).second) resolved_enabled.push_back(std::move(slot));
        }
    }
    pack["enabledSlots"] = std::move(resolved_enabled);

    // Resolve disabledSlots[] (merges disabledSlots and legacy disabled; strictly forbids disabling Settings/LockScreen/Power)
    json resolved_disabled = json::array();
    std::unordered_set<std::string> seen_disabled;
    auto collect_disabled = [&](const char* key) {
        if (!j.contains(key) || !j[key].is_array()) return;
        for (const auto& item : j[key]) {
            if (!item.is_string()) continue;
            std::string slot = trim(item.get<std::string>());
            if (!is_valid_slot_name(slot)) continue;
            std::string low = to_lower(slot);
            if (low == "settings" || low == "lockscreen" || low == "power") continue;
            if (seen_disabled.insert(slot).second) resolved_disabled.push_back(std::move(slot));
        }
    };
    collect_disabled("disabledSlots");
    collect_disabled("disabled");
    pack["disabledSlots"] = resolved_disabled;
    pack["disabled"] = std::move(resolved_disabled);

    // Resolve addons[] (new custom QML components isolated to this Concept Pack)
    json resolved_addons = json::array();
    std::unordered_set<std::string> seen_addons;
    if (j.contains("addons") && j["addons"].is_array()) {
        for (const auto& item : j["addons"]) {
            if (!item.is_object()) continue;
            std::string aid = item.value("id", "");
            std::string afile = item.value("file", "");
            if (!is_valid_style_id(aid) || afile.empty()) continue;
            if (!seen_addons.insert(aid).second) continue;
            std::string url = safe_resolve_qml_url(pack_dir, pack_can, afile);
            if (url.empty()) continue;
            std::string mode = item.value("mode", "persistent");
            if (mode != "onDemand" && mode != "persistent") mode = "persistent";
            resolved_addons.push_back({
                {"id", aid},
                {"name", item.value("name", capitalize_first(aid))},
                {"sub", item.value("sub", "")},
                {"file", afile},
                {"url", url},
                {"mode", mode},
                {"defaultOpen", item.value("defaultOpen", false)},
                {"enabled", item.value("enabled", true)},
                {"ownerStyle", id}
            });
        }
    }
    pack["addons"] = std::move(resolved_addons);

    // Resolve assets/ directory URL (must remain canonical inside pack_can)
    std::string assets_url;
    fs::path assets_dir = pack_can / "assets";
    if (fs::is_directory(assets_dir, ec)) {
        fs::path assets_can = fs::canonical(assets_dir, ec);
        if (!ec) {
            std::string pstr = pack_can.string();
            std::string astr = assets_can.string();
            if (!pstr.empty() && pstr.back() != '/') pstr.push_back('/');
            if (astr.rfind(pstr, 0) == 0) {
                if (!astr.empty() && astr.back() != '/') astr.push_back('/');
                assets_url = "file://" + astr;
            }
        }
    }
    pack["assetsUrl"] = std::move(assets_url);

    // Resolve lockscreen block
    json resolved_lock = json::object();
    if (j.contains("lockscreen") && j["lockscreen"].is_object()) {
        const auto& ls = j["lockscreen"];
        if (ls.contains("defaultLockStyle") && ls["defaultLockStyle"].is_string()) {
            resolved_lock["defaultLockStyle"] = ls["defaultLockStyle"].get<std::string>();
        }
        json excl = json::array();
        if (ls.contains("exclusive") && ls["exclusive"].is_array()) {
            for (const auto& item : ls["exclusive"]) {
                if (!item.is_object()) continue;
                std::string lid = item.value("id", "");
                std::string lfile = item.value("file", "");
                if (!is_valid_style_id(lid) || lfile.empty()) continue;
                std::string url = safe_resolve_qml_url(pack_dir, pack_can, lfile);
                if (url.empty()) continue;
                excl.push_back({
                    {"id", lid},
                    {"name", item.value("name", capitalize_first(lid))},
                    {"sub", item.value("sub", "Style Pack Lock Screen")},
                    {"file", lfile},
                    {"url", url},
                    {"onlyForStyle", item.value("onlyForStyle", true)},
                    {"ownerStyle", id},
                    {"badge", item.value("badge", "PK")},
                    {"tag3d", item.value("tag3d", false)},
                    {"isPack", true}
                });
            }
        }
        resolved_lock["exclusive"] = std::move(excl);
    }
    pack["lockscreen"] = std::move(resolved_lock);

    if (!pack.contains("layout") || !pack["layout"].is_object()) {
        pack["layout"] = json::object();
    }

    out_pack = std::move(pack);
    return true;
}

int cmd_scan_styles() {
    std::error_code ec;
    fs::path styles_root = fs::path(get_home()) / ".config/quickshell/styles";
    fs::path root_can = fs::canonical(styles_root, ec);
    if (ec || !fs::is_directory(root_can, ec)) {
        std::cout << "[]\n";
        return 0;
    }

    std::vector<json> packs;
    for (const auto& entry : fs::directory_iterator(root_can, fs::directory_options::skip_permission_denied, ec)) {
        json pack;
        if (load_single_style_pack(styles_root / entry.path().filename(), pack)) {
            packs.push_back(std::move(pack));
        }
    }

    std::sort(packs.begin(), packs.end(), [](const json& a, const json& b) {
        int oa = (a.contains("order") && a["order"].is_number_integer()) ? a["order"].get<int>() : 999999;
        int ob = (b.contains("order") && b["order"].is_number_integer()) ? b["order"].get<int>() : 999999;
        if (oa != ob) return oa < ob;
        return to_lower(a["id"].get<std::string>()) < to_lower(b["id"].get<std::string>());
    });

    std::cout << json(packs).dump() << '\n';
    return 0;
}

int cmd_resolve_style_pack(const std::string& target_id) {
    if (!is_valid_style_id(target_id)) {
        std::cout << "{\"ok\":false,\"error\":\"Invalid style id\"}\n";
        return 2;
    }
    std::error_code ec;
    fs::path styles_root = fs::path(get_home()) / ".config/quickshell/styles";
    fs::path root_can = fs::canonical(styles_root, ec);
    if (ec || !fs::is_directory(root_can, ec)) {
        std::cout << "{\"ok\":false,\"error\":\"Styles directory not found\"}\n";
        return 1;
    }

    // Fast path: folder name matches target_id
    json pack;
    if (load_single_style_pack(styles_root / target_id, pack) && pack.value("id", "") == target_id) {
        std::cout << pack.dump() << '\n';
        return 0;
    }

    // Fallback: scan in case manifest id differs from folder name
    for (const auto& entry : fs::directory_iterator(root_can, fs::directory_options::skip_permission_denied, ec)) {
        if (load_single_style_pack(entry.path(), pack) && pack.value("id", "") == target_id) {
            std::cout << pack.dump() << '\n';
            return 0;
        }
    }

    std::cout << "{\"ok\":false,\"error\":\"Style pack not found\"}\n";
    return 1;
}

} // namespace

int main(int argc, char** argv) {
    std::ios::sync_with_stdio(false);
    std::cin.tie(nullptr);
    std::signal(SIGPIPE, SIG_IGN);

    bool do_set_display = false, do_set_cursor = false, do_set_keybind = false;
    bool do_hw = false, do_scan_apps = false, do_scan_styles = false;
    std::string monitor, mode, theme, combo, save_file_path, save_gh_user, resolve_style_id;
    bool has_save_gh = false;
    double scale = 1.0;
    int size = 24, line = 0;

    for (int i = 1; i < argc; ++i) {
        std::string_view a(argv[i]);
        if (a == "--set-display") do_set_display = true;
        else if (a == "--monitor" && i + 1 < argc) monitor = argv[++i];
        else if (a == "--mode" && i + 1 < argc) mode = argv[++i];
        else if (a == "--scale" && i + 1 < argc) scale = std::atof(argv[++i]);
        else if (a == "--set-cursor") do_set_cursor = true;
        else if (a == "--theme" && i + 1 < argc) theme = argv[++i];
        else if (a == "--size" && i + 1 < argc) size = std::atoi(argv[++i]);
        else if (a == "--set-keybind") do_set_keybind = true;
        else if (a == "--line" && i + 1 < argc) line = std::atoi(argv[++i]);
        else if (a == "--combo" && i + 1 < argc) combo = argv[++i];
        else if (a == "--save-file-stdin" && i + 1 < argc) save_file_path = argv[++i];
        else if (a == "--hw") do_hw = true;
        else if (a == "--scan-apps") do_scan_apps = true;
        else if (a == "--scan-styles") do_scan_styles = true;
        else if (a == "--resolve-style-pack" && i + 1 < argc) resolve_style_id = argv[++i];
        else if (a == "--save-gh") {
            has_save_gh = true;
            if (i + 1 < argc) save_gh_user = argv[++i];
        }
    }

    if (!save_file_path.empty()) {
        std::string input((std::istreambuf_iterator<char>(std::cin)), std::istreambuf_iterator<char>());
        return atomic_write_file(save_file_path, input) ? 0 : 1;
    }
    if (do_hw) return cmd_hw();
    if (has_save_gh) return cmd_save_gh(save_gh_user);
    if (do_scan_apps) return cmd_scan_apps();
    if (do_scan_styles) return cmd_scan_styles();
    if (!resolve_style_id.empty()) return cmd_resolve_style_pack(resolve_style_id);

    if (do_set_display) {
        auto res = cmd_set_display(monitor, mode, scale);
        std::cout << res.dump() << '\n';
        return res.value("ok", false) ? 0 : 1;
    }
    if (do_set_cursor) {
        auto res = cmd_set_cursor(theme, size);
        std::cout << res.dump() << '\n';
        return res.value("ok", false) ? 0 : 1;
    }
    if (do_set_keybind) {
        auto res = cmd_set_keybind(line, combo);
        std::cout << res.dump() << '\n';
        return res.value("ok", false) ? 0 : 1;
    }

    std::string hypr_txt = read_file_raw(hypr_lua_path());
    json state = {
        {"monitors", get_monitors()},
        {"cursors", get_cursors(hypr_txt)},
        {"keybinds", get_keybinds(hypr_txt)}
    };
    std::cout << state.dump() << '\n';
    return 0;
}
