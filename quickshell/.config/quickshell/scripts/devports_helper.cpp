#include <nlohmann/json.hpp>

#include <algorithm>
#include <cctype>
#include <cerrno>
#include <chrono>
#include <csignal>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <fcntl.h>
#include <future>
#include <iostream>
#include <poll.h>
#include <string>
#include <string_view>
#include <sys/types.h>
#include <sys/wait.h>
#include <tuple>
#include <unistd.h>
#include <unordered_set>
#include <vector>

using json = nlohmann::json;

namespace {

constexpr size_t MAX_CAPTURE_BYTES = 512 * 1024;
constexpr size_t MAX_LOG_BYTES = 32 * 1024;

bool is_dev_port(int port) {
    switch (port) {
        case 3000: case 3001: case 3002: case 4000: case 4173: case 4200:
        case 4321: case 5000: case 5173: case 5174: case 5432: case 5500:
        case 6379: case 8000: case 8001: case 8080: case 8081: case 8088:
        case 8443: case 8888: case 9000: case 9090: case 9222: case 11434:
        case 27017:
            return true;
        default:
            return false;
    }
}

std::string_view trim_sv(std::string_view sv) {
    while (!sv.empty() && std::isspace(static_cast<unsigned char>(sv.front()))) sv.remove_prefix(1);
    while (!sv.empty() && std::isspace(static_cast<unsigned char>(sv.back()))) sv.remove_suffix(1);
    return sv;
}

bool which_exists(std::string_view exe) {
    if (exe.empty()) return false;
    if (exe.find('/') != std::string_view::npos) {
        std::string p(exe);
        return ::access(p.c_str(), X_OK) == 0;
    }
    const char* path_env = std::getenv("PATH");
    if (!path_env) return false;
    std::string_view paths(path_env);
    std::string candidate;
    candidate.reserve(256);
    while (!paths.empty()) {
        size_t pos = paths.find(':');
        std::string_view dir = (pos == std::string_view::npos) ? paths : paths.substr(0, pos);
        if (pos == std::string_view::npos) paths = {};
        else paths.remove_prefix(pos + 1);
        if (dir.empty()) dir = ".";
        candidate.assign(dir);
        if (candidate.back() != '/') candidate.push_back('/');
        candidate.append(exe);
        if (::access(candidate.c_str(), X_OK) == 0) return true;
    }
    return false;
}

struct CmdResult {
    int code = 127;
    std::string out;
    std::string err;
};

CmdResult run_cmd(const std::vector<std::string>& args, int timeout_ms) {
    CmdResult res;
    if (args.empty()) return res;

    int out_pipe[2]{-1, -1};
    int err_pipe[2]{-1, -1};
    if (::pipe2(out_pipe, O_CLOEXEC) != 0) return res;
    if (::pipe2(err_pipe, O_CLOEXEC) != 0) {
        ::close(out_pipe[0]); ::close(out_pipe[1]);
        return res;
    }

    pid_t pid = ::fork();
    if (pid < 0) {
        ::close(out_pipe[0]); ::close(out_pipe[1]);
        ::close(err_pipe[0]); ::close(err_pipe[1]);
        return res;
    }

    if (pid == 0) {
        ::setpgid(0, 0);
        ::setenv("LC_ALL", "C", 1);
        int devnull = ::open("/dev/null", O_RDONLY);
        if (devnull >= 0) { ::dup2(devnull, STDIN_FILENO); ::close(devnull); }
        ::dup2(out_pipe[1], STDOUT_FILENO);
        ::dup2(err_pipe[1], STDERR_FILENO);
        ::close(out_pipe[0]); ::close(out_pipe[1]);
        ::close(err_pipe[0]); ::close(err_pipe[1]);

        std::vector<char*> argv;
        argv.reserve(args.size() + 1);
        for (const auto& a : args) argv.push_back(const_cast<char*>(a.c_str()));
        argv.push_back(nullptr);
        ::execvp(argv[0], argv.data());
        _exit(127);
    }

    ::setpgid(pid, pid);
    ::close(out_pipe[1]);
    ::close(err_pipe[1]);
    ::fcntl(out_pipe[0], F_SETFL, O_NONBLOCK);
    ::fcntl(err_pipe[0], F_SETFL, O_NONBLOCK);

    res.out.reserve(16384);
    char buf[16384];
    int fd_out = out_pipe[0];
    int fd_err = err_pipe[0];
    bool timed_out = false;
    auto deadline = std::chrono::steady_clock::now() + std::chrono::milliseconds(timeout_ms);

    while (fd_out >= 0 || fd_err >= 0) {
        auto now = std::chrono::steady_clock::now();
        int rem_ms = static_cast<int>(std::chrono::duration_cast<std::chrono::milliseconds>(deadline - now).count());
        if (rem_ms <= 0) {
            timed_out = true;
            break;
        }
        struct pollfd pfds[2];
        int nfds = 0;
        if (fd_out >= 0) pfds[nfds++] = {fd_out, POLLIN, 0};
        if (fd_err >= 0) pfds[nfds++] = {fd_err, POLLIN, 0};

        int pr = ::poll(pfds, static_cast<nfds_t>(nfds), rem_ms);
        if (pr < 0) {
            if (errno == EINTR) continue;
            break;
        }
        if (pr == 0) {
            timed_out = true;
            break;
        }
        for (int i = 0; i < nfds; ++i) {
            if (pfds[i].revents & (POLLIN | POLLHUP | POLLERR)) {
                int fd = pfds[i].fd;
                ssize_t n = ::read(fd, buf, sizeof(buf));
                if (n > 0) {
                    std::string& dst = (fd == fd_out) ? res.out : res.err;
                    if (dst.size() < MAX_CAPTURE_BYTES) {
                        size_t take = std::min(static_cast<size_t>(n), MAX_CAPTURE_BYTES - dst.size());
                        dst.append(buf, take);
                    }
                } else if (n == 0 || (n < 0 && errno != EAGAIN && errno != EINTR)) {
                    ::close(fd);
                    if (fd == fd_out) fd_out = -1;
                    else fd_err = -1;
                }
            }
        }
    }

    if (fd_out >= 0) ::close(fd_out);
    if (fd_err >= 0) ::close(fd_err);

    if (timed_out) {
        ::kill(-pid, SIGKILL);
        int st = 0;
        ::waitpid(pid, &st, 0);
        res.code = 124;
        if (res.err.empty()) res.err = "Command timed out";
        return res;
    }

    int status = 0;
    while (::waitpid(pid, &status, 0) < 0 && errno == EINTR) {}
    if (WIFEXITED(status)) res.code = WEXITSTATUS(status);
    else if (WIFSIGNALED(status)) res.code = 128 + WTERMSIG(status);
    else res.code = 1;
    return res;
}

bool parse_uint(std::string_view sv, int& out_val) {
    if (sv.empty()) return false;
    long v = 0;
    for (char c : sv) {
        if (!std::isdigit(static_cast<unsigned char>(c))) return false;
        v = v * 10 + (c - '0');
        if (v > 2000000000L) return false;
    }
    out_val = static_cast<int>(v);
    return true;
}

struct PortRow {
    std::string proto;
    std::string addr;
    int port = 0;
    std::string process;
    int pid = -1;
    bool isDev = false;
};

std::vector<PortRow> parse_ss(const std::string& proto_flag, const std::string& proto_name) {
    std::vector<PortRow> rows;
    if (!which_exists("ss")) return rows;
    auto r = run_cmd({"ss", proto_flag, "-H"}, 3500);
    if (r.code != 0) return rows;

    rows.reserve(64);
    std::unordered_set<std::string> seen;
    std::string_view sv(r.out);

    while (!sv.empty()) {
        size_t nl = sv.find('\n');
        std::string_view line = trim_sv(nl == std::string_view::npos ? sv : sv.substr(0, nl));
        if (nl == std::string_view::npos) sv = {};
        else sv.remove_prefix(nl + 1);
        if (line.empty()) continue;

        // Split first 5 whitespace-separated tokens; token[3] is local address, rest is users column
        std::string_view toks[5];
        int ntok = 0;
        size_t pos = 0;
        while (ntok < 5 && pos < line.size()) {
            while (pos < line.size() && std::isspace(static_cast<unsigned char>(line[pos]))) ++pos;
            if (pos >= line.size()) break;
            size_t start = pos;
            while (pos < line.size() && !std::isspace(static_cast<unsigned char>(line[pos]))) ++pos;
            toks[ntok++] = line.substr(start, pos - start);
        }
        if (ntok < 5) continue;

        std::string_view local = toks[3];
        size_t colon = local.rfind(':');
        if (colon == std::string_view::npos || colon + 1 >= local.size()) continue;
        int port = 0;
        if (!parse_uint(local.substr(colon + 1), port)) continue;
        std::string_view addr = local.substr(0, colon);

        std::string_view users_col = (pos < line.size()) ? line.substr(pos) : std::string_view{};
        std::string proc_name;
        int pid = -1;
        // Look for ("proc",pid=123
        size_t qp = users_col.find("(\"");
        if (qp != std::string_view::npos) {
            size_t qe = users_col.find("\",pid=", qp + 2);
            if (qe != std::string_view::npos) {
                proc_name.assign(users_col.substr(qp + 2, qe - (qp + 2)));
                size_t pstart = qe + 6;
                size_t pend = pstart;
                while (pend < users_col.size() && std::isdigit(static_cast<unsigned char>(users_col[pend]))) ++pend;
                int parsed_pid = -1;
                if (parse_uint(users_col.substr(pstart, pend - pstart), parsed_pid)) {
                    pid = parsed_pid;
                }
            }
        }

        std::string key;
        key.reserve(proto_name.size() + addr.size() + 24);
        key.append(proto_name).push_back('|');
        key.append(addr).push_back('|');
        key.append(std::to_string(port)).push_back('|');
        key.append(std::to_string(pid));
        if (!seen.insert(key).second) continue;

        PortRow row;
        row.proto = proto_name;
        row.addr = std::string(addr);
        row.port = port;
        row.process = proc_name.empty() ? "unknown" : std::move(proc_name);
        row.pid = pid;
        row.isDev = is_dev_port(port);
        rows.push_back(std::move(row));
    }
    return rows;
}

json get_docker() {
    if (!which_exists("docker")) {
        return json{{"available", false}, {"error", "docker not installed (sudo pacman -S docker)"}, {"containers", json::array()}};
    }
    auto r = run_cmd({"docker", "ps", "-a", "--format", "{{json .}}"}, 4000);
    if (r.code != 0) {
        std::string_view ev = trim_sv(r.err.empty() ? std::string_view("Docker daemon unavailable") : std::string_view(r.err));
        if (ev.size() > 140) ev = ev.substr(0, 140);
        return json{{"available", false}, {"error", std::string(ev)}, {"containers", json::array()}};
    }
    json containers = json::array();
    std::string_view sv(r.out);
    while (!sv.empty()) {
        size_t nl = sv.find('\n');
        std::string_view ln = trim_sv(nl == std::string_view::npos ? sv : sv.substr(0, nl));
        if (nl == std::string_view::npos) sv = {};
        else sv.remove_prefix(nl + 1);
        if (ln.empty()) continue;
        auto obj = json::parse(ln, nullptr, false);
        if (obj.is_discarded() || !obj.is_object()) continue;
        auto get_s = [&obj](const char* k) -> std::string {
            auto it = obj.find(k);
            return (it != obj.end() && it->is_string()) ? it->get<std::string>() : std::string{};
        };
        containers.push_back(json{
            {"id", get_s("ID")},
            {"name", get_s("Names")},
            {"image", get_s("Image")},
            {"state", get_s("State")},
            {"status", get_s("Status")},
            {"ports", get_s("Ports")}
        });
    }
    return json{{"available", true}, {"error", ""}, {"containers", std::move(containers)}};
}

struct UnitRow {
    std::string scope;
    std::string unit;
    std::string load;
    std::string active;
    std::string sub;
    std::string desc;
};

std::vector<UnitRow> parse_systemctl_lines(std::string_view out, const std::string& scope, bool skip_not_found) {
    std::vector<UnitRow> units;
    units.reserve(48);
    while (!out.empty()) {
        size_t nl = out.find('\n');
        std::string_view ln = trim_sv(nl == std::string_view::npos ? out : out.substr(0, nl));
        if (nl == std::string_view::npos) out = {};
        else out.remove_prefix(nl + 1);
        if (ln.empty()) continue;

        std::string_view p[4];
        int np = 0;
        size_t pos = 0;
        while (np < 4 && pos < ln.size()) {
            while (pos < ln.size() && std::isspace(static_cast<unsigned char>(ln[pos]))) ++pos;
            if (pos >= ln.size()) break;
            size_t st = pos;
            while (pos < ln.size() && !std::isspace(static_cast<unsigned char>(ln[pos]))) ++pos;
            p[np++] = ln.substr(st, pos - st);
        }
        if (np < 4) continue;
        if (skip_not_found && p[1] == "not-found") continue;
        std::string_view desc = (pos < ln.size()) ? trim_sv(ln.substr(pos)) : std::string_view{};
        units.push_back({scope, std::string(p[0]), std::string(p[1]), std::string(p[2]), std::string(p[3]), std::string(desc)});
    }
    return units;
}

json get_systemd_user() {
    json arr = json::array();
    if (!which_exists("systemctl")) return arr;
    auto r = run_cmd({"systemctl", "--user", "list-units", "--type=service", "--all", "--no-pager", "--no-legend", "--plain"}, 4000);
    if (r.code != 0) return arr;
    auto units = parse_systemctl_lines(r.out, "user", false);
    std::stable_sort(units.begin(), units.end(), [](const UnitRow& a, const UnitRow& b) {
        bool a_act = (a.active == "active");
        bool b_act = (b.active == "active");
        if (a_act != b_act) return a_act > b_act;
        return a.unit < b.unit;
    });
    size_t limit = std::min<size_t>(units.size(), 60);
    for (size_t i = 0; i < limit; ++i) {
        const auto& u = units[i];
        arr.push_back(json{{"scope", u.scope}, {"unit", u.unit}, {"load", u.load}, {"active", u.active}, {"sub", u.sub}, {"desc", u.desc}});
    }
    return arr;
}

json get_systemd_sys() {
    json arr = json::array();
    if (!which_exists("systemctl")) return arr;
    std::vector<std::string> cmd = {
        "systemctl", "list-units", "--type=service", "--all", "--no-pager", "--no-legend", "--plain",
        "docker.service", "postgresql.service", "mariadb.service", "redis.service",
        "nginx.service", "caddy.service", "sshd.service", "NetworkManager.service",
        "bluetooth.service", "tailscaled.service", "ollama.service"
    };
    auto r = run_cmd(cmd, 4000);
    if (r.code != 0) return arr;
    auto units = parse_systemctl_lines(r.out, "system", true);
    for (const auto& u : units) {
        arr.push_back(json{{"scope", u.scope}, {"unit", u.unit}, {"load", u.load}, {"active", u.active}, {"sub", u.sub}, {"desc", u.desc}});
    }
    return arr;
}

std::string clamp_log_tail(const std::string& raw) {
    std::string_view sv = trim_sv(raw);
    if (sv.size() <= MAX_LOG_BYTES) return std::string(sv);
    std::string_view tail = sv.substr(sv.size() - MAX_LOG_BYTES);
    size_t nl = tail.find('\n');
    if (nl != std::string_view::npos && nl + 1 < tail.size()) tail = tail.substr(nl + 1);
    return std::string(tail);
}

json get_logs(const std::string& kind, const std::string& target) {
    if (kind == "pid") {
        int pid = 0;
        if (!parse_uint(target, pid) || pid <= 0) {
            return json{{"ok", false}, {"logs", "Invalid PID"}};
        }
        auto r = run_cmd({"journalctl", "_PID=" + std::to_string(pid), "-n", "60", "--no-pager"}, 5000);
        std::string txt = clamp_log_tail(r.out.empty() ? r.err : r.out);
        if (txt.empty()) txt = "No journald entries for PID " + std::to_string(pid);
        return json{{"ok", true}, {"logs", std::move(txt)}};
    }
    if (kind == "user_unit") {
        auto r = run_cmd({"journalctl", "--user", "-u", target, "-n", "80", "--no-pager"}, 5000);
        std::string txt = clamp_log_tail(r.out.empty() ? r.err : r.out);
        return json{{"ok", r.code == 0}, {"logs", txt.empty() ? "No logs" : std::move(txt)}};
    }
    if (kind == "sys_unit") {
        auto r = run_cmd({"journalctl", "-u", target, "-n", "80", "--no-pager"}, 5000);
        std::string txt = clamp_log_tail(r.out.empty() ? r.err : r.out);
        return json{{"ok", r.code == 0}, {"logs", txt.empty() ? "No logs" : std::move(txt)}};
    }
    if (kind == "docker") {
        auto r = run_cmd({"docker", "logs", "--tail", "80", target}, 5000);
        std::string txt = clamp_log_tail(r.out.empty() ? r.err : r.out);
        return json{{"ok", r.code == 0}, {"logs", txt.empty() ? "No logs" : std::move(txt)}};
    }
    return json{{"ok", false}, {"logs", "Unknown log source"}};
}

std::string clip_err(const std::string& s) {
    std::string_view sv = trim_sv(s);
    if (sv.size() > 140) sv = sv.substr(0, 140);
    return std::string(sv);
}

json do_stop(const std::string& kind, const std::string& target) {
    if (kind == "pid") {
        int pid = 0;
        if (!parse_uint(target, pid) || pid <= 1) {
            return json{{"ok", false}, {"error", "Invalid PID"}};
        }
        if (::kill(static_cast<pid_t>(pid), SIGTERM) == 0) {
            return json{{"ok", true}, {"message", "Sent SIGTERM to PID " + std::to_string(pid)}};
        }
        return json{{"ok", false}, {"error", std::strerror(errno)}};
    }
    if (kind == "user_unit") {
        auto r = run_cmd({"systemctl", "--user", "stop", target}, 8000);
        return json{{"ok", r.code == 0}, {"message", r.code == 0 ? ("Stopped " + target) : ""}, {"error", r.code != 0 ? clip_err(r.err) : ""}};
    }
    if (kind == "sys_unit") {
        auto r = run_cmd({"systemctl", "stop", target}, 10000);
        return json{{"ok", r.code == 0}, {"message", r.code == 0 ? ("Stopped " + target) : ""}, {"error", r.code != 0 ? clip_err(r.err) : ""}};
    }
    if (kind == "docker") {
        auto r = run_cmd({"docker", "stop", target}, 12000);
        return json{{"ok", r.code == 0}, {"message", r.code == 0 ? ("Stopped container " + target) : ""}, {"error", r.code != 0 ? clip_err(r.err) : ""}};
    }
    return json{{"ok", false}, {"error", "Unknown stop target"}};
}

void emit(const json& j) {
    std::cout << j.dump() << '\n';
}

} // namespace

