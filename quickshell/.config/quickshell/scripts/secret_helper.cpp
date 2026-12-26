#include <array>
#include <cctype>
#include <cerrno>
#include <chrono>
#include <csignal>
#include <cstring>
#include <fcntl.h>
#include <iostream>
#include <nlohmann/json.hpp>
#include <poll.h>
#include <string>
#include <string_view>
#include <sys/wait.h>
#include <unistd.h>
#include <vector>

using json = nlohmann::json;

namespace {

void secure_zero(std::string& s) {
    if (!s.empty()) {
        ::explicit_bzero(s.data(), s.size());
        s.clear();
    }
}

struct SecretGuard {
    std::string& ref;
    ~SecretGuard() { secure_zero(ref); }
};

std::string_view trim_eol(std::string_view sv) {
    while (!sv.empty() && (sv.back() == '\n' || sv.back() == '\r')) sv.remove_suffix(1);
    return sv;
}

bool which_exists(std::string_view exe) {
    if (exe.empty()) return false;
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

bool is_valid_token(std::string_view s) {
    if (s.empty() || s.size() > 128) return false;
    for (unsigned char c : s) {
        if (c < 0x20 || c == 0x7f) return false;
    }
    return true;
}

struct CmdRes {
    int exit_code = -1;
    bool timed_out = false;
    std::string out;
    std::string err;
};

CmdRes run_secret_tool(const std::vector<std::string>& args, int timeout_ms, std::string_view stdin_secret = {}) {
    CmdRes res;
    int in_p[2] = {-1, -1};
    int out_p[2] = {-1, -1};
    int err_p[2] = {-1, -1};

    if (!stdin_secret.empty() && ::pipe2(in_p, O_CLOEXEC) != 0) return res;
    if (::pipe2(out_p, O_CLOEXEC) != 0) {
        if (in_p[0] >= 0) { ::close(in_p[0]); ::close(in_p[1]); }
        return res;
    }
    if (::pipe2(err_p, O_CLOEXEC) != 0) {
        if (in_p[0] >= 0) { ::close(in_p[0]); ::close(in_p[1]); }
        ::close(out_p[0]); ::close(out_p[1]);
        return res;
    }

    pid_t pid = ::fork();
    if (pid < 0) {
        if (in_p[0] >= 0) { ::close(in_p[0]); ::close(in_p[1]); }
        ::close(out_p[0]); ::close(out_p[1]);
        ::close(err_p[0]); ::close(err_p[1]);
        return res;
    }

    if (pid == 0) {
        ::setpgid(0, 0);
        if (in_p[0] >= 0) {
            ::dup2(in_p[0], STDIN_FILENO);
            ::close(in_p[0]); ::close(in_p[1]);
        } else {
            int dn = ::open("/dev/null", O_RDONLY);
            if (dn >= 0) {
                ::dup2(dn, STDIN_FILENO);
                if (dn > 2) ::close(dn);
            }
        }
        ::dup2(out_p[1], STDOUT_FILENO);
        ::dup2(err_p[1], STDERR_FILENO);
        ::close(out_p[0]); ::close(out_p[1]);
        ::close(err_p[0]); ::close(err_p[1]);

        std::vector<char*> cargs;
        cargs.reserve(args.size() + 1);
        for (const auto& s : args) cargs.push_back(const_cast<char*>(s.c_str()));
        cargs.push_back(nullptr);
        ::execvp(cargs[0], cargs.data());
        _exit(127);
    }

    ::setpgid(pid, pid);
    ::close(out_p[1]);
    ::close(err_p[1]);
    if (in_p[0] >= 0) {
        ::close(in_p[0]);
        const char* p = stdin_secret.data();
        size_t left = stdin_secret.size();
        while (left > 0) {
            ssize_t w = ::write(in_p[1], p, left);
            if (w > 0) { p += w; left -= static_cast<size_t>(w); }
            else if (w < 0 && errno == EINTR) continue;
            else break;
        }
        ::close(in_p[1]);
    }

    auto set_nb = [](int fd) {
        int fl = ::fcntl(fd, F_GETFL, 0);
        if (fl >= 0) ::fcntl(fd, F_SETFL, fl | O_NONBLOCK);
    };
    set_nb(out_p[0]);
    set_nb(err_p[0]);

    auto deadline = std::chrono::steady_clock::now() + std::chrono::milliseconds(timeout_ms);
    std::array<char, 4096> buf {};
    bool out_open = true, err_open = true;

    while (out_open || err_open) {
        auto now = std::chrono::steady_clock::now();
        int rem = static_cast<int>(std::chrono::duration_cast<std::chrono::milliseconds>(deadline - now).count());
        if (rem <= 0) {
            res.timed_out = true;
            break;
        }
        struct pollfd fds[2];
        fds[0] = { out_open ? out_p[0] : -1, POLLIN, 0 };
        fds[1] = { err_open ? err_p[0] : -1, POLLIN, 0 };
        int pr = ::poll(fds, 2, rem);
        if (pr < 0) {
            if (errno == EINTR) continue;
            break;
        }
        if (pr == 0) {
            res.timed_out = true;
            break;
        }
        auto drain = [&](int fd, bool& open_flag, std::string& dst, size_t cap) {
            for (;;) {
                ssize_t n = ::read(fd, buf.data(), buf.size());
                if (n > 0) {
                    if (dst.size() < cap) dst.append(buf.data(), static_cast<size_t>(n));
                } else if (n == 0) {
                    open_flag = false;
                    break;
                } else {
                    if (errno == EAGAIN || errno == EWOULDBLOCK) break;
                    if (errno == EINTR) continue;
                    open_flag = false;
                    break;
                }
            }
        };
        if (out_open && (fds[0].revents & POLLIN)) drain(out_p[0], out_open, res.out, 65536);
        else if (out_open && (fds[0].revents & (POLLHUP | POLLERR | POLLNVAL))) out_open = false;

        if (err_open && (fds[1].revents & POLLIN)) drain(err_p[0], err_open, res.err, 8192);
        else if (err_open && (fds[1].revents & (POLLHUP | POLLERR | POLLNVAL))) err_open = false;
    }

    ::close(out_p[0]);
    ::close(err_p[0]);

    int status = 0;
    if (res.timed_out) {
        ::kill(-pid, SIGKILL);
        ::waitpid(pid, &status, 0);
        res.exit_code = -1;
        return res;
    }
    while (::waitpid(pid, &status, 0) < 0 && errno == EINTR) {}
    res.exit_code = WIFEXITED(status) ? WEXITSTATUS(status) : 1;
    return res;
}

std::string read_stdin_secret() {
    std::string s;
    s.reserve(256);
    std::array<char, 1024> buf {};
    for (;;) {
        ssize_t n = ::read(STDIN_FILENO, buf.data(), buf.size());
        if (n > 0) {
            s.append(buf.data(), static_cast<size_t>(n));
            if (s.size() > 65536) break;
        } else if (n == 0) {
            break;
        } else if (errno == EINTR) {
            continue;
        } else {
            break;
        }
    }
    ::explicit_bzero(buf.data(), buf.size());
    while (!s.empty() && (s.back() == '\n' || s.back() == '\r')) s.pop_back();
    return s;
}

int cmd_get(const std::string& service, const std::string& key) {
    if (!is_valid_token(service) || !is_valid_token(key)) {
        std::cout << json({{"ok", false}, {"err", "invalid_args"}}).dump() << '\n';
        return 2;
    }
    if (!which_exists("secret-tool")) {
        std::cout << json({{"ok", false}, {"err", "unlock_keepassxc"}}).dump() << '\n';
        return 1;
    }
    CmdRes r = run_secret_tool({"secret-tool", "lookup", "service", service, "key", key}, 3500);
    SecretGuard out_guard{r.out};
    if (r.exit_code == 0 && !r.timed_out) {
        std::string_view val = trim_eol(r.out);
        if (!val.empty()) {
            std::cout << val << '\n';
            return 0;
        }
    }
    std::cout << json({{"ok", false}, {"err", "unlock_keepassxc"}}).dump() << '\n';
    return 1;
}

int cmd_set_stdin(const std::string& service, const std::string& key) {
    if (!is_valid_token(service) || !is_valid_token(key)) {
        std::cout << json({{"ok", false}, {"err", "invalid_args"}}).dump() << '\n';
        return 2;
    }
    if (!which_exists("secret-tool")) {
        std::cout << json({{"ok", false}, {"err", "unlock_keepassxc"}}).dump() << '\n';
        return 1;
    }
    std::string secret = read_stdin_secret();
    SecretGuard guard{secret};
    if (secret.empty()) {
        std::cout << json({{"ok", false}, {"err", "empty_secret"}}).dump() << '\n';
        return 2;
    }
    std::string label = "DevX-Desk: " + key;
    CmdRes r = run_secret_tool(
        {"secret-tool", "store", "--label=" + label, "service", service, "key", key},
        5000,
        secret
    );
    if (r.exit_code == 0 && !r.timed_out) {
        std::cout << json({{"ok", true}}).dump() << '\n';
        return 0;
    }
    std::cout << json({{"ok", false}, {"err", "unlock_keepassxc"}}).dump() << '\n';
    return 1;
}

int cmd_delete(const std::string& service, const std::string& key) {
    if (!is_valid_token(service) || !is_valid_token(key)) {
        std::cout << json({{"ok", false}, {"err", "invalid_args"}}).dump() << '\n';
        return 2;
    }
    if (!which_exists("secret-tool")) {
        std::cout << json({{"ok", false}, {"err", "unlock_keepassxc"}}).dump() << '\n';
        return 1;
    }
    CmdRes r = run_secret_tool({"secret-tool", "clear", "service", service, "key", key}, 4000);
    if (r.exit_code == 0 && !r.timed_out) {
        std::cout << json({{"ok", true}}).dump() << '\n';
        return 0;
    }
    std::cout << json({{"ok", false}, {"err", "unlock_keepassxc"}}).dump() << '\n';
    return 1;
}

}  // namespace

int main(int argc, char** argv) {
    std::ios::sync_with_stdio(false);
    std::cin.tie(nullptr);
    std::signal(SIGPIPE, SIG_IGN);

    if (argc < 2) {
        std::cout << json({{"ok", false}, {"err", "usage: secret_helper --get|--set-stdin|--delete <service> <key>"}}).dump() << '\n';
        return 2;
    }

    std::string_view cmd(argv[1]);
    if (cmd == "--get" && argc >= 4) return cmd_get(argv[2], argv[3]);
    if (cmd == "--set-stdin" && argc >= 4) return cmd_set_stdin(argv[2], argv[3]);
    if (cmd == "--delete" && argc >= 4) return cmd_delete(argv[2], argv[3]);

    std::cout << json({{"ok", false}, {"err", "unknown_command"}}).dump() << '\n';
    return 2;
}
