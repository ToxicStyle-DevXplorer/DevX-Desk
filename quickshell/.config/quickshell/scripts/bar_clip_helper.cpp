// DevX Bar native C++20 clipboard & quick-action helper (zero external libs)
// Compile: g++ -O3 -march=native -flto -std=c++20 -Wall -Wextra -s bar_clip_helper.cpp -o bar_clip_helper

#include <csignal>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <ctime>
#include <fcntl.h>
#include <poll.h>
#include <sys/types.h>
#include <sys/wait.h>
#include <unistd.h>

#include <algorithm>
#include <cctype>
#include <chrono>
#include <filesystem>
#include <fstream>
#include <iostream>
#include <string>
#include <string_view>
#include <vector>

namespace fs = std::filesystem;
using SteadyClock = std::chrono::steady_clock;

namespace {

inline std::string_view trim_sv(std::string_view sv) {
    while (!sv.empty() && (sv.front() == ' ' || sv.front() == '\t' || sv.front() == '\n' || sv.front() == '\r'))
        sv.remove_prefix(1);
    while (!sv.empty() && (sv.back() == ' ' || sv.back() == '\t' || sv.back() == '\n' || sv.back() == '\r'))
        sv.remove_suffix(1);
    return sv;
}

inline bool istarts_with(std::string_view s, std::string_view prefix) {
    if (s.size() < prefix.size()) return false;
    for (size_t i = 0; i < prefix.size(); ++i) {
        if (std::tolower(static_cast<unsigned char>(s[i])) !=
            std::tolower(static_cast<unsigned char>(prefix[i])))
            return false;
    }
    return true;
}

inline bool which_exists(std::string_view cmd) {
    if (cmd.empty()) return false;
    if (cmd.find('/') != std::string_view::npos) {
        std::string p(cmd);
        return ::access(p.c_str(), X_OK) == 0;
    }
    const char* path_env = std::getenv("PATH");
    if (!path_env) return false;
    std::string_view paths(path_env);
    std::string cand;
    cand.reserve(256);
    while (!paths.empty()) {
        size_t pos = paths.find(':');
        std::string_view dir = (pos == std::string_view::npos) ? paths : paths.substr(0, pos);
        cand.clear();
        if (dir.empty()) cand.push_back('.');
        else cand.append(dir);
        if (cand.back() != '/') cand.push_back('/');
        cand.append(cmd);
        if (::access(cand.c_str(), X_OK) == 0) return true;
        if (pos == std::string_view::npos) break;
        paths.remove_prefix(pos + 1);
    }
    return false;
}

inline std::string url_encode(std::string_view src) {
    static constexpr char HEX[] = "0123456789ABCDEF";
    std::string res;
    res.reserve(src.size() * 3);
    for (unsigned char c : src) {
        if ((c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z') ||
            (c >= '0' && c <= '9') || c == '-' || c == '_' || c == '.' || c == '~') {
            res.push_back(static_cast<char>(c));
        } else if (c == ' ') {
            res.push_back('+');
        } else {
            res.push_back('%');
            res.push_back(HEX[c >> 4]);
            res.push_back(HEX[c & 0x0F]);
        }
    }
    return res;
}

inline void set_nonblock(int fd) {
    int flags = ::fcntl(fd, F_GETFL, 0);
    if (flags >= 0) ::fcntl(fd, F_SETFL, flags | O_NONBLOCK);
}

struct CmdResult {
    int code = 0;
    std::string out;
};

inline CmdResult run_capture(const std::vector<std::string>& argv, int timeout_ms = 2500, size_t max_bytes = 0, bool set_lc_all_c = true) {
    CmdResult res;
    if (argv.empty()) { res.code = 127; return res; }

    int out_pipe[2] = {-1, -1};
    if (::pipe2(out_pipe, O_CLOEXEC) != 0) { res.code = 127; return res; }

    std::vector<char*> cargv;
    cargv.reserve(argv.size() + 1);
    for (const auto& a : argv) cargv.push_back(const_cast<char*>(a.c_str()));
    cargv.push_back(nullptr);

    pid_t pid = ::fork();
    if (pid < 0) {
        ::close(out_pipe[0]); ::close(out_pipe[1]);
        res.code = 127;
        return res;
    }
    if (pid == 0) {
        ::setpgid(0, 0);
        if (set_lc_all_c) ::setenv("LC_ALL", "C", 1);
        int devnull = ::open("/dev/null", O_RDWR);
        if (devnull >= 0) {
            ::dup2(devnull, STDIN_FILENO);
            ::dup2(devnull, STDERR_FILENO);
            ::close(devnull);
        }
        ::dup2(out_pipe[1], STDOUT_FILENO);
        ::close(out_pipe[0]);
        ::close(out_pipe[1]);
        ::execvp(cargv[0], cargv.data());
        _exit(127);
    }

    ::setpgid(pid, pid);
    ::close(out_pipe[1]);
    set_nonblock(out_pipe[0]);

    res.out.reserve(max_bytes > 0 ? max_bytes : 4096);
    bool timed_out = false;
    bool hit_limit = false;
    const auto deadline = SteadyClock::now() + std::chrono::milliseconds(timeout_ms);
    char buf[4096];

    while (out_pipe[0] >= 0) {
        auto now = SteadyClock::now();
        int rem_ms = static_cast<int>(std::chrono::duration_cast<std::chrono::milliseconds>(deadline - now).count());
        if (rem_ms <= 0) { timed_out = true; break; }

        struct pollfd pfd{out_pipe[0], POLLIN, 0};
        int pr = ::poll(&pfd, 1, rem_ms);
        if (pr < 0) {
            if (errno == EINTR) continue;
            break;
        }
        if (pr == 0) { timed_out = true; break; }

        if (pfd.revents & (POLLIN | POLLHUP | POLLERR)) {
            while (true) {
                size_t to_read = sizeof(buf);
                if (max_bytes > 0 && res.out.size() < max_bytes) {
                    to_read = std::min(to_read, max_bytes - res.out.size());
                }
                ssize_t n = ::read(out_pipe[0], buf, to_read);
                if (n > 0) {
                    res.out.append(buf, static_cast<size_t>(n));
                    if (max_bytes > 0 && res.out.size() >= max_bytes) {
                        hit_limit = true;
                        ::close(out_pipe[0]);
                        out_pipe[0] = -1;
                        ::kill(-pid, SIGTERM);
                        break;
                    }
                } else if (n == 0) {
                    ::close(out_pipe[0]);
                    out_pipe[0] = -1;
                    break;
                } else {
                    if (errno == EAGAIN || errno == EWOULDBLOCK) break;
                    ::close(out_pipe[0]);
                    out_pipe[0] = -1;
                    break;
                }
            }
        }
    }

    if (out_pipe[0] >= 0) ::close(out_pipe[0]);

    if (timed_out) {
        ::kill(-pid, SIGKILL);
        int st = 0;
        ::waitpid(pid, &st, 0);
        res.code = 124;
        return res;
    }

    int st = 0;
    while (::waitpid(pid, &st, 0) < 0 && errno == EINTR) {}
    if (hit_limit) res.code = 0;
    else if (WIFEXITED(st)) res.code = WEXITSTATUS(st);
    else res.code = 1;
    return res;
}

// Double-fork detached execvp (zero zombies, zero shell)
inline void spawn_detached(const std::vector<std::string>& argv) {
    if (argv.empty()) return;
    pid_t pid = ::fork();
    if (pid < 0) return;
    if (pid == 0) {
        ::setsid();
        pid_t pid2 = ::fork();
        if (pid2 == 0) {
            int devnull = ::open("/dev/null", O_RDWR);
            if (devnull >= 0) {
                ::dup2(devnull, STDIN_FILENO);
                ::dup2(devnull, STDOUT_FILENO);
                ::dup2(devnull, STDERR_FILENO);
                ::close(devnull);
            }
            std::vector<char*> cargv;
            cargv.reserve(argv.size() + 1);
            for (const auto& a : argv) cargv.push_back(const_cast<char*>(a.c_str()));
            cargv.push_back(nullptr);
            ::execvp(cargv[0], cargv.data());
            _exit(127);
        }
        _exit(0);
    }
    int st = 0;
    ::waitpid(pid, &st, 0);
}

inline int pipe_to_wl_copy(std::string_view data, const char* mime_type = nullptr) {
    int p[2] = {-1, -1};
    if (::pipe2(p, O_CLOEXEC) != 0) return 1;

    pid_t pid = ::fork();
    if (pid < 0) {
        ::close(p[0]); ::close(p[1]);
        return 1;
    }
    if (pid == 0) {
        ::setsid();
        ::dup2(p[0], STDIN_FILENO);
        int devnull = ::open("/dev/null", O_WRONLY);
        if (devnull >= 0) {
            ::dup2(devnull, STDOUT_FILENO);
            ::dup2(devnull, STDERR_FILENO);
            ::close(devnull);
        }
        ::close(p[0]);
        ::close(p[1]);
        if (mime_type) {
            const char* args[] = {"wl-copy", "--type", mime_type, nullptr};
            ::execvp("wl-copy", const_cast<char* const*>(args));
        } else {
            const char* args[] = {"wl-copy", nullptr};
            ::execvp("wl-copy", const_cast<char* const*>(args));
        }
        _exit(127);
    }

    ::close(p[0]);
    size_t off = 0;
    while (off < data.size()) {
        ssize_t w = ::write(p[1], data.data() + off, data.size() - off);
        if (w <= 0) {
            if (w < 0 && errno == EINTR) continue;
            break;
        }
        off += static_cast<size_t>(w);
    }
    ::close(p[1]);
    return 0;
}

inline int cmd_probe() {
    auto types_res = run_capture({"wl-paste", "--list-types"}, 2000, 8192, true);
    std::string_view types = trim_sv(types_res.out);
    if (types.empty()) {
        std::cout << "empty\n";
        return 0;
    }

    // Check line-by-line for image/ prefix without grep
    size_t pos = 0;
    while (pos < types.size()) {
        size_t nl = types.find('\n', pos);
        std::string_view line = (nl == std::string_view::npos) ? types.substr(pos) : types.substr(pos, nl - pos);
        if (istarts_with(trim_sv(line), "image/")) {
            std::cout << "image\n";
            return 0;
        }
        if (nl == std::string_view::npos) break;
        pos = nl + 1;
    }

    // Read at most 256 bytes from wl-paste and stop immediately
    auto txt_res = run_capture({"wl-paste", "--no-newline"}, 2000, 256, true);
    std::string cleaned;
    cleaned.reserve(txt_res.out.size());
    for (char c : txt_res.out) {
        if (c != '\r') cleaned.push_back(c);
    }
    std::string_view sv = trim_sv(cleaned);
    if (sv.empty()) {
        std::cout << "empty\n";
        return 0;
    }
    if (sv.starts_with("http://") || sv.starts_with("https://") ||
        sv.starts_with("ftp://") || sv.starts_with("/") || sv.starts_with("~/")) {
        std::cout << "link\n";
    } else {
        std::cout << "text\n";
    }
    return 0;
}

inline int cmd_copy(int argc, char** argv) {
    std::string data;
    if (argc >= 3) {
        data = argv[2];
    } else {
        data.assign((std::istreambuf_iterator<char>(std::cin)), std::istreambuf_iterator<char>());
    }
    if (data.empty()) return 0;
    return pipe_to_wl_copy(data);
}

inline int cmd_smart_open() {
    auto r = run_capture({"wl-paste", "--no-newline"}, 2500, 65536, false);
    std::string_view sv = trim_sv(r.out);
    if (sv.empty()) return 0;

    if (sv.starts_with("http://") || sv.starts_with("https://")) {
        spawn_detached({"xdg-open", std::string(sv)});
        return 0;
    }

    std::string expanded;
    if (sv.starts_with("~/")) {
        const char* home = std::getenv("HOME");
        expanded = (home ? std::string(home) : std::string("/")) + std::string(sv.substr(1));
    } else {
        expanded = std::string(sv);
    }
    std::error_code ec;
    if (fs::exists(expanded, ec) && !ec) {
        spawn_detached({"xdg-open", expanded});
        return 0;
    }

    std::string url = "https://www.google.com/search?q=" + url_encode(sv);
    spawn_detached({"xdg-open", url});
    return 0;
}

inline int cmd_search_primary() {
    auto r = run_capture({"wl-paste", "--primary", "--no-newline"}, 2000, 16384, false);
    std::string_view sv = trim_sv(r.out);
    if (sv.empty()) {
        r = run_capture({"wl-paste", "--no-newline"}, 2000, 16384, false);
        sv = trim_sv(r.out);
    }
    if (sv.empty()) return 0;

    std::string url = "https://www.google.com/search?q=" + url_encode(sv);
    spawn_detached({"xdg-open", url});
    return 0;
}

inline int cmd_shot() {
    auto g = run_capture({"slurp"}, 20000, 256, true);
    std::string geom(trim_sv(g.out));
    if (g.code != 0 || geom.empty()) return 1;

    // Pipe grim -g <geom> - directly into wl-copy --type image/png
    int p[2] = {-1, -1};
    if (::pipe2(p, O_CLOEXEC) != 0) return 1;

    pid_t grim_pid = ::fork();
    if (grim_pid < 0) { ::close(p[0]); ::close(p[1]); return 1; }
    if (grim_pid == 0) {
        ::setpgid(0, 0);
        int devnull = ::open("/dev/null", O_RDWR);
        if (devnull >= 0) { ::dup2(devnull, STDIN_FILENO); ::dup2(devnull, STDERR_FILENO); ::close(devnull); }
        ::dup2(p[1], STDOUT_FILENO);
        ::close(p[0]); ::close(p[1]);
        const char* args[] = {"grim", "-g", geom.c_str(), "-", nullptr};
        ::execvp("grim", const_cast<char* const*>(args));
        _exit(127);
    }

    pid_t copy_pid = ::fork();
    if (copy_pid < 0) {
        ::close(p[0]); ::close(p[1]);
        ::kill(-grim_pid, SIGKILL);
        int st = 0; ::waitpid(grim_pid, &st, 0);
        return 1;
    }
    if (copy_pid == 0) {
        ::setsid();
        ::dup2(p[0], STDIN_FILENO);
        int devnull = ::open("/dev/null", O_WRONLY);
        if (devnull >= 0) { ::dup2(devnull, STDOUT_FILENO); ::dup2(devnull, STDERR_FILENO); ::close(devnull); }
        ::close(p[0]); ::close(p[1]);
        const char* args[] = {"wl-copy", "--type", "image/png", nullptr};
        ::execvp("wl-copy", const_cast<char* const*>(args));
        _exit(127);
    }

    ::close(p[0]);
    ::close(p[1]);

    int st = 0;
    while (::waitpid(grim_pid, &st, 0) < 0 && errno == EINTR) {}
    return (WIFEXITED(st) && WEXITSTATUS(st) == 0) ? 0 : 1;
}

inline int cmd_inbox() {
    auto r = run_capture({"wl-paste", "--no-newline"}, 2500, 131072, false);
    if (trim_sv(r.out).empty()) return 1;

    const char* home = std::getenv("HOME");
    fs::path notes_dir = fs::path(home ? home : "/") / "Notes";
    std::error_code ec;
    fs::create_directories(notes_dir, ec);
    if (ec) return 1;

    std::time_t now = std::time(nullptr);
    std::tm tm_buf{};
    ::localtime_r(&now, &tm_buf);
    char ts[32];
    std::strftime(ts, sizeof(ts), "%Y-%m-%d %H:%M:%S", &tm_buf);

    std::ofstream ofs(notes_dir / "quick-clips.md", std::ios::out | std::ios::app);
    if (!ofs) return 1;
    ofs << "\n- **[" << ts << "]** " << r.out << '\n';
    return ofs.good() ? 0 : 1;
}

inline int cmd_wipe() {
    run_capture({"wl-copy", "--clear"}, 2000, 64, true);
    run_capture({"wl-copy", "--primary", "--clear"}, 2000, 64, true);
    if (which_exists("cliphist")) {
        run_capture({"cliphist", "wipe"}, 2000, 64, true);
    }
    return 0;
}

inline int cmd_watch_probe(const char* self_path) {
    cmd_probe();
    std::cout.flush();
    const char* args[] = {"wl-paste", "--watch", self_path, "probe", nullptr};
    ::execvp("wl-paste", const_cast<char* const*>(args));
    return 127;
}

} // namespace

int main(int argc, char** argv) {
    std::signal(SIGPIPE, SIG_IGN);
    std::ios::sync_with_stdio(false);
    std::cin.tie(nullptr);

    std::string_view cmd = (argc > 1) ? std::string_view(argv[1]) : std::string_view("probe");

    if (cmd == "probe") return cmd_probe();
    if (cmd == "copy") return cmd_copy(argc, argv);
    if (cmd == "smart-open") return cmd_smart_open();
    if (cmd == "search-primary") return cmd_search_primary();
    if (cmd == "shot") return cmd_shot();
    if (cmd == "inbox") return cmd_inbox();
    if (cmd == "wipe") return cmd_wipe();
    if (cmd == "watch-probe") return cmd_watch_probe(argv[0]);

    return 1;
}
