// =========================================================================
// [Native C++20] DEVX SHORTCUTS DOCK HELPER
// Commands:
//   clients                  -> JSON array of Hyprland clients via UNIX socket
//   batch <hypr_batch_cmd>   -> Execute Hyprland [[BATCH]] via UNIX socket
//   desktop-index            -> Scan XDG + Flatpak .desktop metadata (mtime cached)
//   save-pinned-stdin <path> -> Atomic symlink-safe write of shortcuts.json from stdin
// =========================================================================

#include <algorithm>
#include <array>
#include <cctype>
#include <cerrno>
#include <csignal>
#include <cstdlib>
#include <cstring>
#include <fcntl.h>
#include <filesystem>
#include <fstream>
#include <iostream>
#include <nlohmann/json.hpp>
#include <poll.h>
#include <sstream>
#include <string>
#include <string_view>
#include <sys/socket.h>
#include <sys/stat.h>
#include <sys/un.h>
#include <sys/wait.h>
#include <unistd.h>
#include <unordered_set>
#include <vector>

namespace fs = std::filesystem;
using json = nlohmann::json;

namespace {

inline std::string env_str(const char* name, const char* fallback = "") {
    const char* v = std::getenv(name);
    return (v && *v) ? std::string(v) : std::string(fallback);
}

inline std::string to_lower_ascii(std::string_view sv) {
    std::string out;
    out.reserve(sv.size());
    for (unsigned char c : sv) {
        out.push_back(static_cast<char>(std::tolower(c)));
    }
    return out;
}

inline std::string_view trim_sv(std::string_view sv) {
    while (!sv.empty() && std::isspace(static_cast<unsigned char>(sv.front()))) sv.remove_prefix(1);
    while (!sv.empty() && std::isspace(static_cast<unsigned char>(sv.back()))) sv.remove_suffix(1);
    return sv;
}

// Strip desktop Exec field codes like " %u", " %U", " %f", " %F", etc. linearly without std::regex
std::string strip_exec_field_codes(std::string_view raw) {
    std::string out;
    out.reserve(raw.size());
    size_t i = 0;
    const size_t n = raw.size();
    while (i < n) {
        if (std::isspace(static_cast<unsigned char>(raw[i]))) {
            size_t j = i;
            while (j < n && std::isspace(static_cast<unsigned char>(raw[j]))) ++j;
            if (j + 1 < n && raw[j] == '%' && std::isalpha(static_cast<unsigned char>(raw[j + 1]))) {
                // Check token boundary after %X
                if (j + 2 == n || std::isspace(static_cast<unsigned char>(raw[j + 2]))) {
                    i = j + 2;
                    continue;
                }
            }
        }
        out.push_back(raw[i]);
        ++i;
    }
    return std::string(trim_sv(out));
}

std::string compact_key(std::string_view sv) {
    std::string out;
    out.reserve(sv.size());
    for (unsigned char c : sv) {
        if (c == '-' || c == '_' || std::isspace(c)) continue;
        out.push_back(static_cast<char>(c));
    }
    return out;
}

// Spawn external command with pipe2(O_CLOEXEC), setpgid(0,0), poll() timeout, kill(-pid, SIGKILL)
bool run_cmd(const std::vector<std::string>& args, std::string& out, int timeout_ms = 2000) {
    int pipefd[2];
    if (pipe2(pipefd, O_CLOEXEC) != 0) return false;

    pid_t pid = fork();
    if (pid < 0) {
        close(pipefd[0]);
        close(pipefd[1]);
        return false;
    }
    if (pid == 0) {
        setpgid(0, 0);
        int devnull = open("/dev/null", O_RDWR);
        if (devnull >= 0) {
            dup2(devnull, STDIN_FILENO);
            dup2(devnull, STDERR_FILENO);
            if (devnull > STDERR_FILENO) close(devnull);
        }
        dup2(pipefd[1], STDOUT_FILENO);
        close(pipefd[0]);
        close(pipefd[1]);

        std::vector<char*> argv;
        argv.reserve(args.size() + 1);
        for (const auto& a : args) argv.push_back(const_cast<char*>(a.c_str()));
        argv.push_back(nullptr);
        execvp(argv[0], argv.data());
        _exit(127);
    }

    close(pipefd[1]);
    int flags = fcntl(pipefd[0], F_GETFL, 0);
    if (flags >= 0) fcntl(pipefd[0], F_SETFL, flags | O_NONBLOCK);

    out.clear();
    out.reserve(16384);
    std::array<char, 16384> buf{};

    int elapsed = 0;
    constexpr int step_ms = 50;
    bool timed_out = false;
    while (true) {
        pollfd pfd{pipefd[0], POLLIN, 0};
        int remaining = std::max(1, timeout_ms - elapsed);
        int wait_now = std::min(step_ms, remaining);
        int r = poll(&pfd, 1, wait_now);
        if (r > 0) {
            if (pfd.revents & (POLLIN | POLLHUP)) {
                while (true) {
                    ssize_t n = read(pipefd[0], buf.data(), buf.size());
                    if (n > 0) {
                        out.append(buf.data(), static_cast<size_t>(n));
                    } else if (n == 0) {
                        goto done_read;
                    } else {
                        if (errno == EAGAIN || errno == EWOULDBLOCK) break;
                        if (errno == EINTR) continue;
                        goto done_read;
                    }
                }
                if (pfd.revents & POLLHUP) goto done_read;
            }
            if (pfd.revents & (POLLERR | POLLNVAL)) break;
        } else if (r == 0) {
            elapsed += wait_now;
            if (elapsed >= timeout_ms) {
                timed_out = true;
                break;
            }
        } else {
            if (errno == EINTR) continue;
            break;
        }
    }

done_read:
    close(pipefd[0]);
    if (timed_out) {
        kill(-pid, SIGKILL);
    }
    int status = 0;
    while (waitpid(pid, &status, 0) < 0 && errno == EINTR) {}
    return !timed_out && WIFEXITED(status) && WEXITSTATUS(status) == 0;
}

// Direct Hyprland UNIX socket query (.socket.sock)
bool hypr_socket_request(const std::string& payload, std::string& response, int timeout_ms = 1500) {
    std::string sig = env_str("HYPRLAND_INSTANCE_SIGNATURE");
    if (sig.empty()) return false;

    std::vector<std::string> candidates;
    std::string xdg_rt = env_str("XDG_RUNTIME_DIR");
    if (!xdg_rt.empty()) {
        candidates.push_back(xdg_rt + "/hypr/" + sig + "/.socket.sock");
    }
    candidates.push_back("/tmp/hypr/" + sig + "/.socket.sock");

    std::string sock_path;
    for (const auto& c : candidates) {
        struct stat st{};
        if (stat(c.c_str(), &st) == 0 && S_ISSOCK(st.st_mode)) {
            sock_path = c;
            break;
        }
    }
    if (sock_path.empty() || sock_path.size() >= sizeof(sockaddr_un::sun_path)) return false;

    int fd = socket(AF_UNIX, SOCK_STREAM | SOCK_CLOEXEC | SOCK_NONBLOCK, 0);
    if (fd < 0) return false;

    sockaddr_un addr{};
    addr.sun_family = AF_UNIX;
    std::memcpy(addr.sun_path, sock_path.c_str(), sock_path.size() + 1);

    if (connect(fd, reinterpret_cast<sockaddr*>(&addr), sizeof(addr)) != 0) {
        if (errno != EINPROGRESS) {
            close(fd);
            return false;
        }
        pollfd pfd{fd, POLLOUT, 0};
        if (poll(&pfd, 1, timeout_ms) <= 0 || !(pfd.revents & POLLOUT)) {
            close(fd);
            return false;
        }
        int err = 0;
        socklen_t len = sizeof(err);
        if (getsockopt(fd, SOL_SOCKET, SO_ERROR, &err, &len) != 0 || err != 0) {
            close(fd);
            return false;
        }
    }

    // Write full payload
    size_t sent = 0;
    while (sent < payload.size()) {
        ssize_t n = send(fd, payload.data() + sent, payload.size() - sent, MSG_NOSIGNAL);
        if (n > 0) {
            sent += static_cast<size_t>(n);
        } else if (n < 0 && (errno == EAGAIN || errno == EWOULDBLOCK)) {
            pollfd pfd{fd, POLLOUT, 0};
            if (poll(&pfd, 1, timeout_ms) <= 0) {
                close(fd);
                return false;
            }
        } else if (n < 0 && errno == EINTR) {
            continue;
        } else {
            close(fd);
            return false;
        }
    }
    shutdown(fd, SHUT_WR);

    response.clear();
    response.reserve(65536);
    std::array<char, 65536> buf{};

    while (true) {
        pollfd pfd{fd, POLLIN, 0};
        int r = poll(&pfd, 1, timeout_ms);
        if (r > 0) {
            if (pfd.revents & (POLLIN | POLLHUP)) {
                while (true) {
                    ssize_t n = recv(fd, buf.data(), buf.size(), 0);
                    if (n > 0) {
                        response.append(buf.data(), static_cast<size_t>(n));
                    } else if (n == 0) {
                        close(fd);
                        return true;
                    } else {
                        if (errno == EAGAIN || errno == EWOULDBLOCK) break;
                        if (errno == EINTR) continue;
                        close(fd);
                        return false;
                    }
                }
                if (pfd.revents & POLLHUP) {
                    close(fd);
                    return true;
                }
            }
            if (pfd.revents & (POLLERR | POLLNVAL)) {
                close(fd);
                return false;
            }
        } else if (r < 0 && errno == EINTR) {
            continue;
        } else {
            close(fd);
            return false;
        }
    }
}

bool atomic_write_file(const fs::path& target, std::string_view data) {
    std::error_code ec;
    fs::path resolved = target;
    if (fs::exists(target, ec) || fs::is_symlink(target, ec)) {
        fs::path canon = fs::weakly_canonical(target, ec);
        if (!ec && !canon.empty()) resolved = canon;
    } else {
        fs::path parent = target.parent_path();
        if (!parent.empty()) {
            fs::create_directories(parent, ec);
            fs::path canon_parent = fs::weakly_canonical(parent, ec);
            if (!ec && !canon_parent.empty()) resolved = canon_parent / target.filename();
        }
    }

    fs::path parent_dir = resolved.parent_path();
    if (!parent_dir.empty()) {
        fs::create_directories(parent_dir, ec);
    }

    fs::path tmp_path = resolved;
    tmp_path += ".tmp." + std::to_string(getpid());

    int fd = open(tmp_path.c_str(), O_WRONLY | O_CREAT | O_TRUNC | O_CLOEXEC, 0644);
    if (fd < 0) return false;

    size_t written = 0;
    while (written < data.size()) {
        ssize_t n = write(fd, data.data() + written, data.size() - written);
        if (n > 0) {
            written += static_cast<size_t>(n);
        } else if (n < 0 && errno == EINTR) {
            continue;
        } else {
            close(fd);
            fs::remove(tmp_path, ec);
            return false;
        }
    }
    fsync(fd);
    close(fd);

    fs::rename(tmp_path, resolved, ec);
    if (ec) {
        fs::remove(tmp_path, ec);
        return false;
    }
    return true;
}

int cmd_clients() {
    std::string resp;
    if (hypr_socket_request("j/clients", resp)) {
        auto sv = trim_sv(resp);
        if (!sv.empty() && sv.front() == '[') {
            std::cout.write(sv.data(), static_cast<std::streamsize>(sv.size()));
            std::cout.put('\n');
            return 0;
        }
    }
    if (run_cmd({"hyprctl", "clients", "-j"}, resp)) {
        auto sv = trim_sv(resp);
        if (!sv.empty() && sv.front() == '[') {
            std::cout.write(sv.data(), static_cast<std::streamsize>(sv.size()));
            std::cout.put('\n');
            return 0;
        }
    }
    std::cout << "[]\n";
    return 0;
}

int cmd_batch(const std::string& batch_cmd) {
    if (batch_cmd.empty()) return 1;
    std::string resp;
    if (hypr_socket_request("[[BATCH]]" + batch_cmd, resp)) {
        return 0;
    }
    return run_cmd({"hyprctl", "--batch", batch_cmd}, resp) ? 0 : 1;
}

int cmd_desktop_index() {
    const std::string home = env_str("HOME");
    std::string xdg_home = env_str("XDG_DATA_HOME");
    if (xdg_home.empty() && !home.empty()) xdg_home = home + "/.local/share";

    std::string xdg_dirs_env = env_str("XDG_DATA_DIRS", "/usr/local/share:/usr/share");

    std::vector<fs::path> raw_dirs;
    if (!xdg_home.empty()) raw_dirs.emplace_back(fs::path(xdg_home) / "applications");

    size_t start = 0;
    while (start <= xdg_dirs_env.size()) {
        size_t pos = xdg_dirs_env.find(':', start);
        std::string_view part = (pos == std::string::npos)
                                    ? std::string_view(xdg_dirs_env).substr(start)
                                    : std::string_view(xdg_dirs_env).substr(start, pos - start);
        if (!part.empty()) raw_dirs.emplace_back(fs::path(part) / "applications");
        if (pos == std::string::npos) break;
        start = pos + 1;
    }
    if (!home.empty()) {
        raw_dirs.emplace_back(fs::path(home) / ".local/share/flatpak/exports/share/applications");
    }
    raw_dirs.emplace_back("/var/lib/flatpak/exports/share/applications");

    // Deduplicate existing directories & build mtime signature
    std::vector<fs::path> dirs;
    std::unordered_set<std::string> seen_dirs;
    std::ostringstream sig_ss;
    sig_ss << "v1|";

    std::error_code ec;
    for (const auto& d : raw_dirs) {
        if (!fs::exists(d, ec) || !fs::is_directory(d, ec)) continue;
        fs::path canon = fs::weakly_canonical(d, ec);
        std::string key = (!ec && !canon.empty()) ? canon.string() : d.string();
        if (!seen_dirs.insert(key).second) continue;
        dirs.push_back(d);

        struct stat st{};
        if (stat(d.c_str(), &st) == 0) {
            sig_ss << key << ':' << st.st_mtim.tv_sec << '.' << st.st_mtim.tv_nsec << ';';
        }
        // Include immediate subdirectories' mtime so nested .desktop changes invalidate cache
        for (const auto& entry : fs::directory_iterator(d, fs::directory_options::skip_permission_denied, ec)) {
            if (entry.is_directory(ec)) {
                struct stat sst{};
                if (stat(entry.path().c_str(), &sst) == 0) {
                    sig_ss << entry.path().filename().string() << ':' << sst.st_mtim.tv_sec << '.' << sst.st_mtim.tv_nsec << ';';
                }
            }
        }
    }

    const std::string cur_sig = sig_ss.str();
    const fs::path cache_dir = home.empty() ? fs::path("/tmp") : (fs::path(home) / ".cache");
    const fs::path cache_json = cache_dir / "devx-shortcuts-desktop.json";
    const fs::path cache_sig = cache_dir / "devx-shortcuts-desktop.sig";

    // Fast warm-cache hit: compare signature & stream raw JSON directly to stdout (< 0.5 ms!)
    {
        std::ifstream sf(cache_sig, std::ios::binary);
        if (sf) {
            std::string saved_sig((std::istreambuf_iterator<char>(sf)), std::istreambuf_iterator<char>());
            if (saved_sig == cur_sig) {
                std::ifstream jf(cache_json, std::ios::binary);
                if (jf) {
                    std::cout << jf.rdbuf();
                    return 0;
                }
            }
        }
    }

    // Cold scan: single-pass .desktop parser matching original Python contract 1-to-1
    json idx = json::object();

    auto setdefault = [&idx](const std::string& k, const json& rec) {
        if (k.empty()) return;
        if (!idx.contains(k)) idx[k] = rec;
    };

    for (const auto& d : dirs) {
        auto opts = fs::directory_options::skip_permission_denied | fs::directory_options::follow_directory_symlink;
        for (auto it = fs::recursive_directory_iterator(d, opts, ec);
             !ec && it != fs::recursive_directory_iterator();
             it.increment(ec)) {
            if (ec) {
                ec.clear();
                continue;
            }
            if (!it->is_regular_file(ec)) continue;
            const fs::path& p = it->path();
            if (p.extension() != ".desktop") continue;

            std::ifstream fh(p);
            if (!fh) continue;

            bool in_de = false;
            std::string type_val, name_val, icon_val, exec_val, wm_class_val;
            bool has_type = false, has_name = false, has_icon = false, has_exec = false, has_wm = false;

            std::string line;
            while (std::getline(fh, line)) {
                auto s = trim_sv(line);
                if (s.empty() || s.front() == '#') continue;
                if (s.front() == '[') {
                    if (in_de) break;
                    in_de = (s == "[Desktop Entry]");
                    continue;
                }
                if (!in_de) continue;
                size_t eq = s.find('=');
                if (eq == std::string_view::npos) continue;
                auto k = trim_sv(s.substr(0, eq));
                auto v = trim_sv(s.substr(eq + 1));
                if (k == "Type" && !has_type) {
                    type_val.assign(v);
                    has_type = true;
                } else if (k == "Name" && !has_name) {
                    name_val.assign(v);
                    has_name = true;
                } else if (k == "Icon" && !has_icon) {
                    icon_val.assign(v);
                    has_icon = true;
                } else if (k == "Exec" && !has_exec) {
                    exec_val.assign(v);
                    has_exec = true;
                } else if (k == "StartupWMClass" && !has_wm) {
                    wm_class_val.assign(v);
                    has_wm = true;
                }
            }

            if (type_val != "Application" || name_val.empty()) continue;

            std::string stem = p.stem().string();
            std::string did = to_lower_ascii(stem);
            std::string cls = to_lower_ascii(wm_class_val);
            std::string ex = strip_exec_field_codes(exec_val);

            std::string bin_name;
            if (!ex.empty()) {
                size_t sp = 0;
                while (sp < ex.size() && !std::isspace(static_cast<unsigned char>(ex[sp]))) ++sp;
                std::string_view first_tok(ex.data(), sp);
                size_t slash = first_tok.rfind('/');
                if (slash != std::string_view::npos) first_tok = first_tok.substr(slash + 1);
                bin_name = to_lower_ascii(first_tok);
            }

            std::string last_seg = did;
            size_t dot = did.rfind('.');
            if (dot != std::string::npos && dot + 1 < did.size()) {
                last_seg = did.substr(dot + 1);
            }

            json rec = {
                {"id", stem},
                {"name", name_val},
                {"icon", icon_val},
                {"exec", ex},
                {"startupClass", wm_class_val}
            };

            const std::array<std::string, 4> keys = {did, cls, bin_name, last_seg};
            for (const auto& k : keys) {
                if (k.empty()) continue;
                setdefault(k, rec);
                setdefault(compact_key(k), rec);
            }
        }
    }

    std::string serialized = idx.dump(-1, ' ', false, json::error_handler_t::replace);
    serialized.push_back('\n');

    atomic_write_file(cache_json, serialized);
    atomic_write_file(cache_sig, cur_sig);

    std::cout.write(serialized.data(), static_cast<std::streamsize>(serialized.size()));
    return 0;
}

int cmd_save_pinned_stdin(const std::string& target_path) {
    if (target_path.empty()) return 1;
    std::string input((std::istreambuf_iterator<char>(std::cin)), std::istreambuf_iterator<char>());
    auto sv = trim_sv(input);
    if (sv.empty()) return 1;

    // Validate JSON payload before overwriting
    try {
        auto parsed = json::parse(sv.begin(), sv.end());
        std::string out = parsed.dump(2, ' ', false, json::error_handler_t::replace);
        out.push_back('\n');
        return atomic_write_file(fs::path(target_path), out) ? 0 : 1;
    } catch (...) {
        return 1;
    }
}

}  // namespace

int main(int argc, char** argv) {
    std::ios::sync_with_stdio(false);
    std::cin.tie(nullptr);
    std::signal(SIGPIPE, SIG_IGN);

    if (argc < 2) {
        std::cerr << "Usage: shortcuts_helper <clients|batch <cmd>|desktop-index|save-pinned-stdin <path>>\n";
        return 1;
    }

    std::string_view cmd(argv[1]);
    if (cmd == "clients") {
        return cmd_clients();
    }
    if (cmd == "batch") {
        if (argc < 3) return 1;
        return cmd_batch(argv[2]);
    }
    if (cmd == "desktop-index") {
        return cmd_desktop_index();
    }
    if (cmd == "save-pinned-stdin") {
        if (argc < 3) return 1;
        return cmd_save_pinned_stdin(argv[2]);
    }
    return 1;
}
