#include <algorithm>
#include <arpa/inet.h>
#include <array>
#include <cctype>
#include <cerrno>
#include <charconv>
#include <cmath>
#include <csignal>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <curl/curl.h>
#include <dirent.h>
#include <fcntl.h>
#include <filesystem>
#include <fstream>
#include <ifaddrs.h>
#include <iostream>
#include <netinet/in.h>
#include <nlohmann/json.hpp>
#include <poll.h>
#include <string>
#include <string_view>
#include <sys/file.h>
#include <sys/socket.h>
#include <sys/stat.h>
#include <sys/statvfs.h>
#include <sys/types.h>
#include <sys/un.h>
#include <sys/utsname.h>
#include <sys/wait.h>
#include <time.h>
#include <unistd.h>
#include <unordered_map>
#include <unordered_set>
#include <vector>

namespace fs = std::filesystem;
using json = nlohmann::json;

namespace {

// =============================================================================
// SHARED POSIX / CRYPTO / JSON / HTTP UTILITIES (ISLAND PART 1 + PART 2)
// =============================================================================

struct SecretGuard {
    std::string& s;
    ~SecretGuard() {
        if (!s.empty()) explicit_bzero(s.data(), s.size());
    }
};

static std::string get_home() {
    const char* h = std::getenv("HOME");
    return (h && *h) ? std::string(h) : std::string("/tmp");
}

static std::string trim_sv(std::string_view sv) {
    size_t a = 0, b = sv.size();
    while (a < b && std::isspace(static_cast<unsigned char>(sv[a]))) ++a;
    while (b > a && std::isspace(static_cast<unsigned char>(sv[b - 1]))) --b;
    return std::string(sv.substr(a, b - a));
}

static std::string to_lower_ascii(std::string_view sv) {
    std::string out;
    out.reserve(sv.size());
    for (unsigned char c : sv) out.push_back(static_cast<char>(std::tolower(c)));
    return out;
}

static std::string to_upper_ascii(std::string_view sv) {
    std::string out;
    out.reserve(sv.size());
    for (unsigned char c : sv) out.push_back(static_cast<char>(std::toupper(c)));
    return out;
}

static bool ends_with_ci(std::string_view s, std::string_view suffix) {
    if (s.size() < suffix.size()) return false;
    size_t off = s.size() - suffix.size();
    for (size_t i = 0; i < suffix.size(); ++i) {
        if (std::tolower(static_cast<unsigned char>(s[off + i])) !=
            std::tolower(static_cast<unsigned char>(suffix[i]))) {
            return false;
        }
    }
    return true;
}

static bool is_audio_ext(std::string_view path) {
    static constexpr std::array<std::string_view, 6> kExts = {
        ".flac", ".mp3", ".m4a", ".opus", ".ogg", ".wav"
    };
    for (auto ext : kExts) {
        if (ends_with_ci(path, ext)) return true;
    }
    return false;
}

static bool which_exists(std::string_view exe) {
    if (exe.empty()) return false;
    if (exe.find('/') != std::string_view::npos) {
        std::string p(exe);
        return access(p.c_str(), X_OK) == 0;
    }
    const char* path_env = std::getenv("PATH");
    if (!path_env) return false;
    std::string_view path_sv(path_env);
    size_t pos = 0;
    while (pos <= path_sv.size()) {
        size_t next = path_sv.find(':', pos);
        std::string_view dir = (next == std::string_view::npos)
            ? path_sv.substr(pos)
            : path_sv.substr(pos, next - pos);
        if (!dir.empty()) {
            std::string full;
            full.reserve(dir.size() + 1 + exe.size());
            full.append(dir);
            if (full.back() != '/') full.push_back('/');
            full.append(exe);
            if (access(full.c_str(), X_OK) == 0) return true;
        }
        if (next == std::string_view::npos) break;
        pos = next + 1;
    }
    return false;
}

struct CmdResult {
    int exit_code = -1;
    std::string out;
    bool timed_out = false;
};

static CmdResult run_cmd_ex(const std::vector<std::string>& args,
                            int timeout_ms,
                            const std::string& cwd = "",
                            std::string_view stdin_data = {},
                            bool merge_stderr = false,
                            size_t max_bytes = 512 * 1024) {
    CmdResult res;
    if (args.empty()) return res;

    int out_pipe[2] = {-1, -1};
    int in_pipe[2] = {-1, -1};
    if (pipe2(out_pipe, O_CLOEXEC) != 0) return res;
    bool use_stdin = !stdin_data.empty();
    if (use_stdin && pipe2(in_pipe, O_CLOEXEC) != 0) {
        close(out_pipe[0]);
        close(out_pipe[1]);
        return res;
    }

    pid_t pid = fork();
    if (pid < 0) {
        close(out_pipe[0]);
        close(out_pipe[1]);
        if (use_stdin) { close(in_pipe[0]); close(in_pipe[1]); }
        return res;
    }

    if (pid == 0) {
        setpgid(0, 0);
        if (!cwd.empty()) {
            if (chdir(cwd.c_str()) != 0) _exit(126);
        }
        int devnull = open("/dev/null", O_RDWR);
        if (use_stdin) {
            dup2(in_pipe[0], STDIN_FILENO);
            close(in_pipe[0]);
            close(in_pipe[1]);
        } else if (devnull >= 0) {
            dup2(devnull, STDIN_FILENO);
        }
        dup2(out_pipe[1], STDOUT_FILENO);
        if (merge_stderr) {
            dup2(out_pipe[1], STDERR_FILENO);
        } else if (devnull >= 0) {
            dup2(devnull, STDERR_FILENO);
        }
        if (devnull > 2) close(devnull);
        close(out_pipe[0]);
        close(out_pipe[1]);

        setenv("LC_ALL", "C", 1);
        std::vector<char*> argv_ptrs;
        argv_ptrs.reserve(args.size() + 1);
        for (const auto& a : args) argv_ptrs.push_back(const_cast<char*>(a.c_str()));
        argv_ptrs.push_back(nullptr);

        execvp(argv_ptrs[0], argv_ptrs.data());
        _exit(127);
    }

    close(out_pipe[1]);
    if (use_stdin) {
        close(in_pipe[0]);
        const char* p = stdin_data.data();
        size_t rem = stdin_data.size();
        while (rem > 0) {
            ssize_t w = write(in_pipe[1], p, rem);
            if (w < 0) {
                if (errno == EINTR) continue;
                break;
            }
            p += w;
            rem -= static_cast<size_t>(w);
        }
        close(in_pipe[1]);
    }

    int flags = fcntl(out_pipe[0], F_GETFL, 0);
    if (flags >= 0) fcntl(out_pipe[0], F_SETFL, flags | O_NONBLOCK);

    struct timespec ts_start {};
    clock_gettime(CLOCK_MONOTONIC, &ts_start);
    auto elapsed_ms = [&]() -> int {
        struct timespec now {};
        clock_gettime(CLOCK_MONOTONIC, &now);
        return static_cast<int>((now.tv_sec - ts_start.tv_sec) * 1000 +
                                (now.tv_nsec - ts_start.tv_nsec) / 1000000);
    };

    char buf[4096];
    bool eof = false;
    while (!eof) {
        int rem = timeout_ms - elapsed_ms();
        if (rem <= 0) {
            res.timed_out = true;
            kill(-pid, SIGKILL);
            kill(pid, SIGKILL);
            break;
        }
        struct pollfd pfd {};
        pfd.fd = out_pipe[0];
        pfd.events = POLLIN;
        int pr = poll(&pfd, 1, rem);
        if (pr < 0) {
            if (errno == EINTR) continue;
            break;
        }
        if (pr == 0) {
            res.timed_out = true;
            kill(-pid, SIGKILL);
            kill(pid, SIGKILL);
            break;
        }
        if (pfd.revents & (POLLIN | POLLHUP | POLLERR)) {
            while (true) {
                ssize_t n = read(out_pipe[0], buf, sizeof(buf));
                if (n > 0) {
                    if (res.out.size() < max_bytes) {
                        size_t take = std::min(static_cast<size_t>(n), max_bytes - res.out.size());
                        res.out.append(buf, take);
                    }
                } else if (n == 0) {
                    eof = true;
                    break;
                } else {
                    if (errno == EAGAIN || errno == EWOULDBLOCK) break;
                    if (errno == EINTR) continue;
                    eof = true;
                    break;
                }
            }
        }
    }

    close(out_pipe[0]);
    int status = 0;
    while (waitpid(pid, &status, 0) < 0 && errno == EINTR) {}
    if (!res.timed_out && WIFEXITED(status)) {
        res.exit_code = WEXITSTATUS(status);
    }
    return res;
}

static CmdResult run_cmd(const std::vector<std::string>& args, int timeout_ms, size_t max_bytes = 512 * 1024) {
    return run_cmd_ex(args, timeout_ms, "", {}, false, max_bytes);
}

static void spawn_detached(const std::vector<std::string>& args, const std::string& cwd = "", const std::string& out_file = "") {
    if (args.empty()) return;
    pid_t pid = fork();
    if (pid < 0) return;
    if (pid == 0) {
        setsid();
        pid_t pid2 = fork();
        if (pid2 > 0) _exit(0);
        if (pid2 < 0) _exit(1);
        if (!cwd.empty()) {
            if (chdir(cwd.c_str()) != 0) {}
        }
        int devnull = open("/dev/null", O_RDWR);
        if (devnull >= 0) dup2(devnull, STDIN_FILENO);
        if (!out_file.empty()) {
            int ofd = open(out_file.c_str(), O_WRONLY | O_CREAT | O_TRUNC | O_CLOEXEC, 0600);
            if (ofd >= 0) {
                dup2(ofd, STDOUT_FILENO);
                dup2(ofd, STDERR_FILENO);
                if (ofd > 2) close(ofd);
            }
        } else if (devnull >= 0) {
            dup2(devnull, STDOUT_FILENO);
            dup2(devnull, STDERR_FILENO);
        }
        if (devnull > 2) close(devnull);

        std::vector<char*> argv_ptrs;
        argv_ptrs.reserve(args.size() + 1);
        for (const auto& a : args) argv_ptrs.push_back(const_cast<char*>(a.c_str()));
        argv_ptrs.push_back(nullptr);
        execvp(argv_ptrs[0], argv_ptrs.data());
        _exit(127);
    }
    int status = 0;
    while (waitpid(pid, &status, 0) < 0 && errno == EINTR) {}
}

static void pipe_to_wl_copy(std::string_view data) {
    if (data.empty() || !which_exists("wl-copy")) return;
    int pfd[2];
    if (pipe2(pfd, O_CLOEXEC) != 0) return;
    pid_t pid = fork();
    if (pid < 0) {
        close(pfd[0]);
        close(pfd[1]);
        return;
    }
    if (pid == 0) {
        setsid();
        pid_t pid2 = fork();
        if (pid2 > 0) _exit(0);
        if (pid2 < 0) _exit(1);
        dup2(pfd[0], STDIN_FILENO);
        int devnull = open("/dev/null", O_WRONLY);
        if (devnull >= 0) {
            dup2(devnull, STDOUT_FILENO);
            dup2(devnull, STDERR_FILENO);
            if (devnull > 2) close(devnull);
        }
        close(pfd[0]);
        close(pfd[1]);
        char* const argv[] = {const_cast<char*>("wl-copy"), nullptr};
        execvp("wl-copy", argv);
        _exit(127);
    }
    close(pfd[0]);
    const char* p = data.data();
    size_t rem = data.size();
    while (rem > 0) {
        ssize_t w = write(pfd[1], p, rem);
        if (w < 0) {
            if (errno == EINTR) continue;
            break;
        }
        p += w;
        rem -= static_cast<size_t>(w);
    }
    close(pfd[1]);
    int status = 0;
    while (waitpid(pid, &status, 0) < 0 && errno == EINTR) {}
}

static bool write_file_atomic(const fs::path& target, std::string_view content) {
    std::error_code ec;
    fs::path resolved = fs::weakly_canonical(target, ec);
    if (ec || resolved.empty()) resolved = target;
    fs::create_directories(resolved.parent_path(), ec);

    std::string lock_path = resolved.string() + ".lock";
    int lfd = open(lock_path.c_str(), O_CREAT | O_RDWR | O_CLOEXEC, 0600);
    if (lfd >= 0) flock(lfd, LOCK_EX);

    std::string tmp_path = resolved.string() + ".tmp." + std::to_string(getpid());
    int fd = open(tmp_path.c_str(), O_WRONLY | O_CREAT | O_TRUNC | O_CLOEXEC, 0644);
    bool ok = false;
    if (fd >= 0) {
        const char* p = content.data();
        size_t rem = content.size();
        ok = true;
        while (rem > 0) {
            ssize_t w = write(fd, p, rem);
            if (w < 0) {
                if (errno == EINTR) continue;
                ok = false;
                break;
            }
            p += w;
            rem -= static_cast<size_t>(w);
        }
        close(fd);
        if (ok) {
            fs::rename(tmp_path, resolved, ec);
            if (ec) {
                ok = false;
                fs::remove(tmp_path, ec);
            }
        } else {
            fs::remove(tmp_path, ec);
        }
    }

    if (lfd >= 0) {
        flock(lfd, LOCK_UN);
        close(lfd);
        fs::remove(lock_path, ec);
    }
    return ok;
}

static std::string read_file_capped(const fs::path& path, size_t max_bytes = 512 * 1024) {
    std::ifstream ifs(path, std::ios::binary);
    if (!ifs) return {};
    std::string out;
    out.resize(max_bytes);
    ifs.read(out.data(), static_cast<std::streamsize>(max_bytes));
    out.resize(static_cast<size_t>(ifs.gcount()));
    return out;
}

static std::string read_sysfs_trim(const fs::path& path) {
    return trim_sv(read_file_capped(path, 256));
}

static std::string url_decode(std::string_view sv) {
    std::string out;
    out.reserve(sv.size());
    auto hex_val = [](char c) -> int {
        if (c >= '0' && c <= '9') return c - '0';
        if (c >= 'a' && c <= 'f') return 10 + (c - 'a');
        if (c >= 'A' && c <= 'F') return 10 + (c - 'A');
        return -1;
    };
    for (size_t i = 0; i < sv.size(); ++i) {
        if (sv[i] == '%' && i + 2 < sv.size()) {
            int hi = hex_val(sv[i + 1]);
            int lo = hex_val(sv[i + 2]);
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

static std::string url_encode(std::string_view sv) {
    static constexpr char kHex[] = "0123456789ABCDEF";
    std::string out;
    out.reserve(sv.size() * 2);
    for (unsigned char c : sv) {
        if ((c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z') ||
            (c >= '0' && c <= '9') || c == '-' || c == '_' || c == '.' || c == '~') {
            out.push_back(static_cast<char>(c));
        } else if (c == ' ') {
            out.push_back('+');
        } else {
            out.push_back('%');
            out.push_back(kHex[(c >> 4) & 0xF]);
            out.push_back(kHex[c & 0xF]);
        }
    }
    return out;
}

struct HttpResp {
    long code = 0;
    std::string body;
    bool ok = false;
};

static size_t curl_write_cb(char* ptr, size_t size, size_t nmemb, void* userdata) {
    auto* dst = static_cast<std::string*>(userdata);
    size_t total = size * nmemb;
    constexpr size_t kMaxHttpBytes = 512 * 1024;
    if (dst->size() < kMaxHttpBytes) {
        size_t take = std::min(total, kMaxHttpBytes - dst->size());
        dst->append(ptr, take);
    }
    return total;
}

static HttpResp http_request(const std::string& url,
                             std::string_view method,
                             const std::string& post_body,
                             const std::string& user_agent,
                             long timeout_ms) {
    HttpResp r;
    CURL* curl = curl_easy_init();
    if (!curl) return r;

    curl_easy_setopt(curl, CURLOPT_URL, url.c_str());
    curl_easy_setopt(curl, CURLOPT_WRITEFUNCTION, curl_write_cb);
    curl_easy_setopt(curl, CURLOPT_WRITEDATA, &r.body);
    curl_easy_setopt(curl, CURLOPT_TIMEOUT_MS, timeout_ms);
    curl_easy_setopt(curl, CURLOPT_CONNECTTIMEOUT_MS, std::min<long>(timeout_ms, 2500));
    curl_easy_setopt(curl, CURLOPT_NOSIGNAL, 1L);
    curl_easy_setopt(curl, CURLOPT_FOLLOWLOCATION, 1L);
    curl_easy_setopt(curl, CURLOPT_MAXREDIRS, 3L);
    if (!user_agent.empty()) {
        curl_easy_setopt(curl, CURLOPT_USERAGENT, user_agent.c_str());
    }
    if (method == "POST") {
        curl_easy_setopt(curl, CURLOPT_POST, 1L);
        curl_easy_setopt(curl, CURLOPT_POSTFIELDS, post_body.c_str());
        curl_easy_setopt(curl, CURLOPT_POSTFIELDSIZE, static_cast<long>(post_body.size()));
    }

    CURLcode res = curl_easy_perform(curl);
    if (res == CURLE_OK) {
        curl_easy_getinfo(curl, CURLINFO_RESPONSE_CODE, &r.code);
        r.ok = (r.code >= 200 && r.code < 300);
    }
    curl_easy_cleanup(curl);
    return r;
}

static std::string last_nonempty_line(std::string_view s) {
    size_t end = s.size();
    while (end > 0) {
        size_t nl = s.rfind('\n', end - 1);
        std::string_view ln = (nl == std::string_view::npos)
            ? s.substr(0, end)
            : s.substr(nl + 1, end - nl - 1);
        std::string t = trim_sv(ln);
        if (!t.empty()) return t;
        if (nl == std::string_view::npos) break;
        end = nl;
    }
    return {};
}

static void launch_terminal_cmd(const std::vector<std::string>& inner_cmd, const std::string& cwd = "") {
    if (which_exists("kitty")) {
        std::vector<std::string> a = {"kitty"};
        if (!cwd.empty()) { a.push_back("--directory"); a.push_back(cwd); }
        if (!inner_cmd.empty()) {
            a.push_back("-e");
            a.insert(a.end(), inner_cmd.begin(), inner_cmd.end());
        }
        spawn_detached(a);
    } else if (which_exists("foot")) {
        std::vector<std::string> a = {"foot"};
        if (!cwd.empty()) { a.push_back("-D"); a.push_back(cwd); }
        a.insert(a.end(), inner_cmd.begin(), inner_cmd.end());
        spawn_detached(a);
    } else if (which_exists("alacritty")) {
        std::vector<std::string> a = {"alacritty"};
        if (!cwd.empty()) { a.push_back("--working-directory"); a.push_back(cwd); }
        if (!inner_cmd.empty()) {
            a.push_back("-e");
            a.insert(a.end(), inner_cmd.begin(), inner_cmd.end());
        }
        spawn_detached(a);
    }
}

// =============================================================================
// PART 1 COMMANDS: TORRENTS & MEDIA
// =============================================================================

static int cmd_torrent_toggle(std::string_view mode) {
    bool pause = (mode == "pause" || mode == "stop");
    if (!pause && mode != "resume" && mode != "start") {
        std::cout << json({{"ok", false}, {"error", "expected pause|resume"}}).dump() << '\n';
        return 2;
    }
    if (which_exists("transmission-remote")) {
        auto r = run_cmd({"transmission-remote", "-t", "all", pause ? "--stop" : "--start"}, 2500);
        std::cout << json({{"ok", r.exit_code == 0}, {"backend", "transmission"}}).dump() << '\n';
        return r.exit_code == 0 ? 0 : 1;
    }
    std::string url = std::string("http://127.0.0.1:8080/api/v2/torrents/") + (pause ? "pause" : "resume");
    auto resp = http_request(url, "POST", "hashes=all", "DevX-Island/1.0", 2000);
    std::cout << json({{"ok", resp.ok}, {"backend", "qbittorrent"}, {"http", resp.code}}).dump() << '\n';
    return resp.ok ? 0 : 1;
}

static int cmd_media_fade_pause(const std::string& player) {
    if (!which_exists("playerctl")) return 0;
    auto pctl_args = [&](const std::vector<std::string>& tail) {
        std::vector<std::string> cmd = {"playerctl"};
        if (!player.empty()) { cmd.push_back("-p"); cmd.push_back(player); }
        cmd.insert(cmd.end(), tail.begin(), tail.end());
        return cmd;
    };

    double orig = 1.0;
    auto vol_res = run_cmd(pctl_args({"volume"}), 800);
    if (vol_res.exit_code == 0) {
        std::string s = trim_sv(vol_res.out);
        if (!s.empty()) {
            char* endp = nullptr;
            double v = std::strtod(s.c_str(), &endp);
            if (endp != s.c_str() && std::isfinite(v) && v >= 0.0 && v <= 5.0) orig = v;
        }
    }

    static constexpr std::array<double, 4> kSteps = {0.72, 0.45, 0.20, 0.04};
    char vbuf[32];
    for (double m : kSteps) {
        std::snprintf(vbuf, sizeof(vbuf), "%.3f", orig * m);
        auto r = run_cmd(pctl_args({"volume", vbuf}), 500);
        if (r.exit_code != 0) break;
        usleep(40000);
    }

    auto pr = run_cmd(pctl_args({"pause"}), 800);
    if (pr.exit_code != 0 && !player.empty()) run_cmd({"playerctl", "pause"}, 800);
    usleep(80000);
    std::snprintf(vbuf, sizeof(vbuf), "%.3f", orig);
    run_cmd(pctl_args({"volume", vbuf}), 800);
    return 0;
}

static int cmd_mpris_follow() {
    if (!which_exists("playerctl")) return 0;
    int devnull = open("/dev/null", O_WRONLY);
    if (devnull >= 0) {
        dup2(devnull, STDERR_FILENO);
        if (devnull > 2) close(devnull);
    }
    char* const argv[] = {
        const_cast<char*>("playerctl"),
        const_cast<char*>("-F"),
        const_cast<char*>("metadata"),
        const_cast<char*>("--format"),
        const_cast<char*>("{{playerName}}|{{status}}|{{title}}|{{artist}}|{{mpris:length}}|{{xesam:url}}"),
        nullptr
    };
    execvp("playerctl", argv);
    return 0;
}

static int cmd_media_snapshot(const std::string& target_player) {
    json out{
        {"ok", true}, {"players", json::array()}, {"player", ""},
        {"pos", 0.0}, {"duration", 0.0}, {"status", "Stopped"},
        {"vol", 70}, {"muted", false}, {"url", ""}, {"title", ""}, {"artist", ""}
    };

    if (which_exists("wpctl")) {
        auto vr = run_cmd({"wpctl", "get-volume", "@DEFAULT_AUDIO_SINK@"}, 800);
        if (vr.exit_code == 0 && !vr.out.empty()) {
            out["muted"] = (vr.out.find("MUTED") != std::string::npos);
            for (size_t i = 0; i < vr.out.size(); ++i) {
                if (std::isdigit(static_cast<unsigned char>(vr.out[i]))) {
                    char* endp = nullptr;
                    double v = std::strtod(vr.out.c_str() + i, &endp);
                    if (endp != vr.out.c_str() + i && std::isfinite(v)) {
                        out["vol"] = static_cast<int>(std::lround(v * 100.0));
                        break;
                    }
                }
            }
        }
    }

    if (!which_exists("playerctl")) {
        std::cout << out.dump() << '\n';
        return 0;
    }

    auto lr = run_cmd({"playerctl", "-l"}, 1000);
    std::vector<std::string> players;
    if (lr.exit_code == 0) {
        size_t pos = 0;
        while (pos < lr.out.size()) {
            size_t nl = lr.out.find('\n', pos);
            std::string line = trim_sv(nl == std::string::npos
                ? std::string_view(lr.out).substr(pos)
                : std::string_view(lr.out).substr(pos, nl - pos));
            if (!line.empty()) players.push_back(std::move(line));
            if (nl == std::string::npos) break;
            pos = nl + 1;
        }
    }

    if (players.empty()) {
        std::cout << out.dump() << '\n';
        return 0;
    }

    out["players"] = players;
    std::string chosen = target_player;
    if (chosen.empty() || std::find(players.begin(), players.end(), chosen) == players.end()) {
        chosen = players.front();
    }
    out["player"] = chosen;

    auto pos_r = run_cmd({"playerctl", "-p", chosen, "position"}, 800);
    if (pos_r.exit_code == 0) {
        std::string ps = trim_sv(pos_r.out);
        if (!ps.empty()) {
            char* endp = nullptr;
            double v = std::strtod(ps.c_str(), &endp);
            if (endp != ps.c_str() && std::isfinite(v) && v >= 0.0) out["pos"] = v;
        }
    }

    auto mr = run_cmd({
        "playerctl", "-p", chosen, "metadata", "--format",
        "{{status}}\x1f{{mpris:length}}\x1f{{xesam:url}}\x1f{{xesam:title}}\x1f{{xesam:artist}}"
    }, 1000);

    if (mr.exit_code == 0 && !mr.out.empty()) {
        std::string line = mr.out;
        size_t nl = line.find('\n');
        if (nl != std::string::npos) line.resize(nl);

        std::array<std::string, 5> fields;
        size_t start = 0;
        for (size_t i = 0; i < 5; ++i) {
            size_t sep = (i < 4) ? line.find('\x1f', start) : std::string::npos;
            if (sep == std::string::npos) {
                fields[i] = trim_sv(std::string_view(line).substr(start));
                break;
            }
            fields[i] = trim_sv(std::string_view(line).substr(start, sep - start));
            start = sep + 1;
        }
        if (!fields[0].empty()) out["status"] = fields[0];
        if (!fields[1].empty()) {
            char* endp = nullptr;
            double us = std::strtod(fields[1].c_str(), &endp);
            if (endp != fields[1].c_str() && std::isfinite(us) && us > 0.0) {
                out["duration"] = us / 1000000.0;
            }
        }
        out["url"] = fields[2];
        out["title"] = fields[3];
        out["artist"] = fields[4];
    } else {
        auto sr = run_cmd({"playerctl", "-p", chosen, "status"}, 800);
        if (sr.exit_code == 0) {
            std::string st = trim_sv(sr.out);
            if (!st.empty()) out["status"] = st;
        }
    }

    std::cout << out.dump() << '\n';
    return 0;
}

static std::string norm_title_utf8(std::string_view input) {
    std::string stripped;
    stripped.reserve(input.size());
    int paren = 0, brack = 0;
    for (char c : input) {
        if (c == '(') { ++paren; continue; }
        if (c == ')' && paren > 0) { --paren; continue; }
        if (c == '[') { ++brack; continue; }
        if (c == ']' && brack > 0) { --brack; continue; }
        if (paren == 0 && brack == 0) stripped.push_back(c);
    }

    std::string out;
    out.reserve(stripped.size());
    bool last_space = true;
    size_t i = 0;
    while (i < stripped.size()) {
        unsigned char c = static_cast<unsigned char>(stripped[i]);
        if (c < 0x80) {
            if (std::isalnum(c)) {
                out.push_back(static_cast<char>(std::tolower(c)));
                last_space = false;
            } else if (!last_space) {
                out.push_back(' ');
                last_space = true;
            }
            ++i;
        } else if ((c == 0xD0 || c == 0xD1) && i + 1 < stripped.size()) {
            unsigned char c2 = static_cast<unsigned char>(stripped[i + 1]);
            uint32_t cp = ((c & 0x1F) << 6) | (c2 & 0x3F);
            if (cp >= 0x0410 && cp <= 0x042F) cp += 0x20;
            else if (cp == 0x0401) cp = 0x0451;
            if ((cp >= 0x0430 && cp <= 0x044F) || cp == 0x0451) {
                out.push_back(static_cast<char>(0xC0 | (cp >> 6)));
                out.push_back(static_cast<char>(0x80 | (cp & 0x3F)));
                last_space = false;
            } else if (!last_space) {
                out.push_back(' ');
                last_space = true;
            }
            i += 2;
        } else {
            size_t adv = 1;
            if ((c & 0xE0) == 0xC0) adv = 2;
            else if ((c & 0xF0) == 0xE0) adv = 3;
            else if ((c & 0xF8) == 0xF0) adv = 4;
            i += adv;
            if (!last_space) {
                out.push_back(' ');
                last_space = true;
            }
        }
    }
    if (!out.empty() && out.back() == ' ') out.pop_back();
    return out;
}

static std::string make_safe_cache_key(const std::string& artist, const std::string& title) {
    std::string raw = artist + " - " + title;
    size_t a = 0, b = raw.size();
    while (a < b && (raw[a] == ' ' || raw[a] == '-')) ++a;
    while (b > a && (raw[b - 1] == ' ' || raw[b - 1] == '-')) --b;
    std::string out;
    out.reserve(b - a);
    bool prev_bad = false;
    for (size_t i = a; i < b; ++i) {
        char c = raw[i];
        bool bad = (c == '\\' || c == '/' || c == ':' || c == '*' ||
                    c == '?' || c == '"' || c == '<' || c == '>' || c == '|');
        if (bad) {
            if (!prev_bad) out.push_back('_');
            prev_bad = true;
        } else {
            out.push_back(c);
            prev_bad = false;
        }
    }
    return out;
}

static std::unordered_map<std::string, std::vector<std::string>> read_flac_vorbis_binary(const fs::path& path) {
    std::unordered_map<std::string, std::vector<std::string>> tags;
    std::ifstream f(path, std::ios::binary);
    if (!f) return tags;

    char magic[4];
    if (!f.read(magic, 4) || std::memcmp(magic, "fLaC", 4) != 0) return tags;

    while (f) {
        unsigned char hdr[4];
        if (!f.read(reinterpret_cast<char*>(hdr), 4)) break;
        bool is_last = (hdr[0] & 0x80) != 0;
        unsigned int btype = hdr[0] & 0x7F;
        uint32_t blen = (static_cast<uint32_t>(hdr[1]) << 16) |
                        (static_cast<uint32_t>(hdr[2]) << 8) |
                        static_cast<uint32_t>(hdr[3]);
        if (btype == 4) {
            if (blen > 2 * 1024 * 1024) break;
            std::string data(blen, '\0');
            if (!f.read(data.data(), static_cast<std::streamsize>(blen))) break;
            auto read_le32 = [&](size_t off) -> uint32_t {
                return static_cast<uint32_t>(static_cast<unsigned char>(data[off])) |
                       (static_cast<uint32_t>(static_cast<unsigned char>(data[off + 1])) << 8) |
                       (static_cast<uint32_t>(static_cast<unsigned char>(data[off + 2])) << 16) |
                       (static_cast<uint32_t>(static_cast<unsigned char>(data[off + 3])) << 24);
            };
            if (data.size() >= 8) {
                uint32_t vlen = read_le32(0);
                size_t pos = 4 + static_cast<size_t>(vlen);
                if (pos + 4 <= data.size()) {
                    uint32_t cnt = read_le32(pos);
                    pos += 4;
                    for (uint32_t i = 0; i < cnt && pos + 4 <= data.size(); ++i) {
                        uint32_t ilen = read_le32(pos);
                        pos += 4;
                        if (pos + ilen > data.size()) break;
                        std::string_view item(data.data() + pos, ilen);
                        pos += ilen;
                        size_t eq = item.find('=');
                        if (eq != std::string_view::npos) {
                            std::string k = to_upper_ascii(trim_sv(item.substr(0, eq)));
                            tags[k].emplace_back(item.substr(eq + 1));
                        }
                    }
                }
            }
            break;
        } else {
            f.seekg(static_cast<std::streamoff>(blen), std::ios::cur);
        }
        if (is_last) break;
    }
    return tags;
}

static std::string read_embedded_lyrics(const fs::path& path) {
    std::error_code ec;
    if (path.empty() || !fs::is_regular_file(path, ec)) return {};

    static constexpr std::array<const char*, 6> kLyricTags = {
        "SYNCEDLYRICS", "LYRICS", "UNSYNCEDLYRICS", "USLT", "SYLT", "LYRIC"
    };

    if (ends_with_ci(path.string(), ".flac")) {
        auto vtags = read_flac_vorbis_binary(path);
        for (const char* k : kLyricTags) {
            auto it = vtags.find(k);
            if (it != vtags.end() && !it->second.empty()) {
                std::string joined;
                for (size_t i = 0; i < it->second.size(); ++i) {
                    if (i > 0) joined.push_back('\n');
                    joined += it->second[i];
                }
                std::string t = trim_sv(joined);
                if (!t.empty()) return t;
            }
        }
    }

    if (which_exists("ffprobe")) {
        auto r = run_cmd({
            "ffprobe", "-v", "quiet",
            "-show_entries", "format_tags=LYRICS:format_tags=SYNCEDLYRICS:format_tags=UNSYNCEDLYRICS:format_tags=USLT:stream_tags=LYRICS",
            "-of", "default=nw=1:nk=1",
            path.string()
        }, 3000);
        if (r.exit_code == 0) {
            std::string s = trim_sv(r.out);
            if (!s.empty()) {
                std::string unesc;
                unesc.reserve(s.size());
                for (size_t i = 0; i < s.size(); ++i) {
                    if (s[i] == '\\' && i + 3 < s.size() && s[i + 1] == 'r' && s[i + 2] == '\\' && s[i + 3] == 'n') {
                        unesc.push_back('\n');
                        i += 3;
                    } else if (s[i] == '\\' && i + 1 < s.size() && s[i + 1] == 'n') {
                        unesc.push_back('\n');
                        i += 1;
                    } else {
                        unesc.push_back(s[i]);
                    }
                }
                return unesc;
            }
        }
    }
    return {};
}

static std::string try_audio_file(const fs::path& path) {
    std::error_code ec;
    if (path.empty() || !fs::is_regular_file(path, ec)) return {};
    fs::path base = path;
    base.replace_extension();
    static constexpr std::array<const char*, 3> kSideExts = {".lrc", ".LRC", ".txt"};
    for (const char* ext : kSideExts) {
        fs::path cand = base;
        cand += ext;
        if (fs::is_regular_file(cand, ec)) {
            std::string txt = trim_sv(read_file_capped(cand, 256 * 1024));
            if (!txt.empty()) return txt;
        }
    }
    return read_embedded_lyrics(path);
}

static std::string resolve_xdg_music_dir(const std::string& home) {
    fs::path cfg = fs::path(home) / ".config" / "user-dirs.dirs";
    std::ifstream ifs(cfg);
    if (!ifs) return {};
    std::string line;
    while (std::getline(ifs, line)) {
        std::string t = trim_sv(line);
        if (t.rfind("XDG_MUSIC_DIR=", 0) == 0) {
            std::string val = t.substr(14);
            if (val.size() >= 2 && val.front() == '"' && val.back() == '"') {
                val = val.substr(1, val.size() - 2);
            }
            if (val.rfind("$HOME", 0) == 0) val = home + val.substr(5);
            return val;
        }
    }
    return {};
}

static json parse_lrc_to_json(std::string_view raw) {
    struct Line { double time_sec; std::string text; };
    std::vector<Line> synced;
    std::vector<Line> plain;

    size_t pos = 0;
    while (pos < raw.size()) {
        size_t nl = raw.find('\n', pos);
        std::string_view sv = (nl == std::string_view::npos) ? raw.substr(pos) : raw.substr(pos, nl - pos);
        if (!sv.empty() && sv.back() == '\r') sv.remove_suffix(1);
        std::string line = trim_sv(sv);
        pos = (nl == std::string_view::npos) ? raw.size() : nl + 1;
        if (line.empty()) continue;

        std::vector<double> stamps;
        std::string clean;
        clean.reserve(line.size());

        size_t i = 0;
        while (i < line.size()) {
            if (line[i] == '[') {
                size_t close = line.find(']', i + 1);
                if (close != std::string::npos) {
                    std::string_view inner(line.data() + i + 1, close - i - 1);
                    size_t colon = inner.find(':');
                    if (colon != std::string_view::npos && colon > 0) {
                        int mins = -1;
                        auto r1 = std::from_chars(inner.data(), inner.data() + colon, mins);
                        if (r1.ec == std::errc{} && r1.ptr == inner.data() + colon && mins >= 0) {
                            std::string sec_s(inner.substr(colon + 1));
                            char* endp = nullptr;
                            double secs = std::strtod(sec_s.c_str(), &endp);
                            if (endp == sec_s.c_str() + sec_s.size() && std::isfinite(secs) && secs >= 0.0) {
                                stamps.push_back(mins * 60.0 + secs);
                            }
                        }
                    }
                    i = close + 1;
                    continue;
                }
            }
            clean.push_back(line[i]);
            ++i;
        }

        std::string clean_trim = trim_sv(clean);
        if (!stamps.empty()) {
            for (double ts : stamps) {
                synced.push_back({ts, clean_trim.empty() ? std::string("\xE2\x80\xA2\xE2\x80\xA2\xE2\x80\xA2") : clean_trim});
            }
        } else {
            bool is_meta = false;
            if (line.size() >= 4 && line.front() == '[') {
                size_t col = line.find(':');
                if (col != std::string::npos && col > 1 && col <= 8) {
                    std::string tag = to_lower_ascii(std::string_view(line).substr(1, col - 1));
                    if (tag == "ar" || tag == "ti" || tag == "al" || tag == "by" ||
                        tag == "offset" || tag == "length" || tag == "re" || tag == "ve") {
                        is_meta = true;
                    }
                }
            }
            if (!is_meta) plain.push_back({-1.0, std::move(line)});
        }
    }

    json arr = json::array();
    bool is_synced = !synced.empty();
    if (is_synced) {
        std::stable_sort(synced.begin(), synced.end(), [](const Line& a, const Line& b) {
            return a.time_sec < b.time_sec;
        });
        for (const auto& l : synced) arr.push_back(json{{"timeSec", l.time_sec}, {"text", l.text}});
    } else {
        for (const auto& l : plain) arr.push_back(json{{"timeSec", -1.0}, {"text", l.text}});
    }
    return json{{"ok", true}, {"synced", is_synced}, {"lines", std::move(arr)}};
}

static int emit_lyrics(std::string_view raw) {
    std::cout << parse_lrc_to_json(raw).dump() << '\n';
    return 0;
}

static int cmd_media_lyrics(std::string url, std::string title, std::string artist,
                            const std::string& player, const std::string& force_flag) {
    std::string low_artist = to_lower_ascii(artist);
    if ((artist.empty() || low_artist == "idle" || low_artist == "unknown artist")) {
        size_t dash = title.find(" - ");
        if (dash != std::string::npos) {
            artist = trim_sv(std::string_view(title).substr(0, dash));
            title = trim_sv(std::string_view(title).substr(dash + 3));
            low_artist = to_lower_ascii(artist);
        }
    }

    std::string home = get_home();
    fs::path cache_dir = fs::path(home) / ".cache" / "devx-lyrics";
    std::error_code ec;
    fs::create_directories(cache_dir, ec);

    std::string safe_key = make_safe_cache_key(artist, title);
    fs::path cache_lrc = cache_dir / (safe_key + ".lrc");
    fs::path cache_none = cache_dir / (safe_key + ".none");

    if (force_flag == "1" && !safe_key.empty() && fs::is_regular_file(cache_none, ec)) {
        fs::remove(cache_none, ec);
    }

    if (!safe_key.empty() && fs::is_regular_file(cache_lrc, ec)) {
        std::string cached = trim_sv(read_file_capped(cache_lrc, 256 * 1024));
        if (!cached.empty()) return emit_lyrics(cached);
    }

    std::string local_path;
    if (url.rfind("file://", 0) == 0) {
        std::string_view rest = std::string_view(url).substr(7);
        if (!rest.empty() && rest[0] != '/') {
            size_t slash = rest.find('/');
            if (slash != std::string_view::npos) rest = rest.substr(slash);
        }
        size_t q = rest.find_first_of("?#");
        if (q != std::string_view::npos) rest = rest.substr(0, q);
        local_path = url_decode(rest);
    } else if (!url.empty() && url[0] == '/') {
        local_path = url;
    }
    if (!local_path.empty()) {
        std::string res = try_audio_file(local_path);
        if (!res.empty()) return emit_lyrics(res);
    }

    uid_t my_uid = getuid();
    if (DIR* pdir = opendir("/proc")) {
        struct dirent* ent = nullptr;
        char link_buf[PATH_MAX];
        while ((ent = readdir(pdir)) != nullptr) {
            const char* name = ent->d_name;
            if (!std::isdigit(static_cast<unsigned char>(name[0]))) continue;
            bool all_dig = true;
            for (const char* p = name; *p; ++p) {
                if (!std::isdigit(static_cast<unsigned char>(*p))) { all_dig = false; break; }
            }
            if (!all_dig) continue;

            std::string proc_path = std::string("/proc/") + name;
            struct stat st {};
            if (stat(proc_path.c_str(), &st) != 0 || st.st_uid != my_uid) continue;

            std::string fd_dir_path = proc_path + "/fd";
            DIR* fdir = opendir(fd_dir_path.c_str());
            if (!fdir) continue;
            struct dirent* fent = nullptr;
            while ((fent = readdir(fdir)) != nullptr) {
                if (fent->d_name[0] == '.') continue;
                std::string fpath = fd_dir_path + "/" + fent->d_name;
                ssize_t n = readlink(fpath.c_str(), link_buf, sizeof(link_buf) - 1);
                if (n <= 0) continue;
                link_buf[n] = '\0';
                std::string_view target(link_buf, static_cast<size_t>(n));
                if (is_audio_ext(target) && fs::is_regular_file(fs::path(target), ec)) {
                    std::string res = try_audio_file(fs::path(target));
                    if (!res.empty()) {
                        closedir(fdir);
                        closedir(pdir);
                        return emit_lyrics(res);
                    }
                }
            }
            closedir(fdir);
        }
        closedir(pdir);
    }

    std::string n_title = norm_title_utf8(title);
    if (!n_title.empty()) {
        std::vector<std::string> candidates = {
            resolve_xdg_music_dir(home), home + "/Music", home + "/Музыка", home + "/Namida",
            home + "/Downloads", home + "/Desktop", home + "/.local/share/namida",
            home + "/.local/share/com.msob7y.namida", home + "/.config/namida",
            home + "/.cache/namida", home + "/.lyrics"
        };
        std::vector<fs::path> search_roots;
        std::unordered_set<std::string> seen_roots;
        for (const auto& c : candidates) {
            if (!c.empty() && seen_roots.insert(c).second && fs::is_directory(c, ec)) {
                search_roots.emplace_back(c);
            }
        }

        std::vector<fs::path> flac_pool;
        flac_pool.reserve(120);

        for (const auto& root_dir : search_roots) {
            auto opts = fs::directory_options::skip_permission_denied;
            fs::recursive_directory_iterator it(root_dir, opts, ec);
            fs::recursive_directory_iterator end;
            while (!ec && it != end) {
                if (it.depth() > 5) {
                    it.disable_recursion_pending();
                    it.increment(ec);
                    continue;
                }
                const fs::path& fp = it->path();
                std::string fname = fp.filename().string();
                if (!fname.empty() && fname[0] == '.') {
                    if (it->is_directory(ec)) it.disable_recursion_pending();
                    it.increment(ec);
                    continue;
                }
                if (it->is_regular_file(ec)) {
                    bool is_lrc = ends_with_ci(fname, ".lrc");
                    bool is_aud = !is_lrc && is_audio_ext(fname);
                    if (is_lrc || is_aud) {
                        std::string n_fn = norm_title_utf8(fp.stem().string());
                        if (is_lrc && n_fn.find(n_title) != std::string::npos) {
                            std::string txt = trim_sv(read_file_capped(fp, 256 * 1024));
                            if (!txt.empty()) return emit_lyrics(txt);
                        } else if (is_aud) {
                            if (n_fn.find(n_title) != std::string::npos) {
                                std::string res = try_audio_file(fp);
                                if (!res.empty()) return emit_lyrics(res);
                            } else if (ends_with_ci(fname, ".flac") && flac_pool.size() < 120) {
                                flac_pool.push_back(fp);
                            }
                        }
                    }
                }
                it.increment(ec);
            }
        }

        for (const auto& fp : flac_pool) {
            auto vtags = read_flac_vorbis_binary(fp);
            auto tit = vtags.find("TITLE");
            if (tit != vtags.end()) {
                std::string joined;
                for (size_t i = 0; i < tit->second.size(); ++i) {
                    if (i > 0) joined.push_back(' ');
                    joined += tit->second[i];
                }
                if (norm_title_utf8(joined) == n_title) {
                    std::string res = try_audio_file(fp);
                    if (!res.empty()) return emit_lyrics(res);
                }
            }
        }
    }

    if (which_exists("playerctl")) {
        std::vector<std::string> cmd = {"playerctl"};
        if (!player.empty()) { cmd.push_back("-p"); cmd.push_back(player); }
        cmd.push_back("metadata");
        cmd.push_back("xesam:asText");
        auto mr = run_cmd(cmd, 1500);
        if (mr.exit_code == 0) {
            std::string txt = trim_sv(mr.out);
            if (!txt.empty()) return emit_lyrics(txt);
        }
    }

    bool neg_cached = false;
    if (!safe_key.empty()) {
        struct stat st {};
        if (stat(cache_none.c_str(), &st) == 0 && (time(nullptr) - st.st_mtime < 600)) neg_cached = true;
    }

    if (!title.empty() && !neg_cached) {
        std::vector<std::string> api_urls;
        if (!artist.empty() && low_artist != "idle" && low_artist != "unknown artist") {
            api_urls.push_back("https://lrclib.net/api/get?artist_name=" + url_encode(artist) +
                               "&track_name=" + url_encode(title));
        }
        std::string q = trim_sv(artist + " " + title);
        api_urls.push_back("https://lrclib.net/api/search?q=" + url_encode(q));

        for (const auto& api_u : api_urls) {
            auto resp = http_request(api_u, "GET", "", "Quickshell-DevX-Media/1.0", 4000);
            if (!resp.ok || resp.body.empty()) continue;
            auto payload = json::parse(resp.body, nullptr, false);
            if (payload.is_discarded()) continue;

            std::string best;
            auto check_obj = [&](const json& it) {
                if (!it.is_object()) return;
                if (it.contains("syncedLyrics") && it["syncedLyrics"].is_string()) {
                    std::string s = trim_sv(it["syncedLyrics"].get<std::string>());
                    if (!s.empty()) { best = std::move(s); return; }
                }
                if (best.empty() && it.contains("plainLyrics") && it["plainLyrics"].is_string()) {
                    std::string p = trim_sv(it["plainLyrics"].get<std::string>());
                    if (!p.empty()) best = std::move(p);
                }
            };

            if (payload.is_array()) {
                for (const auto& it : payload) {
                    check_obj(it);
                    if (!best.empty() && best.find('[') != std::string::npos) break;
                }
            } else if (payload.is_object()) {
                check_obj(payload);
            }

            if (!best.empty()) {
                if (!safe_key.empty()) write_file_atomic(cache_lrc, best);
                return emit_lyrics(best);
            }
        }
        if (!safe_key.empty()) write_file_atomic(cache_none, "0");
    }

    std::cout << json({{"ok", true}, {"synced", false}, {"lines", json::array()}}).dump() << '\n';
    return 0;
}

// =============================================================================
// PART 2 COMMANDS: DEVX FILTER
// =============================================================================

static std::string resolve_git_root(const std::string& p) {
    std::error_code ec;
    fs::path rp = fs::weakly_canonical(p, ec);
    if (ec || !fs::is_directory(rp, ec)) return {};
    auto r = run_cmd_ex({"git", "rev-parse", "--show-toplevel"}, 2000, rp.string());
    return (r.exit_code == 0) ? trim_sv(r.out) : std::string{};
}

static std::string find_devx_repo() {
    std::string home = get_home();
    std::array<std::string, 3> cands = {
        home + "/.config/quickshell",
        home + "/DevX-Desk",
        home + "/Projects/DevX-Desk"
    };
    for (const auto& c : cands) {
        std::string g = resolve_git_root(c);
        if (!g.empty()) return g;
    }
    return {};
}

static std::vector<std::string> scan_listening_dev_ports_proc() {
    static constexpr std::array<uint16_t, 9> kWatch = {
        3000, 3001, 4200, 5173, 5432, 6379, 8000, 8080, 8888
    };
    std::unordered_set<uint16_t> found;
    for (const char* pfile : {"/proc/net/tcp", "/proc/net/tcp6"}) {
        std::ifstream ifs(pfile);
        if (!ifs) continue;
        std::string line;
        std::getline(ifs, line); // header
        while (std::getline(ifs, line)) {
            // Format: sl local_address rem_address st ...
            size_t pos = 0;
            while (pos < line.size() && std::isspace(static_cast<unsigned char>(line[pos]))) ++pos;
            // skip sl
            while (pos < line.size() && !std::isspace(static_cast<unsigned char>(line[pos]))) ++pos;
            while (pos < line.size() && std::isspace(static_cast<unsigned char>(line[pos]))) ++pos;
            // local_address
            size_t la_start = pos;
            while (pos < line.size() && !std::isspace(static_cast<unsigned char>(line[pos]))) ++pos;
            std::string_view local_addr(line.data() + la_start, pos - la_start);
            while (pos < line.size() && std::isspace(static_cast<unsigned char>(line[pos]))) ++pos;
            // skip rem_address
            while (pos < line.size() && !std::isspace(static_cast<unsigned char>(line[pos]))) ++pos;
            while (pos < line.size() && std::isspace(static_cast<unsigned char>(line[pos]))) ++pos;
            // st (0A == LISTEN)
            if (pos + 2 > line.size() || line[pos] != '0' || (line[pos + 1] != 'A' && line[pos + 1] != 'a')) continue;
            size_t colon = local_addr.rfind(':');
            if (colon == std::string_view::npos || colon + 1 >= local_addr.size()) continue;
            unsigned int port = 0;
            auto sv = local_addr.substr(colon + 1);
            auto rc = std::from_chars(sv.data(), sv.data() + sv.size(), port, 16);
            if (rc.ec != std::errc{}) continue;
            for (uint16_t w : kWatch) {
                if (port == w) { found.insert(w); break; }
            }
        }
    }
    std::vector<std::string> out;
    out.reserve(found.size());
    for (uint16_t p : found) out.push_back(std::to_string(p));
    std::sort(out.begin(), out.end());
    return out;
}

static int cmd_devx_local(const std::string& active_repo, bool heavy, const std::vector<std::string>& repos) {
    std::string branch = "no-git";
    int dirty = 0, ahead = 0, behind = 0;
    std::string last_msg = "not a git repository";

    std::string aroot = resolve_git_root(active_repo);
    if (!aroot.empty()) {
        auto br = run_cmd_ex({"git", "rev-parse", "--abbrev-ref", "HEAD"}, 2000, aroot);
        branch = (br.exit_code == 0 && !trim_sv(br.out).empty()) ? trim_sv(br.out) : "HEAD";

        auto porc = run_cmd_ex({"git", "status", "--porcelain"}, 2500, aroot);
        if (porc.exit_code == 0) {
            size_t pos = 0;
            while (pos < porc.out.size()) {
                size_t nl = porc.out.find('\n', pos);
                std::string_view ln = (nl == std::string::npos)
                    ? std::string_view(porc.out).substr(pos)
                    : std::string_view(porc.out).substr(pos, nl - pos);
                if (!trim_sv(ln).empty()) ++dirty;
                if (nl == std::string::npos) break;
                pos = nl + 1;
            }
        }

        auto ab = run_cmd_ex({"git", "rev-list", "--left-right", "--count", "HEAD...@{upstream}"}, 2000, aroot);
        if (ab.exit_code == 0) {
            std::string s = trim_sv(ab.out);
            std::sscanf(s.c_str(), "%d %d", &ahead, &behind);
        }

        auto lm = run_cmd_ex({"git", "log", "-1", "--pretty=%s"}, 2000, aroot);
        std::string msg = trim_sv(lm.out);
        last_msg = msg.empty() ? "no commits" : msg;
    }

    json out{
        {"branch", branch}, {"dirty", dirty}, {"ahead", ahead},
        {"behind", behind}, {"msg", last_msg}, {"heavy", heavy}
    };

    if (heavy) {
        std::unordered_set<std::string> seen;
        int today_c = 0, add_l = 0, del_l = 0;
        for (const auto& r : repos) {
            std::string gr = resolve_git_root(r);
            if (gr.empty() || !seen.insert(gr).second) continue;
            auto co = run_cmd_ex({"git", "rev-list", "--count", "--since=midnight", "HEAD"}, 2000, gr);
            if (co.exit_code == 0) {
                std::string cs = trim_sv(co.out);
                int v = 0;
                if (std::from_chars(cs.data(), cs.data() + cs.size(), v).ec == std::errc{}) today_c += v;
            }
            auto st = run_cmd_ex({"git", "log", "--since=midnight", "--numstat", "--pretty=tformat:"}, 3000, gr);
            if (st.exit_code == 0) {
                size_t pos = 0;
                while (pos < st.out.size()) {
                    size_t nl = st.out.find('\n', pos);
                    std::string_view ln = (nl == std::string::npos)
                        ? std::string_view(st.out).substr(pos)
                        : std::string_view(st.out).substr(pos, nl - pos);
                    size_t t1 = ln.find('\t');
                    if (t1 != std::string_view::npos) {
                        size_t t2 = ln.find('\t', t1 + 1);
                        if (t2 != std::string_view::npos) {
                            int a = 0, d = 0;
                            auto ra = std::from_chars(ln.data(), ln.data() + t1, a);
                            auto rd = std::from_chars(ln.data() + t1 + 1, ln.data() + t2, d);
                            if (ra.ec == std::errc{} && ra.ptr == ln.data() + t1 &&
                                rd.ec == std::errc{} && rd.ptr == ln.data() + t2) {
                                add_l += a;
                                del_l += d;
                            }
                        }
                    }
                    if (nl == std::string::npos) break;
                    pos = nl + 1;
                }
            }
        }
        out["todayC"] = today_c;
        out["addL"] = add_l;
        out["delL"] = del_l;
    }

    int qs_err = 0;
    if (which_exists("qs")) {
        auto ql = run_cmd({"qs", "log", "--no-follow"}, 1500);
        if (ql.exit_code == 0 && !ql.out.empty()) {
            std::vector<std::string_view> lines;
            size_t pos = 0;
            while (pos < ql.out.size()) {
                size_t nl = ql.out.find('\n', pos);
                lines.push_back(nl == std::string::npos
                    ? std::string_view(ql.out).substr(pos)
                    : std::string_view(ql.out).substr(pos, nl - pos));
                if (nl == std::string::npos) break;
                pos = nl + 1;
            }
            size_t start = lines.size() > 60 ? (lines.size() - 60) : 0;
            for (size_t i = start; i < lines.size(); ++i) {
                std::string low = to_lower_ascii(lines[i]);
                if (low.find("error") != std::string::npos ||
                    low.find("qrc:") != std::string::npos ||
                    low.find("typeerror") != std::string::npos ||
                    low.find("referenceerror") != std::string::npos) {
                    ++qs_err;
                }
            }
        }
    }

    out["qsErr"] = qs_err;
    out["ports"] = scan_listening_dev_ports_proc();
    std::cout << out.dump() << '\n';
    return 0;
}

static int cmd_devx_ci(const std::string& repo_path) {
    json out{{"status", "none"}, {"workflow", ""}};
    std::string top = resolve_git_root(repo_path);
    if (top.empty() || !which_exists("gh")) {
        std::cout << out.dump() << '\n';
        return 0;
    }
    auto r = run_cmd_ex({"gh", "run", "list", "--limit", "1", "--json", "status,conclusion,workflowName"}, 8000, top);
    if (r.exit_code == 0 && !r.out.empty()) {
        auto j = json::parse(r.out, nullptr, false);
        if (j.is_array() && !j.empty() && j[0].is_object()) {
            const auto& item = j[0];
            std::string st;
            if (item.contains("conclusion") && item["conclusion"].is_string() && !item["conclusion"].get<std::string>().empty()) {
                st = to_lower_ascii(item["conclusion"].get<std::string>());
            } else if (item.contains("status") && item["status"].is_string() && !item["status"].get<std::string>().empty()) {
                st = to_lower_ascii(item["status"].get<std::string>());
            } else {
                st = "none";
            }
            out["status"] = st;
            if (item.contains("workflowName") && item["workflowName"].is_string()) {
                out["workflow"] = item["workflowName"].get<std::string>();
            }
        }
    }
    std::cout << out.dump() << '\n';
    return 0;
}

static int cmd_devx_sync(const std::string& repo_path, std::string_view mode) {
    std::string top = resolve_git_root(repo_path);
    if (top.empty()) {
        std::cout << json({{"code", 1}, {"msg", "not a git repository"}}).dump() << '\n';
        return 0;
    }
    if (mode == "pull") {
        auto r = run_cmd_ex({"git", "pull", "--rebase", "--autostash"}, 25000, top, {}, true);
        std::cout << json({{"code", r.exit_code}, {"msg", last_nonempty_line(r.out)}}).dump() << '\n';
        return 0;
    }
    auto st = run_cmd_ex({"git", "status", "--porcelain"}, 3000, top);
    if (!trim_sv(st.out).empty()) {
        auto a = run_cmd_ex({"git", "add", "-A"}, 5000, top, {}, true);
        if (a.exit_code != 0) {
            std::cout << json({{"code", 2}, {"msg", last_nonempty_line(a.out)}}).dump() << '\n';
            return 0;
        }
        auto c = run_cmd_ex({"git", "commit", "-m", "chore: quick sync"}, 8000, top, {}, true);
        if (c.exit_code != 0) {
            std::cout << json({{"code", 2}, {"msg", last_nonempty_line(c.out)}}).dump() << '\n';
            return 0;
        }
    }
    auto p = run_cmd_ex({"git", "push"}, 25000, top, {}, true);
    std::cout << json({{"code", p.exit_code}, {"msg", last_nonempty_line(p.out)}}).dump() << '\n';
    return 0;
}

static int cmd_devx_ota_check() {
    std::string repo = find_devx_repo();
    if (!repo.empty()) {
        auto br_r = run_cmd_ex({"git", "rev-parse", "--abbrev-ref", "HEAD"}, 2000, repo);
        std::string br = trim_sv(br_r.out);
        if (br_r.exit_code != 0 || br.empty() || br == "HEAD") br = "main";

        auto fr = run_cmd_ex({"git", "fetch", "--quiet", "origin", br}, 18000, repo, {}, true);
        if (fr.exit_code != 0) {
            std::string err = last_nonempty_line(fr.out);
            std::cout << json({{"ok", false}, {"err", err.empty() ? "git fetch failed" : err}}).dump() << '\n';
            return 0;
        }
        std::string lsha = trim_sv(run_cmd_ex({"git", "rev-parse", "--short=7", "HEAD"}, 2000, repo).out);
        std::string rsha = trim_sv(run_cmd_ex({"git", "rev-parse", "--short=7", "origin/" + br}, 2000, repo).out);
        std::string cnt_s = trim_sv(run_cmd_ex({"git", "rev-list", "--count", "HEAD..origin/" + br}, 2000, repo).out);
        std::string msg = trim_sv(run_cmd_ex({"git", "log", "-1", "--pretty=%s", "origin/" + br}, 2000, repo).out);
        int cnt = 0;
        std::from_chars(cnt_s.data(), cnt_s.data() + cnt_s.size(), cnt);
        std::cout << json({{"ok", true}, {"behind", cnt}, {"local", lsha}, {"remote", rsha}, {"msg", msg}, {"repo", repo}}).dump() << '\n';
        return 0;
    }

    auto resp = http_request("https://api.github.com/repos/ToxicStyle-DevXplorer/DevX-Desk/commits/main",
                             "GET", "", "DevX-Desk-OTA/1.0", 8000);
    if (resp.ok) {
        auto j = json::parse(resp.body, nullptr, false);
        if (j.is_object()) {
            std::string sha = j.value("sha", "");
            if (sha.size() > 7) sha.resize(7);
            std::string msg;
            if (j.contains("commit") && j["commit"].is_object()) {
                msg = j["commit"].value("message", "");
                size_t nl = msg.find('\n');
                if (nl != std::string::npos) msg.resize(nl);
            }
            std::cout << json({{"ok", true}, {"behind", 1}, {"local", "copy"}, {"remote", sha}, {"msg", msg}, {"repo", ""}}).dump() << '\n';
            return 0;
        }
    }
    std::cout << json({{"ok", false}, {"err", "GitHub unreachable"}}).dump() << '\n';
    return 0;
}

static std::string query_hypr_ipc(const std::string& req) {
    const char* xdg = std::getenv("XDG_RUNTIME_DIR");
    const char* sig = std::getenv("HYPRLAND_INSTANCE_SIGNATURE");
    if (!xdg || !*xdg || !sig || !*sig) return {};
    std::string sp = std::string(xdg) + "/hypr/" + sig + "/.socket.sock";
    if (sp.size() >= sizeof(sockaddr_un{}.sun_path)) return {};

    int fd = socket(AF_UNIX, SOCK_STREAM | SOCK_CLOEXEC, 0);
    if (fd < 0) return {};

    struct timeval tv {};
    tv.tv_sec = 0;
    tv.tv_usec = 350000;
    setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &tv, sizeof(tv));
    setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &tv, sizeof(tv));

    struct sockaddr_un addr {};
    addr.sun_family = AF_UNIX;
    std::memcpy(addr.sun_path, sp.c_str(), sp.size() + 1);

    if (connect(fd, reinterpret_cast<struct sockaddr*>(&addr), sizeof(addr)) != 0) {
        close(fd);
        return {};
    }

    size_t off = 0;
    while (off < req.size()) {
        ssize_t n = send(fd, req.data() + off, req.size() - off, MSG_NOSIGNAL);
        if (n <= 0) { close(fd); return {}; }
        off += static_cast<size_t>(n);
    }

    std::string out;
    out.reserve(8192);
    char buf[4096];
    for (;;) {
        ssize_t n = recv(fd, buf, sizeof(buf), 0);
        if (n <= 0) break;
        out.append(buf, static_cast<size_t>(n));
        if (out.size() > 1024 * 1024) break;
    }
    close(fd);
    return out;
}

static bool compute_desktop_occluded() {
    std::string mon_raw = query_hypr_ipc("j/monitors");
    std::string cli_raw = query_hypr_ipc("j/clients");
    if (mon_raw.empty() || cli_raw.empty()) return false;

    auto mons = json::parse(mon_raw, nullptr, false);
    auto clis = json::parse(cli_raw, nullptr, false);
    if (!mons.is_array() || !clis.is_array() || mons.empty()) return false;

    struct MonState {
        int active_ws = -1;
        int special_ws = 0;
        double area = 1920.0 * 1080.0;
        bool occluded = false;
        double float_area = 0.0;
    };
    std::vector<MonState> mstates;
    for (const auto& m : mons) {
        if (!m.is_object() || m.value("disabled", false)) continue;
        MonState ms;
        if (m.contains("activeWorkspace") && m["activeWorkspace"].is_object()) {
            ms.active_ws = m["activeWorkspace"].value("id", -1);
        }
        if (m.contains("specialWorkspace") && m["specialWorkspace"].is_object()) {
            ms.special_ws = m["specialWorkspace"].value("id", 0);
        }
        double scale = m.value("scale", 1.0);
        if (scale <= 0.1) scale = 1.0;
        double mw = static_cast<double>(m.value("width", 1920)) / scale;
        double mh = static_cast<double>(m.value("height", 1080)) / scale;
        int tr = m.value("transform", 0);
        if (tr % 2 == 1) std::swap(mw, mh);
        ms.area = std::max(1.0, mw * mh);
        mstates.push_back(ms);
    }
    if (mstates.empty()) return false;

    for (const auto& c : clis) {
        if (!c.is_object()) continue;
        if (!c.value("mapped", true) || c.value("hidden", false)) continue;
        int ws_id = -999999;
        if (c.contains("workspace") && c["workspace"].is_object()) {
            ws_id = c["workspace"].value("id", -999999);
        }
        if (ws_id == -999999) continue;

        bool floating = c.value("floating", false);
        int fs_mode = c.value("fullscreen", 0);
        int fs_cli = c.value("fullscreenClient", 0);
        double cw = 0.0, ch = 0.0;
        if (c.contains("size") && c["size"].is_array() && c["size"].size() >= 2) {
            cw = std::max(0.0, c["size"][0].get<double>());
            ch = std::max(0.0, c["size"][1].get<double>());
        }
        double carea = cw * ch;

        for (auto& ms : mstates) {
            bool on_mon = (ws_id == ms.active_ws) || (ms.special_ws != 0 && ws_id == ms.special_ws);
            if (!on_mon) continue;
            if (fs_mode > 0 || fs_cli > 0 || !floating) {
                ms.occluded = true;
            } else if (carea >= ms.area * 0.72) {
                ms.occluded = true;
            } else {
                ms.float_area += carea;
                if (ms.float_area >= ms.area * 0.78) ms.occluded = true;
            }
        }
    }

    for (const auto& ms : mstates) {
        if (!ms.occluded) return false;
    }
    return true;
}

static int cmd_mpvpaper_pause(std::string_view mode) {
    const char* xdg = std::getenv("XDG_RUNTIME_DIR");
    std::string sock_path = (xdg && *xdg)
        ? (std::string(xdg) + "/devx-mpvpaper.sock")
        : std::string("/tmp/devx-mpvpaper.sock");

    if (sock_path.size() >= sizeof(sockaddr_un{}.sun_path)) return 0;

    struct stat st {};
    if (stat(sock_path.c_str(), &st) != 0 || !S_ISSOCK(st.st_mode)) return 0;

    bool pause = false;
    if (mode == "auto") {
        pause = compute_desktop_occluded();
    } else {
        pause = (mode == "1" || mode == "true" || mode == "pause");
    }

    int fd = socket(AF_UNIX, SOCK_STREAM | SOCK_CLOEXEC, 0);
    if (fd < 0) return 0;

    struct timeval tv {};
    tv.tv_sec = 0;
    tv.tv_usec = 250000;
    setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &tv, sizeof(tv));
    setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &tv, sizeof(tv));

    struct sockaddr_un addr {};
    addr.sun_family = AF_UNIX;
    std::memcpy(addr.sun_path, sock_path.c_str(), sock_path.size() + 1);

    if (connect(fd, reinterpret_cast<struct sockaddr*>(&addr), sizeof(addr)) == 0) {
        const char* payload = pause
            ? "{\"command\":[\"set_property\",\"pause\",true]}\n"
            : "{\"command\":[\"set_property\",\"pause\",false]}\n";
        size_t len = std::strlen(payload);
        size_t off = 0;
        while (off < len) {
            ssize_t n = send(fd, payload + off, len - off, MSG_NOSIGNAL);
            if (n <= 0) break;
            off += static_cast<size_t>(n);
        }
    }
    close(fd);
    return 0;
}

static std::vector<std::string> detect_cpp_link_libs(const fs::path& cpp_path) {
    std::vector<std::string> libs;
    std::ifstream ifs(cpp_path);
    if (!ifs) return libs;
    bool has_curl = false, has_sqlite = false, has_pthread = false;
    bool has_archive = false, has_magic = false, has_x11 = false;
    std::string line;
    int line_count = 0;
    while (line_count < 160 && std::getline(ifs, line)) {
        ++line_count;
        if (line.find("#include") == std::string::npos) continue;
        if (line.find("curl/curl.h") != std::string::npos) has_curl = true;
        if (line.find("sqlite3.h") != std::string::npos) has_sqlite = true;
        if (line.find("<thread>") != std::string::npos || line.find("pthread.h") != std::string::npos) has_pthread = true;
        if (line.find("archive.h") != std::string::npos) has_archive = true;
        if (line.find("magic.h") != std::string::npos) has_magic = true;
        if (line.find("X11/") != std::string::npos) has_x11 = true;
    }
    if (has_curl) libs.push_back("-lcurl");
    if (has_sqlite) libs.push_back("-lsqlite3");
    if (has_archive) libs.push_back("-larchive");
    if (has_magic) libs.push_back("-lmagic");
    if (has_x11) libs.push_back("-lX11");
    if (has_pthread) libs.push_back("-pthread");
    return libs;
}

static std::string find_qt6_qmllint() {
    static constexpr std::array<const char*, 3> kCandidates = {
        "/usr/lib/qt6/bin/qmllint",
        "/usr/bin/qmllint6",
        "/usr/bin/qmllint-qt6"
    };
    for (const char* p : kCandidates) {
        if (access(p, X_OK) == 0) return p;
    }
    if (which_exists("qmllint6")) return "qmllint6";
    if (which_exists("qmllint-qt6")) return "qmllint-qt6";
    return {};
}

static void ensure_helper_symlink(const fs::path& bin_path, const fs::path& qs_scripts_dir) {
    std::error_code ec;
    chmod(bin_path.c_str(), 0755);
    if (!fs::exists(qs_scripts_dir, ec)) return;
    fs::path link_path = qs_scripts_dir / bin_path.filename();
    if (fs::exists(link_path, ec) && fs::equivalent(link_path, bin_path, ec)) return;
    if (fs::is_symlink(link_path, ec)) {
        fs::remove(link_path, ec);
    }
    if (!fs::exists(link_path, ec)) {
        fs::create_symlink(bin_path, link_path, ec);
    }
}

static int cmd_devx_ota_apply(const std::string& repo_url) {
    std::string home = get_home();
    fs::path qs_dir = fs::path(home) / ".config" / "quickshell";
    fs::path qs_scripts_dir = qs_dir / "scripts";
    std::error_code ec;
    fs::path qs_real = fs::weakly_canonical(qs_dir, ec);
    if (ec) qs_real = qs_dir;

    std::string repo = find_devx_repo();
    bool freshly_cloned = false;
    if (repo.empty()) {
        repo = home + "/DevX-Desk";
        auto cl = run_cmd_ex({"git", "clone", "--depth", "50", repo_url, repo}, 60000, "", {}, true);
        if (cl.exit_code != 0) {
            std::cout << json({{"ok", false}, {"err", last_nonempty_line(cl.out)}}).dump() << '\n';
            return 0;
        }
        freshly_cloned = true;
    }

    static constexpr std::array<const char*, 11> kPreserve = {
        "devx-ui.json", "music_state.json", "filemanager_state.json", "island.json",
        "widgets.json", "screenshot.json", "devx-power.json", "devx-dropshelf.json",
        "reminders.json", "screentime.json", "github_user.txt"
    };
    const char* xdg_rt = std::getenv("XDG_RUNTIME_DIR");
    fs::path pres_base = (xdg_rt && *xdg_rt) ? fs::path(xdg_rt) : fs::path("/tmp");
    fs::path pres_dir = pres_base / ("devx-ota-preserve-" + std::to_string(getpid()));
    fs::create_directories(pres_dir, ec);
    for (const char* f : kPreserve) {
        fs::path src = qs_dir / f;
        if (fs::is_regular_file(src, ec)) {
            fs::copy_file(src, pres_dir / f, fs::copy_options::overwrite_existing, ec);
        }
    }

    auto restore_preserve = [&]() {
        for (const char* f : kPreserve) {
            fs::path src = pres_dir / f;
            if (fs::is_regular_file(src, ec)) {
                fs::copy_file(src, qs_dir / f, fs::copy_options::overwrite_existing, ec);
            }
        }
        fs::remove_all(pres_dir, ec);
    };

    auto cleanup_err = [&](const std::string& err_msg) -> int {
        restore_preserve();
        std::cout << json({{"ok", false}, {"err", err_msg.empty() ? "Update failed" : err_msg}}).dump() << '\n';
        return 0;
    };

    auto br_r = run_cmd_ex({"git", "rev-parse", "--abbrev-ref", "HEAD"}, 2000, repo);
    std::string br = trim_sv(br_r.out);
    if (br_r.exit_code != 0 || br.empty() || br == "HEAD") br = "main";

    std::string old_head = trim_sv(run_cmd_ex({"git", "rev-parse", "HEAD"}, 2000, repo).out);

    auto fr = run_cmd_ex({"git", "fetch", "--quiet", "origin", br}, 25000, repo, {}, true);
    if (fr.exit_code != 0) return cleanup_err(last_nonempty_line(fr.out));

    int cnt = 0;
    std::string cnt_s = trim_sv(run_cmd_ex({"git", "rev-list", "--count", "HEAD..origin/" + br}, 2000, repo).out);
    std::from_chars(cnt_s.data(), cnt_s.data() + cnt_s.size(), cnt);

    bool stashed = false;
    auto porc = run_cmd_ex({"git", "status", "--porcelain"}, 2500, repo);
    if (!trim_sv(porc.out).empty()) {
        auto st = run_cmd_ex({"git", "stash", "push", "-u", "-m", "devx-ota-autostash"}, 15000, repo, {}, true);
        if (st.exit_code != 0) {
            return cleanup_err("Auto-stash failed: " + last_nonempty_line(st.out));
        }
        stashed = true;
    }

    auto restore_stash_on_pull_fail = [&]() {
        if (stashed) {
            run_cmd_ex({"git", "stash", "pop"}, 15000, repo, {}, true);
        }
    };

    auto mr = run_cmd_ex({"git", "pull", "--ff-only", "origin", br}, 25000, repo, {}, true);
    if (mr.exit_code != 0) {
        auto pr = run_cmd_ex({"git", "pull", "--rebase", "origin", br}, 30000, repo, {}, true);
        if (pr.exit_code != 0) {
            run_cmd_ex({"git", "rebase", "--abort"}, 5000, repo, {}, true);
            restore_stash_on_pull_fail();
            return cleanup_err("Pull failed: " + last_nonempty_line(pr.out));
        }
    }

    if (stashed) {
        auto pop = run_cmd_ex({"git", "stash", "pop"}, 15000, repo, {}, true);
        if (pop.exit_code != 0) {
            // Roll back cleanly so no conflict markers corrupt QML/Lua files
            if (!old_head.empty()) {
                run_cmd_ex({"git", "reset", "--hard", old_head}, 10000, repo, {}, true);
                run_cmd_ex({"git", "stash", "pop"}, 15000, repo, {}, true);
            }
            return cleanup_err("Local edits conflict with patch (rolled back cleanly)");
        }
    }

    std::string new_head = trim_sv(run_cmd_ex({"git", "rev-parse", "HEAD"}, 2000, repo).out);

    std::vector<std::string> changed_cpp;
    std::vector<std::string> changed_qml;
    if (!old_head.empty() && !new_head.empty() && old_head != new_head) {
        auto df = run_cmd_ex({"git", "diff", "--name-only", old_head + ".." + new_head}, 5000, repo);
        if (df.exit_code == 0) {
            size_t pos = 0;
            while (pos < df.out.size()) {
                size_t nl = df.out.find('\n', pos);
                std::string rel = trim_sv(nl == std::string::npos ? df.out.substr(pos) : df.out.substr(pos, nl - pos));
                pos = (nl == std::string::npos) ? df.out.size() : nl + 1;
                if (rel.empty()) continue;
                if (rel.rfind("quickshell/.config/quickshell/scripts/", 0) == 0 && ends_with_ci(rel, "_helper.cpp")) {
                    changed_cpp.push_back(rel);
                } else if (rel.rfind("quickshell/.config/quickshell/", 0) == 0 && ends_with_ci(rel, ".qml")) {
                    changed_qml.push_back(rel);
                }
            }
        }
    }

    std::vector<std::string> rebuilt;
    if (!changed_cpp.empty() && which_exists("g++")) {
        for (const auto& rel : changed_cpp) {
            fs::path cpp_path = fs::path(repo) / rel;
            if (!fs::is_regular_file(cpp_path, ec)) continue;
            fs::path bin_path = cpp_path;
            bin_path.replace_extension("");
            fs::path tmp_bin = bin_path.string() + ".new." + std::to_string(getpid());

            std::vector<std::string> argv = {
                "g++", "-O3", "-march=native", "-flto", "-std=c++20",
                "-Wall", "-Wextra", "-s",
                cpp_path.string(), "-o", tmp_bin.string()
            };
            auto libs = detect_cpp_link_libs(cpp_path);
            argv.insert(argv.end(), libs.begin(), libs.end());

            auto br_c = run_cmd_ex(argv, 90000, repo, {}, true);
            if (br_c.exit_code != 0) {
                fs::remove(tmp_bin, ec);
                return cleanup_err("Rebuild failed (" + bin_path.filename().string() + "): " + last_nonempty_line(br_c.out));
            }
            chmod(tmp_bin.c_str(), 0755);
            fs::rename(tmp_bin, bin_path, ec);
            if (ec) {
                fs::remove(tmp_bin, ec);
                return cleanup_err("Install failed (" + bin_path.filename().string() + ")");
            }
            ensure_helper_symlink(bin_path, qs_scripts_dir);
            rebuilt.push_back(bin_path.filename().string());
        }
    }

    // Verify executable bits and symlinks for existing *_helper binaries
    fs::path repo_scripts_dir = fs::path(repo) / "quickshell" / ".config" / "quickshell" / "scripts";
    if (fs::is_directory(repo_scripts_dir, ec)) {
        for (const auto& entry : fs::directory_iterator(repo_scripts_dir, ec)) {
            if (!entry.is_regular_file(ec)) continue;
            std::string fname = entry.path().filename().string();
            if (ends_with_ci(fname, "_helper")) {
                ensure_helper_symlink(entry.path(), qs_scripts_dir);
            }
        }
    }

    std::string qs_real_s = qs_real.string();
    if (freshly_cloned || qs_real_s.rfind(repo + "/", 0) != 0) {
        fs::path inst = fs::path(repo) / "install.sh";
        if (access(inst.c_str(), X_OK) == 0) {
            run_cmd_ex({"bash", inst.string(), "--no-deps"}, 20000, repo);
        }
    }

    restore_preserve();

    // Fast Qt6 qmllint check on changed QML files (if installed)
    std::string lint_err;
    if (!changed_qml.empty()) {
        std::string qlint = find_qt6_qmllint();
        if (!qlint.empty()) {
            std::vector<std::string> lcmd = {qlint};
            size_t limit = std::min<size_t>(changed_qml.size(), 24);
            for (size_t i = 0; i < limit; ++i) {
                fs::path qp = fs::path(repo) / changed_qml[i];
                if (fs::is_regular_file(qp, ec)) lcmd.push_back(qp.string());
            }
            if (lcmd.size() > 1) {
                auto lr = run_cmd_ex(lcmd, 15000, repo, {}, true);
                if (lr.out.find("Error:") != std::string::npos) {
                    size_t ep = lr.out.find("Error:");
                    size_t nl = lr.out.find('\n', ep);
                    lint_err = trim_sv(nl == std::string::npos ? lr.out.substr(ep) : lr.out.substr(ep, nl - ep));
                }
            }
        }
    }

    std::string sha = trim_sv(run_cmd_ex({"git", "rev-parse", "--short=7", "HEAD"}, 2000, repo).out);
    std::string msg = trim_sv(run_cmd_ex({"git", "log", "-1", "--pretty=%s"}, 2000, repo).out);
    if (which_exists("hyprctl")) run_cmd({"hyprctl", "reload"}, 2000);

    if (!lint_err.empty()) {
        std::cout << json({
            {"ok", false},
            {"applied", cnt},
            {"sha", sha},
            {"rebuilt", rebuilt},
            {"stashed", stashed},
            {"err", "qmllint: " + lint_err}
        }).dump() << '\n';
        return 0;
    }

    std::cout << json({
        {"ok", true},
        {"applied", cnt},
        {"sha", sha},
        {"msg", msg.empty() ? "Updated" : msg},
        {"rebuilt", rebuilt},
        {"stashed", stashed}
    }).dump() << '\n';
    return 0;
}

static int cmd_devx_action(std::string_view act, const std::string& arg) {
    if (act == "open-term") {
        std::error_code ec;
        std::string dir = (!arg.empty() && fs::is_directory(arg, ec)) ? arg : get_home();
        launch_terminal_cmd({}, dir);
        return 0;
    }
    if (act == "open-github") {
        std::string top = resolve_git_root(arg);
        std::string url = "https://github.com/ToxicStyle-DevXplorer/DevX-Desk";
        if (!top.empty()) {
            auto r = run_cmd_ex({"git", "remote", "get-url", "origin"}, 2000, top);
            std::string raw = trim_sv(r.out);
            if (!raw.empty()) {
                if (raw.rfind("git@", 0) == 0) {
                    size_t col = raw.find(':');
                    if (col != std::string::npos) {
                        raw = "https://" + raw.substr(4, col - 4) + "/" + raw.substr(col + 1);
                    }
                }
                if (ends_with_ci(raw, ".git")) raw.resize(raw.size() - 4);
                url = raw;
            }
        }
        spawn_detached({"xdg-open", url});
        return 0;
    }
    if (act == "kill-port") {
        int port = 0;
        if (std::from_chars(arg.data(), arg.data() + arg.size(), port).ec == std::errc{} && port > 0 && port <= 65535) {
            if (which_exists("fuser")) run_cmd({"fuser", "-k", std::to_string(port) + "/tcp"}, 2000);
        }
        return 0;
    }
    if (act == "gen-secret") {
        static constexpr char kChars[] = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789";
        int fd = open("/dev/urandom", O_RDONLY | O_CLOEXEC);
        if (fd >= 0) {
            std::string key;
            key.reserve(24);
            SecretGuard guard{key};
            unsigned char buf[64];
            while (key.size() < 24) {
                ssize_t n = read(fd, buf, sizeof(buf));
                if (n <= 0) break;
                for (ssize_t i = 0; i < n && key.size() < 24; ++i) {
                    if (buf[i] < 248) key.push_back(kChars[buf[i] % 62]);
                }
            }
            close(fd);
            if (key.size() == 24) pipe_to_wl_copy(key);
        }
        return 0;
    }
    if (act == "copy-ssh") {
        std::string home = get_home();
        std::error_code ec;
        for (const char* name : {"id_ed25519.pub", "id_rsa.pub"}) {
            fs::path kp = fs::path(home) / ".ssh" / name;
            if (fs::is_regular_file(kp, ec)) {
                std::string raw = read_file_capped(kp, 16384);
                raw.erase(std::remove(raw.begin(), raw.end(), '\n'), raw.end());
                raw.erase(std::remove(raw.begin(), raw.end(), '\r'), raw.end());
                if (!raw.empty()) pipe_to_wl_copy(raw);
                break;
            }
        }
        return 0;
    }
    if (act == "open-qslog") {
        launch_terminal_cmd({"bash", "-c", "qs log; read -n 1"});
        return 0;
    }
    return 2;
}

// =============================================================================
// PART 2 COMMANDS: NETWORK FILTER
// =============================================================================

static std::pair<std::string, std::string> get_default_route_iface_gw() {
    std::ifstream ifs("/proc/net/route");
    if (!ifs) return {};
    std::string line;
    std::getline(ifs, line);
    while (std::getline(ifs, line)) {
        char iface[64] = {};
        unsigned long dest = 1, gw = 0;
        if (std::sscanf(line.c_str(), "%63s %lx %lx", iface, &dest, &gw) == 3 && dest == 0) {
            struct in_addr addr {};
            addr.s_addr = static_cast<uint32_t>(gw);
            char ipbuf[INET_ADDRSTRLEN] = {};
            inet_ntop(AF_INET, &addr, ipbuf, sizeof(ipbuf));
            return {std::string(iface), std::string(ipbuf)};
        }
    }
    return {};
}

static std::string find_wifi_iface() {
    std::error_code ec;
    for (const auto& e : fs::directory_iterator("/sys/class/net", ec)) {
        if (fs::is_directory(e.path() / "wireless", ec)) {
            return e.path().filename().string();
        }
    }
    return {};
}

static int count_established_ssh_proc() {
    int count = 0;
    for (const char* pfile : {"/proc/net/tcp", "/proc/net/tcp6"}) {
        std::ifstream ifs(pfile);
        if (!ifs) continue;
        std::string line;
        std::getline(ifs, line);
        while (std::getline(ifs, line)) {
            size_t pos = 0;
            auto next_tok = [&]() -> std::string_view {
                while (pos < line.size() && std::isspace(static_cast<unsigned char>(line[pos]))) ++pos;
                size_t s = pos;
                while (pos < line.size() && !std::isspace(static_cast<unsigned char>(line[pos]))) ++pos;
                return std::string_view(line.data() + s, pos - s);
            };
            (void)next_tok(); // sl
            auto loc = next_tok();
            auto rem = next_tok();
            auto st = next_tok();
            if (st != "01") continue; // ESTABLISHED
            auto parse_port = [](std::string_view a) -> unsigned int {
                size_t c = a.rfind(':');
                if (c == std::string_view::npos) return 0;
                unsigned int p = 0;
                std::from_chars(a.data() + c + 1, a.data() + a.size(), p, 16);
                return p;
            };
            if (parse_port(loc) == 22 || parse_port(rem) == 22) ++count;
        }
    }
    return count;
}

static int cmd_net_fast(bool full) {
    auto [iface, gw] = get_default_route_iface_gw();
    std::error_code ec;
    if (iface.empty()) {
        for (const auto& e : fs::directory_iterator("/sys/class/net", ec)) {
            std::string n = e.path().filename().string();
            if (n == "lo" || n.rfind("docker", 0) == 0 || n.rfind("br-", 0) == 0 ||
                n.rfind("veth", 0) == 0 || n.rfind("virbr", 0) == 0) continue;
            iface = n;
            break;
        }
    }
    if (iface.empty()) iface = "wlan0";

    uint64_t rx = 0, tx = 0;
    {
        std::string rs = read_sysfs_trim("/sys/class/net/" + iface + "/statistics/rx_bytes");
        std::string ts = read_sysfs_trim("/sys/class/net/" + iface + "/statistics/tx_bytes");
        std::from_chars(rs.data(), rs.data() + rs.size(), rx);
        std::from_chars(ts.data(), ts.data() + ts.size(), tx);
    }

    std::string usb_if;
    for (const auto& e : fs::directory_iterator("/sys/class/net", ec)) {
        std::string n = e.path().filename().string();
        bool cand = (n.rfind("usb", 0) == 0) || (n == "eth1") ||
                    (n.rfind("enp", 0) == 0 && n.find('u') != std::string::npos);
        if (!cand) continue;
        std::string car = read_sysfs_trim(e.path() / "carrier");
        std::string op = read_sysfs_trim(e.path() / "operstate");
        if (car == "1" || op == "up") { usb_if = n; break; }
    }

    json out{
        {"iface", iface}, {"rx", rx}, {"tx", tx}, {"usbIf", usb_if}, {"full", full}
    };
    if (!full) {
        std::cout << out.dump() << '\n';
        return 0;
    }

    std::string wif = find_wifi_iface();
    if (wif.empty()) wif = iface;

    int drops = 0;
    {
        std::ifstream ifs("/proc/net/dev");
        std::string line;
        std::string pref = iface + ":";
        while (std::getline(ifs, line)) {
            std::string t = trim_sv(line);
            if (t.rfind(pref, 0) == 0) {
                std::string_view rest = std::string_view(t).substr(pref.size());
                uint64_t vals[16] = {};
                int vi = 0;
                size_t p = 0;
                while (p < rest.size() && vi < 16) {
                    while (p < rest.size() && std::isspace(static_cast<unsigned char>(rest[p]))) ++p;
                    size_t s = p;
                    while (p < rest.size() && !std::isspace(static_cast<unsigned char>(rest[p]))) ++p;
                    if (p > s) std::from_chars(rest.data() + s, rest.data() + p, vals[vi++]);
                }
                drops = static_cast<int>(vals[3] + vals[11]);
                break;
            }
        }
    }

    int mtu = 1500, speed = 1000;
    {
        std::string ms = read_sysfs_trim("/sys/class/net/" + iface + "/mtu");
        std::string ss = read_sysfs_trim("/sys/class/net/" + iface + "/speed");
        std::from_chars(ms.data(), ms.data() + ms.size(), mtu);
        int sp = 0;
        if (std::from_chars(ss.data(), ss.data() + ss.size(), sp).ec == std::errc{} && sp > 0) speed = sp;
    }

    std::string local_ip = "127.0.0.1";
    int prefix_len = 24;
    struct ifaddrs* ifaddr = nullptr;
    if (getifaddrs(&ifaddr) == 0 && ifaddr) {
        for (struct ifaddrs* ifa = ifaddr; ifa; ifa = ifa->ifa_next) {
            if (!ifa->ifa_addr || !ifa->ifa_name || iface != ifa->ifa_name) continue;
            if (ifa->ifa_addr->sa_family == AF_INET) {
                char ipb[INET_ADDRSTRLEN] = {};
                auto* sin = reinterpret_cast<struct sockaddr_in*>(ifa->ifa_addr);
                inet_ntop(AF_INET, &sin->sin_addr, ipb, sizeof(ipb));
                local_ip = ipb;
                if (ifa->ifa_netmask) {
                    uint32_t m = ntohl(reinterpret_cast<struct sockaddr_in*>(ifa->ifa_netmask)->sin_addr.s_addr);
                    prefix_len = __builtin_popcount(m);
                }
                break;
            }
        }
        freeifaddrs(ifaddr);
    }

    std::string ssid, bssid = "--", chan = "CH 36";
    int dbm = -55, freq = 5180;
    if (which_exists("iw")) {
        auto link = run_cmd({"iw", "dev", wif, "link"}, 1200);
        if (link.exit_code == 0) {
            size_t pos = 0;
            while (pos < link.out.size()) {
                size_t nl = link.out.find('\n', pos);
                std::string ln = trim_sv(nl == std::string::npos
                    ? std::string_view(link.out).substr(pos)
                    : std::string_view(link.out).substr(pos, nl - pos));
                if (ln.rfind("Connected to ", 0) == 0) {
                    size_t sp = ln.find(' ', 13);
                    bssid = ln.substr(13, sp == std::string::npos ? std::string::npos : sp - 13);
                } else if (ln.rfind("SSID: ", 0) == 0) {
                    ssid = ln.substr(6);
                } else if (ln.rfind("signal: ", 0) == 0) {
                    std::sscanf(ln.c_str() + 8, "%d", &dbm);
                } else if (ln.rfind("freq: ", 0) == 0) {
                    std::sscanf(ln.c_str() + 6, "%d", &freq);
                }
                if (nl == std::string::npos) break;
                pos = nl + 1;
            }
        }
        auto info = run_cmd({"iw", "dev", wif, "info"}, 1000);
        if (info.exit_code == 0) {
            size_t cp = info.out.find("channel ");
            if (cp != std::string::npos) {
                int ch = 0;
                if (std::sscanf(info.out.c_str() + cp + 8, "%d", &ch) == 1 && ch > 0) {
                    chan = "CH " + std::to_string(ch);
                }
            }
        }
    }

    std::string vpn_nm;
    bool metered = false;
    if (which_exists("nmcli")) {
        auto vr = run_cmd({"nmcli", "-t", "-f", "NAME,TYPE", "con", "show", "--active"}, 1200);
        if (vr.exit_code == 0) {
            size_t pos = 0;
            while (pos < vr.out.size()) {
                size_t nl = vr.out.find('\n', pos);
                std::string_view ln = (nl == std::string::npos)
                    ? std::string_view(vr.out).substr(pos)
                    : std::string_view(vr.out).substr(pos, nl - pos);
                size_t col = ln.rfind(':');
                if (col != std::string_view::npos) {
                    auto tp = ln.substr(col + 1);
                    if (tp == "wireguard" || tp == "vpn" || tp == "tun") {
                        vpn_nm = std::string(ln.substr(0, col));
                        break;
                    }
                }
                if (nl == std::string::npos) break;
                pos = nl + 1;
            }
        }
        auto mr = run_cmd({"nmcli", "-t", "-f", "GENERAL.METERED", "dev", "show", iface}, 1000);
        if (mr.exit_code == 0 && mr.out.find("yes") != std::string::npos) metered = true;
    }
    if (vpn_nm.empty() && which_exists("warp-cli")) {
        auto wr = run_cmd({"warp-cli", "status"}, 1000);
        if (wr.exit_code == 0 && wr.out.find("Connected") != std::string::npos) vpn_nm = "WARP";
    }

    out["wif"] = wif;
    out["drops"] = drops;
    out["mtu"] = mtu;
    out["speed"] = speed;
    out["ip"] = local_ip;
    out["mask"] = "/" + std::to_string(prefix_len);
    out["gw"] = gw.empty() ? "192.168.1.1" : gw;
    out["ssid"] = ssid;
    out["bssid"] = bssid;
    out["dbm"] = dbm;
    out["freq"] = freq;
    out["chan"] = chan;
    out["vpn"] = vpn_nm;
    out["metered"] = metered;
    out["sshCount"] = count_established_ssh_proc();

    std::cout << out.dump() << '\n';
    return 0;
}

static int parse_ping_ms(const std::string& out) {
    size_t tp = out.find("time=");
    if (tp == std::string::npos) return -1;
    char* endp = nullptr;
    double ms = std::strtod(out.c_str() + tp + 5, &endp);
    if (endp == out.c_str() + tp + 5 || !std::isfinite(ms)) return -1;
    return static_cast<int>(ms);
}

static int cmd_net_ping(const std::string& gw, bool check_gw) {
    int ext_ms = -1;
    int gw_ms = 1;
    if (which_exists("ping")) {
        auto er = run_cmd({"ping", "-c", "1", "-W", "1", "1.1.1.1"}, 1500);
        if (er.exit_code == 0) ext_ms = parse_ping_ms(er.out);
        if (check_gw && !gw.empty()) {
            auto gr = run_cmd({"ping", "-c", "1", "-W", "1", gw}, 1200);
            if (gr.exit_code == 0) {
                int parsed = parse_ping_ms(gr.out);
                if (parsed >= 0) gw_ms = std::max(1, parsed);
            }
        }
    }
    std::string conn = "full";
    if (which_exists("nmcli")) {
        auto cr = run_cmd({"nmcli", "-t", "networking", "connectivity"}, 1000);
        if (cr.exit_code == 0 && !trim_sv(cr.out).empty()) conn = trim_sv(cr.out);
    }
    std::cout << json({{"ext", ext_ms}, {"gw", gw_ms}, {"conn", conn}}).dump() << '\n';
    return 0;
}

static bool is_process_running_proc(std::string_view target_comm) {
    DIR* d = opendir("/proc");
    if (!d) return false;
    struct dirent* ent = nullptr;
    while ((ent = readdir(d)) != nullptr) {
        if (!std::isdigit(static_cast<unsigned char>(ent->d_name[0]))) continue;
        std::string comm = read_sysfs_trim(std::string("/proc/") + ent->d_name + "/comm");
        if (comm == target_comm) {
            closedir(d);
            return true;
        }
    }
    closedir(d);
    return false;
}

static int cmd_net_slow(bool do_geo) {
    std::string wan_ip, cc, isp;
    if (do_geo) {
        auto resp = http_request("http://ip-api.com/json/?fields=query,countryCode,isp", "GET", "", "DevX-Island/1.0", 2500);
        if (resp.ok) {
            auto j = json::parse(resp.body, nullptr, false);
            if (j.is_object()) {
                std::string q = j.value("query", "");
                size_t d1 = q.find('.');
                size_t d2 = (d1 != std::string::npos) ? q.find('.', d1 + 1) : std::string::npos;
                if (d2 != std::string::npos) wan_ip = q.substr(0, d2) + ".*.*";
                cc = j.value("countryCode", "UZ");
                std::string raw_isp = j.value("isp", "ISP");
                size_t sp = raw_isp.find(' ');
                isp = (sp == std::string::npos) ? raw_isp : raw_isp.substr(0, sp);
            }
        }
    }

    std::string rx_t = "0.0G", tx_t = "0M";
    if (which_exists("vnstat")) {
        auto vr = run_cmd({"vnstat", "--oneline", "b"}, 1500);
        if (vr.exit_code == 0) {
            std::vector<std::string_view> parts;
            size_t pos = 0;
            while (pos <= vr.out.size()) {
                size_t sc = vr.out.find(';', pos);
                parts.push_back(sc == std::string::npos
                    ? std::string_view(vr.out).substr(pos)
                    : std::string_view(vr.out).substr(pos, sc - pos));
                if (sc == std::string::npos) break;
                pos = sc + 1;
            }
            if (parts.size() > 5) {
                uint64_t rxb = 0, txb = 0;
                std::from_chars(parts[3].data(), parts[3].data() + parts[3].size(), rxb);
                std::from_chars(parts[4].data(), parts[4].data() + parts[4].size(), txb);
                char b1[32], b2[32];
                std::snprintf(b1, sizeof(b1), "%.2fG", static_cast<double>(rxb) / (1024.0 * 1024.0 * 1024.0));
                std::snprintf(b2, sizeof(b2), "%.0fM", static_cast<double>(txb) / (1024.0 * 1024.0));
                rx_t = b1;
                tx_t = b2;
            }
        }
    }

    bool fw = false, mdns = false;
    if (which_exists("systemctl")) {
        fw = (run_cmd({"systemctl", "is-active", "--quiet", "ufw"}, 800).exit_code == 0) ||
             (run_cmd({"systemctl", "is-active", "--quiet", "nftables"}, 800).exit_code == 0);
        mdns = (run_cmd({"systemctl", "is-active", "--quiet", "avahi-daemon"}, 800).exit_code == 0);
    }
    bool sync = is_process_running_proc("syncthing");

    std::cout << json({
        {"geo", do_geo}, {"wan", wan_ip}, {"cc", cc}, {"isp", isp},
        {"rxT", rx_t}, {"txT", tx_t}, {"fw", fw}, {"mdns", mdns}, {"sync", sync}
    }).dump() << '\n';
    return 0;
}

static std::vector<std::string> split_nmcli_escaped(std::string_view line) {
    std::vector<std::string> parts;
    std::string cur;
    for (size_t i = 0; i < line.size(); ++i) {
        if (line[i] == '\\' && i + 1 < line.size() && line[i + 1] == ':') {
            cur.push_back(':');
            ++i;
        } else if (line[i] == ':') {
            parts.push_back(std::move(cur));
            cur.clear();
        } else {
            cur.push_back(line[i]);
        }
    }
    parts.push_back(std::move(cur));
    return parts;
}

static int cmd_net_wifi_scan() {
    json nets = json::array();
    if (which_exists("nmcli")) {
        auto r = run_cmd({"nmcli", "-t", "-f", "IN-USE,SSID,SIGNAL,SECURITY", "dev", "wifi", "list"}, 4000);
        if (r.exit_code == 0) {
            size_t pos = 0;
            while (pos < r.out.size() && nets.size() < 5) {
                size_t nl = r.out.find('\n', pos);
                std::string_view ln = (nl == std::string::npos)
                    ? std::string_view(r.out).substr(pos)
                    : std::string_view(r.out).substr(pos, nl - pos);
                if (!ln.empty()) {
                    auto p = split_nmcli_escaped(ln);
                    if (p.size() >= 2 && !p[1].empty()) {
                        nets.push_back(json{
                            {"active", p[0] == "*"},
                            {"ssid", p[1]},
                            {"sig", (p.size() > 2 && !p[2].empty()) ? p[2] : "50"},
                            {"sec", p.size() > 3 ? p[3] : ""}
                        });
                    }
                }
                if (nl == std::string::npos) break;
                pos = nl + 1;
            }
        }
    }
    std::cout << json({{"ok", true}, {"networks", std::move(nets)}}).dump() << '\n';
    return 0;
}

static std::string escape_wifi_qr(std::string_view s) {
    std::string out;
    out.reserve(s.size());
    for (char c : s) {
        if (c == '\\' || c == ';' || c == ',' || c == ':' || c == '"') out.push_back('\\');
        out.push_back(c);
    }
    return out;
}

static int cmd_net_qr() {
    std::string ssid, psk;
    SecretGuard psk_guard{psk};
    if (which_exists("nmcli")) {
        auto r = run_cmd({"nmcli", "-s", "-g", "TYPE,NAME,802-11-wireless-security.psk", "con", "show", "--active"}, 2500);
        if (r.exit_code == 0) {
            size_t pos = 0;
            while (pos < r.out.size()) {
                size_t nl = r.out.find('\n', pos);
                std::string_view ln = (nl == std::string::npos)
                    ? std::string_view(r.out).substr(pos)
                    : std::string_view(r.out).substr(pos, nl - pos);
                size_t c1 = ln.find(':');
                size_t c2 = (c1 != std::string_view::npos) ? ln.find(':', c1 + 1) : std::string_view::npos;
                if (c2 != std::string_view::npos) {
                    auto tp = ln.substr(0, c1);
                    auto nm = ln.substr(c1 + 1, c2 - c1 - 1);
                    auto pw = ln.substr(c2 + 1);
                    if (tp.find("wireless") != std::string_view::npos && !pw.empty()) {
                        ssid = std::string(nm);
                        psk = std::string(pw);
                        break;
                    }
                }
                if (nl == std::string::npos) break;
                pos = nl + 1;
            }
        }
    }

    if (psk.empty()) {
        std::cout << json({{"txt", ""}, {"mat", json::array()}, {"noPsk", true}}).dump() << '\n';
        return 0;
    }

    std::string payload = "WIFI:T:WPA;S:" + escape_wifi_qr(ssid) + ";P:" + escape_wifi_qr(psk) + ";;";
    SecretGuard payload_guard{payload};
    json mat = json::array();
    if (which_exists("qrencode")) {
        auto qr = run_cmd_ex({"qrencode", "-t", "ASCII", "-m", "1", "-o", "-"}, 3000, "", payload);
        if (qr.exit_code == 0) {
            size_t pos = 0;
            while (pos < qr.out.size()) {
                size_t nl = qr.out.find('\n', pos);
                std::string_view ln = (nl == std::string::npos)
                    ? std::string_view(qr.out).substr(pos)
                    : std::string_view(qr.out).substr(pos, nl - pos);
                pos = (nl == std::string::npos) ? qr.out.size() : nl + 1;
                if (!ln.empty() && ln.back() == '\r') ln.remove_suffix(1);
                if (ln.empty()) continue;
                size_t step = (ln.size() % 2 == 0) ? 2 : 1;
                json row = json::array();
                for (size_t i = 0; i < ln.size(); i += step) row.push_back(ln[i] == '#');
                mat.push_back(std::move(row));
            }
        }
    }
    std::cout << json({{"txt", ""}, {"mat", std::move(mat)}, {"noPsk", false}}).dump() << '\n';
    return 0;
}

static int cmd_net_action(int argc, char** argv) {
    if (argc < 3) return 2;
    std::string_view act(argv[2]);

    if (act == "open-tui") {
        if (which_exists("bandwhich")) launch_terminal_cmd({"bandwhich"});
        else launch_terminal_cmd({"nmtui"});
        return 0;
    }
    if (act == "metered" && argc >= 4) {
        auto r = run_cmd({"nmcli", "-t", "-f", "NAME,DEVICE", "con", "show", "--active"}, 1500);
        size_t col = r.out.find(':');
        if (col != std::string::npos) {
            std::string con = r.out.substr(0, col);
            run_cmd({"nmcli", "con", "mod", con, "connection.metered", argv[3]}, 2500);
        }
        return 0;
    }
    if (act == "hotspot-on" && argc >= 6) {
        std::string wif = argv[3];
        if (wif.empty()) wif = find_wifi_iface();
        if (!wif.empty()) run_cmd({"nmcli", "dev", "wifi", "hotspot", "ifname", wif, "ssid", argv[5], "password", argv[4]}, 6000);
        return 0;
    }
    if (act == "hotspot-off") {
        run_cmd({"nmcli", "con", "down", "Hotspot"}, 3000);
        return 0;
    }
    if (act == "hotspot-regen" && argc >= 6) {
        run_cmd({"nmcli", "con", "down", "Hotspot"}, 3000);
        usleep(400000);
        std::string wif = argv[3];
        if (wif.empty()) wif = find_wifi_iface();
        if (!wif.empty()) run_cmd({"nmcli", "dev", "wifi", "hotspot", "ifname", wif, "ssid", argv[5], "password", argv[4]}, 6000);
        return 0;
    }
    if (act == "reconnect-wifi") {
        auto r = run_cmd({"nmcli", "-t", "-f", "NAME,TYPE", "con", "show", "--active"}, 1500);
        size_t pos = 0;
        while (pos < r.out.size()) {
            size_t nl = r.out.find('\n', pos);
            std::string_view ln = (nl == std::string::npos) ? std::string_view(r.out).substr(pos) : std::string_view(r.out).substr(pos, nl - pos);
            size_t col = ln.rfind(':');
            if (col != std::string_view::npos && ln.substr(col + 1).find("wireless") != std::string_view::npos) {
                std::string con(ln.substr(0, col));
                run_cmd({"nmcli", "con", "down", con}, 4000);
                usleep(800000);
                run_cmd({"nmcli", "con", "up", con}, 10000);
                break;
            }
            if (nl == std::string::npos) break;
            pos = nl + 1;
        }
        return 0;
    }
    if (act == "toggle-vpn") {
        if (which_exists("warp-cli")) {
            auto ws = run_cmd({"warp-cli", "status"}, 1200);
            if (ws.exit_code == 0 && ws.out.find("Connected") != std::string::npos) {
                run_cmd({"warp-cli", "disconnect"}, 4000);
                return 0;
            }
        }
        auto find_vpn = [](const std::string& out) -> std::string {
            size_t pos = 0;
            while (pos < out.size()) {
                size_t nl = out.find('\n', pos);
                std::string_view ln = (nl == std::string::npos) ? std::string_view(out).substr(pos) : std::string_view(out).substr(pos, nl - pos);
                size_t col = ln.rfind(':');
                if (col != std::string_view::npos) {
                    auto tp = ln.substr(col + 1);
                    if (tp == "wireguard" || tp == "vpn" || tp == "tun") return std::string(ln.substr(0, col));
                }
                if (nl == std::string::npos) break;
                pos = nl + 1;
            }
            return {};
        };
        auto act_v = run_cmd({"nmcli", "-t", "-f", "NAME,TYPE", "con", "show", "--active"}, 1500);
        std::string v = find_vpn(act_v.out);
        if (!v.empty()) {
            run_cmd({"nmcli", "con", "down", v}, 6000);
            return 0;
        }
        auto all_v = run_cmd({"nmcli", "-t", "-f", "NAME,TYPE", "con", "show"}, 1500);
        v = find_vpn(all_v.out);
        if (!v.empty()) run_cmd({"nmcli", "con", "up", v}, 10000);
        else if (which_exists("warp-cli")) run_cmd({"warp-cli", "connect"}, 4000);
        return 0;
    }
    if (act == "set-dns") {
        auto [iface, _gw] = get_default_route_iface_gw();
        if (!iface.empty() && which_exists("resolvectl")) {
            if (argc >= 4 && std::string_view(argv[3]) != "auto") {
                std::vector<std::string> cmd = {"resolvectl", "dns", iface};
                for (int i = 3; i < argc; ++i) cmd.emplace_back(argv[i]);
                run_cmd(cmd, 2500);
            } else {
                run_cmd({"resolvectl", "revert", iface}, 2500);
            }
            run_cmd({"resolvectl", "flush-caches"}, 1500);
        }
        return 0;
    }
    if (act == "auto-heal") {
        if (which_exists("resolvectl")) run_cmd({"resolvectl", "flush-caches"}, 1500);
        if (which_exists("ip")) run_cmd({"ip", "neigh", "flush", "all"}, 1500);
        auto [iface, _gw] = get_default_route_iface_gw();
        if (!iface.empty() && which_exists("nmcli")) run_cmd({"nmcli", "dev", "reapply", iface}, 3000);
        return 0;
    }
    if (act == "proxy-on") {
        fs::path p = fs::path(get_home()) / ".cache" / "devx_proxy.env";
        write_file_atomic(p,
            "export http_proxy=http://127.0.0.1:2080\n"
            "export https_proxy=http://127.0.0.1:2080\n"
            "export all_proxy=socks5://127.0.0.1:1080\n");
        return 0;
    }
    if (act == "proxy-off") {
        std::error_code ec;
        fs::remove(fs::path(get_home()) / ".cache" / "devx_proxy.env", ec);
        return 0;
    }
    if (act == "spoof-mac") {
        std::string wif = (argc >= 4 && argv[3][0]) ? argv[3] : find_wifi_iface();
        if (wif.empty()) return 1;
        run_cmd({"nmcli", "radio", "wifi", "off"}, 2500);
        usleep(500000);
        if (which_exists("macchanger")) {
            run_cmd({"macchanger", "-r", wif}, 2500);
        } else {
            unsigned char b[5] = {};
            int fd = open("/dev/urandom", O_RDONLY | O_CLOEXEC);
            if (fd >= 0) {
                if (read(fd, b, sizeof(b)) < 0) {}
                close(fd);
            }
            char mac[32];
            std::snprintf(mac, sizeof(mac), "02:%02x:%02x:%02x:%02x:%02x", b[0], b[1], b[2], b[3], b[4]);
            run_cmd({"ip", "link", "set", wif, "address", mac}, 2000);
        }
        run_cmd({"nmcli", "radio", "wifi", "on"}, 2500);
        return 0;
    }
    if (act == "killswitch" && argc >= 4) {
        bool on = (std::string_view(argv[3]) == "on");
        if (!which_exists("pkexec") || !which_exists("ufw")) return 0;
        if (!on) {
            run_cmd({"pkexec", "ufw", "default", "allow", "outgoing"}, 15000);
            return 0;
        }
        std::string vpn_if;
        std::error_code ec;
        for (const auto& e : fs::directory_iterator("/sys/class/net", ec)) {
            std::string n = e.path().filename().string();
            if (n.rfind("wg", 0) == 0 || n.rfind("tun", 0) == 0 || n.rfind("tap", 0) == 0 ||
                n.rfind("warp", 0) == 0 || n.rfind("tailscale", 0) == 0 || n.rfind("proton", 0) == 0) {
                vpn_if = n;
                break;
            }
        }
        std::string sc = "ufw default deny outgoing && ufw allow out to 192.168.0.0/16";
        if (!vpn_if.empty()) sc += " && ufw allow out on " + vpn_if;
        run_cmd({"pkexec", "sh", "-c", sc}, 15000);
        return 0;
    }
    if (act == "syncthing" && argc >= 4) {
        bool on = (std::string_view(argv[3]) == "on");
        if (on) {
            if (run_cmd({"systemctl", "--user", "start", "syncthing"}, 2500).exit_code != 0) {
                spawn_detached({"syncthing", "--no-browser"});
            }
        } else {
            if (run_cmd({"systemctl", "--user", "stop", "syncthing"}, 2500).exit_code != 0) {
                run_cmd({"pkill", "-x", "syncthing"}, 1500);
            }
        }
        return 0;
    }
    if (act == "adb-wifi") {
        std::string iface = (argc >= 4 && argv[3][0]) ? argv[3] : get_default_route_iface_gw().first;
        std::string gw = (argc >= 5 && argv[4][0]) ? argv[4] : get_default_route_iface_gw().second;
        if (iface.empty() || !which_exists("adb")) return 0;
        auto nr = run_cmd({"ip", "neigh", "show", "dev", iface}, 1500);
        size_t pos = 0;
        while (pos < nr.out.size()) {
            size_t nl = nr.out.find('\n', pos);
            std::string_view ln = (nl == std::string::npos) ? std::string_view(nr.out).substr(pos) : std::string_view(nr.out).substr(pos, nl - pos);
            if (ln.find("REACHABLE") != std::string_view::npos || ln.find("STALE") != std::string_view::npos) {
                size_t sp = ln.find(' ');
                std::string ip = (sp == std::string_view::npos) ? std::string(ln) : std::string(ln.substr(0, sp));
                if (!ip.empty() && ip != gw) {
                    run_cmd({"adb", "connect", ip + ":5555"}, 3000);
                    break;
                }
            }
            if (nl == std::string::npos) break;
            pos = nl + 1;
        }
        return 0;
    }
    if (act == "send-clip-phone") {
        if (!which_exists("wl-paste") || !which_exists("kdeconnect-cli")) return 0;
        auto clip = run_cmd({"wl-paste"}, 1500);
        std::string txt = trim_sv(clip.out);
        if (txt.empty()) return 0;
        auto dev = run_cmd({"kdeconnect-cli", "-a", "--id-only"}, 2000);
        size_t nl = dev.out.find('\n');
        std::string id = trim_sv(nl == std::string::npos ? std::string_view(dev.out) : std::string_view(dev.out).substr(0, nl));
        if (!id.empty()) run_cmd({"kdeconnect-cli", "-d", id, "--share-text", txt}, 3000);
        return 0;
    }
    if (act == "quick-tunnel") {
        if (!which_exists("cloudflared")) return 0;
        run_cmd({"pkill", "-x", "cloudflared"}, 1000);
        std::string log_path = "/tmp/devx_cf_" + std::to_string(getpid()) + ".log";
        spawn_detached({"cloudflared", "tunnel", "--url", "http://localhost:3000"}, "", log_path);
        for (int i = 0; i < 15; ++i) {
            usleep(250000);
            std::string log = read_file_capped(log_path, 65536);
            size_t p = log.find("https://");
            while (p != std::string::npos) {
                size_t e = log.find(".trycloudflare.com", p);
                if (e != std::string::npos && e - p < 80) {
                    std::string u = log.substr(p, (e + 18) - p);
                    pipe_to_wl_copy(u);
                    std::error_code ec;
                    fs::remove(log_path, ec);
                    return 0;
                }
                p = log.find("https://", p + 8);
            }
        }
        std::error_code ec;
        fs::remove(log_path, ec);
        return 0;
    }
    if (act == "export-diag") {
        std::string out = "=== IP ===\n";
        out += run_cmd({"ip", "-brief", "a"}, 1500).out;
        out += "\n=== ROUTE ===\n";
        out += run_cmd({"ip", "r"}, 1500).out;
        if (which_exists("resolvectl")) {
            out += "\n=== DNS ===\n";
            std::string dns = run_cmd({"resolvectl", "status"}, 1500).out;
            int lines = 0;
            for (size_t i = 0; i < dns.size(); ++i) {
                if (dns[i] == '\n' && ++lines >= 20) { dns.resize(i); break; }
            }
            out += dns;
        }
        out += "\n=== PING ===\n";
        out += run_cmd({"ping", "-c", "2", "-W", "1", "1.1.1.1"}, 3000).out;
        pipe_to_wl_copy(out);
        return 0;
    }
    return 2;
}

// =============================================================================
// PART 2 COMMANDS: SYSTEM FILTER
// =============================================================================

static int cmd_sys_sensors() {
    json out{
        {"bst", ""}, {"bpw", ""}, {"bcu", ""}, {"bvo", ""},
        {"ben", ""}, {"bef", ""}, {"bcn", ""}, {"bcf", ""},
        {"cns", ""}, {"gpu", ""}, {"nvm", ""}, {"fan", ""},
        {"fanPwmWritable", false}
    };
    std::error_code ec;

    // 1. Battery paths
    for (const auto& e : fs::directory_iterator("/sys/class/power_supply", ec)) {
        std::string n = e.path().filename().string();
        if (n.rfind("BAT", 0) != 0 && n.rfind("CMB", 0) != 0 && n != "macsmc-battery") continue;
        fs::path st = e.path() / "status";
        if (access(st.c_str(), R_OK) != 0) continue;
        out["bst"] = st.string();
        auto chk = [&](const char* key, const char* file) {
            fs::path p = e.path() / file;
            if (access(p.c_str(), R_OK) == 0) out[key] = p.string();
        };
        chk("bpw", "power_now");
        chk("bcu", "current_now");
        chk("bvo", "voltage_now");
        chk("ben", "energy_now");
        chk("bef", "energy_full");
        chk("bcn", "charge_now");
        chk("bcf", "charge_full");
        break;
    }

    // 2. Conservation / charge limit paths
    auto find_first_readable = [&](const std::string& base, const std::string& file) -> std::string {
        if (!fs::is_directory(base, ec)) return {};
        for (const auto& e : fs::directory_iterator(base, ec)) {
            fs::path p = e.path() / file;
            if (access(p.c_str(), R_OK) == 0) return p.string();
        }
        return {};
    };
    std::string cns = find_first_readable("/sys/bus/platform/drivers/ideapad_acpi", "conservation_mode");
    if (cns.empty()) cns = find_first_readable("/sys/bus/wmi/drivers/acer-wmi-battery", "health_mode");
    if (cns.empty()) cns = find_first_readable("/sys/class/power_supply", "charge_control_end_threshold");
    if (cns.empty()) cns = find_first_readable("/sys/class/power_supply", "charge_stop_threshold");
    out["cns"] = cns;

    // 3. hwmon GPU / NVMe / Fan
    bool got_gpu = false, got_nvm = false, got_fan = false;
    bool pwm_w = false;
    for (const auto& e : fs::directory_iterator("/sys/class/hwmon", ec)) {
        std::string hn = read_sysfs_trim(e.path() / "name");
        fs::path t1 = e.path() / "temp1_input";
        if (access(t1.c_str(), R_OK) == 0) {
            if (!got_gpu && (hn == "amdgpu" || hn == "radeon" || hn == "i915" || hn == "xe" || hn == "nouveau")) {
                out["gpu"] = t1.string();
                got_gpu = true;
            } else if (!got_nvm && (hn == "nvme" || hn == "drivetemp")) {
                out["nvm"] = t1.string();
                got_nvm = true;
            }
        }
        if (!got_fan) {
            fs::path f1 = e.path() / "fan1_input";
            if (access(f1.c_str(), R_OK) == 0) {
                out["fan"] = f1.string();
                got_fan = true;
            }
        }
        fs::path pwm = e.path() / "pwm1_enable";
        if (access(pwm.c_str(), W_OK) == 0) pwm_w = true;
    }
    if (!pwm_w && (which_exists("asusctl") || which_exists("nbfc") || which_exists("ectool") || access("/proc/acpi/ibm/fan", W_OK) == 0)) {
        pwm_w = true;
    }
    out["fanPwmWritable"] = pwm_w;

    std::cout << out.dump() << '\n';
    return 0;
}

static std::string fmt_free_space(const char* mount_point) {
    struct statvfs st {};
    if (statvfs(mount_point, &st) != 0) return "--";
    double avail = static_cast<double>(st.f_bavail) * static_cast<double>(st.f_frsize);
    char buf[32];
    if (avail >= 1099511627776.0) std::snprintf(buf, sizeof(buf), "%.1fT", avail / 1099511627776.0);
    else if (avail >= 1073741824.0) std::snprintf(buf, sizeof(buf), "%.0fG", avail / 1073741824.0);
    else std::snprintf(buf, sizeof(buf), "%.0fM", avail / 1048576.0);
    return buf;
}

static int cmd_sys_slow(bool full) {
    // 1. USB block devices
    std::string usbs;
    if (which_exists("lsblk")) {
        auto lr = run_cmd({"lsblk", "-rn", "-o", "NAME,TRAN,SIZE"}, 1200);
        if (lr.exit_code == 0) {
            size_t pos = 0;
            while (pos < lr.out.size()) {
                size_t nl = lr.out.find('\n', pos);
                std::string_view ln = (nl == std::string::npos) ? std::string_view(lr.out).substr(pos) : std::string_view(lr.out).substr(pos, nl - pos);
                char name[64] = {}, tran[32] = {}, sz[32] = {};
                if (std::sscanf(std::string(ln).c_str(), "%63s %31s %31s", name, tran, sz) == 3 && std::strcmp(tran, "usb") == 0) {
                    usbs += name; usbs.push_back(':'); usbs += sz; usbs.push_back(',');
                }
                if (nl == std::string::npos) break;
                pos = nl + 1;
            }
        }
    }

    // 2. Kernel version + reboot check (native uname)
    std::string kver = "linux";
    bool reboot_needed = false;
    struct utsname un {};
    if (uname(&un) == 0) {
        kver = un.release;
        std::error_code ec;
        reboot_needed = !fs::is_directory("/lib/modules/" + kver, ec);
    }

    // 3. Native /proc scan: zombies + optional top-3 RAM processes
    int zombies = 0;
    struct ProcRam { std::string name; uint64_t rss_pages; };
    std::vector<ProcRam> procs;
    uint64_t mem_total_kb = 1;
    if (full) {
        std::ifstream mfs("/proc/meminfo");
        std::string ml;
        while (std::getline(mfs, ml)) {
            if (ml.rfind("MemTotal:", 0) == 0) {
                std::sscanf(ml.c_str() + 9, "%lu", &mem_total_kb);
                break;
            }
        }
    }
    long page_kb = std::max(1L, sysconf(_SC_PAGESIZE) / 1024L);

    if (DIR* pdir = opendir("/proc")) {
        struct dirent* ent = nullptr;
        while ((ent = readdir(pdir)) != nullptr) {
            if (!std::isdigit(static_cast<unsigned char>(ent->d_name[0]))) continue;
            std::string pbase = std::string("/proc/") + ent->d_name;
            std::string stat_s = read_file_capped(pbase + "/stat", 512);
            size_t rp = stat_s.rfind(')');
            if (rp != std::string::npos && rp + 2 < stat_s.size() && stat_s[rp + 2] == 'Z') {
                ++zombies;
            }
            if (full) {
                std::string statm = read_file_capped(pbase + "/statm", 128);
                uint64_t vsize = 0, rss = 0;
                if (std::sscanf(statm.c_str(), "%lu %lu", &vsize, &rss) == 2 && rss > 0) {
                    std::string comm = read_sysfs_trim(pbase + "/comm");
                    if (!comm.empty()) procs.push_back({std::move(comm), rss});
                }
            }
        }
        closedir(pdir);
    }

    json top_ram = json::array();
    if (full && !procs.empty()) {
        size_t k = std::min<size_t>(3, procs.size());
        std::partial_sort(procs.begin(), procs.begin() + k, procs.end(),
                          [](const ProcRam& a, const ProcRam& b) { return a.rss_pages > b.rss_pages; });
        for (size_t i = 0; i < k; ++i) {
            double pct = (static_cast<double>(procs[i].rss_pages * page_kb) * 100.0) / static_cast<double>(std::max<uint64_t>(1, mem_total_kb));
            char mbuf[24];
            std::snprintf(mbuf, sizeof(mbuf), "%.1f%%", pct);
            top_ram.push_back(json{{"name", procs[i].name}, {"mem", mbuf}});
        }
    }

    // 4. Failed systemd units & power profile
    json failed = json::array();
    if (which_exists("systemctl")) {
        auto fr = run_cmd({"systemctl", "--failed", "--no-legend", "--plain"}, 1200);
        if (fr.exit_code == 0) {
            size_t pos = 0;
            while (pos < fr.out.size() && failed.size() < 3) {
                size_t nl = fr.out.find('\n', pos);
                std::string_view ln = (nl == std::string::npos) ? std::string_view(fr.out).substr(pos) : std::string_view(fr.out).substr(pos, nl - pos);
                std::string t = trim_sv(ln);
                if (!t.empty()) {
                    size_t sp = t.find(' ');
                    failed.push_back(sp == std::string::npos ? t : t.substr(0, sp));
                }
                if (nl == std::string::npos) break;
                pos = nl + 1;
            }
        }
    }

    std::string prof = "balanced";
    if (which_exists("powerprofilesctl")) {
        auto pr = run_cmd({"powerprofilesctl", "get"}, 1000);
        if (pr.exit_code == 0 && !trim_sv(pr.out).empty()) prof = trim_sv(pr.out);
    }

    // 5. Battery health & cycles
    int health = -1, cycles = -1;
    std::error_code ec;
    for (const auto& e : fs::directory_iterator("/sys/class/power_supply", ec)) {
        std::string n = e.path().filename().string();
        if (n.rfind("BAT", 0) != 0) continue;
        std::string ef_s = read_sysfs_trim(e.path() / "energy_full");
        if (ef_s.empty()) ef_s = read_sysfs_trim(e.path() / "charge_full");
        std::string ed_s = read_sysfs_trim(e.path() / "energy_full_design");
        if (ed_s.empty()) ed_s = read_sysfs_trim(e.path() / "charge_full_design");
        int64_t ef = 0, ed = 0;
        std::from_chars(ef_s.data(), ef_s.data() + ef_s.size(), ef);
        std::from_chars(ed_s.data(), ed_s.data() + ed_s.size(), ed);
        if (ef > 0 && ed > 0) health = static_cast<int>((ef * 100) / ed);
        std::string cyc_s = read_sysfs_trim(e.path() / "cycle_count");
        int cyc = -1;
        if (std::from_chars(cyc_s.data(), cyc_s.data() + cyc_s.size(), cyc).ec == std::errc{}) cycles = cyc;
        break;
    }

    std::cout << json({
        {"usbs", usbs},
        {"kernel", kver},
        {"reboot", reboot_needed},
        {"zombies", zombies},
        {"failed", std::move(failed)},
        {"profile", prof},
        {"health", health},
        {"cycles", cycles},
        {"topRam", std::move(top_ram)},
        {"rootFree", full ? fmt_free_space("/") : "--"},
        {"homeFree", full ? fmt_free_space("/home") : "--"}
    }).dump() << '\n';
    return 0;
}

static int cmd_sys_pkg_updates() {
    int count = 0;
    CmdResult r;
    if (which_exists("checkupdates")) r = run_cmd({"checkupdates"}, 15000);
    else if (which_exists("pacman")) r = run_cmd({"pacman", "-Qu"}, 8000);
    if (r.exit_code == 0) {
        size_t pos = 0;
        while (pos < r.out.size()) {
            size_t nl = r.out.find('\n', pos);
            std::string_view ln = (nl == std::string::npos) ? std::string_view(r.out).substr(pos) : std::string_view(r.out).substr(pos, nl - pos);
            if (!trim_sv(ln).empty()) ++count;
            if (nl == std::string::npos) break;
            pos = nl + 1;
        }
    }
    std::cout << json({{"count", count}}).dump() << '\n';
    return 0;
}

static int cmd_sys_action(std::string_view act, const std::string& arg) {
    if (act == "launch-tool") {
        if (arg == "HTOP") launch_terminal_cmd({"htop"});
        else if (arg == "NVTOP") launch_terminal_cmd({"nvtop"});
        else launch_terminal_cmd({"journalctl", "-f"});
        return 0;
    }
    if (act == "trim-ram") {
        sync();
        if (which_exists("pkexec")) {
            run_cmd_ex({"pkexec", "tee", "/proc/sys/vm/drop_caches"}, 15000, "", "3\n");
        }
        return 0;
    }
    if (act == "copy-specs") {
        std::string txt;
        if (which_exists("fastfetch")) txt = run_cmd({"fastfetch", "--logo", "none"}, 4000).out;
        else txt = run_cmd({"uname", "-a"}, 1500).out;
        if (!txt.empty()) pipe_to_wl_copy(txt);
        return 0;
    }
    if (act == "restart-unit" && !arg.empty()) {
        if (run_cmd({"systemctl", "restart", arg}, 4000).exit_code != 0) {
            run_cmd({"systemctl", "--user", "restart", arg}, 4000);
        }
        return 0;
    }
    if (act == "mount-usb" && !arg.empty()) {
        auto r = run_cmd({"udisksctl", "mount", "-b", arg}, 6000);
        if (r.exit_code == 0) {
            size_t at = r.out.find(" at ");
            if (at != std::string::npos) {
                std::string mp = trim_sv(r.out.substr(at + 4));
                if (!mp.empty() && mp.back() == '.') mp.pop_back();
                if (!mp.empty()) spawn_detached({"xdg-open", mp});
            }
        }
        return 0;
    }
    return 2;
}

} // namespace

