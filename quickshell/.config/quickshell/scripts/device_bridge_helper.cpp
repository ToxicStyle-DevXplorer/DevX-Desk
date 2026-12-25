#include <nlohmann/json.hpp>

#include <algorithm>
#include <cctype>
#include <chrono>
#include <csignal>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <fcntl.h>
#include <filesystem>
#include <fstream>
#include <future>
#include <iostream>
#include <poll.h>
#include <string>
#include <string_view>
#include <sys/types.h>
#include <sys/wait.h>
#include <unistd.h>
#include <unordered_set>
#include <vector>

namespace fs = std::filesystem;
using json = nlohmann::json;

namespace {

constexpr size_t MAX_CAPTURE_BYTES = 512 * 1024;

std::string_view trim_sv(std::string_view sv) {
    while (!sv.empty() && std::isspace(static_cast<unsigned char>(sv.front()))) sv.remove_prefix(1);
    while (!sv.empty() && std::isspace(static_cast<unsigned char>(sv.back()))) sv.remove_suffix(1);
    return sv;
}

std::string to_lower_str(std::string_view sv) {
    std::string out;
    out.reserve(sv.size());
    for (unsigned char c : sv) out.push_back(static_cast<char>(std::tolower(c)));
    return out;
}

std::string which_path(std::string_view exe) {
    if (exe.empty()) return {};
    if (exe.find('/') != std::string_view::npos) {
        std::string p(exe);
        return (::access(p.c_str(), X_OK) == 0) ? p : std::string{};
    }
    const char* path_env = std::getenv("PATH");
    if (!path_env) return {};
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
        if (::access(candidate.c_str(), X_OK) == 0) return candidate;
    }
    return {};
}

std::string expand_user(std::string_view p) {
    if (p.empty() || p[0] != '~') return std::string(p);
    if (p.size() == 1 || p[1] == '/') {
        const char* home = std::getenv("HOME");
        if (home && home[0] != '\0') {
            std::string res(home);
            res.append(p.substr(1));
            return res;
        }
    }
    return std::string(p);
}

struct CmdResult {
    int code = 127;
    std::string out;
    std::string err;
};

