#include <algorithm>
#include <arpa/inet.h>
#include <cerrno>
#include <chrono>
#include <csignal>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <fcntl.h>
#include <filesystem>
#include <fstream>
#include <iostream>
#include <netinet/in.h>
#include <nlohmann/json.hpp>
#include <poll.h>
#include <pwd.h>
#include <sstream>
#include <string>
#include <string_view>
#include <sys/socket.h>
#include <sys/types.h>
#include <sys/un.h>
#include <sys/utsname.h>
#include <sys/wait.h>
#include <unistd.h>
#include <unordered_set>
#include <utility>
#include <vector>

namespace fs = std::filesystem;
using json = nlohmann::json;

namespace {

std::string trim(std::string_view sv) {
    size_t start = 0;
    while (start < sv.size() && (sv[start] == ' ' || sv[start] == '\t' || sv[start] == '\r' || sv[start] == '\n'))
        ++start;
    size_t end = sv.size();
    while (end > start && (sv[end - 1] == ' ' || sv[end - 1] == '\t' || sv[end - 1] == '\r' || sv[end - 1] == '\n'))
        --end;
    return std::string(sv.substr(start, end - start));
}

std::string read_file_trimmed(const std::string& path, const std::string& def = "") {
    std::ifstream f(path, std::ios::in | std::ios::binary);
    if (!f) return def;
    std::string content((std::istreambuf_iterator<char>(f)), std::istreambuf_iterator<char>());
    return trim(content);
}

std::string read_file_raw(const std::string& path) {
    std::ifstream f(path, std::ios::in | std::ios::binary);
    if (!f) return {};
    return std::string((std::istreambuf_iterator<char>(f)), std::istreambuf_iterator<char>());
}

std::string get_home() {
    if (const char* h = std::getenv("HOME"); h && *h) return std::string(h);
    if (struct passwd* pw = getpwuid(getuid()); pw && pw->pw_dir) return std::string(pw->pw_dir);
    return "/tmp";
}

bool atomic_write_file(const fs::path& raw_path, std::string_view data) {
    std::error_code ec;
    fs::path target = fs::weakly_canonical(raw_path, ec);
    if (ec || target.empty()) target = raw_path;
    if (target.has_parent_path()) {
        fs::create_directories(target.parent_path(), ec);
    }
    fs::path tmp = target;
    tmp += ".tmp." + std::to_string(getpid());

    int fd = ::open(tmp.c_str(), O_WRONLY | O_CREAT | O_TRUNC | O_CLOEXEC, 0600);
    if (fd < 0) return false;

    const char* ptr = data.data();
    size_t left = data.size();
    while (left > 0) {
        ssize_t n = ::write(fd, ptr, left);
        if (n < 0) {
            if (errno == EINTR) continue;
            ::close(fd);
            ::unlink(tmp.c_str());
            return false;
        }
        ptr += n;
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

struct CmdResult {
    int exit_code = -1;
    std::string out;
};

CmdResult run_cmd(const std::vector<std::string>& args, int timeout_ms) {
    CmdResult res;
    if (args.empty()) return res;

    int pipefd[2];
    if (::pipe2(pipefd, O_CLOEXEC) != 0) return res;

    pid_t pid = ::fork();
    if (pid < 0) {
        ::close(pipefd[0]);
        ::close(pipefd[1]);
        return res;
    }
    if (pid == 0) {
        ::setpgid(0, 0);
        ::dup2(pipefd[1], STDOUT_FILENO);
        int devnull = ::open("/dev/null", O_RDWR);
        if (devnull >= 0) {
            ::dup2(devnull, STDIN_FILENO);
            ::dup2(devnull, STDERR_FILENO);
            if (devnull > 2) ::close(devnull);
        }
        ::close(pipefd[0]);
        ::close(pipefd[1]);
        ::setenv("LC_ALL", "C", 1);

        std::vector<char*> argv;
        argv.reserve(args.size() + 1);
        for (const auto& a : args) argv.push_back(const_cast<char*>(a.c_str()));
        argv.push_back(nullptr);

        ::execvp(argv[0], argv.data());
        ::_exit(127);
    }

    ::close(pipefd[1]);
    int flags = ::fcntl(pipefd[0], F_GETFL, 0);
    if (flags >= 0) ::fcntl(pipefd[0], F_SETFL, flags | O_NONBLOCK);

    res.out.reserve(4096);
    auto deadline = std::chrono::steady_clock::now() + std::chrono::milliseconds(timeout_ms);
    char buf[4096];
    bool timed_out = false;

    for (;;) {
        auto now = std::chrono::steady_clock::now();
        int rem_ms = static_cast<int>(std::chrono::duration_cast<std::chrono::milliseconds>(deadline - now).count());
        if (rem_ms <= 0) {
            timed_out = true;
            break;
        }
        struct pollfd pfd;
        pfd.fd = pipefd[0];
        pfd.events = POLLIN;
        pfd.revents = 0;

        int pr = ::poll(&pfd, 1, rem_ms);
        if (pr < 0) {
            if (errno == EINTR) continue;
            break;
        }
        if (pr == 0) {
            timed_out = true;
            break;
        }
        if (pfd.revents & (POLLIN | POLLHUP | POLLERR)) {
            ssize_t n = ::read(pipefd[0], buf, sizeof(buf));
            if (n > 0) {
                res.out.append(buf, static_cast<size_t>(n));
            } else if (n == 0) {
                break;
            } else if (errno != EAGAIN && errno != EWOULDBLOCK && errno != EINTR) {
                break;
            }
        }
    }

    ::close(pipefd[0]);
    if (timed_out) {
        ::kill(-pid, SIGKILL);
    }
    int status = 0;
    while (::waitpid(pid, &status, 0) < 0 && errno == EINTR) {}
    if (!timed_out && WIFEXITED(status)) {
        res.exit_code = WEXITSTATUS(status);
    }
    return res;
}

std::string get_uptime() {
    std::string raw = read_file_trimmed("/proc/uptime");
    if (raw.empty()) return "UP 00M";
    double sec_d = 0.0;
    try {
        sec_d = std::stod(raw);
    } catch (...) {
        return "UP 00M";
    }
    long long total_sec = static_cast<long long>(sec_d);
    if (total_sec < 0) total_sec = 0;
    long long days = total_sec / 86400;
    long long hours = (total_sec % 86400) / 3600;
    long long mins = (total_sec % 3600) / 60;

    char buf[48];
    if (days > 0) {
        std::snprintf(buf, sizeof(buf), "UP %lldD %02lldH", days, hours);
    } else if (hours > 0) {
        std::snprintf(buf, sizeof(buf), "UP %02lldH %02lldM", hours, mins);
    } else {
        std::snprintf(buf, sizeof(buf), "UP %02lldM", mins);
    }
    return std::string(buf);
}

std::string get_power_profile() {
    // Fast path: kernel sysfs platform_profile (0 forks)
    std::string sys_prof = read_file_trimmed("/sys/firmware/acpi/platform_profile");
    if (sys_prof == "performance") return "performance";
    if (sys_prof == "balanced" || sys_prof == "balanced-performance") return "balanced";
    if (sys_prof == "low-power" || sys_prof == "quiet") return "power-saver";

    auto r = run_cmd({"powerprofilesctl", "get"}, 1000);
    if (r.exit_code == 0) {
        std::string val = trim(r.out);
        if (val == "performance" || val == "balanced" || val == "power-saver") return val;
    }
    return "balanced";
}

std::vector<pid_t> find_devx_coffee_pids() {
    std::vector<pid_t> pids;
    std::error_code ec;
    for (const auto& entry : fs::directory_iterator("/proc", ec)) {
        std::string fname = entry.path().filename().string();
        if (fname.empty() || fname[0] < '0' || fname[0] > '9') continue;
        bool all_digits = true;
        for (char c : fname) {
            if (c < '0' || c > '9') { all_digits = false; break; }
        }
        if (!all_digits) continue;
        std::string cmdline = read_file_raw(entry.path().string() + "/cmdline");
        if (cmdline.empty()) continue;
        if (cmdline.find("systemd-inhibit") != std::string::npos &&
            cmdline.find("--who=DevX-Coffee") != std::string::npos) {
            try {
                pid_t p = static_cast<pid_t>(std::stol(fname));
                if (p > 1 && p != getpid()) pids.push_back(p);
            } catch (...) {}
        }
    }
    return pids;
}

std::vector<pid_t> find_child_pids(const std::unordered_set<pid_t>& parents) {
    std::vector<pid_t> kids;
    if (parents.empty()) return kids;
    std::error_code ec;
    for (const auto& entry : fs::directory_iterator("/proc", ec)) {
        std::string fname = entry.path().filename().string();
        if (fname.empty() || fname[0] < '0' || fname[0] > '9') continue;
        bool all_digits = true;
        for (char c : fname) {
            if (c < '0' || c > '9') { all_digits = false; break; }
        }
        if (!all_digits) continue;
        std::ifstream sf(entry.path().string() + "/status");
        std::string ln;
        while (std::getline(sf, ln)) {
            if (ln.rfind("PPid:", 0) == 0) {
                try {
                    pid_t ppid = static_cast<pid_t>(std::stol(trim(std::string_view(ln).substr(5))));
                    if (parents.count(ppid)) {
                        pid_t p = static_cast<pid_t>(std::stol(fname));
                        if (p > 1 && p != getpid()) kids.push_back(p);
                    }
                } catch (...) {}
                break;
            }
        }
    }
    return kids;
}

int cmd_coffee_cleanup() {
    auto pids = find_devx_coffee_pids();
    if (pids.empty()) return 0;
    std::unordered_set<pid_t> pset(pids.begin(), pids.end());
    auto kids = find_child_pids(pset);
    for (pid_t k : kids) ::kill(k, SIGTERM);
    for (pid_t p : pids) ::kill(p, SIGTERM);

    for (int i = 0; i < 15; ++i) {
        if (find_devx_coffee_pids().empty()) return 0;
        ::usleep(10000);
    }
    auto rem = find_devx_coffee_pids();
    std::unordered_set<pid_t> rset(rem.begin(), rem.end());
    auto rkids = find_child_pids(rset);
    for (pid_t k : rkids) ::kill(k, SIGKILL);
    for (pid_t p : rem) ::kill(p, SIGKILL);
    return 0;
}

int cmd_status() {
    std::string home = get_home();
    std::string user;
    if (const char* u = std::getenv("USER"); u && *u) {
        user = u;
    } else if (struct passwd* pw = getpwuid(getuid()); pw && pw->pw_name) {
        user = pw->pw_name;
    } else {
        user = "user";
    }

    char host_buf[256] = {};
    if (::gethostname(host_buf, sizeof(host_buf) - 1) != 0) {
        std::strcpy(host_buf, "linux");
    }

    std::string kernel = "Linux";
    struct utsname uts {};
    if (::uname(&uts) == 0) {
        std::string rel(uts.release);
        auto dash = rel.find('-');
        kernel = (dash == std::string::npos) ? rel : rel.substr(0, dash);
    }

    bool eco_flag = read_file_trimmed(home + "/.cache/devx-on-battery", "0") == "1";

    std::string wall_path;
    {
        std::error_code ec;
        fs::path wp = home + "/.cache/devx-current-wall.img";
        if (fs::exists(wp, ec)) {
            fs::path can = fs::canonical(wp, ec);
            wall_path = ec ? wp.string() : can.string();
        }
    }

    std::vector<std::string> bat_dirs;
    std::vector<std::string> ac_online_files;
    {
        std::error_code ec;
        for (const auto& entry : fs::directory_iterator("/sys/class/power_supply", ec)) {
            std::string name = entry.path().filename().string();
            if (name.rfind("BAT", 0) == 0) {
                bat_dirs.push_back(entry.path().string());
            } else if (name.rfind("AC", 0) == 0 || name.rfind("ADP", 0) == 0) {
                fs::path online = entry.path() / "online";
                if (fs::exists(online, ec)) {
                    ac_online_files.push_back(online.string());
                }
            }
        }
        std::sort(bat_dirs.begin(), bat_dirs.end());
        std::sort(ac_online_files.begin(), ac_online_files.end());
    }

    bool has_battery = !bat_dirs.empty();
    int bat_pct = -1;
    std::string bat_status = "AC";

    if (has_battery) {
        std::string cap_raw = read_file_trimmed(bat_dirs[0] + "/capacity");
        if (!cap_raw.empty()) {
            try {
                bat_pct = std::clamp(std::stoi(cap_raw), 0, 100);
            } catch (...) {}
        }
        bat_status = read_file_trimmed(bat_dirs[0] + "/status", "Unknown");
    }

    bool ac_online = true;
    if (!ac_online_files.empty()) {
        ac_online = read_file_trimmed(ac_online_files[0], "1") == "1";
    } else if (has_battery) {
        std::string low = bat_status;
        std::transform(low.begin(), low.end(), low.begin(), [](unsigned char c) { return static_cast<char>(std::tolower(c)); });
        ac_online = (low != "discharging");
    }

    json payload = {
        {"uptime", get_uptime()},
        {"user", user},
        {"host", std::string(host_buf)},
        {"kernel", kernel},
        {"profile", get_power_profile()},
        {"ecoMode", eco_flag},
        {"wallPath", wall_path},
        {"hasBattery", has_battery},
        {"batteryPercent", bat_pct},
        {"batteryStatus", bat_status},
        {"acOnline", ac_online},
        {"coffeeInhibitorAlive", !find_devx_coffee_pids().empty()}
    };
    std::cout << payload.dump() << '\n';
    return 0;
}

int query_qbittorrent_downloading_count() {
    int fd = ::socket(AF_INET, SOCK_STREAM | SOCK_NONBLOCK | SOCK_CLOEXEC, 0);
    if (fd < 0) return 0;

    struct sockaddr_in addr {};
    addr.sin_family = AF_INET;
    addr.sin_port = htons(8080);
    ::inet_pton(AF_INET, "127.0.0.1", &addr.sin_addr);

    int cr = ::connect(fd, reinterpret_cast<struct sockaddr*>(&addr), sizeof(addr));
    if (cr < 0 && errno != EINPROGRESS) {
        ::close(fd);
        return 0;
    }

    auto deadline = std::chrono::steady_clock::now() + std::chrono::milliseconds(250);
    if (cr < 0) {
        struct pollfd pfd { fd, POLLOUT, 0 };
        if (::poll(&pfd, 1, 200) <= 0) {
            ::close(fd);
            return 0;
        }
        int err = 0;
        socklen_t len = sizeof(err);
        if (::getsockopt(fd, SOL_SOCKET, SO_ERROR, &err, &len) < 0 || err != 0) {
            ::close(fd);
            return 0;
        }
    }

    static constexpr char req[] =
        "GET /api/v2/torrents/info?filter=downloading HTTP/1.1\r\n"
        "Host: 127.0.0.1\r\n"
        "Connection: close\r\n\r\n";
    if (::send(fd, req, sizeof(req) - 1, MSG_NOSIGNAL) < 0) {
        ::close(fd);
        return 0;
    }

    std::string resp;
    resp.reserve(4096);
    char buf[2048];
    for (;;) {
        auto now = std::chrono::steady_clock::now();
        int rem = static_cast<int>(std::chrono::duration_cast<std::chrono::milliseconds>(deadline - now).count());
        if (rem <= 0) break;
        struct pollfd pfd { fd, POLLIN, 0 };
        int pr = ::poll(&pfd, 1, rem);
        if (pr <= 0) break;
        ssize_t n = ::recv(fd, buf, sizeof(buf), 0);
        if (n > 0) {
            resp.append(buf, static_cast<size_t>(n));
            if (resp.size() > 262144) break;
        } else {
            break;
        }
    }
    ::close(fd);

    auto body_pos = resp.find("\r\n\r\n");
    if (body_pos == std::string::npos) return 0;
    std::string_view body(resp.data() + body_pos + 4, resp.size() - body_pos - 4);
    auto bracket = body.find('[');
    if (bracket == std::string_view::npos) return 0;
    try {
        auto arr = json::parse(body.substr(bracket));
        if (arr.is_array()) return static_cast<int>(arr.size());
    } catch (...) {}
    return 0;
}

int cmd_probe() {
    uint64_t rx = 0, tx = 0;
    {
        std::ifstream f("/proc/net/dev");
        std::string line;
        int lineno = 0;
        while (std::getline(f, line)) {
            if (++lineno <= 2) continue;
            auto colon = line.find(':');
            if (colon == std::string::npos) continue;
            std::string iface = trim(std::string_view(line.data(), colon));
            if (iface == "lo" ||
                iface.rfind("docker", 0) == 0 ||
                iface.rfind("veth", 0) == 0 ||
                iface.rfind("br-", 0) == 0 ||
                iface.rfind("virbr", 0) == 0) {
                continue;
            }
            const char* p = line.c_str() + colon + 1;
            char* end = nullptr;
            uint64_t vals[10] = {};
            int idx = 0;
            while (idx < 10) {
                while (*p == ' ' || *p == '\t') ++p;
                if (!*p) break;
                vals[idx++] = std::strtoull(p, &end, 10);
                if (end == p) break;
                p = end;
            }
            if (idx >= 9) {
                rx += vals[0];
                tx += vals[8];
            }
        }
    }

    // Single-pass /proc/<pid>/comm scan (0 pgrep spawns!)
    static const std::unordered_set<std::string_view> watched_set = {
        "qbittorrent", "transmission-daemon", "transmission-gtk",
        "deluge", "deluged", "aria2c", "curl", "wget",
        "pacman", "yay", "paru", "ffmpeg", "rsync", "steam", "blender"
    };
    static const std::unordered_set<std::string_view> downloader_set = {
        "qbittorrent", "transmission-daemon", "transmission-gtk",
        "deluge", "deluged", "aria2c", "steam", "wget", "curl"
    };

    std::unordered_set<std::string> found_procs;
    {
        std::error_code ec;
        for (const auto& entry : fs::directory_iterator("/proc", ec)) {
            std::string fname = entry.path().filename().string();
            if (fname.empty() || fname[0] < '0' || fname[0] > '9') continue;
            bool all_digits = true;
            for (char c : fname) {
                if (c < '0' || c > '9') { all_digits = false; break; }
            }
            if (!all_digits) continue;

            std::string comm = read_file_trimmed(entry.path().string() + "/comm");
            if (comm.empty()) continue;

            if (watched_set.count(comm)) {
                found_procs.insert(comm);
            } else if (comm == "transmission-da") {
                found_procs.insert("transmission-daemon");
            } else if (comm == "transmission-gt") {
                found_procs.insert("transmission-gtk");
            }
        }
    }

    std::vector<std::string> procs(found_procs.begin(), found_procs.end());
    std::sort(procs.begin(), procs.end());

    bool has_downloader = false;
    for (const auto& p : procs) {
        if (downloader_set.count(p)) {
            has_downloader = true;
            break;
        }
    }

    bool wifi_ok = false;
    std::string ssid;
    {
        auto r = run_cmd({"nmcli", "-t", "-f", "TYPE,STATE,CONNECTION", "dev"}, 800);
        if (r.exit_code == 0) {
            std::istringstream iss(r.out);
            std::string ln;
            while (std::getline(iss, ln)) {
                auto c1 = ln.find(':');
                if (c1 == std::string::npos) continue;
                auto c2 = ln.find(':', c1 + 1);
                if (c2 == std::string::npos) continue;
                std::string_view type(ln.data(), c1);
                std::string_view state(ln.data() + c1 + 1, c2 - c1 - 1);
                std::string_view conn(ln.data() + c2 + 1, ln.size() - c2 - 1);
                if (state == "connected") {
                    wifi_ok = true;
                    if (type == "wifi" || ssid.empty()) {
                        ssid = std::string(conn);
                    }
                }
            }
        } else {
            wifi_ok = true;
        }
    }

    int tor_count = 0;
    if (found_procs.count("qbittorrent")) {
        tor_count += query_qbittorrent_downloading_count();
    }
    if (found_procs.count("transmission-daemon") || found_procs.count("transmission-gtk")) {
        auto r = run_cmd({"transmission-remote", "-l"}, 800);
        if (r.exit_code == 0) {
            std::vector<std::string> lines;
            std::istringstream iss(r.out);
            std::string ln;
            while (std::getline(iss, ln)) lines.push_back(std::move(ln));
            if (lines.size() > 2) {
                for (size_t i = 1; i + 1 < lines.size(); ++i) {
                    if (lines[i].find("Downloading") != std::string::npos ||
                        lines[i].find("Up & Down") != std::string::npos) {
                        ++tor_count;
                    }
                }
            }
        }
    }

    json payload = {
        {"rx", rx},
        {"tx", tx},
        {"wifi", wifi_ok},
        {"ssid", ssid},
        {"procs", procs},
        {"torCount", tor_count},
        {"hasDownloader", has_downloader}
    };
    std::cout << payload.dump() << '\n';
    return 0;
}

int cmd_load_cfg(int argc, char** argv) {
    for (int i = 2; i < argc; ++i) {
        std::string content = read_file_raw(argv[i]);
        std::string trimmed = trim(content);
        if (!trimmed.empty()) {
            std::cout << trimmed << '\n';
            return 0;
        }
    }
    std::cout << "{}\n";
    return 0;
}

int cmd_save_cfg_stdin(int argc, char** argv) {
    if (argc < 3) return 1;
    std::string input((std::istreambuf_iterator<char>(std::cin)), std::istreambuf_iterator<char>());
    std::string out_data;
    try {
        auto parsed = json::parse(input);
        out_data = parsed.dump(2) + "\n";
    } catch (...) {
        return 2;
    }
    return atomic_write_file(argv[2], out_data) ? 0 : 1;
}

bool send_hypr_socket(std::string_view cmd) {
    const char* sig = std::getenv("HYPRLAND_INSTANCE_SIGNATURE");
    if (!sig || !*sig) return false;

    std::vector<std::string> candidates;
    if (const char* xdg = std::getenv("XDG_RUNTIME_DIR"); xdg && *xdg) {
        candidates.push_back(std::string(xdg) + "/hypr/" + sig + "/.socket.sock");
    }
    candidates.push_back(std::string("/tmp/hypr/") + sig + "/.socket.sock");

    for (const auto& sock_path : candidates) {
        if (sock_path.size() >= sizeof(sockaddr_un::sun_path)) continue;
        int fd = ::socket(AF_UNIX, SOCK_STREAM | SOCK_CLOEXEC, 0);
        if (fd < 0) continue;

        struct sockaddr_un addr {};
        addr.sun_family = AF_UNIX;
        std::strncpy(addr.sun_path, sock_path.c_str(), sizeof(addr.sun_path) - 1);

        if (::connect(fd, reinterpret_cast<struct sockaddr*>(&addr), sizeof(addr)) == 0) {
            ssize_t w = ::send(fd, cmd.data(), cmd.size(), MSG_NOSIGNAL);
            if (w > 0) {
                struct pollfd pfd { fd, POLLIN, 0 };
                if (::poll(&pfd, 1, 300) > 0) {
                    char buf[256];
                    (void)::read(fd, buf, sizeof(buf));
                }
                ::close(fd);
                return true;
            }
        }
        ::close(fd);
    }
    return false;
}

int cmd_eco(int argc, char** argv) {
    bool enable = (argc >= 3 && std::string_view(argv[2]) == "1");
    std::string home = get_home();
    atomic_write_file(home + "/.cache/devx-on-battery", enable ? "1\n" : "0\n");

    std::string val = enable ? "false" : "true";
    std::string batch = "[[BATCH]]keyword decoration:blur:enabled " + val +
                        ";keyword decoration:shadow:enabled " + val;
    if (!send_hypr_socket(batch)) {
        run_cmd({"hyprctl", "--batch",
                 "keyword decoration:blur:enabled " + val +
                 "; keyword decoration:shadow:enabled " + val}, 1500);
    }
    return 0;
}

} // namespace

int main(int argc, char** argv) {
    std::ios::sync_with_stdio(false);
    std::cin.tie(nullptr);
    std::signal(SIGPIPE, SIG_IGN);

    std::string_view cmd = (argc >= 2) ? std::string_view(argv[1]) : std::string_view("status");
    if (cmd == "status") return cmd_status();
    if (cmd == "probe") return cmd_probe();
    if (cmd == "load-cfg") return cmd_load_cfg(argc, argv);
    if (cmd == "save-cfg-stdin") return cmd_save_cfg_stdin(argc, argv);
    if (cmd == "eco") return cmd_eco(argc, argv);
    if (cmd == "coffee-cleanup") return cmd_coffee_cleanup();

    std::cerr << "Unknown command: " << cmd << '\n';
    return 1;
}