int main(int argc, char* argv[]) {
    std::ios::sync_with_stdio(false);
    std::cin.tie(nullptr);
    std::signal(SIGPIPE, SIG_IGN);

    std::string cmd = (argc >= 2) ? argv[1] : "scan";
    if (cmd == "scan") {
        bool inc_udp = (argc >= 3 && std::string_view(argv[2]) == "1");

        auto f_tcp = std::async(std::launch::async, []() { return parse_ss("-tlnp", "TCP"); });
        std::future<std::vector<PortRow>> f_udp;
        if (inc_udp) {
            f_udp = std::async(std::launch::async, []() { return parse_ss("-ulnp", "UDP"); });
        }
        auto f_docker = std::async(std::launch::async, []() { return get_docker(); });
        auto f_sd_user = std::async(std::launch::async, []() { return get_systemd_user(); });
        auto f_sd_sys = std::async(std::launch::async, []() { return get_systemd_sys(); });

        auto ports_vec = f_tcp.get();
        if (inc_udp) {
            auto udp_vec = f_udp.get();
            ports_vec.insert(ports_vec.end(), std::make_move_iterator(udp_vec.begin()), std::make_move_iterator(udp_vec.end()));
        }
        std::stable_sort(ports_vec.begin(), ports_vec.end(), [](const PortRow& a, const PortRow& b) {
            if (a.isDev != b.isDev) return a.isDev > b.isDev;
            if (a.port != b.port) return a.port < b.port;
            return a.process < b.process;
        });

        json ports_j = json::array();
        for (const auto& p : ports_vec) {
            ports_j.push_back(json{
                {"proto", p.proto},
                {"addr", p.addr},
                {"port", p.port},
                {"process", p.process},
                {"pid", p.pid},
                {"isDev", p.isDev},
                {"url", "http://localhost:" + std::to_string(p.port)}
            });
        }

        emit(json{
            {"ok", true},
            {"ports", std::move(ports_j)},
            {"docker", f_docker.get()},
            {"systemd", json{{"user", f_sd_user.get()}, {"system", f_sd_sys.get()}}}
        });
    } else if (cmd == "logs" && argc >= 4) {
        emit(get_logs(argv[2], argv[3]));
    } else if (cmd == "stop" && argc >= 4) {
        emit(do_stop(argv[2], argv[3]));
    } else {
        emit({{"ok", false}, {"error", "Unknown command: " + cmd}});
    }
    return 0;
}