int main(int argc, char** argv) {
    std::ios::sync_with_stdio(false);
    std::cin.tie(nullptr);
    std::signal(SIGPIPE, SIG_IGN);

    if (argc < 2) {
        std::cout << json({{"ok", false}, {"error", "missing command"}}).dump() << '\n';
        return 2;
    }

    std::string_view cmd(argv[1]);
    // Part 1 commands
    if (cmd == "--torrent-toggle") {
        if (argc < 3) return 2;
        return cmd_torrent_toggle(argv[2]);
    }
    if (cmd == "--media-fade-pause") {
        return cmd_media_fade_pause(argc >= 3 ? argv[2] : "");
    }
    if (cmd == "--mpris-follow") {
        return cmd_mpris_follow();
    }
    if (cmd == "--media-snapshot") {
        return cmd_media_snapshot(argc >= 3 ? argv[2] : "");
    }
    if (cmd == "--media-lyrics") {
        if (argc < 7) return 2;
        return cmd_media_lyrics(argv[2], argv[3], argv[4], argv[5], argv[6]);
    }

    // Part 2 commands: Devx
    if (cmd == "--devx-local") {
        if (argc < 4) return 2;
        std::vector<std::string> repos;
        for (int i = 4; i < argc; ++i) repos.emplace_back(argv[i]);
        return cmd_devx_local(argv[2], std::string_view(argv[3]) == "1", repos);
    }
    if (cmd == "--devx-ci") {
        return cmd_devx_ci(argc >= 3 ? argv[2] : "");
    }
    if (cmd == "--devx-sync") {
        if (argc < 4) return 2;
        return cmd_devx_sync(argv[2], argv[3]);
    }
    if (cmd == "--devx-ota-check") {
        return cmd_devx_ota_check();
    }
    if (cmd == "--devx-ota-apply") {
        if (argc < 3) return 2;
        return cmd_devx_ota_apply(argv[2]);
    }
    if (cmd == "--devx-action") {
        if (argc < 3) return 2;
        return cmd_devx_action(argv[2], argc >= 4 ? argv[3] : "");
    }
    if (cmd == "--mpvpaper-pause") {
        std::string_view mode = (argc >= 3) ? std::string_view(argv[2]) : std::string_view("auto");
        return cmd_mpvpaper_pause(mode);
    }

    // Part 2 commands: Network
    if (cmd == "--net-fast") {
        return cmd_net_fast(argc >= 3 && std::string_view(argv[2]) == "1");
    }
    if (cmd == "--net-ping") {
        return cmd_net_ping(argc >= 3 ? argv[2] : "", argc >= 4 && std::string_view(argv[3]) == "1");
    }
    if (cmd == "--net-slow") {
        return cmd_net_slow(argc >= 3 && std::string_view(argv[2]) == "1");
    }
    if (cmd == "--net-wifi-scan") {
        return cmd_net_wifi_scan();
    }
    if (cmd == "--net-qr") {
        return cmd_net_qr();
    }
    if (cmd == "--net-action") {
        return cmd_net_action(argc, argv);
    }

    // Part 2 commands: System
    if (cmd == "--sys-sensors") {
        return cmd_sys_sensors();
    }
    if (cmd == "--sys-slow") {
        return cmd_sys_slow(argc >= 3 && std::string_view(argv[2]) == "1");
    }
    if (cmd == "--sys-pkg-updates") {
        return cmd_sys_pkg_updates();
    }
    if (cmd == "--sys-action") {
        if (argc < 3) return 2;
        return cmd_sys_action(argv[2], argc >= 4 ? argv[3] : "");
    }

    if (cmd == "--help" || cmd == "-h") {
        std::cout << "Usage: island_helper [--torrent-toggle|--media-fade-pause|--mpris-follow|--media-snapshot|--media-lyrics|"
                     "--devx-local|--devx-ci|--devx-sync|--devx-ota-check|--devx-ota-apply|--devx-action|--mpvpaper-pause|"
                     "--net-fast|--net-ping|--net-slow|--net-wifi-scan|--net-qr|--net-action|"
                     "--sys-sensors|--sys-slow|--sys-pkg-updates|--sys-action]\n";
        return 0;
    }

    std::cout << json({{"ok", false}, {"error", "unknown command"}}).dump() << '\n';
    return 2;
}
