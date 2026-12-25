#include <algorithm>
#include <array>
#include <cctype>
#include <cerrno>
#include <chrono>
#include <csignal>
#include <cstdlib>
#include <cstring>
#include <fcntl.h>
#include <filesystem>
#include <future>
#include <iostream>
#include <poll.h>
#include <string>
#include <string_view>
#include <sys/socket.h>
#include <sys/un.h>
#include <sys/wait.h>
#include <unistd.h>
#include <vector>

namespace fs = std::filesystem;

namespace {

constexpr size_t kIoBufSize = 16384;

std::string_view trim_sv(std::string_view sv) {
    while (!sv.empty() && std::isspace(static_cast<unsigned char>(sv.front()))) sv.remove_prefix(1);
    while (!sv.empty() && std::isspace(static_cast<unsigned char>(sv.back()))) sv.remove_suffix(1);
    return sv;
}

bool which_exists(std::string_view exe) {
    if (exe.empty()) return false;
    if (exe.find('/') != std::string_view::npos) {
        return ::access(std::string(exe).c_str(), X_OK) == 0;
    }
    const char* path_env = std::getenv("PATH");
    if (!path_env) return false;
    std::string_view paths(path_env);
    while (!paths.empty()) {
        size_t pos = paths.find(':');
        std::string_view dir = (pos == std::string_view::npos) ? paths : paths.substr(0, pos);
        if (!dir.empty()) {
            std::string full;
            full.reserve(dir.size() + 1 + exe.size());
            full.append(dir);
            if (full.back() != '/') full.push_back('/');
            full.append(exe);
            if (::access(full.c_str(), X_OK) == 0) return true;
        }
        if (pos == std::string_view::npos) break;
        paths.remove_prefix(pos + 1);
    }
    return false;
}

std::string find_hypr_socket() {
    const char* sig = std::getenv("HYPRLAND_INSTANCE_SIGNATURE");
    if (!sig || !*sig) return {};
    const char* xdg = std::getenv("XDG_RUNTIME_DIR");
    if (xdg && *xdg) {
        std::string p = std::string(xdg) + "/hypr/" + sig + "/.socket.sock";
        if (::access(p.c_str(), R_OK | W_OK) == 0) return p;
    }
    std::string fb = std::string("/tmp/hypr/") + sig + "/.socket.sock";
    if (::access(fb.c_str(), R_OK | W_OK) == 0) return fb;
    return {};
}

bool hypr_socket_request(const std::string& sock_path, std::string_view cmd, std::string& out, int timeout_ms = 3000) {
    out.clear();
    if (sock_path.empty()) return false;

    struct sockaddr_un addr {};
    if (sock_path.size() >= sizeof(addr.sun_path)) return false;

    int fd = ::socket(AF_UNIX, SOCK_STREAM | SOCK_CLOEXEC | SOCK_NONBLOCK, 0);
    if (fd < 0) return false;

    addr.sun_family = AF_UNIX;
    std::memcpy(addr.sun_path, sock_path.data(), sock_path.size() + 1);

    int cr = ::connect(fd, reinterpret_cast<struct sockaddr*>(&addr), sizeof(addr));
    if (cr < 0 && errno != EINPROGRESS) {
        ::close(fd);
        return false;
    }

    auto deadline = std::chrono::steady_clock::now() + std::chrono::milliseconds(timeout_ms);

    if (cr < 0) {
        struct pollfd pfd {fd, POLLOUT, 0};
        int rem = static_cast<int>(std::chrono::duration_cast<std::chrono::milliseconds>(
            deadline - std::chrono::steady_clock::now()).count());
        if (rem < 1 || ::poll(&pfd, 1, rem) <= 0) {
            ::close(fd);
            return false;
        }
        int so_err = 0;
        socklen_t len = sizeof(so_err);
        if (::getsockopt(fd, SOL_SOCKET, SO_ERROR, &so_err, &len) != 0 || so_err != 0) {
            ::close(fd);
            return false;
        }
    }

    // Write request
    size_t off = 0;
    while (off < cmd.size()) {
        ssize_t w = ::write(fd, cmd.data() + off, cmd.size() - off);
        if (w > 0) {
            off += static_cast<size_t>(w);
        } else if (w < 0 && errno == EINTR) {
            continue;
        } else if (w < 0 && (errno == EAGAIN || errno == EWOULDBLOCK)) {
            int rem = static_cast<int>(std::chrono::duration_cast<std::chrono::milliseconds>(
                deadline - std::chrono::steady_clock::now()).count());
            if (rem < 1) { ::close(fd); return false; }
            struct pollfd pfd {fd, POLLOUT, 0};
            if (::poll(&pfd, 1, rem) <= 0) { ::close(fd); return false; }
        } else {
            ::close(fd);
            return false;
        }
    }
    ::shutdown(fd, SHUT_WR);

    // Read response until EOF
    out.reserve(65536);
    std::array<char, kIoBufSize> buf {};
    while (true) {
        int rem = static_cast<int>(std::chrono::duration_cast<std::chrono::milliseconds>(
            deadline - std::chrono::steady_clock::now()).count());
        if (rem < 1) { ::close(fd); return false; }

        struct pollfd pfd {fd, POLLIN, 0};
        int pr = ::poll(&pfd, 1, rem);
        if (pr < 0) {
            if (errno == EINTR) continue;
            ::close(fd);
            return false;
        }
        if (pr == 0) { ::close(fd); return false; }

        bool eof = false;
        while (true) {
            ssize_t n = ::read(fd, buf.data(), buf.size());
            if (n > 0) {
                out.append(buf.data(), static_cast<size_t>(n));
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
        if (eof) break;
    }

    ::close(fd);
    return true;
}

int run_cmd_capture(const std::vector<std::string>& args, int timeout_ms, std::string* out_ptr = nullptr) {
    if (args.empty()) return -1;
    int pipefd[2] = {-1, -1};
    if (out_ptr && ::pipe2(pipefd, O_CLOEXEC) != 0) return -1;

    pid_t pid = ::fork();
    if (pid < 0) {
        if (out_ptr) { ::close(pipefd[0]); ::close(pipefd[1]); }
        return -1;
    }

    if (pid == 0) {
        ::setpgid(0, 0);
        int devnull = ::open("/dev/null", O_RDWR);
        if (devnull >= 0) {
            ::dup2(devnull, STDIN_FILENO);
            ::dup2(devnull, STDERR_FILENO);
            if (!out_ptr) ::dup2(devnull, STDOUT_FILENO);
            if (devnull > 2) ::close(devnull);
        }
        if (out_ptr) {
            ::dup2(pipefd[1], STDOUT_FILENO);
            ::close(pipefd[0]);
            ::close(pipefd[1]);
        }
        std::vector<char*> argv;
        argv.reserve(args.size() + 1);
        for (const auto& s : args) argv.push_back(const_cast<char*>(s.c_str()));
        argv.push_back(nullptr);
        ::execvp(argv[0], argv.data());
        ::_exit(127);
    }

    auto deadline = std::chrono::steady_clock::now() + std::chrono::milliseconds(timeout_ms);
    bool timed_out = false;

    if (out_ptr) {
        ::close(pipefd[1]);
        int fl = ::fcntl(pipefd[0], F_GETFL, 0);
        if (fl >= 0) ::fcntl(pipefd[0], F_SETFL, fl | O_NONBLOCK);
        std::array<char, kIoBufSize> buf {};
        out_ptr->clear();
        out_ptr->reserve(16384);
        bool eof = false;
        while (!eof) {
            int rem = static_cast<int>(std::chrono::duration_cast<std::chrono::milliseconds>(
                deadline - std::chrono::steady_clock::now()).count());
            if (rem < 1) { timed_out = true; ::kill(-pid, SIGKILL); break; }
            struct pollfd pfd {pipefd[0], POLLIN, 0};
            int pr = ::poll(&pfd, 1, rem);
            if (pr < 0) { if (errno == EINTR) continue; break; }
            if (pr == 0) { timed_out = true; ::kill(-pid, SIGKILL); break; }
            while (true) {
                ssize_t n = ::read(pipefd[0], buf.data(), buf.size());
                if (n > 0) out_ptr->append(buf.data(), static_cast<size_t>(n));
                else if (n == 0) { eof = true; break; }
                else if (errno == EAGAIN || errno == EWOULDBLOCK) break;
                else if (errno == EINTR) continue;
                else { eof = true; break; }
            }
        }
        ::close(pipefd[0]);
    } else {
        while (true) {
            int status = 0;
            pid_t w = ::waitpid(pid, &status, WNOHANG);
            if (w == pid) {
                return WIFEXITED(status) ? WEXITSTATUS(status) : 1;
            }
            if (std::chrono::steady_clock::now() >= deadline) {
                ::kill(-pid, SIGKILL);
                while (::waitpid(pid, &status, 0) < 0 && errno == EINTR) {}
                return 124;
            }
            ::poll(nullptr, 0, 15);
        }
    }

    int status = 0;
    while (::waitpid(pid, &status, 0) < 0 && errno == EINTR) {}
    if (timed_out) return 124;
    return WIFEXITED(status) ? WEXITSTATUS(status) : 1;
}

std::string hypr_query_one(const std::string& sock, std::string_view sock_cmd,
                           const std::vector<std::string>& fallback_cmd, std::string_view fallback_json) {
    std::string out;
    if (!hypr_socket_request(sock, sock_cmd, out, 3000)) {
        run_cmd_capture(fallback_cmd, 3000, &out);
    }
    std::string_view sv = trim_sv(out);
    if (sv.empty() || (sv.front() != '[' && sv.front() != '{')) {
        return std::string(fallback_json);
    }
    return std::string(sv);
}

int cmd_query() {
    std::string sock = find_hypr_socket();
    auto f_clients = std::async(std::launch::async, [&] {
        return hypr_query_one(sock, "j/clients", {"hyprctl", "-j", "clients"}, "[]");
    });
    auto f_monitors = std::async(std::launch::async, [&] {
        return hypr_query_one(sock, "j/monitors", {"hyprctl", "-j", "monitors"}, "[]");
    });
    auto f_active = std::async(std::launch::async, [&] {
        return hypr_query_one(sock, "j/activeworkspace", {"hyprctl", "-j", "activeworkspace"}, "{}");
    });

    std::string c = f_clients.get();
    std::string m = f_monitors.get();
    std::string a = f_active.get();

    std::cout << "{\"clients\":" << c << ",\"monitors\":" << m << ",\"active\":" << a << "}\n";
    return 0;
}

int cmd_batch(const std::string& batch_str) {
    std::string sock = find_hypr_socket();
    std::string out;
    if (hypr_socket_request(sock, "[[BATCH]]" + batch_str, out, 3000)) {
        return 0;
    }
    return run_cmd_capture({"hyprctl", "--batch", batch_str}, 3000) == 0 ? 0 : 1;
}

int cmd_launch_ws(const std::string& ws_id, const std::vector<std::string>& bins) {
    std::string chosen;
    for (const auto& b : bins) {
        if (which_exists(b)) {
            chosen = b;
            break;
        }
    }
    if (chosen.empty()) return 1;

    std::string sock = find_hypr_socket();
    std::string cmd = "dispatch exec [workspace " + ws_id + " silent] " + chosen;
    std::string out;
    if (hypr_socket_request(sock, cmd, out, 3000)) return 0;
    return run_cmd_capture({"hyprctl", "dispatch", "exec", "[workspace " + ws_id + " silent] " + chosen}, 3000) == 0 ? 0 : 1;
}

std::string sanitize_thumb_name(std::string_view video_path) {
    std::string base = fs::path(video_path).filename().string();
    std::string out;
    out.reserve(base.size() + 4);
    for (unsigned char c : base) {
        if (std::isalnum(c) || c == '.' || c == '_' || c == '-') out.push_back(static_cast<char>(c));
        else out.push_back('_');
    }
    out.append(".jpg");
    return out;
}

int cmd_thumbs(const std::string& cache_dir_raw, const std::vector<std::string>& videos) {
    fs::path cache_dir(cache_dir_raw);
    std::error_code ec;
    fs::create_directories(cache_dir, ec);
    if (!which_exists("ffmpeg")) return 0;

    std::vector<std::pair<std::string, std::string>> jobs;
    jobs.reserve(videos.size());
    for (const auto& v : videos) {
        fs::path out_p = cache_dir / sanitize_thumb_name(v);
        std::error_code ec2;
        if (fs::is_regular_file(out_p, ec2) && fs::file_size(out_p, ec2) > 0) continue;
        jobs.emplace_back(v, out_p.string());
    }

    std::vector<std::future<int>> futs;
    futs.reserve(jobs.size());
    for (const auto& [v, out_p] : jobs) {
        futs.push_back(std::async(std::launch::async, [v, out_p] {
            return run_cmd_capture(
                {"ffmpeg", "-loglevel", "error", "-y", "-ss", "00:00:00.1", "-i", v, "-frames:v", "1", "-q:v", "4", out_p},
                8000);
        }));
    }
    for (auto& f : futs) f.get();
    return 0;
}

}  // namespace

int main(int argc, char** argv) {
    std::ios::sync_with_stdio(false);
    std::cin.tie(nullptr);
    std::signal(SIGPIPE, SIG_IGN);

    if (argc < 2) return 1;
    std::string_view cmd = argv[1];

    if (cmd == "query") {
        return cmd_query();
    }
    if (cmd == "batch" && argc >= 3) {
        return cmd_batch(argv[2]);
    }
    if (cmd == "launch-ws" && argc >= 4) {
        std::string ws_id = argv[2];
        std::vector<std::string> bins;
        bins.reserve(static_cast<size_t>(argc - 3));
        for (int i = 3; i < argc; ++i) bins.emplace_back(argv[i]);
        return cmd_launch_ws(ws_id, bins);
    }
    if (cmd == "thumbs" && argc >= 3) {
        std::string cache_dir = argv[2];
        std::vector<std::string> videos;
        videos.reserve(static_cast<size_t>(argc - 3));
        for (int i = 3; i < argc; ++i) videos.emplace_back(argv[i]);
        return cmd_thumbs(cache_dir, videos);
    }

    return 1;
}