CmdResult run_cmd(const std::vector<std::string>& args, int timeout_ms, std::string_view stdin_data = {}) {
    CmdResult res;
    if (args.empty()) return res;

    int out_pipe[2]{-1, -1};
    int err_pipe[2]{-1, -1};
    int in_pipe[2]{-1, -1};
    if (::pipe2(out_pipe, O_CLOEXEC) != 0) return res;
    if (::pipe2(err_pipe, O_CLOEXEC) != 0) {
        ::close(out_pipe[0]); ::close(out_pipe[1]);
        return res;
    }
    bool has_in = !stdin_data.empty();
    if (has_in && ::pipe2(in_pipe, O_CLOEXEC) != 0) {
        ::close(out_pipe[0]); ::close(out_pipe[1]);
        ::close(err_pipe[0]); ::close(err_pipe[1]);
        return res;
    }

    pid_t pid = ::fork();
    if (pid < 0) {
        ::close(out_pipe[0]); ::close(out_pipe[1]);
        ::close(err_pipe[0]); ::close(err_pipe[1]);
        if (has_in) { ::close(in_pipe[0]); ::close(in_pipe[1]); }
        return res;
    }

    if (pid == 0) {
        ::setpgid(0, 0);
        ::setenv("LC_ALL", "C", 1);
        if (has_in) {
            ::dup2(in_pipe[0], STDIN_FILENO);
            ::close(in_pipe[0]); ::close(in_pipe[1]);
        } else {
            int devnull = ::open("/dev/null", O_RDONLY);
            if (devnull >= 0) { ::dup2(devnull, STDIN_FILENO); ::close(devnull); }
        }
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
    if (has_in) {
        ::close(in_pipe[0]);
        const char* ptr = stdin_data.data();
        size_t rem = stdin_data.size();
        while (rem > 0) {
            ssize_t w = ::write(in_pipe[1], ptr, rem);
            if (w <= 0) break;
            ptr += w;
            rem -= static_cast<size_t>(w);
        }
        ::close(in_pipe[1]);
    }

    ::fcntl(out_pipe[0], F_SETFL, O_NONBLOCK);
    ::fcntl(err_pipe[0], F_SETFL, O_NONBLOCK);

    res.out.reserve(8192);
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

bool spawn_detached(const std::vector<std::string>& args) {
    if (args.empty()) return false;
    pid_t pid = ::fork();
    if (pid < 0) return false;
    if (pid == 0) {
        ::setsid();
        pid_t pid2 = ::fork();
        if (pid2 < 0) _exit(127);
        if (pid2 > 0) _exit(0);
        int devnull = ::open("/dev/null", O_RDWR);
        if (devnull >= 0) {
            ::dup2(devnull, STDIN_FILENO);
            ::dup2(devnull, STDOUT_FILENO);
            ::dup2(devnull, STDERR_FILENO);
            if (devnull > 2) ::close(devnull);
        }
        std::vector<char*> argv;
        argv.reserve(args.size() + 1);
        for (const auto& a : args) argv.push_back(const_cast<char*>(a.c_str()));
        argv.push_back(nullptr);
        ::execvp(argv[0], argv.data());
        _exit(127);
    }
    int status = 0;
    while (::waitpid(pid, &status, 0) < 0 && errno == EINTR) {}
    return true;
}

struct Backends {
    bool kdeconnect = false;
    bool localsend = false;
    std::string localsendBin;
    bool scrcpy = false;
    bool adb = false;
    bool gdbus = false;
    bool bluetoothctl = false;
    bool upower = false;
};

Backends detect_backends() {
    Backends b;
    b.kdeconnect = !which_path("kdeconnect-cli").empty();
    b.localsendBin = which_path("localsend");
    if (b.localsendBin.empty()) b.localsendBin = which_path("localsend_app");
    b.localsend = !b.localsendBin.empty();
    b.scrcpy = !which_path("scrcpy").empty();
    b.adb = !which_path("adb").empty();
    b.gdbus = !which_path("gdbus").empty();
    b.bluetoothctl = !which_path("bluetoothctl").empty();
    b.upower = !which_path("upower").empty();
    return b;
}

bool parse_first_int(std::string_view sv, int& out_val) {
    for (size_t i = 0; i < sv.size(); ++i) {
        if ((sv[i] == '-' && i + 1 < sv.size() && std::isdigit(static_cast<unsigned char>(sv[i + 1]))) ||
            std::isdigit(static_cast<unsigned char>(sv[i]))) {
            bool neg = (sv[i] == '-');
            if (neg) ++i;
            long val = 0;
            while (i < sv.size() && std::isdigit(static_cast<unsigned char>(sv[i]))) {
                val = val * 10 + (sv[i] - '0');
                ++i;
            }
            out_val = static_cast<int>(neg ? -val : val);
            return true;
        }
    }
    return false;
}

json list_kdeconnect_devices(const Backends& b) {
    json devs = json::array();
    if (!b.kdeconnect) return devs;
    auto r = run_cmd({"kdeconnect-cli", "--list-available", "--id-name-only"}, 4000);
    if (r.code != 0) return devs;

    struct RawDev { std::string id; std::string name; };
    std::vector<RawDev> raw;
    std::string_view sv(r.out);
    while (!sv.empty()) {
        size_t nl = sv.find('\n');
        std::string_view ln = trim_sv(nl == std::string_view::npos ? sv : sv.substr(0, nl));
        if (nl == std::string_view::npos) sv = {};
        else sv.remove_prefix(nl + 1);
        if (ln.empty()) continue;
        size_t sp = 0;
        while (sp < ln.size() && !std::isspace(static_cast<unsigned char>(ln[sp]))) ++sp;
        std::string did(ln.substr(0, sp));
        std::string name(sp < ln.size() ? trim_sv(ln.substr(sp)) : std::string_view(did));
        raw.push_back({std::move(did), std::move(name)});
    }

    std::vector<std::future<json>> futs;
    futs.reserve(raw.size());
    for (const auto& d : raw) {
        futs.push_back(std::async(std::launch::async, [d, has_gdbus = b.gdbus]() -> json {
            int bat = -1;
            bool charging = false;
            if (has_gdbus) {
                std::string obj = "/modules/kdeconnect/devices/" + d.id + "/battery";
                auto f_bat = std::async(std::launch::async, [&obj]() {
                    return run_cmd({
                        "gdbus", "call", "--session",
                        "--dest", "org.kde.kdeconnect",
                        "--object-path", obj,
                        "--method", "org.freedesktop.DBus.Properties.Get",
                        "org.kde.kdeconnect.device.battery", "charge"
                    }, 2500);
                });
                auto f_chg = std::async(std::launch::async, [&obj]() {
                    return run_cmd({
                        "gdbus", "call", "--session",
                        "--dest", "org.kde.kdeconnect",
                        "--object-path", obj,
                        "--method", "org.freedesktop.DBus.Properties.Get",
                        "org.kde.kdeconnect.device.battery", "isCharging"
                    }, 2500);
                });
                auto br = f_bat.get();
                auto cr = f_chg.get();
                if (br.code == 0) parse_first_int(br.out, bat);
                if (cr.code == 0 && to_lower_str(cr.out).find("true") != std::string::npos) charging = true;
            }
            return json{
                {"id", d.id},
                {"name", d.name},
                {"battery", bat},
                {"charging", charging},
                {"source", "kdeconnect"}
            };
        }));
    }
    for (auto& f : futs) devs.push_back(f.get());
    return devs;
}

json list_adb_devices(const Backends& b) {
    json devs = json::array();
    if (!b.adb) return devs;
    auto r = run_cmd({"adb", "devices", "-l"}, 2500);
    if (r.code != 0) return devs;

    std::string_view sv(r.out);
    size_t first_nl = sv.find('\n');
    if (first_nl == std::string_view::npos) return devs;
    sv.remove_prefix(first_nl + 1);

    while (!sv.empty()) {
        size_t nl = sv.find('\n');
        std::string_view ln = trim_sv(nl == std::string_view::npos ? sv : sv.substr(0, nl));
        if (nl == std::string_view::npos) sv = {};
        else sv.remove_prefix(nl + 1);
        if (ln.empty()) continue;

        size_t sp1 = 0;
        while (sp1 < ln.size() && !std::isspace(static_cast<unsigned char>(ln[sp1]))) ++sp1;
        std::string_view serial = ln.substr(0, sp1);
        std::string_view rest = trim_sv(ln.substr(sp1));
        size_t sp2 = 0;
        while (sp2 < rest.size() && !std::isspace(static_cast<unsigned char>(rest[sp2]))) ++sp2;
        std::string_view state = rest.substr(0, sp2);
        if (serial.empty() || state.empty()) continue;

        std::string model(serial);
        size_t mp = ln.find("model:");
        if (mp != std::string_view::npos) {
            std::string_view mpart = ln.substr(mp + 6);
            size_t me = 0;
            while (me < mpart.size() && !std::isspace(static_cast<unsigned char>(mpart[me]))) ++me;
            if (me > 0) {
                model.assign(mpart.substr(0, me));
                std::replace(model.begin(), model.end(), '_', ' ');
            }
        }
        devs.push_back(json{
            {"serial", std::string(serial)},
            {"state", std::string(state)},
            {"model", model}
        });
    }
    return devs;
}

std::string read_small_file(const fs::path& p) {
    std::ifstream ifs(p);
    if (!ifs) return {};
    std::string line;
    std::getline(ifs, line);
    return std::string(trim_sv(line));
}

json list_peripherals(const Backends& b) {
    json items = json::array();
    std::unordered_set<std::string> seen;

    // Run bluetoothctl and upower in parallel, and read /sys/class/power_supply natively
    auto bt_fut = std::async(std::launch::async, [has_bt = b.bluetoothctl]() -> std::vector<json> {
        std::vector<json> out_vec;
        if (!has_bt) return out_vec;
        auto r = run_cmd({"bluetoothctl", "devices", "Connected"}, 3000);
        if (r.code != 0) return out_vec;

        struct BtDev { std::string mac; std::string name; };
        std::vector<BtDev> devs;
        std::string_view sv(r.out);
        while (!sv.empty()) {
            size_t nl = sv.find('\n');
            std::string_view ln = trim_sv(nl == std::string_view::npos ? sv : sv.substr(0, nl));
            if (nl == std::string_view::npos) sv = {};
            else sv.remove_prefix(nl + 1);
            if (ln.rfind("Device ", 0) != 0) continue;
            std::string_view rest = trim_sv(ln.substr(7));
            size_t sp = rest.find(' ');
            if (sp == std::string_view::npos) continue;
            std::string mac(rest.substr(0, sp));
            std::string name(trim_sv(rest.substr(sp + 1)));
            if (!mac.empty() && !name.empty()) devs.push_back({std::move(mac), std::move(name)});
        }

        std::vector<std::future<json>> futs;
        futs.reserve(devs.size());
        for (const auto& d : devs) {
            futs.push_back(std::async(std::launch::async, [d]() -> json {
                int bat = -1;
                auto ir = run_cmd({"bluetoothctl", "info", d.mac}, 2500);
                if (ir.code == 0) {
                    size_t bp = ir.out.find("Battery Percentage:");
                    if (bp != std::string::npos) {
                        size_t lp = ir.out.find('(', bp);
                        if (lp != std::string::npos) {
                            parse_first_int(std::string_view(ir.out).substr(lp + 1), bat);
                        }
                    }
                }
                return json{{"name", d.name}, {"percent", bat}, {"kind", "bluetooth"}};
            }));
        }
        out_vec.reserve(futs.size());
        for (auto& f : futs) out_vec.push_back(f.get());
        return out_vec;
    });

    auto up_fut = std::async(std::launch::async, [has_up = b.upower]() -> std::vector<json> {
        std::vector<json> out_vec;
        if (!has_up) return out_vec;
        auto r = run_cmd({"upower", "-e"}, 2500);
        if (r.code != 0) return out_vec;

        std::vector<std::string> paths;
        std::string_view sv(r.out);
        while (!sv.empty()) {
            size_t nl = sv.find('\n');
            std::string_view dp = trim_sv(nl == std::string_view::npos ? sv : sv.substr(0, nl));
            if (nl == std::string_view::npos) sv = {};
            else sv.remove_prefix(nl + 1);
            if (dp.empty()) continue;
            if (dp.find("BAT") != std::string_view::npos ||
                dp.find("DisplayDevice") != std::string_view::npos ||
                dp.find("line_power_") != std::string_view::npos) continue;
            paths.emplace_back(dp);
        }

        std::vector<std::future<json>> futs;
        futs.reserve(paths.size());
        for (const auto& dp : paths) {
            futs.push_back(std::async(std::launch::async, [dp]() -> json {
                auto ir = run_cmd({"upower", "-i", dp}, 2500);
                if (ir.code != 0) return json{};
                int pct = -1;
                std::string model;
                std::string_view isv(ir.out);
                while (!isv.empty()) {
                    size_t nl = isv.find('\n');
                    std::string_view ln = trim_sv(nl == std::string_view::npos ? isv : isv.substr(0, nl));
                    if (nl == std::string_view::npos) isv = {};
                    else isv.remove_prefix(nl + 1);
                    if (ln.rfind("percentage:", 0) == 0) {
                        parse_first_int(ln.substr(11), pct);
                    } else if (ln.rfind("model:", 0) == 0) {
                        model = std::string(trim_sv(ln.substr(6)));
                    }
                }
                if (pct < 0) return json{};
                if (model.empty()) model = fs::path(dp).filename().string();
                return json{{"name", model}, {"percent", pct}, {"kind", "upower"}};
            }));
        }
        out_vec.reserve(futs.size());
        for (auto& f : futs) {
            auto j = f.get();
            if (!j.is_null()) out_vec.push_back(std::move(j));
        }
        return out_vec;
    });

    // Native /sys/class/power_supply scan for wireless HID devices (0 subprocesses)
    std::vector<json> sys_items;
    std::error_code ec;
    const fs::path ps_dir("/sys/class/power_supply");
    if (fs::is_directory(ps_dir, ec)) {
        for (const auto& entry : fs::directory_iterator(ps_dir, ec)) {
            std::string dname = entry.path().filename().string();
            if (dname.find("BAT") != std::string::npos ||
                dname.find("AC") == 0 ||
                dname.find("ADP") == 0 ||
                dname.find("ucsi") != std::string::npos) continue;
            std::string scope = read_small_file(entry.path() / "scope");
            if (scope != "Device") continue;
            std::string cap_s = read_small_file(entry.path() / "capacity");
            int pct = -1;
            if (!parse_first_int(cap_s, pct) || pct < 0) continue;
            std::string name = read_small_file(entry.path() / "model_name");
            if (name.empty()) name = dname;
            sys_items.push_back(json{{"name", name}, {"percent", pct}, {"kind", "upower"}});
        }
    }

    auto bt_items = bt_fut.get();
    auto up_items = up_fut.get();

    for (auto& j : bt_items) {
        seen.insert(to_lower_str(j["name"].get<std::string>()));
        items.push_back(std::move(j));
    }
    for (auto& j : up_items) {
        std::string key = to_lower_str(j["name"].get<std::string>());
        if (seen.insert(key).second) items.push_back(std::move(j));
    }
    if (up_items.empty()) {
        for (auto& j : sys_items) {
            std::string key = to_lower_str(j["name"].get<std::string>());
            if (seen.insert(key).second) items.push_back(std::move(j));
        }
    }
    return items;
}

std::string clip_err(const std::string& s) {
    std::string_view sv = trim_sv(s);
    if (sv.size() > 140) sv = sv.substr(0, 140);
    return std::string(sv);
}

void emit(const json& j) {
    std::cout << j.dump() << '\n';
}

} // namespace

int main(int argc, char* argv[]) {
    std::ios::sync_with_stdio(false);
    std::cin.tie(nullptr);
    std::signal(SIGPIPE, SIG_IGN);

    std::string cmd = (argc >= 2) ? argv[1] : "status";
    Backends b = detect_backends();

    if (cmd == "status") {
        auto f_kde = std::async(std::launch::async, [&b]() { return list_kdeconnect_devices(b); });
        auto f_adb = std::async(std::launch::async, [&b]() { return list_adb_devices(b); });
        auto f_per = std::async(std::launch::async, [&b]() { return list_peripherals(b); });

        json backends_j{
            {"kdeconnect", b.kdeconnect},
            {"localsend", b.localsend},
            {"localsendBin", b.localsendBin},
            {"scrcpy", b.scrcpy},
            {"adb", b.adb}
        };
        emit(json{
            {"ok", true},
            {"backends", std::move(backends_j)},
            {"kdeDevices", f_kde.get()},
            {"adbDevices", f_adb.get()},
            {"peripherals", f_per.get()}
        });
    } else if (cmd == "ring" && argc >= 3) {
        if (!b.kdeconnect) { emit({{"ok", false}, {"error", "kdeconnect-cli not installed"}}); return 0; }
        auto r = run_cmd({"kdeconnect-cli", "-d", argv[2], "--ring"}, 6000);
        emit({{"ok", r.code == 0}, {"message", r.code == 0 ? "Ringing device…" : ""}, {"error", clip_err(r.err)}});
    } else if (cmd == "send-clipboard" && argc >= 3) {
        if (!b.kdeconnect) { emit({{"ok", false}, {"error", "kdeconnect-cli not installed"}}); return 0; }
        auto r = run_cmd({"kdeconnect-cli", "-d", argv[2], "--send-clipboard"}, 6000);
        emit({{"ok", r.code == 0}, {"message", r.code == 0 ? "Clipboard sent" : ""}, {"error", clip_err(r.err)}});
    } else if (cmd == "share-text-stdin" && argc >= 3) {
        std::string line;
        std::getline(std::cin, line);
        auto parsed = json::parse(trim_sv(line).empty() ? "{}" : std::string(trim_sv(line)), nullptr, false);
        if (parsed.is_discarded() || !parsed.is_object()) {
            emit({{"ok", false}, {"error", "Bad payload"}});
            return 0;
        }
        std::string text;
        if (parsed.contains("text") && parsed["text"].is_string()) {
            text = std::string(trim_sv(parsed["text"].get<std::string>()));
        }
        if (!b.kdeconnect) { emit({{"ok", false}, {"error", "kdeconnect-cli not installed"}}); return 0; }
        if (text.empty()) { emit({{"ok", false}, {"error", "Empty text/URL"}}); return 0; }
        auto r = run_cmd({"kdeconnect-cli", "-d", argv[2], "--share-text", text}, 8000);
        emit({{"ok", r.code == 0}, {"message", r.code == 0 ? "Shared text/link" : ""}, {"error", clip_err(r.err)}});
    } else if (cmd == "share-file" && argc >= 4) {
        if (!b.kdeconnect) { emit({{"ok", false}, {"error", "kdeconnect-cli not installed"}}); return 0; }
        std::string path = expand_user(argv[3]);
        std::error_code ec;
        if (!fs::is_regular_file(path, ec)) {
            emit({{"ok", false}, {"error", "File not found: " + path}});
            return 0;
        }
        auto r = run_cmd({"kdeconnect-cli", "-d", argv[2], "--share", path}, 12000);
        std::string fname = fs::path(path).filename().string();
        emit({{"ok", r.code == 0}, {"message", r.code == 0 ? ("Sent " + fname) : ""}, {"error", clip_err(r.err)}});
    } else if (cmd == "launch-scrcpy") {
        if (!b.scrcpy) { emit({{"ok", false}, {"error", "scrcpy not installed (sudo pacman -S scrcpy android-tools)"}}); return 0; }
        std::vector<std::string> sc_cmd = {"scrcpy", "--always-on-top"};
        if (argc >= 3 && argv[2][0] != '\0') {
            sc_cmd.emplace_back("-s");
            sc_cmd.emplace_back(argv[2]);
        }
        spawn_detached(sc_cmd);
        emit({{"ok", true}, {"message", "Launched scrcpy"}});
    } else if (cmd == "launch-localsend") {
        if (!b.localsend) { emit({{"ok", false}, {"error", "localsend not installed (yay -S localsend-bin)"}}); return 0; }
        spawn_detached({b.localsendBin});
        emit({{"ok", true}, {"message", "Launched LocalSend"}});
    } else if (cmd == "copy-stdin") {
        std::string data((std::istreambuf_iterator<char>(std::cin)), std::istreambuf_iterator<char>());
        if (which_path("wl-copy").empty()) { emit({{"ok", false}, {"error", "wl-copy not installed"}}); return 0; }
        auto r = run_cmd({"wl-copy"}, 1500, data);
        emit({{"ok", r.code == 0 || r.code == 124}, {"message", "Copied"}});
    } else {
        emit({{"ok", false}, {"error", "Unknown command: " + cmd}});
    }
    return 0;
}
